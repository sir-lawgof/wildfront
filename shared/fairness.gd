class_name Fairness
extends RefCounted
## Skill Over Level (docs/SKILL_OVER_LEVEL.md): the analytic damage calculator. Builds a default class's kit at a
## style level exactly as a match would (Loadout.build, combat potions, the best prayers that kit can run) and
## works out expected damage per tick and time-to-kill with the shared formulas in shared/combat.gd. No
## randomness, no bots: it answers "how much stronger is this kit on paper?". Used by tools/fairness_calc.gd,
## tools/fairness_sim.gd and the T1 test.

const ARMOUR_SLOTS := ["head", "body", "legs", "shield", "hands", "feet"]
const ACCESSORY_SLOTS := ["neck", "ring", "cape"]
## Which prayer multipliers count for each attack style, and how much (defence counts half: it only matters
## while you're being hit back).
const STYLE_MULTS := {
	"melee": {"attack": 1.0, "strength": 1.0, "defence": 0.5},
	"ranged": {"ranged_att": 1.0, "ranged_str": 1.0, "defence": 0.5},
	"magic": {"magic": 1.0, "defence": 0.5},
}


static func levels_for(level: int) -> Dictionary:
	return {"melee": level, "ranged": level, "magic": level}


## The loadout and unlocks of default class `cls` with every style at `level`.
static func loadout(cls: String, level: int, supply: String = "skirmish") -> Dictionary:
	var unl := Progression.unlocked_set(levels_for(level))
	return {"loadout": Loadout.build(DB.classes["defaults"][cls], unl, {"supply": supply}), "unlocked": unl}


## A Fighter set up the way Sim.spawn would, with its best prayers on (prayers = "best") or none ("none").
## boosts: apply combat potions if the kit has them (combat level 8+).
static func fighter(lo: Dictionary, unlocked: Dictionary, prayers: String = "best", boosts: bool = true) -> Fighter:
	var f := Fighter.new()
	f.loadout = lo
	f.unlocked = unlocked
	var eq: Dictionary = lo.get("equipment", {})
	for s in DB.EQUIP_SLOTS:
		f.equipment[s] = str(eq.get(s, ""))
	f.spellbook = str(lo.get("spellbook", "elemental"))
	f.autocast = str(lo.get("autocast", ""))
	f.perks = (lo.get("perks", []) as Array).duplicate()
	f.recalc_bonuses()
	var base := int(DB.rule("base_level", 99))
	for s in Fighter.STATS:
		f.base_levels[s] = base
	var over: Dictionary = lo.get("stats", {})
	for s in over:
		if f.base_levels.has(s):
			f.base_levels[s] = int(over[s])
	for s in Fighter.STATS:
		f.levels[s] = int(f.base_levels[s])
	if boosts and bool(lo.get("combat_boosts", false)):
		var cb: Dictionary = DB.consumables_meta.get("combat_boosts", {})
		for s in Fighter.STATS:
			if cb.has(s):
				var b: Array = cb[s]
				f.levels[s] = int(f.base_levels[s]) + int(b[0]) + int(floor(int(f.base_levels[s]) * float(b[1])))
	if prayers == "best":
		f.active_prayers = best_prayers(unlocked, f.attack_style())
	return f


## How much a set of prayers helps an attacker of this style (sum of the relevant boosts, defence at half weight).
static func prayer_value(ids: Array, style: String) -> float:
	var keys: Dictionary = STYLE_MULTS.get(style, {})
	var best := {}
	for p in ids:
		var m: Dictionary = DB.prayers.get(p, {}).get("mult", {})
		for k in m:
			if keys.has(k):
				best[k] = maxf(float(best.get(k, 1.0)), float(m[k]))
	var v := 0.0
	for k in best:
		v += (float(best[k]) - 1.0) * float(keys[k])
	return v


## The strongest set of boost prayers the unlocks allow for this style, respecting prayer groups exactly as the
## simulation does (RulesInfo.activate_prayer). Greedy: try each prayer, keep it if the set gets better.
static func best_prayers(unlocked: Dictionary, style: String) -> Array[String]:
	var cands: Array = []
	for pid in DB.prayers:
		if unlocked.has(pid) and prayer_value([pid], style) > 0.0:
			cands.append(pid)
	cands.sort_custom(func(a, b): return prayer_value([a], style) > prayer_value([b], style))
	var cur: Array[String] = []
	for pid in cands:
		var trial: Array[String] = cur.duplicate()
		RulesInfo.activate_prayer(trial, str(pid))
		if prayer_value(trial, style) > prayer_value(cur, style) + 1e-9:
			cur = trial
	return cur


## One attacker's expected output against one defender. ward: the defender prays against this style.
static func hit(att: Fighter, dfn: Fighter, ward: bool = false) -> Dictionary:
	var style := att.attack_style()
	var spell := att.current_spell()
	var a := Combat.attack_roll(att, style)
	var d := Combat.defence_roll(dfn, style)
	var chance := Combat.hit_chance(a, d)
	var mx := Combat.fighter_max_hit(att, style, spell)
	var per_hit := chance * mx / 2.0
	if ward:
		per_hit *= 1.0 - float(DB.rule("protect_reduction", DB.protect_reduction))
	var speed := 5 if style == "magic" else int(att.weapon().get("speed", 4))
	var hp := int(DB.rule("max_hp", 99))
	var dpt := per_hit / float(speed)
	return {
		"style": style, "spell": spell, "weapon": str(att.equipment.get("weapon", "")), "att_roll": a, "def_roll": d,
		"chance": chance, "max_hit": mx, "per_hit": per_hit, "speed": speed, "dpt": dpt,
		"ttk_ticks": hp / dpt if dpt > 0.0 else INF,
	}


## Both directions of a fight between fighters a and b. ratio = a's damage per tick / b's.
static func matchup(a: Fighter, b: Fighter, ward: bool = false) -> Dictionary:
	var ab := hit(a, b, ward)
	var ba := hit(b, a, ward)
	return {"a": ab, "b": ba, "ratio": float(ab["dpt"]) / maxf(float(ba["dpt"]), 1e-9)}


## T1: damage ratio of default class `cls` at hi_level vs the same class at lo_level, both with their best prayers
## and boosts, no wards.
static func level_ratio(cls: String, hi_level: int, lo_level: int = 1) -> Dictionary:
	var hi := loadout(cls, hi_level)
	var lo := loadout(cls, lo_level)
	return matchup(fighter(hi["loadout"], hi["unlocked"]), fighter(lo["loadout"], lo["unlocked"]))


## Where the gap comes from: the low kit is upgraded to the high kit one part at a time (weapon + ammo + spell,
## then armour, accessories, prayers, combat potions). Each step's ratio is against the untouched low kit.
static func breakdown(cls: String, hi_level: int, lo_level: int = 1) -> Array:
	var hi := loadout(cls, hi_level)
	var lo := loadout(cls, lo_level)
	var hlo: Dictionary = hi["loadout"]
	var llo: Dictionary = lo["loadout"]
	var low_f := fighter(llo, lo["unlocked"])
	var mix: Dictionary = llo.duplicate(true)
	var steps: Array = []
	var record := func(label: String, prayers_from_hi: bool, boosts: bool) -> void:
		var f := fighter(mix, hi["unlocked"], "best", boosts)
		f.active_prayers = best_prayers(hi["unlocked"] if prayers_from_hi else lo["unlocked"], f.attack_style())
		var m := matchup(f, low_f)
		steps.append({"label": label, "ratio": float(m["ratio"]), "dpt": float(m["a"]["dpt"]), "taken": float(m["b"]["dpt"])})
	var lo_boost := bool(llo.get("combat_boosts", false))
	record.call("level %d kit" % lo_level, false, lo_boost)
	for s in ["weapon", "ammo"]:
		mix["equipment"][s] = hlo["equipment"][s]
	mix["autocast"] = hlo["autocast"]
	mix["spellbook"] = hlo["spellbook"]
	mix["weapon_mods"] = hlo.get("weapon_mods", {})
	record.call("+ weapon, ammo, spell", false, lo_boost)
	for s in ARMOUR_SLOTS:
		mix["equipment"][s] = hlo["equipment"][s]
	record.call("+ armour and off-hand", false, lo_boost)
	for s in ACCESSORY_SLOTS:
		mix["equipment"][s] = hlo["equipment"][s]
	record.call("+ accessories", false, lo_boost)
	record.call("+ prayers", true, lo_boost)
	mix["combat_boosts"] = bool(hlo.get("combat_boosts", false))
	record.call("+ combat potions", true, true)
	return steps


## The style each default class is judged on for T1 (its primary weapon's style).
static func t1_classes() -> Dictionary:
	return {"warrior": "melee", "archer": "ranged", "battlemage": "magic"}


## Damage per tick of weapon `wid` in default class `cls`'s level-`level` kit, against the same kit (no wards).
## Two-handed weapons drop the off-hand; ranged weapons get the best ammo they use; Forbidden staffs cast the best
## Forbidden damage spell. Used for the "unique weapons are sidegrades" check (SKILL_OVER_LEVEL 3.2).
static func weapon_dpt(cls: String, level: int, wid: String) -> float:
	var k := loadout(cls, level)
	var unl: Dictionary = Loadout.all_unlocked()
	var lo: Dictionary = (k["loadout"] as Dictionary).duplicate(true)
	var it := DB.item(wid)
	lo["equipment"]["weapon"] = wid
	if bool(it.get("two_handed", false)):
		lo["equipment"]["shield"] = ""
	var ammo := str(it.get("uses_ammo", ""))
	lo["equipment"]["ammo"] = Loadout.best_ammo(ammo, unl) if ammo != "" else ""
	if str(it.get("style", "")) == "magic":
		lo["spellbook"] = "forbidden" if bool(it.get("forbidden", false)) else "elemental"
		lo["autocast"] = Loadout.best_damage_spell(str(lo["spellbook"]), unl)
	var f := fighter(lo, k["unlocked"])
	var dfn := fighter(k["loadout"], k["unlocked"])
	return float(hit(f, dfn)["dpt"])


## Every weapon of a style at its top tier (tiered types) or as it is (uniques): [[id, unique, dpt], ...].
static func style_weapons(style: String) -> Array:
	var cls: String = {"melee": "warrior", "ranged": "archer", "magic": "battlemage"}[style]
	var out: Array = []
	for id in DB.items:
		var it: Dictionary = DB.items[id]
		if str(it.get("slot", "")) != "weapon" or str(it.get("style", "")) != style:
			continue
		var uniq := bool(it.get("unique", false))
		if not uniq and int(it.get("tier", 0)) != DB.tiers.size():
			continue
		out.append([str(id), uniq, weapon_dpt(cls, 40, str(id))])
	out.sort_custom(func(a, b): return float(a[2]) > float(b[2]))
	return out
