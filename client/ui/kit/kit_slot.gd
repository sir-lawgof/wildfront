class_name KitSlot
extends Control
## One square slot (inventory item, prayer, spell, bank item, equipment). Draws the slot frame, an icon that
## fills most of it, a yellow stack count top-left, and states: dim (locked / can't use), selected, active
## (glowing prayer, autocast). Rich tooltip on hover; left/right click; drag to another slot of the same grid.

signal clicked(index: int)
signal right_clicked(index: int, screen_pos: Vector2)
signal dropped(from: int, to: int)

var index: int = 0
var icon: Texture2D
var count_text: String = "":
	set(v):
		count_text = v
		_sync_text()
var corner_text: String = "":   ## bottom-right hint, e.g. a hotkey
	set(v):
		corner_text = v
		_sync_text()
var tip_bb: String = ""
var hover_bb: String = ""     ## top-left mouseover text, e.g. "Eat Pike"
var dim: bool = false
var selected: bool = false
var active: bool = false
var draggable: bool = false
var drag_group: String = ""
var icon_fill: float = 0.86
var _hover: bool = false
var _count_lbl: Label
var _corner_lbl: Label


func _init() -> void:
	_count_lbl = UiStyle.overlay_label(14, Color("ffff00"))
	_count_lbl.position = Vector2(3, 0)
	add_child(_count_lbl)
	_corner_lbl = UiStyle.overlay_label(14, Color("e8dcc0"), 3, HORIZONTAL_ALIGNMENT_RIGHT)
	_corner_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_corner_lbl.offset_right = -3
	_corner_lbl.offset_bottom = 1
	add_child(_corner_lbl)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func set_state(p_icon: Texture2D, p_count: String = "", p_tip: String = "", p_dim: bool = false, p_selected: bool = false, p_active: bool = false) -> void:
	if p_icon == icon and p_count == count_text and p_tip == tip_bb and p_dim == dim and p_selected == selected and p_active == active:
		return
	icon = p_icon
	count_text = p_count
	tip_bb = p_tip
	tooltip_text = " " if p_tip != "" else ""
	dim = p_dim
	selected = p_selected
	active = p_active
	_sync_text()
	queue_redraw()


func _sync_text() -> void:
	if _count_lbl == null:
		return
	_count_lbl.text = count_text
	_count_lbl.visible = count_text != ""
	_corner_lbl.text = corner_text
	_corner_lbl.visible = corner_text != ""


func _make_custom_tooltip(_for_text: String) -> Object:
	return Tooltip.make(tip_bb) if tip_bb != "" else null


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit(index)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			right_clicked.emit(index, mb.global_position)
			accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if not draggable or icon == null:
		return null
	var p := TextureRect.new()
	p.texture = icon
	p.size = size * 0.9
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.modulate.a = 0.8
	set_drag_preview(p)
	return {"kit_slot": index, "group": drag_group}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return draggable and data is Dictionary and (data as Dictionary).has("kit_slot") and str(data["group"]) == drag_group


func _drop_data(_at: Vector2, data: Variant) -> void:
	var from := int(data["kit_slot"])
	if from != index:
		dropped.emit(from, index)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var frame := "slot_selected" if selected else ("slot_active" if active else ("slot_hover" if _hover else "slot"))
	draw_style_box(UiArt.box(frame, 0), r)
	if icon != null:
		var s := minf(size.x, size.y) * icon_fill
		var ir := Rect2((size - Vector2(s, s)) / 2.0, Vector2(s, s))
		draw_texture_rect(icon, ir, false, Color(0.38, 0.38, 0.38, 0.85) if dim else Color.WHITE)
