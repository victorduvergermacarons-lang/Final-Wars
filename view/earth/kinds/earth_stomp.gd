extends EarthKind
## Seismic Stomp (approved, earth bench): on bend_taunt's contact frame (3, 0.19 s
## after it goes off) the ground heaves in a ring round the hero out past its area
## (2 tiles, 3 at Earth Mastery 1000: the 5 × 5 / 7 × 7), cracks burst open at the
## feet, a ring of dust rolls out and the camera shakes. No red area: each taunted
## enemy shows a red "!" (the world view).

const CONTACT := 11 # frames: bend_taunt frame 3 at 16 fps


func step() -> void:
	if t == CONTACT:
		var rad := 2 + (1 if mastery >= 1000.0 else 0)
		var z := level_px(from)
		sim.add_shock({"x": from.x, "y": from.y, "l0": roundf(p.lift), "l1": 1.0, "reach": rad + 0.6})
		var c := cracks()
		c.spawn(from.x, from.y, {"n": roundi(p.cracks), "len": p.crack_len, "stamp": 2.6})
		c.open()
		shake(EarthSim.P.shake * p.shake)
		var np := roundi(p.puffs)
		for q in np:
			var a := float(q) / np * TAU
			sim.add_puff(from.x + cos(a) * 8.0, from.y + sin(a) * 8.0, z, p.puff_size * EarthSim.P.damt,
					p.puff_life * EarthSim.P.dlife, cos(a) * p.puff_speed, sin(a) * p.puff_speed, 0.06 * EarthSim.P.rise)
	if t > 300:
		done = true
	super.step()
