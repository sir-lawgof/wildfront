class_name SlotGrid
extends GridContainer
## A grid of KitSlots: inventory (4x7), prayers (5 wide), spellbook, bank. Slots are created once;
## callers update them with set_slot() (which redraws only when something changed).

signal slot_clicked(index: int)
signal slot_right_clicked(index: int, screen_pos: Vector2)
signal slot_moved(from: int, to: int)

var slots: Array[KitSlot] = []


func setup(count: int, cols: int, slot_size: Vector2, gap: int = 2, draggable: bool = false, group: String = "") -> SlotGrid:
	columns = cols
	add_theme_constant_override("h_separation", gap)
	add_theme_constant_override("v_separation", gap)
	resize(count, slot_size, draggable, group)
	return self


func resize(count: int, slot_size: Vector2, draggable: bool = false, group: String = "") -> void:
	while slots.size() > count:
		var s: KitSlot = slots.pop_back()
		s.queue_free()
	while slots.size() < count:
		var s := KitSlot.new()
		s.index = slots.size()
		s.draggable = draggable
		s.drag_group = group
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.clicked.connect(func(i): slot_clicked.emit(i))
		s.right_clicked.connect(func(i, p): slot_right_clicked.emit(i, p))
		s.dropped.connect(func(a, b): slot_moved.emit(a, b))
		add_child(s)
		slots.append(s)
	for s in slots:
		s.custom_minimum_size = slot_size


func set_slot(i: int, icon: Texture2D, count: String = "", tip: String = "", dim: bool = false, selected: bool = false, active: bool = false) -> void:
	if i >= 0 and i < slots.size():
		slots[i].set_state(icon, count, tip, dim, selected, active)


func slot(i: int) -> KitSlot:
	return slots[i] if i >= 0 and i < slots.size() else null
