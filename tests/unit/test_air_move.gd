extends GutTest
## Air movement (air physics phase 3): Air Step / Weightless glide, Air Scooter, Sky Dancer.


func _hero(kind: String, id: StringName, mastery := 0.0) -> Hero:
	var h := Hero.new()
	var P := AirSettings.settings(id, mastery)
	h.air_move = {"kind": kind, "P": P, "at": 0.0, "until": float(P.dur)}
	return h


## One frame of input (dt = 1/60 s).
func _frame(h: Hero, wish: Vector2, t: float) -> void:
	h.move.vel = AirMove.velocity(h, wish, 1.0 / 60.0, t)


func test_a_glide_dashes_on_a_new_direction_then_eases_to_top_speed() -> void:
	var h := _hero("glide", &"A03")
	var P: Dictionary = h.air_move.P
	_frame(h, Vector2.RIGHT, 0.0)
	var first := h.move.vel.length() / AirMove.C2T
	assert_almost_eq(first, float(P.start) + (float(P.top) - float(P.start)) * float(P.acc), 0.01, "the start dash, easing")
	for i in 240:
		_frame(h, Vector2.RIGHT, 0.0)
	assert_almost_eq(h.move.vel.length() / AirMove.C2T, float(P.top), 0.01, "top speed")
	for i in 120:
		_frame(h, Vector2.ZERO, 0.0)
	assert_lt(h.move.vel.length(), 0.01, "letting go brakes")


func test_air_steps_dash_charge_makes_a_quick_run_weaker() -> void:
	var h := _hero("glide", &"A03")
	var P: Dictionary = h.air_move.P
	_frame(h, Vector2.RIGHT, 0.0)
	_frame(h, Vector2.ZERO, 0.0)
	var before := h.move.vel / AirMove.C2T
	_frame(h, Vector2.DOWN, 0.0) # pressed again at once: the dash charge is spent
	var dash := (h.move.vel / AirMove.C2T - before * (1.0 - float(P.acc))).length()
	assert_lt(dash, float(P.start) * 0.6, "the next dash is about 45% as strong")
	assert_gt(dash, float(P.start) * 0.3)
	for i in 120:
		_frame(h, Vector2.ZERO, 0.0)
	assert_almost_eq(float(h.move.air.dc), 1.0, 0.001, "and the charge comes back in about a second")


func test_the_scooter_lasts_twelve_seconds() -> void:
	var h := _hero("scooter", &"A09")
	assert_almost_eq(float(h.air_move.until), 12.0, 0.001)
	assert_false(AirMove.mode(h, 11.9).is_empty())
	assert_true(AirMove.mode(h, 12.0).is_empty())


func test_the_scooter_builds_up_speed_and_sheds_it_on_a_turn() -> void:
	var h := _hero("scooter", &"A09")
	for i in 120:
		_frame(h, Vector2.RIGHT, 0.0)
	var bo := float(h.move.air.bo)
	assert_gt(bo, 0.5, "built up")
	_frame(h, Vector2.LEFT, 0.0) # a full 180: all of it shed
	assert_lt(float(h.move.air.bo), 0.05)


func test_sky_dancer_swoops_down_speeding_up_and_rises_after_a_delay() -> void:
	var h := _hero("sky", &"A19")
	var P: Dictionary = h.air_move.P
	for i in 60:
		_frame(h, Vector2.ZERO, 0.0) # takes off
	var cruise := float(h.move.air.hz)
	for i in 40:
		_frame(h, Vector2.RIGHT, 0.0)
	assert_lt(float(h.move.air.hz), cruise, "speeding up swoops it down")
	for i in int(float(P.lag) * 60.0) - 4:
		_frame(h, Vector2.ZERO, 0.0)
	assert_lt(float(h.move.air.hz), cruise + 0.5, "it waits before rising above its cruising height")
	for i in 90:
		_frame(h, Vector2.ZERO, 0.0)
	assert_gt(float(h.move.air.hz), cruise, "then lifts back up above its cruising height")


func test_sky_dancer_flies_over_walls_but_not_what_blocks_sight() -> void:
	var z := ZoneDef.new()
	z.height_rows = PackedStringArray(["000", "090", "000"])
	z.walk_rows = PackedStringArray(["...", ".#.", "..."])
	z.sight_rows = PackedStringArray(["...", "...", "..."])
	var g := GridModel.from_zone(z)
	assert_false(Mover.blocks(g, Vector2i(1, 1), 0, 2, false, 1, false, false, false, true), "a wall 9 levels up: flown over")
	z.sight_rows = PackedStringArray(["...", ".#.", "..."])
	g = GridModel.from_zone(z)
	assert_true(Mover.blocks(g, Vector2i(1, 1), 0, 2, false, 1, false, false, false, true), "a house wall blocks sight: it stops the flight")


func test_settings_follow_the_growth_rule() -> void:
	for x in [0.0, 180.0, 490.0, 1000.0]:
		var g := AirSettings.growth(x)
		assert_almost_eq(g, x / (180.0 + x), 1e-6)
	assert_almost_eq(AirSettings.growth(180.0), 0.5, 1e-6)
	assert_almost_eq(AirSettings.growth(490.0), 490.0 / 670.0, 1e-6)
	var p0 := AirSettings.settings(&"A19", 0.0)
	var p1 := AirSettings.settings(&"A19", 1000.0)
	assert_almost_eq(float(p0.top), 1.0, 1e-6)
	assert_almost_eq(float(p1.top), 1.0 + 0.3 * 1000.0 / 1180.0, 1e-6)
