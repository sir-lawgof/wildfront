class_name PrimaryButton
extends Button
## The highlighted "obvious next step" button (one per screen, UI_OVERHAUL 3.1).


func _init(p_text: String = "", hotkey: String = "") -> void:
	theme_type_variation = "PrimaryButton"
	text = p_text if hotkey == "" else "%s (%s)" % [p_text, hotkey]
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(240, 52)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
