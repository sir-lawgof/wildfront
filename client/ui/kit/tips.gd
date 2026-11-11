class_name Tips
extends RefCounted
## First-time tips (UI_OVERHAUL 3.9): a short hint the first time a player opens each panel or screen,
## then never again. Seen tips are stored in the profile (profile.data.seen_tips).

const TEXT := {
	"tab_inventory": "Your inventory. Left-click food to eat it or gear to wear it. Right-click for more options; drag items to rearrange them.",
	"tab_equipment": "What you're wearing. Click an item to take it off. \"Equipment stats\" shows every bonus.",
	"tab_prayer": "Prayers. Wards (keys 1, 2, 3) cut damage from one style. Right-click a prayer to add it to your quick prayers, then click the prayer orb.",
	"tab_magic": "Your spellbook. With a staff, click a spell to autocast it. Otherwise click a spell, then an enemy.",
	"tab_combat": "Attack style, auto retaliate and your special attack (E). Your weapon's max hit is at the top.",
	"tab_stats": "Your levels this match, with your exact accuracy and max hit for each style.",
	"tab_loadouts": "Switch gear in one key: Z / X / C swap to your melee, ranged or magic set; V / B / N equip a saved preset (Shift saves one).",
	"tab_quickchat": "Quick chat to your team. Keys 8, 9 and 0 send the first three.",
	"tab_challenges": "Challenges you're working on. They finish at the end of the match.",
	"tab_options": "Quick in-match settings. Every option is also in the main menu's Options.",
	"screen_play": "Pick a mode card and press Play. Everything else is optional.",
	"screen_barracks": "Your classes, unlocks, challenges, prestige and stats. Create-a-class unlocks at combat level 4.",
	"screen_editor": "Click a loadout slot on the left, then pick an item from the bank on the right. Greyed items show their unlock level.",
	"screen_options": "Search for any setting at the top, or browse the categories on the left.",
	"hud_first_match": "Left-click to walk or attack. Right-click anything for options. F1-F5 switch side-panel tabs; 1/2/3 pray against melee, ranged and magic.",
}


static func seen(data: Dictionary) -> Array:
	if not data.has("seen_tips") or not (data["seen_tips"] is Array):
		data["seen_tips"] = []
	return data["seen_tips"]


static func should_show(data: Dictionary, id: String) -> bool:
	if bool((data.get("settings", {}) as Dictionary).get("tips_off", false)):
		return false
	return TEXT.has(id) and not seen(data).has(id)


static func mark(data: Dictionary, id: String) -> void:
	var s := seen(data)
	if not s.has(id):
		s.append(id)


## Shows the tip once (if not seen) as a TipCard inside `parent`; returns the card or null.
static func show_once(profile: Profile, id: String, parent: Control, anchor_rect: Rect2 = Rect2()) -> TipCard:
	if profile == null or not should_show(profile.data, id):
		return null
	mark(profile.data, id)
	profile.save()
	var card := TipCard.make(str(TEXT[id]))
	parent.add_child(card)
	card.place(anchor_rect)
	return card
