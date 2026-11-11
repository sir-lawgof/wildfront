"""Every clip, written as body intentions (core.py) from the technique in docs/animation/reference_notes.md.

Character space: the character faces -Y, its left is +X, Z up, metres (= tiles). Right-handed: weapons in the
right hand, bows in the left, shields on the left forearm. Feet are (x, y, ankle z, yaw, heel pitch, toe bend);
yaw + turns the toes toward the character's left. fk "hips"/"spine"/"chest" z + turns the body toward its left
(the right shoulder comes forward: the direction of a cut from the right).

Rules every melee clip follows (reference_notes.md section 0): hips turn before the shoulders (at least ~10 deg
of lag in the chamber, lined up at impact); the stepping foot lands ON the impact frame; the weapon arrives before
the body; the edge leads (cut plane built from one rotation axis, edge = travel direction); a short recovery ends
in the guard. Arcs are ~10-20% bigger than life for the top-down camera.
"""
import math

from mathutils import Quaternion, Vector  # noqa: F401

from lib import rig

from .core import Clip, key, rot_about, target

AZ = rig.ANKLE_Z


def N(*v):
    x = Vector(v)
    return tuple(x.normalized())


def perp(e, d):
    """e made perpendicular to d (normalised)."""
    d = Vector(d).normalized()
    e = Vector(e) - d * Vector(e).dot(d)
    return tuple(e.normalized())


# ------------------------------------------------------------------ feet
FEET_RELAX = {"L": (0.10, 0.0, AZ, 7, 0, 0), "R": (-0.10, 0.0, AZ, -7, 0, 0)}
# fighting stance: left foot leads, rear foot turned out ~40 deg, about shoulder width, knees soft
FEET_FIGHT = {"L": (0.11, -0.17, AZ, 14, 0, 0), "R": (-0.12, 0.20, AZ, -40, 0, 0)}
FEET_WIDE = {"L": (0.15, -0.20, AZ, 18, 0, 0), "R": (-0.16, 0.24, AZ, -45, 0, 0)}
# archer side-on: feet shoulder-width on a line toward the target, toes turned to the right
FEET_ARCHER = {"L": (0.03, -0.17, AZ, -70, 0, 0), "R": (-0.02, 0.19, AZ, -85, 0, 0)}
FIGHT_FK = {"hips": (0, 0, -18), "spine": (5, 0, -4), "chest": (2, 0, -4), "head": (-3, 0, 20), "loc": (0, 0.02, -0.05)}
RELAX_FK = {"chest": (-1, 0, 0), "loc": (0, 0, -0.005)}

# free arms by FK (pose convention): hanging relaxed, carried a little forward in a fighting stance
ARM_GUARD_L = {"upperarm_L": (-14, -10, 0), "forearm_L": (-42, 0, 0), "hand_L": (0, 0, 6)}
ARM_RELAX_L = {"upperarm_L": (2, -5, 0), "forearm_L": (-14, 0, 0), "hand_L": (0, 0, 4)}
ARM_RELAX_R = {"upperarm_R": (2, 5, 0), "forearm_R": (-14, 0, 0), "hand_R": (0, 0, -4)}

# empty-hand / off-hand targets use the socket's own axes: d = the index side of the fist ("thumb" direction for an
# open hand), e = where the fingers point (the hand's axis).
P_R = (-0.5, 0.35, -1.0)       # right elbow: down, back, out
P_L = (0.5, 0.35, -1.0)


# ------------------------------------------------------------------ stances
def _w(p, d, e=None, pole=P_R, via=None, lock=False, pole_lock=False):
    """Weapon-hand target: grip position and weapon direction; the roll is solved for the straightest wrist unless
    `lock` (then `e` is the true edge). pole_lock: keep the elbow where `pole` says (strikes)."""
    return target(p, N(*d), perp(e, d) if e is not None else None, pole, via, lock, pole_lock)


def _l(p, d, e=None, pole=P_L, lock=False):
    """Left-hand / off-hand target: d = the socket's -Y (index / thumb side, or a held item's point), the roll is
    solved for a straight wrist unless `lock` (then e = where the fingers point)."""
    return target(p, N(*d), perp(e, d) if e is not None else None, pole, lock=lock)


STANCES = {}


def _stance(name, gen, guard, carry, two=False, left_free=True, archer=False):
    for k in (guard, carry):          # rest poses may settle the weapon a little (core.solve "soft")
        for side in ("wR", "wL"):
            if k.get(side) is not None:
                k[side] = dict(k[side], soft=True)
    STANCES[name] = {"gen": gen, "guard": guard, "carry": carry, "two": two, "left_free": left_free,
                     "archer": archer}


def _base(feet, fkd, wR=None, wL=None, hands=None, two=False, **extra):
    k = {"fk": dict(fkd), "feet": dict(feet), "wR": wR, "wL": wL, "two": two, "hands": dict(hands or {})}
    k.update(extra)
    return k


SWORD_GUARD_W = _w((-0.13, -0.33, 1.12), (0.18, -0.55, 0.82), (0.0, -0.82, -0.55))
_stance("unarmed", None,
        _base(FEET_RELAX, {**RELAX_FK, **ARM_RELAX_L, **ARM_RELAX_R}, hands={"L": "relaxed", "R": "relaxed"}),
        _base(FEET_RELAX, {**ARM_RELAX_L, **ARM_RELAX_R}, hands={"L": "relaxed", "R": "relaxed"}))
_stance("dagger", "dagger",
        _base(FEET_FIGHT, {**FIGHT_FK, "spine": (8, 0, -4)},
              wR=_w((-0.12, -0.36, 1.02), (0.05, -0.92, 0.36), (0, 0, -1)),
              wL=_l((0.06, -0.30, 1.30), (-1, 0, 0), (0, -0.4, 0.9)), hands={"L": "open", "R": "grip_dagger"}),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=_w((-0.16, -0.30, 1.0), (0.05, -0.9, 0.3), (0, 0, -1)),
              hands={"L": "relaxed", "R": "grip_dagger"}))
_stance("sword", "scimitar",
        _base(FEET_FIGHT, {**FIGHT_FK, **ARM_GUARD_L}, wR=SWORD_GUARD_W,
              hands={"L": "relaxed", "R": "grip_sword"}),
        _base(FEET_RELAX, {**ARM_RELAX_L},
              wR=_w((-0.21, -0.25, 1.30), (-0.06, 0.55, 0.83), None, (-0.6, 0.4, -1)),
              hands={"L": "relaxed", "R": "grip_sword"}))
_stance("axe", "battleaxe",
        _base(FEET_FIGHT, {**FIGHT_FK, **ARM_GUARD_L},
              wR=_w((-0.25, -0.14, 1.32), (-0.08, 0.2, 0.97), (0, -1, 0), (-1, 0.3, -0.5)),
              hands={"L": "relaxed", "R": "grip_haft"}),
        _base(FEET_RELAX, {**ARM_RELAX_L},
              wR=_w((-0.21, -0.25, 1.30), (0.0, 0.6, 0.8), None, (-0.6, 0.4, -1)),
              hands={"L": "relaxed", "R": "grip_haft"}))
_stance("maul", "stone_maul",
        _base(FEET_WIDE, {**FIGHT_FK, "hips": (0, 0, -25)},
              wR=_w((-0.12, -0.28, 1.25), (-0.35, -0.15, 0.92), (0, -1, 0)), two=True,
              hands={"L": "grip_heavy", "R": "grip_heavy"}),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=_w((-0.18, -0.24, 1.24), (-0.05, 0.64, 0.77)),
              hands={"L": "relaxed", "R": "grip_heavy"}))
_stance("greatblade", "greatblade",
        _base(FEET_WIDE, {**FIGHT_FK, "hips": (0, 0, -22)},
              wR=_w((-0.07, -0.34, 1.12), (0.06, -0.72, 0.69), (0, -0.69, -0.72)), two=True,
              hands={"L": "grip_sword", "R": "grip_sword"}),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=_w((-0.20, -0.25, 1.28), (-0.06, 0.55, 0.83)),
              hands={"L": "relaxed", "R": "grip_sword"}))
LASH_DRAPE = [(55, 0, 0), (25, 0, 0), (-35, 0, 0), (-30, 0, 0), (-10, 0, 0), (-4, 0, 0)]
_stance("whip", "whip",
        _base(FEET_FIGHT, {**FIGHT_FK, **ARM_GUARD_L},
              wR=_w((-0.20, -0.32, 1.0), (0.0, -0.75, -0.45), (0, -0.45, 0.75)),
              hands={"L": "relaxed", "R": "grip_whip"},
              lash=LASH_DRAPE),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=_w((-0.22, -0.10, 0.95), (0.0, -0.4, -0.9), (0, -0.9, 0.4)),
              hands={"L": "relaxed", "R": "grip_whip"}, lash=[(30, 0, 0), (10, 0, 0), (-20, 0, 0), (-15, 0, 0),
                                                             (-5, 0, 0), (0, 0, 0)]))
CLAW_R = _w((-0.11, -0.25, 1.47), (0, 0, 1), (0, -1, 0), (-0.4, 0.2, -1))
CLAW_L = _l((0.09, -0.38, 1.44), (0, 0, 1), (0, -1, 0), (0.4, 0.2, -1))
_stance("claws", "claws",
        _base(FEET_FIGHT, {**FIGHT_FK, "spine": (8, 0, -6), "head": (6, 0, 20)}, wR=CLAW_R, wL=CLAW_L,
              hands={"L": "fist", "R": "fist"}),
        _base(FEET_RELAX, {**ARM_RELAX_L, **ARM_RELAX_R}, hands={"L": "fist", "R": "fist"}))
BOW_LOW = _l((0.12, -0.24, 0.98), (-0.25, -0.75, -0.45), (0.55, 0.15, -0.8))
_stance("bow", "shortbow",
        _base(FEET_RELAX, {**RELAX_FK, **ARM_RELAX_R}, wL=BOW_LOW, hands={"L": "grip_bow", "R": "relaxed"}),
        _base(FEET_RELAX, {**ARM_RELAX_R}, wL=_l((0.22, -0.27, 1.13), (0, -1, -0.15)),
              hands={"L": "grip_bow", "R": "relaxed"}), left_free=False)
_stance("longbow", "longbow",
        _base(FEET_RELAX, {**RELAX_FK, **ARM_RELAX_R}, wL=BOW_LOW, hands={"L": "grip_bow", "R": "relaxed"}),
        _base(FEET_RELAX, {**ARM_RELAX_R}, wL=_l((0.22, -0.27, 1.15), (0, -1, -0.15)),
              hands={"L": "grip_bow", "R": "relaxed"}), left_free=False)
_stance("xbow", "crossbow",
        _base(FEET_RELAX, RELAX_FK, wR=_w((-0.16, -0.20, 1.02), (0.05, -1, -0.05), (0, 0, -1)), two=True,
              hands={"L": "grip_xbow", "R": "trigger"}),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=_w((-0.22, -0.10, 0.96), (0.0, -0.45, -0.89)),
              hands={"L": "relaxed", "R": "trigger"}), left_free=True)
_stance("ballista", "heavy_ballista",
        _base(FEET_WIDE, {**FIGHT_FK, "hips": (0, 0, -10)},
              wR=_w((-0.12, -0.22, 1.12), (0.3, -0.95, 0.0), (0, 0, -1)), two=True,
              hands={"L": "grip_xbow", "R": "trigger"}),
        _base(FEET_RELAX, {}, wR=_w((-0.14, -0.20, 1.12), (0.55, -0.83, 0.0), (0, 0, -1)), two=True,
              hands={"L": "grip_xbow", "R": "trigger"}), left_free=False)
_stance("knives", "throwing_knives",
        _base(FEET_FIGHT, {**FIGHT_FK, **ARM_GUARD_L},
              wR=_w((-0.20, -0.22, 1.06), (0.0, -0.6, 0.8), (0, -0.8, -0.6)),
              hands={"L": "relaxed", "R": "pinch"}),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=_w((-0.22, -0.12, 0.95), (0.0, -0.3, -0.95), (0, -0.95, 0.3)),
              hands={"L": "relaxed", "R": "pinch"}))
_stance("javelin", "javelins",
        _base(FEET_FIGHT, FIGHT_FK, wR=_w((-0.24, 0.10, 1.64), (0.05, -1, 0.12), None, (-0.6, -0.4, 0.2)),
              wL=_l((0.16, -0.30, 1.30), (-1, 0, 0), (0, -1, 0.3)), hands={"L": "open", "R": "grip_javelin"}),
        _base(FEET_RELAX, {**ARM_RELAX_L},
              wR=_w((-0.24, -0.06, 0.86), (0.0, -0.5, 0.87), None, (-0.5, 0.3, -1)),
              hands={"L": "relaxed", "R": "grip_javelin"}))
STAFF_UP = _w((-0.23, -0.27, 1.15), (0.0, -0.10, 1.0), None, (-0.5, 0.6, -0.8))
_stance("staff", "staff",
        _base(FEET_RELAX, {**RELAX_FK, **ARM_RELAX_L}, wR=STAFF_UP, hands={"L": "relaxed", "R": "grip_staff"}),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=STAFF_UP, hands={"L": "relaxed", "R": "grip_staff"}))
_stance("staff2h", "eruption_staff",
        _base(FEET_FIGHT, FIGHT_FK, wR=_w((-0.14, -0.16, 1.0), (0.32, -0.72, 0.62), (0, -0.62, -0.72)), two=True,
              hands={"L": "grip_staff", "R": "grip_staff"}),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=STAFF_UP, hands={"L": "relaxed", "R": "grip_staff"}))
_stance("wand", "wand",
        _base(FEET_RELAX, {**RELAX_FK, **ARM_RELAX_L}, wR=_w((-0.17, -0.34, 1.12), (0.05, -0.95, 0.3), (0, 0, -1)),
              hands={"L": "relaxed", "R": "pen"}),
        _base(FEET_RELAX, {**ARM_RELAX_L}, wR=_w((-0.21, -0.06, 0.88), (0, -0.5, -0.86), (0, -0.86, 0.5)),
              hands={"L": "relaxed", "R": "pen"}))

# Off-hand overlays (left arm only): the client lays these over whatever the body is doing.
SHIELD_GUARD = _l((-0.02, -0.33, 1.24), (0, 0, 1), (-1, -0.25, 0), (0.8, 0.2, -0.6))
SHIELD_CARRY = _l((0.02, -0.29, 1.12), (0, 0, 1), (-1, -0.1, -0.15), (0.8, 0.2, -0.6))
OVERLAYS = {
    "shield_guard": (SHIELD_GUARD, "grip_xbow"),
    "shield_carry": (SHIELD_CARRY, "grip_xbow"),
    "defender_guard": (_l((0.16, -0.36, 1.12), (-0.1, -0.7, 0.7), (0, -0.7, -0.7)), "grip_sword"),
    "defender_carry": (_l((0.21, -0.12, 0.92), (0, -0.8, -0.6), (0, -0.6, 0.8)), "grip_sword"),
    "tome_carry": (_l((0.21, -0.03, 0.96), (0, -1, 0), (0, 0, -1)), "support"),
    "tome_open": (_l((0.10, -0.34, 1.24), (1, 0, 0), (-0.3, -0.95, 0.1), (0.7, 0.4, -0.7)), "support"),
}


# ------------------------------------------------------------------ locomotion (procedural, with planted feet)
def _gait(st, kind):
    """Walk / run cycle for a stance. The planted contact (heel at strike, then the whole foot, then the ball as the
    heel rises) moves backward at exactly the travel speed, so it stays put on the ground while the character moves
    cycle_tiles per cycle; the swing foot lifts and arcs forward."""
    from .fk import ankle_for
    S = STANCES[st]
    carry = S["carry"]
    length = 1.0 if kind == "walk" else 0.8
    tiles = CYCLE_TILES[kind]
    duty = 0.62 if kind == "walk" else 0.38
    speed = tiles / length
    exc = speed * length * duty                       # contact travel during stance
    front = -exc * 0.5
    back = exc * 0.5
    lift = 0.09 if kind == "walk" else 0.20
    n = 20
    keys = []
    for i in range(n + 1):
        ph = i / n
        k = key(carry)
        feet = {}
        for s, off in (("L", 0.0), ("R", 0.5)):
            x0 = carry["feet"][s][0] * (0.8 if kind == "run" else 1.0)
            yaw = carry["feet"][s][3] * 0.5
            p = (ph + off) % 1.0
            sx = 1.0 if s == "L" else -1.0
            if p < duty:                                 # stance
                f = p / duty
                cy = front + (back - front) * f          # ground contact, moving with the ground
                if f < 0.12 and kind == "walk":          # heel strike, the toes coming down
                    pitch = -12 * (1 - f / 0.12)
                    a = ankle_for((x0, cy + rig.HEEL_Y, 0.0), "heel", yaw, pitch, s)
                    toe = 0.0
                elif f > 0.55:                           # the heel rises, rolling over the ball
                    g = (f - 0.55) / 0.45
                    pitch = 40 * g ** 1.3
                    toe = 34 * g ** 1.3
                    a = ankle_for((x0 + 0.006 * sx, cy + rig.BALL_Y, 0.022), "ball", yaw, pitch, s)
                else:
                    pitch, toe = 0.0, 0.0
                    a = Vector((x0, cy, AZ))
                feet[s] = (a.x, a.y, a.z, yaw, pitch, toe)
            else:                                        # swing
                f = (p - duty) / (1 - duty)
                cy = back + (front - back) * (0.5 - 0.5 * math.cos(math.pi * f))
                pitch = (40 * (1 - f) ** 2 - 12 * f ** 2) if kind == "walk" else 40 * (1 - f) ** 2
                toe = 20 * (1 - f) ** 2
                a = Vector((x0, cy, AZ + 0.14 * max(0.0, math.sin(math.radians(pitch)))
                            + lift * math.sin(math.pi * f) ** 0.8))
                feet[s] = (a.x, a.y, a.z, yaw, pitch, toe)
        k["feet"] = feet
        # hips: lowest at foot contact, highest mid-stance; the pelvis turns with the leading leg; the spine counters
        stride_phase = math.cos(2 * math.pi * ph)
        bob = (-0.04 if kind == "walk" else -0.08) + (0.022 if kind == "walk" else 0.05) * abs(math.sin(2 * math.pi * ph))
        twist = -(5 if kind == "walk" else 8) * stride_phase
        lean = 3 if kind == "walk" else 11
        fkd = dict(carry["fk"])
        fkd.update({"hips": (lean * 0.4, 0, twist), "spine": (lean * 0.6, 0, -twist * 0.8), "chest": (0, 0, -twist * 0.5),
                    "head": (-lean * 0.7, 0, 0), "loc": (0, 0, bob)})
        sw = (22 if kind == "walk" else 40) * stride_phase
        if carry.get("wL") is None and S["left_free"]:
            fkd["upperarm_L"] = (sw, -5, 0)
            fkd["forearm_L"] = (-18 if kind == "walk" else -80, 0, 0)
        if carry.get("wR") is None and not carry.get("two"):
            fkd["upperarm_R"] = (-sw, 5, 0)
            fkd["forearm_R"] = (-18 if kind == "walk" else -80, 0, 0)
        k["fk"] = fkd
        for side in ("wR", "wL"):
            t = carry.get(side)
            if t is not None:
                tt = dict(t)
                tt["p"] = (t["p"][0], t["p"][1], t["p"][2] + bob + 0.03)
                k[side] = tt
        keys.append((ph * length, k, "linear"))
    return Clip("%s_%s" % (kind, st), length, keys, loop=True, weapon=S["gen"])


CYCLE_TILES = {"walk": 1.4, "run": 2.6}


def _idle(st):
    S = STANCES[st]
    g = S["guard"]
    a = key(g, fk={**g["fk"], "chest": tuple(c + d for c, d in zip(g["fk"].get("chest", (0, 0, 0)), (-1.5, 0, 0))),
                   "loc": tuple(c + d for c, d in zip(g["fk"].get("loc", (0, 0, 0)), (0.004, 0, 0.004)))})
    b = key(g, fk={**g["fk"], "chest": tuple(c + d for c, d in zip(g["fk"].get("chest", (0, 0, 0)), (1.0, 0, 0))),
                   "loc": tuple(c + d for c, d in zip(g["fk"].get("loc", (0, 0, 0)), (-0.004, 0, -0.004)))})
    return Clip("idle_%s" % st, 2.4, [(0.0, b, "inout"), (1.2, a, "inout"), (2.4, b, "inout")], loop=True,
                weapon=S["gen"])


def _overlay_clip(name):
    t, hand = OVERLAYS[name]
    base = key(STANCES["unarmed"]["guard"], wL=t, hands={"L": hand})
    return Clip(name, 0.5, [(0.0, base, "linear"), (0.5, base, "linear")], loop=True, uses=["left_arm"])


# ------------------------------------------------------------------ general
def general():
    g = STANCES["unarmed"]["guard"]
    s = key(g)
    eat_hand = _l((0.04, -0.12, 1.58), (-1, 0, 0.2), (-0.2, 0.2, 0.95), (0.6, -0.3, -1))
    drink_hand = _l((0.03, -0.12, 1.62), (-0.3, -0.2, 0.93), (-0.5, -0.6, -0.4), (0.6, -0.3, -1))
    block = key(g, feet={"L": (0.11, -0.22, AZ, 14, 0, 0), "R": (-0.11, 0.17, AZ, -35, 0, 0)},
                fk={**g["fk"], "spine": (6, 0, 4), "loc": (0, -0.02, -0.05)}, wL=SHIELD_GUARD,
                hands={"L": "grip_xbow"})
    block_hi = key(block, wL=_l((0.0, -0.38, 1.36), (0, 0, 1), (-1, -0.45, 0.1), (0.8, 0.2, -0.5)))
    death_a = {"thigh_L": (-22, 0, 0), "shin_L": (42, 0, 0), "thigh_R": (-18, 0, 0), "shin_R": (38, 0, 0),
               "spine": (16, 0, 0), "head": (12, 0, 0), "upperarm_L": (10, -10, 0), "upperarm_R": (10, 10, 0),
               "loc": (0, 0, -0.12)}
    death_b = {"root": (-86, 0, 0), "thigh_L": (-14, -4, 0), "shin_L": (20, 0, 0), "thigh_R": (-6, 6, 0),
               "shin_R": (14, 0, 0), "spine": (-6, 0, 0), "head": (-10, 0, 10), "upperarm_L": (-30, -70, 0),
               "forearm_L": (-20, 0, 0), "upperarm_R": (-20, 66, 0), "forearm_R": (-30, 0, 0), "loc": (0, 0, -0.04)}
    death_c = {**death_b, "root": (-90, 0, 0), "head": (-14, 0, 12)}
    dk = lambda fkd: key(g, fk=fkd, feet=None, hands={"L": "relaxed", "R": "relaxed"})
    crouch = key(g, feet={"L": (0.12, -0.06, AZ, 10, 0, 0), "R": (-0.12, 0.10, AZ, -10, 0, 0)},
                 fk={"spine": (30, 0, 0), "head": (-22, 0, 0), "upperarm_L": (-20, -10, 0),
                     "upperarm_R": (-20, 10, 0), "loc": (0, 0.06, -0.36)})
    spread = key(g, fk={"upperarm_L": (-20, -55, 0), "forearm_L": (-20, 0, 0), "upperarm_R": (-20, 55, 0),
                        "forearm_R": (-20, 0, 0), "head": (-10, 0, 0), "chest": (-6, 0, 0)}, hands={"L": "open", "R": "open"})
    pray = key(g, fk={"upperarm_L": (-34, 26, 0), "forearm_L": (-86, 0, 0), "upperarm_R": (-34, -26, 0),
                      "forearm_R": (-86, 0, 0), "head": (16, 0, 0), "spine": (4, 0, 0)},
               hands={"L": "open", "R": "open"})
    react = key(g, fk={**g["fk"], "spine": (-10, 0, 0), "chest": (-6, 0, 0), "head": (-12, 0, 0), "loc": (0, 0.04, -0.01)})
    return [
        Clip("eat", 0.9, [(0.0, s, "inout"), (0.3, key(g, wL=eat_hand, hands={"L": "grasp"}, fk={**g["fk"], "head": (8, 0, 0)}), "out"),
                          (0.45, key(g, wL=eat_hand, hands={"L": "grasp"}, fk={**g["fk"], "head": (16, 0, 0)}), "inout"),
                          (0.6, key(g, wL=eat_hand, hands={"L": "grasp"}, fk={**g["fk"], "head": (6, 0, 0)}), "inout"),
                          (0.9, s, "inout")], impact=0.45, uses=["left_arm"]),
        Clip("drink", 0.9, [(0.0, s, "inout"), (0.3, key(g, wL=drink_hand, hands={"L": "grasp"}, fk={**g["fk"], "head": (-20, 0, 0)}), "out"),
                            (0.6, key(g, wL=drink_hand, hands={"L": "grasp"}, fk={**g["fk"], "head": (-24, 0, 0)}), "inout"),
                            (0.9, s, "inout")], impact=0.45, uses=["left_arm"]),
        # shield block: meet the blow (move toward it, angled so it glances), weight forward, small step in
        Clip("block", 0.6, [(0.0, key(g, wL=SHIELD_GUARD, hands={"L": "grip_xbow"}), "inout"), (0.15, block_hi, "out"),
                            (0.32, block, "inout"), (0.6, key(g, wL=SHIELD_GUARD, hands={"L": "grip_xbow"}), "inout")],
             impact=0.15, uses=["left_arm"]),
        Clip("hit_react", 0.45, [(0.0, s, "inout"), (0.1, react, "out"), (0.45, s, "inout")]),
        Clip("death", 1.3, [(0.0, dk({}), "inout"), (0.25, dk(death_a), "out"), (1.0, dk(death_b), "in"),
                            (1.15, dk(death_c), "out"), (1.3, dk(death_b), "inout")]),
        Clip("spawn", 0.9, [(0.0, crouch, "const"), (0.45, spread, "out"), (0.9, s, "inout")]),
        Clip("pray_toggle", 0.5, [(0.0, s, "inout"), (0.2, pray, "out"), (0.32, pray, "inout"), (0.5, s, "inout")]),
    ]


def locomotion():
    out = []
    for st in STANCES:
        out += [_idle(st), _gait(st, "walk"), _gait(st, "run")]
    out += [_overlay_clip(n) for n in OVERLAYS]
    return out


# ------------------------------------------------------------------ settling rest poses
def _settle(st):
    """Rest poses (guard, carry): try the weapon up to ~12 deg off its authored angle and the hand up to ~5 cm off
    its authored place, keep what is easiest on both wrists and keeps the second hand on its grip, as a person
    settles a weapon they are holding still. Solved once per stance and written back into the stance."""
    from . import core, fk
    from .grips import GRIPS
    S = STANCES[st]
    for which in ("guard", "carry"):
        k = S[which]
        held = "wR" if S["gen"] is None or GRIPS[S["gen"]]["socket"] == "socket_weapon" else "wL"
        t0 = k.get(held)
        if t0 is None:
            continue
        best = None
        for ax, ang in ((None, 0.0), ((1, 0, 0), 12.0), ((1, 0, 0), -12.0), ((0, 0, 1), 12.0), ((0, 0, 1), -12.0),
                        ((0, 1, 0), 14.0), ((0, 1, 0), -14.0), ((1, 0, 0), 22.0), ((0, 0, 1), -22.0)):
            for dp in ((0, 0, 0), (0, -0.04, 0.05), (0, 0.04, -0.05), (0.04, 0, 0), (-0.04, 0, 0), (0, -0.06, 0)):
                t = dict(t0)
                if ax is not None:
                    t["d"] = tuple(Quaternion(Vector(ax), math.radians(ang)) @ Vector(t0["d"]))
                    t["e"] = None
                t["p"] = tuple(Vector(t0["p"]) + Vector(dp))
                k2 = dict(k)
                k2[held] = t
                c = Clip("settle", 0.0, [(0.0, k2, "linear")], weapon=S["gen"])
                ps = fk.Posed(c.frames()[0])
                cost = 0.0
                for sd in ("L", "R"):
                    ja = fk.joint_angles(ps, sd)
                    cost += max(0.0, abs(ja["wrist_flex"]) - 12) ** 2 + 3 * max(0.0, abs(ja["wrist_dev"]) - 8) ** 2
                    cost += 5 * max(0.0, ja["elbow"] - 140) ** 2
                g = GRIPS.get(S["gen"]) if S["gen"] else None
                if g and "second" in g and k.get("two"):
                    o, q = core.weapon_frame(ps, S["gen"])
                    off = (ps.P["socket_offhand"] - (o + q @ Vector(g["second"]["pos"]))).length
                    cost += (off * 100) ** 2 * 20
                cost += 0.5 * (ang * ang) ** 0.5 + 200 * Vector(dp).length
                if best is None or cost < best[0]:
                    best = (cost, t)
        k[held] = dict(best[1], soft=False)


def settle_all():
    for st in STANCES:
        _settle(st)
