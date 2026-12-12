class_name AbilityResolver
extends RefCounted
## Validates and resolves one ability use on the host. Whether the caster
## actually knows the ability (equipped item or mastered) is checked by the
## caller. Results are returned as plain-data events for replication and UI.
##
## Event types: cast, miss, whiff, damage, heal, mana, taunt, buff, resurrect, dash, death.
## LINE abilities with a projectile speed don't hit here: cast() returns the
## Projectile for WorldSim to fly, and WorldSim calls apply_effects() on impact.

enum Result {
	OK,
	CASTER_DEAD,
	INVALID_TARGET,
	OUT_OF_RANGE,
	NO_LINE_OF_SIGHT,
	NOT_ENOUGH_MANA,
	ON_COOLDOWN,
	STUNNED,
	SILENCED,
	BUSY, ## Already casting, winding up or channelling.
	NO_WATER, ## Too little stance water (WaterBending.has_enough): "Not enough water".
}


static func validate(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor) -> Result:
	if not caster.alive:
		return Result.CASTER_DEAD
	if ability.shape != AbilityDef.Shape.TARGETED:
		return _check_cost(ctx, caster, ability) # aimed by facing: no target to check
	if ability.target == AbilityDef.TargetType.SELF:
		target = caster
	if not _is_valid_target(caster, ability, target):
		return Result.INVALID_TARGET
	if target != caster:
		var dist := GridModel.distance(caster.tile(), target.tile())
		if dist < ability.min_range or dist > ability.max_range:
			return Result.OUT_OF_RANGE
		if ability.requires_line_of_sight and dist > 1 \
				and not LineOfSight.has_los(ctx.grid, caster.tile(), target.tile(), ctx.rules.los_height_tolerance):
			return Result.NO_LINE_OF_SIGHT
	return _check_cost(ctx, caster, ability)


## Crowd control, mana and cooldowns (GCD optional: a finishing cast already holds it).
static func _check_cost(ctx: CombatContext, caster: Actor, ability: AbilityDef, check_gcd: bool = true) -> Result:
	if caster.buffs.is_stunned(ctx.now):
		return Result.STUNNED
	if ability.is_spell() and caster.buffs.is_silenced(ctx.now):
		return Result.SILENCED
	if caster.mana + Cooldowns.EPSILON < ability.mana_cost:
		return Result.NOT_ENOUGH_MANA
	if not has_water(caster, ability):
		return Result.NO_WATER
	if not caster.cooldowns.can_use(ability, ctx.now, max_charges(caster, ability, ctx.now), check_gcd):
		return Result.ON_COOLDOWN
	return Result.OK


## Whether a hero has the stance water an ability needs (WaterBending). Enemies need none.
static func has_water(caster: Actor, ability: AbilityDef) -> bool:
	if not (caster is Hero):
		return true
	return WaterBending.has_enough(caster as Hero, ability)


## Spends mana and starts the cooldown (haste shortens it), and the GCD if asked.
static func pay(ctx: CombatContext, caster: Actor, ability: AbilityDef, with_gcd: bool = true) -> void:
	caster.mana -= ability.mana_cost
	if caster is Hero and WaterBending.uses_stance_water(ability):
		# Its power is the water it was cast with; the water it uses is gone.
		var h := caster as Hero
		if ability.water_whole_rope:
			var out := WaterBending.out_of(h, ability)
			if out.get("ability", &"") != ability.id or out.get("paid", true):
				WaterBending.send_out(h, ability, ctx.now) # not sent out at a release before
			WaterBending.out_of(h, ability).paid = true
		elif WaterBending.from_shield(h, ability):
			h.cast_water[ability.id] = WaterBending.shield_water(h) # the shield's water (WorldSim takes it)
		else:
			h.cast_water[ability.id] = h.stance_water
			h.stance_water = maxi(h.stance_water - ability.water_cost, 0)
	caster.cooldowns.trigger(ability, ctx.now, ctx.rules.gcd_for(caster) if with_gcd else 0.0,
			0.0 if caster.buffs.frees_cooldown(ctx.now, ability.id) else caster.buffs.cooldown_multiplier(ctx.now, ability.tree), max_charges(caster, ability, ctx.now),
			caster.buffs.cooldown_multiplier(ctx.now))


## How many charges the ability holds for this caster (1 = no charges).
static func max_charges(caster: Actor, ability: AbilityDef, now: float) -> int:
	if ability.charges_base <= 0:
		return 1
	return AbilityPower.charges(caster, ability, ability.charges_base, ability.mastery_per_charge, now)


## Validates, then spends mana, starts cooldowns and applies every effect.
## Returns {"result": Result, "events": Array[Dictionary], "projectile": Projectile or null}.
static func cast(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor) -> Dictionary:
	var result := validate(ctx, caster, ability, target)
	if result != Result.OK:
		return {"result": result, "events": [], "projectile": null}
	pay(ctx, caster, ability)
	var events: Array[Dictionary] = []
	var projectile: Projectile = null
	match ability.shape:
		AbilityDef.Shape.TARGETED:
			if ability.target == AbilityDef.TargetType.SELF:
				target = caster
			events.append({"type": "cast", "source": caster.id, "target": target.id, "ability": ability.id})
			apply_effects(ctx, caster, ability, target, events)
		AbilityDef.Shape.FRONT:
			var victim := AbilityShapes.front_victim(ctx, caster, ability)
			events.append({"type": "cast", "source": caster.id, "target": victim.id if victim else -1,
					"ability": ability.id})
			if victim != null:
				apply_effects(ctx, caster, ability, victim, events)
			else:
				events.append({"type": "whiff", "source": caster.id, "ability": ability.id,
						"tile": caster.front_tile()})
		AbilityDef.Shape.LINE:
			events.append({"type": "cast", "source": caster.id, "target": -1, "ability": ability.id})
			if ability.projectile_speed > 0.0:
				projectile = Projectile.new()
				projectile.caster_id = caster.id
				projectile.ability = ability
				projectile.origin = caster.tile()
				projectile.dir = caster.facing
				projectile.path = AbilityShapes.line_path(ctx.grid, caster.tile(), caster.facing,
						ability.max_range, ctx.rules.los_height_tolerance)
				projectile.start_time = ctx.now
				projectile.speed = ability.projectile_speed
			else:
				var victim := AbilityShapes.line_first_victim(ctx, caster, ability)
				if victim != null:
					apply_effects(ctx, caster, ability, victim, events)
				else:
					events.append({"type": "whiff", "source": caster.id, "ability": ability.id,
							"tile": caster.front_tile()})
		AbilityDef.Shape.ARC, AbilityDef.Shape.AROUND:
			var victims := AbilityShapes.area_victims(ctx, caster, ability)
			events.append({"type": "cast", "source": caster.id, "target": -1, "ability": ability.id})
			for v in victims:
				apply_effects(ctx, caster, ability, v, events)
			if victims.is_empty():
				events.append({"type": "whiff", "source": caster.id, "ability": ability.id,
						"tile": caster.front_tile()})
	return {"result": Result.OK, "events": events, "projectile": projectile}


## Applies every effect of `ability` from `caster` to `target` (also used for
## projectile impacts).
static func apply_effects(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor,
		events: Array[Dictionary]) -> void:
	for effect in ability.effects:
		if effect.applies == AbilityEffect.Applies.TARGETS:
			_apply_effect(ctx, caster, ability, target, effect, events)


## The ability's CASTER effects (dashes, leaps, self buffs alongside an attack).
static func apply_caster_effects(ctx: CombatContext, caster: Actor, ability: AbilityDef, events: Array[Dictionary]) -> void:
	for effect in ability.effects:
		if effect.applies == AbilityEffect.Applies.CASTER:
			_apply_effect(ctx, caster, ability, caster, effect, events)


## The ability's AREA effects (terrain, ground zones) on `tiles`.
static func apply_area_effects(ctx: CombatContext, caster: Actor, ability: AbilityDef, tiles: Array,
		events: Array[Dictionary]) -> void:
	for effect in ability.effects:
		if effect.applies != AbilityEffect.Applies.AREA:
			continue
		var duration := AbilityPower.duration(caster, ability, effect.duration_seconds, ctx.now, ctx.rules)
		match effect.kind:
			AbilityEffect.Kind.TERRAIN:
				var area: Array = tiles
				if effect.wall_line:
					area = _wall_tiles(ctx, caster, ability, effect)
				var levels := int(effect.base_amount) + _extra(caster, ability, effect, ctx.now) + ctx.charge_levels
				if effect.lift_damage > 0.0 and levels > 0:
					var lift := effect.lift_damage
					if ability.is_tree_ability():
						lift += effect.lift_damage_per_mastery * Mastery.total(caster, ability.tree, ctx.now)
					for t in area:
						var unit := _actor_at(ctx, t)
						if unit != null and caster.is_hostile_to(unit) and not unit.evading:
							_impact(ctx, caster, ability, unit, lift, events)
				ctx.requests.append({"type": "terrain", "source": caster.id, "tiles": area, "levels": levels,
						"blocks": effect.blocks_movement, "until": ctx.now + duration, "ability": ability.id})
			AbilityEffect.Kind.SHIELD:
				# Protection Wall (2026-12-12): the caster and every ally on the 3x3 tiles
				# behind the wall get the shield.
				var behind := {}
				var across := Vector2i(caster.facing.y, caster.facing.x)
				for k in range(1, 4):
					for s in [-1, 0, 1]:
						behind[ctx.cast_aim - caster.facing * k + across * s] = true
				for id in ctx.actors:
					var a: Actor = ctx.actors[id]
					if a.alive and (a == caster or caster.is_ally_of(a)) and behind.has(a.tile()):
						_apply_effect(ctx, caster, ability, a, effect, events)
			AbilityEffect.Kind.ZONE:
				duration += caster.buffs.zone_seconds_bonus(ctx.now)
				ctx.requests.append({"type": "zone", "source": caster.id, "tiles": tiles, "ability": ability,
						"zone_ability": effect.zone_ability, "tick": maxf(effect.zone_tick_seconds, 0.1),
						"until": ctx.now + duration, "bonus": ctx.damage_bonus})


## Whether the ability does anything to the units it reaches (else no "whiff").
static func has_target_effects(ability: AbilityDef) -> bool:
	return ability.effects.any(func(e): return e.applies == AbilityEffect.Applies.TARGETS)


## +1 per `mastery_per_extra` tree Mastery.
static func _extra(caster: Actor, ability: AbilityDef, effect: AbilityEffect, now: float) -> int:
	if effect.mastery_per_extra <= 0.0 or not ability.is_tree_ability():
		return 0
	var extra := floori(Mastery.total(caster, ability.tree, now) / effect.mastery_per_extra)
	return mini(extra, effect.max_extra) if effect.max_extra > 0 else extra


## A wall across the caster's facing, centred on the aimed tile (with wall_front,
## the row in front of it: the trench). Units standing in it ride up with it.
static func _wall_tiles(ctx: CombatContext, caster: Actor, ability: AbilityDef, effect: AbilityEffect) -> Array:
	var length := 3 + _extra(caster, ability, effect, ctx.now)
	var across := Vector2i(caster.facing.y, caster.facing.x)
	var centre := ctx.cast_aim + (caster.facing if effect.wall_front else Vector2i.ZERO)
	var out := []
	for k in range(-(length - 1) / 2, length / 2 + 1):
		var t := centre + across * k
		if ctx.grid.has_tile(t):
			out.append(t)
	return out


static func _is_valid_target(caster: Actor, ability: AbilityDef, target: Actor) -> bool:
	if target == null:
		return false
	match ability.target:
		AbilityDef.TargetType.SELF:
			return true
		AbilityDef.TargetType.ENEMY:
			return target.alive and caster.is_hostile_to(target) and not target.evading
		AbilityDef.TargetType.ALLY:
			return target.alive and caster.is_ally_of(target)
		AbilityDef.TargetType.DEAD_ALLY:
			return not target.alive and caster.is_ally_of(target)
	return false


static func _apply_effect(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor,
		effect: AbilityEffect, events: Array[Dictionary]) -> void:
	if effect.first_only and ctx.first_victim != null and target != ctx.first_victim:
		return
	var rules := ctx.rules
	var caster_stats := caster.current_stats(ctx.now)
	match effect.kind:
		AbilityEffect.Kind.DAMAGE:
			if not target.alive:
				return
			var target_stats := target.current_stats(ctx.now)
			var flank := CombatMath.Flank.FRONT
			if ability.is_melee():
				flank = CombatMath.flank(caster.tile(), target.tile(), target.facing)
			# Milestone 3 targeting has no hit roll (you dodge by moving), except enemy
			# melee, which still rolls Accuracy against Evasion.
			var rolls := ability.targeting == AbilityDef.TargetingMode.LEGACY \
					or (caster is Enemy and ability.is_melee())
			var sure_hit := not rolls or ability.locks_on \
					or (flank == CombatMath.Flank.BEHIND and rules.behind_never_misses)
			if not sure_hit and ctx.rng.randf() >= CombatMath.hit_chance(caster_stats.accuracy, target_stats.evasion, rules):
				events.append({"type": "miss", "source": caster.id, "target": target.id, "ability": ability.id})
				return
			var raw := AbilityPower.amount(caster, ability, effect, ctx.now, rules) * ctx.damage_bonus
			raw *= CombatMath.flank_multiplier(flank, rules)
			raw *= CombatMath.high_ground_multiplier(
					ctx.grid.height_advantage(caster.tile(), target.tile()), ability.ranged, rules)
			var crit := _roll_crit(ctx, effect, caster_stats)
			if crit:
				raw *= CombatMath.crit_multiplier(caster_stats.crit_dmg, rules)
			var def := CombatMath.defense_for(effect.damage_type, target_stats, rules)
			var dealt := CombatMath.final_damage(raw, def.x, def.y, rules)
			var before := target.hp
			deal_damage(ctx, caster, target, ability.id, dealt, crit, events, ["", "side", "behind"][flank],
					effect.threat_multiplier, ability.is_melee())
			if effect.lifesteal > 0.0 and caster.alive and before > target.hp:
				var max_hp := caster.current_stats(ctx.now).hp
				var healed := clampf(roundf((before - target.hp) * effect.lifesteal), 0.0, maxf(max_hp - caster.hp, 0.0))
				caster.hp += healed
				events.append({"type": "heal", "source": caster.id, "target": caster.id, "ability": ability.id,
						"amount": healed, "crit": false})

		AbilityEffect.Kind.CALL_PACK:
			# A howl: idle enemies of the caster's kind nearby join its fight.
			if not caster is Enemy or caster.threat.is_empty():
				return
			var howler := caster as Enemy
			var prey: int = howler.threat.target()
			for id in ctx.actors:
				var other = ctx.actors[id]
				if other == howler or not other is Enemy or not other.alive:
					continue
				var mate := other as Enemy
				if mate.def.id != howler.def.id or mate.state != Enemy.State.IDLE or not mate.threat.is_empty():
					continue
				if GridModel.distance(mate.tile(), howler.tile()) > howler.def.pack_call_radius:
					continue
				mate.threat.add(prey, 0.0)
				mate.called_by_pack = true
				events.append({"type": "pack_called", "source": howler.id, "target": mate.id})

		AbilityEffect.Kind.KNOCKBACK, AbilityEffect.Kind.PULL:
			if not target.alive or target == caster:
				return
			var pull := effect.kind == AbilityEffect.Kind.PULL
			if not pull:
				_try_ground(ctx, caster, ability, target, events)
				_point_stun(ctx, caster, ability, target, events)
			if target.is_large():
				return # a large body (Sunscale Drake) isn't shoved around
			if target is Enemy and (target as Enemy).def.training_dummy:
				return # a training dummy stays put
			if ctx.continuous:
				_shove(ctx, caster, ability, effect, target, pull, events)
				return
			var dir := TileGeometry.snap8(Vector2((caster.tile() - target.tile()) if pull else (target.tile() - caster.tile())))
			if effect.push_along_cast and ctx.cast_dir != Vector2i.ZERO:
				dir = ctx.cast_dir
			if effect.push_aside and ctx.cast_dir != Vector2i.ZERO:
				dir = ctx.push_side if ctx.push_side != Vector2i.ZERO else _aside(ctx, target, ctx.cast_dir)
			var tiles := Weight.adjust(int(effect.base_amount) + _extra(caster, ability, effect, ctx.now) + ctx.spent_points,
					target.weight)
			if effect.push_aside and ctx.push_tiles > 0:
				tiles = ctx.push_tiles # just out of the charge's lane
			if pull:
				tiles = mini(tiles, TileGeometry.distance(caster.tile(), target.tile()) - 1)
			var r := move_unit(ctx, target, dir, tiles, 0.15)
			events.append({"type": "pushed" if not pull else "pulled", "source": caster.id, "target": target.id,
					"ability": ability.id, "from": r.from, "to": r.end, "stopped_by": r.stopped_by})
			if r.stopped_by != "":
				# Slammed into a wall, a ledge or someone: both sides of a unit collision
				# get hurt (the other unit only if it is the caster's enemy).
				var impact := effect.impact_damage if effect.impact_damage > 0.0 else rules.collision_damage
				_impact(ctx, caster, ability, target, impact, events)
				if r.stopped_by == "unit":
					var hit := _actor_at(ctx, r.end + dir)
					if hit != null and hit != caster and caster.is_hostile_to(hit) and not hit.evading:
						_impact(ctx, caster, ability, hit, impact, events)

		AbilityEffect.Kind.CHARGE_THROUGH:
			if caster.alive:
				_charge_through(ctx, caster, ability, effect, events)

		AbilityEffect.Kind.DASH_TO:
			if not caster.alive:
				return
			if ctx.continuous:
				# Toward the aim (or the target), stopping beside whatever is in the way.
				var want := effect.base_amount + float(_extra(caster, ability, effect, ctx.now))
				var to_aim := caster.move.pos.distance_to(ctx.cast_point)
				# Dashes go through units (2026-11-30); a dash that strikes where it ends
				# (Lunge, hit_range) still stops beside the first.
				var r := Hitbox.slide(ctx, caster, ctx.cast_vec, minf(want, to_aim), 0.12, ability.hit_range < 0)
				ctx.cast_tiles = r.path
				events.append({"type": "dash", "source": caster.id, "target": caster.id, "ability": ability.id,
						"from": MoveState.tile_of(r.from), "to": MoveState.tile_of(r.end), "end": r.end})
				return
			var dir := ctx.cast_dir
			if dir == Vector2i.ZERO:
				dir = TileGeometry.snap8(Vector2(caster.facing))
			var limit := mini(int(effect.base_amount) + _extra(caster, ability, effect, ctx.now),
					TileGeometry.distance(caster.tile(), ctx.cast_aim))
			var r := move_unit(ctx, caster, dir, limit, 0.12)
			ctx.cast_tiles = r.path
			events.append({"type": "dash", "source": caster.id, "target": caster.id, "ability": ability.id,
					"from": r.from, "to": r.end})

		AbilityEffect.Kind.LEAP, AbilityEffect.Kind.BLINK:
			if ctx.continuous:
				var spot := ctx.cast_point
				# A leap at a unit lands short of it (Phoenix Kick: base_amount tiles short)
				if effect.kind == AbilityEffect.Kind.LEAP and effect.base_amount > 0.0:
					var d := spot - caster.move.pos
					spot -= (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * effect.base_amount
				if caster.alive and effect.kind == AbilityEffect.Kind.BLINK and Hitbox.free_spot(ctx, caster, spot) == "unit":
					spot = _past_units(ctx, caster, spot) # behind the enemy on its spot (2026-12-06, user)
				if caster.alive and Hitbox.free_spot(ctx, caster, spot) != "":
					spot = _nearest_free_on_line(ctx, caster, spot)
				if not caster.alive or Hitbox.free_spot(ctx, caster, spot) != "":
					events.append({"type": "whiff", "source": caster.id, "ability": ability.id, "tile": MoveState.tile_of(spot)})
					return
				caster.casting = {}
				var secs := (effect.duration_seconds if effect.duration_seconds > 0.0 else 0.35) if effect.kind == AbilityEffect.Kind.LEAP else 0.0
				var leap_from := caster.move.pos # (read before the move starts: after, it is the landing)
				caster.move.begin(spot, ctx.now, secs)
				if effect.kind == AbilityEffect.Kind.BLINK:
					caster.move.place(spot)
				events.append({"type": "dash", "source": caster.id, "target": caster.id, "ability": ability.id,
						"from": MoveState.tile_of(leap_from), "from_pos": leap_from, "to": MoveState.tile_of(spot), "end": spot, "seconds": secs})
				return
			var to := ctx.cast_aim
			if not caster.alive or not ctx.grid.in_bounds(to) or not ctx.grid.is_walkable(to) or _occupied(ctx, to, caster):
				events.append({"type": "whiff", "source": caster.id, "ability": ability.id, "tile": to})
				return
			var from := caster.tile()
			caster.casting = {}
			caster.move.place(from)
			caster.move.begin(to, ctx.now, 0.35 if effect.kind == AbilityEffect.Kind.LEAP else 0.0)
			if effect.kind == AbilityEffect.Kind.BLINK:
				caster.move.place(to)
			events.append({"type": "dash", "source": caster.id, "target": caster.id, "ability": ability.id,
					"from": from, "to": to})

		AbilityEffect.Kind.HEAL:
			if not target.alive:
				return
			var max_hp := target.current_stats(ctx.now).hp
			var amount := (AbilityPower.amount(caster, ability, effect, ctx.now, rules) \
					+ effect.percent_of_max * max_hp) * ctx.timing_power
			var crit := _roll_crit(ctx, effect, caster_stats)
			if crit:
				amount *= CombatMath.crit_multiplier(caster_stats.crit_dmg, rules)
			var healed := clampf(roundf(amount), 0.0, maxf(max_hp - target.hp, 0.0))
			target.hp += healed
			events.append({"type": "heal", "source": caster.id, "target": target.id,
					"ability": ability.id, "amount": healed, "crit": crit, "full": roundf(amount)})
			_share_support_threat(ctx, caster, target, healed * rules.heal_threat_multiplier * effect.threat_multiplier)

		AbilityEffect.Kind.RESTORE_MANA:
			if not target.alive:
				return
			var max_mana := target.current_stats(ctx.now).mana
			var amount := AbilityPower.amount(caster, ability, effect, ctx.now, rules) \
					+ effect.percent_of_max * max_mana
			var restored := clampf(roundf(amount), 0.0, maxf(max_mana - target.mana, 0.0))
			target.mana += restored
			events.append({"type": "mana", "source": caster.id, "target": target.id,
					"ability": ability.id, "amount": restored})

		AbilityEffect.Kind.TAUNT:
			if target.threat != null and _taunt_allowed(ctx, caster, effect):
				target.threat.taunt(caster.id, rules.taunt_lead_percent, ctx.now, effect.taunt_seconds)
				events.append({"type": "taunt", "source": caster.id, "target": target.id, "ability": ability.id,
						"seconds": effect.taunt_seconds})

		AbilityEffect.Kind.RESURRECT:
			if target.alive:
				return
			var stats := target.current_stats(ctx.now)
			target.alive = true
			target.hp = maxf(roundf(stats.hp * rules.resurrect_fraction), 1.0)
			target.mana = roundf(stats.mana * rules.resurrect_fraction)
			events.append({"type": "resurrect", "source": caster.id, "target": target.id, "ability": ability.id})

		AbilityEffect.Kind.SHIELD:
			if effect.buff == null or not target.alive:
				return
			var size := AbilityPower.amount(caster, ability, effect, ctx.now, rules) * ctx.timing_power
			if effect.percent_of_max > 0.0:
				size += roundf(effect.percent_of_max * target.current_stats(ctx.now).hp) # Stone Skin: 20% of max HP
			target.buffs.apply(effect.buff, ctx.now, 0.0, caster.id,
					{"duration": AbilityPower.duration(caster, ability, effect.buff.duration_seconds, ctx.now, rules),
					"shield": size})
			events.append({"type": "shield", "source": caster.id, "target": target.id,
					"ability": ability.id, "buff": effect.buff.id, "amount": size})
			_share_support_threat(ctx, caster, target, 0.0)

		AbilityEffect.Kind.INTERRUPT:
			if target.alive and not target.casting.is_empty():
				var what: StringName = target.casting.ability.id
				target.casting = {}
				events.append({"type": "interrupt", "source": caster.id, "target": target.id,
						"ability": ability.id, "interrupted": what})

		AbilityEffect.Kind.BUFF:
			if effect.buff == null or not target.alive:
				return
			var buff_seconds := AbilityPower.duration(caster, ability, effect.buff.duration_seconds, ctx.now, rules)
			if effect.buff.stuns and target.move.is_moving(ctx.now):
				# A stun from the hit that knocked it back starts once it lands.
				buff_seconds += maxf(target.move.start_time + target.move.duration - ctx.now, 0.0) # (never shorter: a walking unit)
			target.buffs.apply(effect.buff, ctx.now, 0.0, -1, {"duration": buff_seconds})
			if effect.buff.stuns or effect.buff.sleeps:
				target.casting = {} # can't keep casting while stunned
			events.append({"type": "buff", "source": caster.id, "target": target.id,
					"ability": ability.id, "buff": effect.buff.id})
			if caster.is_hostile_to(target):
				if target.threat != null:
					target.threat.add(caster.id, 0.0) # a debuff pulls the enemy onto you
			else:
				_share_support_threat(ctx, caster, target, 0.0)

		AbilityEffect.Kind.HEAL_OVER_TIME, AbilityEffect.Kind.DAMAGE_OVER_TIME:
			if effect.buff == null or not target.alive:
				return
			var total := AbilityPower.amount(caster, ability, effect, ctx.now, rules)
			var harmful := effect.kind == AbilityEffect.Kind.DAMAGE_OVER_TIME
			if harmful:
				total *= ctx.damage_bonus
			else:
				total *= ctx.timing_power
			var duration := AbilityPower.duration(caster, ability, effect.buff.duration_seconds, ctx.now, rules)
			var ticks := maxf(floorf(duration / maxf(effect.buff.tick_seconds, 0.05)), 1.0)
			target.buffs.apply(effect.buff, ctx.now, total / ticks, caster.id,
					{"duration": duration, "tick_damage": harmful, "damage_type": effect.damage_type})
			if harmful:
				events.append({"type": "buff", "source": caster.id, "target": target.id,
						"ability": ability.id, "buff": effect.buff.id})
				if target.threat != null:
					target.threat.add(caster.id, 0.0)
				return
			events.append({"type": "buff", "source": caster.id, "target": target.id,
					"ability": ability.id, "buff": effect.buff.id})
			_share_support_threat(ctx, caster, target, total * rules.heal_threat_multiplier * effect.threat_multiplier)

		AbilityEffect.Kind.DASH:
			if not caster.alive:
				return
			var from := caster.tile()
			var to := from
			var jump := StatCalc.jump_levels(caster_stats)
			for k in int(effect.base_amount):
				var next := to + caster.facing
				if not ctx.grid.can_step(to, next, jump) or _occupied(ctx, next, caster):
					break
				to = next
			if to != from:
				caster.move.place(from)
				caster.move.begin(to, ctx.now, 0.12)
			events.append({"type": "dash", "source": caster.id, "target": caster.id,
					"ability": ability.id, "from": from, "to": to})


## Deals already-mitigated damage: target damage-taken multipliers, shields, sleep
## breaking, threat and death. Emits damage (with "absorbed") and death events.
static func deal_damage(ctx: CombatContext, source: Actor, target: Actor, ability_id: StringName, amount: float,
		crit: bool, events: Array[Dictionary], flank: String = "", threat_multiplier: float = 1.0,
		melee: bool = false) -> void:
	if not target.alive:
		return
	# Counters (Parry, Riposte, reflects): only against an attacker.
	if source != null and source != target:
		var counter := target.buffs.counter_for(melee, ctx.now)
		if not counter.is_empty():
			if counter.negate:
				events.append({"type": "parry", "source": source.id, "target": target.id, "ability": ability_id})
			if counter.ability != null:
				ctx.requests.append({"type": "counter", "owner": target.id, "ability": counter.ability, "target": source.id})
			if counter.reflect > 0.0 and source.alive:
				deal_damage(ctx, target, source, &"reflect", roundf(amount * counter.reflect), false, events)
			if counter.negate:
				return
	if not Actor.damage_allowed(source, target):
		return # a duel keeps everyone else out of it
	if target.buffs.is_immune(ctx.now):
		events.append({"type": "immune", "source": source.id if source != null else -1, "target": target.id,
				"ability": ability_id})
		return
	if target is Enemy and (target as Enemy).invulnerable:
		events.append({"type": "immune", "source": source.id if source != null else -1, "target": target.id,
				"ability": ability_id})
		return
	if source is Enemy:
		amount *= (source as Enemy).damage_scale # stronger against a bigger party
	var taken := maxf(roundf(amount * target.buffs.damage_taken_multiplier(ctx.now)), ctx.rules.min_damage)
	var through := target.buffs.absorb(taken)
	_shield_taunts(ctx, source, target, events)
	_break_shields(ctx, target, events)
	var dmg := minf(through, target.hp)
	if target is Enemy and (target as Enemy).min_hp > 0.0:
		dmg = clampf(dmg, 0.0, maxf(target.hp - (target as Enemy).min_hp, 0.0)) # held up by its heart
	var yielded := false
	if target.duel_live and source != null and source.id == target.duel_with \
			and target.hp - dmg <= ctx.rules.party_play.duel_yield_hp:
		# A duel ends at duel_yield_hp: the loser yields instead of dying.
		dmg = maxf(target.hp - ctx.rules.party_play.duel_yield_hp, 0.0)
		yielded = true
	target.hp -= dmg
	target.buffs.wake()
	if dmg > 0.0:
		for gone in target.buffs.break_on_damage():
			events.append({"type": "buff_end", "target": target.id, "buff": gone})
	var e := {"type": "damage", "source": source.id if source != null else -1, "target": target.id,
			"ability": ability_id, "amount": dmg, "crit": crit, "flank": flank}
	if taken - through > 0.0:
		e.absorbed = taken - through
	events.append(e)
	if target.threat != null and source != null:
		target.threat.add(source.id, dmg * threat_multiplier * defense_threat_multiplier(ctx, source))
	if yielded:
		ctx.requests.append({"type": "duel_yield", "loser": target.id, "winner": source.id})
	elif target.hp <= 0.0:
		target.die()
		target.casting = {}
		events.append({"type": "death", "source": source.id if source != null else -1, "target": target.id})


## A hit that landed on a shield that taunts (Stone Skin, 2026-12-12): the attacker
## is held on the shield's bearer, refreshed by each such hit.
static func _shield_taunts(ctx: CombatContext, source: Actor, target: Actor, events: Array[Dictionary]) -> void:
	if source == null or source == target or source.threat == null or not source.alive:
		return
	var secs := 0.0
	for d in target.buffs.last_absorbers:
		secs = maxf(secs, (d as BuffDef).shield_taunt_seconds)
	target.buffs.last_absorbers = []
	if secs <= 0.0 or not source.is_hostile_to(target):
		return
	source.threat.taunt(target.id, ctx.rules.taunt_lead_percent, ctx.now, secs)
	events.append({"type": "taunt", "source": target.id, "target": source.id, "ability": &"E02", "seconds": secs})


## Shields used up by the last hit that do something when they break (Water Shield):
## their break ability, from whoever put the shield on, on every enemy of the shielded
## unit within the buff's break radius.
static func _break_shields(ctx: CombatContext, target: Actor, events: Array[Dictionary]) -> void:
	if target.buffs.broken.is_empty():
		return
	var broken: Array = target.buffs.broken
	target.buffs.broken = []
	for b in broken:
		var def: BuffDef = b.def
		var owner: Actor = ctx.get_actor(int(b.source))
		if owner == null:
			owner = target
		events.append({"type": "shield_break", "target": target.id, "buff": def.id})
		for a in ctx.actors.values():
			if a == target or not a.alive or not a.is_hostile_to(target):
				continue
			if a.move.pos.distance_to(target.move.pos) - a.move.radius <= def.break_radius:
				apply_effects(ctx, owner, def.break_ability, a, events)


## Free movement: a knockback or pull slides the unit along the line from the
## caster (any angle; or along the cast for waves), with collisions; being
## stopped by a wall, ledge or unit hurts (and the unit hit, if an enemy).
## A full spend of element points (Air's wind charges) stuns what it knocks back.
static func _point_stun(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor,
		events: Array[Dictionary]) -> void:
	var stun: BuffDef = ctx.rules.point_stun
	if stun == null or ctx.spent_points < ctx.rules.element_points_max or not target.alive:
		return
	target.buffs.apply(stun, ctx.now, 0.0, caster.id)
	target.casting = {}
	events.append({"type": "buff", "source": caster.id, "target": target.id, "ability": ability.id, "buff": stun.id})


static func _shove(ctx: CombatContext, caster: Actor, ability: AbilityDef, effect: AbilityEffect, target: Actor,
		pull: bool, events: Array[Dictionary]) -> void:
	var away := target.move.pos - caster.move.pos
	var dir := (-away if pull else away).normalized() if away.length() > 0.001 else ctx.cast_vec
	if effect.push_along_cast:
		dir = ctx.cast_vec
	if effect.push_aside:
		dir = ctx.cast_vec.orthogonal() * (1.0 if ctx.cast_vec.orthogonal().dot(away) >= 0.0 else -1.0)
	var dist := float(Weight.adjust(int(effect.base_amount) + _extra(caster, ability, effect, ctx.now) + ctx.spent_points,
			target.weight))
	if effect.push_aside and ctx.push_tiles > 0:
		dist = float(ctx.push_tiles)
	if pull:
		dist = minf(dist, maxf(away.length() - caster.move.radius - target.move.radius - 0.05, 0.0))
	if dist <= 0.0:
		return
	var r := Hitbox.slide(ctx, target, dir, dist, 0.15)
	if target.move.gliding and (effect.move_delay_seconds > 0.0 or effect.move_seconds > 0.0):
		# Held where it was hit for the delay (a glide whose start is still to come stays
		# put), then moved over move_seconds.
		target.move.start_time = ctx.now + effect.move_delay_seconds
		if effect.move_seconds > 0.0:
			target.move.duration = effect.move_seconds
	events.append({"type": "pushed" if not pull else "pulled", "source": caster.id, "target": target.id,
			"ability": ability.id, "from": MoveState.tile_of(r.from), "to": MoveState.tile_of(r.end),
			"end": r.end, "stopped_by": r.stopped_by, "delay": effect.move_delay_seconds})
	if r.stopped_by != "" and r.end.distance_to(r.from) < dist - 0.05:
		var impact := effect.impact_damage if effect.impact_damage > 0.0 else ctx.rules.collision_damage
		_impact(ctx, caster, ability, target, impact, events)
		var hit: Actor = r.blocker
		if hit != null and hit != caster and caster.is_hostile_to(hit) and not hit.evading:
			_impact(ctx, caster, ability, hit, impact, events)


## Slides a unit up to `tiles` along an 8-way `dir` (knockback, pull, dash),
## stopping before walls, water, units and climbs over its Jump. Cancels its cast.
## Returns TileGeometry.push_path's result plus "from".
static func move_unit(ctx: CombatContext, unit: Actor, dir: Vector2i, tiles: int, seconds: float) -> Dictionary:
	var blocked := {}
	for id in ctx.actors:
		var a: Actor = ctx.actors[id]
		if a != unit and a.alive:
			for t in a.tiles():
				blocked[t] = true
	var from := unit.tile()
	var r := TileGeometry.push_path(ctx.grid, from, dir, maxi(tiles, 0),
			StatCalc.jump_levels(unit.current_stats(ctx.now)), blocked)
	r.from = from
	if r.end != from:
		unit.casting = {}
		unit.move.place(from)
		unit.move.begin(r.end, ctx.now, seconds * r.path.size())
	return r


## Airborne passive: a knockback from the right tree (Air) knocks a flier down
## (EnemyDef.grounded_buff), whatever its weight does to the push itself.
static func _try_ground(ctx: CombatContext, caster: Actor, ability: AbilityDef, target: Actor,
		events: Array[Dictionary]) -> void:
	if not target is Enemy:
		return
	var def := (target as Enemy).def
	if not def.flying or def.grounded_buff == null or def.grounded_by_tree == "" or ability.tree != def.grounded_by_tree:
		return
	target.casting = {}
	target.buffs.apply(def.grounded_buff, ctx.now)
	events.append({"type": "grounded", "source": caster.id, "target": target.id, "ability": ability.id,
			"until": ctx.now + def.grounded_buff.duration_seconds})


## Which way to shove `unit` out of a lane running along `dir`: across it, to the
## left if that tile is free and passable, else to the right.
static func _aside(ctx: CombatContext, unit: Actor, dir: Vector2i) -> Vector2i:
	var left := TileGeometry.snap8(Vector2(-dir.y, dir.x))
	var right := -left
	for side in [left, right]:
		var t: Vector2i = unit.tile() + side
		if ctx.grid.in_bounds(t) and ctx.grid.is_walkable(t) and not _occupied(ctx, t, unit):
			return side
	return left


## The centres a charge along `dir` passes through, up to `length`: it stops where
## its body can't go on (every tile it covers must make the step; fliers: walls up
## to their rise, never tall props). Units are not considered (the charge deals with
## them as it goes).
static func charge_lane(ctx: CombatContext, caster: Actor, dir: Vector2i, length: int) -> Array[Vector2i]:
	var lane: Array[Vector2i] = []
	if dir == Vector2i.ZERO:
		return lane
	var flier := caster is Enemy and (caster as Enemy).airborne(ctx.now)
	var rise := (caster as Enemy).fly_rise(ctx.now) if flier else StatCalc.jump_levels(caster.current_stats(ctx.now))
	var prev := caster.tile()
	for k in range(1, length + 1):
		var c := caster.tile() + dir * k
		var fits := true
		for o in caster.footprint:
			var t: Vector2i = c + o
			if not ctx.grid.in_bounds(t) or ctx.grid.blocks_sight(t):
				fits = false
				break
			var up := ctx.grid.height_at(t) - ctx.grid.height_at(prev + o)
			if flier:
				if not ctx.grid.is_walkable(t) and up > rise:
					fits = false
			elif not ctx.grid.is_walkable(t) or up > rise:
				fits = false
		if not fits:
			break
		lane.append(c)
		prev = c
	return lane


## The tiles a charge sweeps with its whole body (a large body clears several
## lanes), in the order it reaches them, without the tiles it starts on.
static func charge_swept(caster: Actor, lane: Array) -> Array[Vector2i]:
	var seen := {}
	for t in caster.tiles():
		seen[t] = true
	var out: Array[Vector2i] = []
	for c in lane:
		for t in caster.tiles(c):
			if not seen.has(t):
				seen[t] = true
				out.append(t)
	return out


## Charges along the cast direction: each enemy its body reaches gets the pass
## ability (damage, a shove out of the way, to the side of the lane it is on);
## anyone still in the way stops the charge. Every tile its body swept becomes the
## cast's trail (fire trail).
static func _charge_through(ctx: CombatContext, caster: Actor, ability: AbilityDef, effect: AbilityEffect,
		events: Array[Dictionary]) -> void:
	var dir := ctx.cast_dir
	if dir == Vector2i.ZERO:
		dir = TileGeometry.snap8(Vector2(caster.facing))
	var perp := TileGeometry.snap8(Vector2(-dir.y, dir.x))
	var from := caster.tile()
	var end := from
	var lane: Array[Vector2i] = []
	var hit := {}
	var planned := charge_lane(ctx, caster, dir, int(effect.base_amount))
	# The marked area (the lane its body sweeps, and where it starts): those it hits
	# are shoved just past its edge.
	var area := {}
	for t in charge_swept(caster, planned) + caster.tiles():
		area[t] = true
	for c in planned:
		var blocked := false
		for t in caster.tiles(c):
			var unit := _actor_at(ctx, t)
			if unit == null or unit == caster:
				continue
			if caster.is_hostile_to(unit) and not unit.evading and effect.pass_ability != null and not hit.has(unit.id):
				hit[unit.id] = true
				var off := unit.tile() - c
				var side := off.x * perp.x + off.y * perp.y
				ctx.cast_dir = dir
				ctx.push_side = perp if side > 0 else (-perp if side < 0 else _aside(ctx, unit, dir))
				ctx.push_tiles = 1
				while area.has(unit.tile() + ctx.push_side * ctx.push_tiles) and ctx.push_tiles < 4:
					ctx.push_tiles += 1
				apply_effects(ctx, caster, effect.pass_ability, unit, events)
				ctx.push_side = Vector2i.ZERO
				ctx.push_tiles = 0
			if _occupied(ctx, t, caster):
				blocked = true
		if blocked:
			break
		end = c
		lane.append(c)
	ctx.cast_tiles = charge_swept(caster, lane)
	if end != from:
		caster.casting = {}
		caster.move.place(from)
		caster.move.begin(end, ctx.now, effect.move_seconds_per_tile * lane.size())
	events.append({"type": "dash", "source": caster.id, "target": caster.id, "ability": ability.id,
			"from": from, "to": end})


## Collision damage: physical, scaled by the caster's tree Mastery.
static func _impact(ctx: CombatContext, caster: Actor, ability: AbilityDef, unit: Actor, amount: float,
		events: Array[Dictionary]) -> void:
	if amount <= 0.0 or not unit.alive:
		return
	var dmg := CombatMath.final_damage(amount * AbilityPower.mastery_multiplier(caster, ability, ctx.now, ctx.rules),
			unit.current_stats(ctx.now).phys_def, ctx.rules.physical_defense_k, ctx.rules)
	deal_damage(ctx, caster, unit, ability.id, dmg, false, events)


static func _actor_at(ctx: CombatContext, tile: Vector2i) -> Actor:
	for id in ctx.actors:
		var a: Actor = ctx.actors[id]
		if a.alive and a.covers(tile):
			return a
	return null


static func _occupied(ctx: CombatContext, tile: Vector2i, ignore: Actor) -> bool:
	for id in ctx.actors:
		var a: Actor = ctx.actors[id]
		if a != ignore and a.alive and a.covers(tile):
			return true
	return false


static func _roll_crit(ctx: CombatContext, effect: AbilityEffect, caster_stats: StatBlock) -> bool:
	return effect.can_crit and (ctx.force_crit or ctx.rng.randf() < CombatMath.crit_chance(caster_stats.crit_rate))


## Heroes make more threat the tougher they are: 1 + Physical Defense ÷
## `threat_def_divisor`, at most `max_def_threat_multiplier` (current Physical
## Defense, buffs included, so Stone Skin and Earth Armor raise it while up).
## Enemies and anything else: 1. Ability effects' own threat_multiplier stacks on top.
static func defense_threat_multiplier(ctx: CombatContext, source: Actor) -> float:
	if not source is Hero or ctx.rules.threat_def_divisor <= 0.0:
		return 1.0
	var def := maxf(source.current_stats(ctx.now).phys_def, 0.0)
	return minf(1.0 + def / ctx.rules.threat_def_divisor, maxf(ctx.rules.max_def_threat_multiplier, 1.0))


## A taunt that needs a buff on the caster (Metalbending: Stone Skin or Earth Armor).
static func _taunt_allowed(ctx: CombatContext, caster: Actor, effect: AbilityEffect) -> bool:
	if effect.taunt_requires_buffs.is_empty():
		return true
	for id in effect.taunt_requires_buffs:
		if caster.buffs.has(id, ctx.now):
			return true
	return false


## Healing or buffing someone puts the caster on the threat table of every enemy
## fighting that target, splitting `total_threat` evenly between them.
static func _share_support_threat(ctx: CombatContext, caster: Actor, target: Actor, total_threat: float) -> void:
	var enemies := ctx.enemies_fighting(target.id)
	if enemies.is_empty():
		return
	var share := total_threat * defense_threat_multiplier(ctx, caster) / enemies.size()
	for enemy in enemies:
		enemy.threat.add(caster.id, share)


## The free spot nearest `spot` on the line back to the caster (2026-12-06, user: Wind
## Walk sometimes went nowhere when aimed at a wall, a prop or an enemy): a blink or
## leap lands as far along its line as it can. `spot` itself if nothing on the line is free.
## A blink whose spot holds a unit: the first free spot beyond it on the same line, up to
## 1.5 tiles on (Wind Walk lands behind the enemy, 2026-12-06); `spot` if none.
static func _past_units(ctx: CombatContext, caster: Actor, spot: Vector2) -> Vector2:
	var dir := spot - caster.move.pos
	if dir.length() < 0.001:
		return spot
	dir = dir.normalized()
	var d := 0.1
	while d <= 1.5:
		var p := spot + dir * d
		if Hitbox.free_spot(ctx, caster, p) == "":
			return p
		d += 0.1
	return spot


static func _nearest_free_on_line(ctx: CombatContext, caster: Actor, spot: Vector2) -> Vector2:
	var from := caster.move.pos
	var length := from.distance_to(spot)
	var step := 0.1
	var d := length - step
	while d > 0.3:
		var p := from + (spot - from) * (d / length)
		if Hitbox.free_spot(ctx, caster, p) == "":
			return p
		d -= step
	return spot
