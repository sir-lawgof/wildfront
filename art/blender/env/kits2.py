"""Environment kits for the three new maps (docs/VISUAL_UPGRADE_AND_MAPS.md section 4), plus the window and
low-cover pieces (section 4, technical additions) and the extra decoration every kit gets in V5.

  town    Amberhollow: ochre plaster and timber houses, terracotta caps, teal shutters, awnings, autumn trees
  site    Newkeep Yard: cream limestone, pale fresh timber, scaffolding, stone blocks, blossom
  shrine  Sunwell Cloister: white and honey stone, cobalt and turquoise mosaics, arcades, orange trees

Buildings are open-topped: walls carry a finished cap (roof tiles, coping) instead of a roof, so the camera always
sees the rooms (DECISIONS.md: open interiors). Windows (see-through, can't walk) are a low sill with slim posts
and no lintel; low cover is under 1.0 tall. Both read differently from walls at a glance.
Conventions as common.py: tile centred on the origin, line along X, front -Y, Z up.
"""
import json
import math
import os

from lib import palette
from lib.mesh import MeshBuilder, T, R

from .common import ALL_KITS, NEW_KITS, STYLE, S, box, cone_tree, finish, module, rng, rock

HW = 0.49


# ================================================================== house walls (open-topped, capped)
def _vsw(kit, v):
    """Swatches for a house variant: v = "wall" (the kit's own), "wallb" or "wallc" (palette rows 25-27)."""
    if v == "wall":
        return S(kit, "wall"), S(kit, "wall_dark"), S(kit, "wall_light"), S(kit, "wall_trim")
    return S(kit, v), S(kit, v + "_dark"), S(kit, v + "_light"), S(kit, "cap" + v[-1])


def _wall_town(m, kind, r, h, v="wall"):
    plaster, timber, light, tile = _vsw("town", v)
    box(m, (0, 0, 0.16), (1.02, 1.02, 0.32), S("town", "pillar_dark"))            # stone footing
    box(m, (0, 0, 0.32 + (h - 0.5) / 2), (0.98, 0.94, h - 0.5), plaster)
    for y in (-0.48, 0.48):                                                      # timber frame on both faces
        box(m, (0, y, 1.15), (1.0, 0.04, 0.09), timber)
        box(m, (0, y, h - 0.22), (1.0, 0.04, 0.09), timber)
        if kind != "join":
            box(m, (r.choice((-0.42, 0.42)), y, 0.75), (0.08, 0.04, 0.85), timber)
            box(m, (0.0, y, 1.6), (0.07, 0.04, 0.8), timber, taper=(1.0, 1.0))
    box(m, (0, 0, h - 0.12), (1.0, 1.04, 0.1), timber)                          # wall plate
    m.loft([(h - 0.07, 0.5, 0.34), (h + 0.08, 0.5, 0.1)], sides=4, sw=tile, flat=True)   # roof-tile coping ridge
    if kind == "end":
        box(m, (0.45, 0, h / 2), (0.1, 0.98, h - 0.1), timber)


def _wall_site(m, kind, r, h, v="wall"):
    stone, dark, light, cap = _vsw("site", v)
    if v == "wallb":   # fresh timber hoarding around the works, with a slate-capped top rail
        box(m, (0, 0, 0.14), (1.02, 1.02, 0.28), S("site", "wall_dark"))
        for i, x in enumerate((-0.37, -0.12, 0.12, 0.37)):
            box(m, (x, 0, 0.28 + (h - 0.4) / 2), (0.245, 0.9, h - 0.4), stone if i % 2 else light)
        box(m, (0, 0, h - 0.06), (1.0, 0.98, 0.12), cap)
        for y in (-0.47, 0.47):
            box(m, (0, y, 0.7), (1.0, 0.04, 0.1), dark)
            box(m, (0, y, 1.45), (1.0, 0.04, 0.1), dark)
        if kind == "end":
            box(m, (0.45, 0, h / 2), (0.1, 0.98, h - 0.1), dark)
        return
    box(m, (0, 0, 0.14), (1.02, 1.02, 0.28), dark)
    box(m, (0, 0, 0.28 + (h - 0.45) / 2), (0.98, 0.95, h - 0.45), stone)
    for z in (0.62, 1.02, 1.42):                                                 # ashlar courses
        box(m, (0, 0, z), (1.0, 0.97, 0.03), light)
    # unfinished top: blocks of different heights waiting for the next course
    xs = (-0.33, 0.0, 0.33)
    for i, x in enumerate(xs):
        th = r.choice((0.0, 0.17, 0.17, 0.3))
        if kind == "end" and i == 2:
            th = 0.0
        box(m, (x, 0, h - 0.17 + th / 2 + 0.01), (0.32, 0.9, 0.34 + th), stone if i % 2 else light)
    if r.random() < 0.4:
        box(m, (0, 0, h + 0.2), (0.9, 0.12, 0.06), S("site", "wood"))           # a plank left on top
    if kind == "end":
        box(m, (0.45, 0, h / 2), (0.1, 0.98, h - 0.2), light)


def _wall_shrine(m, kind, r, h, v="wall"):
    wall, honey, light, cobalt = _vsw("shrine", v)
    box(m, (0, 0, 0.15), (1.02, 1.02, 0.3), honey)
    box(m, (0, 0, 0.3 + (h - 0.45) / 2), (0.98, 0.95, h - 0.45), wall)
    box(m, (0, 0, 1.32), (1.0, 0.97, 0.14), cobalt)                              # mosaic frieze
    box(m, (0, 0, 1.32), (0.3, 0.98, 0.06), S("shrine", "turquoise"))
    m.loft([(h - 0.16, 0.5, 0.5), (h - 0.06, 0.52, 0.52), (h + 0.06, 0.4, 0.4)], sides=4, sw=light, flat=True)
    if kind == "end":
        box(m, (0.45, 0, h / 2), (0.1, 0.98, h - 0.1), light)


WALLS = {"town": _wall_town, "site": _wall_site, "shrine": _wall_shrine}


def _faces(kit):
    """Decorations on an exposed wall face (-Y), protruding <= 0.1."""
    acc = lambda n: S(kit, n)  # noqa: E731

    def window(m, r):     # a glazed window (glows warm) with shutters
        box(m, (0, -0.495, 1.15), (0.36, 0.03, 0.42), acc("window"))
        box(m, (0, -0.51, 1.15), (0.04, 0.03, 0.42), S(kit, "wall_dark") if kit != "shrine" else acc("shutter"))
        for x in (-0.27, 0.27):
            box(m, (x, -0.53, 1.15), (0.17, 0.05, 0.46), acc("shutter"))
        box(m, (0, -0.53, 0.9), (0.52, 0.06, 0.05), S(kit, "wall_dark"))

    def flowerbox(m, r):
        box(m, (0, -0.49, 1.12), (0.34, 0.02, 0.36), acc("window"))
        box(m, (0, -0.545, 0.88), (0.5, 0.09, 0.1), S(kit, "wood"))
        for i in range(5):
            box(m, (-0.2 + i * 0.1, -0.55, 0.97), (0.07, 0.07, 0.08), acc(("flower_a", "flower_b", "flower_c")[i % 3]))

    def lantern(m, r):
        box(m, (0, -0.53, 1.62), (0.04, 0.07, 0.04), "common.metal_dark")
        box(m, (0, -0.55, 1.47), (0.11, 0.08, 0.15), acc("lantern"))
        box(m, (0, -0.55, 1.57), (0.14, 0.09, 0.04), "common.metal_dark")

    def vines(m, r):
        for x in (-0.3, -0.05, 0.25):
            l = r.uniform(0.6, 1.4)
            box(m, (x, -0.51, 1.85 - l / 2), (0.1, 0.03, l), acc("foliage_b"))
            box(m, (x + 0.04, -0.52, 1.85 - l * 0.7), (0.05, 0.03, 0.05), acc("flower_a"))

    def banner(m, r):     # heraldic banner, takes the friend/foe tint
        box(m, (0, -0.55, 1.7), (0.5, 0.06, 0.05), "common.wood_dark")
        box(m, (0, -0.56, 1.22), (0.38, 0.03, 0.9), "common.banner")
        box(m, (0, -0.575, 1.3), (0.14, 0.02, 0.28), "common.gold")

    def door(m, r):
        box(m, (0, -0.5, 0.65), (0.5, 0.05, 1.05), acc("door"))
        box(m, (0, -0.53, 1.2), (0.6, 0.06, 0.07), S(kit, "wall_dark"))
        box(m, (0.15, -0.54, 0.65), (0.04, 0.03, 0.04), "common.gold")

    if kit == "town":
        def sign(m, r):
            box(m, (0.2, -0.53, 1.62), (0.4, 0.06, 0.04), "common.metal_dark")
            box(m, (0.3, -0.555, 1.42), (0.32, 0.03, 0.24), acc("awning_b"))
            box(m, (0.3, -0.565, 1.42), (0.2, 0.02, 0.12), "common.wood_dark")

        def laundry(m, r):  # a short line of washing pegged flat against the wall
            box(m, (0, -0.53, 1.75), (0.9, 0.02, 0.02), "common.rope")
            for i, x in enumerate((-0.3, 0.0, 0.3)):
                box(m, (x, -0.54, 1.6), (0.22, 0.02, 0.28), acc(("accent_c", "tile_b", "tile_a")[i]))
        return {"window": window, "flowerbox": flowerbox, "lantern": lantern, "vines": vines, "sign": sign,
                "laundry": laundry, "door": door}
    if kit == "site":
        def tools(m, r):
            box(m, (0, -0.53, 1.25), (0.7, 0.05, 0.06), S("site", "wood"))
            for x in (-0.2, 0.05, 0.25):
                box(m, (x, -0.545, 1.0), (0.04, 0.03, 0.5), S("site", "wood"))
                box(m, (x, -0.55, 0.78), (0.12, 0.04, 0.08), "common.metal")

        def plan(m, r):
            box(m, (0, -0.51, 1.2), (0.44, 0.02, 0.32), "common.canvas")
            box(m, (0, -0.52, 1.2), (0.3, 0.02, 0.02), acc("accent_a"))
        return {"window": window, "banner": banner, "lantern": lantern, "vines": vines, "tools": tools,
                "plan": plan, "door": door}

    def mosaic(m, r):
        for i in range(3):
            for j in range(2):
                box(m, (-0.2 + i * 0.2, -0.505, 0.85 + j * 0.2), (0.18, 0.02, 0.18),
                    acc(("tile_a", "tile_b")[(i + j) % 2]))

    def niche(m, r):
        box(m, (0, -0.49, 1.0), (0.32, 0.02, 0.55), "common.black")
        m.loft([(1.27, 0.16, 0.012), (1.38, 0.0, 0.0)], sides=6, sw=S("shrine", "wall_light"), mat=T(0, -0.5, 0))
        box(m, (0, -0.52, 0.76), (0.4, 0.06, 0.05), S("shrine", "wall_light"))
        m.loft([(0.78, 0.05, 0.05), (0.92, 0.06, 0.06), (0.98, 0.0, 0.0)], sides=5, sw=acc("lantern"),
               mat=T(0, -0.46, 0))
    return {"mosaic": mosaic, "niche": niche, "lantern": lantern, "vines": vines, "window": window,
            "flowerbox": flowerbox, "door": door}


# ================================================================== windows (see through, can't walk)
def _window(kit, kind, r):
    m = MeshBuilder()
    wall, dark, light = S(kit, "wall"), S(kit, "wall_dark"), S(kit, "wall_light")
    if kit == "site":   # scaffolding: open timber frame, a low guard rail and planks high up
        wood, rope = S("site", "pillar"), S("site", "rope")
        for x in (-0.44, 0.44):
            for y in (-0.36, 0.36):
                box(m, (x, y, 1.1), (0.08, 0.08, 2.2), wood)
        box(m, (0, -0.36, 0.55), (0.98, 0.06, 0.06), wood)                       # guard rails (shoot over)
        box(m, (0, 0.36, 0.55), (0.98, 0.06, 0.06), wood)
        box(m, (0, -0.36, 0.25), (0.98, 0.05, 0.05), wood)
        box(m, (0, 0, 2.05), (0.98, 0.7, 0.05), S("site", "wood"))               # planks overhead
        m.cyl((-0.44, -0.36, 0.6), (0.44, -0.36, 1.9), 0.025, sw=rope, sides=3)  # diagonal brace
        box(m, (0, 0, 0.05), (0.98, 0.8, 0.1), S("site", "edging"))
        if kind == "end":
            box(m, (0.44, 0, 1.4), (0.08, 0.72, 0.06), wood)
        return m
    sill_h = 0.55
    box(m, (0, 0, sill_h / 2), (0.98, 0.84, sill_h), wall)                        # sill wall (shoot over it)
    box(m, (0, 0, sill_h + 0.04), (1.0, 0.92, 0.08), light)
    if kit == "town":   # timber window frame: posts at the joints, an open shutter, a flower box
        post = S("town", "wall_dark")
        for x in ((-0.46, 0.46) if kind != "end" else (-0.46,)):
            box(m, (x, 0, 1.15), (0.09, 0.2, 1.1), post)
        box(m, (0, -0.4, sill_h + 0.12), (0.7, 0.14, 0.12), S("town", "wood"))
        for i in range(6):
            box(m, (-0.28 + i * 0.11, -0.4, sill_h + 0.22), (0.08, 0.08, 0.08),
                S("town", ("flower_a", "flower_b", "flower_c")[i % 3]))
        box(m, (-0.36, -0.12, 1.2), (0.05, 0.3, 0.55), S("town", "shutter"))
        if kind == "end":
            box(m, (0.46, 0, 0.9), (0.09, 0.9, 0.6), S("town", "wall"))
    else:               # shrine arcade: balustrade with a slim arch over it (a thin band, clearly open)
        col = S("shrine", "pillar")
        for x in (-0.44, 0.44):
            box(m, (x, 0, 1.2), (0.12, 0.16, 1.3), col)
        for i in range(7):                                                      # arch: thin voussoir band
            a0 = math.pi * i / 7
            a1 = math.pi * (i + 1) / 7
            ax, az = math.cos(a0) * 0.44, 1.85 + math.sin(a0) * 0.22
            bx, bz = math.cos(a1) * 0.44, 1.85 + math.sin(a1) * 0.22
            m.cyl((ax, 0, az), (bx, 0, bz), 0.05, sw=S("shrine", "wall_light"), sides=4)
        box(m, (0, 0, 2.08), (1.0, 0.16, 0.06), S("shrine", "wall_trim"))
        for x in (-0.25, 0.0, 0.25):                                             # balusters
            m.loft([(0.0, 0.05, 0.05), (0.16, 0.08, 0.08), (0.32, 0.05, 0.05)], sides=6, sw=light,
                   mat=T(x, -0.3, sill_h))
        if kind == "end":
            box(m, (0.44, 0, 1.0), (0.12, 0.6, 0.9), col)
    return m


# ================================================================== low cover (under 1.0 tall, see over it)
COVER = {"town": ["crates", "hay", "barrels", "counter", "fence"],
         "site": ["blocks", "lumber", "trough", "sawhorse", "fence"],
         "shrine": ["planter", "bench", "jars", "balustrade"]}


def _cover(kit, name, r):
    m = MeshBuilder()
    wood, dark = S(kit, "wood"), S(kit, "wall_dark")
    if name == "crates":
        box(m, (-0.18, 0.0, 0.3), (0.56, 0.6, 0.6), "common.crate")
        box(m, (-0.18, -0.31, 0.3), (0.5, 0.02, 0.06), "common.crate_dark")
        box(m, (0.3, 0.1, 0.24), (0.4, 0.5, 0.48), "common.crate_dark")
        box(m, (-0.15, 0.0, 0.78), (0.4, 0.42, 0.36), "common.crate")
        box(m, (0.25, -0.25, 0.1), (0.2, 0.2, 0.2), S("town", "pumpkin"))
    elif name == "hay":
        for x, z, s in ((-0.22, 0.25, 0.5), (0.25, 0.25, 0.5), (0.0, 0.7, 0.42)):
            box(m, (x, 0, z), (0.46, 0.8, s), "common.hay", taper=(0.95, 0.95))
            box(m, (x, -0.405, z), (0.47, 0.02, 0.04), "common.rope")
    elif name == "barrels":
        for x, y in ((-0.22, -0.15), (0.22, 0.15), (0.25, -0.28)):
            m.loft([(0.0, 0.18, 0.18, x, y), (0.35, 0.22, 0.22, x, y), (0.7, 0.18, 0.18, x, y)], sides=8,
                   sw="common.barrel")
            m.loft([(0.33, 0.225, 0.225, x, y), (0.39, 0.225, 0.225, x, y)], sides=8, sw="common.barrel_band")
    elif name == "counter":
        box(m, (0, 0, 0.42), (0.96, 0.7, 0.84), wood)
        box(m, (0, -0.36, 0.42), (0.9, 0.04, 0.7), S("town", "awning"))
        box(m, (0, 0, 0.87), (1.0, 0.76, 0.06), S("town", "wall_dark"))
        for i, x in enumerate((-0.3, 0.0, 0.3)):
            m.gem((x, 0.05, 0.94), 0.12, S("town", ("pumpkin", "flower_a", "hay")[i]), h=0.04, sides=6)
    elif name == "fence":
        for x in (-0.42, 0.0, 0.42):
            box(m, (x, 0, 0.45), (0.1, 0.1, 0.9), wood)
        for z in (0.35, 0.72):
            box(m, (0, 0, z), (1.0, 0.06, 0.1), wood)
    elif name == "blocks":   # cut limestone blocks
        box(m, (-0.2, 0.0, 0.25), (0.56, 0.86, 0.5), S("site", "stone_block"))
        box(m, (0.3, 0.05, 0.22), (0.38, 0.7, 0.44), S("site", "wall"))
        box(m, (-0.1, 0.05, 0.68), (0.5, 0.6, 0.36), S("site", "wall_light"))
        box(m, (0.28, -0.4, 0.05), (0.3, 0.12, 0.1), S("site", "detail"))
    elif name == "lumber":
        for i, z in enumerate((0.12, 0.34, 0.56, 0.76)):
            for j in range(3 - (i == 3)):
                m.cyl((-0.48, -0.25 + j * 0.25 + 0.12 * (i % 2), z), (0.48, -0.25 + j * 0.25 + 0.12 * (i % 2), z),
                      0.1, sw=S("site", "pillar") if (i + j) % 2 else S("site", "wood"), sides=6)
    elif name == "trough":
        box(m, (0, 0, 0.3), (0.9, 0.6, 0.6), S("site", "wood"))
        box(m, (0, 0, 0.56), (0.76, 0.46, 0.06), S("site", "mortar"))
        box(m, (0.35, 0.1, 0.75), (0.06, 0.06, 0.4), S("site", "wood"))
    elif name == "sawhorse":
        for x in (-0.35, 0.35):
            m.cyl((x, -0.25, 0.0), (x, 0.0, 0.7), 0.04, sw=S("site", "wood"), sides=4)
            m.cyl((x, 0.25, 0.0), (x, 0.0, 0.7), 0.04, sw=S("site", "wood"), sides=4)
        box(m, (0, 0, 0.74), (0.98, 0.3, 0.08), S("site", "pillar"))
        box(m, (0, 0.1, 0.84), (0.7, 0.2, 0.08), S("site", "wood"))
        box(m, (0.1, -0.3, 0.12), (0.4, 0.3, 0.24), "common.sack")
    elif name == "planter":   # potted orange tree, trimmed low
        m.loft([(0.0, 0.34, 0.34), (0.45, 0.42, 0.42), (0.5, 0.44, 0.44)], sides=8, sw=S("shrine", "terracotta"))
        box(m, (0, 0, 0.47), (0.78, 0.78, 0.04), S("shrine", "wall_trim"))
        m.cyl((0, 0, 0.5), (0, 0, 0.62), 0.05, sw=S("shrine", "wood"), sides=5)
        m.loft([(0.55, 0.28, 0.28), (0.72, 0.4, 0.4), (0.92, 0.3, 0.3), (0.98, 0.1, 0.1)], sides=7,
               sw=S("shrine", "foliage"))
        for a in range(5):
            ang = a * 1.26
            m.gem((math.cos(ang) * 0.33, math.sin(ang) * 0.33, 0.78), 0.05, S("shrine", "orange_fruit"), h=0.05)
    elif name == "bench":
        box(m, (0, 0, 0.42), (0.96, 0.5, 0.1), S("shrine", "wall_light"))
        for x in (-0.36, 0.36):
            box(m, (x, 0, 0.2), (0.16, 0.42, 0.4), S("shrine", "wall_dark"))
        box(m, (0, 0.2, 0.7), (0.96, 0.1, 0.5), S("shrine", "wall"))
        box(m, (0, 0.14, 0.75), (0.7, 0.02, 0.18), S("shrine", "turquoise"))
    elif name == "jars":
        for x, y, s in ((-0.22, -0.1, 1.0), (0.2, 0.15, 1.15), (0.25, -0.3, 0.75)):
            m.loft([(0.0, 0.12 * s, 0.12 * s, x, y), (0.3 * s, 0.22 * s, 0.22 * s, x, y), (0.6 * s, 0.12 * s, 0.12 * s, x, y),
                    (0.7 * s, 0.09 * s, 0.09 * s, x, y)], sides=8,
                   sw=[S("shrine", "terracotta"), S("shrine", "terracotta"), S("shrine", "turquoise")])
    elif name == "balustrade":
        box(m, (0, 0, 0.08), (0.98, 0.5, 0.16), S("shrine", "wall_dark"))
        for x in (-0.33, 0.0, 0.33):
            m.loft([(0.16, 0.07, 0.07), (0.4, 0.11, 0.11), (0.62, 0.07, 0.07)], sides=6, sw=S("shrine", "wall_light"),
                   mat=T(x, 0, 0))
        box(m, (0, 0, 0.68), (1.0, 0.44, 0.1), S("shrine", "wall"))
    return m


def _cover_style(kit, style, w, r):
    """A single piece spanning a 1 x w low-cover rectangle (landmarks: the wagon, carts)."""
    m = MeshBuilder()
    L = w - 0.08
    if style in ("wagon", "cart"):   # broken-down wagon: one wheel off, tilted bed, sacks
        wood = S(kit, "wood")
        box(m, (0, 0, 0.55), (L, 0.8, 0.1), wood)
        for y in (-0.38, 0.38):
            box(m, (0, y, 0.74), (L, 0.06, 0.3), S(kit, "wall_dark") if kit != "site" else S("site", "pillar"))
        for x in (-L / 2 + 0.45, L / 2 - 0.45):
            for y in (-0.46, 0.46):
                if style == "wagon" and x > 0 and y < 0:
                    m.cyl((x + 0.2, -0.3, 0.05), (x + 0.2, -0.25, 0.05), 0.38, sw=S(kit, "wall_dark"), sides=10)
                    continue
                m.cyl((x, y - 0.03, 0.38), (x, y + 0.03, 0.38), 0.38, sw=S(kit, "wall_dark"), sides=10)
        for i in range(int(w)):
            box(m, (-L / 2 + 0.5 + i, 0.05, 0.78), (0.42, 0.5, 0.36), "common.sack", taper=(0.8, 0.8))
        if style == "wagon":
            box(m, (L / 2 + 0.0, 0, 0.35), (0.06, 0.06, 0.7), wood)              # shaft resting on the ground
            box(m, (-0.2, -0.1, 0.88), (0.3, 0.3, 0.12), S("town", "pumpkin"))
    else:  # stall counter
        box(m, (0, 0, 0.42), (L, 0.7, 0.84), S(kit, "wood"))
        box(m, (0, -0.36, 0.42), (L - 0.1, 0.04, 0.7), S(kit, "awning"))
        box(m, (0, 0, 0.87), (L + 0.04, 0.76, 0.06), S(kit, "wall_dark"))
    return m


# ================================================================== pillars (solid, 2.0-2.6 tall)
def _pillar(kit, v, r):
    m = MeshBuilder()
    if kit == "town":
        if v == 1:   # autumn tree: thick trunk, canopy kept inside the tile
            box(m, (0, 0, 0.08), (0.7, 0.7, 0.16), S("town", "edging"))
            m.loft([(0.0, 0.3, 0.3), (1.1, 0.2, 0.2), (1.5, 0.16, 0.16)], sides=6, sw=S("town", "wood"))
            m.loft([(1.2, 0.4, 0.4), (1.6, 0.5, 0.5), (2.2, 0.5, 0.5), (2.6, 0.3, 0.3), (2.72, 0.0, 0.0)],
                   sides=7, sw=S("town", "foliage"))
            for a in range(4):
                ang = a * 1.57 + 0.4
                m.gem((math.cos(ang) * 0.4, math.sin(ang) * 0.4, 1.9), 0.13, S("town", "leaves_red"), h=0.12)
        elif v == 2:   # stone lamp post on a thick plinth
            box(m, (0, 0, 0.5), (0.7, 0.7, 1.0), S("town", "pillar"), taper=(0.8, 0.8))
            box(m, (0, 0, 1.03), (0.62, 0.62, 0.06), S("town", "pillar_dark"))
            m.cyl((0, 0, 1.0), (0, 0, 2.05), 0.1, sw="common.metal_dark", sides=6)
            box(m, (0, 0, 2.2), (0.26, 0.26, 0.28), S("town", "lantern"))
            m.loft([(2.33, 0.2, 0.2), (2.45, 0.0, 0.0)], sides=4, sw="common.metal_dark")
        else:          # market cross with a bell
            box(m, (0, 0, 0.15), (0.94, 0.94, 0.3), S("town", "pillar_dark"))
            box(m, (0, 0, 0.36), (0.74, 0.74, 0.14), S("town", "pillar"))
            box(m, (0, 0, 1.3), (0.36, 0.36, 1.8), S("town", "pillar"), taper=(0.85, 0.85))
            box(m, (0, 0, 2.05), (0.7, 0.14, 0.14), S("town", "wood"))
            m.loft([(1.7, 0.0, 0.0), (1.76, 0.1, 0.1), (1.95, 0.14, 0.14)], sides=8, sw="common.gold",
                   mat=T(0.27, 0, 0))
    elif kit == "site":
        if v == 1:   # crane mast: a timber tower with a jib
            for x in (-0.3, 0.3):
                for y in (-0.3, 0.3):
                    box(m, (x, y, 1.25), (0.14, 0.14, 2.5), S("site", "pillar"))
            for z in (0.5, 1.3, 2.1):
                box(m, (0, 0, z), (0.74, 0.74, 0.08), S("site", "wood"))
            box(m, (0, 0, 0.25), (0.66, 0.66, 0.5), S("site", "stone_block"))
            box(m, (0, 0, 2.55), (0.8, 0.8, 0.1), S("site", "pillar_dark"))
            m.cyl((0.0, 0.0, 2.6), (0.0, 0.0, 2.6 + 0.01), 0.3, sw=S("site", "wood"), sides=8)
            box(m, (0.0, 0.0, 2.68), (0.96, 0.16, 0.12), S("site", "wood"))      # jib stub (inside the tile)
            m.cyl((0.42, 0.0, 2.6), (0.42, 0.0, 1.6), 0.015, sw=S("site", "rope"), sides=3)
            box(m, (0.42, 0.0, 1.5), (0.14, 0.14, 0.14), "common.metal_dark")
        elif v == 2:   # blossom tree
            box(m, (0, 0, 0.06), (0.7, 0.7, 0.12), S("site", "hay"))
            m.loft([(0.0, 0.26, 0.26), (1.2, 0.17, 0.17)], sides=6, sw=S("site", "pillar_dark"))
            m.loft([(1.1, 0.4, 0.4), (1.5, 0.5, 0.5), (2.1, 0.5, 0.5), (2.5, 0.25, 0.25), (2.6, 0.0, 0.0)],
                   sides=7, sw=S("site", "blossom"))
            for a in range(5):
                ang = a * 1.26
                m.gem((math.cos(ang) * 0.38, math.sin(ang) * 0.38, 1.7 + 0.1 * (a % 2)), 0.12, S("site", "blossom2"),
                      h=0.1)
        else:          # timber post bundle bound with rope
            box(m, (0, 0, 0.15), (0.9, 0.9, 0.3), S("site", "stone_block"))
            for x, y, h in ((-0.18, -0.15, 2.3), (0.18, -0.12, 2.1), (0.0, 0.2, 2.45), (0.2, 0.22, 1.9),
                            (-0.22, 0.2, 2.0)):
                m.cyl((x, y, 0.3), (x, y, h), 0.13, sw=S("site", "pillar") if x > 0 else S("site", "wood"), sides=6)
            for z in (0.8, 1.6):
                m.loft([(z, 0.4, 0.4), (z + 0.06, 0.4, 0.4)], sides=8, sw=S("site", "rope"))
    else:  # shrine
        if v == 1:   # fluted marble column with a capital
            box(m, (0, 0, 0.15), (0.92, 0.92, 0.3), S("shrine", "wall_dark"))
            m.loft([(0.3, 0.3, 0.3), (2.15, 0.26, 0.26)], sides=12, sw=S("shrine", "pillar"))
            box(m, (0, 0, 2.25), (0.8, 0.8, 0.2), S("shrine", "wall_light"), taper=(1.1, 1.1))
            box(m, (0, 0, 2.38), (0.86, 0.86, 0.06), S("shrine", "wall_trim"))
        elif v == 2:   # the Sun Warden: an original robed figure holding a sun disc, on a tall plinth
            box(m, (0, 0, 0.45), (0.9, 0.9, 0.9), S("shrine", "wall_dark"))
            box(m, (0, 0, 0.92), (0.84, 0.84, 0.06), S("shrine", "wall_trim"))
            m.loft([(0.95, 0.3, 0.26), (1.6, 0.22, 0.18), (1.95, 0.2, 0.15)], sides=8, sw=S("shrine", "pillar"))
            m.loft([(1.95, 0.1, 0.1), (2.2, 0.11, 0.11), (2.3, 0.0, 0.0)], sides=6, sw=S("shrine", "pillar"))
            m.cyl((0.0, -0.1, 2.1), (0.0, -0.32, 2.35), 0.04, sw=S("shrine", "pillar"), sides=4)
            m.cyl((0.0, -0.36, 2.42), (0.0, -0.4, 2.42), 0.17, sw="common.gold", sides=12)
        else:          # orange tree in a big planter
            m.loft([(0.0, 0.42, 0.42), (0.7, 0.46, 0.46), (0.76, 0.48, 0.48)], sides=8, sw=S("shrine", "terracotta"))
            box(m, (0, 0, 0.5), (0.92, 0.92, 0.12), S("shrine", "wall_trim"))
            m.loft([(0.76, 0.12, 0.12), (1.4, 0.09, 0.09)], sides=6, sw=S("shrine", "wood"))
            m.loft([(1.3, 0.4, 0.4), (1.7, 0.55, 0.55), (2.2, 0.5, 0.5), (2.45, 0.0, 0.0)], sides=8,
                   sw=S("shrine", "foliage"))
            for a in range(7):
                ang = a * 0.9
                m.gem((math.cos(ang) * 0.47, math.sin(ang) * 0.47, 1.6 + 0.25 * (a % 3)), 0.06,
                      S("shrine", "orange_fruit"), h=0.06)
    return m


# ================================================================== 2x2 blocks (site) and styled blocks
BLOCKS = {"town": 2, "site": 3, "shrine": 2}


def _block(kit, v, r, style=""):
    m = MeshBuilder()
    if style == "forge":
        box(m, (0, 0, 0.5), (1.9, 1.9, 1.0), S("site", "wall_dark"))
        box(m, (0, 0, 1.02), (1.94, 1.94, 0.06), S("site", "wall_light"))
        box(m, (0, -0.2, 1.1), (1.0, 0.9, 0.14), "common.coal")
        box(m, (0, -0.2, 1.17), (0.7, 0.6, 0.06), "common.glow_ember")
        box(m, (0.5, 0.5, 1.8), (0.7, 0.7, 1.6), S("site", "wall"), taper=(0.75, 0.75))   # chimney
        box(m, (-0.6, -0.7, 1.15), (0.5, 0.3, 0.3), "common.metal_dark")                    # anvil
        return m
    if kit == "site":
        if v == 1:   # stacked limestone blocks
            for x, y, z, s in ((-0.45, -0.45, 0.45, 0.9), (0.45, -0.45, 0.4, 0.8), (-0.45, 0.45, 0.4, 0.8),
                               (0.45, 0.45, 0.45, 0.9), (-0.2, 0.0, 1.25, 0.8), (0.4, 0.1, 1.2, 0.7)):
                box(m, (x, y, z), (s, s, s), S("site", "stone_block") if (x + y) > 0 else S("site", "wall"))
            box(m, (0.0, 0.0, 1.66), (0.9, 0.12, 0.06), S("site", "wood"))
        elif v == 2:   # lumber stack under a tarp
            for i in range(5):
                for j in range(4):
                    m.cyl((-0.95, -0.7 + j * 0.46, 0.2 + i * 0.32), (0.95, -0.7 + j * 0.46, 0.2 + i * 0.32), 0.16,
                          sw=S("site", "pillar") if (i + j) % 2 else S("site", "wood"), sides=6)
            m.loft([(1.5, 0.98, 0.98), (1.75, 0.6, 0.98)], sides=4, sw="common.canvas", flat=True)
        else:          # mortar mixing pit with buckets and sacks
            box(m, (0, 0, 0.6), (1.9, 1.9, 1.2), S("site", "wall"))
            box(m, (0, 0, 1.2), (1.6, 1.6, 0.04), S("site", "mortar"))
            for x, y in ((-0.6, -0.6), (0.6, 0.6), (0.55, -0.55)):
                box(m, (x, y, 1.45), (0.4, 0.4, 0.5), "common.sack", taper=(0.8, 0.8))
            m.loft([(1.2, 0.12, 0.12), (1.5, 0.15, 0.15)], sides=8, sw="common.metal", mat=T(-0.5, 0.5, 0))
        return m
    # town / shrine fallback: crate stack and goods
    box(m, (-0.45, -0.45, 0.5), (0.9, 0.9, 1.0), "common.crate")
    box(m, (0.45, 0.45, 0.5), (0.9, 0.9, 1.0), "common.crate_dark")
    box(m, (0.45, -0.45, 0.4), (0.8, 0.8, 0.8), "common.crate")
    box(m, (-0.45, 0.45, 0.4), (0.8, 0.8, 0.8), S(kit, "pillar_dark"))
    box(m, (0.0, 0.0, 1.4), (1.0, 1.0, 0.8), "common.crate")
    return m


# ================================================================== structures sized to their footprint
def _structure(kit, w, d, r):
    """A flat-roofed shrine-quarter house (white walls, coloured canopy, dome), filling w x d exactly."""
    m = MeshBuilder()
    hw, hd = w / 2 - 0.02, d / 2 - 0.02
    wall, honey, light = S(kit, "wall"), S(kit, "wall_dark"), S(kit, "wall_light")
    h = 2.3
    box(m, (0, 0, 0.15), (w + 0.04, d + 0.04, 0.3), honey)
    box(m, (0, 0, h / 2), (w - 0.04, d - 0.04, h), wall)
    box(m, (0, 0, 1.45), (w, d, 0.12), S(kit, "wall_trim"))
    sides = [((0, -hd), (1, 0), w), ((0, hd), (-1, 0), w), ((-hw, 0), (0, -1), d), ((hw, 0), (0, 1), d)]
    for (cx, cy), (tx, ty), length in sides:
        nx, ny = (0 if cx == 0 else (1 if cx > 0 else -1)), (0 if cy == 0 else (1 if cy > 0 else -1))
        ox, oy = cx + nx * 0.03, cy + ny * 0.03
        for k in range(int(length) // 2):
            off = -length / 2 + 1.0 + k * 2.0
            px, py = ox + tx * off, oy + ty * off
            sx, sy = (0.5, 0.05) if nx == 0 else (0.05, 0.5)
            if k % 2 == 0:
                box(m, (px, py, 0.75), (sx, sy, 1.15), S(kit, "door") if kit == "shrine" else S(kit, "wood"))
            else:
                box(m, (px, py, 1.0), (sx * 0.8, sy * 0.8 if nx else sy, 0.5), S(kit, "window"))
                box(m, (px, py, 0.72), (sx + (0.06 if nx == 0 else 0), sy + (0.06 if nx else 0), 0.06), light)
    for x in (-hw, hw):
        box(m, (x * 0.99, 0, h + 0.12), (0.14, d - 0.04, 0.24), light)
    for y in (-hd, hd):
        box(m, (0, y * 0.99, h + 0.12), (w - 0.04, 0.14, 0.24), light)
    if w >= 5:   # a small dome
        m.loft([(h, 0.9, 0.9), (h + 0.4, 0.85, 0.85), (h + 0.75, 0.55, 0.55), (h + 0.92, 0.0, 0.0)], sides=10,
               sw=S(kit, "wall_trim") if kit == "shrine" else light, mat=T(hw - 1.2, hd - 1.2, 0))
    # roof canopy (inside the footprint) and pots
    m.loft([(h + 0.6, hw * 0.55, hd * 0.45), (h + 0.75, hw * 0.5, hd * 0.4)], sides=4, flat=True,
           sw=S(kit, "awning") if kit == "shrine" else S(kit, "cloth"), mat=T(-hw * 0.3, -hd * 0.25, 0))
    for x, y in ((-hw * 0.6, -hd * 0.6), (-hw * 0.6, hd * 0.6), (0.0, hd * 0.6)):
        box(m, (x, y, h + 0.1), (0.04, 0.04, 0.6), S(kit, "wood"))
    for i in range(3):
        m.loft([(0.0, 0.12, 0.12), (0.22, 0.17, 0.17), (0.34, 0.08, 0.08)], sides=6,
               sw=S(kit, "terracotta") if kit == "shrine" else "common.barrel", mat=T(hw - 0.5 - i * 0.4, -hd + 0.5, h))
    return m


def _structure_sizes():
    sizes = {k: set() for k in NEW_KITS}
    mdir = os.path.join(palette.ROOT, "data", "maps")
    for fn in sorted(os.listdir(mdir)):
        if not fn.endswith(".json"):
            continue
        with open(os.path.join(mdir, fn), encoding="utf-8") as f:
            d = json.load(f)
        kit = d.get("dressing", {}).get("kit", "")
        if kit not in sizes:
            continue
        for r in d.get("walls", []):
            if len(r) >= 4 and min(r[2], r[3]) >= 3:
                sizes[kit].add((max(r[2], r[3]), min(r[2], r[3])))
    return sizes


def _cover_style_sizes():
    """(kit, style, length) for every styled low-cover rectangle in the maps."""
    out = set()
    mdir = os.path.join(palette.ROOT, "data", "maps")
    for fn in sorted(os.listdir(mdir)):
        if not fn.endswith(".json"):
            continue
        with open(os.path.join(mdir, fn), encoding="utf-8") as f:
            d = json.load(f)
        kit = d.get("dressing", {}).get("kit", "")
        for s in d.get("dressing", {}).get("styles", []):
            rect = s["rect"]
            for r in d.get("low_cover", []):
                if len(r) >= 4 and list(r[:4]) == list(rect):
                    out.add((kit, s["style"], max(rect[2], rect[3])))
    return out


# ================================================================== ramparts, border
def _rampart(kit, kind, r):
    m = MeshBuilder()
    h = STYLE[kit]["rampart_h"]
    wall, dark, light, trim = S(kit, "wall"), S(kit, "wall_dark"), S(kit, "wall_light"), S(kit, "wall_trim")
    box(m, (0, 0, 0.14), (1.02, 2.02, 0.28), dark)
    box(m, (0, 0, h / 2), (0.98, 1.96, h - 0.1), wall)
    box(m, (0, 0, 1.3), (1.0, 1.99, 0.12), trim)
    m.loft([(h - 0.06, 0.5, 1.0), (h + 0.2, 0.5, 0.3)], sides=4, flat=True,
           sw=S(kit, "roof_b") if kit != "shrine" else S("shrine", "wall_light"))
    if kind == "end":
        box(m, (0.45, 0, h / 2), (0.1, 1.9, h - 0.2), light)
        box(m, (0.5, 0, 0.7), (0.04, 0.6, 1.1), S(kit, "door"))
    return m


def _border(kit, kind, r):
    m = MeshBuilder()
    h = STYLE[kit]["border_h"]
    wall, dark, light, trim = S(kit, "wall"), S(kit, "wall_dark"), S(kit, "wall_light"), S(kit, "wall_trim")
    box(m, (0, 0, 0.15), (1.02, 1.02, 0.3), dark if kit != "town" else S("town", "pillar_dark"))
    box(m, (0, 0, h / 2), (0.98, 0.98, h - 0.1), wall)
    if kit == "town":
        for y in (-0.48,):
            box(m, (0, y, 1.3), (1.0, 0.04, 0.1), dark)
            box(m, (r.choice((-0.3, 0.3)), y, 0.8), (0.08, 0.04, 1.0), dark)
        m.loft([(h - 0.05, 0.5, 0.53), (h + 0.14, 0.5, 0.2)], sides=4, sw=trim, flat=True)
    elif kit == "site":
        box(m, (0, 0, h * 0.55), (1.0, 1.0, 0.06), light)
        for x in (-0.33, 0.0, 0.33):
            m.loft([(h - 0.05, 0.15, 0.15, x, 0.25), (h + 0.35 + r.uniform(0, 0.2), 0.14, 0.14, x, 0.25),
                    (h + 0.5 + r.uniform(0, 0.2), 0.0, 0.0, x, 0.25)], sides=5, sw=S("site", "wood"))
    else:
        box(m, (0, 0, 1.4), (1.0, 1.0, 0.14), trim)
        box(m, (0, 0, h + 0.04), (1.02, 1.02, 0.08), light)
    if kind == "gate":
        box(m, (0, -0.5, 0.75), (0.62, 0.05, 1.3), S(kit, "door"))
        box(m, (0, -0.52, 1.45), (0.78, 0.07, 0.14), light)
    if kind == "corner":
        box(m, (0, 0, h + 0.25), (0.7, 0.7, 0.5), wall)
        box(m, (0, 0, h + 0.52), (0.76, 0.76, 0.06), light if kit != "town" else trim)
    return m


# ================================================================== water pieces (inside water, <= 0.6)
def _water_piece(kit, name, r):
    m = MeshBuilder()
    if name == "well":
        m.loft([(0.0, 0.62, 0.62), (0.42, 0.62, 0.62)], sides=10, sw=S("town", "pillar"), cap1=False)
        m.loft([(0.42, 0.66, 0.66), (0.5, 0.66, 0.66)], sides=10, sw=S("town", "pillar_dark"))
        for x in (-0.55, 0.55):
            box(m, (x, 0, 0.54), (0.08, 0.08, 0.08), S("town", "wood"))
        m.cyl((-0.55, 0, 0.52), (0.55, 0, 0.52), 0.05, sw=S("town", "wood"), sides=5)
        m.loft([(0.3, 0.12, 0.12), (0.46, 0.13, 0.13)], sides=6, sw="common.barrel", mat=T(0.25, 0.3, 0))
    elif name == "fountain":
        for a in range(4):
            ang = a * math.pi / 2
            m.cone((math.cos(ang) * 0.3, math.sin(ang) * 0.3, 0.0), (math.cos(ang) * 0.5, math.sin(ang) * 0.5, 0.5),
                   0.04, S("shrine", "water_shallow"), sides=4)
        m.loft([(0.0, 0.42, 0.42), (0.16, 0.44, 0.44)], sides=10, sw=S("shrine", "wall_light"))
    elif name == "lily":
        for i in range(3):
            x, y = r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3)
            m.cyl((x, y, 0.0), (x, y, 0.02), r.uniform(0.1, 0.16), sw=S(kit, "foliage"), sides=6)
        m.gem((0.0, 0.1, 0.06), 0.05, S(kit, "flower_a"), h=0.04, sides=5)
    elif name == "petals":
        for i in range(6):
            box(m, (r.uniform(-0.35, 0.35), r.uniform(-0.35, 0.35), 0.01), (0.07, 0.05, 0.01),
                S(kit, ("flower_a", "flower_b")[i % 2]))
    return m


WATER = {"town": ["well", "lily"], "site": ["lily", "petals"], "shrine": ["fountain", "lily", "petals"]}


# ================================================================== flat decor (<= 0.25) for every kit
def _decor(kit, name, r):
    m = MeshBuilder()
    if name == "leaves":
        for i in range(9):
            box(m, (r.uniform(-0.4, 0.4), r.uniform(-0.4, 0.4), 0.008), (0.08, 0.05, 0.012),
                r.choice(("common.leaf_gold", "common.leaf_red", S("town", "foliage"))))
    elif name == "petals":
        for i in range(10):
            box(m, (r.uniform(-0.4, 0.4), r.uniform(-0.4, 0.4), 0.008), (0.05, 0.04, 0.01),
                r.choice(("common.petal", S("site", "blossom2") if kit == "site" else "common.petal", S(kit, "flower_a"))))
    elif name == "grass":
        for i in range(7):
            x, y = r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3)
            hh = r.uniform(0.1, 0.2)
            m.cone((x, y, 0.0), (x + r.uniform(-0.04, 0.04), y + r.uniform(-0.04, 0.04), hh), 0.035,
                   r.choice(("common.grass", "common.grass_dry" if kit in ("town", "shrine", "ember") else "common.grass",
                             S(kit, "foliage_b"))), sides=3)
    elif name == "flowers":
        for i in range(5):
            x, y = r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3)
            m.cone((x, y, 0.0), (x, y, 0.14), 0.025, "common.grass", sides=3)
            m.gem((x, y, 0.16), 0.04, S(kit, ("flower_a", "flower_b", "flower_c")[i % 3]), h=0.03, sides=5)
    elif name == "puddle":
        m.loft([(0.0, 0.34, 0.24), (0.01, 0.32, 0.22)], sides=8, sw="common.puddle")
    elif name == "cracks":
        for a in (0.2, 1.4, 2.6):
            box(m, (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.005), (0.35, 0.025, 0.008), "common.crack",
                mat=R(math.degrees(a), "Z"))
    elif name == "hay":
        for i in range(8):
            box(m, (r.uniform(-0.35, 0.35), r.uniform(-0.35, 0.35), 0.01), (0.22, 0.02, 0.015), "common.straw",
                mat=R(r.uniform(0, 180), "Z"))
    elif name == "pumpkins":
        for x, y, s in ((-0.15, 0.1, 1.0), (0.18, -0.12, 0.8)):
            m.loft([(0.0, 0.12 * s, 0.12 * s, x, y), (0.1 * s, 0.16 * s, 0.16 * s, x, y), (0.2 * s, 0.08 * s, 0.08 * s, x, y)],
                   sides=8, sw=S("town", "pumpkin"))
            m.cyl((x, y, 0.19 * s), (x, y, 0.24 * s), 0.02, sw=S("town", "ivy"), sides=4)
    elif name == "cobbles":
        for i in range(6):
            m.cyl((-0.3 + (i % 3) * 0.3, -0.15 + (i // 3) * 0.3, 0.0), (-0.3 + (i % 3) * 0.3, -0.15 + (i // 3) * 0.3, 0.02),
                  0.12, sw=S(kit, "path") if i % 2 else S(kit, "plaza"), sides=6)
    elif name == "planks":
        for i in range(3):
            box(m, (0, -0.2 + i * 0.2, 0.02 + i * 0.015), (0.8, 0.16, 0.03), S("site", "wood"),
                mat=R(r.uniform(-15, 15), "Z"))
    elif name == "sawdust":
        m.loft([(0.0, 0.36, 0.3), (0.02, 0.3, 0.24)], sides=7, sw=S("site", "detail"))
    elif name == "tools":
        m.cyl((-0.3, -0.1, 0.03), (0.3, 0.05, 0.03), 0.025, sw=S("site", "wood"), sides=4)
        box(m, (0.32, 0.05, 0.05), (0.08, 0.2, 0.08), "common.metal")
        box(m, (-0.1, 0.25, 0.04), (0.3, 0.12, 0.08), "common.metal_dark")
    elif name == "mosaic":
        for i in range(3):
            for j in range(3):
                box(m, (-0.24 + i * 0.24, -0.24 + j * 0.24, 0.006), (0.22, 0.22, 0.01),
                    S("shrine", ("tile_a", "tile_b", "plaza")[(i + j) % 3]))
    elif name == "pots":
        for x, y in ((-0.15, 0.1), (0.16, -0.1)):
            m.loft([(0.0, 0.07, 0.07, x, y), (0.12, 0.1, 0.1, x, y), (0.18, 0.08, 0.08, x, y)], sides=7,
                   sw=S("shrine", "terracotta"))
            m.gem((x, y, 0.21), 0.06, S("shrine", "flower_a"), h=0.03, sides=5)
    elif name == "stones":
        for i in range(3):
            rock(m, (r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3), 0.0), r.uniform(0.05, 0.09), S(kit, "edging"),
                 h=0.07, sides=4)
    return m


DECOR = {"town": ["leaves", "grass", "flowers", "puddle", "hay", "pumpkins", "cobbles", "stones"],
         "site": ["petals", "grass", "flowers", "puddle", "planks", "sawdust", "tools", "stones"],
         "shrine": ["petals", "grass", "flowers", "mosaic", "pots", "cracks", "cobbles"],
         # V5: extra flat decoration for the original kits
         "frost": ["grass", "cracks", "puddle"], "ember": ["grass", "cracks", "pots"],
         "mire": ["grass", "flowers", "puddle"], "castle": ["grass", "flowers", "petals", "leaves"]}


# ================================================================== overhead (>= 2.2 above walkable tiles)
def _overhead(kit, name, span):
    """Spans `span` walkable tiles between two wall tiles along X, centred; hangs at >= 2.2."""
    m = MeshBuilder()
    L = span + 1.0   # from wall centre to wall centre
    if name == "laundry":
        z = 2.45
        m.cyl((-L / 2, 0, z), (L / 2, 0, z - 0.02), 0.012, sw="common.rope", sides=3)
        for i in range(int(span * 2)):
            x = -span / 2 + 0.25 + i * 0.5
            box(m, (x, 0, z - 0.17), (0.3, 0.02, 0.3), S(kit, ("accent_c", "tile_b", "tile_a", "flower_b")[i % 4]))
    elif name == "canopy":   # cloth strips with gaps between them, so players under it stay visible
        z = 2.4
        for k, y in enumerate((-0.3, 0.0, 0.3)):
            box(m, (0, y, z - 0.03 * (k % 2)), (L - 0.1, 0.13, 0.025), S(kit, ("awning", "awning_b", "accent_a")[k]))
        for x in (-L / 2 + 0.1, L / 2 - 0.1):
            box(m, (x, 0, z + 0.06), (0.06, 0.84, 0.06), S(kit, "wood"))
    else:  # bunting
        z = 2.5
        m.cyl((-L / 2, 0, z), (L / 2, 0, z), 0.01, sw="common.rope", sides=3)
        for i in range(int(span * 3)):
            x = -span / 2 + 0.17 + i * 0.33
            m.poly([(x - 0.1, 0, z), (x + 0.1, 0, z), (x, 0, z - 0.2)], S(kit, ("accent_a", "accent_b", "accent_c")[i % 3]))
            m.poly([(x + 0.1, 0.001, z), (x - 0.1, 0.001, z), (x, 0.001, z - 0.2)], S(kit, ("accent_a", "accent_b", "accent_c")[i % 3]))
    return m


OVERHEAD = {"town": ["laundry", "bunting"], "site": ["bunting"], "shrine": ["bunting"], "castle": ["bunting"],
            "ember": ["bunting"]}
OVERHEAD_SPANS = (1, 2, 3)


# ================================================================== scatter and backdrop (outside the border)
def _scatter(kit, name, r):
    m = MeshBuilder()
    if name == "house":
        wall = S(kit, "wall")
        roof = {"town": S("town", "wall_trim"), "site": S("site", "wall_trim"), "shrine": S("shrine", "wall_light")}[kit]
        box(m, (0, 0, 1.2), (3.0, 2.4, 2.4), wall)
        if kit == "town":
            for y in (-1.2, 1.2):
                for x in (-1.0, 0.0, 1.0):
                    box(m, (x, y, 1.3), (0.1, 0.05, 2.2), S("town", "wall_dark"))
            box(m, (0, -1.21, 1.3), (0.5, 0.04, 0.6), S("town", "window"))
        if kit == "shrine":
            m.loft([(2.4, 0.9, 0.9), (2.9, 0.7, 0.7), (3.2, 0.0, 0.0)], sides=10, sw=S("shrine", "wall_trim"))
        else:
            m.loft([(2.4, 1.6, 1.35), (3.6, 1.6, 0.05)], sides=4, flat=True, sw=roof)
            box(m, (0.9, 0.5, 3.4), (0.4, 0.4, 0.9), S(kit, "wall_dark"))      # chimney
        box(m, (0, -1.22, 0.6), (0.6, 0.05, 1.2), S(kit, "door"))
    elif name == "tree":
        leaf = {"town": S("town", "foliage"), "site": S("site", "foliage"), "shrine": S("shrine", "foliage")}[kit]
        m.cyl((0, 0, 0), (0, 0, 1.6), 0.2, sw=S(kit, "wood"), sides=5)
        m.loft([(1.2, 0.9, 0.9), (2.0, 1.4, 1.3), (3.0, 1.1, 1.1), (3.6, 0.3, 0.3)], sides=7, sw=leaf)
        if kit == "town":
            m.gem((0.6, -0.6, 2.4), 0.5, S("town", "leaves_red"), h=0.4)
    elif name == "tree2":
        if kit == "site":
            m.cyl((0, 0, 0), (0, 0, 1.4), 0.16, sw=S("site", "pillar_dark"), sides=5)
            m.loft([(1.2, 0.9, 0.9), (1.8, 1.2, 1.2), (2.6, 0.8, 0.8), (3.0, 0.0, 0.0)], sides=7, sw=S("site", "blossom"))
        elif kit == "shrine":   # cypress
            m.cyl((0, 0, 0), (0, 0, 0.8), 0.15, sw=S("shrine", "wood"), sides=5)
            m.loft([(0.6, 0.45, 0.45), (2.5, 0.55, 0.55), (4.6, 0.0, 0.0)], sides=6, sw=S("shrine", "foliage"))
        else:
            cone_tree(m, (0, 0, 0), 1.0, 3.8, S("town", "wood"), S("town", "ivy"))
    elif name == "haystack":
        m.loft([(0.0, 1.0, 1.0), (0.8, 1.1, 1.1), (1.6, 0.6, 0.6), (2.0, 0.0, 0.0)], sides=8, sw="common.hay")
    elif name == "stall":
        box(m, (0, 0, 0.45), (2.0, 1.0, 0.9), S(kit, "wood"))
        for x in (-0.95, 0.95):
            box(m, (x, 0.45, 1.2), (0.08, 0.08, 1.4), S(kit, "wood"))
        m.loft([(1.9, 1.1, 0.7), (2.1, 1.1, 0.1)], sides=4, flat=True, sw=S(kit, "awning"))
    elif name == "scaffold":
        for x in (-1.0, 1.0):
            for y in (-0.6, 0.6):
                box(m, (x, y, 2.0), (0.12, 0.12, 4.0), S("site", "pillar"))
        for z in (1.3, 2.6, 3.9):
            box(m, (0, 0, z), (2.2, 1.3, 0.08), S("site", "wood"))
        box(m, (0, 1.0, 2.0), (2.0, 0.6, 4.0), S("site", "wall"))
    elif name == "hedge":
        box(m, (0, 0, 0.6), (3.0, 0.8, 1.2), S(kit, "foliage"), taper=(0.95, 0.9))
    elif name == "rock":
        rock(m, (0, 0, -0.1), 0.9, S(kit, "pillar_dark"), h=1.0, sides=6)
    return m


SCATTER = {"town": ["house", "tree", "tree2", "haystack", "stall", "rock"],
           "site": ["house", "tree", "tree2", "scaffold", "hedge", "rock"],
           "shrine": ["house", "tree", "tree2", "stall", "rock"]}


def _backdrop(kit, name, r):
    m = MeshBuilder()
    if name == "range":
        for i in range(7):
            x = -30 + i * 10 + r.uniform(-3, 3)
            hh = r.uniform(8, 16) if kit != "shrine" else r.uniform(5, 10)
            ww = r.uniform(10, 16)
            m.loft([(0.0, ww * 1.2, ww, x, 0), (hh, ww * 0.6, ww * 0.5, x, 0), (hh * 1.25, 0.0, 0.0, x, 0)], sides=6,
                   sw=[S(kit, "backdrop2"), S(kit, "backdrop")])
            if kit == "town":   # autumn forest dots on the hills
                for k in range(3):
                    m.gem((x + r.uniform(-ww * 0.6, ww * 0.6), -ww * 0.3, hh * 0.35), r.uniform(1.5, 2.6),
                          S("town", "foliage") if k % 2 else S("town", "leaves_red"), h=r.uniform(1.5, 2.5))
    elif name == "town":   # a distant cluster of houses / towers
        for i in range(6):
            x = -20 + i * 8 + r.uniform(-2, 2)
            hh = r.uniform(4, 9)
            box(m, (x, 0, hh / 2), (5.0, 4.0, hh), S(kit, "wall"))
            if kit == "shrine":
                m.loft([(hh, 2.0, 2.0, x, 0), (hh + 1.6, 1.4, 1.4, x, 0), (hh + 2.4, 0.0, 0.0, x, 0)], sides=8,
                       sw=S("shrine", "wall_trim"))
            else:
                m.loft([(hh, 2.6, 2.1, x, 0), (hh + 2.4, 2.6, 0.1, x, 0)], sides=4, flat=True, sw=S(kit, "wall_trim"))
        if kit == "site":   # the old castle on the hill
            m.cyl((14, 6, 0), (14, 6, 18), 3.0, sw=S("site", "backdrop2"), sides=8)
            m.cone((14, 6, 18), (14, 6, 23), 3.4, S("site", "wall_trim"), sides=8)
    return m


BACKDROP = {"town": ["range", "town"], "site": ["range", "town"], "shrine": ["range", "town"]}


# ================================================================== registry
def assets():
    out = []
    for kit in NEW_KITS:
        h = STYLE[kit]["wall_h"]
        for style in ("wall", "wallb", "wallc"):
            for kind, variants in (("straight", 2), ("end", 1), ("join", 1)):
                for v in range(1, variants + 1):
                    aid = "env_%s_%s_%s%s" % (kit, style, kind, "_v%d" % v if variants > 1 else "")
                    out.append(module(aid, (lambda kit=kit, kind=kind, aid=aid, h=h, st=style:
                                            _fin(WALLS[kit], kind, aid, h, st)), "wall", kit=kit, style=style, kind=kind))
        for name, fn in _faces(kit).items():
            aid = "env_%s_face_%s" % (kit, name)
            out.append(module(aid, (lambda fn=fn, aid=aid: _fin_face(fn, aid)), "face", kit=kit, open_ok=True))
        for v in (1, 2, 3):
            aid = "env_%s_pillar_v%d" % (kit, v)
            out.append(module(aid, (lambda kit=kit, v=v, aid=aid: finish(_pillar(kit, v, rng(aid)))), "pillar", kit=kit))
        for v in range(1, BLOCKS[kit] + 1):
            aid = "env_%s_block_v%d" % (kit, v)
            out.append(module(aid, (lambda kit=kit, v=v, aid=aid: finish(_block(kit, v, rng(aid)))), "block", kit=kit))
        for kind in ("mid", "end"):
            for v in ((1, 2) if kind == "mid" else (1,)):
                aid = "env_%s_rampart_%s%s" % (kit, kind, "_v%d" % v if kind == "mid" else "")
                out.append(module(aid, (lambda kit=kit, kind=kind, aid=aid: finish(_rampart(kit, kind, rng(aid)))),
                                  "rampart", kit=kit, kind=kind))
        aid = "env_%s_rampart_buttress" % kit
        out.append(module(aid, (lambda kit=kit: finish(_buttress(kit))), "face", kit=kit))
        for kind in ("straight_v1", "straight_v2", "corner", "gate"):
            aid = "env_%s_border_%s" % (kit, kind)
            k = kind.split("_")[0]
            out.append(module(aid, (lambda kit=kit, k=k, aid=aid: finish(_border(kit, k, rng(aid)))), "border",
                              kit=kit, kind=k))
        for kind in ("straight", "end", "join"):
            aid = "env_%s_window_%s" % (kit, kind)
            out.append(module(aid, (lambda kit=kit, kind=kind, aid=aid: finish(_window(kit, kind, rng(aid)))),
                              "window", kit=kit, kind=kind, open_ok=True))
        for name in COVER[kit]:
            aid = "env_%s_cover_%s" % (kit, name)
            out.append(module(aid, (lambda kit=kit, n=name, aid=aid: finish(_cover(kit, n, rng(aid)))), "low_cover",
                              kit=kit, open_ok=True))
        for name in WATER[kit]:
            aid = "env_%s_water_%s" % (kit, name)
            out.append(module(aid, (lambda kit=kit, n=name, aid=aid: finish(_water_piece(kit, n, rng(aid)))),
                              "water_decor", kit=kit, open_ok=True))
        for name in SCATTER[kit]:
            aid = "env_%s_scatter_%s" % (kit, name)
            out.append(module(aid, (lambda kit=kit, n=name, aid=aid: finish(_scatter(kit, n, rng(aid)))), "scatter",
                              kit=kit, open_ok=True))
        for name in BACKDROP[kit]:
            aid = "env_%s_backdrop_%s" % (kit, name)
            out.append(module(aid, (lambda kit=kit, n=name, aid=aid: finish(_backdrop(kit, n, rng(aid)))), "backdrop",
                              kit=kit, open_ok=True))
    for kit in ALL_KITS:
        for name in DECOR.get(kit, []):
            aid = "env_%s_decor_%s" % (kit, name)
            out.append(module(aid, (lambda kit=kit, n=name, aid=aid: finish(_decor(kit, n, rng(aid)))), "decor",
                              kit=kit, open_ok=True))
        for name in OVERHEAD.get(kit, []):
            for span in OVERHEAD_SPANS:
                aid = "env_%s_overhead_%s_%d" % (kit, name, span)
                out.append(module(aid, (lambda kit=kit, n=name, s=span: finish(_overhead(kit, n, s))), "overhead",
                                  kit=kit, span=span, open_ok=True))
    out.append(module("env_site_block_forge", (lambda: finish(_block("site", 0, rng("forge"), "forge"))), "block",
                      kit="site", style="forge"))
    for kit, sizes in _structure_sizes().items():
        for w, d in sorted(sizes):
            aid = "env_%s_structure_%dx%d" % (kit, w, d)
            out.append(module(aid, (lambda kit=kit, w=w, d=d, aid=aid: finish(_structure(kit, w, d, rng(aid)))),
                              "structure", kit=kit, w=w, d=d))
    for kit, style, length in sorted(_cover_style_sizes()):
        aid = "env_%s_cover_%s_%d" % (kit, style, length)
        out.append(module(aid, (lambda kit=kit, s=style, n=length, aid=aid: finish(_cover_style(kit, s, n, rng(aid)))),
                          "low_cover", kit=kit, open_ok=True))
    return out


def _fin(body, kind, aid, h, style="wall"):
    m = MeshBuilder()
    body(m, kind, rng(aid), h, style)
    return finish(m)


def _fin_face(fn, aid):
    m = MeshBuilder()
    fn(m, rng(aid))
    return finish(m)


def _buttress(kit):
    m = MeshBuilder()
    box(m, (0, -0.52, 0.65), (0.36, 0.08, 1.3), S(kit, "wall_dark"), taper=(0.8, 0.6))
    return m
