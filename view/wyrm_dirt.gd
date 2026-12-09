class_name WyrmDirt
extends RefCounted
## Burrowing wyrms (2026-12-09): a mound of dug earth moving over a wyrm while it
## tunnels, and the trail of turned earth it leaves behind (each tile from a
## "tunnel" event, fading over TRAIL_SECONDS). Both in the colour of the ground
## they're on (DirtColor), drawn flat on the tile in the back-to-front pass.

const TRAIL_SECONDS := 6.0
const MAX_TRAIL := 160

var _trail: Array = [] # {"tile", "at", "color"}
var zone: ZoneDef


func on_events(events: Array) -> void:
	for e in events:
		if e.get("type", "") == "tunnel":
			_trail.append({"tile": e.tile, "at": float(e.at), "color": color_at(e.tile)})
	if _trail.size() > MAX_TRAIL:
		_trail = _trail.slice(_trail.size() - MAX_TRAIL)


func color_at(tile: Vector2i) -> Color:
	return DirtColor.for_tile(zone, tile, ContentDB.tilesets)


## Items for WorldView's pass: {"pos", "dirt": Color, "size", "alpha", "seed", "behind"}.
func items(actors: Array, t: float) -> Array:
	var out := []
	_trail = _trail.filter(func(d): return t - float(d.at) < TRAIL_SECONDS)
	for d in _trail:
		var k := 1.0 - (t - float(d.at)) / TRAIL_SECONDS
		out.append({"pos": Vector2(d.tile), "dirt": d.color, "size": 0.7, "alpha": clampf(k * 1.5, 0.0, 1.0),
				"seed": d.tile.x * 31 + d.tile.y * 17, "behind": true})
	for a in actors:
		if a is Enemy and a.alive and hidden(a, t):
			var p: Vector2 = a.move.position_at(t)
			out.append({"pos": p, "dirt": color_at(MoveState.tile_of(p)), "size": 1.0, "alpha": 1.0,
					"seed": a.id * 7 + int(t * 6.0), "behind": false, "mound": true})
	return out


## Underground (its sprite isn't drawn): tunnelling, or going down / coming up
## before its animation shows.
static func hidden(e: Enemy, t: float) -> bool:
	match e.burrow_phase:
		&"under":
			return true
		&"emerge":
			return t < e.emerge_show_at
	return false


## Draws one item at `base` (the tile top under it, screen units).
static func draw(canvas: CanvasItem, item: Dictionary, base: Vector2) -> void:
	var s := PixelCamera.ART_SCALE
	var c: Color = item.dirt
	var a := float(item.alpha)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(item.seed)
	var size := float(item.size)
	if item.get("mound", false):
		# A heaving hump of earth with clods tumbling off it.
		canvas.draw_set_transform(base.round(), 0.0, Vector2(1.0, 0.5))
		canvas.draw_circle(Vector2.ZERO, 11.0 * s, Color(c.darkened(0.35), 0.9 * a))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var hump := PackedVector2Array()
		for i in 13:
			var ang := PI + PI * i / 12.0
			hump.append(base + Vector2(cos(ang) * 9.0 * s, sin(ang) * 6.0 * s))
		canvas.draw_colored_polygon(hump, Color(c, a))
		canvas.draw_polyline(hump, Color(c.darkened(0.4), a), s)
	var clods := 9 if item.get("mound", false) else 6
	for i in clods:
		var off := Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-5.0, 5.0)) * size * s
		if item.get("mound", false):
			off.y -= rng.randf_range(0.0, 5.0) * s
		var r := roundf(rng.randf_range(1.0, 2.5)) * s
		var shade := c.lightened(0.15) if rng.randf() < 0.3 else c.darkened(rng.randf_range(0.0, 0.3))
		canvas.draw_rect(Rect2((base + off).round(), Vector2(r, r)), Color(shade, a))
