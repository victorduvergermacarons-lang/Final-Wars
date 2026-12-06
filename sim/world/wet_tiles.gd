class_name WetTiles
extends RefCounted
## Wet and frozen ground in one zone (the Water bench's WET and FRZ tile rows; the host
## owns them, clients get them in every snapshot with their end times).
##
## - A wet tile lasts until its end time (WETT "dur", 12 s). Water tiles and tiles
##   missing from the map never get wet, nor a frozen tile.
## - Ice on a wet tile freezes it: it stays frozen for the wet time it had left, the frost
##   spreading from `from` (a tile-space point) since `at`; frozen tiles slow (×1.5,
##   water_frost_slow) whoever walks on them.
## - Ground ice (Frost Ring, Frost Spikes, Ice Prison, the Ice Slide strip, Frost Breath's
##   frost) freezes tiles whether they were wet or not.
## - A frozen tile melts at its end time into a full wet tile.

var wet := {}    ## Vector2i -> end time
var frozen := {} ## Vector2i -> {"end", "at", "from": Vector2}
var _changed := false


func is_wet(t: Vector2i) -> bool:
	return wet.has(t)


func is_frozen(t: Vector2i) -> bool:
	return frozen.has(t)


## Whether this tile can hold ground water: on the map and not water already.
static func can_hold(grid: GridModel, zone: ZoneDef, t: Vector2i) -> bool:
	if grid == null or not grid.in_bounds(t) or not grid.has_tile(t):
		return false
	if grid.is_water(t) or (zone != null and zone.water_tiles.has(t)):
		return false
	return true


## Wets a tile until `until` (keeps a later end). Frozen tiles stay frozen.
func wet_tile(grid: GridModel, zone: ZoneDef, t: Vector2i, until: float) -> bool:
	if frozen.has(t) or not can_hold(grid, zone, t):
		return false
	if float(wet.get(t, -1.0)) < until:
		wet[t] = until
		_changed = true
	return true


## Freezes a wet tile (it keeps the wet time it had left). False when it wasn't wet.
func freeze_wet(t: Vector2i, now: float, from: Vector2) -> bool:
	if not wet.has(t):
		return false
	frozen[t] = {"end": maxf(float(wet[t]), now + 0.1), "at": now, "from": from}
	wet.erase(t)
	_changed = true
	return true


## Ground ice: freezes the tile for `seconds`, wet or not (a wet tile keeps its longer end).
func freeze_ground(grid: GridModel, zone: ZoneDef, t: Vector2i, now: float, seconds: float, from: Vector2) -> bool:
	if not can_hold(grid, zone, t):
		return false
	var end := now + seconds
	if wet.has(t):
		end = maxf(end, float(wet[t]))
		wet.erase(t)
	if frozen.has(t):
		frozen[t].end = maxf(float(frozen[t].end), end)
	else:
		frozen[t] = {"end": end, "at": now, "from": from}
	_changed = true
	return true


## Takes the water of a wet tile (an Ice ability's source): it dries.
func dry(t: Vector2i) -> void:
	if wet.erase(t):
		_changed = true


## Ends what ran out: wet tiles dry, frozen tiles melt into wet tiles lasting
## `wet_seconds`. Returns the tiles that melted.
func tick(now: float, wet_seconds: float) -> Array[Vector2i]:
	var melted: Array[Vector2i] = []
	for t in wet.keys():
		if float(wet[t]) <= now:
			wet.erase(t)
			_changed = true
	for t in frozen.keys():
		if float(frozen[t].end) <= now:
			frozen.erase(t)
			wet[t] = now + wet_seconds
			melted.append(t)
			_changed = true
	return melted


## The nearest wet tile between `from` and `to` (tile-space points, the bench's
## iceSource): along the line from a little behind the hero to a little past the
## target, at most 0.9 tile to its side. null if none.
func nearest_on_line(from: Vector2, to: Vector2) -> Variant:
	var d := to - from
	var D := maxf(d.length(), 0.001)
	var u := d / D
	var slack := 4.0 / WaterLook.TILE_PX # the bench's 4 px
	var best: Variant = null
	var bd := INF
	for t: Vector2i in wet:
		var c := Vector2(t) - from
		var along := c.dot(u)
		var lat := absf(c.x * -u.y + c.y * u.x)
		if along < -slack or along > D + slack or lat > 0.9:
			continue
		var dist := c.length()
		if dist < bd:
			bd = dist
			best = t
	return best


func take_changed() -> bool:
	var c := _changed
	_changed = false
	return c


## For snapshots: {"w": [[x, y, end]...], "f": [[x, y, end, at, from_x, from_y]...]}.
func to_snap() -> Dictionary:
	var w := []
	for t: Vector2i in wet:
		w.append([t.x, t.y, wet[t]])
	var f := []
	for t: Vector2i in frozen:
		var e: Dictionary = frozen[t]
		f.append([t.x, t.y, e.end, e.at, e.from.x, e.from.y])
	return {"w": w, "f": f}


static func from_snap(d: Dictionary) -> WetTiles:
	var out := WetTiles.new()
	for r in d.get("w", []):
		out.wet[Vector2i(int(r[0]), int(r[1]))] = float(r[2])
	for r in d.get("f", []):
		out.frozen[Vector2i(int(r[0]), int(r[1]))] = {"end": float(r[2]), "at": float(r[3]), "from": Vector2(float(r[4]), float(r[5]))}
	return out
