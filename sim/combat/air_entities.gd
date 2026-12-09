class_name AirEntities
extends RefCounted
## The Air abilities' areas that live on (air physics phase 3), on the host: Tornado (drifts,
## steered by drag intents, catches and carries enemies), Hurricane (and its Eye of the
## Storm upgrade: enemies carried in to the eye), Storm Front (a wall rolling forward),
## Pressure Lock (a ring closing, then the press). Plus the per-tick rules that aren't areas:
## Air Sphere deflecting shots, Air Scooter's ride shoving enemies, Updraft's slam.
## Gameplay only; every client draws them from to_snap() (positions, times, settings).
## Distances in tiles, times in host seconds; the bench's settings (AirSettings) converted:
## cells / 16 = tiles, cells a frame x 60 / 16 = tiles a second.

const C2T := 60.0 / 16.0
const CELL := 1.0 / 16.0
const TICK_EVERY := 0.5 ## damage ticks of the areas (s)

var list: Array = [] ## Dictionaries, see the add_* functions
var _next := 1
var _lifts := {} ## Updraft: actor id -> {"until", "by", "at"}
var _scoot_hits := {} ## [hero id, enemy id] -> host time of the last shove


func _id() -> int:
	_next += 1
	return _next


## The entities for clients: plain data.
func to_snap() -> Array:
	var out := []
	for e in list:
		var d := {"id": e.id, "kind": e.kind, "pos": e.pos, "start": e.start, "until": e.until, "caster": e.caster,
				"mastery": e.mastery}
		for k in ["dir", "r", "hw", "c0", "dm", "eye", "carried", "wet", "phase", "R"]:
			if e.has(k):
				d[k] = e[k]
		out.append(d)
	return out


func of_kind(kind: String) -> Array:
	return list.filter(func(e): return e.kind == kind)


# --- Starting them (AirHostRules.on_cast) -----------------------------------------

## `straight`: it travels along the aim at STRAIGHT_SPEED tiles a second, no wandering (the
## Gale kit's Tornado, 2026-12-01); dragging it still steers it.
const STRAIGHT_SPEED := 2.5
## Tornado: how often an enemy can be caught, how long each carry lasts, how far it is
## thrown, and the pause before it can be caught again (2026-12-06, user: 3 times).
## Each carry 1.4 s (0.8 until the 2026-12-08 playtest: "they should stay in it longer").
const TORNADO_CATCHES := 3
const TORNADO_CARRY_SECONDS := 1.4
const TORNADO_THROW_TILES := 1.5
const TORNADO_REST_SECONDS := 0.4
## The whole path: from a tile ahead, 5 s at STRAIGHT_SPEED (13.5 tiles from the hero).
const TORNADO_PATH_TILES := 13.5


## How long a Tornado held to `size` of its path runs: its path is size x 13.5 tiles.
static func tornado_seconds(size: float) -> float:
	return maxf(0.4, (TORNADO_PATH_TILES * size - 1.0) / STRAIGHT_SPEED)


## Bosses and large enemies aren't thrown up or carried by the air (2026-12-06, user): they
## are stunned in place instead, half as long.
static func too_big(a: Actor) -> bool:
	return a.is_large() or (a is Enemy and ((a as Enemy).def.elite or (a as Enemy).def.dungeon_boss or (a as Enemy).def.immobile))


func stun_big(sim: WorldSim, by: Actor, a: Actor, seconds: float) -> void:
	var b: BuffDef = load("res://content/buffs/air_stunned.tres") # not air_caught: drawn on the ground
	a.buffs.apply(b, sim.now, 0.0, by.id, {"duration": seconds})
	sim.cancel_cast(a, "stunned")


func add_tornado(sim: WorldSim, caster: Actor, at: Vector2, aim_angle: float, mastery: float, straight := false) -> Dictionary:
	var P := AirSettings.settings(&"A10", mastery)
	var e := {"id": _id(), "kind": "tornado", "caster": caster.id, "pos": at, "start": sim.now, "until": sim.now + 5.0,
			"mastery": mastery, "P": P, "dir": Vector2(cos(aim_angle), sin(aim_angle)), "vel": Vector2(cos(aim_angle), sin(aim_angle)) * float(P.drift) * C2T,
			"caught": {}, "next_tick": sim.now, "ph": float(at.x * 3.1 + at.y), "c0": at, "straight": straight}
	if straight:
		e.vel = Vector2(e.dir) * STRAIGHT_SPEED
	list.append(e)
	return e


## The caster drags its Tornado (the `air_drag` intent): from `c0` toward `point`, faster the
## longer the drag; `restart` sets a new point to drag from.
func drag(caster_id: int, point: Vector2, restart: bool) -> void:
	for e in list:
		if e.kind != "tornado" or int(e.caster) != caster_id:
			continue
		if restart:
			e.c0 = point
			e.erase("dm")
			continue
		e.dm = point
		var d: Vector2 = point - Vector2(e.c0)
		var l := d.length() / CELL # in cells, as the bench
		if l < 2.0:
			continue
		var sp := minf(float(e.P.dragMax), l * float(e.P.dragK))
		e.vel = d.normalized() * sp * C2T
		e.dragged = true


## How long a Hurricane lasts (6 s until 2026-12-06, user: halved).
const HURRICANE_SECONDS := 3.0


func add_hurricane(sim: WorldSim, caster: Actor, at: Vector2, mastery: float, eye: bool) -> Dictionary:
	var id := &"A21" if eye else &"A15"
	var P := AirSettings.settings(id, mastery)
	var e := {"id": _id(), "kind": "hurricane", "caster": caster.id, "pos": at, "start": sim.now, "until": sim.now + HURRICANE_SECONDS,
			"mastery": mastery, "P": P, "R": 2.5, "eye": eye, "carried": {}, "next_tick": sim.now, "next_shove": sim.now + 1.0}
	list.append(e)
	return e


func add_storm_front(sim: WorldSim, caster: Actor, aim_angle: float, mastery: float) -> Dictionary:
	var P := AirSettings.settings(&"A17", mastery)
	var dir := Vector2(cos(aim_angle), sin(aim_angle))
	var e := {"id": _id(), "kind": "storm_front", "caster": caster.id, "pos": caster.move.pos + dir * 3.0 * CELL,
			"start": sim.now, "mastery": mastery, "P": P, "dir": dir, "r": 0.0, "hw": float(P.width) * 0.5 * CELL,
			"range": float(P.range) * CELL, "speed": float(P.spd) * C2T, "hit": {}, "wet": false, "rain": {}}
	e.until = sim.now + float(e.range) / maxf(float(e.speed), 0.01) + 0.5
	list.append(e)
	return e


func add_pressure_lock(sim: WorldSim, caster: Actor, at: Vector2, mastery: float) -> Dictionary:
	var P := AirSettings.settings(&"A18", mastery)
	var R := 2.0 # the sheet: within 2 tiles (the look is set to match)
	var close_s := R * 1.6 / (float(P.ring) * C2T)
	var e := {"id": _id(), "kind": "pressure_lock", "caster": caster.id, "pos": at, "start": sim.now, "mastery": mastery,
			"P": P, "R": R, "press_at": sim.now + close_s, "until": sim.now + close_s + 2.0, "phase": "closing", "pinned": []}
	list.append(e)
	return e


## Updraft: thrown up (air_lifted: stunned) until the column ends, then slammed down.
func lift(sim: WorldSim, by: Actor, unit: Actor, seconds: float) -> void:
	var b: BuffDef = load("res://content/buffs/air_lifted.tres")
	unit.buffs.apply(b, sim.now, 0.0, by.id, {"duration": seconds})
	sim.cancel_cast(unit, "lifted")
	_lifts[unit.id] = {"until": sim.now + seconds, "by": by.id}


## Vortex (2026-12-06, user): three pulls toward its centre, VORTEX_PULL_EVERY apart; the
## cast's own hit goes with the first; the later pulls hit with VORTEX_POWERS x its power
## (the cast's own hit lands about a third above its power, so these stay above it).
const VORTEX_PULL_EVERY := 0.8
const VORTEX_POWERS := [1.5, 1.8]


func add_vortex(sim: WorldSim, caster: Actor, at: Vector2, ability: AbilityDef) -> Dictionary:
	var e := {"id": _id(), "kind": "vortex", "caster": caster.id, "pos": at, "start": sim.now,
			"until": sim.now + VORTEX_PULL_EVERY * 2.0 + 0.05, "mastery": 0.0, "next": sim.now + VORTEX_PULL_EVERY,
			"pull": 1, "ability": ability}
	list.append(e)
	return e


## Every enemy within the vortex's 2.5 tiles pulled up to a tile toward its centre; returns them.
func vortex_pull(sim: WorldSim, caster: Actor, at: Vector2) -> Array:
	var out := []
	for a in _enemies_of(sim, caster):
		if a.move.pos.distance_to(at) <= 2.5 + a.move.radius:
			out.append(a)
			var d: Vector2 = at - a.move.pos
			if d.length() > 0.3 and not (a is Enemy and (a as Enemy).def.immobile):
				Hitbox.slide(sim.ctx, a, d.normalized(), minf(1.0, d.length() - 0.3), 0.1)
	return out


func _tick_vortex(sim: WorldSim, e: Dictionary) -> void:
	if sim.now < float(e.next):
		return
	e.next = float(e.next) + VORTEX_PULL_EVERY
	var caster := _caster(sim, e)
	if caster == null or not caster.alive:
		return
	e.pull = int(e.pull) + 1
	var hit: AbilityDef = (e.ability as AbilityDef).duplicate()
	var k: float = VORTEX_POWERS[mini(int(e.pull) - 2, VORTEX_POWERS.size() - 1)]
	var effs: Array[AbilityEffect] = []
	for eff in hit.effects:
		var c: AbilityEffect = eff.duplicate()
		c.power = eff.power * k
		effs.append(c)
	hit.effects = effs
	for a in vortex_pull(sim, caster, Vector2(e.pos)):
		var events: Array[Dictionary] = []
		AbilityResolver.apply_effects(sim.ctx, caster, hit, a, events)
		sim._emit_resolved(events)


# --- Every tick ----------------------------------------------------------------------

func tick(sim: WorldSim, dt: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		var e: Dictionary = list[i]
		match str(e.kind):
			"tornado": _tick_tornado(sim, e, dt)
			"hurricane": _tick_hurricane(sim, e, dt)
			"storm_front": _tick_storm_front(sim, e, dt)
			"pressure_lock": _tick_pressure_lock(sim, e)
			"vortex": _tick_vortex(sim, e)
		if sim.now >= float(e.until):
			_end(sim, e)
			list.remove_at(i)
	_tick_lifts(sim)
	_tick_spheres(sim)
	_tick_scooters(sim)


func _caster(sim: WorldSim, e: Dictionary) -> Actor:
	return sim.get_actor(int(e.caster))


func _enemies_of(sim: WorldSim, caster: Actor) -> Array:
	if caster == null:
		return []
	return sim.ctx.actors.values().filter(func(a): return a.alive and a.is_hostile_to(caster) and not (a is Npc))


func _hit(sim: WorldSim, caster: Actor, target: Actor, ability_path: String) -> void:
	if caster == null or target == null or not target.alive:
		return
	var ab: AbilityDef = load(ability_path)
	var events: Array[Dictionary] = []
	AbilityResolver.apply_effects(sim.ctx, caster, ab, target, events)
	sim._emit_resolved(events)


func _hold(sim: WorldSim, a: Actor, by: int, seconds: float) -> void:
	var b: BuffDef = load("res://content/buffs/air_caught.tres")
	a.buffs.apply(b, sim.now, 0.0, by, {"duration": seconds})


func _drop(sim: WorldSim, a: Actor, stun: float, by: int) -> void:
	if not a.alive:
		return
	var t := sim.find_free_tile_near(MoveState.tile_of(a.move.pos))
	if not sim.grid.is_walkable(MoveState.tile_of(a.move.pos)):
		a.move.place(t)
	a.move.ground_h = sim.grid.height_at(a.tile())
	if stun > 0.0:
		_hold(sim, a, by, stun)


## Tornado: drifts (or goes where it's dragged) with a little wander; enemies within 1.6 core
## radii are caught up and carried (stunned) until it ends, hurt every half second, then dropped.
func _tick_tornado(sim: WorldSim, e: Dictionary, dt: float) -> void:
	var caster := _caster(sim, e)
	var age := (sim.now - float(e.start)) * 60.0
	var wander := 0.02 if bool(e.get("dragged", false)) else (0.0 if bool(e.get("straight", false)) else 0.06)
	var w := Vector2(sin(age * 0.05 + float(e.ph)), cos(age * 0.043 + float(e.ph) * 1.3)) * wander * C2T
	e.pos = Vector2(e.pos) + (Vector2(e.vel) + w) * dt
	var reach := float(e.P.rc) * 1.6 * CELL
	# Each enemy is caught, spun and thrown out at most TORNADO_CATCHES times (2026-12-06,
	# user: carried all along, they were left far behind it).
	var catches: Dictionary = e.get_or_add("catches", {})
	var free_at: Dictionary = e.get_or_add("free_at", {})
	for a in _enemies_of(sim, caster):
		if not e.caught.has(a.id) and a.move.pos.distance_to(e.pos) < reach + a.move.radius and not _is_carried(a.id) 				and int(catches.get(a.id, 0)) < TORNADO_CATCHES and sim.now >= float(free_at.get(a.id, 0.0)):
			catches[a.id] = int(catches.get(a.id, 0)) + 1
			if too_big(a):
				# A boss isn't lifted: hurt and stunned where it stands, half as long.
				free_at[a.id] = sim.now + TORNADO_CARRY_SECONDS + TORNADO_REST_SECONDS
				stun_big(sim, caster, a, TORNADO_CARRY_SECONDS * 0.5)
				_hit(sim, caster, a, "res://content/abilities/air_tornado_hit.tres")
				continue
			e.caught[a.id] = sim.ctx.rng.randf() * TAU
			free_at[a.id] = sim.now + TORNADO_CARRY_SECONDS
			sim.cancel_cast(a, "caught")
			sim.emit({"type": "air_caught", "source": int(e.caster), "target": a.id, "by": "tornado"})
	for id in e.caught.keys():
		var a := sim.get_actor(int(id))
		if a == null or not a.alive:
			e.caught.erase(id)
			continue
		if sim.now >= float(free_at.get(id, 0.0)):
			# Thrown out of the side it spins on, and free a moment before it can be caught again.
			e.caught.erase(id)
			free_at[id] = sim.now + TORNADO_REST_SECONDS
			_drop(sim, a, 0.0, int(e.caster))
			var out: Vector2 = a.move.pos - Vector2(e.pos)
			if out.length() < 0.01:
				out = Vector2.RIGHT
			Hitbox.slide(sim.ctx, a, out.normalized(), TORNADO_THROW_TILES, 0.12)
			_hold(sim, a, int(e.caster), 0.3)
			continue
		e.caught[id] = float(e.caught[id]) + 0.18 * 60.0 * dt
		a.move.pos = Vector2(e.pos) + Vector2(cos(e.caught[id]), sin(e.caught[id])) * 1.6 * CELL
		a.move.vel = Vector2.ZERO
		_hold(sim, a, int(e.caster), 0.25)
	if sim.now >= float(e.next_tick):
		e.next_tick = sim.now + TICK_EVERY
		for id in e.caught:
			_hit(sim, caster, sim.get_actor(int(id)), "res://content/abilities/air_tornado_hit.tres")


func _is_carried(id: int) -> bool:
	for e in list:
		if (e.kind == "tornado" and e.caught.has(id)) or (e.kind == "hurricane" and e.carried.has(id)):
			return true
	return false


## Hurricane: a storm of 2.5 tiles (the sheet's 5 x 5) for HURRICANE_SECONDS (3 s): enemies inside are hurt and
## slowed every half second and shoved a tile at random every second. With the Eye of the
## Storm, every enemy inside is lifted and carried round it, spiralling in to the centre
## (the further out, the longer the ride), dropped in the eye and stunned.
func _tick_hurricane(sim: WorldSim, e: Dictionary, dt: float) -> void:
	var caster := _caster(sim, e)
	# The storm follows its caster, who stays in its centre (2026-12-01, user request).
	if caster != null and caster.alive:
		e.pos = caster.move.pos
	var R: float = float(e.R)
	var inside := _enemies_of(sim, caster).filter(func(a): return a.move.pos.distance_to(e.pos) <= R + a.move.radius)
	var t := sim.now - float(e.start)
	if bool(e.eye) and t >= 0.5 and sim.now < float(e.until) - 0.33:
		for a in inside:
			if not e.carried.has(a.id) and not _is_carried(a.id) and not bool(e.get("done_" + str(a.id), false)):
				var d: Vector2 = a.move.pos - Vector2(e.pos)
				e.carried[a.id] = {"r": d.length(), "a": d.angle()}
				sim.cancel_cast(a, "carried")
	for id in e.carried.keys():
		var a := sim.get_actor(int(id))
		if a == null or not a.alive:
			e.carried.erase(id)
			continue
		var c: Dictionary = e.carried[id]
		# Twice as fast since the storm lasts half as long (2026-12-06), so they still reach the eye.
		c.r = maxf(0.0, float(c.r) - float(e.P.inward) * C2T * dt * (6.0 / HURRICANE_SECONDS))
		c.a = float(c.a) + float(e.P.orbit) * C2T * dt / maxf(float(c.r), 6.0 * CELL)
		a.move.pos = Vector2(e.pos) + Vector2(cos(c.a), sin(c.a)) * float(c.r)
		a.move.vel = Vector2.ZERO
		_hold(sim, a, int(e.caster), 0.25)
		if float(c.r) < 1.2 * CELL:
			e.carried.erase(id)
			e["done_" + str(id)] = true
			_drop(sim, a, float(e.P.stun), int(e.caster))
			sim.emit({"type": "air_dropped", "target": a.id, "by": "eye", "stun": float(e.P.stun)})
	if sim.now >= float(e.next_tick):
		e.next_tick = sim.now + TICK_EVERY
		var slow: BuffDef = load("res://content/buffs/air_storm_slow.tres")
		for a in inside:
			_hit(sim, caster, a, "res://content/abilities/air_hurricane_hit.tres")
			a.buffs.apply(slow, sim.now, 0.0, int(e.caster), {"duration": 1.0})
	if sim.now >= float(e.next_shove):
		e.next_shove = sim.now + 1.0
		for a in inside:
			if e.carried.has(a.id) or (a is Enemy and ((a as Enemy).def.elite or (a as Enemy).def.dungeon_boss)):
				continue
			var ang := float(sim.ctx.rng.randi() % 8) * PI / 4.0
			Hitbox.slide(sim.ctx, a, Vector2(cos(ang), sin(ang)), 1.0, 0.1)


## Storm Front: a wall rolling forward from the caster. Each enemy it passes is hurt and
## slowed (3 s), each ally gains Haste (8 s). Once the wall has picked up water (a
## waterbender holding his stance, or a water tile, under it), it rains behind: allies under
## the rain are healed a little each second.
func _tick_storm_front(sim: WorldSim, e: Dictionary, dt: float) -> void:
	var caster := _caster(sim, e)
	e.r = minf(float(e.range), float(e.r) + float(e.speed) * dt)
	var dir: Vector2 = e.dir
	var o: Vector2 = e.pos
	var slow: BuffDef = load("res://content/buffs/air_storm_slow.tres")
	var haste: BuffDef = load("res://content/buffs/air_storm_haste.tres")
	for a in sim.ctx.actors.values():
		if not a.alive or a is Npc or caster == null:
			continue
		var rel: Vector2 = a.move.pos - o
		var d := rel.dot(dir)
		var l := absf(rel.dot(Vector2(-dir.y, dir.x)))
		if l > float(e.hw) + a.move.radius:
			continue
		if absf(d - float(e.r)) <= 0.4 + a.move.radius and not e.hit.has(a.id):
			e.hit[a.id] = true
			if a.is_hostile_to(caster):
				_hit(sim, caster, a, "res://content/abilities/air_storm_hit.tres")
				a.buffs.apply(slow, sim.now, 0.0, caster.id, {"duration": 3.0})
			else:
				a.buffs.apply(haste, sim.now, 0.0, caster.id)
			if a is Hero and (a as Hero).rope:
				e.wet = true
		if bool(e.wet) and not a.is_hostile_to(caster) and d <= float(e.r) and d >= float(e.r) - 1.5:
			# under the rain: a little healing each second (0.1 x the tier-default heal)
			var acc := float(e.rain.get(a.id, 0.0)) + dt
			if acc >= 1.0:
				acc -= 1.0
				_heal(sim, caster, a, 0.1 * float(sim.rules.tier_heal_base[1]), &"A17")
			e.rain[a.id] = acc
	if not bool(e.wet):
		var c := o + dir * float(e.r)
		for k in range(-2, 3):
			var p := c + Vector2(-dir.y, dir.x) * float(e.hw) * float(k) / 2.0
			if WaterTiles.nearest(WaterTiles.of(sim.zone), p, 0.5) != null:
				e.wet = true
				break


func _heal(sim: WorldSim, caster: Actor, u: Actor, amount: float, ability: StringName) -> void:
	var max_hp := u.current_stats(sim.now).hp
	var got := clampf(roundf(amount), 0.0, maxf(max_hp - u.hp, 0.0))
	if got <= 0.0:
		return
	u.hp += got
	sim.emit({"type": "heal", "source": caster.id, "target": u.id, "ability": ability, "amount": got, "crit": false, "rain": true})


## Pressure Lock: the ring closes, then the air is pressed down for 2 s: enemies inside are
## squashed flat and stunned while it holds (air_pinned), and lightly hurt once.
func _tick_pressure_lock(sim: WorldSim, e: Dictionary) -> void:
	if str(e.phase) != "closing" or sim.now < float(e.press_at):
		return
	e.phase = "press"
	var caster := _caster(sim, e)
	var b: BuffDef = load("res://content/buffs/air_pinned.tres")
	var hold := float(e.until) - sim.now
	for a in _enemies_of(sim, caster):
		if a.move.pos.distance_to(e.pos) <= float(e.R) + a.move.radius:
			sim.cancel_cast(a, "pinned")
			a.buffs.apply(b, sim.now, 0.0, int(e.caster), {"duration": hold})
			_hit(sim, caster, a, "res://content/abilities/air_lock_hit.tres")
			e.pinned.append(a.id)


func _end(sim: WorldSim, e: Dictionary) -> void:
	match str(e.kind):
		"tornado":
			for id in e.caught:
				var a := sim.get_actor(int(id))
				if a != null:
					_drop(sim, a, 0.5, int(e.caster))
			sim.emit({"type": "air_end", "kind": "tornado", "id": e.id})
		"hurricane":
			for id in e.carried:
				var a := sim.get_actor(int(id))
				if a != null:
					_drop(sim, a, 0.5, int(e.caster)) # still on the way: dropped where they are


## Updraft's slam: when the column ends, each thrown enemy comes down hard (damage and a
## short shove outward to those beside it).
func _tick_lifts(sim: WorldSim) -> void:
	for id in _lifts.keys():
		var l: Dictionary = _lifts[id]
		if sim.now < float(l.until):
			continue
		_lifts.erase(id)
		var a := sim.get_actor(int(id))
		var by := sim.get_actor(int(l.by))
		if a == null or not a.alive:
			continue
		_hit(sim, by, a, "res://content/abilities/air_updraft_slam.tres")
		sim.emit({"type": "air_slam", "target": a.id, "source": int(l.by)})


## Air Sphere: on an ally (or yourself), shots from his enemies that reach the bubble are
## turned back at their shooter, a quarter harder; on an enemy, his own shots are destroyed
## as they leave it.
func _tick_spheres(sim: WorldSim) -> void:
	for holder in sim.ctx.actors.values():
		if not holder.alive or not holder.buffs.has(&"air_sphere", sim.now):
			continue
		var data: Dictionary = holder.buffs.data_of(&"air_sphere")
		var R: float = float(data.get("R", 8.0)) * CELL + float(holder.move.radius)
		var foe: bool = bool(data.get("foe", false))
		for p in sim._projectiles:
			if not p.continuous:
				continue
			var shooter := sim.get_actor(p.caster_id)
			if shooter == null:
				continue
			var pos := p.point_at(sim.now)
			if pos.distance_to(holder.move.pos) > R:
				continue
			if foe and shooter == holder:
				p.max_dist = 0.0 # destroyed as it leaves his bubble
				sim.emit({"type": "air_deflect", "target": holder.id, "projectile": p.id})
			elif not foe and shooter.is_hostile_to(holder) and not p.hit_ids.has(-holder.id):
				p.hit_ids[-holder.id] = true
				p.caster_id = holder.id
				p.from = pos
				p.dirv = (shooter.move.pos - pos).normalized()
				p.start_time = sim.now
				p.checked_dist = 0.0
				p.damage_bonus *= 1.25
				sim.emit({"type": "air_reflect", "target": holder.id, "projectile": p.id})


## Air Scooter: running into an enemy hurts him lightly and shoves him aside (once every
## 0.75 s per enemy).
func _tick_scooters(sim: WorldSim) -> void:
	for h in sim.heroes():
		if not h.alive or not h.buffs.has(&"air_scooter", sim.now):
			continue
		for a in _enemies_of(sim, h):
			if a.move.pos.distance_to(h.move.pos) > a.move.radius + h.move.radius + 0.05:
				continue
			var key := [h.id, a.id]
			if sim.now - float(_scoot_hits.get(key, -9.0)) < 0.75:
				continue
			_scoot_hits[key] = sim.now
			_hit(sim, h, a, "res://content/abilities/air_scooter_hit.tres")
			var side := Vector2(-h.move.vel.y, h.move.vel.x).normalized()
			if side == Vector2.ZERO:
				side = (a.move.pos - h.move.pos).normalized()
			if (a.move.pos - h.move.pos).dot(side) < 0.0:
				side = -side
			Hitbox.slide(sim.ctx, a, side, 1.0, 0.08)
