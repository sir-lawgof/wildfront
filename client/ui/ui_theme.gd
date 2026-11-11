class_name UITheme
extends RefCounted
## The game's Theme, built from the generated UI art (UiArt 9-slice frames) and the pixel font (UiStyle).
## One window frame, one button style, one tooltip style for every screen (UI_OVERHAUL 3.8).
## Type variations: PrimaryButton, SecondaryButton, WindowPanel, ParchmentPanel, DarkPanel, StripPanel,
## MenuPanel, HeaderPanel, SlotPanel, TabButton, TabButtonSelected.

const GOLD := Color("ff981f")
const YELLOW := Color("ffff00")
const CREAM := Color("e8dcc0")
const PANEL := Color("3e3529")
const PANEL_DARK := Color("2a241c")
const PANEL_LIGHT := Color("5a4d3b")
const BORDER := Color("1a160f")
const BLUE := Color("4aa3ff")
const RED := Color("ff4040")
const GREEN := Color("3fd13f")
const CB_BLUE := Color("3a8fff")
const CB_ORANGE := Color("ff9a1f")
const DIM := Color("9a8c72")
const INK := Color("1a1208")

static var _theme: Theme
## Set by main.gd: every kit button plays a short click (Options -> Audio -> Menu click sounds).
static var sfx: Sfx
static var sounds_on: bool = true
static var colorblind: bool = false:
	set(v):
		colorblind = v
		UiStyle.colorblind = v


static func team_color(team: int, my_team: int, ffa: bool = false) -> Color:
	if ffa:
		return UiStyle.enemy()
	return UiStyle.ally() if team == my_team else UiStyle.enemy()


## Flat box, kept for small code-drawn accents (bars, highlights).
static func box(bg: Color, border: Color = BORDER, width: int = 2, radius: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


## Drops the cached theme (after the text size or font setting changes, or the art is repainted).
static func rebuild() -> void:
	_theme = null
	UiArt.reload()


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = UiStyle.font()
	t.default_font_size = UiStyle.fs(16)
	var btn := ["Button", "OptionButton", "MenuButton"]
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.85))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_stylebox("panel", "Panel", UiArt.box("panel"))
	t.set_stylebox("panel", "PanelContainer", UiArt.box("panel"))
	for ty in btn:
		t.set_stylebox("normal", ty, UiArt.box("button", 3))
		t.set_stylebox("hover", ty, UiArt.box("button_hover", 3))
		t.set_stylebox("pressed", ty, UiArt.box("button_pressed", 3))
		t.set_stylebox("hover_pressed", ty, UiArt.box("button_pressed", 3))
		t.set_stylebox("disabled", ty, UiArt.box("button_disabled", 3))
		t.set_stylebox("focus", ty, StyleBoxEmpty.new())
		t.set_color("font_color", ty, GOLD)
		t.set_color("font_hover_color", ty, YELLOW)
		t.set_color("font_pressed_color", ty, YELLOW)
		t.set_color("font_hover_pressed_color", ty, YELLOW)
		t.set_color("font_focus_color", ty, GOLD)
		t.set_color("font_disabled_color", ty, Color(0.5, 0.45, 0.38))
		t.set_color("font_outline_color", ty, Color(0, 0, 0, 0.9))
		t.set_constant("outline_size", ty, 0)
		t.set_constant("h_separation", ty, 6)
	# Primary: the one highlighted "next step" button per screen (UI_OVERHAUL 3.1).
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", UiArt.box("button_primary", 4))
	t.set_stylebox("hover", "PrimaryButton", UiArt.box("button_primary_hover", 4))
	t.set_stylebox("pressed", "PrimaryButton", UiArt.box("button_primary_pressed", 4))
	t.set_stylebox("hover_pressed", "PrimaryButton", UiArt.box("button_primary_pressed", 4))
	t.set_color("font_color", "PrimaryButton", Color("fff4d0"))
	t.set_color("font_hover_color", "PrimaryButton", Color.WHITE)
	t.set_color("font_pressed_color", "PrimaryButton", Color("ffe9a0"))
	t.set_color("font_focus_color", "PrimaryButton", Color("fff4d0"))
	t.set_color("font_outline_color", "PrimaryButton", Color("2a1600"))
	t.set_constant("outline_size", "PrimaryButton", 4)
	t.set_font_size("font_size", "PrimaryButton", UiStyle.fs(24))
	t.set_type_variation("SecondaryButton", "Button")
	# Panels.
	for v in [["WindowPanel", "window", 6], ["ParchmentPanel", "parchment", 4], ["DarkPanel", "panel_dark", 4],
			["StripPanel", "strip", 2], ["MenuPanel", "menu", 1], ["HeaderPanel", "header", 2], ["SlotPanel", "slot", 2]]:
		t.set_type_variation(v[0], "PanelContainer")
		t.set_stylebox("panel", v[0], UiArt.box(v[1], v[2]))
	# Icon tabs.
	t.set_type_variation("TabButton", "Button")
	t.set_stylebox("normal", "TabButton", UiArt.box("tab", 0))
	t.set_stylebox("hover", "TabButton", UiArt.box("tab_hover", 0))
	t.set_stylebox("pressed", "TabButton", UiArt.box("tab_selected", 0))
	t.set_stylebox("hover_pressed", "TabButton", UiArt.box("tab_selected", 0))
	t.set_type_variation("TabButtonSelected", "Button")
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		t.set_stylebox(st, "TabButtonSelected", UiArt.box("tab_selected", 0))
	# Inputs.
	t.set_stylebox("normal", "LineEdit", UiArt.box("input", 3))
	t.set_stylebox("focus", "LineEdit", UiArt.box("input_focus", 3))
	t.set_color("font_color", "LineEdit", CREAM)
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	t.set_stylebox("normal", "TextEdit", UiArt.box("input", 3))
	t.set_stylebox("focus", "TextEdit", UiArt.box("input_focus", 3))
	t.set_color("font_color", "TextEdit", CREAM)
	t.set_stylebox("panel", "PopupMenu", UiArt.box("menu", 2))
	t.set_color("font_color", "PopupMenu", CREAM)
	t.set_color("font_hover_color", "PopupMenu", YELLOW)
	t.set_stylebox("hover", "PopupMenu", box(PANEL_LIGHT, PANEL_LIGHT, 0, 0))
	t.set_stylebox("panel", "PopupPanel", UiArt.box("menu", 2))
	# One tooltip style everywhere.
	t.set_stylebox("panel", "TooltipPanel", UiArt.box("tooltip", 3))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", UiStyle.fs(15))
	t.set_color("font_shadow_color", "TooltipLabel", Color(0, 0, 0, 0))
	# Bars, sliders, scrollbars.
	t.set_stylebox("background", "ProgressBar", UiArt.box("bar_bg", 0))
	t.set_stylebox("fill", "ProgressBar", UiArt.box("bar_fill", 0, Color("4fbf4f")))
	t.set_color("font_color", "ProgressBar", CREAM)
	t.set_stylebox("slider", "HSlider", UiArt.box("bar_bg", 0))
	t.set_stylebox("grabber_area", "HSlider", UiArt.box("bar_fill", 0, GOLD))
	t.set_stylebox("grabber_area_highlight", "HSlider", UiArt.box("bar_fill", 0, YELLOW))
	for sb in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb, UiArt.box("scroll_track", 0))
		t.set_stylebox("grabber", sb, UiArt.box("scroll_grabber", 0))
		t.set_stylebox("grabber_highlight", sb, UiArt.box("scroll_grabber_hover", 0))
		t.set_stylebox("grabber_pressed", sb, UiArt.box("scroll_grabber_hover", 0))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("panel", "TabContainer", UiArt.box("panel"))
	t.set_stylebox("tab_selected", "TabContainer", UiArt.box("tab_selected", 4))
	t.set_stylebox("tab_unselected", "TabContainer", UiArt.box("tab", 4))
	t.set_stylebox("tab_hovered", "TabContainer", UiArt.box("tab_hover", 4))
	t.set_color("font_selected_color", "TabContainer", YELLOW)
	t.set_color("font_unselected_color", "TabContainer", GOLD)
	t.set_color("font_hovered_color", "TabContainer", YELLOW)
	t.set_color("default_color", "RichTextLabel", CREAM)
	t.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	t.set_color("font_shadow_color", "RichTextLabel", Color(0, 0, 0, 0.8))
	t.set_constant("shadow_offset_x", "RichTextLabel", 1)
	t.set_constant("shadow_offset_y", "RichTextLabel", 1)
	for cb in ["CheckBox", "CheckButton"]:
		t.set_color("font_color", cb, CREAM)
		t.set_color("font_hover_color", cb, YELLOW)
		t.set_color("font_pressed_color", cb, CREAM)
		t.set_color("font_hover_pressed_color", cb, YELLOW)
		t.set_color("font_focus_color", cb, CREAM)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			t.set_stylebox(st, cb, StyleBoxEmpty.new())
	t.set_stylebox("normal", "SpinBox", UiArt.box("input", 2))
	_theme = t
	return t


static func label(text: String, size: int = 16, color: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UiStyle.fs(size))
	l.add_theme_color_override("font_color", color)
	return l


static func wrapped(text: String, size: int = 16, color: Color = CREAM) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func rich(bb: String = "", size: int = 16, fit: bool = true) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = fit
	r.scroll_active = not fit
	r.text = bb
	r.add_theme_font_size_override("normal_font_size", UiStyle.fs(size))
	r.add_theme_font_size_override("bold_font_size", UiStyle.fs(size))
	r.add_theme_font_size_override("mono_font_size", UiStyle.fs(size))
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


## hotkey: shown as a hint, e.g. "Prayer (F3)" (UI_OVERHAUL 3.3).
static func click() -> void:
	if sfx != null and sounds_on and is_instance_valid(sfx):
		sfx.play("click", 0.45)


static func button(text: String, cb: Callable, min_w: int = 0, hotkey: String = "") -> Button:
	var b := Button.new()
	b.text = text if hotkey == "" else "%s (%s)" % [text, hotkey]
	b.pressed.connect(click)
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(maxf(min_w, 0), 34)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func primary(text: String, cb: Callable, hotkey: String = "") -> Button:
	var b := button(text, cb, 0, hotkey)
	b.theme_type_variation = "PrimaryButton"
	b.custom_minimum_size.y = 52
	return b


static func secondary(text: String, cb: Callable, hotkey: String = "") -> Button:
	var b := button(text, cb, 0, hotkey)
	b.theme_type_variation = "SecondaryButton"
	return b


static func style_color(style: String) -> Color:
	return UiStyle.style_color(style)


static func icon_rect(name: String, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = UiArt.icon(name)
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## BBCode for an inline icon, e.g. in the kill feed or chat.
static func img_bb(name: String, px: int = 18) -> String:
	var t := UiArt.icon(name)
	if t == null:
		return ""
	if not _bb_paths.has(name):
		_bb_paths[name] = t
	return "[img=%dx%d]%s[/img]" % [px, px, _bb_path(name)]


static var _bb_paths: Dictionary = {}


static func _bb_path(name: String) -> String:
	## RichTextLabel [img] needs a resource path; generated textures are registered under a uid-free path.
	var t: Texture2D = _bb_paths[name]
	if t.resource_path == "":
		t.take_over_path("res://assets/ui/__bb_%s.tres" % name)
	return t.resource_path
