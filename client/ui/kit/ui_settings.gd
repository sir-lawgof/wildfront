class_name UiSettings
extends RefCounted
## Applies the player's display settings: UI scale (75-200%, the window's content scale on top of the
## 1600x900 base stretch), text size, clean font, colour-blind palette and the game cursor.


static func apply(profile: Profile, window: Window) -> void:
	UiStyle.text_scale = clampf(float(_num(profile.setting("text_scale"), 1.0)), 0.8, 1.5)
	UiStyle.clean_font = profile.setting("clean_font") == true
	UiStyle.reduce_motion = profile.setting("reduce_motion") == true
	UITheme.sounds_on = profile.setting("ui_sounds") != false
	UITheme.colorblind = profile.setting("colorblind") == true
	UITheme.rebuild()
	if window != null:
		window.content_scale_factor = clampf(float(_num(profile.setting("ui_scale"), 1.0)), 0.75, 2.0)
		update_scale(window)
	var cur := UiArt.tex("cursor") if profile.setting("game_cursor") != false else null
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(cur, Input.CURSOR_ARROW, Vector2(1, 1))
		Input.set_custom_mouse_cursor(cur, Input.CURSOR_POINTING_HAND, Vector2(1, 1))


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if v is float or v is int else fallback


## Physical pixels per logical pixel, so text never shrinks below UiStyle.MIN_PHYSICAL_PX on small windows.
static func update_scale(window: Window) -> void:
	var base_w := float(ProjectSettings.get_setting("display/window/size/viewport_width", 1600))
	var base_h := float(ProjectSettings.get_setting("display/window/size/viewport_height", 900))
	var stretch := minf(float(window.size.y) / base_h, float(window.size.x) / base_w)
	UiStyle.display_scale = maxf(stretch, 0.1) * window.content_scale_factor
