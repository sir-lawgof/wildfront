class_name PlayScreen
extends MenuScreen
## Play: big mode cards, this week's featured bracket and Lab mutator, map and class, and one Play button.
## Playlist, bot difficulty, matchmaking and private-match rules live under "Advanced".

var map_opt: OptionButton
var map_thumb: TextureRect   ## top-down picture of the selected map (assets/ui/maps/<id>.png, from map_shots)
var class_desc: Label
var desc: Label
var cards: Dictionary = {}
var play_btn: Button
var adv_box: VBoxContainer


func build() -> void:
	window("Game modes", 1120, 800, "mode_clan_clash")
	Tips.show_once(profile(), "screen_play", self)
	var feat := Brackets.featured()
	var mut := Mutators.current()
	var news := row()
	if feat != "":
		var days := int(ceil(Brackets.seconds_to_rotation() / 86400.0))
		var fb := PanelContainer.new()
		fb.theme_type_variation = "DarkPanel"
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fh := HBoxContainer.new()
		fb.add_child(fh)
		fh.add_child(UITheme.icon_rect("ranked", 24))
		fh.add_child(UITheme.wrapped("Featured bracket: %s  (ranked uses it; changes in %d day%s)" % [Brackets.display_name(feat), days, "" if days == 1 else "s"], 15, UITheme.YELLOW))
		news.add_child(fb)
	if mut != "":
		var md := Mutators.get_def(mut)
		var lb := PanelContainer.new()
		lb.theme_type_variation = "DarkPanel"
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lh := HBoxContainer.new()
		lb.add_child(lh)
		lh.add_child(UITheme.icon_rect("meta", 24))
		lh.add_child(UITheme.wrapped("The Lab this week: %s - %s" % [str(md["name"]), str(md["desc"])], 15, Color("8fc7ff")))
		news.add_child(lb)
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	win.body.add_child(grid)
	for mk in DB.modes["modes"]:
		var m: Dictionary = DB.modes["modes"][mk]
		if bool(m.get("hidden", false)):
			continue
		var team_txt := "%dv%d" % [int(m["team_size"]), int(m["team_size"])] if int(m.get("teams", 2)) > 0 else "%d players" % int(m["team_size"])
		var short := str(m["desc"]).split(".")[0] + "."
		var icon := "mode_" + str(mk) if UiArt.has("mode_" + str(mk)) else "mode_clan_clash"
		var b := card(icon, "%s  (%s)" % [m["name"], team_txt], short, 345, 92, _select.bind(str(mk)), str(mk) == str(menus.play_cfg["mode"]))
		b.tooltip_text = str(m["desc"])
		grid.add_child(b)
		cards[mk] = b
	desc = text("", 15)
	var settings := row(null, 30)
	var left := VBoxContainer.new()
	settings.add_child(left)
	map_opt = option(left, "Map", [], "", 360)
	map_opt.item_selected.connect(func(i):
		menus.play_cfg["map"] = str(map_opt.get_item_metadata(i))
		menus.save_play_cfg()
		_show_thumb())
	map_thumb = TextureRect.new()
	map_thumb.custom_minimum_size = Vector2(150, 150)
	map_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_thumb.tooltip_text = "Top-down view of the map"
	settings.add_child(map_thumb)
	var classes := profile().class_list()
	var citems: Array = []
	for c in classes:
		citems.append([c["key"], c["name"]])
	var co := option(left, "Class", citems, str(profile().data["selected_class"]), 360)
	co.item_selected.connect(func(_i):
		profile().data["selected_class"] = val(co)
		profile().save()
		_show_class())
	var edit := UITheme.button("Edit classes in the Barracks", func(): menus.click(); menus.show_barracks(0))
	edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(edit)
	class_desc = UITheme.wrapped("", 14)
	class_desc.custom_minimum_size = Vector2(500, 0)
	settings.add_child(class_desc)
	# Advanced (collapsed by default).
	var adv := CheckButton.new()
	adv.text = "Advanced: playlist, bot difficulty, private match rules"
	adv.focus_mode = Control.FOCUS_NONE
	win.body.add_child(adv)
	adv_box = VBoxContainer.new()
	adv_box.visible = false
	win.body.add_child(adv_box)
	adv.toggled.connect(func(v): adv_box.visible = v)
	_build_advanced(feat)
	win.add_secondary("Back", back, "Esc")
	win.add_secondary("Ranked  -  %s" % Ranked.visible_rank(profile().data["ranked"]), func(): menus.click(); menus.show_ranked())
	play_btn = win.add_primary("Play", _go, "Enter")
	_select(str(menus.play_cfg["mode"]))


func _build_advanced(feat: String) -> void:
	var keys: Array = DB.modes["playlists"].keys()
	var items: Array = []
	for k in keys:
		var p: Dictionary = DB.modes["playlists"][k]
		items.append([k, "%s%s - %s" % [p["name"], "  [Featured]" if str(p.get("bracket", "")) == feat and feat != "" else "", p["desc"]]])
	var pl := option(adv_box, "Playlist", items, str(menus.play_cfg["playlist"]), 700)
	pl.item_selected.connect(func(_i): menus.play_cfg["playlist"] = val(pl); menus.save_play_cfg(); _show_class())
	var rng_now := Matchmaker.range_for(profile().combat_level())
	text("Casual matchmaking: combat levels %d-%d (within %d of yours; widens by %d every %d s of waiting). Bots are matched the same way." % [int(rng_now[0]), int(rng_now[1]), Matchmaker.window(0.0), int(Matchmaker.cfg()["widen_by"]), int(Matchmaker.cfg()["widen_every_s"])], 14, UITheme.DIM, adv_box)
	var bh := HBoxContainer.new()
	adv_box.add_child(bh)
	var bl := UITheme.label("Bot difficulty", 16, UITheme.GOLD)
	bl.custom_minimum_size.x = 150
	bh.add_child(bl)
	var sl := HSlider.new()
	sl.min_value = 0.15
	sl.max_value = 0.95
	sl.step = 0.05
	sl.value = float(profile().setting("bot_skill"))
	sl.custom_minimum_size.x = 300
	sl.focus_mode = Control.FOCUS_NONE
	bh.add_child(sl)
	var sl_lbl := UITheme.label("", 14)
	bh.add_child(sl_lbl)
	var upd := func(v):
		profile().set_setting("bot_skill", v)
		sl_lbl.text = "  react in ~%d tick(s), pray right %d%% of the time" % [clampi(int(round(lerpf(3.0, 1.0, v))), 1, 3), int((0.35 + 0.6 * v) * 100)]
	sl.value_changed.connect(upd)
	upd.call(sl.value)
	adv_box.add_child(_private_box())
	var wk := Brackets.week_index(int(Time.get_unix_time_from_system()))
	var last := Mutators.tally(profile().data.get("lab_votes", {}), wk - 1)
	if int(last["keep"]) + int(last["change"]) + int(last["drop"]) > 0:
		text("Last week's Lab (%s), your votes: keep %d, change %d, drop %d" % [Mutators.display_name(str(last["mutator"])), int(last["keep"]), int(last["change"]), int(last["drop"])], 14, UITheme.CREAM, adv_box)


func _select(mk: String) -> void:
	menus.play_cfg["mode"] = mk
	for k in cards:
		var b: Button = cards[k]
		b.theme_type_variation = "TabButtonSelected" if k == mk else "SecondaryButton"
	var m: Dictionary = DB.modes["modes"][mk]
	desc.text = str(m["desc"])
	map_opt.clear()
	var maps: Array = m["maps"]
	var sel := 0
	for i in range(maps.size()):
		var md: Dictionary = DB.maps[maps[i]]
		map_opt.add_item("%s (%dx%d)" % [md["name"], int(md["size"][0]), int(md["size"][1])])
		map_opt.set_item_metadata(i, maps[i])
		if maps[i] == menus.play_cfg["map"]:
			sel = i
	map_opt.select(sel)
	menus.play_cfg["map"] = str(maps[sel])
	menus.save_play_cfg()
	_show_thumb()
	if play_btn != null:
		play_btn.text = "Play %s (Enter)" % str(m["name"])
	_show_class()


func _show_thumb() -> void:
	if map_thumb == null:
		return
	var p := "res://assets/ui/maps/%s.png" % str(menus.play_cfg["map"])
	map_thumb.texture = load(p) as Texture2D if ResourceLoader.exists(p) else null


func _show_class() -> void:
	var bid := str(DB.modes["playlists"].get(menus.play_cfg["playlist"], {}).get("bracket", ""))
	var lo := Brackets.build_loadout(bid, profile().selected_class_def(), "full") if bid != "" else Loadout.build(profile().selected_class_def(), profile().unlocked(), {"supply": "full"})
	class_desc.text = ("%s bracket kit: " % Brackets.display_name(bid) if bid != "" else "") + Menus.loadout_text(lo)


func _go() -> void:
	menus.click()
	menus.save_play_cfg()
	menus.start_match.emit(menus.match_cfg())


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_go()


## U8 private match: custom rules for this computer's matches (and the LAN host's).
func _private_box() -> Control:
	var pr: Dictionary = menus.private_rules
	var vb := VBoxContainer.new()
	var toggle := CheckBox.new()
	toggle.text = "Private match with custom rules"
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.button_pressed = bool(pr["on"])
	vb.add_child(toggle)
	var box := VBoxContainer.new()
	box.visible = bool(pr["on"])
	vb.add_child(box)
	toggle.toggled.connect(func(v): pr["on"] = v; box.visible = v)
	for opt in [["bots", "Bots fill empty slots"], ["spectate", "Watch only: bots play, you spectate"]]:
		var cb := CheckBox.new()
		cb.text = str(opt[1])
		cb.focus_mode = Control.FOCUS_NONE
		cb.button_pressed = bool(pr[opt[0]])
		cb.toggled.connect(func(v): pr[opt[0]] = v)
		box.add_child(cb)
	for opt in [["score", "Score limit / rounds to win (0 = mode default)", 0, 200], ["time_min", "Time limit in minutes (0 = mode default)", 0, 30]]:
		var r := HBoxContainer.new()
		r.add_child(UITheme.label(str(opt[1]) + "  ", 15))
		var sp := SpinBox.new()
		sp.min_value = int(opt[2])
		sp.max_value = int(opt[3])
		sp.value = int(pr[opt[0]])
		sp.value_changed.connect(func(v): pr[opt[0]] = int(v))
		r.add_child(sp)
		box.add_child(r)
	box.add_child(UITheme.label("Mutators (stack them):", 15, UITheme.GOLD))
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for mid in Mutators.ids():
		var cb := CheckBox.new()
		cb.text = Mutators.display_name(str(mid))
		cb.focus_mode = Control.FOCUS_NONE
		cb.tooltip_text = str(Mutators.get_def(str(mid)).get("desc", ""))
		cb.button_pressed = (pr["mutators"] as Array).has(mid)
		cb.toggled.connect(func(v):
			var ms: Array = pr["mutators"]
			if v and not ms.has(mid):
				ms.append(mid)
			elif not v:
				ms.erase(mid))
		grid.add_child(cb)
	return vb
