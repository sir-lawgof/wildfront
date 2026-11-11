class_name RulesInfo
extends RefCounted
## Exact numbers for tooltips and info panels, computed with the same shared rules the server uses
## (UI_OVERHAUL 8: "tooltips read numbers from the shared rules and data"). The simulation calls the
## prayer-drain helpers here too, so a tooltip can never disagree with the game.


static func tick_s() -> float:
	return float(DB.rule("tick_seconds", 0.6))


static func seconds(ticks: int) -> float:
	return ticks * tick_s()


# ---------------------------------------------------------------- prayer drain

## Drain resistance: 60 + 2 x prayer bonus (never below 10).
static func prayer_resistance(prayer_bonus: int) -> float:
	return maxf(60.0 + 2.0 * float(prayer_bonus), 10.0)


## Turns prayer pid on in `active` (in place): any active prayer sharing a group with it switches off first.
## The simulation and the fairness calculator both use this, so they agree on which prayers stack.
static func activate_prayer(active: Array[String], pid: String) -> void:
	var groups: Array = DB.prayers.get(pid, {}).get("groups", [])
	for other in active.duplicate():
		var og: Array = DB.prayers.get(other, {}).get("groups", [])
		for g in groups:
			if og.has(g):
				active.erase(other)
				break
	if not active.has(pid):
		active.append(pid)


## Drain added per tick by a set of active prayers.
static func prayer_drain_per_tick(prayer_ids: Array, iron_will: bool) -> float:
	var drain := 0.0
	for p in prayer_ids:
		drain += float(DB.prayers.get(p, {}).get("drain", 0))
	if iron_will:
		drain *= 0.75
	return drain


## Seconds of prayer one point lasts with these prayers active (INF if they don't drain).
static func seconds_per_point(prayer_ids: Array, prayer_bonus: int, iron_will: bool = false) -> float:
	var d := prayer_drain_per_tick(prayer_ids, iron_will)
	if d <= 0.0:
		return INF
	return prayer_resistance(prayer_bonus) / d * tick_s()


# ---------------------------------------------------------------- spells

## A spell's max hit with a given magic damage % (gear), including the global damage_scale.
static func spell_max_hit(spell_id: String, dmg_magic_pct: float) -> int:
	var sp: Dictionary = DB.spells.get(spell_id, {})
	var raw := Combat.magic_max_hit(int(sp.get("max_hit", 0)), Combat.capped_magic_pct(dmg_magic_pct))
	return int(floor(raw * float(DB.rule("damage_scale", 1.0)) + 1e-6))


static func freeze_seconds(spell_id: String) -> float:
	var sp: Dictionary = DB.spells.get(spell_id, {})
	return seconds(int(round(int(sp.get("freeze", 0)) * float(DB.rule("freeze_mult", 1.0)))))


static func spell_lines(spell_id: String, dmg_magic_pct: float, has_satchel: bool = false) -> Array:
	var sp: Dictionary = DB.spells.get(spell_id, {})
	var out: Array = ["Magic level %d  ·  %s spellbook" % [int(sp.get("level", 1)), str(sp.get("book", "")).capitalize()]]
	if int(sp.get("max_hit", 0)) > 0:
		out.append("Max hit: %d" % spell_max_hit(spell_id, dmg_magic_pct))
	if int(sp.get("freeze", 0)) > 0:
		out.append("Freezes for %.1f s" % freeze_seconds(spell_id))
	if int(sp.get("area", 1)) > 1:
		out.append("Hits a %dx%d area" % [int(sp["area"]), int(sp["area"])])
	if sp.has("heal_pct"):
		out.append("Heals you %d%% of the damage" % int(round(float(sp["heal_pct"]) * 100)))
	if sp.has("poison"):
		out.append("Poisons the target")
	if bool(sp.get("rune_limited", false)):
		out.append("Limited casts per life" if not has_satchel else "Unlimited casts (Spell Satchel)")
	return out


# ---------------------------------------------------------------- prayers

static func prayer_lines(prayer_id: String, prayer_bonus: int = 0, iron_will: bool = false) -> Array:
	var p: Dictionary = DB.prayers.get(prayer_id, {})
	var out: Array = []
	if p.has("protect"):
		out.append("-%d%% damage from %s attacks" % [int(round(DB.protect_reduction * 100.0)), str(p["protect"])])
	var names := {"attack": "melee accuracy", "strength": "melee strength", "defence": "defence", "ranged_att": "ranged accuracy",
		"ranged_str": "ranged strength", "magic": "magic accuracy and defence"}
	for k in p.get("mult", {}):
		out.append("+%d%% %s" % [int(round((float(p["mult"][k]) - 1.0) * 100)), str(names.get(k, k))])
	var sp := str(p.get("special", ""))
	if sp != "":
		out.append({"mending": "Hitpoints regenerate twice as fast", "endurance": "Potion boosts wear off 50% slower",
			"sap": "Drains the target's prayer by 1/4 of your damage",
			"last_rites": "Below %d HP: heal 24, prayer drops to 0" % int(DB.rule("last_rites_threshold", 10)),
			"reckoning": "On death, hits adjacent enemies", "devotion": "Prayer regenerates slowly"}.get(sp, ""))
	var spp := seconds_per_point([prayer_id], prayer_bonus, iron_will)
	out.append("Drain: 1 point every %.1f s" % spp if spp < INF else "No drain")
	out.append("Unlocks at %s level %d" % [str(p.get("track", "combat")).capitalize(), int(p.get("level", 1))])
	return out


# ---------------------------------------------------------------- items

static func bonus_name(k: String) -> String:
	return {"att_melee": "Melee attack", "att_ranged": "Ranged attack", "att_magic": "Magic attack",
		"def_melee": "Melee defence", "def_ranged": "Ranged defence", "def_magic": "Magic defence",
		"str_melee": "Melee strength", "str_ranged": "Ranged strength", "dmg_magic": "Magic damage %", "prayer": "Prayer"}.get(k, k.replace("_", " ").capitalize())


static func item_lines(it: Dictionary) -> Array:
	var out: Array = []
	if it.has("style") and str(it.get("slot", "")) == "weapon":
		out.append("%s weapon  ·  attacks every %d ticks (%.1f s)" % [str(it["style"]).capitalize(), int(it.get("speed", 4)), seconds(int(it.get("speed", 4)))])
		if int(it.get("range", 1)) > 1:
			out.append("Range: %d tiles" % int(it["range"]))
	var b: Dictionary = it.get("bonuses", {})
	for k in DB.BONUS_KEYS:
		if int(b.get(k, 0)) != 0:
			out.append("%s %+d" % [bonus_name(k), int(b[k])])
	if it.has("heal"):
		out.append("Heals %d" % int(it["heal"]))
	if str(it.get("timer", "")) == "combo":
		out.append("Combo food: can be eaten in the same tick as other food")
	if it.has("spec"):
		out.append("Special: %s (%d%% energy)" % [str(it["spec"]["id"]).replace("_", " ").capitalize(), int(it["spec"]["cost"])])
	return out


# ---------------------------------------------------------------- live numbers from a snapshot

## Rebuilds enough of a Fighter from the viewer's "me" snapshot to run the shared combat formulas.
static func fighter_from_me(me: Dictionary) -> Fighter:
	var f := Fighter.new()
	var lv: Dictionary = me.get("levels", {})
	for k in lv:
		f.levels[k] = int(lv[k])
	var bn: Dictionary = me.get("bonuses", {})
	for k in bn:
		f.bonuses[k] = int(bn[k])
	var ap: Array[String] = []
	for p in me.get("prayers", []):
		ap.append(str(p))
	f.active_prayers = ap
	f.stance = str(me.get("stance", "aggressive"))
	f.perks = (me.get("perks", []) as Array).duplicate()
	var eq: Dictionary = me.get("equipment", {})
	for s in eq:
		f.equipment[s] = str(eq[s])
	f.autocast = str(me.get("autocast", ""))
	return f


## Accuracy roll, max hit and defence roll per style for the viewer, with their current gear, prayers and stance.
static func style_numbers(me: Dictionary) -> Dictionary:
	var f := fighter_from_me(me)
	var out := {}
	for s in ["melee", "ranged", "magic"]:
		var spell := f.autocast if s == "magic" else ""
		if s == "magic" and spell == "":
			for sid in me.get("unlocked_spells", []):
				if int(DB.spells.get(sid, {}).get("max_hit", 0)) > 0:
					spell = str(sid)
		out[s] = {"accuracy": Combat.attack_roll(f, s), "max_hit": Combat.fighter_max_hit(f, s, spell), "defence": Combat.defence_roll(f, s), "spell": spell}
	return out
