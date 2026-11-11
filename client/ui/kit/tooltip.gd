class_name Tooltip
extends RefCounted
## The one tooltip style (UI_OVERHAUL 3.2 / 3.8): pale parchment, dark text, exact numbers.
## Any Control can show a rich tooltip by returning Tooltip.make(bbcode) from _make_custom_tooltip.
## The theme's TooltipPanel draws the frame; the delay is gui/timers/tooltip_delay_sec (0.25 s).

const WIDTH := 270


static func make(bb: String, width: int = WIDTH) -> Control:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(width, 0)
	r.add_theme_color_override("default_color", UITheme.INK)
	r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	r.add_theme_font_size_override("normal_font_size", UiStyle.fs(15))
	r.add_theme_font_size_override("bold_font_size", UiStyle.fs(15))
	r.text = bb
	return r


## Title line + body lines, e.g. title("Ward of Blades", ["-40% melee damage", "Drain: 1 point every 7.2 s"]).
static func lines(title: String, body: Array, title_color: String = "7a3a00") -> String:
	var t := "[b][color=#%s]%s[/color][/b]" % [title_color, title]
	for l in body:
		if str(l) != "":
			t += "\n" + str(l)
	return t
