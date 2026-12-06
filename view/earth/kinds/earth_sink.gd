extends EarthKind
## Sinkhole (approved): the tile 2 ahead rumbles from 10 frames after the press,
## cracks opening round it, pebbles hopping; at 0.47 s (the host's hit) it sinks:
## 1 level (8 px) at Earth Mastery 0 to 2 levels (16 px) at the limit, with a ring
## of dust and a shake. Its cracks stay open until the ground comes back up (the
## host's 2 s), then it rises over 20 frames. Depth is look only: the map's own
## change is 1 level (none on ground at level 0, where the hole is look only too).

const RUMBLE := 10
const SINK := 28

var tile := Vector2i.ZERO
var _h0 := 0.0
var _set: EarthCracks
var _back := -1
var _dropped := false # the map's height went down (it can't below level 0)
const HOLD := 120 # frames: the host's 2 s, for ground already at level 0


func step() -> void:
	if t == 0:
		tile = EarthSim.tile_of(to.x, to.y)
		_h0 = level_px(EarthSim.cell_of_tile(tile))
	var c := EarthSim.cell_of_tile(tile)
	base.clear()
	jit.clear()
	if t >= RUMBLE and t < SINK:
		jit[tile] = true
	if t == RUMBLE:
		_set = cracks()
		_set.spawn(c.x, c.y, {"n": roundi(p.cracks), "len": p.crack_len, "stamp": 3.0, "sp": 2.0})
		for k in roundi(p.pebbles):
			pebble_at(c + Vector2(-6.0 + r.randf() * 12.0, -6.0 + r.randf() * 12.0), _h0, 2.0)
	if t >= SINK:
		var dep := roundf(p.depth)
		var T := t - SINK
		var dd := roundi(4.0 + 3.0 * dep / 8.0)
		var want := -roundf(dep * minf(1.0, float(T) / dd))
		if T == 0:
			_set.spawn(c.x, c.y, {"n": roundi(p.cracks2), "len": p.crack2_len, "sp": 3.0})
		if T == dd:
			shake(EarthSim.P.shake * p.shake)
			var np := roundi(p.puffs)
			for k in np:
				var a := float(k) / np * TAU
				sim.add_puff(c.x + cos(a) * 9.0, c.y + sin(a) * 9.0, _h0, p.puff_size * EarthSim.P.damt,
						p.puff_life * EarthSim.P.dlife, 0, 0, 0.12 * EarthSim.P.rise)
			for k in roundi(p.land_pebbles):
				pebble_at(c + Vector2(-6.0 + r.randf() * 12.0, -6.0 + r.randf() * 12.0), _h0 + want + 2.0, 3.0)
		# The ground comes back up once the host's change ends (its height returns);
		# on ground at level 0 the map never drops, so after the host's 2 s.
		if level_px(c) < _h0 - 0.1:
			_dropped = true
		if _back < 0 and T > dd and (level_px(c) >= _h0 - 0.1 if _dropped else T >= HOLD):
			_back = t
			_set.stay = 0.0
			_set.open(t)
		if _back >= 0:
			var k2 := minf(1.0, float(t - _back) / 20.0)
			want = -roundf(dep * (1.0 - k2))
			if k2 >= 1.0 and t - _back == 20:
				dust_at(c, _h0, 0.6, Vector2.ZERO, "tile")
		base[tile] = want - (level_px(c) - _h0)
		if _back >= 0 and t - _back > 20:
			base.clear()
			if t - _back > 100:
				done = true
	if t > 1200:
		done = true
	super.step()
