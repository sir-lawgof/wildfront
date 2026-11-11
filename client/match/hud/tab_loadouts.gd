class_name TabLoadouts
extends SideTab
## Loadouts: one-key gear switches (Z / X / C by style), the three saved gear presets (V / B / N, Shift saves),
## and the class for your next life.

var preset_rows: Dictionary = {}
var class_opt: OptionButton
var _key: String = ""


func build() -> void:
	heading("Switch by style", UITheme.GOLD, 15)
	var hb := HBoxContainer.new()
	add_child(hb)
	for s in [["melee", "switch_melee"], ["ranged", "switch_ranged"], ["magic", "switch_magic"]]:
		var b := Button.new()
		b.icon = UiArt.icon(UiStyle.style_icon(str(s[0])))
		b.expand_icon = true
		b.text = hud.keys.hint(str(s[1]))
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 40)
		b.add_theme_constant_override("icon_max_width", 24)
		b.tooltip_text = "Put on your %s gear (%s)" % [s[0], hud.keys.hint(str(s[1]))]
		b.pressed.connect(func(): hud.intent.emit({"type": "switch_set", "style": s[0]}))
		hb.add_child(b)
	heading("Gear presets", UITheme.GOLD, 15)
	for k in [["preset_1", "V"], ["preset_2", "B"], ["preset_3", "N"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		add_child(row)
		var key := hud.keys.hint(str(k[0]))
		var eq := UITheme.button(key, func(): hud.equip_preset(str(k[0])))
		eq.custom_minimum_size = Vector2(40, 34)
		eq.tooltip_text = "Equip preset %s (%s)" % [str(k[0]).right(1), key]
		row.add_child(eq)
		var icons := HBoxContainer.new()
		icons.add_theme_constant_override("separation", 0)
		icons.custom_minimum_size.x = 120
		icons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(icons)
		var sv := UITheme.button("Save", func(): hud.save_preset(str(k[0])))
		sv.tooltip_text = "Save the gear you're wearing (Shift+%s)" % key
		sv.add_theme_font_size_override("font_size", UiStyle.fs(14))
		row.add_child(sv)
		preset_rows[k[0]] = icons
	heading("Class for next life", UITheme.GOLD, 15)
	class_opt = OptionButton.new()
	class_opt.focus_mode = Control.FOCUS_NONE
	var classes := hud.profile.class_list()
	for i in range(classes.size()):
		class_opt.add_item(str(classes[i]["name"]))
		class_opt.set_item_metadata(i, classes[i]["key"])
		if classes[i]["key"] == str(hud.profile.data.get("selected_class", "")):
			class_opt.select(i)
	class_opt.item_selected.connect(func(i): hud.class_change.emit(str(class_opt.get_item_metadata(i))))
	add_child(class_opt)


func refresh(_me: Dictionary, _snap: Dictionary) -> void:
	var presets := hud.presets()
	var key := str(presets)
	if key == _key:
		return
	_key = key
	for k in preset_rows:
		var box: HBoxContainer = preset_rows[k]
		for c in box.get_children():
			c.queue_free()
		var ids: Array = presets.get(hud.keys.hint(k), [])
		if ids.is_empty():
			box.add_child(UITheme.label("(empty)", 14, UITheme.DIM))
		for id in ids.slice(0, 6):
			var r := UITheme.icon_rect("", 20)
			r.texture = Icons.item(str(id))
			r.tooltip_text = str(DB.item(str(id)).get("name", id))
			r.mouse_filter = Control.MOUSE_FILTER_STOP
			box.add_child(r)
