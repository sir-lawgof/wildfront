class_name ContextMenu
extends Control
## OSRS-style right-click menu (layout and behaviour only): a "Choose Option" header, coloured entries, the
## default action first and Cancel last. Closes when the mouse wanders away, on a click outside, or Esc.
## Open with ContextMenu.open(parent, entries, global_pos, on_chosen) where on_chosen(entry: Dictionary).

signal chosen(entry: Dictionary)

var entries: Array = []
var _panel: PanelContainer
var _rows: Array = []
var _hover: int = -1


static func open(parent: Node, p_entries: Array, at: Vector2, on_chosen: Callable) -> ContextMenu:
	for c in parent.get_children():
		if c is ContextMenu:
			c.queue_free()
	var m := ContextMenu.new()
	m.entries = p_entries
	parent.add_child(m)
	m.chosen.connect(on_chosen)
	m._build(at)
	return m


func _build(at: Vector2) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = PanelContainer.new()
	_panel.theme_type_variation = "MenuPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	_panel.add_child(vb)
	var head := Label.new()
	head.text = "Choose Option"
	head.add_theme_font_size_override("font_size", UiStyle.fs(15))
	head.add_theme_color_override("font_color", Color("5d5447"))
	var hb := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("000000")
	sb.set_content_margin_all(3)
	hb.add_theme_stylebox_override("panel", sb)
	head.add_theme_color_override("font_color", Color("cfc3a8"))
	hb.add_child(head)
	vb.add_child(hb)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _row_box(false))
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.scroll_active = false
		r.autowrap_mode = TextServer.AUTOWRAP_OFF
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_theme_font_size_override("normal_font_size", UiStyle.fs(16))
		r.add_theme_constant_override("shadow_offset_x", 1)
		r.add_theme_constant_override("shadow_offset_y", 1)
		r.add_theme_color_override("font_shadow_color", Color.BLACK)
		r.text = str(e.get("bb", e.get("text", "")))
		var w := UiStyle.font().get_string_size(str(e.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.fs(16)).x
		r.custom_minimum_size = Vector2(w + 40, 0)
		row.add_child(r)
		row.mouse_entered.connect(_set_hover.bind(i))
		row.gui_input.connect(_row_input.bind(i))
		vb.add_child(row)
		_rows.append(row)
	_panel.reset_size()
	await get_tree().process_frame
	if not is_instance_valid(_panel):
		return
	var local: Vector2 = at - get_global_position()
	var ps := _panel.size
	_panel.position = Vector2(clampf(local.x - ps.x / 2.0, 2, maxf(2, size.x - ps.x - 2)), clampf(local.y - 4, 2, maxf(2, size.y - ps.y - 2)))


func _row_box(on: bool) -> StyleBox:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.10) if on else Color(0, 0, 0, 0)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _set_hover(i: int) -> void:
	if _hover >= 0 and _hover < _rows.size():
		(_rows[_hover] as PanelContainer).add_theme_stylebox_override("panel", _row_box(false))
	_hover = i
	(_rows[i] as PanelContainer).add_theme_stylebox_override("panel", _row_box(true))


func _row_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT):
		_choose(i)
		accept_event()


func _choose(i: int) -> void:
	var e: Dictionary = entries[i]
	queue_free()
	if str(e.get("action", "")) != "cancel":
		chosen.emit(e)


func _gui_input(event: InputEvent) -> void:
	# Click outside the menu closes it (and doesn't pass through to the world).
	if event is InputEventMouseButton and event.pressed:
		queue_free()
		accept_event()
	elif event is InputEventMouseMotion and _panel != null:
		var r := _panel.get_global_rect().grow(14)
		if not r.has_point(get_global_mouse_position()):
			queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
