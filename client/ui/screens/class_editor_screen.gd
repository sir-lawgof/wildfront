class_name ClassEditorScreen
extends MenuScreen
## Create-a-class, bank style (UI6): your loadout slots on the left, a live paperdoll and inventory preview in
## the middle, and a bank of everything on the right with tabs (Weapons, Armour, Supplies, Perks, Magic) and
## a search box. Click a loadout slot, then a bank item (or just click an item and it goes to the first slot
## that fits). Locked items are greyed with their unlock level. Right-click a slot to empty it.

const SLOTS := [
	# [key, label, kind]
	["primary", "Primary weapon", "weapon"], ["secondary_0", "Secondary 1", "weapon"], ["secondary_1", "Secondary 2", "weapon"],
	["ammo", "Ammo", "ammo"], ["armour", "Armour set", "set"],
	["switch_0", "Switch piece 1", "piece"], ["switch_1", "Switch piece 2", "piece"], ["switch_2", "Switch piece 3", "piece"], ["switch_3", "Switch piece 4", "piece"],
	["ring", "Ring", "acc_ring"], ["neck", "Neck", "acc_neck"], ["cape", "Cape", "acc_cape"], ["offhand", "Off-hand", "acc_shield"],
	["perk_1", "Perk (tier 1)", "perk_1"], ["perk_2", "Perk (tier 2)", "perk_2"], ["perk_3", "Perk (tier 3)", "perk_3"], ["autocast", "Autocast spell", "spell"],
]
const BANK_TABS := [["weapons", "style_melee", "Weapons"], ["armour", "tab_equipment", "Armour"], ["supplies", "tab_inventory", "Supplies"],
	["perks", "prestige", "Perks"], ["magic", "tab_magic", "Magic"]]

var slot: int = 0
var override: Dictionary = {}
var cur: Dictionary = {}
var unl: Dictionary = {}
var selected: String = "primary"
var bank_tab: String = "weapons"
var search: LineEdit
var bank_tabs: IconTabBar
var bank: SlotGrid
var perk_list: VBoxContainer
var bank_entries: Array = []
var slot_views: Dictionary = {}   ## key -> {slot: KitSlot, label: Label}
var name_edit: LineEdit
var book_opt: OptionButton
var mod_opt: OptionButton
var kit_opt: OptionButton
var info: Label
var status: Label
var preview_eq: Dictionary = {}
var preview_inv: SlotGrid


func back() -> void:
	menus.click()
	menus.show_barracks(0)


func build() -> void:
	unl = profile().unlocked()
	var cc: Array = profile().data["custom_classes"]
	cur = (cc[slot] as Dictionary).duplicate(true) if slot < cc.size() else {"name": "Custom %d" % (slot + 1), "primary": "bronze_scimitar", "armour": "set:plate:1", "perks": ["extra_rations", "rebuke", "unbound"], "spellbook": "elemental", "secondary": [], "switches": [], "accessories": []}
	if not override.is_empty():
		cur = override
	for k in ["secondary", "switches", "accessories", "perks"]:
		if not cur.has(k):
			cur[k] = []
	window("Create-a-class  (slot %d)" % (slot + 1), 1260, 840, "classes", true, true)
	Tips.show_once(profile(), "screen_editor", self)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(cols)
	cols.add_child(_left())
	cols.add_child(_preview())
	cols.add_child(_bank())
	status = text("", 15, UITheme.YELLOW)
	win.add_secondary("Cancel", back, "Esc")
	win.add_primary("Save class", _save)
	_select(selected)
	_refresh()


# ---------------------------------------------------------------- left: loadout slots

func _left() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	var nh := HBoxContainer.new()
	vb.add_child(nh)
	nh.add_child(UITheme.label("Name ", 16, UITheme.GOLD))
	name_edit = LineEdit.new()
	name_edit.text = str(cur.get("name", "Custom"))
	name_edit.max_length = 20
	name_edit.custom_minimum_size.x = 300
	nh.add_child(name_edit)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)
	for s in SLOTS:
		var key := str(s[0])
		var r := HBoxContainer.new()
		r.custom_minimum_size.x = 232
		r.add_theme_constant_override("separation", 4)
		var k := KitSlot.new()
		k.custom_minimum_size = Vector2(40, 40)
		k.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		k.clicked.connect(func(_i): _select(key))
		k.right_clicked.connect(func(_i, _p): _clear(key))
		r.add_child(k)
		var l := VBoxContainer.new()
		l.add_theme_constant_override("separation", -2)
		var t := UITheme.label(str(s[1]), 14, UITheme.GOLD)
		l.add_child(t)
		var v := UITheme.label("", 14)
		v.clip_text = true
		v.custom_minimum_size.x = 180
		l.add_child(v)
		r.add_child(l)
		grid.add_child(r)
		slot_views[key] = {"slot": k, "label": v}
	var books := [["elemental", "Elemental"]]
	if unl.has("feature:forbidden_book"):
		books.append(["forbidden", "Forbidden (needs a Forbidden staff)"])
	book_opt = option(vb, "Spellbook", books, str(cur.get("spellbook", "elemental")), 280)
	book_opt.item_selected.connect(func(_i): cur["spellbook"] = val(book_opt); _refresh())
	mod_opt = option(vb, "Weapon mod", [], "", 280)
	mod_opt.item_selected.connect(func(_i): cur["mod"] = val(mod_opt); _refresh())
	kit_opt = option(vb, "Ornament kit", [], "", 280)
	kit_opt.item_selected.connect(func(_i): cur["kit"] = val(kit_opt))
	info = UITheme.wrapped("", 14, UITheme.DIM)
	info.custom_minimum_size.x = 460
	vb.add_child(info)
	return vb


func slot_get(key: String) -> String:
	match key:
		"primary", "ammo", "armour", "autocast":
			return str(cur.get(key, ""))
	if key.begins_with("secondary_"):
		var a: Array = cur["secondary"]
		var i := int(key.right(1))
		return str(a[i]) if i < a.size() else ""
	if key.begins_with("switch_"):
		var a: Array = cur["switches"]
		var i := int(key.right(1))
		return str(a[i]) if i < a.size() else ""
	if key.begins_with("perk_"):
		var tier := int(key.right(1))
		for p in cur["perks"]:
			if int(DB.perks.get(p, {}).get("tier", 0)) == tier:
				return str(p)
		return ""
	var want := "shield" if key == "offhand" else key
	for a in cur["accessories"]:
		if str(DB.item(str(a)).get("slot", "")) == want:
			return str(a)
	return ""


func slot_set(key: String, id: String) -> void:
	match key:
		"primary", "ammo", "armour", "autocast":
			cur[key] = id
			if key == "primary":
				cur["mod"] = ""
				cur["kit"] = ""
			return
	if key.begins_with("secondary_") or key.begins_with("switch_"):
		var arr_key := "secondary" if key.begins_with("secondary_") else "switches"
		var a: Array = cur[arr_key]
		var i := int(key.right(1))
		while a.size() <= i:
			a.append("")
		a[i] = id
		cur[arr_key] = a.filter(func(x): return str(x) != "")
		return
	if key.begins_with("perk_"):
		var tier := int(key.right(1))
		var ps: Array = (cur["perks"] as Array).filter(func(p): return int(DB.perks.get(p, {}).get("tier", 0)) != tier)
		if id != "":
			ps.append(id)
		cur["perks"] = ps
		return
	var want := "shield" if key == "offhand" else key
	var acc: Array = (cur["accessories"] as Array).filter(func(a): return str(DB.item(str(a)).get("slot", "")) != want)
	if id != "":
		acc.append(id)
	cur["accessories"] = acc


func _kind_of(key: String) -> String:
	for s in SLOTS:
		if s[0] == key:
			return str(s[2])
	return ""


func _select(key: String) -> void:
	selected = key
	var kind := _kind_of(key)
	var tab: String = {"weapon": "weapons", "ammo": "supplies", "set": "armour", "piece": "armour", "spell": "magic"}.get(kind, "supplies")
	if kind.begins_with("perk_"):
		tab = "perks"
	if tab != bank_tab:
		bank_tab = tab
	_refresh()


func _clear(key: String) -> void:
	if key == "primary" or key == "armour":
		status.text = "A class always needs a primary weapon and an armour set."
		return
	slot_set(key, "")
	_refresh()


# ---------------------------------------------------------------- middle: preview

func _preview() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.add_child(UITheme.label("Preview", 18, UITheme.GOLD))
	var holder := Control.new()
	var sz := Vector2(36, 36)
	holder.custom_minimum_size = Vector2(sz.x * 3 + 16, sz.y * 5 + 12)
	vb.add_child(holder)
	for r in TabEquipment.EQUIP_LAYOUT.size():
		for c in 3:
			var s := str(TabEquipment.EQUIP_LAYOUT[r][c])
			if s == "":
				continue
			var k := KitSlot.new()
			k.size = sz
			k.custom_minimum_size = sz
			k.position = Vector2(c * (sz.x + 8), r * (sz.y + 3))
			k.mouse_default_cursor_shape = Control.CURSOR_ARROW
			holder.add_child(k)
			preview_eq[s] = k
	vb.add_child(UITheme.label("Inventory (full pack)", 15, UITheme.GOLD))
	preview_inv = SlotGrid.new().setup(28, 4, Vector2(38, 34), 2)
	vb.add_child(preview_inv)
	return vb


# ---------------------------------------------------------------- right: bank

func _bank() -> Control:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	bank_tabs = IconTabBar.new()
	bank_tabs.tab_size = 38
	for t in BANK_TABS:
		bank_tabs.add_tab(str(t[0]), str(t[1]), str(t[2]), "", str(t[2]))
	bank_tabs.tab_selected.connect(func(id): bank_tab = id; _fill_bank())
	vb.add_child(bank_tabs)
	var sh := HBoxContainer.new()
	vb.add_child(sh)
	sh.add_child(UITheme.icon_rect("search", 22))
	search = LineEdit.new()
	search.placeholder_text = "Search the bank..."
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t): _fill_bank())
	sh.add_child(search)
	var sc := ScrollList.new()
	sc.custom_minimum_size = Vector2(420, 560)
	vb.add_child(sc)
	bank = SlotGrid.new().setup(0, 9, Vector2(44, 44), 3)
	bank.slot_clicked.connect(_on_bank)
	sc.list.add_child(bank)
	perk_list = VBoxContainer.new()
	sc.list.add_child(perk_list)
	return vb


func _lock_text(id: String) -> String:
	var u := Progression.unlock_level(id)
	if u.is_empty():
		return "Locked"
	return "Unlocks at %s level %d" % [str(u["track"]).capitalize(), int(u["level"])]


func _entries() -> Array:
	var out: Array = []
	var q := search.text.strip_edges().to_lower() if search != null else ""
	match bank_tab:
		"weapons":
			var ids: Array = []
			for id in DB.items:
				if str(DB.items[id].get("slot", "")) == "weapon":
					ids.append(id)
			ids.sort_custom(_weapon_order)
			for id in ids:
				var it: Dictionary = DB.items[id]
				_add_entry(out, q, str(id), "weapon", str(it["name"]), Icons.item(str(id)), Tooltip.lines(str(it["name"]), RulesInfo.item_lines(it)))
		"armour":
			for key in DB.sets:
				var pieces: Array = DB.sets[key]
				var body := str(pieces[0])
				for pid in pieces:
					if str(DB.item(str(pid)).get("slot", "")) == "body":
						body = str(pid)
				var ok := true
				for pid in pieces:
					if not unl.has(str(pid)):
						ok = false
				var nm := Progression.unlock_label("set:" + str(key))
				if q == "" or nm.to_lower().contains(q):
					var names: Array = []
					for pid in pieces:
						names.append(str(DB.item(str(pid)).get("name", pid)))
					out.append({"id": "set:" + str(key), "kind": "set", "name": nm, "icon": Icons.item(body), "tip": Tooltip.lines(nm, ["Armour set: " + ", ".join(names)]), "locked": not ok, "lock": _lock_text("set:" + str(key))})
			var ids: Array = []
			for id in DB.items:
				var it: Dictionary = DB.items[id]
				if str(it.get("kind", "")) == "armour" and ["head", "body", "legs", "shield", "feet", "hands"].has(str(it.get("slot", ""))):
					ids.append(id)
			ids.sort_custom(func(a, b): return str(DB.items[a]["name"]) < str(DB.items[b]["name"]))
			for id in ids:
				var it: Dictionary = DB.items[id]
				_add_entry(out, q, str(id), "piece", str(it["name"]), Icons.item(str(id)), Tooltip.lines(str(it["name"]), RulesInfo.item_lines(it) + ["Switch piece (costs 2 food)"]))
		"supplies":
			for id in DB.items:
				var it: Dictionary = DB.items[id]
				var s := str(it.get("slot", ""))
				if s == "ammo":
					_add_entry(out, q, str(id), "ammo", str(it["name"]), Icons.item(str(id)), Tooltip.lines(str(it["name"]), RulesInfo.item_lines(it)))
				elif ["ring", "neck", "cape", "shield"].has(s) and (it.get("unique", false) or str(it.get("weapon_type", "")) == "defender"):
					_add_entry(out, q, str(id), "acc_" + s, str(it["name"]), Icons.item(str(id)), Tooltip.lines(str(it["name"]), RulesInfo.item_lines(it)))
		"magic":
			for sid in DB.spell_order:
				var sp: Dictionary = DB.spells[sid]
				_add_entry(out, q, str(sid), "spell", str(sp["name"]), UiArt.icon("spell_" + str(sid)), Tooltip.lines(str(sp["name"]), RulesInfo.spell_lines(str(sid), 0.0)))
	return out


func _add_entry(out: Array, q: String, id: String, kind: String, nm: String, icon: Texture2D, tip: String) -> void:
	if q != "" and not nm.to_lower().contains(q):
		return
	out.append({"id": id, "kind": kind, "name": nm, "icon": icon, "tip": tip, "locked": not unl.has(id), "lock": _lock_text(id)})


static func _weapon_order(a: String, b: String) -> bool:
	var ia: Dictionary = DB.items[a]
	var ib: Dictionary = DB.items[b]
	if str(ia.get("style", "")) != str(ib.get("style", "")):
		return str(ia.get("style", "")) < str(ib.get("style", ""))
	if int(ia.get("tier", 0)) != int(ib.get("tier", 0)):
		return int(ia.get("tier", 0)) < int(ib.get("tier", 0))
	return str(ia["name"]) < str(ib["name"])


func _fill_bank() -> void:
	bank_tabs.select(bank_tab)
	var perks := bank_tab == "perks"
	bank.visible = not perks
	perk_list.visible = perks
	if perks:
		_fill_perks()
		return
	bank_entries = _entries()
	bank.resize(bank_entries.size(), Vector2(44, 44))
	var target_kind := _kind_of(selected)
	for i in bank_entries.size():
		var e: Dictionary = bank_entries[i]
		var tip := str(e["tip"]) + ("\n[color=#a02010]%s[/color]" % str(e["lock"]) if bool(e["locked"]) else "")
		var in_use := _in_use(str(e["id"]))
		bank.set_slot(i, e["icon"], "", tip, bool(e["locked"]), in_use, str(e["kind"]) == target_kind and not bool(e["locked"]))


func _in_use(id: String) -> bool:
	for s in SLOTS:
		if slot_get(str(s[0])) == id:
			return true
	return false


func _fill_perks() -> void:
	for c in perk_list.get_children():
		c.queue_free()
	var q := search.text.strip_edges().to_lower()
	for tier in [1, 2, 3]:
		perk_list.add_child(UITheme.label("Tier %d" % tier, 17, UITheme.GOLD))
		for pid in DB.perk_order:
			var p: Dictionary = DB.perks[pid]
			if int(p["tier"]) != tier:
				continue
			if q != "" and not str(p["name"]).to_lower().contains(q) and not str(p["desc"]).to_lower().contains(q):
				continue
			var locked := not unl.has(pid)
			var chosen := slot_get("perk_%d" % tier) == pid
			var b := Button.new()
			b.theme_type_variation = "TabButtonSelected" if chosen else "SecondaryButton"
			b.text = "%s%s - %s%s" % ["[x] " if chosen else "", p["name"], p["desc"], ("   (%s)" % _lock_text(pid)) if locked else ""]
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.custom_minimum_size = Vector2(400, 34)
			b.tooltip_text = "%s\n%s%s" % [p["name"], p["desc"], ("\n" + _lock_text(pid)) if locked else ""]
			b.disabled = locked
			b.focus_mode = Control.FOCUS_NONE
			var t := int(tier)
			b.pressed.connect(func(): slot_set("perk_%d" % t, pid); _select("perk_%d" % t))
			perk_list.add_child(b)


func _on_bank(i: int) -> void:
	var e: Dictionary = bank_entries[i]
	if bool(e["locked"]):
		status.text = "%s: %s." % [e["name"], e["lock"]]
		return
	var kind := str(e["kind"])
	var target := selected
	if _kind_of(target) != kind:
		target = ""
		for s in SLOTS:
			if str(s[2]) == kind and slot_get(str(s[0])) == "":
				target = str(s[0])
				break
		if target == "":
			for s in SLOTS:
				if str(s[2]) == kind:
					target = str(s[0])
					break
	if target == "":
		return
	if kind == "weapon" and target != "primary" and str(e["id"]) == str(cur.get("primary", "")):
		status.text = "That's already your primary weapon."
		return
	slot_set(target, str(e["id"]))
	menus.click()
	status.text = ""
	_select(target)


# ---------------------------------------------------------------- refresh / save

func _food() -> int:
	return clampi(18 - 2 * ((cur["secondary"] as Array).size() + (cur["switches"] as Array).size()), 6, 18)


func _refresh() -> void:
	for s in SLOTS:
		var key := str(s[0])
		var id := slot_get(key)
		var v: Dictionary = slot_views[key]
		var k: KitSlot = v["slot"]
		var icon: Texture2D = null
		var nm := "(empty)"
		if id != "":
			if key.begins_with("perk_"):
				icon = UiArt.icon("prestige")
				nm = str(DB.perks[id]["name"])
			elif key == "autocast":
				icon = UiArt.icon("spell_" + id)
				nm = str(DB.spells[id]["name"])
			elif key == "armour":
				var pieces: Array = DB.sets.get(id.substr(4), [])
				var body := str(pieces[0]) if not pieces.is_empty() else ""
				for pid in pieces:
					if str(DB.item(str(pid)).get("slot", "")) == "body":
						body = str(pid)
				icon = Icons.item(body) if body != "" else null
				nm = Progression.unlock_label(id)
			else:
				icon = Icons.item(id)
				nm = str(DB.item(id).get("name", id))
		elif key == "autocast":
			nm = "(best damage spell)"
		k.set_state(icon, "", Tooltip.lines(str(s[1]), [nm, "Click to choose from the bank; right-click to empty."]), false, key == selected)
		(v["label"] as Label).text = nm
		(v["label"] as Label).add_theme_color_override("font_color", UITheme.CREAM if id != "" else UITheme.DIM)
	# Mod and kit lists depend on the primary's weapon type.
	var wt := str(DB.item(str(cur.get("primary", ""))).get("weapon_type", ""))
	var mod_items := [["", "(none)"]]
	var mods := Challenges.mods_for(wt)
	for i in range(mini(int(profile().data["unlocked_mods"].get(wt, 0)), mods.size())):
		mod_items.append([mods[i]["id"], "%s (%s)" % [mods[i]["name"], mods[i]["desc"]]])
	_fill_opt(mod_opt, mod_items, str(cur.get("mod", "")))
	var kit_items := [["", "(none)"]]
	for k in profile().data["kits"].get(wt, []):
		kit_items.append([k, str(k).replace("_", " ").capitalize()])
	_fill_opt(kit_opt, kit_items, str(cur.get("kit", "")))
	# Live preview with the real loadout builder.
	var lo := Loadout.build(_def(), unl, {"supply": "full"})
	var eq: Dictionary = lo["equipment"]
	for s in preview_eq:
		var id := str(eq.get(s, ""))
		(preview_eq[s] as KitSlot).set_state(Icons.item(id) if id != "" else null, "", Tooltip.lines(str(DB.item(id).get("name", "")), RulesInfo.item_lines(DB.item(id))) if id != "" else "")
	var inv: Array = lo["inventory"]
	for i in 28:
		var e = inv[i] if i < inv.size() else null
		preview_inv.set_slot(i, Icons.item(str(e["id"])) if e != null else null, "", str(DB.item(str(e["id"])).get("name", "")) if e != null else "")
	info.text = "Inventory space is the budget: every secondary weapon or switch piece costs 2 food. This class carries %d main food." % _food()
	_fill_bank()


func _fill_opt(o: OptionButton, items: Array, current: String) -> void:
	o.clear()
	for i in items.size():
		o.add_item(str(items[i][1]))
		o.set_item_metadata(i, items[i][0])
		if str(items[i][0]) == current:
			o.select(i)
	o.disabled = items.size() <= 1


func _def() -> Dictionary:
	var prim := str(cur.get("primary", ""))
	var secondary: Array = (cur["secondary"] as Array).filter(func(x): return str(x) != "" and str(x) != prim)
	var d := {
		"name": name_edit.text.strip_edges().left(20) if name_edit != null and name_edit.text.strip_edges() != "" else "Custom",
		"primary": prim, "secondary": secondary, "armour": str(cur.get("armour", "")), "switches": (cur["switches"] as Array).duplicate(),
		"accessories": (cur["accessories"] as Array).duplicate(), "ammo": str(cur.get("ammo", "")), "spellbook": str(cur.get("spellbook", "elemental")),
		"autocast": str(cur.get("autocast", "")), "perks": (cur["perks"] as Array).duplicate(), "main_food": _food(),
		"mod": str(cur.get("mod", "")), "kit": str(cur.get("kit", "")),
	}
	var pwt := str(DB.item(prim).get("weapon_type", ""))
	var mod := Challenges.find_mod(pwt, str(cur.get("mod", "")))
	if not mod.is_empty():
		d["weapon_mods"] = {prim: {"id": mod["id"], "bonuses": mod.get("bonuses", {}), "range": int(mod.get("range", 0))}}
		if mod.has("ember_bonus"):
			d["spell_mods"] = {"ember_bonus": int(mod["ember_bonus"])}
	if str(cur.get("kit", "")) != "":
		d["kits"] = {pwt: str(Challenges.data()["kits"].get(str(cur["kit"]), ""))}
	return d


func _save() -> void:
	var cc: Array = profile().data["custom_classes"]
	while cc.size() <= slot:
		cc.append({"name": "Custom %d" % (cc.size() + 1), "primary": "bronze_scimitar", "armour": "set:plate:1", "perks": [], "secondary": [], "switches": []})
	cc[slot] = _def()
	profile().data["selected_class"] = "custom:%d" % slot
	profile().save()
	menus.sfx.play("level_up", 0.5)
	menus.show_barracks(0)
