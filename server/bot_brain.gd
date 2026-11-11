class_name BotBrain
extends RefCounted
## Server-side bot (GDD 3 "Bots"): picks a target, keeps the right overhead against the
## target's weapon style (with a human-like reaction delay), eats, switches to the style the
## target isn't praying against, freezes and kites melee, and specs when the target is low.
## Bots only ever send intents, like a real client.
## Skill (0-1) scales every behaviour through data/bots.json (SKILL_OVER_LEVEL section 4): ward reaction and
## accuracy, off-prayer punishes, switch speed, eating (danger-based, combo eats, no wasted food), spec timing
## (stacking on frozen targets, holding into a ward), freeze use and escapes, line of sight, not chasing into
## a 2v1, and focus fire.

var id: int = 0
var skill: float = 0.7          ## 0..1, see data/bots.json
var reaction: int = 2           ## ticks before it notices a gear switch
var params: Dictionary = {}     ## behaviour values for this skill (data/bots.json skill_curve)
var _wards: Dictionary = {}     ## enemy id -> [believed ward, actual ward, tick the actual one went up]
var _retreat_until: int = -1    ## stepping out of line of sight until this tick
var _caution_tick: int = -10
var _boost_life: int = -1       ## life the boost-prayer habit was last rolled for
var _boost_on: bool = true
var perceived: Dictionary = {}  ## enemy id -> style the bot believes they're using
var _changes: Dictionary = {}   ## enemy id -> [style, tick first seen]
var _last_switch_tick: int = -10
var _last_kite_tick: int = -10
var _spec_weapon_slot: int = -1
var _primary: String = ""
var _objective_minded: bool = false
var _chatted_low: bool = false
var rng := RandomNumberGenerator.new()
## Data-driven behaviour (U1, data/training.json): mode, reaction_ticks, prayer_accuracy, pray, eat_hp, eat_delay,
## fake_switch_chance, spec_hp, spec_chance, attack_range, cycle_every, telegraph_ticks, walk. Empty = normal bot.
var config: Dictionary = {}
var _ate_tick: int = -100
var _pending_switch: Array = []   ## [style, tick] after a fake switch
var _cycle_attacks: int = 0
var _cycle_last_attack: int = -1
var _tele_state: String = "switch"
var _tele_until: int = 0
var _tele_attack_from: int = 0
var _walk_set: bool = false
var _route: Array = []            ## flank waypoints for this life (map "bot_routes"), consumed as reached
var _was_alive: bool = false

const QUICK_CHAT := ["Freeze them!", "Spec now!", "Falling back!", "On me!", "gf", "Nice one."]


func _init(p_id: int, p_skill: float, seed: int) -> void:
	id = p_id
	rng.seed = seed
	set_skill(p_skill)
	_objective_minded = rng.randf() < 0.6


## Every behaviour value for a skill level, from data/bots.json.
static func skill_params(s: float) -> Dictionary:
	var out := {}
	var curve: Dictionary = DB.bots.get("skill_curve", {})
	for k in curve:
		var v := curve_value(curve[k], s)
		var c: Dictionary = curve[k]
		if bool(c.get("round", false)):
			out[k] = int(round(v))
		else:
			out[k] = v
	return out


## Piecewise-linear value of one skill curve ([[skill, value], ...], sorted by skill) at skill s.
static func curve_value(c: Dictionary, s: float) -> float:
	var pts: Array = c.get("points", [])
	s = clampf(s, 0.0, 1.0)
	if pts.is_empty():
		return 0.0
	if s <= float(pts[0][0]):
		return float(pts[0][1])
	for i in range(1, pts.size()):
		var x0 := float(pts[i - 1][0])
		var x1 := float(pts[i][0])
		if s <= x1:
			return lerpf(float(pts[i - 1][1]), float(pts[i][1]), (s - x0) / maxf(x1 - x0, 1e-9))
	return float(pts[pts.size() - 1][1])


func set_skill(s: float) -> void:
	skill = s
	params = skill_params(s)
	reaction = maxi(0, int(_p("reaction_ticks")))


## A behaviour value: the training config's override if it has one, otherwise the skill curve's.
func _p(key: String) -> Variant:
	return config.get(key, params.get(key, 0))


## Rolls a behaviour chance. 0 and 1 don't draw a random number, so behaviours a skill level doesn't have leave
## the bot's random stream exactly as it was before the skill model (skill 0.7 replays the old bot).
func _chance(key: String) -> bool:
	var c := clampf(float(_p(key)), 0.0, 1.0)
	if c <= 0.0:
		return false
	if c >= 1.0:
		return true
	return rng.randf() < c


## Applies a training / exam behaviour config (see data/training.json _doc).
func configure(cfg: Dictionary) -> void:
	config = cfg.duplicate()
	set_skill(float(cfg.get("skill", skill)))


func _mode() -> String:
	return str(config.get("mode", "fight"))


func think(sim: Sim) -> void:
	var me := sim.get_fighter(id)
	if me == null:
		return
	if not me.is_alive():
		_spec_weapon_slot = -1
		_chatted_low = false
		_was_alive = false
		return
	if not _was_alive:
		_was_alive = true
		_pick_route(sim, me)
	if _primary == "" or sim.tick < 3:
		_primary = str(me.loadout.get("primary", ""))
	_perceive(sim, me)
	if sim.phase != "live":
		return
	if bool(config.get("walk", false)) and not _walk_set:
		_walk_set = true
		sim.queue_intent(id, {"type": "run", "on": false})
	if _mode() == "passive":
		return
	_supplies(sim, me)
	var t := _choose_target(sim, me)
	if bool(config.get("pray", true)):
		_prayers(sim, me, t)
	match _mode():
		"flee":
			_flee(sim, me, t)
			return
		"freezer":
			_freezer(sim, me, t)
			return
		"telegraph":
			_telegraph(sim, me, t)
			return
		"cycle":
			_cycle(sim, me, t)
			return
	if not _route.is_empty() and _follow_route(sim, me, t):
		return
	if sim.rules.type == "domination" and _objective_minded and _play_objective(sim, me, t):
		return
	if t != null:
		_fight(sim, me, t)
	else:
		_roam(sim, me)


# ---------------------------------------------------------------- perception

func _perceive(sim: Sim, me: Fighter) -> void:
	for o in sim.fighters.values():
		var e: Fighter = o
		if not sim.rules.can_attack(me, e) or not e.is_alive():
			continue
		if MapGrid.chebyshev(e.pos, me.pos) > 20:
			continue
		var style := e.attack_style() if e.npc_kind == "" else "magic"
		if not perceived.has(e.id):
			perceived[e.id] = _read(sim, e.id, style)
			continue
		if perceived[e.id] == style:
			_changes.erase(e.id)
			continue
		if not _changes.has(e.id) or _changes[e.id][0] != style:
			_changes[e.id] = [style, sim.tick]
		elif sim.tick - int(_changes[e.id][1]) >= reaction:
			perceived[e.id] = _read(sim, e.id, style)
			if perceived[e.id] == style:
				_changes.erase(e.id)


## Beginners misread gear: with misread_chance the bot takes the wrong style and only corrects itself a few
## ticks later (after taking the hits that show it).
func _read(sim: Sim, eid: int, style: String) -> String:
	if not _chance("misread_chance"):
		return style
	var others: Array = ["melee", "ranged", "magic"].filter(func(x): return x != style)
	_changes[eid] = [style, sim.tick + 4]
	return str(others[rng.randi_range(0, others.size() - 1)])


# ---------------------------------------------------------------- supplies

func _slot_of(me: Fighter, pred: Callable) -> int:
	return me.find_item(pred)


## The most the threat could hit this bot for next (0 if no threat): what a careful player eats against.
func _danger(sim: Sim, me: Fighter) -> int:
	var th: Fighter = null
	if me.last_attacked_by != -1 and sim.tick - me.last_attacked_tick < 8:
		th = sim.get_fighter(me.last_attacked_by)
	if th == null:
		th = sim.get_fighter(me.target_id)
	if th == null or not th.is_alive() or th.npc_kind != "":
		return 0
	var style := th.attack_style()
	var mx := Combat.fighter_max_hit(th, style, th.current_spell())
	if me.protect_style() == style:
		mx = Combat.protect_damage(mx, float(sim.rule("protect_reduction", DB.protect_reduction)))
	return mx


func _supplies(sim: Sim, me: Fighter) -> void:
	var smart := clampf(float(_p("smart_eat")), 0.0, 1.0)
	var danger := _danger(sim, me)
	var low := int(_p("eat_hp"))
	if danger > 0 and not config.has("eat_hp"):
		# Experts eat just enough to stay out of the threat's max-hit range (every bite delays their next attack).
		low = int(round(lerpf(float(low), float(danger + 1), smart)))
	low = clampi(low, 20, 70)
	var hesitate := _chance("eat_hesitation")
	var pike := _slot_of(me, func(it): return str(it.get("timer", "")) == "food")
	var pike_heal := int(DB.item("pike").get("heal", 20))
	# Careful players don't eat into wasted healing.
	var wasteful := me.hp + pike_heal > me.max_hp and _chance("smart_eat")
	if me.hp < low and me.food_timer == 0 and not hesitate and not wasteful:
		if pike >= 0:
			sim.queue_intent(id, {"type": "use", "slot": pike})
			_ate_tick = sim.tick
			# Emergency: one bite won't lift us out of max-hit range, so combo eat (main food, combo food, brew).
			if danger > 0 and me.hp + pike_heal <= danger and _chance("combo_chance"):
				var c := _slot_of(me, func(it): return str(it.get("timer", "")) == "combo")
				if c >= 0 and me.combo_timer == 0:
					sim.queue_intent(id, {"type": "use", "slot": c})
				var b := _slot_of(me, func(it): return str(it.get("effect", "")) == "brew")
				if b >= 0 and me.potion_timer == 0:
					sim.queue_intent(id, {"type": "use", "slot": b})
		else:
			var b := _slot_of(me, func(it): return str(it.get("effect", "")) == "brew")
			if b >= 0 and me.potion_timer == 0:
				sim.queue_intent(id, {"type": "use", "slot": b})
	if me.hp < 28 and me.combo_timer == 0 and not hesitate:
		var c := _slot_of(me, func(it): return str(it.get("timer", "")) == "combo")
		if c >= 0:
			sim.queue_intent(id, {"type": "use", "slot": c})
	if me.hp < 55 and me.potion_timer == 0 and me.hp >= low:
		var b := _slot_of(me, func(it): return str(it.get("effect", "")) == "brew")
		if b >= 0 and me.count_item("pike") <= 2:
			sim.queue_intent(id, {"type": "use", "slot": b})
	if me.potion_timer == 0 and (me.prayer_points < 20 or int(me.levels["attack"]) < int(me.base_levels["attack"]) - 12):
		var r := _slot_of(me, func(it): return str(it.get("effect", "")) == "restore")
		if r >= 0:
			sim.queue_intent(id, {"type": "use", "slot": r})
	if me.hp < 25 and not _chatted_low and rng.randf() < 0.25:
		_chatted_low = true
		sim.queue_intent(id, {"type": "chat", "text": "Falling back!"})


# ---------------------------------------------------------------- targeting

func _choose_target(sim: Sim, me: Fighter) -> Fighter:
	var cur := sim.get_fighter(me.target_id)
	var best: Fighter = null
	var best_s := INF
	for o in sim.fighters.values():
		var e: Fighter = o
		if not e.is_alive() or not sim.rules.may_engage(me, e):
			continue
		var d := MapGrid.chebyshev(me.pos, e.pos)
		if d > 22:
			continue
		var s := float(d) + e.hp * 0.08
		if e.spawn_shield > 0:
			s += 8.0
		if e.last_attacked_by == id or (me.last_attacked_by == e.id and sim.tick - me.last_attacked_tick < 8):
			s -= 4.0
		if cur != null and e == cur:
			s -= 3.0
		if not sim.map.has_los(me.pos, e.pos):
			s += 4.0
		if e.npc_kind == "guardian":
			s += 3.0
		# Focus fire: skilled bots finish low targets and join the fight their teammates already picked.
		var focus := float(_p("focus_fire"))
		if focus > 0.0 and e.npc_kind == "":
			s -= focus * (float(e.max_hp - e.hp) * 0.08 + 3.0 * _allies_on(sim, me, e))
		if s < best_s:
			best_s = s
			best = e
	return best


## How many of this bot's teammates are attacking e right now.
func _allies_on(sim: Sim, me: Fighter, e: Fighter) -> int:
	var n := 0
	for o in sim.fighters.values():
		var a: Fighter = o
		if a != me and a.team == me.team and a.is_alive() and a.target_id == e.id and not sim.rules.can_attack(me, a):
			n += 1
	return n


# ---------------------------------------------------------------- prayers

func _ward_for(style: String) -> String:
	return {"melee": "ward_blades", "ranged": "ward_arrows", "magic": "ward_spells"}.get(style, "")


func _prayers(sim: Sim, me: Fighter, t: Fighter) -> void:
	if me.prayer_points <= 0:
		return
	var threat: Fighter = null
	if me.last_attacked_by != -1 and sim.tick - me.last_attacked_tick < 6:
		threat = sim.get_fighter(me.last_attacked_by)
	if threat == null or not threat.is_alive():
		threat = t
	if threat != null and MapGrid.chebyshev(threat.pos, me.pos) <= 14:
		var style: String = perceived.get(threat.id, threat.attack_style())
		var want := _ward_for(style)
		if want != "" and not me.has_prayer(want) and me.ward_block_ticks == 0:
			# Skill check: weaker bots sometimes miss the switch this tick.
			if _chance("prayer_accuracy"):
				sim.queue_intent(id, {"type": "prayer", "id": want})
		# Beginners often forget boost prayers for a whole life.
		if me.life_id != _boost_life:
			_boost_life = me.life_id
			_boost_on = _chance("boost_prayers")
		var off: Array = Fairness.best_prayers(me.unlocked, me.attack_style()) if _boost_on else []
		for p in off:
			if not me.has_prayer(p) and me.prayer_points > 15:
				sim.queue_intent(id, {"type": "prayer", "id": p})
	elif me.overhead() != "" and rng.randf() < 0.1:
		sim.queue_intent(id, {"type": "prayer", "id": me.overhead()})


# ---------------------------------------------------------------- fighting

func _styles_available(me: Fighter) -> Dictionary:
	var out := {me.weapon_style(): true}
	for e in me.inventory:
		if e == null:
			continue
		var it := DB.item(str(e["id"]))
		if str(it.get("slot", "")) == "weapon":
			out[str(it["style"])] = true
	return out


func _counter_style(armour_class: String) -> String:
	return {"plate": "magic", "hide": "melee", "robe": "ranged"}.get(armour_class, "")


## Expected damage per tick against t if this bot attacked with `style` (its best carried weapon of that style), with
## the target's believed ward applied. Uses the shared formulas (Fairness.hit) on a copy of the bot's stats.
func _style_dpt(me: Fighter, t: Fighter, style: String, ward: String) -> float:
	var wid := str(me.equipment["weapon"])
	if me.weapon_style() != style:
		var slot := me.find_item(func(it): return str(it.get("slot", "")) == "weapon" and str(it.get("style", "")) == style)
		if slot < 0:
			return 0.0
		wid = str(me.inventory[slot]["id"])
	var tmp := Fighter.new()
	tmp.loadout = me.loadout
	tmp.levels = me.levels
	tmp.base_levels = me.base_levels
	tmp.active_prayers = me.active_prayers
	tmp.stance = me.stance
	tmp.unlocked = me.unlocked
	tmp.spellbook = me.spellbook
	tmp.equipment = me.equipment.duplicate()
	tmp.bonuses = me.bonuses.duplicate()
	var cur: Dictionary = DB.item(str(me.equipment["weapon"])).get("bonuses", {})
	var nw: Dictionary = DB.item(wid).get("bonuses", {})
	for k in tmp.bonuses:
		tmp.bonuses[k] = int(tmp.bonuses[k]) - int(cur.get(k, 0)) + int(nw.get(k, 0))
	tmp.equipment["weapon"] = wid
	if style == "magic":
		tmp.autocast = me.autocast if me.autocast != "" else Loadout.best_damage_spell(me.spellbook, me.unlocked)
		if tmp.autocast == "":
			return 0.0
	var h := Fairness.hit(tmp, t, ward == style)
	return float(h["dpt"])


## The ward the bot believes the target has up: a new ward is only noticed punish_reaction ticks after it went up.
func _ward_belief(sim: Sim, t: Fighter) -> String:
	var actual := t.protect_style()
	if not _wards.has(t.id):
		_wards[t.id] = [actual, actual, sim.tick]
		return actual
	var b: Array = _wards[t.id]
	if str(b[1]) != actual:
		b[1] = actual
		b[2] = sim.tick
	if str(b[0]) != str(b[1]) and sim.tick - int(b[2]) >= int(_p("punish_reaction")):
		b[0] = b[1]
	return str(b[0])


## A tile within 5 steps the threat can't see (to eat behind cover), or (-1, -1).
func _cover_tile(sim: Sim, me: Fighter, threat: Fighter) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 99
	for dx in range(-4, 5):
		for dy in range(-4, 5):
			var c := me.pos + Vector2i(dx, dy)
			if not sim.map.walkable_v(c) or sim.map.has_los(c, threat.pos):
				continue
			var d := maxi(absi(dx), absi(dy))
			if d < best_d:
				best_d = d
				best = c
	return best


## Positioning (team modes): don't chase a target into a fight where its side outnumbers ours.
func _outnumbered(sim: Sim, me: Fighter, t: Fighter) -> bool:
	if sim.rules.is_ffa():
		return false
	var foes := 0
	var friends := 0
	for o in sim.fighters.values():
		var e: Fighter = o
		if not e.is_alive() or e.npc_kind != "":
			continue
		if sim.rules.can_attack(me, e):
			if MapGrid.chebyshev(e.pos, t.pos) <= 5:
				foes += 1
		elif MapGrid.chebyshev(e.pos, me.pos) <= 6:
			friends += 1
	return foes > friends


func _fight(sim: Sim, me: Fighter, t: Fighter) -> void:
	var dist := MapGrid.chebyshev(me.pos, t.pos)
	var styles := _styles_available(me)
	var cur_style := me.weapon_style()
	var t_ward := _ward_belief(sim, t)
	# Line of sight: low on HP against a ranged or magic threat, step behind cover to eat.
	if sim.tick < _retreat_until:
		return
	var t_style0: String = perceived.get(t.id, t.attack_style())
	if t_style0 != "melee" and me.frozen_ticks == 0 and me.hp <= _danger(sim, me) and me.food_timer > 0 and sim.tick - _retreat_until > 10 and _chance("los_retreat_chance"):
		var cover := _cover_tile(sim, me, t)
		if cover != Vector2i(-1, -1) and MapGrid.chebyshev(cover, me.pos) <= 2:
			_retreat_until = sim.tick + 2
			sim.queue_intent(id, {"type": "move", "x": cover.x, "y": cover.y})
			return
	# Don't chase into a 2v1: fall back toward the nearest teammate instead.
	if dist > 2 and sim.tick - _caution_tick >= 5 and _outnumbered(sim, me, t):
		_caution_tick = sim.tick
		if _chance("outnumber_caution"):
			var ally := _nearest_ally(sim, me)
			if ally != null and MapGrid.chebyshev(ally.pos, me.pos) > 2:
				sim.queue_intent(id, {"type": "move", "x": ally.pos.x, "y": ally.pos.y})
				return
	# Training config: pause attacking for eat_delay ticks after eating (the exam bot's tell).
	var eat_delay := int(config.get("eat_delay", 0))
	if eat_delay > 0 and sim.tick - _ate_tick < eat_delay:
		if me.target_id != -1:
			sim.queue_intent(id, {"type": "stop"})
		return
	# Finish a fake switch: the real style one tick after the decoy.
	if not _pending_switch.is_empty() and sim.tick >= int(_pending_switch[1]):
		var real := str(_pending_switch[0])
		_pending_switch = []
		sim.queue_intent(id, {"type": "switch_set", "style": real})
		sim.queue_intent(id, {"type": "attack", "target": t.id})
		return
	# Limited attack range: walk in closer before attacking.
	var ar := int(config.get("attack_range", 0))
	if ar > 0 and dist > ar and t.frozen_ticks == 0:
		if me.target_id != -1:
			sim.queue_intent(id, {"type": "stop"})
		if me.path.is_empty() or me.dest != t.pos:
			sim.queue_intent(id, {"type": "move", "x": t.pos.x, "y": t.pos.y})
		return
	# 1. Specials when the target is low.
	if _try_spec(sim, me, t, dist):
		return
	# 2. Hybrid switching: avoid the style the target prays against, prefer the triangle counter.
	if styles.size() > 1 and sim.tick - _last_switch_tick >= int(_p("switch_cooldown")) and t.npc_kind == "":
		var protect := t_ward
		var want := cur_style
		if protect == cur_style or (cur_style == "magic" and me.autocast == ""):
			want = ""
		var counter := _counter_style(t.armour_class())
		if counter != "" and styles.has(counter) and counter != protect and _chance("counter_chance"):
			want = counter
		if want == "":
			for s in ["magic", "ranged", "melee"]:
				if styles.has(s) and s != protect:
					want = s
					break
		# Skilled players weigh the real numbers: keep hitting into a ward if every other style is worse (a mage in
		# robes doesn't switch to a scimitar against plate just because the warrior prays against magic).
		if _chance("smart_switch") and t.npc_kind == "":
			var best_s := want if want != "" else cur_style
			var best_d := _style_dpt(me, t, best_s, protect)
			for s in styles:
				var d := _style_dpt(me, t, str(s), protect)
				if d > best_d * 1.05:
					best_d = d
					best_s = str(s)
			want = best_s
		# Battlemage trick: switch to melee on a target frozen next to us.
		if t.frozen_ticks > 2 and dist <= 1 and styles.has("melee") and protect != "melee":
			want = "melee"
		# Freeze escape: frozen out of melee reach, get a weapon that can hit from here.
		if me.frozen_ticks > 1 and dist > 1 and want == "melee" and _chance("frozen_switch_chance"):
			for s2 in ["ranged", "magic"]:
				if styles.has(s2) and s2 != protect:
					want = s2
					break
		if want != "" and want != cur_style:
			_last_switch_tick = sim.tick
			var fake := float(config.get("fake_switch_chance", 0.0))
			if fake > 0.0 and rng.randf() < fake:
				for s in ["melee", "ranged", "magic"]:
					if styles.has(s) and s != want and s != cur_style:
						sim.queue_intent(id, {"type": "switch_set", "style": s})
						_pending_switch = [want, sim.tick + 1]
						return
			# Clumsy switches: the weapon this tick, the armour next tick.
			if _chance("split_switch_chance"):
				var ws := me.find_item(func(it): return str(it.get("slot", "")) == "weapon" and str(it.get("style", "")) == want)
				if ws >= 0:
					sim.queue_intent(id, {"type": "equip", "slot": ws})
					_pending_switch = [want, sim.tick + 1]
					return
			sim.queue_intent(id, {"type": "switch_set", "style": want})
			sim.queue_intent(id, {"type": "attack", "target": t.id})
			return
	# 3. Freeze melee attackers who get close, if we have a freeze spell.
	var t_style: String = perceived.get(t.id, t.attack_style())
	if t_style == "melee" and dist <= 4 and t.frozen_ticks == 0 and t.freeze_immune_ticks == 0 and me.attack_timer <= 1:
		var fz := Loadout.best_freeze_spell(me.spellbook, me.unlocked)
		if fz != "" and (me.weapon_style() != "melee" or rng.randf() < 0.5) and sim._spell_usable(me, fz, false):
			if _chance("freeze_chance"):
				sim.queue_intent(id, {"type": "cast", "spell": fz, "target": t.id})
				return
	# 4. Kite: ranged/magic step away from a frozen melee user.
	if me.weapon_style() != "melee" and t_style == "melee" and t.frozen_ticks > 1 and dist <= 1 and me.frozen_ticks == 0 and sim.tick - _last_kite_tick > 4:
		var away := me.pos + (me.pos - t.pos) * 3
		away = sim.map.nearest_walkable(Vector2i(clampi(away.x, 1, sim.map.w - 2), clampi(away.y, 1, sim.map.h - 2)))
		_last_kite_tick = sim.tick
		sim.queue_intent(id, {"type": "move", "x": away.x, "y": away.y})
		return
	if me.target_id != t.id or me.pending_spell != "":
		if me.pending_spell == "":
			sim.queue_intent(id, {"type": "attack", "target": t.id})


func _try_spec(sim: Sim, me: Fighter, t: Fighter, dist: int) -> bool:
	if t.npc_kind != "":
		return false
	var w := me.weapon()
	# Switch back to the primary after specs are spent.
	if _spec_weapon_slot >= 0 and w.has("spec") and me.spec_energy < int(w["spec"]["cost"]):
		_spec_weapon_slot = -1
		var p := me.find_item(func(it): return str(it.get("id", "")) == _primary)
		if p >= 0:
			sim.queue_intent(id, {"type": "equip", "slot": p})
		return false
	# Stack a spec on a frozen target in reach (it can't walk out of the follow-up), whatever its HP.
	var frozen_stack := t.frozen_ticks > 1 and dist <= 1 and _chance("spec_frozen_chance")
	if not frozen_stack and (t.hp > int(_p("spec_hp")) or not _chance("spec_chance")):
		return false
	# Hold the spec while the target wards against it.
	var ward := _ward_belief(sim, t)
	if w.has("spec") and me.spec_energy >= int(w["spec"]["cost"]):
		if ward == str(w.get("style", "")) and _chance("spec_hold_warded"):
			return false
		if not me.spec_armed:
			sim.queue_intent(id, {"type": "spec"})
		if me.target_id != t.id:
			sim.queue_intent(id, {"type": "attack", "target": t.id})
		return true
	var slot := me.find_item(func(it): return it.has("spec") and str(it.get("slot", "")) == "weapon")
	if slot < 0:
		return false
	var it := DB.item(str(me.inventory[slot]["id"]))
	if me.spec_energy < int(it["spec"]["cost"]):
		return false
	if ward == str(it.get("style", "")) and _chance("spec_hold_warded"):
		return false
	if str(it["style"]) == "melee" and dist > 2:
		return false
	_spec_weapon_slot = slot
	sim.queue_intent(id, {"type": "equip", "slot": slot})
	sim.queue_intent(id, {"type": "spec"})
	sim.queue_intent(id, {"type": "attack", "target": t.id})
	return true


# ---------------------------------------------------------------- scripted training modes (U1)

## Runs away from the target and never attacks.
func _flee(sim: Sim, me: Fighter, t: Fighter) -> void:
	if t == null:
		return
	if me.target_id != -1:
		sim.queue_intent(id, {"type": "stop"})
	if not me.path.is_empty() and sim.tick % 4 != 0:
		return
	var dir := me.pos - t.pos
	if dir == Vector2i.ZERO:
		dir = Vector2i(1, 0)
	var away := me.pos + Vector2i(signi(dir.x), signi(dir.y)) * 6 + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
	away = sim.map.nearest_walkable(Vector2i(clampi(away.x, 1, sim.map.w - 2), clampi(away.y, 1, sim.map.h - 2)))
	sim.queue_intent(id, {"type": "move", "x": away.x, "y": away.y})


## Chases (walking) and casts freezes on the target whenever it can.
func _freezer(sim: Sim, me: Fighter, t: Fighter) -> void:
	if t == null:
		return
	var dist := MapGrid.chebyshev(me.pos, t.pos)
	var fz := Loadout.best_freeze_spell(me.spellbook, me.unlocked)
	if dist <= 10 and t.frozen_ticks == 0 and t.freeze_immune_ticks == 0 and fz != "" and me.attack_timer <= 0 and me.pending_spell == "" and sim._spell_usable(me, fz, false):
		sim.queue_intent(id, {"type": "cast", "spell": fz, "target": t.id})
		return
	if dist > 6 and (me.path.is_empty() or sim.tick % 3 == 0) and me.pending_spell == "":
		sim.queue_intent(id, {"type": "move", "x": t.pos.x, "y": t.pos.y})


## Switches to a new style, waits telegraph_ticks so the switch can be read, attacks once, repeats.
func _telegraph(sim: Sim, me: Fighter, t: Fighter) -> void:
	if t == null:
		return
	var styles := _styles_available(me).keys()
	match _tele_state:
		"switch":
			var options: Array = styles.filter(func(s): return s != me.weapon_style())
			if options.is_empty():
				options = styles
			var pick: String = options[rng.randi_range(0, options.size() - 1)]
			sim.queue_intent(id, {"type": "switch_set", "style": pick})
			sim.queue_intent(id, {"type": "stop"})
			_tele_until = sim.tick + int(config.get("telegraph_ticks", 3))
			_tele_state = "wait"
		"wait":
			if sim.tick >= _tele_until:
				_tele_attack_from = sim.tick
				sim.queue_intent(id, {"type": "attack", "target": t.id})
				_tele_state = "attack"
		"attack":
			if me.last_attack_tick >= _tele_attack_from:
				sim.queue_intent(id, {"type": "stop"})
				_tele_state = "switch"
			elif sim.tick - _tele_attack_from > 12:
				_tele_state = "switch"  # couldn't reach; try again


## Fights normally but changes style every cycle_every attacks (melee -> ranged -> magic).
func _cycle(sim: Sim, me: Fighter, t: Fighter) -> void:
	if t == null:
		return
	if me.last_attack_tick != _cycle_last_attack and me.last_attack_tick > 0:
		_cycle_last_attack = me.last_attack_tick
		_cycle_attacks += 1
	var styles := _styles_available(me)
	var order: Array = ["melee", "ranged", "magic"].filter(func(s): return styles.has(s))
	if order.is_empty():
		return
	var want: String = order[(_cycle_attacks / maxi(1, int(config.get("cycle_every", 3)))) % order.size()]
	if me.weapon_style() != want:
		sim.queue_intent(id, {"type": "switch_set", "style": want})
		sim.queue_intent(id, {"type": "attack", "target": t.id})
		return
	if me.target_id != t.id:
		sim.queue_intent(id, {"type": "attack", "target": t.id})


## Obelisks: head for the nearest obelisk we don't own (or one being taken from us),
## only engage enemies who come close, and hold the point once there.
## Returns true when it handled this tick.
func _play_objective(sim: Sim, me: Fighter, t: Fighter) -> bool:
	var radius := int(sim.mode.get("capture_radius", 1))
	var goal := Vector2i(-1, -1)
	var best := 9999
	for ob in sim.objectives:
		var threatened := int(ob["owner"]) == me.team and int(ob["cap_team"]) >= 0 and int(ob["cap_team"]) != me.team
		if int(ob["owner"]) == me.team and not threatened:
			continue
		var d := MapGrid.chebyshev(me.pos, ob["pos"]) - (6 if threatened else 0)
		if d < best:
			best = d
			goal = ob["pos"]
	if goal == Vector2i(-1, -1):
		return false
	var enemy_d := MapGrid.chebyshev(me.pos, t.pos) if t != null else 99
	var on_point := MapGrid.chebyshev(me.pos, goal) <= radius
	var reach := int(me.weapon().get("range", 1)) if me.attack_style() != "magic" else 10
	if not on_point:
		if enemy_d <= 4:
			return false  # fight whoever is in the way
		if me.dest != goal or me.path.is_empty():
			sim.queue_intent(id, {"type": "move", "x": goal.x, "y": goal.y})
		return true
	# On the point: fight only what we can hit without leaving it.
	if t != null and (enemy_d <= maxi(reach, 2)):
		return false
	if me.target_id != -1 or not me.path.is_empty():
		sim.queue_intent(id, {"type": "stop"})
	return true


func _roam(sim: Sim, me: Fighter) -> void:
	if not me.path.is_empty():
		return
	var goal := Vector2i(-1, -1)
	if sim.rules.type == "domination" and _objective_minded:
		var best_d := 9999
		for ob in sim.objectives:
			if int(ob["owner"]) == me.team:
				continue
			var d := MapGrid.chebyshev(me.pos, ob["pos"])
			if d < best_d:
				best_d = d
				goal = ob["pos"]
		if goal != Vector2i(-1, -1) and best_d <= 1:
			return  # hold the point
	if goal == Vector2i(-1, -1):
		var best_d := 9999
		for o in sim.fighters.values():
			var e: Fighter = o
			if e.is_alive() and sim.rules.can_attack(me, e):
				var d := MapGrid.chebyshev(me.pos, e.pos)
				if d < best_d:
					best_d = d
					goal = e.pos
	if goal == Vector2i(-1, -1):
		goal = Vector2i(sim.map.w / 2, sim.map.h / 2)
	goal += Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
	goal = sim.map.nearest_walkable(Vector2i(clampi(goal.x, 1, sim.map.w - 2), clampi(goal.y, 1, sim.map.h - 2)))
	sim.queue_intent(id, {"type": "move", "x": goal.x, "y": goal.y})


## Flank routes (VISUAL_UPGRADE_AND_MAPS.md section 4): maps may list "bot_routes", waypoint lists written for team
## A's side (mirrored for whoever spawns in the other half). Each life, half the bots take one, so every lane sees
## fights. Maps without routes draw no random number here, so older maps play exactly as before.
func _pick_route(sim: Sim, me: Fighter) -> void:
	_route = []
	var routes: Array = (DB.maps.get(sim.map.id, {}) as Dictionary).get("bot_routes", [])
	if routes.is_empty() or not sim.rules.type in ["tdm", "domination", "ffa"]:
		return
	if rng.randf() >= 0.5:
		return
	var r: Array = routes[rng.randi_range(0, routes.size() - 1)]
	var mirror := me.pos.y * 2 < sim.map.h  # spawned in the other half: mirror through the centre
	for p in r:
		var v := Vector2i(int(p[0]), int(p[1]))
		_route.append(Vector2i(sim.map.w - 1 - v.x, sim.map.h - 1 - v.y) if mirror else v)


## Walk the route until something worth fighting is in sight, or we get hit. Returns true while following it.
func _follow_route(sim: Sim, me: Fighter, t: Fighter) -> bool:
	if me.last_attacked_tick >= 0 and sim.tick - me.last_attacked_tick < 5:
		_route.clear()
		return false
	if t != null and MapGrid.chebyshev(me.pos, t.pos) <= 9 and sim.map.has_los(me.pos, t.pos):
		_route.clear()
		return false
	var wp: Vector2i = _route[0]
	if MapGrid.chebyshev(me.pos, wp) <= 2:
		_route.pop_front()
		if _route.is_empty():
			return false
		wp = _route[0]
	if me.dest != wp or me.path.is_empty():
		sim.queue_intent(id, {"type": "move", "x": wp.x, "y": wp.y})
	return true


func _nearest_ally(sim: Sim, me: Fighter) -> Fighter:
	var best: Fighter = null
	var best_d := 9999
	for o in sim.fighters.values():
		var a: Fighter = o
		if a == me or not a.is_alive() or a.npc_kind != "" or sim.rules.can_attack(me, a):
			continue
		var d := MapGrid.chebyshev(a.pos, me.pos)
		if d < best_d:
			best_d = d
			best = a
	return best


## Summoned Guardian AI: attack the nearest enemy.
static func think_guardian(sim: Sim, g: Fighter) -> void:
	var best: Fighter = null
	var best_d := 11
	for o in sim.fighters.values():
		var e: Fighter = o
		if e.is_alive() and sim.rules.can_attack(g, e):
			var d := MapGrid.chebyshev(g.pos, e.pos)
			if d < best_d:
				best_d = d
				best = e
	if best != null and g.target_id != best.id:
		sim.queue_intent(g.id, {"type": "attack", "target": best.id})
	elif best == null:
		var owner := sim.get_fighter(g.owner_id)
		if owner != null and MapGrid.chebyshev(owner.pos, g.pos) > 3:
			sim.queue_intent(g.id, {"type": "move", "x": owner.pos.x, "y": owner.pos.y})
