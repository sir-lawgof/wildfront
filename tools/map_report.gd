extends SceneTree
## Map playtest report (docs/VISUAL_UPGRADE_AND_MAPS.md section 4, map workflow step 2). Runs full bot matches on
## one map and prints, per mode: side win rates, average time to the first fight, spawn-to-objective distances,
## kills and fights per lane (lanes come from the map JSON's "lanes" block, mirrored for team B), spawn kills
## inside the spawn-shield time, and a kill heatmap (ASCII here, PNG in art/previews/maps/).
##   godot --headless --path . --script res://tools/map_report.gd -- map=amberhollow [modes=clan_clash,obelisks] [n=100] [seed=1]

var args := {"map": "amberhollow", "modes": "", "n": "100", "seed": "1", "jobs": "1", "job": "0"}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	DB.ensure_loaded()
	var map_id := str(args["map"])
	if not DB.maps.has(map_id):
		push_error("unknown map " + map_id)
		quit(1)
		return
	var modes: Array = []
	if str(args["modes"]) != "":
		modes = Array(str(args["modes"]).split(",", false))
	else:
		for mid in DB.modes["modes"]:
			if map_id in (DB.modes["modes"][mid].get("maps", []) as Array) and str(DB.modes["modes"][mid].get("type", "")) != "training":
				modes.append(mid)
	var m := MapGrid.from_json(DB.maps[map_id])
	_distances(m)
	for mode in modes:
		_run(m, str(mode), int(args["n"]))
	quit(0)


func _lanes(m: MapGrid) -> Array:
	var out: Array = []
	for l in (DB.maps[m.id] as Dictionary).get("lanes", []):
		var rects: Array = []
		for r in l["rects"]:
			var rect := Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
			rects.append(rect)
			rects.append(Rect2i(m.w - rect.end.x, m.h - rect.end.y, rect.size.x, rect.size.y))
		out.append({"name": str(l["name"]), "rects": rects})
	return out


func _lane_of(lanes: Array, p: Vector2i) -> String:
	for l in lanes:
		for r in l["rects"]:
			if (r as Rect2i).has_point(p):
				return str(l["name"])
	return "other"


func _distances(m: MapGrid) -> void:
	print("== %s (%d x %d) ==" % [m.name, m.w, m.h])
	for team in 2:
		var sp: Array = m.spawns[team]
		var line := "team %s spawn -> " % ["A", "B"][team]
		var c := Vector2i.ZERO
		for s in sp:
			c += s
		c /= maxi(1, sp.size())
		var start := m.nearest_walkable(c)
		for i in m.obelisks.size():
			var path := m.find_path(start, [m.obelisks[i]])
			line += "obelisk %s %d tiles, " % [["A", "B", "C", "D", "E"][i % 5], path.size()]
		var other: Array = m.spawns[1 - team]
		line += "enemy spawn %d tiles" % m.find_path(start, [other[0]]).size()
		print(line)


func _run(m: MapGrid, mode: String, n: int) -> void:
	var lanes := _lanes(m)
	var wins: Array[int] = [0, 0, 0]
	var heat := PackedInt32Array()
	heat.resize(m.w * m.h)
	var first_fight := 0.0
	var first_n := 0
	var lane_kills := {}
	var lane_fights := {}
	var spawn_kills := 0
	var kills_total := 0
	var minutes := 0.0
	var shield := DB.ticks(float(DB.modes.get("spawn_shield_s", 3)))
	var t0 := Time.get_ticks_msec()
	var job := int(args["job"])
	var jobs := int(args["jobs"])
	for i in n:
		if i % jobs != job:
			continue
		var core := MatchServerCore.new()
		core.setup({"mode": mode, "map": m.id, "seed": int(args["seed"]) * 100003 + i * 7919, "pre_ticks": 1, "player": {}})
		var sim := core.sim
		var limit := DB.ticks(float(sim.mode.get("time_limit_s", 600))) + 400
		var spawned := {}
		var got_first := false
		for t in limit:
			core.tick()
			for e in sim.events:
				match str(e["type"]):
					"spawn":
						spawned[int(e["id"])] = sim.live_ticks
					"splat":
						if str(e.get("kind", "")) == "hit":
							var tf: Fighter = sim.get_fighter(int(e["target"]))
							if tf != null:
								var ln := _lane_of(lanes, tf.pos)
								lane_fights[ln] = int(lane_fights.get(ln, 0)) + 1
							if not got_first:
								got_first = true
								first_fight += sim.live_ticks * 0.6
								first_n += 1
					"kill":
						var v: Fighter = sim.get_fighter(int(e["victim"]))
						if v == null:
							continue
						kills_total += 1
						heat[v.pos.y * m.w + v.pos.x] += 1
						var ln := _lane_of(lanes, v.pos)
						lane_kills[ln] = int(lane_kills.get(ln, 0)) + 1
						if spawned.has(v.id) and sim.live_ticks - int(spawned[v.id]) <= shield + 1:
							spawn_kills += 1
			if sim.phase == "over":
				break
		var wnr := int(sim.result.get("winner", -1))
		wins[wnr if wnr in [0, 1] else 2] += 1
		minutes += sim.live_ticks * 0.6 / 60.0
	var played: int = wins[0] + wins[1] + wins[2]
	var dec: int = maxi(1, wins[0] + wins[1])
	print("\n-- %s: %d matches (%.0f s) --" % [mode, played, (Time.get_ticks_msec() - t0) / 1000.0])
	print("RESULT %s %s A %d B %d draw %d" % [m.id, mode, wins[0], wins[1], wins[2]])
	print("side A wins %.1f%% of decided matches (A %d, B %d, draws %d)" % [100.0 * wins[0] / dec, wins[0], wins[1], wins[2]])
	print("avg match %.1f min, %.1f kills/match, first fight after %.1f s, spawn kills inside the shield window: %d" % [
		minutes / maxi(1, played), float(kills_total) / maxi(1, played), first_fight / maxi(1, first_n), spawn_kills])
	var names: Array = []
	for l in lanes:
		names.append(l["name"])
	names.append("other")
	var lt := "lanes (kills / hits): "
	for nm in names:
		lt += "%s %d / %d, " % [nm, int(lane_kills.get(nm, 0)), int(lane_fights.get(nm, 0))]
	print(lt)
	_heatmap(m, heat, mode)


func _heatmap(m: MapGrid, heat: PackedInt32Array, mode: String) -> void:
	var mx := 1
	for v in heat:
		mx = maxi(mx, v)
	var shades := " .:-=+*#%@"
	var lines: Array = []
	for y in range(0, m.h, 2):
		var s := ""
		for x in m.w:
			var v := heat[y * m.w + x] + (heat[(y + 1) * m.w + x] if y + 1 < m.h else 0)
			if not m.walkable(x, y) and m.blocks_los(x, y):
				s += "|" if v == 0 else shades[mini(9, 1 + v * 9 / mx)]
			else:
				s += shades[mini(9, v * 9 / mx)] if v > 0 else " "
		lines.append(s)
	print("kill heatmap (2 rows per line, | = wall):")
	print("\n".join(lines))
	var img := Image.create(m.w * 6, m.h * 6, false, Image.FORMAT_RGBA8)
	for y in m.h:
		for x in m.w:
			var base := Color(0.16, 0.17, 0.16)
			match m.kind_at(x, y):
				"wall", "pillar": base = Color(0.75, 0.74, 0.7)
				"water": base = Color(0.2, 0.35, 0.6)
				"window": base = Color(0.6, 0.52, 0.38)
				"low_cover": base = Color(0.45, 0.33, 0.22)
			var v := float(heat[y * m.w + x]) / mx
			var c := base.lerp(Color(1.0, 0.25 + 0.6 * (1.0 - v), 0.1), clampf(sqrt(v), 0.0, 1.0) * 0.95) if v > 0.0 else base
			img.fill_rect(Rect2i(x * 6, y * 6, 6, 6), c)
	var dir := ProjectSettings.globalize_path("res://art/previews/maps")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join("%s_heat_%s.png" % [m.id, mode]))
