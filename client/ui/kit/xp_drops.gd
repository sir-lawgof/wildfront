class_name XpDrops
extends Control
## XP counter plus XP drops that float up beside the minimap, each with its style icon (OSRS layout).
## All text is real Label nodes (counter and every drop); a drop is a small row that rises and fades.

const LIFE := 1.6
const RISE := 70.0

var total: int = 0
var drops: Array = []   ## {style, amount, age, node: HBoxContainer, label: Label}
var enabled: bool = true
var _box: PanelContainer
var _counter: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(130, 120)
	tooltip_text = ""
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", UiArt.box("orb_plate", 4))
	_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_box)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 5)
	_box.add_child(hb)
	hb.add_child(_icon("xp"))
	_counter = UiStyle.overlay_label(16, Color.WHITE)
	hb.add_child(_counter)
	_update_counter()


func _icon(name: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = UiArt.icon(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var px := UiStyle.fs(16)
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _update_counter() -> void:
	_counter.text = "XP: %s" % _commas(total)


func add(style: String, amount: int) -> void:
	if amount <= 0:
		return
	total += amount
	_update_counter()
	if not enabled:
		return
	# Merge with a drop of the same style from this same instant.
	for d in drops:
		if str(d["style"]) == style and float(d["age"]) < 0.05:
			d["amount"] = int(d["amount"]) + amount
			(d["label"] as Label).text = "+%d" % int(d["amount"])
			return
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(_icon(UiStyle.style_icon(style)))
	var l := UiStyle.overlay_label(16, Color.WHITE)
	l.text = "+%d" % amount
	row.add_child(l)
	add_child(row)
	drops.append({"style": style, "amount": amount, "age": 0.0, "node": row, "label": l})
	_place(drops[drops.size() - 1])


func _place(d: Dictionary) -> void:
	var row: HBoxContainer = d["node"]
	var k := float(d["age"]) / LIFE
	var h := row.get_combined_minimum_size()
	row.size = h
	row.position = Vector2(size.x - h.x - 4, size.y - k * RISE - h.y)
	row.modulate.a = clampf((1.0 - k) * 2.0, 0.0, 1.0)


func _process(delta: float) -> void:
	if drops.is_empty():
		return
	for d in drops:
		d["age"] = float(d["age"]) + delta
		if float(d["age"]) >= LIFE:
			(d["node"] as Node).queue_free()
		else:
			_place(d)
	drops = drops.filter(func(d): return float(d["age"]) < LIFE)


static func _commas(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
