extends Node
## Act I rework (2026-12-09): puts the approved Heartland art (HL-01, HL-02, HL-03)
## in Millbrook and the Crossing. The houses were roof blocks 3 levels high; they
## become flat ground under a building sprite (ZoneDecor with `art` and a
## footprint), which blocks walking and sight. The shapes drawn for the well,
## stalls, shrine, crates and signs get their sprites; trees are added (apple
## trees in Millbrook's orchard, birches, oaks, thorn trees on the Crossing's hill).
## Saved through the map editor's ZoneSaver, so walk and sight rows are re-baked.
## Usage: godot --headless --path . res://tools/once/heartland_art.tscn

const ART := "res://assets/props/heartland/%s.png"

var edit: ZoneEdit


func _ready() -> void:
	var tilesets := TilesetData.load_all()
	_millbrook(tilesets)
	_crossing(tilesets)
	get_tree().quit()


func _open(id: String, tilesets: Dictionary) -> String:
	var path := "res://content/zones/%s.tres" % id
	var ts: TilesetData = tilesets["iso_basic"]
	edit = ZoneEdit.new(ZoneEdit.load_working(path, ts), ts)
	return path


func _save(path: String) -> void:
	edit.zone.forget_decor_cache()
	var all: Array[Vector2i] = []
	for y in edit.depth():
		for x in edit.width():
			all.append(Vector2i(x, y))
	edit._rebake(all)
	var saver := ZoneSaver.new()
	var err := saver.save(edit, path)
	print("saved %s (%s): %s" % [path, error_string(err), ", ".join(saver.written)])


static func rect(x0: int, y0: int, x1: int, y1: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			out.append(Vector2i(x, y))
	return out


func _flatten(tiles: Array, terrain: String, h: int) -> void:
	edit.paint_terrain(tiles, terrain)
	edit.set_height(tiles, h)
	edit.paint_prop(tiles, "")


func _sprite(art: String, tile: Vector2i, size := Vector2i.ONE, label := "", flip := false, tall := false,
		kind := ZoneDecor.Kind.LABEL) -> ZoneDecor:
	var d := ZoneDecor.new()
	d.kind = kind
	d.art = load(ART % art)
	d.tile = tile
	d.size = size
	d.label = label
	d.flip = flip
	d.tall = tall
	d.solid = true
	edit.paint_prop(d.footprint(), "")
	return d


func _tree(art: String, tile: Vector2i, flip := false) -> ZoneDecor:
	return _sprite(art, tile, Vector2i.ONE, "", flip, true)


func _millbrook(tilesets: Dictionary) -> void:
	var path := _open("town", tilesets)
	var decor: Array[ZoneDecor] = []
	# Eight thatched cottages, the two designs alternated and mirrored.
	var houses := [[Vector2i(3, 3), "HL-01-1", false], [Vector2i(8, 3), "HL-01-2", true],
			[Vector2i(19, 3), "HL-01-1", true], [Vector2i(3, 9), "HL-01-2", false],
			[Vector2i(20, 11), "HL-01-1", false], [Vector2i(4, 15), "HL-01-2", true],
			[Vector2i(13, 16), "HL-01-1", true], [Vector2i(18, 24), "HL-01-2", false]]
	for h in houses:
		_flatten(rect(h[0].x, h[0].y, h[0].x + 2, h[0].y + 2), "grass", 0)
		decor.append(_sprite(h[1], h[0], Vector2i(3, 3), "", h[2], true))
	_flatten(rect(3, 22, 4, 23), "grass", 0)
	decor.append(_sprite("HL-01-3", Vector2i(3, 22), Vector2i(2, 2), "Healer's Hut", false, true))
	decor.append(_sprite("HL-01-6", Vector2i(14, 10), Vector2i.ONE, "Village Well", false, false, ZoneDecor.Kind.WELL))
	decor.append(_sprite("HL-01-7", Vector2i(9, 8), Vector2i.ONE, "", false, false, ZoneDecor.Kind.STALL))
	decor.append(_sprite("HL-01-11", Vector2i(7, 4), Vector2i.ONE, "", false, false, ZoneDecor.Kind.CRATES))
	decor.append(_sprite("HL-01-11", Vector2i(22, 10), Vector2i.ONE, "", true, false, ZoneDecor.Kind.CRATES))
	decor.append(_sprite("HL-01-12", Vector2i(12, 30), Vector2i.ONE, "Road to the Crossing", false, false,
			ZoneDecor.Kind.SIGN))
	# The orchard: apple trees, a lane left open through the middle.
	for p in [Vector2i(13, 24), Vector2i(16, 24), Vector2i(13, 26), Vector2i(16, 26), Vector2i(13, 28),
			Vector2i(16, 28)]:
		decor.append(_tree("HL-03-2", p, p.x == 16))
	# Birches along the hedges.
	for p in [Vector2i(1, 6), Vector2i(1, 12), Vector2i(1, 18), Vector2i(30, 11), Vector2i(30, 14),
			Vector2i(26, 2)]:
		decor.append(_tree("HL-03-3", p, p.y % 2 == 0))
	edit.zone.decor = decor
	_save(path)


func _crossing(tilesets: Dictionary) -> void:
	var path := _open("crossing", tilesets)
	var decor: Array[ZoneDecor] = []
	# The Floor Guild Hall on its plinth (level 1).
	_flatten(rect(2, 4, 6, 10), "cobble", 1)
	decor.append(_sprite("HL-02-1", Vector2i(2, 4), Vector2i(5, 7), "Floor Guild Hall", false, true))
	# The Crossed Keys Inn: its walls stand on 5 x 6; the back row and column are a
	# cobbled yard.
	_flatten(rect(2, 24, 7, 30), "cobble", 0)
	decor.append(_sprite("HL-02-2", Vector2i(3, 25), Vector2i(5, 6), "The Crossed Keys Inn", false, true))
	decor.append(_sprite("HL-01-11", Vector2i(2, 24), Vector2i.ONE, "", false, false, ZoneDecor.Kind.CRATES))
	decor.append(_sprite("HL-01-11", Vector2i(8, 30), Vector2i.ONE, "", true, false, ZoneDecor.Kind.CRATES))
	# Two plain cottages south of the inn (clear of the people at the inn door).
	decor.append(_sprite("HL-02-3", Vector2i(2, 32), Vector2i(3, 3), "", false, true))
	decor.append(_sprite("HL-02-3", Vector2i(6, 32), Vector2i(3, 3), "", true, true))
	# The market.
	decor.append(_sprite("HL-01-6", Vector2i(17, 17), Vector2i.ONE, "Crossing Well", false, false, ZoneDecor.Kind.WELL))
	decor.append(_sprite("HL-01-7", Vector2i(14, 24), Vector2i.ONE, "Market", false, false, ZoneDecor.Kind.STALL))
	decor.append(_sprite("HL-01-8", Vector2i(17, 24), Vector2i.ONE, "", false, false, ZoneDecor.Kind.STALL))
	decor.append(_sprite("HL-01-9", Vector2i(20, 24), Vector2i.ONE, "", false, false, ZoneDecor.Kind.STALL))
	# The graveyard shrine on its knoll, under birches and an oak.
	decor.append(_sprite("HL-01-10", Vector2i(32, 31), Vector2i.ONE, "Graveyard Shrine", false, false,
			ZoneDecor.Kind.SHRINE))
	decor.append(_tree("HL-03-1", Vector2i(30, 34)))
	decor.append(_tree("HL-03-3", Vector2i(35, 31)))
	decor.append(_tree("HL-03-3", Vector2i(35, 35), true))
	# Signposts on the roads out.
	decor.append(_sprite("HL-01-12", Vector2i(3, 17), Vector2i.ONE, "Windsteppe", true, false, ZoneDecor.Kind.SIGN))
	decor.append(_sprite("HL-01-12", Vector2i(36, 17), Vector2i.ONE, "Road to Deepcut", false, false,
			ZoneDecor.Kind.SIGN))
	decor.append(_sprite("HL-01-12", Vector2i(7, 1), Vector2i.ONE, "Millbrook", false, false, ZoneDecor.Kind.SIGN))
	# Thorn trees on the rocky hill, oaks on the green.
	for p in [Vector2i(29, 3), Vector2i(33, 5), Vector2i(36, 8), Vector2i(30, 10), Vector2i(35, 12)]:
		decor.append(_tree("HL-03-4", p, p.x % 2 == 1))
	for p in [Vector2i(14, 3), Vector2i(21, 8), Vector2i(31, 22)]:
		decor.append(_tree("HL-03-1", p, p.x % 2 == 1))
	edit.zone.decor = decor
	_save(path)
