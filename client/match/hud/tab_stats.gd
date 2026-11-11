class_name TabStats
extends SideTab
## Stats: your style levels and combat level, current (boosted / drained) levels, and your exact accuracy,
## max hit and defence per style from the shared combat formulas.

var head: Label
var grid: GridContainer
var levels_lbl: Label
var _labels: Dictionary = {}
var _key: String = ""


func build() -> void:
	var p := hud.profile
	head = heading("Combat level %d" % p.combat_level(), UITheme.YELLOW, 17)
	for s in ["melee", "ranged", "magic"]:
		var hb := HBoxContainer.new()
		add_child(hb)
		hb.add_child(UITheme.icon_rect(UiStyle.style_icon(s), 20))
		var l := UITheme.label("%s %d" % [s.capitalize(), p.level(s)], 15, UiStyle.style_color(s))
		l.custom_minimum_size.x = 92
		hb.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.001
		bar.value = Progression.level_progress(p.xp(s))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(110, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("fill", UiArt.box("bar_fill", 0, UiStyle.style_color(s)))
		bar.tooltip_text = "%d XP. %s" % [p.xp(s), "Max level" if p.level(s) >= Progression.max_level() else "%d XP to level %d" % [Progression.total_xp_for(p.level(s) + 1) - p.xp(s), p.level(s) + 1]]
		hb.add_child(bar)
	heading("Your numbers right now", UITheme.GOLD, 15)
	grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	add_child(grid)
	for h in ["", "Acc.", "Max", "Def."]:
		var l := UITheme.label(h, 14, UITheme.GOLD)
		l.tooltip_text = {"Acc.": "Accuracy roll", "Max": "Max hit", "Def.": "Defence roll against this style", "": ""}[h]
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		grid.add_child(l)
	for s in ["melee", "ranged", "magic"]:
		grid.add_child(UITheme.icon_rect(UiStyle.style_icon(s), 20))
		for k in ["accuracy", "max_hit", "defence"]:
			var l := UITheme.label("-", 14)
			grid.add_child(l)
			_labels["%s:%s" % [s, k]] = l
	levels_lbl = small("", UITheme.DIM)


func refresh(me: Dictionary, _snap: Dictionary) -> void:
	var key := "%s|%s|%s|%s|%s" % [me.get("levels"), me.get("bonuses"), me.get("prayers"), me.get("stance"), me.get("autocast")]
	if key == _key:
		return
	_key = key
	var nums := RulesInfo.style_numbers(me)
	for s in nums:
		for k in ["accuracy", "max_hit", "defence"]:
			(_labels["%s:%s" % [s, k]] as Label).text = str(int(nums[s][k]))
	var lv: Dictionary = me.get("levels", {})
	var parts: Array = []
	for k in ["attack", "strength", "defence", "ranged", "magic"]:
		if lv.has(k):
			parts.append("%s %d" % [k.capitalize(), int(lv[k])])
	levels_lbl.text = "Current levels: " + ", ".join(parts)
