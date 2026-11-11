class_name ResultsScreen
extends MenuScreen
## End of match (GDD 10, UI6): the result, a level-up banner for each style that levelled (with its new
## unlocks), XP per style, challenge progress, the fight report and the scoreboard. One clear "Queue again".

var summary: Dictionary = {}
var applied: Dictionary = {}


func back() -> void:
	menus.click()
	menus.show_main()


func build() -> void:
	if summary.has("training"):
		_training()
		return
	var won := bool(summary.get("won", false))
	var res := "VICTORY" if won else ("FORFEIT" if summary.get("forfeit", false) else ("DRAW" if int(summary.get("winner", -1)) < 0 and not bool(summary.get("ffa", false)) else "DEFEAT"))
	window(res, 1200, 840, "trophy" if won else "skull")
	win.title_label.add_theme_color_override("font_color", UITheme.YELLOW if won else UiStyle.c("bad"))
	text("%s on %s%s" % [summary.get("mode_name", ""), summary.get("map", ""), ("  (%s)" % Brackets.display_name(str(summary["bracket"]))) if str(summary.get("bracket", "")) != "" else ""], 17, UITheme.CREAM)
	# Level-up banners first: the moment the player cares about most.
	for up in applied.get("level_ups", []):
		var s := str(up["style"])
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UiArt.box("banner", 4))
		pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		pc.add_child(hb)
		hb.add_child(UITheme.icon_rect(UiStyle.style_icon(s), 30))
		var t := UITheme.label("  %s level %d!  " % [s.capitalize(), int(up["to"])], 26, Color("fff0c0"))
		t.add_theme_constant_override("outline_size", 5)
		t.add_theme_color_override("font_outline_color", Color(0.15, 0.02, 0))
		hb.add_child(t)
		win.body.add_child(pc)
		if not (up["unlocks"] as Array).is_empty():
			var u := text("New: " + ", ".join(up["unlocks"]), 15, UITheme.YELLOW)
			u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not (applied.get("level_ups", []) as Array).is_empty():
		menus.sfx.play("level_up")
	var cols := row(null, 24)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 560
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	# XP per style with a bar towards the next level.
	left.add_child(UITheme.label("XP earned", 20, UITheme.GOLD))
	var tot: Dictionary = applied.get("total", {})
	for s in DB.STYLES:
		var hb := HBoxContainer.new()
		left.add_child(hb)
		hb.add_child(UITheme.icon_rect(UiStyle.style_icon(s), 22))
		var l := UITheme.label("%s  +%d" % [s.capitalize(), int(tot.get(s, 0))], 17, UiStyle.style_color(s))
		l.custom_minimum_size.x = 170
		hb.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.001
		bar.value = Progression.level_progress(profile().xp(s))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(220, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("fill", UiArt.box("bar_fill", 0, UiStyle.style_color(s)))
		hb.add_child(bar)
		hb.add_child(UITheme.label("  level %d" % profile().level(s), 15, UITheme.DIM))
	var x: Dictionary = summary.get("xp", {})
	var lines := ""
	for line in x.get("lines", []):
		lines += "%s  [color=#%s]+%d[/color]\n" % [line["label"], UiStyle.hex(str(line["style"])), int(line["amount"])]
	left.add_child(UITheme.rich(lines, 14))
	var ch: Dictionary = applied.get("challenges", {})
	if not (ch.get("completed", []) as Array).is_empty():
		left.add_child(UITheme.label("Challenges completed", 18, UITheme.GOLD))
		for c in ch.get("completed", []):
			var hb := HBoxContainer.new()
			left.add_child(hb)
			hb.add_child(UITheme.icon_rect("trophy", 20))
			hb.add_child(UITheme.label("%s  +%d XP %s" % [c["name"], int(c["xp"]), ("(" + str(c["reward"]) + ")") if str(c["reward"]) != "" else ""], 15, UITheme.YELLOW))
	var rk: Dictionary = applied.get("ranked", {})
	if not rk.is_empty():
		var mid := Ranked.mid_reward()
		var rt := "[b][color=#ff981f]Ranked[/color][/b]  %s%s   +%d points (%d)%s\n" % [str(rk["after"]),
			("  (%+.0f)" % float(rk["delta"])) if bool(rk["placed"]) else "", int(rk["points"]), int(rk["total_points"]),
			"" if int(rk["total_points"]) >= int(mid.get("points", 0)) else ("  -  %d to %s" % [int(mid["points"]) - int(rk["total_points"]), str(mid["name"])])]
		if float(rk["mult"]) < 1.0:
			rt += "[color=#ff8060]Repeat opponent: this match counted %d%%.[/color]\n" % int(float(rk["mult"]) * 100)
		for g in rk["rewards"]:
			rt += "[color=#ffd23f]Unlocked %s[/color]\n" % str(g)
		left.add_child(UITheme.rich(rt, 15))
	left.add_child(UITheme.rich(Menus.fight_report_text(summary.get("fight_report", {})), 14))
	_scoreboard(right)
	if summary.has("lab"):
		win.body.add_child(_lab_vote_row())
	if Profile.playtest_build():
		win.body.add_child(_feedback_row(str(summary.get("telemetry_path", ""))))
	win.add_secondary("Main menu", back, "Esc")
	win.add_secondary("Change mode", func(): menus.click(); menus.show_play())
	win.add_primary("Queue again", func(): menus.click(); menus.start_match.emit(menus.match_cfg()), "Enter")


func _unhandled_key_input(event: InputEvent) -> void:
	if summary.has("training"):
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		menus.start_match.emit(menus.match_cfg())


func _scoreboard(parent: Control) -> void:
	parent.add_child(UITheme.label("Scoreboard", 20, UITheme.GOLD))
	var rows: Array = summary.get("rows", [])
	var my_team := int(summary.get("my_team", 0))
	var ffa := bool(summary.get("ffa", false))
	rows.sort_custom(func(a, b):
		if not ffa and int(a["team"]) != int(b["team"]):
			return int(a["team"]) == my_team
		return int(a["kills"]) * 1000 + int(a["damage"]) > int(b["kills"]) * 1000 + int(b["damage"]))
	var last_team := -99
	var g: GridContainer = null
	for r in rows:
		if g == null or (not ffa and int(r["team"]) != last_team):
			last_team = int(r["team"])
			if not ffa:
				var hb := HBoxContainer.new()
				parent.add_child(hb)
				hb.add_child(UITheme.icon_rect("team_ally" if last_team == my_team else "team_enemy", 20))
				hb.add_child(UITheme.label("%s - %d" % ["Your team" if last_team == my_team else "Enemy team", int(summary["scores"][last_team])], 17, UITheme.team_color(last_team, my_team)))
			g = GridContainer.new()
			g.columns = 6
			g.add_theme_constant_override("h_separation", 16)
			parent.add_child(g)
			for h in ["Name", "K", "D", "A", "Dmg", "Obj"]:
				g.add_child(UITheme.label(h, 15, UITheme.GOLD))
		var me := int(r["id"]) == int(summary.get("my_id", -1))
		var col := UITheme.YELLOW if me else UITheme.CREAM
		var nm := UITheme.label(("> " if me else "") + str(r["name"]).left(14), 15, col)
		nm.custom_minimum_size.x = 150
		g.add_child(nm)
		for k in ["kills", "deaths", "assists", "damage", "obj"]:
			g.add_child(UITheme.label(str(int(r[k])), 15, col))


func _training() -> void:
	var tr: Dictionary = summary.get("training", {})
	var passed := bool(tr.get("passed", false))
	window(str(tr.get("name", "Proving Grounds")), 900, 560, "mode_training")
	var head := UITheme.label("PASSED" if passed else "NOT YET", 40, UITheme.YELLOW if passed else UiStyle.c("bad"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win.body.add_child(head)
	if str(tr.get("label", "")) != "":
		var lab := text("(%s challenge)" % str(tr["label"]), 16)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var note := text(str(tr.get("note", "")), 18)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tot: Dictionary = applied.get("total", {})
	if int(tot.get("melee", 0)) + int(tot.get("ranged", 0)) + int(tot.get("magic", 0)) > 0:
		text("First pass reward: +%d melee, +%d ranged, +%d magic XP" % [int(tot["melee"]), int(tot["ranged"]), int(tot["magic"])], 16, UITheme.GOLD)
	for r in applied.get("training_rewards", []):
		text("Unlocked: %s" % str(r), 16, UITheme.YELLOW)
	if str(tr.get("kind", "")) == "exam":
		win.body.add_child(UITheme.rich(Menus.fight_report_text(summary.get("fight_report", {})), 15))
	win.add_secondary("Main menu", back, "Esc")
	win.add_secondary("Proving Grounds", func(): menus.click(); menus.show_training())
	if passed:
		win.add_primary("Next drill", func(): menus.click(); menus.show_training())
	else:
		win.add_primary("Try again", func(): menus.click(); menus.start_match.emit(menus.training_cfg(str(tr.get("id", "")))))


## U7: one-tap Lab vote after a Lab match. Stored in the profile (shown next week) and in telemetry.
func _lab_vote_row() -> Control:
	var lab: Dictionary = summary["lab"]
	var r := HBoxContainer.new()
	r.add_child(UITheme.label("The Lab: %s. Keep it, change it or drop it?  " % str(lab.get("name", "")), 16, Color("8fc7ff")))
	var done := UITheme.label("", 15, UITheme.GOLD)
	var buttons: Array = []
	for v in ["keep", "change", "drop"]:
		var b := UITheme.button(v.capitalize(), func():
			var votes: Dictionary = profile().data.get("lab_votes", {})
			var wk := str(int(lab.get("week", 0)))
			if not votes.has(wk):
				votes[wk] = {"mutator": str(lab.get("mutator", "")), "keep": 0, "change": 0, "drop": 0}
			votes[wk][v] = int(votes[wk].get(v, 0)) + 1
			profile().data["lab_votes"] = votes
			profile().save()
			var lab_rec: Dictionary = lab.duplicate()
			lab_rec["vote"] = v
			Telemetry.amend(str(summary.get("telemetry_path", "")), {"lab": lab_rec})
			for bb in buttons:
				(bb as Button).disabled = true
			done.text = "  Vote recorded: %s. Results show on the Play screen next week." % v)
		buttons.append(b)
		r.add_child(b)
	r.add_child(done)
	return r


## Playtest feedback (U11): 1-5 rating plus free text, saved into this match's telemetry record.
func _feedback_row(path: String) -> Control:
	var r := HBoxContainer.new()
	r.add_child(UITheme.label("Playtest feedback  ", 15, UITheme.GOLD))
	var rating := OptionButton.new()
	for i in range(1, 6):
		rating.add_item("%d / 5" % i, i)
	rating.select(2)
	r.add_child(rating)
	var t := LineEdit.new()
	t.placeholder_text = "What felt good or bad this match?"
	t.custom_minimum_size.x = 500
	t.max_length = 300
	r.add_child(t)
	var done := UITheme.label("", 15, UITheme.GOLD)
	r.add_child(UITheme.button("Send", func():
		Telemetry.amend(path, {"feedback": {"rating": rating.get_selected_id(), "text": t.text.strip_edges()}})
		done.text = "  Thanks!" if path != "" else "  Saved nowhere: telemetry is off."))
	r.add_child(done)
	return r
