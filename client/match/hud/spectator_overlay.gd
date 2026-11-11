class_name SpectatorOverlay
extends PanelContainer
## U8 spectator / replay overlay, restyled: each fighter's HP bar, prayer, special energy and overhead ward
## icon, grouped by team. Rows are created once per fighter and only their values change.

var hud: Hud
var box: VBoxContainer
var rows: Dictionary = {}   ## fid -> {hp, label, ward}
var _team_heads: Dictionary = {}


func setup(p_hud: Hud) -> void:
	hud = p_hud
	theme_type_variation = "DarkPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_top = 0.24
	offset_left = 10
	offset_right = 330
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	visible = false


func refresh(s: Dictionary) -> void:
	visible = true
	var by_team := {}
	for f in s.get("fighters", []):
		if str(f.get("npc", "")) != "":
			continue
		var t := int(f["team"]) if not hud.ffa else 0
		if not by_team.has(t):
			by_team[t] = []
		by_team[t].append(f)
	for t in by_team:
		if not hud.ffa and not _team_heads.has(t):
			var l := UITheme.label("Blue team" if int(t) == 0 else "Red team", 16, UiStyle.ally() if int(t) == 0 else UiStyle.enemy())
			box.add_child(l)
			_team_heads[t] = l
		for f in by_team[t]:
			var fid := int(f["id"])
			if not rows.has(fid):
				var hb := HBoxContainer.new()
				hb.add_theme_constant_override("separation", 6)
				var nm := UITheme.label((str(f["name"]) + (" [BOT]" if bool(f.get("bot", false)) else "")).left(14), 14)
				nm.custom_minimum_size.x = 110
				nm.clip_text = true
				hb.add_child(nm)
				var bar := ProgressBar.new()
				bar.show_percentage = false
				bar.custom_minimum_size = Vector2(70, 12)
				bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				hb.add_child(bar)
				var info := UITheme.label("", 14, UITheme.DIM)
				hb.add_child(info)
				var ward := UITheme.icon_rect("", 18)
				hb.add_child(ward)
				box.add_child(hb)
				if _team_heads.has(t):
					box.move_child(hb, (_team_heads[t] as Node).get_index() + 1)
				rows[fid] = {"row": hb, "name": nm, "bar": bar, "info": info, "ward": ward}
			var r: Dictionary = rows[fid]
			(r["bar"] as ProgressBar).max_value = maxi(1, int(f["max_hp"]))
			(r["bar"] as ProgressBar).value = int(f["hp"])
			(r["info"] as Label).text = "%3d  pr %2d  sp %3d" % [int(f["hp"]), int(f.get("prayer", 0)), int(f.get("spec", 0))]
			var ovh := str(f.get("ovh", ""))
			(r["ward"] as TextureRect).texture = UiArt.tex("overhead_" + ovh) if ovh != "" else null
			(r["row"] as Control).modulate = Color(1, 1, 1, 0.45) if bool(f["dead"]) else Color.WHITE
