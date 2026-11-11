class_name Balance
extends RefCounted
## Bot-vs-bot duel runner shared by tools/balance_sim.gd and the U9 balance check in the tests.


## One duel round between default classes a (team 0) and b (team 1). bracket "" = own unlocks at the given
## levels; otherwise both use that bracket's fixed kits. skill_b < 0 = same skill as a. Returns [winner team (0/1/-1), ticks].
## exact = true (the U9 check since Skill Over Level S4, and the fairness simulation): every behaviour, reaction
## included, comes from the given skill. exact = false: reaction time comes from the bot-fill skill the match gave
## the bot (0.6 +- 0.2), which is how the U9 numbers were first measured.
static func duel(a: String, b: String, lv_a: int, lv_b: int, seed: int, bracket: String = "", skill: float = 0.7, skill_b: float = -1.0, exact: bool = false) -> Array:
	var core := MatchServerCore.new()
	core.setup({"mode": "duel", "map": "castle_courtyard", "seed": seed, "pre_ticks": 1, "player": {}})
	var sim := core.sim
	var fl: Array = sim.fighters.values()
	var defs: Dictionary = DB.classes["defaults"]
	var supply := str(sim.mode.get("supply", "full"))
	for i in range(2):
		var f: Fighter = fl[i]
		var lvl := lv_a if f.team == 0 else lv_b
		var cls := a if f.team == 0 else b
		if bracket != "":
			f.unlocked = Brackets.unlocked(bracket)
			f.loadout = Brackets.build_loadout(bracket, defs[cls], supply)
		else:
			f.unlocked = Progression.unlocked_set({"melee": lvl, "ranged": lvl, "magic": lvl})
			f.loadout = Loadout.build(defs[cls], f.unlocked, {"supply": supply})
		sim.spawn(f)
		f.spawn_shield = 0
		var bb := core.bots[f.id] as BotBrain
		var fill_reaction := clampi(int(round(lerpf(3.0, 1.0, bb.skill))), 1, 3)
		bb.set_skill(skill if f.team == 0 or skill_b < 0.0 else skill_b)
		if not exact:
			bb.reaction = fill_reaction
	(fl[0] as Fighter).pos = Vector2i(20, 24)
	(fl[1] as Fighter).pos = Vector2i(27, 24)
	for i in range(3000):
		core.tick()
		if sim.phase == "over" or sim.rules.round_num > 1 or sim.rules.round_over_ticks > 0:
			break
	return [sim.rules.last_round_winner, sim.live_ticks]


## Win rates of every class pair: {a: {b: win fraction for a}}, plus "_overall": {class: fraction}.
## Each pair plays n duels with sides swapped every other duel, so map side can't bias it.
static func matrix(n: int, bracket: String = "", lv: int = 40) -> Dictionary:
	var ids: Array = DB.classes["defaults"].keys()
	var out := {}
	var tot_w := {}
	var tot_n := {}
	for a in ids:
		out[a] = {}
		for b in ids:
			var wins := 0.0
			for i in range(n):
				var swap := i % 2 == 1
				var r := duel(b if swap else a, a if swap else b, lv, lv, i * 7919 + 13, bracket, 0.7, -1.0, true)
				var a_team := 1 if swap else 0
				if int(r[0]) == a_team:
					wins += 1.0
				elif int(r[0]) == -1:
					wins += 0.5
			out[a][b] = wins / n
			if a != b:
				tot_w[a] = float(tot_w.get(a, 0.0)) + wins
				tot_n[a] = int(tot_n.get(a, 0)) + n
	var overall := {}
	for a in ids:
		overall[a] = float(tot_w.get(a, 0.0)) / maxf(1.0, float(tot_n.get(a, 0)))
	out["_overall"] = overall
	return out


## Skill Over Level T5: a full bot team match where team 0 is at level lv_a / skill skill_a and team 1 at lv_b /
## skill_b (every style at that level, default classes picked as for normal bot fill). Returns
## [winner team (0/1/-1), scores, live ticks].
static func team_match(mode: String, map: String, seed: int, lv_a: int, skill_a: float, lv_b: int, skill_b: float) -> Array:
	var core := MatchServerCore.new()
	core.setup({"mode": mode, "map": map, "seed": seed, "pre_ticks": 1, "player": {}})
	var sim := core.sim
	var supply := str(sim.mode.get("supply", "full"))
	var unl_a := Progression.unlocked_set({"melee": lv_a, "ranged": lv_a, "magic": lv_a})
	var unl_b := Progression.unlocked_set({"melee": lv_b, "ranged": lv_b, "magic": lv_b})
	var defs: Dictionary = DB.classes["defaults"]
	var ids: Array = defs.keys()
	var i := 0
	for o in sim.fighters.values():
		var f: Fighter = o
		var a := f.team == 0
		var lv := lv_a if a else lv_b
		f.unlocked = unl_a if a else unl_b
		f.style_levels = {"melee": lv, "ranged": lv, "magic": lv}
		f.combat_level = lv
		# Same class line-up on both sides, so only level and skill differ.
		var cls: String = ids[(i / 2) % ids.size()]
		i += 1
		f.loadout = Loadout.build(defs[cls], f.unlocked, {"supply": supply})
		sim.spawn(f)
		if core.bots.has(f.id):
			(core.bots[f.id] as BotBrain).set_skill(skill_a if a else skill_b)
	var limit := DB.ticks(float(sim.mode.get("time_limit_s", 600))) + 200
	for t in range(limit):
		core.tick()
		if sim.phase == "over":
			break
	return [int(sim.result.get("winner", -1)), sim.scores.duplicate(), sim.live_ticks]
