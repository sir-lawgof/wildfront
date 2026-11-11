class_name Scoreboard
extends PanelContainer
## Tab scoreboard (CoD layer, stone window): one table per team with K / D / A / damage / objective / combat
## level; you are highlighted in yellow and marked with an arrow. Filled only while it's open.

var hud: Hud
var title: Label
var body: VBoxContainer


func setup(p_hud: Hud) -> void:
	hud = p_hud
	theme_type_variation = "WindowPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -380
	offset_right = 380
	offset_top = -250
	offset_bottom = 250
	var vb := VBoxContainer.new()
	add_child(vb)
	title = UITheme.label("", 24, UITheme.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 2)
	vb.add_child(body)
	visible = false


func fill(snap: Dictionary) -> void:
	title.text = str(DB.modes["modes"].get(str(snap.get("mode", "")), {}).get("name", "Scores"))
	for c in body.get_children():
		c.queue_free()
	var rows := {}
	for f in snap.get("fighters", []):
		if str(f.get("npc", "")) != "":
			continue
		var t := int(f["team"]) if not hud.ffa else 0
		if not rows.has(t):
			rows[t] = []
		rows[t].append(f)
	var order: Array = rows.keys()
	order.sort_custom(func(a, b): return int(a) == hud.my_team and int(b) != hud.my_team)
	var scores: Array = snap.get("scores", [])
	for t in order:
		var list: Array = rows[t]
		list.sort_custom(func(a, b): return int(a["kills"]) * 1000 + int(a["damage"]) > int(b["kills"]) * 1000 + int(b["damage"]))
		if not hud.ffa:
			var hb := HBoxContainer.new()
			var ally := (int(t) == 0) if hud.spectating else (int(t) == hud.my_team)
			hb.add_child(UITheme.icon_rect("team_ally" if ally else "team_enemy", 20))
			hb.add_child(UITheme.label("%s  -  %d" % [hud.team_name(int(t)), int(scores[int(t)]) if int(t) < scores.size() else 0], 18, Color("#" + hud.color_hex(int(t)))))
			body.add_child(hb)
		var g := GridContainer.new()
		g.columns = 8
		g.add_theme_constant_override("h_separation", 18)
		body.add_child(g)
		for h in ["", "Name", "K", "D", "A", "Dmg", "Obj", "CL"]:
			g.add_child(UITheme.label(h, 15, UITheme.GOLD))
		for f in list:
			var me := int(f["id"]) == hud.my_id
			var col := UITheme.YELLOW if me else UITheme.CREAM
			g.add_child(UITheme.label(">" if me else ("" if not bool(f.get("bot", false)) else "bot"), 15, col if me else UITheme.DIM))
			var nm := UITheme.label(str(f["name"]).left(16), 15, col)
			nm.custom_minimum_size.x = 170
			g.add_child(nm)
			for k in ["kills", "deaths", "assists", "damage", "obj", "cl"]:
				g.add_child(UITheme.label(str(int(f[k])), 15, col))
