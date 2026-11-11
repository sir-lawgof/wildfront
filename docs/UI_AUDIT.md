# UI overhaul: audit (UI0) and completion report

Companion to `docs/UI_OVERHAUL.md`. The owner asked for all phases to be done in one go with Claude making the
[Owner decision] calls, so this file holds the UI0 audit, the decisions, and what each phase delivered. Decisions
are also logged in `docs/DECISIONS.md` ("UI overhaul").

Screenshots: `art/previews/ui/before/` is the state before any change (taken with the old `--menu=` and
`--screenshot=` hooks). `art/previews/ui/<size>/` is the result, produced by the new screenshot mode:

    godot --path . res://tools/dev/ui_shots.tscn                     # everything, 7 sizes (~10 min, opens a window)
    godot --path . res://tools/dev/ui_shots.tscn -- --only menus --sizes 1600x900,1920x1080@150

Sizes: 1280x720, 1600x900, 1920x1080, 2560x1440, 1920x1080 at UI scale 150% and 200%, 1280x720 at 75%.

## 1. Inventory of every screen, panel and widget (before)

| Screen / widget | File (before) | Verdict | Why |
| --- | --- | --- | --- |
| Main menu | `menus.gd show_main` | Redesign | Eight equal buttons, no obvious next step; Play took two clicks plus a blocking first-launch dialog. |
| Play | `menus.gd show_play` | Redesign | Text-button mode list, every option visible at once, "Find match" not visually primary. |
| Private match rules | `menus.gd _private_box` | Restyle | Logic fine; moved under "Advanced". |
| Ranked | `menus.gd show_ranked` | Restyle | Text-heavy list; rewards now show lock / tick icons. |
| Tournament | `menus.gd show_tournament` | Restyle | Works; plain labels. |
| Replays | `menus.gd show_replays` | Restyle | Works; plain rows. |
| Proving Grounds | `menus.gd show_training` | Restyle | Works; no "next drill" highlight. |
| Barracks (6 tabs) | `menus.gd show_barracks` | Restyle | Godot TabContainer with text tabs; challenge table in monospace text. |
| Create-a-class | `menus.gd show_class_editor` | Redesign | 20 drop-downs with truncated text, no preview, locked items invisible. |
| Options | `menus.gd show_options` | Redesign | One flat list mixing gameplay, audio and developer settings; no search; no key binding. |
| Results | `menus.gd show_results` | Redesign | Two walls of BBCode text; level-ups buried; three equal buttons. |
| Patch notes | `menus.gd show_patch_notes` | Restyle | Fine content. |
| LAN | `menus.gd show_lan` | Restyle | Fine logic. |
| Side panel (5 text tabs) | `hud.gd _build_side_panel` | Redesign | Text tabs, small icons, empty space, no drag, no right-click. |
| Inventory | `hud.gd _build_inventory` | Redesign | 32 px icons in 64x56 slots, no drag-to-rearrange, plain tooltips. |
| Equipment | `hud.gd _build_equipment` | Restyle | Paperdoll existed (kept `EQUIP_LAYOUT`); bonus text block wrapped badly. |
| Prayer | `hud.gd _build_prayers` | Restyle | Grid was right; tooltip hard-coded "-40%"; no quick prayers; no drain numbers. |
| Magic | `hud.gd _build_magic` | Restyle | Grid was right; no rich tooltips. |
| Combat | `hud.gd _build_combat` | Restyle | Functional; class picker belonged in Loadouts. |
| Orbs | `orb.gd` | Redesign | Letters ("+", "*", "R", "S") instead of icons; numbers in separate boxes. |
| Minimap | `minimap.gd` | Redesign | Square, no compass, no face-north, colour-only dots. |
| Chat | `hud.gd _build_chat` | Redesign | Three big quick-chat buttons, no tabs, no history filter. |
| Score bar | `hud.gd _build_top` | Restyle | Flat box in a different style from everything else. |
| Kill feed | `hud.gd feed` | Restyle | Third style; weapon name only, no icons; top left with nothing above. |
| Centre messages / banners | `hud.gd _build_center` | Restyle | Big outlined text in the middle third. |
| XP pop-ups | `hud.gd popup_xp` | Restyle | Only kills and captures; damage XP never showed (`add_damage_xp` was never called). |
| Hit markers | `hud.gd hitmarker` | Remove | Never called. Hitsplats already show hits. |
| Death recap | `hud.gd _show_recap` | Restyle | Monospace table, colour-only "wrong ward". |
| Proving Grounds panel | `hud.gd _show_training` | Restyle | Dark box; now parchment. |
| Spectator overlay | `hud.gd _update_spectator` | Restyle | ASCII bars ("####----"). |
| Scoreboard | `hud.gd _fill_scoreboard` | Restyle | Monospace text. |
| Pause menu | `hud.gd _build_pause` | Restyle | Hard-coded key list. |
| Tick indicator | `hud.gd pulse_tick` | Keep | |
| Name tags | `actor_view.gd` Label3D | Redesign | Every name always shown, overlapping in fights. |
| Overhead prayers | `actor_view.gd` Sprite3D | Redesign | Large X-shaped ward icons on everyone. |
| HP bars | `actor_view.gd` Sprite3D | Restyle | |
| Hitsplats | `actor_view.gd add_splat` | Redesign | One blob shape; no max-hit splat; overlapped other players' labels. |
| Right-click menu | `match_view.gd` PopupMenu | Redesign | Godot popup, single colour, no "Choose Option" header, players and ground only. |
| Click marker | `match_view.gd _click_marker` | Restyle | Yellow square; now a yellow (walk) or red (attack) cross. |
| Mouseover text | `hud.gd set_hover` | Redesign | Followed the cursor; now fixed top left like OSRS. |
| Theme / icons | `ui_theme.gd`, `icons.gd` | Redesign | Flat code-drawn boxes; no art pipeline an artist can repaint. |

## 2. Problems found (section 1 list confirmed and extended)

All six listed problems were confirmed in `art/previews/ui/before/hud_clash.png`. Also found:

1. Damage XP pop-ups never appeared (`Hud.add_damage_xp` and `Hud.hitmarker` were dead code).
2. The ward tooltip hard-coded "-40%" instead of reading `protect_reduction` (so a Lab mutator could make it lie).
3. Chat colours: your own team's chat and the enemy's used near-identical dark blue / dark red on parchment.
4. The first-launch Proving Grounds dialog was modal, so a new player's first click could not be Play.
5. The pause menu's key list was hard-coded and would go stale with rebinding.
6. Obelisk ownership on the score bar was colour-only (now "(ours)" / "(theirs)").
7. Minimap allies and enemies were both dots (now circles vs diamonds); the team ring under characters is still
   colour, but names carry a shield (ally) or cross (enemy) icon.
8. At small windows every font shrank with the stretch; nothing stopped text dropping below readable sizes.
9. Gear presets were keyed by the literal letter (V / B / N), which breaks once keys can be rebound.
10. `menus.gd` rebuilt whole screens with `_clear()` and had no Esc / back behaviour.

## 3. Decisions

- **Tab list:** top Combat, Stats, Inventory, Equipment, Prayer, Magic; bottom Loadouts, Quick chat, Challenges,
  Options, Leave match (the doc's proposal). F1-F5 keep their old meaning (Inventory, Equipment, Prayer, Magic,
  Combat) so existing players aren't retrained; F6-F10 cover the new tabs. All rebindable.
- **Font options considered** (all SIL Open Font License 1.1, none imitating Jagex fonts):
  1. **Pixelify Sans** - https://fonts.google.com/specimen/Pixelify+Sans (OFL) - **chosen**: mixed case, wide
     enough to read at 14 px, has weights.
  2. Silkscreen - https://fonts.google.com/specimen/Silkscreen (OFL) - all caps; good for labels, tiring for chat.
  3. Jersey 10 - https://fonts.google.com/specimen/Jersey+10 (OFL) - condensed; blurs at small sizes.
  Fallback: Godot's built-in clean font via Options -> Accessibility -> Clean font. Recorded in ASSET_LICENSES.md.
- **Phase order:** as written (UI0 -> UI7).

## 4. What each phase delivered

**UI1 - kit, art pipeline, theme.** `art/ui/make_ui_atlas.py` generates 31 nine-slice frames, 104 icons (including
one per prayer and spell in `data/`) and 17 sprites into `assets/ui/` with `atlas.json`; `art/ui/README.md` lists
every file, size and margin. `client/ui/kit/`: UiStyle (reads `data/ui.json`), UiArt (loads PNGs by name, from disk
first so a repaint needs no code change - checked by `test_ui_art_atlas_loads`), UiWindow, IconTabBar, SlotGrid +
KitSlot, Orb, Tooltip, ContextMenu + ContextEntries, ChatBox, Hitsplat, OverheadStack, XpDrops, ScrollList,
PrimaryButton, SecondaryButton, TipCard + Tips, UiSettings. `client/ui/ui_theme.gd` builds the Theme from the
frames. UI scale and text size settings. Screenshot mode `tools/dev/ui_shots.tscn`.

**UI2 - side panel.** `client/match/hud/side_panel.gd` + one script per tab (`tab_*.gd`). Inventory: 4x7, big icons,
stack counts top left, drag to rearrange (new `swap` intent), right-click menus. Equipment paperdoll on a body
silhouette with an "Equipment stats" window (bonuses + live accuracy / max hit / defence). Prayer grid with glow,
greyed locked prayers, quick-prayer setup. Spellbook with dimmed spells and an autocast frame. Combat tab. Loadouts
(Z/X/C, V/B/N presets with icons and Save, class for next life). Tooltips show exact numbers from
`shared/rules_info.gd`.

**UI3 - minimap, orbs, XP.** Round, camera-relative minimap with stone frame, compass (click or Home = face north),
circle / diamond dots, objective icons pinned to the rim. Four icon orbs on an arc with touching number plates,
green -> yellow -> red numbers, quick prayers / run / special on click and right-click menus. XP counter and drops
with style icons (damage, kills, captures).

**UI4 - world-space UI.** `client/match/hud/world_overlay.gd` draws one stack per player (overhead prayer, frozen,
special armed, name, HP bar) in screen space and pushes stacks apart every frame. Hitsplats: red, blue zero, green
poison, gold-burst max hit, pink heal, up to four in a diamond. Names on hover / target / teammates only. Red and
yellow click crosses. Top-left mouseover text with "/ N more options". Coloured right-click menus on players,
ground, items, equipment, prayers, spells and orbs.

**UI5 - chat and CoD layer.** Parchment chatbox with All / Game / Team tabs, 200-line history, coloured types,
collapse, and a compact quick-chat menu. Score bar, objective row, kill feed (under the mouseover text, team and
style icons), ribbon banners, streak prompts, XP pop-ups, Tab scoreboard, death recap, Proving Grounds panel,
spectator overlay and pause menu all use the same frames.

**UI6 - menus.** `client/ui/menus.gd` is now a router; every screen is its own script in `client/ui/screens/`
inside a UiWindow over a slowly panning live map (`client/ui/menu_backdrop.gd`). Main menu Play starts a match in
one click (Enter works too). Play: mode cards, featured bracket and Lab banner, Advanced section. Barracks with
icon tabs; bank-style create-a-class. Options with categories, search and key rebinding. Results with level-up
banners, XP per style, challenges, fight report, scoreboard and one "Queue again".

**UI7 - usability, accessibility, polish.** First-time tips (stored in the profile, can be turned off or reset).
Colour-blind palette on every team-coloured element, plus shapes and icons. Side panel collapses (click the open
tab), chat collapses, side panel / chat / minimap fade to a chosen opacity until hovered. Click sounds on every
kit button; window and banner animations of 0.12 s (off with Reduce motion). Responsive HUD layout for large UI
scales. Performance: ~0.2 ms per tick and ~0.25 ms per frame for the HUD in a 10-player match (`--perf` prints it).

## 5. Section 7 checklist

- [x] Reads as OSRS-like at a glance; all art is generated in this repo, the font is OFL and not a Jagex copy.
- [x] Text readable at 1280x720 and at UI scale 75% (text never renders below ~11 physical px); nothing overflows
      its frame at 200% (windows scroll, the HUD re-lays itself out). See `1280x720@75` and `1920x1080@200`.
- [x] No overlapping labels or icons in the staged 5v5 fight (`hud_fight.png` at every size).
- [x] Every button with a hotkey shows it ("Play (Enter)", side-panel tab tooltips "Prayer (F3)", orbs, Loadouts);
      every icon has a tooltip.
- [x] Team, style and state readable in greyscale (`hud_fight_grey.png`) and colour-blind mode: shield / cross
      team icons, circle / diamond minimap dots, distinct splat shapes, "(wrong)" / "(ours)" text labels.
- [x] One frame, button, tooltip and icon style across every screen.
- [x] Launch -> match in one click (main menu Play / Enter); Esc goes back from every menu window.
- [x] The centre of the screen stays clear during fights (only brief ribbon banners in the upper third).

## 6. Known limits / next steps

- All UI art is placeholder until repainted (the pipeline is ready for it).
- Item icons still come from `client/ui/icons.gd` until model-rendered icons (ASSETS.md A6) exist; the game already
  prefers `assets/icons/<item id>.png` when one is present.
- Chat is quick-chat only, as before (no free typing).
- Rebinding covers in-match keys; camera arrows, Esc and Tab-hold behaviour are fixed.
