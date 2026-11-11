"""The shared base body, plus every animation clip (PROPORTIONS_AND_WEAPON_ANIMATION.md section 2).

Measured human proportions (data/art/body_proportions.json, via rig.py): one continuous organic surface made with
Blender's Skin modifier over a stick figure of the rig, subdivided once, then cut into one region per bone
(body__<bone>) so gear can still hide the parts it covers. The regions share their seam vertices and normals, and
the client blends weights across every joint when it merges a character (CharacterModel.merge).

Anatomy the stick figure carries: clavicles and a trapezius slope from neck to shoulder, a ribcage wider than the
waist, a pelvis nearly as wide as the ribcage with the legs splitting at crotch height, thighs that taper from a
wide top with knees and calves, hands with a palm, thumb, index finger and a combined middle/ring/little finger
(each on its own 3-joint bone chain), and feet with heel, arch and toes. The head is a smooth loft with jaw,
cheekbones and brow ridge; three hair variants (hair1..3__head) are picked per player.
Exports assets/models/characters/base_body.glb and writes data/art/anim_sets.json.
"""
import json
import math
import os

import bmesh
import bpy
from mathutils import Vector

from anims import bake, clips
from lib import palette, rig
from lib.mesh import MeshBuilder

SKIN = "skin.2"
HAIR = ["hair.2", "hair.1", "hair.3"]
TUNIC = "team.base"
TUNIC_DARK = "team.dark"
TROUSERS = "cloth.trousers"
BELT = "cloth.belt"
BOOT = "cloth.shoe"

B = rig.BONES


def _h(b):
    return Vector(B[b][1])


def _t(b):
    return Vector(B[b][2])


def _lerp(a, b, f):
    return a + (b - a) * f


# Stick figure: (name, position, (radius x, radius y)), edges between named nodes. The Skin modifier plus one
# subdivision level shrinks a section by ~6-8%, so radii are set a little above the target half-widths; the result
# is measured by tools/check_proportions.py.
NODES = [
    ("pelvis", (0.0, 0.034, 0.93), (0.152, 0.226)),
    ("waist", (0.0, 0.004, 1.09), (0.176, 0.126)),
    ("ribs", (0.0, -0.002, 1.20), (0.178, 0.150)),
    ("chest", (0.0, -0.010, 1.33), (0.204, 0.192)),
    ("upchest", (0.0, -0.004, 1.43), (0.168, 0.158)),
    ("collar", (0.0, 0.006, 1.495), (0.098, 0.080)),
    ("neck", (0.0, 0.010, 1.545), (0.064, 0.066)),
    ("neck_top", (0.0, 0.008, 1.605), (0.060, 0.064)),
]
EDGES = [("pelvis", "waist"), ("waist", "ribs"), ("ribs", "chest"), ("chest", "upchest"), ("upchest", "collar"),
         ("collar", "neck"), ("neck", "neck_top")]


def _side_nodes(s, k):
    n, e = [], []

    def X(v):
        return (k * v[0], v[1], v[2])

    sh, el, wr = _h("upperarm_" + s), _h("forearm_" + s), _h("hand_" + s)
    kn = _t("hand_" + s)
    n += [
        ("trap_" + s, X((0.105, 0.016, 1.515)), (0.062, 0.058)),                   # trapezius slope
        ("shoulder_" + s, X((abs(sh.x) + 0.022, 0.0, sh.z - 0.012)), (0.090, 0.082)),   # deltoid cap
        ("uarm_" + s, X((abs(_lerp(sh, el, 0.38).x) + 0.012, 0.006, _lerp(sh, el, 0.38).z)), (0.074, 0.070)),
        ("elbow_" + s, X((abs(el.x), 0.004, el.z)), (0.044, 0.046)),
        ("farm_" + s, X((abs(_lerp(el, wr, 0.3).x), -0.002, _lerp(el, wr, 0.3).z)), (0.056, 0.053)),
        ("wrist_" + s, X((abs(wr.x), 0.0, wr.z + 0.005)), (0.023, 0.032)),
        ("palm_" + s, X((abs(_lerp(wr, kn, 0.5).x), -0.002, _lerp(wr, kn, 0.5).z)), (0.017, 0.058)),
        ("knuckle_" + s, X((abs(kn.x), -0.002, kn.z + 0.004)), (0.015, 0.064)),
    ]
    e += [("collar", "trap_" + s), ("trap_" + s, "shoulder_" + s), ("upchest", "shoulder_" + s),
          ("shoulder_" + s, "uarm_" + s), ("uarm_" + s, "elbow_" + s), ("elbow_" + s, "farm_" + s),
          ("farm_" + s, "wrist_" + s), ("wrist_" + s, "palm_" + s), ("palm_" + s, "knuckle_" + s)]
    # fingers: nodes at each finger bone's tail
    for fname, rad, root in (("index", (0.0095, 0.0105), "knuckle_"), ("fingers", (0.0105, 0.027), "knuckle_"),
                             ("thumb", (0.0115, 0.012), "palm_")):
        prev = root + s
        for i in range(3):
            bn = "%s_%02d_%s" % (fname, i + 1, s)
            p = _t(bn)
            if fname == "thumb" and i == 0:
                # the thumb's base sits in the palm; its first node is the base of the thumb's metacarpal
                base = _h(bn)
                n.append(("thumb_base_" + s, tuple(base), (0.016, 0.018)))
                e.append((prev, "thumb_base_" + s))
                prev = "thumb_base_" + s
            r = rad if i < 2 else (rad[0] * 0.85, rad[1] * 0.85)
            nm = "%s%d_%s" % (fname, i + 1, s)
            n.append((nm, tuple(p), r))
            e.append((prev, nm))
            prev = nm
    hx = abs(_h("thigh_" + s).x)
    n += [
        ("hip_" + s, X((hx + 0.004, 0.040, 0.905)), (0.150, 0.110)),
        ("thigh_" + s, X((hx + 0.010, -0.002, 0.80)), (0.100, 0.114)),
        ("mthigh_" + s, X((hx + 0.006, -0.010, 0.67)), (0.086, 0.096)),
        ("knee_" + s, X((hx, -0.014, rig.KNEE_Z)), (0.066, 0.068)),
        ("calf_" + s, X((hx, 0.014, 0.41)), (0.070, 0.076)),
        ("lshin_" + s, X((hx, 0.006, 0.22)), (0.044, 0.050)),
        ("ankle_" + s, X((hx, 0.0, 0.085)), (0.034, 0.040)),
        ("heel_" + s, X((hx, 0.064, 0.042)), (0.034, 0.032)),
        ("arch_" + s, X((hx + 0.003, -0.05, 0.046)), (0.042, 0.035)),
        ("ball_" + s, X((hx + 0.006, rig.BALL_Y + 0.005, 0.027)), (0.060, 0.025)),
        ("toe_" + s, X((hx + 0.008, rig.TOE_Y - 0.004, 0.020)), (0.042, 0.016)),
    ]
    e += [("pelvis", "hip_" + s), ("hip_" + s, "thigh_" + s), ("thigh_" + s, "mthigh_" + s),
          ("mthigh_" + s, "knee_" + s), ("knee_" + s, "calf_" + s), ("calf_" + s, "lshin_" + s),
          ("lshin_" + s, "ankle_" + s), ("ankle_" + s, "heel_" + s), ("heel_" + s, "arch_" + s),
          ("arch_" + s, "ball_" + s), ("ball_" + s, "toe_" + s)]
    return n, e


for _s, _k in (("L", 1), ("R", -1)):
    _n, _e = _side_nodes(_s, _k)
    NODES += _n
    EDGES += _e

TORSO = ("hips", "spine", "chest", "neck")
LIMB_R = {"clavicle": 0.05, "upperarm": 0.058, "forearm": 0.047, "hand": 0.03, "thumb": 0.012, "index": 0.01,
          "fingers": 0.016, "thigh": 0.09, "shin": 0.058, "foot": 0.036, "toes": 0.022}
BODY_BONES = [b for b in B if not rig.is_socket(b) and b not in ("root", "head") and not b.startswith("lash_")]
LIMBS = [b for b in BODY_BONES if b not in TORSO]
# torso half-width (x) by height; depth is ~0.75 of it
_TORSO_W = [(0.86, 0.0), (0.88, 0.12), (0.93, 0.165), (1.0, 0.17), (1.08, 0.152), (1.2, 0.16), (1.33, 0.176),
            (1.43, 0.15), (1.49, 0.10), (1.53, 0.066), (1.62, 0.06)]


def _torso_w(z):
    if z <= _TORSO_W[0][0]:
        return 0.0
    for (z0, w0), (z1, w1) in zip(_TORSO_W, _TORSO_W[1:]):
        if z <= z1:
            return w0 + (w1 - w0) * (z - z0) / (z1 - z0)
    return _TORSO_W[-1][1]


RADIUS_GAIN = 1.07   # the subdivided, decimated surface sits ~7% inside the skin radii
BODY_TRIS = 7600   # body surface budget after decimation (the whole body incl. head and hair stays under 9,000)


def _node_axes():
    """Per node: (edge direction, axis A, axis B). Radii are given as (along A, along B): A is the world axis most
    perpendicular to the node's edge (X preferred), B completes the frame (Y for upright limbs, Z for feet)."""
    pos = {n: Vector(p) for n, p, _ in NODES}
    out = {}
    for n, _, _ in NODES:
        d = None
        for a, b in EDGES:
            if n in (a, b):
                d = (pos[b] - pos[a]).normalized()
                break
        d = d or Vector((0, 0, 1))
        axes = [Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))]
        a = min(axes, key=lambda v: abs(v.dot(d)) - (0.05 if v.x else 0.0))
        a = (a - d * a.dot(d)).normalized()
        out[n] = (d, a, d.cross(a).normalized())
    return out


def _skin_eval(radii, levels, decimate=None):
    idx = {n: i for i, (n, _, _) in enumerate(NODES)}
    me = bpy.data.meshes.new("stick")
    me.from_pydata([p for _, p, _ in NODES], [(idx[a], idx[b]) for a, b in EDGES], [])
    ob = bpy.data.objects.new("stick", me)
    bpy.context.scene.collection.objects.link(ob)
    mod = ob.modifiers.new("skin", "SKIN")
    mod.use_smooth_shade = True
    mod.branch_smoothing = 0.6
    sv = me.skin_vertices[0].data
    for i, (n, _, _) in enumerate(NODES):
        sv[i].radius = (radii[n][0] * RADIUS_GAIN, radii[n][1] * RADIUS_GAIN)
        sv[i].use_root = n == "pelvis"
    sub = ob.modifiers.new("sub", "SUBSURF")
    sub.levels = levels
    sub.render_levels = levels
    if decimate:
        dec = ob.modifiers.new("dec", "DECIMATE")
        dec.ratio = decimate
        dec.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get()
    out = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return out


_CAL = None


def _calibrated_radii():
    """The Skin modifier carries each section's frame along the chain from the root, so on some branches a node's
    radius[0] ends up across a different axis than intended. Build once, measure each flat node's section along
    the intended axes, and swap its two radii where that matches better."""
    global _CAL
    if _CAL is not None:
        return _CAL
    radii = {n: tuple(r) for n, _, r in NODES}
    axes = _node_axes()
    pos = {n: Vector(p) for n, p, _ in NODES}
    # outward from the root, because a swap near the root rotates the frames of everything after it
    adj = {}
    for a, b in EDGES:
        adj.setdefault(a, []).append(b)
        adj.setdefault(b, []).append(a)
    order, seen, queue = [], {"pelvis"}, ["pelvis"]
    while queue:
        n = queue.pop(0)
        order.append(n)
        for m in adj.get(n, []):
            if m not in seen:
                seen.add(m)
                queue.append(m)
    flat = [n for n in order if max(radii[n]) / max(1e-6, min(radii[n])) >= 1.25]

    def err(rad, n):
        me = _skin_eval(rad, 1)
        vs = [v.co.copy() for v in me.vertices]
        bpy.data.meshes.remove(me)
        d, a, b = axes[n]
        near = [v - pos[n] for v in vs if abs((v - pos[n]).dot(d)) < 0.012 and (v - pos[n]).length < 0.12]
        if len(near) < 4:
            return 0.0
        ea = max(x.dot(a) for x in near) - min(x.dot(a) for x in near)
        eb = max(x.dot(b) for x in near) - min(x.dot(b) for x in near)
        want_a, want_b = radii[n]      # what the node asks for, whichever way it is fed to the modifier
        return abs(ea - 2 * want_a) + abs(eb - 2 * want_b)
    for n in flat:
        trial = dict(radii)
        trial[n] = (radii[n][1], radii[n][0])
        keep_err = err(radii, n)
        swap_err = err(trial, n)
        if swap_err < keep_err:
            radii[n] = trial[n]
    _CAL = radii
    return radii


SWATCHES = []   # material index -> swatch, filled by _skin_surface


def _skin_surface():
    """The continuous body: Skin modifier over the stick figure + two subdivision levels, decimated to the
    budget, evaluated to a mesh. Swatches are decided on the regular level-1 surface and carried through the last
    subdivision and the decimation as material indices (polygon.material_index -> SWATCHES), so colour borders
    (sleeves, hems, boot tops, collar) follow the surface's rings instead of the decimated triangles."""
    radii = _calibrated_radii()
    lv1 = _skin_eval(radii, 1)
    SWATCHES.clear()
    # one material per (swatch, bone region): the decimation below never merges across a colour border or across
    # a joint (a face spanning two bones' regions would tear when the joint bends)
    for poly in lv1.polygons:
        c = poly.center
        bone = _bone_of(c)
        sw = (_swatch(bone, c), bone)
        if sw not in SWATCHES:
            SWATCHES.append(sw)
            name = "%s|%s" % sw
            lv1.materials.append(bpy.data.materials.get(name) or bpy.data.materials.new(name))
        poly.material_index = SWATCHES.index(sw)
    ob = bpy.data.objects.new("lv1", lv1)
    bpy.context.scene.collection.objects.link(ob)
    sub = ob.modifiers.new("sub", "SUBSURF")
    sub.levels = 1
    dg = bpy.context.evaluated_depsgraph_get()
    probe = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    tris = sum(len(p.vertices) - 2 for p in probe.polygons)
    bpy.data.meshes.remove(probe)
    # Planar decimation delimited by material: flat-ish runs merge, colour borders are never crossed. The angle
    # is raised until the triangulated surface fits the budget.
    out = None
    for angle in (2.0, 3.0, 4.0, 5.0, 6.0, 7.5, 9.0, 11.0):
        dec = ob.modifiers.get("dec") or ob.modifiers.new("dec", "DECIMATE")
        dec.decimate_type = "DISSOLVE"
        dec.angle_limit = math.radians(angle)
        dec.delimit = {"MATERIAL", "SEAM"}
        tri = ob.modifiers.get("tri") or ob.modifiers.new("tri", "TRIANGULATE")
        dg = bpy.context.evaluated_depsgraph_get()
        if out is not None:
            bpy.data.meshes.remove(out)
        out = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        if len(out.polygons) <= BODY_TRIS:
            break
    bpy.data.objects.remove(ob)
    return out


def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def _bone_of(p):
    """Which bone a surface point belongs to: the nearest limb (distance minus the limb's radius) against the torso
    (distance outside its elliptic section), with the torso split by height."""
    best, bd = "hips", 1e9
    for b in LIMBS:
        h0 = _h(b)
        if b.startswith("foot"):
            h0 = Vector((h0.x, rig.HEEL_Y, 0.04))      # the foot region runs from the heel, not the ankle
        d = _seg_dist(p, h0, _t(b)) - LIMB_R[b.split("_")[0]]
        if d < bd:
            best, bd = b, d
    w = _torso_w(p.z)
    if w > 0.0:
        e = math.sqrt(p.x * p.x + (p.y / 0.75) ** 2)
        td = e - w
        if td < bd:
            if p.z >= rig.NECK_Z - 0.01 and abs(p.x) < 0.085:
                return "neck"
            if p.z >= rig.CHEST_Z:
                return "chest"
            if p.z >= rig.WAIST_Z:
                return "spine"
            return "hips"
    if p.z >= rig.NECK_Z and abs(p.x) < 0.075:
        return "neck"
    return best


def _swatch(bone, p):
    part = bone.split("_")[0]
    if part in ("hand", "thumb", "index", "fingers"):
        return SKIN
    if part == "forearm":
        return SKIN if p.z < rig.ELBOW_Z - 0.13 else TUNIC_DARK        # rolled sleeves
    if part in ("upperarm", "clavicle"):
        return TUNIC
    if bone == "neck":
        return SKIN if p.z > rig.NECK_Z - 0.01 else TUNIC
    if bone in ("chest", "spine"):
        if bone == "spine" and p.z < rig.WAIST_Z + 0.045:
            return BELT
        if bone == "chest" and p.y < 0 and p.z > rig.NECK_Z - 0.05 + abs(p.x) * 1.6:
            return SKIN                                                 # open V collar
        return TUNIC
    if bone == "hips":
        return TUNIC_DARK if p.z > rig.HIP_Z - 0.04 else TROUSERS      # tunic skirt hem
    if part in ("foot", "toes") or (part == "shin" and p.z < 0.3):
        return BOOT
    return TROUSERS


def _body_regions(arm_ob):
    me = _skin_surface()
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    vnorm = {v.index: v.normal.copy() for v in bm.verts}
    regions = {}
    for f in bm.faces:
        if f.material_index < len(SWATCHES):
            b = SWATCHES[f.material_index][1]
        else:
            b = _bone_of(f.calc_center_median())
        regions.setdefault(b, []).append(f)
    total = 0
    for bone, faces in regions.items():
        out = bmesh.new()
        uv = out.loops.layers.uv.new("UVMap")
        vmap = {}
        normals = []
        o = rig.head(bone)
        for f in faces:
            vs = []
            for v in f.verts:
                if v.index not in vmap:
                    nv = out.verts.new(v.co - o)
                    vmap[v.index] = nv
                    normals.append(vnorm[v.index])
                vs.append(vmap[v.index])
            try:
                nf = out.faces.new(vs)
            except ValueError:
                continue
            nf.smooth = True
            u = palette.uv(SWATCHES[f.material_index][0] if f.material_index < len(SWATCHES)
                           else _swatch(bone, f.calc_center_median()))
            for lp in nf.loops:
                lp[uv].uv = u
        out.verts.index_update()
        bmesh.ops.triangulate(out, faces=out.faces[:])
        mesh = bpy.data.meshes.new("body__" + bone)
        out.to_mesh(mesh)
        out.free()
        # Seam normals come from the whole surface, so the cut regions shade as one smooth body.
        mesh.normals_split_custom_set_from_vertices(normals)
        ob = bpy.data.objects.new("body__" + bone, mesh)
        ob.location = o
        bpy.context.scene.collection.objects.link(ob)
        rig.parent_to_bone(ob, arm_ob, bone)
        total += len(mesh.polygons)
    bm.free()
    return total


def _smooth(ob):
    for p in ob.data.polygons:
        p.use_smooth = True


# Head: chin at rig.CHIN, crown at rig.CROWN (0.130 H, ~7.7 heads). Rings: (z above chin as a fraction of the head
# height, half-width, half-depth, cx, cy). Narrow jaw and chin that sit forward, cheekbones at the widest point of
# the face, a brow ridge, and a cranium that is deeper than it is wide.
_HEAD_RINGS = [(0.00, 0.030, 0.026, 0, -0.068), (0.06, 0.050, 0.050, 0, -0.040), (0.16, 0.062, 0.074, 0, -0.016),
               (0.28, 0.070, 0.088, 0, -0.006), (0.42, 0.077, 0.096, 0, 0.0), (0.55, 0.079, 0.099, 0, 0.004),
               (0.68, 0.081, 0.100, 0, 0.008), (0.80, 0.075, 0.094, 0, 0.010), (0.90, 0.060, 0.078, 0, 0.012),
               (0.97, 0.034, 0.046, 0, 0.012), (1.00, 0.0, 0.0, 0, 0.012)]
HEAD_H = rig.CROWN - rig.CHIN
# The old head (chin 1.565, crown 1.84) that the hair shapes were drawn for; hair maps onto the new head with this.
_OLD_CHIN, _OLD_H = 1.565, 0.275


def _hz(f):
    return rig.CHIN + HEAD_H * f


def _old_to_new(v):
    return Vector((v[0] * 0.92, v[1] * 0.98, rig.CHIN + (v[2] - _OLD_CHIN) * HEAD_H / _OLD_H))


def _head(arm_ob):
    m = MeshBuilder()
    m.loft([(_hz(f), rx, ry, cx, cy) for f, rx, ry, cx, cy in _HEAD_RINGS], sides=16, sw=SKIN, flat=False)
    ez = _hz(0.53)                                                           # eye line
    m.loft([(_hz(0.36), 0.011, 0.008, 0, -0.098), (_hz(0.47), 0.010, 0.012, 0, -0.102),
            (_hz(0.52), 0.0, 0.0, 0, -0.096)], sides=4, sw=SKIN, flat=False)  # nose
    for x in (-0.031, 0.031):
        m.box((x, -0.090, ez), (0.020, 0.006, 0.009), "eye")
        m.box((x, -0.098, ez + 0.022), (0.034, 0.014, 0.012), SKIN)          # brow ridge
        m.box((x, -0.0995, ez + 0.026), (0.030, 0.006, 0.006), HAIR[0])      # brows
        m.box((x * 2.22, -0.072, _hz(0.43)), (0.022, 0.030, 0.020), SKIN)    # cheekbones
        m.box((x * 2.0, 0.006, _hz(0.5)), (0.012, 0.026, 0.040), SKIN)      # ears
        m.box((x * 1.75, -0.03, _hz(0.15)), (0.016, 0.05, 0.03), SKIN)       # jaw angle
    m.box((0, -0.086, _hz(0.25)), (0.030, 0.005, 0.006), "mouth")
    ob = m.to_object("body__head", origin=rig.head("head"))
    _smooth(ob)
    rig.parent_to_bone(ob, arm_ob, "head")
    tris = m.tris()
    # Hair variants (picked per player): short crop, tied back, short hair with a short beard. Drawn for the old
    # head and mapped onto the new one.
    for i, hs in enumerate(HAIR):
        h = MeshBuilder()
        if i == 0:
            h.loft([(1.715, 0.092, 0.104, 0, 0.012), (1.77, 0.094, 0.104, 0, 0.012), (1.815, 0.074, 0.084, 0, 0.012),
                    (1.852, 0.03, 0.035, 0, 0.012)], sides=12, sw=hs, flat=False, cap0=False)
            h.box((0, 0.05, 1.68), (0.16, 0.08, 0.1), hs)
        elif i == 1:
            h.loft([(1.7, 0.093, 0.104, 0, 0.014), (1.78, 0.095, 0.105, 0, 0.014), (1.83, 0.07, 0.08, 0, 0.014),
                    (1.858, 0.025, 0.03, 0, 0.012)], sides=12, sw=hs, flat=False, cap0=False)
            h.loft([(1.7, 0.03, 0.03, 0, 0.1), (1.6, 0.026, 0.026, 0, 0.115), (1.5, 0.018, 0.018, 0, 0.11),
                    (1.47, 0.0, 0.0, 0, 0.1)], sides=6, sw=hs, flat=False)          # tail tied at the back
            h.box((0, 0.1, 1.71), (0.04, 0.03, 0.025), "cloth.belt")
        else:
            h.loft([(1.73, 0.091, 0.103, 0, 0.012), (1.79, 0.088, 0.098, 0, 0.012), (1.83, 0.06, 0.07, 0, 0.012),
                    (1.85, 0.0, 0.0, 0, 0.012)], sides=12, sw=hs, flat=False, cap0=False)
            h.loft([(1.585, 0.06, 0.03, 0, -0.072), (1.625, 0.075, 0.03, 0, -0.07), (1.655, 0.07, 0.02, 0, -0.072)],
                   sides=8, sw=hs, flat=False)                                       # short beard
        h.verts = [_old_to_new(v) for v in h.verts]
        hob = h.to_object("hair%d__head" % (i + 1), origin=rig.head("head"))
        _smooth(hob)
        rig.parent_to_bone(hob, arm_ob, "head")
        tris = max(tris, tris + h.tris())
    return tris


def head_mesh_points():
    """Head surface sample (for gear fitting): the main loft only."""
    m = MeshBuilder()
    m.loft([(_hz(f), rx, ry, cx, cy) for f, rx, ry, cx, cy in _HEAD_RINGS], sides=16, sw=SKIN, flat=False)
    return m


def build_body(arm_ob):
    tris = _body_regions(arm_ob) + _head(arm_ob)
    print("base body: %d tris" % tris)


def write_anim_sets():
    path = os.path.join(palette.ROOT, "data", "art", "anim_sets.json")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(clips.anim_sets_json(), f, indent=1)
        f.write("\n")


def build():
    arm = rig.build_armature()
    build_body(arm)
    all_clips = clips.all_clips()
    bake.bake_all(arm, all_clips)
    print("base body: %d clips" % len(all_clips))
    write_anim_sets()


ASSETS = [{"id": "base_body", "category": "characters", "build": build, "animations": True}]
