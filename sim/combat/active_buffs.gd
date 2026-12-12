class_name ActiveBuffs
extends RefCounted
## Buffs currently on one actor, with their expiry on the sim clock. Besides stat
## modifiers a buff instance can carry periodic healing or damage, a shield (damage
## absorbed first), crowd control (stun, silence, sleep, root, slow), haste, damage
## multipliers and charges (see BuffDef).

## StringName -> {"def", "expires", "tick_amount", "tick_damage", "damage_type",
## "next_tick", "source", "shield", "charges"}
var _active := {}


## Applies or refreshes `buff`. Periodic buffs pass the amount per tick and who
## cast it; `opts` may set "duration", "tick_damage" (true = damage instead of
## healing), "damage_type", "shield".
func apply(buff: BuffDef, now: float, tick_amount: float = 0.0, source: int = -1, opts: Dictionary = {}) -> void:
	var duration: float = opts.get("duration", buff.duration_seconds)
	var stacks := 1
	if buff.max_stacks > 1 and has(buff.id, now):
		stacks = mini(int(_active[buff.id].get("stacks", 1)) + 1, buff.max_stacks)
	var shield := float(opts.get("shield", 0.0))
	var shield_max := shield
	var per := shield
	if buff.shield_stacks and shield > 0.0:
		# Stone Skin (2026-12-12): each one adds a shield to what is left, up to
		# max_stacks of them; the stacks shown follow the shield left.
		var cap := shield * maxi(buff.max_stacks, 1)
		var left := float(_active[buff.id].get("shield", 0.0)) if has(buff.id, now) else 0.0
		shield = minf(left + shield, cap)
		shield_max = cap
		stacks = clampi(ceili(shield / per - 0.001), 1, maxi(buff.max_stacks, 1))
	_active[buff.id] = {"stacks": stacks, "def": buff, "expires": now + duration, "tick_amount": tick_amount,
			"tick_damage": opts.get("tick_damage", false), "damage_type": opts.get("damage_type", 0),
			"next_tick": now + buff.tick_seconds, "source": source, "shield": shield,
			"shield_max": shield_max, "shield_per": per, "charges": buff.charges, "data": opts.get("data", {})}


## Restores a buff with a known expiry time (client mirrors).
func set_expiry(buff: BuffDef, expires: float) -> void:
	_active[buff.id] = {"def": buff, "expires": expires, "tick_amount": 0.0, "tick_damage": false,
			"damage_type": 0, "next_tick": INF, "source": -1, "shield": 0.0, "charges": 0}


## Active buff ids, as a set.
## The data a buff was applied with (opts "data"), {} if none.
func data_of(id: StringName) -> Dictionary:
	return _active.get(id, {}).get("data", {})


func ids() -> Dictionary:
	var out := {}
	for id in _active:
		out[id] = true
	return out


func remove(id: StringName) -> void:
	_active.erase(id)


## Removes every buff and debuff `source` put on this unit (a duel's end).
func remove_from(source: int) -> void:
	for id in _active.keys():
		if int(_active[id].get("source", -1)) == source:
			_active.erase(id)


func clear() -> void:
	_active.clear()


## The look of the first active buff that has one (BuffDef.look), else &"".
func look(now: float) -> StringName:
	for id in _active:
		var def: BuffDef = _active[id].def
		if def.look != &"" and has(id, now):
			return def.look
	return &""


## Active buffs that play an animation when they end: id -> BuffDef.end_anim.
func ending_anims(now: float) -> Dictionary:
	var out := {}
	for id in _active:
		var def: BuffDef = _active[id].def
		if def.end_anim != "" and has(id, now):
			out[id] = def.end_anim
	return out


func has(id: StringName, now: float) -> bool:
	return _active.has(id) and _active[id].expires > now + Cooldowns.EPSILON


func remaining(id: StringName, now: float) -> float:
	return maxf(_active[id].expires - now, 0.0) if has(id, now) else 0.0


## Drops expired buffs. Returns the ids removed.
func expire(now: float) -> Array[StringName]:
	var gone: Array[StringName] = []
	for id in _active.keys():
		if not has(id, now):
			gone.append(id)
	for id in gone:
		var d: BuffDef = _active[id].def
		if d.end_ability != null:
			ended.append({"ability": d.end_ability, "radius": d.end_radius, "source": _active[id].source})
		_active.erase(id)
	return gone


## Buffs with an end ability that ran out (expire): [{"ability", "radius", "source"}];
## the world uses and clears them.
var ended: Array = []


## `stats` with every active buff applied: all flat bonuses, then all multipliers.
func modify(stats: StatBlock, now: float) -> StatBlock:
	var out := stats.copy()
	var mods: Array[StatModifier] = []
	var shares: Array[float] = []
	for id in _active:
		if has(id, now):
			var def: BuffDef = _active[id].def
			var share := 1.0 if def.max_stacks <= 1 else float(_active[id].get("stacks", 1)) / def.max_stacks
			for m in def.modifiers:
				mods.append(m)
				shares.append(share)
	for i in mods.size():
		out.set_stat(mods[i].stat, out.get_stat(mods[i].stat) + mods[i].flat * shares[i])
	for i in mods.size():
		out.set_stat(mods[i].stat, out.get_stat(mods[i].stat) * lerpf(1.0, mods[i].multiplier, shares[i]))
	return out


## How many stacks of `id` are on (0 if none).
func stacks(id: StringName, now: float) -> int:
	return int(_active[id].get("stacks", 1)) if has(id, now) else 0


## Stacks of the buffs with more than one, for replication: {id: n} (2026-11-29:
## Stone Skin's toughness shows under the hero on every screen).
func stacks_dict() -> Dictionary:
	var d := {}
	for id in _active:
		var n := int(_active[id].get("stacks", 1))
		if n > 1:
			d[id] = n
	return d


func set_stacks(id: StringName, n: int) -> void:
	if _active.has(id):
		_active[id].stacks = n


## Shields left, for replication (2026-12-12: health bars show them in white): {id: amount}.
func shields_dict() -> Dictionary:
	var d := {}
	for id in _active:
		var s := float(_active[id].get("shield", 0.0))
		if s > 0.0:
			d[id] = roundf(s)
	return d


## Restores a replicated shield (client mirrors).
func set_shield(id: StringName, amount: float) -> void:
	if _active.has(id):
		_active[id].shield = amount
		_active[id].shield_max = maxf(float(_active[id].get("shield_max", 0.0)), amount)


## Plain data for replication: {id: expires}.
func to_dict() -> Dictionary:
	var d := {}
	for id in _active:
		d[id] = _active[id].expires
	return d


func _active_defs(now: float) -> Array:
	var out: Array = []
	for id in _active:
		if has(id, now):
			out.append(_active[id].def)
	return out


## True if a buff makes the owner immune to damage.
func is_immune(now: float) -> bool:
	return _active_defs(now).any(func(d): return d.immune)


## True if a buff lets the owner glide over water and holes.
func hovers(now: float) -> bool:
	return _active_defs(now).any(func(d): return d.hover)


## Damage taken ends the buffs that end on damage. Returns their ids.
func break_on_damage() -> Array[StringName]:
	var gone: Array[StringName] = []
	for id in _active.keys():
		if _active[id].def.ends_on_damage:
			gone.append(id)
			_active.erase(id)
	return gone


## The buff a toggle ability turns on (its first caster buff), if it is on.
func toggled(ability: AbilityDef, now: float) -> BuffDef:
	for e in ability.effects:
		if e != null and e.kind == AbilityEffect.Kind.BUFF and e.buff != null and has(e.buff.id, now):
			return e.buff
	return null


## Active buffs with periodic jobs (auras, point gains): [{"def", "entry"}].
func periodic(now: float) -> Array:
	var out: Array = []
	for id in _active:
		var d: BuffDef = _active[id].def
		if has(id, now) and (d.aura_ability != null or d.point_every_seconds > 0.0):
			out.append({"def": d, "entry": _active[id]})
	return out


## Product of active step-cooldown multipliers (slows, haste).
func step_multiplier(now: float) -> float:
	var m := 1.0
	for d in _active_defs(now):
		m *= d.step_cooldown_multiplier
	return m


## Product of active cooldown multipliers (haste). With `tree`, buffs limited to that
## tree count too (Solar Zenith); without one (the GCD), only those for every cooldown.
func cooldown_multiplier(now: float, tree := "") -> float:
	var m := 1.0
	for d in _active_defs(now):
		if d.cooldown_tree == "" or (tree != "" and d.cooldown_tree == tree):
			m *= d.cooldown_multiplier
	return m


## True while an active buff lets this ability go with no cooldown (BuffDef.free_abilities).
func frees_cooldown(now: float, ability_id: StringName) -> bool:
	for d in _active_defs(now):
		if ability_id in d.free_abilities:
			return true
	return false


## % of max Mana restored per second by active buffs.
func mana_regen_percent(now: float) -> float:
	var p := 0.0
	for d in _active_defs(now):
		p += d.mana_regen_percent
	return p


## Extra seconds for the ground zones the bearer makes.
func zone_seconds_bonus(now: float) -> float:
	var s := 0.0
	for d in _active_defs(now):
		s += d.zone_seconds_bonus
	return s


func is_flying(now: float) -> bool:
	return _active_defs(now).any(func(d): return d.flies)


func is_gliding(now: float) -> bool:
	return _active_defs(now).any(func(d): return d.glides)


func is_rooted(now: float) -> bool:
	return _active_defs(now).any(func(d): return d.roots)


func is_stunned(now: float) -> bool:
	return _active_defs(now).any(func(d): return d.stuns or d.sleeps)


func is_asleep(now: float) -> bool:
	return _active_defs(now).any(func(d): return d.sleeps)


func is_silenced(now: float) -> bool:
	return _active_defs(now).any(func(d): return d.silences)


## The first counter buff that answers a hit ({} if none): {"negate", "reflect",
## "ability"}. Uses a charge of negating buffs that have charges.
func counter_for(melee: bool, now: float) -> Dictionary:
	for id in _active.keys():
		var b: Dictionary = _active[id]
		var d: BuffDef = b.def
		if not has(id, now) or (d.melee_only and not melee):
			continue
		if not d.negate_hits and d.reflect_fraction <= 0.0 and d.counter_ability == null:
			continue
		if d.reflect_while_shield != &"" and not has_shield(d.reflect_while_shield, now):
			continue # Earth Shield: only while a stone shield holds
		if d.negate_hits and d.charges > 0:
			b.charges -= 1
			if b.charges <= 0:
				_active.erase(id)
		return {"negate": d.negate_hits, "reflect": d.reflect_fraction, "ability": d.counter_ability}
	return {}


## Damage taken wakes sleepers.
func wake() -> void:
	for id in _active.keys():
		if _active[id].def.sleeps:
			_active.erase(id)


## Multiplier for damage the owner deals with an ability of `tree`.
func damage_dealt_multiplier(tree: String, now: float) -> float:
	var m := 1.0
	for d in _active_defs(now):
		if d.affects_tree == "" or d.affects_tree == tree:
			m *= d.damage_dealt_multiplier
	return m


func damage_taken_multiplier(now: float) -> float:
	var m := 1.0
	for d in _active_defs(now):
		m *= d.damage_taken_multiplier
	return m


## Uses one charge of each charged buff that applies to an ability of `tree`;
## buffs out of charges end. With `before` (ids() taken
## before the cast), buffs the cast itself applied are spared.
func consume_on_cast(tree: String, now: float, before: Dictionary = {}) -> void:
	for id in _active.keys():
		var b: Dictionary = _active[id]
		var d: BuffDef = b.def
		if not has(id, now) or d.charges <= 0:
			continue
		if not before.is_empty() and not before.has(id):
			continue # applied by this very cast (Kindle doesn't use its own charge)
		if d.affects_tree != "" and d.affects_tree != tree:
			continue
		b.charges -= 1
		if b.charges <= 0:
			_active.erase(id)


## Soaks damage with shields (oldest first). Returns what gets through.
## Shields broken by `absorb` whose buff does something when it breaks (Water
## Shield's splash): [{"def", "source"}]; AbilityResolver takes them.
var broken: Array = []
## The buffs whose shield took part of the last absorb (BuffDef), for the shields
## that taunt the hitter (Stone Skin).
var last_absorbers: Array = []


func absorb(amount: float) -> float:
	var left := amount
	last_absorbers = []
	for id in _active.keys():
		var b: Dictionary = _active[id]
		if left <= 0.0:
			break
		if b.shield > 0.0:
			var used := minf(b.shield, left)
			b.shield -= used
			left -= used
			if used > 0.0:
				last_absorbers.append(b.def)
			if b.shield <= 0.0:
				_active.erase(id)
				if b.def.break_ability != null:
					broken.append({"def": b.def, "source": int(b.get("source", -1))})
			elif b.def.shield_stacks and float(b.get("shield_per", 0.0)) > 0.0:
				b.stacks = clampi(ceili(b.shield / float(b.shield_per) - 0.001), 1, maxi(b.def.max_stacks, 1))
	return left


## Whether the bearer holds a shield of buff `id` now.
func has_shield(id: StringName, now: float) -> bool:
	return has(id, now) and float(_active[id].get("shield", 0.0)) > 0.0


## The share of buff `id`'s shield still left (0–1), or -1 without that buff.
## Multiplies what is left of shield `id` by `f` (Frost Shard thrown off a Water
## Shield takes its share of the absorb). Returns what is left.
func scale_shield(id: StringName, f: float) -> float:
	if not _active.has(id):
		return 0.0
	var b: Dictionary = _active[id]
	b.shield = maxf(0.0, float(b.get("shield", 0.0)) * f)
	return b.shield


func shield_left(id: StringName, now: float) -> float:
	if not has(id, now):
		return -1.0
	var b: Dictionary = _active[id]
	return clampf(b.shield / b.shield_max, 0.0, 1.0) if float(b.get("shield_max", 0.0)) > 0.0 else 0.0


func shield_total() -> float:
	var t := 0.0
	for id in _active:
		t += _active[id].shield
	return t


## Periodic ticks that are due: [{"buff", "amount", "source", "damage", "damage_type"}].
## Advances them.
func due_ticks(now: float) -> Array:
	var out: Array = []
	for id in _active:
		var b: Dictionary = _active[id]
		while b.tick_amount > 0.0 and b.next_tick <= now + Cooldowns.EPSILON \
				and b.next_tick <= b.expires + Cooldowns.EPSILON:
			var amount: float = b.tick_amount
			if b.def.ramps:
				var n := maxf(1.0, roundf(b.def.duration_seconds / maxf(b.def.tick_seconds, 0.01)))
				b["k"] = int(b.get("k", 0)) + 1
				amount *= 2.0 * minf(float(b.k), n) / (n + 1.0)
			out.append({"buff": id, "amount": amount, "source": b.source,
					"damage": b.tick_damage, "damage_type": b.damage_type})
			b.next_tick += b.def.tick_seconds
	return out


## Heal-over-time ticks only (older callers).
func due_heals(now: float) -> Array:
	return due_ticks(now).filter(func(t): return not t.damage)


## Active buff ids with whether each is a debuff, for frames: [[id, is_debuff, remaining]].
func summary(now: float) -> Array:
	var out: Array = []
	for id in _active:
		if has(id, now):
			out.append([id, _active[id].def.is_debuff, _active[id].expires - now])
	return out
