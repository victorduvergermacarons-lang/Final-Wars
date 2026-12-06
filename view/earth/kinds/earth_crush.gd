extends EarthKind
## The shared physics on their own (earth-physics-abilities.md: debris, shockwave,
## cracks, dust, approved 2026-12-05), as the physics demos' Boulder Crush: a 9 px
## rock drops onto the aimed point and breaks into 7 chunks; the tiles heave in a
## ring (8 px next to it, 1 px at 3.5 tiles); 7 cracks 1.6 tiles long snap open
## at 4× speed, stay 0.2 s and seal from the tips; 9 impact puffs; a 2 px shake.
## Used by the earth bench (phase 1), no ability plays it.

var _shape: PackedVector2Array
var _z := 0.0
var _vz := 0.0


func step() -> void:
	if t == 0:
		_shape = EarthSim.rock_shape(r, 9)
		_z = ground(to) + 70.0
		_vz = 0.0
	if not rocks.is_empty() or t == 0:
		_vz -= 0.14
		_z += _vz
		var g := ground(to)
		if _z <= g:
			rocks.clear()
			shatter_at(_shape, to, g, 9.0, int(EarthSim.P.chunks), float(EarthSim.P.spray), Vector2.ZERO, 1.0)
			dust_at(to, g, 1.0, Vector2.ZERO, "impact")
			var c := cracks()
			c.spawn(to.x, to.y, {"n": 7, "len": 1.6, "sp": 16.0, "stamp": 2.6, "w": 1.5})
			c.open()
			sim.add_shock({"x": to.x, "y": to.y, "l0": 8.0, "l1": 1.0, "reach": 3.5})
			shake(EarthSim.P.shake)
			_z = -1.0
		else:
			rocks = [{"shape": _shape, "x": to.x, "y": to.y, "z": _z, "sc": 9.0, "a": t * 0.05, "seed": 11}]
	if t > 360:
		done = true
	super.step()
