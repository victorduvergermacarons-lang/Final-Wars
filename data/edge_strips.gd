class_name EdgeStrips
extends RefCounted
## Edge strips along a map's north borders (Act I rework, 2026-12-09): 4-tile cliff,
## hedge and canopy pieces from content/edges/edge_kits.json, placed as decor
## sprites on the border row. The north-east border (y = 0) takes pieces facing
## front-left (L, tiles along x); the north-west border (x = 0) pieces facing
## front-right (R, tiles along y). Rules:
## - neighbouring pieces' ridge heights step by at most one level;
## - where a road crosses the border, a road end (down to 0) or the low ridge
##   stands beside the gap;
## - a two-tile river crossing gets a waterfall piece with its notch over the water;
## - a run's ends (and any tiles left over) get scree props on the tile in front.
## Border tiles under a piece become the ground in front of them, at its height,
## and the piece blocks walking and sight there (gates keep working).

const KITS_PATH := "res://content/edges/edge_kits.json"
const NORTH_EAST := Vector2i(0, -1)
const NORTH_WEST := Vector2i(-1, 0)

static var _kits: Dictionary


static func kits() -> Dictionary:
	if _kits.is_empty():
		_kits = JSON.parse_string(FileAccess.get_file_as_string(KITS_PATH))
	return _kits


static func facing_of(side: Vector2i) -> String:
	return "L" if side == NORTH_EAST else "R"


## The border tiles of `side`, in order along it (low coordinate first), without
## the corner (0, 0) both borders share.
static func border(zone: ZoneDef, side: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n := zone.get_width() if side == NORTH_EAST else zone.height_rows.size()
	for i in range(1, n):
		out.append(Vector2i(i, 0) if side == NORTH_EAST else Vector2i(0, i))
	return out


static func _piece(kit: Dictionary, id: String) -> Dictionary:
	for p in kit.pieces:
		if p.id == id:
			return p
	return {}


## Plans the pieces for one border: [{"piece": {...}, "start": index into
## border()}], plus scree spots: {"pieces": [...], "scree": [tiles in front]}.
## `walk_open(p)`: the tile is a gate (a road crossing); `water(p)`: a river tile.
static func plan(tiles: Array[Vector2i], facing: String, kit: Dictionary, family: String,
		walk_open: Callable, water: Callable, rng: RandomNumberGenerator) -> Dictionary:
	var n := tiles.size()
	var kind := []  # per tile: "wall", "gate", "water"
	for t in tiles:
		kind.append("gate" if walk_open.call(t) else ("water" if water.call(t) else "wall"))
	var placed := []
	var used := {}
	# Waterfalls over two-tile rivers (one land tile each side).
	var i := 0
	while i < n:
		if kind[i] == "water":
			var j := i
			while j < n and kind[j] == "water":
				j += 1
			var fall := _pick(kit, facing, "waterfall")
			if j - i == 2 and i >= 1 and j < n and kind[i - 1] == "wall" and kind[j] == "wall" and not fall.is_empty():
				placed.append({"piece": fall, "start": i - 1})
				for k in range(i - 1, i + 3):
					used[k] = true
			i = j
		else:
			i += 1
	# Runs of wall tiles between gates, rivers and waterfalls.
	var scree: Array[Vector2i] = []
	i = 0
	while i < n:
		if kind[i] != "wall" or used.has(i):
			i += 1
			continue
		var j := i
		while j < n and kind[j] == "wall" and not used.has(j):
			j += 1
		_fill(tiles, i, j, kind, used, placed, scree, facing, kit, family, rng)
		i = j
	placed.sort_custom(func(a, b): return a.start < b.start)
	return {"pieces": placed, "scree": scree}


static func _pick(kit: Dictionary, facing: String, family: String) -> Dictionary:
	for p in kit.pieces:
		if p.facing == facing and p.family == family:
			return p
	return {}


## Fills tiles [a, b) with pieces; leftovers and the run's ends get scree.
static func _fill(tiles: Array[Vector2i], a: int, b: int, kind: Array, used: Dictionary, placed: Array,
		scree: Array[Vector2i], facing: String, kit: Dictionary, family: String, rng: RandomNumberGenerator) -> void:
	var count := (b - a) / 4
	var spare := (b - a) % 4
	var lo_gate: bool = a > 0 and kind[a - 1] == "gate"
	var hi_gate: bool = b < tiles.size() and kind[b] == "gate"
	# Heights the run must meet at its ends (a waterfall beside it).
	var lo_fixed := -1
	var hi_fixed := -1
	for p in placed:
		if p.start + 4 == a:
			lo_fixed = int(p.piece.bounds[4])
		if p.start == b:
			hi_fixed = int(p.piece.bounds[0])
	# Low coordinate gate: L takes the low ridge (rising from it), R the road end.
	# High coordinate gate: L takes the road end (falling to it), R the low ridge.
	var first_forced := ""
	var last_forced := ""
	if lo_gate:
		first_forced = kit.low.L if facing == "L" else kit.road_end.R
	if hi_gate:
		last_forced = kit.road_end.L if facing == "L" else kit.low.R
	# Leftover tiles go to the low end when nothing waits there, else the high end.
	var start := a + spare if not lo_gate and lo_fixed < 0 else a
	for k in range(a, b):
		if k < start or k >= start + count * 4:
			scree.append(_front(tiles[k], facing))
	if count == 0:
		return
	if count == 1 and first_forced != "" and last_forced != "":
		last_forced = ""
	var chain := _chain(count, facing, kit, family, first_forced, last_forced, lo_fixed if start == a else -1,
			hi_fixed if start + count * 4 == b else -1, rng)
	for k in chain.size():
		placed.append({"piece": chain[k], "start": start + k * 4})
		for t in range(start + k * 4, start + k * 4 + 4):
			used[t] = true
	# Scree at the run's ends where it meets nothing (a corner, leftovers).
	if not lo_gate and lo_fixed < 0:
		scree.append(_front(tiles[start], facing))
	if not hi_gate and hi_fixed < 0:
		scree.append(_front(tiles[start + count * 4 - 1], facing))


## The tile in front of border tile `t` (inside the map).
static func _front(t: Vector2i, facing: String) -> Vector2i:
	return t + (Vector2i(0, 1) if facing == "L" else Vector2i(1, 0))


## A sequence of `count` pieces whose heights step by at most one between
## neighbours: the family's pieces first, rock pieces to bridge where needed.
static func _chain(count: int, facing: String, kit: Dictionary, family: String, first_forced: String,
		last_forced: String, lo_fixed: int, hi_fixed: int, rng: RandomNumberGenerator) -> Array:
	var options := []
	for p in kit.pieces:
		if p.facing == facing and (p.family == family or p.family == "rock" or p.id in [first_forced, last_forced]):
			options.append(p)
	# Cheapest path through the pieces (dynamic programming over positions).
	var cost := []
	var back := []
	for k in count:
		var row := []
		var brow := []
		for o in options.size():
			var p: Dictionary = options[o]
			var c := 0.0 if p.family == family else 1.0
			c += rng.randf() * 0.4
			var ok := true
			if k == 0:
				if first_forced != "":
					ok = p.id == first_forced
				elif lo_fixed >= 0:
					ok = absi(int(p.bounds[0]) - lo_fixed) <= 1
			if k == count - 1:
				if last_forced != "":
					ok = ok and p.id == last_forced
				elif hi_fixed >= 0:
					ok = ok and absi(int(p.bounds[4]) - hi_fixed) <= 1
			var best := INF
			var from := -1
			if k == 0:
				best = 0.0
			else:
				for q in options.size():
					if cost[k - 1][q] == INF:
						continue
					if absi(int(options[q].bounds[4]) - int(p.bounds[0])) > 1:
						continue
					var cq: float = cost[k - 1][q] + (0.6 if q == o else 0.0)
					if cq < best:
						best = cq
						from = q
			row.append(c + best if ok and best < INF else INF)
			brow.append(from)
		cost.append(row)
		back.append(brow)
	var end := -1
	for o in options.size():
		if cost[count - 1][o] < INF and (end < 0 or cost[count - 1][o] < cost[count - 1][end]):
			end = o
	if end < 0: # no chain fits the forced ends: drop them
		if first_forced != "" or last_forced != "" or lo_fixed >= 0 or hi_fixed >= 0:
			return _chain(count, facing, kit, family, "", "", -1, -1, rng)
		return []
	var out := []
	var o := end
	for k in range(count - 1, -1, -1):
		out.push_front(options[o])
		o = back[k][o]
	return out


## Decor for a plan: the pieces (solid, tall, anchored) and the scree props
## (looks only).
static func decor_for(plan_out: Dictionary, tiles: Array[Vector2i], facing: String, kit: Dictionary,
		rng: RandomNumberGenerator) -> Array[ZoneDecor]:
	var out: Array[ZoneDecor] = []
	var anchor: Array = kits().anchor[facing]
	for p in plan_out.pieces:
		var d := ZoneDecor.new()
		d.kind = ZoneDecor.Kind.LABEL
		d.art = load(p.piece.art)
		d.tile = tiles[p.start]
		d.size = Vector2i(4, 1) if facing == "L" else Vector2i(1, 4)
		d.anchor = Vector2(anchor[0], anchor[1])
		d.tall = true
		d.solid = true
		out.append(d)
	for t: Vector2i in plan_out.scree:
		var d := ZoneDecor.new()
		d.kind = ZoneDecor.Kind.LABEL
		d.art = load(kit.scree[rng.randi() % kit.scree.size()])
		d.tile = t
		d.flip = rng.randf() < 0.5
		d.anchor = Vector2(16, 16) # a 32 x 32 cell: the tile's back corner
		d.solid = false
		out.append(d)
	return out
