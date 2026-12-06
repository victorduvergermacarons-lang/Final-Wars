extends EarthKind
## Earthquake (approved, option 4 of earth-quake-cracks.html): held, a short fan of
## cracks opens at the hero's feet, growing to about a tile over the hold (1.5 at
## the limit, with a crushed spot), and toward the limit pebbles hop in the cone.
## Released, the hero drops to the ground; 15 frames later (bend_press frame 4,
## his hands touch it) the tiles heave from his feet outward at the wave's speed
## (1.4 cells a frame, 6 px near falling to 1 px at the end; 8 and 2 at the limit),
## the cracks run a tile ahead of the crest and close 1.5 tiles behind it, dust
## rolls out, the camera shakes; toward the limit the crest kicks chunks off the
## tiles. The cone is the host's: as long as the hold grew (5 tiles at full).

const CONTACT := 15 # frames after the release: bend_press frame 4 at 16 fps
const FULL_HOLD := 60 # frames: the kit's full hold (1 s)

var _set: EarthCracks
var _go := -1
var _kicked := {}


func _len() -> float:
	return 5.0 * size


func _half() -> float:
	return 0.35 + 0.25 * size


func step() -> void:
	if t == 0:
		_set = cracks()
		_set.mode = "follow"
		_set.seal_lag = 24.0
		var fan_size := 0.3 + 0.7 * (size if rel >= 0 else 1.0)
		var at := local(6.0)
		_set.spawn(at.x, at.y, {"n": roundi(p.fan), "len": p.fan_len, "a0": angle(0.0), "spread": (0.35 + 0.25 * fan_size) * 1.5,
				"sp": maxf(0.3, 16.0 * p.fan_len / FULL_HOLD / 1.7), "w": p.crack_w, "stamp": 2.0 if g > 0.5 else 0.0})
	if rel < 0 and g > 0.0 and t > 0 and t % maxi(1, roundi(p.pebble_every)) == 0:
		var reach := minf(1.0, float(t) / FULL_HOLD) * 5.0
		pebble_at(local(14.0 + r.randf() * reach * 12.0, (r.randf() - 0.5) * 20.0), level_px(from), 2.0 + g * 2.0)
	if rel >= 0 and _go < 0:
		_go = rel + CONTACT
	if t == _go:
		_release_wave()
	if _go >= 0 and t >= _go and g > 0.0 and not fx.low:
		_kick()
	if _go >= 0 and t > _go + maxi(roundi(_len() * 16.0 / EarthSim.P.wspd) + 60, 190):
		done = true
	if t > 1200:
		done = true
	super.step()


func _release_wave() -> void:
	var len := _len()
	var half := _half()
	var o0 := 14.0
	var at := local(o0)
	_set.spawn(at.x, at.y, {"n": roundi(p.cracks), "len": len - o0 / 16.0 + 0.3, "a0": angle(0.0), "spread": half * 1.6,
			"sp": EarthSim.P.wspd, "exact": true, "w": p.crack_w})
	# The cracks lead the crest by about a tile: they start 2 tiles grown.
	for k in maxi(0, roundi((32.0 - o0) / EarthSim.P.wspd)):
		_set.grow()
	_set.open(t)
	sim.add_shock({"x": from.x, "y": from.y, "l0": roundf(p.lift_near), "l1": roundf(p.lift_far), "reach": len + 0.4,
			"r0": 16.0, "cone": [dir.x, dir.y, half + 0.12]})
	shake(EarthSim.P.shake * p.shake)
	var z := level_px(from)
	for k in roundi(p.puffs):
		var a := angle((r.randf() - 0.5) * half * 2.0)
		var v := Vector2.from_angle(a)
		sim.add_puff(from.x + 10.0 * v.x, from.y + 10.0 * v.y, z, p.puff_size * EarthSim.P.damt, p.puff_life * EarthSim.P.dlife,
				v.x * 0.25 * (1.0 + 0.4 * g), v.y * 0.25 * (1.0 + 0.4 * g), 0.08 * EarthSim.P.rise)


## The crest kicks dust and (toward the limit) chunks off each tile it lifts 5 px.
func _kick() -> void:
	for tile: Vector2i in sim.heave:
		if _kicked.has(tile) or int(sim._th.get(tile, 0)) < 5:
			continue
		_kicked[tile] = true
		var c := EarthSim.cell_of_tile(tile)
		var h := level_px(c) + float(sim._th[tile])
		dust_at(c, h, 0.35 + 0.5 * g, Vector2.ZERO, "tile")
		if r.randf() < p.crest_chunks:
			var d := (c - from).normalized()
			shatter_at(EarthSim.rock_shape(r, 7), c + Vector2((r.randf() - 0.5) * 8.0, (r.randf() - 0.5) * 8.0), h,
					2.0 + 2.5 * g, 2 + roundi(g), 0.5 + 0.3 * g, d * 0.4, 1.2)


func cancel() -> void:
	if rel < 0 and _set != null:
		_set.open(t) # the fan seals where it is
		_set.mode = "tips"
	super.cancel()
