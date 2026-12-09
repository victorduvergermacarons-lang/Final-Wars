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
	var only := OS.get_environment("WIDEN_ONLY") # road | deepcut | shaft
	if only in ["", "road"]:
		_road(tilesets)
	if only in ["", "deepcut"]:
		_deepcut(tilesets)
	if only == "deepcut_walls":
		_deepcut_walls(tilesets)
	if only in ["", "shaft"]:
		_shaft(tilesets)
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
	# The flats are closed off at both ends (only the old road leads to the
	# neighbouring maps): a high rock wall on the west and east columns.
	_paint(rect(0, 19, 1, 41), "red_wall", 4)
	_paint(rect(58, 19, 59, 41), "red_wall", 4)
	_scatter(2, 19, 57, 40, ["red_boulders", "small_rocks", "weeds", "red_rocks"], 0.07)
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
			_paint([Vector2i(x, y)], "red_wall" if cliff else "red_earth", 6 if cliff else 1)
	# The Old Diggings (x 39-63, rows 0-37): the old shelf opened up.
	for y in range(2, 38):
		for x in range(39, 64):
			_paint([Vector2i(x, y)], "red_earth", 1)
	_paint(rect(39, 0, 65, 1), "red_wall", 6)
	_paint(rect(64, 0, 65, 59), "red_wall", 6)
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


## Adds rooms where the map has holes: `floor` tiles of `terrain` at `h`, walled
## with mine_wall (height 6) on every hole beside them.
func _room(floor: Array[Vector2i], terrain: String, h: int) -> void:
	edit.add_tiles(floor, terrain, h)
	var walls: Array[Vector2i] = []
	for p in floor:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var q := p + Vector2i(dx, dy)
				if edit.in_bounds(q) and not edit.has_tile(q) and not walls.has(q):
					walls.append(q)
	edit.add_tiles(walls, "mine_wall", 6)


## A blob of floor: a rectangle with ragged edges.
func _blob(x0: int, y0: int, x1: int, y1: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p in rect(x0, y0, x1, y1):
		var edge := p.x == x0 or p.x == x1 or p.y == y0 or p.y == y1
		if not edge or rng.randf() < 0.6:
			out.append(p)
	return out


func _spawn(def: EnemyDef, p: Vector2i, level: int) -> void:
	var r := edit.add_thing("enemy", p, def)
	if not r.is_empty():
		edit.zone.enemy_spawns[edit.zone.enemy_spawns.size() - 1].level = level


## The Silent Shaft (66x27 -> 66x50): the Hollow took the wyrms, not the miners.
## Husks, the Grey Overseer, the Foreman and the Grey Heart go; Hollowed Wyrms in
## the upper tunnels and the deep seams (one on each height there), the Hollow
## Brood-Mother in the Brood Hollow below the Old Shift Office, the Grey Galleries
## joining it to the chamber's south side, and the Earth Golem asleep in the
## chamber (its dais flattened).
func _shaft(tilesets: Dictionary) -> void:
	var path := _open("silent_shaft", tilesets)
	var hollowed: EnemyDef = load("res://content/enemies/hollowed_wyrm.tres")
	# Where the upper tunnels' husks stood (their spawns were taken out of the file
	# first, with the deleted enemy files).
	var upper: Array[Vector2i] = [Vector2i(11, 11), Vector2i(10, 16), Vector2i(17, 8), Vector2i(16, 15)]
	edit.zone.enemy_spawns.clear()
	edit.grow_to_include([Vector2i(0, 49)])
	# The chamber: no dais, flat grey floor.
	for p in rect(47, 3, 65, 25):
		if edit.height_at(p) > 0 and edit.height_at(p) < 4:
			edit.set_height([p], 0)
			edit.paint_terrain([p], "grey_rock")
	# The Brood Hollow, below the Old Shift Office (a gap in its south wall).
	_room(_blob(26, 28, 43, 41), "mine_floor", 0)
	_paint(rect(36, 25, 38, 28), "mine_floor", 0)
	for p in rect(27, 29, 42, 40):
		if rng.randf() < 0.25:
			_paint([p], "dark_earth", 0)
	_paint(rect(29, 31, 32, 34), "grey_rock", 1) # a low shelf of grey rock
	# The Grey Galleries, east to the chamber's south side.
	_room(_blob(44, 34, 63, 46), "grey_rock", 0)
	_paint(rect(42, 36, 45, 38), "grey_rock", 0) # joined to the Hollow
	edit.add_tiles(rect(55, 26, 57, 33), "grey_rock", 0)
	_paint(rect(55, 26, 57, 33), "grey_rock", 0) # up into the chamber
	_room(rect(55, 27, 57, 33), "grey_rock", 0)
	for c in [Vector2i(49, 38), Vector2i(53, 42), Vector2i(59, 37), Vector2i(61, 43)]:
		_paint([c, c + Vector2i(1, 0)], "mine_wall", 6) # pillars
	for p in rect(45, 35, 62, 45):
		if edit.terrain_at(p) == "grey_rock" and rng.randf() < 0.05:
			edit.paint_prop([p], "grey_clusters")
	# Hollowed Wyrms: where the husks stood above, one on each height of the seams.
	for t in upper:
		_spawn(hollowed, t, 17)
	var seams := {}
	for p in rect(24, 5, 44, 16):
		var h := edit.height_at(p)
		if edit.has_tile(p) and edit.is_walkable(p) and not seams.has(h) and h <= 3 \
				and edit.prop_at(p) == "" and (p.x + p.y) % 3 == 0:
			seams[h] = p
	for h in seams:
		_spawn(hollowed, seams[h], 18)
	_spawn(hollowed, Vector2i(50, 40), 18)
	_spawn(hollowed, Vector2i(58, 44), 18)
	_spawn(load("res://content/enemies/hollow_broodmother.tres"), Vector2i(35, 36), 19)
	_spawn(load("res://content/enemies/earth_golem.tres"), Vector2i(56, 14), 20)
	edit.zone.encounter = load("res://content/encounters/earth_golem.tres")
	for l in edit.zone.landmarks:
		if l.name == "The Foreman's Chamber":
			l.name = "The Golem's Chamber"
	edit.add_thing("landmark", Vector2i(34, 30), "The Brood Hollow")
	edit.add_thing("landmark", Vector2i(52, 36), "The Grey Galleries")
	print("seam wyrms on heights ", seams.keys())
	_save(path)


## The canyon's outer cliffs as walls (unwalkable), so the only way off the map
## is the old west gate (2026-12-09 fix of the first widening, which left them
## walkable red rock).
func _deepcut_walls(tilesets: Dictionary) -> void:
	var path := _open("deepcut", tilesets)
	edit.paint_terrain(rect(0, 38, 1, 57), "red_wall")
	edit.paint_terrain(rect(64, 0, 65, 59), "red_wall")
	edit.paint_terrain(rect(39, 0, 65, 1), "red_wall")
	_save(path)
