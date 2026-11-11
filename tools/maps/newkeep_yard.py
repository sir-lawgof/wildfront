"""Newkeep Yard: a town building a new keep on a spring morning (VISUAL_UPGRADE_AND_MAPS.md section 4, map 2).

The half-built keep fills the centre: unfinished walls with window gaps, scaffolding you can shoot through, stone
blocks and a crane inside. Around it, per half: the forge workshop (south-west), the stables (south-east), the
stone yard with block stacks and carts (south of the keep). Lanes for team A (south), mirrored for team B:
  - the long road up the east side (x 56-62): long sightlines for bows and staffs;
  - the stone yard and the keep (centre): mixed range, cover everywhere;
  - the mill alley along the west side (x 1-5): tight corners for melee.
Past the centre each lane turns into the other team's opposite lane (the road becomes their alley), so pushing a
flank always ends in close quarters.
"""
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mapgen import Canvas, export  # noqa: E402

N = 65
cv = Canvas(N, N)
C = N // 2  # 32

# ---- the half-built keep (x 24-40, y 24-40), drawn for the south half; the mirror completes it
cv.hline(24, 40, 40)                                    # south wall
cv.pts([(27, 40), (28, 40), (36, 40)], "W")             # unfinished window gaps
cv.fill(31, 40, 33, 40, ".")                            # main gate (3 wide)
cv.vline(24, 32, 40)                                    # west wall (south half)
cv.vline(40, 32, 40)                                    # east wall (south half)
cv.pts([(24, 35), (24, 36)], ".")                       # side door (west)
cv.pts([(40, 37), (40, 33)], "W")
cv.set(40, 35, ".")                                     # side door (east)
# inside: a half-built inner wall, stone block stacks, scaffolding, the crane
cv.hline(28, 32, 35)
cv.set(30, 35, "W")
cv.fill(35, 36, 36, 37, "#")                            # stone stack
cv.hline(27, 29, 38, "c")                               # mortar troughs and planks
cv.set(37, 33, "P")                                     # crane mast
cv.set(32, 32, "o")                                     # the keep's ground floor obelisk (centre)

# ---- scaffolding along the keep's south face (see-through, can't walk)
cv.hline(25, 29, 42, "W")
cv.hline(35, 39, 42, "W")

# ---- the stone yard (south of the keep): block stacks and carts, open to the spawn
cv.fill(20, 46, 21, 47, "#")
cv.fill(43, 45, 44, 46, "#")
cv.fill(30, 49, 31, 50, "#")
cv.hline(25, 27, 45, "c")                               # cart
cv.hline(36, 37, 48, "c")                               # cart
cv.set(34, 52, "c")
cv.set(24, 51, "c")
cv.set(32, 44, "P")                                     # timber post / lifting frame

# ---- the forge workshop (south-west): two rooms, forge yard
cv.box(6, 44, 17, 54)
cv.vline(11, 45, 53)
cv.set(11, 47, ".")
cv.set(11, 51, ".")
cv.pts([(17, 47), (17, 48)], ".")                       # big doors to the yard
cv.set(6, 50, ".")                                      # back door to the mill alley
cv.set(13, 44, ".")                                     # north door
cv.pts([(17, 51), (8, 44), (15, 54)], "W")
cv.pts([(6, 46)], "W")
cv.fill(8, 49, 9, 50, "#")                              # the forge (a solid block inside)

# ---- the stables (south-east): stalls you can see over, windows on the road
cv.box(45, 49, 54, 58)
cv.pts([(54, 51), (54, 52), (54, 55), (54, 56)], "W")   # road windows
cv.set(54, 53, ".")
cv.pts([(48, 49), (49, 49)], ".")                       # north doors
cv.pts([(45, 54)], ".")
cv.hline(46, 48, 53, "c")                               # stall rails
cv.hline(51, 53, 53, "c")
cv.set(51, 58, ".")

# ---- the long road (east, x 56-62): fences, a broken cart, a hay wagon
cv.vline(55, 40, 47, "c")                               # roadside fence (shoot over it)
cv.set(59, 50, "c")
cv.hline(59, 60, 41, "c")
cv.set(62, 56, "P")                                     # milestone tree

# ---- the mill alley (west, x 1-5): tight and twisty, with the mill wall
cv.vline(5, 33, 42)
cv.set(5, 37, ".")
cv.hline(2, 4, 45, "c")
cv.vline(3, 49, 52)
cv.hline(1, 2, 56)

# ---- the outer yard between the workshop and the keep
cv.vline(20, 36, 41)
cv.set(20, 38, "W")
cv.hline(9, 14, 39, "c")                                # sawhorses and timber
cv.set(14, 34, "P")                                     # blossom tree
cv.set(48, 36, "P")                                     # blossom tree
cv.fill(46, 40, 47, 41, "#")                            # lumber stack

# ---- spawn (south, y 60-62) and objectives
for x in range(25, 40, 2):
    cv.set(x, 62, "A")
for x in range(27, 38, 3):
    cv.set(x, 60, "A")
cv.hline(20, 22, 57, "c")
cv.hline(41, 43, 58, "c")
cv.set(8, 57, "#")
cv.set(8, 58, "#")
cv.set(12, 47, "O")                                     # forge obelisk, inside the yard doors (19-20 tiles from spawn)
cv.pts([(3, 62), (60, 44), (14, 50), (50, 55), (31, 47), (42, 52)], "F")

export(cv, "newkeep_yard", "Newkeep Yard", theme={"floor": "#6f8a4a", "floor2": "#688244", "wall": "#d8ccb2", "pillar": "#c8b48a", "water": "#4f8fb0",
    "sky": "#cfe4f2", "fog": "#d8e8f0", "sky_top": "#5d9be0", "sky_horizon": "#d4ecf8",
    "sky_ground": "#7a9a5a", "cloud": "#ffffff", "cloud_cover": 0.45, "sun_color": "#fff4e0",
    "sun_yaw": 40, "sun_pitch": -42, "sun_energy": 1.2, "ambient_energy": 0.9, "fog_color": "#dceaf2",
    "fog_density": 0.003, "weather": "petals", "shadow_tint": "#6080b0", "grade": {"contrast": 1.06,
    "saturation": 1.08}},
    dressing={"kit": "site", "styles": [{"rect": [8, 49, 2, 2], "style": "forge"}, {"rect": [25, 45, 3, 1], "style": "cart"}, {"rect": [36, 48, 2, 1], "style": "cart"}, {"rect": [59, 41, 2, 1], "style": "cart"}]},
    extra={"bot_routes": [
        [[58, 58], [58, 40], [58, 24], [56, 12], [40, 6]],
        [[3, 58], [3, 44], [3, 34], [4, 20], [4, 8], [20, 4]]],
    "lanes": [
        {"name": "keep", "rects": [[24, 32, 17, 9]]},
        {"name": "road", "rects": [[55, 32, 8, 31]]},
        {"name": "mill alley", "rects": [[1, 32, 5, 31]]},
        {"name": "stone yard", "rects": [[18, 41, 27, 16]]},
        {"name": "forge", "rects": [[6, 32, 12, 23]]},
        {"name": "stables", "rects": [[45, 32, 10, 27]]},
        {"name": "spawn", "rects": [[1, 57, 63, 7]]}]})
