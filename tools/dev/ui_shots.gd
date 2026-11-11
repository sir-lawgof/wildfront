extends Node
## UI screenshot mode (docs/UI_OVERHAUL.md section 5). Opens every menu screen and a staged in-match HUD (the
## side panel on each tab, a 5v5 fight with hitsplats and overheads, a right-click menu, an Upset! kill, the death
## recap, the scoreboard) and saves each at 1280x720, 1600x900, 1920x1080, 2560x1440, plus 1920x1080 at UI scale 150% and 200%
## and 1280x720 at 75%:
##   art/previews/ui/<size>/<name>.png   (plus <name>_grey.png for the fight, to check greyscale readability)
##   godot --path . res://tools/dev/ui_shots.tscn -- [--only menus|hud] [--sizes 1600x900,1920x1080]
## Godot can't render with --headless, so a window opens and closes by itself. Your profile is backed up
## first and restored at the end (the shots use a levelled-up test profile).

const SIZES := [[1280, 720, 1.0], [1600, 900, 1.0], [1920, 1080, 1.0], [2560, 1440, 1.0], [1920, 1080, 1.5], [1280, 720, 0.75], [1920, 1080, 2.0]]
const MENUS := ["main", "play", "ranked", "lan", "tournament", "replays", "training", "barracks_classes", "barracks_unlocks",
	"barracks_challenges", "barracks_prestige", "barracks_stats", "editor", "editor_armour", "options_gameplay", "options_controls",
	"options_display", "options_accessibility", "options_search", "patch_notes"]
const TABS := ["combat", "stats", "inventory", "equipment", "prayer", "magic", "loadouts", "quickchat", "challenges", "options", "leave"]

var main: Node
var backup: String = ""
var out_root: String
var sizes: Array = []


func _ready() -> void:
	DB.ensure_loaded()
	out_root = ProjectSettings.globalize_path("res://art/previews/ui")
	var args := OS.get_cmdline_user_args()
	var only := ""
	var i := args.find("--only")
	if i != -1 and i + 1 < args.size():
		only = args[i + 1]
	sizes = SIZES.duplicate()
	i = args.find("--sizes")
	if i != -1 and i + 1 < args.size():
		sizes = []
		for s in args[i + 1].split(","):
			var scale := 1.0
			var parts := s.split("@")
			if parts.size() > 1:
				scale = float(parts[1]) / 100.0
			var wh := parts[0].split("x")
			sizes.append([int(wh[0]), int(wh[1]), scale])
	_backup_profile()
	main = load("res://client/main.tscn").instantiate()
	add_child(main)
	await _frames(4)
	if only != "hud":
		await _menus()
	if only != "menus":
		await _hud()
	_restore_profile()
	print("UI shots done: ", out_root)
	get_tree().quit()


# ---------------------------------------------------------------- profile

func _backup_profile() -> void:
	if FileAccess.file_exists(Profile.PATH):
		backup = FileAccess.get_file_as_string(Profile.PATH)
	var p := Profile.new()
	p._defaults()
	p.data["name"] = "Adventurer"
	p.data["proving_offered"] = true
	p.data["seen_patch"] = DB.latest_patch()
	p.data["seen_tips"] = Tips.TEXT.keys()
	p.data["xp"] = {"melee": Progression.total_xp_for(22), "ranged": Progression.total_xp_for(14), "magic": Progression.total_xp_for(17)}
	var hide_body := ""
	for id in DB.items:
		if str(DB.items[id].get("slot", "")) == "body" and str(DB.items[id].get("armour_class", "")) == "hide" and hide_body == "":
			hide_body = str(id)
	p.data["custom_classes"] = [{"name": "Hybrid pker", "primary": "steel_scimitar", "secondary": ["oak_shortbow"], "armour": "set:plate:1",
		"switches": [hide_body], "perks": ["extra_rations", "rebuke", "unbound"], "spellbook": "elemental", "accessories": [], "ammo": ""}]
	p.data["settings"]["quick_prayers"] = ["ward_blades", "keen_focus_1"]
	p.save()


func _restore_profile() -> void:
	if backup != "":
		var f := FileAccess.open(Profile.PATH, FileAccess.WRITE)
		f.store_string(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.PATH))


# ---------------------------------------------------------------- capture

func _frames(n: int) -> void:
	for k in n:
		await RenderingServer.frame_post_draw


func _set_size(s: Array) -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED
	w.size = Vector2i(int(s[0]), int(s[1]))
	var prof: Profile = main.profile
	prof.data["settings"]["ui_scale"] = float(s[2])
	UiSettings.apply(prof, w)
	await _frames(3)


func _dir(s: Array) -> String:
	var d := "%dx%d%s" % [int(s[0]), int(s[1]), "" if float(s[2]) == 1.0 else "@%d" % int(float(s[2]) * 100)]
	DirAccess.make_dir_recursive_absolute(out_root.path_join(d))
	return out_root.path_join(d)


func _shot(s: Array, name: String, grey: bool = false) -> void:
	await get_tree().create_timer(0.3).timeout
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var path := _dir(s).path_join(name + ".png")
	img.save_png(path)
	if grey:
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				img.set_pixel(x, y, Color(l, l, l, 1.0))
		img.save_png(_dir(s).path_join(name + "_grey.png"))
	print("SHOT ", path)


# ---------------------------------------------------------------- menus

func _menus() -> void:
	var m: Menus = main.menus
	for s in sizes:
		await _set_size(s)
		for name in MENUS:
			match name:
				"main": m.show_main()
				"play": m.show_play()
				"ranked": m.show_ranked()
				"lan": m.show_lan()
				"tournament": m.show_tournament()
				"replays": m.show_replays()
				"training": m.show_training()
				"barracks_classes": m.show_barracks(0)
				"barracks_unlocks": m.show_barracks(1)
				"barracks_challenges": m.show_barracks(2)
				"barracks_prestige": m.show_barracks(3)
				"barracks_stats": m.show_barracks(4)
				"editor": m.show_class_editor(0)
				"editor_armour":
					m.show_class_editor(0)
					await _frames(2)
					var ed := m.current() as ClassEditorScreen
					ed._select("switch_0")
				"options_gameplay": m.show_options("gameplay")
				"options_controls": m.show_options("controls")
				"options_display": m.show_options("display")
				"options_accessibility": m.show_options("accessibility")
				"options_search":
					m.show_options("gameplay")
					await _frames(2)
					var op := m.current() as OptionsScreen
					op.search.text = "prayer"
					op._fill()
				"patch_notes": m.show_patch_notes()
			await _shot(s, "menu_" + name)
		# Results screen from a canned summary (no match needed).
		m.show_results(_fake_summary(), {"total": {"melee": 2140, "ranged": 380, "magic": 910},
			"level_ups": [{"style": "melee", "from": 22, "to": 23, "unlocks": ["Mithril scimitar", "Keen Focus II"]}],
			"challenges": {"completed": [{"name": "Wardbreaker", "xp": 500, "reward": "title:Wardbreaker"}]}})
		await _shot(s, "menu_results")


func _fake_summary() -> Dictionary:
	var rows: Array = []
	var names := ["Adventurer", "Rowena", "Bertram", "Ashka", "Kettrick", "Dunstan", "Morwen", "Grimbold", "Sable", "Ysolde"]
	for i in names.size():
		rows.append({"id": i, "name": names[i], "team": 0 if i < 5 else 1, "kills": 12 - i, "deaths": 3 + i % 4, "assists": i % 5, "damage": 1400 - i * 90, "obj": (i % 3) * 150, "bot": i > 0})
	return {"won": true, "winner": 0, "mode_name": "Clan Clash", "map": "Frostgate Ruins", "rows": rows, "my_team": 0, "my_id": 0, "scores": [50, 41],
		"xp": {"lines": [{"label": "Damage dealt (Melee)", "style": "melee", "amount": 1240}, {"label": "Kills", "style": "melee", "amount": 900}, {"label": "Match win", "style": "magic", "amount": 1000}]},
		"fight_report": {"ward_accuracy": 0.72, "incoming": 84, "ward_accuracy_by_style": {"melee": 0.85, "ranged": 0.6, "magic": 0.55}, "reaction_avg": 1.6, "reaction_samples": 12,
			"specs_used": 4, "specs_available": 7, "freeze_uptime": 0.18, "food_unused": 3, "wasted_heal": 22, "dmg_per_tick": {"melee": 2.1, "ranged": 0.4, "magic": 0.9}}}


# ---------------------------------------------------------------- staged match

func _hud() -> void:
	# One staged match per size, so the HUD is built at that size and UI scale like a real player's would be.
	for s in sizes:
		await _set_size(s)
		await _hud_at(s)


func _hud_at(s: Array) -> void:
	main._start_match({"mode": "clan_clash", "map": "frostgate_ruins", "playlist": "standard", "pre_ticks": 2, "bot_skill": 0.6})
	var mv: MatchView = main.match_view
	while mv.hud == null:
		await _frames(1)
	var sim: Sim = (mv.server as MatchServer).core.sim
	while sim.phase != "live":
		await _frames(2)
	# Stage a 5v5 brawl: everyone within a few tiles of the middle, fighting.
	var c := Vector2i(sim.map.w / 2, sim.map.h / 2)
	var spots: Array = []
	for y in range(c.y - 4, c.y + 5):
		for x in range(c.x - 5, c.x + 6):
			if sim.map.walkable(x, y):
				spots.append(Vector2i(x, y))
	var k := 0
	for f in sim.fighters.values():
		var ff: Fighter = f
		if ff.npc_kind != "":
			continue
		ff.pos = spots[(k * 7) % spots.size()]
		ff.trail = [ff.pos]
		ff.path.clear()
		ff.spawn_shield = 0
		k += 1
	var me: Fighter = sim.get_fighter(mv.my_id)
	me.active_prayers = ["ward_blades"] as Array[String]
	mv.cam_yaw = 0.3
	await get_tree().create_timer(4.0).timeout
	await _shot(s, "hud_fight", true)
	for t in TABS:
		mv.hud.show_tab(t)
		await _shot(s, "hud_tab_" + t)
	mv.hud.show_tab("inventory")
	# Right-click menu on the nearest enemy.
	var target: ActorView = null
	var my_pos: Vector3 = (mv.actors[mv.my_id] as ActorView).position
	for a in mv.actors.values():
		if mv._is_enemy(a) and a.visible and not bool(a.pub.get("dead", false)):
			if target == null or a.position.distance_to(my_pos) < target.position.distance_to(my_pos):
				target = a
	if target != null:
		mv._right_click(mv.camera.unproject_position(target.global_position + Vector3(0, 1.0, 0)))
		await _shot(s, "hud_context_menu")
		for ch in mv.hud.root.get_children():
			if ch is ContextMenu:
				ch.queue_free()
	mv.hud.show_scoreboard(true)
	await _shot(s, "hud_scoreboard")
	mv.hud.show_scoreboard(false)
	mv.hud.toggle_pause()
	await _shot(s, "hud_pause")
	mv.hud.toggle_pause()
	# Skill Over Level S5: a level-6 you beats a level-38 enemy (kill feed levels, Upset! banner, underdog XP).
	var killer := -1
	for f in sim.fighters.values():
		if (f as Fighter).team != me.team and (f as Fighter).npc_kind == "":
			killer = (f as Fighter).id
	var big := sim.get_fighter(killer)
	me.combat_level = 6
	big.combat_level = 38
	sim.deal_damage(big, 999, me.id, "melee", {"weapon": "Bronze scimitar"})
	await get_tree().create_timer(0.7).timeout
	await _shot(s, "hud_upset")
	await get_tree().create_timer(5.5).timeout  # the enemy respawns (it's the killer below)
	# Death recap last (it needs you dead). Staged as an upset the other way round: a level 6 beats your level 38.
	me.combat_level = 38
	big.combat_level = 6
	for d in [14, 9, 22]:
		sim.deal_damage(me, d, killer, "melee", {"weapon": "Steel scimitar"})
	sim.deal_damage(me, 999, killer, "ranged", {"weapon": "Oak shortbow"})
	await get_tree().create_timer(1.5).timeout
	await _shot(s, "hud_death_recap")
	mv._finish(true)
	while main.match_view != null:
		await _frames(2)
	await _frames(4)
