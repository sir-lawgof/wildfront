class_name RankedScreen
extends MenuScreen
## U4 Ranked: season, your rank, points, cosmetic rewards and the ranked queues (LAN host).

var status: Label


func back() -> void:
	menus.click()
	menus.show_play()


func build() -> void:
	window("Ranked", 1000, 760, "ranked")
	var p := profile()
	var now := int(Time.get_unix_time_from_system())
	var st: Dictionary = p.data["ranked"]
	var unlocked := p.unlocked().has("feature:ranked")
	var feat := Brackets.featured(now)
	text("Season %d  -  %d days left   ·   Duel and Last Stand on this week's featured bracket: %s" % [int(st["season"]) + 1, Ranked.season_days_left(now), Brackets.display_name(feat)], 16, UITheme.GOLD)
	var rk := row()
	rk.add_child(UITheme.icon_rect("ranked", 44))
	rk.add_child(UITheme.label(Ranked.visible_rank(st), 40, UITheme.YELLOW))
	var peak := ("Season peak: %s   ·   " % str(Ranked.rank_for(float(st["peak"]))["label"])) if float(st["peak"]) > 0.0 else ""
	var wr := float(st["wins"]) / maxf(1.0, float(st["matches"]))
	text("%s%d matches, %d wins   ·   %d points" % [peak, int(st["matches"]), int(st["wins"]), int(st["points"])])
	text("You earn %d points per win and %d per loss: about %d points an hour at a 50%% win rate%s." % [int(DB.ranked["points"]["win"]), int(DB.ranked["points"]["loss"]), int(round(Ranked.points_per_hour(0.5))), (", %d at your %d%%" % [int(round(Ranked.points_per_hour(wr))), int(wr * 100)]) if int(st["matches"]) >= 5 else ""], 15, UITheme.DIM)
	win.heading("Season rewards (cosmetic only)", "trophy")
	for r in DB.ranked["points_rewards"]:
		var got := int(st["points"]) >= int(r["points"])
		var hours := maxf(0.0, (int(r["points"]) - int(st["points"])) / Ranked.points_per_hour(maxf(wr, 0.5) if int(st["matches"]) >= 5 else 0.5))
		var hb := row()
		hb.add_child(UITheme.icon_rect("check" if got else "lock", 20))
		hb.add_child(UITheme.label("%5d  %s%s" % [int(r["points"]), str(r["name"]), "" if got else ("  (about %.0f h)" % hours)], 15, UITheme.YELLOW if got else UITheme.CREAM))
	var peaks: Array = []
	for b in DB.ranked["peak_rewards"]:
		peaks.append("%s: %s" % [b, str(DB.ranked["peak_rewards"][b]).split(":")[1].replace("_", " ")])
	text("End of season, by peak rank: " + ", ".join(peaks), 14, UITheme.DIM)
	text("Ranked is human vs human only: bots never play and kills on bots never count. Host or join a LAN lobby with enough players, then start here (host). Leaving a ranked match counts as a loss and adds a queue cooldown.", 14, UITheme.DIM)
	status = text("", 16, UITheme.RED)
	if not unlocked:
		status.text = "Ranked unlocks at combat level 20 (you're %d)." % p.combat_level()
	win.add_secondary("Back", back, "Esc")
	win.add_secondary("LAN lobby", func(): menus.click(); menus.show_lan())
	for i in DB.ranked["modes"].size():
		var mode := str(DB.ranked["modes"][i])
		var b: Button
		if i == 0:
			b = win.add_primary("Ranked %s" % str(DB.modes["modes"][mode]["name"]), func(): status.text = _start(mode))
		else:
			b = win.add_secondary("Ranked %s" % str(DB.modes["modes"][mode]["name"]), func(): status.text = _start(mode))
		b.disabled = not unlocked


## Starts a ranked LAN match if allowed; returns an explanation if not.
func _start(mode: String) -> String:
	var p := profile()
	var net := menus.net
	if not p.unlocked().has("feature:ranked"):
		return "Ranked unlocks at combat level 20."
	var wait := Progression.leave_cooldown_s(p.data["ranked"]["leave_times"], int(Time.get_unix_time_from_system()))
	if wait > 0:
		return "Queue cooldown for leaving ranked matches: %d:%02d left." % [wait / 60, wait % 60]
	var need := 2 * int(DB.modes["modes"][mode]["team_size"])
	if net == null or not net.active():
		return "Ranked needs %d human players. Host a LAN lobby (LAN) and start from here." % need
	if not net.is_host:
		return "Only the host can start a ranked match."
	var humans: Array = net._lobby_list().filter(func(x): return not bool(x.get("spectator", false)))
	if humans.size() != need:
		return "Ranked %s needs exactly %d players in the lobby (you have %d)." % [str(DB.modes["modes"][mode]["name"]), need, humans.size()]
	net.start_match({"mode": mode, "map": str(DB.modes["modes"][mode]["maps"][0]), "playlist": Ranked.featured_playlist(),
		"ranked": true, "pre_ticks": 10, "private": {"bots": false}})
	return ""
