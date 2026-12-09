extends GutTest
## Fire physics, the CPU side of the effects (the GPU passes are checked by the bench).


func test_growth_is_x_over_180_plus_x() -> void:
	assert_almost_eq(FireLookDef.growth(0.0), 0.0, 1e-6)
	assert_almost_eq(FireLookDef.growth(180.0), 0.5, 1e-6)
	assert_almost_eq(FireLookDef.growth(1000.0), 1000.0 / 1180.0, 1e-6)


func test_settings_interpolate_from_mastery_0_to_the_limit() -> void:
	var look: FireLookDef = load("res://content/effects/fire/F12.tres")
	assert_eq(look.kind, "stream")
	var a := look.settings(0.0)
	var b := look.settings(180.0)
	assert_almost_eq(float(a.temp), 0.7, 1e-6)
	assert_almost_eq(float(b.temp), 0.8, 1e-6, "halfway at 180: 0.7 + (0.9 - 0.7) / 2")
	assert_almost_eq(float(b.brk), 0.75, 1e-6, "BASE values come through")


func test_every_fire_ability_has_a_look() -> void:
	for id in ["F01", "F02", "F03", "F04", "F06", "F07", "F09", "F10", "F11", "F12", "F14", "F15", "F16", "F18", "F23"]:
		var look: FireLookDef = load("res://content/effects/fire/%s.tres" % id)
		assert_not_null(look, id)
		assert_ne(look.kind, "", id)
		assert_false(look.s0.is_empty(), id)


func test_window_corner_is_a_tile_corner_and_points_round_trip() -> void:
	var e := FireEffect.new()
	e.origin = FireEffect.place_origin(Vector2(10.3, 7.8), Vector2(1, -1))
	var hero := e.to_local(Vector2(10.3, 7.8))
	assert_true(hero.x > 8 and hero.x < 40 and hero.y > 88 and hero.y < 120, "the caster sits near the corner behind the aim: %s" % hero)
	assert_almost_eq(e.to_world(hero).x, 10.3, 1e-4)
	assert_almost_eq(e.to_world(Vector2.ZERO).x, float(e.origin.x) - 0.5, 1e-6, "cell (0, 0) is a tile's corner")


func test_a_fire_drop_falls_lands_and_licks_the_floor() -> void:
	var sim := FireSim.new()
	var e := FireEffect.new()
	e.look = load("res://content/effects/fire/F15.tres")
	e.p = e.look.settings(0.0)
	e.slot = sim.alloc()
	e.drop(40, 40, 3.0, 0.0, 0.0, -1.0, 0.0, 0.0)
	e.part(50, 50, 5.0, 0.1, 0.0, 0.0, 10.0, 3)
	for i in 3:
		e.step_parts(sim)
	assert_eq(e.parts.size(), 1, "the drop landed and is gone; the ember lives on")
	assert_eq(sim._sources[e.slot].size(), 1, "landing licked the floor")
	assert_eq(int(sim._sources[e.slot][0][0]), 3, "a single flame cell")
	for i in 10:
		e.step_parts(sim)
	assert_eq(e.parts.size(), 0, "the ember ran out")
	sim.free()


func test_combustion_blast_window_holds_a_far_target() -> void:
	# Its explosion is at the target, up to 12 tiles away: it must fall in the window.
	var fe := FireEffects.new()
	fe.sim = FireSim.new()
	add_child_autofree(fe.sim)
	var e := fe.start(FireEffects.look_of(&"combust_beam"), 1, Vector2(5, 5), 0.0, Vector2(16, 13), 0.0)
	assert_not_null(e)
	assert_true(Rect2(8, 8, 112, 112).has_point(e.tg), "the target well inside the window: %s" % e.tg)


func test_combustion_blast_beam_is_drawn_from_a_far_caster() -> void:
	# Cast from 10+ tiles, the caster is outside the window centred on the target: its
	# own band is no band the window draws, so the beam must take the nearest one.
	var fe := FireEffects.new()
	fe.sim = FireSim.new()
	add_child_autofree(fe.sim)
	var e := fe.start(FireEffects.look_of(&"combust_beam"), 1, Vector2(5, 5), 0.0, Vector2(16, 13), 0.0)
	assert_not_null(e)
	var own := FireEffects.band_of(e.hero.x, e.hero.y)
	assert_true(own < 0 or own >= FireSim.BANDS, "the far caster's own band is outside the window: %d" % own)
	var b := FireEffects.beam_band(e)
	assert_between(b, 0, FireSim.BANDS - 1, "the beam is drawn with one of the window's bands")
	assert_eq(b, 0, "the caster is behind the window (up-left of it): its back band")
	# A caster inside the window keeps its own band.
	var near := fe.start(FireEffects.look_of(&"combust_beam"), 1, Vector2(14, 12), 0.0, Vector2(16, 13), 0.0)
	assert_eq(FireEffects.beam_band(near), FireEffects.band_of(near.hero.x, near.hero.y))


func test_a_new_cast_takes_the_window_of_a_look_that_is_only_fading() -> void:
	# 2026-12-04 (user: looks not shown): with all 12 windows taken, a new cast took none
	# and its look was dropped. It takes the window of one done emitting.
	var fe := FireEffects.new()
	fe.sim = FireSim.new()
	add_child_autofree(fe.sim)
	var dart := FireEffects.look_of(&"F03")
	var looks: Array = []
	for i in FireSim.SLOTS:
		looks.append(fe.start(dart, 1, Vector2(5, 5), 0.0, Vector2(9, 5), 0.0))
	assert_null(fe.start(dart, 1, Vector2(5, 5), 0.0, Vector2(9, 5), 0.0), "every look still emitting: nothing to take")
	var fading: FireEffect = looks[4]
	fading.ct = fading.done_after + 10 # burning out
	var evicted := FireEffects.evicted
	var e := fe.start(dart, 1, Vector2(5, 5), 0.0, Vector2(9, 5), 0.0)
	assert_not_null(e, "the new cast gets a window")
	assert_eq(e.slot, fading.slot, "the fading look's")
	assert_false(fe.effects.has(fading))
	assert_eq(FireEffects.evicted, evicted + 1)


func test_fire_punch_flame_starts_at_the_fist() -> void:
	# PT-16 (2026-12-08 playtest: the flame sat too high on the hero). The punch's flame
	# starts below the chest, just under the fist on the punch frames, as drawn.
	var art: CreatureArtDef = load("res://content/heroes/pl01_art.tres")
	var hands: Dictionary = art.hand_points["fire_punch"]
	var lowest := INF
	for dir in hands:
		lowest = minf(lowest, float(hands[dir].y))
	var drawn := (FireKinds.ZC + FireKinds.PUNCH_Z) * 1.55 # art px above the feet
	assert_lt(FireKinds.PUNCH_Z, 0.0, "below the chest")
	assert_between(drawn, lowest - 4.0, lowest, "at or just under the lowest fist (%.1f art px)" % lowest)
