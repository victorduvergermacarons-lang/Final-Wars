class_name AirSettings
extends RefCounted
## The Air abilities' approved settings (air-physics-abilities.md, bench v9.3): each
## ability's mastery-0 values (s0) and limit (m1). At Air Mastery x a setting is
## s0 + (m1 - s0) x g, g = x / (180 + x). Read by the looks (AirKinds) and by the host's
## air rules (AirHostRules), so both use the same reach, radius and timing.
## Units: cells (16 a tile), cells a frame, frames at 60 a second, px.

const S := {
	&"A01": {"s0": {"str": 3.0, "spd": 2.0, "range": 30.0, "arc": 34.0, "carry": 0.30, "eddy": 0.9},
			"m1": {"str": 4.2, "spd": 2.6, "range": 42.0, "arc": 40.0, "carry": 0.45, "eddy": 1.4}},
	# Wind Fists (A24, a kit move): a small Air Palm on each punch (2026-12-06, user).
	# Stronger and a little longer since the 2026-12-08 playtest (too faint): str 1.6 / 2.2,
	# range 22 / 30 before.
	&"A24": {"s0": {"str": 2.0, "spd": 2.4, "range": 28.0, "arc": 40.0, "carry": 0.2, "eddy": 0.6},
			"m1": {"str": 2.6, "spd": 2.8, "range": 36.0, "arc": 44.0, "carry": 0.3, "eddy": 0.9}},
	&"A02": {"s0": {"spd": 1.8, "cone": 24.0, "range": 44.0, "size": 3.0, "rate": 0.5, "curl": 0.15},
			"m1": {"spd": 2.6, "cone": 30.0, "range": 68.0, "size": 3.8, "rate": 0.7, "curl": 0.25}},
	# Airflow (A25, a kit move): Gust's look, its air flowing while held (2026-12-06, user: it
	# showed nothing).
	&"A25": {"s0": {"spd": 1.8, "cone": 24.0, "range": 52.0, "size": 3.0, "rate": 0.6, "curl": 0.15},
			"m1": {"spd": 2.6, "cone": 30.0, "range": 68.0, "size": 3.8, "rate": 0.8, "curl": 0.25}},
	&"A03": {"s0": {"dur": 10.0, "top": 0.6, "acc": 0.05, "fric": 0.09, "start": 2.0, "burst": 1.2, "puff": 1.6, "puffR": 6.0, "chain": 0.45, "regain": 0.02},
			"m1": {"dur": 10.0, "top": 0.8, "acc": 0.07, "fric": 0.07, "start": 2.4, "burst": 1.5, "puff": 2.4, "puffR": 9.0, "chain": 0.5, "regain": 0.025}},
	&"A22": {"s0": {"str": 2.4, "spd": 2.0, "width": 24.0, "range": 67.0, "cut": 0.8, "gap": 0.4},
			"m1": {"str": 3.2, "spd": 3.33, "width": 30.0, "range": 85.0, "cut": 1.0, "gap": 0.6}},
	&"A04": {"s0": {"spd": 1.6, "R": 3.0, "range": 96.0, "height": 18.0, "dur": 5.0, "spin": 1.6, "heat": 30.0, "cool": 0.08},
			"m1": {"spd": 2.0, "R": 5.5, "range": 112.0, "height": 24.0, "dur": 5.0, "spin": 2.2, "heat": 45.0, "cool": 0.12}},
	&"A07": {"s0": {"draw": 1.2, "rate": 0.25, "rv": 9.0, "left": 0.45, "max": 2.0},
			"m1": {"draw": 1.8, "rate": 0.4, "rv": 12.0, "left": 0.15, "max": 2.0}},
	&"A09": {"s0": {"dur": 12.0, "ball": 2.5, "spin": 2.0, "blow": 0.35, "speed": 0.8, "resp": 0.35, "start": 0.5, "brake": 0.2, "bAcc": 0.012, "bMax": 0.8},
			"m1": {"dur": 12.0, "ball": 3.0, "spin": 3.0, "blow": 0.55, "speed": 1.1, "resp": 0.45, "start": 0.7, "brake": 0.25, "bAcc": 0.018, "bMax": 1.2}},
	&"A17": {"s0": {"str": 2.0, "spd": 0.8, "width": 56.0, "range": 64.0, "rain": 1.0, "gusts": 0.08},
			"m1": {"str": 3.0, "spd": 1.0, "width": 80.0, "range": 88.0, "rain": 2.5, "gusts": 0.15}},
	&"A05": {"s0": {"str": 3.5, "spd": 1.5, "arc": 70.0, "range": 48.0, "thick": 5.0, "carry": 0.35},
			"m1": {"str": 4.6, "spd": 1.8, "arc": 90.0, "range": 72.0, "thick": 6.0, "carry": 0.5}},
	&"A11": {"s0": {"R": 8.0, "spin": 1.8, "push": 0.8, "dur": 4.0},
			"m1": {"R": 10.0, "spin": 2.6, "push": 1.2, "dur": 6.0}},
	&"A14": {"s0": {"dashT": 0.25, "burst": 1.4, "wake": 1.5},
			"m1": {"dashT": 0.2, "burst": 2.0, "wake": 2.2}},
	&"A06": {"s0": {"spin": 2.0, "pull": 0.4, "rc": 4.0, "lift": 0.4, "dur": 2.5},
			"m1": {"spin": 2.8, "pull": 0.6, "rc": 5.0, "lift": 0.6, "dur": 3.5}},
	&"A16": {"s0": {"pull": 0.9, "rc": 5.0, "lift": 1.0, "spin": 0.25, "dur": 2.5},
			"m1": {"pull": 1.2, "rc": 6.5, "lift": 1.4, "spin": 0.35, "dur": 3.5}},
	&"A12": {"s0": {"rv": 10.0, "push": 0.6, "left": 0.1, "dur": 3.0},
			"m1": {"rv": 13.0, "push": 0.8, "left": 0.0, "dur": 4.0}},
	&"A19": {"s0": {"dur": 10.0, "height": 22.0, "top": 1.0, "acc": 0.02, "drag": 0.015, "swoop": 12.0, "trail": 1.2, "down": 0.5, "lag": 0.3, "rev": 0.15},
			"m1": {"dur": 10.0, "height": 28.0, "top": 1.3, "acc": 0.025, "drag": 0.012, "swoop": 16.0, "trail": 1.8, "down": 0.8, "lag": 0.25, "rev": 0.2}},
	&"A10": {"s0": {"spin": 2.6, "pull": 0.7, "rc": 3.5, "lift": 0.7, "dur": 4.0, "drift": 0.08, "dragK": 0.012, "dragMax": 0.5},
			"m1": {"spin": 3.4, "pull": 1.0, "rc": 4.5, "lift": 1.0, "dur": 5.5, "drift": 0.10, "dragK": 0.015, "dragMax": 0.7}},
	&"A13": {"s0": {"str": 2.2, "spd": 1.2, "range": 42.0, "spin": 1.2, "rings": 2.0, "gap": 0.25, "carry": 0.3},
			"m1": {"str": 2.8, "spd": 1.5, "range": 64.0, "spin": 1.4, "rings": 2.0, "gap": 0.2, "carry": 0.45}},
	&"A18": {"s0": {"R": 10.0, "ring": 1.5, "str": 2.0, "down": 0.8, "rim": 0.8, "dur": 2.5},
			"m1": {"R": 14.0, "ring": 1.8, "str": 2.8, "down": 1.2, "rim": 1.1, "dur": 3.5}},
	&"A20": {"s0": {"dur": 10.0, "top": 0.6, "acc": 0.05, "fric": 0.09, "start": 2.0, "burst": 1.2, "puff": 1.6, "puffR": 6.0, "feath": 0.3, "chain": 0.45, "regain": 0.02},
			"m1": {"dur": 10.0, "top": 0.8, "acc": 0.07, "fric": 0.07, "start": 2.4, "burst": 1.5, "puff": 2.4, "puffR": 9.0, "feath": 0.6, "chain": 0.5, "regain": 0.025}},
	&"A15": {"s0": {"R": 40.0, "spin": 1.6, "gusts": 0.1, "rain": 1.0, "dur": 2.5},
			"m1": {"R": 56.0, "spin": 2.2, "gusts": 0.15, "rain": 1.6, "dur": 3.5}},
	&"A21": {"s0": {"R": 40.0, "spin": 1.6, "gusts": 0.1, "rain": 1.0, "dur": 2.5, "eyePull": 1.2, "inward": 0.16, "orbit": 0.9, "eyeT": 1.0, "stun": 1.5},
			"m1": {"R": 56.0, "spin": 2.2, "gusts": 0.15, "rain": 1.6, "dur": 3.5, "eyePull": 1.8, "inward": 0.2, "orbit": 1.3, "eyeT": 1.0, "stun": 2.5}},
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
