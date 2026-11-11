class_name ContextEntries
extends RefCounted
## Builds right-click menu entries for every target type (OSRS layout: verb in white, player names in team
## colour, items in orange, spells in green, the left-click default first and "Cancel" last). Pure data, so
## tests can check the entries without a scene. Each entry: {bb, text, intent?, action?, args?}.
## intent: sent to the server as is; action: handled by the client (examine, follow, target a spell...).

const WHITE := "ffffff"
const ITEM := "ff9040"
const SPELL := "40ff60"
const PRAYER := "8fd8ff"


static func entry(verb: String, target_bb: String, target_plain: String, intent: Dictionary = {}, action: String = "", args: Dictionary = {}) -> Dictionary:
	var bb := "[color=#%s]%s[/color]" % [WHITE, verb]
	if target_bb != "":
		bb += " " + target_bb
	return {"bb": bb, "text": (verb + " " + target_plain).strip_edges(), "intent": intent, "action": action, "args": args}


static func cancel() -> Dictionary:
	return {"bb": "[color=#%s]Cancel[/color]" % WHITE, "text": "Cancel", "intent": {}, "action": "cancel", "args": {}}


static func colored(text: String, hex: String) -> String:
	return "[color=#%s]%s[/color]" % [hex, text]


## OSRS-style level colour relative to yours (green lower, yellow equal, red higher); the number is always shown.
static func level_hex(their: int, mine: int) -> String:
	var d := their - mine
	if d == 0:
		return "ffff00"
	if d < 0:
		return "40ff40" if d <= -10 else "c0ff00"
	return "ff3030" if d >= 10 else "ff9040"


static func player_label(pub: Dictionary, team_hex: String, my_level: int) -> String:
	var nm := str(pub.get("name", "?")) + (" [BOT]" if bool(pub.get("bot", false)) else "")
	var cl := int(pub.get("cl", 1))
	return "%s %s" % [colored(nm, team_hex), colored("(level-%d)" % cl, level_hex(cl, my_level))]


## Entries for a fighter under the mouse. me: the viewer's "me" snapshot dict.
static func player(pub: Dictionary, me: Dictionary, is_enemy: bool, team_hex: String, my_level: int) -> Array:
	var out: Array = []
	var fid := int(pub.get("id", -1))
	var plain := str(pub.get("name", "?"))
	var lbl := player_label(pub, team_hex, my_level)
	if is_enemy:
		out.append(entry("Attack", lbl, plain, {"type": "attack", "target": fid}))
		for sid in me.get("unlocked_spells", []):
			var sp: Dictionary = DB.spells.get(sid, {})
			if sp.is_empty() or str(sp["book"]) != str(me.get("spellbook", "")):
				continue
			if int(sp.get("freeze", 0)) > 0 or int(sp.get("max_hit", 0)) > 0 and str(sid) == str(me.get("autocast", "")):
				out.append(entry("Cast", "%s -> %s" % [colored(str(sp["name"]), SPELL), lbl], "%s -> %s" % [sp["name"], plain], {"type": "cast", "spell": sid, "target": fid}))
	else:
		var p: Vector2i = pub.get("pos", Vector2i.ZERO)
		out.append(entry("Follow", lbl, plain, {"type": "move", "x": p.x, "y": p.y}))
	out.append(entry("Examine", lbl, plain, {}, "examine_player", {"id": fid}))
	return out


static func ground(tile: Vector2i) -> Array:
	return [entry("Walk here", "", "", {"type": "move", "x": tile.x, "y": tile.y})]


## The full world menu: whatever is under the mouse, then Walk here, then Cancel.
static func world(pub: Dictionary, me: Dictionary, is_enemy: bool, team_hex: String, my_level: int, tile: Vector2i, tile_ok: bool) -> Array:
	var out: Array = []
	if not pub.is_empty():
		out.append_array(player(pub, me, is_enemy, team_hex, my_level))
	if tile_ok:
		out.append_array(ground(tile))
	out.append(cancel())
	return out


static func item_verb(it: Dictionary) -> String:
	var slot := str(it.get("slot", ""))
	if slot == "weapon":
		return "Wield"
	if slot != "":
		return "Wear"
	return "Eat" if str(it.get("kind", "")) == "food" else "Drink"


static func item(slot_index: int, item_id: String) -> Array:
	var it := DB.item(item_id)
	var nm := colored(str(it.get("name", item_id)), ITEM)
	var plain := str(it.get("name", item_id))
	return [
		entry(item_verb(it), nm, plain, {"type": "use", "slot": slot_index, "id": item_id}),
		entry("Examine", nm, plain, {}, "examine_item", {"id": item_id}),
		cancel(),
	]


static func equipment(slot_name: String, item_id: String) -> Array:
	if item_id == "":
		return [cancel()]
	var it := DB.item(item_id)
	var nm := colored(str(it.get("name", item_id)), ITEM)
	var plain := str(it.get("name", item_id))
	return [
		entry("Remove", nm, plain, {"type": "unequip", "slot": slot_name}),
		entry("Examine", nm, plain, {}, "examine_item", {"id": item_id}),
		cancel(),
	]


static func prayer(pid: String, active: bool, unlocked: bool, in_quick: bool) -> Array:
	var p: Dictionary = DB.prayers.get(pid, {})
	var nm := colored(str(p.get("name", pid)), PRAYER)
	var plain := str(p.get("name", pid))
	var out: Array = []
	if unlocked:
		out.append(entry("Deactivate" if active else "Activate", nm, plain, {"type": "prayer", "id": pid}))
		out.append(entry("Remove from quick prayers" if in_quick else "Add to quick prayers", nm, plain, {}, "quick_prayer", {"id": pid}))
	out.append(entry("Examine", nm, plain, {}, "examine_prayer", {"id": pid}))
	out.append(cancel())
	return out


static func spell(sid: String, unlocked: bool, has_staff: bool, is_autocast: bool) -> Array:
	var sp: Dictionary = DB.spells.get(sid, {})
	var nm := colored(str(sp.get("name", sid)), SPELL)
	var plain := str(sp.get("name", sid))
	var out: Array = []
	if unlocked:
		if has_staff:
			if is_autocast:
				out.append(entry("Stop autocasting", nm, plain, {"type": "spell", "spell": ""}))
			else:
				out.append(entry("Autocast", nm, plain, {"type": "spell", "spell": sid}))
		out.append(entry("Cast", nm + " on...", plain, {}, "target_spell", {"id": sid}))
	out.append(entry("Examine", nm, plain, {}, "examine_spell", {"id": sid}))
	out.append(cancel())
	return out
