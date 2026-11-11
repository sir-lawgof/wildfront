class_name KillFeed
extends VBoxContainer
## Top left, under the mouseover text (CoD layer, stone strips): killer [style icon] victim. Names carry a
## team icon as well as the team colour. Rows fade after a few seconds.

var rows: Array = []   ## {node, age}
var max_rows: int = 6
var life: float = 8.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)
	max_rows = int(UiStyle.n("killfeed", "rows", 6))
	life = UiStyle.n("killfeed", "seconds", 8.0)


func add(bb: String) -> void:
	var bg := PanelContainer.new()
	bg.theme_type_variation = "StripPanel"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l := UITheme.rich(bb, 16)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bg.add_child(l)
	add_child(bg)
	rows.append({"node": bg, "age": 0.0})
	while rows.size() > max_rows:
		var r: Dictionary = rows.pop_front()
		(r["node"] as Node).queue_free()


func _process(delta: float) -> void:
	for r in rows.duplicate():
		r["age"] = float(r["age"]) + delta
		var nd: Control = r["node"]
		if float(r["age"]) > life - 1.0:
			nd.modulate.a = clampf(life - float(r["age"]), 0.0, 1.0)
		if float(r["age"]) > life:
			nd.queue_free()
			rows.erase(r)
