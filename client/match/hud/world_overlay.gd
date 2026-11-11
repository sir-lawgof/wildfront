class_name WorldOverlay
extends Control
## World-space UI drawn in screen space (UI4): one OverheadStack per player (overhead prayer, frozen,
## special ready, name, HP bar) and hitsplats. Every frame the stacks are placed over the heads and
## pushed apart so labels and icons never cover each other. Names show only on hover, on your target,
## and for teammates (setting). Nothing is created or freed per frame except splats.

const SPLAT_OFFSETS := [Vector2(0, 0), Vector2(0, -30), Vector2(-26, -15), Vector2(26, -15)]

var stacks: Dictionary = {}   ## fid -> OverheadStack
var splats: Array = []        ## Hitsplat
var hover_id: int = -1
var show_team_names: bool = true
var _placed: Array = []
var _ob_labels: Array = []    ## Label per obelisk letter (pool)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func add_splat(fid: int, amount: int, kind: String, is_max: bool) -> void:
	var used := {}
	for s in splats:
		if (s as Hitsplat).owner_id == fid:
			used[(s as Hitsplat).slot] = true
	var slot := 0
	while used.has(slot) and slot < 3:
		slot += 1
	var h := Hitsplat.new().setup(kind, amount, is_max, slot, fid)
	add_child(h)
	splats.append(h)


func _stack(fid: int) -> OverheadStack:
	if not stacks.has(fid):
		var s := OverheadStack.new()
		add_child(s)
		stacks[fid] = s
	return stacks[fid]


## Obelisk letters: the 3D scene only places markers (group "objective_label"); the text is a Label here.
func _sync_objective_labels(camera: Camera3D) -> void:
	var marks := get_tree().get_nodes_in_group("objective_label") if is_inside_tree() else []
	while _ob_labels.size() < marks.size():
		var l := UiStyle.overlay_label(30, Color.WHITE, 5, HORIZONTAL_ALIGNMENT_CENTER)
		add_child(l)
		move_child(l, 0)  # under the player stacks
		_ob_labels.append(l)
	for i in range(_ob_labels.size()):
		var l: Label = _ob_labels[i]
		var ok := i < marks.size() and (marks[i] as Node3D).is_visible_in_tree() and not camera.is_position_behind((marks[i] as Node3D).global_position)
		l.visible = ok
		if ok:
			var m: Node3D = marks[i]
			l.text = str(m.get_meta("text", ""))
			l.size = l.get_combined_minimum_size()
			l.position = (camera.unproject_position(m.global_position) - l.size / 2.0).round()


## camera: the match camera; actors: fid -> ActorView; me: viewer snapshot; target: your current target id.
func sync(camera: Camera3D, actors: Dictionary, my_id: int, my_team: int, ffa: bool, me: Dictionary, spectating: bool, delta: float) -> void:
	_sync_objective_labels(camera)
	var seen := {}
	var vis: Array = []
	var my_target := int(me.get("target", -1))
	var ally_icon := UiArt.icon("team_ally")
	var enemy_icon := UiArt.icon("team_enemy")
	for fid in actors:
		var a: ActorView = actors[fid]
		var pub: Dictionary = a.pub
		if pub.is_empty():
			continue
		seen[fid] = true
		var st := _stack(fid)
		var dead := bool(pub.get("dead", false))
		var head := a.global_position + Vector3(0, a.head_height(), 0)
		if dead or not a.visible or camera.is_position_behind(head):
			st.visible = false
			continue
		var icons: Array = []
		var ovh := str(pub.get("ovh", ""))
		if ovh != "":
			var t := UiArt.tex("overhead_" + ovh)
			if t == null:
				t = UiArt.icon("prayer_" + ovh)
			if t != null:
				icons.append(t)
		if bool(pub.get("frozen", false)):
			icons.append(UiArt.icon("frozen"))
		if int(fid) == my_id and bool(me.get("spec_armed", false)):
			icons.append(UiArt.icon("spec_ready"))
		var is_ally := not ffa and int(pub["team"]) == my_team and not spectating
		var name_on := int(fid) != my_id and int(fid) == hover_id or int(fid) == my_target or (is_ally and show_team_names and int(fid) != my_id)
		var col := Color("ffff00") if int(fid) == my_id else UITheme.team_color(int(pub["team"]), my_team, ffa and int(fid) != my_id).lightened(0.25)
		if spectating:
			col = (UiStyle.ally() if int(pub["team"]) == 0 else UiStyle.enemy()).lightened(0.25)
		var nm := str(pub.get("name", "")) + (" [BOT]" if bool(pub.get("bot", false)) else "")
		var hp := int(pub.get("hp", 99))
		var mx := maxi(1, int(pub.get("max_hp", 99)))
		var ti: Texture2D = null
		if int(fid) != my_id and str(pub.get("npc", "")) == "":
			ti = ally_icon if (is_ally or (spectating and int(pub["team"]) == 0)) else enemy_icon
		st.set_state(icons, nm, col, name_on, float(hp) / mx, hp < mx, ti)
		st.anchor_screen = camera.unproject_position(head)
		st.visible = not st.is_empty_stack()
		if st.visible:
			vis.append(st)
	for fid in stacks.keys():
		if not seen.has(fid):
			(stacks[fid] as Node).queue_free()
			stacks.erase(fid)
	# De-clutter: nearest first (lowest on screen), then push each stack up until it overlaps nothing.
	vis.sort_custom(func(x, y): return (x as OverheadStack).anchor_screen.y > (y as OverheadStack).anchor_screen.y)
	_placed.clear()
	for s in vis:
		var st: OverheadStack = s
		var r := Rect2(st.anchor_screen - Vector2(st.size.x / 2.0, st.size.y), st.size)
		for _i in 8:
			var hit := false
			for p in _placed:
				var pr: Rect2 = p
				if pr.grow(1).intersects(r):
					r.position.y = pr.position.y - r.size.y - 2
					hit = true
			if not hit:
				break
		_placed.append(r)
		st.position = r.position.round()
	# Splats sit on the body (OSRS diamond of up to four).
	for s in splats.duplicate():
		var h: Hitsplat = s
		if not h.tick(delta):
			splats.erase(h)
			h.queue_free()
			continue
		var a: ActorView = actors.get(h.owner_id)
		if a == null:
			h.visible = false
			continue
		var body := a.global_position + Vector3(0, a.head_height() * 0.55, 0)
		if camera.is_position_behind(body):
			h.visible = false
			continue
		h.visible = true
		h.position = (camera.unproject_position(body) + SPLAT_OFFSETS[h.slot % 4] - h.size / 2.0).round()
