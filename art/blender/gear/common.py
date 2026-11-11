"""Shared helpers for gear generators.

A Gear collects parts per bone; finish() turns each into an object named <slot>__<bone>.
 - Parts on body bones are modelled in place around the rest pose (world coordinates), with the object's
   origin at the bone head. The client attaches them to the bone with no offsets.
 - Parts on socket bones (weapon, off-hand, back) are modelled grip-relative: the grip/attach point is the
   origin, the weapon points forward (-Y) and its 'up' is +Z.
Silhouette rules by tier (ASSETS.md section 3): trims from tier 4, spikes/fins from tier 6.
"""
import math

from mathutils import Matrix, Vector

from anims import grips
from lib import rig
from lib.mesh import MeshBuilder, along

# local (x, y, z) -> world (z, x, y): a 2D outline in the YZ plane (u = forward/back Y, v = up Z),
# extruded along X. Front face points +X.
PLANE_YZ = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
# outline in the XZ plane (u = X, v = Z), extruded along Y; front face points -Y (toward the viewer of the front)
PLANE_XZ = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


class Gear:
    def __init__(self, v):
        self.v = v
        self.tier = int(v.get("tier", 1))
        self.sw = v.get("sw", {})
        self.variant = v.get("variant", "")
        self.parts = {}

    def s(self, role, default="ui.grey"):
        return self.sw.get(role, default)

    @property
    def trims(self):
        return self.tier >= 4

    @property
    def spikes(self):
        return self.tier >= 6

    def part(self, bone):
        if bone not in self.parts:
            self.parts[bone] = MeshBuilder()
        return self.parts[bone]

    def finish(self, slot):
        from . import fit
        total = 0
        gap = fit.gap_for(self.v.get("family", ""))
        for bone in list(self.parts):
            mb = self.parts[bone]
            if not mb.faces or rig.is_socket(bone) or bone.startswith("lash_"):
                continue
            # Parts are modelled around the legacy chunky rest pose: move them onto the current rig, then fit them
            # to the body surface (PROPORTIONS_AND_WEAPON_ANIMATION.md P2; every item refits automatically).
            mb.verts = fit.fit_part(bone, [rig.remap(bone, v) for v in mb.verts], gap)
            if bone.startswith("hand_"):
                self._glove_fingers(bone, mb)
            if bone.startswith("foot_"):
                self._split_toes(bone, mb)
        held = slot in ("weapon", "offhand") and self.v.get("gen") in grips.GRIPS
        gen = self.v.get("gen")
        for bone, mb in list(self.parts.items()):
            if not mb.faces:
                continue
            total += mb.tris()
            origin = (0, 0, 0) if rig.is_socket(bone) else rig.head(bone)
            if held and rig.is_socket(bone):
                # canonical grip frame -> socket (the angle the handle crosses the palm; bows to the left hand)
                mb.verts = [grips.mount_apply(gen, v) for v in mb.verts]
                if bone == "socket_weapon" and not grips.GRIPS[gen].get("both_hands"):
                    bone = grips.socket_of(gen, bone)
            elif held and bone.startswith("lash_"):
                # whip lash segments: absolute rest positions, each on its own lash bone
                base = Vector(rig.grip_point(-1.0))
                mb.verts = [base + grips.mount_apply(gen, v) for v in mb.verts]
            ob = mb.to_object("%s__%s" % (slot, bone), origin=origin)
            if self.soft:  # cloth and leather: smooth-shaded so it reads as fabric (plate stays faceted metal)
                for poly in ob.data.polygons:
                    poly.use_smooth = True
        return total

    def _glove_fingers(self, bone, mb):
        """The hand has finger bones now: keep the glove's palm and cuff, drop its straight legacy fingers, and
        sleeve each finger bone so the glove closes around a grip with the hand."""
        side = bone[-1]
        a, t = rig.head(bone), rig.tail(bone)
        u = (t - a).normalized()
        cut = (t - a).length + 0.004
        sw_count = {}
        keep = []
        for idx, sw in mb.faces:
            c = sum((Vector(mb.verts[i]) for i in idx), Vector()) / len(idx)
            if (c - a).dot(u) <= cut:
                keep.append((idx, sw))
            sw_count[sw] = sw_count.get(sw, 0) + 1
        mb.faces = keep
        sw = max(sw_count, key=sw_count.get) if sw_count else "leather.dark"
        for chain, r in (("index", (0.014, 0.014)), ("fingers", (0.015, 0.034)), ("thumb", (0.015, 0.015))):
            for i in (1, 2, 3):
                fb = "%s_%02d_%s" % (chain, i, side)
                h, tl = rig.head(fb), rig.tail(fb)
                k = 1.0 if i < 3 else 0.85
                ln = (tl - h).length
                self.part(fb).loft([(-0.004, r[0] * k, r[1] * k), (ln + (0.004 if i == 3 else 0.0), r[0] * k * 0.95,
                                    r[1] * k * 0.95)], sides=6, sw=sw, flat=False, mat=along(h, tl))

    def _split_toes(self, bone, mb):
        """Faces in front of the ball of the foot go to the toes bone, which bends at toe-off."""
        side = bone[-1]
        toes = self.part("toes_" + side)
        keep = []
        for idx, sw in mb.faces:
            c = sum((Vector(mb.verts[i]) for i in idx), Vector()) / len(idx)
            if c.y < rig.BALL_Y:
                base = len(toes.verts)
                toes.verts += [Vector(mb.verts[i]) for i in idx]
                toes.faces.append((list(range(base, base + len(idx))), sw))
            else:
                keep.append((idx, sw))
        mb.faces = keep

    @property
    def soft(self):
        fam = str(self.v.get("family", ""))
        return fam.startswith(("robe", "hide", "cape", "hood", "coif")) or fam in ("tome",)


def prism(m, outline, depth, sw_front, sw_back=None, sw_side=None, mat=None, offset=0.0):
    """Extrude a 2D outline (counter-clockwise, local XY) along local Z (centred on `offset`)."""
    sw_back = sw_back or sw_front
    sw_side = sw_side or sw_back
    area = sum(outline[i][0] * outline[(i + 1) % len(outline)][1] - outline[(i + 1) % len(outline)][0] * outline[i][1]
               for i in range(len(outline)))
    if area < 0:
        outline = list(reversed(outline))  # always counter-clockwise, so the front face points +Z
    z0, z1 = offset - depth / 2, offset + depth / 2
    n = len(outline)
    back = m._pts([(u, v, z0) for u, v in outline], mat)
    front = m._pts([(u, v, z1) for u, v in outline], mat)
    m.faces.append(([front + i for i in range(n)], sw_front))
    m.faces.append(([back + i for i in reversed(range(n))], sw_back))
    for i in range(n):
        j = (i + 1) % n
        m.faces.append(([back + i, back + j, front + j, front + i], sw_side))


def blade(m, p0, p1, width, thick, sw, edge_sw=None, curve=0.0, segs=1, tip=0.25, mat=None, widen=1.0):
    """A flat blade from p0 (hilt) to p1 (tip). Width is vertical (local y), thickness sideways.
    curve: upward bow of the blade (fraction of length), tip: fraction of length that tapers to a point."""
    ln = (Vector(p1) - Vector(p0)).length
    base = along(p0, p1)
    if mat is not None:
        base = mat @ base
    rings = []
    n = max(1, segs)
    body_len = ln * (1.0 - tip)
    for i in range(n + 1):
        f = i / n
        z = body_len * f
        cy = curve * ln * (f * f)
        w = width * (1.0 + (widen - 1.0) * f)
        rings.append((z, thick, w, 0.0, cy))
    cy_tip = curve * ln * 1.15
    rings.append((ln, 0.0, 0.0, 0.0, cy_tip + width * 0.4 * (1 if curve > 0 else 0)))
    m.loft(rings, sides=4, sw=sw, mat=base, flat=False, phase=0.0)


def spike(m, p, direction, length, r, sw, sides=4, mat=None):
    p = Vector(p)
    d = Vector(direction).normalized()
    m.cone(p, p + d * length, r, sw, sides=sides, mat=mat)


def ring_band(m, z, rx, ry, h, sw, cx=0.0, cy=0.0, sides=8):
    m.loft([(z - h / 2, rx, ry, cx, cy), (z + h / 2, rx, ry, cx, cy)], sides=sides, sw=sw, cap0=False, cap1=False)


def side_x(side):
    return 1.0 if side == "L" else -1.0
