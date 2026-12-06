extends EarthKind
## Seismic Blast (approved, the Quake ultimate): the 9 tiles 2 ahead rumble for 1 s
## (cracks opening, pebbles hopping, twice as often at the limit) while the hero
## winds up; on bend_slam's frame 7 they heave up for 0.8 s, each a frame or two
## after the centre: 1 level (8 px) at Earth Mastery 0, 2 levels (16 px) at the
## limit. Chunks fly off the 4 corners (all 8 edges from the middle of the scale),
## an impact cloud, a big shake, and toward the limit a heave ring round the area.

const SLAM := 60 # frames: the host's 1 s telegraph

var centre := Vector2i.ZERO
var _h0 := {}
var _set: EarthCracks


func _tiles() -> Array:
	var out := []
	for j in range(-1, 2):
		for i in range(-1, 2):
			out.append(centre + Vector2i(i, j))
	return out


func step() -> void:
	if t == 0:
		centre = EarthSim.tile_of(to.x, to.y)
		for tile in _tiles():
			_h0[tile] = level_px(EarthSim.cell_of_tile(tile))
		var c0 := EarthSim.cell_of_tile(centre)
		_set = cracks()
		_set.spawn(c0.x, c0.y, {"n": roundi(p.cracks), "len": p.crack_len, "stamp": p.stamp, "sp": 1.2, "w": p.crack_w})
	var c := EarthSim.cell_of_tile(centre)
	base.clear()
	jit.clear()
	if t < SLAM:
		for tile in _tiles():
			jit[tile] = true
		if t > 0 and t % maxi(1, roundi(p.pebble_every)) == 0:
			pebble_at(c + Vector2(-20.0 + r.randf() * 40.0, -20.0 + r.randf() * 40.0), float(_h0[centre]), p.pebbles)
	if t == SLAM:
		shake(EarthSim.P.shake * p.shake)
		_set.open(t + 60)
		var z := float(_h0[centre])
		var edges := [[-1, -1], [1, -1], [-1, 1], [1, 1]]
		if g >= 0.5:
			edges += [[0, -1], [-1, 0], [1, 0], [0, 1]]
		for e in edges:
			var v := Vector2(e[0], e[1])
			var at := c + v * 24.0
			shatter_at(EarthSim.rock_shape(r, 8), at, z + 4.0, p.chunk_px + 1.5 * r.randf(), roundi(p.chunks),
					0.7 + 0.4 * g, v * 0.35, 1.3 + 0.4 * g)
			if g > 0.5:
				dust_at(at, z + 4.0, 0.35 * g, Vector2.ZERO, "impact")
		dust_at(c, z + 8.0, p.dust, Vector2.ZERO, "impact")
		if p.ring > 0.5 and not fx.low:
			sim.add_shock({"x": c.x, "y": c.y, "l0": roundf(p.ring), "l1": 1.0, "reach": 2.7})
	if t >= SLAM:
		var T := t - SLAM
		var lift := roundf(p.lift)
		for tile: Vector2i in _tiles():
			var dd := maxi(absi(tile.x - centre.x), absi(tile.y - centre.y))
			var T2 := T - dd * 2
			var h := 0.0
			if T2 >= 0 and T2 < 4:
				h = lift * T2 / 4.0 + (1.0 if T2 == 3 else 0.0)
			elif T2 >= 4 and T2 < 48:
				h = lift
			elif T2 >= 48 and T2 < 54:
				h = lift * (1.0 - (T2 - 48) / 6.0)
			var cc := EarthSim.cell_of_tile(tile)
			if T2 == 54:
				dust_at(cc, float(_h0[tile]), 0.7 * (1.0 + 0.6 * g), Vector2.ZERO, "tile")
			var off := roundf(h) - (level_px(cc) - float(_h0[tile]))
			if off != 0.0:
				base[tile] = off
		if T > 160:
			done = true
	super.step()
