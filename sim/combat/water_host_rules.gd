class_name WaterHostRules
extends RefCounted
## The Water and Ice abilities' gameplay that lives on after a cast (the Water bench port,
## 2026-12-06). The host decides everything here from fixed shapes and the ability data,
## never from where the water is drawn; clients draw from the cast events.
##
## Rules (approved plan, decisions 1–11):
## - Waves (Water Pulse, Water Dash, Tidal Resurgence) roll along a line at the bench's
##   speed. They wet the tiles behind their crest (the bench's back + 12 px), never under
##   it, and hit each unit once as the crest reaches it. A tile 2 or more levels above the
##   wave's starting ground, a sight-blocking tile or a hole stops the wave there: it
##   bursts in foam, the water is spent, and nothing past it is hit or wet.
## - A unit standing on a wet tile is Wet while there and WET "dur" (6 s) after; allies of
##   the heroes never are. Fire on a Wet enemy hits without its burn and dries it.
## - Ice on a Wet enemy freezes it (water_frozen: stunned, FRZ "dur" 2 s, ×1.2 with Moon);
##   frozen units can't be frozen again for 4 s after (water_freeze_lockout). The next hit
##   on a frozen unit shatters it for its freezer's 40 + 1.0 × Magic Attack. A frozen unit
##   that thaws turns Wet, and its tile wet; one that shatters doesn't.
## - Ice on wet tiles freezes them; frozen tiles slow (×1.5) whoever walks on them and
##   melt into full wet tiles.
## - Ice abilities take their water from the nearest wet tile between the hero and the
##   target (it dries), else the pouch.

const SHATTER_BASE := 40.0
const SHATTER_MAG := 1.0
const LOCKOUT_SECONDS := 4.0
const MOON_FREEZE := 1.2
const TALL_LEVELS := 2

var entities: Array = []   ## moving or timed things: waves, delayed acts
var _frozen_seen := {}     ## enemy id -> true while frozen (to catch thaws)
var _next_id := 1
var _dry_now := {}         ## enemy id -> true: hit by fire this tick while Wet


static func buff(id: String) -> BuffDef:
	return ContentDB.buffs.get(StringName(id))


static func px(p: float) -> float:
	return p / WaterLook.TILE_PX


static func frames(n: float) -> float:
	return n / WaterLook.FPS


static func wet_seconds() -> float:
	return WaterLook.v(&"WETT", "dur")


## Whether `u` may ever be Wet: enemies of the heroes (and of their allies) only.
static func can_be_wet(u: Actor) -> bool:
	return u != null and u.alive and u is Enemy


## Where a wave starting at `from` along `dir` (tile space, unit) stops within `length`
## tiles: before the first tall block (2+ levels above `base_h`), sight blocker or hole,
## probing the crest's middle and its sides (the bench probes l = -0.3, 0, 0.3 of the width).
static func wave_stop(grid: GridModel, from: Vector2, dir: Vector2, length: float, width: float, base_h: int) -> float:
	var side := Vector2(-dir.y, dir.x)
	var d := 0.0
	while d < length:
		for l in [-0.3, 0.0, 0.3]:
			var p: Vector2 = from + dir * (d + px(3.0)) + side * l * width
			var t := MoveState.tile_of(p)
			if not grid.in_bounds(t) or not grid.has_tile(t) or grid.blocks_sight(t) \
					or grid.height_at(t) - base_h >= TALL_LEVELS:
				return d
		d += 0.1
	return length


# --- Units --------------------------------------------------------------------

## Makes `u` Wet for `seconds` (refreshes a shorter Wet). False when it can't be.
func wet_unit(sim: WorldSim, u: Actor, seconds: float = -1.0) -> bool:
	if not can_be_wet(u) or u.buffs.has(&"water_frozen", sim.now):
		return false
	var dur := seconds if seconds > 0.0 else WaterLook.v(&"WET", "dur")
	if u.buffs.remaining(&"water_wet", sim.now) < dur:
		u.buffs.apply(buff("water_wet"), sim.now, 0.0, -1, {"duration": dur})
	return true


static func is_wet(sim: WorldSim, u: Actor) -> bool:
	return u != null and u.buffs.has(&"water_wet", sim.now)


static func is_frozen(sim: WorldSim, u: Actor) -> bool:
	return u != null and u.buffs.has(&"water_frozen", sim.now)


## Freezes `u` (the shared Frozen state). `need_wet`: only if it is Wet (most ice);
## false for Ice Prison, which freezes every enemy. False when it didn't freeze.
func freeze_unit(sim: WorldSim, by: Actor, u: Actor, need_wet: bool = true, seconds: float = -1.0) -> bool:
	if u == null or not u.alive or not (u is Enemy) or (by != null and not u.is_hostile_to(by)):
		return false
	if u.buffs.has(&"water_freeze_lockout", sim.now) or is_frozen(sim, u):
		return false
	if need_wet and not is_wet(sim, u):
		return false
	var dur := seconds if seconds > 0.0 else WaterLook.v(&"FRZ", "dur")
	if by is Hero and (by as Hero).passive == &"W21":
		dur *= MOON_FREEZE
	var mag := by.current_stats(sim.now).mag_atk if by != null else 0.0
	u.buffs.remove(&"water_wet")
	u.buffs.apply(buff("water_frozen"), sim.now, 0.0, by.id if by != null else -1,
			{"duration": dur, "data": {"shatter": SHATTER_BASE + SHATTER_MAG * mag, "by": by.id if by != null else -1, "at": sim.now}})
	u.buffs.apply(buff("water_freeze_lockout"), sim.now, 0.0, -1, {"duration": dur + LOCKOUT_SECONDS})
	if not u.casting.is_empty():
		sim.cancel_cast(u, "frozen")
	_frozen_seen[u.id] = true
	sim.emit({"type": "water_state", "state": "frozen", "target": u.id, "until": sim.now + dur, "at": sim.now})
	return true


## A hit on a frozen unit shatters it: its freezer's shatter damage, then it is free.
func shatter(sim: WorldSim, u: Actor) -> void:
	var data := u.buffs.data_of(&"water_frozen")
	u.buffs.remove(&"water_frozen")
	_frozen_seen.erase(u.id)
	var by: Actor = sim.get_actor(int(data.get("by", -1)))
	sim.emit({"type": "water_state", "state": "shatter", "target": u.id, "at": sim.now})
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(sim.ctx, by if by != null else u, u, &"water_shatter",
			float(data.get("shatter", SHATTER_BASE)), false, events)
	sim._emit_resolved(events)


## Every damage event: shatters a frozen target (not by its own shatter); fire on a Wet
## enemy loses its burn and dries it.
func on_damage(sim: WorldSim, e: Dictionary) -> void:
	var u: Actor = sim.get_actor(int(e.get("target", -1)))
	if u == null:
		return
	var ab := StringName(e.get("ability", &""))
	if ab != &"water_shatter" and is_frozen(sim, u) and float(e.get("amount", 0.0)) > 0.0:
		# The freeze's own hit (Freeze, Frost Breath ticks) lands as it freezes: only a
		# later hit shatters.
		if sim.now - float(u.buffs.data_of(&"water_frozen").get("at", sim.now)) > 0.05:
			shatter(sim, u)
		return
	if ab == &"W11":
		var c: Actor = sim.get_actor(int(e.get("source", -1)))
		if c != null:
			wet_unit(sim, u)
			push(sim, c, u, u.move.pos - c.move.pos, WaterLook.hit(&"W11", "push"), 0.25)
	var def: AbilityDef = ContentDB.abilities.get(ab)
	if def != null and def.tree == "Fire" and is_wet(sim, u):
		_dry_now[u.id] = true


# --- Ice sources --------------------------------------------------------------

## Where an Ice ability's water comes from: {"kind": "wet", "tile"} (the tile dries) or
## {"kind": "pouch"}.
static func take_ice_source(sim: WorldSim, from: Vector2, to: Vector2) -> Dictionary:
	var t = sim.wet.nearest_on_line(from, to)
	if t == null:
		return {"kind": "pouch"}
	sim.wet.dry(t)
	return {"kind": "wet", "tile": t}


## Where a Water ability's water comes from (SRC): a river within reach first, then the
## stance water, then the pouch. {"kind": "river", "tile"} / {"kind": "stance"} / {"kind": "pouch"}.
static func water_source(sim: WorldSim, h: Actor) -> Dictionary:
	var reach := WaterLook.v(&"SRC", "reach")
	var t = WaterTiles.nearest(WaterTiles.of(sim.zone), h.move.pos, reach)
	if t != null:
		return {"kind": "river", "tile": t}
	if h is Hero and (h as Hero).stance_water > 0:
		return {"kind": "stance"}
	return {"kind": "pouch"}


# --- Waves --------------------------------------------------------------------

## Starts a wave. `p`: {"ability", "from", "dir", "speed" (tiles/s), "len", "w" (tiles),
## "start" (tiles ahead it rises), "delay" (s before it moves), "back" (tiles behind the
## crest that get wet), "bow" (tiles the middle leads), "hit": AbilityDef applied once to
## each enemy the crest reaches, "wet_units": bool, "on_end": Callable(sim, e)}.
func add_wave(sim: WorldSim, caster: Actor, p: Dictionary) -> Dictionary:
	var e := p.duplicate()
	e.kind = "wave"
	e.id = _next_id
	_next_id += 1
	e.caster = caster.id
	e.t0 = sim.now
	e.s = float(p.get("start", 0.0))
	e.hits = {}
	e.base_h = caster.move.ground_h
	e.stop = wave_stop(sim.grid, p.from, p.dir, float(p.len), float(p.w), caster.move.ground_h)
	e.blocked = e.stop < float(p.len) - 0.001
	e.done = false
	e.wet_to = 0.0
	entities.append(e)
	return e


func _tick_wave(sim: WorldSim, e: Dictionary) -> void:
	if e.done:
		return
	var caster: Actor = sim.get_actor(int(e.caster))
	var moving := sim.now - float(e.t0) >= float(e.get("delay", 0.0))
	if not moving:
		return
	var prev := float(e.s)
	e.s = minf(prev + float(e.speed) * sim.rules.tick_seconds, float(e.stop))
	var from: Vector2 = e.from
	var dir: Vector2 = e.dir
	var side := Vector2(-dir.y, dir.x)
	var w := float(e.w)
	# Wet behind the crest (the bench: back + 12 px behind the front, four lanes).
	var bk := float(e.back)
	var wet_until := sim.now + wet_seconds()
	var d := maxf(float(e.wet_to), 0.0)
	while d <= float(e.s) - bk:
		for l in [-0.4, -0.13, 0.13, 0.4]:
			sim.wet.wet_tile(sim.grid, sim.zone, MoveState.tile_of(from + dir * d + side * l * w), wet_until)
		d += 0.2
	e.wet_to = d
	# Hits as the crest reaches each enemy (al in (s - 8 px, s + bow + 4 px), lat < w/2 + 3 px).
	if caster != null:
		for u in sim.ctx.actors.values():
			if not u.alive or e.hits.has(u.id) or not u.is_hostile_to(caster) or u is Npc:
				continue
			var rel: Vector2 = u.move.pos - from
			var al := rel.dot(dir)
			var lat := absf(rel.dot(side))
			if al < float(e.s) + float(e.get("bow", 0.0)) + px(4.0) and al > float(e.s) - px(8.0) and lat < w * 0.5 + px(3.0):
				e.hits[u.id] = true
				if e.get("hit") != null:
					apply_hit(sim, caster, e.hit, u, dir)
				if bool(e.get("wet_units", true)):
					wet_unit(sim, u)
	if float(e.s) >= float(e.stop) - 0.0001:
		e.done = true
		e.end_at = sim.now
		# The end: the last stretch behind the crest gets wet too (not when a block stopped it:
		# the water is spent on the block).
		if not e.blocked:
			var dd := maxf(0.0, float(e.s) - bk)
			while dd <= float(e.s):
				for l in [-0.4, -0.13, 0.13, 0.4]:
					sim.wet.wet_tile(sim.grid, sim.zone, MoveState.tile_of(from + dir * dd + side * l * w), wet_until)
				dd += 0.2
		var cb = e.get("on_end")
		if cb is Callable and (cb as Callable).is_valid():
			cb.call(sim, e)


## Applies `hit` (an ability's hit copy) from `caster` to `u`, pushes going along `dir`.
static func apply_hit(sim: WorldSim, caster: Actor, hit: AbilityDef, u: Actor, dir: Vector2) -> void:
	var keep := [sim.ctx.cast_dir, sim.ctx.cast_vec, sim.ctx.continuous]
	sim.ctx.cast_vec = dir
	sim.ctx.cast_dir = TileGeometry.snap8(dir)
	sim.ctx.continuous = true
	var events: Array[Dictionary] = []
	AbilityResolver.apply_effects(sim.ctx, caster, hit, u, events)
	sim._emit_resolved(events)
	sim.ctx.cast_dir = keep[0]
	sim.ctx.cast_vec = keep[1]
	sim.ctx.continuous = keep[2]


## Pushes `u` `tiles` along `dir` (continuous, stopping at walls and units); not training
## dummies or large bodies. No impact damage (the bench's pushUnit).
static func push(sim: WorldSim, caster: Actor, u: Actor, dir: Vector2, tiles: float, seconds_per_tile: float) -> void:
	if u == null or not u.alive or u.is_large() or dir.length() < 0.001:
		return
	if u is Enemy and ((u as Enemy).def.training_dummy or (u as Enemy).def.immobile):
		return
	var r := Hitbox.slide(sim.ctx, u, dir.normalized(), tiles, seconds_per_tile)
	sim.emit({"type": "pushed", "source": caster.id if caster != null else -1, "target": u.id,
			"from": MoveState.tile_of(r.from), "to": MoveState.tile_of(r.end), "end": r.end, "stopped_by": r.stopped_by})


# --- Timed acts ---------------------------------------------------------------

## Calls `fn(sim)` at `at` (host time).
func later(at: float, fn: Callable) -> void:
	entities.append({"kind": "later", "at": at, "fn": fn, "done": false})


# --- Every tick ---------------------------------------------------------------

func tick(sim: WorldSim) -> void:
	for e in entities:
		match e.kind:
			"wave":
				_tick_wave(sim, e)
			"later":
				if not e.done and sim.now >= float(e.at):
					e.done = true
					(e.fn as Callable).call(sim)
			_:
				if e.has("tick") and (e.tick as Callable).is_valid():
					(e.tick as Callable).call(sim, e)
	entities = entities.filter(func(x): return not x.done or (x.kind == "wave" and sim.now - float(x.get("end_at", sim.now)) < 0.1))
	# Melting ice: frozen tiles turn into wet tiles.
	sim.wet.tick(sim.now, wet_seconds())
	# Units on wet tiles become Wet; units on frozen tiles are slowed.
	for u in sim.ctx.actors.values():
		if not u.alive:
			continue
		var t := MoveState.tile_of(u.move.pos)
		if sim.wet.is_wet(t) and can_be_wet(u):
			wet_unit(sim, u)
		if sim.wet.is_frozen(t) and not u.buffs.is_flying(sim.now):
			if u.buffs.remaining(&"water_frost_slow", sim.now) < 0.2:
				u.buffs.apply(buff("water_frost_slow"), sim.now, 0.0, -1, {"duration": 0.3})
	# Thaws: a frozen unit whose ice ran out turns Wet, and wets its tile.
	for id in _frozen_seen.keys():
		var u: Actor = sim.get_actor(int(id))
		if u == null or not u.alive:
			_frozen_seen.erase(id)
			continue
		if not is_frozen(sim, u):
			_frozen_seen.erase(id)
			sim.wet.wet_tile(sim.grid, sim.zone, MoveState.tile_of(u.move.pos), sim.now + wet_seconds())
			wet_unit(sim, u)
			sim.emit({"type": "water_state", "state": "thaw", "target": u.id, "at": sim.now})
	# Fire dried what it hit: the Wet goes, and so do the burns it just put on.
	for id in _dry_now:
		var u: Actor = sim.get_actor(int(id))
		if u == null:
			continue
		u.buffs.remove(&"water_wet")
		for bid in u.buffs.ids():
			var b: BuffDef = u.buffs._active[bid].def
			if b.is_debuff and b.tick_seconds > 0.0 and b.affects_tree in ["", "Fire"] and _is_burn(b):
				u.buffs.remove(bid)
		sim.emit({"type": "water_state", "state": "dried", "target": u.id, "at": sim.now})
	_dry_now.clear()


static func _is_burn(b: BuffDef) -> bool:
	var s := String(b.id)
	return s.contains("burn") or s.contains("scorch") or s.contains("overheat") or s.contains("fire")
