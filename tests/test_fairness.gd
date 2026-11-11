extends TestCase
## Skill Over Level (docs/SKILL_OVER_LEVEL.md): a skilled level-1 player must have a real chance against a max-level
## player. T1 is analytic (fast, exact); T2-T4 run a reduced sample of the fairness simulation (rules.json
## fairness.test_sim) with a tolerance for the small sample. The full run is tools/fairness_sim.gd.


func _cfg() -> Dictionary:
	DB.ensure_loaded()
	return DB.rule("fairness", {})


func test_t1_damage_ratio_every_style() -> void:
	var limit := float(_cfg()["targets"]["t1_max_ratio"])
	for cls in Fairness.t1_classes():
		var r := float(Fairness.level_ratio(str(cls), 40, 1)["ratio"])
		check(r <= limit, "T1 %s: level 40 deals %.2fx a level 1's damage per tick (limit %.2fx)" % [cls, r, limit])
		check(r >= 1.0, "T1 %s: levelling still helps (%.2fx)" % [cls, r])


func test_level_one_toolkit() -> void:
	# 3.1: every core PvP tool at level 1.
	var unl := Progression.unlocked_set(Fairness.levels_for(1))
	for id in ["ward_blades", "ward_arrows", "ward_spells", "root", "kelp_roll", "sanctum_brew", "restore_draught",
			"feature:combat_potions", "rebuke", "unbound", "keen_focus_1", "brute_force_1", "stone_skin_1", "sharp_sight_1", "arcane_will_1"]:
		check(unl.has(id), "level 1 has %s" % id)
	check(Progression.unlocked_set(Fairness.levels_for(2)).has("thorn_snare"), "a damaging freeze at Magic 2")
	for cls in ["warrior", "archer"]:
		var lo: Dictionary = Fairness.loadout(cls, 1)["loadout"]
		check(DB.item(str(lo["equipment"]["weapon"])).has("spec"), "level-1 %s weapon has a special" % cls)
	var bm: Dictionary = Fairness.loadout("battlemage", 1)["loadout"]
	check((bm["inventory"] as Array).any(func(e): return e != null and DB.item(str(e["id"])).has("spec")), "level-1 Battlemage carries a spec weapon")


func test_boost_prayers_stack() -> void:
	var active: Array[String] = []
	for p in ["keen_focus_1", "brute_force_1", "stone_skin_1"]:
		RulesInfo.activate_prayer(active, p)
	eq(active.size(), 3, "Keen Focus, Brute Force and Stone Skin stack")
	RulesInfo.activate_prayer(active, "sharp_sight_1")
	check(not active.has("keen_focus_1") and not active.has("brute_force_1") and active.has("stone_skin_1"), "a ranged boost replaces the melee ones, not Stone Skin")
	RulesInfo.activate_prayer(active, "valor")
	eq(active, ["valor"] as Array[String], "Valor replaces every boost")


func test_unique_weapons_are_sidegrades() -> void:
	for st in ["melee", "ranged", "magic"]:
		var ws := Fairness.style_weapons(st)
		var best := 0.0
		for w in ws:
			if not bool(w[1]):
				best = maxf(best, float(w[2]))
		for w in ws:
			if bool(w[1]):
				var d := float(w[2]) / best - 1.0
				check(absf(d) <= 0.105, "%s is %+d%% vs the best tiered %s weapon (limit +-10%%)" % [w[0], int(round(d * 100)), st])


## Reduced-sample win rate of side A over every class pairing (sides swapped every other duel).
func _rate(lv_a: int, sk_a: float, lv_b: int, sk_b: float, n: int) -> float:
	var ids: Array = DB.classes["defaults"].keys()
	var w := 0.0
	var tot := 0
	var pi := 0
	for a in ids:
		for b in ids:
			for i in range(n):
				var seed := i * 7919 + pi * 104729 + 13
				var r: Array
				var at := 0
				if i % 2 == 0:
					r = Balance.duel(str(a), str(b), lv_a, lv_b, seed, "", sk_a, sk_b, true)
				else:
					r = Balance.duel(str(b), str(a), lv_b, lv_a, seed, "", sk_b, sk_a, true)
					at = 1
				w += 1.0 if int(r[0]) == at else (0.5 if int(r[0]) == -1 else 0.0)
				tot += 1
			pi += 1
	return w / maxf(1.0, float(tot))


func test_t2_t3_t4_reduced_sample() -> void:
	var c := _cfg()
	var tg: Dictionary = c["targets"]
	var sk: Dictionary = c["skills"]
	var ts: Dictionary = c["test_sim"]
	var n := int(ts["duels_per_pairing"])
	var tol := float(ts["tolerance"])
	var eq_s := float(sk["equal"])
	var t2 := _rate(1, eq_s, 40, eq_s, n)
	var band: Array = tg["t2_low_win"]
	check(t2 >= float(band[0]) - tol and t2 <= float(band[1]) + tol, "T2: level 1 wins %d%% at equal skill (target %d-%d%%, +-%d sample tolerance)" % [int(round(t2 * 100)), int(round(float(band[0]) * 100)), int(round(float(band[1]) * 100)), int(round(tol * 100))])
	check(1.0 - t2 >= float(tg["t4_min_high_win"]) - tol, "T4: level 40 wins %d%%" % int(round((1.0 - t2) * 100)))
	var t3 := _rate(1, float(sk["t3_low"]), 40, float(sk["t3_high"]), n)
	check(t3 >= float(tg["t3_min_low_win"]) - tol, "T3: skilled level 1 wins %d%% (target >= %d%%)" % [int(round(t3 * 100)), int(round(float(tg["t3_min_low_win"]) * 100))])
	print("    fairness (reduced sample): T2 level 1 wins %d%%, T3 skilled level 1 wins %d%%" % [int(round(t2 * 100)), int(round(t3 * 100))])
