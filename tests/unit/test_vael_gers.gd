extends GutTest
## The Windsteppe's gers are drawn with the Vael ger art (WO-04-2) and still
## stand on one tile each, blocking walking and line of sight there.


func test_windsteppe_gers_have_art_and_still_block() -> void:
	var zone: ZoneDef = ContentDB.zones[&"windsteppe"]
	var grid := GridModel.from_zone(zone)
	var gers := 0
	for d in zone.decor:
		if d.kind != ZoneDecor.Kind.GER:
			continue
		gers += 1
		assert_not_null(d.art, "ger at %s has art" % [d.tile])
		assert_eq(d.size, Vector2i.ONE, "ger at %s keeps its one-tile footprint" % [d.tile])
		assert_true(d.art.resource_path.begins_with("res://assets/props/vael/"), "ger art from the Vael props")
		assert_false(grid.is_walkable(d.tile), "ger at %s blocks walking" % [d.tile])
		assert_true(grid.blocks_sight(d.tile), "ger at %s blocks sight" % [d.tile])
	assert_eq(gers, 8, "the Windsteppe has its 8 gers")


func test_ger_art_fits_its_tile() -> void:
	# A tile is 32 art pixels across; a one-tile tent may spill a little.
	for name in ["ger_small_1", "ger_small_2", "ger_small_3"]:
		var tex: Texture2D = load("res://assets/props/vael/%s.png" % name)
		assert_not_null(tex, name)
		assert_lte(tex.get_width(), 40, "%s fits about one tile" % name)
