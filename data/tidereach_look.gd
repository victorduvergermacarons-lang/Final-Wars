class_name TidereachLook
extends RefCounted
## The rules of the Tidereach look (2026-12-09; the user's Tidereach look draft) that
## tools/once/tidereach_look_zones.gd applies to the map files and the tests check:
## big trees never cover housing, the root-lattice ground is gone, the undergrowth is
## as dense as the draft's, each map has its jungle light.

## The big trees: the jungle clumps and the canopy giants.
const BIG_TREES := ["JT-05-3", "JT-13-1", "TR-04-1", "TR-04-2", "TR-04-3", "TR-04-4",
		"TR-04-5", "TR-04-6", "TR-04-7", "TR-04-8"]
## Housing: houses, huts, the Council hall, the Guild station, pumps, the Ark.
const HOUSING := ["TR-08-1", "TR-08-2", "TR-08-3", "TR-08-4", "TR-08-5", "TR-08-6", "TR-08-7",
		"TR-08-9", "TR-08-13", "TR-08-14", "TR-08-17"]
## The terrain the user found ugly (a brown root lattice; playtest 2026-12-09) and what
## replaces it.
const BAD_TERRAIN := "roots"
const BAD_TERRAIN_BECOMES := "moss"
## Ground that grows undergrowth (the draft's moss, lit moss and mud away from banks).
const UNDERGROWTH_GROUND := ["moss", "swamp_grass", "swamp_moss", "marsh"]
const WATER := ["black_water", "white_water"]


static func art_name(d: ZoneDecor) -> String:
	return d.art.resource_path.get_file().get_basename() if d != null and d.art != null else ""


static func is_big_tree(d: ZoneDecor) -> bool:
	return art_name(d) in BIG_TREES


static func is_housing(d: ZoneDecor) -> bool:
	return art_name(d) in HOUSING


## Whether big tree `tree` covers house `house` on screen: it stands on or next to
## the house's footprint, or it is drawn after part of the house and an opaque pixel
## of its sprite lies over an opaque pixel of the house's.
static func covers(zone: ZoneDef, tree: ZoneDecor, house: ZoneDecor) -> bool:
	for a in tree.footprint():
		for b in house.footprint():
			if absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1:
				return true
	if Iso.depth(tree.front_tile()) < Iso.depth(house.tile):
		return false # wholly behind it: the house is drawn over the tree
	var rt := _opaque_rect(zone, tree)
	var rh := _opaque_rect(zone, house)
	var both := rt.intersection(rh)
	if not both.has_area():
		return false
	var it := _image(tree)
	var ih := _image(house)
	var at := DecorPainter.art_rect(tree, _h(zone, tree))
	var ah := DecorPainter.art_rect(house, _h(zone, house))
	var s := PixelCamera.ART_SCALE
	var y := both.position.y
	while y < both.end.y:
		var x := both.position.x
		while x < both.end.x:
			var pt := Vector2i(((Vector2(x, y) - at.position) / s).floor())
			var ph := Vector2i(((Vector2(x, y) - ah.position) / s).floor())
			if _opaque(it, pt) and _opaque(ih, ph):
				return true
			x += s
		y += s
	return false


## Big trees of `zone` that cover a house.
static func trees_over_housing(zone: ZoneDef) -> Array[ZoneDecor]:
	var out: Array[ZoneDecor] = []
	var houses := zone.decor.filter(func(d): return is_housing(d))
	for d in zone.decor:
		if not is_big_tree(d):
			continue
		for hs in houses:
			if covers(zone, d, hs):
				out.append(d)
				break
	return out


static func _h(zone: ZoneDef, d: ZoneDecor) -> int:
	var f := d.front_tile()
	if f.y < 0 or f.y >= zone.height_rows.size() or f.x < 0 or f.x >= zone.height_rows[f.y].length():
		return 0
	var c := zone.height_rows[f.y][f.x]
	return int(c) if c.is_valid_int() else 0


static func _opaque_rect(zone: ZoneDef, d: ZoneDecor) -> Rect2:
	var r := DecorPainter.art_rect(d, _h(zone, d))
	var box := DecorPainter.art_box(d)
	var s := PixelCamera.ART_SCALE
	return Rect2(r.position + box.position * s, box.size * s)


static var _images := {}


static func _image(d: ZoneDecor) -> Image:
	var key := "%s|%s" % [d.art.resource_path, d.flip]
	if not _images.has(key):
		var img := d.art.get_image()
		if img != null:
			img = img.duplicate()
			img.decompress()
			if d.flip:
				img.flip_x()
		_images[key] = img
	return _images[key]


static func _opaque(img: Image, p: Vector2i) -> bool:
	return img != null and p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height() \
			and img.get_pixelv(p).a > 0.1


# --- Undergrowth (the draft's rule, density "undergrowth") ------------------------

static func hh(x: int, y: int, s: int) -> float:
	return float(hash(Vector3i(x, y, s)) & 0xFFFFFF) / float(0x1000000)


## Smooth value noise (the draft's vn).
static func vn(x: float, y: float, s: int) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var xf := x - xi
	var yf := y - yi
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var a := hh(xi, yi, s)
	var b := hh(xi + 1, yi, s)
	var c := hh(xi, yi + 1, s)
	var d := hh(xi + 1, yi + 1, s)
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v


## The draft: f = (noise x 0.7 + hash x 0.3 + 0.18 near a tree) x density; a plant
## where f > 0.62.
static func wants_undergrowth(p: Vector2i, near_tree: bool, density: float) -> bool:
	var f := (vn(p.x * 0.45, p.y * 0.45, 5) * 0.7 + hh(p.x, p.y, 6) * 0.3 + (0.18 if near_tree else 0.0)) * density
	return f > 0.62


## Reeds on land beside water (the draft's 0.42 x density, at most 1).
static func wants_reeds(p: Vector2i, density: float) -> bool:
	return hh(p.x, p.y, 14) < 0.42 * density


## Lily pads on open water (the draft's 0.06 x density).
static func wants_lilies(p: Vector2i, density: float) -> bool:
	return hh(p.x, p.y, 21) < 0.06 * density
