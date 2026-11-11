class_name ReplaysScreen
extends MenuScreen
## U8 replays: the last matches, each with Watch / Export / Verify.


func build() -> void:
	window("Replays", 1040, 740, "replays")
	text("Your last %d matches are saved automatically. Export copies one to %s so it isn't rotated out." % [Replay.KEEP, ProjectSettings.globalize_path(Replay.EXPORT_DIR)], 15, UITheme.DIM)
	var status := UITheme.label("", 15, UITheme.GOLD)
	var list := Replay.list()
	if list.is_empty():
		text("No replays yet. Play a match!", 18, UITheme.GOLD)
	for r in list:
		var info: Dictionary = r["info"]
		var pc := PanelContainer.new()
		pc.theme_type_variation = "DarkPanel"
		win.body.add_child(pc)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		pc.add_child(hb)
		var mk := str(info.get("mode", ""))
		hb.add_child(UITheme.icon_rect("mode_" + mk if UiArt.has("mode_" + mk) else "replays", 28))
		var secs := int(int(r["ticks"]) * RulesInfo.tick_s())
		var who := ", ".join((info.get("fighters", []) as Array).slice(0, 4))
		var lab := UITheme.label("%s  %s on %s  (%d:%02d)  %s%s" % [str(r["date"]).replace("T", " ").left(16), str(info.get("mode_name", "")), str(info.get("map", "")), secs / 60, secs % 60, who, "..." if (info.get("fighters", []) as Array).size() > 4 else ""], 15)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.clip_text = true
		hb.add_child(lab)
		var path := str(r["path"])
		hb.add_child(UITheme.button("Watch", func(): menus.click(); menus.watch_replay.emit(path)))
		hb.add_child(UITheme.button("Export", func():
			var dest := Replay.export_file(path)
			status.text = ("Exported to " + ProjectSettings.globalize_path(dest)) if dest != "" else "Export failed."
			if dest != "":
				OS.shell_show_in_file_manager(ProjectSettings.globalize_path(dest))))
		hb.add_child(UITheme.button("Verify", func():
			status.text = "Replay reproduces the match exactly." if Replay.verify(Replay.load_file(path)) else "Replay does NOT match (made with another game version?)."))
	win.body.add_child(status)
	win.add_secondary("Back", back, "Esc")
	if not list.is_empty():
		var first := str(list[0]["path"])
		win.add_primary("Watch latest", func(): menus.click(); menus.watch_replay.emit(first))
