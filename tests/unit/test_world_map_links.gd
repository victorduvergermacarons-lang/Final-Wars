extends GutTest
## Playtest 2026-12-08 (PT-W): every way between Tidereach's maps (and into Bedrun) leaves
## on the side the world map ("Veyra World Map & Zone Design") puts the next place, and
## arrives on the side facing back. Grid up = screen north-east, right = south-east,
## down = south-west, left = north-west. The bearing on the world map picks the side:
## north-east UP, south-east RIGHT, south-west DOWN, north-west LEFT (Moonwave Estuary is
## due north of the Lagoon: UP).

const UP := Vector2i.UP
const RIGHT := Vector2i.RIGHT
const DOWN := Vector2i.DOWN
const LEFT := Vector2i.LEFT

## Map edges: zone -> {side: the zone it leads to}. Since the world grid (2026-12-09)
## Tidereach is entered from the Crossing's north-west side through Ark Landing, and the
## Windsteppe lies off Millbrook's north-east side.
const EDGES := {
	&"town": {RIGHT: [&"greenfields"], UP: [&"windsteppe"], DOWN: [&"crossing"]},
	&"windsteppe": {DOWN: [&"town"]},
	&"crossing": {UP: [&"town"], RIGHT: [&"deepcut_road"], LEFT: [&"ark_landing"]},
	&"deepcut_road": {LEFT: [&"crossing"], RIGHT: [&"deepcut"]},
	&"deepcut": {LEFT: [&"deepcut_road"]},
	&"ark_landing": {RIGHT: [&"crossing"], LEFT: [&"lunhaven"], DOWN: [&"cleared_lands"]},
	&"cleared_lands": {UP: [&"ark_landing"]},
	&"blackwater_run": {LEFT: [&"canopy_walk"], DOWN: [&"lunhaven"]},
	&"lunhaven": {UP: [&"blackwater_run"], RIGHT: [&"ark_landing"], LEFT: [&"weaverfall"], DOWN: [&"river_lowlands"]},
	&"canopy_walk": {RIGHT: [&"blackwater_run"], DOWN: [&"weaverfall"]},
	&"weaverfall": {UP: [&"canopy_walk"], RIGHT: [&"lunhaven"], DOWN: [&"moonwave_estuary"]},
	&"moonwave_estuary": {UP: [&"weaverfall"], DOWN: [&"moonwater_lagoon"]},
	&"moonwater_lagoon": {UP: [&"moonwave_estuary"], RIGHT: [&"river_lowlands"]},
	&"river_lowlands": {UP: [&"lunhaven"], LEFT: [&"moonwater_lagoon"], DOWN: [&"glowfen_ponds"]},
	&"glowfen_ponds": {UP: [&"river_lowlands"]},
}

## Offsets along each edge (world grid, 2026-12-09): zone -> {the zone it leads to: offset}.
const OFFSETS := {
	&"town": {&"windsteppe": 27, &"crossing": 0, &"greenfields": 13},
	&"crossing": {&"ark_landing": -12, &"deepcut_road": -9},
	&"ark_landing": {&"lunhaven": 12, &"cleared_lands": 0},
	&"lunhaven": {&"blackwater_run": 10, &"weaverfall": -4, &"river_lowlands": 0},
	&"canopy_walk": {&"weaverfall": -26, &"blackwater_run": -4},
	&"weaverfall": {&"moonwave_estuary": 28},
	&"moonwave_estuary": {&"moonwater_lagoon": -12},
	&"moonwater_lagoon": {&"river_lowlands": 0},
	&"river_lowlands": {&"glowfen_ponds": -14},
}

## Doors (caves): zone -> [the zone the door leads to, the side of the map it sits on].
const DOORS := {
	&"weaverfall": [&"moon_tide", LEFT],
	&"river_lowlands": [&"drowned_dig", RIGHT],
	&"moon_tide": [&"weaverfall", LEFT],
	&"drowned_dig": [&"river_lowlands", LEFT],
}


func test_each_edge_leaves_toward_the_world_map_bearing() -> void:
	for id in EDGES:
		var z: ZoneDef = ContentDB.zones[id]
		var got := {}
		for e in z.edges:
			if not got.has(e.side):
				got[e.side] = []
			got[e.side].append(e.to_zone)
		for side in EDGES[id]:
			assert_eq(got.get(side, []), EDGES[id][side], "%s side %s" % [id, side])
		assert_eq(got.size(), EDGES[id].size(), "%s has no other edges: %s" % [id, got])


func test_each_way_back_is_on_the_facing_side() -> void:
	for id in EDGES:
		for side in EDGES[id]:
			for to in EDGES[id][side]:
				var back: ZoneDef = ContentDB.zones[to]
				assert_true(back.edges.any(func(e): return e.to_zone == id and e.side == -side),
						"%s leads %s to %s; %s leads back from its %s side" % [id, side, to, to, -side])


func test_the_caves_sit_on_their_side_of_the_map() -> void:
	for id in DOORS:
		var z: ZoneDef = ContentDB.zones[id]
		var doors := z.exits.filter(func(e): return e.to_zone == DOORS[id][0])
		assert_eq(doors.size(), 1, "%s has a door to %s" % [id, DOORS[id][0]])
		if doors.is_empty():
			continue
		var t: Vector2i = doors[0].tile
		var side: Vector2i = DOORS[id][1]
		var w := z.get_width()
		var d := z.get_depth()
		# Nearer that side than the opposite one.
		var near := {LEFT: t.x < w / 4, RIGHT: t.x >= w * 3 / 4, UP: t.y < d / 4, DOWN: t.y >= d * 3 / 4}
		assert_true(near[side], "%s: the door to %s at %s is on its %s side" % [id, DOORS[id][0], t, side])
	for id in [&"moonwater_lagoon", &"moonwave_estuary"]:
		assert_true(ContentDB.zones[id].exits.is_empty(), "%s has no cave door any more" % id)


func test_the_offsets_put_every_map_on_one_grid() -> void:
	for id in OFFSETS:
		for to in OFFSETS[id]:
			var e: Array = ContentDB.zones[id].edges.filter(func(x): return x.to_zone == to)
			assert_eq(e.size(), 1, "%s leads to %s" % [id, to])
			if e.size() == 1:
				assert_eq(e[0].offset, OFFSETS[id][to], "%s -> %s offset" % [id, to])


func test_tidereach_is_entered_through_ark_landing() -> void:
	# The user (2026-12-09): Ark Landing, off the Crossing's north-west side, is the way into
	# Tidereach, on to Lunhaven; Deepcut no longer leads to Black-water Run.
	var dc: ZoneDef = ContentDB.zones[&"deepcut"]
	assert_false(dc.edges.any(func(e): return e.to_zone == &"blackwater_run"), "Deepcut doesn't lead to Black-water Run")
	assert_false(ContentDB.zones[&"blackwater_run"].edges.any(func(e): return e.to_zone == &"deepcut"))
	for row in range(26, 38): # its old river exit is closed
		assert_eq(dc.walk_rows[row][0], "#", "Deepcut's old river exit, row %d" % row)
	assert_eq(ContentDB.zones[&"crossing"].edge_toward(LEFT).to_zone, &"ark_landing")
	assert_eq(ContentDB.zones[&"ark_landing"].edge_toward(LEFT).to_zone, &"lunhaven")
	assert_eq(ContentDB.zones[&"windsteppe"].respawn_zone, &"town", "the Windsteppe's dead go to Millbrook")
