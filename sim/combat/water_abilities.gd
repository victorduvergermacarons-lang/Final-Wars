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
const PORTED := [&"W06", &"W20", &"W11", &"W27", &"W28", &"W19", &"W17"]

## Abilities whose gameplay the water rules run.
const BY_RULES := [&"W06", &"W20", &"W17", &"W19", &"W28", &"W29", &"W31", &"W27"]

static var _hits := {} ## id -> AbilityDef (the hit copy)


## At load (ContentDB): the hit copies, and the casts emptied.
static func prepare(abilities: Dictionary) -> void:
	_bench_hitboxes(abilities)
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
			_hits[id] = hit
		ab.effects = []
		ab.gameplay_by_rules = true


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
