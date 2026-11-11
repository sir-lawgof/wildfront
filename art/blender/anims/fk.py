"""Forward and inverse kinematics on the shared rig (PROPORTIONS_AND_WEAPON_ANIMATION.md P3-P6).

Pure maths (mathutils), matching how bake.py turns a pose into Blender keys, so tools and IK see exactly what the
game plays:
  * a pose maps bone -> R, a rotation about the WORLD axes at the bone's head, applied on top of the parent's pose
    (poses.py), plus "loc", a world offset of the hips;
  * the delta of a bone (its world rotation relative to rest) is D[b] = D[parent] @ R[b], and its head moves with
    its parent: P[b] = P[parent] + D[parent] @ (rest_head[b] - rest_head[parent]).
Anything attached to a bone at rest position q is at P[b] + D[b] @ (q - rest_head[b]).

IK: two-bone limb solvers for arms (to a socket frame: a weapon grip) and legs (to an ankle position and foot yaw).
Both put the twist in the right place: the elbow and knee hinge stays a hinge, and forearm pronation absorbs the
hand's twist so the wrist only flexes and deviates (check_animations measures what is left).
"""
import math

from mathutils import Euler, Matrix, Quaternion, Vector

from lib import rig

REST = {b: Vector(v[1]) for b, v in rig.BONES.items()}
TAIL = {b: Vector(v[2]) for b, v in rig.BONES.items()}
PARENT = {b: v[0] for b, v in rig.BONES.items()}
ORDER = list(rig.BONES.keys())
ANIMATED = [b for b in ORDER if not rig.is_socket(b)]
IDENT = Quaternion()


def q_of(v):
    """Pose value -> Quaternion. Accepts (x, y, z) degrees (world-axis Euler XYZ), a Quaternion or a Matrix."""
    if isinstance(v, Quaternion):
        return v.copy()
    if isinstance(v, Matrix):
        return v.to_quaternion()
    return Euler([math.radians(a) for a in v], "XYZ").to_quaternion()


def deg_of(q):
    e = q.to_euler("XYZ")
    return tuple(math.degrees(a) for a in e)


class Posed:
    """World deltas (D) and head positions (P) of every bone for one pose."""

    def __init__(self, pose):
        self.R = {}
        for b in ORDER:
            self.R[b] = q_of(pose[b]) if b in pose else IDENT.copy()
        self.loc = Vector(pose.get("loc", (0.0, 0.0, 0.0)))
        self.update()

    def update(self, start=None):
        self.D = getattr(self, "D", {})
        self.P = getattr(self, "P", {})
        for b in ORDER:
            p = PARENT[b]
            if p is None:
                self.D[b] = self.R[b].copy()
                self.P[b] = REST[b].copy()
                continue
            self.D[b] = self.D[p] @ self.R[b]
            self.P[b] = self.P[p] + self.D[p] @ (REST[b] - REST[p])
            if b == "hips":
                self.P[b] += self.D["root"] @ self.loc

    def point(self, bone, rest_pt):
        """World position of a point attached to `bone` (given at rest)."""
        return self.P[bone] + self.D[bone] @ (Vector(rest_pt) - REST[bone])

    def tail(self, bone):
        return self.point(bone, TAIL[bone])

    def set_delta(self, bone, d):
        """Set a bone's world delta (keeps its parent), updating the relative rotation."""
        p = PARENT[bone]
        self.R[bone] = (self.D[p].inverted() @ d) if p else d.copy()

    def pose(self):
        out = {b: self.R[b].copy() for b in ANIMATED}
        out["loc"] = self.loc.copy()
        return out


def rot_between(a, b):
    a, b = Vector(a).normalized(), Vector(b).normalized()
    return a.rotation_difference(b)


def frame(axis, ref):
    """Orthonormal frame (as a Matrix, columns = axis, ref', axis x ref') with axis exact and ref orthogonalised."""
    a = Vector(axis).normalized()
    r = Vector(ref) - a * Vector(ref).dot(a)
    if r.length < 1e-6:
        r = Vector((0.0, 0.0, 1.0)) if abs(a.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        r = r - a * r.dot(a)
    r.normalize()
    return Matrix((a, r, a.cross(r))).transposed()


def swing_twist(q, axis):
    """q = swing @ twist, twist about `axis` (applied first)."""
    axis = Vector(axis).normalized()
    v = Vector((q.x, q.y, q.z))
    p = axis * v.dot(axis)
    twist = Quaternion((q.w, p.x, p.y, p.z))
    if twist.magnitude < 1e-9:
        twist = Quaternion()
    twist.normalize()
    swing = q @ twist.inverted()
    return swing, twist


def twist_angle(twist, axis):
    ang = twist.angle
    if Vector((twist.x, twist.y, twist.z)).dot(axis) < 0:
        ang = -ang
    if ang > math.pi:
        ang -= 2 * math.pi
    if ang < -math.pi:
        ang += 2 * math.pi
    return ang


def _two_bone(S, T, l1, l2, pole):
    """Mid-joint position for a two-bone chain from S reaching toward T, bending toward `pole`. Returns
    (mid, reached_target_position)."""
    d = T - S
    dist = d.length
    lo, hi = abs(l1 - l2) + 1e-4, l1 + l2 - 1e-4
    n = d.normalized() if dist > 1e-6 else Vector((0, 0, -1))
    dc = max(lo, min(hi, dist))
    a = math.acos(max(-1.0, min(1.0, (l1 * l1 + dc * dc - l2 * l2) / (2 * l1 * dc))))
    m = Vector(pole) - n * Vector(pole).dot(n)
    if m.length < 1e-6:
        m = Vector((0, 1, 0)) - n * n.y
    m.normalize()
    mid = S + (n * math.cos(a) + m * math.sin(a)) * l1
    return mid, S + n * dc


# Rest hinge frames: (bone, child, hinge axis at rest). Elbows bend forward (hinge -X), knees backward (hinge +X).
_HINGE = {"arm": Vector((-1.0, 0.0, 0.0)), "leg": Vector((1.0, 0.0, 0.0))}
PRONATION_LIMIT = math.radians(95.0)
ELBOW_MAX = 148.0      # degrees of flexion the IK will use (anatomical ~150)
KNEE_MAX = 148.0


def solve_arm(ps, side, sock_pos, sock_rot, pole, clav=None):
    """Place the hand so its socket (socket_weapon / socket_offhand) sits at sock_pos with world rotation
    sock_rot (Quaternion; the socket's rest basis is the identity). clav: optional clavicle rotation (Quaternion)
    relative to the chest; default lifts and protracts the clavicle a little for high and forward reaches.
    Updates ps in place. Returns the distance by which the hand fell short."""
    s = side
    ua, fa, hd = "upperarm_" + s, "forearm_" + s, "hand_" + s
    sock = "socket_weapon" if s == "R" else "socket_offhand"
    sock_rot = q_of(sock_rot)
    if clav is None:
        ps.update()
        sh = ps.P[ua]
        up = max(0.0, min(1.0, (Vector(sock_pos).z - sh.z + 0.05) / 0.35))
        fwd = max(0.0, min(1.0, -(ps.D["chest"].inverted() @ (Vector(sock_pos) - sh)).y / 0.5))
        k = 1.0 if s == "L" else -1.0
        clav = Euler((math.radians(-8.0 * fwd), math.radians(-16.0 * up * k), math.radians(8.0 * fwd * k)),
                     "XYZ").to_quaternion()
    ps.R["clavicle_" + s] = q_of(clav)
    ps.update()
    l1 = (REST[fa] - REST[ua]).length
    l2 = (REST[hd] - REST[fa]).length
    D_hand = sock_rot
    W = Vector(sock_pos) - D_hand @ (REST[sock] - REST[hd])
    S = ps.P[ua]
    # elbow flexion limit: the wrist can't come closer to the shoulder than a 148-degree elbow allows
    dmin = math.sqrt(l1 * l1 + l2 * l2 - 2 * l1 * l2 * math.cos(math.radians(180 - ELBOW_MAX)))
    if (W - S).length < dmin:
        W = S + ((W - S).normalized() if (W - S).length > 1e-6 else Vector((0, -1, 0))) * dmin
    E, Wr = _two_bone(S, W, l1, l2, pole)
    short = (W - Wr).length
    a0 = (REST[fa] - REST[ua]).normalized()
    f0 = (REST[hd] - REST[fa]).normalized()
    a1 = (E - S).normalized()
    f1 = (Wr - E).normalized()
    h1 = a1.cross(f1)
    if h1.length < 1e-5:  # straight arm: keep the hinge where the pole puts it
        h1 = a1.cross(Vector(pole).normalized())
    h1.normalize()
    # Rest frame: the elbow hinge axis is -X for both arms (forearms bend forward).
    F0 = frame(a0, _HINGE["arm"])
    F1 = frame(a1, h1)
    D_up = (F1 @ F0.inverted()).to_quaternion()
    D_fore = rot_between(D_up @ f0, f1) @ D_up
    # Pronation: move the hand's twist about the forearm into the forearm, within the forearm's range.
    rel = D_fore.inverted() @ D_hand
    swing, twist = swing_twist(rel, f0)
    ang = twist_angle(twist, f0)
    ang = max(-PRONATION_LIMIT, min(PRONATION_LIMIT, ang))
    tw = Quaternion(f0, ang)
    D_fore = D_fore @ tw
    ps.set_delta(ua, D_up)
    ps.D[ua] = D_up
    ps.set_delta(fa, D_fore)
    ps.D[fa] = D_fore
    ps.set_delta(hd, D_hand)
    ps.update()
    return short


# Foot geometry at rest relative to the ankle (left side; mirror x): the ball of the foot and the heel's contact.
BALL_OFF = Vector((0.006, rig.BALL_Y, 0.022 - rig.ANKLE_Z))
HEEL_OFF = Vector((0.0, rig.HEEL_Y, -rig.ANKLE_Z))


def ankle_for(contact, pivot, yaw=0.0, pitch=0.0, side="L"):
    """Ankle position that keeps a contact point (the "ball" or the "heel") planted at `contact` while the foot is
    turned `yaw` and pitched `pitch` (+ heel up) about it."""
    off = BALL_OFF if pivot == "ball" else HEEL_OFF
    if side == "R":
        off = Vector((-off.x, off.y, off.z))
    q = Quaternion((0, 0, 1), math.radians(yaw)) @ Quaternion((1, 0, 0), math.radians(pitch))
    return Vector(contact) - q @ off


def solve_leg(ps, side, ankle, yaw=0.0, pitch=0.0, toe=0.0, pole=None):
    """Place the ankle at `ankle` with the foot turned `yaw` degrees (about Z; + = toes toward the character's
    left) and pitched `pitch` degrees (+ = heel up). toe: toe bend (degrees, + = toes bent up relative to the
    foot, as at toe-off)."""
    s = side
    th, sh, ft = "thigh_" + s, "shin_" + s, "foot_" + s
    ps.update()
    l1 = (REST[sh] - REST[th]).length
    l2 = (REST[ft] - REST[sh]).length
    yawq = Quaternion((0, 0, 1), math.radians(yaw))
    if pole is None:
        pole = yawq @ Vector((0.0, -1.0, 0.0))     # knees point where the foot points
    S = ps.P[th]
    A = Vector(ankle)
    dmin = math.sqrt(l1 * l1 + l2 * l2 - 2 * l1 * l2 * math.cos(math.radians(180 - KNEE_MAX)))
    if (A - S).length < dmin:
        A = S + (A - S).normalized() * dmin
    E, Ar = _two_bone(S, A, l1, l2, pole)
    a0 = (REST[sh] - REST[th]).normalized()
    f0 = (REST[ft] - REST[sh]).normalized()
    a1 = (E - S).normalized()
    f1 = (Ar - E).normalized()
    h1 = a1.cross(f1)
    if h1.length < 1e-5:
        h1 = Vector(pole).normalized().cross(a1)
    h1.normalize()
    F0 = frame(a0, _HINGE["leg"])
    F1 = frame(a1, h1)
    D_th = (F1 @ F0.inverted()).to_quaternion()
    D_sh = rot_between(D_th @ f0, f1) @ D_th
    D_ft = yawq @ Quaternion((1, 0, 0), math.radians(pitch))           # + lifts the heel (toes go down)
    ps.set_delta(th, D_th)
    ps.D[th] = D_th
    ps.set_delta(sh, D_sh)
    ps.D[sh] = D_sh
    ps.set_delta(ft, D_ft)
    ps.D[ft] = D_ft
    ps.R["toes_" + s] = Quaternion((1, 0, 0), math.radians(-toe))     # + bends the toes up (toe-off)
    ps.update()
    return (Vector(ankle) - Ar).length


def weapon_rot(direction, edge):
    """World rotation of a weapon's canonical frame (handle along Y, point toward -Y, true edge toward -Z) so its
    point aims along `direction` and its true edge faces `edge` (orthogonalised)."""
    d = Vector(direction).normalized()
    e = Vector(edge) - d * Vector(edge).dot(d)
    e.normalize()
    ey, ez = -d, -e
    ex = ey.cross(ez)
    return Matrix((ex, ey, ez)).transposed().to_quaternion()


def joint_angles(ps, side):
    """Elbow flexion, wrist flexion and deviation (degrees) and forearm pronation for one arm."""
    s = side
    ua, fa, hd = "upperarm_" + s, "forearm_" + s, "hand_" + s
    u = ps.D[ua] @ (REST[fa] - REST[ua]).normalized()
    f = ps.D[fa] @ (REST[hd] - REST[fa]).normalized()
    elbow = math.degrees(u.angle(f)) if u.length and f.length else 0.0
    # bend direction must be forward of the upper arm (no hyperextension): hinge sign in the upper arm frame
    hinge = ps.D[ua].inverted() @ u.cross(f)
    hyper = elbow > 8.0 and hinge.x > 0.0     # rest hinge for a forward bend is -X
    rel = ps.D[fa].inverted() @ ps.D[hd]
    f0 = (REST[hd] - REST[fa]).normalized()
    swing, twist = swing_twist(rel, f0)
    hand_dir = swing @ f0
    k = 1.0 if s == "L" else -1.0
    # palm faces -X (left) / +X (right) at rest: flexion swings the fingers toward the palm, deviation toward
    # the thumb (front, -Y) or little finger (back, +Y)
    flex = math.degrees(math.atan2(-k * hand_dir.x, -hand_dir.z))
    dev = math.degrees(math.atan2(-hand_dir.y, -hand_dir.z))
    pron = math.degrees(twist_angle(twist, f0))
    return {"elbow": elbow, "hyper": hyper, "wrist_flex": flex, "wrist_dev": dev, "wrist_twist": pron}


def knee_angle(ps, side):
    s = side
    th, sh, ft = "thigh_" + s, "shin_" + s, "foot_" + s
    a = ps.D[th] @ (REST[sh] - REST[th]).normalized()
    b = ps.D[sh] @ (REST[ft] - REST[sh]).normalized()
    ang = math.degrees(a.angle(b))
    hinge = ps.D[th].inverted() @ a.cross(b)
    return ang, ang > 8.0 and hinge.x < 0.0
