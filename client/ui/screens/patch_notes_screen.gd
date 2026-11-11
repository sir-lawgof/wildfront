class_name PatchNotesScreen
extends MenuScreen
## U9 patch notes, with an "only my class" filter. Seen once after each update.

var only_mine: bool = false


func build() -> void:
	window("Patch notes", 1000, 780, "patch_notes")
	profile().data["seen_patch"] = DB.latest_patch()
	profile().save()
	var mine := _my_class_key()
	var cb := CheckBox.new()
	cb.text = "Only what changed for my class (%s)" % str(DB.classes["defaults"][mine]["name"])
	cb.focus_mode = Control.FOCUS_NONE
	cb.button_pressed = only_mine
	cb.toggled.connect(func(v): menus.show_patch_notes(v))
	win.body.add_child(cb)
	var tag_col := {"new": "7fd07f", "change": "ffd23f", "fix": "8fc7ff", "balance": "ff981f", "qol": "e8dcc0"}
	var t := ""
	for v in DB.patch_notes.get("versions", []):
		t += "[b][color=#ff981f]%s  -  %s[/color][/b]  [color=#9a8c72]%s[/color]\n" % [str(v["version"]), str(v["title"]), str(v["date"])]
		for n in v["notes"]:
			var cls: Array = n.get("classes", ["all"])
			if only_mine and not (cls.has("all") or cls.has(mine)):
				continue
			var tg := str(n.get("tag", "change"))
			t += "  [color=#%s][%s][/color] %s\n" % [str(tag_col.get(tg, "e8dcc0")), tg.to_upper(), str(n["text"])]
		t += "\n"
	win.body.add_child(UITheme.rich(t, 15))
	win.add_primary("Continue", back, "Esc")


func _my_class_key() -> String:
	var key := str(profile().data.get("selected_class", "warrior"))
	if DB.classes["defaults"].has(key):
		return key
	return {"melee": "warrior", "ranged": "archer", "magic": "battlemage", "hybrid": "tribrid"}[Brackets.kit_key(profile().selected_class_def())]
