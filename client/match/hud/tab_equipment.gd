class_name TabEquipment
extends SideTab
## Equipment: the paperdoll (EQUIP_LAYOUT) on a faint body silhouette, plus "Equipment stats", which opens
## the full bonus breakdown with your live accuracy and max hit per style.

const EQUIP_LAYOUT := [["", "head", ""], ["cape", "neck", "ammo"], ["weapon", "body", "shield"], ["", "legs", ""], ["hands", "feet", "ring"]]

var slots: Dictionary = {}
var _cache: Dictionary = {}
var _stats_win: UiWindow


func build() -> void:
	var holder := Control.new()
	var sz := UiStyle.v2("side_panel", "equip_slot", Vector2(46, 46))
	var gap := Vector2(18, 6)
	holder.custom_minimum_size = Vector2(sz.x * 3 + gap.x * 2, sz.y * 5 + gap.y * 4)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.draw.connect(func(): _draw_silhouette(holder))
	add_child(holder)
	for r in EQUIP_LAYOUT.size():
		for col in 3:
			var s := str(EQUIP_LAYOUT[r][col])
			if s == "":
				continue
			var k := KitSlot.new()
			k.custom_minimum_size = sz
			k.size = sz
			k.position = Vector2(col * (sz.x + gap.x), r * (sz.y + gap.y))
			k.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			k.clicked.connect(func(_i): _remove(s))
			k.right_clicked.connect(func(_i, p): hud.open_context(ContextEntries.equipment(s, str(hud.me.get("equipment", {}).get(s, ""))), p))
			holder.add_child(k)
			slots[s] = k
	var b := UITheme.button("Equipment stats", _open_stats)
	b.tooltip_text = "Every bonus from your gear, and your exact accuracy and max hit"
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 200
	add_child(b)


func _draw_silhouette(c: Control) -> void:
	var w := c.size.x
	var col := Color(0, 0, 0, 0.28)
	var cx := w / 2.0
	c.draw_circle(Vector2(cx, 26), 22, col)
	c.draw_rect(Rect2(cx - 36, 58, 72, 120), col)
	c.draw_rect(Rect2(cx - 70, 110, 30, 90), col)
	c.draw_rect(Rect2(cx + 40, 110, 30, 90), col)
	c.draw_rect(Rect2(cx - 32, 178, 28, 100), col)
	c.draw_rect(Rect2(cx + 4, 178, 28, 100), col)


func _remove(s: String) -> void:
	if str(hud.me.get("equipment", {}).get(s, "")) != "":
		hud.intent.emit({"type": "unequip", "slot": s})
		hud.click_sound()


func refresh(me: Dictionary, _snap: Dictionary) -> void:
	var eq: Dictionary = me.get("equipment", {})
	if eq == _cache:
		return
	_cache = eq.duplicate()
	for s in slots:
		var id := str(eq.get(s, ""))
		var k: KitSlot = slots[s]
		k.hover_bb = str(ContextEntries.equipment(s, id)[0]["bb"]) if id != "" else ""
		if id == "":
			k.set_state(null, "", Tooltip.lines(s.capitalize(), ["Empty"]))
		else:
			var it := DB.item(id)
			var lines := RulesInfo.item_lines(it)
			lines.append("[color=#5a4a30]Click: remove[/color]")
			k.set_state(Icons.item(id), "", Tooltip.lines(str(it.get("name", id)), lines))
	if is_instance_valid(_stats_win):
		_fill_stats()


func _open_stats() -> void:
	if is_instance_valid(_stats_win):
		_stats_win.queue_free()
		return
	_stats_win = UiWindow.make("Equipment stats", 560, 560, "tab_equipment")
	_stats_win.close_requested.connect(func(): _stats_win.queue_free())
	hud.root.add_child(_stats_win)
	_fill_stats()


func _fill_stats() -> void:
	for c in _stats_win.body.get_children():
		c.queue_free()
	var bn: Dictionary = hud.me.get("bonuses", {})
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 24)
	_stats_win.body.add_child(grid)
	for head in ["", "Melee", "Ranged", "Magic"]:
		grid.add_child(UITheme.label(head, 16, UITheme.GOLD))
	for row in [["Attack", "att_melee", "att_ranged", "att_magic"], ["Defence", "def_melee", "def_ranged", "def_magic"], ["Strength", "str_melee", "str_ranged", "dmg_magic"]]:
		grid.add_child(UITheme.label(str(row[0]), 16, UITheme.GOLD))
		for k in [row[1], row[2], row[3]]:
			var v := int(bn.get(k, 0))
			grid.add_child(UITheme.label(("%+d%%" if k == "dmg_magic" else "%+d") % v, 16, UITheme.CREAM if v >= 0 else UITheme.RED))
	_stats_win.body.add_child(UITheme.label("Prayer bonus %+d  (each point slows prayer drain)" % int(bn.get("prayer", 0)), 16))
	_stats_win.heading("Your numbers right now", "tab_stats")
	_stats_win.body.add_child(UITheme.wrapped("With your current levels, prayers and attack style. Accuracy and defence are the rolls the hit-chance formula compares.", 14, UITheme.DIM))
	var nums := RulesInfo.style_numbers(hud.me)
	var g2 := GridContainer.new()
	g2.columns = 4
	g2.add_theme_constant_override("h_separation", 24)
	_stats_win.body.add_child(g2)
	for head in ["", "Accuracy", "Max hit", "Defence"]:
		g2.add_child(UITheme.label(head, 16, UITheme.GOLD))
	for s in ["melee", "ranged", "magic"]:
		var hb := HBoxContainer.new()
		hb.add_child(UITheme.icon_rect(UiStyle.style_icon(s), 20))
		hb.add_child(UITheme.label(s.capitalize(), 16, UiStyle.style_color(s)))
		g2.add_child(hb)
		var d: Dictionary = nums[s]
		g2.add_child(UITheme.label(str(int(d["accuracy"])), 16))
		g2.add_child(UITheme.label(str(int(d["max_hit"])) + ((" (%s)" % str(DB.spells[d["spell"]]["name"])) if s == "magic" and str(d["spell"]) != "" else ""), 16))
		g2.add_child(UITheme.label(str(int(d["defence"])), 16))
