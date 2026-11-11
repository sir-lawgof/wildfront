"""Builds the environment palette (docs/ENVIRONMENT.md section 3, colour scripts from
docs/VISUAL_UPGRADE_AND_MAPS.md section 3).

Writes:
  art/palette/palette_env.json and assets/palette/palette_env.json  swatch name -> [col, row]
  assets/palette/palette_env.png        16 x 32 cells of 8 px (only if missing, or with --force)
  assets/palette/palette_env_emission.png  16 x 32 mask: red = the cell glows, green = the cell sways in the wind
                                           (foliage, cloth, banners; always rewritten)

Layout (16 columns x 32 rows):
  rows 0-7    two rows per original kit (frost, ember, mire, castle)
  rows 8-10   shared ("common.*"). Row 9 cols 0-1 (common.banner, common.banner_dark) are tinted per instance.
  rows 12-17  two rows per new kit (town, site, shrine)
  rows 18-24  one accent row per kit (frost, ember, mire, castle, town, site, shrine): the 10% of each map's
              60/30/10 colour script (banners, awnings, shutters, doors, flowers, lanterns, painted tiles)
  rows 25-27  house variants for town, site, shrine (wallb*, capb, wallc*, capc)
Same column meaning in every kit:
  row A: ground_a ground_b path detail wall wall_dark wall_light wall_trim | shore edging spawn plaza skirt
         skirt_detail backdrop backdrop2
  row B: pillar pillar_dark wood cloth foliage water_shallow water_deep glow | x1..x8 (kit extras, named per kit)
  accent row: see ACCENTS.
Run:  python art/palette/make_env_palette.py [--force]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_palette import CELL, ROOT, hex_rgb, write_png  # noqa: E402

GRID_W, GRID_H = 16, 32

ROW_A = ["ground_a", "ground_b", "path", "detail", "wall", "wall_dark", "wall_light", "wall_trim",
         "shore", "edging", "spawn", "plaza", "skirt", "skirt_detail", "backdrop", "backdrop2"]
ROW_B = ["pillar", "pillar_dark", "wood", "cloth", "foliage", "water_shallow", "water_deep", "glow"]
ACCENTS = ["accent_a", "accent_b", "accent_c", "awning", "awning_b", "shutter", "door", "flower_a", "flower_b",
           "flower_c", "lantern", "window", "tile_a", "tile_b", "foliage_b", "roof_b"]

# Colour scripts. 60% base (ground, walls), 30% secondary (pillars, wood, foliage), 10% accents (accent row).
KITS = {
    # Frostgate: cold blues and slate, warmed by torchlight orange, deep red banners, amber windows, pine greens.
    "frost": {
        "a": ["#96afc6", "#8ea8bf", "#7891ae", "#a7bfd4", "#5a6878", "#3c4756", "#7c8b9c", "#e2ecf5",
              "#cfe3ee", "#7c8894", "#9fb0be", "#98a8b6", "#c3d1dc", "#a3b5c4", "#dfe8ef", "#71849a"],
        "b": ["#7f8b96", "#555f69", "#5e4430", "#8e1f24", "#2c5a42", "#b5dcef", "#28507a", "#9fe8ff"],
        "x": ["snow", "icicle", "ice", "metal", "rope", "pine_dark", "bark", "dark"],
        "xc": ["#e4eef6", "#cfeefc", "#a6dcf2", "#6a6f75", "#8a7a5a", "#1d4a36", "#3e3026", "#353e48"],
        "acc": ["#e0782a", "#b02a2a", "#d8a03a", "#8e1f24", "#c9572a", "#2c5a42", "#5a3a26", "#e07a40", "#f0d050",
                "#c03030", "#ffb04a", "#ffc860", "#3a5f8a", "#c9d8e6", "#3f7a52", "#3a4652"],
    },
    # Ember Outpost: sand and terracotta, with teal and turquoise tiles, indigo cloth and green palms.
    "ember": {
        "a": ["#caa46c", "#c09a62", "#9c7650", "#b48a58", "#b8784e", "#86543a", "#d6a47a", "#6b4a2e",
              "#8f7a5a", "#a68660", "#b39870", "#a08a70", "#cca468", "#b48c58", "#c07a5a", "#9e5e46"],
        "b": ["#d2ae7c", "#9f8058", "#6b4a2e", "#3a3f8a", "#4e8a3a", "#4fb0b4", "#1f6670", "#ffb347"],
        "x": ["tarp", "rug", "pottery", "metal", "rope", "fruit", "cactus", "dark"],
        "xc": ["#d8c08a", "#2a8a8e", "#b8643c", "#7a6e60", "#b09a6a", "#e0a020", "#5a8a3a", "#3a2a1e"],
        "acc": ["#2aa8a8", "#3a3f8a", "#e0a020", "#2a8a8e", "#b8432e", "#1f6670", "#5a3a8a", "#e05a7a", "#f0c040",
                "#4e8a3a", "#ffb347", "#ffc870", "#30b0b8", "#2a5aa0", "#3e7a2e", "#a04a30"],
    },
    # Mirewatch: moss and teal water, violet swamp flowers, yellow lantern light, rust-red rot.
    "mire": {
        "a": ["#48522f", "#414a2a", "#6b5639", "#556236", "#717a6a", "#4b5246", "#8c9585", "#4f7a3a",
              "#3e3a28", "#5b5a42", "#575c40", "#5d5f52", "#424a2d", "#383f27", "#2c3a30", "#3a4a3a"],
        "b": ["#5e4c38", "#3a2e22", "#7a6242", "#4a3a5a", "#4a7a32", "#3f7a6a", "#1c4440", "#d8f070"],
        "x": ["lily", "reed", "mushroom", "metal", "rope", "lantern", "root", "dark"],
        "xc": ["#4f8a3a", "#8a8a4a", "#b05a3a", "#4a4a44", "#7a6a4a", "#f0d050", "#3a2c1e", "#1e2218"],
        "acc": ["#8a4ab8", "#9a3e24", "#f0d050", "#5a3a6a", "#7a2a1e", "#3a5a4a", "#4a3020", "#a050d0", "#c070e0",
                "#e0c040", "#ffd860", "#f0e070", "#3f8a7a", "#5a7a3a", "#6a9a3a", "#5a2a20"],
    },
    # Castle Courtyard: rich lawn greens, warm stone, heraldic blues and golds, flower beds.
    "castle": {
        "a": ["#5a8f3e", "#538638", "#b0a690", "#649a48", "#b8ab94", "#8a7e6a", "#d8ccb4", "#8c5a3a",
              "#c0b8a8", "#948a78", "#a49c88", "#b4ab96", "#5a9a3e", "#4e8a36", "#5e8a5a", "#9a968c"],
        "b": ["#c2b8a2", "#8e8470", "#6b4a2e", "#2a4ea8", "#3a7a2e", "#5fb4d8", "#286e9e", "#ffe9a0"],
        "x": ["flower_red", "flower_yellow", "flower_purple", "metal", "rope", "roof", "statue", "dark"],
        "xc": ["#d0303a", "#f0c030", "#8a4ac8", "#7a7c82", "#b09a6a", "#34548a", "#c4beb2", "#2a3628"],
        "acc": ["#2a4ea8", "#e0b030", "#b02a30", "#2a4ea8", "#d8a020", "#3a5a8a", "#6a3a22", "#e03a4a", "#f0d040",
                "#9a50d0", "#ffd070", "#ffe090", "#2a4ea8", "#e8d8a8", "#4a8a34", "#34548a"],
    },
    # Amberhollow: ochre plaster, terracotta roofs, teal shutters, red and mustard awnings, orange-gold trees.
    "town": {
        "a": ["#8a8070", "#7f7667", "#a59684", "#9c7f56", "#d8ac62", "#5a3a24", "#ecca8a", "#b4522e",
              "#6e6656", "#6a6052", "#8f8a74", "#b4a488", "#8a8a46", "#a06a30", "#8a6a4a", "#a87c52"],
        "b": ["#a89a84", "#6e6252", "#7a5232", "#bc3a2a", "#d88a2a", "#4a8a86", "#24525a", "#ffb84a"],
        "x": ["hay", "pumpkin", "leaves_red", "metal", "rope", "shutter", "ivy", "dark"],
        "xc": ["#dcb85a", "#e07a20", "#b8402a", "#6a6a6e", "#a8905a", "#2f8a86", "#4a7a32", "#2e2218"],
        "acc": ["#d8a42a", "#2f8a86", "#bc3a2a", "#bc3a2a", "#d8a42a", "#2f8a86", "#6a3a22", "#e04a3a", "#f0c040",
                "#8a4ab0", "#ffb84a", "#ffc458", "#3a6aa8", "#eee6d4", "#c86a1e", "#9a4426"],
    },
    # Newkeep Yard: fresh pale timber, cream limestone, slate roofs, green hedges, heraldic banners, blossom.
    "site": {
        "a": ["#6f9a48", "#68924a", "#8a7452", "#c8aa78", "#ddd2b6", "#a89c82", "#f0e8d4", "#4a5868",
              "#6a6048", "#7a6648", "#86a05e", "#bab2a2", "#6a9a44", "#5a8a3c", "#6a8a6a", "#8aa08a"],
        "b": ["#c8a06a", "#8a6a44", "#d4ac74", "#2a5ab0", "#4a8a34", "#5a9ac0", "#2a5a80", "#ffd27a"],
        "x": ["blossom", "blossom2", "stone_block", "metal", "rope", "hay", "mortar", "dark"],
        "xc": ["#f0a0bc", "#fae0e8", "#d4caae", "#6a6e74", "#b09a6a", "#d8c070", "#c0b8a8", "#2a2a26"],
        "acc": ["#2a5ab0", "#d83a3a", "#f0c030", "#2a5ab0", "#d83a3a", "#3a7a5a", "#7a5232", "#f0a0bc", "#f0d040",
                "#ffffff", "#ffd27a", "#ffe09a", "#4a5868", "#c83a8a", "#5aa040", "#3e4a5a"],
    },
    # Sunwell Cloister: white and honey stone, turquoise and cobalt mosaics, orange trees, coloured canopies.
    "shrine": {
        "a": ["#bfa271", "#b6996a", "#cdb98f", "#a98d5f", "#ece0c4", "#c0a87c", "#fbf4e4", "#2a58b0",
              "#3a9aa8", "#a88e62", "#c4ad80", "#c9b48a", "#b8a868", "#9aa058", "#b0a08a", "#c8b8a0"],
        "b": ["#f2ead8", "#c8b490", "#8a5a34", "#e0702a", "#3e7a32", "#3ab8c8", "#1a6a90", "#ffe090"],
        "x": ["turquoise", "cobalt", "orange_fruit", "metal", "rope", "terracotta", "canopy2", "dark"],
        "xc": ["#2ab0b0", "#2a50b0", "#f09020", "#d8b040", "#b09a6a", "#c0603a", "#c03a5a", "#3a2e22"],
        "acc": ["#2ab0b0", "#2a50b0", "#e0702a", "#e0702a", "#c03a5a", "#2a50b0", "#8a5a34", "#e04a90", "#f0c040",
                "#ffffff", "#ffd070", "#ffe8a0", "#2ab0b0", "#2a50b0", "#5aa040", "#c0603a"],
    },
}
# House variants for the new kits (one row each): every building picks one, so rooftops and facades vary.
VARIANT_NAMES = ["wallb", "wallb_dark", "wallb_light", "capb", "wallc", "wallc_dark", "wallc_light", "capc"]
VARIANTS = {
    "town": ["#ecdcb4", "#4a3220", "#f6ead0", "#4f6278", "#d8957a", "#5a3424", "#eab49a", "#8a3a22"],
    "site": ["#cfa86e", "#7a5a34", "#e0bc84", "#4a5868", "#b8b4aa", "#86827a", "#d2cec4", "#3e4a5a"],
    "shrine": ["#e6c890", "#b89660", "#f4dcaa", "#2ab0b0", "#cfe0e8", "#9ab4c4", "#e8f2f6", "#2a50b0"],
}
VARIANT_ROWS = {"town": 25, "site": 26, "shrine": 27}
KIT_ROWS = {"frost": 0, "ember": 2, "mire": 4, "castle": 6, "town": 12, "site": 14, "shrine": 16}
ACCENT_ROWS = {"frost": 18, "ember": 19, "mire": 20, "castle": 21, "town": 22, "site": 23, "shrine": 24}

COMMON = {
    8: [("stone_light", "#a8a49a"), ("stone", "#7e7a72"), ("stone_dark", "#55524c"), ("metal_light", "#b8bcc2"),
        ("metal", "#7a7c82"), ("metal_dark", "#3e4046"), ("rope", "#b09a6a"), ("glass", "#9ad0e0"),
        ("cloth_white", "#e8e4dc"), ("cloth_black", "#26242a"), ("cloth_red", "#9b2020"), ("cloth_blue", "#26449a"),
        ("wood_light", "#b08a5a"), ("wood", "#7a5530"), ("wood_dark", "#4a321c"), ("gold", "#d8b040")],
    9: [("banner", "#9a9a9a"), ("banner_dark", "#6a6a6a"), ("crystal", "#e8f0ff"), ("crystal_dark", "#a8b8d8"),
        ("ring", "#f0f0f0"), ("danger", "#e03020"), ("danger_dark", "#801810"), ("rune", "#b080ff"),
        ("altar", "#8a8478"), ("altar_dark", "#5a564e"), ("bone", "#e8dcc0"), ("black", "#141416"),
        ("trap", "#5a5c60"), ("trap_dark", "#2e3034"), ("pole", "#5a4636"), ("white", "#ffffff")],
    10: [("glow_white", "#ffffff"), ("glow_fire", "#ff9a30"), ("glow_ember", "#ff6a20"), ("glow_frost", "#9fe8ff"),
         ("glow_magic", "#b080ff"), ("glow_gold", "#ffe070"), ("glow_green", "#a0f070"), ("glow_red", "#ff4030"),
         ("fire_yellow", "#ffe070"), ("fire_orange", "#ff9a30"), ("fire_red", "#e04020"), ("ash", "#4a4a4a"),
         ("coal", "#2a2422"), ("soot", "#3a3430"), ("smoke", "#8a8a8a"), ("spark", "#fff0c0")],
    11: [("hay", "#d8bc66"), ("straw", "#c8a454"), ("sack", "#b8a07a"), ("barrel", "#7a5232"),
         ("barrel_band", "#4a4a4c"), ("crate", "#a07a4a"), ("crate_dark", "#6e5232"), ("canvas", "#d8ceb4"),
         ("leaf_gold", "#e0a830"), ("leaf_red", "#c0482a"), ("petal", "#f4c0d0"), ("grass", "#5a8a36"),
         ("grass_dry", "#a8a050"), ("puddle", "#5a6a78"), ("crack", "#3a3632"), ("moss", "#4a6a2e")],
}
_KIT_ORDER = ["frost", "ember", "mire", "castle", "town", "site", "shrine"]
EMISSIVE = ["common.glow_white", "common.glow_fire", "common.glow_ember", "common.glow_frost", "common.glow_magic",
            "common.glow_gold", "common.glow_green", "common.glow_red", "common.fire_yellow", "common.fire_orange",
            "common.fire_red", "common.spark", "common.crystal", "common.rune"] + \
           ["%s.glow" % k for k in _KIT_ORDER] + ["%s.lantern" % k for k in _KIT_ORDER] + \
           ["%s.window" % k for k in _KIT_ORDER]
# Cells that sway in the wind (env.gdshader moves them by height above the ground).
SWAY = ["%s.%s" % (k, n) for k in _KIT_ORDER for n in ("foliage", "cloth", "foliage_b", "awning", "awning_b")] + \
       ["common.banner", "common.banner_dark", "common.leaf_gold", "common.leaf_red", "common.grass",
        "common.grass_dry", "common.canvas", "frost.pine_dark", "mire.reed", "castle.flower_red",
        "castle.flower_yellow", "castle.flower_purple", "site.blossom", "site.blossom2", "town.ivy",
        "shrine.canopy2", "town.leaves_red"]


def build():
    cells, colours = {}, {}

    def put(name, c, r, hx):
        cells[name] = [c, r]
        colours[name] = hex_rgb(hx)

    for kit in _KIT_ORDER:
        k = KITS[kit]
        r0 = KIT_ROWS[kit]
        for c, (n, hx) in enumerate(zip(ROW_A, k["a"])):
            put("%s.%s" % (kit, n), c, r0, hx)
        for c, (n, hx) in enumerate(zip(ROW_B + k["x"], k["b"] + k["xc"])):
            put("%s.%s" % (kit, n), c, r0 + 1, hx)
        for c, (n, hx) in enumerate(zip(ACCENTS, k["acc"])):
            name = "%s.%s" % (kit, n)
            if name in cells:  # an extra of the same name already exists: keep the extra
                continue
            put(name, c, ACCENT_ROWS[kit], hx)
    for kit, cols in VARIANTS.items():
        for c, (n, hx) in enumerate(zip(VARIANT_NAMES, cols)):
            put("%s.%s" % (kit, n), c, VARIANT_ROWS[kit], hx)
    for row, entries in COMMON.items():
        for c, (n, hx) in enumerate(entries):
            put("common." + n, c, row, hx)
    return cells, colours


def main():
    force = "--force" in sys.argv
    cells, colours = build()
    for n in EMISSIVE + SWAY:
        assert n in cells, n
    meta = {"_doc": "Environment palette: swatch name -> [col, row] in palette_env.png. Generated by "
                    "make_env_palette.py; colours live in the PNG.",
            "grid": GRID_W, "grid_w": GRID_W, "grid_h": GRID_H, "cell_px": CELL, "kits": _KIT_ORDER,
            "banner_cells": ["common.banner", "common.banner_dark"], "emissive": EMISSIVE, "sway": SWAY,
            "swatches": dict(sorted(cells.items(), key=lambda kv: (kv[1][1], kv[1][0])))}
    import json
    for p in (os.path.join(ROOT, "art", "palette", "palette_env.json"),
              os.path.join(ROOT, "assets", "palette", "palette_env.json")):
        with open(p, "w", newline="\n") as f:
            json.dump(meta, f, indent=1)
    png = os.path.join(ROOT, "assets", "palette", "palette_env.png")
    if force or not os.path.exists(png):
        grid = [[(255, 0, 255)] * GRID_W for _ in range(GRID_H)]
        for n, (c, r) in cells.items():
            grid[r][c] = colours[n]
        rows = []
        for y in range(GRID_H * CELL):
            row = []
            for x in range(GRID_W * CELL):
                row.extend(grid[y // CELL][x // CELL] + (255,))
            rows.append(row)
        write_png(png, GRID_W * CELL, GRID_H * CELL, rows)
        print("wrote", png)
    mask = [[[0, 0] for _ in range(GRID_W)] for _ in range(GRID_H)]
    for n in EMISSIVE:
        c, r = cells[n]
        mask[r][c][0] = 255
    for n in SWAY:
        c, r = cells[n]
        mask[r][c][1] = 255
    write_png(os.path.join(ROOT, "assets", "palette", "palette_env_emission.png"), GRID_W, GRID_H,
              [[v for x in range(GRID_W) for v in (mask[y][x][0], mask[y][x][1], 0, 255)] for y in range(GRID_H)])
    print("env palette: %d swatches, %d emissive, %d sway" % (len(cells), len(EMISSIVE), len(SWAY)))


if __name__ == "__main__":
    main()
