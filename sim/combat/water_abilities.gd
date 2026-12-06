class_name WaterAbilities
extends RefCounted
## Each Water and Ice ability's host side after it goes off (the Water bench port): the
## waves, wettings, freezes, arms and zones that live on (WaterHostRules), and the data its
## look needs in the cast event (the water source, where a wave stops...).
##
## Abilities whose hits come later than the cast (a wave reaching each unit) keep their
## effects in a hit copy (hit_of(id): the same effects, tree, tier and sheet scaling), and
## the cast itself only pays and starts them (AbilityDef.gameplay_by_rules).

## Every Water and Ice ability with a bench look.
const ALL_LOOKS := [&"W01", &"W02", &"W04", &"W06", &"W09", &"W11", &"W13", &"W17", &"W19", &"W20", &"W23", &"W25",
		&"W26", &"W27", &"W28", &"W29", &"W30", &"W31", &"W32", &"W33"]

## Abilities whose look the port draws so far: their old sprite and code-drawn effects
## (FX-16-25/29, FX-13-8/9/20, the RAIN and WET tile modes...) are retired.
const PORTED := [&"W06", &"W20", &"W11", &"W27", &"W28", &"W19", &"W17", &"W30", &"W31", &"W32", &"W25", &"W26", &"W09", &"W23", &"W29", &"W13", &"W33"]

## Abilities whose gameplay the water rules run.
const BY_RULES := [&"W06", &"W20", &"W17", &"W19", &"W28", &"W29", &"W31", &"W27", &"W30", &"W25", &"W26", &"W09", &"W23", &"W13"]

static var _hits := {} ## id -> AbilityDef (the hit copy)


## At load (ContentDB): the hit copies, and the casts emptied.
static func prepare(abilities: Dictionary) -> void:
	_bench_hitboxes(abilities)
	# Moon / Blood Stance (W21, W34): passives with no effects of their own; what they do is
	# AbilityPower.scheme_multiplier and the freeze time (WaterHostRules.MOON_FREEZE).
	for id in [&"W21", &"W34"]:
		if abilities.has(id):
			(abilities[id] as AbilityDef).gameplay_by_rules = true
	for id in PORTED:
		var a: AbilityDef = abilities.get(id)
		if a != null:
			for k in ["fx_cast", "fx_land", "fx_projectile", "fx_hands", "fx_tiles", "fx_held", "fx_carried"]:
				a.set(k, &"")
	for id in BY_RULES:
		var ab: AbilityDef = abilities.get(id)
		if ab == null:
			continue
		if not _hits.has(id) or ab.effects.size() > 0:
			var hit: AbilityDef = ab.duplicate(false)
			hit.id = StringName(String(id) + "_hit")
			hit.effects = ab.effects.duplicate()
			if id == &"W13":
				# The shared Frozen state replaces Ice Prison's own frozen buff.
				hit.effects = hit.effects.filter(func(ef: AbilityEffect) -> bool: return ef.kind != AbilityEffect.Kind.BUFF)
			_hits[id] = hit
		ab.effects = []
		ab.gameplay_by_rules = true
		ab.telegraph_seconds = 0.0 # the rules time their own hits (the bench's frames)


static func hit_of(id: StringName) -> AbilityDef:
	return _hits.get(id)


static func on_cast(sim: WorldSim, caster: Actor, ability: AbilityDef, to: Vector2, target: Actor, e: Dictionary) -> void:
	var src := WaterHostRules.water_source(sim, caster)
	e["src"] = src.kind
	if src.has("tile"):
		e["src_tile"] = src.tile
	match ability.id:
		&"W06":
			_pulse(sim, caster, to, e)
		&"W20":
			_arms(sim, caster, e)
		&"W27":
			_dash(sim, caster, to, e)
		&"W28":
			_blessing(sim, caster, e)
		&"W19":
			_bloodbend(sim, caster, target, e)
		&"W17":
			_rain(sim, caster, e)
		&"W30":
			_ice_punch(sim, caster, to, e)
		&"W31":
			_freeze(sim, caster, target, to, e)
		&"W32":
			_frost_breath(sim, caster, e)
		&"W25":
			_ice_slide(sim, caster, to, e)
		&"W26":
			_frost_ring(sim, caster, e)
		&"W09":
			_frost_spikes(sim, caster, to, e)
		&"W23":
			_tidal(sim, caster, e)
		&"W29":
			_extraction(sim, caster, e)
		&"W13":
			_ice_prison(sim, caster, e)
		&"W33":
			_skating(sim, caster, e)


static func _dir(caster: Actor, to: Vector2) -> Vector2:
	var d := to - caster.move.pos
	return d.normalized() if d.length() > 0.001 else caster.facing_vector()


## Water Pulse: the wave rises a little ahead (start), waits for the feed water to reach it
## and rise (feedT + rise frames), then rolls at `speed` to `len` tiles, `w` wide.
static func _pulse(sim: WorldSim, caster: Actor, to: Vector2, e: Dictionary) -> void:
	var m := float(e.get("mastery", 0.0))
	var dir := _dir(caster, to)
	var wv := sim.water.add_wave(sim, caster, {
		"ability": &"W06", "from": caster.move.pos, "dir": dir,
		"speed": WaterLook.v(&"W06", "speed", m) * WaterLook.FPS / WaterLook.TILE_PX,
		"len": WaterLook.hit(&"W06", "len", m), "w": WaterLook.hit(&"W06", "w", m),
		"start": WaterHostRules.px(WaterLook.v(&"W06", "start", m)),
		"delay": WaterHostRules.frames(roundf(WaterLook.v(&"W06", "feedT", m)) + roundf(WaterLook.v(&"W06", "rise", m))),
		"back": WaterHostRules.px(WaterLook.v(&"W06", "back", m) + 12.0),
		"bow": WaterHostRules.px(WaterLook.v(&"W06", "bow", m)),
		"hit": hit_of(&"W06"),
	})
	e["stop"] = wv.stop
	e["blocked"] = wv.blocked


## The hitboxes the bench settled on where the ability sheet differs (the aim previews and
## the standard resolvers read them): Water Jet a 6 x 0.5 line to the first enemy, Octopus
## Arms' reach 3, Healing Rain's zone, Life Extraction 5, Water Pulse's line.
static func _bench_hitboxes(abilities: Dictionary) -> void:
	var set_hb := func(id: StringName, shape: int, f: Dictionary) -> void:
		var a: AbilityDef = abilities.get(id)
		if a == null:
			return
		var h := HitboxDef.new()
		h.shape = shape
		for k in f:
			h.set(k, f[k])
		a.hitbox = h
	set_hb.call(&"W11", HitboxDef.Shape.RECT, {"reach": WaterLook.hit(&"W11", "len"), "width": WaterLook.hit(&"W11", "w"), "pierce": false})
	set_hb.call(&"W06", HitboxDef.Shape.RECT, {"reach": WaterLook.hit(&"W06", "len"), "width": WaterLook.hit(&"W06", "w"), "pierce": true})
	set_hb.call(&"W20", HitboxDef.Shape.SELF_CIRCLE, {"radius": WaterLook.hit(&"W20", "reach")})
	set_hb.call(&"W17", HitboxDef.Shape.SELF_CIRCLE, {"radius": WaterLook.hit(&"W17", "zone") * 0.5})
	set_hb.call(&"W28", HitboxDef.Shape.SELF_CIRCLE, {"radius": WaterLook.hit(&"W28", "r")})
	set_hb.call(&"W29", HitboxDef.Shape.SELF_CIRCLE, {"radius": WaterLook.hit(&"W29", "r")})
	set_hb.call(&"W30", HitboxDef.Shape.CONE, {"reach": WaterLook.hit(&"W30", "len"), "angle": WaterLook.hit(&"W30", "arc")})
	set_hb.call(&"W32", HitboxDef.Shape.CONE, {"reach": WaterLook.hit(&"W32", "len"), "angle": WaterLook.hit(&"W32", "arc")})
	set_hb.call(&"W31", HitboxDef.Shape.TARGETED, {"reach": WaterLook.hit(&"W31", "range")})
	set_hb.call(&"W25", HitboxDef.Shape.DASH, {"reach": WaterLook.hit(&"W25", "len"), "width": WaterLook.hit(&"W25", "w")})
	set_hb.call(&"W26", HitboxDef.Shape.SELF_CIRCLE, {"radius": WaterLook.hit(&"W26", "r")})
	set_hb.call(&"W23", HitboxDef.Shape.SELF_CIRCLE, {"radius": WaterLook.hit(&"W23", "r")})
	set_hb.call(&"W13", HitboxDef.Shape.SELF_CIRCLE, {"radius": WaterLook.hit(&"W13", "r")})
	set_hb.call(&"W19", HitboxDef.Shape.TARGETED, {"reach": WaterLook.hit(&"W19", "range")})


static func _m(e: Dictionary) -> float:
	return float(e.get("mastery", 0.0))


static func _enemies(sim: WorldSim, caster: Actor) -> Array:
	return sim.ctx.actors.values().filter(func(u): return u.alive and u != caster and u.is_hostile_to(caster) and not (u is Npc) and not u.evading)


static func _allies(sim: WorldSim, caster: Actor) -> Array:
	return sim.ctx.actors.values().filter(func(u): return u.alive and (u == caster or caster.is_ally_of(u)) and u is Hero)


## Takes `n` water points for an ability: stance water first, then the pouch (a river
## within reach gives them free). False when there isn't enough.
static func take_water(sim: WorldSim, h: Actor, n: int) -> bool:
	if not h is Hero or n <= 0:
		return true
	var hero := h as Hero
	if WaterHostRules.water_source(sim, h).kind == "river":
		return true
	var from_stance := mini(hero.stance_water, n)
	if hero.water + from_stance < n:
		return false
	hero.stance_water -= from_stance
	hero.water -= n - from_stance
	return true


# --- Octopus Arms (W20) -------------------------------------------------------
# Each cast raises up to 4 arms (8 at most) round the caster, 3 water each; they wait up to
# 2 min; an arm strikes the nearest unfrozen enemy within reach (one arm at a time per enemy,
# `gap` s between strikes), wetting it and pushing it back a tile, then fades. When the 8th
# rises, every arm out gets a second strike. Arms don't block projectiles.

const ARM_WATER := 3
const ARM_LIFE := 120.0


static func _arms(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	var m := _m(e)
	var ent: Dictionary = {}
	for x in sim.water.entities:
		if x.kind == "arms" and int(x.caster) == caster.id and not x.done:
			ent = x
	if ent.is_empty():
		ent = {"kind": "arms", "caster": caster.id, "arms": [], "cd": 0.0, "done": false, "m": m, "next": 0,
				"tick": func(s: WorldSim, x: Dictionary) -> void: _tick_arms(s, x)}
		sim.water.entities.append(ent)
	var live: Array = ent.arms.filter(func(r): return r.st != "gone")
	var add := mini(4, 8 - live.size())
	var added := []
	for k in add:
		if not take_water(sim, caster, ARM_WATER):
			break
		var r := {"n": int(ent.next), "slot": live.size() + k, "t0": sim.now, "st": "grow", "strikes": 1, "tgt": -1, "ts": 0.0}
		ent.next = int(ent.next) + 1
		ent.arms.append(r)
		added.append([r.n, r.slot])
	if ent.arms.filter(func(r): return r.st != "gone").size() >= 8:
		for r in ent.arms:
			if r.st in ["grow", "wait", "strike"]:
				r.strikes = 2
		e["eight"] = true
	ent.cd = 20.0 / WaterLook.FPS
	e["arms"] = added


static func _tick_arms(sim: WorldSim, ent: Dictionary) -> void:
	var caster: Actor = sim.get_actor(int(ent.caster))
	if caster == null or not caster.alive:
		ent.done = true
		sim.emit({"type": "water_arms_end", "source": int(ent.caster), "at": sim.now})
		return
	var m := float(ent.m)
	var grow := WaterLook.v(&"W20", "grow", m) / WaterLook.FPS
	var sk := WaterLook.v(&"W20", "strike", m) / WaterLook.FPS
	var reach := WaterLook.hit(&"W20", "reach", m)
	ent.cd = float(ent.cd) - sim.rules.tick_seconds
	for r in ent.arms:
		match String(r.st):
			"grow":
				if sim.now - float(r.t0) >= grow:
					r.st = "wait"
			"wait":
				if sim.now - float(r.t0) >= ARM_LIFE:
					r.st = "gone"
					sim.emit({"type": "water_arm", "source": caster.id, "arm": r.n, "state": "fade", "at": sim.now})
					continue
				if float(ent.cd) > 0.0:
					continue
				var best: Actor = null
				var bd := reach
				for u in _enemies(sim, caster):
					if WaterHostRules.is_frozen(sim, u):
						continue
					if ent.arms.any(func(o): return o.st == "strike" and int(o.tgt) == u.id):
						continue
					var d := caster.move.pos.distance_to(u.move.pos)
					if d < bd:
						bd = d
						best = u
				if best != null:
					r.st = "strike"
					r.tgt = best.id
					r.ts = sim.now
					ent.cd = WaterLook.v(&"W20", "gap", m)
					sim.emit({"type": "water_arm", "source": caster.id, "arm": r.n, "state": "strike", "target": best.id, "at": sim.now})
			"strike":
				var t := sim.now - float(r.ts)
				if not r.get("hit", false) and t >= sk * 0.6:
					r.hit = true
					var q: Actor = sim.get_actor(int(r.tgt))
					if q != null and q.alive:
						WaterHostRules.apply_hit(sim, caster, hit_of(&"W20"), q, (q.move.pos - caster.move.pos).normalized())
						sim.water.wet_unit(sim, q)
						WaterHostRules.push(sim, caster, q, q.move.pos - caster.move.pos, WaterLook.hit(&"W20", "push", m), 0.17)
				if t >= sk:
					r.hit = false
					r.strikes = int(r.strikes) - 1
					if int(r.strikes) > 0:
						r.st = "wait"
					else:
						r.st = "gone"
						sim.emit({"type": "water_arm", "source": caster.id, "arm": r.n, "state": "fade", "at": sim.now})
	ent.arms = ent.arms.filter(func(r): return r.st != "gone")
	if ent.arms.is_empty():
		ent.done = true


# --- Water Dash (W27) ----------------------------------------------------------
# The bench's timing: the water pours under the hero for `pour` frames, then the wave carries
# the hero `len` tiles along the aim (the way the hero walks: the kit aims dashes there) over
# `dur` s, through units; walls and ledges stop it. Tiles under the rider and the enemies it
# crosses (within w/2) are left Wet.

static func _dash(sim: WorldSim, caster: Actor, to: Vector2, e: Dictionary) -> void:
	var m := _m(e)
	var dir := _dir(caster, to)
	var t0 := sim.now + WaterHostRules.frames(roundf(WaterLook.v(&"W27", "pour", m)))
	var dur := maxf(0.05, WaterLook.v(&"W27", "dur", m))
	var length := WaterLook.hit(&"W27", "len", m)
	sim.water.entities.append({"kind": "dash", "caster": caster.id, "t0": t0, "dur": dur, "len": length, "dir": dir,
			"gone": 0.0, "done": false, "hits": {},
			"tick": func(s: WorldSim, x: Dictionary) -> void:
				var c: Actor = s.get_actor(int(x.caster))
				if c == null or not c.alive:
					x.done = true
					return
				if s.now < float(x.t0):
					return
				var want := minf(1.0, (s.now - float(x.t0)) / float(x.dur)) * float(x.len)
				var stepd := want - float(x.gone)
				if stepd > 0.0:
					var r := Hitbox.slide(s.ctx, c, x.dir, stepd, 0.0, true)
					var moved: float = (r.end as Vector2).distance_to(r.from)
					x.gone = float(x.gone) + stepd
					if moved < stepd - 0.02:
						x.gone = float(x.len) # stopped by a wall
				s.wet.wet_tile(s.grid, s.zone, MoveState.tile_of(c.move.pos), s.now + WaterHostRules.wet_seconds())
				for u in _enemies(s, c):
					if not x.hits.has(u.id) and u.move.pos.distance_to(c.move.pos) < WaterLook.hit(&"W27", "w") * 0.5 + WaterHostRules.px(6.0) + u.move.radius:
						x.hits[u.id] = true
						s.water.wet_unit(s, u)
				if float(x.gone) >= float(x.len):
					x.done = true})


# --- Water Blessing (W28, Moon) ------------------------------------------------
# A water shield on the caster and every ally within r tiles for dur s, as strong as the
# rope's water (the ability takes the whole rope: AbilityPower's stance-water power).

static func _blessing(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	var r := WaterLook.hit(&"W28", "r", _m(e))
	var got := []
	for a in _allies(sim, caster):
		if a.move.pos.distance_to(caster.move.pos) <= r:
			WaterHostRules.apply_hit(sim, caster, hit_of(&"W28"), a, Vector2.ZERO)
			got.append(a.id)
	e["allies"] = got


# --- Bloodbending (W19, Blood) --------------------------------------------------
# The target is seized for dur s (stunned: its own AI stops): the host walks it toward the
# nearest other enemy within `turn` tiles and strikes it each second, else walks it away
# from the caster; it takes damage every second. Wet: 1 s longer. Elites are only slowed.

static func _bloodbend(sim: WorldSim, caster: Actor, target: Actor, e: Dictionary) -> void:
	if target == null or not target.alive:
		return
	var m := _m(e)
	var dur := WaterLook.v(&"W19", "dur", m) + (1.0 if WaterHostRules.is_wet(sim, target) else 0.0)
	var elite := target is Enemy and ((target as Enemy).def.elite or (target as Enemy).def.dungeon_boss)
	if elite:
		target.buffs.apply(WaterHostRules.buff("water_blood_slow"), sim.now, 0.0, caster.id, {"duration": dur})
	else:
		target.buffs.apply(WaterHostRules.buff("water_bloodbent"), sim.now, 0.0, caster.id, {"duration": dur})
		sim.cancel_cast(target, "bloodbent")
	e["until"] = sim.now + dur
	e["elite"] = elite
	sim.water.entities.append({"kind": "blood", "caster": caster.id, "target": target.id, "until": sim.now + dur,
			"next": sim.now + 1.0, "elite": elite, "done": false,
			"tick": func(s: WorldSim, x: Dictionary) -> void: _tick_blood(s, x)})


static func _tick_blood(sim: WorldSim, x: Dictionary) -> void:
	var c: Actor = sim.get_actor(int(x.caster))
	var q: Actor = sim.get_actor(int(x.target))
	if c == null or q == null or not q.alive or sim.now >= float(x.until):
		x.done = true
		return
	if sim.now >= float(x.next):
		x.next = float(x.next) + 1.0
		WaterHostRules.apply_hit(sim, c, hit_of(&"W19"), q, Vector2.ZERO)
	if x.elite:
		return
	var turn := WaterLook.hit(&"W19", "turn")
	var other: Actor = null
	var bd := turn
	for u in _enemies(sim, c):
		if u == q:
			continue
		var d := q.move.pos.distance_to(u.move.pos)
		if d < bd:
			bd = d
			other = u
	var spd := WaterLook.v(&"W19", "walk") * WaterLook.FPS / WaterLook.TILE_PX * sim.rules.tick_seconds
	var dir: Vector2
	if other != null:
		dir = other.move.pos - q.move.pos
		if bd <= q.move.radius + other.move.radius + 0.6:
			# Strikes its ally once a second (its own attack's power: the bend's hit).
			if sim.now >= float(x.get("strike", 0.0)):
				x.strike = sim.now + 1.0
				var events: Array[Dictionary] = []
				AbilityResolver.apply_effects(sim.ctx, q, hit_of(&"W19"), other, events)
				sim._emit_resolved(events)
			return
	else:
		dir = q.move.pos - c.move.pos
	if dir.length() > 0.001:
		Hitbox.slide(sim.ctx, q, dir.normalized(), spd, 0.0)


# --- Healing Rain (W17) --------------------------------------------------------
# A rain cloud that follows the caster for 10 s: every second it heals the allies inside
# its zone (zone x zone tiles round the caster) and wets the enemies and tiles inside.

const RAIN_SECONDS := 10.0


static func _rain(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	var m := _m(e)
	var half := WaterLook.hit(&"W17", "zone", m) * 0.5
	caster.buffs.apply(WaterHostRules.buff("water_rain"), sim.now, 0.0, caster.id, {"duration": RAIN_SECONDS})
	e["until"] = sim.now + RAIN_SECONDS
	sim.water.entities.append({"kind": "rain", "caster": caster.id, "until": sim.now + RAIN_SECONDS, "next": sim.now + 1.0,
			"half": half, "done": false,
			"tick": func(s: WorldSim, x: Dictionary) -> void:
				var c: Actor = s.get_actor(int(x.caster))
				if c == null or not c.alive or s.now >= float(x.until):
					x.done = true
					return
				if s.now < float(x.next):
					return
				x.next = float(x.next) + 1.0
				var h := float(x.half)
				var inside := func(u: Actor) -> bool:
					var d: Vector2 = (u.move.pos - c.move.pos).abs()
					return d.x <= h and d.y <= h
				for a in _allies(s, c):
					if inside.call(a):
						WaterHostRules.apply_hit(s, c, hit_of(&"W17"), a, Vector2.ZERO)
				for u in _enemies(s, c):
					if inside.call(u):
						s.water.wet_unit(s, u)
				var ct := MoveState.tile_of(c.move.pos)
				var r := ceili(h - 0.5)
				for dx in range(-r, r + 1):
					for dy in range(-r, r + 1):
						s.wet.wet_tile(s.grid, s.zone, ct + Vector2i(dx, dy), s.now + WaterHostRules.wet_seconds())})


# --- Ice ----------------------------------------------------------------------
# Ice abilities freeze Wet enemies (the shared Frozen state) and slow dry ones; their water
# comes from the nearest wet tile on the line to where they act (it dries), else the pouch
# (e.src_ice: the look starts there).

const CHILL_SECONDS := {&"W30": 0.5, &"W31": 2.0, &"W25": 1.0, &"W26": 2.0, &"W09": 3.0}


static func _chill(sim: WorldSim, caster: Actor, u: Actor, seconds: float) -> void:
	if u == null or not u.alive or WaterHostRules.is_frozen(sim, u):
		return
	var dur := seconds * (WaterHostRules.MOON_FREEZE if caster is Hero and (caster as Hero).passive == &"W21" else 1.0)
	if u.buffs.remaining(&"water_frost_slow", sim.now) < dur:
		u.buffs.apply(WaterHostRules.buff("water_frost_slow"), sim.now, 0.0, caster.id, {"duration": dur})


## Freezes `u` if it is Wet, else slows it.
static func _ice_hit(sim: WorldSim, caster: Actor, u: Actor, id: StringName) -> void:
	if WaterHostRules.is_wet(sim, u):
		sim.water.freeze_unit(sim, caster, u)
	else:
		_chill(sim, caster, u, float(CHILL_SECONDS.get(id, 1.0)))


static func _ice_src(sim: WorldSim, caster: Actor, to: Vector2, e: Dictionary) -> void:
	var src := WaterHostRules.take_ice_source(sim, caster.move.pos, to)
	e["src_ice"] = src.kind
	if src.has("tile"):
		e["src_tile"] = src.tile


static func _in_cone(caster: Actor, u: Actor, dir: Vector2, reach: float, angle_deg: float) -> bool:
	var d := u.move.pos - caster.move.pos
	if d.length() > reach + u.move.radius:
		return false
	return d.length() < 0.05 or absf(wrapf(d.angle() - dir.angle(), -PI, PI)) <= deg_to_rad(angle_deg) * 0.5 + 0.05


## Ice Punch: the ice forms on the fist (`form` frames), the punch lands `punch` frames later
## on the enemies in the cone; a frozen one shatters (any hit does), the others are chilled.
static func _ice_punch(sim: WorldSim, caster: Actor, to: Vector2, e: Dictionary) -> void:
	var m := _m(e)
	var dir := _dir(caster, to)
	_ice_src(sim, caster, caster.move.pos + dir * WaterHostRules.px(WaterLook.v(&"W30", "reach", m)), e)
	var at := sim.now + WaterHostRules.frames(roundf(WaterLook.v(&"W30", "form", m)) + roundf(WaterLook.v(&"W30", "punch", m)))
	sim.water.later(at, func(s: WorldSim) -> void:
		if not caster.alive:
			return
		for u in _enemies(s, caster):
			if _in_cone(caster, u, dir, WaterLook.hit(&"W30", "len"), WaterLook.hit(&"W30", "arc")):
				var was_frozen := WaterHostRules.is_frozen(s, u)
				WaterHostRules.apply_hit(s, caster, hit_of(&"W30"), u, dir)
				if not was_frozen:
					_chill(s, caster, u, CHILL_SECONDS[&"W30"]))


## Freeze: a Wet enemy freezes 2 frames after the cast. A dry one is first wetted by a thin
## run of water from the ice source (`wetRun` frames, the bench's wetFirst), then frozen.
static func _freeze(sim: WorldSim, caster: Actor, target: Actor, to: Vector2, e: Dictionary) -> void:
	if target == null or not target.alive:
		return
	var m := _m(e)
	var wet := WaterHostRules.is_wet(sim, target)
	e["wet_first"] = not wet and not WaterHostRules.is_frozen(sim, target)
	var delay := WaterHostRules.frames(2.0)
	if e.wet_first:
		_ice_src(sim, caster, target.move.pos, e)
		delay += WaterHostRules.frames(roundf(WaterLook.v(&"W31", "wetRun", m)))
	sim.water.later(sim.now + delay, func(s: WorldSim) -> void:
		if not target.alive:
			return
		if e.wet_first:
			s.water.wet_unit(s, target)
		_ice_hit(s, caster, target, &"W31"))


## Frost Breath: the held channel's ticks do the damage (and chill); an enemy kept Wet in the
## cone for `inCone` s freezes; when the channel ends, the tiles it frosted turn wet.
static func _frost_breath(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	sim.water.entities.append({"kind": "breath", "caster": caster.id, "t0": sim.now, "in": {}, "done": false, "aim": e.get("to", caster.move.pos),
			"tick": func(s: WorldSim, x: Dictionary) -> void:
				var c: Actor = s.get_actor(int(x.caster))
				var on: bool = c != null and c.alive and not c.casting.is_empty() and c.casting.ability.id == &"W32"
				if on and c.casting.get("aim") is Vector2:
					x.aim = c.casting.aim
				var dir: Vector2 = ((x.aim as Vector2) - c.move.pos).normalized() if c != null and ((x.aim as Vector2) - c.move.pos).length() > 0.01 else Vector2.RIGHT
				if not on:
					x.done = true
					if c != null:
						# The frosted ground: the tiles of the cone turn wet.
						var L := WaterLook.hit(&"W32", "len")
						var d := 0.5
						while d <= L:
							var half := tan(deg_to_rad(WaterLook.hit(&"W32", "arc")) * 0.5) * d
							var l := -half
							while l <= half:
								s.wet.wet_tile(s.grid, s.zone, MoveState.tile_of(c.move.pos + dir * d + dir.orthogonal() * l), s.now + WaterHostRules.wet_seconds())
								l += 0.5
							d += 0.5
					return
				var need := WaterLook.hit(&"W32", "inCone")
				for u in _enemies(s, c):
					if _in_cone(c, u, dir, WaterLook.hit(&"W32", "len"), WaterLook.hit(&"W32", "arc")):
						_chill(s, c, u, 0.7)
						x.in[u.id] = float(x.in.get(u.id, 0.0)) + s.rules.tick_seconds
						if float(x.in[u.id]) >= need and WaterHostRules.is_wet(s, u):
							s.water.freeze_unit(s, c, u)
					else:
						x.in.erase(u.id)})


## Ice Slide: skates `len` tiles along the aim over `dur` s (easing out), through units,
## leaving an ice trail; Wet enemies crossed freeze, dry ones are chilled.
static func _ice_slide(sim: WorldSim, caster: Actor, to: Vector2, e: Dictionary) -> void:
	var m := _m(e)
	var dir := _dir(caster, to)
	sim.water.entities.append({"kind": "slide", "caster": caster.id, "t0": sim.now, "dur": maxf(0.05, WaterLook.v(&"W25", "dur", m)),
			"len": WaterLook.hit(&"W25", "len", m), "dir": dir, "gone": 0.0, "done": false, "hits": {},
			"tick": func(s: WorldSim, x: Dictionary) -> void:
				var c: Actor = s.get_actor(int(x.caster))
				if c == null or not c.alive:
					x.done = true
					return
				var t := minf(1.0, (s.now - float(x.t0)) / float(x.dur))
				var want := (1.0 - pow(1.0 - t, 2.0)) * float(x.len)
				var stepd := want - float(x.gone)
				if stepd > 0.0:
					var r := Hitbox.slide(s.ctx, c, x.dir, stepd, 0.0, true)
					x.gone = float(x.gone) + stepd
					if (r.end as Vector2).distance_to(r.from) < stepd - 0.02:
						x.gone = float(x.len)
				for u in _enemies(s, c):
					if not x.hits.has(u.id) and u.move.pos.distance_to(c.move.pos) < WaterLook.hit(&"W25", "w") * 0.5 + WaterHostRules.px(6.0) + u.move.radius:
						x.hits[u.id] = true
						_ice_hit(s, c, u, &"W25")
				if t >= 1.0 or float(x.gone) >= float(x.len):
					x.done = true})


## Frost Ring: the hoop spreads out to r tiles (`out` frames), then frost bursts: damage and
## chill to the enemies inside, Wet ones freeze, wet tiles inside freeze; as the frost fades
## the ground inside turns wet.
static func _frost_ring(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	var m := _m(e)
	var r := WaterLook.hit(&"W26", "r", m)
	var t1 := sim.now + WaterHostRules.frames(roundf(WaterLook.v(&"W26", "out", m)) + 2.0)
	var hold := WaterLook.v(&"W26", "hold", m)
	sim.water.later(t1, func(s: WorldSim) -> void:
		if not caster.alive:
			return
		var c := caster.move.pos
		for u in _enemies(s, caster):
			if u.move.pos.distance_to(c) <= r + u.move.radius:
				var was_frozen := WaterHostRules.is_frozen(s, u)
				WaterHostRules.apply_hit(s, caster, hit_of(&"W26"), u, (u.move.pos - c).normalized())
				if not was_frozen:
					_ice_hit(s, caster, u, &"W26")
		_tiles_in_circle(s, c, r + WaterHostRules.px(10.0), func(t: Vector2i) -> void: s.wet.freeze_wet(t, s.now, c))
		var wet_at := s.now + (hold + 0.5) * 0.65
		s.water.later(wet_at, func(s2: WorldSim) -> void:
			_tiles_in_circle(s2, c, r + WaterHostRules.px(4.0), func(t: Vector2i) -> void:
				if not s2.wet.is_frozen(t):
					s2.wet.wet_tile(s2.grid, s2.zone, t, s2.now + WaterHostRules.wet_seconds()))))


static func _tiles_in_circle(sim: WorldSim, c: Vector2, r: float, fn: Callable) -> void:
	var ct := MoveState.tile_of(c)
	var n := ceili(r) + 1
	for dx in range(-n, n + 1):
		for dy in range(-n, n + 1):
			var t := ct + Vector2i(dx, dy)
			if sim.grid.in_bounds(t) and Vector2(t).distance_to(c) <= r:
				fn.call(t)


## Frost Spikes: a blob of water arcs to the 3 x 3 tiles at the aim (`arc` frames), then
## spikes erupt: damage and chill, Wet enemies freeze, wet tiles freeze; the spikes stay
## `stay` s; the ground turns wet as the frost fades. No pillar (the bench's choice).
static func _frost_spikes(sim: WorldSim, caster: Actor, to: Vector2, e: Dictionary) -> void:
	var m := _m(e)
	var rng := WaterLook.hit(&"W09", "range", m)
	var d := to - caster.move.pos
	var aim := caster.move.pos + (d.limit_length(rng))
	var ct := MoveState.tile_of(aim)
	var hh := roundi(WaterLook.hit(&"W09", "zone", m)) >> 1
	var tiles: Array[Vector2i] = []
	for i in range(-hh, hh + 1):
		for j in range(-hh, hh + 1):
			var t := ct + Vector2i(i, j)
			if sim.grid.in_bounds(t) and sim.grid.has_tile(t):
				tiles.append(t)
	e["center"] = ct
	_ice_src(sim, caster, Vector2(ct), e)
	var t1 := sim.now + WaterHostRules.frames(roundf(WaterLook.v(&"W09", "arc", m)))
	var stay := WaterLook.v(&"W09", "stay", m)
	sim.water.later(t1, func(s: WorldSim) -> void:
		for u in _enemies(s, caster):
			if tiles.has(MoveState.tile_of(u.move.pos)):
				var was_frozen := WaterHostRules.is_frozen(s, u)
				WaterHostRules.apply_hit(s, caster, hit_of(&"W09"), u, Vector2.ZERO)
				if not was_frozen:
					_ice_hit(s, caster, u, &"W09")
		for t in tiles:
			s.wet.freeze_wet(t, s.now, Vector2(ct))
		s.water.later(s.now + (stay + 1.5) * 0.65, func(s2: WorldSim) -> void:
			for t in tiles:
				if not s2.wet.is_frozen(t) and not s2.grid.is_water(t):
					s2.wet.wet_tile(s2.grid, s2.zone, t, s2.now + WaterHostRules.wet_seconds())))


# --- Tidal Resurgence (W23, Moon) -----------------------------------------------
# A wave runs from the caster to each fallen ally within r tiles (Water Pulse's wave, the
# bench's W23 values); one that a tall block stops bursts there and doesn't reach its ally.
# A wave that arrives wraps the ally in a vortex of water that revives it at the bench's
# moment (TIDE_V 15: 30 frames to close, the hold, then 45% of the 24-frame end).

static func _tidal(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	var m := _m(e)
	var r := WaterLook.hit(&"W23", "r", m)
	var got := []
	var hold := maxf(roundf(WaterLook.v(&"W23", "colT", m) * WaterLook.FPS), 26.0)
	var revive_after := WaterHostRules.frames(30.0 + hold + 0.45 * 24.0)
	for a in sim.ctx.actors.values():
		if not (a is Hero) or a.alive or a == caster or caster.is_hostile_to(a):
			continue
		var d: float = a.move.pos.distance_to(caster.move.pos)
		if d > r or d < 0.05:
			continue
		var dir: Vector2 = (a.move.pos - caster.move.pos) / d
		var ally: Actor = a
		var wv := sim.water.add_wave(sim, caster, {
			"ability": &"W23", "from": caster.move.pos, "dir": dir,
			"speed": WaterLook.v(&"W23", "speed", m) * WaterLook.FPS / WaterLook.TILE_PX,
			"len": maxf(0.1, d - WaterHostRules.px(6.0)), "w": WaterHostRules.px(WaterLook.v(&"W23", "ww", m)),
			"start": WaterHostRules.px(WaterLook.v(&"W23", "start", m)),
			"delay": WaterHostRules.frames(roundf(WaterLook.v(&"W23", "feedT", m)) + roundf(WaterLook.v(&"W23", "rise", m))),
			"back": WaterHostRules.px(WaterLook.v(&"W23", "back", m) + 12.0),
			"bow": WaterHostRules.px(WaterLook.v(&"W23", "bow", m)),
			"hit": null, "wet_units": false,
			"on_end": func(s: WorldSim, w: Dictionary) -> void:
				if w.blocked:
					return
				s.emit({"type": "water_state", "state": "tide_wrap", "source": caster.id, "target": ally.id, "at": s.now})
				s.water.later(s.now + revive_after, func(s2: WorldSim) -> void:
					if not ally.alive and caster != null:
						WaterHostRules.apply_hit(s2, caster, hit_of(&"W23"), ally, Vector2.ZERO)
						for t in _tiles_round(s2, ally.move.pos, 1):
							s2.wet.wet_tile(s2.grid, s2.zone, t, s2.now + WaterHostRules.wet_seconds())),
		})
		got.append([ally.id, wv.stop, wv.blocked])
	e["allies"] = got


static func _tiles_round(sim: WorldSim, p: Vector2, n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c := MoveState.tile_of(p)
	for dx in range(-n, n + 1):
		for dy in range(-n, n + 1):
			if sim.grid.in_bounds(c + Vector2i(dx, dy)):
				out.append(c + Vector2i(dx, dy))
	return out


# --- Life Extraction (W29, Blood) ------------------------------------------------
# Every enemy within r tiles is drained over dur s (6 ticks): 30% of its max health in all,
# 25% more when Wet; elites and dungeon bosses 5%. The caster's pouch fills up meanwhile. No
# heal (the user's answer).

const EXTRACT_SHARE := 0.3
const EXTRACT_ELITE := 0.05
const EXTRACT_WET := 1.25


static func _extraction(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	var m := _m(e)
	var r := WaterLook.hit(&"W29", "r", m)
	var dur := WaterLook.v(&"W29", "dur", m)
	var ids := []
	for u in _enemies(sim, caster):
		if u.move.pos.distance_to(caster.move.pos) <= r + u.move.radius:
			ids.append(u.id)
	e["enemies"] = ids
	caster.buffs.apply(WaterHostRules.buff("water_extraction"), sim.now, 0.0, caster.id, {"duration": dur})
	var n := 6
	for k in n:
		sim.water.later(sim.now + dur * (k + 1) / n, func(s: WorldSim) -> void:
			if caster == null or not caster.alive:
				return
			for id in ids:
				var u: Actor = s.get_actor(int(id))
				if u == null or not u.alive:
					continue
				var elite: bool = u is Enemy and ((u as Enemy).def.elite or (u as Enemy).def.dungeon_boss)
				var share := (EXTRACT_ELITE if elite else EXTRACT_SHARE) * (EXTRACT_WET if WaterHostRules.is_wet(s, u) else 1.0)
				var events: Array[Dictionary] = []
				AbilityResolver.deal_damage(s.ctx, caster, u, &"W29", u.current_stats(s.now).hp * share / n, false, events)
				s._emit_resolved(events)
			if caster is Hero and (caster as Hero).has_water_pouch():
				var h := caster as Hero
				var cap: int = s.rules.water_pouch_capacity
				h.water = mini(cap, h.water + int(ceil(float(cap) / n))))


# --- Ice Prison (W13) ------------------------------------------------------------
# The hoop rises and spreads (`up` frames), then every enemy within r tiles freezes for dur s,
# Wet or not (a frozen one is frozen afresh); wet tiles inside freeze; as the frost fades the
# ground turns wet. Its +25% damage taken is dropped (the shared Frozen state).

static func _ice_prison(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	var m := _m(e)
	var r := WaterLook.hit(&"W13", "r", m)
	var dur := WaterLook.hit(&"W13", "dur", m)
	var t1 := sim.now + WaterHostRules.frames(roundf(WaterLook.v(&"W13", "up", m)) + 4.0)
	sim.water.later(t1, func(s: WorldSim) -> void:
		if not caster.alive:
			return
		var c := caster.move.pos
		for u in _enemies(s, caster):
			if u.move.pos.distance_to(c) <= r + u.move.radius:
				WaterHostRules.apply_hit(s, caster, hit_of(&"W13"), u, Vector2.ZERO)
				u.buffs.remove(&"water_frozen")
				u.buffs.remove(&"water_freeze_lockout")
				s.water.freeze_unit(s, caster, u, false, dur)
		_tiles_in_circle(s, c, r + WaterHostRules.px(10.0), func(t: Vector2i) -> void: s.wet.freeze_wet(t, s.now, c))
		s.water.later(s.now + 150.0 / WaterLook.FPS * 0.65, func(s2: WorldSim) -> void:
			_tiles_in_circle(s2, c, r + WaterHostRules.px(4.0), func(t: Vector2i) -> void:
				if not s2.wet.is_frozen(t) and not s2.grid.is_water(t):
					s2.wet.wet_tile(s2.grid, s2.zone, t, s2.now + WaterHostRules.wet_seconds()))))


# --- Ice Skating (W33) -----------------------------------------------------------
# A toggle (its buff: 20% faster, gliding over water); while it lasts the pouch pays 1 water a
# second; out of water it ends. The water it crosses is drawn frozen (look only).

const SKATE_WATER_PER_SECOND := 1.0


static func _skating(sim: WorldSim, caster: Actor, e: Dictionary) -> void:
	if not caster.buffs.has(&"ice_skating", sim.now):
		return
	for x in sim.water.entities:
		if x.kind == "skate" and int(x.caster) == caster.id and not x.done:
			return
	sim.water.entities.append({"kind": "skate", "caster": caster.id, "next": sim.now + 1.0, "done": false,
			"tick": func(s: WorldSim, x: Dictionary) -> void:
				var c: Actor = s.get_actor(int(x.caster))
				if c == null or not c.alive or not c.buffs.has(&"ice_skating", s.now):
					x.done = true
					return
				if s.now >= float(x.next):
					x.next = float(x.next) + 1.0 / SKATE_WATER_PER_SECOND
					if c is Hero and not take_water(s, c, 1):
						c.buffs.remove(&"ice_skating")
						x.done = true})
