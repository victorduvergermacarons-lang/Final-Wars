extends EarthKind
## Stone Fist into a pillar (provisional, earth bench): the host slides the caster's
## raised tile (`pillar_slide`, then a `terrain` event per tile it moves, a `pushed`
## when it crashes into an enemy). The punch throws dust off the pillar (and, toward
## the limit, about 2 chunks off its top); every tile it leaves raises dust and
## pebbles and, past a third of the way to the limit, short cracks that seal; the
## crash throws up dust, chunks and a small heave round the enemy. Light shakes.

var tile := Vector2i.ZERO
var levels := 1


func begin(ev: Dictionary) -> void:
	tile = ev.get("tile", tile)
	var c := EarthSim.cell_of_tile(tile)
	var top := level_px(c)
	dust_at(c, top, 0.8 * p.slide_dust, dir, "hit")
	shake(EarthSim.P.shake * p.punch_shake)
	var d := Vector2(tile) - EarthSim.world(from)
	if d.length() > 0.01:
		dir = d.normalized()
	for k in roundi(p.slide_top_chunks):
		shatter_at(EarthSim.rock_shape(r, 7), c - dir * (6.0 - r.randf() * 6.0) + Vector2(-dir.y, dir.x) * (r.randf() - 0.5) * 10.0,
				top, 1.8 + 1.2 * g, 2, 0.6 + 0.4 * g, dir * 0.6, 1.2)


## The pillar moved a tile (the host's `terrain` event for it).
func moved(to_tile: Vector2i) -> void:
	var old := EarthSim.cell_of_tile(tile)
	var z := level_px(old)
	dust_at(old, z, 0.7 * (1.0 + 0.8 * g), Vector2.ZERO, "tile")
	pebble_at(old + dir * 4.0, z + 4.0, p.slide_pebbles)
	if g > 0.3:
		var c := cracks()
		c.spawn(old.x + dir.x * 4.0, old.y + dir.y * 4.0, {"n": roundi(p.slide_cracks), "len": 0.35 + 0.3 * g,
				"a0": angle(PI), "spread": 1.6, "sp": 4.0, "w": 0.8 + 0.4 * g})
		c.open()
	tile = to_tile


## It crashed into `hit` (the host's `pushed`).
func crash(hit_pos: Vector2) -> void:
	var at := EarthSim.cells(hit_pos)
	var z := ground(at)
	dust_at(at - dir * 6.0, z, 0.8 * (1.0 + g), dir, "hit")
	shake(EarthSim.P.shake * p.crash_shake)
	if g > 0.0:
		for k in roundi(p.crash_chunks):
			shatter_at(EarthSim.rock_shape(r, 7), at - dir * 9.0 + Vector2(-dir.y, dir.x) * (r.randf() - 0.5) * 12.0,
					z + 8.0 + r.randf() * 6.0, 1.8 + 1.5 * g, 2, 0.8 + 0.5 * g, dir * 0.4, 1.3)
		if not fx.low:
			sim.add_shock({"x": at.x - dir.x * 8.0, "y": at.y - dir.y * 8.0, "l0": roundf(p.crash_heave), "l1": 1.0, "reach": 1.4})
	done_at = t + 120


var done_at := 600


func step() -> void:
	if t > done_at:
		done = true
	super.step()
