class_name TabMisc
extends SideTab
## The bottom-row pages that are mostly static: Quick chat, Challenges (Barracks summary), Options, Leave.

var kind: String = ""
var _box: VBoxContainer
var _built_challenges: bool = false


func build() -> void:
	match kind:
		"quickchat":
			heading("Quick chat (team)", UITheme.GOLD, 15)
			for i in ChatBox.QUICK.size():
				var q: Array = ChatBox.QUICK[i]
				var action := "quick_chat_%d" % (i + 1)
				var key := hud.keys.hint(action) if i < 3 else ""
				var b := UITheme.button(str(q[0]), func(): hud.say(str(q[0])), 0, key)
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				add_child(b)
		"challenges":
			heading("Challenges in progress", UITheme.GOLD, 15)
			small("Progress from this match is added when it ends.", UITheme.DIM)
			_box = VBoxContainer.new()
			add_child(_box)
		"options":
			heading("Quick settings", UITheme.GOLD, 15)
			for opt in [["tick_sound", "Tick metronome sound"], ["tick_visual", "Visual tick indicator"], ["names_teammates", "Teammates' names"],
					["xp_drops", "XP drops"], ["reduce_motion", "Reduce motion"]]:
				var cb := CheckBox.new()
				cb.text = str(opt[1])
				cb.focus_mode = Control.FOCUS_NONE
				cb.button_pressed = hud.profile.setting(str(opt[0])) == true
				cb.toggled.connect(func(v): hud.profile.set_setting(str(opt[0]), v); hud.settings_changed())
				add_child(cb)
			add_child(UITheme.wrapped("Panel opacity when not hovered", 14, UITheme.GOLD))
			var sl := HSlider.new()
			sl.min_value = 0.35
			sl.max_value = 1.0
			sl.step = 0.05
			sl.value = float(hud.profile.setting("hud_opacity"))
			sl.focus_mode = Control.FOCUS_NONE
			sl.value_changed.connect(func(v): hud.profile.set_setting("hud_opacity", v); hud.settings_changed())
			add_child(sl)
			small("Everything else is in Options on the main menu.", UITheme.DIM)
		"leave":
			heading("Leave match", UITheme.GOLD, 16)
			small("Leaving early counts as a loss (and in ranked, adds a queue cooldown).")
			var b := UITheme.button("Leave match", func(): hud.leave_requested.emit())
			add_child(b)


func refresh(_me: Dictionary, _snap: Dictionary) -> void:
	if kind != "challenges" or _built_challenges:
		return
	_built_challenges = true
	var prog: Dictionary = hud.profile.data.get("challenges", {})
	var done: Array = hud.profile.data.get("completed", [])
	var rows: Array = []
	for c in Challenges.data().get("challenges", []):
		var cid := str(c["id"])
		if done.has(cid):
			continue
		var t := maxi(1, int(c["target"]))
		rows.append({"c": c, "p": mini(int(prog.get(cid, 0)), t), "frac": float(prog.get(cid, 0)) / t})
	rows.sort_custom(func(a, b): return float(a["frac"]) > float(b["frac"]))
	for r in rows.slice(0, 7):
		var c: Dictionary = r["c"]
		var hb := HBoxContainer.new()
		var cat := str(c.get("cat", "shared"))
		hb.add_child(UITheme.icon_rect(UiStyle.style_icon(cat if cat != "shared" else "combat"), 18))
		var l := UITheme.label(str(c["name"]), 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		hb.add_child(l)
		hb.add_child(UITheme.label("%d/%d" % [int(r["p"]), int(c["target"])], 14, UITheme.YELLOW))
		hb.tooltip_text = "%s\n%s\n%d XP" % [c["name"], c["desc"], int(c["xp"])]
		hb.mouse_filter = Control.MOUSE_FILTER_STOP
		_box.add_child(hb)
