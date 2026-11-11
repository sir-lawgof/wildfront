# P0 audit: proportions and weapon handling (PROPORTIONS_AND_WEAPON_ANIMATION.md)

Measured on 2026-11-10 from the **built** surface (`base_body._skin_surface()` evaluated in Blender 5.2) and the rig
in `art/blender/lib/rig.py`, not from the source numbers. The measuring script lives outside the repo; its
successor is `tools/check_proportions.py`. H = 1.84 tiles, read as 1.84 m (1 tile = 1 m, the scale the task doc
uses).

## 1. Body against the targets (section 1 of the task doc, re-checked)

| Landmark or segment | Target (H fraction → tiles) | Measured | Verdict |
| --- | --- | --- | --- |
| Shoulder joint height | 0.818 → 1.505 | 1.430 | **Confirmed:** 7.5 cm low |
| Chin height | 0.870 → 1.601 | 1.570 | Confirmed: neck 3 cm too long relative to the low shoulders |
| Head, chin to crown | 0.130 → 0.239 | 0.275 | Confirmed: 6.7 heads tall, head 15% large |
| Elbow height | 0.630 → 1.159 | 1.140 | Close |
| Wrist height | 0.485 → 0.892 | 0.880 | Close |
| Fingertip height | 0.377 → 0.694 | 0.755 | Confirmed: arms end 6 cm high |
| Upper arm length | 0.186 → 0.342 | 0.290 | **Confirmed:** 15% short |
| Forearm length | 0.146 → 0.269 | 0.260 | Close |
| Hand length (mesh) | 0.108 → 0.199 | 0.125 | **Confirmed:** 37% small |
| Hip joint height | 0.530 → 0.975 | 0.920 | Confirmed: 5.5 cm low |
| Thigh / shank length | 0.245 / 0.246 → 0.451 / 0.453 | 0.420 / 0.410 | 7–9% short (follows from the low hip) |
| Knee height | 0.285 → 0.524 | 0.500 | Close |
| Ankle height | 0.039 → 0.072 | 0.090 | Confirmed: high |
| Foot length (mesh) | 0.152 → 0.280 | 0.175 | **Confirmed:** 37% small |
| Shoulder width, outer | 0.259 → 0.477 | **0.503** | **Corrected:** the doc's 0.41 is joint-to-joint (2 × `SHOULDER_X`). The surface is already broad at the deltoids. The *narrow look* comes from the low shoulder line with no clavicle or trapezius slope, not from the width. |
| Hip width, outer | 0.191 → 0.351 | **0.336** | **Corrected:** the doc's 0.25 is the pelvis node alone. The hip joints add width, so the surface is within 4%. What reads as "sticks" is the **crotch at 0.65**, 32 cm below the hip joint: the legs separate far too high. |

Thickness (diameters from the surface; ANSUR II male means turned into diameters, scaled to H = 1.84; see section 3):

| Part | Measured | Approx. target | Verdict |
| --- | --- | --- | --- |
| Neck | ~9.5 cm (skin node 9.2 × 10) | ~13 cm | Confirmed thin |
| Chest depth | 16.3 cm | ~26 cm | **Worse than the doc said** (it said 19) |
| Chest width (at 1.30) | 30.7 cm | ~35 cm | Slightly narrow |
| Waist width / depth | 19.8 / 13.6 cm | ~30 / ~22 cm | Very thin waist: a wasp-waisted silhouette |
| Thigh (at mid-thigh) | 13.7 cm | ~19 cm | **Worse than the doc said** (it said 15) |
| Calf | 10.5 cm | ~12.5 cm | Thin |
| Upper arm / forearm / wrist | 10 / 7.8 / 5.8 cm | ~11 / ~9.5 / ~5.8 cm | Forearm thin, wrist fine |

**Summary:** the doc's diagnosis holds except for shoulder and hip *width*. The real problems are the **height of
the shoulder line, the very high crotch, the shallow chest and waist, and the thin thighs and neck**, together
with small hands and feet. The fix keeps H, raises the shoulders on clavicles, deepens the torso, lowers the
crotch, thickens the limbs and enlarges the hands and feet.

## 2. Rig

- Bones: root, hips, spine, chest, neck, head, upper arm, forearm, hand, thigh, shin, foot, plus three sockets.
  **The clavicles, twist bones, finger chains and toes that VISUAL_UPGRADE_AND_MAPS.md asked for were never
  built.** The hand is one bone, so no grip can look right.
- Sockets sit 7 cm down the hand bone, on its axis (`socket_weapon` at z 0.81). So the grip is at the knuckles,
  not in the palm.
- The body is still rigid per bone. The smooth look comes from merge-time weight blending across joints
  (`CharacterModel.JOINTS`). New bones need entries there too.

## 3. Weapons, clips and specials

Weapon types with their stance and clips today (`clips.WEAPON_SETS`), and what's wrong:

| Weapon | Stance | Attack | Special | Problems |
| --- | --- | --- | --- | --- |
| Dagger | 1h | attack_stab | double stab | Sword guard, not a knife guard. 0.56 long against a real 0.30–0.40. Thrust has a lunge but no step, and the arm-only pull-back is OK-ish. |
| Scimitar | 1h | attack_slash | 360° spin | **Slash is an arm sweep from the shoulder.** No hip turn before the shoulders, no step (the front thigh bends but the feet don't move), and at the impact key the weapon pitch is −34°: the blade points *up* at impact, so the flat sweeps through and the edge doesn't lead. The spin isn't a real technique. |
| Longsword | 1h | attack_slash | leaping slash | As above. 1.14 long against a real 0.85–0.95 (it's one-handed). |
| Battleaxe | 1h | **attack_slash** | roar + chop | Uses the sword slash; an axe chops. |
| Warhammer | 1h | attack_crush | jump smash | One-arm overhead; no hip turn or weight drop. |
| Whip | 1h | attack_whip | overhead circle | Sword guard. The lash is rigid: no bone chain, no stop-and-reverse. |
| Claws | 1h | **attack_slash** | 4 alternating | Data says two-handed, but the stance is the one-handed sword guard. Uses the sword slash. |
| Void Blade | 1h | attack_stab | 360° spin thrust | Spin; the thrust is OK. |
| Stone Maul, Greatblade | 2h | attack_2h | fast chop / leap | **The left hand isn't on the weapon** (left arm pitch −190° against right −160° at wind-up; −80° against 0° at impact). One clip for two very different grips. |
| Shortbow, longbow, Duskbow | bow | shoot_bow | twin shot / sky volley | **Bow in the right hand, string drawn with the left: every archer is left-handed.** No anchor point, no follow-through. The longbow has the same draw as the shortbow. The bow hangs from the fingertips at idle. |
| Crossbow, Sunfire | xbow | shoot_crossbow | kneel / raised shot | Shouldered rather than held to the cheek. No spanning (reload). The left hand isn't placed on the fore-end. |
| Heavy Ballista | xbow | shoot_crossbow | kneel + heavy recoil | Same stance as the light crossbow. |
| Throwing knives, Javelins | throw | throw | fan / run-up | One shared overhand throw: no draw from the bandolier, no step with the opposite foot, and the javelin isn't drawn back at arm's length. |
| Staff (and Forbidden) | staff | cast_projectile | – | Free hand pushes; acceptable gesture, no body behind it. |
| Eruption, Tempest staffs | staff | cast_projectile | slam / sky | Two-handed in data, but held one-handed. |
| Wand | **1h** | cast_projectile | – | Uses the sword guard. |
| Unarmed | unarmed | attack_stab | – | A sword thrust with an empty hand. |
| Kite shield | (none) | `block` | – | **Mounted at the hand socket**, so it hangs from the fingers like a sign. The block raises the arm but the shield plane faces sideways. |
| Defender, tome | (none) | – | – | No off-hand pose: the arm swings freely while walking. |

General clips: eat, drink and pray are fine. Block has no step or angle (see shield above).

Locomotion: one carry pose per stance (7 stances for 24 weapon sets). **The upper/lower body layering the visual
upgrade asked for was never built** (DECISIONS.md, "Characters (V1-V3)"). Attacks replace the whole body, so
attacking while moving slides the feet. P4 has to build that layering first.

Timing: every attack and special fits its weapon's attack time with room to spare (longest 1.2 s against at
least 1.8 s). Impact times come from `anim_sets.json` and must stay on the tick.

## 4. Weapon sizes (from the generators, in tiles = metres)

| Weapon | Now | Real-world | At ≤1.1× |
| --- | --- | --- | --- |
| Dagger | 0.56 | 0.30–0.40 | 0.40 |
| Scimitar | 0.97 | 0.85–0.95 | 0.95 |
| Longsword (one-handed) | 1.14 | 0.85–0.95 | 0.98 |
| Battleaxe (one-handed) | 0.87 | 0.60–0.80 | 0.80 |
| Warhammer (one-handed) | 0.77 | 0.60–0.80 | 0.76 |
| Greatblade | 1.70 | 1.30–1.60 | 1.60 |
| Stone Maul | ~1.25 | 0.90–1.20 | 1.20 |
| Shortbow | 1.04 | 1.00–1.30 | 1.20 |
| Longbow | **1.56** | ~1.80 (about body height) | 1.80 (it was too *short*) |
| Crossbow | ~0.80 | 0.70–0.90 | 0.85 |
| Throwing knife | 0.35 | 0.25–0.35 | 0.30 |
| Javelin | 1.28 | 1.20–1.50 | 1.40 |
| Staff | 1.46 | 1.60–1.90 (head height) | 1.70 |
| Wand | 0.41 | 0.30–0.40 | 0.36 |
| Kite shield | 0.78 × 0.50 | 0.80–1.00 × 0.50–0.60 | 0.85 × 0.52 |

Grips are 5–6 cm thick (radius 0.026–0.035). A real grip is 3–3.5 cm, and a hand with real fingers can't close
around 5 cm. P3 fixes this.

## 5. Owner decisions

The owner asked me to make all of them (2026-11-10). Each is logged in DECISIONS.md with its reasoning:

1. Weapon scale: **real-world, at most 1.1×** (section 4 table).
2. Reference video or photos: **none requested**. The written notes are the reference.
3. Proportion data: ANSUR II means **from memory** of the published summary statistics, marked approximate in
   `body_proportions.json`. No download.
4. Smaller details are decided where they come up in P1–P6.
