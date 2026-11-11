class_name Hitsplat
extends Control
## A hitsplat in screen space: red damage, blue zero, green poison, a distinct max-hit splat and pink heal.
## Shape differs as well as colour (max hit has a gold burst; zero shows "0"), so it reads in greyscale.
## Holds ~0.8 s, then shrinks away (OSRS behaviour: splats don't fly off).

const LIFE := 1.1

var kind: String = "hit"
var amount: int = 0
var age: float = 0.0
var slot: int = 0
var owner_id: int = -1


static func sprite_for(p_kind: String, p_amount: int, is_max: bool) -> String:
	if p_kind == "heal":
		return "splat_heal"
	if p_kind == "poison":
		return "splat_poison"
	if p_amount <= 0:
		return "splat_zero"
	return "splat_max" if is_max else "splat_hit"


func setup(p_kind: String, p_amount: int, is_max: bool, p_slot: int, p_owner: int) -> Hitsplat:
	kind = sprite_for(p_kind, p_amount, is_max)
	amount = p_amount
	slot = p_slot
	owner_id = p_owner
	var px := UiStyle.n("world", "splat_size", 28) * (1.15 if is_max else 1.0)
	size = Vector2(px, px)
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The number is a real Label centred on the splat (not painted).
	var l := UiStyle.overlay_label(17, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = str(amount)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(l)
	return self


## Returns false when the splat has finished.
func tick(delta: float) -> bool:
	age += delta
	if age > 0.8:
		scale = Vector2.ONE * maxf(0.0, 1.0 - (age - 0.8) / 0.3)
	return age < LIFE


func _draw() -> void:
	var t := UiArt.tex(kind)
	if t != null:
		draw_texture_rect(t, Rect2(Vector2.ZERO, size), false)
	else:
		draw_circle(size / 2.0, size.x / 2.0, Color("b81c1c"))
