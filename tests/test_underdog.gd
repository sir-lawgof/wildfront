extends TestCase
## Skill Over Level S5 (docs/SKILL_OVER_LEVEL.md 3.6): underdog rewards. XP, challenges and recognition only;
## nothing here may change combat.


func test_underdog_bonus_rate_and_cap() -> void:
	DB.ensure_loaded()
	near(Progression.underdog_bonus(10, 10), 0.0, 1e-6, "same level")
	near(Progression.underdog_bonus(10, 14), 0.0, 1e-6, "4 levels: no bonus")
	near(Progression.underdog_bonus(10, 15), 0.1, 1e-6, "5 levels: +10%")
	near(Progression.underdog_bonus(6, 38), 0.6, 1e-6, "32 levels: +60%")
	near(Progression.underdog_bonus(1, 40), 0.7, 1e-6, "39 levels: +70%")
	near(Progression.underdog_bonus(40, 1), 0.0, 1e-6, "beating a lower level: no bonus")
	var x: Dictionary = DB.levels["xp"]
	var cap := float(x["underdog_cap"])
	x["underdog_per_5_levels"] = 0.5
	near(Progression.underdog_bonus(1, 40), cap, 1e-6, "capped")
	x["underdog_per_5_levels"] = 0.10
	check(Progression.is_upset(6, 38) and not Progression.is_upset(6, 15), "upset needs a 10-level gap")


func _kill(sim: Sim, killer_cl: int, victim_cl: int) -> Array:
	var a: Fighter = sim.fighters[1]
	var b: Fighter = sim.fighters[2]
	a.combat_level = killer_cl
	b.combat_level = victim_cl
	var hp_a := a.hp
	sim.events.clear()
	sim.deal_damage(b, 999, a.id, "melee", {})
	sim._process_deaths()
	eq(a.hp, hp_a, "underdog rewards never touch combat")
	return sim.events.filter(func(e): return str(e.get("type", "")) == "kill")


func test_kill_pays_underdog_xp_and_flags_upset() -> void:
	var sim := make_duel()
	var kills := _kill(sim, 6, 38)
	eq(kills.size(), 1, "one kill event")
	var e: Dictionary = kills[0]
	eq(int(e["killer_cl"]), 6, "killer level in the event")
	eq(int(e["victim_cl"]), 38, "victim level in the event")
	check(bool(e["upset"]), "upset flagged")
	eq(int(e["underdog_xp"]), 60, "+60% of 100 kill XP")
	var a: Fighter = sim.fighters[1]
	var xp := Progression.match_xp(a, false, 0, "melee")
	check((xp["lines"] as Array).any(func(l): return str(l["label"]).begins_with("Underdog kills") and int(l["amount"]) == 60), "XP summary line")
	var ev: Dictionary = a.challenge_events.filter(func(c): return str(c.get("type", "")) == "kill")[0]
	eq(int(ev["level_gap"]), 32, "challenge kill event carries the level gap")
	var sim2 := make_duel()
	var e2: Dictionary = _kill(sim2, 20, 22)[0]
	check(not bool(e2["upset"]) and int(e2["underdog_xp"]) == 0, "small gap: no upset, no bonus")


func test_upset_recap_shows_levels() -> void:
	var sim := make_duel()
	var a: Fighter = sim.fighters[1]
	var b: Fighter = sim.fighters[2]
	a.combat_level = 4
	b.combat_level = 35
	b.spawn_shield = 0
	sim.make_attack(a, b, "melee", {"fixed_damage": 30, "force_hit": true})
	sim.tick += 1
	sim._land_hits()
	sim.deal_damage(b, 999, a.id, "melee", {})
	sim._process_deaths()
	var r: Dictionary = b.last_recap
	eq(int(r.get("killer_cl", 0)), 4, "recap knows the killer's level")
	eq(int(r.get("my_cl", 0)), 35, "recap knows your level")
	check(r.has("spec_left") and r.has("food_left"), "recap has the how-you-lost numbers")


func test_new_challenges() -> void:
	DB.ensure_loaded()
	var progress := {}
	var done: Array = []
	var giant := {"type": "kill", "style": "melee", "level_gap": 24}
	var small := {"type": "kill", "style": "melee", "level_gap": 12}
	var ev: Array = []
	for i in range(25):
		ev.append(giant)
	ev.append(small)
	var r := Challenges.process(ev, progress, done, {"won": false, "kills": 26, "deaths": 3, "mode": "clan_clash", "cl": 15, "level_gap": 24})
	eq(int(progress["giant_slayer"]), 25, "only 20+ gaps count")
	check(done.has("giant_slayer"), "Giant Slayer done at 25")
	check(not done.has("david"), "David needs a Duel win")
	Challenges.process([], progress, done, {"won": true, "kills": 3, "deaths": 1, "mode": "duel", "cl": 5, "level_gap": 29})
	check(not done.has("david"), "29 levels isn't enough")
	Challenges.process([], progress, done, {"won": true, "kills": 3, "deaths": 1, "mode": "duel", "cl": 5, "level_gap": 31})
	check(done.has("david"), "David: Duel win vs 30+ above")
	Challenges.process([], progress, done, {"won": true, "kills": 12, "deaths": 4, "mode": "clan_clash", "cl": 11, "level_gap": 0})
	check(not done.has("untouchable_rookie"), "combat level 11 is too high")
	Challenges.process([], progress, done, {"won": true, "kills": 9, "deaths": 4, "mode": "clan_clash", "cl": 8, "level_gap": 0})
	check(not done.has("untouchable_rookie"), "needs 10 kills")
	Challenges.process([], progress, done, {"won": true, "kills": 10, "deaths": 4, "mode": "clan_clash", "cl": 8, "level_gap": 0})
	check(done.has("untouchable_rookie"), "Untouchable Rookie")
	check(r["completed"].size() >= 1, "completion reported")
