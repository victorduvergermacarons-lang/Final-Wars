class_name BossEncounter
extends RefCounted
## Runs a BossEncounterDef in one zone (a dungeon copy): the boss lying dormant
## and waking, its Patience, its phases (adds from the floor cracks, the enrage),
## its stomp and earth walls, the end of the fight, and the reset to the current
## phase's start after a party wipe. Called every tick by its WorldSim, after the
## enemies act.

const WALL_WIDTH := 3

var def: BossEncounterDef
var phase := 1
var defeated := false
var boss_id := -1
var _next_patience := 0.0
var _next_adds := 0.0
var _next_stomp := 0.0
var _next_wall := 0.0
var _adds: Array[int] = []
## Set by a wipe: until the boss is fighting again, its health stays at its phase's start.
var _resetting := false


func _init(p_def: BossEncounterDef, sim: WorldSim) -> void:
	def = p_def
	for e in sim.enemies():
		if def.boss != null and e.def.id == def.boss.id:
			boss_id = e.id
			e.dormant = def.dormant


func boss(sim: WorldSim) -> Enemy:
	return sim.get_actor(boss_id) as Enemy


func is_fighting(sim: WorldSim) -> bool:
	var b := boss(sim)
	return b != null and b.alive and b.state == Enemy.State.COMBAT


func adds_alive(sim: WorldSim) -> Array[int]:
	return _adds.filter(func(id): return sim.get_actor(id) != null and sim.get_actor(id).alive)


func update(sim: WorldSim) -> void:
	var b := boss(sim)
	if defeated or b == null:
		return
	if not b.alive:
		_victory(sim, b)
		return
	if not is_fighting(sim):
		# Waiting, or walking home after a wipe: back to its phase's starting health.
		if _resetting or phase > 1:
			b.hp = minf(b.hp, roundf(b.stats.hp * def.phase_start(phase)))
		return
	if b.dormant:
		_wake(sim, b)
		return
	_resetting = false
	if phase == 3 and def.enrage_buff != null and not b.buffs.has(def.enrage_buff.id, sim.now):
		b.buffs.apply(def.enrage_buff, sim.now, 0.0, b.id, {"duration": 3600.0})
	# Phases go by the boss's health.
	while phase < 3 and b.hp <= b.stats.hp * def.phase_at[phase - 1] + 0.01:
		phase += 1
		_next_adds = sim.now + 2.0
		sim.emit({"type": "boss_phase", "source": b.id, "phase": phase})
		if phase == 3 and def.enrage_buff != null:
			b.buffs.apply(def.enrage_buff, sim.now, 0.0, b.id, {"duration": 3600.0})
			sim.emit({"type": "enrage", "source": b.id, "target": b.id, "buff": def.enrage_buff.id})
	_adds = adds_alive(sim)
	var every: float = def.for_phase(def.add_every, phase, 0.0)
	if every > 0.0 and sim.now >= _next_adds:
		_next_adds = sim.now + every
		_call_adds(sim, b)
	if sim.now < b.busy_until or not b.casting.is_empty() or b.buffs.is_stunned(sim.now):
		return
	if def.patience_buff != null and def.patience_every > 0.0 and sim.now >= _next_patience:
		b.buffs.apply(def.patience_buff, sim.now, 0.0, b.id)
		_next_patience = sim.now + def.patience_every + def.patience_buff.duration_seconds
		Navigator.stop(b)
		sim.emit({"type": "boss_patience", "source": b.id, "until": sim.now + def.patience_buff.duration_seconds})
		return
	if def.stomp_ability != null and sim.now >= _next_stomp and _crowd(sim, b) >= def.stomp_crowd:
		if sim.cast(b, def.stomp_ability, b) == AbilityResolver.Result.OK:
			_next_stomp = sim.now + def.stomp_cooldown
			return
	if def.wall_levels > 0 and sim.now >= _next_wall:
		var far := _far_hero(sim, b)
		if far != null:
			_wall(sim, b, far)
			_next_wall = sim.now + def.wall_cooldown


## Rises from its rubble: its spawn animation plays, then it fights.
func _wake(sim: WorldSim, b: Enemy) -> void:
	b.dormant = false
	b.woke_at = sim.now
	b.busy_until = sim.now + def.wake_seconds
	Navigator.stop(b)
	_next_patience = sim.now + def.wake_seconds + def.patience_every
	_next_stomp = sim.now + def.wake_seconds + 2.0
	_next_wall = sim.now + def.wake_seconds + 4.0
	sim.emit({"type": "boss_wake", "source": b.id, "until": b.busy_until})


## Heroes within its stomp radius.
func _crowd(sim: WorldSim, b: Enemy) -> int:
	var n := 0
	for h in sim.heroes():
		if h.alive and h.move.pos.distance_to(b.move.pos) <= def.stomp_radius + h.move.radius:
			n += 1
	return n


## A living hero fighting it from farther than wall_min_distance (the farthest).
func _far_hero(sim: WorldSim, b: Enemy) -> Hero:
	var best: Hero = null
	var best_d := def.wall_min_distance
	for id in b.threat.ids():
		var h := sim.get_actor(id) as Hero
		if h == null or not h.alive:
			continue
		var d := h.move.pos.distance_to(b.move.pos)
		if d > best_d:
			best = h
			best_d = d
	return best


## Raises a wall of earth across the line to `hero`, two tiles out from the boss.
func _wall(sim: WorldSim, b: Enemy, hero: Hero) -> void:
	var tiles := wall_tiles(b.tile(), hero.tile())
	var free: Array = tiles.filter(func(t): return sim.grid.has_tile(t) and not sim.is_occupied(t))
	if free.is_empty():
		return
	sim.raise_terrain(b.id, free, def.wall_levels, sim.now + def.wall_seconds, &"golem_wall", true)
	sim.emit({"type": "boss_wall", "source": b.id, "target": hero.id, "tiles": free})


## The tiles of a wall across the line from `from` to `to`, 2 tiles out (8-way).
static func wall_tiles(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var d := to - from
	var dir := Vector2i(signi(d.x), signi(d.y))
	if absi(d.x) > 2 * absi(d.y):
		dir.y = 0
	elif absi(d.y) > 2 * absi(d.x):
		dir.x = 0
	var centre := from + dir * 2
	var across := Vector2i(-dir.y, dir.x)
	var out: Array[Vector2i] = []
	for k in range(-(WALL_WIDTH / 2), WALL_WIDTH / 2 + 1):
		out.append(centre + across * k)
	return out


func _call_adds(sim: WorldSim, b: Enemy) -> void:
	if def.adds == null or def.crack_tiles.is_empty():
		return
	var called: Array[int] = []
	for i in def.for_phase(def.adds_per_call, phase, 0):
		if _adds.size() >= def.max_adds:
			break
		var crack: Vector2i = def.crack_tiles[sim.ctx.rng.randi_range(0, def.crack_tiles.size() - 1)]
		var tile := sim.find_free_tile_near(crack)
		var add := sim.add_enemy(def.adds, tile)
		add.temporary = true
		add.level = def.adds.level
		add.set_party_size(sim.heroes().size(), sim.rules)
		add.state = Enemy.State.COMBAT
		add.home_tile = tile
		var top := b.threat.target()
		if top >= 0:
			add.threat.add(top, 0.0)
		_adds.append(add.id)
		called.append(add.id)
	if not called.is_empty():
		sim.emit({"type": "boss_adds", "source": b.id, "phase": phase, "adds": called})


## It falls: the adds crumble with it and the victory NPC comes in.
func _victory(sim: WorldSim, b: Enemy) -> void:
	defeated = true
	_clear_adds(sim)
	var arrived := -1
	if def.victory_npc != null:
		arrived = sim.add_npc(def.victory_npc, def.victory_tile, Vector2i.DOWN).id
	sim.emit({"type": "boss_defeated", "source": b.id, "npc": arrived})


func _clear_adds(sim: WorldSim) -> void:
	for id in _adds:
		var add := sim.get_actor(id) as Enemy
		if add != null and add.alive:
			add.die()
			add.respawn_at = sim.now
	_adds.clear()


## A party wipe: the boss goes back to the start of its current phase (not full
## health), the adds go.
func on_wipe(sim: WorldSim) -> void:
	if defeated:
		return
	_resetting = true
	_clear_adds(sim)
	var b := boss(sim)
	if b != null:
		b.hp = roundf(b.stats.hp * def.phase_start(phase))
	sim.emit({"type": "boss_reset", "source": boss_id, "phase": phase})
