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

## Map edges: zone -> {side: the zone it leads to}.
const EDGES := {
	&"deepcut": {LEFT: [&"deepcut_road", &"blackwater_run"]},
	&"blackwater_run": {RIGHT: [&"deepcut"], LEFT: [&"canopy_walk"], DOWN: [&"lunhaven"]},
	&"lunhaven": {UP: [&"blackwater_run"], RIGHT: [&"cleared_lands"], LEFT: [&"weaverfall"], DOWN: [&"river_lowlands"]},
	&"canopy_walk": {RIGHT: [&"blackwater_run"], DOWN: [&"weaverfall"]},
	&"weaverfall": {UP: [&"canopy_walk"], RIGHT: [&"lunhaven"], DOWN: [&"moonwave_estuary"]},
	&"moonwave_estuary": {UP: [&"weaverfall"], DOWN: [&"moonwater_lagoon"]},
	&"moonwater_lagoon": {UP: [&"moonwave_estuary"], RIGHT: [&"river_lowlands"]},
	&"river_lowlands": {UP: [&"lunhaven"], LEFT: [&"moonwater_lagoon"], DOWN: [&"glowfen_ponds"]},
	&"glowfen_ponds": {UP: [&"river_lowlands"]},
	&"cleared_lands": {LEFT: [&"lunhaven"], DOWN: [&"ark_landing"]},
	&"ark_landing": {UP: [&"cleared_lands"]},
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
		if id != &"deepcut": # Deepcut's other sides belong to Act I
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


func test_bedrun_leads_to_tidereach_from_its_north_west_side() -> void:
	# The user's report: Tidereach hung off Deepcut's south-west side, but the world map puts
	# it north-west of Bedrun. Deepcut's north-west side now holds both ways out: the road
	# to the Crossing at the top, Black-water Run further down (beside the grey river).
	var dc: ZoneDef = ContentDB.zones[&"deepcut"]
	assert_false(dc.edges.any(func(e): return e.side == DOWN), "nothing leads off Deepcut's south-west")
	assert_eq(dc.edge_toward(LEFT, Vector2i(0, 17)).to_zone, &"deepcut_road")
	assert_eq(dc.edge_toward(LEFT, Vector2i(0, 30)).to_zone, &"blackwater_run")
