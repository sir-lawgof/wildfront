class_name Orb
extends Control
## Status orb (HP, prayer, run energy, special attack): a stone ring with a fill level, an icon inside, and its
## number on a plate touching the orb. The number goes green -> yellow -> red as it drops; the fill height
## shows the same thing without colour. Left-click runs the orb's action; right-click asks for a menu.

signal clicked
signal right_clicked(screen_pos: Vector2)

var value: float = 0.0
var max_value: float = 100.0
var fill_color: Color = Color.RED
var icon_name: String = ""
var active: bool = false
var label_text: String = ""
var plate_left: bool = true
var orb_px: float = 42.0
var _lbl: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lbl = UiStyle.overlay_label(16, Color.WHITE, 3, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_lbl)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_label()


## The number is a real Label on the plate (not painted), coloured by how full the orb is.
func _plate_rect() -> Rect2:
	var plate := UiStyle.v2("minimap", "orb_plate", Vector2(40, 22))
	var r := orb_px / 2.0
	var cy := size.y / 2.0
	return Rect2(Vector2(0 if plate_left else orb_px - 6, cy - plate.y / 2.0), plate)


func _sync_label() -> void:
	if _lbl == null:
		return
	var pr := _plate_rect()
	_lbl.position = pr.position + Vector2(2, 0)
	_lbl.size = pr.size - Vector2(10, 0)
	_lbl.text = label_text if label_text != "" else str(int(value))
	_lbl.add_theme_color_override("font_color", value_color(clampf(value / maxf(max_value, 1.0), 0.0, 1.0)))


func configure(p_icon: String, p_color: Color, px: float) -> Orb:
	icon_name = p_icon
	fill_color = p_color
	orb_px = px
	var plate := UiStyle.v2("minimap", "orb_plate", Vector2(40, 22))
	custom_minimum_size = Vector2(orb_px + plate.x - 6, orb_px)
	size = custom_minimum_size
	_sync_label()
	return self


func set_value(v: float, mx: float, txt: String = "") -> void:
	if v == value and mx == max_value and txt == label_text:
		return
	value = v
	max_value = mx
	label_text = txt
	_sync_label()
	queue_redraw()


func set_active(a: bool) -> void:
	if a != active:
		active = a
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			right_clicked.emit(event.global_position)
			accept_event()


static func value_color(frac: float) -> Color:
	if frac >= 0.75:
		return Color("00ff00")
	if frac >= 0.5:
		return Color("c8ff00")
	if frac >= 0.25:
		return Color("ffff00")
	return Color("ff2020")


func _draw() -> void:
	var plate := UiStyle.v2("minimap", "orb_plate", Vector2(40, 22))
	var r := orb_px / 2.0
	var c := Vector2(size.x - r, size.y / 2.0) if plate_left else Vector2(r, size.y / 2.0)
	var pr := _plate_rect()
	draw_style_box(UiArt.box("orb_plate", 0), pr)
	var frac := clampf(value / maxf(max_value, 1.0), 0.0, 1.0)
	# Orb body: dark well, fill from the bottom, frame, icon.
	var inner := r * 0.80
	draw_circle(c, inner, Color(0.07, 0.06, 0.05))
	var top := c.y + inner - 2.0 * inner * frac
	var pts := PackedVector2Array()
	for i in range(33):
		var a := PI * 0.5 + TAU * i / 32.0
		var p := c + Vector2(cos(a), sin(a)) * inner
		pts.append(Vector2(p.x, maxf(p.y, top)))
	if frac > 0.0:
		draw_colored_polygon(pts, fill_color.lightened(0.15) if active else fill_color.darkened(0.25))
	var fr := UiArt.tex("orb_frame")
	if fr != null:
		draw_texture_rect(fr, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
	else:
		draw_arc(c, r - 1, 0, TAU, 32, Color("4a4136"), 3.0)
	if active:
		draw_arc(c, inner + 1, 0, TAU, 32, Color("ffff66"), 2.0)
	var ic := UiArt.icon(icon_name)
	if ic != null:
		var s := inner * 1.15
		draw_texture_rect(ic, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color(1, 1, 1, 0.95))
