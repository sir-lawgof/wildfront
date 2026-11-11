# Visual Upgrade and New Maps — instructions for Claude Code

Read this whole file before starting, plus:

- `docs/GDD.md` and `docs/DECISIONS.md`;
- `docs/ASSETS.md` and `docs/ENVIRONMENT.md` (the pipelines you'll extend);
- `docs/SKILL_OVER_LEVEL.md` and `docs/UI_OVERHAUL.md` (things you must not break).

This task has three parts:

1. **Characters:** lean, fluid, stylised-realistic character models inspired by **The Witcher 3**, replacing the current blocky rigid-segment bodies.
2. **Environments:** much more decoration and a wider, livelier colour scheme on every map.
3. **New maps:** three new maps inspired by **Call of Duty 4's Crossfire, Backlot and Showdown**.

Work the same way as the other docs:

- One phase at a time (section 6), starting with **V0**.
- Show me a plan first and wait for approval.
- Take screenshots of every change and check them yourself before showing me.
- Run the tests and the balance tools.
- Don't make git commits.
- Log decisions in `docs/DECISIONS.md`.
- **[Owner decision]** marks questions to put to me, with options and a recommendation.

Never copy assets, names, layouts or landmarks from The Witcher 3, Call of Duty or OSRS. Take inspiration from their style and design principles only. All names, models and layouts are original.

## 1. Where things stand

- **Characters** (`art/blender/characters/base_body.py`, `lib/rig.py`, `client/match/character_model.gd`): rigid low-poly segments, each parented to one bone, with chunky proportions (big head and hands, short legs, about 1.84 tiles tall). They're flat-shaded from one palette texture. Clips are generated from a pose library (`anims/poses.py`, `clips.py`). Armour is generated per tier (`gear/armour.py`, `weapons.py`). See `art/previews/char_melee_3.png`: boxy limbs, stiff joints.
- **Environments** (`art/blender/env/`, `client/match/env/`): kits per map, generated ground, merged chunks, an env palette with two rows per theme, and a sky shader and weather per map. Maps read as pale and low-contrast (Frostgate is nearly all white-blue; Castle is grey and green), with sparse decoration.
- **Maps** (`data/maps/*.json`): 4 maps, as rectangles mirrored by point symmetry. Walls and pillars block movement and line of sight; water blocks movement only. A `dressing` block controls visuals only.

## 2. Characters: lean, fluid, Witcher-inspired

### Target look

- **Realistic, athletic proportions:** about 7–7.5 heads tall, lean builds, natural hands and feet sizes. No chunky or toy-like shapes.
- **Smooth shapes:** smooth-shaded, organic forms with no visible boxes, and enough geometry at shoulders, elbows, knees and hips for clean bends.
- **Layered, grounded gear:**
  - Gambeson or tunic under armour, belts, straps, buckles, pouches, scabbards, bracers.
  - Hoods and cloaks, tabards that hang.
  - Visible material contrast: metal catches light, leather is satin, cloth is matte.
- **Weathered, lived-in surfaces:** subtle wear on edges, dirt toward the feet, stitching and rivets as texture detail.
- **Faces and hair:** simple but believable, with a few seeded face and hair variants per player.
- **Readability still comes first.** At the in-game camera a player is about 100 px tall, so most fine detail is lost. Silhouette, proportion, colour blocks and animation are what players will actually see:
  - Style must still be readable at a glance: plate is broad and bright, hide is mid-tone with a hood or coif, robes are long and flowing.
  - Each tier must still be distinguishable, including in greyscale.
  - Keep the existing team colour (tabard or stole, plus the ground ring) and the UI4 overhead rules.
- Scale stays about the same in-game height. If lean bodies read too thin, add a subtle rim light or outline (a shader option) rather than bulking the body back up.

### Technical approach

- **Skinned meshes replace rigid segments.**
  - One humanoid `Skeleton3D`: root, hips, three spine bones, neck, head, clavicles, upper and lower arms (with twist bones), hands (simplified finger chains), thighs, shins, feet, toes.
  - Short **bone chains for cloaks, tabards and hair**, for physics-driven secondary motion.
  - Keep the existing socket names (`socket_weapon`, `socket_offhand`, `socket_back`) and map old bone names to the new ones, so gameplay code, `anim_sets.json` and the attachment rules keep working.
- **Base body source** [Owner decision]:
  - **Option A (recommended):** I model or sculpt a lean base body and head in Blender and save it as `art/manual/base_body.blend`. The scripts handle rigging, weights, variants, LODs and export. I'm comfortable in Blender, and a human-made base gives the best realism.
  - **Option B:** generate the base with MPFB (MakeHuman's Blender add-on). Its assets are CC0. Scripts then trim and stylise it. Record it in `ASSET_LICENSES.md`.
  - **Option C:** fully scripted (sculpt-free, smooth subdivided lofts). Least realistic; use only if A and B are refused.
- **Armour and clothing fit the body automatically.** Generators build each piece, then scripts fit it with Shrinkwrap plus thickness and copy skin weights from the body (Blender's Data Transfer). Every piece is skinned to the same skeleton.
  - Hidden-surface rules stay: body regions under armour are hidden, as `character_model.gd` does today.
  - Gear `.glb` files carry their own skinned meshes bound to the shared skeleton by bone name.
- **Materials and textures, while keeping data-driven colours:**
  - Move from flat palette cells to **textured PBR-lite materials**: albedo, roughness, metallic and normal maps.
  - Shared **tileable detail textures** per material type (metal, leather, cloth, mail, skin, wood, fur), made by script (Blender bake or procedural noise in Python). I may repaint them.
  - A **tint mask** keeps tier, ornament-kit and team colours coming from `palette.json`, `tiers.json` and the existing per-instance shader uniforms. The texture gives detail; the palette gives colour.
  - Bake normals and ambient occlusion from a higher-detail version in Blender headless (Cycles), at 1024² per character plus a 512² atlas per gear set.
- **Budgets (LOD0):**

  | Piece | Budget |
  | --- | --- |
  | Body | 6,000–9,000 triangles |
  | Each armour or clothing piece | up to 2,500 triangles |
  | Weapon | up to 1,500 triangles |
  | Full character | 15,000 max |

  Use Godot's automatic LOD generation, and confirm LOD1 and LOD2 kick in at the default zoom. **Performance target:** 10 players plus effects on the busiest map, no worse than 10% below today's fps on my RTX 4070, and above 60 fps on a mid-range GPU (state your assumption).

### Fluid animation

- **Locomotion:** a blend space by speed (idle → walk → run) with turn-in-place and start/stop transitions, so movement never pops. Keep walk and run speeds synced to tiles per tick.
- **Upper and lower body layering:** attack, cast, eat, block and special clips play on the upper body over walking and running, so players can fight on the move without sliding.
- **Animation quality:** anticipation, follow-through and overlapping action. Weight shifts in idles. Each attack has a wind-up, a strike and a recovery, while keeping the **impact frame on the server tick** (`anim_sets.json`). Two or three idle variants and hit reactions by direction.
- **Secondary motion:** cloaks, tabards, hair and loose straps use Godot's spring-bone simulation (`SpringBoneSimulator3D`, if the installed version has it; otherwise a simple custom spring), with collision against the body so cloth never clips.
- **Look-at:** head and upper spine turn toward the current target (Godot's skeleton modifiers, such as `LookAtModifier3D`).
- **Clip source** [Owner decision]:
  - **Option A (recommended):** retarget a CC0 animation library (Quaternius' Universal Animation Library, from ASSETS.md) for locomotion, idles and reactions, and keep script-made or hand-made attack clips for our weapon types. Mocap-like base motion is the fastest route to "fluid".
  - **Option B:** everything keyframed by script, using a richer pose library with easing curves and procedural overlap.
- Keep every existing clip name or provide a mapping, so `actor_view.gd` keeps working. Re-check freeze, death, spawn and spectator behaviour.

## 3. Environments: more decoration, more colour

Everything in `docs/ENVIRONMENT.md` section 1 still applies: gameplay data owns the map, blockers read as blockers, and decoration on walkable tiles stays flat (under 0.25 tall). Keep `tests/test_environment.gd` passing.

### Colour: give every map a real palette

- Each map gets a **colour script** in its `theme` block, following the 60/30/10 rule:
  - a dominant base (60%);
  - a secondary (30%);
  - **accent colours** (10%) that contrast with the base, often in complementary colour.

  Accents go on banners, awnings, doors, shutters, flowers, cloth, lanterns, painted tiles and market goods.
- Starting points (tune in screenshots):
  - **Frostgate:** warm torchlight orange and deep red banners against the blues; amber windows; pine greens.
  - **Ember Outpost:** teal and turquoise tiles, indigo cloth and green palms against the sand and terracotta.
  - **Mirewatch:** moss and teal water with violet swamp flowers, yellow lantern light and rust-red rot.
  - **Castle Courtyard:** flower beds (red, yellow, violet), heraldic blues and golds, warm stone, rich lawn greens.
- **Expand the env palette:** more rows per theme (base, secondary, accent, foliage, light, shadow tint) and a set of shared accent swatches. With the textured approach (below), the palette tints detail textures instead of being flat colours.
- **Lighting and grading per map:**
  - A time of day with a warm key light and cool shadows, or the reverse for night or dusk maps.
  - `WorldEnvironment` adjustments: contrast, saturation, an optional colour lookup.
  - Glow on emissive lights, SSAO for grounding, and light volumetric fog where it fits.
  - Values live in the map's `theme`. Players must still stand out from the ground (greyscale check).

### Decoration: fill the world without blocking the fight

- **Density target:** every 10 × 10 tile area of a map has at least one point of interest and visible clutter, tuned per map. Use the screenshot overview to check there are no bare stretches.
- **Where decoration goes:**
  - **Wall bases and corners (on blocked tiles or their edges):** crates, barrels, sacks, firewood, tools, rubble, vines, moss.
  - **On walls:** banners, lanterns, torches, shutters, signs, hanging plants, weapon racks, washing lines between walls above head height. Overhead pieces use the occlusion cut-out so they never hide players.
  - **Walkable tiles (flat only):** rugs, cracks, puddles, fallen leaves, petals, straw, cart tracks, mosaics, painted tiles, short grass and flower tufts under 0.25 tall.
  - **Outside the border:** dense scenery: trees, houses, carts, market stalls, tents, rocks, distant smoke.
- **Ground:** replace the checker look with **blended terrain materials** (grass, dirt, stone, sand, snow, mud) painted by the existing layer rules: paths, shores, edging, plazas. Keep a faint tile grid only when the grid option is on.
- **Living world:** wind on foliage, banners and cloth (vertex shader). Chimney smoke, birds, butterflies or fireflies by theme, flickering torch light (emissive plus at most 4 real lights), and water ripples. Ambient sound beds per map if `sfx.gd` supports loops.
- **Environment materials match the new characters:** textured, tinted detail materials (stone, plaster, timber, thatch, tile, metal, foliage), so characters and world look like one game.
- **Performance:** keep merged chunks for static geometry and use `MultiMeshInstance3D` for grass and scatter, with distance fade. Keep ENVIRONMENT.md's draw-call and fps checks, updated for the new budgets.

## 4. New maps inspired by Call of Duty 4

### Design principles to borrow

- **Three lanes:** a contested centre lane and two flanking lanes from each spawn to the other.
- **Clear sightlines, broken up:** long lanes for ranged and magic, and tight corners and rooms for melee.
- **Power positions:** spots that control an area, each with a counter route.
- **Crossfire:** lanes overlooked from both sides, so crossing them is a decision.
- **Readable landmarks:** every area is nameable ("the wagon", "the scaffold", "the statue") for team calls.

### Technical additions needed

Wildfront maps are flat tile grids, mirrored by point symmetry. Call of Duty uses second-floor windows and balconies. Translate that into two new feature types in the map format and `shared/map_grid.gd`:

- **`windows`:** wall tiles you **can't walk through but can see and shoot through**. They're the same rules as water, drawn as window frames, arrow slits, railings, low walls and arches. This is how "shooting into the street from a building" works on a flat grid.
- **`low_cover`:** sandbags, crates, carts, fences and market counters with the **same rules**, drawn as low props. Players can stand behind them and shoot over them.
- **Buildings with interiors:** walls with doorway gaps and windows. **Roofs are cut away** whenever a player is inside, or the camera would look through them. Alternatively, draw interiors open-topped with wall-top caps (your call, with screenshots of both).
- Update the minimap, bot pathing and line-of-sight code, `test_environment.gd` and the map validator for the new types, with tests.
- **Symmetry:**
  - Keep point symmetry for fairness. A Z-shaped layout is naturally point-symmetric.
  - Use `unique` for centre pieces.
  - Validate every map with bot matches: each side's win rate must be 45–55% over at least 100 bot matches per supported mode.
  - Report spawn-to-objective distances.
- **[Owner decision] High ground (optional, later):** raised walkable platforms reached by stairs, giving +1 range to ranged and magic and line of sight over low cover. Recommend leaving this out of this task and revisiting after the three maps are tested.

### Map 1: inspired by Crossfire, "the Z-street town"

- **What made the original work:** a town split by a long main street with buildings along both sides, so anyone crossing gets caught in crossfire from windows. The streets form a Z with each team spawning at one end, plus interior fights and side alleys for flanking.
- **Wildfront version:**
  - **Size:** about 40 × 72 tiles. Long; check that `MapGrid` and the camera bounds handle a non-square map.
  - **Layout:** the main street forms a **Z** between the two spawns. Two- or three-room buildings line both sides, with doorways and `windows` facing the street. **Back alleys** behind each row of buildings are the flank lanes.
  - **Centre:** where the Z turns, a small plaza with a broken-down wagon (`low_cover`) and a well. The obvious crossfire zone.
  - **Power positions:** corner buildings overlooking the street, each reachable from an alley so it can be countered.
- **Theme:** an autumn hillside market town. Warm ochre plaster, terracotta roofs, teal shutters, red and mustard awnings, orange-gold trees, vines, cobbles, hay, laundry lines.
- **Modes:** Clan Clash, Free-for-All, Obelisks (one at each end of the Z, one at the centre plaza), plus Rune Ritual and Hold the Banner if they exist.
- **Name:** [Owner decision]. Suggest three original names.

### Map 2: inspired by Backlot, "the building site"

- **What made the original work:** a medium-sized construction site with a multi-floor building under construction at one side. Its centre is ringed by smaller buildings and a market, with long main-street sightlines next to close-quarters rooms, and three lanes.
- **Wildfront version:**
  - **Size:** about 64 × 64.
  - **Layout:**
    - **Centre:** a **half-built stone keep** with scaffolding, timber frames, stacked stone blocks and a wooden crane (all blockers, or `low_cover` where you can see through). Inside are open rooms with window gaps.
    - **Around it:** a workshop with a forge, stables (the "garage"), a timber store (the "tin building") and a tavern (the "market"), each with its own doors and windows.
    - **Lanes:** a **long main road** along one side (ranged lane), a central yard with stone blocks and carts as cover (mixed range), and a tight alley lane on the other side (melee).
- **Theme:** a busy town on a spring morning. Fresh pale timber, cream limestone, slate roofs, green hedges, colourful heraldic banners on the new keep, blossom trees, mud and sawdust in the yard.
- **Modes:** all team modes; Obelisks in the yard, the keep's ground floor and the tavern side.
- **Name:** [Owner decision]. Suggest three names.

### Map 3: inspired by Showdown, "the courtyard"

- **What made the original work:** a small, near-symmetric arena built for fast games with few players. Action funnels around a central courtyard and its statue, with long narrow lanes and sudden right-angle corners mixing close and long-range fights.
- **Wildfront version:**
  - **Size:** about 40 × 40.
  - **Layout:**
    - **Centre:** a square courtyard with a **statue on a plinth** (a pillar blocker) in the middle. An **arcaded walkway** rings it: pillars and arches as `windows`, so you can see in but must enter by the gaps. One main entrance faces each spawn.
    - **Flanks:** a long, narrow **north lane** and **south lane** outside the courtyard, with right-angle corners and alcoves.
    - **Spawns:** opposite ends, very short distance to the action.
- **Theme:** a sunlit shrine plaza. White and honey stone, turquoise and cobalt mosaic tiles, a reflecting pool or fountain (water), orange trees in planters, flowering vines on the arcade, coloured cloth canopies over the side lanes (overhead, with the cut-out).
- **Modes:** Duel, Last Stand, Clan Clash at 3v3 to 4v4, Free-for-All, and Obelisks with a single centre point if supported.
- **Name:** [Owner decision]. Suggest three names.

### Map workflow (for each map)

1. **Blockout:** write the JSON with walls, windows, low cover, pillars, water, spawns, objectives and FFA spawns. Use placeholder art.
2. **Playtest with bots:**
   - side balance over at least 100 matches per mode;
   - kill heatmap and average time-to-first-fight;
   - lane usage, with every lane seeing fights;
   - spawn safety: no spawn kills within the spawn-shield time.

   Write the report to `docs/maps/<map>.md` with the top-down screenshot.
3. **Adjust** until the numbers pass. Then **dress** it with its kit (section 3 standards) and take the full screenshot set.
4. **Integrate:** add it to the map rotation and every mode list, the Play screen map picker with a thumbnail, the minimap, private matches, the Proving Grounds map list if relevant, and the GDD maps table.

## 5. What must not break

- Skill Over Level targets (`tests/test_fairness.gd`) and the class balance check. Visuals must not change combat; new maps must be re-checked with the fairness simulation.
- Tick timing: attack impact frames on the hit tick; movement synced to tiles.
- The UI overhaul's overhead rules, hitsplats and occlusion; the colour-blind mode.
- Asset coverage (every item has a model and icon), replays (`Sim.state_hash`), saved profiles (no item id changes), and every existing test.
- No OSRS, Witcher, Call of Duty or other copyrighted assets, names or exact layouts. Third-party CC0 assets only with my approval, recorded in `ASSET_LICENSES.md`.

## 6. Phases

### V0 — Audit and style test

Done when: you've given me a short report, I've chosen the [Owner decision] options, and I've approved the style test.

- Report on the current character, animation and environment pipelines.
- Build **one style test**: a single lean, skinned character in tier-3 plate with a cloak, rendered as a turnaround and in-game next to a current character, plus one Castle Courtyard view with the new colour script and decoration on a small area.
- List the [Owner decision] questions.

### V1 — New rig and base body

Done when: the new body plays every existing clip through the mapping without errors, the sockets work, and the turnaround screenshots pass.

Build the skeleton, the bone-name mapping, the base body (from my manual file or the chosen option), face and hair variants, the tint-mask materials, LODs, and the `character_model.gd` changes.

### V2 — Fluid animation

Done when: locomotion never pops, attacks play while moving, impact frames land on the hit tick (test), and cloth doesn't clip in key-frame strips.

Build the blend space, upper-body layering, the new and retargeted clips, spring bones and look-at.

### V3 — Gear refit

Done when: every item renders on the new body, all tiers are distinguishable in colour and greyscale contact sheets, icons are re-rendered, and coverage passes.

Regenerate every armour set, weapon, unique weapon and sidegrade set, fitted, skinned and textured.

### V4 — Environment colour and lighting

Done when: all four maps have their colour script, terrain blends and grading, and pass the greyscale player-contrast check.

### V5 — Environment decoration

Done when: all four maps meet the density target with the living-world effects, `test_environment.gd` passes, and the performance targets hold.

### V6 — New map features

Done when: the `windows` and `low_cover` types and building interiors work in the simulation, line of sight, bots, minimap and validator, all with tests.

### V7–V9 — The three new maps

Done when, for each map: the blockout passes bot balance, it's fully dressed, the report is in `docs/maps/`, and it's integrated (section 4 workflow).

### V10 — Lock in

Done when: the GDD art direction and maps table, ASSETS.md, ENVIRONMENT.md and DECISIONS.md are updated, and the full test suite and fairness simulation pass.

## 7. Screenshot checklist (check this yourself before showing me)

- [ ] Characters look lean and natural with no blocky limbs or visible boxes, and bend cleanly at every joint
- [ ] Style, tier, weapon and team are readable at in-game distance and in greyscale
- [ ] Animation is smooth in key-frame strips: no pops, sliding feet or cloth clipping
- [ ] Each map has a clear colour script with visible accents; nothing looks washed out
- [ ] No bare stretches in the overview shot; decoration never blocks movement or line of sight unless it's a real blocker
- [ ] Players always stand out from the ground and walls; nothing hides a player
- [ ] New maps show their lanes, crossfire zones and landmarks clearly from the top-down view
- [ ] Performance numbers recorded and within target
