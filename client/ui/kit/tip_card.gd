class_name TipCard
extends PanelContainer
## A small dismissable parchment hint ("Got it"). Placed beside the panel it explains.

signal dismissed


static func make(text: String) -> TipCard:
	var c := TipCard.new()
	c.theme_type_variation = "ParchmentPanel"
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.custom_minimum_size = Vector2(300, 0)
	var vb := VBoxContainer.new()
	c.add_child(vb)
	var hb := HBoxContainer.new()
	hb.add_child(UITheme.icon_rect("xp", 20))
	var t := UITheme.label("Tip", 16, Color("7a3a00"))
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	hb.add_child(t)
	vb.add_child(hb)
	var l := UITheme.wrapped(text, 15, UITheme.INK)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.custom_minimum_size.x = 280
	vb.add_child(l)
	var b := UITheme.button("Got it", func(): c.dismiss())
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	vb.add_child(b)
	return c


## Places the card to the left of anchor (or top-centre if no anchor), kept on screen.
func place(anchor: Rect2) -> void:
	await get_tree().process_frame
	if not is_instance_valid(self):
		return
	reset_size()
	var vs := (get_parent() as Control).size if get_parent() is Control else get_viewport_rect().size
	var p := Vector2((vs.x - size.x) / 2.0, 90)
	if anchor.size != Vector2.ZERO:
		if anchor.get_center().x < vs.x / 2.0:
			p = Vector2(anchor.position.x, anchor.position.y - size.y - 10)   # above a left-side panel
		else:
			p = Vector2(anchor.position.x - size.x - 10, anchor.position.y)   # beside a right-side panel
	position = Vector2(clampf(p.x, 8, vs.x - size.x - 8), clampf(p.y, 8, vs.y - size.y - 8))


func dismiss() -> void:
	dismissed.emit()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)
