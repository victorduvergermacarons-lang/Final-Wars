extends GutTest
## The Tidereach look (2026-12-09; the user's Tidereach look draft): the jungle light,
## the draft's tiles, and the map rules (tools/once/tidereach_look_zones.gd).

const TIDEREACH := [&"blackwater_run", &"lunhaven", &"river_lowlands", &"weaverfall", &"canopy_walk",
		&"moonwave_estuary", &"moonwater_lagoon", &"ark_landing", &"glowfen_ponds", &"cleared_lands",
		&"drowned_dig", &"moon_tide"]


func _zones() -> Array:
	return ContentDB.zones.values().filter(func(z: ZoneDef): return z.region == Regions.Id.TIDEREACH and z.tileset != &"")


func test_the_light_has_the_drafts_numbers() -> void:
	var d: JungleLightDef = load("res://content/rules/jungle_light.tres")
	assert_almost_eq(d.shade_alpha, 0.62, 0.001, "the draft's shade alpha")
	assert_almost_eq(d.under_canopy_dark, 0.38, 0.001, "brightness(1 - 0.38 x shade) under a canopy")
	assert_eq(d.shaft_count, 24)
	assert_almost_eq(d.shaft_strength, 1.6, 0.001)
	assert_eq(d.shaft_color, Color8(255, 226, 150))
	assert_eq(d.pool_color, Color8(255, 220, 140))
	assert_almost_eq(d.mist_alpha, 0.09, 0.001)
	assert_almost_eq(d.mist_pulse, 0.04, 0.001)
	assert_eq(d.firefly_count, 120)
	assert_eq(d.grade, Color8(196, 212, 188), "the draft's #c4d4bc grade")
	for path in ["res://content/rules/jungle_light_town.tres", "res://content/rules/jungle_light_cave.tres"]:
		assert_true(load(path) is JungleLightDef, path)


func test_every_tidereach_map_has_its_light() -> void:
	var zones := _zones()
	assert_gt(zones.size(), 10)
	for z: ZoneDef in zones:
		assert_not_null(z.jungle_light, "%s has a jungle light" % z.id)
	for z: ZoneDef in ContentDB.zones.values():
		if z.region != Regions.Id.TIDEREACH:
			assert_null(z.jungle_light, "%s (not Tidereach) has none" % z.id)


func test_the_root_lattice_is_gone() -> void:
	for z: ZoneDef in _zones():
		assert_false(TidereachLook.BAD_TERRAIN in z.terrain_legend.values(),
				"%s uses no '%s' ground (the user: it looks really bad)" % [z.id, TidereachLook.BAD_TERRAIN])


func test_no_big_tree_covers_housing() -> void:
	for z: ZoneDef in _zones():
		var over := TidereachLook.trees_over_housing(z)
		assert_eq(over.size(), 0, "%s: big trees over houses at %s" % [z.id, over.map(func(d): return d.tile)])


func test_a_tree_beside_a_house_covers_it() -> void:
	var z := ZoneDef.new()
	for i in 20:
		z.height_rows.append("00000000000000000000")
	var house := ZoneDecor.new()
	house.art = load("res://assets/props/tidereach/TR-08-6.png")
	house.tile = Vector2i(5, 5)
	house.size = Vector2i(2, 2)
	var tree := ZoneDecor.new()
	tree.art = load("res://assets/props/tidereach/JT-13-1.png")
	tree.tile = Vector2i(7, 6)
	z.decor = [house, tree]
	assert_true(TidereachLook.is_housing(house))
	assert_true(TidereachLook.is_big_tree(tree))
	assert_true(TidereachLook.covers(z, tree, house), "next to its footprint")
	tree.tile = Vector2i(19, 1)
	assert_false(TidereachLook.covers(z, tree, house), "in front but off to the side, nothing over it")
	tree.tile = Vector2i(9, 9)
	assert_true(TidereachLook.covers(z, tree, house), "in front, its crown over the roof")
	assert_eq(TidereachLook.trees_over_housing(z), [tree] as Array[ZoneDecor])


func test_the_drafts_water_and_plants() -> void:
	var ts: TilesetData = ContentDB.tilesets[&"iso_basic"]
	for t in ["black_water", "channel", "white_water"]:
		var tr: Dictionary = ts.terrains[t]
		assert_false(tr.sparkle, "%s glints in its own frames" % t)
		assert_eq(ts.animations[tr.animation].frames.size(), tr.tiles.size() * 4, "%s: 4 frames a variant" % t)
		for f in ts.animations[tr.animation].frames:
			assert_eq(int(ts.tile(f).get("drop", 0)), 4, "flat, under the ground as the draft draws it")
	assert_true(ts.terrains.channel.walkable)
	for g in ["undergrowth", "bank_reeds", "lilies"]:
		assert_true(ts.props.has(g), g)
	assert_false(163 in ts.terrains.moss.tiles, "no white pale moss")
	assert_false(167 in ts.terrains.swamp_grass.tiles, "no lime grass")


func test_dense_undergrowth_in_the_wilds() -> void:
	var z: ZoneDef = ContentDB.zones[&"river_lowlands"]
	var plants := 0
	var ground := 0
	for y in z.prop_rows.size():
		for x in z.prop_rows[y].length():
			var p := Vector2i(x, y)
			if z.terrain_at(p) in TidereachLook.UNDERGROWTH_GROUND:
				ground += 1
				if z.prop_at(p) != "":
					plants += 1
	assert_gt(float(plants), ground * 0.4, "most moss grows plants (the draft's undergrowth 1.7)")


func _light(id: StringName) -> JungleLight:
	var z: ZoneDef = ContentDB.zones[id]
	var grid := GridModel.from_zone(z)
	var ts: TilesetData = ContentDB.tilesets[z.tileset]
	var jl := JungleLight.new()
	autofree(jl)
	jl.setup(z, grid, func(p): return ts.is_water_terrain(z.terrain_at(p)), TileArt.for_tileset(ts))
	return jl


func test_the_light_builds_shade_gaps_mist_and_fireflies() -> void:
	var jl := _light(&"river_lowlands")
	assert_true(jl.active())
	assert_gt(jl._shaded.size(), 200, "tiles in canopy shade")
	assert_gt(jl.canopies.size(), 50, "one crown per tree")
	var z: ZoneDef = ContentDB.zones[&"river_lowlands"]
	var area := float(z.height_rows.size() * z.height_rows[0].length()) / JungleLight.AREA_TILES
	assert_between(jl.gaps.size(), 1, int(round(24 * area)), "shafts: at most 24 per 676 tiles")
	assert_eq(jl.flies.size(), int(round(120 * area)), "fireflies: 120 per 676 tiles")
	assert_eq(jl.mist_puffs.size(), int(round(28 * area)), "mist: 28 per 676 tiles")
	for g in jl.gaps:
		for h in jl.gaps:
			if g != h:
				assert_gt(Vector2(g.x - h.x, g.y - h.y).length(), 70.0, "gaps 70 art px apart")


func test_a_unit_under_a_crown_is_darker() -> void:
	var jl := _light(&"river_lowlands")
	WorldView.freeze_pulses = true # no easing
	var crown: Rect2 = jl.canopies[0]
	var under := crown.get_center() + Vector2(0, crown.size.y * 0.25)
	assert_almost_eq(jl.unit_modulate(1, under, 0.0).r, 0.62, 0.001, "brightness 1 - 0.38")
	assert_eq(jl.unit_modulate(2, Vector2(-99999, -99999), 0.0), Color.WHITE, "in the open")
	WorldView.freeze_pulses = false


func test_shade_only_on_solid_faces() -> void:
	var jl := _light(&"river_lowlands")
	assert_false(jl._face_outline(164).is_empty(), "moss: a solid face")
	assert_false(jl._face_outline(207).is_empty(), "black water: a solid face, 4 px lower")
	assert_true(jl._face_outline(161).is_empty(), "boardwalk planks have gaps: no shade (a redraw would darken twice)")


func test_no_light_outside_tidereach() -> void:
	var z: ZoneDef = ContentDB.zones[&"town"]
	var jl := JungleLight.new()
	autofree(jl)
	jl.setup(z, GridModel.from_zone(z), func(_p): return false)
	assert_false(jl.active())
	assert_eq(jl.get_child_count(), 0)
