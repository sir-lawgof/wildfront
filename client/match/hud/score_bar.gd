class_name ScoreBar
extends PanelContainer
## Top centre (CoD layer, stone style): team scores with team icons, the match clock and the score limit,
## plus objective status (obelisk icon, owner colour, capture %) on a second row. Only text changes per tick.

var hud: Hud
var line: RichTextLabel
var objs: HBoxContainer
var _obj_labels: Array = []
var _last: String = ""


func setup(p_hud: Hud) -> void:
	hud = p_hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -230
	offset_right = 230
	offset_top = 6
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	add_child(vb)
	line = UITheme.rich("", 22)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(440, 0)
	vb.add_child(line)
	objs = HBoxContainer.new()
	objs.alignment = BoxContainer.ALIGNMENT_CENTER
	objs.add_theme_constant_override("separation", 14)
	objs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(objs)


func refresh(snap: Dictionary) -> void:
	var scores: Array = snap.get("scores", [])
	var secs := int(int(snap.get("time_left", 0)) * RulesInfo.tick_s())
	var clock := "%d:%02d" % [secs / 60, secs % 60]
	var mt := str(snap.get("mode_type", ""))
	var my_team := hud.my_team
	var ally_i := UITheme.img_bb("team_ally", 20)
	var enemy_i := UITheme.img_bb("team_enemy", 20)
	var txt := ""
	if mt == "training":
		txt = "[center]Proving Grounds   [color=#9a8c72]·[/color]   %s[/center]" % clock
	elif hud.ffa:
		var best_id := -1
		var best := -1
		for f in snap.get("fighters", []):
			if str(f.get("npc", "")) == "" and int(f["kills"]) > best:
				best = int(f["kills"])
				best_id = int(f["id"])
		var mine := int(scores[my_team]) if my_team < scores.size() else 0
		txt = "[center]%s You [b]%d[/b]   [color=#9a8c72]·[/color]   %s Leader %s [b]%d[/b]   [color=#9a8c72]·[/color]   %s   [color=#9a8c72]·  to %d[/color][/center]" % [ally_i, mine, UITheme.img_bb("crown", 20), hud.names.get(best_id, "-"), best, clock, int(snap.get("score_limit", 20))]
	elif scores.size() >= 2:
		var them := 1 - my_team
		var a_name := "Blue" if hud.spectating else "You"
		var b_name := "Red" if hud.spectating else "Enemy"
		var tail := ("Round %d" % int(snap.get("round", 1))) if mt == "elimination" else ("to %d" % int(snap.get("score_limit", 0)))
		txt = "[center]%s [color=#%s]%s [b]%d[/b][/color]  [color=#9a8c72]-[/color]  [color=#%s][b]%d[/b] %s[/color] %s   [color=#9a8c72]·[/color]   %s   [color=#9a8c72]·  %s[/color][/center]" % [
			ally_i, hud.color_hex(my_team), a_name, int(scores[my_team]), hud.color_hex(them), int(scores[them]), b_name, enemy_i, clock, tail]
	if txt != _last:
		_last = txt
		line.text = txt
	var ol: Array = snap.get("objectives", [])
	objs.visible = not ol.is_empty()
	while _obj_labels.size() < ol.size():
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 2)
		var ic := UITheme.icon_rect("obelisk", 18)
		hb.add_child(ic)
		var l := UITheme.label("", 16)
		hb.add_child(l)
		objs.add_child(hb)
		_obj_labels.append([ic, l])
	for i in _obj_labels.size():
		var pair: Array = _obj_labels[i]
		(pair[0] as Control).get_parent().visible = i < ol.size()
		if i >= ol.size():
			continue
		var o: Dictionary = ol[i]
		var owner := int(o["owner"])
		var col := Color(0.9, 0.9, 0.9) if owner < 0 else UITheme.team_color(owner, my_team)
		(pair[0] as TextureRect).modulate = col
		var cap := ""
		if int(o["cap_team"]) >= 0:
			cap = " %d%%" % int(100.0 * int(o["progress"]) / 8.0)
		var l: Label = pair[1]
		var who := ""
		if owner >= 0:
			who = (" (Blue)" if owner == 0 else " (Red)") if hud.spectating else (" (ours)" if owner == my_team else " (theirs)")
		l.text = "%s%s%s" % [o["name"], who, cap]
		l.add_theme_color_override("font_color", col)
