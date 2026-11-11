"""Shared hand-pose library (PROPORTIONS_AND_WEAPON_ANIMATION.md section 4: "finger rotations as data").

A hand pose is finger-bone rotations in the pose convention (poses.py), written for the RIGHT hand; left hands use
poses.mirror(). Grips around a handle are solved, not hand-tuned: each finger chain is wrapped around a circle of the
handle's radius centred on the socket (the grip point in the palm), so the fingers close on the handle with no gap
and never pass through it. Thumb shapes are per grip.

At rest the right hand hangs with its palm facing +X (the body), fingers down, index at the front (-Y). Curling a
finger toward the palm is a rotation about Y; in the pose convention that is NEGATIVE y for the right hand
("y+ swings a hanging bone toward the character's right").
"""
import math

from mathutils import Vector

from lib import rig

FINGER_HALF = {"index": 0.0105, "fingers": 0.012}   # finger half-thickness (palm side to back)
_CHAINS = ("index", "fingers")


def _bone(name):
    return Vector(rig.BONES[name][1]), Vector(rig.BONES[name][2])


def wrap(radius, side="R", tight=0.0):
    """Curl angles (deg, per segment, positive = toward the palm) that close each finger chain around a handle of
    `radius` centred on the hand's socket. tight: extra curl on the last joints (a firmer grip)."""
    k = -1.0 if side == "R" else 1.0
    sock = Vector(rig.BONES["socket_weapon" if side == "R" else "socket_offhand"][1])
    out = {}
    for ch in _CHAINS:
        base, _ = _bone("%s_01_%s" % (ch, side))
        lens = [(_bone("%s_%02d_%s" % (ch, i, side))[1] - _bone("%s_%02d_%s" % (ch, i, side))[0]).length
                for i in (1, 2, 3)]
        # 2D in the hand's curl plane: u = toward the palm, v = up
        def to2(p):
            return (k * -(p.x - base.x), p.z - base.z)
        C = to2(sock)
        R = radius + FINGER_HALF[ch] + 0.002
        P = (0.0, 0.0)
        heading = -math.pi / 2          # pointing down
        angles = []
        for i, l in enumerate(lens):
            # points Q with |Q-P| = l and |Q-C| = R; take the smallest curl that lands on the circle
            dx, dy = C[0] - P[0], C[1] - P[1]
            d = math.hypot(dx, dy)
            best = None
            if abs(l - R) <= d <= l + R and d > 1e-6:
                a = (l * l - R * R + d * d) / (2 * d)
                h = math.sqrt(max(0.0, l * l - a * a))
                mx, my = P[0] + a * dx / d, P[1] + a * dy / d
                for sgn in (1, -1):
                    qx, qy = mx + sgn * h * dy / d, my - sgn * h * dx / d
                    th = math.atan2(qy - P[1], qx - P[0])
                    turn = (th - heading) % (2 * math.pi)       # CCW = toward the palm
                    if turn > math.pi * 1.5:
                        turn -= 2 * math.pi
                    if best is None or (0.0 <= turn < best[0]) or best[0] < 0.0 <= turn:
                        best = (turn, th, (qx, qy))
            if best is None or best[0] < 0.0:
                # can't reach the circle at this length: curl toward the handle
                th = math.atan2(C[1] - P[1], C[0] - P[0])
                turn = max(0.0, min(math.radians(100), ((th - heading) % (2 * math.pi)) - math.radians(25)))
                th = heading + turn
                best = (turn, th, (P[0] + l * math.cos(th), P[1] + l * math.sin(th)))
            turn = max(0.0, min(math.radians(110), best[0]))
            heading += turn
            P = (P[0] + l * math.cos(heading), P[1] + l * math.sin(heading))
            angles.append(math.degrees(turn))
        if tight:
            angles[1] += tight
            angles[2] += tight * 0.6
        out[ch] = angles
    return out


def _fingers(curls, thumb, side="R", spread=0.0):
    """Pose dict from per-segment curls {'index': (a, b, c), 'fingers': (...)} and thumb rotations
    ((x, y, z) x3, right hand). spread: index fans forward (deg)."""
    p = {}
    for ch, angs in curls.items():
        for i, a in enumerate(angs):
            p["%s_%02d_R" % (ch, i + 1)] = (spread if (ch == "index" and i == 0) else 0.0, -a, 0.0)
    for i, r in enumerate(thumb):
        p["thumb_%02d_R" % (i + 1)] = r
    return p


# Thumb shapes (right hand): (thumb_01, thumb_02, thumb_03) world-axis rotations.
THUMB_WRAP = ((10.0, -38.0, -18.0), (0.0, -30.0, 0.0), (0.0, -35.0, 0.0))      # over the index: hammer grip
THUMB_ALONG = ((-8.0, -22.0, -10.0), (0.0, -10.0, 0.0), (0.0, -8.0, 0.0))      # along the handle: handshake
THUMB_RELAX = ((0.0, -8.0, -6.0), (0.0, -10.0, 0.0), (0.0, -10.0, 0.0))
THUMB_OPEN = ((-12.0, 14.0, 10.0), (0.0, 4.0, 0.0), (0.0, 4.0, 0.0))
THUMB_TUCK = ((14.0, -40.0, -25.0), (0.0, -40.0, 0.0), (0.0, -30.0, 0.0))
THUMB_PINCH = ((-6.0, -30.0, -20.0), (0.0, -20.0, 0.0), (0.0, -15.0, 0.0))


def _lib():
    L = {}
    L["relaxed"] = _fingers({"index": (10, 14, 8), "fingers": (14, 20, 12)}, THUMB_RELAX)
    L["open"] = _fingers({"index": (0, 2, 2), "fingers": (2, 4, 2)}, THUMB_OPEN, spread=-6)
    L["fist"] = _fingers({"index": (88, 100, 60), "fingers": (90, 102, 62)}, THUMB_WRAP)
    for name, r, thumb, tight in (("grip_sword", 0.0155, THUMB_ALONG, 0.0), ("grip_dagger", 0.0155, THUMB_WRAP, 6.0),
                                  ("grip_haft", 0.0175, THUMB_WRAP, 4.0), ("grip_heavy", 0.019, THUMB_WRAP, 4.0),
                                  ("grip_staff", 0.0175, THUMB_WRAP, 0.0), ("grip_whip", 0.0155, THUMB_WRAP, 0.0),
                                  ("grip_javelin", 0.013, THUMB_ALONG, 0.0), ("grip_xbow", 0.017, THUMB_WRAP, 0.0)):
        L[name] = _fingers(wrap(r, tight=tight), thumb)
    w = wrap(0.019)
    L["grip_bow"] = _fingers({"index": [a * 0.8 for a in w["index"]], "fingers": [a * 0.85 for a in w["fingers"]]},
                             THUMB_ALONG)     # relaxed bow hand: the fingers don't strangle the grip
    L["draw"] = _fingers({"index": (12, 72, 38), "fingers": (14, 78, 44)}, THUMB_TUCK)
    L["release"] = _fingers({"index": (4, 10, 6), "fingers": (8, 16, 10)}, THUMB_RELAX, spread=-4)
    L["pinch"] = _fingers({"index": (34, 62, 26), "fingers": (70, 90, 60)}, THUMB_PINCH)
    L["pen"] = _fingers({"index": (6, 4, 2), "fingers": wrap(0.012)["fingers"]}, THUMB_ALONG)
    L["support"] = _fingers({"index": (22, 26, 12), "fingers": (26, 30, 16)}, THUMB_OPEN)
    L["push"] = _fingers({"index": (-4, 0, 0), "fingers": (-2, 0, 0)}, THUMB_OPEN, spread=-10)
    L["grasp"] = _fingers({"index": (42, 55, 40), "fingers": (46, 60, 44)}, THUMB_PINCH)
    L["trigger"] = _fingers({"index": (40, 48, 22), "fingers": wrap(0.017)["fingers"]}, THUMB_WRAP)
    return L


LIB = _lib()


def pose(name, side="R"):
    """Finger rotations for a named hand pose on one side."""
    from .poses import mirror
    p = dict(LIB[name])
    return p if side == "R" else mirror(p)


def blend(a, b, f):
    """Linear blend of two finger poses (same keys)."""
    out = {}
    for k in set(a) | set(b):
        va, vb = a.get(k, (0, 0, 0)), b.get(k, (0, 0, 0))
        out[k] = tuple(x + (y - x) * f for x, y in zip(va, vb))
    return out
