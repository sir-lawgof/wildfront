"""The shared character skeleton (ASSETS.md section 6, PROPORTIONS_AND_WEAPON_ANIMATION.md section 2).

Every character and every gear piece is built around these rest positions. Blender coordinates: Z up,
the character faces -Y, the character's left side is +X. Units are game tiles (1 tile = 1 m). Bone names use
underscores because Godot does not allow '.' in node names.

Proportions come from data/art/body_proportions.json (Drillis & Contini lengths, ANSUR II breadths), so the spec
and the skeleton can't drift apart; tools/check_proportions.py measures the result. Every bone and socket name
from before is kept (clips, anim_sets.json and the attachment rules work unchanged); new bones: clavicles, a
thumb, an index finger and one chain for the middle/ring/little fingers per hand (3 joints each), toes, and
socket_shield (a shield is strapped to the left forearm, not held at the hand).
"""
import json
import os

import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
with open(os.path.join(ROOT, "data", "art", "body_proportions.json"), encoding="utf-8") as _f:
    SPEC = json.load(_f)
H = float(SPEC["H"])


def _lm(k):
    return SPEC["landmarks"][k]["v"] * H


def _sg(k):
    return SPEC["segments"][k]["v"] * H


def _jx(k):
    return SPEC["joints"][k]["v"] * H


CROWN, CHIN, SHOULDER_Z, ELBOW_Z = _lm("crown"), _lm("chin"), _lm("shoulder"), _lm("elbow")
HIP_Z, WRIST_Z, KNEE_Z, ANKLE_Z = _lm("hip"), _lm("wrist"), _lm("knee"), _lm("ankle")
SHOULDER_X, HIP_X, ELBOW_X, WRIST_X = _jx("shoulder_x"), _jx("hip_x"), _jx("elbow_x"), _jx("wrist_x")
PALM, FINGERS, FOOT = _sg("palm"), _sg("fingers"), _sg("foot")
KNUCKLE_Z = WRIST_Z - PALM
NECK_Z = SHOULDER_Z              # neck base (C7) sits level with the shoulder joints
WAIST_Z = HIP_Z + 0.085          # hips bone top / lumbar
CHEST_Z = 1.25                   # spine -> chest (bottom of the ribcage)
HEEL_Y = 0.065                   # heel behind the ankle
BALL_Y = HEEL_Y - FOOT * 0.73    # ball of the foot
TOE_Y = HEEL_Y - FOOT            # tip of the toes
_KX = WRIST_X + 0.003            # knuckle line x (hand angles out a touch with the forearm)

# Finger chains: (name, base offset from the knuckle line (x, y, z), length factor of FINGERS, segment split).
# At rest the arm hangs with the palm facing the thigh, so the fingers stack front (-Y, index) to back (+Y).
_SPLIT = (0.45, 0.30, 0.25)


def _chain(base, direction, length, split=_SPLIT):
    d = Vector(direction).normalized()
    pts = [Vector(base)]
    for f in split:
        pts.append(pts[-1] + d * (length * f))
    return pts


def _hand_bones(s, k):
    """Finger bones of one hand. s = 'L'/'R', k = +1 / -1 (x mirror)."""
    out = {}
    hand = "hand_" + s
    idx = _chain((k * _KX, -0.022, KNUCKLE_Z), (k * 0.03, -0.02, -1), FINGERS * 0.93)
    mid = _chain((k * _KX, 0.012, KNUCKLE_Z + 0.002), (k * 0.03, 0.03, -1), FINGERS)
    # Thumb: the carpometacarpal joint sits low on the palm's front-inner edge; the thumb lies along the index.
    th0 = Vector((k * (_KX - 0.016), -0.019, WRIST_Z - 0.026))
    th = [th0, th0 + Vector((k * -0.006, -0.022, -0.036)), th0 + Vector((k * -0.009, -0.034, -0.063)),
          th0 + Vector((k * -0.010, -0.040, -0.085))]
    for name, pts in (("index", idx), ("fingers", mid), ("thumb", th)):
        parent = hand
        for i in range(3):
            bn = "%s_%02d_%s" % (name, i + 1, s)
            out[bn] = (parent, tuple(pts[i]), tuple(pts[i + 1]))
            parent = bn
    return out


# The grip point: the centre of the channel a closed fist makes, in the palm just below the knuckles (where a
# handle sits when the fingers close), on the palm side of the hand. Sockets carry this point; weapons are
# modelled grip-relative (origin = grip centre, handle along Y) so they sit in the palm with no offsets in code.
GRIP_IN = 0.031        # from the hand's axis toward the palm
GRIP_Z = KNUCKLE_Z - 0.012


def grip_point(k):
    return (k * (_KX - GRIP_IN), -0.004, GRIP_Z)


# name: (parent, head, tail)
BONES = {
    "root":           (None,          (0.0, 0.0, 0.0),                 (0.0, 0.0, 0.15)),
    "hips":           ("root",        (0.0, 0.0, HIP_Z),               (0.0, 0.0, WAIST_Z)),
    "spine":          ("hips",        (0.0, 0.0, WAIST_Z),             (0.0, 0.0, CHEST_Z)),
    "chest":          ("spine",       (0.0, 0.0, CHEST_Z),             (0.0, 0.0, NECK_Z)),
    "neck":           ("chest",       (0.0, 0.0, NECK_Z),              (0.0, 0.0, CHIN)),
    "head":           ("neck",        (0.0, 0.0, CHIN),                (0.0, 0.0, CROWN)),
    "socket_back":    ("chest",       (0.0, 0.13, 1.40),               (0.0, 0.25, 1.40)),
}
for _s, _k in (("L", 1.0), ("R", -1.0)):
    BONES.update({
        "clavicle_" + _s:  ("chest",            (_k * 0.022, -0.035, NECK_Z - 0.035), (_k * SHOULDER_X, 0.0, SHOULDER_Z)),
        "upperarm_" + _s:  ("clavicle_" + _s,  (_k * SHOULDER_X, 0.0, SHOULDER_Z),  (_k * ELBOW_X, 0.0, ELBOW_Z)),
        "forearm_" + _s:   ("upperarm_" + _s,  (_k * ELBOW_X, 0.0, ELBOW_Z),        (_k * WRIST_X, 0.0, WRIST_Z)),
        "hand_" + _s:      ("forearm_" + _s,   (_k * WRIST_X, 0.0, WRIST_Z),        (_k * _KX, 0.0, KNUCKLE_Z)),
        "thigh_" + _s:     ("hips",            (_k * HIP_X, 0.0, HIP_Z),            (_k * HIP_X, 0.0, KNEE_Z)),
        "shin_" + _s:      ("thigh_" + _s,     (_k * HIP_X, 0.0, KNEE_Z),           (_k * HIP_X, 0.0, ANKLE_Z)),
        "foot_" + _s:      ("shin_" + _s,      (_k * HIP_X, 0.0, ANKLE_Z),          (_k * (HIP_X + 0.006), BALL_Y, 0.022)),
        "toes_" + _s:      ("foot_" + _s,      (_k * (HIP_X + 0.006), BALL_Y, 0.022), (_k * (HIP_X + 0.008), TOE_Y, 0.016)),
    })
    BONES.update(_hand_bones(_s, _k))
_gl, _gr = grip_point(1.0), grip_point(-1.0)
BONES["socket_offhand"] = ("hand_L", _gl, (_gl[0], _gl[1] - 0.12, _gl[2]))
BONES["socket_weapon"] = ("hand_R", _gr, (_gr[0], _gr[1] - 0.12, _gr[2]))
# Shield: strapped across the outside of the left forearm (enarmes), centred a little below mid-forearm.
_sh = (WRIST_X + 0.035, 0.0, (ELBOW_Z + WRIST_Z) / 2 - 0.02)
BONES["socket_shield"] = ("forearm_L", _sh, (_sh[0] + 0.12, _sh[1], _sh[2]))

# Whip lash: a bone chain out of the grip (the whip's lash segments ride on it; clips roll a loop down it).
LASH_BONES = 6
LASH_LEN = 0.26


def _lash_bones():
    import math
    from mathutils import Euler
    q = Euler((math.radians(20.0), 0.0, 0.0), "XYZ").to_quaternion()   # = anims/grips.py "whip" mount
    base = Vector(grip_point(-1.0))
    out = {}
    parent = "socket_weapon"
    for i in range(LASH_BONES):
        h = base + q @ Vector((0.0, -0.12 - i * LASH_LEN, 0.0))
        t = base + q @ Vector((0.0, -0.12 - (i + 1) * LASH_LEN, 0.0))
        name = "lash_%02d" % (i + 1)
        out[name] = (parent, tuple(h), tuple(t))
        parent = name
    return out


BONES.update(_lash_bones())
FINGER_BONES = [b for b in BONES if b.startswith(("thumb_", "index_", "fingers_"))]


def _order(bones):
    """Parents before children (build_armature and FK rely on it)."""
    out, seen = [], set()

    def visit(b):
        if b in seen:
            return
        p = bones[b][0]
        if p:
            visit(p)
        seen.add(b)
        out.append(b)
    for b in bones:
        visit(b)
    return {b: bones[b] for b in out}


BONES = _order(BONES)

# The original chunky rig (rigid-segment era). Gear generators still model parts around these rest positions;
# Gear.finish() remaps every part from its LEGACY bone onto the current bone (see remap()), then fits it to the
# body surface (gear/fit.py).
_LSX, _LHX = 0.31, 0.12
LEGACY = {
    "hips": ((0.0, 0.0, 0.82), (0.0, 0.0, 0.92)), "spine": ((0.0, 0.0, 0.92), (0.0, 0.0, 1.10)),
    "chest": ((0.0, 0.0, 1.10), (0.0, 0.0, 1.38)), "neck": ((0.0, 0.0, 1.38), (0.0, 0.0, 1.46)),
    "head": ((0.0, 0.0, 1.46), (0.0, 0.0, 1.84)),
    "upperarm_L": ((_LSX, 0.0, 1.33), (_LSX, 0.0, 1.07)), "forearm_L": ((_LSX, 0.0, 1.07), (_LSX, 0.0, 0.83)),
    "hand_L": ((_LSX, 0.0, 0.83), (_LSX, 0.0, 0.70)),
    "upperarm_R": ((-_LSX, 0.0, 1.33), (-_LSX, 0.0, 1.07)), "forearm_R": ((-_LSX, 0.0, 1.07), (-_LSX, 0.0, 0.83)),
    "hand_R": ((-_LSX, 0.0, 0.83), (-_LSX, 0.0, 0.70)),
    "thigh_L": ((_LHX, 0.0, 0.82), (_LHX, 0.0, 0.45)), "shin_L": ((_LHX, 0.0, 0.45), (_LHX, 0.0, 0.10)),
    "foot_L": ((_LHX, 0.0, 0.10), (_LHX, -0.16, 0.03)),
    "thigh_R": ((-_LHX, 0.0, 0.82), (-_LHX, 0.0, 0.45)), "shin_R": ((-_LHX, 0.0, 0.45), (-_LHX, 0.0, 0.10)),
    "foot_R": ((-_LHX, 0.0, 0.10), (-_LHX, -0.16, 0.03)),
}
# Starting cross-section scale per bone when remapping legacy gear: (sideways x, front-back y). Lengths follow the
# bones; gear/fit.py then fits every band of the part to the body surface, so these only set the shape's start.
SLIM = {"head": (0.62, 0.62), "neck": (0.85, 0.9), "chest": (0.92, 1.12), "spine": (0.9, 1.1),
        "hips": (0.9, 1.0), "upperarm": (0.95, 0.95), "forearm": (0.95, 0.95), "hand": (0.8, 0.8),
        "thigh": (1.0, 1.0), "shin": (0.95, 0.95), "foot": (0.82, 1.0)}

# Legacy height -> current height at body landmarks (ankle, knee, hip, waist, chest, neck, chin, crown). Torso
# parts (tunics, skirts, tabards, belts) follow this, so a robe that reached the shin still reaches the shin.
_ZMAP = [(0.0, 0.0), (0.10, ANKLE_Z), (0.45, KNEE_Z), (0.82, HIP_Z), (0.92, WAIST_Z), (1.10, CHEST_Z),
         (1.38, NECK_Z), (1.46, CHIN), (1.84, CROWN), (2.4, 2.4)]


def zmap(z):
    for (a0, b0), (a1, b1) in zip(_ZMAP, _ZMAP[1:]):
        if z <= a1:
            return b0 + (z - a0) * (b1 - b0) / (a1 - a0)
    return z


def remap(bone, p):
    """Map a point modelled around the LEGACY rest pose of `bone` onto the current rig: along the bone it follows
    the bone's new length, across it the SLIM scale; the head scales uniformly (smaller, realistic head)."""
    if bone not in LEGACY:
        return Vector(p)
    ho, to = (Vector(v) for v in LEGACY[bone])
    hn, tn = Vector(BONES[bone][1]), Vector(BONES[bone][2])
    if bone.startswith("hand"):
        # legacy hands were palm + fingers in one; the current hand bone is the palm only
        tn = hn + (tn - hn) * ((PALM + FINGERS) / PALM)
    if bone.startswith("foot"):
        tn = Vector((tn.x, TOE_Y, 0.016))
    ao, an = (to - ho), (tn - hn)
    lo, ln = ao.length, an.length
    ao.normalize()
    an.normalize()
    d = Vector(p) - ho
    along = d.dot(ao)
    perp = d - ao * along
    sx, sy = SLIM[bone.split("_")[0]]
    if bone in ("hips", "spine", "chest", "neck"):
        return Vector((p[0] * sx, p[1] * sy, zmap(p[2])))
    if bone == "head":
        k = ln / lo
        return hn + Vector((d.x * sx, d.y * sy, d.z * k))
    if abs(ao.z) > 0.9:   # vertical bones: perp lies in XY
        perp = Vector((perp.x * sx, perp.y * sy, perp.z))
    else:                 # feet run along -Y (and down a little): perp is mostly X / Z
        perp = Vector((perp.x * sx, perp.y, perp.z * sy))
    return hn + an * (along * ln / lo) + perp


def head(bone):
    return Vector(BONES[bone][1])


def tail(bone):
    return Vector(BONES[bone][2])


def is_socket(bone):
    return bone.startswith("socket_")


def build_armature(name="Armature"):
    arm = bpy.data.armatures.new(name)
    ob = bpy.data.objects.new(name, arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = {}
    for bname, (parent, h, t) in BONES.items():
        eb = arm.edit_bones.new(bname)
        eb.head = h
        eb.tail = t
        # Roll so every bone's local X points along the character's left (+X): consistent axes.
        # (Poses are world-axis rotations converted through matrix_local, so roll never changes a clip.)
        d = (Vector(t) - Vector(h)).normalized()
        eb.align_roll(Vector((0.0, -1.0, 0.0)) if abs(d.z) > 0.7 else Vector((0.0, 0.0, 1.0)))
        if parent:
            eb.parent = ebs[parent]
            eb.use_connect = False
        ebs[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def parent_to_bone(ob, arm_ob, bone):
    """Parent a mesh object to one bone (rigid segment), keeping its world placement."""
    bpy.context.view_layer.update()  # matrix_world is stale until the depsgraph updates
    world = ob.matrix_world.copy()
    ob.parent = arm_ob
    ob.parent_type = "BONE"
    ob.parent_bone = bone
    ob.matrix_parent_inverse = Matrix.Identity(4)
    bpy.context.view_layer.update()
    ob.matrix_world = world
