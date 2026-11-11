class_name TabMagic
extends SideTab
## Spellbook: spells you can't cast are dimmed, the autocast spell has a highlight frame. With a staff a
## click sets autocast; otherwise click a spell, then an enemy.

var info: Label
var grid: SlotGrid
var _ids: Array = []
var _book: String = ""
var _key: String = ""


func build() -> void:
	info = UITheme.wrapped("", 15, UITheme.GOLD)
	add_child(info)
	grid = SlotGrid.new().setup(0, 4, UiStyle.v2("side_panel", "spell_slot", Vector2(52, 48)), 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(grid)
	grid.slot_clicked.connect(_on_click)
	grid.slot_right_clicked.connect(_on_right)
	small("Staff: click a spell to autocast it.\nOther weapons: click a spell, then an enemy.", UITheme.DIM)


func _has_staff() -> bool:
	var w := DB.item(str(hud.me.get("equipment", {}).get("weapon", "")))
	return str(w.get("style", "")) == "magic"


func _on_click(i: int) -> void:
	var sid := str(_ids[i])
	if not (hud.me.get("unlocked_spells", []) as Array).has(sid):
		return
	if _has_staff():
		hud.intent.emit({"type": "spell", "spell": sid})
	else:
		hud.spell_target_mode.emit(sid)
	hud.click_sound()


func _on_right(i: int, pos: Vector2) -> void:
	var sid := str(_ids[i])
	hud.open_context(ContextEntries.spell(sid, (hud.me.get("unlocked_spells", []) as Array).has(sid), _has_staff(), str(hud.me.get("autocast", "")) == sid), pos)


func refresh(me: Dictionary, _snap: Dictionary) -> void:
	var book := str(me.get("spellbook", "elemental"))
	if book != _book:
		_book = book
		_ids = []
		for sid in DB.spell_order:
			if str(DB.spells[sid]["book"]) == book:
				_ids.append(sid)
		grid.resize(_ids.size(), UiStyle.v2("side_panel", "spell_slot", Vector2(52, 48)))
		_key = ""
	var unl: Array = me.get("unlocked_spells", [])
	var auto := str(me.get("autocast", ""))
	var pct := float((me.get("bonuses", {}) as Dictionary).get("dmg_magic", 0))
	var satchel := (me.get("perks", []) as Array).has("spell_satchel")
	var casts := "unlimited" if satchel else str(int(me.get("rune_casts", 30)))
	info.text = "%s spellbook   ·   Autocast: %s\nFreeze casts left: %s" % [book.capitalize(), str(DB.spells.get(auto, {}).get("name", "none")), casts]
	var key := "%s|%s|%s|%s" % [unl, auto, pct, satchel]
	if key == _key:
		return
	_key = key
	for i in _ids.size():
		var sid := str(_ids[i])
		var lines := RulesInfo.spell_lines(sid, pct, satchel)
		if not unl.has(sid):
			lines.push_front("[color=#a02010]Locked[/color]")
		if sid == auto:
			lines.append("[color=#1a5a1a]Autocasting[/color]")
		grid.slot(i).hover_bb = str(ContextEntries.spell(sid, unl.has(sid), _has_staff(), sid == auto)[0]["bb"])
		grid.set_slot(i, UiArt.icon("spell_" + sid), "", Tooltip.lines(str(DB.spells[sid]["name"]), lines), not unl.has(sid), sid == auto)
