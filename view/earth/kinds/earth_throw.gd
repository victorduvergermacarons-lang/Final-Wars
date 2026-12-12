extends EarthKind
## Rock Throw (provisional, earth bench): held, a full-size rock (9 px, 12 at the
## limit) pops out of the ground 0.27 s into the hold, cracking the spot and
## throwing pebbles, rises under the approved gravity (0.14 px a frame²) to about
## shoulder height (24 px, 28 at the limit) and falls; at full hold the punch
## meets it at waist height (12 px) and hurls it at the aim in a 0.3 s arc. It
## breaks into 7 chunks (up to 11) with a dust cloud; toward the limit it trails
## dust, raises an impact cloud and shakes the screen.

const G := 0.14
const T0 := 16 # frames into the hold: the rock pops out
const THROW_AFTER := 9 # frames after the release: earth_punch's strike (frame 3 at 20 fps)
const FLIGHT := 18 # frames: the host's lob (0.3 s)

var _shape: PackedVector2Array
var _rock := {}
var _home := Vector2.ZERO
var _z0 := 0.0
var _vz0 := 0.0
var _pop := -1
var _throw := -1
var _start := {}
var _end := -1
## A straight throw (2026-12-12): no arc, it flies _flight frames to where the host says it stops.
var _straight := false
var _flight := float(FLIGHT)


func setup(p_fx, p_look: EarthLookDef, ev: Dictionary) -> void:
	super.setup(p_fx, p_look, ev)
	_read(ev)


func release(ev: Dictionary) -> void:
	super.release(ev)
	_read(ev)


func _read(ev: Dictionary) -> void:
	if ev.get("straight", false):
		_straight = true
		_flight = maxf(4.0, float(ev.get("flight", 0.3)) * 60.0)


func step() -> void:
	var sc: float = p.rock_px
	if t == 0:
		_shape = EarthSim.rock_shape(r, 9)
		_home = local(5.0, -7.0)
		_z0 = -sc * 0.9
		_vz0 = sqrt(2.0 * G * (p.peak - _z0))
	if _pop < 0 and (t == T0 or (rel >= 0 and t >= rel)):
		_pop = t
		var z := level_px(_home)
		var c := cracks()
		c.spawn(_home.x, _home.y, {"n": roundi(p.pop_cracks), "len": p.pop_crack_len, "stamp": p.pop_stamp})
		c.open()
		dust_at(_home, z, 0.6 * (1.0 + g), Vector2.ZERO, "tile")
		for k in roundi(p.pop_pebbles):
			pebble_at(_home + Vector2((r.randf() - 0.5) * 8.0, (r.randf() - 0.5) * 8.0), z, 2.0)
		for k in roundi(p.pop_chunks):
			shatter_at(EarthSim.rock_shape(r, 7), _home + Vector2((r.randf() - 0.5) * 10.0, (r.randf() - 0.5) * 10.0), z,
					1.6 + 1.2 * g, 2, 0.7, Vector2.ZERO, 1.4)
		shake(EarthSim.P.shake * 0.4 * g)
	var base_z := level_px(_home)
	if _pop >= 0 and _throw < 0 and _end < 0:
		var T := float(t - _pop)
		var z := _z0 + _vz0 * T - 0.5 * G * T * T
		_rock = {"x": _home.x, "y": _home.y, "z": base_z + maxf(_z0, z), "sc": sc, "a": T * 0.05, "clip": z < sc,
				"seed": 23}
		if T > 0.0 and T < 10.0 and int(T) % 4 == 1:
			dust_at(_home, base_z, 0.3, Vector2.ZERO, "tile")
	if rel >= 0 and _throw < 0 and t >= rel + THROW_AFTER and not _rock.is_empty():
		_throw = t
		_start = {"x": _rock.x, "y": _rock.y, "z": maxf(base_z + 4.0, _rock.z)}
	if _throw >= 0 and _end < 0:
		var q := minf(1.0, float(t - _throw) / _flight)
		var goal_z := ground(to) + 14.0
		_rock.clip = false
		_rock.x = lerpf(_start.x, to.x, q)
		_rock.y = lerpf(_start.y, to.y, q)
		_rock.z = lerpf(_start.z, goal_z, q) + (0.0 if _straight else sin(q * PI) * 12.0)
		_rock.a += 0.25
		if g > 0.0 and (t - _throw) % 3 == 1:
			sim.add_puff(_rock.x, _rock.y, _rock.z, (1.5 + 1.5 * g) * EarthSim.P.damt * p.trail, 26.0, 0, 0, 0.03)
		if q >= 1.0:
			shatter_at(_shape, Vector2(_rock.x, _rock.y), _rock.z, sc, roundi(p.chunks), EarthSim.P.spray * p.spray,
					dir * 0.9, 1.0)
			dust(_rock.x, _rock.y, _rock.z, 0.6 * p.dust, -dir.x, -dir.y, "hit")
			if p.impact > 0.25:
				dust(_rock.x, _rock.y, ground(to), p.impact, 0, 0, "impact")
			shake(EarthSim.P.shake * p.shake)
			_rock = {}
			_end = t
	rocks = [] if _rock.is_empty() else [{"shape": _shape, "x": _rock.x, "y": _rock.y, "z": _rock.z, "sc": sc,
			"a": _rock.a, "clip": _rock.get("clip", false), "seed": 23}]
	if (_end >= 0 and t > _end + 160) or t > 900:
		done = true
	super.step()


func cancel() -> void:
	# Let go too early or refused: the rock drops back where it rose.
	if rel < 0 and not _rock.is_empty():
		shatter_at(_shape, Vector2(_rock.x, _rock.y), _rock.z, p.rock_px, 4, 0.4, Vector2.ZERO, 0.5)
	super.cancel()
