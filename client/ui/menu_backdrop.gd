class_name MenuBackdrop
extends SubViewportContainer
## The live map behind every menu window (UI6): one of the arenas rendered in its own small 3D world, with
## a camera that pans slowly around it. Renders only while the menus are visible.

var vp: SubViewport
var cam: Camera3D
var world: WorldView
var map: MapGrid
var t: float = 0.0


func setup(map_id: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	stretch_shrink = 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vp.msaa_3d = Viewport.MSAA_2X
	add_child(vp)
	if not DB.maps.has(map_id):
		return
	map = MapGrid.from_json(DB.maps[map_id])
	world = WorldView.new()
	vp.add_child(world)
	world.build(map, false, false, false)
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.far = 300.0
	vp.add_child(cam)
	cam.current = true
	t = randf() * 100.0
	_place()


func _process(delta: float) -> void:
	if cam == null or not is_visible_in_tree():
		return
	t += delta
	_place()


func _place() -> void:
	var c := Vector3(map.w / 2.0, 0, map.h / 2.0)
	var focus := c + Vector3(sin(t * 0.035) * map.w * 0.28, 0, cos(t * 0.027) * map.h * 0.28)
	var yaw := t * 0.02
	var pitch := deg_to_rad(48.0)
	var dist := 26.0
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.look_at_from_position(focus + off, focus, Vector3.UP)
	world.follow(focus)
