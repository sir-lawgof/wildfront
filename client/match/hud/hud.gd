class_name Hud
extends CanvasLayer
## In-match HUD (GDD 10, docs/UI_OVERHAUL.md). Coordinates the panels; each panel is its own script:
##   OSRS layer: MinimapCluster (round minimap, compass, orbs, XP drops; top right), SidePanel (icon tabs,
##   bottom right), ChatBox (bottom left), mouseover text (top left), WorldOverlay (hitsplats, overheads).
##   CoD layer: ScoreBar (top centre), KillFeed (under the mouseover text), CenterMessages (banners, prompts,
##   XP pop-ups), Scoreboard (Tab). Plus DeathRecap, TrainingPanel, SpectatorOverlay and PauseMenu.
## Panels update from snapshots once per tick and only touch what changed. Sends intents via `intent`.

signal intent(data: Dictionary)
signal spell_target_mode(spell_id: String)
signal leave_requested
signal class_change(key: String)
signal streak_requested(id: String)
signal face_north

var profile: Profile
var sfx: Sfx
var keys: Keybinds
var snap: Dictionary = {}
var me: Dictionary = {}
var my_id: int = -1
var my_team: int = 0
var ffa: bool = false
var names: Dictionary = {}
var teams: Dictionary = {}
var spectating: bool = false

var root: Control
var side_panel: SidePanel
var cluster: MinimapCluster
var chat: ChatBox
var score_bar: ScoreBar
var mouseover: RichTextLabel
var kill_feed: KillFeed
var center: CenterMessages
var recap: DeathRecap
var training: TrainingPanel
var spec_overlay: SpectatorOverlay
var scoreboard: Scoreboard
var pause: PauseMenu
var overlay: WorldOverlay
var _tick_dot: ColorRect
var _fade: Array = []
var _opacity: float = 1.0
var _mouseover_last: String = ""
var _top_left: VBoxContainer

var minimap: Minimap:
	get:
		return cluster.minimap if cluster != null else null


func setup(p: Profile, s: Sfx, first: Dictionary, map: MapGrid, k: Keybinds = null) -> void:
	profile = p
	sfx = s
	keys = k if k != null else Keybinds.from_profile(p)
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)
	me = first.get("me", {})
	my_id = int(me.get("id", -1))
	my_team = int(me.get("team", 0))
	ffa = bool(first.get("ffa", str(first.get("mode_type", "")) == "ffa"))
	overlay = WorldOverlay.new()
	root.add_child(overlay)
	score_bar = ScoreBar.new()
	score_bar.setup(self)
	root.add_child(score_bar)
	var tl := VBoxContainer.new()
	_top_left = tl
	tl.position = Vector2(10, 6)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_theme_constant_override("separation", 4)
	root.add_child(tl)
	mouseover = UITheme.rich("", 17)
	mouseover.autowrap_mode = TextServer.AUTOWRAP_OFF
	mouseover.custom_minimum_size = Vector2(520, 0)
	mouseover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouseover.add_theme_constant_override("outline_size", 5)
	mouseover.add_theme_color_override("font_outline_color", Color.BLACK)
	tl.add_child(mouseover)
	kill_feed = KillFeed.new()
	tl.add_child(kill_feed)
	cluster = MinimapCluster.new()
	root.add_child(cluster)
	cluster.setup(map, int(profile.setting("minimap_size")), keys)
	cluster.minimap.my_id = my_id
	cluster.minimap.my_team = my_team
	cluster.minimap.ffa = ffa
	cluster.walk_to.connect(func(t): intent.emit({"type": "move", "x": t.x, "y": t.y}))
	cluster.face_north.connect(func(): face_north.emit())
	cluster.orb_action.connect(_on_orb)
	cluster.orb_menu.connect(_on_orb_menu)
	side_panel = SidePanel.new()
	side_panel.anchor_left = 1.0
	side_panel.anchor_right = 1.0
	side_panel.anchor_top = 1.0
	side_panel.anchor_bottom = 1.0
	side_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	side_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	side_panel.offset_right = -6
	side_panel.offset_bottom = -6
	root.add_child(side_panel)
	side_panel.setup(self)
	chat = ChatBox.new()
	chat.anchor_top = 1.0
	chat.anchor_bottom = 1.0
	chat.grow_vertical = Control.GROW_DIRECTION_BEGIN
	chat.offset_left = 6
	chat.offset_bottom = -6
	chat.custom_minimum_size = Vector2(UiStyle.n("chat", "width", 500), UiStyle.n("chat", "height", 176))
	chat.quick_keys = {"Freeze them!": keys.hint("quick_chat_1"), "Spec now!": keys.hint("quick_chat_2"), "Falling back!": keys.hint("quick_chat_3")}
	chat.quick_chat.connect(say)
	chat.collapse_toggled.connect(func(c): chat.custom_minimum_size.y = 0.0 if c else UiStyle.n("chat", "height", 176); chat.reset_size())
	root.add_child(chat)
	training = TrainingPanel.new()
	training.setup()
	root.add_child(training)
	recap = DeathRecap.new()
	recap.setup(self)
	root.add_child(recap)
	spec_overlay = SpectatorOverlay.new()
	spec_overlay.setup(self)
	root.add_child(spec_overlay)
	_tick_dot = ColorRect.new()
	_tick_dot.color = Color(1.0, 0.85, 0.25, 0.0)
	_tick_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick_dot.anchor_left = 0.5
	_tick_dot.anchor_right = 0.5
	_tick_dot.offset_left = -9
	_tick_dot.offset_right = 9
	_tick_dot.offset_top = 72
	_tick_dot.offset_bottom = 90
	root.add_child(_tick_dot)
	center = CenterMessages.new()
	root.add_child(center)
	scoreboard = Scoreboard.new()
	scoreboard.setup(self)
	root.add_child(scoreboard)
	pause = PauseMenu.new()
	pause.setup(self)
	root.add_child(pause)
	_fade = [side_panel, chat, cluster]
	settings_changed()
	root.resized.connect(_layout)
	_layout.call_deferred()
	chat_line("[color=#0a2aa8]Welcome to Wildfront.[/color] Left-click to walk or attack. Right-click anything for options.", "system")
	update(first)
	side_panel.show_tab("inventory", true)
	_first_tip.call_deferred()


## Keeps the panels from overlapping on small screens or big UI scales: the side panel and chat shrink to
## fit, and the XP counter moves under the minimap when the top bar needs the room.
func _layout() -> void:
	var vs := root.size
	if vs.x <= 0 or side_panel == null:
		return
	# Score bar: centred, unless that would run into the minimap / orbs.
	var sbw := score_bar.size.x
	var right_limit := vs.x - cluster.size.x - 70.0
	var cx := clampf(vs.x / 2.0, sbw / 2.0 + 6.0, maxf(sbw / 2.0 + 6.0, right_limit - sbw / 2.0))
	score_bar.offset_left = cx - vs.x / 2.0 - sbw / 2.0
	score_bar.offset_right = cx - vs.x / 2.0 + sbw / 2.0
	# Mouseover text and kill feed drop under the score bar when the bar had to slide into their corner.
	var sb_left := cx - sbw / 2.0
	_top_left.position.y = 6.0 if sb_left > 300.0 else score_bar.size.y + 10.0
	var free := vs.x / 2.0 - score_bar.size.x / 2.0
	var xp_left := cluster.size.x + 150.0 < free
	cluster.xp.position = cluster.xp_home if xp_left else Vector2(cluster.size.x - 150.0, cluster.size.y - 4.0)
	var cl_bottom := cluster.size.y + (0.0 if xp_left else 28.0)
	var sp_size := side_panel.get_combined_minimum_size()
	var k := clampf((vs.y - cl_bottom - 10.0) / maxf(sp_size.y, 1.0), 0.6, 1.0)
	side_panel.pivot_offset = sp_size
	side_panel.scale = Vector2(k, k)
	var chat_w := minf(UiStyle.n("chat", "width", 500), vs.x - sp_size.x * k - 24.0)
	var chat_h := minf(UiStyle.n("chat", "height", 176), vs.y * 0.24)
	if not chat.collapsed:
		chat.custom_minimum_size = Vector2(maxf(chat_w, 260.0), chat_h)
	chat.size = chat.custom_minimum_size


func _first_tip() -> void:
	Tips.show_once(profile, "hud_first_match", root, chat.get_global_rect())


# ================================================================ helpers used by panels

func click_sound() -> void:
	UITheme.click()


func say(text: String) -> void:
	intent.emit({"type": "chat", "text": text})


func team_name(t: int) -> String:
	if spectating:
		return "Blue team" if t == 0 else "Red team"
	return "Your team" if t == my_team else "Enemy team"


func color_hex(t: int) -> String:
	if spectating:
		return (UiStyle.ally() if t == 0 else UiStyle.enemy()).to_html(false)
	return UITheme.team_color(t, my_team, ffa and t != my_team).to_html(false)


func settings_changed() -> void:
	overlay.show_team_names = profile.setting("names_teammates") != false
	cluster.xp.enabled = profile.setting("xp_drops") != false
	UiStyle.reduce_motion = profile.setting("reduce_motion") == true
	_opacity = clampf(float(profile.setting("hud_opacity") if profile.setting("hud_opacity") != null else 1.0), 0.35, 1.0)


func open_context(entries: Array, at: Vector2) -> void:
	ContextMenu.open(root, entries, at, _on_context)


func _on_context(e: Dictionary) -> void:
	var it: Dictionary = e.get("intent", {})
	if not it.is_empty():
		intent.emit(it)
	var args: Dictionary = e.get("args", {})
	match str(e.get("action", "")):
		"examine_item":
			var item := DB.item(str(args["id"]))
			chat_line("%s: %s" % [item.get("name", "?"), ", ".join(RulesInfo.item_lines(item))], "game")
		"examine_prayer":
			chat_line("%s: %s" % [DB.prayers[args["id"]]["name"], ", ".join(RulesInfo.prayer_lines(str(args["id"]), int((me.get("bonuses", {}) as Dictionary).get("prayer", 0))))], "game")
		"examine_spell":
			chat_line("%s: %s" % [DB.spells[args["id"]]["name"], ", ".join(RulesInfo.spell_lines(str(args["id"]), float((me.get("bonuses", {}) as Dictionary).get("dmg_magic", 0))))], "game")
		"examine_player":
			for f in snap.get("fighters", []):
				if int(f["id"]) == int(args["id"]):
					var w := DB.item(str((f.get("eq", {}) as Dictionary).get("weapon", "")))
					chat_line("%s: combat level %d, wielding %s." % [f["name"], int(f["cl"]), str(w.get("name", "nothing"))], "game")
		"quick_prayer":
			toggle_quick_member(str(args["id"]))
		"target_spell":
			spell_target_mode.emit(str(args["id"]))


# ---- quick prayers (prayer orb) and gear presets

func quick_prayers() -> Array:
	var q = profile.setting("quick_prayers")
	return q if q is Array else []


func toggle_quick_member(pid: String) -> void:
	var q := quick_prayers().duplicate()
	if q.has(pid):
		q.erase(pid)
	else:
		# Prayers that share a group replace each other, like activating them would.
		var groups: Array = DB.prayers.get(pid, {}).get("groups", [])
		for other in q.duplicate():
			for g in groups:
				if (DB.prayers.get(other, {}).get("groups", []) as Array).has(g):
					q.erase(other)
		q.append(pid)
	profile.set_setting("quick_prayers", q)
	side_panel.refresh(me, snap)


func toggle_quick_prayers() -> void:
	var active: Array = me.get("prayers", [])
	if not active.is_empty():
		intent.emit({"type": "prayers_off"})
		return
	var q := quick_prayers()
	if q.is_empty():
		chat_line("No quick prayers yet: right-click prayers in the Prayer tab to add them.", "system")
		side_panel.show_tab("prayer")
		return
	var unl: Array = me.get("unlocked_prayers", [])
	for p in q:
		if unl.has(p):
			intent.emit({"type": "prayer", "id": p})


func presets() -> Dictionary:
	if not profile.data.has("presets"):
		profile.data["presets"] = {}
	var cls := str(profile.data.get("selected_class", "warrior"))
	if not (profile.data["presets"] as Dictionary).has(cls):
		profile.data["presets"][cls] = {}
	var d: Dictionary = profile.data["presets"][cls]
	# Presets were keyed by letter before keys became rebindable; move them to the action ids.
	for pair in [["V", "preset_1"], ["B", "preset_2"], ["N", "preset_3"]]:
		if d.has(pair[0]) and not d.has(pair[1]):
			d[pair[1]] = d[pair[0]]
	return d


func preset_ids(action: String) -> Array:
	return presets().get(action, [])


func equip_preset(action: String) -> void:
	var ids := preset_ids(action)
	if ids.is_empty():
		chat_line("No gear preset here yet: equip a set and press Shift+%s (or Save in the Loadouts tab)." % keys.hint(action), "system")
	else:
		intent.emit({"type": "equip_set", "ids": ids})


func save_preset(action: String) -> void:
	var eq: Dictionary = me.get("equipment", {})
	var ids: Array = []
	for slot in eq:
		if str(eq[slot]) != "":
			ids.append(str(eq[slot]))
	presets()[action] = ids
	profile.save()
	chat_line("Gear preset %s saved (%d items)." % [keys.hint(action), ids.size()], "system")
	side_panel.refresh(me, snap)


func _on_orb(which: String) -> void:
	match which:
		"prayer":
			toggle_quick_prayers()
		"run":
			intent.emit({"type": "run"})
		"spec":
			intent.emit({"type": "spec"})
		"hp":
			side_panel.show_tab("inventory")
	click_sound()


func _on_orb_menu(which: String, pos: Vector2) -> void:
	var e: Array = []
	match which:
		"prayer":
			e.append(ContextEntries.entry("Activate" if (me.get("prayers", []) as Array).is_empty() else "Deactivate", "[color=#8fd8ff]Quick prayers[/color]", "Quick prayers", {}, "orb_quick"))
			e.append(ContextEntries.entry("Set up", "[color=#8fd8ff]Quick prayers[/color]", "Quick prayers", {}, "orb_setup"))
		"run":
			e.append(ContextEntries.entry("Toggle run", "", "", {"type": "run"}))
		"spec":
			e.append(ContextEntries.entry("Use", "[color=#ff9040]Special attack[/color]", "Special attack", {"type": "spec"}))
		_:
			return
	e.append(ContextEntries.cancel())
	ContextMenu.open(root, e, pos, func(x):
		var it: Dictionary = x.get("intent", {})
		if not it.is_empty():
			intent.emit(it)
		elif str(x["action"]) == "orb_quick":
			toggle_quick_prayers()
		elif str(x["action"]) == "orb_setup":
			side_panel.show_tab("prayer"))


# ================================================================ pause / scoreboard / prompts

func toggle_pause() -> void:
	if pause.is_open():
		pause.close()
	else:
		pause.open()


func is_paused() -> bool:
	return pause.is_open()


func show_scoreboard(on: bool) -> void:
	scoreboard.visible = on
	if on:
		scoreboard.fill(snap)


func flash_center(text: String, sub: String = "", secs: float = 2.0) -> void:
	center.flash(text, sub, secs)


func set_prompt(text: String) -> void:
	center.set_prompt(text)


## Top-left mouseover text (OSRS): the left-click action, plus how many other options right-click has.
func set_mouseover(bb: String, more: int = 0) -> void:
	var t := bb
	if bb != "" and more > 0:
		t += " [color=#c8c0a8]/ %d more option%s[/color]" % [more, "" if more == 1 else "s"]
	if t != _mouseover_last:
		_mouseover_last = t
		mouseover.text = t


func chat_line(bb: String, ch: String = "game") -> void:
	if ch == "system" and not bb.begins_with("[color"):
		bb = "[color=#%s]%s[/color]" % [UiStyle.hex("chat_system"), bb]
	chat.add(ch, bb)


func pulse_tick() -> void:
	_tick_dot.color.a = 0.95
	create_tween().tween_property(_tick_dot, "color:a", 0.0, 0.45)


func show_tab(id: String) -> void:
	side_panel.show_tab(id)


# ================================================================ updates

func update(s: Dictionary) -> void:
	snap = s
	me = s.get("me", {})
	for f in s.get("fighters", []):
		names[int(f["id"])] = str(f["name"]) + (" [BOT]" if bool(f.get("bot", false)) else "")
		teams[int(f["id"])] = int(f["team"])
	if me.is_empty():
		if bool(s.get("spectator", false)):
			_update_spectator(s)
		return
	side_panel.refresh(me, s)
	cluster.orb("hp").set_value(int(me["hp"]), int(me["max_hp"]))
	cluster.orb("prayer").set_value(int(me["prayer"]), int(DB.rule("max_prayer", 99)))
	cluster.orb("prayer").set_active(not (me["prayers"] as Array).is_empty())
	cluster.orb("run").set_value(int(me["run"]), 100)
	cluster.orb("run").set_active(bool(me["running"]))
	cluster.orb("spec").set_value(int(me["spec"]), 100)
	cluster.orb("spec").set_active(bool(me["spec_armed"]))
	cluster.minimap.update_snap(s, int(s["tick"]))
	score_bar.refresh(s)
	_update_center()
	if scoreboard.visible:
		scoreboard.fill(s)
	for e in s.get("events", []):
		_on_event(e)


func _update_center() -> void:
	var phase := str(snap.get("phase", ""))
	if phase == "pre":
		var secs := int(ceil(RulesInfo.seconds(int(snap.get("phase_ticks", 0)))))
		var first := int(snap.get("round", 1)) <= 1
		var sub := ""
		if first:
			sub = "Set your prayers and gear.  Press %s when ready." % keys.hint("ready")
			if not spectating:
				sub += "\n" + _lobby_line()
		center.flash("Match starts in %d" % secs if first else "Round %d in %d" % [int(snap.get("round", 1)), secs], sub, 0.0)
		return
	if phase == "over":
		return
	recap.show_recap(me.get("recap", {}) if bool(me.get("dead", false)) else {})
	training.show_training(snap.get("training", {}))
	if bool(me.get("dead", false)):
		if str(snap.get("mode_type", "")) == "elimination":
			center.flash("Eliminated", "Wait for the next round.", 0.0)
		else:
			center.flash("Oh dear, you are dead!", "Respawn in %d s. Change class in the Loadouts tab (%s)." % [int(ceil(RulesInfo.seconds(int(me.get("respawn", 0))))), keys.hint("tab_loadouts")], 0.0)
		return
	if center.sticky:
		center.clear()


## U3: "Your gear: tier X, lobby average: tier Y" and the lobby's combat-level range.
func _lobby_line() -> String:
	var mine := 0.0
	var sum := 0.0
	var n := 0
	var lo := 999
	var hi := 0
	for f in snap.get("fighters", []):
		if str(f.get("npc", "")) != "":
			continue
		var gt := float(f.get("gear_tier", 1.0))
		sum += gt
		n += 1
		lo = mini(lo, int(f["cl"]))
		hi = maxi(hi, int(f["cl"]))
		if int(f["id"]) == my_id:
			mine = gt
	if n == 0:
		return ""
	return "Your gear: tier %.1f   ·   lobby average: tier %.1f   ·   combat levels %d-%d" % [mine, sum / n, lo, hi]


func _update_spectator(s: Dictionary) -> void:
	if not spectating:
		spectating = true
		side_panel.visible = false
		for k in cluster.orbs:
			(cluster.orbs[k] as Control).visible = false
		cluster.xp.visible = false
	cluster.minimap.update_snap(s, int(s["tick"]))
	score_bar.refresh(s)
	if scoreboard.visible:
		scoreboard.fill(s)
	for e in s.get("events", []):
		_on_event(e)
	spec_overlay.refresh(s)


func _process(_delta: float) -> void:
	if root == null:
		return
	# Semi-transparent side panel / chat / minimap until hovered (Options: HUD opacity).
	if _opacity < 0.999:
		var mp := root.get_global_mouse_position()
		for n in _fade:
			var c: Control = n
			var a := 1.0 if c.get_global_rect().grow(8).has_point(mp) else _opacity
			if absf(c.modulate.a - a) > 0.01:
				c.modulate.a = lerpf(c.modulate.a, a, 0.35)
	elif not _fade.is_empty() and (_fade[0] as Control).modulate.a < 0.999:
		for n in _fade:
			(n as Control).modulate.a = 1.0


func _name_bb(fid: int) -> String:
	if not names.has(fid):
		return "?"
	var c := "ffff00" if fid == my_id else color_hex(int(teams.get(fid, 0)))
	var ally := (int(teams.get(fid, 0)) == 0) if spectating else (not ffa and int(teams.get(fid, 0)) == my_team)
	return "%s[color=#%s]%s[/color]" % [UITheme.img_bb("team_ally" if ally or fid == my_id else "team_enemy", 16), c, names[fid]]


func _on_event(e: Dictionary) -> void:
	match str(e.get("type", "")):
		"kill":
			var k := int(e["killer"])
			var v := int(e["victim"])
			var st := str(e.get("style", ""))
			var icon := UITheme.img_bb(UiStyle.style_icon(st) if DB.STYLES.has(st) else "skull", 18)
			# Skill Over Level: show both combat levels when the gap is big ("Ketrik (lvl 6) defeated Rowena (lvl 38)").
			var kcl := int(e.get("killer_cl", 0))
			var vcl := int(e.get("victim_cl", 0))
			var show_lv := kcl > 0 and absi(vcl - kcl) >= int(DB.levels["xp"].get("upset_gap", 10))
			var klv := (" [color=#c8bca0](lvl %d)[/color]" % kcl) if show_lv else ""
			var vlv := (" [color=#c8bca0](lvl %d)[/color]" % vcl) if show_lv else ""
			if k == -1 or k == v:
				kill_feed.add("%s  %s [color=#aaaaaa]died[/color]" % [UITheme.img_bb("skull", 18), _name_bb(v)])
			elif bool(e.get("upset", false)):
				kill_feed.add("%s%s [color=#ffd23f]defeated[/color] %s%s  %s" % [_name_bb(k), klv, _name_bb(v), vlv, icon])
			else:
				kill_feed.add("%s%s  %s [color=#c8bca0]%s[/color]  %s%s" % [_name_bb(k), klv, icon, str(e.get("weapon", "")), _name_bb(v), vlv])
			if k == my_id and v != my_id:
				sfx.play("kill")
				var amt := int(DB.levels["xp"].get("kill", 100)) + int(e.get("underdog_xp", 0))
				cluster.xp.add(st if DB.STYLES.has(st) else "combat", amt)
				center.popup_xp(amt)
				if bool(e.get("upset", false)):
					center.flash("Upset!", "You beat a level %d  (+%d underdog XP)" % [vcl, int(e.get("underdog_xp", 0))], 2.5)
					sfx.play("streak")
				else:
					center.flash("", "You killed %s" % names.get(v, "?"), 1.5)
			if v == my_id:
				sfx.play("death")
		"msg":
			chat_line("[color=#%s]%s[/color]" % [UiStyle.hex("chat_game"), str(e["text"])], "game")
		"chat":
			var mine := int(e.get("team", -1)) == my_team and not ffa
			var ch := "team" if mine else "public"
			chat_line("[color=#%s]%s:[/color] [color=#%s]%s[/color]" % [UiStyle.hex("chat_name"), e["name"], UiStyle.hex("chat_team" if mine else "chat_enemy"), e["text"]], ch)
		"streak_ready":
			if int(e["id"]) == my_id:
				var sd: Dictionary = DB.streaks[str(e["reward"])]
				center.flash(str(sd["name"]) + " ready!", "Press %s to use" % keys.hint("streak_" + str(e["reward"])), 3.0)
				sfx.play("streak")
		"streak_used":
			var sd: Dictionary = DB.streaks.get(str(e["reward"]), {})
			chat_line("%s used [color=#800000]%s[/color]." % [_name_bb(int(e["id"])), sd.get("name", "?")], "game")
			if str(e["reward"]) == "meteor_strike":
				sfx.play("streak", 0.6, 0.8)
		"first_blood":
			kill_feed.add("[color=#ff8040]First blood:[/color] %s" % _name_bb(int(e["id"])))
		"capture":
			kill_feed.add("%s %s captured obelisk %s" % [UITheme.img_bb("obelisk", 18), "[color=#%s]%s[/color]" % [color_hex(int(e["team"])), team_name(int(e["team"]))], e["name"]])
			if int(e["team"]) == my_team and not spectating:
				var amt := int(DB.levels["xp"].get("capture", 150))
				cluster.xp.add("combat", amt)
				center.popup_xp(amt)
		"round_end":
			var w := int(e["winner"])
			center.flash("Round won!" if w == my_team else ("Round drawn" if w < 0 else "Round lost"), "", 3.0)
			if w == my_team:
				sfx.play("level_up", 0.6)
		"phase":
			if str(e["phase"]) == "live":
				center.flash("FIGHT!", "", 1.2)
				sfx.play("go")
		"splat":
			# XP drops for damage you dealt to an enemy (same per-damage rate the server pays out).
			if int(e.get("src", -1)) == my_id and int(e["target"]) != my_id and str(e.get("kind", "")) == "hit" and int(e["amount"]) > 0:
				var st := str(e.get("style", ""))
				if not DB.STYLES.has(st):
					st = "combat"
				cluster.xp.add(st, int(e["amount"]) * int(DB.levels["xp"].get("per_damage", 4)))
