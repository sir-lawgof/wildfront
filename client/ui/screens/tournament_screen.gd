class_name TournamentScreen
extends MenuScreen
## U8 tournament helper: create a bracket, report results or play a match on LAN.

const TOUR_PATH := "user://tournament.json"


func back() -> void:
	menus.click()
	menus.show_lan()


static func load_tour() -> Dictionary:
	if FileAccess.file_exists(TOUR_PATH):
		var j = JSON.parse_string(FileAccess.get_file_as_string(TOUR_PATH))
		if j is Dictionary:
			return _ints(j)
	return {}


## JSON turns ints into floats; the tournament logic compares ints.
static func _ints(t: Dictionary) -> Dictionary:
	for k in ["size", "final", "grand_final"]:
		if t.has(k):
			t[k] = int(t[k])
	for m in t.get("matches", []):
		for k in ["id", "round", "winner", "loser"]:
			m[k] = int(m[k])
		for side in ["a", "b"]:
			for k in m[side]:
				if k != "bye":
					m[side][k] = int(m[side][k])
	return t


static func save_tour(t: Dictionary) -> void:
	var f := FileAccess.open(TOUR_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(t, "\t"))


## Called after a LAN tournament match: reports the winner (the human on the winning team).
static func apply_result(summary: Dictionary, net: NetSession) -> void:
	if not summary.has("tournament_match") or net == null or not net.is_host:
		return
	var t := load_tour()
	if t.is_empty():
		return
	var w := int(summary.get("winner", -1))
	for r in summary.get("rows", []):
		if int(r["team"]) == w and not bool(r.get("bot", false)):
			var idx := (t["entrants"] as Array).find(str(r["name"]))
			if idx >= 0 and Tournament.report(t, int(summary["tournament_match"]), idx):
				save_tour(t)
			return


func build() -> void:
	var t := load_tour()
	window("Tournament", 1000, 780, "tournament")
	var net := menus.net
	if t.is_empty():
		text("Enter one player per line (2-16). Matches are private Duels using the Play screen's playlist. On LAN, players whose names match the lobby can play their match while everyone else spectates; otherwise report results by hand.", 15)
		var names := TextEdit.new()
		names.custom_minimum_size = Vector2(500, 300)
		var lobby_names: Array = []
		if net != null and net.is_host:
			for p in net._lobby_list():
				if not bool(p.get("spectator", false)):
					lobby_names.append(str(p["name"]))
		names.text = "\n".join(lobby_names)
		win.body.add_child(names)
		var kind := option(win.body, "Format", [["single", "Single elimination"], ["double", "Double elimination"]], "single")
		win.add_secondary("Back", back, "Esc")
		win.add_primary("Start tournament", func():
			var list: Array = []
			for line in names.text.split("\n"):
				var nm := line.strip_edges().left(12)
				if nm != "" and not list.has(nm):
					list.append(nm)
			if list.size() < 2 or list.size() > 16:
				return
			save_tour(Tournament.create(list, val(kind)))
			menus.show_tournament())
		return
	if Tournament.is_done(t):
		var hb := row()
		hb.add_child(UITheme.icon_rect("crown", 32))
		hb.add_child(UITheme.label("Champion: %s" % str(t["entrants"][Tournament.champion(t)]), 28, UITheme.YELLOW))
		for st in Tournament.standings(t):
			text("%d.  %s" % [int(st[0]), str(t["entrants"][int(st[1])])], 18)
	var ready := Tournament.ready_matches(t)
	for m in t["matches"]:
		if bool(m.get("bye", false)) or bool(m.get("skipped", false)):
			continue
		var mid := int(m["id"])
		var a := Tournament.slot_entrant(t, m["a"])
		var b := Tournament.slot_entrant(t, m["b"])
		if a == Tournament.BYE or b == Tournament.BYE:
			continue
		var r := row()
		var res := ""
		if int(m["winner"]) >= 0:
			res = "  ->  %s wins" % str(t["entrants"][int(m["winner"])])
		var lab := UITheme.label(Tournament.match_label(t, mid) + res, 16, UITheme.GOLD if ready.has(mid) else UITheme.CREAM)
		lab.custom_minimum_size.x = 480
		r.add_child(lab)
		if ready.has(mid):
			for e in [a, b]:
				r.add_child(UITheme.button("%s won" % str(t["entrants"][e]), func():
					var tt := load_tour()
					Tournament.report(tt, mid, e)
					save_tour(tt)
					menus.show_tournament()))
			var peers := _peers(t, a, b)
			if not peers.is_empty():
				r.add_child(UITheme.button("Play on LAN", func():
					var cfg := menus.match_cfg()
					cfg["mode"] = "duel"
					cfg["map"] = "castle_courtyard"
					cfg["only_peers"] = peers
					cfg["tournament_match"] = mid
					var p: Dictionary = cfg.get("private", {})
					p["bots"] = false
					cfg["private"] = p
					net.start_match(cfg)))
	win.add_secondary("Back", back, "Esc")
	win.add_secondary("New tournament", func():
		DirAccess.remove_absolute(TOUR_PATH)
		menus.show_tournament())


## LAN peer ids for two entrants, if both are in the host's lobby by name.
func _peers(t: Dictionary, a: int, b: int) -> Array:
	var net := menus.net
	if net == null or not net.is_host:
		return []
	var out: Array = []
	for e in [a, b]:
		for p in net._lobby_list():
			if str(p["name"]) == str(t["entrants"][e]):
				out.append(int(p["peer"]))
				break
	return out if out.size() == 2 else []
