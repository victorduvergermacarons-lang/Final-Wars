class_name JungleLight
extends Node2D
## The jungle light of a Tidereach map (JungleLightDef; the user's Tidereach look
## draft, 2026-12-09). Look only, built on each player's own screen.
##
## - Canopy shade: one picture for the whole map, an art pixel a texel (black, dithered:
##   each tree's shade stamp from assets/props/tidereach/shade/ and the wet strip along
##   the water), laid on each tile's top face as WorldView draws the tile
##   (draw_shade()), so the terrain cache and a full redraw draw the same picture, and
##   everything standing on the ground (props, trees, units) stays over it, as in the
##   draft.
## - Units under a canopy are drawn darker (unit_modulate()).
## - Over the world (child nodes, drawn after the view): pools of light and light
##   shafts in the shade's gaps, mist, fireflies (additive where the draft is).
## - Over the whole visible world, under the HUD: the colour grade and vignette.

const SHADE_DIR := "res://assets/props/tidereach/shade/"
## The draft's 26 x 26 tiles: counts in JungleLightDef are per this many tiles.
const AREA_TILES := 676.0
const S := 2.0 # world px per art px (PixelCamera.ART_SCALE)
const MARGIN := 64 # art px round the map in the shade picture

var def: JungleLightDef
var _grid: GridModel
var _image: Image
var _origin := Vector2.ZERO # world position of the picture's top-left
var _size := Vector2.ONE # the picture's size in world px
var _shaded := {} # tile -> true: some shade on its top face
var _art: TileArt
var _zone: ZoneDef
var _fringes := {} # [neighbour tile id, side] -> runs of one colour
var _runs := {} # [tile, top tile id] -> its shade runs
var _spans := {} # tile id -> its face's rows [y, x0, x1]
## The draft's soft edges: moss (0) and mud (1) spill over each other's edges.
const EDGE_CLASS := {"moss": 0, "swamp_grass": 0, "swamp_moss": 0, "mud": 1}
const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
var _face := {} # tile id -> its top face's outline in its cell (art px); empty: not solid
## Canopy boxes (world px, ground plane) for "under a canopy".
var canopies: Array[Rect2] = []
var gaps: Array = [] # {x, y, w, ph}: art px, ground plane
var mist_puffs: Array = [] # {x, y, r, vx, ph}
var flies: Array = [] # {x, y, ph, sp}
var _dark := {} # actor id -> eased 0..1 (how far under a canopy)
## Spatial indexes (cell -> items), so a frame only looks at what is near the screen.
const CELL := 128.0 # art px
var _canopy_cells := {} # Vector2i -> Array of canopy indices (cells of CELL x S world px)
var _gap_cells := {}
var _mist_cells := {}
var _fly_cells := {}
var _last_ms := -1
var _vignette: Node2D
var _white: ImageTexture
var _mist_tex: ImageTexture

## Off everywhere (screenshot tests comparing with and without it).
static var off := false
static var _stamps := {} # "name" or "name_flip" -> Image
static var _meta := {}


## Builds the shade picture and the lists for `zone` (or does nothing when the zone has
## no jungle light). `water_at(tile)` says whether a tile is water.
func setup(zone: ZoneDef, grid: GridModel, water_at: Callable, art: TileArt = null) -> void:
	def = zone.jungle_light
	_grid = grid
	_art = art
	_zone = zone
	if off or def == null or not def.enabled:
		def = null
		return
	var w := grid.width
	var d := grid.depth
	# The ground plane's screen box round the whole map (world px, even).
	var left := Iso.to_screen(Vector2(-0.5, d - 0.5), 0.0).x
	var right := Iso.to_screen(Vector2(w - 0.5, -0.5), 0.0).x
	var top := Iso.to_screen(Vector2(-0.5, -0.5), 0.0).y
	var bottom := Iso.to_screen(Vector2(w - 0.5, d - 0.5), 0.0).y
	_origin = Vector2(left, top) - Vector2(MARGIN, MARGIN) * S
	var aw := int(ceil((right - left) / S)) + MARGIN * 2
	var ah := int(ceil((bottom - top) / S)) + MARGIN * 2
	_size = Vector2(aw, ah) * S
	_image = Image.create(aw, ah, false, Image.FORMAT_RGBA8)
	var area := float(w * d) / AREA_TILES
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(zone.id)
	var trees: Array = [] # ground-plane foot points (world px)
	_load_meta()
	for dec in zone.decor:
		if dec == null or dec.art == null:
			continue
		var name := dec.art.resource_path.get_file().get_basename()
		if not _meta.has(name):
			continue
		var h := grid.height_at(dec.front_tile()) if grid.in_bounds(dec.front_tile()) else 0
		var rect := DecorPainter.art_rect(dec, h)
		rect.position.y += h * Iso.LEVEL_H # to the ground plane
		var m: Dictionary = _meta[name]["flip" if dec.flip else "plain"]
		var cb: Array = m.canopy
		canopies.append(Rect2(rect.position + Vector2(cb[0], cb[1]) * S,
				Vector2(float(cb[2]) - float(cb[0]), float(cb[3]) - float(cb[1]) + 10.0) * S))
		trees.append(rect.position + Vector2(rect.size.x * 0.5, rect.size.y))
		if def.shade:
			var stamp := _stamp(name + ("_flip" if dec.flip else ""))
			if stamp != null:
				# Snapped to 4 art px so every stamp's Bayer dither lines up with the others'.
				var at := ((rect.position - _origin) / S + Vector2(m.x, m.y))
				var ai := Vector2i(int(round(at.x / 4.0)) * 4, int(round(at.y / 4.0)) * 4)
				_image.blend_rect(stamp, Rect2i(Vector2i.ZERO, stamp.get_size()), ai)
	if def.shade and def.wet_edge:
		_wet_edges(water_at)
	# Which tiles have shade on their top face.
	for y in d:
		for x in w:
			var p := Vector2i(x, y)
			var c := (Iso.to_screen(Vector2(p), 0.0) - _origin) / S
			var r := Rect2i(int(c.x) - 16, int(c.y) - 8, 32, 16)
			if not _image.get_region(r).is_invisible():
				_shaded[p] = true
	if def.shafts:
		_find_gaps(rng, area)
		_cut_shafts()
	if def.mist:
		_place_mist(rng, area, trees, water_at)
	if def.fireflies:
		for i in int(round(def.firefly_count * area)):
			if trees.is_empty():
				break
			var t: Vector2 = (trees[rng.randi() % trees.size()] - _origin) / S
			flies.append({"x": t.x + (rng.randf() - 0.5) * 90.0, "y": t.y + (rng.randf() - 0.5) * 40.0 - 8.0,
					"ph": rng.randf() * TAU, "sp": 0.5 + rng.randf() * 0.6})
	_build_index()
	_build_nodes()


func _build_index() -> void:
	for i in canopies.size():
		var r: Rect2 = canopies[i]
		var c0 := Vector2i((r.position / (CELL * S)).floor())
		var c1 := Vector2i((r.end / (CELL * S)).floor())
		for cy in range(c0.y, c1.y + 1):
			for cx in range(c0.x, c1.x + 1):
				var c := Vector2i(cx, cy)
				if not _canopy_cells.has(c):
					_canopy_cells[c] = []
				_canopy_cells[c].append(i)
	_gap_cells = _index(gaps)
	_mist_cells = _index(mist_puffs)
	_fly_cells = _index(flies)


static func _index(items: Array) -> Dictionary:
	var out := {}
	for it in items:
		var c := Vector2i(floori(it.x / CELL), floori(it.y / CELL))
		if not out.has(c):
			out[c] = []
		out[c].append(it)
	return out


## The items of `index` in the cells touching `seen` (art px).
static func _near(index: Dictionary, seen: Rect2) -> Array:
	var out := []
	var c0 := Vector2i(floori(seen.position.x / CELL), floori(seen.position.y / CELL))
	var c1 := Vector2i(floori(seen.end.x / CELL), floori(seen.end.y / CELL))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c := Vector2i(cx, cy)
			if index.has(c):
				out.append_array(index[c])
	return out


func active() -> bool:
	return def != null and def.enabled


## Whether `p`'s top face has any shade (tests, and a quick skip while drawing).
func has_shade(p: Vector2i) -> bool:
	return _shaded.has(p)


## The canopy shade on tile `p`'s top face at height `h`, the top block being tile
## `top_id` (WorldView, right after drawing the block, both in the terrain cache and
## in a full redraw). `clip` as for tiles; `fades`: the see-through's mark.
##
## Only on a face the block's picture covers all over (its water surface `drop`
## lower): a redraw over a unit draws the block again over the cached ground, which
## puts back every face pixel before the shade goes on again, so the shade never
## darkens twice (the terrain cache stays the full redraw's picture). Faces with gaps
## (the boardwalk's planks) stay unshaded.
func draw_shade(canvas: CanvasItem, p: Vector2i, h: float, lift: Vector2, clip: Rect2, fades: bool, top_id := -1) -> void:
	if _image == null or not _shaded.has(p):
		return
	var runs := _shade_runs(p, top_id)
	if runs.is_empty():
		return
	var corner := Iso.to_screen(Vector2(p), h) + lift - Vector2(16.0, float(_top_y()) + 8.0) * S
	for run in runs:
		var a: float = float(run[3]) * def.shade_alpha
		# A negative alpha marks the see-through shader's "may fade" (WorldView.FADES).
		_fill(canvas, corner, run, Color(0, 0, 0, -a - 2.0 if fades else a), clip)


## One run of art pixels ([x0, x1, y, value, rows] in the cell) filled as a rect of the
## tile atlas's white square (TileArt.solid), so it batches with the tiles: the shade
## and the fringes add no draw calls between tiles.
static func _fill(canvas: CanvasItem, corner: Vector2, run: Array, color: Color, clip: Rect2) -> void:
	var r := Rect2(corner + Vector2(float(run[0]), float(run[2])) * S,
			Vector2(float(run[1]) - float(run[0]), float(run[4])) * S)
	if clip.has_area():
		r = r.intersection(clip)
		if not r.has_area():
			return
	if TileArt.solid != null and TileArt.use_atlas:
		# A rect of the atlas's white square (slot 0, inside its 2 px gap).
		canvas.draw_texture_rect_region(TileArt.solid, r, Rect2(4, 4, 24, 24), color)
	else:
		canvas.draw_rect(r, color)


## Tile `p`'s shade as runs of its face's pixels (the face of top block `top_id`),
## read from the shade picture: [x0, x1, y, darkness 0..1, rows], rows of the same
## run merged. Empty when the face isn't solid (a redraw could darken it twice).
func _shade_runs(p: Vector2i, top_id: int) -> Array:
	var key := Vector3i(p.x, p.y, top_id)
	if _runs.has(key):
		return _runs[key]
	var out := []
	var spans := _face_spans(top_id)
	if not spans.is_empty():
		var at := Vector2i(((Iso.to_screen(Vector2(p), 0.0) - _origin) / S).round()) - Vector2i(16, _top_y() + 8)
		var rows := {} # [x0, x1, value] of the row above -> its run
		for sp in spans:
			var y: int = sp[0]
			var row := {}
			var x := int(sp[1])
			while x <= int(sp[2]):
				var v := snappedf(_image.get_pixel(at.x + x, at.y + y).a, 1.0 / 16.0)
				var x1 := x + 1
				while x1 <= int(sp[2]) and snappedf(_image.get_pixel(at.x + x1, at.y + y).a, 1.0 / 16.0) == v:
					x1 += 1
				if v > 0.0:
					var k := Vector3(x, x1, v)
					if rows.has(k):
						rows[k][4] += 1
						row[k] = rows[k]
					else:
						var run := [x, x1, y, v, 1]
						out.append(run)
						row[k] = run
				x = x1
			rows = row
	_runs[key] = out
	return out


## The draft's soft edges: where moss meets mud, pixels of the neighbour's ground spill
## over the shared edge onto tile `p`'s top face in a dithered fringe (its top block
## being `top_id`). Opaque pixels only, inside the face, so a redraw puts back the same.
func draw_fringe(canvas: CanvasItem, p: Vector2i, h: int, lift: Vector2, clip: Rect2, mod: Color, top_id: int) -> void:
	if not active() or not def.soft_edges or _art == null or _face_outline(top_id).is_empty():
		return
	var mine: int = EDGE_CLASS.get(_zone.terrain_at(p), -1)
	if mine < 0:
		return
	var corner := Iso.to_screen(Vector2(p), h) + lift - Vector2(16.0, float(_top_y()) + 8.0) * S
	for i in 4:
		var q: Vector2i = p + SIDES[i]
		var theirs: int = EDGE_CLASS.get(_zone.terrain_at(q), -1)
		if theirs < 0 or theirs == mine or not _grid.in_bounds(q) or _grid.height_at(q) != h:
			continue
		for run in _fringe(_art.data.pick(_zone.terrain_at(q), q), i):
			var c: Color = run[3]
			_fill(canvas, corner, run, Color(c.r, c.g, c.b, mod.a), clip)


## The fringe the neighbour tile `nid` on side `side` spills onto a face, as runs of
## one colour ([x0, x1, y, colour, 1]): the draft's rule (within 0.26 of a tile of the
## edge, (1 - d / 0.26) x 0.85 above a Bayer threshold, the pixel mirrored across the
## edge in the neighbour's picture).
func _fringe(nid: int, side: int) -> Array:
	var key := Vector2i(nid, side)
	if _fringes.has(key):
		return _fringes[key]
	var path := _art.data.tile_path(nid)
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	var src: Image = tex.get_image().duplicate() if tex != null else null
	var out := []
	if src != null:
		src.decompress()
		var top := _top_y()
		var d: Vector2i = SIDES[side]
		# The neighbour's cell sits (16, 8) art px away per grid step.
		var shift := Vector2((d.x - d.y) * 16.0, (d.x + d.y) * 8.0)
		for y in 16:
			var last: Array = []
			for x in 32:
				var ax := (x + 0.5 - 16.0) / 16.0
				var ay := (y + 0.5 - 8.0) / 8.0
				var fx := (ax + ay) / 2.0
				var fy := (ay - ax) / 2.0
				var c := Color(0, 0, 0, 0)
				if absf(fx) <= 0.5 and absf(fy) <= 0.5:
					var dist := 0.5 - (fx * d.x if d.x != 0 else fy * d.y)
					const W := 0.26
					if dist < W and (1.0 - dist / W) * 0.85 >= _bayer(x * 3 + 1, (y + top) * 3 + 2) + 0.06 * (TidereachLook.hh(x >> 1, y >> 1, 77) - 0.5):
						# Mirrored across the edge into the neighbour, in its own cell.
						var sx := roundi(x + shift.x * dist * 2.2 - shift.x)
						var sy := roundi(y + top + shift.y * dist * 2.2 - shift.y)
						if sx >= 0 and sy >= 0 and sx < 32 and sy < 32:
							c = src.get_pixel(sx, sy)
				if c.a < 0.5:
					last = []
					continue
				c.a = 1.0
				if not last.is_empty() and last[1] == x and (last[3] as Color).is_equal_approx(c):
					last[1] = x + 1
				else:
					last = [x, x + 1, y + top, c, 1]
					out.append(last)
	_fringes[key] = out
	return out


func _top_y() -> int:
	return _art.data.top_y if _art != null else 8


## The outline of `tile_id`'s top face exactly as its picture covers it (art px in the
## cell): per row of the face, from its first to its last opaque pixel. Empty when a
## row has a gap (the boardwalk's planks), so a redraw over a unit, which draws the
## block again, puts back every pixel the shade darkened. No tile id: the face's
## diamond as drawn by iso_basic's blocks.
func _face_outline(tile_id: int) -> PackedVector2Array:
	if _face.has(tile_id):
		return _face[tile_id]
	var out := PackedVector2Array()
	var img: Image = null
	var drop := 0
	if tile_id >= 0 and _art != null:
		drop = int(_art.data.tile(tile_id).get("drop", 0))
		var path := _art.data.tile_path(tile_id)
		var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
		img = tex.get_image() if tex != null else null
		if img != null:
			img = img.duplicate()
			img.decompress()
	var top := _top_y() + drop
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var spans := []
	for r in 16:
		var y := top + r
		var x0 := -1
		var x1 := -1
		if img == null:
			var half := (r + 1) * 2 if r < 8 else (16 - r) * 2
			x0 = 16 - half
			x1 = 15 + half
		else:
			for x in 32:
				if img.get_pixel(x, y).a >= 0.5:
					if x0 < 0:
						x0 = x
					elif x1 >= 0 and x1 != x - 1:
						_face[tile_id] = PackedVector2Array() # a gap in the row
						return _face[tile_id]
					x1 = x
		if x0 < 0:
			_face[tile_id] = PackedVector2Array()
			return _face[tile_id]
		spans.append([y, x0, x1])
		left.append(Vector2(x0, y))
		left.append(Vector2(x0, y + 1))
		right.append(Vector2(x1 + 1, y))
		right.append(Vector2(x1 + 1, y + 1))
	out.append_array(left)
	right.reverse()
	out.append_array(right)
	out = _simplified(out)
	_face[tile_id] = out
	_spans[tile_id] = spans
	return out


## The face's rows as [y, first x, last x] (see _face_outline); empty when not solid.
func _face_spans(tile_id: int) -> Array:
	if _face_outline(tile_id).is_empty():
		return []
	return _spans.get(tile_id, [])


## `poly` without repeated points and points on a straight line between their
## neighbours (the renderer's triangulation fails on those).
static func _simplified(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in poly:
		if out.is_empty() or not out[out.size() - 1].is_equal_approx(v):
			out.append(v)
	if out.size() > 1 and out[0].is_equal_approx(out[out.size() - 1]):
		out.remove_at(out.size() - 1)
	var changed := true
	while changed and out.size() > 3:
		changed = false
		for i in out.size():
			var a := out[(i - 1 + out.size()) % out.size()]
			var b := out[i]
			var c := out[(i + 1) % out.size()]
			if absf((b - a).cross(c - b)) < 0.0001:
				out.remove_at(i)
				changed = true
				break
	return out


## A unit's colour under the canopy: darker while its feet are under a tree's crown
## (eased). `feet` in world px.
func unit_modulate(id: int, feet: Vector2, ground_h: float) -> Color:
	if not active() or def.under_canopy_dark <= 0.0:
		return Color.WHITE
	var k: float = _dark.get(id, 0.0)
	var g := feet + Vector2(0, ground_h * Iso.LEVEL_H)
	var under := 0.0
	for i in _canopy_cells.get(Vector2i((g / (CELL * S)).floor()), []):
		var r: Rect2 = canopies[i]
		if g.x > r.position.x and g.x < r.end.x and g.y - 20.0 > r.position.y and g.y - 36.0 < r.end.y:
			under = 1.0
			break
	var now := Time.get_ticks_msec()
	var dt := 0.0 if _last_ms < 0 else (now - _last_ms) / 1000.0
	k += (under - k) * minf(1.0, maxf(dt, 1.0 / 60.0) * def.shade_ease)
	if WorldView.freeze_pulses:
		k = under
	_dark[id] = k
	var b := 1.0 - def.under_canopy_dark * k
	return Color(b, b, b, 1.0)


func _process(_delta: float) -> void:
	_last_ms = Time.get_ticks_msec()
	if not active():
		return
	for n in get_children():
		if n is CanvasItem:
			(n as CanvasItem).queue_redraw()
	_update_vignette()


# --- Building -------------------------------------------------------------------

static func _load_meta() -> void:
	if not _meta.is_empty():
		return
	var f := FileAccess.open(SHADE_DIR + "shade.json", FileAccess.READ)
	if f != null:
		_meta = JSON.parse_string(f.get_as_text())


static func _stamp(key: String) -> Image:
	if not _stamps.has(key):
		var tex: Texture2D = load(SHADE_DIR + key + ".png") if ResourceLoader.exists(SHADE_DIR + key + ".png") else null
		var img := tex.get_image() if tex != null else null
		if img != null:
			img.convert(Image.FORMAT_RGBA8)
		_stamps[key] = img
	return _stamps[key]


## The draft's wet strip: land within 0.32 of a tile of the water's edge is darkened,
## most in the third nearest the water (x 0.62), dithered out to nothing.
func _wet_edges(water_at: Callable) -> void:
	var stamps := _wet_stamps()
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for y in _grid.depth:
		for x in _grid.width:
			var p := Vector2i(x, y)
			if not _grid.has_tile(p) or water_at.call(p):
				continue
			for i in 4:
				var q: Vector2i = p + dirs[i]
				if _grid.in_bounds(q) and _grid.has_tile(q) and water_at.call(q):
					var c := (Iso.to_screen(Vector2(p), 0.0) - _origin) / S
					_image.blend_rect(stamps[i], Rect2i(0, 0, 32, 16), Vector2i(int(c.x) - 16, int(c.y) - 8))


## One 32 x 16 stamp per side (+x, -x, +y, -y): alpha so that, laid at shade_alpha,
## it darkens as the draft's wet strip does (x 0.62 / 0.8 / 1, Bayer dithered).
func _wet_stamps() -> Array:
	var out := []
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var a62 := clampf(0.38 / maxf(def.shade_alpha, 0.01), 0.0, 1.0)
	var a80 := clampf(0.2 / maxf(def.shade_alpha, 0.01), 0.0, 1.0)
	for dir: Vector2i in dirs:
		var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
		for py in 16:
			for px in 32:
				# The pixel's place in the tile: fx along +x, fy along +y (0 = centre).
				var ax := (px + 0.5 - 16.0) / 16.0
				var ay := (py + 0.5 - 8.0) / 8.0
				var fx := (ax + ay) / 2.0
				var fy := (ay - ax) / 2.0
				if absf(fx) > 0.5 or absf(fy) > 0.5:
					continue
				var dist := 0.5 - (fx * dir.x if dir.x != 0 else fy * dir.y)
				if dist >= 0.32:
					continue
				var wet := 1.0 - dist / 0.32
				var b := _bayer(px, py)
				var a := 0.0
				if wet > 0.66:
					a = a62
				elif wet > 0.33:
					a = a62 if b < 0.5 else a80
				else:
					a = a80 if b < 0.3 else 0.0
				if a > 0.0:
					img.set_pixel(px, py, Color(0, 0, 0, a))
		out.append(img)
	return out


static func _bayer(x: int, y: int) -> float:
	const B := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	return (B[(y & 3) * 4 + (x & 3)] + 0.5) / 16.0


func _lit(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < _image.get_width() and y < _image.get_height() and _image.get_pixel(x, y).a < 0.5


## The draft's light gaps: points every 10 art px on the map (not its 2-tile rim),
## open (unshaded there and 6 px either side) first, then the rest; at most
## shaft_count per 676 tiles, at least shaft_spacing apart.
func _find_gaps(rng: RandomNumberGenerator, area: float) -> void:
	var cand := []
	var w := _image.get_width()
	var h := _image.get_height()
	for y in range(MARGIN + 30, h - MARGIN, 10):
		for x in range(30, w - 30, 10):
			var world := _origin + Vector2(x, y) * S
			var t := Iso.from_screen(world, 0.0)
			var p := Vector2i(roundi(t.x), roundi(t.y))
			if p.x < 2 or p.y < 2 or p.x >= _grid.width - 2 or p.y >= _grid.depth - 2 or not _grid.has_tile(p):
				continue
			var open := _lit(x, y) and _lit(x - 6, y) and _lit(x + 6, y)
			cand.append({"x": x, "y": y, "r": rng.randf(), "open": open})
	cand.sort_custom(func(a, b): return a.r < b.r if a.open == b.open else a.open)
	var want := int(round(def.shaft_count * area))
	for c in cand:
		if gaps.size() >= want:
			break
		var ok := true
		for g in gaps:
			if Vector2(g.x - c.x, g.y - c.y).length() <= def.shaft_spacing:
				ok = false
				break
		if ok:
			# Kept in art px from the picture's corner; drawn at _origin + x * S.
			gaps.append({"x": float(c.x), "y": float(c.y), "w": 16.0 + c.r * 18.0, "ph": c.r * TAU})


## Each shaft as polygons with the crowns cut out (the draft draws its shafts under
## the canopy layer, so leaves hide them): the shaft's three gradient bands, minus an
## ellipse in each tree crown's box. Kept per gap ("pieces": [points, t per point],
## world px; t 0 at the top, 1 where it lands).
func _cut_shafts() -> void:
	var reach := def.shaft_reach
	var crowns := []
	for r in canopies:
		var box := Rect2(r.position, r.size - Vector2(0, 10.0 * S))
		var ell := PackedVector2Array()
		for i in 18:
			var a := TAU * i / 18.0
			ell.append(box.get_center() + Vector2(cos(a), sin(a)) * box.size * 0.5)
		crowns.append([box, ell])
	for g in gaps:
		var base := _px(g.x, g.y)
		var w: float = g.w
		var bands := []
		for k in 3:
			var t0: float = [0.0, 0.35, 0.75][k]
			var t1: float = [0.35, 0.75, 1.0][k]
			var quad := PackedVector2Array()
			for side in [[t0, -1.0], [t1, -1.0], [t1, 1.0], [t0, 1.0]]:
				var tt: float = side[0]
				var half := lerpf(w * 0.7, w * 0.35, tt)
				quad.append(base + Vector2(lerpf(reach.x, 0.0, tt) + half * float(side[1]), lerpf(reach.y, 2.0, tt)) * S)
			bands.append(quad)
		var box := Rect2(base + Vector2(reach.x - w, reach.y) * S, Vector2(-reach.x + 2.0 * w, -reach.y + 4.0) * S)
		var near := crowns.filter(func(c): return (c[0] as Rect2).intersects(box))
		var pieces := []
		for quad in bands:
			var parts: Array = [quad]
			for c in near:
				var next := []
				for part in parts:
					for q: PackedVector2Array in Geometry2D.clip_polygons(part, c[1]):
						if not Geometry2D.is_polygon_clockwise(q):
							next.append(q)
				parts = next
			for part: PackedVector2Array in parts:
				# Kept as triangles: a clipped piece can be too thin for the renderer to
				# triangulate itself.
				var tri := Geometry2D.triangulate_polygon(part)
				for k in range(0, tri.size(), 3):
					var pts := PackedVector2Array([part[tri[k]], part[tri[k + 1]], part[tri[k + 2]]])
					if absf((pts[1] - pts[0]).cross(pts[2] - pts[0])) < 2.0: # slivers
						continue
					var ts := PackedFloat32Array()
					for v in pts:
						ts.append(clampf(((v.y - base.y) / S - reach.y) / (2.0 - reach.y), 0.0, 1.0))
					pieces.append([pts, ts])
		g["pieces"] = pieces
		g["crowns"] = near.map(func(c): return c[1])
		# A pool under a crown is hidden by its leaves too.
		g["pool"] = not near.any(func(c): return Geometry2D.is_point_in_polygon(base, c[1]))


## The draft's mist: 18 of every 28 puffs over water, the rest round the trees.
func _place_mist(rng: RandomNumberGenerator, area: float, trees: Array, water_at: Callable) -> void:
	var wt := []
	for y in _grid.depth:
		for x in _grid.width:
			if _grid.has_tile(Vector2i(x, y)) and water_at.call(Vector2i(x, y)):
				wt.append(Vector2i(x, y))
	var n := int(round(def.mist_count * area))
	var over_water := int(round(n * 18.0 / 28.0))
	for i in n:
		var at: Vector2
		if i < over_water and not wt.is_empty():
			at = Iso.to_screen(Vector2(wt[rng.randi() % wt.size()]), 0.0)
		elif not trees.is_empty():
			at = trees[rng.randi() % trees.size()] + Vector2((rng.randf() - 0.5) * 96.0, (rng.randf() - 0.5) * 48.0)
		else:
			continue
		var a := (at - _origin) / S
		mist_puffs.append({"x": a.x, "y": a.y, "r": 30.0 + rng.randf() * 34.0, "vx": 2.0 + rng.randf() * 4.0, "ph": rng.randf() * TAU})
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	var c := def.mist_color
	for y in 32:
		for x in 64:
			var r := Vector2((x + 0.5 - 32.0) / 32.0, (y + 0.5 - 16.0) / 16.0).length()
			var a := 0.0
			if r < 0.5:
				a = lerpf(1.0, 0.45, r / 0.5)
			elif r < 1.0:
				a = lerpf(0.45, 0.0, (r - 0.5) / 0.5)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	_mist_tex = ImageTexture.create_from_image(img)


func _build_nodes() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var pools := Node2D.new()
	pools.name = "Pools"
	pools.material = add
	pools.draw.connect(_draw_pools.bind(pools))
	var mist_node := Node2D.new()
	mist_node.name = "Mist"
	mist_node.draw.connect(_draw_mist.bind(mist_node))
	var shafts := Node2D.new()
	shafts.name = "Shafts"
	shafts.material = add
	shafts.draw.connect(_draw_shafts.bind(shafts))
	var flies_node := Node2D.new()
	flies_node.name = "Fireflies"
	flies_node.material = add
	flies_node.draw.connect(_draw_flies.bind(flies_node))
	for n in [pools, mist_node, shafts, flies_node]:
		add_child(n)
	# The grade and the vignette over the world in one multiplying pass (after
	# everything the view draws, z_index), so the HUD, a canvas layer, stays over them.
	var white := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(white)
	_vignette = Node2D.new()
	_vignette.name = "GradeAndVignette"
	var vm := ShaderMaterial.new()
	vm.shader = preload("res://view/shaders/jungle_vignette.gdshader")
	vm.set_shader_parameter("grade", def.grade)
	vm.set_shader_parameter("tint", Color(def.vignette_color, def.vignette))
	_vignette.material = vm
	_vignette.draw.connect(func(): _vignette.draw_texture_rect(_white, _screen_rect(), false))
	add_child(_vignette)
	z_index = 5 # over the world view's own drawing and its other children


## The visible part of the world (world px), a little grown.
func _screen_rect() -> Rect2:
	return (get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(8.0)


func _update_vignette() -> void:
	if _vignette == null:
		return
	var vp := get_viewport_rect().size
	(_vignette.material as ShaderMaterial).set_shader_parameter("aspect", vp.y / maxf(vp.x, 1.0))


# --- Drawing ----------------------------------------------------------------------

func _time() -> float:
	return 0.0 if WorldView.freeze_pulses else Time.get_ticks_msec() / 1000.0


## The visible part of the world, in art px from the picture's corner, grown by `m`.
func _seen(m: float) -> Rect2:
	var r := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	return Rect2((r.position - _origin) / S, r.size / S).grow(m)


func _px(x: float, y: float) -> Vector2:
	return _origin + Vector2(roundf(x), roundf(y)) * S


func _draw_pools(node: Node2D) -> void:
	var t := _time()
	var seen := _seen(40.0)
	for g in _near(_gap_cells, seen):
		if not seen.has_point(Vector2(g.x, g.y)) or not g.get("pool", true):
			continue
		var p := 0.75 + 0.25 * sin(t * 0.6 + g.ph)
		var c := Color(def.pool_color, minf(0.5, 0.12 * p * def.shaft_strength))
		var pts := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 20.0
			pts.append(_px(g.x, g.y) + Vector2(cos(a) * 18.0, sin(a) * 8.0) * S)
		node.draw_colored_polygon(pts, c)


func _draw_shafts(node: Node2D) -> void:
	var t := _time()
	var seen := _seen(340.0)
	var reach := def.shaft_reach
	for g: Dictionary in _near(_gap_cells, seen):
		if not seen.has_point(Vector2(g.x, g.y)):
			continue
		var p := 0.75 + 0.25 * sin(t * 0.6 + g.ph)
		var a1 := minf(0.5, 0.11 * p * def.shaft_strength)
		for piece in g.get("pieces", []):
			var cols := PackedColorArray()
			for tt: float in piece[1]:
				# The draft's stops: 0 at the top, 0.7 a1 at 0.35, a1 at 0.75, 0 where it lands.
				var a := 0.0
				if tt < 0.35:
					a = lerpf(0.0, a1 * 0.7, tt / 0.35)
				elif tt < 0.75:
					a = lerpf(a1 * 0.7, a1, (tt - 0.35) / 0.4)
				else:
					a = lerpf(a1, 0.0, (tt - 0.75) / 0.25)
				cols.append(Color(def.shaft_color, a))
			node.draw_polygon(piece[0], cols)
		# Motes drifting down the shaft (not over the leaves).
		var w: float = g.w
		var base := _px(g.x, g.y)
		for m in 7:
			var f := fmod(t * 0.04 * (1.0 + (m % 3) * 0.3) + m / 7.0, 1.0)
			var al := 1.0 - f
			var at := base + Vector2(roundf(reach.x * al + sin(t + m) * w * 0.3), roundf(reach.y * al)) * S
			var b := minf(1.0, 0.5 * def.shaft_strength * maxf(0.0, sin(t * 2.0 + m * 1.7)))
			if b <= 0.01:
				continue
			var hidden := false
			for ell in g.get("crowns", []):
				if Geometry2D.is_point_in_polygon(at, ell):
					hidden = true
					break
			if not hidden:
				node.draw_rect(Rect2(at, Vector2(S, S)), Color(def.mote_color, b))


func _draw_mist(node: Node2D) -> void:
	if _mist_tex == null:
		return
	var t := _time()
	var seen := _seen(140.0)
	for m in _near(_mist_cells, seen):
		var mx: float = m.x + sin(t * 0.05 * m.vx + m.ph) * 40.0
		var my: float = m.y + sin(t * 0.07 + m.ph) * 4.0
		if not seen.has_point(Vector2(mx, my)):
			continue
		var r: float = m.r
		var a := def.mist_alpha + def.mist_pulse * sin(t * 0.3 + m.ph)
		node.draw_texture_rect(_mist_tex, Rect2(_px(mx - r, my - r * 0.5), Vector2(roundf(r * 2.0), roundf(r)) * S),
				false, Color(1, 1, 1, a))


func _draw_flies(node: Node2D) -> void:
	var t := _time()
	var seen := _seen(24.0)
	for f in _near(_fly_cells, seen):
		if not seen.has_point(Vector2(f.x, f.y)):
			continue
		var fx: float = f.x + sin(t * 0.3 * f.sp + f.ph) * 16.0 + sin(t * 1.1 + f.ph) * 2.0
		var fy: float = f.y + cos(t * 0.23 * f.sp + f.ph * 1.3) * 9.0
		var b := pow(maxf(0.0, sin(t * 1.3 * f.sp + f.ph * 3.0)), 3.0)
		if b < 0.03:
			continue
		var at := _px(fx, fy)
		node.draw_rect(Rect2(at - Vector2(S, S), Vector2(3, 3) * S), Color(190 / 255.0, 240 / 255.0, 90 / 255.0, 0.22 * b))
		node.draw_rect(Rect2(at, Vector2(S, S)), Color(235 / 255.0, 1.0, 150 / 255.0, b))
