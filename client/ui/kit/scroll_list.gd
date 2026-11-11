class_name ScrollList
extends ScrollContainer
## A vertical scrolling list with the themed scrollbar. Add rows to `list`.

var list: VBoxContainer


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO   # wide tables scroll at big UI scales
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	add_child(list)


func clear() -> void:
	for c in list.get_children():
		c.queue_free()
