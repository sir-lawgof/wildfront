"""Fit gear to the base body (PROPORTIONS_AND_WEAPON_ANIMATION.md P2: gear refit).

Gear is modelled around the legacy rest pose; rig.remap moves each part onto its bone. This pass then fits the part
to the actual body surface, band by band along its bone: rays go out from the bone's axis to the outermost body
surface (only the body regions that part covers), and each band is scaled sideways and front-to-back so its
closest vertices clear the body by the material's gap. Whole bands scale together, so layered details (trims,
straps, emblems over the base shell) keep their order and shape.

Also: gloves lose the straight legacy fingers (the hand now has finger bones that close around a grip) and get a
sleeve per finger bone instead; boots get the part in front of the ball of the foot moved onto the toes bone so the
toe-off in walking bends them with the foot.
"""
import math

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from lib import rig

_BODY = None
GAP = {"plate": 0.012, "hide": 0.007, "robe": 0.005, "cape": 0.006, "hood": 0.006, "coif": 0.006}
BAND = 0.035          # band height along the bone (tiles)
S_MIN, S_MAX = 0.85, 1.8

# Body regions each gear bone has to clear.
_COVERS = {
    "head": ["head", "neck"], "neck": ["neck"], "chest": ["chest", "clavicle_L", "clavicle_R", "neck"],
    "spine": ["spine", "chest", "hips"], "hips": ["hips", "spine", "thigh_L", "thigh_R"],
}


def covers(bone):
    if bone in _COVERS:
        return set(_COVERS[bone])
    s = bone[-1]
    part = bone[:-2]
    extra = {"upperarm": ["clavicle_" + s, "forearm_" + s], "forearm": ["hand_" + s, "upperarm_" + s],
             "hand": ["forearm_" + s], "thigh": ["hips", "shin_" + s], "shin": ["foot_" + s, "thigh_" + s],
             "foot": ["toes_" + s, "shin_" + s], "toes": ["foot_" + s]}.get(part, [])
    return {bone, *extra}


def body():
    """BVH of the rest-pose body surface (+ head) and the bone region of every face. Built once per process."""
    global _BODY
    if _BODY is not None:
        return _BODY
    from characters import base_body as bb
    me = bb._skin_surface()
    verts = [v.co.copy() for v in me.vertices]
    polys = [tuple(p.vertices) for p in me.polygons]
    bones = [bb.SWATCHES[p.material_index][1] if p.material_index < len(bb.SWATCHES) else bb._bone_of(p.center)
             for p in me.polygons]
    bpy.data.meshes.remove(me)
    hm = bb.head_mesh_points()
    off = len(verts)
    verts += [Vector(v) for v in hm.verts]
    for idx, _ in hm.faces:
        polys.append(tuple(i + off for i in idx))
        bones.append("head")
    _BODY = (BVHTree.FromPolygons(verts, polys), bones)
    return _BODY


def _axis(bone):
    """(origin, unit axis, length, e1, e2) of the frame a part is fitted in."""
    if bone in ("hips", "spine", "chest", "neck", "head"):
        a, b = Vector((0, 0, 0)), Vector((0, 0, 1))
        return a, b, 3.0, Vector((1, 0, 0)), Vector((0, 1, 0))
    a = rig.head(bone)
    b = rig.tail(bone)
    if bone.startswith("hand"):
        b = a + (b - a) * ((rig.PALM + rig.FINGERS) / rig.PALM)
    if bone.startswith("foot"):
        a = Vector((a.x, rig.HEEL_Y, 0.045))
        b = Vector((b.x, rig.TOE_Y, 0.03))
    u = (b - a).normalized()
    x = Vector((1, 0, 0))
    e1 = (x - u * x.dot(u)).normalized()
    return a, u, (b - a).length, e1, u.cross(e1).normalized()


def _outermost(tree, bones, allowed, o, d, max_d):
    best = None
    start = o.copy()
    travelled = 0.0
    for _ in range(10):
        hit, _n, idx, dist = tree.ray_cast(start, d, max_d - travelled)
        if hit is None:
            break
        travelled += dist
        if bones[idx] in allowed:
            best = travelled
        start = hit + d * 1e-4
        travelled += 1e-4
    return best


def fit_part(bone, verts, gap):
    """Scale `verts` (world rest positions, already remapped) per band so they clear the body by `gap`."""
    if not verts or rig.is_socket(bone) or bone not in rig.BONES:
        return verts
    tree, bones = body()
    allowed = covers(bone)
    a, u, length, e1, e2 = _axis(bone)
    rows = []
    for p in verts:
        t = (p - a).dot(u)
        o = a + u * t
        perp = p - o
        r = perp.length
        need1 = need2 = None
        if r > 1e-4:
            d = perp / r
            rb = _outermost(tree, bones, allowed, o, d, r * 1.6 + 0.06)
            if rb is not None and r > 1e-4:
                s = (rb + gap) / r
                c1, c2 = abs(d.dot(e1)), abs(d.dot(e2))
                if c1 >= c2:
                    need1 = s
                else:
                    need2 = s
        rows.append((t, o, perp, need1, need2))
    t0 = min(r[0] for r in rows)
    nb = int((max(r[0] for r in rows) - t0) / BAND) + 1
    s1 = [None] * nb
    s2 = [None] * nb
    for t, _, _, n1, n2 in rows:
        i = min(nb - 1, int((t - t0) / BAND))
        if n1 is not None:
            s1[i] = n1 if s1[i] is None else max(s1[i], n1)
        if n2 is not None:
            s2[i] = n2 if s2[i] is None else max(s2[i], n2)

    def finish(s):
        # bands with no body underneath keep the neighbours' scale (or 1); dilate one band so edges clear too
        known = [i for i, x in enumerate(s) if x is not None]
        out = []
        for i in range(nb):
            if s[i] is not None:
                v = s[i]
            elif known:
                j = min(known, key=lambda k: abs(k - i))
                v = s[j] if abs(j - i) <= 1 else 1.0
            else:
                v = 1.0
            out.append(min(S_MAX, max(S_MIN, v)))
        return [max(out[max(0, i - 1):i + 2]) for i in range(nb)]
    s1, s2 = finish(s1), finish(s2)

    def at(s, t):
        f = (t - t0) / BAND - 0.5
        i = max(0, min(nb - 1, int(math.floor(f))))
        j = min(nb - 1, i + 1)
        w = max(0.0, min(1.0, f - i))
        return s[i] * (1 - w) + s[j] * w
    out = []
    for t, o, perp, _, _ in rows:
        c1, c2 = perp.dot(e1), perp.dot(e2)
        rest = perp - e1 * c1 - e2 * c2
        k1, k2 = at(s1, t), at(s2, t)
        if bone.startswith("foot") and c2 < 0:
            k2 = 1.0          # never push a sole down into the ground
        out.append(o + e1 * (c1 * k1) + e2 * (c2 * k2) + rest)
    return out


def gap_for(family):
    fam = str(family)
    for k, g in GAP.items():
        if fam.startswith(k):
            return g
    return 0.008
