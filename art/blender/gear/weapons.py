"""Weapon, off-hand, back-slot and ammo generators (PROPORTIONS_AND_WEAPON_ANIMATION.md P3).

Real-world sizes (at most 1.1x; docs/animation/P0_AUDIT.md section 4) and real grip thickness (3.1-3.8 cm, so a hand
with fingers can close around it). Every weapon is modelled in its CANONICAL grip frame: the origin is the primary
grip (the centre of the closed hand), the handle runs along Y, the point / head toward -Y, the true edge (the
cutting edge on the knuckle side of a handshake grip, the axe's bit, the hammer's face) toward -Z. anims/grips.py
holds each weapon's mount (which hand or forearm, the angle the handle crosses the palm), its second grip and its
tip; Gear.finish applies the mount, so the client snaps parts to sockets with no offsets in code.
Tier silhouette: guards/bands in the trim colour from tier 4, spikes and glowing accents from tier 6."""
import math

from mathutils import Matrix, Vector

from lib.mesh import T, R

from .common import PLANE_YZ, Gear, blade, prism, spike

GEM_BY_TIER = {1: "gem.yellow", 2: "gem.blue", 3: "gem.green", 4: "gem.purple", 5: "gem.white", 6: None, 7: None}
GRIP_R = 0.0155     # sword / dagger grip radius (3.1 cm across)
HAFT_R = 0.0175     # axe / hammer / staff haft


def _gem(g):
    return GEM_BY_TIER.get(g.tier) or g.s("accent", "gem.white")


def _hilt(g, m, grip_back=0.065, guard_y=-0.055, guard_h=0.15, guard_sw=None, pommel=True):
    m.cyl((0, grip_back, 0), (0, guard_y, 0), GRIP_R, sw="grip", sides=6)
    gsw = guard_sw or (g.s("trim") if g.trims else g.s("metal_dark", "metal.dark"))
    m.box((0, guard_y, 0), (0.03, 0.024, guard_h), gsw)
    if pommel:
        m.box((0, grip_back + 0.016, 0), (0.036, 0.032, 0.036), gsw)
    if g.spikes:
        for s in (1, -1):
            spike(m, (0, guard_y, s * guard_h / 2), (0, -0.4, s), 0.05, 0.014, g.s("accent", gsw))


# ------------------------------------------------------------------ melee
def dagger(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _hilt(g, m, 0.055, -0.05, 0.09)
    blade(m, (0, -0.055, 0), (0, -0.33, 0), 0.034, 0.010, g.s("base"), tip=0.3)
    return g.finish("weapon")


def scimitar(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _hilt(g, m, 0.065, -0.055, 0.12)
    # curves up toward the tip, so the convex (cutting) edge is the true edge, underneath
    blade(m, (0, -0.06, 0), (0, -0.84, 0), 0.04, 0.010, g.s("base"), curve=0.10, segs=4, tip=0.18, widen=1.3)
    return g.finish("weapon")


def longsword(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _hilt(g, m, 0.085, -0.058, 0.19)
    blade(m, (0, -0.064, 0), (0, -0.86, 0), 0.048, 0.011, g.s("base"), tip=0.14)
    if g.trims:
        m.box((0, -0.24, 0), (0.026, 0.24, 0.016), g.s("light"))  # fuller
    return g.finish("weapon")


def battleaxe(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    m.cyl((0, 0.07, 0), (0, -0.66, 0), HAFT_R, sw=g.s("wood", "wood.mid"), sides=6)
    m.box((0, 0.075, 0), (0.042, 0.03, 0.042), g.s("dark"))                     # knob below the hand
    # bearded bit on the true-edge side (-Z): it leads a downward chop
    head = [(-0.53, -0.02), (-0.65, -0.02), (-0.70, -0.20), (-0.56, -0.24), (-0.50, -0.11)]
    prism(m, head, 0.022, g.s("base"), g.s("dark"), mat=PLANE_YZ)
    m.box((0, -0.60, 0.0), (0.045, 0.11, 0.06), g.s("trim") if g.trims else g.s("dark"))
    if g.spikes:
        spike(m, (0, -0.66, 0), (0, -1, 0), 0.10, 0.022, g.s("accent", g.s("trim")))
    return g.finish("weapon")


def warhammer(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    m.cyl((0, 0.07, 0), (0, -0.62, 0), HAFT_R, sw=g.s("wood", "wood.mid"), sides=6)
    m.box((0, 0.075, 0), (0.042, 0.03, 0.042), g.s("dark"))
    m.box((0, -0.60, -0.015), (0.075, 0.075, 0.19), g.s("base"))
    m.box((0, -0.60, -0.115), (0.085, 0.085, 0.02), g.s("light"))   # striking face (true-edge side)
    spike(m, (0, -0.60, 0.08), (0, 0, 1), 0.10, 0.03, g.s("dark"))  # back spike
    if g.trims:
        m.box((0, -0.60, -0.015), (0.08, 0.08, 0.03), g.s("trim"))
    if g.spikes:
        spike(m, (0, -0.64, -0.015), (0, -1, 0), 0.08, 0.025, g.s("accent", g.s("trim")))
    return g.finish("weapon")


# ------------------------------------------------------------------ ranged
def _bow(g, m, half_h, bend, wood, tip_sw=None, r=0.024, spiky=False):
    """Limbs along Z, string on +Y (the archer's side), the D-shape bulging toward -Y. Mounted in the left hand by
    anims/grips.py (limbs along the hand's grip, string toward the archer)."""
    pts = [(0, 0.0, 0.0), (0, 0.02, half_h * 0.35), (0, bend * 0.55, half_h * 0.72), (0, bend, half_h)]
    for s in (1, -1):
        for a, b in zip(pts, pts[1:]):
            m.cyl((a[0], a[1], a[2] * s), (b[0], b[1], b[2] * s), r, sw=wood, sides=4)
        if tip_sw:
            m.box((0, bend + 0.01, half_h * s), (0.03, 0.04, 0.04), tip_sw)
        if spiky:
            spike(m, (0, bend * 0.55, half_h * 0.72 * s), (0, -0.6, 0.4 * s), 0.08, 0.016, tip_sw or wood)
    m.cyl((0, bend + 0.005, half_h), (0, bend + 0.005, -half_h), 0.004, sw="string", sides=3)
    m.cyl((0, 0.0, -0.055), (0, 0.0, 0.055), 0.019, sw="grip", sides=6)


def shortbow(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _bow(g, m, 0.60, 0.13, g.s("wood", "wood.mid"), g.s("trim") if g.trims else None, spiky=g.spikes)
    if g.spikes:
        m.gem((0, -0.025, 0.0), 0.028, g.s("accent"))
    return g.finish("weapon")


def longbow(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _bow(g, m, 0.90, 0.17, g.s("wood", "wood.mid"), g.s("trim") if g.trims else None, spiky=g.spikes)
    if g.spikes:
        m.gem((0, -0.025, 0.0), 0.028, g.s("accent"))
    return g.finish("weapon")


def _crossbow(g, m, k=1.0, wood=None, metal=None, gem=None):
    """Stock along Y (butt +Y, nose -Y), string and bolt on top (+Z). Origin = the trigger hand."""
    wood = wood or g.s("wood", "wood.mid")
    metal = metal or g.s("base")
    m.box((0, -0.10 * k, 0.03 * k), (0.045 * k, 0.62 * k, 0.05 * k), wood)             # stock
    m.box((0, 0.24 * k, 0.0), (0.05 * k, 0.16 * k, 0.09 * k), wood, taper=(1, 1))       # butt
    m.box((0, 0.03 * k, -0.035 * k), (0.012, 0.10 * k, 0.016), "metal.dark")           # trigger lever
    pts = [(-0.30, -0.33, 0.05), (-0.15, -0.38, 0.05), (0.0, -0.40, 0.05), (0.15, -0.38, 0.05), (0.30, -0.33, 0.05)]
    pts = [tuple(c * k for c in p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        m.cyl(a, b, 0.018 * k, sw=metal, sides=4)
    m.cyl(pts[0], (0, -0.06 * k, 0.06 * k), 0.004, sw="string", sides=3)
    m.cyl(pts[-1], (0, -0.06 * k, 0.06 * k), 0.004, sw="string", sides=3)
    m.box((0, -0.41 * k, 0.04 * k), (0.05 * k, 0.04 * k, 0.05 * k), metal)              # nose
    m.box((0, -0.45 * k, 0.0), (0.06 * k, 0.012, 0.012), "metal.dark")                 # stirrup
    if g.trims:
        m.box((0, -0.05 * k, 0.058 * k), (0.05 * k, 0.12 * k, 0.012), g.s("trim"))
    if gem or g.spikes:
        m.gem((0, -0.43 * k, 0.05 * k), 0.028 * k, gem or g.s("accent"))


def crossbow(v):
    g = Gear(v)
    _crossbow(g, g.part("socket_weapon"))
    return g.finish("weapon")


def throwing_knives(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    m.cyl((0, 0.06, 0), (0, -0.035, 0), 0.011, sw="grip", sides=4)
    m.loft([(0, 0.022, 0.022), (0.008, 0.022, 0.022)], sides=6, sw=g.s("dark"),
           mat=T(0, 0.07, 0) @ R(90, "X"))  # ring pommel
    blade(m, (0, -0.035, 0), (0, -0.22, 0), 0.032, 0.008, g.s("base"), tip=0.4)
    if g.spikes:
        m.gem((0, -0.035, 0), 0.018, g.s("accent"))
    return g.finish("weapon")


# ------------------------------------------------------------------ magic
def _staff_shaft(m, wood, top=0.65, bottom=-1.15, r=HAFT_R):
    """Shaft along Y in the canonical frame: head end at -top, butt at -bottom (the hand at the origin sits about
    1.0 above the butt, so the butt reaches the ground when the forearm is level)."""
    m.cyl((0, -bottom, 0), (0, -top, 0), r, sw=wood, sides=6)
    m.cyl((0, 0.05, 0), (0, -0.05, 0), r * 1.12, sw="grip", sides=6)


def _z_to_head(m, start):
    """Staff heads are drawn upright (+Z); turn everything added since `start` so +Z runs to the head (-Y)."""
    rot = Matrix.Rotation(math.radians(90), 3, "X")   # +Z -> -Y
    for i in range(start, len(m.verts)):
        m.verts[i] = rot @ Vector(m.verts[i])


def staff(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    wood = "bone" if g.tier == 7 else g.s("wood", "wood.mid")
    _staff_shaft(m, wood)
    start = len(m.verts)
    top = 0.65
    gem = _gem(g)
    if g.tier == 1:
        m.loft([(top - 0.02, 0.05, 0.05), (top + 0.08, 0.065, 0.065), (top + 0.14, 0.03, 0.03)], sides=6, sw=wood)
    elif g.tier == 2:
        m.loft([(top, 0.07, 0.07), (top + 0.035, 0.07, 0.07)], sides=6, sw=g.s("metal", "metal.grey"))
        m.gem((0, 0, top + 0.1), 0.05, gem)
    elif g.tier == 3:
        for a in range(3):
            ang = a * math.tau / 3
            m.cyl((0, 0, top), (math.cos(ang) * 0.06, math.sin(ang) * 0.06, top + 0.15), 0.015, sw=wood, sides=3)
        m.gem((0, 0, top + 0.13), 0.045, gem, h=0.09)
    elif g.tier == 4:
        for s in (1, -1):
            m.cyl((0, 0, top), (0.09 * s, 0, top + 0.12), 0.018, sw=g.s("trim"), sides=4)
            m.cyl((0.09 * s, 0, top + 0.12), (0.05 * s, 0, top + 0.22), 0.016, sw=g.s("trim"), sides=4)
        m.gem((0, 0, top + 0.12), 0.05, gem)
    elif g.tier == 5:
        m.loft([(top + 0.06, 0.085, 0.085), (top + 0.09, 0.085, 0.085)], sides=8, sw=g.s("trim"))
        m.loft([(top, 0.0, 0.0), (top + 0.07, 0.07, 0.07), (top + 0.15, 0.06, 0.06), (top + 0.2, 0.0, 0.0)],
               sides=6, sw=gem)
    elif g.tier == 6:
        star = []
        for i in range(8):
            r = 0.14 if i % 2 == 0 else 0.05
            ang = i * math.tau / 8 + math.pi / 2
            star.append((math.cos(ang) * r, math.sin(ang) * r + top + 0.14))
        prism(m, star, 0.04, g.s("accent"), mat=Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
        m.gem((0, 0, top + 0.14), 0.045, "gem.white")
    else:  # 7: horned wyrm skull
        m.box((0, -0.02, top + 0.07), (0.12, 0.16, 0.12), "bone")
        for s in (1, -1):
            spike(m, (0.05 * s, 0.03, top + 0.11), (0.5 * s, 0.4, 0.8), 0.18, 0.03, "bone")
        m.gem((0, -0.10, top + 0.08), 0.04, g.s("accent"))
    _z_to_head(m, start)
    return g.finish("weapon")


def wand(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    wood = "bone" if g.tier == 7 else g.s("wood", "wood.mid")
    m.cyl((0, 0.06, 0), (0, -0.29, 0), 0.010, 0.006, sw=wood, sides=6)
    m.cyl((0, 0.05, 0), (0, -0.03, 0), 0.012, sw="grip", sides=6)
    m.loft([(0, 0.014, 0.014), (0.016, 0.014, 0.014)], sides=6,
           sw=g.s("trim") if g.trims else g.s("metal", "metal.grey"), mat=T(0, -0.28, 0) @ R(90, "X"))
    m.gem((0, -0.32, 0), 0.022, _gem(g), h=0.04)
    return g.finish("weapon")


# ------------------------------------------------------------------ uniques
LASH = 6            # whip lash bones (rig: lash_01..06 under socket_weapon)
LASH_LEN = 0.26     # each


def whip(v):
    """Handle in the hand; the lash is one segment per lash bone so the clips can roll a loop down it."""
    g = Gear(v)
    m = g.part("socket_weapon")
    m.cyl((0, 0.07, 0), (0, -0.12, 0), GRIP_R, sw="grip", sides=6)
    m.box((0, 0.08, 0), (0.034, 0.03, 0.034), g.s("base"))
    for i in range(LASH):
        seg = g.part("lash_%02d" % (i + 1))
        y0 = -0.12 - i * LASH_LEN
        r0, r1 = 0.011 - i * 0.0013, 0.011 - (i + 1) * 0.0013
        seg.cyl((0, y0, 0), (0, y0 - LASH_LEN, 0), max(0.003, r0), max(0.003, r1), sw=g.s("base"), sides=4)
    return g.finish("weapon")


def stone_maul(v):
    """Two-handed: origin = the lead (right) hand near the head; the rear hand sits at the end of the haft."""
    g = Gear(v)
    m = g.part("socket_weapon")
    m.cyl((0, 0.48, 0), (0, -0.40, 0), 0.019, sw="wood.dark", sides=6)
    m.box((0, -0.44, 0), (0.16, 0.16, 0.26), g.s("base"))
    m.box((0, -0.44, 0.0), (0.18, 0.12, 0.06), "stone.dark")
    m.box((0, -0.44, 0.0), (0.14, 0.18, 0.18), "stone.mid")
    return g.finish("weapon")


def greatblade(v):
    """Two-handed: origin = the lead (right) hand just below the guard; the rear hand on the grip by the pommel."""
    g = Gear(v)
    m = g.part("socket_weapon")
    m.cyl((0, 0.24, 0), (0, -0.05, 0), 0.0165, sw="grip", sides=6)
    m.box((0, 0.26, 0), (0.042, 0.036, 0.042), "gold")
    m.box((0, -0.06, 0), (0.04, 0.03, 0.30), "gold")
    m.gem((0.022, -0.06, 0), 0.022, "magic.holy")
    blade(m, (0, -0.075, 0), (0, -1.30, 0), 0.068, 0.015, g.s("base"), tip=0.12)
    m.box((0, -0.45, 0), (0.03, 0.5, 0.018), "gold.dark")
    return g.finish("weapon")


def claws(v):
    """Worn over both fists: a plate across the back of each hand and three blades out of the knuckles, along the
    hand (they point where a punch goes). Drawn in each hand's frame around its grip point."""
    g = Gear(v)
    for sock, k in (("socket_weapon", -1.0), ("socket_offhand", 1.0)):
        m = g.part(sock)
        out = k * 0.034                   # from the grip toward the back of the hand
        m.box((out, -0.004, 0.035), (0.016, 0.07, 0.10), "metal.dark")
        for dy in (-0.022, 0.0, 0.022):
            blade(m, (out, dy, -0.005), (out + k * 0.01, dy - 0.02, -0.30), 0.018, 0.008, g.s("base"), curve=0.06,
                  segs=2, tip=0.35)
    return g.finish("weapon")


def void_blade(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _hilt(g, m, 0.085, -0.058, 0.18, guard_sw="metal.dark")
    blade(m, (0, -0.064, 0), (0, -0.88, 0), 0.05, 0.011, g.s("base"), tip=0.16)
    m.box((0, -0.40, 0.0), (0.028, 0.52, 0.017), "magic.void")
    m.gem((0, -0.058, 0.0), 0.026, "magic.void")
    return g.finish("weapon")


def javelins(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    # gripped at the balance point, about a third of the way back from the head
    m.cyl((0, 0.93, 0), (0, -0.34, 0), 0.0125, sw="wood.mid", sides=4)
    m.cone((0, -0.34, 0), (0, -0.47, 0), 0.022, "metal.light", sides=4)
    m.box((0, 0.90, 0), (0.005, 0.07, 0.05), "feather.red")
    m.cyl((0, 0.05, 0), (0, -0.05, 0), 0.0145, sw="leather.strap", sides=4)
    return g.finish("weapon")


def duskbow(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _bow(g, m, 0.86, 0.17, g.s("base"), "magic.gloom", r=0.026, spiky=True)
    m.gem((0, -0.025, 0), 0.03, "magic.gloom")
    return g.finish("weapon")


def heavy_ballista(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _crossbow(g, m, k=1.3, wood=g.s("base"), metal="metal.dark", gem="metal.grey")
    m.box((0, -0.12, -0.07), (0.04, 0.34, 0.06), "metal.dark")
    m.cyl((-0.04, 0.10, 0.02), (0.04, 0.10, 0.02), 0.03, sw="metal.dark", sides=6)   # cranequin wheel
    return g.finish("weapon")


def sunfire_crossbow(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    _crossbow(g, m, k=1.0, wood="wood.dark", metal=g.s("base"), gem="fire.orange")
    return g.finish("weapon")


def _special_staff(v, shaft, gem, prongs):
    g = Gear(v)
    m = g.part("socket_weapon")
    _staff_shaft(m, shaft, top=0.80, bottom=-1.12)
    start = len(m.verts)
    top = 0.80
    for i in range(prongs):
        ang = i * math.tau / prongs
        a = (math.cos(ang) * 0.03, math.sin(ang) * 0.03, top)
        b = (math.cos(ang) * 0.09, math.sin(ang) * 0.09, top + 0.10)
        c = (math.cos(ang) * 0.04, math.sin(ang) * 0.04, top + 0.20)
        m.cyl(a, b, 0.013, sw=g.s("base"), sides=4)
        m.cyl(b, c, 0.011, sw=g.s("base"), sides=4)
    m.gem((0, 0, top + 0.11), 0.05, gem)
    _z_to_head(m, start)
    return g.finish("weapon")


def forbidden_staff(v):
    return _special_staff(v, "black", "magic.gloom", 4)


def eruption_staff(v):
    return _special_staff(v, "stone.dark", "lava", 3)


def tempest_staff(v):
    return _special_staff(v, "metal.grey", "magic.storm", 5)


# ------------------------------------------------------------------ off-hand and back
def tome(v):
    """A half-open book on the left palm, its spine along the hand: it reads as open when raised to cast and as a
    book at the hip."""
    g = Gear(v)
    m = g.part("socket_offhand")
    sp = (0.024, -0.004, 0.0)              # the spine, on the palm side of the grip point (left palm faces -X)
    for s in (1, -1):
        cover = T(*sp) @ Matrix.Rotation(math.radians(28) * s, 4, "Z") @ T(-0.004, s * 0.085, 0.0)
        m.box((0, 0, 0), (0.008, 0.16, 0.24), g.s("base"), mat=cover)
        m.box((0, 0, 0), (0.016, 0.15, 0.22), "canvas", mat=cover @ T(-0.012, 0, 0))
    m.box(sp, (0.02, 0.02, 0.24), g.s("dark", g.s("base")))
    return g.finish("offhand")


def buckler(v):
    """Strapped to the left forearm (a small round shield), face outward."""
    g = Gear(v)
    m = g.part("socket_shield")
    m.cyl((0.01, 0.0, 0.0), (0.035, 0.0, 0.0), 0.17, sw=g.s("base"), sides=10)
    m.cyl((0.035, 0.0, 0.0), (0.06, 0.0, 0.0), 0.06, sw="team.base", sides=6)
    return g.finish("offhand")


def _cloak(m, length, top_w, bot_w, sw, trim):
    m.loft([(-length, bot_w, 0.022, 0, 0.09), (-length * 0.5, (top_w + bot_w) / 2, 0.022, 0, 0.04),
            (0.0, top_w, 0.022, 0, 0.0)], sides=4, sw=sw)
    m.box((0, 0.09, -length + 0.03), (bot_w * 2.05, 0.05, 0.05), trim)


def cape(v):
    g = Gear(v)
    m = g.part("socket_back")
    _cloak(m, 0.95, 0.2, 0.28, g.s("base"), "gold")
    m.box((0, 0.06, -0.3), (0.14, 0.03, 0.14), "gold")  # emblem
    return g.finish("cape")


def mantle(v):
    g = Gear(v)
    m = g.part("socket_back")
    _cloak(m, 0.6, 0.22, 0.27, g.s("base"), "gold")
    m.loft([(0.0, 0.24, 0.17, 0, -0.12), (0.1, 0.20, 0.15, 0, -0.12)], sides=8, sw=g.s("base"), cap0=False)
    return g.finish("cape")


def quiver(v):
    g = Gear(v)
    m = g.part("socket_back")
    mat = R(-25, "Y")
    m.loft([(-0.45, 0.07, 0.07), (0.12, 0.08, 0.08)], sides=6, sw=g.s("base"), mat=mat)
    for i, dx in enumerate((-0.03, 0.0, 0.03)):
        m.box((dx, 0.0, 0.17), (0.012, 0.05, 0.10), "feather.white", mat=mat)
    m.box((0, -0.06, -0.15), (0.06, 0.03, 0.7), "leather.strap", mat=R(40, "Y"))
    return g.finish("cape")


def pouch(v):
    g = Gear(v)
    m = g.part("socket_back")
    m.box((0.16, -0.02, -0.50), (0.14, 0.10, 0.16), g.s("base"))
    m.box((0.16, -0.02, -0.41), (0.15, 0.11, 0.04), "leather.strap")
    for dx in (-0.02, 0.02):
        m.box((0.16 + dx, -0.02, -0.36), (0.01, 0.04, 0.12), "feather.white")
    return g.finish("cape")


# ------------------------------------------------------------------ ammo (projectiles)
def arrow(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    m.cyl((0, 0.30, 0), (0, -0.28, 0), 0.012, sw="wood.light", sides=4)
    m.cone((0, -0.28, 0), (0, -0.38, 0), 0.03, g.s("base"), sides=4)
    fl = g.s("accent") if g.spikes else "feather.white"
    m.box((0, 0.24, 0), (0.006, 0.10, 0.06), fl)
    m.box((0, 0.24, 0), (0.06, 0.10, 0.006), fl)
    return g.finish("ammo")


def bolt(v):
    g = Gear(v)
    m = g.part("socket_weapon")
    m.cyl((0, 0.15, 0), (0, -0.14, 0), 0.014, sw="wood.dark", sides=4)
    m.cone((0, -0.14, 0), (0, -0.23, 0), 0.032, g.s("base"), sides=4)
    m.box((0, 0.12, 0), (0.005, 0.06, 0.05), "metal.grey")
    m.box((0, 0.12, 0), (0.05, 0.06, 0.005), "metal.grey")
    return g.finish("ammo")


GENERATORS = {
    "dagger": dagger, "scimitar": scimitar, "longsword": longsword, "battleaxe": battleaxe, "warhammer": warhammer,
    "shortbow": shortbow, "longbow": longbow, "crossbow": crossbow, "throwing_knives": throwing_knives,
    "staff": staff, "wand": wand,
    "whip": whip, "stone_maul": stone_maul, "greatblade": greatblade, "claws": claws, "void_blade": void_blade,
    "javelins": javelins, "duskbow": duskbow, "heavy_ballista": heavy_ballista, "sunfire_crossbow": sunfire_crossbow,
    "forbidden_staff": forbidden_staff, "eruption_staff": eruption_staff, "tempest_staff": tempest_staff,
    "tome": tome, "buckler": buckler, "cape": cape, "mantle": mantle, "quiver": quiver, "pouch": pouch,
    "arrow": arrow, "bolt": bolt,
}
