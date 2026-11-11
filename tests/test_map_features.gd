extends TestCase
## Map features from docs/VISUAL_UPGRADE_AND_MAPS.md V6: windows and low cover block movement but not line of
## sight, are mirrored like every other feature, show on the minimap, bots path around them and can shoot over
## them, and the map validator rejects broken maps.


func _map(extra: Dictionary) -> MapGrid:
	var d := {"id": "t", "size": [16, 12], "symmetry": "point", "spawns": {"a": [[2, 2]]}}
	d.merge(extra, true)
	return MapGrid.from_json(d)


func test_window_blocks_movement_not_sight() -> void:
	var m := _map({"windows": [[7, 1, 1, 10]]})
	check(not m.walkable(7, 5), "window tile is not walkable")
	check(not m.blocks_los(7, 5), "window tile doesn't block sight")
	check(m.has_los(Vector2i(4, 5), Vector2i(10, 5)), "can see and shoot through a window")
	eq(m.kind_at(7, 5), "window", "kind_at reports the window")
	eq(m.kind_at(8, 10), "window", "point symmetry mirrors windows")


func test_low_cover_blocks_movement_not_sight() -> void:
	var m := _map({"low_cover": [[5, 4, 2, 1]]})
	check(not m.walkable(5, 4) and not m.walkable(6, 4), "low cover is not walkable")
	check(m.has_los(Vector2i(5, 2), Vector2i(6, 7)), "can shoot over low cover")
	eq(m.kind_at(5, 4), "low_cover", "kind_at reports low cover")
	eq(m.kind_at(10, 7), "low_cover", "mirrored low cover")
	eq(m.kind_at(3, 3), "", "open floor")
	eq(m.kind_at(0, 3), "wall", "border is wall")


func test_walls_still_block_sight() -> void:
	var m := _map({"walls": [[7, 1, 1, 10]]})
	check(not m.has_los(Vector2i(4, 5), Vector2i(10, 5)), "a wall blocks sight")


func test_paths_go_around_windows() -> void:
	var m := _map({"windows": [[7, 1, 1, 8]], "symmetry": "none", "spawns": {"a": [[2, 2]], "b": [[13, 9]]}})
	var p := m.find_path(Vector2i(4, 4), [Vector2i(10, 4)])
	check(not p.is_empty(), "found a path")
	eq(p[-1], Vector2i(10, 4), "reaches the far side")
	for t in p:
		check(m.walkable_v(t), "never steps on a window tile %s" % t)


func test_ranged_attack_through_window() -> void:
	# The sim's attack check: a bow shot across a window or low cover is allowed, across a wall it isn't.
	var sim := make_duel("archer", "warrior", 3)
	var fl: Array = sim.fighters.values()
	var a: Fighter = fl[0]
	var b: Fighter = fl[1]
	a.pos = Vector2i(4, 5)
	b.pos = Vector2i(9, 5)
	for kind in ["windows", "low_cover", "walls"]:
		sim.map = _map({kind: [[7, 4, 1, 3]]})
		var ok: bool = sim._in_attack_position(a, b, "ranged")
		eq(ok, kind != "walls", "ranged attack across %s" % kind)


func test_validator_accepts_shipped_maps() -> void:
	for id in DB.maps:
		eq(MapGrid.validate(DB.maps[id]), [], "map %s validates" % id)


func test_validator_rejects_bad_maps() -> void:
	var base := {"id": "bad", "size": [16, 12], "symmetry": "point", "spawns": {"a": [[2, 2]]}}
	var d := base.duplicate(true)
	d["walls"] = [[0, 3, 4, 1]]
	check(not MapGrid.validate(d).is_empty(), "rect on the border is rejected")
	d = base.duplicate(true)
	d["low_cover"] = [[2, 2]]
	check(not MapGrid.validate(d).is_empty(), "spawn on low cover is rejected")
	d = base.duplicate(true)
	d["walls"] = [[4, 1, 1, 10]]  # with its mirror (11, 1) this seals both ends... and the middle off
	d["windows"] = [[1, 5, 3, 1]]
	var errs := MapGrid.validate(d)
	check(not errs.is_empty(), "sealed pockets are rejected: %s" % [errs])
