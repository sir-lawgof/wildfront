class_name MainScreen
extends MenuScreen
## Main menu: the logo, your profile card, one big "Play" button that starts a match straight away (the last
## mode you played, Clan Clash by default), and tiles for everything else. First launch shows a dismissable
## Proving Grounds card instead of a blocking popup, so Play is always one click.


func build() -> void:
	var p := profile()
	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_left = -360
	col.offset_right = 360
	col.offset_top = 24
	col.offset_bottom = -12
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var title := UITheme.label("WILDFRONT", 72, UITheme.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color("1a0e04"))
	col.add_child(title)
	var sub := UITheme.label("Tick-based team PvP", 18, UITheme.CREAM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_constant_override("outline_size", 4)
	sub.add_theme_color_override("font_outline_color", Color.BLACK)
	col.add_child(sub)
	win = UiWindow.make("", 800, 600, "", false, false)
	win.custom_minimum_size = Vector2(800, 0)
	win.title_label.get_parent().get_parent().visible = false   # no title bar on the main menu
	col.add_child(win)
	win.body.add_child(_profile_card(p))
	var news: Array = p.ranked_housekeeping()
	for n in news:
		text(str(n), 15, UITheme.YELLOW)
	var first := not bool(p.data.get("proving_offered", false))
	if first:
		p.data["proving_offered"] = true
		p.data["seen_patch"] = DB.latest_patch()   # a brand-new player doesn't need patch notes
		p.save()
		win.body.add_child(_welcome_card())
	elif str(p.data.get("seen_patch", "")) != DB.latest_patch():
		var pn := UITheme.button("What's new in %s" % DB.latest_patch(), func(): menus.click(); menus.show_patch_notes())
		pn.add_theme_color_override("font_color", UITheme.YELLOW)
		win.body.add_child(pn)
	var mode: Dictionary = DB.modes["modes"].get(str(menus.play_cfg["mode"]), {})
	var play := UITheme.primary("Play  -  %s" % str(mode.get("name", "Clan Clash")), menus.quick_play, "Enter")
	play.custom_minimum_size = Vector2(0, 64)
	play.tooltip_text = "Start a %s match against bots right now.\nChange the mode in \"Game modes\"." % str(mode.get("name", ""))
	win.body.add_child(play)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	win.body.add_child(grid)
	for t in [["mode_clan_clash", "Game modes", menus.show_play], ["mode_training", "Proving Grounds", menus.show_training],
			["classes", "Barracks", func(): menus.show_barracks()], ["lan", "LAN", menus.show_lan],
			["replays", "Replays", menus.show_replays], ["opt_gameplay", "Options", func(): menus.show_options()],
			["patch_notes", "Patch notes", func(): menus.show_patch_notes()], ["quit", "Quit", func(): menus.quit_game.emit()]]:
		var cb: Callable = t[2]
		var b := card(str(t[0]), str(t[1]), "", 190, 56, func(): menus.click(); cb.call())
		grid.add_child(b)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)
	var foot := UITheme.label("An original fan-made prototype. Not affiliated with or endorsed by Jagex or Activision.", 14, Color(0.75, 0.7, 0.6))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_constant_override("outline_size", 3)
	foot.add_theme_color_override("font_outline_color", Color.BLACK)
	col.add_child(foot)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		menus.quick_play()


func back() -> void:
	pass   # the main menu has nowhere to go back to


func _profile_card(p: Profile) -> Control:
	var pc := PanelContainer.new()
	pc.theme_type_variation = "DarkPanel"
	var vb := VBoxContainer.new()
	pc.add_child(vb)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	hb.add_child(UITheme.icon_rect("classes", 26))
	hb.add_child(UITheme.label("%s  -  %s" % [p.data["name"], p.title()], 20, UITheme.YELLOW))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	hb.add_child(UITheme.label("Combat level %d" % p.combat_level(), 18, UITheme.GOLD))
	for s in DB.STYLES:
		var r := HBoxContainer.new()
		vb.add_child(r)
		r.add_child(UITheme.icon_rect(UiStyle.style_icon(s), 20))
		var lv := p.level(s)
		var pr := p.prestige(s)
		var l := UITheme.label("%s %d%s" % [s.capitalize(), lv, ("  ★%d" % pr) if pr > 0 else ""], 16, UiStyle.style_color(s))
		l.custom_minimum_size.x = 120
		r.add_child(l)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(330, 16)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = 1.0
		bar.step = 0.001
		bar.value = Progression.level_progress(p.xp(s))
		bar.show_percentage = false
		bar.add_theme_stylebox_override("fill", UiArt.box("bar_fill", 0, UiStyle.style_color(s)))
		r.add_child(bar)
		var need := "Max level" if lv >= Progression.max_level() else "%d XP to %d" % [Progression.total_xp_for(lv + 1) - p.xp(s), lv + 1]
		r.add_child(UITheme.label("  " + need, 14, UITheme.DIM))
	return pc


func _welcome_card() -> Control:
	var pc := PanelContainer.new()
	pc.theme_type_variation = "ParchmentPanel"
	var vb := VBoxContainer.new()
	pc.add_child(vb)
	var l := UITheme.wrapped("New to tick-based PvP? %s runs short drills on wards, freezes, special attacks, gear switching and eating, then a fair Graduation fight." % str(DB.training["instructor"]["name"]), 15, UITheme.INK)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	vb.add_child(l)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(hb)
	hb.add_child(UITheme.button("Maybe later", func(): pc.queue_free()))
	hb.add_child(UITheme.button("Go to the Proving Grounds", func(): menus.click(); menus.show_training()))
	return pc
