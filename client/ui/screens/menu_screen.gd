class_name MenuScreen
extends Control
## Base for one menu screen. Each screen builds one UiWindow (the standard frame); Esc or the window's X
## goes back(). Screens read and write shared menu state through `menus` (profile, play settings, net).

var menus: Menus
var win: UiWindow


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(m: Menus) -> MenuScreen:
	menus = m
	return self


## Called after the screen is in the tree.
func build() -> void:
	pass


func back() -> void:
	menus.click()
	menus.show_main()


func window(title: String, w: float, h: float, icon_name: String = "", closable: bool = true, scrolls: bool = true) -> UiWindow:
	win = UiWindow.make(title, w, h, icon_name, closable, scrolls)
	win.close_requested.connect(back)
	add_child(win)
	return win


func profile() -> Profile:
	return menus.profile


func row(parent: Control = null, sep: int = 10) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", sep)
	(parent if parent != null else win.body).add_child(hb)
	return hb


func text(t: String, size: int = 16, col: Color = UITheme.CREAM, parent: Control = null) -> Label:
	var l := UITheme.wrapped(t, size, col)
	(parent if parent != null else win.body).add_child(l)
	return l


## A labelled option list: items = [[id, text], ...].
func option(parent: Control, label: String, items: Array, current: String, w: float = 360) -> OptionButton:
	var hb := HBoxContainer.new()
	parent.add_child(hb)
	if label != "":
		var l := UITheme.label(label, 16, UITheme.GOLD)
		l.custom_minimum_size.x = 150
		hb.add_child(l)
	var o := OptionButton.new()
	o.custom_minimum_size.x = w
	o.fit_to_longest_item = false
	o.clip_text = true
	o.focus_mode = Control.FOCUS_NONE
	for i in range(items.size()):
		o.add_item(str(items[i][1]))
		o.set_item_metadata(i, items[i][0])
		if str(items[i][0]) == current:
			o.select(i)
	hb.add_child(o)
	return o


static func val(o: OptionButton) -> String:
	if o.selected < 0:
		return ""
	return str(o.get_item_metadata(o.selected))


## A small stone card: icon, title, body; used for mode cards and menu tiles.
func card(icon_name: String, title: String, body: String, w: float, h: float, on_click: Callable, selected: bool = false) -> Button:
	var b := Button.new()
	b.theme_type_variation = "TabButtonSelected" if selected else "SecondaryButton"
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(UITheme.click)
	b.pressed.connect(on_click)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(vb)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	hb.add_child(UITheme.icon_rect(icon_name, 32))
	var t := UITheme.label(title, 19, UITheme.YELLOW if selected else UITheme.GOLD)
	hb.add_child(t)
	if body != "":
		var l := UITheme.wrapped(body, 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(l)
	return b
