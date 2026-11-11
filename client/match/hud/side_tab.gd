class_name SideTab
extends VBoxContainer
## Base for one side-panel page. The panel only refreshes the visible page each tick (no per-frame rebuilds).

var hud: Hud
var id: String = ""


func setup(p_hud: Hud) -> void:
	hud = p_hud
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	build()


func build() -> void:
	pass


## me: the viewer's "me" snapshot; snap: the whole snapshot.
func refresh(_me: Dictionary, _snap: Dictionary) -> void:
	pass


func heading(text: String, color: Color = UITheme.GOLD, size: int = 16) -> Label:
	var l := UITheme.label(text, size, color)
	add_child(l)
	return l


func small(text: String, color: Color = UITheme.CREAM) -> Label:
	var l := UITheme.wrapped(text, 14, color)
	add_child(l)
	return l
