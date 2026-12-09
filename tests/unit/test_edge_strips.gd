extends GutTest
## Edge strips on the north borders (EdgeStrips, content/edges/edge_kits.json).

var kit: Dictionary


func before_all() -> void:
	kit = EdgeStrips.kits()["heartland"]


func _line(n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in n:
		out.append(Vector2i(i + 1, 0))
	return out


func _check_steps(pieces: Array) -> void:
	for k in range(1, pieces.size()):
		var a: Dictionary = pieces[k - 1]
		var b: Dictionary = pieces[k]
		if a.start + 4 == b.start:
			assert_lte(absi(int(a.piece.bounds[4]) - int(b.piece.bounds[0])), 1,
					"%s then %s step by one level at most" % [a.piece.id, b.piece.id])


func test_every_piece_is_a_4_tile_strip_with_relief_2_to_6() -> void:
	for name in ["heartland", "bedrun"]:
		for p in EdgeStrips.kits()[name].pieces:
			assert_true(ResourceLoader.exists(p.art), p.art)
			assert_eq(p.bounds.size(), 5)
			for k in 4:
				assert_lte(absi(int(p.bounds[k]) - int(p.bounds[k + 1])), 1, "%s steps by one" % p.id)
			if p.family != "road_end":
				assert_between(int(p.bounds.min()), 2, 6, p.id)
				assert_between(int(p.bounds.max()), 2, 6, p.id)


func test_pieces_chain_by_one_level_and_road_ends_meet_the_gate() -> void:
	var tiles := _line(30)
	var gate := func(t: Vector2i) -> bool: return t.x in [15, 16]
	var none := func(_t: Vector2i) -> bool: return false
	for family in ["rock", "hedgerow", "canopy", "ivy", "mixed"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var plan := EdgeStrips.plan(tiles, "L", kit, family, gate, none, rng)
		assert_gt(plan.pieces.size(), 4, family)
		_check_steps(plan.pieces)
		var before: Array = plan.pieces.filter(func(p): return tiles[p.start + 3].x == 14)
		var after: Array = plan.pieces.filter(func(p): return tiles[p.start].x == 17)
		assert_eq(before.size(), 1, "a piece ends beside the road (%s)" % family)
		assert_eq(before[0].piece.id, kit.road_end.L, "the road end falls to the road")
		assert_eq(after[0].piece.id, kit.low.L, "the low ridge rises from it")
		for p in plan.pieces:
			for k in 4:
				assert_false(tiles[p.start + k].x in [15, 16], "no piece on the road")


func test_a_river_gets_a_waterfall_with_its_notch_over_the_water() -> void:
	var tiles := _line(24)
	var none := func(_t: Vector2i) -> bool: return false
	var river := func(t: Vector2i) -> bool: return t.x in [10, 11]
	var rng := RandomNumberGenerator.new()
	var plan := EdgeStrips.plan(tiles, "L", kit, "rock", none, river, rng)
	var falls: Array = plan.pieces.filter(func(p): return p.piece.family == "waterfall")
	assert_eq(falls.size(), 1)
	assert_eq(tiles[falls[0].start].x, 9, "the waterfall covers the land tile, the river, the land tile")
	_check_steps(plan.pieces)


func test_the_north_west_border_faces_front_right() -> void:
	var tiles: Array[Vector2i] = []
	for i in 20:
		tiles.append(Vector2i(0, i + 1))
	var none := func(_t: Vector2i) -> bool: return false
	var plan := EdgeStrips.plan(tiles, "R", kit, "canopy", none, none, RandomNumberGenerator.new())
	for p in plan.pieces:
		assert_eq(p.piece.facing, "R")
	_check_steps(plan.pieces)
	var decor := EdgeStrips.decor_for(plan, tiles, "R", kit, RandomNumberGenerator.new())
	var strip: ZoneDecor = decor[0]
	assert_eq(strip.size, Vector2i(1, 4))
	assert_true(strip.blocks_walk() and strip.blocks_sight())


func test_heartland_and_bedrun_maps_have_strips_and_their_gates_stay_open() -> void:
	for id in [&"town", &"crossing", &"wilds", &"deepcut_road", &"deepcut"]:
		var z: ZoneDef = ContentDB.zones[id]
		var strips: Array = z.decor.filter(func(d): return d.art != null and d.art.resource_path.begins_with("res://assets/edges/") and d.size != Vector2i.ONE)
		assert_gt(strips.size(), 4, "%s has edge strips" % id)
		for d in strips:
			for t in d.footprint():
				assert_true(t.x == 0 or t.y == 0, "%s: strips stand on the north borders" % id)
				assert_eq(z.walk_rows[t.y][t.x], "#", "%s: a strip blocks walking" % id)
	# The road out of Millbrook to the Wilds still opens.
	var town: ZoneDef = ContentDB.zones[&"town"]
	assert_eq(town.walk_rows[0][15], ".")
	assert_eq(town.walk_rows[0][16], ".")
