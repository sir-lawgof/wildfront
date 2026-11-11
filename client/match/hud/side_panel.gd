class_name SidePanel
extends VBoxContainer
## Bottom right (UI2): a stone-framed panel with a row of icon tabs above and below it.
## Top: Combat, Stats, Inventory, Equipment, Prayer, Magic. Bottom: Loadouts, Quick chat, Challenges,
## Options, Leave. F-keys (rebindable) switch tabs; clicking the open tab again collapses the panel.

const TOP := [["combat", "tab_combat", "Combat"], ["stats", "tab_stats", "Stats"], ["inventory", "tab_inventory", "Inventory"],
	["equipment", "tab_equipment", "Equipment"], ["prayer", "tab_prayer", "Prayer"], ["magic", "tab_magic", "Magic"]]
const BOTTOM := [["loadouts", "tab_loadouts", "Loadouts"], ["quickchat", "tab_quickchat", "Quick chat"], ["challenges", "tab_challenges", "Challenges"],
	["options", "tab_options", "Options"], ["leave", "tab_leave", "Leave match"]]

var hud: Hud
var top_bar: IconTabBar
var bottom_bar: IconTabBar
var frame: PanelContainer
var pages: Dictionary = {}
var current: String = ""
var collapsed: bool = false


## Keybinds action for a tab id ("tab_prayer"), and back.
static func action_for_tab(tab_id: String) -> String:
	return "tab_" + tab_id


static func tab_for_action(action: String) -> String:
	if not action.begins_with("tab_"):
		return ""
	var t := action.substr(4)
	for row in [TOP, BOTTOM]:
		for e in row:
			if e[0] == t:
				return t
	return ""


func setup(p_hud: Hud) -> void:
	hud = p_hud
	add_theme_constant_override("separation", 0)
	var w := UiStyle.n("side_panel", "width", 252)
	var h := UiStyle.n("side_panel", "height", 420)
	custom_minimum_size = Vector2(w, 0)
	top_bar = _bar(TOP)
	add_child(top_bar)
	frame = PanelContainer.new()
	frame.custom_minimum_size = Vector2(w, h - 2 * UiStyle.n("side_panel", "tab_size", 36))
	add_child(frame)
	var stack := Control.new()
	stack.clip_contents = true
	frame.add_child(stack)
	bottom_bar = _bar(BOTTOM)
	add_child(bottom_bar)
	var scripts := {"combat": TabCombat, "stats": TabStats, "inventory": TabInventory, "equipment": TabEquipment, "prayer": TabPrayer,
		"magic": TabMagic, "loadouts": TabLoadouts}
	for row in [TOP, BOTTOM]:
		for e in row:
			var id := str(e[0])
			var page: SideTab
			if scripts.has(id):
				page = (scripts[id] as GDScript).new()
			else:
				page = TabMisc.new()
				(page as TabMisc).kind = id
			page.id = id
			page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			page.visible = false
			stack.add_child(page)
			page.setup(hud)
			pages[id] = page


func _bar(row: Array) -> IconTabBar:
	var bar := IconTabBar.new()
	bar.tab_size = UiStyle.n("side_panel", "tab_size", 36)
	for e in row:
		bar.add_tab(str(e[0]), str(e[1]), str(e[2]), hud.keys.hint(action_for_tab(str(e[0]))))
	bar.tab_selected.connect(_on_tab_clicked)
	return bar


func _on_tab_clicked(id: String) -> void:
	if id == current and not collapsed:
		set_collapsed(true)
		return
	show_tab(id)


func set_collapsed(v: bool) -> void:
	collapsed = v
	frame.visible = not v
	if v:
		top_bar.select("")
		bottom_bar.select("")
	else:
		top_bar.select(current)
		bottom_bar.select(current)


func show_tab(id: String, quiet: bool = false) -> void:
	if not pages.has(id):
		return
	current = id
	collapsed = false
	frame.visible = true
	for k in pages:
		(pages[k] as Control).visible = k == id
	top_bar.select(id)
	bottom_bar.select(id)
	if not hud.me.is_empty():
		(pages[id] as SideTab).refresh(hud.me, hud.snap)
	if not quiet:
		Tips.show_once(hud.profile, "tab_" + id, hud.root, get_global_rect())


func refresh(me: Dictionary, snap: Dictionary) -> void:
	if current != "" and not collapsed:
		(pages[current] as SideTab).refresh(me, snap)
