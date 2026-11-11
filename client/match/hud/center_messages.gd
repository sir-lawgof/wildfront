class_name CenterMessages
extends Control
## Brief banners and prompts (CoD layer). Round / fight / victory banners sit in the upper third on a ribbon,
## the target prompt sits low, and "+XP" pop-ups float just right of centre. The middle third of the screen
## stays clear except for these brief banners (UI_OVERHAUL 3.6).

var banner: PanelContainer
var title: Label
var sub: Label
var prompt: Label
var timer: float = 0.0
var sticky: bool = false
var _pops: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.17
	col.offset_left = -360
	col.offset_right = 360
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	banner = PanelContainer.new()
	var sb := UiArt.box("banner", 2)
	if sb is StyleBoxTexture:
		(sb as StyleBoxTexture).content_margin_left = 44
		(sb as StyleBoxTexture).content_margin_right = 44
	banner.add_theme_stylebox_override("panel", sb)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(banner)
	title = UITheme.label("", 40, Color("fff0c0"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color(0.15, 0.02, 0.0))
	banner.add_child(title)
	sub = UITheme.label("", 20, UITheme.CREAM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_constant_override("outline_size", 6)
	sub.add_theme_color_override("font_outline_color", Color.BLACK)
	col.add_child(sub)
	prompt = UITheme.label("", 20, Color("ffd23f"))
	prompt.anchor_left = 0.5
	prompt.anchor_right = 0.5
	prompt.anchor_top = 0.76
	prompt.anchor_bottom = 0.76
	prompt.offset_left = -400
	prompt.offset_right = 400
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_constant_override("outline_size", 6)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(prompt)
	_apply()


func _apply() -> void:
	banner.visible = title.text != ""
	sub.visible = sub.text != ""


## secs <= 0 keeps it up until replaced or cleared.
func flash(text: String, subtitle: String = "", secs: float = 2.0) -> void:
	title.text = text
	sub.text = subtitle
	timer = secs
	sticky = secs <= 0.0
	_apply()
	if text != "" and not UiStyle.reduce_motion:
		banner.pivot_offset = banner.size / 2.0
		banner.scale = Vector2(0.92, 0.92)
		create_tween().tween_property(banner, "scale", Vector2.ONE, 0.12)


func clear() -> void:
	flash("", "", 0.0)
	sticky = false


func set_prompt(text: String) -> void:
	prompt.text = text


func popup_xp(amount: int) -> void:
	var l := UITheme.label("+%d XP" % amount, 22, Color("ffd23f"))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(size.x / 2.0 + 70, size.y * 0.40)
	add_child(l)
	_pops.append({"node": l, "age": 0.0})


func _process(delta: float) -> void:
	if timer > 0.0 and not sticky:
		timer -= delta
		if timer <= 0.0:
			title.text = ""
			sub.text = ""
			_apply()
	for p in _pops.duplicate():
		p["age"] = float(p["age"]) + delta
		var l: Label = p["node"]
		l.position.y -= delta * 40.0
		l.modulate.a = clampf(1.6 - float(p["age"]), 0.0, 1.0)
		if float(p["age"]) > 1.6:
			l.queue_free()
			_pops.erase(p)
