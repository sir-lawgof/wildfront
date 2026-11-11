"""Grip metadata for every held item (PROPORTIONS_AND_WEAPON_ANIMATION.md section 4).

Weapons are modelled in a canonical grip frame (gear/weapons.py): origin = primary grip (centre of the closed hand),
handle along Y, point / head toward -Y, true edge toward -Z. Per generator:

  socket   the bone it hangs on: socket_weapon (right hand), socket_offhand (left hand), socket_shield (left
           forearm). Bows go in the LEFT hand (a right-handed archer); shields on the forearm.
  mount    rotation (degrees about X, Y, Z) from the canonical frame into the socket. For a fist it is the angle
           the handle crosses the palm: a handle runs diagonally from the base of the index finger to the heel of
           the hand, so with the arm hanging the point drops ~20 degrees.
  hand     hand pose (anims/hands.py) of the holding hand.
  second   the second hand's grip, canonical position + hand pose (two-handed weapons, the crossbow's fore-end).
           The second hand is placed there by IK on every frame of every clip (baked; see clips.py).
  tip      canonical point traced in the strips and used for edge / point checks; edge: canonical true-edge
           direction for cutting weapons (None for thrust-only, blunt-faced or non-melee items).
  kind     cut | thrust | chop | blunt | lash | fist | bow | xbow | thrown | magic | shield | book

gen names are the generator names of gear/weapons.py and gear/armour.py; anim stances map weapon types to them.
"""
import math

from mathutils import Euler, Vector

GRIPS = {
    # one-handed melee
    "dagger":     {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_dagger", "kind": "thrust",
                   "tip": (0, -0.33, 0), "edge": (0, 0, -1)},
    "scimitar":   {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_sword", "kind": "cut",
                   "tip": (0, -0.84, 0.065), "edge": (0, 0, -1)},
    "longsword":  {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_sword", "kind": "cut",
                   "tip": (0, -0.86, 0), "edge": (0, 0, -1)},
    "void_blade": {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_sword", "kind": "thrust",
                   "tip": (0, -0.88, 0), "edge": (0, 0, -1)},
    "battleaxe":  {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_haft", "kind": "chop",
                   "tip": (0, -0.66, -0.20), "edge": (0, 0, -1)},
    "warhammer":  {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_haft", "kind": "blunt",
                   "tip": (0, -0.60, -0.125), "edge": (0, 0, -1)},
    "whip":       {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_whip", "kind": "lash",
                   "tip": (0, -0.12, 0), "edge": None},
    "claws":      {"socket": "socket_weapon", "mount": (0, 0, 0), "hand": "fist", "kind": "fist",
                   "tip": (-0.034, -0.02, -0.30), "edge": None, "both_hands": True},
    # two-handed melee: right hand leads (near the head / guard), left hand at the end of the haft / pommel
    "stone_maul": {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_heavy", "kind": "blunt",
                   "tip": (0, -0.44, -0.13), "edge": (0, 0, -1),
                   "second": {"pos": (0, 0.38, 0), "hand": "grip_heavy"}},
    "greatblade": {"socket": "socket_weapon", "mount": (20, 0, 0), "hand": "grip_sword", "kind": "cut",
                   "tip": (0, -1.30, 0), "edge": (0, 0, -1),
                   "second": {"pos": (0, 0.19, 0), "hand": "grip_sword"}},
    # ranged
    "shortbow":   {"socket": "socket_offhand", "mount": (90, 0, 0), "hand": "grip_bow", "kind": "bow",
                   "tip": (0, 0, 0), "edge": None, "nock": (0, 0.135, 0), "draw": 0.62},
    "longbow":    {"socket": "socket_offhand", "mount": (90, 0, 0), "hand": "grip_bow", "kind": "bow",
                   "tip": (0, 0, 0), "edge": None, "nock": (0, 0.175, 0), "draw": 0.70},
    "duskbow":    {"socket": "socket_offhand", "mount": (90, 0, 0), "hand": "grip_bow", "kind": "bow",
                   "tip": (0, 0, 0), "edge": None, "nock": (0, 0.175, 0), "draw": 0.70},
    "crossbow":   {"socket": "socket_weapon", "mount": (25, 0, 0), "hand": "trigger", "kind": "xbow",
                   "tip": (0, -0.43, 0.05), "edge": None,
                   "second": {"pos": (0, -0.20, -0.005), "hand": "grip_xbow"}},
    "sunfire_crossbow": {"socket": "socket_weapon", "mount": (25, 0, 0), "hand": "trigger", "kind": "xbow",
                         "tip": (0, -0.43, 0.05), "edge": None,
                         "second": {"pos": (0, -0.20, -0.005), "hand": "grip_xbow"}},
    "heavy_ballista": {"socket": "socket_weapon", "mount": (25, 0, 0), "hand": "trigger", "kind": "xbow",
                       "tip": (0, -0.56, 0.065), "edge": None,
                       "second": {"pos": (0, -0.30, -0.01), "hand": "grip_xbow"}},
    "throwing_knives": {"socket": "socket_weapon", "mount": (30, 0, 0), "hand": "pinch", "kind": "thrown",
                        "tip": (0, -0.22, 0), "edge": None},
    "javelins":   {"socket": "socket_weapon", "mount": (-75, 0, 0), "hand": "grip_javelin", "kind": "thrown",
                   "tip": (0, -0.47, 0), "edge": None},
    # magic
    "staff":      {"socket": "socket_weapon", "mount": (10, 0, 0), "hand": "grip_staff", "kind": "magic",
                   "tip": (0, -0.75, 0), "edge": None, "butt": (0, 1.15, 0)},
    "forbidden_staff": {"socket": "socket_weapon", "mount": (10, 0, 0), "hand": "grip_staff", "kind": "magic",
                        "tip": (0, -0.95, 0), "edge": None, "butt": (0, 1.12, 0)},
    "eruption_staff": {"socket": "socket_weapon", "mount": (10, 0, 0), "hand": "grip_staff", "kind": "magic",
                       "tip": (0, -0.95, 0), "edge": None, "butt": (0, 1.12, 0),
                       "second": {"pos": (0, -0.46, 0), "hand": "grip_staff"}},
    "tempest_staff": {"socket": "socket_weapon", "mount": (10, 0, 0), "hand": "grip_staff", "kind": "magic",
                      "tip": (0, -0.95, 0), "edge": None, "butt": (0, 1.12, 0),
                      "second": {"pos": (0, -0.46, 0), "hand": "grip_staff"}},
    "wand":       {"socket": "socket_weapon", "mount": (70, 0, 0), "offset": (0.004, -0.016, 0.014), "hand": "pen",
                   "kind": "magic", "tip": (0, -0.32, 0), "edge": None},
    # off-hand items
    "kiteshield": {"socket": "socket_shield", "mount": (0, 0, 0), "hand": "grip_xbow", "kind": "shield",
                   "tip": (0, 0.5, 0), "edge": None},
    "buckler":    {"socket": "socket_shield", "mount": (0, 0, 0), "hand": "fist", "kind": "shield",
                   "tip": (0.06, 0, 0), "edge": None},
    "defender":   {"socket": "socket_offhand", "mount": (20, 0, 0), "hand": "grip_sword", "kind": "thrust",
                   "tip": (0, -0.46, 0), "edge": (0, 0, -1)},
    "tome":       {"socket": "socket_offhand", "mount": (0, 0, 0), "hand": "support", "kind": "book",
                   "tip": (0, 0, 0), "edge": None},
}


def mount_q(gen):
    g = GRIPS.get(gen)
    if not g:
        return Euler((0, 0, 0)).to_quaternion()
    return Euler([math.radians(a) for a in g["mount"]], "XYZ").to_quaternion()


def mount_apply(gen, v):
    """Canonical model point -> socket-frame point (what Gear.finish exports for socket parts)."""
    g = GRIPS.get(gen)
    out = mount_q(gen) @ Vector(v)
    if g and "offset" in g:
        out += Vector(g["offset"])
    return out


def socket_of(gen, default):
    g = GRIPS.get(gen)
    return g["socket"] if g else default
