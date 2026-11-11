class_name Minimap
extends Control
## Round minimap (GDD 10 / UI_OVERHAUL UI3), centred on you and turned with the camera so "up" is where you
## look. Teammates are blue circles, visible enemies red diamonds (shape as well as colour), objectives are
## icons (clamped to the rim when off the edge). Enemies show when a teammate can see them, when they attack
## (CoD "red dot"), or during a Scrying Orb. Click to walk there.

signal walk_to(tile: Vector2i)

const SEGMENTS := 48

var map: MapGrid
var tex: ImageTexture
var snap: Dictionary = {}
var my_id: int = -1
var my_team: int = 0
var ffa: bool = false
var cam_yaw: float = 0.0
var focus: Vector2 = Vector2.ZERO        ## tile-space centre (you, or the spectator camera)
var view_tiles: float = 46.0             ## tiles across the diameter
var recent_attackers: Dictionary = {}    ## id -> tick
var _last_yaw: float = 999.0
var _last_focus: Vector2 = Vector2.INF


func setup(m: MapGrid, px: int) -> void:
	map = m
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view_tiles = UiStyle.n("minimap", "view_tiles", 46)
	focus = Vector2(m.w / 2.0, m.h / 2.0)
	var img := Image.create(m.w, m.h, false, Image.FORMAT_RGBA8)
	var th := m.theme
	var floor_c := Color.html(str(th.get("floor", "#777777"))).darkened(0.25)
	for y in range(m.h):
		for x in range(m.w):
			# Walls/pillars bright, water blue; windows and low cover (see and shoot through, can't walk) get
			# their own mid tones so lanes and cover read on the minimap too.
			var c := floor_c
			match m.kind_at(x, y):
				"wall", "pillar":
					c = Color(0.92, 0.92, 0.9)
				"water":
					c = Color("2f5f9f")
				"window":
					c = Color("b7a27a")
				"low_cover":
					c = Color("8a6a44")
			img.set_pixel(x, y, c)
	tex = ImageTexture.create_from_image(img)
	tooltip_text = "Minimap: click to walk there"


func update_snap(s: Dictionary, tick: int) -> void:
	snap = s
	for e in s.get("events", []):
		if str(e.get("type", "")) == "attack":
			recent_attackers[int(e["id"])] = tick
	var me: Dictionary = s.get("me", {})
	if not me.is_empty():
		var p: Vector2i = me.get("pos", Vector2i.ZERO)
		focus = Vector2(p) + Vector2(0.5, 0.5)
	_sync_labels()
	queue_redraw()


var _ob_labels: Array = []   ## Label per objective (real text, not painted)


## Objective letters are Labels placed beside each obelisk marker (same maths as _draw).
func _sync_labels() -> void:
	var obs: Array = snap.get("objectives", [])
	while _ob_labels.size() < obs.size():
		var l := UiStyle.overlay_label(12, Color.WHITE, 3)
		add_child(l)
		_ob_labels.append(l)
	var c := size / 2.0
	var r := _radius()
	for i in range(_ob_labels.size()):
		var l: Label = _ob_labels[i]
		l.visible = i < obs.size()
		if not l.visible:
			continue
		var o: Dictionary = obs[i]
		var p := to_px(Vector2(o["pos"]) + Vector2(0.5, 0.5))
		if not _inside(p, 8):
			p = c + (p - c).normalized() * (r - 8)
		var owner := int(o["owner"])
		l.text = str(o.get("name", "?"))
		l.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92) if owner < 0 else UITheme.team_color(owner, my_team))
		l.position = p + Vector2(4, -6)


## Called every frame by the HUD: redraws only when the camera turned or the spectator camera moved.
func set_view(yaw: float, spectator_focus: Vector2 = Vector2.INF) -> void:
	if spectator_focus != Vector2.INF:
		focus = spectator_focus
	if absf(yaw - _last_yaw) > 0.002 or focus.distance_to(_last_focus) > 0.05:
		_last_yaw = yaw
		_last_focus = focus
		cam_yaw = yaw
		_sync_labels()
		queue_redraw()


func _scale() -> float:
	return size.x / view_tiles


## Tile-space point -> local pixel.
func to_px(p: Vector2) -> Vector2:
	var d := (p - focus).rotated(cam_yaw) * _scale()
	return size / 2.0 + d


func to_tile(px: Vector2) -> Vector2:
	return focus + ((px - size / 2.0) / _scale()).rotated(-cam_yaw)


func _radius() -> float:
	return size.x / 2.0 - 6.0


func _gui_input(event: InputEvent) -> void:
	if map == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.distance_to(size / 2.0) <= _radius():
			var t := to_tile(event.position)
			walk_to.emit(Vector2i(clampi(int(floor(t.x)), 0, map.w - 1), clampi(int(floor(t.y)), 0, map.h - 1)))
			accept_event()


func _has_point(point: Vector2) -> bool:
	return point.distance_to(size / 2.0) <= size.x / 2.0


func _visible_enemy(f: Dictionary, allies: Array, tick: int) -> bool:
	if bool(snap.get("reveal", false)) or bool(snap.get("spectator", false)):
		return true
	if tick - int(recent_attackers.get(int(f["id"]), -100)) <= 3:
		return true
	var rng := int(DB.rule("minimap_reveal_range", 14))
	for a in allies:
		var ap: Vector2i = a["pos"]
		var fp: Vector2i = f["pos"]
		if MapGrid.chebyshev(ap, fp) <= rng and map.has_los(ap, fp):
			return true
	return false


func _inside(p: Vector2, margin: float = 0.0) -> bool:
	return p.distance_to(size / 2.0) <= _radius() - margin


func _draw() -> void:
	if map == null:
		return
	var c := size / 2.0
	var r := _radius()
	# Map texture clipped to a circle: a textured polygon whose UVs are the rotated tile coordinates.
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var p := c + Vector2(cos(a), sin(a)) * r
		pts.append(p)
		var t := to_tile(p)
		uvs.append(Vector2(t.x / map.w, t.y / map.h))
		cols.append(Color.WHITE)
	draw_circle(c, r, Color("10202c"))
	draw_polygon(pts, cols, uvs, tex)
	var tick := int(snap.get("tick", 0))
	var allies: Array = []
	var me: Dictionary = {}
	for f in snap.get("fighters", []):
		if bool(f["dead"]):
			continue
		if int(f["id"]) == my_id:
			me = f
		if (not ffa and int(f["team"]) == my_team) or int(f["id"]) == my_id:
			allies.append(f)
	# Objectives: obelisk icon tinted by owner, with its letter; clamped to the rim when off the map view.
	var ob_tex := UiArt.icon("obelisk")
	for o in snap.get("objectives", []):
		var p := to_px(Vector2(o["pos"]) + Vector2(0.5, 0.5))
		var edge := not _inside(p, 8)
		if edge:
			p = c + (p - c).normalized() * (r - 8)
		var owner := int(o["owner"])
		var col := Color(0.92, 0.92, 0.92) if owner < 0 else UITheme.team_color(owner, my_team)
		var s := 12.0 if edge else 16.0
		draw_circle(p, s * 0.62, Color(0, 0, 0, 0.75))
		if ob_tex != null:
			draw_texture_rect(ob_tex, Rect2(p - Vector2(s, s) / 2.0, Vector2(s, s)), false, col)
	for t in snap.get("traps", []):
		var tp := to_px(Vector2(t) + Vector2(0.5, 0.5))
		if _inside(tp):
			draw_rect(Rect2(tp - Vector2(3, 3), Vector2(6, 6)), Color("c8a040"))
	for m in snap.get("meteors", []):
		var mp := to_px(Vector2(int(m["x"]), int(m["y"])) + Vector2(0.5, 0.5))
		if _inside(mp):
			draw_circle(mp, float(m["size"]) / 2.0 * _scale(), Color(1, 0.2, 0.1, 0.45))
	for f in snap.get("fighters", []):
		if bool(f["dead"]) or int(f["id"]) == my_id:
			continue
		var p := to_px(Vector2(f["pos"]) + Vector2(0.5, 0.5))
		if not _inside(p, 3):
			continue
		var ally := not ffa and int(f["team"]) == my_team and not bool(snap.get("spectator", false))
		if ally:
			draw_circle(p, 4.0, Color.BLACK)
			draw_circle(p, 3.0, UiStyle.ally())
		elif _visible_enemy(f, allies, tick):
			var col := UITheme.team_color(int(f["team"]), my_team, ffa)
			if bool(snap.get("spectator", false)):
				col = UiStyle.ally() if int(f["team"]) == 0 else UiStyle.enemy()
			var dpts := PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(0, 5), p + Vector2(-5, 0)])
			draw_colored_polygon(dpts, Color.BLACK)
			var ipts := PackedVector2Array([p + Vector2(0, -3.5), p + Vector2(3.5, 0), p + Vector2(0, 3.5), p + Vector2(-3.5, 0)])
			draw_colored_polygon(ipts, col)
	if not me.is_empty():
		draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), Color.BLACK)
		draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)
	var fr := UiArt.tex("minimap_frame")
	if fr != null:
		draw_texture_rect(fr, Rect2(Vector2.ZERO, size), false)
	else:
		draw_arc(c, r + 2, 0, TAU, 64, Color("4a4136"), 6.0)
