class_name DecorPainter
extends RefCounted
## Draws the placeholder objects of ZoneDecor as simple shapes standing on a tile
## (`at` = the centre of the tile's top, in world pixels). Everything is drawn as
## polygons so the terrain cache can redraw a piece of it cut to a box (`clip`),
## like the tile images. Shapes stay within ~46 px above the tile, inside the
## bounds the view reserves for a tile's prop.

const INK := Color(0.12, 0.09, 0.05)
const STONE := Color(0.58, 0.58, 0.6)
const WOOD := Color(0.45, 0.3, 0.15)
const COLORS := {
	ZoneDecor.Kind.WELL: STONE,
	ZoneDecor.Kind.DRY_WELL: Color(0.62, 0.55, 0.45),
	ZoneDecor.Kind.GER: Color(0.88, 0.85, 0.76),
	ZoneDecor.Kind.CAIRN: Color(0.62, 0.62, 0.66),
	ZoneDecor.Kind.CART: Color(0.4, 0.26, 0.14),
	ZoneDecor.Kind.ANIMAL: Color(0.55, 0.42, 0.3),
	ZoneDecor.Kind.SHRINE: Color(0.72, 0.72, 0.78),
	ZoneDecor.Kind.STALL: Color(0.78, 0.25, 0.2),
	ZoneDecor.Kind.SIGN: WOOD,
	ZoneDecor.Kind.MINE: Color(0.5, 0.33, 0.17),
	ZoneDecor.Kind.CRATES: Color(0.62, 0.45, 0.24),
}


static func color_of(d: ZoneDecor) -> Color:
	return d.color if d.color.a > 0.0 else COLORS.get(d.kind, Color.WHITE)


## Height of the drawing above the tile (where its label goes).
static func top(d: ZoneDecor) -> float:
	if d.art != null:
		return (art_box(d).size.y - (d.size.x + d.size.y) * 8.0) * PixelCamera.ART_SCALE
	match d.kind:
		ZoneDecor.Kind.GER, ZoneDecor.Kind.SHRINE, ZoneDecor.Kind.MINE:
			return 44.0
		ZoneDecor.Kind.WELL, ZoneDecor.Kind.STALL, ZoneDecor.Kind.SIGN:
			return 36.0
		ZoneDecor.Kind.LABEL:
			return 10.0
	return 26.0


static func draw(canvas: CanvasItem, d: ZoneDecor, at: Vector2, clip := Rect2(), fade := false) -> void:
	if d.art != null:
		return
	var c := color_of(d)
	var p := _Pen.new(canvas, at, clip)
	p.fade = fade
	match d.kind:
		ZoneDecor.Kind.WELL, ZoneDecor.Kind.DRY_WELL:
			var dry := d.kind == ZoneDecor.Kind.DRY_WELL
			p.ellipse(Vector2(0, 0), 15, 7.5, c.darkened(0.35))
			p.poly([Vector2(-15, 0), Vector2(-15, -9), Vector2(15, -9), Vector2(15, 0)], c.darkened(0.15))
			p.ellipse(Vector2(0, -9), 15, 7.5, c)
			p.ellipse(Vector2(0, -9), 11, 5, Color(0.35, 0.27, 0.18) if dry else Color(0.25, 0.42, 0.7))
			if dry:
				p.line(Vector2(-6, -10), Vector2(2, -8), 1.5, INK) # cracked mud
				p.line(Vector2(2, -8), Vector2(7, -11), 1.5, INK)
			else:
				for x in [-13.0, 13.0]:
					p.line(Vector2(x, -9), Vector2(x, -30), 3.0, WOOD)
				p.line(Vector2(-15, -30), Vector2(15, -30), 3.0, WOOD)
				p.poly([Vector2(-17, -29), Vector2(0, -36), Vector2(17, -29)], Color(0.6, 0.35, 0.2))
		ZoneDecor.Kind.GER:
			p.ellipse(Vector2(0, 0), 24, 12, Color(0, 0, 0, 0.25))
			p.poly([Vector2(-22, -2), Vector2(-22, -18), Vector2(22, -18), Vector2(22, -2)], c.darkened(0.1))
			p.ellipse(Vector2(0, -2), 22, 9, c.darkened(0.1))
			p.poly([Vector2(-24, -18), Vector2(-8, -38), Vector2(8, -38), Vector2(24, -18)], c.lightened(0.1))
			p.ellipse(Vector2(0, -38), 8, 3, c.darkened(0.25))
			p.line(Vector2(-22, -12), Vector2(22, -12), 2.0, Color(0.6, 0.2, 0.15)) # felt band
			p.poly([Vector2(-5, 4), Vector2(-5, -11), Vector2(5, -11), Vector2(5, 4)], Color(0.7, 0.22, 0.15)) # door
		ZoneDecor.Kind.CAIRN:
			var y := 0.0
			for r in [13.0, 10.0, 8.0, 5.5]:
				p.ellipse(Vector2(r * 0.15, y - r * 0.5), r, r * 0.65, c.darkened(0.08 * (13.0 - r) / 3.0))
				y -= r * 1.05
		ZoneDecor.Kind.CART:
			p.poly([Vector2(-18, -6), Vector2(-15, -20), Vector2(15, -20), Vector2(18, -6)], c)
			for x in [-8.0, 0.0, 8.0]:
				p.ellipse(Vector2(x, -21), 5, 3.5, Color(0.72, 0.3, 0.18)) # ore
			for x in [-11.0, 11.0]:
				p.circle(Vector2(x, -4), 5, INK)
				p.circle(Vector2(x, -4), 2.5, WOOD)
		ZoneDecor.Kind.ANIMAL:
			for x in [-7.0, -3.0, 4.0, 8.0]:
				p.line(Vector2(x, -8), Vector2(x, 0), 2.0, c.darkened(0.4))
			p.ellipse(Vector2(0, -12), 12, 7, c)
			p.circle(Vector2(12, -16), 4.5, c.darkened(0.15))
			p.line(Vector2(10, -20), Vector2(8, -24), 1.5, Color(0.9, 0.88, 0.8)) # horns
			p.line(Vector2(14, -20), Vector2(16, -24), 1.5, Color(0.9, 0.88, 0.8))
		ZoneDecor.Kind.SHRINE:
			p.poly([Vector2(-14, 0), Vector2(-14, -6), Vector2(14, -6), Vector2(14, 0)], c.darkened(0.25))
			p.poly([Vector2(-7, -6), Vector2(-6, -36), Vector2(6, -36), Vector2(7, -6)], c)
			p.poly([Vector2(-6, -36), Vector2(0, -42), Vector2(6, -36)], c.lightened(0.15))
			p.circle(Vector2(0, -24), 4, Color(0.75, 0.9, 1.0))
		ZoneDecor.Kind.STALL:
			for x in [-14.0, 14.0]:
				p.line(Vector2(x, 0), Vector2(x, -30), 2.5, WOOD)
			p.poly([Vector2(-15, -2), Vector2(-15, -12), Vector2(15, -12), Vector2(15, -2)], WOOD.lightened(0.15))
			for i in 4: # striped awning
				var x0 := -17.0 + i * 8.5
				p.poly([Vector2(x0, -27), Vector2(x0 + 2, -35), Vector2(x0 + 10.5, -35), Vector2(x0 + 8.5, -27)],
						c if i % 2 == 0 else Color(0.95, 0.92, 0.85))
			p.circle(Vector2(-6, -15), 3, Color(0.9, 0.7, 0.2)) # goods
			p.circle(Vector2(3, -15), 3, Color(0.4, 0.7, 0.3))
		ZoneDecor.Kind.SIGN:
			p.line(Vector2(0, 0), Vector2(0, -24), 3.0, c)
			p.poly([Vector2(-12, -22), Vector2(-12, -33), Vector2(12, -33), Vector2(12, -22)], c.lightened(0.2))
		ZoneDecor.Kind.MINE:
			p.poly([Vector2(-17, 2), Vector2(-17, -30), Vector2(-10, -40), Vector2(10, -40), Vector2(17, -30), Vector2(17, 2)],
					Color(0.07, 0.05, 0.05))
			for x in [-15.0, 15.0]:
				p.line(Vector2(x, 2), Vector2(x, -32), 4.0, c)
			p.line(Vector2(-19, -32), Vector2(19, -32), 4.0, c)
			p.line(Vector2(-6, 2), Vector2(-3, -10), 2.0, Color(0.4, 0.4, 0.42)) # rails
			p.line(Vector2(6, 2), Vector2(3, -10), 2.0, Color(0.4, 0.4, 0.42))
		ZoneDecor.Kind.CRATES:
			p.poly([Vector2(-16, 0), Vector2(-16, -12), Vector2(0, -12), Vector2(0, 0)], c)
			p.poly([Vector2(1, 0), Vector2(1, -10), Vector2(14, -10), Vector2(14, 0)], c.darkened(0.12))
			p.poly([Vector2(-10, -13), Vector2(-10, -24), Vector2(4, -24), Vector2(4, -13)], c.lightened(0.08))
			p.line(Vector2(-16, -6), Vector2(0, -6), 1.0, INK)
			p.line(Vector2(-10, -18), Vector2(4, -18), 1.0, INK)


# --- Sprites (decor with `art`) ---------------------------------------------
#
# A sprite covering several tiles is cut into columns, one per tile diagonal
# (half a tile wide, see art_part), and each column is drawn with the front-most
# footprint tile on that diagonal. A unit standing in front of a wall is on a
# deeper row than that tile, so it is drawn after the wall; one behind the
# building is drawn before it.

static var _boxes := {}
static var _flipped := {}
static var _used := {}


## A texture's opaque box in art pixels (measured once).
static func used_box(tex: Texture2D) -> Rect2:
	if not _used.has(tex):
		var img := tex.get_image()
		_used[tex] = Rect2(img.get_used_rect()) if img != null else Rect2(Vector2.ZERO, tex.get_size())
	return _used[tex]


## The sprite's opaque box, in art pixels (as drawn, mirrored when `flip`).
static func art_box(d: ZoneDecor) -> Rect2:
	var key := "%s|%s" % [d.art.resource_path if d.art.resource_path != "" else str(d.art.get_instance_id()), d.flip]
	if not _boxes.has(key):
		var used := used_box(d.art)
		if d.flip:
			used.position.x = d.art.get_width() - used.end.x
		_boxes[key] = used
	return _boxes[key]


## The texture as drawn (mirrored once and kept when `flip`).
static func art_texture(d: ZoneDecor) -> Texture2D:
	return mirrored(d.art) if d.flip else d.art


## `tex` mirrored left to right (made once and kept).
static func mirrored(tex: Texture2D) -> Texture2D:
	if not _flipped.has(tex):
		var img := tex.get_image()
		if img == null:
			return tex
		img = img.duplicate()
		img.flip_x()
		_flipped[tex] = ImageTexture.create_from_image(img)
	return _flipped[tex]


## Where the whole sprite goes, in world pixels, for ground height `h` at its
## front tile: its opaque box's left edge on the footprint's left corner, its
## bottom on the footprint's front corner.
static func art_rect(d: ZoneDecor, h: float) -> Rect2:
	var s := PixelCamera.ART_SCALE
	if d.anchor.x >= 0.0:
		var corner := Iso.to_screen(Vector2(d.tile.x - 0.5, d.tile.y - 0.5), h)
		var a := Vector2(d.art.get_width() - d.anchor.x, d.anchor.y) if d.flip else d.anchor
		return Rect2((corner - a * s + d.art_offset * s).round(), Vector2(d.art.get_size()) * s)
	var box := art_box(d)
	var left := Iso.to_screen(Vector2(d.tile.x - 0.5, d.tile.y + d.size.y - 0.5), h).x
	var bottom := Iso.to_screen(Vector2(d.tile.x + d.size.x - 0.5, d.tile.y + d.size.y - 0.5), h).y
	var pos := Vector2(left - box.position.x * s, bottom - box.end.y * s) + d.art_offset * s
	return Rect2(pos.round(), Vector2(d.art.get_size()) * s)


## The footprint tile drawing the column on diagonal `diag` (x - y).
static func column_owner(d: ZoneDecor, diag: int) -> Vector2i:
	var x := mini(d.tile.x + d.size.x - 1, d.tile.y + d.size.y - 1 + diag)
	return Vector2i(x, x - diag)


## The part of the sprite tile `p` draws (an empty rect when it draws none).
##
## The column a tile owns is half a tile wide, but not centred on its diagonal: it
## reaches toward the neighbouring diagonal whose front tile is drawn earlier (the
## left half-tile on the house's left face, the right half-tile on its right face,
## both at the front corner). A screen strip a quarter tile wide is overlapped by
## the ground of exactly two diagonals; drawn with the deeper of their front tiles,
## no footprint ground is drawn over the wall after it. (Centred columns let the
## ground of the next tile on the face cut a sawtooth into the bottom of the wall:
## playtest 2026-12-08, the houses by Seer Ilyth and Maren Voss.)
static func art_part(d: ZoneDecor, p: Vector2i, h: float) -> Rect2:
	var diag := p.x - p.y
	if column_owner(d, diag) != p:
		return Rect2()
	var whole := art_rect(d, h)
	var lo := d.tile.x - (d.tile.y + d.size.y - 1)
	var hi := d.tile.x + d.size.x - 1 - d.tile.y
	var half := Iso.TILE_W * 0.5
	var depth := Iso.depth(p)
	var x0 := diag * half
	var x1 := x0
	if diag == lo:
		x0 = whole.position.x
	elif Iso.depth(column_owner(d, diag - 1)) < depth:
		x0 -= half
	if diag == hi:
		x1 = whole.end.x
	elif Iso.depth(column_owner(d, diag + 1)) < depth:
		x1 += half
	if x1 <= x0:
		return Rect2()
	return Rect2(x0, whole.position.y, x1 - x0, whole.size.y).intersection(whole)


## Draws the part of the sprite tile `p` owns (`h`: ground height at the front
## tile; `lift`: a heave of the ground), cut to `clip` when it has an area.
static func draw_art(canvas: CanvasItem, d: ZoneDecor, p: Vector2i, h: float, lift := Vector2.ZERO,
		clip := Rect2(), modulate := Color.WHITE) -> void:
	var part := art_part(d, p, h)
	if not part.has_area():
		return
	var whole := art_rect(d, h)
	part.position += lift
	whole.position += lift
	if clip.has_area():
		part = part.intersection(clip)
		if not part.has_area():
			return
	var s := PixelCamera.ART_SCALE
	canvas.draw_texture_rect_region(art_texture(d), part, Rect2((part.position - whole.position) / s, part.size / s),
			modulate)


## Draws polygons offset to a tile, cut to `clip` when it has an area.
class _Pen:
	var canvas: CanvasItem
	var at: Vector2
	var clip: Rect2
	var clip_poly: PackedVector2Array
	var fade := false # drawn to fade round the hero (alpha a sent as -2 - a, WorldView.FADES)

	func _init(p_canvas: CanvasItem, p_at: Vector2, p_clip: Rect2) -> void:
		canvas = p_canvas
		at = p_at
		clip = p_clip
		if clip.has_area():
			clip_poly = PackedVector2Array([clip.position, Vector2(clip.end.x, clip.position.y), clip.end,
					Vector2(clip.position.x, clip.end.y)])

	func poly(points: Array, color: Color) -> void:
		if fade:
			color.a = -2.0 - color.a
		var pts := PackedVector2Array()
		for q in points:
			pts.append(at + q)
		if clip_poly.is_empty():
			TileArt.fill_polygon(canvas, pts, color)
			return
		for part in Geometry2D.intersect_polygons(pts, clip_poly):
			if part.size() >= 3: # a convex box cuts no holes
				TileArt.fill_polygon(canvas, part, color)

	func ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
		var pts := []
		for i in 16:
			var a := TAU * i / 16.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		poly(pts, color)

	func circle(center: Vector2, r: float, color: Color) -> void:
		ellipse(center, r, r, color)

	func line(a: Vector2, b: Vector2, width: float, color: Color) -> void:
		var n := (b - a).orthogonal().normalized() * width * 0.5
		poly([a + n, b + n, b - n, a - n], color)
