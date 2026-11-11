class_name MinimapCluster
extends Control
## Top right (UI3): the round minimap with a compass (click = face north), the four orbs arcing around the
## minimap's left edge (HP, prayer = quick prayers, run, special attack) and the XP counter with drops.

signal face_north
signal walk_to(tile: Vector2i)
signal orb_action(which: String)
signal orb_menu(which: String, pos: Vector2)

var minimap: Minimap
var compass: TextureRect
var orbs: Dictionary = {}
var xp: XpDrops
var diameter: float = 196.0
var xp_home: Vector2 = Vector2.ZERO


func setup(map: MapGrid, px: int, keys: Keybinds) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	diameter = float(px)
	var orb_px := UiStyle.n("minimap", "orb_size", 42)
	var plate := UiStyle.v2("minimap", "orb_plate", Vector2(40, 22))
	var margin := UiStyle.n("minimap", "margin", 10)
	var left_w := orb_px + plate.x + 4.0
	custom_minimum_size = Vector2(diameter + left_w * 0.75 + margin, diameter + orb_px * 0.5 + margin * 2)
	size = custom_minimum_size
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -size.x
	offset_right = 0
	offset_top = 0
	offset_bottom = size.y
	minimap = Minimap.new()
	minimap.setup(map, px)
	minimap.position = Vector2(size.x - diameter - margin, margin)
	minimap.walk_to.connect(func(t): walk_to.emit(t))
	add_child(minimap)
	compass = TextureRect.new()
	compass.texture = UiArt.tex("compass")
	compass.custom_minimum_size = Vector2(38, 38)
	compass.size = Vector2(38, 38)
	compass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	compass.pivot_offset = Vector2(19, 19)
	compass.position = minimap.position + Vector2(diameter * 0.146 - 19, diameter * 0.146 - 19)
	compass.mouse_filter = Control.MOUSE_FILTER_STOP
	compass.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	compass.tooltip_text = "Face north (%s)" % keys.hint("face_north") if keys.hint("face_north") != "" else "Face north"
	compass.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			face_north.emit())
	add_child(compass)
	# Orbs on an arc around the minimap's left edge, top to bottom.
	var c := minimap.position + Vector2(diameter, diameter) / 2.0
	var rr := diameter / 2.0 + orb_px * 0.38
	var specs := [
		["hp", "orb_hp", "orb_hp", "Hitpoints"],
		["prayer", "orb_prayer", "orb_prayer", "Prayer points.\nLeft-click: quick prayers on / off (%s).\nRight-click a prayer in the Prayer tab to choose them." % keys.hint("quick_prayers")],
		["run", "orb_run", "orb_run", "Run energy.\nClick: toggle run (%s)." % keys.hint("run")],
		["spec", "orb_spec", "orb_spec", "Special attack energy.\nClick: use your weapon's special (%s)." % keys.hint("spec")],
	]
	var angles := [208.0, 182.0, 156.0, 130.0]
	for i in specs.size():
		var sp: Array = specs[i]
		var o := Orb.new().configure(str(sp[1]), UiStyle.c(str(sp[2])), orb_px)
		var a := deg_to_rad(float(angles[i]))
		var oc := c + Vector2(cos(a), sin(a)) * rr
		o.position = Vector2(oc.x - o.size.x + orb_px / 2.0, oc.y - orb_px / 2.0)
		o.tooltip_text = str(sp[3])
		var which := str(sp[0])
		o.clicked.connect(func(): orb_action.emit(which))
		o.right_clicked.connect(func(p): orb_menu.emit(which, p))
		add_child(o)
		orbs[which] = o
	xp = XpDrops.new()
	xp.size = Vector2(150, 150)
	xp.position = Vector2(minimap.position.x - left_w - 150 + 30, margin)
	xp_home = xp.position
	add_child(xp)


func orb(which: String) -> Orb:
	return orbs.get(which)


func set_yaw(yaw: float) -> void:
	compass.rotation = yaw
	minimap.set_view(yaw)
