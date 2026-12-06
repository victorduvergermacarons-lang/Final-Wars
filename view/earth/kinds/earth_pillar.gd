extends EarthKind
## Raise Pillar (approved, earth bench): while charging, cracks open round the tile
## in front every 0.2 s and it rumbles; on release (after the punch starts) the tile
## rises a level every 6 frames, easing out, overshooting a pixel, with dust,
## pebbles and a light shake at each level, rubble tumbling off its front edge.
## When its time is up (the host's terrain_end) it sinks back over 24 frames.
## How high comes from the host (one level, two from Earth Mastery 500, more charged).

var tile := Vector2i.ZERO
var _h0 := 0.0
var _levels := 0
var _rise := -1
var _top_end := -1
var _down := -1


func step() -> void:
	if t == 0:
		tile = EarthSim.tile_of(to.x, to.y)
		_h0 = level_px(EarthSim.cell_of_tile(tile))
	var c := EarthSim.cell_of_tile(tile)
	base.clear()
	jit.clear()
	if rel < 0 and t % 12 == 0:
		cracks().spawn(c.x, c.y, {"n": 2, "len": 0.35, "stamp": 2.0 if t == 0 else 0.0})
	if rel < 0:
		jit[tile] = true
	if rel >= 0 and _rise < 0:
		_rise = rel + 5
		for s in sim.crack_sets:
			if s.r == r:
				s.open(rel)
	if _rise >= 0 and t >= _rise and _top_end < 0:
		if _levels == 0:
			_levels = maxi(1, roundi((level_px(c) - _h0) / 8.0))
		var T := t - _rise
		var per := 6
		var tot := _levels * per
		var k := minf(1.0, float(T) / tot)
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		var want := roundf(_levels * 8.0 * e) + (1.0 if T >= tot and T < tot + 3 else 0.0)
		base[tile] = want - (level_px(c) - _h0)
		if T % per == 0 and T < tot:
			dust_at(c, _h0, 0.9, Vector2.ZERO, "tile")
			for q in 3:
				pebble_at(c + Vector2(-6.0 + r.randf() * 12.0, -6.0 + r.randf() * 12.0), _h0 + want, 2.0)
			shake(EarthSim.P.shake * 0.4)
		if T == tot + 3:
			base.erase(tile)
			_top_end = t
			for q in 4:
				var at := c + dir * 7.0 + Vector2(-dir.y, dir.x) * (-6.0 + q * 4.0)
				sim.add_grit({"x": at.x, "y": at.y, "z": _h0 + _levels * 8.0, "vx": dir.x * 0.2 - dir.y * 0.1,
						"vy": dir.y * 0.2 + dir.x * 0.1, "vz": 0.2, "c": EarthSim.ROCK[2], "L": 40.0})
	if _down >= 0:
		var k2 := minf(1.0, float(t - _down) / 24.0)
		var want2 := roundf(_levels * 8.0 * (1.0 - k2))
		base[tile] = want2 - (level_px(c) - _h0)
		if (t - _down) % 8 == 0 and k2 < 1.0:
			dust_at(c, _h0 + want2, 0.6, Vector2.ZERO, "tile")
		if k2 >= 1.0:
			done = true
	if t > 60 * 60:
		done = true
	super.step()


## Its tile came down on the host (terrain_end): sink over 24 frames.
func ended(tiles: Array) -> void:
	if _down < 0 and tiles.has(tile):
		_down = t


func moved_away() -> void:
	# Slid off by a punch: the slide plays from here.
	done = true
