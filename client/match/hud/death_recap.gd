class_name DeathRecap
extends PanelContainer
## U6 death recap, restyled (UI5): every hit of your last life in a table (when, who, style icon, weapon,
## damage, your ward). A wrong ward is red AND marked "wrong", so it doesn't rely on colour.

var hud: Hud
var head: RichTextLabel
var grid: GridContainer
var foot: RichTextLabel
var _tick: int = -1


func setup(p_hud: Hud) -> void:
	hud = p_hud
	theme_type_variation = "DarkPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.40
	offset_left = -340
	offset_right = 340
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	var vb := VBoxContainer.new()
	add_child(vb)
	head = UITheme.rich("", 18)
	vb.add_child(head)
	grid = GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 14)
	vb.add_child(grid)
	foot = UITheme.rich("", 15)
	vb.add_child(foot)
	visible = false


func show_recap(r: Dictionary) -> void:
	if r.is_empty() or (r.get("hits", []) as Array).is_empty():
		visible = false
		_tick = -1
		return
	visible = true
	if int(r.get("tick", -1)) == _tick:
		return
	_tick = int(r.get("tick", -1))
	head.text = "[b][color=#ff981f]Death recap[/color][/b]" + (("  -  killed by [b]%s[/b]" % str(r["killer"])) if str(r.get("killer", "")) != "" else "")
	for c in grid.get_children():
		c.queue_free()
	for h in ["When", "From", "", "Weapon", "Dmg", "Your ward"]:
		grid.add_child(UITheme.label(h, 15, UITheme.GOLD))
	for h in r["hits"]:
		var style := str(h["style"])
		grid.add_child(UITheme.label("%.1fs" % (-float(h["ago"]) * RulesInfo.tick_s()), 15, UITheme.DIM))
		grid.add_child(UITheme.label((str(h["name"]) + (" [BOT]" if bool(h.get("bot", false)) else "")).left(18), 15))
		grid.add_child(UITheme.icon_rect(UiStyle.style_icon(style) if DB.STYLES.has(style) else "skull", 18))
		grid.add_child(UITheme.label(str(h["weapon"]).left(22), 15, UiStyle.style_color(style) if DB.STYLES.has(style) else UITheme.CREAM))
		grid.add_child(UITheme.label("miss" if bool(h["splash"]) else str(int(h["dmg"])), 15, UITheme.YELLOW))
		var ward := str(h["ward"])
		var wtxt := "-"
		if DB.STYLES.has(style):
			wtxt = ward.capitalize() if ward != "" else "none"
		var wrong := bool(h["wrong_ward"])
		grid.add_child(UITheme.label(wtxt + ("  (wrong)" if wrong else ""), 15, UiStyle.c("bad") if wrong else UiStyle.c("good")))
	var t := ""
	var eats: Array = r.get("eats", [])
	if not eats.is_empty():
		var parts: Array = []
		for e in eats:
			parts.append("%s %.1fs%s" % [str(e["name"]), -float(e["ago"]) * RulesInfo.tick_s(), (" (%d wasted)" % int(e["wasted"])) if int(e["wasted"]) > 0 else ""])
		t += "Ate: %s\n" % ", ".join(parts)
	if int(r.get("wrong_wards", 0)) > 0:
		t += "[color=#ff8060]%d hit%s landed while you prayed the wrong ward.[/color]" % [int(r["wrong_wards"]), "" if int(r["wrong_wards"]) == 1 else "s"]
	# Skill Over Level: losing to a much lower level is about how the fight went, so say how.
	var kcl := int(r.get("killer_cl", 0))
	var mcl := int(r.get("my_cl", 0))
	if kcl > 0 and Progression.is_upset(kcl, mcl):
		head.text += "  [color=#ffd23f](lvl %d beat your lvl %d)[/color]" % [kcl, mcl]
		var why: Array = []
		if int(r.get("wrong_wards", 0)) > 0:
			why.append("%d wrong-ward hit%s" % [int(r["wrong_wards"]), "" if int(r["wrong_wards"]) == 1 else "s"])
		if int(r.get("wasted_heal", 0)) > 0:
			why.append("%d healing wasted" % int(r["wasted_heal"]))
		if int(r.get("food_left", 0)) > 0:
			why.append("%d food left uneaten" % int(r["food_left"]))
		if int(r.get("spec_left", 0)) >= 50:
			why.append("%d%% special energy unused" % int(r["spec_left"]))
		if not why.is_empty():
			t += "
[color=#ffd23f]How it went:[/color] " + ", ".join(why) + ". Levels give more options; the fight is won by timing."
	foot.text = t
