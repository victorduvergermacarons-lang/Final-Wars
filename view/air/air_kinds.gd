class_name AirKinds
extends RefCounted
## The Air abilities' looks (air physics): each ability's run() of air-ability-reference.html,
## adding its fronts and elements to the AirField. Settings at Air Mastery x blend the
## approved mastery-0 values toward the limit by g = x / (180 + x).
## Phase 1: Air Palm, Gust (held), Air Blast and Vortex; their settings move into the
## ability data in phase 3.

const S := {
	&"A01": {"s0": {"str": 3.0, "spd": 2.0, "range": 30.0, "arc": 34.0, "carry": 0.30, "eddy": 0.9},
			"m1": {"str": 4.2, "spd": 2.6, "range": 42.0, "arc": 40.0, "carry": 0.45, "eddy": 1.4}},
	&"A02": {"s0": {"spd": 1.8, "cone": 24.0, "range": 44.0, "size": 3.0, "rate": 0.5, "curl": 0.15},
			"m1": {"spd": 2.6, "cone": 30.0, "range": 68.0, "size": 3.8, "rate": 0.7, "curl": 0.25}},
	&"A05": {"s0": {"str": 3.5, "spd": 1.5, "arc": 70.0, "range": 48.0, "thick": 5.0, "carry": 0.35},
			"m1": {"str": 4.6, "spd": 1.8, "arc": 90.0, "range": 72.0, "thick": 6.0, "carry": 0.5}},
	&"A06": {"s0": {"spin": 2.0, "pull": 0.4, "rc": 4.0, "lift": 0.4, "dur": 2.5},
			"m1": {"spin": 2.8, "pull": 0.6, "rc": 5.0, "lift": 0.6, "dur": 3.5}},
}


static func growth(mastery: float) -> float:
	return maxf(mastery, 0.0) / (180.0 + maxf(mastery, 0.0))


## The settings of an ability at this Air Mastery.
static func settings(id: StringName, mastery: float) -> Dictionary:
	var d: Dictionary = S.get(id, {})
	if d.is_empty():
		return {}
	var g := growth(mastery)
	var out := {}
	for k in d.s0:
		out[k] = float(d.s0[k]) + (float(d.m1[k]) - float(d.s0[k])) * g
	return out


static func has(id: StringName) -> bool:
	return S.has(id)


## Starts an ability's air: `from` the caster's cell (world cells), `to` the aim's,
## `side` the caster's side for the viewer. A held ability (Gust) puffs while
## `held.call()` is true. Returns the cast's state.
static func start(air: AirField, id: StringName, from: Vector2, to: Vector2, mastery: float, side := 1.0,
		held: Callable = Callable(), caster_id := -1, aim: Callable = Callable()) -> Dictionary:
	var P := settings(id, mastery)
	var a := (to - from).angle() if to.distance_to(from) > 0.01 else 0.0
	var c := {"id": id, "P": P, "a": a, "from": from, "to": to, "side": side, "ct": 0, "rng": RandomNumberGenerator.new()}
	(c.rng as RandomNumberGenerator).seed = hash([id, from, to])
	var hand := from + Vector2(cos(a), sin(a)) * 3.0
	# Push abilities turn enemy flame back (in their first frames, or while held: air physics phase 2).
	if id in [&"A01", &"A05"]:
		air.add_push({"caster_id": caster_id, "from": from, "angle": a, "side": side, "mode": 1.0})
	elif id == &"A02":
		air.add_push({"caster_id": caster_id, "from": from, "angle": a, "side": side, "mode": 1.0, "held": held, "aim": aim})
	match id:
		&"A01":
			air.add_front({"ox": hand.x, "oy": hand.y, "a": a, "c": P.spd, "th": 3.0, "s0": P.str, "range": P.range,
					"span": P.arc * PI / 360.0, "carry": P.carry, "wake": 0.2, "side": side})
			var life := maxi(1, roundi(P.range / (P.spd * 0.6)))
			for sg in [-1.0, 1.0]:
				air.add_el({"k": "vort", "x": hand.x - sin(a) * 2.5 * sg, "y": hand.y + cos(a) * 2.5 * sg, "gam": -sg * P.eddy, "rc": 2.0,
						"dx": cos(a) * P.spd * 0.6, "dy": sin(a) * P.spd * 0.6, "life": life, "fin": 4, "fout": 18, "side": side})
		&"A02":
			air.runners.append(func(_f: int) -> bool:
				if not held.is_valid() or not bool(held.call()):
					return false
				var rng: RandomNumberGenerator = c.rng
				var aa := float(aim.call()) if aim.is_valid() else float(c.a)
				var hnd: Vector2 = c.from + Vector2(cos(aa), sin(aa)) * 3.0
				var n: float = P.rate
				while n > 0.0:
					if n < 1.0 and rng.randf() > n:
						break
					n -= 1.0
					var ang: float = aa + (rng.randf() - 0.5) * float(P.cone) * PI / 180.0
					var v: Vector2 = Vector2(cos(ang), sin(ang)) * float(P.spd)
					air.add_el({"k": "blob", "x": hnd.x + v.x, "y": hnd.y + v.y, "vx": v.x, "vy": v.y, "dx": v.x, "dy": v.y, "str": 1.0,
							"rc": P.size, "gam": (rng.randf() - 0.5) * 2.0 * P.curl, "life": maxi(1, roundi(P.range / P.spd)),
							"fin": 4, "fout": 14, "side": side})
				return true)
		&"A05":
			air.add_front({"ox": hand.x, "oy": hand.y, "a": a, "c": P.spd, "th": P.thick, "s0": P.str, "range": P.range,
					"span": P.arc * PI / 360.0, "wake": 0.3, "carry": P.carry, "side": side})
		&"A06":
			air.add_el({"k": "vort", "x": to.x, "y": to.y, "gam": P.spin, "q": -P.pull, "rc": P.rc, "lift": P.lift,
					"life": maxi(1, roundi(P.dur * 60.0)), "vis": "vortex", "side": side})
	return c
