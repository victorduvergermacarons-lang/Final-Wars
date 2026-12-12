extends EarthKind
## Boulder Crush (2026-12-12, the user's Earth plan): held, a boulder rises from the
## hero, drifts over the area it will hit and grows with the hold; let go, it flies up over its target and hovers
## there, following it (the host's hit follows it too), then slams down when the
## host's hit lands (the ability's 1 s telegraph): it breaks into chunks, the tiles
## heave in a ring, cracks snap open and the screen shakes, as the bench's Boulder
## Crush (earth_crush.gd).

const LAND := 60 # frames after the release: the host's hit (telegraph_seconds 1.0)
const FALL := 12 # frames of the drop, the last ones before LAND
const MOVE := 14 # frames to fly from over the hero to over the target
const OVER_HERO := 30.0 # art px above the hero's feet while held
const HOVER := 34.0 # art px above the target's feet (about 4 levels)

var _shape: PackedVector2Array
var _pos := Vector2.ZERO # cells
var _z := 0.0
var _sc := 6.0
var _a := 0.0
var _landed := false
var _start := Vector2.ZERO
var _start_z := 0.0


func step() -> void:
	if t == 0:
		_shape = EarthSim.rock_shape(r, 10)
		_pos = from
		_z = ground(from) + OVER_HERO
	_a += 0.03
	var s := since_rel()
	if s < 0:
		# Held: rises over the hero, then hangs over the area it will hit, growing
		# (2026-12-12, user): the nearest enemy in reach, as the red aim area picks it.
		var hero = fx.actors.get(caster_id)
		if hero != null:
			var goal := EarthSim.cells(_held_point(hero))
			if t == 0:
				_pos = EarthSim.cells(hero.move.pos)
			_pos = _pos.lerp(goal, 0.15)
		_sc = lerpf(5.0, 14.0, clampf(float(t) / 60.0, 0.0, 1.0))
		_z = lerpf(_z, ground(_pos) + HOVER + _sc * 0.5, 0.15)
		if t % 9 == 0:
			pebble_at(_pos, ground(_pos), 1.0)
	elif not _landed:
		var goal := to
		var followed = fx.actors.get(target_id)
		if followed != null and followed.alive:
			goal = EarthSim.cells(followed.move.pos)
			to = goal
		var sc_goal := 7.0 + 7.0 * clampf(size, 0.0, 1.0)
		_sc = lerpf(_sc, sc_goal, 0.2)
		if s == 0:
			_start = _pos
			_start_z = _z
		var hover_z := ground(goal) + HOVER
		if s < MOVE:
			var q := float(s) / MOVE
			_pos = _start.lerp(goal, q * q * (3.0 - 2.0 * q))
			_z = lerpf(_start_z, hover_z, q) + sin(q * PI) * 10.0
		elif s < LAND - FALL:
			_pos = goal
			_z = hover_z + sin(float(s) * 0.25) * 1.5
		else:
			_pos = goal
			var q := clampf(float(s - (LAND - FALL)) / FALL, 0.0, 1.0)
			_z = lerpf(hover_z, ground(goal), q * q)
			_a += 0.12
			if s >= LAND:
				_land()
	if _landed:
		rocks = []
	else:
		rocks = [{"shape": _shape, "x": _pos.x, "y": _pos.y, "z": _z, "sc": _sc, "a": _a, "seed": 31}]
	if t > LAND + 420 or (rel < 0 and t > 900):
		done = true
	super.step()


## Where the held boulder will fall (grid point), as PlayerInput.aim_point_for "enemy":
## the nearest enemy within the ability's reach + 2 tiles, else 3 tiles ahead.
func _held_point(hero) -> Vector2:
	var ab: AbilityDef = ContentDB.abilities.get(ability)
	var reach := float(ab.max_range) if ab != null else 6.0
	if ab != null and ab.hitbox != null:
		reach = maxf(reach, ab.hitbox.reach)
	var best = null
	for a in fx.actors.values():
		if a == null or not a.alive or a.evading or not hero.is_hostile_to(a):
			continue
		var d: float = a.move.pos.distance_to(hero.move.pos)
		if d <= reach + 2.0 and (best == null or d < best.move.pos.distance_to(hero.move.pos)):
			best = a
	if best != null:
		return best.move.pos
	return hero.move.pos + hero.facing_vector() * minf(reach, 3.0)


func _land() -> void:
	_landed = true
	var g0 := ground(_pos)
	shatter_at(_shape, _pos, g0, _sc, int(EarthSim.P.chunks) + 3, float(EarthSim.P.spray) * 1.2, Vector2.ZERO, 1.2)
	dust_at(_pos, g0, 1.0 + size * 0.6, Vector2.ZERO, "impact")
	var c := cracks()
	c.spawn(_pos.x, _pos.y, {"n": 7 + roundi(size * 3.0), "len": 1.2 + 1.0 * size, "sp": 16.0, "stamp": 2.6, "w": 1.5})
	c.open()
	sim.add_shock({"x": _pos.x, "y": _pos.y, "l0": 8.0, "l1": 1.0, "reach": 2.5 + 1.5 * size})
	shake(EarthSim.P.shake * (1.0 + size))


func cancel() -> void:
	# Let go too early or refused: the rock drops where it hung.
	if rel < 0:
		shatter_at(_shape, _pos, _z, _sc, 4, 0.4, Vector2.ZERO, 0.5)
	super.cancel()
