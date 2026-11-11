class_name ChatBox
extends PanelContainer
## OSRS-style chatbox (bottom left): parchment, tabs All / Game / Team / Quick chat, a scrollable history and
## coloured message types (game dark, team blue, enemy red, system red). Quick chat is a compact menu
## (keys 8 / 9 / 0), not a row of big buttons.

signal quick_chat(text: String)
signal collapse_toggled(collapsed: bool)

const CHANNELS := {"all": [], "game": ["game", "system"], "team": ["team", "public", "quick"]}
const QUICK := [["Freeze them!", "8"], ["Spec now!", "9"], ["Falling back!", "0"], ["Need help!", ""], ["On my way!", ""], ["Good fight!", ""]]

var history: Array = []   ## [{ch, bb}]
var filter: String = "all"
var log_label: RichTextLabel
var tabs: HBoxContainer
var _tab_buttons: Dictionary = {}
var _body: Control
var collapsed: bool = false
var max_lines: int = 200
var quick_keys: Dictionary = {}  ## phrase -> hotkey label (from keybinds)


func _init() -> void:
	theme_type_variation = "ParchmentPanel"
	max_lines = int(UiStyle.n("chat", "history", 200))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	add_child(vb)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.selection_enabled = false
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.add_theme_color_override("default_color", UiStyle.c("chat_game"))
	log_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	log_label.add_theme_font_size_override("normal_font_size", UiStyle.fs(15))
	log_label.add_theme_font_size_override("bold_font_size", UiStyle.fs(15))
	_body = log_label
	vb.add_child(log_label)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	vb.add_child(tabs)
	for t in [["all", "All"], ["game", "Game"], ["team", "Team"]]:
		var b := _tab(str(t[1]))
		b.pressed.connect(set_filter.bind(str(t[0])))
		b.tooltip_text = {"all": "Every message", "game": "Game and system messages only", "team": "Player chat only"}[t[0]]
		_tab_buttons[t[0]] = b
	var q := _tab("Quick chat")
	q.tooltip_text = "Quick chat (8 / 9 / 0)"
	q.pressed.connect(func(): open_quick_menu(q.get_global_rect().position))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(sp)
	var c := _tab("_")
	c.tooltip_text = "Collapse / expand the chat"
	c.custom_minimum_size.x = 30
	c.pressed.connect(func(): set_collapsed(not collapsed))
	set_filter("all")


func _tab(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", UiStyle.fs(14))
	b.custom_minimum_size = Vector2(0, 26)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tabs.add_child(b)
	return b


func set_collapsed(v: bool) -> void:
	collapsed = v
	log_label.visible = not v
	collapse_toggled.emit(v)


func set_filter(f: String) -> void:
	filter = f
	for k in _tab_buttons:
		(_tab_buttons[k] as Button).add_theme_color_override("font_color", UITheme.YELLOW if k == f else UITheme.GOLD)
	_render()


func _shows(ch: String) -> bool:
	var allowed: Array = CHANNELS.get(filter, [])
	return allowed.is_empty() or allowed.has(ch)


## ch: game / system / team / public / quick.
func add(ch: String, bb: String) -> void:
	history.append({"ch": ch, "bb": bb})
	if history.size() > max_lines:
		history.pop_front()
		if _shows(ch):
			_render()
			return
	if _shows(ch):
		log_label.append_text(bb + "\n")


func _render() -> void:
	log_label.clear()
	for m in history:
		if _shows(str(m["ch"])):
			log_label.append_text(str(m["bb"]) + "\n")


func open_quick_menu(at: Vector2) -> void:
	var entries: Array = []
	for q in QUICK:
		var key := str(quick_keys.get(q[0], q[1]))
		entries.append({"bb": "[color=#ffffff]Say[/color] [color=#40ff60]%s[/color]%s" % [q[0], ("  [color=#c0b090](%s)[/color]" % key) if key != "" else ""],
			"text": "Say %s (%s)" % [q[0], key], "intent": {}, "action": "quick", "args": {"text": q[0]}})
	entries.append(ContextEntries.cancel())
	var host: Node = get_parent()
	ContextMenu.open(host, entries, at, func(e): quick_chat.emit(str(e["args"]["text"])))
