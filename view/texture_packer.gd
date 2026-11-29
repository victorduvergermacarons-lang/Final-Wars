class_name TexturePacker
extends RefCounted
## Packs the small images the world view draws (effect sheets, item icons) into a few
## shared pages, once, when the first world view is set up (fire-optimization, step 3):
## Godot merges consecutive draws only when they use the same texture. The world view
## draws an effect still or a loot icon through of(): an AtlasTexture, a region of a page
## with exactly its pixels, so nothing is drawn differently. The content keeps its own
## textures (tooltips and the UI use their files). Off: every image its own texture.

static var enabled := true
static var _done := false
const PAGE_W := 4608 ## wider than the widest effect strip (4544)
const PAGE_H := 2048
const GAP := 2 ## transparent pixels round each image


static var _packed := {} # texture -> its AtlasTexture


## The packed copy of `tex` for a plain rectangle draw (draw_texture_rect and
## draw_texture_rect_region; not textured polygons, whose UVs Godot doesn't remap), or
## `tex` itself.
static func of(tex: Texture2D) -> Texture2D:
	return _packed.get(tex, tex) if enabled else tex


static func prepare(effects: Dictionary, items: Dictionary) -> void:
	if _done:
		return
	_done = true
	var wanted: Array = []
	for fx in effects.values():
		for t in [fx.sheet, fx.rot_sheet]:
			if t is Texture2D and not wanted.has(t):
				wanted.append(t)
	for it in items.values():
		var t: Variant = it.get("icon")
		if t is Texture2D and not wanted.has(t):
			wanted.append(t)
	_packed = pack(wanted)


## Packs `textures` onto pages, tallest first along shelves. Returns texture -> its
## AtlasTexture (images that can't be read or don't fit keep their own texture).
static func pack(textures: Array) -> Dictionary:
	var imgs := []
	for t in textures:
		var img: Image = t.get_image()
		if img == null or img.get_width() + GAP * 2 > PAGE_W or img.get_height() + GAP * 2 > PAGE_H:
			continue
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		imgs.append([t, img])
	imgs.sort_custom(func(a, b): return a[1].get_height() > b[1].get_height())
	var out := {}
	var st := {"page": null, "places": [], "x": 0, "y": 0, "shelf": 0}
	for e in imgs:
		var img: Image = e[1]
		var w := img.get_width() + GAP * 2
		var h := img.get_height() + GAP * 2
		if st.page != null and int(st.x) + w > PAGE_W:
			st.x = 0
			st.y = int(st.y) + int(st.shelf)
			st.shelf = 0
		if st.page == null or int(st.y) + h > PAGE_H:
			_flush(st, out)
			var page := Image.create(PAGE_W, PAGE_H, false, Image.FORMAT_RGBA8)
			page.fill(Color(0, 0, 0, 0))
			st.page = page
			st.places = []
			st.x = 0
			st.y = 0
			st.shelf = 0
		var at := Vector2i(int(st.x) + GAP, int(st.y) + GAP)
		(st.page as Image).blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
		st.places.append([e[0], at, img.get_size()])
		st.x = int(st.x) + w
		st.shelf = maxi(int(st.shelf), h)
	_flush(st, out)
	return out


static func _flush(st: Dictionary, out: Dictionary) -> void:
	if st.page == null:
		return
	var used_h := maxi(int(st.y) + int(st.shelf), 1)
	var tex := ImageTexture.create_from_image((st.page as Image).get_region(Rect2i(0, 0, PAGE_W, used_h)))
	for pl in st.places:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(Vector2(pl[1]), Vector2(pl[2]))
		out[pl[0]] = a
