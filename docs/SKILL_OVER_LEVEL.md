# Skill Over Level — instructions for Claude Code

Read this whole file, plus `docs/GDD.md`, `docs/DECISIONS.md` and `docs/COMMUNITY_UPDATES.md`, before starting.

**The goal, in one sentence:** like Call of Duty 4, where a skilled level-1 player can beat a level-55, a skilled **level-1 Wildfront player must have a real chance to beat a max-level player**. Levelling up gives more weapons, specials, prayers and options, which makes winning easier. It must never make winning automatic.

Work the same way as the other docs:

- One phase at a time (section 6), starting with **S0**.
- Show me a plan first and wait for approval.
- Run the tests and the balance tools.
- Don't make git commits.
- Log every number you change, and why, in `docs/DECISIONS.md`.
- **[Owner decision]** marks questions to put to me, with options and a recommendation.

Wildfront's max is level 40 per style (combat level 40), not 55. "Max level" below means level 40 in the style being used, with that level's best unlocks.

## 1. Why a level-1 player can't win today

Gear and prayers stack on each other, so the gap grows far beyond the "about 7% per tier" in `data/tiers.json`. Here's a melee mirror duel using the game's own formulas (`shared/combat.gd`) and data (`weapon_types.json`, `armour_types.json`, `prayers.json`, `damage_scale` 1.5):

| | Level 1 | Level 40 |
| --- | --- | --- |
| Weapon (attack / strength bonus) | Bronze scimitar (30 / 18) | Wyrmforged scimitar (72 / 54) |
| Plate (melee defence, whole set) | Bronze (40) | Wyrmforged (94) |
| Boost prayers | Keen Focus I only (+5% Attack) | Valor (+20% Attack, +23% Strength, +25% Defence) |
| Chance to hit the other player | about 25% | about 68% |
| Max hit | 21 | 36 |
| Expected damage per tick | **0.66** | **3.04** (4.6×) |
| Time to deal 99 damage | about 150 ticks (90 s) | about 33 ticks (20 s) |

These are my rough calculations. Gear alone, with equal prayers, is about a 3× damage gap. The level-1 player also has **no special attacks** (tiered specials start at tier 6), weaker utility, and later access to brews and freezes.

No amount of skill closes a 4.6× gap. A perfect level-1 player who wins every prayer switch still loses. Call of Duty 4 works because its starter weapons are about as deadly as its unlocks, so the player who sees first, aims better and moves smarter wins. **Wildfront has to do the same**: unlocks give **breadth** (more tools, more counters, more playstyles) and only a **small edge** in raw power.

Measure all of this yourself in S0. Don't trust my numbers without checking.

## 2. Targets

Put these in `data/rules.json` under a new `"fairness"` block, and enforce them with a new `tests/test_fairness.gd`. "Skill" is the bot skill setting (section 4).

| # | Matchup | Target |
| --- | --- | --- |
| T1 | **Damage ratio:** level-40 kit vs level-1 kit, same style, same skill, no protection prayers. Expected damage per tick, calculated with the formulas, no randomness | ≤ **1.35×** (today about 4.6×) |
| T2 | **Equal skill:** level 1 vs level 40 duels, both skill 0.7, every class pairing | Level 1 wins **30–45%** |
| T3 | **Skill beats level:** level 1 at skill 0.9 vs level 40 at skill 0.5 | Level 1 wins **≥ 60%** |
| T4 | **Levelling still matters:** level 40 vs level 1 at equal skill | Level 40 wins **≥ 55%** (the other side of T2) |
| T5 | **Team play:** five level-1 players at skill 0.8 vs five level-40 players at skill 0.5, Clan Clash | Level-1 team wins **≥ 55%** |
| T6 | **Class balance stays:** the existing U9 check | No class or bracket kit above 60% |
| T7 | **Smooth curve:** win rate vs level gap at equal skill | Rises gradually, with no jump of more than 8 points between neighbouring tiers |

[Owner decision] Confirm the target bands, especially T2 (how much should a level 40 win at equal skill?). Recommend keeping them as written.

## 3. Design

### 3.1 A complete toolkit at level 1 (the CoD4 "everyone has a grenade" rule)

Every core PvP mechanic must be usable at level 1, because skill can't be expressed with tools you don't have. Move these unlocks to level 1 (or combat level 1) if they aren't already:

- Protection prayers (already level 1).
- A freeze spell: Root (level 2 today). Also make a damaging freeze available early: Frost Shard (Magic 11 today) or a weaker tier-1 equivalent.
- Combo food, brews and restores (combat levels 3–5 today).
- **A special attack.** Give every tiered weapon its special from **tier 1**, not tier 6. Specials keep the same cost and effect; tier affects only the hit's base stats. Spec timing and stacking are among the highest-skill tools in the game, so a level-1 player needs them.
- Rebuke and Unbound perks (already level 1).
- Gear-switch hotkeys and the Proving Grounds (already available).

Later levels add **more** options (other specials, the Forbidden spellbook, more spells, unique weapons, sidegrade armour), not the first one of each kind.

### 3.2 Flatten the power curve, keep the tiers

Keep all seven tiers, their names, colours and unlock levels: they're the progression players see. Change how much each tier adds:

- **Weapons:** reduce `per_tier` so tier 7 is about 10–15% above tier 1 in attack roll and max hit, not about 45%. Raise tier-1 `base` values slightly if needed, so starter fights still last a sensible time.
- **Armour:** the same, for each defence bonus.
- **Spells:** the spell table goes from max hit 8 up to 30. Make the **level-1 spells competitive**. Option A: compress max hits so Ember Dart deals about 70% of Glacial Storm. Option B: keep the spread but give low spells faster casts or lower rune costs. [Owner decision]; recommend A for simplicity.
- **Magic damage % on robes and tomes:** cap the total magic damage bonus a level-40 kit can reach so T1 holds for magic too.
- **Unique weapons:** must be **sidegrades**. Each one's damage per tick has to stay within ±10% of the best tiered weapon of its style. Their value is in their special or playstyle, not in raw damage.
- Tune `damage_scale` (rules.json) afterwards, so time-to-kill at middle levels stays close to what DECISIONS.md tuned (about 5 kills per minute in Clan Clash).
- Use the **analytic calculator** from S0 to get T1 right before running any simulations.

### 3.3 Prayers: same power, more effort at low levels

The biggest single jump today is boost prayers (+5% at level 1 vs +20/23/25% at level 40). Fix it in a way that **rewards effort**:

- **Option A (recommended): the "three buttons vs one" sidegrade.** Low-level prayers reach nearly the same total boost, but as **separate prayers you have to manage**: Keen Focus for Attack, Brute Force for Strength, Stone Skin for Defence. They cost more clicks, more drain and more attention.
  - **Make every prayer tier available early.** All three tiers of each low-level prayer unlock by combat level 4, and their tier III reaches +15% each.
  - **Make the top prayers a convenience.** Gallantry and Valor (and the ranged and magic equivalents) give all three boosts in **one** slot, with lower total drain and slightly higher numbers: Valor at +18/+20/+20.
  - The result: a skilled low-level player who manages three prayers gets about 90% of a level-40 player's boost.
- **Option B:** all boost prayers available at level 1; levels unlock utility prayers only. This was the GDD's original design.

[Owner decision] Choose A or B.

### 3.4 Make skill count for more

These mechanics reward skill equally at every level. Check each one works properly and is strong enough:

- **Wards:** the 40% reduction from the correct protection prayer is the same at every level. Keep it, and make sure it's clearly shown (UI_OVERHAUL.md).
- **Off-prayer punishes:** switching to the style the target isn't praying against is the core skill. Check that gear-switch hotkeys and the one-tick switch work at every level, and that low-level kits have room for a switch (food counts per DECISIONS.md).
- **Specials:** spec timing and stacking (section 3.1).
- **Freezes and line of sight:** freezing, kiting, pillar-dancing and escaping freeze range.
- **Eating:** timing combo eats to survive a special-attack burst.
- **Team play:** flanking, focus-firing, joining a teammate's fight and using objectives.

Do **not** add hidden comeback mechanics such as damage boosts for low levels. Wins must come from visible skill, not stat padding. The one exception is rewards (section 3.6), which never change combat.

### 3.5 Unlocks give breadth, not power

Check the unlock tables (`data/unlocks.json`) and perks against this rule: **every unlock adds an option or a counter, not a straight upgrade.**

- **Perks:** the most combat-relevant perks unlock by combat level 4 (create-a-class), as in CoD4. Later perks must be sidegrades.
- **Spells and spellbooks:** later spells add effects (area damage, healing, longer freezes), not just bigger numbers (see 3.2).
- **Level-40 advantage** comes from having more answers: more specials to choose from, both spellbooks, unique weapons, three sidegrade armour sets per style, and more custom class slots.
- Update the GDD's unlock tables (sections 5–7) to match, and change pillar 2's wording to say: "A skilled level-1 player can beat a max-level player; levelling up gives you more ways to win."

### 3.6 Celebrate the upset (rewards only, never combat)

- **Underdog XP:** killing a player with a higher combat level gives bonus kill XP: +10% per 5 levels of difference, capped at +100%. Rate and cap in data.
- **New challenges:**
  - *Giant Slayer:* kill players 20+ combat levels above you, 25 times.
  - *David:* win a Duel against someone 30+ combat levels above you.
  - *Untouchable Rookie:* win a match at combat level 10 or below with 10+ kills.
- **Kill feed and death recap** show both combat levels when the gap is 10 or more, for example "Ketrik (lvl 6) defeated Rowena (lvl 38)". The level-40 player's recap explains how they lost: wrong wards, wasted food, missed specials. This uses the existing U6 fight report.
- An "**Upset!**" banner and a small XP pop-up for the killer.

## 4. Measuring skill properly

Every target depends on the bot "skill" setting actually standing for player skill. In S0, check what `server/bot_brain.gd`'s skill setting changes today. It needs to cover, smoothly from 0 to 1:

- **Ward accuracy:** the chance of having the right ward up, and how fast it reacts to a style switch (in ticks).
- **Gear-switch speed and correctness**, including one-tick hybrid switches.
- **Eating:** threshold, combo eating, and not wasting food.
- **Special-attack timing:** using it on low targets, stacking it after a freeze, and holding it when the target is warded against it.
- **Freeze use and freeze escapes.**
- **Positioning:** using line of sight and pillars, and not chasing into a 2v1.
- **Target choice** in team modes.

Extend the bot so each of these scales with skill. Document the mapping in `data/bots.json` (or the existing bot data).

Build `tools/fairness_sim.gd` to:

- run a **level × skill matrix**: levels {1, 10, 20, 30, 40} × skill {0.3, 0.5, 0.7, 0.9}, every class pairing, sides swapped every other match, at least 40 duels per cell;
- run team matches for T5;
- write `docs/balance/skill_vs_level.md` with a win-rate table, T1–T7 pass or fail, and the date and git state.

`tests/test_fairness.gd` runs T1 (the analytic one, fast) on every test run, plus a reduced-sample version of T2–T4. The full simulation runs on demand.

## 5. What must not break

- Section 1 targets in COMMUNITY_UPDATES.md: ranked and brackets keep using bracket kits.
- Proving Grounds tuning: re-tune the Graduation bot after the curve changes (DECISIONS.md has the current values).
- Time-to-kill feel at mid levels and kills per minute in Clan Clash (re-tune `damage_scale` if needed).
- Item and unlock data validation (`DB.errors` stays empty), the asset coverage check, and every existing test.
- Players' saved profiles: only numbers change, not item ids.

## 6. Phases

### S0 — Measure

Done when: you've given me a report with the baseline matrix and I've approved the plan.

- Build the **analytic damage calculator** (`tools/fairness_calc.gd`): expected damage per tick and time-to-kill for any two loadouts, using the shared combat formulas.
- Audit and extend the bot skill model (section 4), then build `tools/fairness_sim.gd`.
- Report today's T1–T7 results. Recheck my numbers in section 1, then list every lever with its expected effect.
- Don't change any balance data yet.

### S1 — Level-1 toolkit

Done when: a level-1 default class can freeze, spec, combo eat, brew and ward. Show the T2 and T3 change from this alone.

Move the unlocks listed in 3.1, give tier-1 weapons their specials, and update `unlocks.json`, the GDD tables and the Barracks unlock screen.

### S2 — Flatten the curve

Done when: T1 passes for every style, and the mid-level time-to-kill is within 10% of today's.

Change `weapon_types.json`, `armour_types.json`, `spells.json`, unique weapons and magic damage caps as in 3.2, then re-tune `damage_scale`.

### S3 — Prayers

Done when: T2–T4 pass with the prayer change and S1–S2 together.

Apply the chosen option from 3.3, including drain values. Update the prayer tooltips and the Proving Grounds ward drill if needed.

### S4 — Breadth check

Done when: every unlock row in the GDD is an option or counter, not a straight upgrade, and T5–T7 pass.

Review all unlocks and perks against 3.5, move perks, and adjust what remains.

### S5 — Underdog rewards

Done when: the bonus XP and challenges have tests, and the banner and feed lines show in a staged match screenshot.

Build the underdog XP, the new challenges, and the kill feed, death recap and "Upset!" banner (3.6).

### S6 — Lock it in

Done when: `tests/test_fairness.gd` is part of the test suite, the full simulation report is committed to `docs/balance/`, and every existing test passes.

Re-tune the Proving Grounds Graduation bot. Update the GDD (pillar 2, unlock tables, tier and prayer numbers) and DECISIONS.md.

## 7. Rules recap

- Skill decides fights; levels widen your options. Targets T1–T7 are the definition of done, checked by tests and the simulation.
- No hidden combat bonuses for low levels. Underdog rewards are XP, challenges and recognition only.
- Every balance number lives in data and is logged in DECISIONS.md with before and after values.
- Recheck everything with the calculator and the simulation; don't tune by feel alone.
