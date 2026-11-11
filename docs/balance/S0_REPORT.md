# Skill Over Level: S0 report (measure)

Date: 2026-11-06. No balance data has been changed. All 123 tests pass.

The raw outputs are in two files:

- `fairness_calc.md`: the analytic calculator, including lever estimates.
- `skill_vs_level.md`: the simulation: T1-T7, the level x skill matrix, the skill-only table, the level curve, per-pairing tables and T5 matches.

To regenerate them:

```
godot --headless --path . --script res://tools/fairness_calc.gd -- whatif=1 out=res://docs/balance/fairness_calc.md
godot --headless --path . --script res://tools/fairness_sim.gd            # ~5.5 min, writes skill_vs_level.md
```

## 1. What S0 built

| Piece | Where | What it does |
| --- | --- | --- |
| Analytic calculator | `shared/fairness.gd`, `tools/fairness_calc.gd` | Builds any default class at any level the way a match does (`Loadout.build`, combat potions, best prayers the kit allows, prayer groups applied by the simulation's own helper). It reports accuracy, max hit, expected damage per tick and time to kill for any two kits (`a=warrior:40 b=warrior:1`). It also breaks down where the gap comes from, and estimates levers in memory (`whatif=1`). |
| Bot skill model | `data/bots.json`, `server/bot_brain.gd` | 21 behaviours from section 4, each a curve over skill 0-1 (table in section 4 below). |
| Fairness simulation | `tools/fairness_sim.gd`, `Balance.team_match` | Runs the level x skill matrix ({1, 10, 20, 30, 40} x {0.3, 0.5, 0.7, 0.9}). Each cell covers all 16 class pairings x 4 duels (64), sides swapped and seeded. It also produces the T2/T3 cells, the T7 curve over every tier's first level, a skill-only table at levels 1 and 40, 10 Clan Clash matches for T5, and the U9 check for T6. Results go to `skill_vs_level.md`. |
| Targets | `data/rules.json` `fairness` | T1-T7 bands, skills and sim sizes, as written in the doc. |

## 2. Section 1 recheck

Your numbers are close, but the real gap is bigger. Your table leaves out the **combat potions** every life starts with from combat level 8 (+5 levels +15% Attack, Strength and Defence). It also leaves out the level-40 **accessories** (Warrior's Ring +8 Strength; the "cosmetic" Melee cape gives +4/+4/+4 defence and +2 prayer).

Warrior mirror, level 40 vs level 1:

| | Your numbers | Measured (no potions) | Measured, as the game plays (with potions) |
| --- | --- | --- | --- |
| Chance to hit (L1 / L40) | 25% / 68% | 24% / 68% | 21% / 73% |
| Max hit (L1 / L40) | 21 / 36 | 21 / 39 | 21 / 46 |
| Damage per tick (L1 / L40) | 0.66 / 3.04 | 0.64 / 3.29 | 0.54 / 4.17 |
| Ratio | 4.6x | **5.1x** | **7.7x** |
| Gear alone | ~3x | 3.4x | |

T1 today, all styles (target 1.35x or less):

| Class | Ratio |
| --- | --- |
| Warrior (melee) | **7.70x** |
| Archer (ranged) | **5.88x** |
| Battlemage (magic) | **11.54x** (Ember Dart 12 max vs Ember Surge 40; a level 1 needs 212 s to deal 99 damage) |

Where the gap comes from (each step adds the level-40 part to a level-1 kit):

| Step | Warrior | Archer | Battlemage |
| --- | --- | --- | --- |
| Weapon, ammo, spell | 1.92x | 1.75x | 3.89x |
| + armour and off-hand | 2.94x | 2.55x | 7.62x |
| + accessories | 3.32x | 2.88x | 8.44x |
| + prayers | 5.13x | 4.35x | 10.63x |
| + combat potions | 7.70x | 5.88x | 11.54x |

## 3. T1-T7 today

| # | Target | Today | |
| --- | --- | --- | --- |
| T1 | <= 1.35x | 7.7x / 5.9x / 11.5x | FAIL |
| T2 | Level 1 wins 30-45% at equal skill | 0% (0 of 64) | FAIL |
| T3 | Level 1 at 0.9 beats level 40 at 0.5 >= 60% | 0% | FAIL |
| T4 | Level 40 wins >= 55% | 100% | pass |
| T5 | Level-1 team at 0.8 wins >= 55% | 0 of 10 (every match 4-7 vs 50) | FAIL |
| T6 | No class above 60% | highest Warrior (Skirmisher) 58% | pass |
| T7 | No jump above 8 points between tiers | 24 points (level 20 -> 28 and 28 -> 36) | FAIL |

A level-1 player never wins, at any skill. Even a level 20 at skill 0.9 wins only 13% against a level 40 at 0.7. The T7 curve is flat at 100% until level 15, then drops in two cliffs: tier 6 (specials, Starmetal) and tier 7 plus Valor. The calculator shows a third cliff in raw power at combat level 8 (combat potions): the damage ratio vs level 1 jumps from 1.26x at level 5 to 2.67x at level 10.

## 4. The bot skill model

### What skill changed before S0

Only five things changed with skill:

- reaction to a style switch (1-3 ticks);
- chance per tick to raise the right ward;
- chance to pick the triangle counter;
- chance to freeze an approaching melee player;
- chance per tick to spec a low target.

Eating (fixed 40 HP, combo below 28), food waste, spec stacking and holding, freeze escapes, line of sight, 2v1s and target choice didn't depend on skill at all. Bugs and gaps:

- **`Balance.duel` never really set skill.** It set `bot.skill` after the bot was built, so the reaction time stayed at the random match-fill value.
- **Skill barely mattered.** With the curves first extended, a 0.9 bot beat a 0.3 bot only ~52-58% at equal level (noise is about +-6%).

### What it changes now (`data/bots.json`)

| Area (section 4) | Behaviours |
| --- | --- |
| Ward accuracy and reaction | `reaction_ticks` 4 -> 2 -> 1, `prayer_accuracy` 30% -> 77% -> 98%, `misread_chance` 35% -> 0 (wrong ward until the hits show it) |
| Prayers | `boost_prayers` 20% -> 100% chance per life to use them at all |
| Gear switches | `switch_cooldown` 6 -> 3 -> 2 ticks, `split_switch_chance` 70% -> 0 (two-tick switches), `punish_reaction` 5 -> 0 ticks to notice a new ward, `counter_chance` |
| Eating | `eat_hp` 32 -> 40 -> 45, `eat_hesitation` 50% -> 0, expert `smart_eat` (stay just out of the threat's max hit, skip wasted food) and `combo_chance` (combo only when one bite isn't enough) |
| Specials | `spec_hp`, `spec_chance`, expert `spec_frozen_chance` (stack on a frozen target in reach) and `spec_hold_warded` (don't spec into the ward) |
| Freezes and escapes | `freeze_chance`, expert `frozen_switch_chance` (frozen out of reach: switch to a ranged or magic weapon) |
| Positioning | expert `los_retreat_chance` (inside the threat's max hit while eating: step behind cover), `outnumber_caution` (don't chase into a 2v1) |
| Target choice | expert `focus_fire` (finish low targets, join teammates' fights) |

**Skill 0.7 is pinned to the old bot**, so the U9 table and the Graduation tuning still hold (verified: the U9 table is identical digit for digit). The two exam bots pin their own values in `training.json`. Graduation is 73% (target 60-80%).

Measured result, win rate of row skill vs column skill at equal level:

| Level 40 | vs 0.3 | vs 0.5 | vs 0.7 | vs 0.9 |
| --- | --- | --- | --- | --- |
| 0.3 | - | 49% | 31% | 31% |
| 0.5 | 66% | - | 44% | 48% |
| 0.7 | 81% | 73% | - | 48% |
| 0.9 | 77% | 66% | 60% | - |

At level 1 the spread is smaller: 0.9 beats 0.5 62% and 0.7 beats 0.3 67%. **A level-1 kit has fewer ways to show skill** (no specials, one boost prayer, no freezes for most classes), which is the case for S1.

### What this means for the targets (calibration)

At equal level 40, skill 0.9 beats 0.5 about 66% of the time. T3 asks a level 1 at 0.9 to beat a level 40 at 0.5 at least 60% of the time. That only works if levels are worth at most ~6 points. In T2 terms, that means a level 1 wins **about 44-45% at equal skill: the very top of the 30-45% band**. Two things widen the room:

- S1 gives level 1 the full toolkit (specs, freezes, combo food), which adds skill expression at low levels.
- The expert habits can keep improving. The bots are a ceiling on "skill", and human skill spreads wider than any bot.

## 5. Other findings

1. **Keen Focus and Brute Force can't be on together.** They share the `ranged` and `magic` prayer groups, so turning one on switches the other off. Below Gallantry, melee players get only one of +Attack / +Strength. The GDD says they stack. Fix in S3, with the prayer rework.
2. **Bots never use Stone Skin** or any defensive prayer. They keep their old lists in S0 so the baseline holds; S3 moves them to `Fairness.best_prayers` (one source with the calculator).
3. **FFA engagement bug, fixed.** The lock didn't end when a fighter died, so a partner who respawned inside the 16-tick window locked the survivor out again. It now ends on death (`ModeRules.on_death`).
4. **U9 check sensitivity.** With exact skill-0.7 reaction times, Vanguard Battlemage wins 61% (limit 60%). The U9 check keeps its tuned setup for now (`Balance.duel` with `exact = false`); S2/S4 change the numbers anyway, and I recommend moving it to exact skill then.
5. **The "cosmetic" style capes** (Melee/Ranged/Magic cape, level 40) give +4/+4/+4 defence and +2 prayer. A cosmetic reward shouldn't add stats: make them 0 in S4.
6. **Magic is the worst style for T1** (11.5x). The spell table spreads max hits 3x (8 -> 24 in the Elemental book the default classes use), and robes add +5 magic attack per tier on top of the staff.
7. **Name clash.** `tests/test_fairness.gd` already exists (U5 fair fights: kill credit, protected states). In S6 I'll rename it `test_fair_fights.gd` and use `test_fairness.gd` for Skill Over Level, as the doc asks.

## 6. Levers and expected effect on T1

All numbers come from the calculator (`whatif=1`), with data changed in memory only. "L20 TTK" is a level-20 Warrior's time to deal 99 damage to another, to show where `damage_scale` needs re-tuning (today 35 s).

| Lever alone | Warrior | Archer | Battlemage | L20 TTK |
| --- | --- | --- | --- | --- |
| Today | 7.70x | 5.88x | 11.54x | 35 s |
| S1: combat potions from level 1 | 5.11x | 4.55x | 10.80x | 35 s |
| S2: weapon and ammo per-tier x0.3 | 5.08x | 4.24x | 10.04x | 52 s |
| S2: armour per-tier x0.3 | 5.85x | 4.56x | 9.23x | 29 s |
| S2: accessory bonuses x0.3 | 7.06x | 5.53x | 9.29x | 35 s |
| S2: spells option A (first spell = 70% of top) | 7.70x | 5.88x | 5.14x | 35 s |
| S3: prayers option A, as written | 6.77x | 5.57x | 10.98x | 30 s |
| S3: prayers option B | 5.21x | 4.28x | 9.31x | 29 s |

No single lever gets close; they have to be combined. On top of S1 + S2 (x0.3) + spells A, the prayer variants give:

| Prayer variant | Warrior | Archer | Battlemage |
| --- | --- | --- | --- |
| A as written (tier I +5% at level 1, tier III +15% at combat 4) | 2.04x | 1.97x | 2.44x |
| A, separate boosts at +15% from level 1, Valor +18/+20/+20 | 1.55x | 1.52x | 2.13x |
| A, separate boosts at +15% from level 1, Valor +15/+15/+15 | 1.49x | 1.43x | 2.00x |
| B (every boost prayer at level 1) | 1.44x | 1.44x | 2.00x |

With prayers at "A, +15% from level 1", the gear flattening T1 needs is:

| Gear factor (per-tier and accessories) | Warrior | Archer | Battlemage |
| --- | --- | --- | --- |
| x0.30 | 1.55x | 1.52x | 2.13x |
| x0.20 | 1.42x | 1.42x | 1.87x |
| x0.15 | **1.33x** | **1.25x** | 1.76x |

At x0.15, magic still needs flatter spells: 1.43x with the first spell at 85% of the top one, 1.39x at 90%. Magic also needs robes' per-tier magic attack and the magic damage % cap (3.2) to close the rest; S2 will tune magic on its own with the calculator. Time to kill at mid levels stays within 10% (35 s -> 38 s) before `damage_scale` is touched.

What the gear factor means in practice: tier 7 ends up about 10-15% above tier 1 in attack roll and max hit, as section 3.2 asks. Per-tier steps go from 6-9 bonus points to about 1-1.5. I'd raise tier-1 `base` slightly so fights at every level still last a sensible time, then re-tune `damage_scale` to bring Clan Clash back to ~5 kills/min.

Specials at tier 1 (S1) can't be measured analytically; the simulation will show their effect on T2/T3.

## 7. Plan for S1-S6 (if you approve)

- **S1 Level-1 toolkit:**
  - Combat potions, combo food, brews and restores at combat level 1.
  - Root at 1 and a weaker damaging freeze early: Frost Shard needs the Forbidden staff, so I propose Ember Dart's book gets a tier-1 damaging freeze, or Frost Shard moves to Magic 3 with a Forbidden staff at 3.
  - Every tiered weapon's special from tier 1 (`spec_from_tier: 1`; same cost and effect).
  - Update `unlocks.json`, the GDD tables and the Barracks unlock screen.
  - Report the T2/T3 change from S1 alone.
- **S2 Flatten:**
  - Weapons, ammo, armour and accessories to about x0.15-0.2 per tier, with a slightly higher tier-1 base.
  - Spells compressed (your decision below).
  - A magic damage % cap, and unique weapons within +-10% of the best tiered weapon of their style.
  - Then re-tune `damage_scale` so mid-level time to kill stays within 10%. T1 must pass for every style.
- **S3 Prayers:**
  - The chosen option, with the Keen/Brute group fix, drain values and tooltips.
  - Bots move to `Fairness.best_prayers`.
  - Check T2-T4.
- **S4 Breadth:**
  - Combat-relevant perks by combat level 4.
  - Cosmetic capes to 0 stats.
  - Sidegrades checked against the "option, not upgrade" rule.
  - The U9 check moves to exact skill.
  - Check T5-T7.
- **S5 Underdog rewards:** underdog XP, Giant Slayer / David / Untouchable Rookie, kill feed and recap levels, the Upset! banner.
- **S6 Lock in:** the new `tests/test_fairness.gd` (T1 analytic plus reduced T2-T4), re-tune Graduation, update the GDD (pillar 2, tables) and DECISIONS.md.

## 8. Owner decisions

1. **Target bands (section 2).** Recommend: **keep them as written, but aim T2 at the top of the band (level 1 wins ~43-45%)**, since that's what T3 needs with the skill spread bots can show (section 4). If after S1-S3 T3 still can't pass inside the T2 band, the options are to lower T3 to 55% or keep improving the expert bot. I'd ask you then, with numbers.
2. **Spells (3.2).**
   - Option A: compress max hits.
   - Option B: keep the spread; low spells cast faster or cost less.

   Recommend **A, but flatter than written: the first damage spell at ~85% of the top one in its book**. 70% isn't enough for magic T1 (2.1x even with everything else done). Later spells keep their effects (area, freeze, heal, poison) as the reason to unlock them.
3. **Prayers (3.3).**
   - Option A as written (tier I only at level 1) can't meet T1/T2 at level 1: about 1.4x from prayers alone. Recommend **A, modified: Keen Focus, Brute Force and Stone Skin at full strength (+15%) from level 1**, as three separate prayers to manage (more clicks, more drain). They also stack, which fixes the group bug. Valor, Precision and Insight become one-slot conveniences at +18/+20/+20 with lower total drain. Tiers II and III keep their ids (saved quick-prayer lists still work) and become cheaper-drain versions unlocked by combat level 4. T1 cost vs option B: about +0.1x, which the gear flattening absorbs.
   - Option B (every boost prayer at level 1) is the simplest and most level-neutral, but drops the "more effort at low levels" idea.
