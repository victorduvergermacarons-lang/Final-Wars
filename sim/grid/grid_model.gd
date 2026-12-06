class_name GridModel
extends RefCounted
## Logical tile grid: height, walkability and sight blocking per tile.
## Independent of visuals.
## Coordinates are Vector2i(x, y); movement is 4-directional.

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var width: int = 0
var depth: int = 0
var _heights := PackedInt32Array()
var _walkable := PackedByteArray()
## Tiles that block line of sight and projectiles whatever their height (a tall
## boulder prop, a rock standing in the river).
var _sight_blocked := PackedByteArray()
## Tiles whose floor is slippery (free movement accelerates and stops more slowly
## there): tile -> friction (1 = normal). Empty on every map today.
var _friction := {}
## 0 where the map has no tile (ZoneDef.NO_TILE): a wall for walkers and fliers,
## height 0 and open to line of sight, so shots fly over it.
var _exists := PackedByteArray()
## Water tiles (rivers, ponds; ZoneDef.water_tiles): hovering units glide over
## them and over holes (BuffDef.hover).
var _water := {}


func _init(p_width: int = 0, p_depth: int = 0, fill_height: int = 0) -> void:
	width = p_width
	depth = p_depth
	_heights.resize(width * depth)
	_heights.fill(fill_height)
	_walkable.resize(width * depth)
	_walkable.fill(1)
	_sight_blocked.resize(width * depth)
	_sight_blocked.fill(0)
	_exists.resize(width * depth)
	_exists.fill(1)


## Builds a grid from zone data. Returns null (and logs) if the zone is invalid.
static func from_zone(zone: ZoneDef) -> GridModel:
	var errors := zone.validate()
	if not errors.is_empty():
		push_error("Invalid zone: " + "; ".join(errors))
		return null
	var grid := GridModel.new(zone.get_width(), zone.get_depth())
	for y in grid.depth:
		var hrow := zone.height_rows[y]
		var wrow := zone.walk_rows[y]
		for x in grid.width:
			if hrow[x] == ZoneDef.NO_TILE:
				grid.remove_tile(Vector2i(x, y))
				continue
			grid.set_tile(Vector2i(x, y), ZoneDef.parse_height(hrow[x]), wrow[x] == ".")
			if not zone.sight_rows.is_empty():
				grid.set_blocks_sight(Vector2i(x, y), zone.sight_rows[y][x] == "#")
	for t in zone.friction_tiles:
		grid.set_friction(t, zone.friction_tiles[t])
	for t in zone.water_tiles:
		grid._water[t] = true
	return grid


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < depth


func set_tile(p: Vector2i, h: int, walkable: bool) -> void:
	var i := _index(p)
	_heights[i] = h
	_walkable[i] = 1 if walkable else 0
	_exists[i] = 1


## Whether the map has a tile at `p` (inside it and not a hole in its shape).
func has_tile(p: Vector2i) -> bool:
	return in_bounds(p) and _exists[_index(p)] == 1


## Makes `p` a hole in the map's shape: no tile, a wall to everyone.
func remove_tile(p: Vector2i) -> void:
	var i := _index(p)
	_exists[i] = 0
	_heights[i] = 0
	_walkable[i] = 0
	_sight_blocked[i] = 0


## Every tile's height, row by row (index y × width + x). Read-only: the view
## compares it between frames to spot terrain changes.
func heights() -> PackedInt32Array:
	return _heights


func height_at(p: Vector2i) -> int:
	return _heights[_index(p)] if in_bounds(p) else 0


func blocks_sight(p: Vector2i) -> bool:
	return in_bounds(p) and _sight_blocked[_index(p)] == 1


func set_blocks_sight(p: Vector2i, blocks: bool) -> void:
	_sight_blocked[_index(p)] = 1 if blocks else 0


## Water, or a hole inside the map: a hovering unit can glide over it.
func hoverable(p: Vector2i) -> bool:
	return in_bounds(p) and (_water.has(p) or not has_tile(p))


## Whether this tile is water (a river, a pond).
func is_water(p: Vector2i) -> bool:
	return _water.has(p)


func set_water(p: Vector2i, water: bool) -> void:
	if water:
		_water[p] = true
	else:
		_water.erase(p)


func is_walkable(p: Vector2i) -> bool:
	return in_bounds(p) and _walkable[_index(p)] == 1


func friction_at(p: Vector2i) -> float:
	return _friction.get(p, 1.0)


func set_friction(p: Vector2i, f: float) -> void:
	if is_equal_approx(f, 1.0):
		_friction.erase(p)
	else:
		_friction[p] = clampf(f, 0.02, 1.0)


## Whether an actor with `jump` can step from `from` to the adjacent tile `to`.
## Climbing is limited by jump; dropping is limited by `max_drop` (-1 = unlimited).
## Occupancy is not checked here.
func can_step(from: Vector2i, to: Vector2i, jump: int, max_drop: int = -1) -> bool:
	if distance(from, to) != 1 or not is_walkable(to) or not in_bounds(from):
		return false
	var rise := height_at(to) - height_at(from)
	if rise > jump:
		return false
	if max_drop >= 0 and -rise > max_drop:
		return false
	return true


## Flying (EnemyDef.flying): any walkable tile, whatever its height; walls, water
## and other unwalkable tiles only if they rise at most `max_wall_rise` levels
## above `from`; never tiles that block sight (tall rocks and props).
func can_fly(from: Vector2i, to: Vector2i, max_wall_rise: int) -> bool:
	if distance(from, to) != 1 or not in_bounds(from) or not has_tile(to) or blocks_sight(to):
		return false
	return is_walkable(to) or height_at(to) - height_at(from) <= max_wall_rise


## Height levels `from` stands above `to` (negative if below).
func height_advantage(from: Vector2i, to: Vector2i) -> int:
	return height_at(from) - height_at(to)


func _index(p: Vector2i) -> int:
	return p.y * width + p.x
