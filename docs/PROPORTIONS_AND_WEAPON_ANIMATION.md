# Human Proportions and Realistic Weapon Handling — instructions for Claude Code

Read this whole file before starting, plus:

- `docs/VISUAL_UPGRADE_AND_MAPS.md` and `docs/DECISIONS.md`;
- `docs/ASSETS.md` sections 6 and 9.

This task fixes two things:

1. **Body proportions.** The lean body from the visual upgrade looks unnatural. Rebuild it to match measured human proportions.
2. **Weapon holding and attack animations.** Review every grip, carry, idle, attack, special, block, shot and cast so each follows how people really hold and use that weapon. Base it on real fighting technique and on how games known for realistic combat (The Witcher 3, Kingdom Come: Deliverance) built their animations.

Work the same way as the other docs:

- One phase at a time (section 7), starting with **P0**.
- Show me a plan first and wait for approval.
- Take screenshots and key-frame strips of every change and check them yourself before showing me.
- Run the tests.
- Don't make git commits.
- Log decisions in `docs/DECISIONS.md`.
- **[Owner decision]** marks questions to put to me, with options and a recommendation.

## 1. What's wrong today

### Proportions

I measured the skeleton in `art/blender/lib/rig.py` and the body stick-figure in `art/blender/characters/base_body.py` against the Drillis & Contini body-segment ratios. These are the most widely used proportionality constants in biomechanics: each body landmark as a fraction of total height H. For our height of H = 1.84 tiles:

| Landmark or segment | Target (fraction of H) | Target at H = 1.84 | Current | Problem |
| --- | --- | --- | --- | --- |
| Shoulder joint height | 0.818 | 1.505 | 1.43 | **7.5 cm too low**, so the neck looks long and the shoulders slumped |
| Chin height | 0.870 | 1.60 | about 1.57 (head bone start) | Neck region too long |
| Head (chin to crown) | 0.130 (about 7.7 heads) | 0.24 | about 0.27 | Head slightly large for the body |
| Elbow height | 0.630 | 1.16 | 1.14 | Close |
| Wrist height | 0.485 | 0.89 | 0.88 | Close |
| Fingertip height | 0.377 | 0.69 | 0.75 | Arms end too high |
| Upper arm length | 0.186 | 0.34 | 0.29 | **Upper arm 15% short** |
| Hand length | 0.108 | 0.20 | 0.13 | **Hands 35% too small**, which matters for weapon grips |
| Hip joint height | about 0.53 | 0.975 | 0.92 | Hips sit low |
| Knee height | 0.285 | 0.52 | 0.50 | Close |
| Ankle height | 0.039 | 0.07 | 0.09 | Ankles slightly high |
| Foot length | 0.152 | 0.28 | about 0.17 | **Feet 40% too small** |
| Shoulder width (outer) | 0.259 | 0.48 | about 0.41 | Narrow shoulders |
| Hip width (outer) | 0.191 | 0.35 | about 0.25 (pelvis node) | **Pelvis much too narrow**; the legs look like separate sticks |

Thickness is also too thin. Approximate diameters from the stick-figure radii, against typical adult male measurements:

| Body part | Current diameter | Typical adult male |
| --- | --- | --- |
| Neck | about 9 cm | about 12 cm |
| Thigh | about 15 cm | about 17–18 cm |
| Chest depth | about 19 cm | about 23–25 cm |

Small hands and feet, a narrow pelvis, thin thighs and neck, and low shoulders together make the body read as spindly and doll-like.

**Check every number yourself.** The ratios are population averages. Drillis & Contini is a 1966 model; shoulder breadth correlates poorly with height and real people vary. Use them as targets with tolerances, not exact values.

### Weapons and attacks (from current previews)

- `anim_attack_slash.png`: the slash is an **arm-only swing from the shoulder**. The hips don't turn, there's no step, there's no chamber or wind-up and no recovery to a guard, and the body stays square to the camera.
- Idle and carry poses (`char_melee_7.png`, `char_ranged_3.png`): the shield hangs from the hand at the side like a sign instead of being worn on the forearm. The bow hangs vertically from the fingers.
- **The rig has no fingers.** The hand is one bone, so no grip can look right: handshake grip on a sword, bow hand, draw fingers, two-handed grips.
- **Two-handed weapons** have no rule placing the second hand on the weapon.

## 2. Body proportion spec

- Create `data/art/body_proportions.json` holding:
  - every landmark height as a fraction of H;
  - segment lengths: upper arm, forearm, hand, thigh, shank, foot, head, neck;
  - widths: shoulders, chest, waist, hips;
  - depths: chest, waist, hips;
  - girths: neck, upper arm, forearm, wrist, thigh, knee, calf, ankle;
  - a tolerance for each.
- **Sources:**
  - Lengths: Drillis & Contini.
  - Widths, depths and girths: averages from ANSUR II, the US Army's public anthropometric survey, if you can get its summary statistics. Otherwise use the approximate values in section 1 and say so.
  - Athletic build: within the normal range, leaning toward the upper side for shoulders, chest and limb girth. Not bodybuilder proportions.
- **Head:** 7.5–7.75 heads tall. Keep the existing hair variants. Add a jaw, cheekbones and a brow ridge so the head reads as adult, not childlike.
- **Fix the anatomy:**
  - Clavicles that give a shoulder slope.
  - A trapezius slope from neck to shoulder.
  - A ribcage wider than the waist.
  - A pelvis as wide as the ribcage or nearly.
  - Thighs that taper from a wide top, plus visible knees and calves.
  - Natural hands (palm about 0.06 H, fingers about 0.045 H) and feet with heel, arch and toes.
- **Rig changes:**
  - **Clavicle bones.**
  - **Finger bones:** thumb with 3 joints; index finger with 3; middle, ring and little fingers as one 3-joint chain, or separate if the budget allows.
  - **Toes.**
  - Optionally twist bones in the forearm and upper arm.
  - Keep every existing bone and socket name, and the mapping from the visual upgrade.
  - Move the sockets to grip points in the palm (section 4).
- **Height:** keep H = 1.84 tiles so the game camera and UI keep working. If the correct proportions make players harder to read at game distance, propose a small, uniform scale-up of the whole character. Never distort individual proportions for readability.
- **Weapon scale** [Owner decision]: ASSETS.md made weapons about 1.3× oversized. With realistic bodies, recommend **real-world weapon sizes, at most 1.1×**. Typical lengths: dagger 30–40 cm, one-handed sword 85–95 cm, longbow about body height, crossbow 70–90 cm. Real sizes are what make grips and swings look right.
- **Automated check:** `tools/check_proportions.py` (Blender headless) measures the built base body and skeleton against the spec. It reports a table like the one in section 1 and fails the build if anything is outside tolerance. Add it to `build_assets.py`.
- **Gear refit:** every armour, robe and clothing piece must be refitted to the new body (Shrinkwrap and weight transfer, as in the visual upgrade), with contact sheets and greyscale sheets regenerated.

## 3. How games get this right (and what we copy)

- **Kingdom Come: Deliverance:** Warhorse studied medieval martial arts and recorded historical fencing practitioners in a motion-capture studio, then built physics and procedural animation on top. Its melee combat is based on HEMA (Historical European Martial Arts). Lesson: base every melee motion on real technique.
- **The Witcher 3:** CD Projekt's in-house motion-capture studio recorded master swordsman and stuntman Maciej Kwiatkowski for Geralt's combat. The Witcher 3 has 96 motion-captured strike animations, up from 20 in The Witcher 2. Its animators also deliberately **exaggerate** swings, idle stances and even breathing, because subtle real movement doesn't read from a third-person camera far away. Lesson: **real mechanics, slightly exaggerated** for our top-down camera.
- **Our version:** we don't have mocap of our own weapons. Use these, in order of preference:
  1. **Reference you study and write down.** Build `docs/animation/reference_notes.md` from written sources (section 5), one entry per weapon type, each with sources.
  2. **Reference I can provide** [Owner decision]: I can record short phone videos of myself doing slow-motion swings, draws and throws with a stick or toy weapon, or collect reference photos, and drop frames into `art/reference/<weapon>/`. Read the images and copy key poses from them. Ask me which weapons you most need this for.
  3. **CC0 mocap** (from the visual upgrade) for locomotion and general motion only. Never use non-CC0 sources.

## 4. Grips and carry poses (static)

Each weapon model gets **grip metadata**, stored in its gear data or as named empties exported in the `.glb`:

- the primary grip point and orientation;
- an optional secondary grip, for two-handed weapons;
- the **edge direction** (for cutting weapons), **point direction**, and the **nock and string point** for bows.

Each weapon type also gets a **hand pose** from a shared hand-pose library (finger rotations as data). Sockets align the weapon so the grip sits in the palm and the fingers close around it with no gaps and no fingers through the handle.

| Weapon type | How it's held | Hand pose | Ready or guard | Carry while moving |
| --- | --- | --- | --- | --- |
| Dagger | One hand, point forward, edge down | Hammer grip, thumb over the index finger | Low and forward at waist height, other hand up for balance | Same, relaxed |
| Scimitar, longsword (one-handed) | Handshake grip just behind the guard, true edge forward and toward the target, wrist straight | Fingers wrapped, index finger close to the guard, grip firm but not clenched | Blade angled up and forward at chest height, point toward the opponent; or resting on the shoulder (scimitar) | Point up and back, or blade on the shoulder |
| Battleaxe, warhammer (one-handed) | Near the end of the haft (pommel or knob just below the hand), head up | Full hammer grip | Head raised beside the shoulder, ready to chop | Haft on the shoulder, head behind |
| Stone Maul (two-handed) | Lead hand near the head, rear hand at the end of the haft, about 30–40 cm apart | Both hammer grips | Diagonal across the body, head high | On the shoulder |
| Greatblade (two-handed sword) | Lead hand just below the guard, rear hand at the pommel | Both handshake grips | A high guard (blade up beside the head) or a middle guard (point at the opponent's face) | Blade on the shoulder |
| Whip | Handle in a hammer grip | Hammer grip | Arm low and forward, lash coiled or trailing on the ground | Coiled at the hip |
| Claws | Worn over both hands, blades extending from the knuckles | Loose fists | Boxer-like, hands up near the face, lead hand forward | Arms relaxed, fists |
| Void Blade | As a one-handed sword | Handshake | As one-handed sword | As one-handed sword |
| Shield (kite or heater) | **Strapped to the left forearm**: one strap across the forearm near the elbow, a hand grip near the rim. The shield covers the torso; the point is down. | Hand closed on the grip strap | Forearm horizontal across the body, shield angled slightly outward, top edge at chin height | Same, lowered a little; never hanging from the fingers |
| Defender (off-hand parrying blade) | Left hand, blade forward and up | Handshake | Forward to catch blows | Low at the side |
| Shortbow, longbow | Left hand on the grip, with pressure on the pad of the thumb, wrist relaxed. The bow is held vertically, or slightly canted. | A relaxed bow-hand pose; the fingers don't strangle the grip | Bow low and angled across the body with an arrow nocked, string hand on the string | Bow held low in the left hand |
| Crossbow, Sunfire Crossbow | Right hand on the stock behind the trigger, left hand under the fore-end. A straight-stocked crossbow is held lightly against the cheek, not braced on the shoulder. | Trigger hand plus a supporting palm | Raised to the cheek when aiming; held at the hip between shots | At the hip, tip down |
| Heavy Ballista | Two-handed, like a heavy crossbow, braced. Wider stance. | As crossbow | Braced aim | Held across the chest |
| Throwing knives | Pinch grip on the blade or handle (pick one throwing style and keep it), spares in a bandolier | Pinch | Throwing hand back by the ear, other arm pointing toward the target | Knives in the bandolier |
| Javelins | Grip at the balance point, about a third of the way from the head | A full grip, javelin resting along the palm | Javelin raised beside the head, pointed at the target, elbow high | Carried upright or on the shoulder |
| Staff | Two-handed, shoulder-width apart (a quarterstaff grip), or one hand with the butt on the ground | Hammer grips | Diagonal across the body, head toward the target | One hand, staff upright, butt touching the ground every other step |
| Wand | One hand, like holding a pen loosely, index finger along the shaft | Pointing grip | Forearm forward, wand tip toward the target | Low at the side |
| Tome (off-hand) | Left hand under the spine of the book, open toward the face when casting | A cupped, supporting hand | At chest height, open | Closed against the hip |

Two-handed weapons and the off-hand on a bow or crossbow use **IK on the second hand**. **Bake this IK in Blender** when building clips, using IK constraints aimed at the weapon's secondary grip, then export baked keys. That keeps runtime simple and replay-safe. Only use runtime IK if the installed Godot version supports it well. Explain your choice.

## 5. How attacks should move

### General rules for every melee attack

From HEMA sources: Académie Duello, Scholar Victoria, ARMA and science-and-fiction.org. Write these down with citations in `reference_notes.md`.

- **The power comes up from the ground.** Shoulder and elbow cuts involve not just the arm but the turning of the hips and torso: hips turn, shoulders follow, the arm drives the weapon.
- **Step and strike land together.** When stepping, the blow lands as the foot lands, not before or after.
- **The weapon leads the body.** The sword moves ahead of the body; the body must never reach the opponent before the weapon.
- **Edge alignment.** The edge, not the flat, leads a cut. The blade's path through the target is straight, not curved.
- **The grip tightens on impact.** Firm but not clenched through the swing; tightest at the moment of impact.
- **Wrists stay behind the weapon.** Roll the wrists inward so they push the hilt from behind. That keeps them from bending on impact and keeps the blade aligned.
- **A reasonable wind-up, not an excessive one.** Chamber, strike, and a short recovery back to the guard pose.
- **Exaggerate a little for the camera**, as The Witcher 3 does: about 10–20% larger arcs and clearer silhouettes. Keep the mechanics correct.

### Each attack type

| Clip | Weapons | How it must move |
| --- | --- | --- |
| `attack_slash` | Scimitar, longsword, Void Blade, Greatblade | From the guard, chamber the blade over the right shoulder. Rotate hips then shoulders, with a passing or advancing step. The edge leads on a diagonal downward cut, true edge, finishing low across the body. The step lands on impact. Recover to the guard. Two-handed: the rear hand pulls while the lead hand pushes, rotating the blade around the hands. |
| `attack_stab` | Dagger, longsword thrust, Void Blade | From the guard, extend the arm and lunge forward. The point leads in a straight line to the target. The arm is fully extended at impact, the rear leg straightens. Pull back and recover. **Dagger special (double hit):** two quick thrusts, the second following through from the first. |
| `attack_crush` | Battleaxe, warhammer | Raise the weapon high beside the head with the elbow up, then bring it down on a diagonal or overhead line. The hips turn and weight drops into the front leg. The axe leads with its blade; the hammer lands flat-faced. Follow through downward, then recover. |
| `attack_2h` | Stone Maul, Greatblade heavy attacks | Both hands on the weapon. Load the rear leg, swing up and over in a big arc, and drop the body weight with the blow, front knee bent. A long, heavy recovery, but it must still finish within the weapon's attack time. **Maul special (two instant hits):** two fast short chops. |
| `attack_whip` | Whip | Backswing over the shoulder, a forward cast, then an abrupt stop and reversal of the hand at the end, which makes the crack. Most of the motion is in the elbow and wrist; the lash rolls out toward the target. Animate the lash as a bone chain. |
| Claws | Claws | Alternating hooks and raking slashes with both hands, hips turning with each strike. **Special:** a four-hit flurry, right-left-right-left. |
| `block` | Shield | Raise and angle the shield toward the incoming hit; the forearm stays strapped in. Weight on the front foot, a small step in. A shield bash, if used, comes from the shoulder and hips. |
| `shoot_bow` | Shortbow, longbow | Follow the standard archery shot sequence (from World Archery, archery education material and NASP):<br>1. **Side-on stance:** feet shoulder-width apart, body side-on to the target.<br>2. Nock an arrow from the quiver.<br>3. Raise the bow arm toward the target, shoulder down.<br>4. Draw with the back muscles to a consistent **anchor point on the face**: the side of the jaw or the corner of the mouth.<br>5. Aim.<br>6. **Release** by relaxing the fingers.<br>7. **Follow through:** the drawing hand moves back along the face and neck and ends behind the ear; the bow arm keeps pointing at the target.<br><br>The **release frame** is the clip's timing frame, landing on the tick the server fires. The longbow draw is longer and slower. **Twin Shot special:** nock two arrows, or loose two in quick succession. |
| `shoot_crossbow` | Crossbows, Heavy Ballista | Raise to the cheek, sight down the stock, press the trigger lever steadily; **release frame = the timing frame**. Small recoil. **Reload during the cooldown:** tip down, foot in the stirrup, span the string with a belt hook or a lever (goat's foot), then place a bolt. Choose one spanning method per weapon and keep it within the weapon's attack time. The Heavy Ballista uses a wider braced stance and a heavier recoil. |
| `throw` | Throwing knives, javelins | **Knives:** draw from the bandolier, hand back by the ear, step forward with the opposite foot, overhand release, follow through across the body.<br>**Javelins:** a short run-up step, javelin drawn back at full arm's length near head height, hips and chest rotate, arm whips over the shoulder, release, follow through. Javelin bleed special: same throw, stronger. |
| `cast_projectile`, `cast_area` | Staffs, wands, tomes | Magic has no real-world source, so use clear, consistent, theatrical gestures in the style of The Witcher 3's hand signs, with the body behind each gesture like a throw:<br>**Projectiles:** thrust the staff head or point the wand at the target, with the free hand pushing forward.<br>**Area spells:** raise the staff, then slam its butt down, or sweep it.<br>**Spell families:** ember is a pushing palm; frost is a sweeping arc; leech is a pulling, grasping hand; storm is staff raised high; binding spells are a closing fist.<br>The spell spawns on the timing frame. **The tome stays open in the left hand while casting.** |

### Specials

Every weapon special (`spec_<weapon>`) gets the same review. It must look stronger than the normal attack (bigger wind-up, more body involvement, a clear pose at impact) and must still fit inside the attack timing.

### Movement with weapons

Locomotion clips get a **carry or guard variant per weapon type** (the table in section 4). For example: two-handed weapons on the shoulder while running, the bow low, the shield staying on the forearm. Upper-body attacks play over locomotion (as set up in the visual upgrade), but **attacks that need a step** (slash, stab, crush, throw) blend in a step on the legs when the player is standing still.

## 6. Automatic checks

Build `tools/check_animations.py` (Blender headless), run as part of the build. It writes `docs/animation/report.md` and fails the build on errors. For every clip and every weapon type it checks:

- **Grip contact:** the primary hand stays within 2 cm of the grip point, and for two-handed weapons the second hand within 3 cm of the secondary grip, on every frame.
- **No self-intersection:** the weapon doesn't pass through the body (approximate the body with capsules per bone), except shields resting against the forearm.
- **Edge alignment:** for cutting attacks, at the impact frame the angle between the blade's edge direction and its direction of travel is under 30°. For thrusts, the angle between the point direction and the direction of travel is under 20°.
- **Joint limits:**
  - elbows and knees 0–150°, with no hyperextension;
  - wrist bend within ±70° and wrist side-to-side within ±30°;
  - spine twist across all spine bones within ±70°;
  - shoulders within a natural range.
- **Feet:** no foot sliding while a foot is planted (under 1 cm per frame), and feet never below the ground.
- **Balance:** at the impact frame, the centre of mass sits over or between the feet.
- **Timing:** the timing frame (impact, release or spawn) matches `anim_sets.json`, and the clip finishes within the weapon's attack time in ticks.

**Visual review:** for every attack, render a key-frame strip with the weapon:
- from the front, side and top, and at the in-game camera;
- with the impact frame highlighted;
- with a ghost overlay of the motion path of the weapon tip.

Save them to `art/previews/anim/`. Check them against the section 5 descriptions before showing me.

## 7. Phases

### P0 — Audit and reference notes

Done when: you've given me a short report, I've answered the [Owner decision] questions, and I've approved the plan.

- Re-measure the body against the spec (confirm or correct section 1).
- List every weapon type, clip and special, with what's wrong in each.
- Write `docs/animation/reference_notes.md` with sources for each weapon type.
- Ask me which weapons you'd like reference video or photos for.

### P1 — Proportion spec and body rebuild

Done when: `check_proportions.py` passes, and turnarounds next to a proportion chart overlay look natural.

Build `body_proportions.json`, the new rig (clavicles, fingers, toes, twist bones), the rebuilt base body and head, and the measurement tool.

### P2 — Gear refit

Done when: every armour and clothing piece fits the new body, contact sheets and greyscale sheets pass, icons are re-rendered, and coverage passes.

### P3 — Grips and hand poses

Done when: every weapon type is held as in section 4 in idle, guard and carry poses, with screenshots of each from four angles.

Build the grip metadata on every weapon model, the hand-pose library, socket alignment, and the IK bake for two-handed weapons and bows.

### P4 — Locomotion and carry poses

Done when: each weapon type has smooth carry variants with no clipping, plus the stepping blend for standing attacks.

### P5 — Attacks

Done when: `check_animations.py` passes for every clip and the strips match section 5.

Rebuild every attack clip per section 5, with real mechanics and slight exaggeration, and impact or release frames on the server tick.

### P6 — Specials, blocks and casts

Done when: every special, block and cast passes the checks and looks stronger than the normal attack.

### P7 — Lock in

Done when: everything below is updated and passes.

- `GDD.md` (art direction), `ASSETS.md` section 6 and 9 notes, and `DECISIONS.md`.
- The full test suite, the fairness simulation, the replay hash test, Proving Grounds and every map screenshot.

## 8. What must not break

- Tick timing: impact, release and spawn frames on the server tick; attack clips within the weapon's attack time. This is gameplay, not just looks.
- Readability at the in-game camera and in greyscale; team colour, tier colour and overheads (UI_OVERHAUL.md).
- Item ids, saved profiles, replays (`Sim.state_hash`) and the Skill Over Level tests. Animation changes must not change combat numbers.
- Performance targets from the visual upgrade.
- No copied assets or animations from any game; CC0 only with my approval, recorded in `ASSET_LICENSES.md`.

## 9. Sources

- [Drillis & Contini proportionality constants (Penn State OpenLab)](https://www.openlab.psu.edu/2018/02/05/proportionality-constants)
- [Body Segment Parameters: A Survey of Measurement Techniques (Drillis, Contini, Bluestein)](https://the.oandplibrary.org/items/show/179693)
- [Kingdom Come: Deliverance sword combat presentation (Gamepressure)](https://www.gamepressure.com/newsroom/kingdom-come-deliverance-see-a-sword-combat-presentation/z198)
- [Capturing the animations and combat for The Witcher 3 (Game Informer)](https://www.gameinformer.com/b/features/archive/2013/02/22/capturing-the-animations-and-combat-for-the-witcher-3-wild-hunt.aspx)
- [The Witcher 3 first look: motion-captured strikes (PC Gamer)](https://pcgamer.com/the-witcher-3-first-look/2)
- [Why Geralt fights like a dancer: exaggeration for third-person readability (Earlygame)](https://earlygame.com/news/gaming/fighting-like-a-dancer-why-geralt-has-an-unrealistic-but-beautiful-combat-style)
- [Swordplay from the Ground: Cutting Mechanics & Timing (Académie Duello)](https://www.academieduello.com/?p=4434)
- [Cutting down (and up, and across) (Académie Duello)](https://academieduello.com/?p=4272)
- [Back to Basics 2: Guards and Cuts, gripping the sword (Scholar Victoria)](https://scholarvictoria.com/2016/02/25/back-to-basics-2-guards-and-cuts/)
- [What Makes an Effective Sword Cut? (ARMA)](https://thearma.org/essays/howacutworks.htm)
- [Cutting mechanics (science-and-fiction.org)](https://science-and-fiction.org/swordfighting/cuts.html)
- [Kite shield (Wikipedia)](https://en.wikipedia.org/wiki/Kite_shield)
- [Strapped shield / enarmes (Wikipedia)](https://en.wikipedia.org/wiki/Strapped_shield)
- [Shield straps and holding of the shield in the early 13th century (De Gueules et d'Argent)](https://www.degueulesetdargent.fr/2017/03/02/shield-straps-and-holding-of-the-shield-in-the-early-13th-century)
- [11 Steps to Archery Success (NASP)](https://www.naspschools.org/11-steps-to-archery-success/?ver=1.20)
- [Archery Equipment and Techniques (Mississippi State Extension)](https://4h.extension.msstate.edu/sites/default/files/2024-02/P1564_web.pdf)
- [Archery Form: Stance, Grip, Shot Execution (Shooting Time)](https://shootingtime.com/?p=118)
- [Crossbow (Metropolitan Museum of Art collection notes)](https://www.metmuseum.org/art/collection/search/33739)
- [Crossbow spanning methods (Britannica)](https://www.britannica.com/technology/crossbow)
- [Medieval Crossbows (Medieval Combat Society)](https://www.themcs.org/weaponry/crossbows/crossbows.htm)
