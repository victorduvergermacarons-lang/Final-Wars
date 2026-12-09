class_name AirHostRules
extends RefCounted
## The air's gameplay where the bench decides from its fields (air physics phase 2; the host
## decides, from the abilities' areas and the units, never from where the wind is drawn).
## Rules (docs/AIR_PHYSICS_PLAN.md, approved 2026-11-30):
## - Stagger: a Push whose area crosses the line of an enemy's flame channel (Fire Stream,
##   breath...) while that enemy is within STAGGER_TILES of the push's caster: he is
##   interrupted and staggered (air_staggered: silenced, rule `stagger` seconds). Bosses are
##   only interrupted.
## - Mist heal: a Push or Spin whose area (grown half a tile) reaches an ally holding his
##   Water stance: healed by 0.25 x the air ability's tier-default heal, once per ally per
##   cast: the caster and that waterbender (Push), or every ally within 2 tiles of the
##   waterbender (Spin). Starve never heals.
## - Water ripped: a Spin whose area reaches an enemy holding a Water stance: his stance
##   water goes back to the pouch, he leaves the stance and can't take a Water stance for
##   `rip_t` seconds (water_ripped).
## - Water cut: a Cut reaching an enemy holding a Water stance: his stance water drops (to
##   the pouch), he leaves the stance.
## - Water pinned (Pressure Lock): any waterbender inside, ally or enemy, whose Water Mastery
##   is below the caster's Air Mastery loses his stance water the same way.

const STAGGER_TILES := 3.5
## A boss's flame breath met by a Push during its wind-up (2026-12-06, user): it still goes
## off, but blown back: its cone this much shorter and narrower.
const DEFLECT_REACH := 0.45
const DEFLECT_ANGLE := 0.6
const MIST_HEAL_SHARE := 0.25
const SPIN_HEAL_TILES := 2.0
const CELLS := 16.0

## Each ability's verbs (air-physics-abilities.md, "Per ability"); the first is its group.
const VERBS := {
	&"A01": ["Push"], &"A02": ["Push"], &"A25": ["Push"], &"A03": ["Push"], &"A22": ["Cut"], &"A04": ["Spin", "Lift"],
	&"A07": ["Starve"], &"A09": ["Spin", "Push"], &"A17": ["Push"], &"A05": ["Push"], &"A11": ["Spin"],
	&"A14": ["Push"], &"A06": ["Spin"], &"A16": ["Lift"], &"A12": ["Starve"], &"A19": ["Lift", "Push"],
	&"A10": ["Spin", "Lift"], &"A13": ["Spin", "Push"], &"A18": ["Starve"], &"A20": ["Push"], &"A15": ["Spin"],
	&"A21": ["Spin", "Lift"],
}


static func verbs(id: StringName) -> Array:
	return VERBS.get(id, [])


## The area an ability's air covers when cast from `from` toward `to` (world tiles) at this
## Air Mastery: {"kind": "cone", "origin", "dir", "reach", "angle"} (reach in tiles, angle the
## full width in degrees), {"kind": "circle", "c", "r"}, or {} when it covers nothing.
static func area(id: StringName, mastery: float, from: Vector2, to: Vector2) -> Dictionary:
	var P := AirSettings.settings(id, mastery)
	if P.is_empty():
		return {}
	var d := to - from
	var dir := d.normalized() if d.length() > 0.001 else Vector2.RIGHT
	match id:
		&"A01":
			return {"kind": "cone", "origin": from, "dir": dir, "reach": P.range / CELLS, "angle": P.arc}
		&"A02", &"A25":
			return {"kind": "cone", "origin": from, "dir": dir, "reach": P.range / CELLS, "angle": P.cone + 10.0}
		&"A05":
			return {"kind": "cone", "origin": from, "dir": dir, "reach": P.range / CELLS, "angle": P.arc}
		&"A06":
			return {"kind": "circle", "c": to, "r": P.rc * 5.0 / CELLS}
	if P.has("range") and P.has("width"):
		return {"kind": "cone", "origin": from, "dir": dir, "reach": P.range / CELLS, "angle": P.width}
	if P.has("R"):
		return {"kind": "circle", "c": to, "r": P.R / CELLS}
	if P.has("rv"):
		return {"kind": "circle", "c": to, "r": P.rv / CELLS}
	if P.has("rc"):
		return {"kind": "circle", "c": to, "r": P.rc * 2.5 / CELLS}
	return {}


## Whether a body (centre, radius in tiles) is in an area, grown by `grow` tiles.
static func covers(a: Dictionary, c: Vector2, r: float, grow := 0.0) -> bool:
	if a.is_empty():
		return false
	if a.kind == "cone":
		return Hitbox.in_cone(a.origin, a.dir, float(a.reach) + grow, float(a.angle), c, r + grow)
	return Hitbox.in_circle(a.c, float(a.r) + grow, c, r)


## Whether a segment crosses an area (sampled every quarter tile).
static func crosses(a: Dictionary, p: Vector2, q: Vector2) -> bool:
	var n := maxi(1, int(p.distance_to(q) / 0.25))
	for i in n + 1:
		if covers(a, p.lerp(q, float(i) / float(n)), 0.0):
			return true
	return false


## Whether an actor is channelling flame (a Fire ability, or a creature's flame breath) and
## where its flame goes: [true, from, to] or [false].
static func flame_line(a: Actor) -> Array:
	var c: Dictionary = a.casting
	if c.is_empty() or c.get("ability") == null:
		return [false]
	var ab: AbilityDef = c.ability
	if not (ab.tree == "Fire" or ab.flame_effect):
		return [false]
	var to: Vector2 = c.aim if c.get("aim") is Vector2 else a.move.pos + a.facing_vector() * 5.0
	return [true, a.move.pos, to]


## Runs the rules for an Air ability that just went off. `heal_amount` the mist's heal.
static func on_cast(sim: WorldSim, caster: Actor, ability: AbilityDef, to: Vector2, mastery: float, target: Actor = null) -> void:
	var vb := verbs(ability.id)
	if vb.is_empty():
		return
	_start(sim, caster, ability, to, mastery, target)
	_movement(sim, caster, ability, mastery)
	var ar := area(ability.id, mastery, caster.move.pos, to)
	if ar.is_empty():
		return
	var rules: AirRulesDef = load("res://content/rules/air_rules.tres")
	var units: Array = sim.ctx.actors.values()
	if "Push" in vb:
		for e: Actor in units:
			if not e.alive or not e.is_hostile_to(caster):
				continue
			var fl := flame_line(e)
			if not bool(fl[0]) or e.move.pos.distance_to(caster.move.pos) > STAGGER_TILES:
				continue
			if crosses(ar, fl[1], fl[2]):
				stagger(sim, e, caster, rules)
	if "Push" in vb or "Spin" in vb:
		_mist_heal(sim, caster, ability, ar, "Push" in vb and not "Spin" in vb, units)
	if "Spin" in vb:
		for e in units:
			if e is Hero and e.alive and e.is_hostile_to(caster) and (e as Hero).rope and covers(ar, e.move.pos, e.move.radius):
				drop_water(sim, e as Hero, "ripped", rules.rip_t)
	if "Cut" in vb:
		for e in units:
			if e is Hero and e.alive and e.is_hostile_to(caster) and (e as Hero).rope and covers(ar, e.move.pos, e.move.radius):
				drop_water(sim, e as Hero, "cut", 0.0)
	if ability.id == &"A18" and caster is Hero:
		var air_m := Mastery.total(caster as Hero, "Air", sim.now)
		for e in units:
			if e is Hero and e.alive and (e as Hero).rope and covers(ar, e.move.pos, e.move.radius) \
					and Mastery.total(e as Hero, "Water", sim.now) < air_m:
				drop_water(sim, e as Hero, "pinned", 0.0)


## The areas that live on, and the abilities whose gameplay the engine's effects don't cover.
static func _start(sim: WorldSim, caster: Actor, ability: AbilityDef, to: Vector2, mastery: float, target: Actor) -> void:
	var ang := (to - caster.move.pos).angle() if to.distance_to(caster.move.pos) > 0.01 else caster.facing_vector().angle()
	match ability.id:
		&"A10":
			# Sent straight ahead from the hero, no target (2026-12-01, user).
			# As far as it was held (2026-12-06): 4 tiles at the shortest hold, its whole path held 3 s more.
			var t := sim.air.add_tornado(sim, caster, caster.move.pos + Vector2(cos(ang), sin(ang)) * 1.0, ang, mastery, true)
			var size := float(sim._cast_sizes.get(caster.id, 1.0))
			if size < 1.0:
				t.until = float(t.start) + AirEntities.tornado_seconds(size)
		&"A15":
			var eye: bool = caster is Hero and (caster as Hero).mastered.has(&"A21")
			sim.air.add_hurricane(sim, caster, caster.move.pos, mastery, eye) # on the hero, following him (2026-12-01)
		&"A17":
			sim.air.add_storm_front(sim, caster, ang, mastery)
		&"A18":
			sim.air.add_pressure_lock(sim, caster, to, mastery) # at the aimed point, as the bench
		&"A16": # Updraft: the target and anyone beside him in the column, 2 s, then the slam
			var P := AirSettings.settings(&"A16", mastery)
			var c: Vector2 = target.move.pos if target != null else to
			for a in sim.ctx.actors.values():
				if a.alive and a.is_hostile_to(caster) and not (a is Npc) \
						and (a == target or a.move.pos.distance_to(c) <= float(P.rc) * 1.5 / CELLS + a.move.radius):
					if AirEntities.too_big(a):
						sim.air.stun_big(sim, caster, a, 1.0) # a boss stays down: stunned half as long (2026-12-06)
					else:
						sim.air.lift(sim, caster, a, 2.0)
		&"A11": # Air Sphere: on the unit targeted, else the one nearest the aim, else yourself
			var u: Actor = target
			if u == null:
				var bd := to.distance_to(caster.move.pos)
				u = caster
				for a in sim.ctx.actors.values():
					if a.alive and not (a is Npc) and a.move.pos.distance_to(to) < bd:
						bd = a.move.pos.distance_to(to)
						u = a
			var P := AirSettings.settings(&"A11", mastery)
			var b: BuffDef = load("res://content/buffs/air_sphere.tres")
			u.buffs.apply(b, sim.now, 0.0, caster.id, {"duration": 4.0, "data": {"R": float(P.R), "foe": u.is_hostile_to(caster), "caster": caster.id}})
			sim.emit({"type": "air_sphere", "source": caster.id, "target": u.id, "foe": u.is_hostile_to(caster)})
		&"A06": # Vortex: enemies within its circle pulled a tile toward its centre, three times
			sim.air.vortex_pull(sim, caster, to)
			sim.air.add_vortex(sim, caster, to, ability)
		&"A14": # Wind Walk: the landing bursts (enemies beside the landing point)
			var hit: AbilityDef = load("res://content/abilities/air_windwalk_burst.tres")
			for a in sim.ctx.actors.values():
				if a.alive and a.is_hostile_to(caster) and not (a is Npc) and a.move.pos.distance_to(to) <= 1.0 + a.move.radius:
					var events: Array[Dictionary] = []
					AbilityResolver.apply_effects(sim.ctx, caster, hit, a, events)
					sim._emit_resolved(events)


## The movement abilities: Air Step (glide 10 s), Weightless (the caster and allies within
## 4 tiles glide 20 s, with the caster's settings), Air Scooter (12 s ride), Sky Dancer
## (10 s flight). Each moves the hero through AirMove with the settings at the caster's Air
## Mastery.
const MOVE_KINDS := {&"A20": "glide", &"A19": "sky"} # Air Step a dash, Air Scooter a toggled ride under its buff (2026-12-01)
const WEIGHTLESS_TILES := 4.0


static func _movement(sim: WorldSim, caster: Actor, ability: AbilityDef, mastery: float) -> void:
	if not MOVE_KINDS.has(ability.id):
		return
	var P := AirSettings.settings(ability.id, mastery)
	var am := {"kind": MOVE_KINDS[ability.id], "P": P, "at": sim.now, "until": sim.now + float(P.dur), "ability": String(ability.id)}
	var who: Array = [caster]
	if ability.id == &"A20":
		for u in sim.ctx.actors.values():
			if u is Hero and u != caster and u.alive and not u.is_hostile_to(caster) \
					and u.move.pos.distance_to(caster.move.pos) <= WEIGHTLESS_TILES:
				who.append(u)
	for h in who:
		if h is Hero:
			(h as Hero).air_move = am.duplicate(true)


## Interrupted and staggered by his own turned flame (bosses: interrupted only).
static func stagger(sim: WorldSim, e: Actor, by: Actor, rules: AirRulesDef) -> void:
	var boss: bool = e is Enemy and ((e as Enemy).def.elite or (e as Enemy).def.dungeon_boss)
	if boss and (bool(e.casting.get("deflected", false)) or deflect(sim, e, by)):
		return
	sim.cancel_cast(e, "staggered")
	if not boss:
		var b: BuffDef = load("res://content/buffs/air_staggered.tres")
		e.buffs.apply(b, sim.now, 0.0, by.id, {"duration": rules.stagger})
	sim.emit({"type": "air_stagger", "source": by.id, "target": e.id, "seconds": 0.0 if boss else rules.stagger})


## A boss winding up a flame breath (a cone) is not interrupted by the push: the air blows
## its fire back (2026-12-06, user), so the breath goes off with a cone DEFLECT_REACH as
## long and DEFLECT_ANGLE as wide (and its burning ground with it). False when the cast
## isn't such a breath (or was already blown back).
static func deflect(sim: WorldSim, e: Actor, by: Actor) -> bool:
	var c: Dictionary = e.casting
	if c.is_empty() or c.get("kind", "") != "windup" or c.has("deflected"):
		return false
	var ab: AbilityDef = c.ability
	if not ab.flame_effect or not ab.uses_hitbox() or ab.hitbox.shape != HitboxDef.Shape.CONE:
		return false
	var d: AbilityDef = ab.duplicate()
	d.hitbox = ab.hitbox.duplicate()
	d.hitbox.reach *= DEFLECT_REACH
	d.hitbox.angle *= DEFLECT_ANGLE
	c.ability = d
	c.deflected = true
	sim.emit({"type": "air_deflect", "source": by.id, "target": e.id, "ability": ab.id, "reach": d.hitbox.reach})
	return true


## The other side's (or a pinned) waterbender loses the water in his stance: back to the
## pouch, out of the stance; `seconds` > 0 keeps him out of Water stances that long.
static func drop_water(sim: WorldSim, h: Hero, why: String, seconds: float) -> void:
	# Only what came out of the pouch goes back in (PT-22: river water goes back to the river).
	var back := h.stance_water - mini(h.stance_water, h.stance_river)
	h.water = mini(h.water + back, sim.rules.water_pouch_capacity) if h.has_water_pouch() else h.water
	h.stance_water = 0
	h.stance_river = 0
	sim.set_stance(h, "", 0, why)
	if seconds > 0.0:
		var b: BuffDef = load("res://content/buffs/water_ripped.tres")
		h.buffs.apply(b, sim.now, 0.0, -1, {"duration": seconds})
	sim.emit({"type": "water_dropped", "target": h.id, "why": why})


static func _mist_heal(sim: WorldSim, caster: Actor, ability: AbilityDef, ar: Dictionary, push: bool, units: Array) -> void:
	var tier := clampi(ability.tier, 1, 5)
	var amount := MIST_HEAL_SHARE * float(sim.rules.tier_heal_base[tier - 1])
	var healed := {}
	for w in units:
		if not (w is Hero) or not w.alive or w.is_hostile_to(caster) or not (w as Hero).rope:
			continue
		if not covers(ar, w.move.pos, w.move.radius, 0.5):
			continue
		var who: Array = [caster, w] if push else []
		if not push:
			for u in units:
				if u.alive and not u.is_hostile_to(caster) and u.move.pos.distance_to(w.move.pos) <= SPIN_HEAL_TILES:
					who.append(u)
		for u: Actor in who:
			if healed.has(u.id) or not u.alive:
				continue
			healed[u.id] = true
			var max_hp := u.current_stats(sim.now).hp
			var got := clampf(roundf(amount), 0.0, maxf(max_hp - u.hp, 0.0))
			u.hp += got
			sim.emit({"type": "heal", "source": caster.id, "target": u.id, "ability": ability.id, "amount": got, "crit": false, "mist": true})
