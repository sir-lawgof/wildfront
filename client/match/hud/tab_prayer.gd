class_name TabPrayer
extends SideTab
## Prayer: a 5-wide grid. Active prayers glow, locked ones are greyed with their unlock level in the
## tooltip. Right-click adds a prayer to your quick prayers (the prayer orb turns them on and off).

var grid: SlotGrid
var points: Label
var quick_lbl: Label
var _ids: Array = []
var _key: String = ""


func build() -> void:
	var hb := HBoxContainer.new()
	add_child(hb)
	hb.add_child(UITheme.icon_rect("orb_prayer", 22))
	points = UITheme.label("Prayer: 99 / 99", 16, UITheme.GOLD)
	points.mouse_filter = Control.MOUSE_FILTER_STOP
	points.tooltip_text = "Keys: %s / %s / %s wards, %s offensive prayers, %s quick prayers" % [hud.keys.hint("ward_melee"), hud.keys.hint("ward_ranged"), hud.keys.hint("ward_magic"), hud.keys.hint("offensive_prayers"), hud.keys.hint("quick_prayers")]
	hb.add_child(points)
	_ids = DB.prayer_order.duplicate()
	grid = SlotGrid.new().setup(_ids.size(), 5, UiStyle.v2("side_panel", "prayer_slot", Vector2(42, 42)), 3)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(grid)
	grid.slot_clicked.connect(func(i): hud.intent.emit({"type": "prayer", "id": _ids[i]}))
	grid.slot_right_clicked.connect(_on_right)
	quick_lbl = small("")


func _on_right(i: int, pos: Vector2) -> void:
	var pid := str(_ids[i])
	var unl: Array = hud.me.get("unlocked_prayers", [])
	hud.open_context(ContextEntries.prayer(pid, (hud.me.get("prayers", []) as Array).has(pid), unl.has(pid), hud.quick_prayers().has(pid)), pos)


func refresh(me: Dictionary, _snap: Dictionary) -> void:
	points.text = "Prayer: %d / %d" % [int(me.get("prayer", 0)), int(DB.rule("max_prayer", 99))]
	var active: Array = me.get("prayers", [])
	var unl: Array = me.get("unlocked_prayers", [])
	var quick := hud.quick_prayers()
	var bonus := int((me.get("bonuses", {}) as Dictionary).get("prayer", 0))
	var iron := (me.get("perks", []) as Array).has("iron_will")
	var key := "%s|%s|%s|%d|%s" % [active, unl, quick, bonus, iron]
	if key == _key:
		return
	_key = key
	for i in _ids.size():
		var pid := str(_ids[i])
		var p: Dictionary = DB.prayers[pid]
		var lines := RulesInfo.prayer_lines(pid, bonus, iron)
		if not unl.has(pid):
			lines.push_front("[color=#a02010]Locked[/color]")
		if quick.has(pid):
			lines.append("[color=#1a5a1a]In your quick prayers[/color]")
		grid.slot(i).hover_bb = str(ContextEntries.prayer(pid, active.has(pid), unl.has(pid), quick.has(pid))[0]["bb"])
		grid.set_slot(i, UiArt.icon("prayer_" + pid), "", Tooltip.lines(str(p["name"]), lines), not unl.has(pid), false, active.has(pid))
	var qn: Array = []
	for q in quick:
		qn.append(str(DB.prayers.get(q, {}).get("name", q)))
	quick_lbl.text = "Quick prayers: " + (", ".join(qn) if not qn.is_empty() else "none (right-click a prayer to add it)")
