class_name TrainingPanel
extends PanelContainer
## U1 Proving Grounds panel, restyled as parchment under the score bar: drill name, goal, progress, the
## latest instructor note, and live numbers in the dummy room.

var text: RichTextLabel
var _last: String = ""


func setup() -> void:
	theme_type_variation = "ParchmentPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -300
	offset_right = 300
	offset_top = 84
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	text = UITheme.rich("", 15)
	text.add_theme_color_override("default_color", UITheme.INK)
	text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text)
	visible = false


func show_training(t: Dictionary) -> void:
	if t.is_empty():
		visible = false
		return
	visible = true
	var txt := "[center][b][color=#7a3a00]%s[/color][/b]" % str(t.get("name", ""))
	if str(t.get("label", "")) != "":
		txt += "  [color=#%s](%s)[/color]" % ["1a6a1a" if str(t["label"]) == "learning" else "a03010", str(t["label"])]
	txt += "[/center]\n%s\n" % str(t.get("desc", ""))
	if str(t.get("progress", "")) != "":
		txt += "[b]%s[/b]\n" % str(t["progress"])
	var d: Dictionary = t.get("dummy", {})
	if not d.is_empty():
		txt += "[b]%s[/b]  accuracy [b]%d%%[/b]   max hit [b]%d[/b]   expected [b]%.2f[/b] dmg/tick   last %d hits: [b]%.2f[/b] dmg/tick\n" % [str(d["style"]).capitalize(), int(round(float(d["accuracy"]) * 100.0)), int(d["max_hit"]), float(d["expected_dpt"]), int(d["hits"]), float(d["observed_dpt"])]
	if bool(t.get("callouts", false)):
		txt += "[color=#7a3a00]Call it: 8 melee   9 ranged   0 magic[/color]\n"
	if str(t.get("note", "")) != "":
		txt += "[i]%s[/i]" % str(t["note"])
	if txt != _last:
		_last = txt
		text.text = txt
