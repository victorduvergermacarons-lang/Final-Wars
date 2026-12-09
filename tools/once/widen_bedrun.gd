extends Node
## Act I rework (2026-12-09): widens the Road to Deepcut (60x22 -> 60x44) and Deepcut
## (44x40 -> 66x60) toward their south-west and south-east sides (no coordinate
## moves, so doors, edges and quests stay where they are), paints the new ground,
## moves the southern border out to the new edge, and places Burrowing Wyrms. It
## also replaces Deepcut's Human Husks (the Hollow never touches people) with wyrms.
## Saved through the map editor's ZoneSaver, so walk and sight rows are re-baked.
## Usage: godot --headless --path . res://tools/once/widen_bedrun.tscn

var rng := RandomNumberGenerator.new()
var edit: ZoneEdit
var wyrm: EnemyDef


func _ready() -> void:
	rng.seed = 2026_12_09
	var tilesets := TilesetData.load_all()
	wyrm = load("res://content/enemies/burrowing_wyrm.tres")
	_road(tilesets)
	_deepcut(tilesets)
	get_tree().quit()


func _open(id: String, tilesets: Dictionary) -> String:
	var path := "res://content/zones/%s.tres" % id
	var ts: TilesetData = tilesets["iso_basic"]
	edit = ZoneEdit.new(ZoneEdit.load_working(path, ts), ts)
	return path


func _save(path: String) -> void:
	var saver := ZoneSaver.new()
	var err := saver.save(edit, path)
	print("saved %s (%s): %s" % [path, error_string(err), ", ".join(saver.written)])


static func rect(x0: int, y0: int, x1: int, y1: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			out.append(Vector2i(x, y))
	return out


func _paint(tiles: Array, terrain: String, h: int) -> void:
	edit.paint_terrain(tiles, terrain)
	edit.set_height(tiles, h)
	edit.paint_prop(tiles, "")


## Copies one row (terrain and height) of the map to another row.
func _copy_row(from_y: int, to_y: int) -> void:
	for x in edit.width():
		var p := Vector2i(x, from_y)
		var q := Vector2i(x, to_y)
		edit.paint_terrain([q], edit.terrain_at(p))
		edit.set_height([q], edit.height_at(p))
		edit.paint_prop([q], edit.prop_at(p))


## A flat-topped rock outcrop with a ramp on its west side.
func _mesa(x0: int, y0: int, x1: int, y1: int, h: int, rock := "red_rock") -> void:
	_paint(rect(x0, y0, x1, y1), rock, h)
	var mid := (y0 + y1) / 2
	_paint([Vector2i(x0 - 1, mid), Vector2i(x0 - 1, mid + 1)], "red_earth", maxi(h - 1, 0))


## Scatters props on walkable ground in a rectangle.
func _scatter(x0: int, y0: int, x1: int, y1: int, groups: Array, chance: float) -> void:
	for p in rect(x0, y0, x1, y1):
		if edit.prop_at(p) == "" and edit.terrain_at(p) not in ["path", "ford", "grey_water"] \
				and rng.randf() < chance:
			edit.paint_prop([p], groups[rng.randi() % groups.size()])


func _wyrm(p: Vector2i, level: int) -> void:
	var r := edit.add_thing("enemy", p, wyrm)
	if not r.is_empty():
		edit.zone.enemy_spawns[edit.zone.enemy_spawns.size() - 1].level = level


## The Road to Deepcut: the scrub flats south of the grey stream, two fords over it,
## a trail looping between them, red mesas and wyrm ground.
func _road(tilesets: Dictionary) -> void:
	var path := _open("deepcut_road", tilesets)
	edit.resize({Vector2i.DOWN: 22}, "red_earth", 0)
	# The old southern border (rows 20-21) moves to the new edge (rows 42-43).
	_copy_row(20, 42)
	_copy_row(21, 43)
	# The flats: grass to the west turning to red earth, as north of the stream.
	for y in range(19, 42):
		for x in 60:
			var west := x < 22 + rng.randi_range(-2, 2)
			_paint([Vector2i(x, y)], "grass" if west else "red_earth", 0)
	# Fords over the stream (rows 17-18).
	_paint(rect(12, 17, 13, 18), "ford", 0)
	_paint(rect(46, 17, 47, 18), "ford", 0)
	# A trail from one ford to the other, dipping south through the flats.
	var trail: Array[Vector2i] = []
	for y in range(19, 31):
		trail.append_array([Vector2i(12, y), Vector2i(13, y)])
		trail.append_array([Vector2i(46, y), Vector2i(47, y)])
	for x in range(12, 48):
		trail.append_array([Vector2i(x, 31), Vector2i(x, 32)])
	_paint(trail, "path", 0)
	# Red mesas and a broken ridge along the south.
	_mesa(20, 22, 25, 27, 2)
	_mesa(33, 34, 39, 38, 3)
	_mesa(52, 22, 56, 26, 2)
	_mesa(4, 34, 8, 38, 2)
	for x in range(0, 60, 1):
		if rng.randf() < 0.55:
			_paint([Vector2i(x, 41)], "red_rock", 1)
	# Cracked wyrm ground in the middle of the flats.
	for p in rect(26, 22, 44, 29):
		if rng.randf() < 0.35:
			_paint([p], "cracked", 0)
	_scatter(0, 19, 59, 40, ["red_boulders", "small_rocks", "weeds", "red_rocks"], 0.07)
	for p in [Vector2i(30, 25), Vector2i(41, 24), Vector2i(17, 36), Vector2i(48, 37)]:
		_wyrm(p, 14)
	_save(path)


## Deepcut: the Old Diggings east of the town (open pits, spoil heaps) and the lower
## canyon south of it, with wyrms where the miners dug too deep.
func _deepcut(tilesets: Dictionary) -> void:
	var path := _open("deepcut", tilesets)
	# The husks go: the Hollow never touches people. Wyrms come up where they stood.
	var husk_tiles: Array[Vector2i] = []
	for i in range(edit.zone.enemy_spawns.size() - 1, -1, -1):
		var s: EnemySpawn = edit.zone.enemy_spawns[i]
		if s.enemy.id == &"human_husk":
			husk_tiles.append(s.tile)
			edit.zone.enemy_spawns.remove_at(i)
	edit.resize({Vector2i.RIGHT: 22, Vector2i.DOWN: 20}, "red_earth", 1)
	# Old borders out to the new edges: south rows 38-39 -> 58-59.
	_copy_row(38, 58)
	_copy_row(39, 59)
	# The lower canyon (rows 38-57): red earth at the town's level, a path south.
	for y in range(38, 58):
		for x in range(0, 66):
			var cliff := x < 2 or x > 63
			_paint([Vector2i(x, y)], "red_rock" if cliff else "red_earth", 6 if cliff else 1)
	# The Old Diggings (x 39-63, rows 0-37): the old shelf opened up.
	for y in range(2, 38):
		for x in range(39, 64):
			_paint([Vector2i(x, y)], "red_earth", 1)
	_paint(rect(39, 0, 65, 1), "red_rock", 6)
	_paint(rect(64, 0, 65, 59), "red_rock", 6)
	# Pits (dug down to 0) and spoil heaps (2-3).
	for r in [[44, 5, 49, 10], [54, 14, 59, 19], [45, 26, 50, 31], [20, 44, 26, 49]]:
		_paint(rect(r[0], r[1], r[2], r[3]), "cracked", 0)
		_paint([Vector2i(r[0] - 1, r[1] + 2)], "red_earth", 0) # a way down
	_mesa(55, 4, 59, 8, 3)
	_mesa(41, 16, 45, 20, 2)
	_mesa(56, 28, 60, 33, 2)
	_mesa(36, 50, 41, 54, 3)
	_mesa(8, 47, 12, 52, 2)
	# Paths: from the mine yard east into the diggings, and down into the canyon.
	_paint(rect(39, 12, 52, 13), "path", 1)
	_paint(rect(51, 13, 52, 24), "path", 1)
	_paint(rect(30, 37, 31, 56), "path", 1)
	_paint(rect(14, 40, 31, 41), "path", 1)
	_scatter(39, 2, 63, 37, ["red_boulders", "red_rocks", "small_rocks", "grey_clusters"], 0.06)
	_scatter(2, 38, 63, 57, ["red_boulders", "red_rocks", "small_rocks", "weeds"], 0.06)
	for t in husk_tiles:
		_wyrm(t, 15)
	for p in [Vector2i(47, 8), Vector2i(57, 17), Vector2i(48, 29), Vector2i(23, 47), Vector2i(50, 45)]:
		_wyrm(p, 15)
	_save(path)
