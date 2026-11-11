# Wildfront UI Overhaul — instructions for Claude Code

Read this whole file, plus `docs/GDD.md` (section 10) and `docs/DECISIONS.md`, before starting.

**Goal:** every screen in the game, in match and in menus, should feel like Old School RuneScape at a glance and be easy to use for someone who has never played it.

Work the same way as the other docs:

- One phase at a time (section 6), starting with **UI0**.
- Show me a plan first and wait for approval.
- Take screenshots of every change and check them yourself before showing me.
- Run the tests.
- Don't make git commits.
- Log decisions in `docs/DECISIONS.md`.
- **[Owner decision]** marks questions to put to me, with options and a recommendation.

## 1. What exists today

The UI is built entirely in code:

- `client/ui/ui_theme.gd`: brown panels, gold/yellow text, a code-built Godot `Theme`.
- `client/match/hud.gd`: the in-match HUD. It has:
  - **OSRS-style elements:** side panel with five text tabs, orbs, minimap, chat with quick-chat buttons, centre messages and pause menu.
  - **CoD-style elements:** score bar, kill feed and scoreboard.
  - **Panels added by the community updates:** death recap, Proving Grounds panel, spectator overlay and tick indicator.
- `client/ui/menus.gd`: every menu screen. Main menu, Play, private matches, Ranked, Tournament, Replays, Proving Grounds, Barracks (classes, unlocks, challenges, prestige, stats, meta), class editor, Options, results, patch notes and LAN.
- `client/ui/icons.gd`, `orb.gd`, `minimap.gd`: code-drawn icons, orbs and minimap.

Problems visible in the current in-match screenshot (`art/previews/ingame_frostgate_ruins.png`). Confirm and extend this list in UI0:

- Side panel tabs are **text buttons** ("Combat", "Inv", "Equip"…). OSRS uses a row of icon tabs above and below the panel.
- **Orbs show letters** ("+", "*", "R", "S"), and their numbers sit in separate boxes away from the orb.
- **Name tags overlap** in fights ("Ad…rer" running into "Rowena"), and large **X-shaped overhead markers** clutter the screen.
- The inventory icons are small for their slots; the panel has lots of empty dark space.
- The chatbox, score bar and kill feed each use a different visual style.
- The minimap is square, with no compass and no way to reset the camera to north.

## 2. OSRS conventions to follow (layout and behaviour, never assets)

Copy **how OSRS works and where things are**. Never copy its art, fonts, icons or sprites, and never use fan recreations of Jagex's fonts. All art is original (section 4).

### In-match layout

- **Bottom right: the side panel.** A stone-framed panel with **icon tabs** in a row above it and a row below it. The selected tab is highlighted. F-keys switch tabs.
  - **Top row:** Combat, Stats, Inventory, Equipment, Prayer, Magic.
  - **Bottom row:** Loadouts (gear-switch sets), Quick chat, Barracks summary (challenges in progress), Options, Leave match.
  - [Owner decision] Final tab list.
- **Inventory:** a 4 × 7 grid. Item icons fill most of each slot. Stack counts go in the top-left in yellow. Drag to rearrange.
- **Equipment:** a paperdoll layout (the existing `EQUIP_LAYOUT`) on a faint body silhouette, plus an "Equipment stats" button that opens the full bonus breakdown.
- **Prayer:** a 5-wide grid of prayer icons. Active prayers glow, and locked ones are greyed out with their unlock level in the tooltip.
- **Magic:** a spellbook grid. Spells you can't cast are dimmed; the autocast spell has a highlight frame.
- **Combat:** weapon name and category, attack-style buttons, the special attack bar and auto-retaliate, laid out like OSRS.
- **Top right: minimap and orbs.**
  - A **round minimap** with a compass. Clicking the compass faces north. Teammates show as blue dots, visible enemies as red dots, and objectives as icons.
  - **Orbs** arc around the minimap's left edge. Each has an icon and its number **inside or touching the orb**:
    - **HP:** number turns green, then yellow, then red as it drops.
    - **Prayer:** left-click toggles quick prayers.
    - **Run energy:** click toggles run.
    - **Special attack:** click uses the special.
  - An **XP counter** and **XP drops** float up beside the minimap, with a style icon per drop.
- **Bottom left: the chatbox.**
  - Tabs: All, Game, Team, Quick chat.
  - Coloured message types: game messages black or dark, team messages blue, system messages red.
  - A scrollable history.
  - Quick-chat as a compact menu (keys 8/9/0), not a row of big buttons.
- **Top left: mouseover text,** like OSRS, for example "Attack Rowena (combat 31)" or "Eat Pike". The kill feed moves down to sit under it.
- **Over players:**
  - Hitsplats: red for damage, blue for a zero, green for poison, and a distinct max-hit splat.
  - A small HP bar, overhead prayer icons, and a frozen icon.
  - A name only on hover, on your current target, or for teammates (setting).
  - Group overlapping icons and offset them so they never cover each other.
- **Right-click menus everywhere** (players, ground, items, prayers, spells). Verb text in white, player names in team colour, items in orange, with a "Cancel" last. The left-click default is always the first entry.
- **The CoD layer** (score bar, kill feed, objective status, streak prompts, XP pop-ups, level-up banners, scoreboard, round banners) uses the same stone-and-parchment style, so the whole screen reads as one game.

### Menus outside matches

- Every menu is an **OSRS-style interface window**: a stone frame, a title bar with a close "X" in the top-right, and Esc closing it. Windows sit over a slowly panning live view of one of the maps.
- **Create-a-class works like a bank:** a grid of everything you've unlocked, with tabs by slot (weapons, armour, supplies, perks) and a search box. Click to put an item in a loadout slot, with a paperdoll and inventory preview beside it. Locked items show greyed out with their unlock level.
- **Options:** grouped categories (Gameplay, Controls, Display, Audio, Accessibility) with a search box at the top, like OSRS's settings.
- **Results screen:** an XP breakdown per style with level-up banners, challenge progress and the fight report. One clear "Queue again" button.

## 3. "Easy to use" rules

Apply these to every screen:

1. **One obvious next step.** Every menu has one main button, highlighted. Main menu → Play should take one click for a default match.
2. **Show numbers on hover.** Tooltips on every item, prayer, spell, perk and stat show exact effects (accuracy, max hit, drain rate, unlock level). Tooltips appear in under 0.3 s, without clicking.
3. **Hotkey hints** on every button that has a key, for example "Prayer (F3)". All keys can be rebound on one Controls screen.
4. **Click targets** at least 32 × 32 px at 1080p. Inventory and prayer slots are larger.
5. **Readable at every size.** Test at 1280 × 720, 1600 × 900, 1920 × 1080 and 2560 × 1440. Add a **UI scale** setting (75–200%) and a separate **text size** setting.
6. **Never hide the fight.** The side panel, chat and minimap can be collapsed or made semi-transparent (setting). Nothing covers the centre third of the screen except brief banners.
7. **Colour is never the only signal.** Team, style and state also use icons or shapes. Keep the existing colour-blind mode and extend it to every new element.
8. **Consistency.** One window frame, one button style, one tooltip style, one set of icons per concept (for example, the melee icon is the same in prayers, the kill feed and the Barracks).
9. **First-time tips.** A short, dismissable hint the first time a player opens each panel, then never again (stored in the profile).
10. **Fast.** The HUD must not rebuild nodes every frame. Update only what changed. Profile it in a 10-player match: no frame spikes from the UI.

## 4. UI art

- All UI art is original pixel-style art: stone frames, parchment panels, tab icons, orb icons, prayer and spell icons, hitsplats, overhead icons and cursors.
- **Pipeline:** a script (`art/ui/make_ui_atlas.py`, Python + Pillow, or a Godot tool script) **generates placeholder art** into `assets/ui/` as PNGs:
  - 9-slice frames;
  - an icon atlas plus `atlas.json` naming every icon;
  - hitsplat sprites.
- The game builds its `Theme` from these files using `NinePatchRect` and `StyleBoxTexture`.
- **I'm a 2D artist and will repaint these PNGs.** Keep each sprite in its own clearly named file, at a fixed size, with a matching layout in `art/ui/README.md` listing every file, its size and its 9-slice margins. The game must pick up my repainted files with no code changes.
- Item icons come from the model-rendered icons (ASSETS.md A6) where they exist. Prayer, spell, tab and orb icons are 2D.
- **Font** [Owner decision]: a pixel-style font with an open licence (for example OFL). Propose 2–3 options with licence links. Never use a font that copies Jagex's. Record the choice in `ASSET_LICENSES.md`. Keep a clean fallback font for small text and tooltips if the pixel font is hard to read.

## 5. Code structure

- Create a small **UI kit** in `client/ui/kit/` and use it everywhere:
  - `UiWindow`: frame, title, close button, Esc.
  - `IconTabBar`
  - `SlotGrid`: inventory, prayers, spells, bank grid.
  - `Orb`
  - `Tooltip`
  - `ContextMenu`
  - `ChatBox`
  - `Hitsplat`, `OverheadStack`
  - `XpDrops`
  - `ScrollList`
  - `PrimaryButton`, `SecondaryButton`
- Break up the two big files. `hud.gd` (about 43 KB) and `menus.gd` (about 63 KB) become one script per panel or screen, for example `client/ui/screens/play_screen.gd` and `client/match/hud/side_panel.gd`. Keep behaviour the same while moving code, and refactor before restyling.
- Put layout numbers (sizes, margins, positions, colours) in one place, `data/ui.json` or a `UiStyle` constant script, not scattered through screens.
- **UI screenshot mode:** extend the existing shots tool to open every menu screen and a staged in-match HUD (side panel on each tab, a fight with hitsplats and overheads, death recap, scoreboard). Capture each at the four resolutions in section 3 and at UI scale 150%, saved to `art/previews/ui/`.
- Add tests for the logic that matters:
  - Context-menu entries per target type.
  - Tooltip numbers match the shared combat formulas.
  - Rebinding a key works.
  - Tab hotkeys open the right tab.
  - First-time tips show once.

## 6. Phases

### UI0 — Audit

Done when: you've given me the report and I've approved the plan.

- List every screen, panel and widget, with a screenshot of each in its current state (use the new screenshot mode, or build it first if needed).
- Mark each one: keep, restyle or redesign. Extend the problem list in section 1.
- Propose the final tab list, the font options and the order of the remaining phases.
- Don't change any code yet.

### UI1 — UI kit, art pipeline and theme

Done when: a sample window, tab bar, slot grid, tooltip and context menu built from the kit render with generated placeholder art. Replacing one PNG changes the look with no code change. Screenshots at all resolutions pass.

Build the kit components, the atlas generator, the texture-based theme, the font and fallback, UI scale and text size settings, and the UI screenshot mode.

### UI2 — Side panel

Done when: all tabs work by mouse, F-keys and right-click, tooltips show exact numbers, and drag-to-rearrange works in the inventory.

Build:
- the icon tab rows;
- the inventory (bigger icons, stack counts, drag to rearrange);
- the equipment paperdoll with its stats window;
- the prayer grid with quick-prayer setup;
- the spellbook grid with an autocast frame;
- the Combat tab;
- the Loadouts tab (gear-switch sets with their hotkeys).

### UI3 — Minimap, orbs and XP

Done when: a player can run the whole fight from the orbs and minimap, and screenshots pass.

Build:
- the round minimap with a compass (click to face north), team dots and objective icons;
- orbs with icons, numbers and colour thresholds;
- quick-prayer, run and special actions on the orbs;
- the XP counter and XP drops.

### UI4 — World-space UI

Done when: a staged 5v5 fight screenshot shows no overlapping labels or icons, and every state is readable in greyscale.

Build:
- hitsplats in all four types;
- HP bars and overhead stacks (prayer, frozen, special-attack ready), with names hidden except on hover, target or teammates;
- the click markers;
- mouseover text in the top-left;
- coloured right-click menus on every target.

### UI5 — Chat and the CoD layer

Done when: the whole in-match screen reads as one style.

Build:
- the chatbox with tabs, filters, history and the compact quick-chat menu;
- the restyled score bar, objective status, kill feed (under the mouseover text), streak prompts, XP pop-ups, round and level-up banners and Tab scoreboard;
- the restyled death recap, Proving Grounds panel and spectator overlay.

### UI6 — Menus

Done when: every menu screen uses `UiWindow` and the kit, and a new player can go from launch to a match in one click.

- The main menu over a live map backdrop.
- **Play:** big mode cards with the featured bracket and Lab mutator shown, and an "advanced" section for the rest.
- **The other match screens:** Ranked, private matches, LAN, Tournament, Replays and Proving Grounds.
- **Barracks:** one window with icon tabs. Create-a-class becomes the bank-style loadout editor.
- **Options** with categories and search, and the key rebinding screen.
- The results screen and patch notes.

### UI7 — Usability, accessibility and polish

Done when: the section 7 checklist passes, the profiler shows no UI frame spikes, and all tests pass.

- First-time tips; colour-blind support on every element.
- Collapsible or transparent HUD panels.
- Small UI sounds (reuse `client/sfx.gd`) and subtle open/close animations, at most 0.15 s.
- A performance pass.

## 7. Screenshot and usability checklist (check this yourself before showing me)

- [ ] At a glance it reads as "OSRS-like", with no copied OSRS art or fonts
- [ ] Every text is readable at 1280 × 720 and at UI scale 75%; nothing overflows its frame at 200%
- [ ] No overlapping labels, icons or panels in a busy 5v5 fight
- [ ] Every button with a hotkey shows it; every icon has a tooltip
- [ ] Team, style and state are clear in greyscale and in colour-blind mode
- [ ] One frame, button, tooltip and icon style across every screen
- [ ] Launch → match in one click; any menu → previous screen with Esc
- [ ] The centre of the screen stays clear during fights

## 8. Rules recap

- OSRS layout and behaviour are the reference; all art, icons and fonts are original or openly licensed (and recorded in `ASSET_LICENSES.md`).
- UI art is generated as PNG placeholders I can repaint without code changes.
- Refactor before restyling; behaviour must not change unless a phase says so.
- Never put game rules in UI code; tooltips read numbers from the shared rules and data.
