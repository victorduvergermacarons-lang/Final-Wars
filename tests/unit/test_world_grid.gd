extends GutTest
## World grid (2026-12-09): every map that isn't a dungeon sits on one shared grid. Placed
## from Millbrook through its map edges (an edge on side RIGHT puts the next map at
## this one's origin + (its width, -offset), LEFT at + (-their width, -offset), DOWN at
## + (-offset, its depth), UP at + (-offset, -their depth)), every map is reached, every
## edge has its partner, every loop closes (no map gets two origins), linked maps share a
## stretch of border, and no two maps overlap. Dungeons are reached by doors, off the grid.


## zone id -> origin on the shared grid, or an error string under "error".
func _place() -> Dictionary:
	var origin := {&"town": Vector2i.ZERO}
	var queue: Array[StringName] = [&"town"]
	var errors: PackedStringArray = []
	while not queue.is_empty():
		var id: StringName = queue.pop_front()
		var z: ZoneDef = ContentDB.zones[id]
		for e in z.edges:
			var other: ZoneDef = ContentDB.zones.get(e.to_zone)
			if other == null:
				errors.append("%s leads to a missing map %s" % [id, e.to_zone])
				continue
			var at: Vector2i = origin[id] + _step(e, z, other)
			if origin.has(e.to_zone):
				if origin[e.to_zone] != at:
					errors.append("%s -> %s puts it at %s, another way at %s" % [id, e.to_zone, at, origin[e.to_zone]])
			else:
				origin[e.to_zone] = at
				queue.append(e.to_zone)
	return {"origin": origin, "errors": errors}


func _step(e: ZoneEdge, z: ZoneDef, other: ZoneDef) -> Vector2i:
	match e.side:
		Vector2i.RIGHT:
			return Vector2i(z.get_width(), -e.offset)
		Vector2i.LEFT:
			return Vector2i(-other.get_width(), -e.offset)
		Vector2i.DOWN:
			return Vector2i(-e.offset, z.get_depth())
		_:
			return Vector2i(-e.offset, -other.get_depth())


func _rect(id: StringName, at: Vector2i) -> Rect2i:
	var z: ZoneDef = ContentDB.zones[id]
	return Rect2i(at, Vector2i(z.get_width(), z.get_depth()))


func test_every_map_but_the_dungeons_is_on_the_grid() -> void:
	var placed: Dictionary = _place().origin
	for id in ContentDB.zones:
		var z: ZoneDef = ContentDB.zones[id]
		if z.dungeon:
			assert_false(placed.has(id), "%s, a dungeon, is reached by a door" % id)
			assert_true(z.edges.is_empty(), "%s has no map edges" % id)
		else:
			assert_true(placed.has(id), "%s is reached from Millbrook over map edges" % id)


func test_each_edge_has_its_partner() -> void:
	for id in ContentDB.zones:
		var z: ZoneDef = ContentDB.zones[id]
		for e in z.edges:
			var other: ZoneDef = ContentDB.zones.get(e.to_zone)
			assert_not_null(other, "%s leads to %s" % [id, e.to_zone])
			if other == null:
				continue
			var back := other.edges.filter(func(b): return b.to_zone == id)
			assert_eq(back.size(), 1, "%s leads back to %s once" % [e.to_zone, id])
			if back.size() == 1:
				assert_eq(back[0].side, -e.side, "%s -> %s: the way back is on the facing side" % [id, e.to_zone])
				assert_eq(back[0].offset, -e.offset, "%s -> %s: the offsets agree" % [id, e.to_zone])


func test_every_loop_closes() -> void:
	assert_eq(Array(_place().errors), [], "no map gets two places on the grid")


func test_linked_maps_touch_along_a_stretch_of_border() -> void:
	var placed: Dictionary = _place().origin
	for id in placed:
		var z: ZoneDef = ContentDB.zones[id]
		var a := _rect(id, placed[id])
		for e in z.edges:
			var b := _rect(e.to_zone, placed[e.to_zone])
			# Along the side: how much of the two borders face each other.
			var shared: int
			if e.side.x != 0:
				shared = mini(a.end.y, b.end.y) - maxi(a.position.y, b.position.y)
			else:
				shared = mini(a.end.x, b.end.x) - maxi(a.position.x, b.position.x)
			assert_gte(shared, 2, "%s and %s share a stretch of border" % [id, e.to_zone])


func test_no_two_maps_overlap() -> void:
	var placed: Dictionary = _place().origin
	var ids := placed.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a := _rect(ids[i], placed[ids[i]])
			var b := _rect(ids[j], placed[ids[j]])
			assert_false(a.intersects(b), "%s %s and %s %s overlap" % [ids[i], a, ids[j], b])


func test_each_gate_lands_on_open_ground() -> void:
	# Every walkable border tile on a linked side arrives on a walkable tile (or one
	# within the 2 tiles a crossing is nudged), and there are at least two of them.
	for id in ContentDB.zones:
		var z: ZoneDef = ContentDB.zones[id]
		for e in z.edges:
			var other: ZoneDef = ContentDB.zones[e.to_zone]
			var gate := 0
			for t in _border(z, e.side):
				if z.walk_rows[t.y][t.x] != "." or z.edge_toward(e.side, t) != e:
					continue
				var at := e.arrival(t, Vector2i(other.get_width(), other.get_depth()))
				var near := false
				for d in range(-2, 3):
					var p: Vector2i = at + (Vector2i(0, d) if e.side.x != 0 else Vector2i(d, 0))
					if p.x >= 0 and p.y >= 0 and p.x < other.get_width() and p.y < other.get_depth() and other.walk_rows[p.y][p.x] == ".":
						near = true
				if near:
					gate += 1
			assert_gte(gate, 2, "%s's way to %s opens onto walkable ground" % [id, e.to_zone])


func _border(z: ZoneDef, side: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var w := z.get_width()
	var d := z.get_depth()
	match side:
		Vector2i.RIGHT:
			for y in d:
				out.append(Vector2i(w - 1, y))
		Vector2i.LEFT:
			for y in d:
				out.append(Vector2i(0, y))
		Vector2i.DOWN:
			for x in w:
				out.append(Vector2i(x, d - 1))
		_:
			for x in w:
				out.append(Vector2i(x, 0))
	return out
