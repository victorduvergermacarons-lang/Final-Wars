class_name WaterPaint
extends RefCounted
## The Water bench's frame buffer, ported as draw ops in whole art pixels (the bench's px,
## bl, disc, discA, rect, line and shadePx). Each op goes into the bucket of the tile
## under the ground point last given to at(): WorldView draws a tile's back-half bucket
## before the actors on it and its front-half bucket after them, so walls and units in
## front cover the water as in the bench's depth bins.
##
## Coordinates: art px of the world, screen_art = (X, Y / 2 - z) for ground px (X, Y)
## (WaterRopes.ground_of of a tile point) and height z in art px (8 a level). World px =
## art px x PixelCamera.ART_SCALE.

const STRIDE := 8 ## x, y, w, h, r, g, b, a

var buckets := {} ## "x,y,b" -> {"pos": Vector2, "behind": bool, "ops": PackedFloat32Array, "lo": Vector2, "hi": Vector2}
var _cur: Dictionary = {}
var _seen := {} ## shadow pixels already darkened this frame (the bench's shadowSeen)
## Draw everything into this bucket whatever at() says ("behind" / "front" layers).
var force_layer := ""


func clear() -> void:
	buckets.clear()
	_seen.clear()
	_cur = {}


## Ground px -> tile-space point (the inverse of WaterRopes.ground_of).
static func tiles_of(g: Vector2) -> Vector2:
	return Vector2((g.x + g.y) / 32.0, (g.y - g.x) / 32.0)


## Tile-space point -> ground px.
static func ground_of(p: Vector2) -> Vector2:
	return Vector2((p.x - p.y) * 16.0, (p.x + p.y) * 16.0)


## Art-px screen point of ground (X, Y) at height z.
static func scr(x: float, y: float, z: float) -> Vector2:
	return Vector2(x, y * 0.5 - z)


## Selects the bucket of the tile under ground point (gx, gy): its back half goes before
## the tile's actors, its front half after.
func at(gx: float, gy: float) -> void:
	var p := tiles_of(Vector2(gx, gy))
	var t := Vector2i(roundi(p.x), roundi(p.y))
	var behind := (p.x + p.y) < float(t.x + t.y)
	if force_layer == "behind":
		behind = true
	elif force_layer == "front":
		behind = false
	var key := "%d,%d,%d" % [t.x, t.y, 1 if behind else 0]
	_cur = buckets.get(key, {})
	if _cur.is_empty():
		_cur = {"pos": Vector2(t), "behind": behind, "ops": PackedFloat32Array(), "lo": Vector2(INF, INF), "hi": Vector2(-INF, -INF)}
		buckets[key] = _cur


func _op(x: float, y: float, w: float, h: float, c: Color, a: float) -> void:
	if _cur.is_empty() or a <= 0.0:
		return
	var o: PackedFloat32Array = _cur.ops
	o.append(x)
	o.append(y)
	o.append(w)
	o.append(h)
	o.append(c.r)
	o.append(c.g)
	o.append(c.b)
	o.append(minf(a, 1.0))
	_cur.ops = o
	_cur.lo = Vector2(minf(_cur.lo.x, x), minf(_cur.lo.y, y))
	_cur.hi = Vector2(maxf(_cur.hi.x, x + w), maxf(_cur.hi.y, y + h))


## A texture (art px, top-left at `pos`) drawn in this bucket (WaterFrostTex's strips).
func tex(t: Texture2D, pos: Vector2, mod := Color.WHITE) -> void:
	if _cur.is_empty():
		return
	if not _cur.has("texs"):
		_cur.texs = []
	_cur.texs.append([t, pos, mod])
	var sz := Vector2(t.get_size())
	_cur.lo = Vector2(minf(_cur.lo.x, pos.x), minf(_cur.lo.y, pos.y))
	_cur.hi = Vector2(maxf(_cur.hi.x, pos.x + sz.x), maxf(_cur.hi.y, pos.y + sz.y))


func px(x: float, y: float, c: Color) -> void:
	_op(roundf(x), roundf(y), 1, 1, c, 1.0)


## A pixel blended at `a` over what is under it (the bench's bl).
func bl(x: float, y: float, c: Color, a: float) -> void:
	_op(roundf(x), roundf(y), 1, 1, c, a)


func rect(x: float, y: float, w: float, h: float, c: Color, a := 1.0) -> void:
	_op(roundf(x), roundf(y), w, h, c, a)


func disc(x: float, y: float, r: float, c: Color) -> void:
	disc_a(x, y, r, c, 1.0)


## A filled disc, one row op a scanline (the bench's disc / discA).
func disc_a(x: float, y: float, r: float, c: Color, a: float) -> void:
	var cx := roundf(x)
	var cy := roundf(y)
	var R := ceili(r)
	for yy in range(-R, R + 1):
		var sp := r * r + 0.3 - yy * yy
		if sp < 0.0:
			continue
		var w := floorf(sqrt(sp))
		_op(cx - w, cy + yy, 2.0 * w + 1.0, 1, c, a)


func line(x0: float, y0: float, x1: float, y1: float, c: Color, a := 1.0, dash := 0) -> void:
	var n := maxi(1, ceili(maxf(absf(x1 - x0), absf(y1 - y0))))
	for k in n + 1:
		if dash > 0 and (k % (dash * 2)) >= dash:
			continue
		var t := float(k) / n
		bl(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c, a)


## Darkens the pixel to `m` of itself, once a frame (the bench's shadePx): black at 1 - m.
func shade(x: float, y: float, m: float) -> void:
	var k := Vector2i(roundi(x), roundi(y))
	if _seen.has(k):
		return
	_seen[k] = true
	_op(k.x, k.y, 1, 1, Color.BLACK, 1.0 - m)


## Draws a bucket on `canvas` (WorldView).
static func draw(canvas: CanvasItem, b: Dictionary) -> void:
	var S := PixelCamera.ART_SCALE
	for t in b.get("texs", []):
		canvas.draw_texture_rect(t[0], Rect2(t[1] * S, Vector2(t[0].get_size()) * S), false, t[2])
	var o: PackedFloat32Array = b.ops
	var i := 0
	var n := o.size()
	while i < n:
		canvas.draw_rect(Rect2(o[i] * S, o[i + 1] * S, o[i + 2] * S, o[i + 3] * S), Color(o[i + 4], o[i + 5], o[i + 6], o[i + 7]))
		i += STRIDE


## The world-px box a bucket touches (for the terrain cache's redraw boxes).
static func rect_of(b: Dictionary) -> Rect2:
	var S := PixelCamera.ART_SCALE
	if b.lo.x > b.hi.x:
		return Rect2(b.pos, Vector2.ZERO)
	return Rect2(b.lo * S, (b.hi - b.lo) * S).grow(2.0 * S)


# --- Colours (the bench's palette helpers) ------------------------------------

static func mix(c: Color, d: Color, t: float) -> Color:
	return Color(c.r + (d.r - c.r) * t, c.g + (d.g - c.g) * t, c.b + (d.b - c.b) * t)


static func mul(c: Color, m: float) -> Color:
	return Color(clampf(c.r * m, 0, 1), clampf(c.g * m, 0, 1), clampf(c.b * m, 0, 1))
