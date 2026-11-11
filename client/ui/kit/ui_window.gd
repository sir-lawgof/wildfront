class_name UiWindow
extends PanelContainer
## The one window frame (UI_OVERHAUL 2 "Menus"): stone frame, title bar with an icon and a close "X" in the
## top right; Esc or X emits close_requested. Content goes in `body`; `footer` holds the window's buttons
## (one PrimaryButton = the obvious next step). The window centres itself, never grows past the screen
## (content scrolls instead), and opens with a short fade/scale (<= 0.15 s).

signal close_requested

var body: VBoxContainer
var footer: HBoxContainer
var title_label: Label
var scroll: ScrollContainer
var want_size: Vector2
var closable: bool = true
var esc_closes: bool = true


static func make(title: String, w: float, h: float, icon_name: String = "", p_closable: bool = true, scrolls: bool = true) -> UiWindow:
	var win := UiWindow.new()
	win.want_size = Vector2(w, h)
	win.closable = p_closable
	win._build(title, icon_name, scrolls)
	return win


func _build(title: String, icon_name: String, scrolls: bool) -> void:
	theme_type_variation = "WindowPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)
	var bar := PanelContainer.new()
	bar.theme_type_variation = "HeaderPanel"
	outer.add_child(bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	bar.add_child(hb)
	if icon_name != "" and UiArt.has(icon_name):
		hb.add_child(UITheme.icon_rect(icon_name, 28))
	title_label = UITheme.label(title, 26, UITheme.GOLD)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_constant_override("outline_size", 4)
	title_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hb.add_child(title_label)
	if closable:
		var x := Button.new()
		x.icon = UiArt.icon("close")
		x.expand_icon = true
		x.flat = true
		x.focus_mode = Control.FOCUS_NONE
		x.custom_minimum_size = Vector2(32, 32)
		x.tooltip_text = "Close (Esc)"
		x.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		x.pressed.connect(func(): close_requested.emit())
		hb.add_child(x)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if scrolls:
		scroll = ScrollContainer.new()
		# AUTO, not DISABLED: wide content scrolls instead of stretching the window off screen at big UI scales.
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)
		outer.add_child(scroll)
	else:
		outer.add_child(body)
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	footer.alignment = BoxContainer.ALIGNMENT_END
	outer.add_child(footer)


func _ready() -> void:
	_fit()
	get_viewport().size_changed.connect(_fit)
	pivot_offset = size / 2.0
	if UiStyle.reduce_motion:
		return
	modulate.a = 0.0
	scale = Vector2(0.97, 0.97)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, UiStyle.num("anim_s", 0.12))
	tw.tween_property(self, "scale", Vector2.ONE, UiStyle.num("anim_s", 0.12))


## Centres the window in its parent and keeps it on screen.
func _fit() -> void:
	if not is_inside_tree():
		return
	var parent_size: Vector2 = (get_parent() as Control).size if get_parent() is Control else get_viewport_rect().size
	var m := UiStyle.n("window", "min_margin", 16)
	var s := Vector2(minf(want_size.x, parent_size.x - m * 2), minf(want_size.y, parent_size.y - m * 2))
	custom_minimum_size = Vector2.ZERO
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -s.x / 2.0
	offset_right = s.x / 2.0
	offset_top = -s.y / 2.0
	offset_bottom = s.y / 2.0
	pivot_offset = s / 2.0


func _unhandled_key_input(event: InputEvent) -> void:
	if esc_closes and closable and visible and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		close_requested.emit()
		get_viewport().set_input_as_handled()


func add_primary(text: String, cb: Callable, hotkey: String = "") -> Button:
	var b := UITheme.primary(text, cb, hotkey)
	b.custom_minimum_size.x = 260
	footer.add_child(b)
	return b


func add_secondary(text: String, cb: Callable, hotkey: String = "") -> Button:
	var b := UITheme.secondary(text, cb, hotkey)
	b.custom_minimum_size = Vector2(150, 44)
	footer.add_child(b)
	return b


## A section heading inside the body.
func heading(text: String, icon_name: String = "") -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	if icon_name != "":
		hb.add_child(UITheme.icon_rect(icon_name, 22))
	hb.add_child(UITheme.label(text, 20, UITheme.GOLD))
	body.add_child(hb)
	return hb
