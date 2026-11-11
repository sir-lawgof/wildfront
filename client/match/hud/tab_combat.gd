class_name TabCombat
extends SideTab
## Combat: weapon name and category, attack-style buttons, auto retaliate, the special attack bar,
## perk abilities and kill-streak rewards (laid out like OSRS's combat options).

var weapon_lbl: Label
var cat_lbl: Label
var stance_btns: Dictionary = {}
var retaliate: Button
var spec_bar: ProgressBar
var spec_lbl: Label
var ability: Label
var streak_box: HBoxContainer
var _streak_cache: Array = []
var _key: String = ""

## Button labels are short so they fit the side panel at every UI scale; the tooltip names the stance in full.
const STANCES := {"accurate": ["Accurate", "+%d accuracy level"], "aggressive": ["Aggressive", "+%d strength level"], "defensive": ["Defensive", "+%d defence level"]}
const SHORT := {"accurate": "Accur.", "aggressive": "Aggr.", "defensive": "Def."}


func build() -> void:
	weapon_lbl = UITheme.label("", 17, UITheme.YELLOW)
	weapon_lbl.clip_text = true
	weapon_lbl.custom_minimum_size.x = 10
	add_child(weapon_lbl)
	cat_lbl = small("", UITheme.DIM)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 3)
	add_child(grid)
	var b := int(DB.rule("stance_bonus", 3))
	# One size for all three: the largest that fits the full words; short words only if none does.
	var fsz := UiStyle.fs(13)
	var use_short := false
	while _widest(fsz) > 58.0 and fsz > UiStyle.fs(11):
		fsz -= 1
	if _widest(fsz) > 58.0:
		use_short = true
	for s in STANCES:
		var btn := Button.new()
		btn.text = str(SHORT[s]) if use_short else str(STANCES[s][0])
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 46)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", fsz)
		btn.tooltip_text = "%s: %s" % [STANCES[s][0], STANCES[s][1] % b]
		btn.pressed.connect(func(): hud.intent.emit({"type": "stance", "stance": s}); hud.click_sound())
		grid.add_child(btn)
		stance_btns[s] = btn
	retaliate = UITheme.button("Auto retaliate: On", func(): hud.intent.emit({"type": "retaliate"}))
	retaliate.tooltip_text = "Fight back automatically when attacked"
	add_child(retaliate)
	var sh := HBoxContainer.new()
	add_child(sh)
	sh.add_child(UITheme.icon_rect("orb_spec", 20))
	sh.add_child(UITheme.label("Special attack (%s)" % hud.keys.hint("spec"), 15, UITheme.GOLD))
	spec_bar = ProgressBar.new()
	spec_bar.max_value = 100
	spec_bar.show_percentage = false
	spec_bar.custom_minimum_size = Vector2(0, 26)
	spec_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	spec_bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	spec_bar.add_theme_stylebox_override("fill", UiArt.box("bar_fill", 0, UiStyle.c("orb_spec")))
	spec_bar.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hud.intent.emit({"type": "spec"}))
	add_child(spec_bar)
	spec_lbl = UITheme.label("", 14)
	spec_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spec_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spec_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spec_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	spec_bar.add_child(spec_lbl)
	ability = small("")
	heading("Kill streak rewards", UITheme.GOLD, 15)
	streak_box = HBoxContainer.new()
	add_child(streak_box)


func refresh(me: Dictionary, _snap: Dictionary) -> void:
	var w := DB.item(str(me.get("equipment", {}).get("weapon", "")))
	var perks: Array = me.get("perks", [])
	var key := "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [w.get("name", ""), me.get("stance"), me.get("retaliate"), me.get("spec"), me.get("spec_armed"),
		me.get("max_hit"), me.get("rebuke_cd"), me.get("rebuke_armed"), me.get("trap"), me.get("streak_rewards")]
	if key == _key:
		return
	_key = key
	weapon_lbl.text = str(w.get("name", "Unarmed"))
	weapon_lbl.tooltip_text = "\n".join([str(w.get("name", "Unarmed"))] + RulesInfo.item_lines(w))
	weapon_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	cat_lbl.text = "%s  ·  %s  ·  max hit %d" % [str(w.get("weapon_type", "unarmed")).replace("_", " ").capitalize(), str(w.get("style", "melee")).capitalize(), int(me.get("max_hit", 0))]
	for s in stance_btns:
		(stance_btns[s] as Button).theme_type_variation = "TabButtonSelected" if str(me.get("stance", "")) == s else ""
	retaliate.text = "Auto retaliate: %s" % ("On" if bool(me.get("retaliate", true)) else "Off")
	spec_bar.value = int(me.get("spec", 0))
	if w.has("spec"):
		spec_lbl.text = "%s%s  ·  %d%%" % ["ARMED  " if bool(me.get("spec_armed", false)) else "", str(w["spec"]["id"]).replace("_", " ").capitalize(), int(w["spec"]["cost"])]
		spec_bar.tooltip_text = "Click or press %s. %s costs %d%% energy; you have %d%%." % [hud.keys.hint("spec"), str(w["spec"]["id"]).replace("_", " ").capitalize(), int(w["spec"]["cost"]), int(me.get("spec", 0))]
	else:
		spec_lbl.text = "No special on this weapon"
		spec_bar.tooltip_text = ""
	var ab: Array = []
	if perks.has("rebuke"):
		ab.append("Rebuke (%s): %s" % [hud.keys.hint("rebuke"), "ARMED" if bool(me.get("rebuke_armed", false)) else ("ready" if int(me.get("rebuke_cd", 0)) == 0 else "%d s" % int(ceil(RulesInfo.seconds(int(me["rebuke_cd"])))))])
	if perks.has("snare_trap"):
		ab.append("Snare Trap (%s): %s" % [hud.keys.hint("trap"), "ready" if bool(me.get("trap", false)) else "used"])
	var pl: Array = []
	for p in perks:
		pl.append(str(DB.perks.get(p, {}).get("name", p)))
	ability.text = "Perks: %s%s" % [", ".join(pl), ("\n" + "\n".join(ab)) if not ab.is_empty() else ""]
	var rewards: Array = me.get("streak_rewards", [])
	if rewards != _streak_cache:
		_streak_cache = rewards.duplicate()
		for c in streak_box.get_children():
			c.queue_free()
		if rewards.is_empty():
			streak_box.add_child(UITheme.label("Streak: %d kills" % int(me.get("streak", 0)), 14))
		for r in rewards:
			var sd: Dictionary = DB.streaks[r]
			var b := UITheme.button(str(sd["name"]), func(): hud.streak_requested.emit(str(r)), 0, hud.keys.hint("streak_" + str(r)))
			b.add_theme_font_size_override("font_size", UiStyle.fs(14))
			streak_box.add_child(b)


static func _widest(fsz: int) -> float:
	var w := 0.0
	for s in STANCES:
		w = maxf(w, UiStyle.font().get_string_size(str(STANCES[s][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x)
	return w
