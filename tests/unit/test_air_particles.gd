extends GutTest
## The air on the water and its particles (air physics phase 1).


func _wind(f: AirField, speed: float) -> void:
	var e := f.add_el({"k": "blob", "x": 0.0, "y": 0.0, "vx": speed, "vy": 0.0, "rc": 400.0, "life": 100000})
	e.age = int(e.fin)


func test_wind_carries_drops_and_rain_falls() -> void:
	var f := AirField.new()
	_wind(f, 2.0)
	var p := AirParticles.new()
	p.add_drop(0.0, 0.0, 30.0, 0.0, 0.0, 0.0)
	p.add_drop(0.0, 0.0, 30.0, 0.0, 0.0, -1.6, 2)
	for i in 10:
		p.step(f)
	var d = p.drops.filter(func(x): return x.rain == 2)
	assert_eq(d.size(), 1, "rain doesn't burst into mist")
	assert_gt(float(d[0].x), 0.5, "carried downwind")
	assert_lt(float(d[0].z), 30.0, "falling")


func test_drops_on_fire_cool_it_and_steam() -> void:
	var f := AirField.new()
	var p := AirParticles.new()
	p.rng.seed = 3
	for i in 20:
		p.add_drop(float(i), 0.0, 10.0, 0.0, 0.0, -1.0, 2)
	p.step(f, func(_x, _y): return true)
	assert_gt(p.on_fire.size(), 0, "some reach the flame")
	assert_gt(p.steam.size(), 0, "and turn to steam")


func test_wind_streaks_start_where_it_blows() -> void:
	var f := AirField.new()
	_wind(f, 2.0)
	var p := AirParticles.new()
	p.step(f)
	assert_gt(p.tracers.size(), 0)
	var q := AirParticles.new()
	q.step(AirField.new())
	assert_eq(q.tracers.size(), 0, "no air, no streaks")


func _rope_in_wind(side: float, speed: float) -> WaterRope:
	var r := WaterRope.new(load("res://content/effects/water_rope_settings.tres"), 5)
	r.set_count(24)
	r.fill_now(24)
	r.ally_side = 1.0
	r.air = func(_pt: Vector3) -> Dictionary:
		return {"w": Vector2(speed, speed), "lift": 0.0, "spin": 0.0, "oxy": 1.0, "side": side}
	return r


func test_wind_drags_the_other_sides_water_harder_and_sprays_it() -> void:
	var mine := _rope_in_wind(1.0, 3.0)
	var theirs := _rope_in_wind(-1.0, 3.0)
	var still := _rope_in_wind(1.0, 0.0)
	var x0 := 0.0
	for pt in still.R:
		x0 += pt.p.y
	var mist := 0
	var spray := 0
	for i in 30:
		mine.step(); theirs.step(); still.step()
		for o in mine.air_out:
			mist += 1 if str(o[0]).begins_with("mist") else 0
		for o in theirs.air_out:
			spray += 1 if o[0] == "spray" else 0
	var dm := 0.0
	var dt := 0.0
	var ds := 0.0
	for i in mine.M():
		dm += mine.R[i].p.y
		dt += theirs.R[i].p.y
		ds += still.R[i].p.y
	assert_gt(dt - ds, dm - ds, "the other side's water is dragged further")
	assert_gt(dm - ds, 0.0, "the caster's side's water is moved a little")
	assert_gt(mist, 0, "air on the caster's side's water makes mist")
	assert_gt(spray, 0, "and tears spray off the other side's")


func test_spin_rips_the_other_sides_water_away_and_it_stays_gone() -> void:
	var r := WaterRope.new(load("res://content/effects/water_rope_settings.tres"), 5)
	r.set_count(24)
	r.fill_now(24)
	r.ally_side = 1.0
	r.air = func(_pt: Vector3) -> Dictionary:
		return {"w": Vector2(1, 1), "lift": 0.0, "spin": 1.0, "oxy": 1.0, "side": -1.0, "cut": 0.0}
	r.step()
	assert_eq(r.M(), 0, "ripped out of the bender's hands")
	assert_eq(r.air_out.filter(func(o): return o[0] == "dump").size(), 24, "every point falls")
	assert_eq(r.gone, int(AirRulesDef.new().rip_t * 60.0))
	r.air = Callable()
	for i in 30:
		r.step()
	assert_eq(r.M(), 0, "no water while it's gone")


func test_cut_drops_the_other_sides_water_and_mists_the_casters() -> void:
	var cut := func(side: float) -> WaterRope:
		var r := WaterRope.new(load("res://content/effects/water_rope_settings.tres"), 5)
		r.set_count(24)
		r.fill_now(24)
		r.air = func(_pt: Vector3) -> Dictionary:
			return {"w": Vector2.ZERO, "lift": 0.0, "spin": 0.0, "oxy": 1.0, "side": side, "cut": 1.0}
		r.step()
		return r
	var theirs: WaterRope = cut.call(-1.0)
	assert_eq(theirs.M(), 0, "the other side's water drops")
	var mine: WaterRope = cut.call(1.0)
	assert_eq(mine.M(), 24, "the caster's side's water stays")
	assert_gt(mine.air_out.filter(func(o): return str(o[0]).begins_with("mist")).size(), 0, "and turns partly to mist")


func test_mist_drifts_to_the_nearest_ally_and_area_mist_heals_everyone_in_it() -> void:
	var p := AirParticles.new()
	p.units = [{"id": 1, "pos": Vector2(20, 0), "side": 1.0, "z": 0.0}, {"id": 2, "pos": Vector2(-20, 0), "side": -1.0, "z": 0.0}]
	var m := p.add_part("mist", 0.0, 0.0, 6.0, 0.0, 0.0, 0.0, 300.0, 1.0)
	for i in 200:
		p.step(AirField.new())
	assert_gt(float(m.x), 10.0, "toward the ally, not the enemy")
	assert_true(bool(m.get("used", false)), "it healed")
	var q := AirParticles.new()
	q.units = p.units
	var a := q.add_part("mist", 0.0, 0.0, 6.0, 0.0, 0.0, 0.0, 300.0, 1.0)
	a.area = 32.0
	a.area_at = 5
	for i in 6:
		q.step(AirField.new())
	assert_eq(q.parts.filter(func(o): return o.k == "plus").size(), 1, "the ally in the area, not the enemy")


func test_push_target_is_nearest_in_angle_ties_to_the_nearer() -> void:
	var mk := func(id: int, pos: Vector2, hostile: bool) -> Actor:
		var e: Actor = Enemy.new() if hostile else Hero.new()
		e.id = id
		e.move.pos = pos
		return e
	var caster: Hero = mk.call(1, Vector2.ZERO, false)
	var far_on_line: Actor = mk.call(2, Vector2(8, 0), true)
	var near_off: Actor = mk.call(3, Vector2(3, 0.3), true) # ~5.7 degrees off: within 10 of the line
	var wide: Actor = mk.call(4, Vector2(2, 2), true) # 45 degrees off
	var t := FireEffects.pick_target(caster, Vector2.ZERO, 0.0, [caster, far_on_line, near_off, wide])
	assert_eq(t, near_off, "within 10 degrees: the nearer")
	var t2 := FireEffects.pick_target(caster, Vector2.ZERO, PI / 4.0, [caster, far_on_line, near_off, wide])
	assert_eq(t2, wide, "the one closest in angle")
