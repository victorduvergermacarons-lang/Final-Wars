extends EarthKind
## Earth Leap (approved at both ends): held, the landing moves forward (full after
## 0.33 s); released, bend_leap plays and the hero takes off on its frame 3
## (11 frames later), cracking the ground at the limit; it flies in an arc
## (higher and with a dust trail toward the limit) and crashes down: the tiles lift
## in a ring (1.8 tiles, 2.7 at the limit: a full level near), cracks burst (6,
## 10 at the limit), dust, chunks thrown out and a shake. The host moves the hero
## (a 0.4 s leap); this lifts it as drawn (`lift_of`).

const TAKEOFF := 11 # frames after the release: bend_leap frame 3
const FLIGHT := 24 # frames: the host's leap (0.4 s)

var _up := -1
var _land := -1
var _lift := 0.0


func step() -> void:
	if rel >= 0 and _up < 0:
		_up = rel + TAKEOFF
	if t == _up:
		var z := level_px(from)
		dust_at(from, z, 0.5 * (1.0 + 1.2 * g), Vector2.ZERO, "tile")
		if p.takeoff > 0.0:
			var c := cracks()
			c.spawn(from.x, from.y, {"n": roundi(2 + 3 * g), "len": 0.4 + 0.4 * g, "stamp": 1.5 + g})
			c.open()
			for k in roundi(2 + 4 * g):
				pebble_at(from + Vector2((r.randf() - 0.5) * 8.0, (r.randf() - 0.5) * 8.0), z, 2.0)
	if _up >= 0 and _land < 0 and t >= _up:
		var q := minf(1.0, float(t - _up) / FLIGHT)
		var dist := from.distance_to(to)
		_lift = sin(q * PI) * (14.0 + dist * 0.12 + p.arc)
		var at := from.lerp(to, q)
		if g > 0.0 and q < 1.0 and (t - _up) % 4 == 0:
			sim.add_puff(at.x, at.y, ground(at) + _lift + 6.0, (1.2 + 1.6 * g) * EarthSim.P.damt, 24.0, 0, 0, 0.02)
		if q >= 1.0:
			_land = t
			_lift = 0.0
			_crash()
	if _land >= 0 and t > _land + maxi(roundi((EarthSim.P.crstay + EarthSim.P.crrec) * 60.0) + 40, 170):
		done = true
	if t > 900:
		done = true
	super.step()


func _crash() -> void:
	var z := ground(to)
	sim.add_shock({"x": to.x, "y": to.y, "l0": roundf(p.lift), "l1": roundf(p.lift_far), "reach": p.ring})
	var c := cracks()
	c.spawn(to.x, to.y, {"n": roundi(p.cracks), "len": p.crack_len, "stamp": p.stamp, "w": 1.5 + 0.4 * g})
	c.open()
	dust_at(to, z, 0.65 * p.dust, Vector2.ZERO, "impact")
	shake(EarthSim.P.shake * p.shake)
	for k in roundi(p.chunks):
		var a := r.randf() * TAU
		var r2 := 8.0 + r.randf() * 10.0
		var v := Vector2.from_angle(a)
		shatter_at(EarthSim.rock_shape(r, 7), to + v * r2, z + 2.0, 1.8 + 1.6 * g, 2, 0.7 + 0.4 * g, v * 0.5, 1.3)


## Art px the caster is drawn up (the arc of the leap).
func lift_of(actor_id: int) -> float:
	return _lift if actor_id == caster_id else 0.0
