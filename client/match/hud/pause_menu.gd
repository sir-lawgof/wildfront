class_name PauseMenu
extends Control
## Esc menu in a match: the standard window with Resume (primary), in-match options, Leave, and a short
## key reference read from the player's keybinds.

var hud: Hud
var win: UiWindow


func setup(p_hud: Hud) -> void:
	hud = p_hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	if is_instance_valid(win):
		win.queue_free()
	visible = true
	win = UiWindow.make("Menu", 440, 520, "tab_options")
	win.esc_closes = false   # the match view's Esc handler toggles this menu
	win.close_requested.connect(close)
	add_child(win)
	var k := hud.keys
	var lines := [
		"%s / %s / %s  wards (melee / ranged / magic)" % [k.hint("ward_melee"), k.hint("ward_ranged"), k.hint("ward_magic")],
		"%s  offensive prayers    %s  quick prayers" % [k.hint("offensive_prayers"), k.hint("quick_prayers")],
		"%s  special attack    %s  eat    %s  run" % [k.hint("spec"), k.hint("eat"), k.hint("run")],
		"%s / %s / %s  switch gear by style" % [k.hint("switch_melee"), k.hint("switch_ranged"), k.hint("switch_magic")],
		"%s / %s / %s  gear presets (Shift saves)" % [k.hint("preset_1"), k.hint("preset_2"), k.hint("preset_3")],
		"%s  Rebuke    %s  Snare Trap    %s / %s / %s  streaks" % [k.hint("rebuke"), k.hint("trap"), k.hint("streak_scrying_orb"), k.hint("streak_meteor_strike"), k.hint("streak_guardian")],
		"%s  scoreboard    arrows / middle mouse: camera    wheel: zoom" % k.hint("scoreboard"),
	]
	win.heading("Keys", "opt_controls")
	for l in lines:
		win.body.add_child(UITheme.label(l, 15))
	win.body.add_child(UITheme.wrapped("Change any key in Options -> Controls on the main menu.", 14, UITheme.DIM))
	win.add_secondary("Leave match", func(): hud.leave_requested.emit())
	win.add_secondary("Options", func(): close(); hud.side_panel.show_tab("options"))
	win.add_primary("Resume", close, "Esc")


func close() -> void:
	visible = false
	if is_instance_valid(win):
		win.queue_free()


func is_open() -> bool:
	return visible
