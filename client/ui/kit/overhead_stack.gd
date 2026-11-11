class_name OverheadStack
extends Control
## Everything shown over one player, as a single screen-space control: a row of
## status icons (overhead prayer, frozen, special ready), the name (a Label) (only on hover / target / teammates) and a
## small HP bar. The HUD's WorldOverlay positions stacks every frame and pushes overlapping ones apart.

var anchor_screen: Vector2 = Vector2.ZERO   ## head position on screen (bottom-centre of the stack)
var icons: Array = []        ## Array[Texture2D]
var name_text: String = ""
var name_color: Color = Color.WHITE
var team_icon: Texture2D
var show_name: bool = false
var hp_frac: float = 1.0
var show_hp: bool = false
var _key: String = ""
var _name_lbl: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_name_lbl = UiStyle.overlay_label(int(UiStyle.n("world", "name_size", 15)), Color.WHITE, 4)
	_name_lbl.visible = false
	add_child(_name_lbl)


## The name is a real Label (not painted); icons and the HP bar are drawn.
func _sync_name() -> void:
	_name_lbl.visible = show_name and name_text != ""
	if not _name_lbl.visible:
		return
	var icon_px := UiStyle.n("world", "overhead_icon", 26)
	var gap := UiStyle.n("world", "stack_gap", 2)
	var fsz := UiStyle.fs(int(UiStyle.n("world", "name_size", 15)))
	var tw := UiStyle.font().get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var ti := (fsz + 2.0) if team_icon != null else 0.0
	var y := (icon_px + gap) if not icons.is_empty() else 0.0
	_name_lbl.text = name_text
	_name_lbl.add_theme_color_override("font_color", name_color)
	_name_lbl.size = Vector2(tw + 2, fsz + 4)
	_name_lbl.position = Vector2((size.x - tw - ti) / 2.0 + ti, y - 1)


## Returns true if anything changed (then the stack is resized and redrawn).
func set_state(p_icons: Array, p_name: String, p_color: Color, p_show_name: bool, p_hp: float, p_show_hp: bool, p_team_icon: Texture2D) -> bool:
	var key := "%s|%s|%s|%s|%.3f|%s|%s" % [p_icons.size(), p_name, p_color, p_show_name, p_hp, p_show_hp, p_team_icon]
	for t in p_icons:
		key += str(t.get_instance_id())
	if key == _key:
		return false
	_key = key
	icons = p_icons
	name_text = p_name
	name_color = p_color
	show_name = p_show_name
	hp_frac = p_hp
	show_hp = p_show_hp
	team_icon = p_team_icon
	size = measure()
	_sync_name()
	queue_redraw()
	return true


func measure() -> Vector2:
	var icon_px := UiStyle.n("world", "overhead_icon", 26)
	var gap := UiStyle.n("world", "stack_gap", 2)
	var bar := UiStyle.v2("world", "hp_bar", Vector2(40, 6))
	var w := bar.x
	var h := 0.0
	if not icons.is_empty():
		w = maxf(w, icons.size() * (icon_px + gap))
		h += icon_px + gap
	if show_name and name_text != "":
		var fsz := UiStyle.fs(int(UiStyle.n("world", "name_size", 15)))
		var nw := UiStyle.font().get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + (fsz + 2 if team_icon != null else 0)
		w = maxf(w, nw + 4)
		h += fsz + gap + 2
	if show_hp:
		h += bar.y + gap
	return Vector2(w, maxf(h, 1.0))


func is_empty_stack() -> bool:
	return icons.is_empty() and not (show_name and name_text != "") and not show_hp


func _draw() -> void:
	var icon_px := UiStyle.n("world", "overhead_icon", 26)
	var gap := UiStyle.n("world", "stack_gap", 2)
	var bar := UiStyle.v2("world", "hp_bar", Vector2(40, 6))
	var y := 0.0
	if not icons.is_empty():
		var total := icons.size() * (icon_px + gap) - gap
		var x := (size.x - total) / 2.0
		for t in icons:
			draw_texture_rect(t, Rect2(x, y, icon_px, icon_px), false)
			x += icon_px + gap
		y += icon_px + gap
	if show_name and name_text != "":
		var fsz := UiStyle.fs(int(UiStyle.n("world", "name_size", 15)))
		var f := UiStyle.font()
		var tw := f.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var ti := (fsz + 2.0) if team_icon != null else 0.0
		var x0 := (size.x - tw - ti) / 2.0
		if team_icon != null:
			draw_texture_rect(team_icon, Rect2(x0, y + 1, fsz, fsz), false)
		y += fsz + gap + 2
	if show_hp:
		var bx := (size.x - bar.x) / 2.0
		draw_rect(Rect2(bx - 1, y - 1, bar.x + 2, bar.y + 2), Color.BLACK)
		draw_rect(Rect2(bx, y, bar.x, bar.y), Color("c01818"))
		draw_rect(Rect2(bx, y, bar.x * clampf(hp_frac, 0.0, 1.0), bar.y), Color("18c018"))
