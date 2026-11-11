"""Sunwell Cloister: a sunlit shrine plaza for small, fast games (VISUAL_UPGRADE_AND_MAPS.md section 4, map 3).

The centre is a cloister courtyard: a reflecting pool with the Sun Warden statue on its plinth in the middle
(blocks sight), ringed by an arcade of arches you can see and shoot through but must enter by the gaps. One main
gate faces each spawn, straight across the pool. Outside the cloister a long, narrow lane runs along the south
side (and, mirrored, the north side) with right-angle jogs and alcoves under coloured canopies. Spawns sit at the
east (team A) and west (team B) ends, a few steps from the action.
"""
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mapgen import Canvas, export  # noqa: E402

N = 41
cv = Canvas(N, N)

# ---- the cloister: outer wall (x/y 10..30), arcade (x/y 13..27), pool and statue in the middle
cv.hline(10, 30, 30)                                  # south outer wall
cv.vline(10, 21, 30)                                  # west outer wall (south half)
cv.vline(30, 20, 30)                                  # east outer wall (south half)
# Main gates, 3 wide and centred on the pool: rows 19-21 in the east (team A) and the west (team B). Only
# rows 20-21 of the east gate and row 21 of the west gate are in team A's half; the mirror fills in the rest.
cv.fill(30, 20, 30, 21, ".")
cv.set(10, 21, ".")
cv.pts([(15, 30), (25, 30)], ".")                     # side doors to the south lane
# arcade: arches (windows) with columns every few tiles; gaps to get in
cv.hline(13, 27, 27, "W")
cv.vline(13, 21, 27, "W")
cv.vline(27, 20, 27, "W")
cv.pts([(13, 27), (27, 27), (17, 27), (23, 27), (13, 24), (27, 24)], "P")
cv.fill(27, 20, 27, 21, ".")                          # main arch (east), lines up with the gate
cv.set(13, 21, ".")                                   # main arch (west)
cv.set(20, 27, ".")                                   # south arch gap
# the reflecting pool and the statue
cv.fill(18, 20, 22, 22, "~")
cv.set(20, 20, "P")                                   # the Sun Warden on its plinth (centre)
# planters with orange trees in the courtyard corners (low cover)
cv.set(16, 24, "c")
cv.set(24, 24, "c")

# ---- the south lane (y 31-33), the bazaar row (y 34-39) with alcoves and jogs
cv.fill(2, 35, 6, 39, "#")
cv.fill(9, 34, 14, 39, "#")
cv.fill(17, 36, 23, 39, "#")                          # the alcove in front of it is the "canopy nook"
cv.fill(19, 32, 21, 33, "#")                          # the jog: a well-house pushes into the lane
cv.fill(26, 34, 30, 39, "#")
cv.fill(33, 35, 38, 39, "#")
cv.set(16, 34, "c")                                   # fruit cart in the nook
cv.set(24, 35, "c")
cv.set(8, 32, "c")

# ---- the south-west porch (team B's way into the south lane; mirrored for team A in the north-east)
cv.vline(6, 23, 28)
cv.hline(2, 4, 26, "c")
cv.set(8, 24, "P")

# ---- team A's spawn court (east, y 20-29)
cv.vline(33, 25, 28)
cv.set(36, 27, "P")
for p in [(35, 21), (37, 21), (35, 23), (37, 23), (39, 22), (36, 25)]:
    cv.set(*p, "A")
cv.pts([(32, 21), (32, 22)], ".")

cv.pts([(38, 33), (8, 29), (18, 25), (25, 33)], "F")

export(cv, "sunwell_cloister", "Sunwell Cloister", theme={"floor": "#d8c49a", "floor2": "#d0bc92", "wall": "#e8dcc0", "pillar": "#f0e6d0", "water": "#2fa0b8",
    "sky": "#bfe0f4", "fog": "#f0e4c8", "sky_top": "#3f8fe0", "sky_horizon": "#f4e8cc",
    "sky_ground": "#c8a878", "cloud": "#ffffff", "cloud_cover": 0.2, "sun_color": "#fff0d0",
    "sun_yaw": 20, "sun_pitch": -55, "sun_energy": 1.15, "ambient_energy": 1.0, "fog_color": "#f2e6cc",
    "fog_density": 0.002, "weather": "motes", "shadow_tint": "#6a88c0", "grade": {"contrast": 1.06,
    "saturation": 1.1}},
    dressing={"kit": "shrine"},
    extra={"max_team_size": 4, "bot_routes": [
        [[36, 32], [20, 34], [4, 32], [4, 22]],
        [[36, 9], [24, 9], [20, 6], [10, 8], [4, 10], [4, 17]]],
    "lanes": [
        {"name": "courtyard", "rects": [[14, 20, 13, 7]]},
        {"name": "arcade", "rects": [[11, 20, 19, 10]]},
        {"name": "south lane", "rects": [[1, 31, 39, 9]]},
        {"name": "spawn court", "rects": [[31, 20, 9, 11]]},
        {"name": "porch", "rects": [[1, 20, 9, 11]]}]})
