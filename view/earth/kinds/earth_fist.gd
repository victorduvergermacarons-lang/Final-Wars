extends EarthKind
## Stone Fist (provisional, earth bench): on earth_punch's strike a small rock
## flies from the fist, growing (6 px, 8.5 at the limit), and breaks on the first
## unit it meets or after 6 frames (4 chunks, 8 at the limit). Toward the limit
## pebbles trail it and kick up under the hero; a hit cracks the ground at the
## enemy's feet and shakes the screen a little.
## Into the caster's own raised pillar (the host's `pillar_slide`): the pillar
## slides (EarthSlide plays it) and no rock flies.

const STRIKE := 7 # frames: the rock leaves the fist
var _rock := {}
var _shape: PackedVector2Array
var _sliding := false


## The host slid a pillar for this punch: its look takes over.
func slide(ev: Dictionary) -> void:
	_sliding = true
	var k = fx.start_slide(self, ev)


func step() -> void:
	if t == STRIKE and not _sliding:
		var z := level_px(from)
		_shape = EarthSim.rock_shape(r, 7)
		var at := local(6.0)
		_rock = {"x": at.x, "y": at.y, "z": z + 15.0, "sc": 3.6, "v": vel(3.0), "life": 6, "a": 0.0, "seed": r.randi() % 256}
		if g > 0.0:
			for k in roundi(p.punch_pebbles):
				pebble_at(local(6.0 + r.randf() * 6.0, (r.randf() - 0.5) * 6.0), z, 1.5)
			dust_at(local(8.0), z, 0.3 + 0.4 * g, dir, "tile")
	if not _rock.is_empty():
		_fly()
	rocks = [] if _rock.is_empty() else [{"shape": _shape, "x": _rock.x, "y": _rock.y, "z": _rock.z, "sc": _rock.sc,
			"a": _rock.a, "seed": _rock.seed}]
	if t > 200:
		done = true
	super.step()


func _fly() -> void:
	var o := _rock
	var v: Vector2 = o.v
	o.x += v.x
	o.y += v.y
	o.a += 0.25
	o.life -= 1
	if o.sc < p.rock_px:
		o.sc += p.grow
	if g > 0.0 and int(o.life) % 2 == 0:
		sim.pebble(r, o, g)
	var hit := _unit_near(Vector2(o.x, o.y), 5.0)
	if hit == null and o.life > 0:
		return
	var z: float = o.z
	shatter_at(_shape, Vector2(o.x, o.y), z, o.sc, roundi(p.chunks), (0.8 if hit != null else 0.4) * p.spray,
			v * 0.15, 1.0 if hit != null else 0.5)
	dust(o.x, o.y, z, (0.6 if hit != null else 0.35) * p.dust, -dir.x, -dir.y, "hit")
	if hit != null and g > 0.0:
		var at := EarthSim.cells(hit.move.pos)
		var c := cracks()
		c.spawn(at.x, at.y, {"n": roundi(p.hit_cracks), "len": p.hit_crack_len, "stamp": p.hit_stamp})
		c.open()
		shake(EarthSim.P.shake * p.shake)
	_rock = {}


## A unit other than the caster whose feet are within `d` cells (the bench's dummy,
## a point: the rock reaches its middle, grown as on the bench).
func _unit_near(c: Vector2, d: float) -> Actor:
	for a in fx.actors.values():
		if a.id == caster_id or not a.alive:
			continue
		if EarthSim.cells(a.move.pos).distance_to(c) < d:
			return a
	return null
