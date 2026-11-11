class_name IconTabBar
extends HBoxContainer
## A row of square icon tabs (side panel, Barracks, Options). The selected tab is highlighted; tooltips
## show the name and hotkey, e.g. "Prayer (F3)".

signal tab_selected(id: String)

var buttons: Dictionary = {}
var current: String = ""
var tab_size: float = 36.0


func _init() -> void:
	add_theme_constant_override("separation", 2)


func add_tab(id: String, icon_name: String, title: String, hotkey: String = "", label: String = "") -> Button:
	var b := Button.new()
	b.theme_type_variation = "TabButton"
	b.icon = UiArt.icon(icon_name)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(tab_size, tab_size)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = title if hotkey == "" else "%s (%s)" % [title, hotkey]
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if label != "":
		b.text = label
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_constant_override("icon_max_width", int(tab_size - 10))
	else:
		b.add_theme_constant_override("icon_max_width", int(tab_size - 8))
	b.pressed.connect(func(): UITheme.click(); select(id, true))
	add_child(b)
	buttons[id] = b
	return b


func set_hotkey(id: String, title: String, hotkey: String) -> void:
	if buttons.has(id):
		(buttons[id] as Button).tooltip_text = title if hotkey == "" else "%s (%s)" % [title, hotkey]


## emit: true when the player clicked (so listeners react); false when code just syncs the highlight.
func select(id: String, emit: bool = false) -> void:
	current = id
	for k in buttons:
		(buttons[k] as Button).theme_type_variation = "TabButtonSelected" if k == id else "TabButton"
	if emit:
		tab_selected.emit(id)
