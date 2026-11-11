class_name BarracksScreen
extends MenuScreen
## Barracks: one window with icon tabs - Classes (create-a-class), Unlocks, Challenges, Prestige, Stats, Meta.

const TABS := [["classes", "classes", "Classes"], ["unlocks", "unlocks", "Unlocks"], ["challenges", "challenges", "Challenges"],
	["prestige", "prestige", "Prestige"], ["stats", "stats", "Stats"], ["meta", "meta", "Meta"]]

var start_tab: int = 0
var tabs: IconTabBar
var list: ScrollList


func build() -> void:
	window("Barracks", 1180, 820, "classes", true, false)
	Tips.show_once(profile(), "screen_barracks", self)
	tabs = IconTabBar.new()
	tabs.tab_size = 44
	for t in TABS:
		tabs.add_tab(str(t[0]), str(t[1]), str(t[2]), "", str(t[2]))
	tabs.tab_selected.connect(_show)
	win.body.add_child(tabs)
	list = ScrollList.new()
	win.body.add_child(list)
	win.add_primary("Done", back, "Esc")
	_show(str(TABS[clampi(start_tab, 0, TABS.size() - 1)][0]))


func _show(id: String) -> void:
	menus.click()
	tabs.select(id)
	list.clear()
	list.scroll_vertical = 0
	match id:
		"classes": _classes()
		"unlocks": _unlocks()
		"challenges": _challenges()
		"prestige": _prestige()
		"stats": _stats()
		"meta": _meta()


func _add(c: Control) -> Control:
	list.list.add_child(c)
	return c


func _classes() -> void:
	var unl := profile().unlocked()
	var sel := str(profile().data.get("selected_class", ""))
	_add(UITheme.wrapped("Default classes upgrade on their own to the best gear you've unlocked. Click \"Use\" to play a class.", 15, UITheme.DIM))
	for c in profile().class_list():
		var lo := Loadout.build(c["def"], unl, {"supply": "full"})
		var pc := PanelContainer.new()
		pc.theme_type_variation = "DarkPanel"
		_add(pc)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		pc.add_child(hb)
		var w := str((lo["equipment"] as Dictionary).get("weapon", ""))
		var ic := UITheme.icon_rect("", 40)
		ic.texture = Icons.item(w) if w != "" else null
		hb.add_child(ic)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)
		vb.add_child(UITheme.label("%s%s" % [c["name"], "   (selected)" if c["key"] == sel else ""], 18, UITheme.YELLOW if c["key"] == sel else UITheme.GOLD))
		if str((c["def"] as Dictionary).get("desc", "")) != "":
			vb.add_child(UITheme.wrapped(str(c["def"]["desc"]), 14))
		vb.add_child(UITheme.wrapped(Menus.loadout_text(lo), 14, UITheme.DIM))
		var key := str(c["key"])
		var use := UITheme.button("Use", func():
			profile().data["selected_class"] = key
			profile().save()
			_show("classes"))
		use.disabled = key == sel
		hb.add_child(use)
		if bool(c["custom"]):
			var idx := int(key.split(":")[1])
			hb.add_child(UITheme.button("Edit", func(): menus.click(); menus.show_class_editor(idx)))
	if not unl.has("feature:create_a_class"):
		_add(UITheme.label("Create-a-class unlocks at combat level 4 (you are %d)." % profile().combat_level(), 18, UITheme.GOLD))
		return
	var slots := Progression.custom_class_slots(profile().combat_level())
	var cc: Array = profile().data["custom_classes"]
	_add(UITheme.label("Create-a-class: %d custom slot(s)" % slots, 20, UITheme.GOLD))
	for i in range(cc.size(), slots):
		var b := UITheme.button("New class in slot %d" % (i + 1), func(): menus.click(); menus.show_class_editor(i))
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_add(b)


func _unlocks() -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	_add(grid)
	var lv := profile().levels()
	lv["combat"] = profile().combat_level()
	for track in ["melee", "ranged", "magic", "combat"]:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 260
		grid.add_child(col)
		var hb := HBoxContainer.new()
		col.add_child(hb)
		hb.add_child(UITheme.icon_rect(UiStyle.style_icon(track), 24))
		hb.add_child(UITheme.label("%s (level %d)" % [track.capitalize(), int(lv[track])], 18, UiStyle.style_color(track)))
		var levels: Array = DB.unlocks[track].keys()
		levels.sort()
		for l in levels:
			var got := int(l) <= int(lv[track])
			var labels: Array = []
			for e in DB.unlocks[track][l]:
				labels.append(Progression.unlock_label(str(e)))
			var r := HBoxContainer.new()
			col.add_child(r)
			r.add_child(UITheme.icon_rect("check" if got else "lock", 14))
			var t := UITheme.wrapped("%2d  %s" % [int(l), ", ".join(labels)], 14, UITheme.CREAM if got else UITheme.DIM)
			r.add_child(t)


func _challenges() -> void:
	var prog: Dictionary = profile().data["challenges"]
	var done: Array = profile().data["completed"]
	for cat in ["shared", "melee", "ranged", "magic"]:
		var hb := HBoxContainer.new()
		_add(hb)
		hb.add_child(UITheme.icon_rect(UiStyle.style_icon("combat" if cat == "shared" else cat), 24))
		hb.add_child(UITheme.label(cat.capitalize() + " challenges", 18, UiStyle.style_color("combat" if cat == "shared" else cat)))
		var g := GridContainer.new()
		g.columns = 5
		g.add_theme_constant_override("h_separation", 14)
		_add(g)
		for c in Challenges.data().get("challenges", []):
			if str(c["cat"]) != cat:
				continue
			var cid := str(c["id"])
			var is_done := done.has(cid)
			var p := mini(int(prog.get(cid, 0)), int(c["target"]))
			g.add_child(UITheme.icon_rect("check" if is_done else "trophy", 18))
			var nm := UITheme.label(str(c["name"]), 15, UITheme.YELLOW if is_done else UITheme.CREAM)
			nm.custom_minimum_size.x = 170
			g.add_child(nm)
			var d := UITheme.label(str(c["desc"]), 14, UITheme.DIM)
			d.custom_minimum_size.x = 520
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			g.add_child(d)
			var bar := ProgressBar.new()
			bar.max_value = maxi(1, int(c["target"]))
			bar.value = int(c["target"]) if is_done else p
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(110, 14)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.tooltip_text = "Done" if is_done else "%d / %d" % [p, int(c["target"])]
			g.add_child(bar)
			var rw := str(c.get("reward", "")).replace("title:", "title ").replace("banner:", "banner ")
			g.add_child(UITheme.label("%d XP %s" % [int(c["xp"]), rw], 14, UITheme.GOLD))
	_add(UITheme.label("Weapon challenges (25 / 75 / 150 kills unlock mods 1 / 2 / 3; Expert steps unlock ornament kits)", 18, UITheme.GOLD))
	for wt in Challenges.weapon_types():
		var steps: Array = []
		for st in Challenges.data().get("weapon_ladder", []):
			var sid := "%s:%s" % [wt, st["id"]]
			steps.append("%s %s" % [st["name"], "done" if done.has(sid) else "%d/%d" % [mini(int(prog.get(sid, 0)), int(st["target"])), int(st["target"])]])
		_add(UITheme.wrapped("%-18s   %s" % [Challenges._type_label(wt), "   ·   ".join(steps)], 14))


func _prestige() -> void:
	_add(UITheme.wrapped("Each style prestiges on its own at level 40: that style resets to 1 and loses its unlocks. You keep challenges, kits, banners, stats and the other two styles. Up to 10 prestiges per style.", 15))
	for s in DB.STYLES:
		var pc := PanelContainer.new()
		pc.theme_type_variation = "DarkPanel"
		_add(pc)
		var hb := HBoxContainer.new()
		pc.add_child(hb)
		hb.add_child(UITheme.icon_rect(UiStyle.style_icon(s), 28))
		var l := UITheme.label("%s: level %d, prestige %d" % [s.capitalize(), profile().level(s), profile().prestige(s)], 18, UiStyle.style_color(s))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(l)
		var b := UITheme.button("Prestige %s" % s.capitalize(), func():
			profile().do_prestige(s)
			menus.sfx.play("level_up")
			_show("prestige"))
		b.disabled = not profile().can_prestige(s)
		b.tooltip_text = "Reach level %d in %s first." % [Progression.max_level(), s.capitalize()] if b.disabled else "Reset %s to level 1 for a prestige star." % s.capitalize()
		hb.add_child(b)
	var all10 := true
	for s in DB.STYLES:
		if profile().prestige(s) < 10:
			all10 = false
	_add(UITheme.label("Max cape: %s" % ("UNLOCKED" if all10 else "reach prestige 10 in all three styles"), 16, UITheme.GOLD))


func _stats() -> void:
	var st: Dictionary = profile().data["stats"]
	var kd := float(st["kills"]) / maxf(1.0, float(st["deaths"]))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 30)
	_add(g)
	for pair in [["Matches", st["matches"]], ["Wins", st["wins"]], ["Kills", st["kills"]], ["Deaths", st["deaths"]], ["Assists", st["assists"]],
			["K/D", "%.2f" % kd], ["Damage", st["damage"]], ["Combat level", profile().combat_level()]]:
		g.add_child(UITheme.label(str(pair[0]), 16, UITheme.GOLD))
		g.add_child(UITheme.label(str(pair[1]) if pair[1] is String else str(int(pair[1])), 18, UITheme.YELLOW))
	_add(UITheme.wrapped("Titles: %s" % (", ".join(profile().data["titles"]) if not (profile().data["titles"] as Array).is_empty() else "none yet"), 16))
	_add(UITheme.wrapped("Banners: %s" % (", ".join(profile().data["banners"]) if not (profile().data["banners"] as Array).is_empty() else "none yet"), 16))


## U9 meta report from this computer's match telemetry.
func _meta() -> void:
	var recs := Telemetry.load_dir(Telemetry.DIR)
	_add(UITheme.wrapped("Win rate, pick rate and average time-to-kill per class and bracket, from the %d matches recorded on this computer (bots included). Turn telemetry on in Options to collect it." % recs.size(), 15))
	var meta := Telemetry.meta(recs)
	if meta.is_empty():
		_add(UITheme.label("No matches recorded yet.", 16, UITheme.GOLD))
	for b in meta:
		var name := Brackets.display_name(str(b)) if Brackets.has(str(b)) else str(DB.modes["playlists"].get(b, {}).get("name", str(b).capitalize()))
		_add(UITheme.label(name, 20, UITheme.GOLD))
		var g := GridContainer.new()
		g.columns = 5
		g.add_theme_constant_override("h_separation", 26)
		_add(g)
		for h in ["Class", "Slots", "Pick", "Win", "TTK (s)"]:
			g.add_child(UITheme.label(h, 15, UITheme.GOLD))
		for cn in meta[b]:
			var c: Dictionary = meta[b][cn]
			for v in [str(cn).left(20), str(int(c["picks"])), "%d%%" % int(round(float(c["pick_rate"]) * 100)), "%d%%" % int(round(float(c["win_rate"]) * 100)), ("%.1f" % float(c["ttk_s"])) if float(c["ttk_s"]) >= 0.0 else "-"]:
				g.add_child(UITheme.label(v, 15))
