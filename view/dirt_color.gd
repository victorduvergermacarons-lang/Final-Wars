class_name DirtColor
extends RefCounted
## The colour of dug earth on a tile (a burrowing wyrm's mound and tunnel trail):
## the average of the tile's top face, a little darker, so it reads as the same
## ground turned over (green-brown on grass, red on the canyon, grey in the mine).
## Tiles without art (placeholder maps): a plain brown.

const PLACEHOLDER := Color(0.42, 0.31, 0.2)
const DARKEN := 0.22

static var _cache := {} # "tileset/tile id" -> Color


## Dug earth on `tile` of `zone`.
static func for_tile(zone: ZoneDef, tile: Vector2i, tilesets: Dictionary) -> Color:
	if zone == null or not zone.has_terrain() or not zone.has_tile(tile):
		return PLACEHOLDER
	var ts: TilesetData = tilesets.get(zone.tileset)
	if ts == null:
		return PLACEHOLDER
	var terrain := zone.terrain_at(tile)
	if not ts.terrains.has(terrain):
		return PLACEHOLDER
	return of_tile_id(ts, ts.pick(terrain, tile))


## Dug earth of one tile image: the opaque pixels of its top face (the diamond
## below the top corner), averaged, then darkened.
static func of_tile_id(ts: TilesetData, tile_id: int) -> Color:
	var key := "%s/%d" % [ts.id, tile_id]
	if _cache.has(key):
		return _cache[key]
	var color := PLACEHOLDER
	var path := ts.tile_path(tile_id)
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	var img: Image = tex.get_image() if tex != null else null
	if img != null:
		if img.is_compressed():
			img.decompress()
		var w := ts.cell_size.x
		var top := ts.top_y
		var sum := Vector3.ZERO
		var n := 0
		# The top face: a diamond w wide and w/2 tall, its top corner at (w/2, top).
		for y in range(top, mini(top + w / 2, img.get_height())):
			var half := (w / 2) - absi(y - top - w / 4) * 2
			for x in range(maxi(w / 2 - half, 0), mini(w / 2 + half, img.get_width())):
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					sum += Vector3(c.r, c.g, c.b)
					n += 1
		if n > 0:
			var avg := sum / n
			color = Color(avg.x, avg.y, avg.z).darkened(DARKEN)
	_cache[key] = color
	return color
