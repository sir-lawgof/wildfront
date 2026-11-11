class_name TabInventory
extends SideTab
## Inventory: a 4 x 7 grid with big icons, yellow stack counts top-left, drag to rearrange, left-click uses,
## right-click for a menu, tooltips with exact numbers.

var grid: SlotGrid
var _cache: Array = []


func build() -> void:
	grid = SlotGrid.new().setup(28, 4, UiStyle.v2("side_panel", "inv_slot", Vector2(52, 46)), 4, true, "inventory")
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(grid)
	grid.slot_clicked.connect(_on_click)
	grid.slot_right_clicked.connect(_on_right)
	grid.slot_moved.connect(_on_move)
	_cache.resize(28)
	_cache.fill("")


func _entry(i: int) -> Variant:
	var inv: Array = hud.me.get("inventory", [])
	return inv[i] if i < inv.size() else null


func _on_click(i: int) -> void:
	var e = _entry(i)
	if e != null:
		hud.intent.emit({"type": "use", "slot": i, "id": e["id"]})
		hud.click_sound()


func _on_right(i: int, pos: Vector2) -> void:
	var e = _entry(i)
	if e != null:
		hud.open_context(ContextEntries.item(i, str(e["id"])), pos)


func _on_move(a: int, b: int) -> void:
	hud.intent.emit({"type": "swap", "from": a, "to": b})
	# Show the move straight away; the next snapshot confirms it.
	var inv: Array = hud.me.get("inventory", [])
	if a < inv.size() and b < inv.size():
		var t: Variant = inv[a]
		inv[a] = inv[b]
		inv[b] = t
		refresh(hud.me, hud.snap)


static func tip_for(e: Dictionary) -> String:
	var it := DB.item(str(e["id"]))
	var lines := RulesInfo.item_lines(it)
	if str(it.get("kind", "")) == "potion":
		lines.push_front("%d dose%s left" % [int(e.get("doses", 1)), "" if int(e.get("doses", 1)) == 1 else "s"])
	lines.append("[color=#5a4a30]Click: %s  ·  Right-click: options[/color]" % ContextEntries.item_verb(it))
	return Tooltip.lines(str(it.get("name", "?")), lines)


func refresh(me: Dictionary, _snap: Dictionary) -> void:
	var inv: Array = me.get("inventory", [])
	for i in range(28):
		var e = inv[i] if i < inv.size() else null
		var key := "" if e == null else "%s:%d" % [e["id"], int(e.get("doses", 1))]
		if key == _cache[i]:
			continue
		_cache[i] = key
		grid.slot(i).hover_bb = "" if e == null else str(ContextEntries.item(i, str(e["id"]))[0]["bb"])
		if e == null:
			grid.set_slot(i, null)
		else:
			var it := DB.item(str(e["id"]))
			var count := ("(%d)" % int(e.get("doses", 1))) if str(it.get("kind", "")) == "potion" else ""
			grid.set_slot(i, Icons.item(str(e["id"])), count, tip_for(e))
