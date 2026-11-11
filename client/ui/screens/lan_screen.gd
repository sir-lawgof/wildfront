class_name LanScreen
extends MenuScreen
## LAN multiplayer: host or join by IP, the lobby list, and Start (host). Match settings come from Play.

var status: Label
var players: RichTextLabel


func back() -> void:
	menus.click()
	if menus.net != null:
		menus.net.close()
	menus.show_main()


func build() -> void:
	window("LAN multiplayer", 900, 720, "lan")
	var net := menus.net
	text("One player hosts; others join with the host's IP address (port %d). Humans are split across teams and bots fill the empty slots. The host picks mode, map and playlist on the Play screen." % NetSession.PORT, 15)
	var spec_cb := CheckBox.new()
	spec_cb.text = "Join or host as a spectator (watch with the overlay, don't play)"
	spec_cb.focus_mode = Control.FOCUS_NONE
	var me := func() -> Dictionary:
		return {"name": str(profile().data["name"]), "class_def": profile().selected_class_def(), "levels": profile().levels(), "spectator": spec_cb.button_pressed}
	var hb := row()
	hb.add_child(UITheme.button("Host game", func(): menus.click(); net.host(me.call())))
	var ip := LineEdit.new()
	ip.placeholder_text = "Host IP, e.g. 192.168.1.20"
	ip.text = "127.0.0.1"
	ip.custom_minimum_size.x = 300
	hb.add_child(ip)
	hb.add_child(UITheme.button("Join", func(): menus.click(); net.join(ip.text.strip_edges(), me.call())))
	win.body.add_child(spec_cb)
	status = text("", 16, UITheme.YELLOW)
	win.heading("Players in lobby", "classes")
	players = UITheme.rich("", 16, false)
	players.custom_minimum_size = Vector2(840, 200)
	win.body.add_child(players)
	var pc := menus.play_cfg
	text("Match settings: %s on %s, %s playlist (change them on the Play screen)" % [DB.modes["modes"][pc["mode"]]["name"], DB.maps[pc["map"]]["name"], DB.modes["playlists"][pc["playlist"]]["name"]], 15, UITheme.DIM)
	win.add_secondary("Leave / Back", back, "Esc")
	win.add_secondary("Tournament helper", func(): menus.click(); menus.show_tournament())
	win.add_secondary("Match settings", func(): menus.click(); menus.show_play())
	win.add_primary("Start match (host)", func():
		menus.click()
		if net.is_host:
			net.start_match(menus.match_cfg())
		else:
			status.text = "Only the host can start the match.")
	for c in net.status.get_connections():
		net.status.disconnect(c["callable"])
	for c in net.lobby_changed.get_connections():
		net.lobby_changed.disconnect(c["callable"])
	net.status.connect(func(t: String):
		if is_instance_valid(status):
			status.text = t)
	net.lobby_changed.connect(_on_lobby)
	if net.active():
		_on_lobby(net._lobby_list() if net.is_host else [])


func _on_lobby(list: Array) -> void:
	if not is_instance_valid(players):
		return
	var t := ""
	var cls: Array = list.filter(func(p): return not bool(p.get("spectator", false))).map(func(p): return int(p["cl"]))
	if cls.size() >= 2 and int(cls.max()) - int(cls.min()) > Matchmaker.window(0.0):
		t += "[color=#ff981f]Combat levels %d-%d: wider than the %d-level casual window. Consider a bracket playlist for even gear.[/color]\n" % [int(cls.min()), int(cls.max()), Matchmaker.window(0.0)]
	for p in list:
		t += "%s  (combat %d)%s%s\n" % [p["name"], int(p["cl"]), "  [host]" if int(p["peer"]) == 1 else "", "  [spectator]" if bool(p.get("spectator", false)) else ""]
	players.text = t
