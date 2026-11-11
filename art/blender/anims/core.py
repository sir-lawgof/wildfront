"""Clip definition and per-frame solving (PROPORTIONS_AND_WEAPON_ANIMATION.md P3-P6).

A clip is keys [(time, key, ease)]. A key says what the body is DOING, not every bone's angle:

  fk     {bone: (x, y, z)} world-axis rotations (poses.py convention) for the torso, head, clavicles and any limb
         not driven by IK; "loc": hips offset (tiles).
  wR/wL  hand targets (character space): {"p": grip position, "d": weapon point direction, "e": true-edge
         direction, "pole": elbow direction}. For held weapons the target is the WEAPON's canonical frame (its
         grip, point and edge); the socket rotation follows from the weapon's mount (grips.py). For an empty or
         off-hand, "d"/"e" are the socket's own -Y / -Z.
  two    True: the second hand rides the weapon's second grip (grips.py "second") on every frame.
  draw   0..1: the right hand draws the bow string toward the archer (bows in the left hand).
  feet   {"L"/"R": (x, y, z, yaw, pitch, toe)}: ankle position, foot turn, heel lift, toe bend; "lift": {side: h}
         raises a stepping foot on an arc between keys.
  hands  {"L"/"R": hand-pose name or finger dict}.
  lash   [(x, y, z)] * 6: whip lash bone rotations.

ease = how the motion ARRIVES at the key: linear | in | out | inout | const. Every frame (30 fps) is interpolated
(targets lerp/slerp, rotations slerp), then solved: hips and spine FK, legs to the feet by IK, the weapon hand to
its target, the second hand to the weapon, fingers from the hand library. The solved frames are what bake.py keys
and what tools/check_animations.py measures, so contacts hold on every frame, not just on keys.
"""
import math

from mathutils import Matrix, Quaternion, Vector

from lib import rig

from . import fk, grips, hands

FPS = 30
AZ_GROUND = rig.ANKLE_Z      # ankle height of a flat foot on the ground


def ease(kind, f):
    f = max(0.0, min(1.0, f))
    if kind == "linear":
        return f
    if kind == "in":
        return 1.0 - math.cos(f * math.pi / 2)
    if kind == "out":
        return math.sin(f * math.pi / 2)
    if kind == "inout":
        return (1.0 - math.cos(math.pi * f)) / 2
    if kind == "const":
        return 0.0 if f < 1.0 else 1.0
    raise ValueError(kind)


class Clip:
    def __init__(self, name, length, keys, impact=None, loop=False, extra_impacts=None, weapon=None, uses=None,
                 step=False, hide_weapon=None):
        self.name = name
        self.length = length
        # impact / release / spawn moments sit exactly on a frame (keys at those moments move with them)
        snap = {}
        for h in [impact] + list(extra_impacts or []):
            if h is not None:
                snap[h] = round(round(h * FPS) / FPS, 4)
        keys = [(snap.get(next((h for h in snap if abs(h - t) < 1e-6), None), t), k, e) for t, k, e in keys]
        self.keys = sorted(keys, key=lambda k: k[0])
        self.impact = snap.get(impact, impact)
        self.loop = loop
        self.extra_impacts = [snap[h] for h in (extra_impacts or [])]
        self.weapon = weapon          # grips.py generator name of the held weapon (for second grip / bow / tip)
        self.uses = uses or []        # body parts the clip drives that an overlay must not override ("left_arm")
        self.step = step              # the clip needs its legs (a step) when played standing
        self.hide_weapon = hide_weapon  # (t0, t1): the held weapon has left the hand (thrown) between these times
        self._frames = None
        _resolve_body_relative(self.keys)

    @property
    def export_name(self):
        return self.name + "-loop" if self.loop else self.name

    @property
    def n_frames(self):
        return int(round(self.length * FPS)) + 1

    def frames(self):
        """Solved poses, one per frame. Arms are solved by IK at the KEYS and interpolated joint by joint in between
        (natural arcs, wrists stay between their key values); legs (planted feet), the second hand on a two-handed
        weapon and the bow's string hand are solved on every frame because their contacts must hold throughout."""
        if self._frames is None:
            global _PREV
            _PREV = {}
            key_poses = []
            for t, _, _ in self.keys:
                key_poses.append(solve(self, sample(self, t), self.weapon))
            _PREV = {}
            hits = [x for x in [self.impact] + list(self.extra_impacts) if x is not None]
            out = []
            for i in range(self.n_frames):
                t = i / FPS
                s = sample(self, t)
                k0, k1, f = _segment(self.keys, t)
                strike = any(abs(self.keys[k1][0] - h) < 1e-4 or abs(self.keys[k0][0] - h) < 1e-4 for h in hits)
                if strike:
                    # into and out of a hit the weapon keeps its authored path (straight thrusts, edge-led cuts)
                    out.append(solve(self, s, self.weapon))
                    continue
                arms = {}
                for b in ARM_BONES:
                    qa, qb = key_poses[k0].get(b), key_poses[k1].get(b)
                    if qa is not None and qb is not None:
                        arms[b] = _slerp(qa, qb, f)
                out.append(solve(self, s, self.weapon, arms=arms))
            _PREV = {}
            self._frames = out
        return self._frames


ARM_REACH = 0.70     # shoulder to grip point with the arm straight (upper arm + forearm + wrist to grip)


def _resolve_body_relative(keys):
    """Targets given relative to the shoulder ("sh": offset, or "reach": (direction, fraction of full reach)) get
    their position from that key's own body pose (hips, spine, chest and step), so "arm extended toward X at impact"
    stays true however far the body leans or steps."""
    for _, k, _ in keys:
        for side in ("wR", "wL"):
            t = k.get(side)
            if not t or ("sh" not in t and "reach" not in t):
                continue
            pose = {b: v for b, v in k.get("fk", {}).items()}
            ps = fk.Posed(pose)
            s = side[1]
            sh = ps.P["upperarm_" + s]
            if "reach" in t:
                d, frac = t["reach"]
                p = sh + Vector(d).normalized() * (ARM_REACH * frac)
            else:
                p = sh + Vector(t["sh"])
            t = dict(t)
            t["p"] = tuple(p)
            t.pop("sh", None)
            t.pop("reach", None)
            k[side] = t


# ------------------------------------------------------------------ sampling (key interpolation)
def _q(v):
    return fk.q_of(v)


def _slerp(a, b, f):
    if a.dot(b) < 0:
        b = -b
    return a.slerp(b, f)


def _lerp(a, b, f):
    return tuple(x + (y - x) * f for x, y in zip(a, b))


def _target_lerp(a, b, f):
    """Interpolated hand target: position (lerp, or a quadratic arc through b["via"]), weapon direction (slerp) and,
    when both keys lock the roll, the full frame (slerp); otherwise the roll is chosen at solve time."""
    if a is None and b is None:
        return None
    if a is None or b is None:
        t = b if a is None else a
        out = {"p": tuple(t["p"]), "d": tuple(t["d"]), "pole": tuple(t.get("pole", (0, 0.3, -1))),
               "lock": t.get("lock", False)}
        out["q"] = fk.weapon_rot(t["d"], t["e"]) if t.get("e") else None
        out["e_pref"] = tuple(out["q"] @ Vector((0, 0, -1))) if out["q"] is not None else None
        return out
    out = {"p": _lerp(a["p"], b["p"], f)}
    if "via" in b:   # an arc: pass through b["via"] halfway
        v = Vector(b["via"])
        p0, p1 = Vector(a["p"]), Vector(b["p"])
        c = 2 * v - 0.5 * (p0 + p1)
        out["p"] = tuple((1 - f) * (1 - f) * p0 + 2 * f * (1 - f) * c + f * f * p1)
    da, db = Vector(a["d"]).normalized(), Vector(b["d"]).normalized()
    out["d"] = tuple(fk.rot_between(da, db).slerp(Quaternion(), 1 - f) @ da) if da.dot(db) > -0.999 else tuple(db)
    out["lock"] = a.get("lock", False) and b.get("lock", False)
    if a.get("e") and b.get("e"):
        out["q"] = _slerp(fk.weapon_rot(a["d"], a["e"]), fk.weapon_rot(b["d"], b["e"]), f)
        out["d"] = tuple(out["q"] @ Vector((0, -1, 0)))
        out["e_pref"] = tuple(out["q"] @ Vector((0, 0, -1)))
    else:
        out["q"] = None
        out["e_pref"] = None
    pa, pb = Vector(a.get("pole", (0, 0.3, -1))), Vector(b.get("pole", (0, 0.3, -1)))
    out["pole"] = tuple(pa.lerp(pb, f))
    out["pole_lock"] = a.get("pole_lock", False) and b.get("pole_lock", False)
    return out


def _hand_of(v, side):
    if v is None:
        return {}
    if isinstance(v, str):
        return hands.pose(v, side)
    return v


ARM_BONES = [b for b in rig.BONES if b.startswith(("clavicle_", "upperarm_", "forearm_", "hand_"))]


def _segment(keys, t):
    """(index a, index b, eased fraction) of the key segment containing t."""
    if t <= keys[0][0]:
        return 0, 0, 0.0
    if t >= keys[-1][0]:
        return len(keys) - 1, len(keys) - 1, 0.0
    for i in range(len(keys) - 1):
        if keys[i][0] <= t <= keys[i + 1][0]:
            f = (t - keys[i][0]) / max(1e-6, keys[i + 1][0] - keys[i][0])
            return i, i + 1, ease(keys[i + 1][2], f)
    return len(keys) - 1, len(keys) - 1, 0.0


def sample(clip, t):
    keys = clip.keys
    if t <= keys[0][0]:
        k0, k1, f = keys[0], keys[0], 0.0
    elif t >= keys[-1][0]:
        k0, k1, f = keys[-1], keys[-1], 0.0
    else:
        for a, b in zip(keys, keys[1:]):
            if a[0] <= t <= b[0]:
                k0, k1 = a, b
                f = (t - a[0]) / max(1e-6, b[0] - a[0])
                break
    f = ease(k1[2], f)
    A, B = k0[1], k1[1]
    out = {}
    fa, fb = A.get("fk", {}), B.get("fk", {})
    out["fk"] = {}
    for bone in set(fa) | set(fb):
        if bone == "loc":
            continue
        out["fk"][bone] = _slerp(_q(fa.get(bone, (0, 0, 0))), _q(fb.get(bone, (0, 0, 0))), f)
    out["loc"] = _lerp(fa.get("loc", (0, 0, 0)), fb.get("loc", (0, 0, 0)), f)
    for side in ("wR", "wL"):
        out[side] = _target_lerp(A.get(side), B.get(side), f)
    out["two"] = B.get("two", False) if f >= 0.5 else A.get("two", False)
    out["draw"] = A.get("draw", 0.0) + (B.get("draw", 0.0) - A.get("draw", 0.0)) * f
    if A.get("feet") is None or B.get("feet") is None:
        out["feet"] = None
    else:
        out["feet"] = {}
    for s in (("L", "R") if out["feet"] is not None else ()):
        a, b = A["feet"][s], B["feet"][s]
        lift = B.get("lift", {}).get(s, 0.0)
        moved = math.hypot(b[0] - a[0], b[1] - a[1])
        if moved > 0.02 and not lift:
            lift = 0.05            # a foot that changes place steps (lifts) instead of sliding
        if lift:
            # a step: the foot leaves the ground, travels while it is up and sets down (raw fraction, so the foot
            # is planted and still at both ends)
            fr = (t - k0[0]) / max(1e-6, k1[0] - k0[0]) if k1 is not k0 else 0.0
            fh = max(0.0, min(1.0, (fr - 0.18) / 0.64))
            fh = fh * fh * (3 - 2 * fh)
            v = list(_lerp(a, b, fh))
            v[2] += math.sin(math.pi * fr) * lift
        else:
            v = list(_lerp(a, b, f))
        out["feet"][s] = v
    out["hands"] = {s: hands.blend(_hand_of(A.get("hands", {}).get(s), s), _hand_of(B.get("hands", {}).get(s), s), f)
                    for s in ("L", "R")}
    la, lb = A.get("lash"), B.get("lash")
    if la or lb:
        la = la or [(0, 0, 0)] * rig.LASH_BONES
        lb = lb or [(0, 0, 0)] * rig.LASH_BONES
        out["lash"] = [_slerp(_q(x), _q(y), f) for x, y in zip(la, lb)]
    return out


# ------------------------------------------------------------------ solving one frame
def weapon_frame(ps, gen):
    """(origin, rotation) of a held weapon's canonical frame in character space."""
    g = grips.GRIPS[gen]
    sock = g["socket"]
    D = ps.D[sock]
    origin = ps.P[sock] + D @ Vector(g.get("offset", (0, 0, 0)))
    return origin, D @ grips.mount_q(gen)


def weapon_point(ps, gen, canonical):
    o, q = weapon_frame(ps, gen)
    return o + q @ Vector(canonical)


def _socket_rot_for(gen, weapon_q, side):
    """Socket world rotation that puts a weapon's canonical frame at weapon_q."""
    if gen and gen in grips.GRIPS and grips.GRIPS[gen]["socket"] == ("socket_weapon" if side == "R" else "socket_offhand"):
        return weapon_q @ grips.mount_q(gen).inverted()
    return weapon_q


def _socket_pos_for(gen, p, q_sock, side):
    g = grips.GRIPS.get(gen) if gen else None
    if g and "offset" in g and g["socket"] == ("socket_weapon" if side == "R" else "socket_offhand"):
        return Vector(p) - q_sock @ Vector(g["offset"])
    return Vector(p)


def solve(clip, s, gen, arms=None):
    """One frame. With `arms` (interpolated key solutions), the arms take those joint rotations and only the
    contact-bound hands (second hand on the weapon, the string hand) are solved here."""
    pose = dict(s["fk"])
    pose["loc"] = s["loc"]
    ps = fk.Posed(pose)
    for side in (("L", "R") if s["feet"] else ()):
        x, y, z, yaw, pitch, toe = s["feet"][side]
        if abs(pitch) > 0.5:
            # a rolling foot pivots about the ball (heel up) or the heel (toes up): on the ground it rolls on that
            # point, and in a low step the ankle never drops below the height that keeps it above the floor
            off = fk.BALL_OFF if pitch > 0 else fk.HEEL_OFF
            off = Vector((off.x * (1 if side == "L" else -1), off.y, off.z))
            contact = Vector((x, y, AZ_GROUND)) + Quaternion((0, 0, 1), math.radians(yaw)) @ off
            a = fk.ankle_for(contact, "ball" if pitch > 0 else "heel", yaw, pitch, side)
            if z < AZ_GROUND + 0.012:
                x, y, z = a.x, a.y, max(z, a.z)
            else:
                z = max(z, a.z)
        fk.solve_leg(ps, side, (x, y, z), yaw, pitch, toe)
    held_side = None
    if gen and gen in grips.GRIPS:
        held_side = "R" if grips.GRIPS[gen]["socket"] == "socket_weapon" else "L"
    # the hand that holds the weapon first (the second hand and the bow string follow the weapon)
    order = ["R", "L"] if held_side != "L" else ["L", "R"]
    if arms:
        for b2, q in arms.items():
            ps.R[b2] = q.copy()
        ps.update()
        contact = []
        for side in order:
            if side != held_side and gen and s["two"] and "second" in grips.GRIPS[gen]:
                contact.append(side)
            elif side != held_side and gen and grips.GRIPS[gen]["kind"] == "bow" and s["draw"] >= 0.05:
                contact.append(side)            # on the string once the arrow is nocked
        if contact:
            s2 = dict(s)
            for side in order:
                if side not in contact:
                    s2["w" + side] = None           # keep the interpolated arm
            _solve_arms(ps, s2, gen, held_side, [sd for sd in order if sd in contact])
        return _finish_pose(ps, s)
    soft = False
    if soft:
        # rest poses (guards, carries): settle the weapon up to ~12 deg from the authored angle where both wrists
        # are more comfortable, as a real person settles a heavy weapon
        base = _snapshot(ps)
        tgt0 = s["w" + held_side]
        best = None
        for ax, ang in ((None, 0.0), ((1, 0, 0), 12.0), ((1, 0, 0), -12.0), ((0, 0, 1), 12.0), ((0, 0, 1), -12.0)):
            t = dict(tgt0)
            if ax is not None:
                t["d"] = tuple(Quaternion(Vector(ax), math.radians(ang)) @ Vector(tgt0["d"]))
                t["q"] = None
            s2 = dict(s)
            s2["w" + held_side] = t
            _solve_arms(ps, s2, gen, held_side, order)
            cost = sum(_hand_cost(ps, sd, Vector((s2["w" + sd] or {}).get("pole", (0, 0.3, -1)))) for sd in ("L", "R"))
            if best is None or cost < best[0]:
                best = (cost, _snapshot(ps))
            _restore(ps, base)
        _restore(ps, best[1])
    else:
        _solve_arms(ps, s, gen, held_side, order)
    return _finish_pose(ps, s)


def _solve_arms(ps, s, gen, held_side, order):
    for side in order:
        tgt = s["w" + side]
        if side != held_side and gen and s["two"] and "second" in grips.GRIPS[gen]:
            sec = grips.GRIPS[gen]["second"]
            o, q = weapon_frame(ps, gen)
            pos = o + q @ Vector(sec["pos"])
            pole = tgt["pole"] if tgt else (0.5 if side == "L" else -0.5, 0.4, -1.0)
            # the second hand closes on the same handle (its index toward the point, the handle crossing its palm
            # at the same angle) but comes from its own side: its roll about the handle is solved for its own
            # straight wrist, like the first hand's
            d = q @ Vector((0, -1, 0))
            _solve_hand(ps, side, gen, {"p": tuple(pos), "d": tuple(d), "q": None, "lock": False, "pole": pole},
                        mount=grips.mount_q(gen))
            continue
        if side != held_side and gen and grips.GRIPS[gen]["kind"] == "bow" and s["draw"] > 0.0:
            g = grips.GRIPS[gen]
            o, q = weapon_frame(ps, gen)
            nock = o + q @ Vector(g["nock"])
            back = q @ Vector((0, 1, 0))                       # from the bow toward the string side (the archer)
            pos = nock + back * (g["draw"] * s["draw"])
            # the string hand: the string lies in the first joints of three hooked fingers, the index finger
            # above the arrow, so the hand's index side faces up the string; its roll is solved for a straight
            # wrist and the elbow sits out behind at about shoulder height
            up = q @ Vector((0, 0, 1))                          # the bow's upper limb (model +Z)
            pole = tgt["pole"] if tgt else (-0.5, 0.8, 0.15)
            _solve_hand(ps, side, None, {"p": tuple(pos), "d": tuple(up), "q": None, "lock": False, "pole": pole,
                                         "e_pref": None})
            continue
        if tgt is None:
            continue
        _solve_hand(ps, side, gen if side == held_side else None, tgt,
                    mount=grips.mount_q(gen) if side == held_side else None)


def _finish_pose(ps, s):
    out = ps.pose()
    for side in ("L", "R"):
        for b, v in s["hands"][side].items():
            out[b] = fk.q_of(v)
    if "lash" in s:
        for i, q in enumerate(s["lash"]):
            out["lash_%02d" % (i + 1)] = q
    return out


def _perp_any(d):
    d = Vector(d).normalized()
    r = Vector((0, 0, -1)) if abs(d.z) < 0.9 else Vector((0, -1, 0))
    return tuple((r - d * r.dot(d)).normalized())


def _snapshot(ps):
    return ({b: q.copy() for b, q in ps.R.items()}, ps.loc.copy())


def _restore(ps, snap):
    ps.R = {b: q.copy() for b, q in snap[0].items()}
    ps.loc = snap[1].copy()
    ps.update()


_PREV = {}     # side -> (elbow position, hand delta) of the previous frame: keeps the solution on one branch


def _hand_cost(ps, side, base_pole):
    ja = fk.joint_angles(ps, side)
    c = max(0.0, abs(ja["wrist_flex"]) - 12.0) ** 2 + 3.0 * max(0.0, abs(ja["wrist_dev"]) - 8.0) ** 2
    # elbow plausibility (chest frame): never inside the shoulder line toward the midline, not far above the
    # shoulder unless the hand is up there too, and close to the authored elbow direction
    k = 1.0 if side == "L" else -1.0
    inv = ps.D["chest"].inverted()
    sh = inv @ (ps.P["upperarm_" + side] - ps.P["chest"])
    el = inv @ (ps.P["forearm_" + side] - ps.P["chest"])
    hd = inv @ (ps.P["hand_" + side] - ps.P["chest"])
    inside = max(0.0, (sh.x - el.x) * k - 0.02)
    c += (inside * 100.0) ** 2 * 4.0
    up = max(0.0, el.z - max(sh.z, hd.z) - 0.02)
    c += (up * 100.0) ** 2 * 2.0
    e_dir = (ps.P["forearm_" + side] - ps.P["upperarm_" + side])
    w_dir = (ps.P["hand_" + side] - ps.P["upperarm_" + side])
    if w_dir.length > 1e-4 and e_dir.length > 1e-4:
        n = w_dir.normalized()
        a1 = e_dir - n * e_dir.dot(n)
        a2 = Vector(base_pole) - n * Vector(base_pole).dot(n)
        if a1.length > 1e-4 and a2.length > 1e-4:
            c += 0.15 * math.degrees(a1.angle(a2)) ** 1.5
    prev = _PREV.get(side)
    if prev is not None:
        # continuity: no jumping to another elbow branch or hand roll between frames (no pops)
        c += (100.0 * (ps.P["forearm_" + side] - prev[0]).length) ** 2 * 0.6
        c += 0.08 * math.degrees(ps.D["hand_" + side].rotation_difference(prev[1]).angle) ** 2
    return c


SWIVEL = [i * 22.5 for i in range(16)]


def _solve_hand(ps, side, gen, tgt, mount=None):
    """Place one hand: the weapon roll for the straightest wrist (unless locked) and the elbow swivel (rotation of the
    elbow about the shoulder-wrist line) for the most neutral wrist with a plausible elbow."""
    snap = _snapshot(ps)
    base_pole = Vector(tgt["pole"])
    axis = Vector(tgt["p"]) - ps.P["upperarm_" + side]
    best = None
    seeds = [None]
    if tgt.get("e_pref") is not None and not (tgt.get("lock") and tgt.get("q") is not None):
        seeds.append(Vector(tgt["e_pref"]))    # also start from "the forearm points where the edge should go"
    swivel = [0.0] if tgt.get("pole_lock") else SWIVEL
    for ang, seed in [(a, sd) for a in swivel for sd in seeds]:
        pole = Quaternion(axis.normalized(), math.radians(ang)) @ base_pole if axis.length > 1e-4 else base_pole
        t2 = dict(tgt, pole=tuple(pole))
        if tgt.get("lock") and tgt.get("q") is not None:
            q = tgt["q"]
        else:
            q = _auto_roll(ps, side, gen, t2, mount, seed)
        sock_q = q @ mount.inverted() if mount is not None else q
        pos = _socket_pos_for(gen, tgt["p"], sock_q, side)
        fk.solve_arm(ps, side, pos, sock_q, t2["pole"])
        cost = _hand_cost(ps, side, base_pole)
        if tgt.get("e_pref") is not None and tgt.get("strike", True):
            e_now = q @ Vector((0, 0, -1))
            cost += 3.0 * math.degrees(e_now.angle(Vector(tgt["e_pref"]))) ** 1.3
        if best is None or cost < best[0]:
            best = (cost, _snapshot(ps), ps.P["forearm_" + side].copy(), ps.D["hand_" + side].copy())
        _restore(ps, snap)
    _restore(ps, best[1])
    _PREV[side] = (best[2], best[3])


def _auto_roll(ps, side, gen, tgt, mount=None, seed=None):
    """The weapon's roll about its own direction that keeps the wrist straightest: the hand's axis (the socket's
    -Z, seen in the weapon's frame through its mount) lines up with the forearm. Two IK passes: guess, solve, read
    the forearm, settle."""
    d = Vector(tgt["d"]).normalized()
    hc = (mount.inverted() if mount is not None else Quaternion()) @ Vector((0, 0, -1))
    hc_perp = hc - Vector((0, -1, 0)) * hc.dot(Vector((0, -1, 0)))
    if hc_perp.length < 1e-4:
        hc_perp = Vector((0, 0, -1))
    sh = ps.P["upperarm_" + side]
    f = Vector(seed) if seed is not None else Vector(tgt["p"]) - sh

    def roll_for(fdir):
        u = fdir - d * fdir.dot(d)
        if u.length < 1e-4:
            u = Vector(_perp_any(d))
        u.normalize()
        q0 = fk.weapon_rot(d, Vector(_perp_any(d)))
        h0 = q0 @ hc_perp
        h0 = (h0 - d * h0.dot(d)).normalized()
        ang = math.atan2(d.dot(h0.cross(u)), h0.dot(u))
        return Quaternion(d, ang) @ q0
    q = roll_for(f)
    for _ in range(3):
        sock_q = q @ mount.inverted() if mount is not None else q
        pos = _socket_pos_for(gen, tgt["p"], sock_q, side)
        fk.solve_arm(ps, side, pos, sock_q, tgt["pole"])
        f = ps.P["hand_" + side] - ps.P["forearm_" + side]
        q = roll_for(f)
    return q


def target(p, d=(0, -1, 0), e=(0, 0, -1), pole=None, via=None, lock=False, pole_lock=False):
    t = {"p": tuple(p), "d": tuple(d), "e": tuple(e) if e is not None else None, "lock": lock, "pole_lock": pole_lock}
    if pole is not None:
        t["pole"] = tuple(pole)
    if via is not None:
        t["via"] = tuple(via)
    return t


def key(base, **over):
    """A key: the stance's base key with fields replaced (fk merges bone by bone)."""
    k = {kk: (dict(v) if isinstance(v, dict) else v) for kk, v in base.items()}
    for kk, v in over.items():
        if kk == "fk":
            k["fk"] = {**base.get("fk", {}), **v}
        elif kk == "feet":
            k["feet"] = None if v is None else {**(base.get("feet") or {}), **v}
        elif kk == "hands":
            k["hands"] = {**base.get("hands", {}), **v}
        else:
            k[kk] = v
    return k


def rot_about(v, axis, deg):
    return tuple(Quaternion(Vector(axis).normalized(), math.radians(deg)) @ Vector(v))
