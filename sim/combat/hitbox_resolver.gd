class_name HitboxResolver
extends RefCounted
## Casting an ability that has a hitbox (AbilityDef.hitbox): what it hits in
## continuous space. CastResolver hands over here; costs, cast bars, timing bars,
## cooldowns, crits and threat work as before. The aim is a point in tile units
## (the mouse); the direction is from the caster toward it, at any angle.
##
## - TARGETED: the chosen unit, within reach edge to edge and in line of sight.
## - CONE / RECT: at once, every unit the shape touches that the caster can see
##   (a non-piercing RECT: only the nearest).
## - CIRCLE: at the aim point, pulled back to reach; after its telegraph if any.
## - PROJECTILE: flies at its speed, stopped by terrain; the first unit, or all
##   it passes if it pierces.
## - LOB: lands on the aim point after arc_seconds (over obstacles), a circle.
## - SELF_CIRCLE: around the caster.
## - DASH / LEAP / BLINK: the caster moves (its DASH_TO / LEAP / BLINK effects),
##   then hits what the dash swept, or a circle where it landed.
## - TILES: the tile under the aim (terrain, ground zones), as before.


## How far a shape reaches: its hitbox's reach, or for a line that grows with Mastery
## (Fire Stream, AbilityDef.reach_by_mastery) the flame's reach at the caster's Mastery.
static func reach_of(ctx: CombatContext, caster: Actor, ability: AbilityDef) -> float:
	var r := ability.reach_by_mastery
	if r == Vector2.ZERO or not (caster is Hero):
		return ability.hitbox.reach
	var g := FireLookDef.growth(Mastery.total(caster, ability.tree, ctx.now))
	return r.x + (r.y - r.x) * g


## Why the cast can't go off (Result), checked before paying.
static func validate(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor, aim: Variant) -> AbilityResolver.Result:
	var hb := ability.hitbox
	match hb.shape:
		HitboxDef.Shape.TARGETED:
			if ability.target == AbilityDef.TargetType.SELF:
				target = caster
			if not AbilityResolver._is_valid_target(caster, ability, target):
				return AbilityResolver.Result.INVALID_TARGET
			if target != caster:
				var g := Hitbox.gap(caster, target)
				if g > hb.reach + 0.001 or g < hb.min_reach - 0.001:
					return AbilityResolver.Result.OUT_OF_RANGE
				if ability.requires_line_of_sight and g > 0.5 \
						and not Hitbox.has_los(ctx.grid, caster.move.pos, target.move.pos, ctx.rules.los_height_tolerance):
					return AbilityResolver.Result.NO_LINE_OF_SIGHT
		HitboxDef.Shape.NONE, HitboxDef.Shape.SELF_CIRCLE:
			pass
		_:
			var point: Variant = aim_point(caster, target, aim)
			if point == null:
				return AbilityResolver.Result.INVALID_TARGET
			if hb.shape in [HitboxDef.Shape.CONE, HitboxDef.Shape.RECT, HitboxDef.Shape.PROJECTILE, HitboxDef.Shape.DASH] \
					and caster.move.pos.distance_to(point) < 0.01:
				return AbilityResolver.Result.INVALID_TARGET
			if hb.shape in [HitboxDef.Shape.CIRCLE, HitboxDef.Shape.LOB, HitboxDef.Shape.LEAP, HitboxDef.Shape.BLINK, HitboxDef.Shape.TILES] \
					and caster.move.pos.distance_to(point) < hb.min_reach - 0.001:
				return AbilityResolver.Result.OUT_OF_RANGE
	return AbilityResolver.Result.OK


## The aim as a point: the given aim, else the target's position, else ahead.
static func aim_point(caster: Actor, target: Actor, aim: Variant) -> Variant:
	if aim is Vector2:
		return aim
	if aim is Vector2i:
		return Vector2(aim)
	if target != null:
		return target.move.pos
	return null


## `point` pulled back toward the caster to within `reach`.
static func clamp_point(caster: Actor, point: Vector2, reach: float) -> Vector2:
	var d := point - caster.move.pos
	return caster.move.pos + d.limit_length(reach)


static func resolve(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor, aim: Variant, out: Dictionary) -> void:
	var hb := ability.hitbox
	var events: Array[Dictionary] = out.events
	if hb.shape == HitboxDef.Shape.TARGETED and ability.target == AbilityDef.TargetType.SELF:
		target = caster
	var origin := caster.move.pos
	var point: Vector2 = aim_point(caster, target, aim) if aim_point(caster, target, aim) != null \
			else origin + caster.facing_vector()
	var dir := (point - origin).normalized() if point.distance_to(origin) > 0.001 else caster.facing_vector()
	if not ctx.cast_from.is_empty(): # thrown off something else (a Water Shield)
		origin = ctx.cast_from.origin
		dir = ctx.cast_from.dir
		point = origin + dir * hb.reach
	ctx.continuous = true
	ctx.cast_point = point
	ctx.cast_vec = dir
	ctx.cast_aim = MoveState.tile_of(point)
	ctx.cast_dir = TileGeometry.snap8(dir)
	ctx.cast_tiles = []
	if hb.shape == HitboxDef.Shape.TARGETED:
		CastResolver.face_cast(caster, ability, target, null) # the target, not the cursor
	elif hb.shape not in [HitboxDef.Shape.NONE, HitboxDef.Shape.SELF_CIRCLE]:
		caster.face_angle(dir.angle())
	match hb.shape:
		HitboxDef.Shape.NONE:
			events.append({"type": "cast", "source": caster.id, "target": caster.id, "ability": ability.id})
			AbilityResolver.apply_caster_effects(ctx, caster, ability, events)
			AbilityResolver.apply_effects(ctx, caster, ability, caster, events)
		HitboxDef.Shape.TARGETED:
			AbilityResolver.apply_caster_effects(ctx, caster, ability, events)
			events.append({"type": "cast", "source": caster.id, "target": target.id, "ability": ability.id})
			if AbilityResolver.has_target_effects(ability):
				var reach := float(ability.hit_range) if ability.hit_range >= 0 else hb.reach
				# A locked-on throw (Hurled Sunstone) reaches its target wherever it went.
				if target == caster or ability.locks_on or ctx.release_locked or Hitbox.gap(caster, target) <= reach + 0.05:
					AbilityResolver.apply_effects(ctx, caster, ability, target, events)
					if ability.chain_count > 0:
						_chain(ctx, caster, ability, target, events)
				else:
					events.append({"type": "whiff", "source": caster.id, "ability": ability.id, "tile": target.tile()})
			AbilityResolver.apply_area_effects(ctx, caster, ability,
					ctx.cast_tiles if not ctx.cast_tiles.is_empty() else [target.tile()], events)
		HitboxDef.Shape.CONE, HitboxDef.Shape.RECT:
			AbilityResolver.apply_caster_effects(ctx, caster, ability, events)
			var poly := shape_outline(ctx, caster, ability, point)
			events.append({"type": "cast", "source": caster.id, "target": -1, "ability": ability.id, "outline": poly})
			hit_shape(ctx, caster, ability, origin, dir, point, events)
			if ability.lunge_tiles > 0.0 and caster.alive:
				# A punch steps forward (Fire Punch, Fire Kick), after the hit.
				var r := Hitbox.slide(ctx, caster, dir, ability.lunge_tiles, 0.1)
				if r.end.distance_to(r.from) > 0.01:
					events.append({"type": "dash", "source": caster.id, "target": caster.id, "ability": ability.id,
							"from": MoveState.tile_of(r.from), "to": MoveState.tile_of(r.end), "end": r.end})
		HitboxDef.Shape.CIRCLE, HitboxDef.Shape.LOB:
			var center := clamp_point(caster, point, hb.reach)
			var followed := _followed(ctx, caster, ability, target, center)
			if followed != null:
				center = followed.move.pos
			var poly := Hitbox.outline("circle", center, dir, hb.radius, 0.0, center)
			var delay := ability.telegraph_seconds if hb.shape == HitboxDef.Shape.CIRCLE else ability.arc_seconds
			events.append({"type": "cast", "source": caster.id, "target": followed.id if followed != null else -1,
					"ability": ability.id, "outline": poly, "telegraph": delay, "tiles": Hitbox.tiles_in(ctx.grid, poly)})
			AbilityResolver.apply_caster_effects(ctx, caster, ability, events)
			if delay > 0.0:
				out.pending = pending_circle(caster, ability, center, hb.radius, ctx.now + delay)
				if followed != null:
					out.pending.follow = followed.id # (WorldSim moves it with the target)
					out.pending.drop = true
			else:
				hit_circle(ctx, caster, ability, center, hb.radius, events)
		HitboxDef.Shape.SELF_CIRCLE:
			var rad := self_radius(ctx, caster, ability)
			if ability.square_area:
				var h := rad + 0.5
				var sq := PackedVector2Array([origin + Vector2(-h, -h), origin + Vector2(h, -h), origin + Vector2(h, h),
						origin + Vector2(-h, h)])
				events.append({"type": "cast", "source": caster.id, "target": caster.id, "ability": ability.id,
						"outline": sq})
				AbilityResolver.apply_caster_effects(ctx, caster, ability, events)
				hit_square(ctx, caster, ability, origin, h, events)
			else:
				events.append({"type": "cast", "source": caster.id, "target": caster.id, "ability": ability.id,
						"outline": Hitbox.outline("circle", origin, dir, rad, 0.0, origin)})
				AbilityResolver.apply_caster_effects(ctx, caster, ability, events)
				hit_circle(ctx, caster, ability, origin, rad, events, ability.target == AbilityDef.TargetType.ALLY)
		HitboxDef.Shape.PROJECTILE:
			AbilityResolver.apply_caster_effects(ctx, caster, ability, events)
			var far := hb.reach
			if ability.stops_at_aim:
				# Fireball: it bursts at the aimed point if nothing is hit before it
				far = clampf(origin.distance_to(point), 0.5, hb.reach)
			var reach := Hitbox.clear_distance(ctx.grid, origin, dir, far, ctx.rules.los_height_tolerance)
			var p := Projectile.new()
			p.caster_id = caster.id
			p.ability = ability
			p.continuous = true
			p.origin = MoveState.tile_of(origin)
			p.from = origin
			p.dirv = dir
			p.max_dist = reach
			p.radius = hb.size
			p.start_time = ctx.now
			p.speed = hb.speed
			p.pierce = hb.pierce
			events.append({"type": "cast", "source": caster.id, "target": -1, "ability": ability.id,
					"outline": Hitbox.outline("rect", origin, dir, reach, hb.size * 2.0)})
			out.projectile = p
		HitboxDef.Shape.DASH, HitboxDef.Shape.LEAP, HitboxDef.Shape.BLINK:
			var start := origin
			if hb.shape != HitboxDef.Shape.DASH:
				ctx.cast_point = clamp_point(caster, point, hb.reach)
				ctx.cast_aim = MoveState.tile_of(ctx.cast_point)
			events.append({"type": "cast", "source": caster.id, "target": target.id if target != null else -1,
					"ability": ability.id})
			AbilityResolver.apply_caster_effects(ctx, caster, ability, events)
			var end: Vector2 = caster.move.to_point if caster.move.gliding else caster.move.pos
			if hb.shape == HitboxDef.Shape.DASH:
				if target != null and target != caster and ability.hit_range >= 0:
					# A Lunge: dash, then strike the target if it got there.
					if target.alive and target.move.pos.distance_to(end) - caster.move.radius - target.move.radius <= ability.hit_range + 0.05:
						AbilityResolver.apply_effects(ctx, caster, ability, target, events)
					else:
						events.append({"type": "whiff", "source": caster.id, "ability": ability.id, "tile": target.tile()})
				elif AbilityResolver.has_target_effects(ability):
					hit_swept(ctx, caster, ability, start, end, hb.width * 0.5, events)
				AbilityResolver.apply_area_effects(ctx, caster, ability, ctx.cast_tiles, events)
			elif hb.radius > 0.0 and AbilityResolver.has_target_effects(ability):
				hit_circle_at(ctx, caster, ability, end, hb.radius, events)
			if hb.shape == HitboxDef.Shape.LEAP and ability.fx_land != &"":
				# Its landing effect where it comes down, as it lands (Earth Leap's ring of
				# lifting tiles, 2026-11-29).
				events.append({"type": "fx", "fx": ability.fx_land, "source": caster.id, "ability": ability.id,
						"from": end, "to": end, "at": ctx.now + 0.35, # (the leap takes 0.35 s)
						"radius": maxf(hb.radius, 1.0)})
		HitboxDef.Shape.TILES:
			pass # handled as a GROUND ability on the tile grid (CastResolver)
	ctx.continuous = false


## Seconds after the cast a wave (AbilityDef.wave_speed) reaches a unit `d` tiles away.
static func wave_delay(ability: AbilityDef, d: float) -> float:
	return ability.wave_start + maxf(0.0, d - 1.0) / ability.wave_speed


## Whether a unit is still inside a wave's shape (cast origin, direction, reach).
static func in_wave(ability: AbilityDef, wave: Array, a: Actor) -> bool:
	var hb := ability.hitbox
	if hb.shape == HitboxDef.Shape.CONE:
		return Hitbox.in_cone(wave[0], wave[1], wave[2], hb.angle, a.move.pos, a.move.radius)
	return Hitbox.in_rect(wave[0], wave[1], wave[2], hb.width, a.move.pos, a.move.radius)


## A chained hit (Lightning Bolt): from `first`, jumps to the nearest affected unit
## not yet hit within chain_range, up to chain_count times (a "chain" event per jump).
## The time between two hops of a chained hit (Lightning Bolt's ricochet).
const CHAIN_HOP_SECONDS := 0.09


static func _chain(ctx: CombatContext, caster: Actor, ability: AbilityDef, first: Actor,
		events: Array[Dictionary]) -> void:
	var hit := {first.id: true}
	var from := first
	for i in ability.chain_count:
		var best: Actor = null
		var best_d := INF
		for a in _candidates(ctx, caster, ability):
			if hit.has(a.id) or a == caster:
				continue
			var d := a.move.pos.distance_to(from.move.pos)
			if d <= ability.chain_range and d < best_d \
					and Hitbox.has_los(ctx.grid, from.move.pos, a.move.pos, ctx.rules.los_height_tolerance):
				best = a
				best_d = d
		if best == null:
			return
		# Each hop lands CHAIN_HOP_SECONDS after the one before (WorldSim._land_chain_hops).
		ctx.chain_hops.append({"caster": caster.id, "ability": ability, "from": from.id, "target": best.id,
				"at": ctx.now + CHAIN_HOP_SECONDS * (i + 1)})
		hit[best.id] = true
		from = best


## Every unit the cone or rectangle touches (that the caster can see); a
## non-piercing rectangle only hits the nearest. Area effects on its tiles.
static func hit_shape(ctx: CombatContext, caster: Actor, ability: AbilityDef, origin: Vector2, dir: Vector2,
		point: Vector2, events: Array[Dictionary]) -> void:
	var hb := ability.hitbox
	var full := reach_of(ctx, caster, ability)
	var reach := Hitbox.clear_distance(ctx.grid, origin, dir, full, ctx.rules.los_height_tolerance) \
			if hb.shape == HitboxDef.Shape.RECT else full
	var victims: Array[Actor] = []
	for a in _candidates(ctx, caster, ability):
		var c := a.move.pos
		var inside := Hitbox.in_cone(origin, dir, reach, hb.angle, c, a.move.radius) if hb.shape == HitboxDef.Shape.CONE \
				else Hitbox.in_rect(origin, dir, reach, hb.width, c, a.move.radius)
		if inside and (a == caster or Hitbox.has_los(ctx.grid, origin, c, ctx.rules.los_height_tolerance)):
			victims.append(a)
	var nearest: Actor = null
	for v in victims:
		if nearest == null or v.move.pos.distance_to(origin) < nearest.move.pos.distance_to(origin):
			nearest = v
	if hb.shape == HitboxDef.Shape.RECT and not hb.pierce and victims.size() > 1:
		victims = [nearest]
	var locked := ctx.locked_target
	if locked != null and locked.alive and _candidates(ctx, caster, ability).has(locked) \
			and origin.distance_to(locked.move.pos) <= full + locked.move.radius:
		# Locked on the selected enemy (Fire Whip): it is hit, and is the first one.
		if not victims.has(locked):
			victims.append(locked)
		nearest = locked
	if ability.wave_speed > 0.0:
		# A travelling wave (Earthquake): each victim when it reaches them
		# (WorldSim._land_chain_hops checks they are still in the shape).
		for v in victims:
			var d := v.move.pos.distance_to(origin)
			ctx.chain_hops.append({"caster": caster.id, "ability": ability, "from": -1, "target": v.id,
					"at": ctx.now + wave_delay(ability, d), "wave": [origin, dir, reach]})
		AbilityResolver.apply_area_effects(ctx, caster, ability,
				Hitbox.tiles_in(ctx.grid, shape_outline(ctx, caster, ability, point)), events)
		return
	ctx.first_victim = nearest
	_apply_all(ctx, caster, ability, victims, events, MoveState.tile_of(point))
	ctx.first_victim = null
	AbilityResolver.apply_area_effects(ctx, caster, ability,
			Hitbox.tiles_in(ctx.grid, shape_outline(ctx, caster, ability, point)), events)


## A circle at `center`: every affected unit in it, then area effects on its tiles.
static func hit_circle(ctx: CombatContext, caster: Actor, ability: AbilityDef, center: Vector2, radius: float,
		events: Array[Dictionary], include_caster := false) -> void:
	hit_circle_at(ctx, caster, ability, center, radius, events, include_caster)
	var tiles := Hitbox.tiles_in(ctx.grid, Hitbox.outline("circle", center, Vector2.RIGHT, radius, 0.0, center))
	if tiles.is_empty():
		tiles = [MoveState.tile_of(center)]
	AbilityResolver.apply_area_effects(ctx, caster, ability, tiles, events)


static func hit_circle_at(ctx: CombatContext, caster: Actor, ability: AbilityDef, center: Vector2, radius: float,
		events: Array[Dictionary], include_caster := false) -> void:
	var victims: Array[Actor] = []
	if include_caster and caster.alive:
		victims.append(caster)
	for a in _candidates(ctx, caster, ability):
		if a != caster and Hitbox.in_circle(center, radius, a.move.pos, a.move.radius):
			victims.append(a)
	_apply_all(ctx, caster, ability, victims, events, MoveState.tile_of(center))


## A self area's radius: the hitbox's, a tile more from radius_step_mastery total
## Mastery in its tree (Seismic Stomp).
static func self_radius(ctx: CombatContext, caster: Actor, ability: AbilityDef) -> float:
	var rad := ability.hitbox.radius
	if ability.radius_step_mastery > 0.0 and caster is Hero \
			and Mastery.total(caster, ability.tree, ctx.now) >= ability.radius_step_mastery:
		rad += 1.0
	return rad


## Every affected unit whose middle is within `half` of `center` along both axes.
static func hit_square(ctx: CombatContext, caster: Actor, ability: AbilityDef, center: Vector2, half: float,
		events: Array[Dictionary]) -> void:
	var victims: Array[Actor] = []
	for a in _candidates(ctx, caster, ability):
		var d: Vector2 = (a.move.pos - center).abs()
		if a != caster and d.x < half and d.y < half:
			victims.append(a)
	_apply_all(ctx, caster, ability, victims, events, MoveState.tile_of(center))


## Every affected unit within `half_width` of the swept segment (a dash).
static func hit_swept(ctx: CombatContext, caster: Actor, ability: AbilityDef, a: Vector2, b: Vector2,
		half_width: float, events: Array[Dictionary]) -> void:
	var victims: Array[Actor] = []
	for u in _candidates(ctx, caster, ability):
		if u != caster and Hitbox.in_capsule(a, b, half_width, u.move.pos, u.move.radius):
			victims.append(u)
	_apply_all(ctx, caster, ability, victims, events, MoveState.tile_of(b))


static func _candidates(ctx: CombatContext, caster: Actor, ability: AbilityDef) -> Array[Actor]:
	var out: Array[Actor] = []
	var ids := ctx.actors.keys()
	ids.sort()
	for id in ids:
		var a: Actor = ctx.actors[id]
		if AbilityShapes.affects(caster, ability, a):
			out.append(a)
	return out


static func _apply_all(ctx: CombatContext, caster: Actor, ability: AbilityDef, victims: Array[Actor],
		events: Array[Dictionary], whiff_tile: Vector2i) -> void:
	for v in victims:
		AbilityResolver.apply_effects(ctx, caster, ability, v, events)
	if victims.is_empty() and AbilityResolver.has_target_effects(ability):
		events.append({"type": "whiff", "source": caster.id, "ability": ability.id, "tile": whiff_tile})


## The shape a cast would cover from where the caster stands toward `point`
## (grid-space polygon; empty for targeted and buff abilities).
static func shape_outline(ctx: CombatContext, caster: Actor, ability: AbilityDef, point: Vector2) -> PackedVector2Array:
	var hb := ability.hitbox
	var origin := caster.move.pos
	var dir := (point - origin).normalized() if point.distance_to(origin) > 0.001 else caster.facing_vector()
	match hb.shape:
		HitboxDef.Shape.CONE:
			return Hitbox.outline("cone", origin, dir, hb.reach, hb.angle)
		HitboxDef.Shape.RECT:
			var reach := Hitbox.clear_distance(ctx.grid, origin, dir, hb.reach, ctx.rules.los_height_tolerance)
			return Hitbox.outline("rect", origin, dir, reach, hb.width)
		HitboxDef.Shape.PROJECTILE:
			var reach := Hitbox.clear_distance(ctx.grid, origin, dir, hb.reach, ctx.rules.los_height_tolerance)
			return Hitbox.outline("rect", origin, dir, reach, maxf(hb.size * 2.0, 0.3))
		HitboxDef.Shape.CIRCLE, HitboxDef.Shape.LOB, HitboxDef.Shape.LEAP, HitboxDef.Shape.BLINK:
			var c := clamp_point(caster, point, hb.reach)
			return Hitbox.outline("circle", c, dir, maxf(hb.radius, 0.35), 0.0, c)
		HitboxDef.Shape.SELF_CIRCLE:
			return Hitbox.outline("circle", origin, dir, hb.radius, 0.0, origin)
		HitboxDef.Shape.DASH:
			var reach := minf(hb.reach, origin.distance_to(point))
			return Hitbox.outline("rect", origin, dir, reach, maxf(hb.width, caster.move.radius * 2.0))
	return PackedVector2Array()


## The unit a follows_target circle hovers over: the target cast at if it is a foe,
## else the foe nearest `point` within 2 tiles; null if none (or not following).
static func _followed(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor, point: Vector2) -> Actor:
	if not ability.follows_target:
		return null
	if target != null and target != caster and target.alive and caster.is_hostile_to(target) and not target.evading:
		return target
	var best: Actor = null
	var best_d := 2.0
	for id in ctx.actors:
		var a: Actor = ctx.actors[id]
		if not a.alive or a == caster or not caster.is_hostile_to(a) or a.evading:
			continue
		var d := a.move.pos.distance_to(point)
		if d <= best_d:
			best_d = d
			best = a
	return best


## A delayed circle (a telegraph or a lob's landing).
static func pending_circle(caster: Actor, ability: AbilityDef, center: Vector2, radius: float, at: float) -> Dictionary:
	return {"caster": caster.id, "ability": ability, "tiles": [] as Array[Vector2i], "at": at, "grace": 0.0,
			"bonus": 1.0, "circle": [center, radius], "from": caster.move.pos,
			"start": at - (ability.arc_seconds if ability.hitbox != null and ability.hitbox.shape == HitboxDef.Shape.LOB \
					else ability.telegraph_seconds),
			"outline": Hitbox.outline("circle", center, Vector2.RIGHT, radius, 0.0, center)}
