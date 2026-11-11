class_name SecondaryButton
extends Button
## Every other button: stone style, gold text.


func _init(p_text: String = "", hotkey: String = "") -> void:
	theme_type_variation = "SecondaryButton"
	text = p_text if hotkey == "" else "%s (%s)" % [p_text, hotkey]
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(0, 34)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
