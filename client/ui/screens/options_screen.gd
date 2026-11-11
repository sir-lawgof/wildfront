class_name OptionsScreen
extends MenuScreen
## Options (UI6): categories on the left (Gameplay, Controls, Display, Audio, Accessibility) and a search box
## at the top that finds any setting in any category. Controls rebinds every in-match key.

const CATS := [["gameplay", "opt_gameplay", "Gameplay"], ["controls", "opt_controls", "Controls"], ["display", "opt_display", "Display"],
	["audio", "opt_audio", "Audio"], ["accessibility", "opt_accessibility", "Accessibility"]]

## [category, key, label, type, extra]; type: bool, slider [min, max, step, pct], name, button
const SETTINGS := [
	["gameplay", "name", "Player name", "name", []],
	["gameplay", "switch_hotkeys", "Gear-switch hotkeys Z / X / C", "bool", []],
	["gameplay", "short_countdown", "Short pre-match countdown (3 s instead of 15 s)", "bool", []],
	["gameplay", "names_teammates", "Always show teammates' names over their heads", "bool", []],
	["gameplay", "xp_drops", "XP drops beside the minimap", "bool", []],
	["gameplay", "tick_visual", "Visual tick indicator (flashes every game tick)", "bool", []],
	["gameplay", "show_tile_grid", "Show tile grid lines", "bool", []],
	["gameplay", "telemetry", "Save match telemetry on this computer (no personal data)", "bool", []],
	["gameplay", "tips_off", "Hide first-time tips", "bool", []],
	["gameplay", "reset_tips", "Show all first-time tips again", "button", []],
	["gameplay", "export_telemetry", "Export telemetry", "button", []],
	["gameplay", "placeholder_map_art", "Placeholder map art (debug)", "bool", []],
	["gameplay", "dev_xp", "Developer: +10,000 XP to every style", "button", []],
	["gameplay", "dev_reset", "Developer: reset profile", "button", []],
	["display", "ui_scale", "UI scale", "slider", [0.75, 2.0, 0.05, true]],
	["display", "minimap_size", "Minimap size", "slider", [150, 260, 10, false]],
	["display", "hud_opacity", "Side panel, chat and minimap opacity when not hovered", "slider", [0.35, 1.0, 0.05, true]],
	["display", "game_cursor", "Game cursor", "bool", []],
	["audio", "volume", "Volume", "slider", [0.0, 1.0, 0.05, true]],
	["audio", "tick_sound", "Tick metronome sound (practise prayer switching)", "bool", []],
	["audio", "ui_sounds", "Menu click sounds", "bool", []],
	["accessibility", "text_scale", "Text size", "slider", [0.8, 1.5, 0.05, true]],
	["accessibility", "clean_font", "Clean font (turn off for the retro pixel-art font)", "bool", []],
	["accessibility", "colorblind", "Colour-blind palette (blue / orange teams)", "bool", []],
	["accessibility", "reduce_motion", "Reduce motion (no window or banner animations)", "bool", []],
]

var category: String = "gameplay"
var cats: IconTabBar
var search: LineEdit
var list: ScrollList
var status: Label
var keys: Keybinds
var _capture: String = ""
var _capture_btn: Button


func build() -> void:
	keys = Keybinds.from_profile(profile())
	window("Options", 1000, 780, "opt_gameplay", true, false)
	Tips.show_once(profile(), "screen_options", self)
	var sh := row()
	sh.add_child(UITheme.icon_rect("search", 24))
	search = LineEdit.new()
	search.placeholder_text = "Search settings and keys..."
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t): _fill())
	sh.add_child(search)
	cats = IconTabBar.new()
	cats.tab_size = 42
	for c in CATS:
		cats.add_tab(str(c[0]), str(c[1]), str(c[2]), "", str(c[2]))
	cats.tab_selected.connect(func(id): category = id; search.text = ""; _fill())
	win.body.add_child(cats)
	list = ScrollList.new()
	win.body.add_child(list)
	status = text("", 15, UITheme.GOLD)
	win.add_primary("Done", back, "Esc")
	_fill()


func _matches(q: String, label: String) -> bool:
	return q == "" or label.to_lower().contains(q)


func _fill() -> void:
	var q := search.text.strip_edges().to_lower()
	cats.select("" if q != "" else category)
	list.clear()
	for c in CATS:
		var cid := str(c[0])
		if q == "" and cid != category:
			continue
		var rows: Array = []
		for s in SETTINGS:
			if str(s[0]) == cid and _matches(q, str(s[2])):
				rows.append(s)
		var key_rows: Array = []
		if cid == "controls":
			for a in Keybinds.ACTIONS:
				if _matches(q, str(a[1]) + " " + str(a[3]) + " " + keys.hint(str(a[0]))):
					key_rows.append(a)
		if rows.is_empty() and key_rows.is_empty() and q != "":
			continue
		if q != "":
			var hb := HBoxContainer.new()
			hb.add_child(UITheme.icon_rect(str(c[1]), 22))
			hb.add_child(UITheme.label(str(c[2]), 18, UITheme.GOLD))
			list.list.add_child(hb)
		for s in rows:
			list.list.add_child(_setting_row(s))
		if cid == "controls":
			_controls(key_rows, q)


func _setting_row(s: Array) -> Control:
	var key := str(s[1])
	var p := profile()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	match str(s[3]):
		"bool":
			var cb := CheckBox.new()
			cb.text = str(s[2])
			cb.focus_mode = Control.FOCUS_NONE
			cb.button_pressed = p.setting(key) == true
			cb.toggled.connect(func(v): _set_value(key, v))
			hb.add_child(cb)
		"slider":
			var ex: Array = s[4]
			var l := UITheme.label(str(s[2]), 16)
			l.custom_minimum_size.x = 420
			hb.add_child(l)
			var sl := HSlider.new()
			sl.min_value = float(ex[0])
			sl.max_value = float(ex[1])
			sl.step = float(ex[2])
			var cur = p.setting(key)
			sl.value = float(cur) if cur != null else 1.0
			sl.custom_minimum_size.x = 260
			sl.focus_mode = Control.FOCUS_NONE
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(sl)
			var vl := UITheme.label("", 16, UITheme.YELLOW)
			hb.add_child(vl)
			var show := func(v: float): vl.text = ("%d%%" % int(round(v * 100))) if bool(ex[3]) else str(int(v))
			show.call(sl.value)
			sl.value_changed.connect(func(v):
				show.call(v)
				if key in ["volume", "minimap_size", "hud_opacity"]:
					_set_value(key, v))
			# Settings that rebuild the UI apply when the mouse is released (click or end of drag).
			sl.gui_input.connect(func(e):
				if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not key in ["volume", "minimap_size", "hud_opacity"]:
					_set_value(key, sl.value))
		"name":
			hb.add_child(UITheme.label(str(s[2]), 16, UITheme.GOLD))
			var ne := LineEdit.new()
			ne.text = str(p.data["name"])
			ne.max_length = 12
			ne.custom_minimum_size.x = 300
			ne.text_changed.connect(func(t): p.data["name"] = t.strip_edges().left(12); p.save())
			hb.add_child(ne)
		"button":
			var b := UITheme.button(str(s[2]), func(): _button(key))
			hb.add_child(b)
	return hb


func _set_value(key: String, v: Variant) -> void:
	var p := profile()
	p.set_setting(key, v)
	match key:
		"volume":
			menus.sfx.volume = float(v)
			menus.sfx.play("click")
		"ui_scale", "game_cursor", "reduce_motion":
			UiSettings.apply(p, get_window())
		"text_scale", "clean_font", "colorblind":
			UiSettings.apply(p, get_window())
			menus.apply_theme()
			menus.show_options(category)


func _button(key: String) -> void:
	var p := profile()
	match key:
		"reset_tips":
			p.data["seen_tips"] = []
			p.save()
			status.text = "First-time tips will show again."
		"export_telemetry":
			var path := Telemetry.export_zip()
			if path == "":
				status.text = "Nothing to export yet."
			else:
				status.text = "Saved " + ProjectSettings.globalize_path(path)
				OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))
		"dev_xp":
			p.add_xp({"melee": 10000, "ranged": 10000, "magic": 10000})
			menus.sfx.play("level_up")
			status.text = "+10,000 XP to every style."
		"dev_reset":
			var nm: String = p.data["name"]
			p.data = {}
			p._defaults()
			p.data["name"] = nm
			p.save()
			UiSettings.apply(p, get_window())
			menus.show_options(category)


# ---------------------------------------------------------------- key rebinding

func _controls(rows: Array, q: String) -> void:
	if q == "":
		list.list.add_child(UITheme.wrapped("Click a key, then press the new one (Esc cancels). A key that's already used swaps with it.", 15, UITheme.DIM))
	var group := ""
	var g: GridContainer = null
	for a in rows:
		if str(a[3]) != group:
			group = str(a[3])
			list.list.add_child(UITheme.label(group, 17, UITheme.GOLD))
			g = GridContainer.new()
			g.columns = 2
			g.add_theme_constant_override("h_separation", 20)
			list.list.add_child(g)
		var l := UITheme.label(str(a[1]), 16)
		l.custom_minimum_size.x = 380
		g.add_child(l)
		var b := Button.new()
		b.text = keys.hint(str(a[0]))
		b.custom_minimum_size = Vector2(140, 32)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Default: %s" % OS.get_keycode_string(int(a[2]))
		var action := str(a[0])
		b.pressed.connect(func(): _start_capture(action, b))
		g.add_child(b)
	if q == "":
		var r := UITheme.button("Reset all keys to default", func():
			keys.reset()
			keys.save_to(profile())
			status.text = "Keys reset."
			_fill())
		r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		list.list.add_child(r)


func _start_capture(action: String, b: Button) -> void:
	_capture = action
	_capture_btn = b
	b.text = "Press a key..."
	win.esc_closes = false


func _input(event: InputEvent) -> void:
	if _capture == "" or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	var k := (event as InputEventKey).keycode
	var action := _capture
	_capture = ""
	win.set_deferred("esc_closes", true)
	if k == KEY_ESCAPE:
		_capture_btn.text = keys.hint(action)
		return
	var swapped := keys.rebind(action, k)
	keys.save_to(profile())
	status.text = "%s: %s%s" % [Keybinds.label_of(action), OS.get_keycode_string(k), ("  (swapped with %s, now %s)" % [Keybinds.label_of(swapped), keys.hint(swapped)]) if swapped != "" else ""]
	_fill()
