"""Attacks, specials, blocks and casts (PROPORTIONS_AND_WEAPON_ANIMATION.md section 5; reference_notes.md).

Each melee cut is built from ONE rotation axis (the cut plane's normal): the blade direction is the guard direction
turned about that axis, and the true edge is the axis crossed with the blade, which is the direction the blade
travels, so the edge leads by construction. The hand moves on a straight line (or an arc through "via") in front of
the body. Hips turn first, shoulders follow, the stepping foot lands on the impact frame.
"""
import math

from mathutils import Quaternion, Vector

from lib import rig

from .core import Clip, key
from .library import (AZ, FEET_ARCHER, FEET_FIGHT, N, OVERLAYS, P_L, P_R, STANCES, _l, _w, perp)


def _rot(v, axis, deg):
    return tuple(Quaternion(Vector(axis).normalized(), math.radians(deg)) @ Vector(v))


def cut(p, axis, base, deg, pole=P_R, via=None, pole_lock=False):
    """Weapon target in a cut plane: blade = base turned `deg` about `axis`; true edge = axis x blade (travel, the
    preferred edge). p: a position, SH(offset from the shoulder) or REACH(direction, fraction of full reach)."""
    d = Vector(_rot(base, axis, deg)).normalized()
    e = Vector(axis).normalized().cross(d)
    return _rel(_w(_p0(p), tuple(d), tuple(e), pole, via, pole_lock=pole_lock), p)


class SH(tuple):
    """Hand position as an offset from the shoulder (resolved per key from the body pose)."""


class REACH(tuple):
    """Hand position: arm extended toward a direction from the shoulder: REACH((dx, dy, dz), fraction)."""

    def __new__(cls, d, frac):
        return super().__new__(cls, (tuple(d), frac))


def _p0(p):
    return (0.0, 0.0, 0.0) if isinstance(p, (SH, REACH)) else p


def _rel(t, p):
    if isinstance(p, SH):
        t["sh"] = tuple(p)
    elif isinstance(p, REACH):
        t["reach"] = (tuple(p[0]), p[1])
    return t


def wp(p, d, e=None, pole=P_R, lock=False):
    """_w with shoulder-relative positions allowed."""
    return _rel(_w(_p0(p), d, e, pole, lock=lock), p)


def body(g, hips=None, spine=None, chest=None, head=None, loc=None, **extra):
    f = dict(g["fk"])
    for name, v in (("hips", hips), ("spine", spine), ("chest", chest), ("head", head), ("loc", loc)):
        if v is not None:
            f[name] = v
    f.update(extra)
    return f


def feet(g, **sides):
    out = dict(g["feet"])
    out.update(sides)
    return out


def G(st):
    return STANCES[st]["guard"]


def gen(st):
    return STANCES[st]["gen"]


def pivot(g, side, dyaw=0.0, pitch=0.0, toe=None):
    """A foot turning on the ball of the foot (the ball stays where the guard put it), heel lifted `pitch`."""
    from .fk import ankle_for, BALL_OFF
    x, y, z, yaw, _, _ = g["feet"][side]
    off = Vector((BALL_OFF.x * (1 if side == "L" else -1), BALL_OFF.y, BALL_OFF.z))
    ball = Vector((x, y, z)) + Quaternion((0, 0, 1), math.radians(yaw)) @ off
    a = ankle_for(ball, "ball", yaw + dyaw, pitch, side)
    return (a.x, a.y, a.z, yaw + dyaw, pitch, pitch * 0.8 if toe is None else toe)


def retime(keys, t0, scale, shift):
    """Keys after t0 stretched by `scale` and moved by `shift`."""
    out = []
    for t, k, e in keys:
        out.append((t if t <= t0 else t0 + (t - t0) * scale + shift, k, e))
    return out


def jumped(k, feet_fwd, up=0.20):
    """An airborne copy of a key: hips raised, both feet tucked and moving forward."""
    out = key(k, fk={**k["fk"], "loc": (k["fk"].get("loc", (0, 0, 0))[0], k["fk"].get("loc", (0, 0, 0))[1] - feet_fwd * 0.5,
                                        up)})
    f = {}
    for s, (x, y, z, yaw, p, t) in k["feet"].items():
        f[s] = (x, y - feet_fwd * 0.5, AZ + up + 0.02 + (0.04 if s == "R" else 0.0), yaw, 8 if s == "R" else -6, 6)
    out["feet"] = f
    out["lift"] = {}
    return out


def landed(k, fwd):
    """A key moved forward by `fwd` (both feet and hips): where a leap comes down."""
    out = key(k, fk={**k["fk"], "loc": (k["fk"]["loc"][0], k["fk"]["loc"][1] - fwd, k["fk"]["loc"][2] - 0.04)})
    out["feet"] = {s: (x, y - fwd, z, yaw, p, t) for s, (x, y, z, yaw, p, t) in k["feet"].items()}
    out["lift"] = {}
    for side in ("wR", "wL"):
        t = out.get(side)
        if t and "p" in t and "reach" not in t and "sh" not in t:
            out[side] = dict(t, p=(t["p"][0], t["p"][1] - fwd, t["p"][2]))
    return out


# ================================================================== one-handed sword
SLASH_AXIS = N(1, 0, 1)          # descending diagonal cut, upper right -> lower left
FWD = (0, -1, 0)


def attack_slash(st="sword", name="attack_slash_sword", big=False, hit_dir=(0.60, -0.66, -0.46)):
    """Diagonal descending cut (Zornhau-like) with a passing step: chamber by the right ear with the point back,
    hips turn, the hand drives forward and the blade follows over it, the edge leading on one diagonal plane; at
    impact the arm is extended toward the target (forward-down-left), so the edge, which runs with the forearm,
    leads the cut; through to low left; recover to the guard."""
    g = G(st)
    k = 1.2 if big else 1.0
    L, R = g["feet"]["L"], g["feet"]["R"]
    chamber = key(g, wR=cut(SH((-0.10, 0.10, 0.20)), SLASH_AXIS, FWD, -125 * k, (-0.9, 0.3, 0.3)),
                  fk=body(g, hips=(0, 0, -32 * k), spine=(2, 0, -12), chest=(-2, 0, -10), head=(0, 0, 42),
                          loc=(0, 0.05, -0.04)), hands={"R": "grip_sword"})
    drive = key(g, wR=cut(REACH((0.34, -0.86, -0.30), 0.95), SLASH_AXIS, FWD, -40, (-0.7, 0.2, 0.3)),
                fk=body(g, hips=(2, 0, 6), spine=(4, 0, -6), chest=(2, 0, -6), head=(0, 0, 16),
                        loc=(0, -0.05, -0.07)))
    hit = key(g, wR=cut(REACH(hit_dir, 0.98), SLASH_AXIS, FWD, 6, (-0.6, 0.3, 0.2)),
              fk=body(g, hips=(4, 0, 20), spine=(5, 0, 8), chest=(2, 0, 6), head=(-4, 0, -8),
                      loc=(0, -0.11, -0.10)),
              feet=feet(g, R=(-0.10, -0.33, AZ, 5, 0, 0), L=(L[0], L[1], AZ, L[3], 14, 10)), lift={"R": 0.07},
              hands={"R": "grip_sword"})
    through = key(hit, wR=cut(REACH((0.62, -0.48, -0.62), 0.92), SLASH_AXIS, FWD, 85, (-0.3, 0.4, 0.3)), lift={},
                  fk=body(g, hips=(5, 0, 26), spine=(9, 0, 12), chest=(3, 0, 8), head=(-6, 0, -12),
                          loc=(0, -0.11, -0.11)))
    back = key(g, feet=feet(g, R=(R[0], R[1] - 0.06, AZ, R[3], 0, 0)))
    keys = [(0.0, g, "inout"), (0.20, chamber, "out"), (0.31, drive, "in"), (0.36, hit, "linear"),
            (0.48, through, "out"), (0.80, back, "inout")]
    return Clip(name, 0.80, keys, impact=0.36, weapon=gen(st), step=True)


def attack_stab(st="sword", name="attack_stab_sword", quick=False):
    """Thrust: pull back, then lunge: the point leads in a straight line, the arm fully extended at impact, the
    front foot lands with it and the rear leg straightens."""
    g = G(st)
    L = g["feet"]["L"]
    t = 0.8 if quick else 1.0
    point = N(0.04, -1, 0.06)
    pull = key(g, wR=wp(SH((-0.05, -0.02, -0.27)), point, (0, 0, -1), (-0.6, 0.6, -0.6)),
               fk=body(g, hips=(0, 0, -26), spine=(2, 0, -10), chest=(0, 0, -6), head=(0, 0, 36),
                       loc=(0, 0.06, -0.06)))
    hit = key(g, wR=wp(REACH((0.12, -0.97, -0.10), 1.0), point, (0, 0, -1), (-0.4, 0.2, -1)),
              fk=body(g, hips=(6, 0, 16), spine=(8, 0, 8), chest=(4, 0, 6), head=(-6, 0, -6),
                      loc=(0, -0.15, -0.12)),
              feet=feet(g, L=(L[0], L[1] - 0.24, AZ, L[3], 0, 0)), lift={"L": 0.06})
    keys = [(0.0, g, "inout"), (0.18 * t, pull, "out"), (0.34 * t, hit, "linear"), (0.46 * t, hit, "inout"),
            (0.70 * t, g, "inout")]
    return Clip(name, 0.70 * t, keys, impact=0.34 * t, weapon=gen(st), step=True)


def spec_dagger():
    """Double hit: two quick thrusts, the second following through from the first's retraction."""
    st = "dagger"
    g = G(st)
    L = g["feet"]["L"]
    point = N(0.04, -1, 0.1)
    pull = key(g, wR=_w((-0.14, 0.02, 1.02), point, (0, 0, -1)),
               fk=body(g, hips=(0, 0, -24), spine=(4, 0, -8), head=(0, 0, 34), loc=(0, 0.05, -0.07)))
    hit1 = key(g, wR=_w((-0.06, -0.62, 1.12), point, (0, 0, -1)),
               fk=body(g, hips=(8, 0, 14), spine=(12, 0, 6), head=(-4, 0, -4), loc=(0, -0.12, -0.11)),
               feet=feet(g, L=(L[0], L[1] - 0.18, AZ, L[3], 0, 0)), lift={"L": 0.05})
    half = key(hit1, wR=_w((-0.10, -0.30, 1.04), point, (0, 0, -1)),
               fk=body(g, hips=(4, 0, -6), spine=(8, 0, -4), head=(0, 0, 14), loc=(0, -0.08, -0.10)))
    hit2 = key(hit1, wR=_w((-0.02, -0.74, 1.24), N(0.02, -1, 0.14), (0, 0, -1)),
               fk=body(g, hips=(12, 0, 22), spine=(14, 0, 10), head=(-6, 0, -10), loc=(0, -0.18, -0.13)),
               feet=feet(g, L=(L[0], L[1] - 0.28, AZ, L[3], 0, 0)), lift={"L": 0.04})
    keys = [(0.0, g, "inout"), (0.14, pull, "out"), (0.30, hit1, "linear"), (0.42, half, "inout"),
            (0.55, hit2, "linear"), (0.68, hit2, "inout"), (0.95, g, "inout")]
    return Clip("spec_dagger", 0.95, keys, impact=0.30, extra_impacts=[0.55], weapon="dagger", step=True)


def spec_scimitar():
    """Power draw-cut: a deeper coil, a passing step and a full diagonal cut with the hand pulling back along the
    blade at the end (the reason for the curve), held at impact."""
    c = attack_slash("sword", "spec_scimitar", big=True)
    keys = retime(c.keys, 0.0, 1.15, 0.04)
    keys = [(t, k, e) for t, k, e in keys]
    keys[-1] = (0.98, keys[-1][1], "inout")
    imp = round(c.impact * 1.15 + 0.04, 4)
    hold = [(t, k, e) for t, k, e in keys if abs(t - imp) < 1e-3][0][1]
    keys.insert(4, (imp + 0.06, hold, "inout"))
    keys = sorted(keys, key=lambda x: x[0])
    return Clip("spec_scimitar", 0.98, keys, impact=imp, weapon="scimitar", step=True)


def spec_longsword():
    """Leaping cut: chamber, a short jump forward, the cut lands as the feet do."""
    c = attack_slash("sword", "spec_longsword", big=True)
    ch, drive, hit, through, back = c.keys[1][1], c.keys[2][1], c.keys[3][1], c.keys[4][1], c.keys[5][1]
    air = jumped(ch, 0.56)
    keys = [(0.0, c.keys[0][1], "inout"), (0.24, ch, "out"), (0.38, air, "out"), (0.45, landed(drive, 0.28), "in"),
            (0.50, landed(hit, 0.28), "linear"), (0.62, landed(through, 0.28), "out"), (1.0, back, "inout")]
    return Clip("spec_longsword", 1.0, keys, impact=0.5, weapon="longsword", step=True)


def spec_void_blade():
    """Void lunge: a deep coil and a long lunge, point first, held at full extension."""
    c = attack_stab("sword", "spec_void_blade")
    g, pull, hit = c.keys[0][1], c.keys[1][1], c.keys[2][1]
    coil = key(pull, fk={**pull["fk"], "hips": (0, 0, -40), "spine": (-2, 0, -14), "head": (0, 0, 50),
                         "loc": (0, 0.10, -0.12)})
    L = g["feet"]["L"]
    deep = key(hit, fk={**hit["fk"], "loc": (0, -0.24, -0.18)},
               feet={**hit["feet"], "L": (L[0], L[1] - 0.40, AZ, L[3], 0, 0)}, lift={"L": 0.08})
    keys = [(0.0, g, "inout"), (0.30, coil, "out"), (0.48, deep, "linear"), (0.62, deep, "inout"), (0.95, g, "inout")]
    return Clip("spec_void_blade", 0.95, keys, impact=0.48, weapon="void_blade", step=True)


# ================================================================== axe / hammer (chop)
CHOP_AXIS = N(1, 0, 0.3)


def attack_crush(name="attack_crush", windup=0.24, impact=0.42, length=0.85, big=False, pre=None):
    """Chop: head raised high beside the head, elbow up; the hand pulls down first and the head follows over it,
    the bit / face leading on a near-vertical line; at impact the arm is extended forward-down, weight dropped into
    the bent front leg; follow through down."""
    st = "axe"
    g = G(st)
    L = g["feet"]["L"]
    k = 1.15 if big else 1.0
    up = key(g, wR=cut(SH((-0.06, 0.08, 0.30)), CHOP_AXIS, FWD, -150 * k, (-1.0, 0.3, 0.8)),
             fk=body(g, hips=(-4, 0, -26), spine=(-6, 0, -10), chest=(-4, 0, -8), head=(-4, 0, 36),
                     loc=(0, 0.05, -0.02)))
    pull = key(g, wR=cut(REACH((0.08, -0.90, -0.10), 0.86), CHOP_AXIS, FWD, -55, (-0.5, 0.5, 0.6)),
               fk=body(g, hips=(4, 0, 8), spine=(6, 0, 2), chest=(3, 0, 0), head=(-6, 0, 10),
                       loc=(0, -0.06, -0.08)))
    hit = key(g, wR=cut(REACH((0.12, -0.80, -0.58), 0.97), CHOP_AXIS, FWD, 12, (-0.5, 0.6, 0.4)),
              fk=body(g, hips=(6, 0, 16), spine=(12, 0, 8), chest=(5, 0, 4), head=(-10, 0, -6),
                      loc=(0, -0.10, -0.14)),
              feet=feet(g, L=(L[0], L[1] - 0.16, AZ, L[3], 0, 0)), lift={"L": 0.05})
    follow = key(hit, wR=cut(REACH((0.12, -0.62, -0.78), 0.92), CHOP_AXIS, FWD, 38, (-0.4, 0.6, 0.3)), lift={},
                 fk=body(g, hips=(8, 0, 18), spine=(18, 0, 10), chest=(6, 0, 4), head=(-12, 0, -6),
                         loc=(0, -0.11, -0.16)))
    keys = [(0.0, g, "inout")]
    off = 0.0
    if pre:
        keys += pre
        off = pre[-1][0]
    lift = key(g, wR=cut(REACH((0.0, -0.90, 0.10), 0.80), CHOP_AXIS, FWD, -60, (-0.6, 0.4, 0.2)),
               fk=body(g, hips=(4, 0, 6), spine=(6, 0, 2), loc=(0, -0.06, -0.08)))
    keys += [(off + windup, up, "out"), (off + impact - 0.06, pull, "in"), (off + impact, hit, "linear"),
             (off + impact + 0.14, follow, "out"), (off + impact + 0.27, lift, "inout"), (off + length, g, "inout")]
    return Clip(name, off + length, keys, impact=off + impact, weapon="battleaxe", step=True)


def spec_battleaxe():
    """A roar (weapon high, free arm out), then a full chop."""
    g = G("axe")
    roar = key(g, wR=cut(SH((-0.10, 0.02, 0.32)), CHOP_AXIS, FWD, -110, (-1, 0.2, 0.4)),
               wL=_l((0.36, -0.10, 1.66), (0, -1, 0), None, (1, 0.3, -0.2)),
               fk=body(g, hips=(0, 0, -6), spine=(-10, 0, 0), chest=(-8, 0, 0), head=(-25, 0, 6)),
               hands={"L": "open"})
    pre = [(0.35, roar, "out"), (0.50, roar, "inout")]
    return attack_crush("spec_battleaxe", windup=0.12, impact=0.28, length=0.65, big=True, pre=pre)


def spec_warhammer():
    """Jumping overhead smash: the hammer comes down as the feet land."""
    c = attack_crush("spec_warhammer", big=True)
    g, up, pull, hit, follow, lift, back = [k[1] for k in c.keys]
    keys = [(0.0, g, "inout"), (0.28, up, "out"), (0.42, jumped(pull, 0.26), "out"), (0.55, landed(hit, 0.24), "in"),
            (0.70, landed(follow, 0.24), "inout"), (0.84, landed(lift, 0.12), "inout"), (1.0, back, "inout")]
    return Clip("spec_warhammer", 1.0, keys, impact=0.55, weapon="warhammer", step=True)


# ================================================================== two-handed
MAUL_AXIS = N(1, 0, 0.2)      # a near-vertical overhead plane (the rear hand stays in front of the chest)


def attack_2h(st, name, impact=0.5, length=1.0, axis=MAUL_AXIS, big=1.0, pre_keys=None, hit_dir=None):
    """Two hands: load the rear leg, swing up and over in a big arc, the hands pull down first and the head whips
    over them, the arms extended at impact with body weight dropped into the bent front knee; a heavy recovery."""
    g = G(st)
    L = g["feet"]["L"]
    wind = key(g, wR=cut(SH((-0.05, 0.18, 0.24)), axis, FWD, -165 * big, (-0.9, 0.3, 0.4)),
               fk=body(g, hips=(-2, 0, -32), spine=(-4, 0, -10), chest=(-4, 0, -8), head=(0, 0, 44),
                       loc=(0, 0.08, -0.06)))
    pull = key(g, wR=cut(REACH((0.18, -0.86, -0.38), 0.90), axis, FWD, -40, (-0.6, 0.4, 0.4)),
               fk=body(g, hips=(4, 0, 4), spine=(6, 0, -2), chest=(3, 0, 0), head=(-6, 0, 16),
                       loc=(0, -0.06, -0.12)))
    hd = hit_dir or ((0.16, -0.80, -0.58) if axis == MAUL_AXIS else (0.54, -0.64, -0.55))
    hit = key(g, wR=cut(REACH(hd, 0.92), axis, FWD,
                       18, (-0.5, 0.6, 0.4)),
              fk=body(g, hips=(6, 0, 22), spine=(12, 0, 10), chest=(5, 0, 6), head=(-14, 0, -10),
                      loc=(0, -0.14, -0.18)),
              feet=feet(g, L=(L[0], L[1] - 0.12, AZ, L[3], 0, 0)), lift={"L": 0.04})
    follow = key(hit, wR=cut(REACH((0.30, -0.62, -0.72), 0.88), axis, FWD, 40, (-0.4, 0.6, 0.3)), lift={},
                 fk=body(g, hips=(8, 0, 26), spine=(16, 0, 12), chest=(5, 0, 6), head=(-14, 0, -12),
                         loc=(0, -0.15, -0.20)))
    w = impact / 0.5
    keys = [(0.0, g, "inout"), (0.30 * w, wind, "out"), (impact - 0.07, pull, "in"), (impact, hit, "linear"),
            (impact + 0.16 * w, follow, "out"), (length, g, "inout")]
    for k in keys:
        k[1]["two"] = True
    return Clip(name, length, keys, impact=impact, weapon=gen(st), step=True)


def spec_stone_maul():
    """Two fast short chops from the shoulder."""
    c = attack_2h("maul", "spec_stone_maul", impact=0.5, length=1.0)
    g, wind, pull, hit, follow, back = [k[1] for k in c.keys]
    lift = key(g, wR=cut(REACH((0.02, -0.60, 0.55), 0.80), MAUL_AXIS, FWD, -95, (-0.8, 0.3, 0.3)),
               fk=body(g, hips=(0, 0, -14), spine=(-2, 0, -6), head=(0, 0, 20), loc=(0, 0.02, -0.08)))
    keys = [(0.0, g, "inout"), (0.11, lift, "out"), (0.18, pull, "in"), (0.22, hit, "linear"), (0.31, lift, "out"),
            (0.38, pull, "in"), (0.42, hit, "linear"), (0.52, follow, "out"), (0.9, back, "inout")]
    for k in keys:
        k[1]["two"] = True
    return Clip("spec_stone_maul", 0.9, keys, impact=0.22, extra_impacts=[0.42], weapon="stone_maul", step=True)


def spec_greatblade():
    """Big leap with a two-handed cut, landing on the impact."""
    c = attack_2h("greatblade", "spec_greatblade", impact=0.5, length=1.05, axis=SLASH_AXIS, big=1.1,
                  hit_dir=(0.64, -0.56, -0.52))
    g, wind, pull, hit, follow, back = [k[1] for k in c.keys]
    keys = [(0.0, g, "inout"), (0.35, wind, "out"), (0.47, jumped(wind, 0.56), "out"), (0.54, landed(pull, 0.28), "in"),
            (0.60, landed(hit, 0.28), "linear"),
            (0.78, landed(follow, 0.28), "out"), (1.2, back, "inout")]
    for k in keys:
        k[1]["two"] = True
    return Clip("spec_greatblade", 1.2, keys, impact=0.6, weapon="greatblade", step=True)


# ================================================================== whip
def _lash_wave(t_rel, straight=0.0, droop=1.0):
    """Lash rotations: `straight` (0..1) runs from base to tip (a rolling loop); unrolled bones are straight,
    the rest hang (droop)."""
    out = []
    for i in range(rig.LASH_BONES):
        f = max(0.0, min(1.0, straight * (rig.LASH_BONES + 1) - i))
        out.append(((1 - f) * (40 if i == 0 else 22) * droop - f * (6 if i == rig.LASH_BONES - 1 else 0), 0, 0))
    return out


def attack_whip(name="attack_whip", big=False):
    st = "whip"
    g = G(st)
    back = key(g, wR=_w((-0.25, 0.08, 1.62), (0.0, 0.45, 0.89), (0, 0.89, -0.45), (-0.8, 0.0, -0.4)),
               fk=body(g, hips=(0, 0, -20), spine=(-4, 0, -8), head=(0, 0, 30)), lash=_lash_wave(0, 0.0, 0.8))
    cast = key(g, wR=_w((-0.17, -0.42, 1.36), (0.0, -0.80, 0.60), (0, -0.6, -0.8), (-0.6, 0.2, -1)),
               fk=body(g, hips=(6, 0, 12), spine=(8, 0, 6), head=(-4, 0, -4), loc=(0, -0.06, -0.06)),
               lash=_lash_wave(0, 0.45, 0.5))
    stop = key(cast, wR=_w((-0.17, -0.36, 1.40), (0.0, -0.70, 0.71), (0, -0.71, -0.70), (-0.6, 0.2, -1)),
               lash=_lash_wave(0, 0.8, 0.3))
    crack = key(stop, lash=_lash_wave(0, 1.0, 0.0))
    drop = key(g, lash=g["lash"])
    keys = [(0.0, g, "inout"), (0.16, back, "out"), (0.26, cast, "in"), (0.29, stop, "out"), (0.32, crack, "linear"),
            (0.42, crack, "inout"), (0.6, drop, "inout")]
    return Clip(name, 0.6, keys, impact=0.32, weapon="whip", step=False)


def spec_whip():
    st = "whip"
    g = G(st)
    c1 = key(g, wR=_w((-0.18, -0.06, 1.90), (0.0, 0.0, 1.0), (0, -1, 0), (-0.8, 0, 0.2)),
             fk=body(g, hips=(0, 0, -10), spine=(-6, 0, -4), head=(-10, 0, 20)), lash=_lash_wave(0, 0.3, 0.6))
    c2 = key(c1, wR=_w((-0.30, 0.02, 1.86), (-0.7, 0.4, 0.6), (0.6, 0.0, 0.8), (-0.8, 0, 0.2)), lash=_lash_wave(0, 0.5, 0.5))
    c3 = key(c1, wR=_w((-0.10, 0.10, 1.84), (0.3, 0.7, 0.6), (-0.2, 0.6, -0.8), (-0.8, 0, 0.2)), lash=_lash_wave(0, 0.4, 0.6))
    w = attack_whip()
    cast, stop, crack = w.keys[2][1], w.keys[3][1], w.keys[4][1]
    keys = [(0.0, g, "inout"), (0.16, c1, "out"), (0.26, c2, "linear"), (0.36, c3, "linear"), (0.47, cast, "in"),
            (0.51, stop, "out"), (0.55, crack, "linear"), (0.66, crack, "inout"), (0.9, w.keys[-1][1], "inout")]
    return Clip("spec_whip", 0.9, keys, impact=0.55, weapon="whip", step=False)


# ================================================================== claws / unarmed
def _claw_hit(g, side, sign):
    """A raking hook with one hand: the fist travels across and forward, the hips turn into it."""
    if side == "R":
        return key(g, wR=_w((0.04, -0.52, 1.36), (0.2, 0, 1), (0.3, -1, 0), (-0.8, 0.2, -0.4)),
                   fk=body(g, hips=(4, 0, 22), spine=(8, 0, 10), chest=(4, 0, 6), head=(0, 0, 0),
                           loc=(0, -0.04, -0.08)),
                   feet=feet(g, R=pivot(g, "R", 25, 25)))
    return key(g, wL=_l((-0.04, -0.54, 1.40), (-0.2, 0, 1), (-0.3, -1, 0), (0.8, 0.2, -0.4)),
               fk=body(g, hips=(4, 0, -14), spine=(8, 0, -12), chest=(4, 0, -6), head=(0, 0, 34),
                       loc=(0, -0.06, -0.07)))


def attack_claws():
    g = G("claws")
    cock = key(g, wR=_w((-0.24, -0.12, 1.46), (0, 0, 1), (0.2, -1, 0), (-0.9, 0.3, -0.2)),
               fk=body(g, hips=(0, 0, -24), spine=(6, 0, -10), head=(0, 0, 36)))
    keys = [(0.0, g, "inout"), (0.14, cock, "out"), (0.28, _claw_hit(g, "R", 1), "linear"),
            (0.38, _claw_hit(g, "R", 1), "inout"), (0.62, g, "inout")]
    return Clip("attack_claws", 0.62, keys, impact=0.28, weapon="claws", step=True)


def spec_claws():
    g = G("claws")
    r, l = _claw_hit(g, "R", 1), _claw_hit(g, "L", -1)
    keys = [(0.0, g, "inout"), (0.12, key(g, fk=body(g, hips=(0, 0, -16), head=(0, 0, 30))), "out"),
            (0.25, r, "linear"), (0.32, g, "inout"), (0.40, l, "linear"), (0.47, g, "inout"),
            (0.55, r, "linear"), (0.62, g, "inout"), (0.70, l, "linear"), (1.0, g, "inout")]
    return Clip("spec_claws", 1.0, keys, impact=0.25, extra_impacts=[0.40, 0.55, 0.70], weapon="claws", step=True)


def attack_punch():
    """Unarmed: up into a guard and a straight right cross."""
    g = G("claws")
    u = STANCES["unarmed"]["guard"]
    guard = key(g, hands={"L": "fist", "R": "fist"})
    hit = key(g, wR=_w((-0.03, -0.62, 1.44), (0, 0, 1), (0, -1, 0), (-0.6, 0.2, -1)),
              fk=body(g, hips=(6, 0, 24), spine=(10, 0, 10), chest=(4, 0, 6), head=(0, 0, 0), loc=(0, -0.08, -0.08)),
              feet=feet(g, R=pivot(g, "R", 25, 25)), hands={"L": "fist", "R": "fist"})
    keys = [(0.0, u, "inout"), (0.14, guard, "out"), (0.26, hit, "linear"), (0.34, hit, "inout"), (0.55, guard, "inout"),
            (0.7, u, "inout")]
    return Clip("attack_punch", 0.7, keys, impact=0.26, step=True)


# ================================================================== bows
ANCHOR = (-0.035, -0.13, 1.60)   # side of the jaw / corner of the mouth, with the head turned to the target


def _aim(st, raise_deg=0.0, cant=10.0):
    """Bow arm extended toward the target (or raised for a volley), from the archer's own left shoulder (the bow
    arm almost straight); the anchor then lies one draw length (+ brace height) behind the grip on the arrow line,
    beside the jaw, so the drawing hand reaches it at full draw with its elbow out behind."""
    from . import fk
    from .grips import GRIPS
    gr = GRIPS[gen(st)]
    up = math.radians(raise_deg)
    dirv = Vector((0.0, -math.cos(up), math.sin(up)))
    ps = fk.Posed(dict(_archer(st, raise_deg)["fk"]))
    sl = ps.P["upperarm_L"]
    p = tuple(sl + dirv * 0.64 + Vector((-0.04, 0.0, 0.08)))
    d = (0.0, -math.cos(up), math.sin(up))
    lower = _rot((0, 0, -1), (0, 1, 0), cant)                  # lower limb, canted
    lower = _rot(lower, (1, 0, 0), -raise_deg)
    return _l(p, d, lower, (0.6, 0.6, -0.6), lock=True)


def _archer(st, lean=0.0):
    """Side-on stance for shooting: left shoulder to the target, head turned to look down the arrow; `lean` tips the
    upper body back for a high volley (about the shooting line, which runs along -Y)."""
    g = G(st)
    return key(g, feet=FEET_ARCHER, fk={"hips": (0, -lean * 0.4, -62), "spine": (0, -lean * 0.35, -5),
                                       "chest": (-2, -lean * 0.25, -4),
                                       "neck": (0, 0, 26), "head": (6, 8, 40), "loc": (0, 0.0, -0.02),
                                       "upperarm_R": (0, 0, 0)})


def shoot_bow(st="bow", name="shoot_bow", length=1.0, release=0.55, draw_time=0.2, twin=False, raise_deg=0.0):
    g = _archer(st, raise_deg)
    gn = gen(st)
    low = key(_archer(st), wL=STANCES[st]["guard"]["wL"], draw=0.0, hands={"R": "relaxed", "L": "grip_bow"})
    drop = key(_archer(st), wL=STANCES[st]["guard"]["wL"], draw=0.0,
               wR=_w((-0.16, -0.20, 1.20), (0, 0, 1), None, (-0.6, 0.4, -0.8)), hands={"R": "relaxed", "L": "grip_bow"})
    nock = key(low, wR=_w((-0.24, 0.10, 0.98), (0, -1, 0), None, (-0.6, 0.6, -0.4)), hands={"R": "pinch"})
    set_ = key(g, wL=_aim(st, raise_deg), draw=0.05, wR=None, hands={"R": "draw", "L": "grip_bow"})
    full = key(set_, draw=1.0)
    after = key(set_, draw=1.08, hands={"R": "release", "L": "grip_bow"})
    t_set = max(0.26, release - draw_time - 0.06)
    keys = [(0.0, low, "inout"), (t_set - 0.13, nock, "out"), (t_set, set_, "inout"),
            (release - 0.06, full, "out"), (release, full, "linear"), (release + 0.08, after, "out")]
    imp = [release]
    if twin:
        r2 = release + 0.34
        keys += [(release + 0.16, key(set_, wR=_w((-0.24, 0.08, 1.05), (0, -1, 0), None, (-0.6, 0.6, -0.4)),
                                      draw=0.0, hands={"R": "pinch"}), "inout"),
                 (r2 - 0.12, set_, "inout"), (r2 - 0.03, full, "out"), (r2, full, "linear"),
                 (r2 + 0.08, after, "out")]
        imp.append(r2)
    drop_hi = key(_archer(st), draw=0.0, wR=_w((-0.16, -0.10, 1.34), (0, 0, 1), None, (-0.6, 0.6, -0.4)),
                  wL=_aim(st), hands={"R": "relaxed", "L": "grip_bow"})
    rest = length - imp[-1] - 0.22
    keys += [(imp[-1] + 0.22, after, "inout"), (imp[-1] + 0.22 + rest * 0.3, drop_hi, "inout"),
             (imp[-1] + 0.22 + rest * 0.65, drop, "inout"), (length, low, "inout")]
    return Clip(name, length, keys, impact=imp[0], extra_impacts=imp[1:], weapon=gn, uses=["left_arm"])


# ================================================================== crossbows
def _xbow_aim(st):
    g = G(st)
    if st == "ballista":
        return key(g, wR=wp(SH((0.10, -0.16, -0.10)), (0.02, -1, 0.02), (0, 0, -1), (-0.7, 0.4, -0.6)),
                   fk=body(g, hips=(0, 0, -16), spine=(4, 0, -6), head=(8, 0, 16)), two=True)
    return key(g, wR=wp(SH((0.11, -0.13, -0.04)), (0.02, -1, 0.03), (0, 0, -1), (-0.7, 0.4, -0.6)),
               fk=body(g, hips=(0, 0, -14), spine=(2, 0, -6), head=(10, 0, 14)), two=True)


def _span(st, t0, recoil_key):
    """Spanning during the cooldown: tip down, the right hand keeps the stock, the left works the goat's-foot lever
    (crossbows) or turns the cranequin at the butt (ballista), then places a bolt."""
    g = G(st)
    down = key(g, wR=_w((-0.15, -0.20, 1.02), (0.0, -0.45, -0.89), (0, -0.89, 0.45), (-0.6, 0.4, -1)), two=False,
               fk=body(g, spine=(14, 0, 0), head=(16, 0, 0)), wL=_l((0.02, -0.46, 0.80), (1, 0, 0), (0, -0.4, -0.9)),
               hands={"L": "grasp"})
    pull = key(down, wL=_l((-0.06, -0.12, 1.06), (1, 0, 0), (0, -0.6, -0.8)), hands={"L": "fist"})
    bolt_from_hip = key(down, wL=_l((0.20, 0.02, 0.95), (0, -1, 0), (0, 0, -1)), hands={"L": "pinch"})
    place = key(down, wL=_l((-0.08, -0.30, 1.10), (0, -1, 0), (0, -0.3, -1)), hands={"L": "pinch"})
    keys = []
    t = t0
    keys.append((t, down, "inout"))
    if st == "ballista":
        for i in range(4):                       # cranequin: the left hand turns a crank at the butt
            a = i * math.pi / 2
            c = key(down, wL=_l((-0.10 + 0.07 * math.cos(a), 0.06, 1.12 + 0.07 * math.sin(a)), (1, 0, 0),
                                (0, -1, 0)), hands={"L": "fist"})
            keys.append((t + 0.25 + i * 0.22, c, "inout"))
        t += 0.25 + 4 * 0.22
    else:
        keys += [(t + 0.25, key(down, hands={"L": "fist"}), "inout"), (t + 0.55, pull, "inout"),
                 (t + 0.75, key(down, hands={"L": "grasp"}), "inout")]
        t += 0.75
    keys += [(t + 0.25, bolt_from_hip, "inout"), (t + 0.5, place, "inout"),
             (t + 0.7, key(STANCES[st]["carry"], two=False, wL=None), "inout")]
    return keys


def shoot_crossbow(st="xbow", name="shoot_crossbow", release=0.32, reload=True, kneel=False, high=False):
    g = G(st)
    aim = _xbow_aim(st)
    if kneel:
        aim = key(aim, feet={"L": (0.14, -0.26, AZ, 10, 0, 0), "R": (-0.12, 0.18, AZ + 0.118, -20, 70, 60)},
                  fk={**aim["fk"], "loc": (0, 0.02, -0.38)})
    if high:
        aim = key(aim, wR=wp(SH((0.10, -0.12, 0.10)), (0.02, -0.75, 0.66), (0, -0.66, -0.75), (-0.7, 0.4, -0.6)))
    rp = aim["wR"].get("sh")
    recoil = key(aim, wR=dict(aim["wR"], sh=(rp[0], rp[1] + 0.04, rp[2] + 0.02)) if rp else aim["wR"],
                 fk={**aim["fk"], "spine": (aim["fk"].get("spine", (0, 0, 0))[0] - (8 if st == "ballista" else 4), 0,
                                            aim["fk"].get("spine", (0, 0, 0))[2])})
    t_aim = release - 0.12 if not kneel else release - 0.2
    keys = [(0.0, g, "inout"), (t_aim, aim, "out"), (release, aim, "linear"), (release + 0.04, recoil, "out"),
            (release + 0.22, aim, "inout")]
    if reload:
        keys += _span(st, release + 0.45, recoil)
    else:
        keys.append((release + 0.6, g, "inout"))
    return Clip(name, keys[-1][0], keys, impact=release, weapon=gen(st), uses=["left_arm"], step=kneel)


# ================================================================== throws
def throw_knife(name="throw_knife", fan=False):
    st = "knives"
    g = G(st)
    L = g["feet"]["L"]
    draw = key(g, wR=_w((0.02, -0.30, 1.34), (0.0, 0.1, 0.99), None, (-0.6, -0.2, -1)),
               fk=body(g, hips=(0, 0, -6), head=(0, 0, 24)))
    back = key(g, wR=_w((-0.22, 0.10, 1.66), (0.0, 0.15, 0.99), (0, -0.99, 0.15), (-0.8, 0.4, 0.4)),
               wL=_l((0.10, -0.50, 1.46), (0, 0, 1), (0, -1, 0.1), (0.8, 0.2, -0.4)),
               fk=body(g, hips=(0, 0, -30), spine=(-4, 0, -12), head=(0, 0, 42), loc=(0, 0.04, -0.04)),
               hands={"L": "open"})
    rel_p, rel_d = ((0.10, -0.46, 1.30), (0.6, -0.8, 0.0)) if fan else ((-0.10, -0.46, 1.48), (0.0, -0.9, 0.44))
    release = key(g, wR=_w(rel_p, rel_d, (0, 0, -1), (-0.6, 0.2, -1)),
                  wL=_l((0.20, -0.10, 1.05), (0, -1, 0), (0, 0, -1)),
                  fk=body(g, hips=(8, 0, 20), spine=(10, 0, 10), head=(-4, 0, -4), loc=(0, -0.10, -0.08)),
                  feet=feet(g, L=(L[0], L[1] - 0.16, AZ, L[3], 0, 0)), lift={"L": 0.05}, hands={"L": "relaxed"})
    follow = key(release, wR=_w((0.16, -0.30, 1.00), (0.3, -0.5, -0.8), (0, 0, -1), (-0.4, 0.2, -1)),
                 fk=body(g, hips=(10, 0, 26), spine=(16, 0, 14), head=(-6, 0, -8), loc=(0, -0.11, -0.10)))
    keys = [(0.0, g, "inout"), (0.12, draw, "inout"), (0.24, back, "out"), (0.36, release, "linear"),
            (0.48, follow, "out"), (0.75, g, "inout")]
    return Clip(name, 0.75, keys, impact=0.36, weapon="throwing_knives", step=True, hide_weapon=(0.38, 0.66))


def throw_javelin(name="throw_javelin", strong=False):
    """A short run-up step; the javelin drawn back at full arm's length near head height, palm up, hips square;
    then hips and chest rotate, the elbow leads high over the shoulder and the hand follows, release, and the
    right leg steps through. The javelin leaves the hand at release (a fresh one is in hand by the end)."""
    st = "javelin"
    g = G(st)
    L, R = g["feet"]["L"], g["feet"]["R"]
    k = 1.15 if strong else 1.0
    runup = key(g, feet=feet(g, R=(R[0] + 0.05, R[1] - 0.20, AZ, R[3], 0, 0)), lift={"R": 0.08},
                fk=body(g, hips=(0, 0, -30), head=(0, 0, 40), loc=(0, -0.06, -0.04)))
    drawn = key(g, wR=wp(REACH((-0.25, 0.92 * k, 0.12), 0.97), (0.02, -1, 0.08), None, (-0.4, -0.6, -0.6)),
                wL=_l((0.16, -0.42, 1.40), (0, 0, 1)),
                fk=body(g, hips=(0, 0, -40), spine=(-8, 0, -14), chest=(-4, 0, -8), head=(0, 0, 54), loc=(0, 0.08, -0.06)),
                feet=feet(g, R=(R[0] + 0.05, R[1] - 0.20, AZ, R[3], 0, 0), L=(L[0], L[1] - 0.12, AZ, L[3], 0, 0)),
                lift={"L": 0.06}, hands={"L": "open"})
    elbow = key(g, wR=wp(SH((0.02, 0.10, 0.22)), (0.0, -0.96, 0.26), None, (-0.2, -0.9, 0.3)),
                wL=_l((0.22, -0.05, 1.10), (0, -1, 0)),
                fk=body(g, hips=(6, 0, 10), spine=(6, 0, 4), chest=(2, 0, 2), head=(-4, 0, 6), loc=(0, -0.10, -0.06)),
                feet=feet(g, R=(R[0] + 0.05, R[1] - 0.20, AZ, R[3], 0, 0), L=(L[0], L[1] - 0.12, AZ, L[3], 0, 0)),
                hands={"L": "relaxed"})
    release = key(elbow, wR=wp(SH((0.06, -0.06, 0.30)), (0.0, -0.94, 0.34), None, (-0.1, -1.0, 0.3)),
                  fk=body(g, hips=(8, 0, 22), spine=(10, 0, 12), chest=(6, 0, 6), head=(-6, 0, -4), loc=(0, -0.11, -0.08)),
                  feet=feet(g, R=pivot(g, "R", 20, 25), L=(L[0], L[1] - 0.12, AZ, L[3], 0, 0)))
    follow = key(release, wR=wp(REACH((0.30, -0.70, -0.55), 0.92), (-0.25, 0.55, 0.80), None, (-0.4, 0.2, -1)),
                 fk=body(g, hips=(12, 0, 28), spine=(18, 0, 14), head=(-8, 0, -8), loc=(0, -0.16, -0.12)),
                 feet=feet(g, R=(R[0] - 0.02, -0.28, AZ, R[3] + 30, 0, 0), L=(L[0], L[1] - 0.12, AZ, L[3], 0, 0)),
                 lift={"R": 0.08})
    keys = [(0.0, g, "inout"), (0.14, runup, "inout"), (0.28, drawn, "out"), (0.40, elbow, "in"),
            (0.45, release, "linear"), (0.58, follow, "out"), (0.9, g, "inout")]
    return Clip(name, 0.9, keys, impact=0.45, weapon="javelins", step=True, hide_weapon=(0.47, 0.82))


# ================================================================== casts
FAMILIES = ("ember", "frost", "leech", "storm", "binding")


def _cast_points(st):
    """(ready, thrust) staff / wand targets for a projectile cast."""
    if st == "wand":
        return (_w((-0.18, -0.18, 1.32), (0.05, -0.6, 0.8), (0, -0.8, -0.6)),
                _w((-0.08, -0.64, 1.36), (0.04, -1, 0.06), (0, 0, -1), (-0.6, 0.2, -1)))
    if st == "staff2h":
        return (_w((-0.16, -0.06, 1.06), (0.3, -0.62, 0.72), (0, -0.72, -0.62)),
                _w((-0.12, -0.22, 1.10), (0.18, -0.92, 0.34), (0, 0, -1), (-0.6, 0.2, -1)))
    return (_w((-0.24, -0.06, 1.12), (0.08, -0.2, 0.97), (0, -1, 0)),
            _w((-0.10, -0.46, 1.24), (0.12, -0.88, 0.46), (0, 0, -1), (-0.6, 0.2, -1)))


def cast_projectile(st, family):
    """Projectile casts: the staff head / wand point thrusts at the target and the body steps in behind it like a
    throw; the free hand makes the family's sign (ember pushes, frost sweeps, leech grasps and pulls, storm calls
    from high, binding closes a fist). Two-handed staffs carry the family in the staff's line."""
    g = G(st)
    L = g["feet"]["L"]
    ready_w, thrust_w = _cast_points(st)
    two = st == "staff2h"
    if two:
        tilt = {"ember": (0, 0), "frost": (0, 12), "leech": (-8, 0), "storm": (-14, 0), "binding": (8, 0)}[family]
        d = Vector(thrust_w["d"])
        d = Quaternion((1, 0, 0), math.radians(tilt[0])) @ (Quaternion((0, 0, 1), math.radians(tilt[1])) @ d)
        thrust_w = dict(thrust_w, d=tuple(d.normalized()), e=None, q=None)
        ready = key(g, wR=ready_w, fk=body(g, hips=(0, 0, -18), spine=(0, 0, -6), head=(0, 0, 26)), two=True)
        hit = key(g, wR=thrust_w, fk=body(g, hips=(6, 0, 14), spine=(8, 0, 6), head=(-4, 0, -4), loc=(0, -0.08, -0.08)),
                  feet=feet(g, L=(L[0], L[1] - 0.14, AZ, L[3], 0, 0)), lift={"L": 0.04}, two=True)
        keys = [(0.0, g, "inout"), (0.25, ready, "out"), (0.42, hit, "linear"), (0.55, hit, "inout"), (0.8, g, "inout")]
        return Clip("cast_%s_%s" % (family, st), 0.8, keys, impact=0.42, weapon=gen(st), step=True)
    free_ready = {"ember": _l((0.10, -0.20, 1.30), (0, 0, 1)), "frost": _l((0.32, -0.20, 1.24), (0, 0, 1)),
                  "leech": _l((0.04, -0.56, 1.36), (0, 0, 1)), "storm": _l((0.22, -0.10, 1.70), (0, -1, 0)),
                  "binding": _l((0.06, -0.52, 1.38), (0, 0, 1))}[family]
    free_hit = {"ember": (_l((0.02, -0.60, 1.40), (0, 0, 1)), "push"),
                "frost": (_l((-0.18, -0.50, 1.30), (0, 0, 1)), "open"),
                "leech": (_l((0.12, -0.24, 1.32), (0, 0, 1)), "grasp"),
                "storm": (_l((0.12, -0.54, 1.44), (0, 0, 1)), "open"),
                "binding": (_l((0.04, -0.54, 1.36), (0, 0, 1)), "fist")}[family]
    staff_ready = ready_w
    if family == "storm":
        staff_ready = _w((-0.24, -0.12, 1.50), (0.0, -0.1, 1.0), None, (-0.8, 0.2, 0.2))
    ready = key(g, wR=staff_ready, fk=body(g, hips=(0, 0, -18), spine=(0, 0, -6), head=(0, 0, 26)),
                wL=free_ready, hands={"L": "open"})
    hit = key(g, wR=thrust_w, fk=body(g, hips=(6, 0, 14), spine=(8, 0, 6), head=(-4, 0, -4), loc=(0, -0.08, -0.08)),
              feet=feet(g, L=(L[0], L[1] - 0.14, AZ, L[3], 0, 0)), lift={"L": 0.04}, wL=free_hit[0],
              hands={"L": free_hit[1]})
    keys = [(0.0, g, "inout"), (0.25, ready, "out"), (0.42, hit, "linear"), (0.55, hit, "inout"), (0.8, g, "inout")]
    return Clip("cast_%s_%s" % (family, st), 0.8, keys, impact=0.42, weapon=gen(st), step=True)


def cast_area(st):
    """Area spells: raise the staff (or wand), then slam the butt into the ground (the wand points down). Two-handed
    staffs keep both hands on the staff: raised across overhead, then planted."""
    g = G(st)
    two = st == "staff2h"
    if st == "wand":
        a = _w((-0.18, -0.12, 1.80), (0.0, -0.1, 1.0), None, (-0.8, 0.2, 0.3))
        b = _w((-0.10, -0.46, 1.12), (0.0, -0.4, -0.92), None, (-0.6, 0.2, -1))
    elif two:
        a = _w((-0.20, -0.16, 1.72), (0.85, -0.2, 0.48), None, (-0.8, 0.2, 0.3))
        b = _w((-0.24, -0.34, 1.14), (0.04, -0.08, 1.0), None, (-0.6, 0.4, -1))
    else:
        a = _w((-0.20, -0.20, 1.62), (0.0, -0.05, 1.0), None, (-0.8, 0.2, 0.3))
        b = _w((-0.18, -0.38, 1.14), (0.0, -0.05, 1.0), None, (-0.6, 0.4, -1))   # the butt strikes the ground
    free_a = None if two else _l((0.30, -0.12, 1.78), (0, -1, 0))
    free_b = None if two else _l((0.24, -0.40, 1.04), (0, 0, 1))
    up = key(g, wR=a, fk=body(g, hips=(0, 0, -8), spine=(-8, 0, -2), chest=(-6, 0, 0), head=(-14, 0, 10)),
             two=two, wL=free_a, hands={"L": "open"} if not two else {})
    hit = key(g, wR=b, fk=body(g, hips=(4, 0, 6), spine=(14, 0, 2), head=(6, 0, 0), loc=(0, -0.06, -0.14)),
              two=two, wL=free_b, hands={"L": "open"} if not two else {})
    keys = [(0.0, g, "inout"), (0.35, up, "out"), (0.55, hit, "in"), (0.70, hit, "inout")]
    if two:   # lift the planted staff forward before bringing it back across the body
        keys.append((0.84, key(g, wR=_w((-0.14, -0.40, 1.24), (0.2, -0.45, 0.87), None, (-0.6, 0.3, -0.6)), two=True),
                     "inout"))
    keys.append((1.0, g, "inout"))
    return Clip("cast_area_%s" % st, 1.0, keys, impact=0.55, weapon=gen(st), step=True)


def spec_eruption_staff():
    c = cast_area("staff2h")
    return Clip("spec_eruption_staff", 1.1, [(t * 1.1, k, e) for t, k, e in c.keys], impact=0.605,
                weapon="eruption_staff", step=True)


def spec_tempest_staff():
    """The staff raised to the sky in both hands, then thrust at the target."""
    st = "staff2h"
    g = G(st)
    sky = key(g, wR=_w((-0.20, -0.10, 1.76), (0.9, 0.0, 0.44), None, (-0.8, 0.2, 0.3)), two=True,
              fk=body(g, spine=(-10, 0, 0), chest=(-8, 0, 0), head=(-24, 0, 6)))
    point = key(g, wR=_w((-0.14, -0.06, 1.10), (0.12, -0.95, 0.3), None, (-0.6, 0.2, -1)), two=True,
                fk=body(g, hips=(6, 0, 14), spine=(8, 0, 6), head=(-4, 0, -4), loc=(0, -0.08, -0.08)))
    down = key(g, wR=_w((-0.18, -0.10, 1.40), (0.45, -0.62, 0.64), None, (-0.7, 0.3, -0.2)), two=True,
               fk=body(g, spine=(-2, 0, 0), chest=(-2, 0, 0), head=(-8, 0, 2)))
    keys = [(0.0, g, "inout"), (0.30, sky, "out"), (0.42, sky, "inout"), (0.49, down, "in"), (0.55, point, "linear"),
            (0.72, point, "inout"), (1.0, g, "inout")]
    return Clip("spec_tempest_staff", 1.0, keys, impact=0.55, weapon="tempest_staff", step=True)


# ================================================================== registry
def all_attacks():
    out = [
        attack_stab("dagger", "attack_stab_dagger", quick=True), spec_dagger(),
        attack_slash("sword", "attack_slash_sword"), attack_stab("sword", "attack_stab_sword"),
        spec_scimitar(), spec_longsword(), spec_void_blade(),
        attack_crush(), spec_battleaxe(), spec_warhammer(),
        attack_2h("maul", "attack_2h_maul", impact=0.55, length=1.15), spec_stone_maul(),
        attack_2h("greatblade", "attack_2h_greatblade", impact=0.5, length=1.05, axis=SLASH_AXIS), spec_greatblade(),
        attack_whip(), spec_whip(), attack_claws(), spec_claws(), attack_punch(),
        shoot_bow("bow", "shoot_bow"), shoot_bow("longbow", "shoot_longbow", length=1.2, release=0.62, draw_time=0.26),
        shoot_bow("bow", "spec_shortbow", length=1.25, release=0.45, draw_time=0.16, twin=True),
        shoot_bow("longbow", "spec_longbow", length=1.4, release=0.5, draw_time=0.18, twin=True),
        shoot_bow("longbow", "spec_duskbow", length=1.3, release=0.62, draw_time=0.26, raise_deg=38),
        shoot_crossbow("xbow", "shoot_crossbow"), shoot_crossbow("ballista", "shoot_ballista", release=0.38),
        shoot_crossbow("xbow", "spec_crossbow", release=0.48, kneel=True),
        shoot_crossbow("xbow", "spec_sunfire_crossbow", release=0.40, high=True),
        shoot_crossbow("ballista", "spec_heavy_ballista", release=0.5, kneel=True),
        throw_knife(), throw_knife("spec_throwing_knives", fan=True),
        throw_javelin(), throw_javelin("spec_javelins", strong=True),
        spec_eruption_staff(), spec_tempest_staff(),
    ]
    for st in ("staff", "staff2h", "wand"):
        for fam in FAMILIES:
            out.append(cast_projectile(st, fam))
        out.append(cast_area(st))
    return out
