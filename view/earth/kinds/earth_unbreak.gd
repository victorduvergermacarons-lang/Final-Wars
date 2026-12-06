extends EarthKind
## Unbreakable Defense (earth bench, approved): the hero turns fully to stone (the
## Stone Skin shader at full coverage, from the buff: StoneSkin), dust at its feet;
## each hit it takes throws a small rock back at the attacker (half of it is the
## host's reflect), which breaks on it with a puff of dust.

const LIFE := 3.5 * 60.0
var _flying: Array = []
var _shape: PackedVector2Array


func step() -> void:
	if t == 0:
		var z := level_px(from)
		dust(from.x, from.y, z, 1.0, 0.0, 0.0, "tile")
		_shape = EarthSim.rock_shape(r, 6)
	for o in _flying:
		_fly(o)
	_flying = _flying.filter(func(o): return o.life > 0)
	rocks = []
	for o in _flying:
		rocks.append({"shape": _shape, "x": o.x, "y": o.y, "z": o.z, "sc": o.sc, "a": o.a, "seed": o.seed})
	if t > LIFE and _flying.is_empty():
		done = true
	super.step()


## A hit from `attacker`: a rock flies back at it (the bench's 'back' rock).
func hit_back(attacker: Actor) -> void:
	var me = fx.actors.get(caster_id)
	if me == null or attacker == null:
		return
	var c := EarthSim.cells(me.move.pos)
	var d := (EarthSim.cells(attacker.move.pos) - c).normalized()
	if d == Vector2.ZERO:
		d = dir
	var at := c + d * 6.0
	_flying.append({"x": at.x, "y": at.y, "z": ground(c) + 14.0, "sc": 2.5, "v": d * 2.4, "vz": 0.6, "life": 9,
			"a": 0.0, "seed": r.randi() % 256, "target": attacker.id})
	dust(c.x + d.x * 5.0, c.y + d.y * 5.0, ground(c) + 10.0, 0.4, 0.0, 0.0, "hit")


func _fly(o: Dictionary) -> void:
	var v: Vector2 = o.v
	o.x += v.x
	o.y += v.y
	o.z += o.vz
	o.a += 0.25
	o.life -= 1
	var tgt = fx.actors.get(int(o.target))
	var near: bool = tgt != null and EarthSim.cells(tgt.move.pos).distance_to(Vector2(o.x, o.y)) < 5.0
	if not near and o.life > 0:
		return
	shatter_at(_shape, Vector2(o.x, o.y), o.z, o.sc, 4, 0.8 if near else 0.4, v * 0.15, 1.0 if near else 0.5)
	dust(o.x, o.y, o.z, 0.6 if near else 0.35, -v.x, -v.y, "hit")
	o.life = 0
