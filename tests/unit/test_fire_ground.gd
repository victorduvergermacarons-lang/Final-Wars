extends GutTest
## Fire physics, the CPU side of the ground fire and the hooks: fuel only on the host's
## burning tiles and only for their time, char fading by terrain, plants growing back,
## water and air reaching the fluid, Inferno's look matching its gameplay, the whip's
## constant hit time, playback speeds, the low graphics fallback.

var fe: FireEffects
var zone: ZoneDef


func before_each() -> void:
	fe = FireEffects.new()
	fe.sim = FireSim.new() # not in the tree: only its CPU side (sources, tiles) is used
	FireEffects.low_graphics = false
	zone = ZoneDef.new()
	zone.id = &"field"
	var rows: PackedStringArray = []
	var props: PackedStringArray = []
	for y in 16:
		rows.append("g".repeat(8) + "s".repeat(4) + "t".repeat(4))
		props.append(".".repeat(4) + "f" + ".".repeat(11))
	zone.terrain_rows = rows
	zone.terrain_legend = {"g": "grass", "s": "cobble", "t": "tall_grass"}
	zone.prop_rows = props
	zone.prop_legend = {"f": "flowers"}


func after_each() -> void:
	fe.sim.free()
	FireEffects.low_graphics = false


func _zone(ab: String, tiles: Array, until: float) -> Dictionary:
	return {"source": 1, "ability": ab, "tiles": tiles, "until": until}


func _left(e: FireEffect, t: Vector2i) -> float:
	var l := t - e.origin
	var px: Color = fe.sim._tile.get_pixel((e.slot % FireSim.COLS) * 8 + l.x, (e.slot / FireSim.COLS) * 8 + l.y)
	return px.r


func test_a_burning_zone_gets_a_window_fueled_only_on_its_tiles_and_for_its_time() -> void:
	var tiles := [Vector2i(5, 5), Vector2i(6, 5), Vector2i(5, 6)]
	fe.sync_ground([_zone("F08", tiles, 10.0)], 4.0, null, zone)
	assert_eq(fe.effects.size(), 1)
	var e: FireEffect = fe.effects[0]
	assert_true(e.ground)
	for t in tiles:
		assert_almost_eq(float(e.ground_until[t]), 10.0, 1e-6)
	e.step(fe.sim)
	assert_almost_eq(_left(e, Vector2i(5, 5)), 6.0 * 60.0, 0.5, "6 s of the host's fire left, in steps")
	assert_eq(_left(e, Vector2i(7, 7)), 0.0, "a tile the host doesn't burn gets no fuel")
	e.now = 10.5
	e.step(fe.sim)
	assert_eq(_left(e, Vector2i(5, 5)), 0.0, "nothing burns past the host's end time")


func test_the_same_zone_is_taken_once_and_a_second_one_inside_shares_the_window() -> void:
	fe.sync_ground([_zone("F08", [Vector2i(5, 5)], 10.0)], 4.0, null, zone)
	fe.sync_ground([_zone("F08", [Vector2i(5, 5)], 10.0)], 4.1, null, zone)
	assert_eq(fe.effects.size(), 1)
	fe.sync_ground([_zone("ember_trail", [Vector2i(6, 6)], 6.0)], 4.2, null, zone)
	assert_eq(fe.effects.size(), 1, "a zone that fits goes into the window already there")


func test_zones_that_dont_burn_are_ignored() -> void:
	fe.sync_ground([_zone("grey_heart_pulse", [Vector2i(5, 5)], 10.0)], 4.0, null, zone)
	assert_eq(fe.effects.size(), 0)


func test_char_fades_in_30_s_on_grass_and_5_s_on_stone() -> void:
	fe.sync_ground([_zone("F08", [Vector2i(6, 5), Vector2i(9, 5)], 10.0)], 4.0, null, zone)
	var e: FireEffect = fe.effects[0]
	e.step(fe.sim)
	var px := func(t: Vector2i) -> float:
		var l := t - e.origin
		return fe.sim._tile.get_pixel((e.slot % FireSim.COLS) * 8 + l.x, (e.slot / FireSim.COLS) * 8 + l.y).g
	assert_almost_eq(px.call(Vector2i(6, 5)), 30.0 * 60.0, 0.5, "grass")
	assert_almost_eq(px.call(Vector2i(9, 5)), 5.0 * 60.0, 0.5, "cobble")


func test_flowers_and_tall_grass_burn_away_and_grow_back_a_minute_after_the_fire() -> void:
	var changed := fe.sync_ground([_zone("F08", [Vector2i(4, 5), Vector2i(13, 5), Vector2i(9, 5)], 10.0)], 4.0, null, zone)
	assert_true(Vector2i(4, 5) in changed, "flowers")
	assert_true(Vector2i(13, 5) in changed, "tall grass")
	assert_false(Vector2i(9, 5) in changed, "cobble has no plants")
	assert_eq(fe.sync_ground([], 69.0, null, zone).size(), 0, "still burnt 59 s after the fire")
	var back := fe.sync_ground([], 70.5, null, zone)
	assert_true(Vector2i(4, 5) in back and Vector2i(13, 5) in back, "grown back a minute after it")


func test_water_and_air_reach_the_fluid() -> void:
	fe.sync_ground([_zone("F08", [Vector2i(5, 5)], 10.0)], 4.0, null, zone)
	var e: FireEffect = fe.effects[0]
	fe.water = [{"pos": Vector2(5, 5), "z": 0.0, "ground": true}, {"pos": Vector2(5.2, 5), "z": 10.0, "ground": false}]
	fe._gusts = [{"from": Vector2(3, 5), "to": Vector2(7, 5), "left": 5}]
	fe._hooks(e)
	var types: Array = fe.sim._sources[e.slot].map(func(v): return int(v[0]))
	assert_true(6 in types, "water on the ground")
	assert_true(7 in types, "water in the air")
	assert_true(4 in types, "the gust pushes the air")


func test_inferno_look_and_gameplay_burn_the_same_tiles() -> void:
	for centre in [Vector2(10, 10), Vector2(10.3, 9.6), Vector2(10.5, 10.5)]:
		var e := FireEffect.new()
		e.origin = Vector2i(6, 6)
		var blocks := FireKinds.inferno_blocks(e.to_local(centre), 40.0)
		var look_tiles := {}
		for b in blocks:
			look_tiles[MoveState.tile_of(e.to_world(b))] = true
		var play := CastResolver.block_circle_tiles(null, centre, 2.5)
		assert_eq(look_tiles.size(), play.size(), "at %s" % centre)
		for t in play:
			assert_true(look_tiles.has(t), "%s at %s" % [t, centre])


func test_the_whip_cracks_at_the_same_time_near_or_far() -> void:
	var p := (load("res://content/effects/fire/F06.tres") as FireLookDef).settings(1000.0)
	assert_eq(FireKinds.whip_hit_steps(p), 11, "11 steps: draw-out 0.0625 + extension 0.125 (2026-11-30, 4x shorter)")
	# The look's own timings are 4x shorter at x1 since 2026-11-30 (the fire can't step faster than the frames).
	var look := load("res://content/effects/fire/F06.tres") as FireLookDef
	assert_almost_eq(ContentDB.abilities[&"F06"].release_delay_seconds, FireKinds.whip_hit_steps(p) / 60.0 / look.time_scale, 1e-6, "the gameplay hit")


func test_playback_speed_slows_after_the_moment() -> void:
	var e := FireEffect.new()
	e.look = load("res://content/effects/fire/combust_beam.tres") # their Combustion Blast beam, kept
	e.p = e.look.settings(0.0)
	assert_eq(FireKinds.rate(e), 1.0)
	e.ct = int(FireKinds.cboom(e.p) * 60.0) + 1
	assert_eq(FireKinds.rate(e), 0.5, "half speed after the explosion")
	assert_almost_eq(FireKinds.cboom(e.p), 1.0, 1e-6, "Combustion Blast explodes 1 s after the cast")


func test_low_graphics_falls_back_to_the_sprites() -> void:
	assert_true(FireEffects.draws(&"F07"))
	FireEffects.low_graphics = true
	assert_false(FireEffects.draws(&"F07"))
	assert_null(fe.start_from_event({"ability": &"F07", "source": 1, "from": Vector2.ZERO, "to": Vector2.ONE}, {}, null))
