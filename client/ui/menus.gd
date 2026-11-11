class_name Menus
extends Control
## Front-end router (GDD 10 Menus, UI_OVERHAUL UI6). Every screen is its own script in client/ui/screens/
## and draws one standard UiWindow over a slowly panning live map. Shared menu state lives here: the
## profile, the Play settings, private-match rules and the LAN session.

signal start_match(cfg: Dictionary)
signal watch_replay(path: String)
signal quit_game

const BACKDROP_MAPS := ["frostgate_ruins", "ember_outpost", "mirewatch_keep", "castle_courtyard"]

var profile: Profile
var sfx: Sfx
var net: NetSession
var play_cfg := {"mode": "clan_clash", "map": "frostgate_ruins", "playlist": "standard"}
var private_rules := {"on": false, "bots": true, "spectate": false, "score": 0, "time_min": 0, "mutators": []}
var backdrop: MenuBackdrop
var _body: Control
var _screen: MenuScreen


func setup(p: Profile, s: Sfx) -> void:
	profile = p
	sfx = s
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	apply_theme()
	var bg := ColorRect.new()
	bg.color = Color("1e1912")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--no-backdrop"):
		backdrop = MenuBackdrop.new()
		add_child(backdrop)
		var day := int(Time.get_unix_time_from_system() / 86400)
		backdrop.setup(str(BACKDROP_MAPS[day % BACKDROP_MAPS.size()]))
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.04, 0.02, 0.38)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	var saved = profile.data.get("play_cfg", {})
	if saved is Dictionary and DB.modes["modes"].has(str(saved.get("mode", ""))):
		for k in ["mode", "map", "playlist"]:
			if saved.has(k):
				play_cfg[k] = str(saved[k])


## Rebuilds the theme (after a text-size / font / colour-blind change) and applies it.
func apply_theme() -> void:
	theme = UITheme.get_theme()


## Kit buttons already click (UITheme.click); kept so screens can call it for non-button actions.
func click() -> void:
	pass


func current() -> MenuScreen:
	return _screen


func _open(s: MenuScreen) -> MenuScreen:
	for c in _body.get_children():
		c.queue_free()
	_screen = s
	s.setup(self)
	_body.add_child(s)
	s.build()
	return s


## Closes the first-launch offer if a match starts while it's open (kept for main.gd).
func close_popups() -> void:
	pass


# ================================================================ screens

func show_main() -> void:
	_open(MainScreen.new())


func show_play() -> void:
	_open(PlayScreen.new())


func show_ranked() -> void:
	_open(RankedScreen.new())


func show_lan() -> void:
	_open(LanScreen.new())


func show_tournament() -> void:
	_open(TournamentScreen.new())


func show_replays() -> void:
	_open(ReplaysScreen.new())


func show_training() -> void:
	_open(TrainingScreen.new())


func show_barracks(tab_idx: int = 0) -> void:
	var b := BarracksScreen.new()
	b.start_tab = tab_idx
	_open(b)


func show_class_editor(slot: int, override: Dictionary = {}) -> void:
	var e := ClassEditorScreen.new()
	e.slot = slot
	e.override = override
	_open(e)


func show_options(category: String = "gameplay") -> void:
	var o := OptionsScreen.new()
	o.category = category
	_open(o)


func show_patch_notes(only_mine: bool = false) -> void:
	var p := PatchNotesScreen.new()
	p.only_mine = only_mine
	_open(p)


func show_results(summary: Dictionary, applied: Dictionary) -> void:
	if summary.has("replay_view"):
		show_replays()
		return
	var r := ResultsScreen.new()
	r.summary = summary
	r.applied = applied
	_open(r)


func apply_tournament_result(summary: Dictionary) -> void:
	TournamentScreen.apply_result(summary, net)


# ================================================================ shared helpers

func save_play_cfg() -> void:
	profile.data["play_cfg"] = play_cfg.duplicate()
	profile.save()


## The match config from the Play settings, including private-match rules when they're on.
func match_cfg() -> Dictionary:
	var cfg := play_cfg.duplicate(true)
	cfg["bot_skill"] = float(profile.setting("bot_skill"))
	if bool(profile.setting("short_countdown")):
		cfg["pre_ticks"] = 5
	if bool(private_rules["on"]):
		var p := {"bots": bool(private_rules["bots"]), "spectate": bool(private_rules["spectate"]), "mutators": (private_rules["mutators"] as Array).duplicate()}
		var elim := str(DB.modes["modes"][cfg["mode"]].get("type", "")) == "elimination"
		if int(private_rules["score"]) > 0:
			p["rounds_to_win" if elim else "score_limit"] = int(private_rules["score"])
		if int(private_rules["time_min"]) > 0:
			p["round_time_s" if elim else "time_limit_s"] = int(private_rules["time_min"]) * 60
		cfg["private"] = p
	return cfg


## One click from the main menu: the last-used mode (Clan Clash by default) against bots.
func quick_play() -> void:
	click()
	start_match.emit(match_cfg())


func training_cfg(tid: String) -> Dictionary:
	var f := Training.find(tid)
	return {"training": tid, "mode": "duel" if str(f.get("kind", "")) == "exam" else "training", "map": str(DB.training.get("map", "castle_courtyard")), "pre_ticks": 5}


static func loadout_text(lo: Dictionary) -> String:
	var eq: Dictionary = lo["equipment"]
	var parts: Array = []
	for s in ["weapon", "ammo", "head", "body", "legs", "shield", "hands", "feet", "neck", "cape", "ring"]:
		if str(eq.get(s, "")) != "":
			parts.append(str(DB.item(str(eq[s]))["name"]))
	var inv := {}
	for e in lo["inventory"]:
		if e != null:
			var nm := str(DB.item(str(e["id"]))["name"])
			inv[nm] = int(inv.get(nm, 0)) + 1
	var invp: Array = []
	for k in inv:
		invp.append("%dx %s" % [inv[k], k] if int(inv[k]) > 1 else k)
	var perks: Array = []
	for p in lo["perks"]:
		perks.append(str(DB.perks[p]["name"]))
	var spell := ""
	if str(lo.get("autocast", "")) != "":
		spell = "\nAutocast: " + str(DB.spells[lo["autocast"]]["name"])
	return "Wearing: %s\nCarrying (full pack): %s%s\nPerks: %s" % [", ".join(parts), ", ".join(invp), spell, ", ".join(perks)]


static func pct(x: float) -> String:
	return "-" if x < 0.0 else "%d%%" % int(round(x * 100.0))


## U6 post-match fight report as BBCode.
static func fight_report_text(r: Dictionary) -> String:
	if r.is_empty():
		return ""
	var t := "[b][color=#ff981f]Fight report[/color][/b]\n"
	t += "Ward accuracy: [b]%s[/b] of %d incoming hits" % [pct(float(r["ward_accuracy"])), int(r["incoming"])]
	var by: Dictionary = r.get("ward_accuracy_by_style", {})
	var bits: Array = []
	for s in ["melee", "ranged", "magic"]:
		if float(by.get(s, -1.0)) >= 0.0:
			bits.append("[color=#%s]%s %s[/color]" % [UiStyle.hex(s), s.capitalize(), pct(float(by[s]))])
	if not bits.is_empty():
		t += "  (" + ", ".join(bits) + ")"
	t += "\n"
	if float(r["reaction_avg"]) >= 0.0:
		t += "Ward reaction after an enemy switched style: %.1f ticks (%d switches)\n" % [float(r["reaction_avg"]), int(r["reaction_samples"])]
	t += "Special attacks: %d used of about %d available   Freeze uptime: %s\n" % [int(r["specs_used"]), int(r["specs_available"]), pct(float(r["freeze_uptime"]))]
	t += "Food left unused at death: %d   Healing wasted: %d\n" % [int(r["food_unused"]), int(r["wasted_heal"])]
	var dpt: Dictionary = r.get("dmg_per_tick", {})
	t += "Damage per tick: [color=#%s]melee %.2f[/color]  [color=#%s]ranged %.2f[/color]  [color=#%s]magic %.2f[/color]\n" % [UiStyle.hex("melee"), float(dpt.get("melee", 0)), UiStyle.hex("ranged"), float(dpt.get("ranged", 0)), UiStyle.hex("magic"), float(dpt.get("magic", 0))]
	t += "[color=#ffd23f]Tip: %s[/color]\n" % CombatLog.tip(r)
	return t
