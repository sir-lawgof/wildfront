# Weapon handling and attack reference notes

The written reference for `docs/PROPORTIONS_AND_WEAPON_ANIMATION.md`, one entry per weapon type. Every clip and grip
built in P3–P6 is checked against the entry for its weapon. Each entry gives the grip, guard, carry and motion, then
**Build rules** (what the clip must do) and **Sources**.

**How these were written (P0):** from the sources listed in the task doc (section 9) and the standard references
named per entry. These are well-established technique descriptions, but **I didn't re-open every page during P0**.
Treat each claim as "from the cited source, to spot-check" until the P5 strips are compared against it. If the owner
sends reference video (`art/reference/<weapon>/`), its key poses override these notes and get recorded here.

Conventions: the character is right-handed. "Lead" means the foot or hand nearer the target. Timing frames (impact,
release, spawn) always land on the server tick from `anim_sets.json`.

---

## 0. General melee mechanics (every cut, thrust and chop)

- **Power from the ground up:** foot, then hips, then shoulders, then arm, then weapon. The arm only steers and
  finishes; the turn of hips and torso supplies the speed. (Académie Duello, "Swordplay from the Ground"; ARMA,
  "What Makes an Effective Sword Cut?")
- **The step and the blow land together:** the front foot lands at the moment of impact. A step that lands
  before the blow wastes it; a step that lands after it unbalances the body. (Académie Duello)
- **The weapon leads:** the sword starts moving before the body and arrives first. The torso never gets closer to
  the opponent than the point. (Académie Duello; standard Liechtenauer-tradition teaching)
- **Edge alignment:** the edge leads and the cutting plane stays constant. The path through the target is a
  straight line, not a scoop. A flat-leading or wobbling blade glances. (ARMA; science-and-fiction.org "Cutting
  mechanics"; Académie Duello "Cutting down (and up, and across)")
- **Grip:** firm but not clenched during the swing, tightest at impact. The wrists sit behind the hilt (rolled
  slightly inward) so they push it rather than hinge on contact. (Scholar Victoria, "Back to Basics 2")
- **Chamber, strike, recover:** a modest chamber (not a huge wind-up that telegraphs), then the strike, then a
  short recovery back to a guard. The recovery is part of the technique, not a pause.
- **Readability:** about 10–20% larger arcs than life and a held impact pose of 1–2 frames, as The Witcher 3's
  animators did for a far third-person camera (Game Informer; PC Gamer; Earlygame). The mechanics stay correct.

**Build rules for every melee clip:** hips rotate before shoulders, with at least 10° of lag at the chamber and the
two lined up at impact. The front foot plants on the impact frame. Recovery ends in the weapon's guard pose. Edge
and point alignment are checked by `check_animations.py` (under 30° for cuts, under 20° for thrusts).

---

## 1. Dagger

- **Grip:** a hammer (forward) grip, point forward, edge down, thumb wrapped over the index finger. (The reverse
  "ice-pick" grip is for downward stabs; we don't use it, because a forward grip reads more clearly as a thrust.)
- **Guard:** knife hand low and forward at waist height, point at the opponent. The off hand is up and forward for
  balance and to check the opponent's arm.
- **Motion:** short, fast thrusts from the waist, driven by a small step and a hip turn. Little chamber, because the
  dagger is fast and close. Quick retraction.
- **Special, double hit:** two thrusts. The second chains off the first's retraction; it doesn't reset to the guard.
- **Build rules:** point under 20° off the line of travel at both impacts. Arm fully extended at impact. Rear leg
  straightens on the first thrust.
- **Sources:** Fiore dei Liberi, *Il Fior di Battaglia* (dagger section; public domain, Getty MS Ludwig XV 13),
  as summarised by Wiktenauer; Académie Duello (general timing).

## 2. One-handed sword: scimitar, longsword (one-handed), Void Blade

- **Grip:** handshake grip just behind the guard, index finger close to the cross, wrist straight, true edge
  toward the target. Firm, not clenched.
- **Guard:** a middle guard (blade forward and up, point at the opponent's face, hand at chest height), or the
  blade resting back on the shoulder ("wrath" or shoulder guard). The scimitar's shoulder carry suits its curve.
- **Cuts:** a diagonal descending cut from the right shoulder. Chamber with the hilt by the right ear and the point
  back. The hips turn, then the shoulders, then the arm extends. The edge leads on a straight diagonal, finishes
  low on the left side of the body, and recovers to the guard. A passing or advancing step lands on impact.
- **Curved blades** (scimitar): a draw-cut. The blade slides along its length through the target, and the hand
  pulls back slightly at the end of the cut. This is the reason for the curve and should show in the follow-through.
- **Thrusts** (longsword, Void Blade): the point leads in a straight line, arm extended, lunge on the front leg.
- **Build rules:** the edge vector at impact is within 30° of travel. Hilt path is a straight diagonal, not a flat
  horizontal sweep from the shoulder. Spine twist at impact faces the target (about +20° to +30° summed).
- **Sources:** Académie Duello (both articles); Scholar Victoria; ARMA; science-and-fiction.org; Wiktenauer on
  I.33 (Royal Armouries MS I.33, sword and buckler) for one-handed sword guards.

## 3. One-handed axe and hammer: battleaxe, warhammer

- **Grip:** near the end of the haft, with the knob or pommel just below the little finger. Full hammer grip, head up.
- **Guard:** head raised beside the right shoulder, elbow out, ready to chop. Carry: haft on the shoulder, head behind.
- **Motion:** the weight sits forward of the hand, so the swing is a **chop**, not a slash. Raise the head high
  with the elbow up, then drop it on a diagonal or vertical line. The hips turn, and body weight drops into the
  bent front leg. The axe leads with its bit (blade) square to the line; the hammer lands flat on its face.
  Follow through downward; the head's momentum carries past the target. A short, heavy recovery.
- **Build rules:** the battleaxe uses the chop (`attack_crush`), not the sword slash it uses today. The bit or face
  is within 30° of travel at impact. The centre of mass is over the front foot at impact.
- **Sources:** ARMA (general percussive mechanics); Wikipedia "Battle axe" and "War hammer" (form and use);
  Académie Duello (ground-up power applies equally).

## 4. Two-handed: Stone Maul, Greatblade

- **Maul grip:** lead hand (right) near the head, rear hand (left) at the end of the haft, about 30–40 cm apart.
  The lead hand slides down toward the rear hand during the swing to lengthen the lever, the same as with a
  splitting maul.
- **Greatblade grip:** lead hand just below the cross, rear hand on the pommel or end of the grip. The rear hand
  pulls while the lead hand pushes, rotating the blade around a point between the hands (lever action).
- **Guards:** high guard (*vom Tag*: blade up beside the head or on the shoulder) or middle guard (*Pflug* or
  *Ochs*-like, point at the face). The maul sits diagonally across the body, head high.
- **Motion:** load the rear leg, swing up and over in a large arc, drop the body weight with the blow (front knee
  bends), and let the follow-through carry low. A long recovery that still ends inside the weapon's attack time.
- **Maul special (two fast hits):** two short chops from the shoulder without a full reset between them.
- **Build rules:** both hands stay on the weapon on every frame (rear hand within 3 cm of the secondary grip, IK
  baked). The hands' relative motion shows push-pull on the Greatblade.
- **Sources:** Wiktenauer, Liechtenauer *Zettel* and its glosses (*vom Tag*, *Zornhau*); Académie Duello; ARMA.

## 5. Whip

- **Grip:** a hammer grip on the handle, thumb along the top or wrapped.
- **Guard:** arm low and forward, lash trailing on the ground behind or beside. Carry: coiled at the hip.
- **Motion (overhand forward crack):** backswing over the shoulder lays the lash out behind. The forward stroke is
  led by the elbow, then the wrist. **An abrupt stop and slight reversal of the hand** sends a loop rolling down
  the lash, and the crack happens at the tip when the loop runs out. Most motion is in the elbow and wrist; the
  body turn is small.
- **Build rules:** the lash is a bone chain. The tip reaches full extension on the impact frame, which comes
  **after** the hand stops (the hand stops 2–4 frames before impact). No shoulder-only flail.
- **Sources:** Goriely & McMillen, "Shape of a cracking whip", *Physical Review Letters* 88, 244301 (2002) (the
  loop travelling to the tip); Wikipedia "Bullwhip" (technique and cracks).
- **Reference video would help most here** (see the audit's owner questions).

## 6. Claws

- **Grip:** worn over both hands, blades extending from the knuckles. Loose fists.
- **Guard:** boxer-like, both hands up near the face, lead (left) hand forward, chin down, weight on the balls of
  the feet.
- **Motion:** hooks and raking slashes, alternating hands. Each strike turns the hips into it and pivots the
  ball of the same-side foot, as in a boxing hook. The rake follows through across the body and the hand returns
  to guard.
- **Special, four-hit flurry:** right, left, right, left. Each hit carries a smaller hip turn; the rhythm is even.
- **Build rules:** its own clip (`attack_claws`), not the one-handed sword slash it uses today. The fists return
  to the face between hits.
- **Sources:** standard boxing technique for the hook and guard (USA Boxing coaching material; Wikipedia "Hook
  (boxing)").

## 7. Shield (kite or heater) and the Defender

- **Shield grip:** strapped to the **left forearm** by *enarmes*: one strap across the forearm near the elbow, a
  hand grip near the rim. A *guige* (long strap) carries it over the shoulder or back when not in use. The shield
  covers the torso, point down.
- **Guard:** forearm horizontal across the body, shield angled slightly outward, top edge at chin height. Eyes look
  over the rim.
- **Block:** move the shield **toward** the blow (meet it, don't wait for it), angled so the blow glances. Weight
  on the front foot with a small step in. Forearm stays strapped. A bash comes from the shoulder and hips.
- **Carry:** the same, lowered a little. It never hangs from the fingers.
- **Defender (parrying blade):** left hand, handshake grip, blade forward and up, held out to catch blows. Low at
  the side when moving.
- **Build rules:** the shield mounts on the forearm (a new attachment point on `forearm_L`), not at the hand
  socket. It doesn't intersect the torso or upper arm in any pose.
- **Sources:** Wikipedia "Kite shield" and "Strapped shield"; De Gueules et d'Argent, "Shield straps and holding of
  the shield in the early 13th century"; Royal Armouries MS I.33 (buckler, for the Defender's parrying ideas).

## 8. Bows: shortbow, longbow, Duskbow

- **Bow hand:** the **left** hand for a right-handed archer. Grip pressure on the pad of the thumb, wrist
  relaxed, fingers loose (they don't strangle the grip). The bow is vertical or slightly canted.
- **Shot sequence** (NASP's 11 Steps; Mississippi State Extension's archery material; World Archery coaching):
  1. Side-on stance, feet shoulder-width apart, body side-on to the target.
  2. Nock an arrow (from a back or hip quiver).
  3. Set the hands, then raise the bow arm toward the target, shoulder down.
  4. Draw with the back muscles (shoulder blade moves toward the spine), elbow at about arrow height, to a
     **consistent anchor:** the side of the jaw or the corner of the mouth.
  5. Aim, holding at full draw.
  6. Release by relaxing the string fingers.
  7. Follow through: the string hand travels back along the jaw and neck and ends behind the ear. The bow arm
     keeps pointing at the target.
- **Longbow:** longer draw (anchor further back toward the ear in a medieval style), slower and heavier, more back
  involvement.
- **Twin Shot special:** either nock two arrows together or loose twice in quick succession. Quick succession is
  more readable at game distance.
- **Build rules:** the **release frame is the timing frame**. String hand at the anchor for at least 2 frames
  before release. The bow arm doesn't drop at release. The bow is in the left hand (today it's in the right hand,
  which makes every archer left-handed).
- **Sources:** NASP "11 Steps to Archery Success"; Mississippi State Extension P1564 "Archery Equipment and
  Techniques"; Shooting Time "Archery Form: Stance, Grip, Shot Execution".

## 9. Crossbows: crossbow, Sunfire Crossbow, Heavy Ballista

- **Grip:** right hand on the stock behind the trigger or tickler, left hand under the fore-end. A straight-stocked
  medieval crossbow is held lightly against the **cheek**, not braced into the shoulder like a rifle.
- **Aim and shot:** raise to the cheek, sight down the stock, squeeze the long trigger lever steadily. Small recoil.
  **The release frame is the timing frame.**
- **Spanning (reloading), the historical options:**
  - **Belt and claw:** tip down, foot in the stirrup, hook the string to a belt claw and stand up. Fast; light bows.
  - **Goat's foot lever:** a hinged lever levered over the stock. Fast and compact; medium bows.
  - **Cranequin (rack and pinion) or windlass:** cranked; heavy bows; slow.

  Pick one per weapon. Spanning plays during the cooldown and must finish within the weapon's attack time.
- **Heavy Ballista:** a wider braced stance and heavier recoil.
- **Build rules:** the left hand is under the fore-end on every aiming frame, even with a shield (data allows
  crossbow plus shield). The spanning cycle finishes before the next attack can start.
- **Sources:** Britannica "Crossbow"; Medieval Combat Society "Medieval Crossbows"; The Met collection notes on
  crossbows (the cheek-held stock).

## 10. Thrown: throwing knives, javelins

- **Knives (chosen style: a pinch on the handle, overhand):** draw from the bandolier, hand back
  by the ear with the elbow up, step forward with the **left** foot, then an overhand release with the wrist kept
  firm (a half-spin throw relies on a consistent arm, not a wrist flick). Follow through down and across the body.
  One style kept for all throws.
- **Javelin (as built):** the javelin lies along the palm with its point toward the wrist, so through the palm-up
  draw-back and the elbow-led release it runs opposite the forearm; it leaves the hand at release.
- **Javelin:** grip at the balance point, about one third of the way from the head, javelin resting along the palm.
  A short run-up or crossover step. The javelin is drawn back at full arm's length near head height, palm up, while
  the hips stay square. Then the hips and chest rotate, the elbow leads high, and the arm whips over the shoulder
  to release. Follow through and step through with the right leg.
- **Build rules:** the step lands on the left foot just before release. Release on the timing frame. The throwing
  elbow stays at or above shoulder height through the throw.
- **Sources:** World Athletics javelin technique summaries and Wikipedia "Javelin throw" (sequence and
  crossover); Wikipedia "Knife throwing" (half-spin and no-spin grips).

## 11. Staffs, wands and tomes (magic)

Magic has no real-world source, so we use **consistent, theatrical gestures with real body mechanics**, in the
spirit of The Witcher 3's sign casting (a clear hand shape plus a body that commits like a throw).

- **Staff (one-handed, with a tome or empty off hand):** right hand holds it upright, butt touching the ground on
  every other step when walking. **Two-handed staffs** (Eruption and Tempest Staff in data) use a quarterstaff
  grip, hands at shoulder width, held diagonally across the body.
- **Wand:** held loosely like a pen, index finger along the shaft, forearm forward, tip toward the target. Low
  at the side when moving.
- **Tome:** left hand under the spine, open toward the face when casting, closed against the hip when moving.
  **The tome stays open in the left hand during casting**, so with a tome the free-hand gestures move to the
  staff hand.
- **Projectile cast:** thrust the staff head or point the wand at the target; the free hand pushes forward. The
  body steps in like a throw.
- **Area cast:** raise the staff, then slam the butt down, or sweep it.
- **Spell families:** ember is a pushing palm, frost a sweeping arc, leech a pulling and grasping hand, storm the
  staff raised high, binding a closing fist.
- **Build rules:** the spell spawns on the timing frame. Hand shapes come from the hand-pose library, so every
  family reads the same on every weapon.
- **Sources:** game-design reference only: Game Informer and PC Gamer on The Witcher 3's motion capture, plus
  Earlygame on exaggeration for readability. No real-world technique applies.

## 12. Unarmed (fallback)

- **Guard:** boxer stance, as for claws but with lighter fists. **Motion:** a straight punch (jab or cross). The
  current fallback is a sword thrust with an empty hand. Low priority; replaced by `attack_claws`'s cross.
