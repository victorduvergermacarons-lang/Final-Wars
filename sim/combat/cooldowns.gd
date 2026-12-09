class_name Cooldowns
extends RefCounted
## One actor's timers: per-ability cooldowns, the global cooldown (GCD) and the
## step cooldown. Times are absolute sim-clock seconds passed in by the caller,
## so state is plain data that can be replicated and tested deterministically.
## Each timer remembers its start and duration so the UI can draw sweeps.

## Absorbs float drift from accumulating fixed ticks (e.g. 20 × 0.05 ≠ 1.0).
const EPSILON := 0.000001

var _abilities := {} # StringName -> Vector2(start, duration)
## Abilities with charges: key -> [Vector2(start, duration) per recharging charge].
var _charges := {}
var _gcd := Vector2.ZERO


## Whether `ability` is off its own cooldown (or has a charge left, when
## `max_charges` > 1) and, if it uses the GCD and `check_gcd`, off the GCD.
func can_use(ability: AbilityDef, now: float, max_charges: int = 1, check_gcd: bool = true) -> bool:
	if check_gcd and ability.on_gcd and gcd_remaining(now) > 0.0:
		return false
	if max_charges > 1:
		return charges_left(ability.cooldown_key(), max_charges, now) > 0
	return ability_remaining(ability.cooldown_key(), now) <= 0.0


## Starts the ability's cooldown (× `multiplier`, e.g. haste) and, if it uses the
## GCD and `gcd_seconds` > 0, the GCD. With charges, one charge starts recharging
## after the ones already recharging.
## `gcd_multiplier` (default: `multiplier`) for the GCD alone: a tree's own cooldown
## buff (Solar Zenith) leaves the GCD as it is.
func trigger(ability: AbilityDef, now: float, gcd_seconds: float, multiplier: float = 1.0, max_charges: int = 1,
		gcd_multiplier: float = -1.0) -> void:
	var key := ability.cooldown_key()
	var duration := ability.cooldown_seconds * multiplier
	if max_charges > 1 and duration > 0.0:
		var timers: Array = _charges.get(key, []).filter(func(t): return _remaining(t, now) > 0.0)
		var start := now
		if not timers.is_empty():
			start = maxf(now, timers.back().x + timers.back().y)
		timers.append(Vector2(start, duration))
		_charges[key] = timers
		# The sweep shows the next charge when none are left.
		if timers.size() >= max_charges:
			_abilities[key] = Vector2(now, timers[0].x + timers[0].y - now)
		else:
			_abilities.erase(key)
	elif duration > 0.0:
		_abilities[key] = Vector2(now, duration)
	for other in ability.locks_cooldowns:
		var secs := float(ability.locks_cooldowns[other]) * multiplier
		if secs > ability_remaining(StringName(other), now):
			_abilities[StringName(other)] = Vector2(now, secs)
	if ability.on_gcd and gcd_seconds > 0.0:
		_gcd = Vector2(now, gcd_seconds * (multiplier if gcd_multiplier < 0.0 else gcd_multiplier))


## Charges available now (abilities with charges).
func charges_left(key: StringName, max_charges: int, now: float) -> int:
	var recharging: int = _charges.get(key, []).filter(func(t): return _remaining(t, now) > 0.0).size()
	return maxi(max_charges - recharging, 0)


## Ends the cooldown of `key` (and any charges recharging): ready at once.
func clear(key: StringName) -> void:
	_abilities.erase(key)
	_charges.erase(key)


func ability_remaining(id: StringName, now: float) -> float:
	return _remaining(_abilities.get(id, Vector2.ZERO), now)


## 1.0 right after use, falling to 0.0 when ready. For cooldown sweeps.
func ability_fraction(id: StringName, now: float) -> float:
	return _fraction(_abilities.get(id, Vector2.ZERO), now)


func gcd_remaining(now: float) -> float:
	return _remaining(_gcd, now)


func gcd_fraction(now: float) -> float:
	return _fraction(_gcd, now)


## Starts only the GCD (a cast time holds it while casting).
func trigger_gcd(now: float, seconds: float) -> void:
	_gcd = Vector2(now, seconds)


## The GCD timer as it stands (start, seconds), to put back with restore_gcd.
func gcd_timer() -> Vector2:
	return _gcd


func restore_gcd(timer: Vector2) -> void:
	_gcd = timer


## Plain-data form for replication.
func to_dict() -> Dictionary:
	var abilities := {}
	for id in _abilities:
		abilities[id] = [_abilities[id].x, _abilities[id].y]
	var charges := {}
	for id in _charges:
		charges[id] = _charges[id].map(func(t): return [t.x, t.y])
	return {
		"abilities": abilities,
		"gcd": [_gcd.x, _gcd.y],
		"charges": charges,
	}


static func from_dict(d: Dictionary) -> Cooldowns:
	var c := Cooldowns.new()
	var abilities: Dictionary = d.get("abilities", {})
	for id in abilities:
		c._abilities[StringName(id)] = Vector2(abilities[id][0], abilities[id][1])
	var gcd: Array = d.get("gcd", [0.0, 0.0])
	c._gcd = Vector2(gcd[0], gcd[1])
	var charges: Dictionary = d.get("charges", {})
	for id in charges:
		c._charges[StringName(id)] = charges[id].map(func(t): return Vector2(t[0], t[1]))
	return c


static func _remaining(timer: Vector2, now: float) -> float:
	var r := timer.x + timer.y - now
	return r if r > EPSILON else 0.0


static func _fraction(timer: Vector2, now: float) -> float:
	if timer.y <= 0.0:
		return 0.0
	return clampf(_remaining(timer, now) / timer.y, 0.0, 1.0)
