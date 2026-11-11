"""Amberhollow: an autumn hillside market town (VISUAL_UPGRADE_AND_MAPS.md section 4, map 1).

A Z-shaped main street joins the two spawns: team A's leg runs up the east side (x 25-31), bends across the
central market plaza, and team B's leg runs up the west side. Two-room houses line both sides with doorways and
windows onto the street, so crossing it means being seen from both sides. Lanes per half, west to east:
the garden alley (x 1-3), the back lane (x 15-17, which becomes the other team's main street past the plaza),
the main street, and the east alley (x 37-39). Landmarks: the wagon, the well, the bell post (centre obelisk),
the corner house (power position over the plaza, entered from the back lane), the laundry yard, the barn.
"""
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mapgen import Canvas, export  # noqa: E402

W, H = 41, 73
cv = Canvas(W, H)

# ---- west of the main street: corner house (power position) and long house
# Corner house: windows over the plaza (north) and the street (east); doors to the back lane and the street.
cv.box(18, 43, 24, 50)
cv.pts([(20, 43), (21, 43), (22, 43)], "W")          # plaza windows
cv.pts([(24, 44), (24, 45)], "W")                     # street windows
cv.set(18, 47, ".")                                   # back-lane door
cv.set(24, 48, ".")                                   # street door
cv.hline(19, 23, 47)                                  # inner wall
cv.set(21, 47, ".")
cv.set(19, 47, ".")
# Long house: two rooms, street windows, a door each side.
cv.box(18, 52, 24, 62)
cv.pts([(24, 54), (24, 58), (24, 59)], "W")
cv.set(24, 56, ".")
cv.set(18, 60, ".")
cv.set(18, 54, "W")
cv.hline(19, 23, 57)
cv.set(21, 57, ".")

# ---- east of the main street: the inn and the bakery, with the east alley behind them
cv.box(32, 43, 36, 49)
cv.pts([(32, 44), (32, 47)], "W")
cv.set(32, 45, ".")
cv.set(36, 48, ".")
cv.set(34, 43, "W")                                   # looks out over the plaza
cv.box(32, 52, 36, 62)
cv.pts([(32, 54), (32, 55), (32, 59), (32, 60)], "W")
cv.set(32, 57, ".")
cv.set(36, 61, ".")
cv.set(36, 55, "W")
cv.hline(33, 35, 57)
cv.set(34, 57, ".")

# ---- the west block: the barn (big two-room building) and the laundry garden
cv.box(4, 51, 14, 62)
cv.vline(9, 52, 61)
cv.set(9, 55, ".")
cv.set(9, 58, ".")
cv.set(4, 54, ".")
cv.set(4, 59, ".")
cv.set(14, 57, ".")
cv.pts([(4, 56), (14, 53), (14, 60)], "W")
cv.set(6, 51, ".")
cv.set(12, 51, "W")
# Laundry garden: hedges and a tree, open to the plaza and the back lane.
cv.hline(5, 8, 47, "c")
cv.hline(11, 13, 45, "c")
cv.set(7, 44, "P")
cv.set(12, 49, "P")
# Garden wall along the alley side, with gaps.
cv.vline(4, 43, 45)
cv.vline(4, 48, 49)

# ---- main street: a handcart and crates (cover), market counters near the plaza
cv.hline(27, 28, 53, "c")
cv.set(30, 58, "c")
cv.set(26, 61, "c")
cv.set(31, 47, "c")

# ---- spawn road (y 64-71): yard walls with gates, crates
cv.pts([(1, 63), (3, 63)], "#")                       # yard wall with a gate into the garden alley
cv.hline(37, 39, 63, "c")
cv.set(21, 66, "c")
cv.set(35, 66, "c")
for x in range(23, 35, 2):
    cv.set(x, 69, "A")
for x in range(24, 34, 3):
    cv.set(x, 67, "A")

# ---- the plaza (centre, y 31-41): the wagon, the well, market stalls, the bell post
cv.hline(23, 25, 39, "c")                             # broken-down wagon
cv.fill(28, 38, 29, 39, "~")                          # well
cv.hline(32, 34, 40, "c")                             # market stall counter by the inn
cv.set(16, 41, "P")                                   # lamp post at the back-lane mouth
cv.set(36, 37, "P")                                   # tree at the alley mouth
cv.hline(1, 2, 41, "c")                               # fence across the garden alley (step around)
cv.set(20, 36, "o")

# ---- the cottage on the spawn road (fills the dead corner, gives the west lanes a covered route to spawn)
cv.box(6, 64, 13, 69)
cv.set(6, 66, ".")
cv.set(13, 67, ".")
cv.set(9, 64, ".")
cv.pts([(11, 64), (8, 69)], "W")
cv.set(3, 68, "c")
cv.set(17, 70, "c")

# ---- more plaza cover: lamp posts by the bell post, a cart of pumpkins, stall counters
cv.set(17, 38, "P")
cv.hline(9, 10, 38, "c")
cv.set(13, 41, "c")
cv.set(25, 36, "c")

# ---- objectives and FFA spawns
cv.set(28, 48, "O")                                   # Obelisk on team A's leg of the Z (main street, 20+ tiles from spawn)
cv.pts([(2, 58), (38, 45), (21, 60), (16, 66), (11, 43), (10, 67)], "F")

export(cv, "amberhollow", "Amberhollow", theme={"floor": "#8a7a52", "floor2": "#82724c", "wall": "#c9a46a", "pillar": "#b07a3a", "water": "#3f7f86",
    "sky": "#e8c79a", "fog": "#e2c59a", "sky_top": "#4f7fc0", "sky_horizon": "#f2d4a8",
    "sky_ground": "#8a6a44", "cloud": "#fff0dc", "cloud_cover": 0.4, "sun_color": "#ffd8a0",
    "sun_yaw": -60, "sun_pitch": -38, "sun_energy": 1.15, "ambient_energy": 0.9, "fog_color": "#d8c8b0",
    "fog_density": 0.0025, "weather": "autumn", "shadow_tint": "#5a6a98", "grade": {"contrast": 1.08,
    "saturation": 1.08}},
    dressing={"kit": "town", "styles": [{"rect": [23, 39, 3, 1], "style": "wagon"}]},
    extra={"bot_routes": [
        [[38, 60], [38, 44], [38, 32], [38, 14], [36, 6], [28, 4]],
        [[2, 64], [2, 44], [8, 32], [12, 16], [12, 6]],
        [[16, 62], [16, 44], [18, 32], [24, 20], [24, 10], [16, 5]]],
    "lanes": [
        {"name": "plaza", "rects": [[1, 36, 39, 7]]},
        {"name": "main street", "rects": [[25, 43, 7, 21]]},
        {"name": "back lane", "rects": [[15, 43, 3, 21]]},
        {"name": "west alley", "rects": [[1, 43, 3, 21], [5, 43, 10, 8]]},
        {"name": "east alley", "rects": [[37, 43, 3, 21]]},
        {"name": "houses", "rects": [[18, 43, 7, 21], [32, 43, 5, 21], [4, 51, 11, 12]]},
        {"name": "spawn road", "rects": [[1, 63, 39, 9]]}]})
