class_name TrainingScreen
extends MenuScreen
## U1 Proving Grounds: drills, exams and the dummy room. The next drill you haven't passed is the primary.


func build() -> void:
	window("Proving Grounds", 1040, 800, "mode_training")
	var ins: Dictionary = DB.training["instructor"]
	text("%s: \"%s\"  Each drill teaches one mechanic. Pass them, then take the Graduation fight." % [ins["name"], ins["desc"]], 15)
	var done: Dictionary = profile().data.get("training", {})
	var next_id := ""
	win.heading("Drills", "mode_training")
	for d in DB.training["drills"]:
		var passed := bool(done.get(str(d["id"]), false))
		if not passed and next_id == "":
			next_id = str(d["id"])
		_row(d, passed, "drill")
	win.heading("Exams", "trophy")
	for e in DB.training["exams"]:
		var passed := bool(done.get(str(e["id"]), false))
		if not passed and next_id == "":
			next_id = str(e["id"])
		_row(e, passed, str(e["label"]))
	win.heading("Practice", "obelisk")
	_row(DB.training["dummy"], false, "practice")
	win.add_secondary("Back", back, "Esc")
	if next_id != "":
		var nm := str(Training.find(next_id).get("def", {}).get("name", "next drill"))
		win.add_primary("Start: %s" % nm, func(): menus.click(); menus.start_match.emit(menus.training_cfg(next_id)))


func _row(d: Dictionary, passed: bool, tag: String) -> void:
	var pc := PanelContainer.new()
	pc.theme_type_variation = "DarkPanel"
	win.body.add_child(pc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	pc.add_child(hb)
	hb.add_child(UITheme.icon_rect("check" if passed else "arrow_right", 22))
	var b := UITheme.button(str(d["name"]), func(): menus.click(); menus.start_match.emit(menus.training_cfg(str(d["id"]))), 230)
	hb.add_child(b)
	var badge_col: Color = {"learning": UiStyle.c("good"), "aspirational": Color("ff8060"), "drill": UITheme.GOLD, "practice": UITheme.CREAM}.get(tag, UITheme.CREAM)
	var badge := UITheme.label(("Passed  " if passed else "") + tag.capitalize(), 14, badge_col)
	badge.custom_minimum_size.x = 150
	hb.add_child(badge)
	var desc := UITheme.wrapped(str(d["desc"]), 14, Color("ffd23f") if passed else UITheme.CREAM)
	hb.add_child(desc)
