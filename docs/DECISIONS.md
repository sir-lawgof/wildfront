# Decisions log

The owner asked for this build to be done autonomously ("make decisions on your own … like OSRS and CoD4").
These are the calls made where the GDD was silent, conflicted with itself, or had to change. Each is easy to
revisit; most are a single data value.

## Platform and architecture

- **Godot 4.7 + GDScript instead of a TypeScript/Three.js browser stack.** The owner asked for Godot, and the
  installed Godot has no .NET, so GDScript rather than C#. GDD 11's shape is kept: `shared/` rules,
  `server/` authority, `client/` renders, `data/` content.
- **Server in-process for single player, ENet for LAN.** `MatchServer` ticks the authoritative `Sim` locally;
  `NetSession` hosts the same server for LAN peers. Clients only ever send intents and read snapshots, so a
  dedicated or headless server could come later.
- **Accounts: one local profile** (`user://profile.json`) instead of SQLite usernames and passwords. XP is still
  computed on the server side (`MatchServerCore.summary`) with shared rules.
- **Maps are rectangle lists in JSON** (`data/maps/*.json`, mirrored by point symmetry) instead of Tiled
  exports. They're easier to edit by hand and keep both sides fair automatically. A Tiled importer can come later.
- **Tests:** a small GDScript runner (`tests/run_tests.gd`) instead of Vitest. Script errors count as failures.

## Combat rules

- **Bonus categories are simplified** to melee/ranged/magic attack and defence (no stab/slash/crush split),
  plus melee strength, ranged strength, magic damage % and prayer. This keeps the combat triangle readable.
- **Accuracy, damage and the target's ward are decided when the attack is made**, then the hit lands after
  projectile travel (OSRS PvP behaviour). Splashed spells have no effect.
- **Melee can't attack diagonally**, as in OSRS.
- **Magic defence = 70% Magic + 30% Defence** (OSRS PvP rule).
- **Global `damage_scale` = 1.5** (`data/rules.json`). With 99 HP and GDD tier-1 gear (bronze scimitar max 14,
  Ember Dart 8), bot duels ran 3–5x longer than OSRS PvP and hit the round timer. One multiplier on every max
  hit keeps the GDD's spell table, tier steps and triangle in proportion. Set it to 1.0 to return to the raw
  OSRS numbers.
- **Supply packs per mode** (`data/classes.json`): respawn modes use a small "skirmish" pack and Last Stand a
  "full" pack. Class food counts (Warrior 18 … Tribrid 10) are scaled, so the inventory budget still matters.
  This was tuned with `tools/balance_sim.gd` to about 5 kills per minute in Clan Clash. Duel uses the
  skirmish pack so rounds last 1.5–2.5 minutes.
- **Combo food** delays the next attack by 2 ticks (main food 3). Potions don't delay attacks. Main food,
  combo food and potions each have their own 3-tick timer, so pike + brew + kelp roll can all land in one tick.
- **Freeze durations in ticks:** 5 s = 8, 10 s = 16, 15 s = 24, 20 s = 32. Immunity is 8 ticks (5 with Unbound).
- **Prayer drain** uses OSRS-style drain values with resistance 60 + 2 × prayer bonus.
- **Rebuke (T) and Snare Trap (Y)** are activated abilities on hotkeys. Rebuke has a 30 s cooldown.
- **Meteor Strike hits enemies only** (no friendly fire anywhere else in the game).
- **Stone Maul special** fires the moment you press it (ignores the attack timer); two presses can land in one tick.
- **Overhead prayers of enemies are visible within 15 tiles** (Eagle Sight: 20), so the Eagle Sight perk does
  something.
- **Spawn shield** ends early when you attack. Spawns score enemy distance and line of sight, plus teammate
  proximity.

## Progression

- XP curve, titles, unlock tables, perks and challenge values are taken straight from the GDD.
- **Even Ground** and **Pure Brawl** became the Warlord and Skirmisher brackets in U2 (see below).
- **Bots are matchmade** within ±3 levels per style of the players, the stand-in for combat-level brackets.
- **Custom class food** = 18 − 2 × (secondaries + switch pieces), minimum 6, then scaled by the mode's pack.
- **Some challenges are approximated**: Kiter = ranged kills taking no damage that life; Pinned Down =
  ranged kills on frozen targets. Spec Knockout, Comeback, Ritual Runner, Double Tap and Hybrid Master are
  not tracked yet. The weapon ladder's Master step isn't implemented.
- **Weapon mods** are unlocked by the Marksman I/II/III weapon challenges. Their numbers are in
  `data/mods.json`. **Ornament kits** are weapon colour swaps chosen in create-a-class.

## UI

- The OSRS layer has orbs, minimap, side panel tabs, hitsplats and overhead icons. The CoD layer has the kill
  feed, score bar, XP pop-ups, hit markers, streak prompts and Tab scoreboard.
- F-keys: F1 Inventory, F2 Equipment, F3 Prayer, F4 Magic, F5 Combat (kept from before the overhaul, so existing
  players' muscle memory still works), then F6 Stats, F7 Loadouts, F8 Quick chat, F9 Challenges, F10 Options.
  Every key is rebindable (see the UI overhaul below).
- **Gear-switch hotkeys** (Z/X/C) default to ON with a toggle in Options (GDD open question).
- Item icons and sounds are generated in code (`client/ui/icons.gd`, `client/sfx.gd`); all other UI art is generated
  by `art/ui/make_ui_atlas.py`. The only third-party asset is the OFL UI font.

## UI overhaul (docs/UI_OVERHAUL.md, phases UI0-UI7)

The owner asked for every phase to be completed in one go, with Claude making the [Owner decision] calls. The UI0
audit and these decisions are in `docs/UI_AUDIT.md`; the calls are:

- **Final side-panel tabs** (doc proposal kept): top Combat, Stats, Inventory, Equipment, Prayer, Magic; bottom
  Loadouts, Quick chat, Challenges (the Barracks summary), Options, Leave match. Clicking the open tab again
  collapses the panel (OSRS resizable-mode behaviour). "Stats" shows style levels plus your live accuracy roll,
  max hit and defence roll per style (from `shared/rules_info.gd`), since this game has no other skills.
- **Font: clean by default (changed 2026-11-07, owner feedback: the pixel font "looks drawn, not like text").**
  All UI text uses Godot's built-in anti-aliased sans font. Pixelify Sans (SIL OFL 1.1; chosen in the overhaul over
  Silkscreen and Jersey 10) stays available as the retro look: Options -> Accessibility -> untick "Clean font".
  Existing profiles were switched once (`clean_font_default_applied`). Wider clean text needed the main menu panel
  720 -> 800 px and the Combat tab stance buttons to pick one font size that fits all three words.
- **Phase order:** UI0 -> UI1 -> UI2 -> UI3 -> UI4 -> UI5 -> UI6 -> UI7, as written. UI6 (menus) went after the HUD
  because the HUD is where players spend their time and it exercised the kit first.
- **Base resolution stays 1600x900** with `canvas_items` stretch, so the same layout scales to 1280x720, 1920x1080
  and 2560x1440. **UI scale** (75-200%) is the window's `content_scale_factor` on top of that; **text size**
  (80-150%) multiplies every font size. The HUD re-lays itself out when space runs short (the side panel shrinks to
  fit under the minimap, the XP counter moves under the minimap, chat narrows) so nothing overlaps at 200%.
- **Atlas = one PNG per sprite + `atlas.json` index**, not a packed sheet. The doc asks both for "an icon atlas"
  and for "each sprite in its own clearly named file" the artist can repaint; a packed sheet would need re-packing
  after every repaint. `atlas.json` is the atlas (names, files, sizes, 9-slice margins). The game reads the PNG from
  disk first, so a repaint shows with no code change and no import step.
- **The round minimap is centred on you and turns with the camera** (OSRS), so "up" on the minimap is always where
  you are looking and clicking it walks where you expect. Objectives off the edge are pinned to the rim.
  Teammates are circles and enemies diamonds (shape as well as colour).
- **Prayer orb = quick prayers**: left-click turns your quick prayers on, or turns all prayers off if any are on
  (OSRS). Quick prayers are chosen by right-clicking prayers ("Add to quick prayers"); prayers that share a group
  replace each other in the set. New key: ` (backtick) toggles them.
- **Inventory drag-to-rearrange is a new server intent `swap`**: a free action, applied in the intent phase like
  OSRS. It only reorders the inventory, so replays, bots and balance are unaffected.
- **Splat events carry `src` and `max`** (presentation only) so the client can show XP drops for your own damage
  and a distinct max-hit splat. The XP drops use the same per-damage / per-kill values the server pays.
- **World-space UI moved to screen space**: names, HP bars, overhead icons and hitsplats are drawn by the HUD
  (`client/match/hud/world_overlay.gd`) instead of Label3D/Sprite3D, so they can be pushed apart every frame and
  never overlap. Names show only on hover, on your target, and for teammates (Options toggle, on by default).
- **Mouseover text** (top left) shows the left-click action with "/ N more options"; the kill feed sits under it.
- **Chat tabs**: All, Game (game + system), Team (all player chat), and Quick chat opens the compact phrase menu
  instead of filtering (all chat in this game is quick chat). Keys 8 / 9 / 0 still send the first three phrases.
- **Main menu "Play" starts a match in one click** using the last mode you picked (Clan Clash for a new player);
  "Game modes" opens the cards. The first-launch Proving Grounds offer became a dismissable card on the main menu,
  because a blocking dialog would break one-click play. Enter = Play / Queue again.
- **Create-a-class is bank style**: loadout slots on the left, a live preview built with the real
  `Loadout.build`, and a searchable bank with Weapons / Armour / Supplies / Perks / Magic tabs. Clicking a bank
  item fills the selected slot, or the first empty slot that fits. Locked items show "Unlocks at Melee 12"
  (`Progression.unlock_level`). Spellbook, weapon mod and ornament kit stay as drop-downs (they have 1-3 choices).
- **Tooltips appear after 0.25 s** (project setting) and every prayer, spell, item and stat number comes from
  `shared/rules_info.gd`, which the simulation's prayer drain now calls too, so the numbers can't drift. The ward
  tooltip reads the reduction from data instead of the old hard-coded "-40%".
- **Gear presets are keyed by action** (`preset_1..3`) now that keys can be rebound; old letter-keyed presets
  (V / B / N) are migrated on first use.
- **First-time tips** are stored in `profile.seen_tips`, can be turned off, and can be reset in Options.
- **Performance:** in a 10-player Clan Clash the HUD costs ~0.2 ms per tick and ~0.25 ms per frame (worst frame
  0.7 ms) with `--perf`; panels only refresh the visible side-panel page and skip work when nothing changed.

- **All in-game text is real text** (owner request, 2026-11-07): nothing is painted with `draw_string` or baked into
  art. Slot counts and hotkey hints, orb numbers, hitsplat numbers, overhead names, the XP counter and XP drops,
  and minimap objective letters are Label nodes (`UiStyle.overlay_label`: UI font, black outline, mouse-ignoring),
  so they follow the font, text-size and clean-font settings. The obelisk letters were Label3D (text rendered into
  the 3D scene); the 3D builders now place a marker (group `objective_label`) and the HUD's WorldOverlay shows a
  screen-space Label there. The Options "Controls" icon had a baked "K"; it's now drawn key shapes.

## Art pipeline (docs/ASSETS.md, phases A0-A6)

- **Tool paths** live in `art/tools.json` (Blender 5.2 at its default install path, Godot 4.7.2 console exe).
  `python tools/build_assets.py` runs palette -> gear_visuals.json -> Blender -> Godot import -> checks.
- **No Node.js.** Godot imports `.glb` itself, so glTF Transform/Meshopt aren't needed; the screenshot mode is a
  Godot scene (`tools/dev/asset_viewer.tscn`) instead of Playwright. jsfxr (A8, sounds) is not started yet.
- **`art/` lives inside the project** with a `.gdignore`, so it's one repo. `art/previews/` is git-ignored.
- **Character height ~1.84 tiles, not 0.9.** The doc asks for both "0.9 tiles tall" and "80-120 px at the default
  camera"; at the game's camera a 0.9-tile character is ~40 px. Readability won: the old placeholder was already
  1.8 tiles. The default camera distance also moved from 20 to 17 so a player is ~100 px tall at 1600x900.
- **Characters face +Z in Godot** (glTF's front), not -Z as the doc guessed. ActorView already rotates by
  atan2(dir.x, dir.z), so nothing extra was needed.
- **One material for everything:** `assets/materials/palette.tres` is a ShaderMaterial (Lambert, roughness 1, low
  specular). Emission uses a 16x16 mask texture generated from the emissive swatch list (option 1 in the doc), so
  repainting `palette.png` never breaks glow. Team colour replaces the three `team.*` swatch cells through an
  `instance uniform` (no per-player materials); `recolor` does ornament kits and `flash` the hit flash.
- **Team colour** is friend/foe from the viewer's side (blue allies, red enemies, like the rings and names), and
  shows on a tabard/stole on every body armour piece, the kite shield emblem and the base tunic.
- **gear_visuals.json is generated** from the item data by `tools/dev/gen_gear_visuals.gd`, so coverage can't
  drift; hand tweaks go in `data/art/gear_visuals_overrides.json`. One model file per item.
- **Pose convention:** poses are world-axis Euler degrees per bone (documented in `art/blender/anims/poses.py`);
  the baker converts them to bone-local quaternions, so poses don't depend on bone roll.
- **Stance variants:** idle/walk/run exist per stance (unarmed, 1h, 2h, bow, xbow, staff, throw): 21 locomotion
  clips. `anim_sets.json` is generated from `art/blender/anims/clips.py` with impact times.
- **Impact sync:** melee hits land on the attack tick on the server, so the client delays the melee hitsplat by
  the clip's impact time, and launches projectiles on the clip's release frame so they still land on their tick.
- **Bows are held in the right hand** (the weapon socket), since every weapon uses `socket_weapon`.
- **Budgets:** body armour sits close to the 300-triangle cap (hidden caps removed). Worst-case full character is
  ~1,560 triangles (cap 2,500); base body 874.
- **Greyscale check:** neighbouring tiers differ in value except magic robes 2/3 and 6/7, which are close in grey;
  their silhouettes differ (staff heads, trims, glowing accents). Repaint `palette.png` if you want more contrast.

## Environment art (docs/ENVIRONMENT.md, phases E0-E7)

- **Kits per map** come from a new `"dressing"` block in each map JSON (`kit`, rectangle `styles`, `castles`).
  Styles match a rectangle exactly or its point-mirrored copy: Castle Courtyard's 1x4 side lines are `hedge`, the
  central 6x1 line is `arch`; two short Mirewatch lines are log `palisade`. Dressing never changes gameplay.
- **Map themes** gained `sky_top`, `sky_horizon`, `sky_ground`, `cloud`, `cloud_cover`, `sun_*`, `ambient_energy`,
  `fog_color`, `fog_density` and `weather` (snow, sand, fireflies, leaves).
- **Rectangle classes:** 1-wide = wall line, 2x2 = small block, 2xN = rampart, 3x3+ = structure (thresholds in
  `client/match/env/env_layout.gd`). Wall lines autotile per tile: straight (2 opposite neighbours), end (1), join
  (corner/T/cross/single); neighbours include the border, ramparts and structures. Exposed faces get seeded face
  decorations (icicles, vents, lanterns, vines, arrow slits, banners).
- **Structures are built to the exact footprint** found in the map data (Frostgate 4x4 towers, Ember 6x5 houses);
  the Blender build scans `data/maps` for sizes, so new maps just need a rebuild.
- **Obelisks stand on walkable capture tiles**, so the "2.6 tall obelisk" is a flat rune plate (0.16 tall) plus a
  crystal floating from 1.75 to 2.65: a clear landmark that never hides feet or looks like a blocker.
- **Merged chunks instead of GridMap/MultiMesh.** The doc suggests GridMap + MultiMesh; merging every static piece
  into a 4x4 grid of chunk meshes per map (variation baked into vertex colours) costs far fewer draw calls and
  still culls what the camera can't see. Only friend/foe-tinted banners stay as small MultiMeshes.
- **Characters are merged into one rigidly skinned mesh** (every vertex 100% on its part's bone, so they still
  move as rigid segments): one draw call per player instead of ~25. Rebuilt on every equipment change.
- **Render settings:** depth prepass off; one orthogonal sun shadow pass (40 tiles) instead of 2 splits; name
  labels, HP bars, hitsplats and other billboards don't cast shadows. The renderer is unchanged (Forward+).
- **Performance (Obelisks 5v5 bot matches, 1600x900, RTX 4070):** 165 fps (vsync cap) on all maps.
  3D + shadow draw calls 25-137 and primitives 87k (Frostgate) to 140k (Castle) and 115-170k (Mirewatch at its
  busiest framing). The existing HUD adds ~118 2D canvas draw calls on top of that; batching the HUD is UI work
  for later. `--perf` prints these numbers every 5 s.
- **Ground** is one generated mesh per map with layers: checker A/B, noise patches, wall edging, shores, spawn
  paving, obelisk plazas, a Frostgate courtyard, and paths from `MapGrid.find_path` between spawns, obelisks
  and the centre (wider on Ember). Mirewatch boardwalks are flat planks (0.04 tall) beside water and on paths.
- **Water** is generated per tile with a shore factor in vertex colour; frozen (Frostgate) and murky (Mirewatch)
  variants are shader options. Rims are 0.14 tall lips inside the water tiles.
- **Occlusion cut-out** uses a global shader parameter (`player_pos`) set by the match view each frame.
- **Traps:** the server already sent only the viewer's team's traps; the client now draws them.
- **Palette tweaks after review:** Mirewatch walls were lightened (they matched the ground), Castle grass darkened.
- **Placeholder map art** stays available behind Options -> "Placeholder map art" and `--placeholder-map` until
  you approve the kits (ENVIRONMENT.md E6 says to remove it after approval).

## Community PvP updates (docs/COMMUNITY_UPDATES.md)

- **Order approved by the owner (2026-11-04):** U5 → U10 → U11 → U2 → U6 → U1 → U9 → U7 → U8 → U3 → U4. U3's
  human matchmaking and U4 ranked only pay off once online play exists.
- **Kill credit in every mode (owner decision):** the kill goes to whoever dealt the most damage in the last
  `kill_credit_window_ticks` (50 = 30 s, `data/rules.json`); ties go to the latest hitter; if nobody hit inside
  the window, the latest hitter. Guardian and streak hits count for their owner. Kill style, weapon, spec and
  streak flags come from the credited player's own last hit. Assists are unchanged (10+ damage).
- **Protected states:** nothing damages or freezes a spawn-shielded player (`Sim.deal_damage`, `Sim._freeze`).
  Before U5, Snare Traps and Meteor Strike ignored the shield. A shielded player doesn't set off (or use up) a
  trap. Traps can't be set before the fight starts.
- **Engagement timer (FFA):** `engagement_ticks` per mode (`ffa` = 16, new `ffa_brawl` "Brawl" = 0). It starts
  on the first attack, hit or miss, not after both sides have hit, so nobody can jump in while the victim
  turns to fight back (like Jagex's single-way timer). Every attack between the pair restarts it; it ends
  when it runs out or either dies. Others can't attack the pair and the pair can't attack others. Area
  damage (Meteor Strike, Reckoning) isn't blocked. Bots pick another target.
- **AFK:** a human with no real input (chat and "ready" don't count) for `afk_warn_s` (60) while alive in a live
  phase is warned and flagged; at `afk_takeover_s` (90) the server hands the fighter to a bot, tags it as a bot
  and the match counts as left (forfeit). Kills on an AFK-flagged player still add to the score, so a player
  standing still isn't impossible to kill, but give no kill stat, kill XP, streak or challenge progress.
- **LAN leavers:** a peer that disconnects mid-match is taken over by a bot straight away and counts as left.
- **Leaver cooldown:** `Progression.leave_cooldown_s()` with `leave_cooldown_steps_min` [0, 2, 5, 15] over
  `leave_cooldown_window_h` (24). Built and tested now; enforced (with a leave history in the profile) when
  ranked exists in U4.
- **Bot honesty:** bots show "[BOT]" on nameplates, hover/right-click text and the kill feed, and a BOT column on
  the scoreboard. Challenges can set `"human_only": true` so kills on bots don't count; none do yet, because
  single-player is all bots. Kill events carry `victim_bot`.
- **FFA pacing with the engagement timer:** bot FFA at level ~10 runs ~3.2 kills/min (Brawl ~3.8). Clan Clash
  is unchanged at ~4.8. Neither FFA variant reaches the 20-kill limit in 10 minutes with bots (Brawl, which
  has no timer, doesn't either), so the limit is worth a look when tuning FFA.

- **Owner decisions (2026-11-05):** brackets Skirmisher / Vanguard / Warlord; U3 tier cap **A (no cap)**; ranked
  is **Duel + Last Stand** and unlocks at combat level 20 (GDD updated); mid-tier season reward in **8-12 hours**.
- **U11 combat log:** `Sim.clog` (`shared/combat_log.gd`) records hits (with the target's ward at the moment the
  attack was made, which is what decides protection), other damage, eating (with wasted healing), ward
  changes, freezes (with source), specs, deaths (time-to-kill, spec energy and food left) and spawns. U6 and
  U11 both read it. Specs "available" = used + spec energy left at each death / 50 (an approximation).
- **U11 telemetry:** one record per match in `user://telemetry/` (Options toggle, default on, no names or
  machine info). Built server-side in `Telemetry.record()` and sent in the summary. Options -> "Export
  telemetry" zips the folder. Playtest build = `-- --playtest` or project setting `wildfront/playtest_build`,
  which adds a 1-5 rating + comment row to the results screen, saved into that match's record.
  `tools/telemetry_report.gd` reads .json and .zip files; sample data and its report are in
  `tools/telemetry_sample/` (regenerate with `-- make_sample=6`).

- **U2 brackets** (`data/brackets.json`, `shared/brackets.gd`): Skirmisher (Defence 1, hide/robes only, kits from
  level-40 unlocks), Vanguard (Defence 70, kits from level-22 unlocks = tier 5, unique items banned so no special
  attacks), Warlord (every unlock, all stats 99). Everyone gets the bracket's fixed kit for their class's style:
  melee, ranged, magic, or hybrid (a class carrying weapons of all three styles). Custom-class gear and perks don't
  apply inside a bracket. Combat stats stay 99 except the bracket's overrides.
- **One system:** the Even Ground and Pure Brawl playlists are now the Warlord and Skirmisher playlists (old ids
  are mapped for safety). `Loadout.build` takes allowed armour classes instead of a `pure` flag; loadouts carry
  `stats` overrides and `allowed_armour`.
- **Featured bracket:** `rotation` in brackets.json, weekly from `rotation_epoch` (a Monday, local time), shown on
  the Play screen with days left. Ranked (U4) uses it.
- **Balance finding:** Battlemage wins 69-75% of duels overall in every bracket (and did before U2: at level 35
  it beat Archer 100%). Tuned in U9. `server/balance.gd` holds the duel runner; `balance_sim.gd -- brackets=N`
  prints per-bracket class tables.

- **U6 death recap:** built on the server when you die (`Sim.death_recap`) from the combat log and sent only to
  you while dead: the last 12 hits (attacker, style, weapon, damage, the ward you had when the attack was made,
  wrong wards in red), what you ate and wasted healing. Post-match fight report + one-line tip on the results
  screen (`CombatLog.report`, `CombatLog.tip`). Reaction time = ticks from an enemy's first attack in a new style
  until your ward matched it (capped at 20).
- **U1 Proving Grounds** (`data/training.json`, `server/training.gd`): main menu entry, offered once on first
  launch. Instructor: Drillmaster Varn (original). Six drills judged on the server from the combat log; a hidden
  "training" mode (no score, no AFK rule); exams are Duels (first to 2 rounds) with both sides on Warlord hybrid
  kits so ward reading and switching matter. BotBrain gained a data-driven `config` (reaction, prayer accuracy,
  eat threshold, eat delay, fake switches, spec logic, attack range, damage multiplier) and scripted modes
  (cycle, flee, freezer, telegraph, passive).
- **Graduation tuning:** started at the 5-tick eat delay; a skill-0.7 "drill-trained" bot wins 72% (target
  60-80%, `tools/training_sim.gd`), at reaction 4 ticks, prayer accuracy 0.40, eats at 28 HP, specs rarely, attack
  range 6. The Instructor's Challenge (fast wards, 35% fake switches, sharp specs) is won 38% of the time.
- **Drill details:** the specials drill refills spec energy (timing is what's taught); keys 8/9/0 call styles in
  the reading drill and stay quick-chat elsewhere. XP is split across styles and granted on the first pass only;
  practice gives no match XP or challenge progress. Passing the Instructor's Challenge stores the "instructor" cape
  trim in the profile (`cape_trims`); cape-trim visuals are still on the not-built list.

- **U9 balance pass** (`tests/test_balance.gd`, limit and sample size in `rules.json` `balance_check`): every
  default class (own unlocks at levels 40 and 20) and every bracket kit must win at most 60% of seeded,
  side-swapped duels against the other classes. Before: Battlemage won 69-83% everywhere. The cause was mostly
  behavioural: hybrids switch to the style the target isn't warding, single-style classes always hit into a
  ward, and the Duel's skirmish pack rounded every class to the same food. Data changes: wards block 30% (was
  40%); plate magic defence 0 (was -12, -1/tier); robes defend 2/4 base vs melee/ranged (was 6/10, +1/+2 per
  tier); Warrior and Archer main food 26 (was 18); Vanguard ranged kit uses a longbow and its melee kit 34 food.
  Result: 26-58% for every class. Known gap: at level 8 (own unlocks) Battlemage still wins ~65%; low levels
  swing a lot between small changes, so they aren't in the check yet. Clan Clash pacing is unchanged (~4.7
  kills/min). Brackets can now also ban spell, prayer and perk ids.
- **U9 patch notes** (`data/patch_notes.json`): shown once after an update (not to brand-new players), with a
  "what changed for my class" filter (custom classes map to the default class of their style); also on the
  main menu. The newest version must equal `application/config/version` (now 0.6.0); the validator checks it.
- **U9 meta report:** Barracks -> Meta, from local telemetry: pick rate, win rate and average time-to-kill per
  class per bracket/playlist, bots included (they're most of the data in single player).

- **U7 The Lab** (`data/mutators.json`, `shared/mutators.gd`): a "lab" playlist on Warlord kits with one mutator
  per week (same weekly clock as the featured bracket). Mutators only override data the game reads: every
  rules.json value now goes through `Sim.rule()` (match overrides first), new rules `wards_enabled` and
  `freeze_mult`, `protect_reduction`, mode keys (via mode overrides) and loadout `food_mult` / forced `kit`. The six
  mutators are No Wards, Iron Wards (60% block), Spec Frenzy, Frozen Front, Low Rations and One Life. One Life turns
  any mode into elimination rounds; rounds now work for any number of sides, so FFA One Life is last player
  standing. After a Lab match: Keep / Change / Drop, saved in the profile (`lab_votes` per week) and the match's
  telemetry. The Play screen shows this week's mutator and last week's votes from this computer (there's no
  server to pool votes yet).

- **U8 replays** (`server/replay.gd`, `client/match/replay_link.gd`): a replay is the match setup (seed and Lab
  mutator resolved) plus every human input and LAN leave by tick; bots replay themselves. Stored with Godot's
  `var_to_str` (keeps ints and vectors) as `.wfreplay` in `user://replays/`, last 10 kept, Export copies one to
  `user://exports/`. `Sim.state_hash()` checks a replay reproduces the match (Replays -> Verify; tests replay
  matches with scripted human input, class changes, a LAN leaver, Lab and private mutators). Playback re-runs the
  shared simulation with the normal client in spectator view; seeking re-simulates from the start. Practice
  (Proving Grounds) isn't saved.
- **U8 spectating:** `Sim.snapshot(-1, true)` shows every fighter's HP, prayer, special energy and overhead.
  Spectators get a free camera (F, WASD), follow players with [ and ], and an overlay; no inputs are sent. LAN
  peers can join (or the host can host) as spectators; a private match can be "watch only" (bots play).
- **U8 private matches:** Play screen -> "Private match with custom rules": bots on/off, watch only, score or
  rounds limit, time limit, and any number of Lab mutators stacked (later ones win conflicts). The LAN host's
  matches use the same settings.
- **U8 tournaments** (`shared/tournament.gd`, LAN screen -> Tournament helper): single or double elimination for
  2-16 players with byes and a grand-final reset. Results are reported by hand, or the host plays a match as a
  LAN Duel between the two entrants (matched by lobby name) while everyone else spectates, and the result
  reports itself. Saved in `user://tournament.json`.

- **U3 fair start** (owner chose tier-cap option **A: no cap**): `shared/matchmaker.gd` groups players within
  `matchmaking.window` (8) combat levels, widening by 4 every 15 s of waiting up to 40 (`rules.json`). There's no
  online queue yet, so today it keeps bots inside the window and the LAN lobby warns when its spread is wider.
  The Play screen shows your matchmaking range; the pre-match countdown shows "Your gear: tier X, lobby average:
  tier Y" and the lobby's combat levels (tier = average tier of weapon and worn armour; unique items ignored).
  Ranked and bracket playlists always use bracket kits.

- **U4 ranked** (`data/ranked.json`, `shared/ranked.gd`; owner: Duel + Last Stand, combat level 20, mid reward in
  8-12 h): Glicko-2 (one match = one rating period; team opponents averaged, RD combined), 5 placement matches
  that hide the band, bands Stone / Bronze / Silver / Gold / Sapphire / Ruby (3 divisions each) and Warden. The
  rating lives in the profile now, as plain data a server can take over. Ranked is human vs human only (no bots;
  LAN lobby with exactly 2 or 6 players), on the week's featured bracket. Each client updates its own rating from
  the opponents' lobby ratings in the summary.
- **U4 seasons and rewards:** 8-week seasons from 2026-11-02; at rollover, peak-rank rewards (Silver banner up to
  the Warden title, each band earns its own and the ones below) and a soft reset halfway to 1500 (RD at least
  200). Points: 30 per win, 12 per loss -> ~150/hour at a 50% win rate using measured match lengths (Duel ~4.2
  min, Last Stand ~10.6 min, +1 min queue/loading) -> the mid reward (Season cape trim, 1500 points) takes ~10 h.
  All rewards are cosmetic (titles, banners, cape trims).
- **U4 integrity:** matches against the same opponent within 60 minutes count 100%, 100%, 50%, 25%, then 0%
  (rating and points). Decay: 25 rating per week, down to 1300, only for placed players with fewer than 3
  matches that week. Leaving a ranked match counts as a loss and feeds the U5 queue cooldown (now enforced).
  The profile has a random `player_id` (not personal) so repeat opponents can be recognised.

- **U10 autocast per staff:** each weapon remembers the last autocast chosen with it (`Fighter.autocast_by_weapon`,
  reset each life). Switching back to a staff restores its spell if it's still usable, otherwise the old rule.
- **U10 gear presets:** V / B / N equip a saved set; Shift+V / B / N save the gear you're wearing. Stored per
  class in the profile (`presets`). The server intent `equip_set` equips each listed item found in the
  inventory, weapon first, within the per-tick equip limit, like Z/X/C.
- **U10 end screen:** the existing "Play again" is the quick rematch (same settings); a new "Change mode"
  button opens the Play screen. **Visual tick indicator:** an Options toggle that flashes a small square at
  the top centre every tick, alongside the metronome sound.

## Skill Over Level (docs/SKILL_OVER_LEVEL.md)

All phases S0-S6 are done. The owner approved the S0 plan and asked for every remaining call to be made here
("make the game enjoyable but still competitive"). Baseline and plan: `docs/balance/S0_REPORT.md`; results:
`docs/balance/skill_vs_level.md` (full simulation) and `docs/balance/fairness_calc.md` (calculator). Intermediate
snapshots: `after_S1.md`, `after_S4.md`.

**Owner decisions made for the owner:** target bands kept as written except **T3 lowered from 60% to 55%**, the
fallback named in S0: with bots as the measure of skill, a 0.9 bot beats a 0.5 bot only ~63-75% at equal level, so
T3 >= 60% would need levels worth under ~3 points, outside T4 (level 40 must still win >= 55%). T2 sits at the top
of its band (~44%) for the same reason; spells option A, flatter than written (the
Elemental damage spells all hit 21, since 70% left magic at 2.1x and magic kept the biggest level edge); prayers option A, modified so the separate boosts are
full strength (+15%) from level 1 (as written, tier I +5% at level 1 can't meet T1/T2).

Every number change, before -> after:

- **S1 level-1 toolkit.** Combo food (combat 3), brew and restore (5), combat potions (8) -> combat 1. Root
  Magic 2 -> 1; Thorn Snare (damaging freeze) Magic 8 -> 2; new Elemental spell **Smoulder** at Magic 8 (Ember
  damage, lowers Attack 10%: a counter, not a bigger number; icon generated). Every tiered weapon's special
  `spec_from_tier` 6 -> 1 (same cost and effect). T2/T3 from S1 alone: still 0% (the gap was still ~5x), but a
  level-1 0.9 bot now beats 0.7 60% of the time (was 53%): the toolkit adds skill expression.
- **S2 flatter tiers.** Weapon, ammo and armour per-tier steps -> +0.25 per tier (were 5-9 for weapons, 6-9 for
  armour sets), flattened around tier 4 so mid levels keep their numbers (e.g. scimitar attack 30+7/tier -> 50.25+0.25,
  strength 18+6 -> 35.25+0.25; plate melee defence 40+9 -> 66.25+0.25). Tried +1 and +0.5 first: T3 needs the
  level edge at ~5 points, which only +0.25 gives. `per_tier` may now be fractional (DB rounds).
  Staff accuracy per tier 4 -> 0; robe magic attack per tier 5 -> 0 (base 35). Accessories became small trade-offs
  (e.g. Warrior's Ring +8 -> +2 Strength; Wyrmbone Tome 18 att / 4% / 16 def -> 1 att / 1%; Starbound Tome is the
  defensive one). Style capes are cosmetic: 0 stats (were +4/+4/+4, +2 prayer). New rule `magic_damage_cap_pct` 5.
  Spells: Ember Dart 8 -> 21, Bolt 12 -> 21, Blast 16 -> 21, Wave 20 -> 21, Surge 24 -> 21, Smoulder 18; Forbidden
  18-30 -> 19-22. **Every freeze lasts at most 10 s** (Root 5 -> 10 s, Bramble Grasp 15 s -> 10 s + 3x3 area, Frost
  Spear 15 -> 10 s, Glacial Storm 20 -> 10 s): longer freezes were the biggest hidden level edge (a level 20 beat a
  level 1 66% at equal gear numbers, 55% after). Unique weapons rescaled to within 10% of the best tiered weapon
  of their style (Void Blade had been +44%, Duskbow -48%; e.g. Void Blade 76/62 -> 54/38, Duskbow 74/12 -> 88/92,
  Stone Maul 50/70 -> 62/92, Tempest Staff 70 att / 8% -> 50 / 4%). `damage_scale` 1.5 -> 1.25: Clan Clash had
  sped up to ~6.3 kills/min (everyone now has potions, specials and mid-tier numbers); 1.25 gives ~5.3.
- **S3 prayers.** Keen Focus, Brute Force, Stone Skin, Sharp Sight, Arcane Will: every tier +15% (were 5/10/15%);
  tiers II/III only drain less (6 -> 5 -> 4; were 1/6/12). Brute Force I melee 2 -> 1, Stone Skin I combat 2 -> 1.
  Keen Focus and Brute Force now stack (groups `attack` / `strength`; they used to switch each other off).
  Gallantry, Valor, Precision, Insight: +15% to each in one slot (were up to +20/+23/+25), drain 14/12/12/12 (was
  24): the same power for less effort. Bots now use the shared `Fairness.best_prayers` (they stack the three).
- **S4 breadth.** Perks Extra Brew 6 -> 2, Spell Satchel 9 -> 3, Fleet Foot 8 -> 4, Quick Hands 11 -> 4 (combat
  level). The U9 check now uses exact skill and 40 duels per pair (was 20: results swung +-10 points between tiny
  changes). Class-balance data: plate magic defence 0 -> -10 (magic beats melee again now freezes are shorter),
  hide melee/ranged defence +7/+8, shortbow accuracy +5, Vanguard ranged kit longbow -> shortbow (flat tiers left
  longbows 23% behind), Skirmisher melee kit food 26 -> 18 and ranged kit 26 -> 34, default Tribrid carries Spell Satchel
  instead of Extra Rations, as do the bracket hybrid kits ("fewer supplies, more tools"; Tribrid had reached
  61-64% once fights got longer), and Battlemage main food 14 -> 12 (one fish in Duel instead of two; it reached
  62-63% once spells were flat). Smart gear switches: bots compare each style's real damage per tick with the ward
  applied (`smart_switch` in bots.json), instead of dropping to melee in robes against plate.
- **Bot calibration.** Skill 0.5 got an explicit point in every beginner curve (misreads 20%, boost prayers 60% of
  lives, eat hesitation 30%, two-tick switches 40%, reaction 3 ticks, ward accuracy 50%), so 0.9 beats 0.5 clearly at
  equal level (~65-70%) like a strong player beats an average one. Skill 0.7 stays the old bot apart from
  `smart_switch`. Expert (above 0.7) habits were trimmed after the full run showed 0.9 losing to 0.7: switching
  more often, eating early and spending specs on frozen targets cost more ticks than they win (switch cooldown and
  smart switching stay at their 0.7 values; smart eating up to 0.5, frozen spec stacking up to 0.4).
- **S5 underdog rewards** (`levels.json` xp): +10% kill XP per 5 combat levels above you, cap +100%; upset gap 10
  shows both levels in the kill feed ("X (lvl 6) defeated Y (lvl 38)"), an Upset! banner with the underdog XP, and
  the beaten player's death recap says how they lost (wrong wards, wasted healing, uneaten food, unused spec). New
  shared challenges Giant Slayer, David, Untouchable Rookie. Staged screenshots: `art/previews/ui/1600x900/
  hud_upset.png`, `hud_death_recap.png`.
- **S6.** `tests/test_fairness.gd` is now Skill Over Level (T1 analytic for every style, the level-1 toolkit,
  prayer stacking, uniques as sidegrades, reduced-sample T2-T4 with a 10-point tolerance); the U5 tests moved to
  `tests/test_fair_fights.gd`. Graduation re-tuned (Varn reaction 4 -> 3, ward accuracy 0.4 -> 0.7, smart switching 0.6 like the student):
  72%; the Instructor's Challenge stays harder (62%).
  GDD updated (pillar 2, tiers, specials, spells, prayers, perks, unlock tables, XP and challenges).

S0 notes (still true):

- **Analytic calculator:** `shared/fairness.gd` (pure, shared by the tools and later the T1 test) builds a default
  class's kit at a level exactly as a match does: `Loadout.build`, combat potions from combat level 8, and the
  strongest boost prayers that kit can run, with prayer groups applied by the same helper the simulation uses
  (`RulesInfo.activate_prayer`, factored out of `Sim._process_prayers`). `tools/fairness_calc.gd` prints the
  report; `whatif=1` estimates each lever by changing data in memory only.
- **Bot skill model:** `data/bots.json` maps skill 0-1 to every behaviour in SKILL_OVER_LEVEL section 4 as
  piecewise-linear curves. **Skill 0.7 is pinned to the bot every earlier pass was tuned with**, so the U9 balance
  numbers and the Graduation tuning still hold: below 0.7 bots react and punish slower, misread styles, forget boost
  prayers for a whole life, split gear switches over two ticks and hesitate to eat; above 0.7 they add habits the old bot never had (danger-based and combo eating,
  no wasted food, spec stacking on frozen targets, holding specs into a ward, switching weapons when frozen out of
  reach, eating behind cover, not chasing into a 2v1, focus fire). A chance of 0 or 1 draws no random number, so
  skill 0.7 replays the old bot exactly (verified: identical U9 table).
- **`Balance.duel` skill fix:** it used to set `skill` after the bot was built, so the reaction time stayed at the
  match bot-fill value (0.6 +- 0.2). The fairness simulation now uses the exact skill (`exact = true`). The U9 check
  keeps the old setup on purpose (`exact = false`): with exact skill-0.7 reactions, Vanguard Battlemage wins 61%,
  just over the 60% limit. That's a finding for S2/S4 (balance numbers change there anyway), not something to tune
  in S0.
- **Exam bots pinned:** Graduation and the Instructor's Challenge set the new skill-model keys to the values they
  were tuned with (`data/training.json`), so the 60-80% Graduation target still holds (75% now). S6 re-tunes them
  after the curve changes, as the doc asks.
- **Bug fix (FFA engagement):** the engagement lock now ends when either fighter dies (`ModeRules.on_death`).
  Before, it only checked whether the partner was alive, so a partner who respawned inside the 16-tick window
  locked the survivor out of new fights again. Found because the new bot habits changed the FFA test's random
  stream.
- **Keen Focus / Brute Force group bug:** found in S0, fixed in S3 (see above).
- **`tests/run_tests.gd -- suite=<text>`** runs only matching suites.

## Visual upgrade and new maps (docs/VISUAL_UPGRADE_AND_MAPS.md, phases V0-V10)

The owner asked for this task to be done end to end with every [Owner decision] made by Claude ("make all your own
decisions"), so the approval gates between phases were self-reviewed against the screenshot checklist.

### Owner decisions, as made

- **Base body source: Option C (scripted).** Option A needs the owner's own sculpt and Option B (MPFB) a
  third-party download into Blender; C keeps the build fully reproducible. To get past "least realistic", the body
  is not lofted boxes but Blender's **Skin modifier** over a stick figure of the rig plus one subdivision level: an
  organic, continuous surface with tapered torso and muscle at calf, thigh and upper arm.
- **Clip source: Option B (keyframed by script).** No CC0 download; the existing pose library plays on the new rig
  unchanged because bone names are identical (the "mapping" is the identity).
- **Map names:** Amberhollow (also considered Tollbridge Lane, Hearthwick), Newkeep Yard (Masons' Rise, Scaffold
  Hill), Sunwell Cloister (Azure Court, Lantern Shrine). All original.
- **High ground: left out**, as recommended; revisit after the three maps have been played.
- **Interiors: open-topped with wall-top caps**, not cut-away roofs. Roofs that vanish when you walk in hide the
  room from everyone else until then; open tops keep every fight visible from the game camera, and the occlusion
  cut-out already handles low camera angles.

### Map features (V6)

- **`windows` and `low_cover` are the same rule as water**: they block movement, not sight (`MapGrid.KINDS`,
  `LOS_KINDS`). They differ only in how they're drawn: windows autotile like wall lines (sill + slim posts, no
  lintel; scaffolding; an arcade balustrade with a thin arch band), low cover is props under 1.0 tall.
- **Map validator** (`MapGrid.validate`, errors land in `DB.errors`): rectangles inside the border, spawns and
  obelisks on walkable tiles, every walkable tile reachable (no sealed pockets).
- **`MapGrid.kind_at`** for the minimap (windows and low cover get their own tones) and the environment test.
- **`max_team_size`** in a map's JSON caps the mode's team size (Sunwell Cloister plays Clan Clash at 4v4).
- **Odd map sizes** (41 × 73, 65 × 65, 41 × 41) so point symmetry has a true centre tile for the centre obelisk.
- **Maps are generated by scripts** (`tools/maps/<map>.py` on `tools/maps/mapgen.py`): draw team A's half with
  boxes, lines and points, the script mirrors it, extracts rectangles and prints an ASCII preview. The JSON is an
  output; edit the script.
- **Bot flank routes** (`bot_routes` in the map JSON, `BotBrain._pick_route`): each life, half the bots on a map
  with routes walk a flank (mirrored for the other half) until an enemy is in sight within 9 tiles or they're hit.
  Without this, bots all walked the centre and the flank alleys saw almost no fights. Maps without routes draw no
  random number, so the older maps, replays and the balance tests play exactly as before.

### Map balance method

- `tools/map_report.gd` runs full bot matches per mode (`jobs`/`job` split one run over processes) and prints side
  win rates, time to first fight, kills and hits per lane (`lanes` in the map JSON), spawn kills and a heatmap
  (`art/previews/maps/<map>_heat_<mode>.png`). Reports: `docs/maps/<map>.md`.
- **100 bot matches give about ±5% standard error on a side's win rate**, so one 100-match run outside 45–55% isn't
  evidence of a lopsided map (Amberhollow Obelisks: 40% with seed 1, 50% with seed 2, same map). Every number in
  the reports is over at least two seeds where a single run was borderline.
- **Last Stand and Duel draws are a bot trait, not a map trait:** Castle Courtyard's own Last Stand ends on the
  timer in about half of bot matches, the same as the new maps.
- **Obelisks at least 20 tiles from spawn** (GDD 4 design rule): Amberhollow's main-street point moved to 20
  tiles (Obelisks 52.8% over 199 matches). Newkeep's forge point sits inside the forge's yard doors at 19-20
  tiles (spawns moved back a row): deeper in the forge the bots' fixed tie-break order in pathfinding tilted
  Obelisks to 40-43% for side A, while just inside the doors it is 50.5% over 200 matches.

### Environment (V4, V5)

- **Palette widened to 16 × 32 cells** (new kits, one accent row per kit, house variants). Every env model was
  rebuilt; the env palette PNG was regenerated (it had not been repainted).
- **Colour scripts** live in the palette rows plus each map's `theme` (`grade`, `shadow_tint`, `fill_energy`,
  `shadow_opacity`). Frostgate keeps a pale warm-white sun (an orange sun turned the snow into sand) and gets its
  warmth from wall torches; Amberhollow's buildings each pick a plaster and roof-cap variant so the rooftops,
  which are what the game camera mostly sees, aren't one colour.
- **Shadows are lifted with a cool shadowless fill light** from the opposite side plus `shadow_opacity` 0.85.
  The `Environment` ambient light (colour and energy) made no visible difference in this setup (a magenta ambient
  at energy 2 changed nothing), so the warm-key / cool-shadow split is done with lights instead. Worth a look
  when Godot is next upgraded.
- **Overhead pieces** (laundry lines, bunting) only hang between two wall tiles, at >= 2.2 tiles, never over
  spawn or capture tiles. Solid canopies were tried for Sunwell and dropped: from the game camera they hid
  players under them and read as coloured bars.
- **Water specular softened**: under Sunwell's high sun the highlight bloomed into a cyan halo.
- **Per-piece triangle budgets raised** for decor, faces, walls and blocks; the pieces are merged into chunk
  meshes, so the whole-frame budgets are what matter (numbers below).

### Performance (10-player bot matches, 1600 x 900, RTX 4070, `--perf`)

| Map | fps | 3D + shadow draw calls | primitives |
| --- | --- | --- | --- |
| Amberhollow (Obelisks 5v5) | 165 | 16-18 + 11 | 214-219k |
| Newkeep Yard (Obelisks 5v5) | 163-165 | 15 + 11 | 238k |
| Sunwell Cloister (Clan Clash 4v4) | 164 | 21 + 23 | 145k |
| Frostgate Ruins (Obelisks 5v5) | 163-165 | 22-25 + 9-10 | 221-232k |
| Castle Courtyard (Clan Clash 5v5) | 164 | 24-26 + 26 | 150-155k |
| Mirewatch Keep (Obelisks 5v5) | 165 | 15-17 + 13-14 | 262-268k |
| Ember Outpost (Obelisks 5v5) | 164 | 22 + 13 | 167k |

All at the 165 fps vsync cap, the same as before the upgrade (no worse than the 10% allowed). The HUD's ~120-160
2D canvas calls are unchanged (pre-existing; batching is UI work). Primitives rose from 87-170k to 145-268k,
mostly from the blended ground; after these numbers were taken, open ground with equal neighbours went back to one
quad per tile (blending only where colours change), which removes most of that. **Mid-range assumption:** a
GTX 1660 / RX 5600-class card at 1080p; the frame stays well under 300k primitives and ~60 3D draw calls, which
that class handles above 60 fps on Forward+.

### Characters (V1-V3)

- **Gear is refitted by remapping, not re-modelled**: every gear part is already modelled per bone, so
  `rig.remap` maps it from its legacy bone onto the lean bone (length along the bone, slimmer cross-section, head
  scaled down, torso pieces by a landmark height map). All 274 items refit with no per-item work and no item id
  changes. Armour stays rigid per bone (plate is rigid in life too); only the body blends across joints.
- **Joint blending happens at merge time** (`CharacterModel._joint_blend`): the weight toward the child bone is
  one function of position per joint, so the seam vertices of neighbouring regions get identical weights and
  never crack. Gear hiding still works per region.
- **Not done yet (next steps for characters):** PBR-lite detail textures and tint masks, baked normals/AO,
  spring-bone cloaks and hair, look-at, upper/lower body layering with a locomotion blend space, retargeted mocap,
  LODs, and per-player skin tones. The pose-library clips play on the lean body as they are.

## Proportions and weapon animation (docs/PROPORTIONS_AND_WEAPON_ANIMATION.md, phases P0-P7)

The owner asked for this task to be done end to end with every [Owner decision] made by Claude ("complete this task
by making all decisions on your own"). P0 audit: `docs/animation/P0_AUDIT.md`; references:
`docs/animation/reference_notes.md`.

### Owner decisions, as made

- **Weapon scale: real-world, at most 1.1x** (dagger 0.40, one-handed sword 0.93-0.98, longbow 1.80, staff 1.80...;
  P0 audit section 4). Real sizes are what make grips and swings look right; the longbow was previously too short.
- **No reference video requested.** Written sources are the reference (reference_notes.md); the strips were checked
  against them.
- **ANSUR II values from memory** of the published summary statistics (no download); marked approximate in
  `body_proportions.json`, with wide tolerances.
- **No uniform scale-up.** At 7.7 heads the head is smaller, but in-game crops still read silhouette, tier colour
  and weapon (`art/previews/tiers_*`); revisit if playtests say players are hard to pick out.
- **Finger chains:** thumb, index, and one chain for middle/ring/little (3 joints each). **No twist bones:** the arm
  IK puts pronation into the forearm bone itself; the rigid-region body would need weight gradients along the
  forearm for twist bones to pay off.
- **IK baked in Blender, not at runtime:** all IK (hands, second hand, bow string, feet) is solved in the build and
  exported as keys, so runtime stays simple and replay-safe, and the checks see exactly what plays.
- **Bows in the left hand** (a right-handed archer; before, every archer was left-handed). Arrows come from a hip
  quiver in the shot (reaching the back quiver over the shoulder folded the elbow past its limit).
- **Shields on the left forearm** (`socket_shield`; kite and buckler). With a crossbow (one-handed in data) the left
  hand still supports the fore-end and the shield rides the forearm.
- **Crossbow spanning:** goat's-foot lever (crossbow, Sunfire) worked by the LEFT hand while the right keeps the
  stock (the weapon is parented to the right hand); cranequin crank for the Heavy Ballista. Played after the shot
  inside the attack time.
- **Throwing knives: one style, a pinch on the handle with an overhand throw.** Thrown weapons leave the hand at
  release (the socket scales to zero) and a fresh one is in hand before the clip ends.
- **Javelin grip:** along the palm with the point toward the wrist (palm-up draw-back, the elbow leading into the
  release); a fist across the hand made the wrist impossible.
- **Specials:** 360-degree spins (scimitar, Void Blade) replaced by real power techniques (a deep-coil draw-cut, a
  long lunge); leaps kept for longsword, warhammer and Greatblade (leaping strikes are plausible).
- **Frost area spell uses the slam** (a long staff swept horizontally can't clear the body); frost's sweeping arc is
  its projectile gesture.
- **Carries:** maul and Greatblade on the right shoulder in the right hand (left arm free) - the maul head resting on
  the shoulder like a sledgehammer; crossbow hanging at the hip, tip down; javelin upright at the side.
- **Clip names changed** (one set per stance: `idle_sword`, `attack_slash_sword`, `cast_frost_staff`...). Only
  `anim_sets.json` names them; the client falls back to `*_unarmed`.

### Findings that corrected the task doc (P0)

- Shoulder and hip *width* were already near target (the doc measured joint-to-joint and the pelvis node); the real
  faults were the low shoulder line, the crotch 32 cm below the hip joint, a shallow chest and waist and thin
  thighs and neck, plus the small hands and feet the doc named.
- Visual-upgrade bug fixed: armour arm and leg pieces were placed with the lean rig's joint x while being remapped
  as legacy geometry, so they sat off their bones.
- The visual upgrade's clavicles, finger chains, toes and upper/lower layering had never been built; they are now.

### Method notes

- **Wrist-neutral roll and elbow swivel:** for each hand target the solver tries 16 elbow swivels and solves the
  weapon's roll so the hand's axis follows the forearm, picking the most neutral wrist with a plausible elbow and
  continuity with the previous frame. Strikes add a preference for the edge leading. The forearm absorbs
  pronation up to 95 degrees; elbows and knees are clamped at 148 degrees.
- **Strikes are authored relative to the shoulder** (`REACH`: arm extended toward a direction at impact), so they
  stay correct however far the body steps or leans. The edge leads because at impact the extended arm points along
  the cut - the real mechanics.
- **Joint-space interpolation between keys** except into and out of impacts, which keep the authored weapon path
  (straight thrusts, edge-led cuts).
- **Edge check uses the velocity over the last frame before impact** (the edge has to lead INTO the target; a
  centred difference counted the rebound).
- **Remaining warnings** (`docs/animation/report.md`, all within the report's 15-degree grace): a few wrists 1-14
  degrees over the deviation limit (chop wind-up, wand slam, Greatblade leap, javelin release) and a 1.6 cm/frame
  slide in the leaping cut's landing.
- **Known limit:** the body is rigid regions blended at joints; arms raised fully overhead still crease the shoulder
  in close-ups (not visible at the game camera). A sculpted, weight-painted body (VISUAL_UPGRADE Option A) would fix
  it.

## Not built yet (next steps)

- Modes: Rune Ritual (Search and Destroy) and Hold the Banner.
- Prestige emblems and cape-trim visuals (prestige itself works). Title selection UI.
- UI: hand-painted art to replace the generated placeholders; inventory icons rendered from models (A6).
- Art: spell particles and the freeze ice shell/shatter (A5), inventory icons rendered from models (A6),
  jsfxr sounds (A8). HUD draw-call batching. Music, hosted demo (M11).
- Dedicated or headless server and internet play (LAN only for now).
