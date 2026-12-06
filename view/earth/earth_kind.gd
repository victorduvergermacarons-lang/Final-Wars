class_name EarthKind
extends RefCounted
## One Earth ability's look while it plays (the earth bench's PLAY scripts),
## stepped by EarthEffects 60 times a second of game time on the shared EarthSim.
## Its frame 0 is the press (or, for a hold, the moment it began); `rel` is the
## frame it was released (-1 while still held), from the host's events.
##
## Bench offsets are in its local frame, facing south-east (+x): `local(a, b)`
## turns them to the aim, so every direction is the bench's look turned.

var fx # EarthEffects
var sim: EarthSim
var r := RandomNumberGenerator.new()
var look: EarthLookDef
## Settings at the caster's Earth Mastery (EarthLookDef.settings), with "g".
var p := {}
var g := 0.0
var mastery := 0.0
var caster_id := -1
var ability: StringName
## The caster's feet at the start (cells) and the aim (unit vector, cells).
var from := Vector2.ZERO
var dir := Vector2(1, 0)
## The aimed point (cells), and the targeted unit if any.
var to := Vector2.ZERO
var target_id := -1
## How far the hold grew (0 to 1; 1 for taps) and how long it was held (s).
var size := 1.0
var held_seconds := 0.0
var t := 0
var rel := -1
var done := false
## Rocks this kind draws itself (in flight or held): {shape, x, y, z, sc, a, seed, clip}.
var rocks: Array = []
## Its own tile offsets this frame (tile -> art px) and rumbling tiles.
var base := {}
var jit := {}


func setup(p_fx, p_look: EarthLookDef, ev: Dictionary) -> void:
	fx = p_fx
	sim = fx.sim
	look = p_look
	mastery = float(ev.get("mastery", 0.0))
	p = look.settings(mastery)
	g = float(p.g)
	caster_id = int(ev.get("source", -1))
	ability = StringName(str(ev.get("ability", "")))
	from = EarthSim.cells(ev.get("from", Vector2.ZERO))
	to = EarthSim.cells(ev.get("to", ev.get("from", Vector2.ZERO)))
	target_id = int(ev.get("target", -1))
	var d: Vector2 = to - from
	dir = d.normalized() if d.length() > 0.5 else Vector2.from_angle(float(ev.get("face", 0.0)))
	r.seed = int(ev.get("seed", 1))
	size = float(ev.get("size", 1.0))


## Bench local (a ahead, b to the right of the aim) to cells.
func local(a: float, b: float = 0.0) -> Vector2:
	return from + dir * a + Vector2(-dir.y, dir.x) * b


func vel(a: float, b: float = 0.0) -> Vector2:
	return dir * a + Vector2(-dir.y, dir.x) * b


## The angle of bench-local angle `a` (0 = ahead).
func angle(a: float) -> float:
	return dir.angle() + a


## Released by the host (the cast went off): `ev` is the cast event.
func release(ev: Dictionary) -> void:
	rel = t
	size = float(ev.get("size", size))
	held_seconds = float(t) / 60.0
	var at: Variant = ev.get("to")
	if at is Vector2:
		to = EarthSim.cells(at)
		var d: Vector2 = to - from
		if d.length() > 0.5:
			dir = d.normalized()
	target_id = int(ev.get("target", target_id))


## The hold ended without a cast (let go too early, refused, cancelled).
func cancel() -> void:
	if rel < 0:
		done = true


## One frame. Subclasses play their script, then call super.
func step() -> void:
	t += 1


## Frames since the release (-1 while held).
func since_rel() -> int:
	return t - rel if rel >= 0 else -1


func dust(x: float, y: float, z: float, s: float, dx: float, dy: float, kind: String, sz: float = 0.0) -> void:
	sim.dust(r, x, y, z, s, dx, dy, kind, sz)


func dust_at(c: Vector2, z: float, s: float, d: Vector2, kind: String) -> void:
	sim.dust(r, c.x, c.y, z, s, d.x, d.y, kind)


func pebble_at(c: Vector2, z: float, n: float) -> void:
	sim.pebble(r, {"x": c.x, "y": c.y, "z": z}, n)


func shatter_at(shape: PackedVector2Array, c: Vector2, z: float, sc: float, n: int, spray: float, v: Vector2,
		up: float = 1.0) -> void:
	sim.shatter(r, shape, c.x, c.y, z, sc, n, spray, v.x, v.y, up)


func cracks() -> EarthCracks:
	return sim.add_cracks(EarthCracks.new(sim, r))


func shake(px: float) -> void:
	sim.add_shake(caster_id, px)


## Ground height (art px) under a cell point, now.
func ground(c: Vector2) -> float:
	return sim.gz(c.x, c.y)


## The map's height there (art px), without heave.
func level_px(c: Vector2) -> float:
	var tile := EarthSim.tile_of(c.x, c.y)
	return sim.grid.height_at(tile) * 8.0 if sim.grid != null and sim.grid.in_bounds(tile) else 0.0
