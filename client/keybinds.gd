class_name Keybinds
extends RefCounted
## Rebindable keys (UI_OVERHAUL 3.3): every in-match hotkey lives here with its default, and one Controls
## screen in Options rebinds them. Stored in the profile as settings.keybinds {action: keycode}.
## Rebinding a key that's already used swaps the two actions, so no key ever does two things.

const ACTIONS := [
	# [id, label, default key, group]
	["tab_inventory", "Inventory tab", KEY_F1, "Side panel"],
	["tab_equipment", "Equipment tab", KEY_F2, "Side panel"],
	["tab_prayer", "Prayer tab", KEY_F3, "Side panel"],
	["tab_magic", "Magic tab", KEY_F4, "Side panel"],
	["tab_combat", "Combat tab", KEY_F5, "Side panel"],
	["tab_stats", "Stats tab", KEY_F6, "Side panel"],
	["tab_loadouts", "Loadouts tab", KEY_F7, "Side panel"],
	["tab_quickchat", "Quick chat tab", KEY_F8, "Side panel"],
	["tab_challenges", "Challenges tab", KEY_F9, "Side panel"],
	["tab_options", "Options tab", KEY_F10, "Side panel"],
	["ward_melee", "Ward of Blades (melee)", KEY_1, "Prayers"],
	["ward_ranged", "Ward of Arrows (ranged)", KEY_2, "Prayers"],
	["ward_magic", "Ward of Spells (magic)", KEY_3, "Prayers"],
	["offensive_prayers", "Best offensive prayers", KEY_4, "Prayers"],
	["quick_prayers", "Quick prayers on / off", KEY_QUOTELEFT, "Prayers"],
	["spec", "Special attack", KEY_E, "Combat"],
	["eat", "Eat best food", KEY_Q, "Combat"],
	["run", "Toggle run", KEY_R, "Combat"],
	["rebuke", "Rebuke (perk)", KEY_T, "Combat"],
	["trap", "Snare Trap (perk)", KEY_Y, "Combat"],
	["switch_melee", "Switch to melee gear", KEY_Z, "Gear"],
	["switch_ranged", "Switch to ranged gear", KEY_X, "Gear"],
	["switch_magic", "Switch to magic gear", KEY_C, "Gear"],
	["preset_1", "Gear preset 1 (Shift saves)", KEY_V, "Gear"],
	["preset_2", "Gear preset 2 (Shift saves)", KEY_B, "Gear"],
	["preset_3", "Gear preset 3 (Shift saves)", KEY_N, "Gear"],
	["streak_scrying_orb", "Streak: Scrying Orb", KEY_5, "Streaks"],
	["streak_meteor_strike", "Streak: Meteor Strike", KEY_6, "Streaks"],
	["streak_guardian", "Streak: Guardian", KEY_7, "Streaks"],
	["quick_chat_1", "Quick chat: Freeze them!", KEY_8, "Chat"],
	["quick_chat_2", "Quick chat: Spec now!", KEY_9, "Chat"],
	["quick_chat_3", "Quick chat: Falling back!", KEY_0, "Chat"],
	["scoreboard", "Scoreboard (hold)", KEY_TAB, "Other"],
	["ready", "Ready up (pre-match)", KEY_SPACE, "Other"],
	["face_north", "Face north", KEY_HOME, "Camera"],
	["free_cam", "Spectator: free camera", KEY_F, "Spectator"],
	["follow_next", "Spectator: follow next", KEY_BRACKETRIGHT, "Spectator"],
	["follow_prev", "Spectator: follow previous", KEY_BRACKETLEFT, "Spectator"],
]

var keys: Dictionary = {}   ## action -> keycode


static func from_profile(p: Profile) -> Keybinds:
	var k := Keybinds.new()
	var saved = p.setting("keybinds") if p != null else null
	k.load_dict(saved if saved is Dictionary else {})
	return k


func load_dict(saved: Dictionary) -> void:
	keys.clear()
	for a in ACTIONS:
		keys[a[0]] = int(saved.get(a[0], a[2]))


func to_dict() -> Dictionary:
	return keys.duplicate()


func save_to(p: Profile) -> void:
	p.set_setting("keybinds", to_dict())


static func default_key(action: String) -> int:
	for a in ACTIONS:
		if a[0] == action:
			return int(a[2])
	return KEY_NONE


static func label_of(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return str(a[1])
	return action


func key(action: String) -> int:
	return int(keys.get(action, default_key(action)))


## The action bound to a key, or "" if none.
func action_for(keycode: int) -> String:
	if keycode == KEY_NONE:
		return ""
	for a in ACTIONS:
		if int(keys.get(a[0], a[2])) == keycode:
			return str(a[0])
	return ""


## Binds a key; if another action had it, that action gets this action's old key. Returns the swapped action.
func rebind(action: String, keycode: int) -> String:
	var other := action_for(keycode)
	var old := key(action)
	keys[action] = keycode
	if other != "" and other != action:
		keys[other] = old
		return other
	return ""


func reset() -> void:
	load_dict({})


## Short hint for buttons and tooltips, e.g. "F3".
func hint(action: String) -> String:
	var k := key(action)
	return "" if k == KEY_NONE else OS.get_keycode_string(k)
