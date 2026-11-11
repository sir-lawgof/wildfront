extends TestCase
## UI overhaul logic (docs/UI_OVERHAUL.md section 5): right-click entries per target, tooltip numbers vs the
## shared combat formulas, key rebinding, tab hotkeys, first-time tips, the art atlas and inventory swaps.


func _me_snapshot(sim: Sim, fid: int) -> Dictionary:
	return sim.snapshot(fid)["me"]


# ---------------------------------------------------------------- context menus

func test_context_enemy_player() -> void:
	var sim := make_duel("battlemage", "warrior")
	var me := _me_snapshot(sim, 1)
	var enemy: Dictionary = sim.snapshot(1)["fighters"][1]
	var e := ContextEntries.world(enemy, me, true, "ff4040", 10, Vector2i(5, 5), true)
	check(str(e[0]["text"]).begins_with("Attack"), "enemy: left-click default is Attack")
	eq(e[0]["intent"], {"type": "attack", "target": int(enemy["id"])}, "attack intent")
	eq(str(e[-1]["text"]), "Cancel", "Cancel is last")
	eq(str(e[-2]["text"]), "Walk here", "Walk here before Cancel")
	check(str(e[0]["bb"]).contains("[color=#ffffff]Attack[/color]"), "verb in white")
	check(str(e[0]["bb"]).contains("ff4040"), "name in team colour")
	var casts := e.filter(func(x): return str(x["text"]).begins_with("Cast"))
	for c in casts:
		var sid := str(c["intent"]["spell"])
		check((me["unlocked_spells"] as Array).has(sid), "only unlocked spells offered: " + sid)
		check(str(c["bb"]).contains(ContextEntries.SPELL), "spell names in green")


func test_context_ally_and_ground() -> void:
	var ally := {"id": 7, "name": "Rowena", "cl": 31, "pos": Vector2i(3, 4), "bot": false}
	var e := ContextEntries.world(ally, {}, false, "4aa3ff", 31, Vector2i(1, 1), true)
	check(str(e[0]["text"]).begins_with("Follow"), "ally: Follow first")
	check(e.filter(func(x): return str(x["text"]).begins_with("Attack")).is_empty(), "no Attack on allies")
	eq(e[0]["intent"], {"type": "move", "x": 3, "y": 4}, "follow walks to the ally")
	check(str(e[0]["bb"]).contains("(level-31)"), "combat level shown")
	var g := ContextEntries.world({}, {}, false, "ffffff", 1, Vector2i(2, 9), true)
	eq(g.size(), 2, "ground: Walk here + Cancel")
	eq(g[0]["intent"], {"type": "move", "x": 2, "y": 9}, "walk here intent")
	eq(ContextEntries.world({}, {}, false, "ffffff", 1, Vector2i(-1, -1), false).size(), 1, "off the map: only Cancel")


func test_context_items_prayers_spells() -> void:
	var food := ""
	var weapon := ""
	var armour := ""
	for id in DB.items:
		var it: Dictionary = DB.items[id]
		if food == "" and str(it.get("kind", "")) == "food":
			food = str(id)
		if weapon == "" and str(it.get("slot", "")) == "weapon":
			weapon = str(id)
		if armour == "" and str(it.get("slot", "")) == "body":
			armour = str(id)
	var f := ContextEntries.item(3, food)
	check(str(f[0]["text"]).begins_with("Eat"), "food: Eat first")
	eq(f[0]["intent"], {"type": "use", "slot": 3, "id": food}, "eat intent")
	check(str(f[0]["bb"]).contains(ContextEntries.ITEM), "item names in orange")
	eq(str(f[-1]["text"]), "Cancel", "Cancel last")
	check(str(ContextEntries.item(0, weapon)[0]["text"]).begins_with("Wield"), "weapon: Wield")
	check(str(ContextEntries.item(0, armour)[0]["text"]).begins_with("Wear"), "armour: Wear")
	check(str(ContextEntries.equipment("body", armour)[0]["text"]).begins_with("Remove"), "equipment: Remove")
	var locked := ContextEntries.prayer("valor", false, false, false)
	check(locked.filter(func(x): return str(x["text"]).begins_with("Activate")).is_empty(), "locked prayer can't be activated")
	var on := ContextEntries.prayer("ward_blades", true, true, false)
	check(str(on[0]["text"]).begins_with("Deactivate"), "active prayer: Deactivate first")
	check(str(on[1]["text"]).begins_with("Add to quick prayers"), "quick-prayer entry")
	check(str(ContextEntries.prayer("ward_blades", false, true, true)[1]["text"]).begins_with("Remove from quick"), "quick-prayer removal")
	var staff := ContextEntries.spell("ember_dart", true, true, false)
	check(str(staff[0]["text"]).begins_with("Autocast"), "with a staff: Autocast first")
	eq(staff[0]["intent"], {"type": "spell", "spell": "ember_dart"}, "autocast intent")
	var no_staff := ContextEntries.spell("ember_dart", true, false, false)
	eq(str(no_staff[0]["action"]), "target_spell", "without a staff: cast on a target")


# ---------------------------------------------------------------- tooltip numbers

func test_tooltips_match_combat_formulas() -> void:
	var sim := make_duel("battlemage", "archer")
	for fid in [1, 2]:
		var f := sim.get_fighter(fid)
		var pr: Array[String] = []
		pr.append("arcane_will_1" if fid == 1 else "sharp_sight_1")
		f.active_prayers = pr
		var me := _me_snapshot(sim, fid)
		var nums := RulesInfo.style_numbers(me)
		for s in ["melee", "ranged", "magic"]:
			eq(int(nums[s]["accuracy"]), Combat.attack_roll(f, s), "%d %s accuracy" % [fid, s])
			eq(int(nums[s]["defence"]), Combat.defence_roll(f, s), "%d %s defence" % [fid, s])
		var style := f.attack_style()
		var shown := int(nums[style]["max_hit"]) if style != "magic" else RulesInfo.spell_max_hit(f.current_spell(), float(f.bonuses["dmg_magic"]))
		eq(shown, int(me["max_hit"]), "%d max hit shown = server max hit" % fid)
	for sid in DB.spell_order:
		var f := sim.get_fighter(1)
		eq(RulesInfo.spell_max_hit(sid, float(f.bonuses["dmg_magic"])), Combat.fighter_max_hit(f, "magic", sid), "spell max hit " + sid)


func test_prayer_drain_tooltip_matches_sim() -> void:
	var sim := make_duel()
	var f := sim.get_fighter(1)
	f.active_prayers = ["ward_blades", "keen_focus_1"] as Array[String]
	f.prayer_drain_counter = 0.0
	var before := f.prayer_points
	var ticks := 200
	for i in ticks:
		sim._process_prayers(f)
	var per_point := RulesInfo.seconds_per_point(["ward_blades", "keen_focus_1"], int(f.bonuses["prayer"]))
	var expected := int(floor(ticks * RulesInfo.tick_s() / per_point + 1e-6))
	eq(before - f.prayer_points, expected, "points drained over %d ticks" % ticks)
	var lines := RulesInfo.prayer_lines("ward_blades", int(f.bonuses["prayer"]))
	check(str(lines[0]).contains("%d%%" % int(round(DB.protect_reduction * 100))), "ward reduction from data")
	var drain_line: Array = lines.filter(func(l): return str(l).begins_with("Drain"))
	check(not drain_line.is_empty() and str(drain_line[0]).contains("%.1f" % RulesInfo.seconds_per_point(["ward_blades"], int(f.bonuses["prayer"]))), "drain line uses the shared rate")


# ---------------------------------------------------------------- keys and tabs

func test_rebind_key() -> void:
	var k := Keybinds.new()
	k.load_dict({})
	eq(k.key("ward_melee"), KEY_1, "default")
	eq(k.action_for(KEY_F3), "tab_prayer", "F3 is the prayer tab")
	var swapped := k.rebind("ward_melee", KEY_F3)
	eq(k.key("ward_melee"), KEY_F3, "rebound")
	eq(swapped, "tab_prayer", "the old owner is reported")
	eq(k.key("tab_prayer"), KEY_1, "the old owner gets the freed key")
	eq(k.action_for(KEY_F3), "ward_melee", "lookup follows the new key")
	var k2 := Keybinds.new()
	k2.load_dict(k.to_dict())
	eq(k2.key("ward_melee"), KEY_F3, "survives a save / load")
	k2.reset()
	eq(k2.key("ward_melee"), KEY_1, "reset to default")
	var seen := {}
	for a in Keybinds.ACTIONS:
		check(not seen.has(int(a[2])), "default keys are unique: " + str(a[0]))
		seen[int(a[2])] = true


func test_tab_hotkeys_open_right_tab() -> void:
	var k := Keybinds.new()
	k.load_dict({})
	var expected := {KEY_F1: "inventory", KEY_F2: "equipment", KEY_F3: "prayer", KEY_F4: "magic", KEY_F5: "combat"}
	for key in expected:
		eq(SidePanel.tab_for_action(k.action_for(key)), expected[key], "F-key %d" % key)
	for row in [SidePanel.TOP, SidePanel.BOTTOM]:
		for t in row:
			if str(t[0]) == "leave":
				continue
			var action := SidePanel.action_for_tab(str(t[0]))
			eq(SidePanel.tab_for_action(k.action_for(k.key(action))), str(t[0]), "hotkey for tab " + str(t[0]))
	eq(SidePanel.tab_for_action("ward_melee"), "", "non-tab actions open nothing")


# ---------------------------------------------------------------- tips

func test_first_time_tips_show_once() -> void:
	var data := {"settings": {}}
	check(Tips.should_show(data, "tab_prayer"), "shows the first time")
	Tips.mark(data, "tab_prayer")
	check(not Tips.should_show(data, "tab_prayer"), "never again")
	check(Tips.should_show(data, "tab_magic"), "other tips unaffected")
	check(not Tips.should_show(data, "no_such_tip"), "unknown ids never show")
	data["settings"]["tips_off"] = true
	check(not Tips.should_show(data, "tab_magic"), "tips can be turned off")


# ---------------------------------------------------------------- art pipeline

func test_ui_art_atlas_loads() -> void:
	UiArt.reload()
	var a := UiArt.atlas()
	for group in ["frames", "icons", "sprites"]:
		check(not (a.get(group, {}) as Dictionary).is_empty(), "atlas has " + group)
		for name in a[group]:
			var t := UiArt.tex(str(name))
			check(t != null, "loads " + str(name))
			if t != null:
				eq(Vector2i(t.get_size()), Vector2i(int(a[group][name]["size"][0]), int(a[group][name]["size"][1])), "size of " + str(name))
	for pid in DB.prayer_order:
		check(UiArt.has("prayer_" + pid), "prayer icon " + pid)
	for sid in DB.spell_order:
		check(UiArt.has("spell_" + sid), "spell icon " + sid)
	for name in ["window", "panel", "button", "button_primary", "slot", "tooltip", "tab", "tab_selected"]:
		check((a["frames"][name] as Dictionary).has("margins"), "9-slice margins for " + name)


func test_inventory_swap_intent() -> void:
	var sim := make_duel()
	var f := sim.get_fighter(1)
	var a: Variant = f.inventory[0]
	var b: Variant = f.inventory[5]
	sim.queue_intent(1, {"type": "swap", "from": 0, "to": 5})
	sim.step()
	eq(f.inventory[0], b, "slot 0 now holds slot 5's item")
	eq(f.inventory[5], a, "slot 5 now holds slot 0's item")
	sim.queue_intent(1, {"type": "swap", "from": 0, "to": 99})
	sim.step()
	eq(f.inventory[0], b, "out-of-range swaps are ignored")
