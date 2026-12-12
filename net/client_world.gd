class_name ClientWorld
extends RefCounted
## A client's mirror of the host's world, rebuilt from snapshots, plus
## client-side prediction of the local hero's steps.
##
## Prediction: a step is applied locally the moment it is sent. When a snapshot
## arrives, the host's state replaces the mirror, then every step the host has
## not processed yet (seq > ack) is re-applied on top. A step the host rejected
## simply disappears, snapping the hero back to the host's position.

const MAX_PENDING_STEPS := 2

var zone: ZoneDef
var grid: GridModel
var rules: CombatRules
## Lookup tables by id: items, abilities, enemies, buffs (ContentDB or a stand-in).
var content
var now: float = 0.0
var tick: int = 0
## Sim seconds per real second on the host right now (World.time_scale).
var time_scale: float = 1.0
var local_hero_id: int = -1

var _actors := {} # id -> Actor
## Last full actor dicts by id, to fill in what a delta snapshot left out.
var _known := {}
var _known_zone = null
## Projectiles in flight, as plain data from the host (see Projectile.to_dict).
var projectiles: Array = []
## Telegraphed areas and lobbed shots: [{"source", "ability", "tiles", "at"}].
var telegraphs: Array = []
## Boss rolls in progress (LootRolls.to_array).
var rolls: Array = []
## Duels in this zone (WorldSim.duels_view).
var duels: Array = []
## The open way out of a cleared dungeon (a tile), or null.
var way_out: Variant = null
## Ground zones: [{"source", "ability", "tiles", "until"}].
var ground_zones: Array = []
## The host's Air areas that live on (air physics): AirEntities.to_snap().
var air_areas: Array = []
## The host's wet and frozen ground (WetTiles.to_snap()).
var wet_snap: Dictionary = {}
## Tiles the host changed (pillars, walls…), as applied to `grid`: tile -> true.
var _terrain_applied := {}
## One-time world events that have happened (flag id -> true), from the host.
var world_flags := {}
var _pending: Array = [] # unacknowledged local intents: {seq, kind: "step"|"face", ...}
var _next_seq := 1


func _init(p_zone: ZoneDef, p_rules: CombatRules, p_content) -> void:
	zone = p_zone
	grid = GridModel.from_zone(zone)
	rules = p_rules
	content = p_content


func actors() -> Array[Actor]:
	var out: Array[Actor] = []
	var ids := _actors.keys()
	ids.sort()
	for id in ids:
		out.append(_actors[id])
	return out


func get_actor(id: int) -> Actor:
	return _actors.get(id)


func local_hero() -> Hero:
	return _actors.get(local_hero_id) as Hero


## Keeps intent numbering going after switching to a new zone's mirror.
func continue_sequence_from(other: ClientWorld) -> void:
	_next_seq = other._next_seq


func take_seq() -> int:
	var s := _next_seq
	_next_seq += 1
	return s


func pending_step_count() -> int:
	return _pending.filter(func(p): return p.kind == "step").size()


## Turns the local hero right away (turning is always legal while alive).
func predict_face(seq: int, dir: Vector2i) -> bool:
	var hero := local_hero()
	if hero == null or not hero.alive or not hero.face(dir):
		return false
	_pending.append({"seq": seq, "kind": "face", "dir": dir})
	return true


## Tile steps aren't predicted (free movement predicts `move` input instead).
func predict_step(_seq: int, _to: Vector2i, _t: float) -> bool:
	return false


# --- Free movement prediction --------------------------------------------------
# The local hero moves on this machine at once: every tick it runs the same Mover
# as the host with the input it has sent, remembering which input each tick used.
# Each snapshot gives the host's position after the inputs it has processed (ack);
# the ticks with later inputs are replayed from there. A small difference is
# faded out on screen (MoveState.smooth_offset); a big one snaps.

## A correction larger than this (tiles) snaps instead of fading.
const SNAP_DISTANCE := 1.5
var _wish := Vector2.ZERO
var _face := PI / 2.0
var _wish_seq := 0
var _ticks: Array = [] # [{"seq", "wish", "face"}] predicted since the last snapshot
## Where the host last said the local hero is (before replaying newer input).
var last_host_pos := Vector2.ZERO


## The player's input as sent (seq): held screen direction and mouse angle.
func predict_move(seq: int, dir: Vector2i, face: float, stick: Variant = null) -> void:
	_wish = Mover.stick_to_grid(stick) if stick is Vector2 else Mover.screen_to_grid(dir)
	_face = face
	_wish_seq = seq


## Runs one predicted tick for the local hero at client time `t`.
func predict_tick(t: float) -> void:
	var hero := local_hero()
	if hero == null:
		return
	hero.move.begin_tick(t)
	_ticks.append({"seq": _wish_seq, "wish": _wish, "face": _face})
	while _ticks.size() > 120:
		_ticks.pop_front()
	_step_local(hero, _wish, _face, t)


func _step_local(hero: Hero, wish: Vector2, face: float, t: float) -> void:
	if not hero.alive or hero.move.gliding:
		return
	Mover.step(hero, wish, rules.tick_seconds, grid, rules, t, hero.buffs.is_flying(t))
	for a in _actors.values():
		if a != hero and a.alive:
			Mover.separate_pair(hero, a, false, true)
	Mover.resolve_terrain(hero, grid, false, hero.buffs.is_gliding(t), t)
	if hero.in_combat(t):
		if not hero.holds_cast_facing(t):
			hero.face_angle(face)
	elif hero.move.vel.length() > 0.3:
		hero.face_angle(hero.move.vel.angle())


## Predicted ticks waiting for the host (tests).
func pending_tick_count() -> int:
	return _ticks.size()


## Puts back the zone's own terrain where earlier changes ended, then applies the
## host's current changes.
func _apply_terrain(changes: Array) -> void:
	var now_changed := {}
	for c in changes:
		now_changed[c[0]] = true
	if now_changed.is_empty() and _terrain_applied.is_empty():
		return
	var base := GridModel.from_zone(zone)
	for t in _terrain_applied:
		if not now_changed.has(t):
			grid.set_tile(t, base.height_at(t), base.is_walkable(t))
	for c in changes:
		grid.set_tile(c[0], int(c[1]), bool(c[2]))
	_terrain_applied = now_changed


func apply_snapshot(snap: Dictionary) -> void:
	tick = snap.tick
	now = snap.now
	time_scale = snap.get("time_scale", 1.0)
	rules.dungeon_testing = snap.get("dungeon_testing", rules.dungeon_testing)
	rules.timing_bars_enabled = snap.get("timing_bars", rules.timing_bars_enabled)
	projectiles = snap.get("projectiles", [])
	telegraphs = snap.get("telegraphs", [])
	way_out = snap.get("way_out")
	rolls = snap.get("rolls", [])
	duels = snap.get("duels", [])
	ground_zones = snap.get("zones", [])
	air_areas = snap.get("air", [])
	wet_snap = snap.get("wet", {})
	_apply_terrain(snap.get("terrain", []))
	world_flags.clear()
	for flag in snap.get("flags", []):
		world_flags[String(flag)] = true
	var seen := {}
	if snap.get("zone") != _known_zone:
		_known.clear()
		_known_zone = snap.get("zone")
	var delta: bool = snap.get("delta", false)
	for d in snap.actors:
		var id: int = d.id
		seen[id] = true
		if not Snapshot.fill(d, _known) and delta:
			continue # its keyframe was lost: kept as it was until the next one
		var actor: Actor = _actors.get(id)
		if actor == null:
			actor = _create(d)
			if actor == null:
				continue
			_actors[id] = actor
		if id == local_hero_id:
			_apply_local_hero(actor as Hero, d)
		else:
			_apply_actor(actor, d)
	for id in _actors.keys():
		if not seen.has(id):
			_actors.erase(id)
	for id in _known.keys():
		if not seen.has(id):
			_known.erase(id)


func _create(d: Dictionary) -> Actor:
	if d.kind == Snapshot.KIND_HERO:
		return Hero.new(d.id)
	if d.kind == Snapshot.KIND_NPC:
		var npc_def: NpcDef = content.npcs.get(StringName(d.def))
		return Npc.new(d.id, npc_def) if npc_def != null else null
	var def: EnemyDef = content.enemies.get(StringName(d.def))
	if def == null:
		push_warning("Unknown enemy type %s" % d.def)
		return null
	return Enemy.new(d.id, def, d.spawn)


func _apply_actor(a: Actor, d: Dictionary) -> void:
	a.display_name = d.name
	a.stats = StatBlock.from_dict(d.stats)
	a.hp = d.hp
	a.mana = d.mana
	a.alive = d.alive
	a.evading = d.evading
	var duel: Array = d.get("duel", [-1, false])
	a.duel_with = int(duel[0])
	a.duel_live = bool(duel[1])
	a.combat_until = d.combat_until
	a.move.buffered = a.id != local_hero_id
	a.move.apply_dict(d.move, now)
	a.facing = d.get("facing", Vector2i.DOWN)
	a.facing_angle = d.get("angle", Vector2(a.facing).angle())
	a.cooldowns = Cooldowns.from_dict(d.cd)
	var c: Dictionary = d.get("cast", {})
	var cast_ability: AbilityDef = content.abilities.get(StringName(c.get("ability", ""))) if not c.is_empty() else null
	a.casting = {} if cast_ability == null else {"ability": cast_ability, "kind": c.kind, "start": c.start,
			"end": c.end, "target": -1, "aim": c.get("aim"), "next_tick": INF, "bonus": 1.0}
	a.buffs.clear()
	for id in d.buffs:
		var buff: BuffDef = content.buffs.get(StringName(id))
		if buff != null:
			a.buffs.set_expiry(buff, d.buffs[id])
	var stacks: Dictionary = d.get("stacks", {})
	for id in stacks:
		a.buffs.set_stacks(StringName(id), int(stacks[id]))
	var shields: Dictionary = d.get("shields", {})
	for id in shields:
		a.buffs.set_shield(StringName(id), float(shields[id]))
	if a is Hero:
		_apply_hero_extras(a as Hero, d)
	elif a is Enemy:
		(a as Enemy).state = d.state as Enemy.State
		(a as Enemy).died_at = d.get("died_at", -1.0)
		(a as Enemy).invulnerable = d.get("invulnerable", false)
		var wake: Array = d.get("wake", [false, -1.0])
		(a as Enemy).dormant = bool(wake[0])
		(a as Enemy).woke_at = float(wake[1])
		var burrow: Array = d.get("burrow", [])
		(a as Enemy).burrow_phase = StringName(burrow[0]) if burrow.size() == 3 else &""
		if burrow.size() == 3:
			(a as Enemy).burrow_at = float(burrow[1])
			(a as Enemy).emerge_show_at = float(burrow[2])
		(a as Enemy).level = d.get("level", (a as Enemy).def.level)
	elif a is Npc:
		(a as Npc).set_escorting(d.get("escort", false))


func _apply_hero_extras(h: Hero, d: Dictionary) -> void:
	h.level = d.level
	h.element = StringName(d.get("element", ""))
	h.opening = int(d.get("opening", 0))
	h.element_points = int(d.get("points", 0))
	var st: Array = d.get("stance", ["", 0, Hero.NEVER])
	h.stance_tree = str(st[0])
	h.stance = int(st[1])
	h.stance_at = float(st[2])
	h.stance_water = int(d.get("stance_water", 0))
	h.air_move = d.get("air_move", {})
	h.shield_out = d.get("shield_out", {})
	var out: Dictionary = d.get("water_out", {})
	if out.is_empty() or out.get("at") != h.water_out.get("at"):
		h.water_out = out.duplicate() # keeps "called" while it is the same throw
	var anim: Dictionary = d.get("anim", {})
	for k in ["died", "down", "up", "hit", "act_at", "buff_end"]:
		h.anim[k] = float(anim.get(k, Hero.NEVER))
	h.anim.act = StringName(anim.get("act", ""))
	h.anim.buff_end_anim = str(anim.get("buff_end_anim", ""))
	h.anim.hold = StringName(anim.get("hold", ""))
	h.anim.hold_at = float(anim.get("hold_at", Hero.NEVER))
	var eq := {}
	for slot in d.eq:
		var item: ItemDef = content.items.get(StringName(d.eq[slot]))
		if item != null:
			eq[int(slot)] = item
	h.set_equipped_raw(eq)
	if not d.has("private"):
		return
	var p: Dictionary = d.private
	h.xp = p.xp
	h.gold = p.gold
	h.def_id = StringName(p.get("def", "adventurer"))
	h.bag = Bag.from_array(p.bag, content.items)
	h.base_stats = StatBlock.from_dict(p.base)
	h.growth = StatBlock.from_dict(p.growth)
	h.ap = {}
	for id in p.ap:
		h.ap[StringName(id)] = int(p.ap[id])
	h.mastered = {}
	for id in p.mastered:
		var ability: AbilityDef = content.abilities.get(StringName(id))
		if ability != null:
			h.mastered[StringName(id)] = ability
	h.quest_state = p.quests
	h.drops = p.get("drops", [])
	h.loot_bonus = int(p.get("loot_bonus", 0))
	h.passive = StringName(str(p.get("passive", "")))
	h.water = int(p.get("water", 0))
	h.near_water = bool(p.get("near_water", false))
	h.pouch_fill = {"on": true} if bool(p.get("filling", false)) else {}
	h.social = p.get("social", {"trade": {}, "requests": []})
	var mine: Dictionary = h.social.get("trade", {}).get("mine", {})
	h.escrow = mine.get("items", [])
	h.escrow_gold = int(mine.get("gold", 0))
	h.learning_item = content.items.get(StringName(p.get("learning", "")))
	h.mastery_contrib = {}
	for id in p.get("contrib", {}):
		h.mastery_contrib[StringName(id)] = float(p.contrib[id])


## Host state, then replay the predicted ticks whose input the host hasn't
## processed yet; the visible jump (if small) fades out instead of popping.
func _apply_local_hero(h: Hero, d: Dictionary) -> void:
	var m := h.move
	var shown := m.pos
	var keep := [m.prev_pos, m.prev_time, m.time, m.prev_draw_h, m.draw_h]
	var predicted_angle := h.facing_angle
	_apply_actor(h, d)
	last_host_pos = m.pos
	var ack: int = d.private.ack if d.has("private") else 0
	_pending = _pending.filter(func(p): return p.seq > ack)
	for p in _pending:
		if h.alive and p.kind == "face":
			h.face(p.dir)
	_ticks = _ticks.filter(func(tk): return tk.seq > ack)
	if not m.free or m.gliding or keep[2] <= 0.0:
		return # first snapshot, or a forced move the host drives
	for tk in _ticks:
		_step_local(h, tk.wish, tk.face, now)
	if not _ticks.is_empty() and not h.holds_cast_facing(now):
		h.face_angle(predicted_angle)
	# Keep drawing on the predicted timeline (same tick times as before); the
	# difference to the old prediction fades out rather than popping.
	var error: Vector2 = shown - m.pos
	m.prev_time = keep[1]
	m.time = keep[2]
	m.prev_draw_h = keep[3]
	if error.length() > SNAP_DISTANCE:
		m.prev_pos = m.pos
		m.smooth_offset = Vector2.ZERO
	else:
		m.prev_pos = keep[0] - error
		m.smooth_offset = error
		m.offset_time = m.time
