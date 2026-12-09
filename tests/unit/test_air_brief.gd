extends GutTest
## The air physics brief's checks not covered elsewhere: settings at Air Mastery 0, 185 and
## 1000; a push turns flame only in its first 30 frames (or while held); Gust re-picks its
## target as its aim moves; Stolen Breath and Suffocate never heal or heat allies.


func test_settings_at_0_185_and_1000() -> void:
	for id in [&"A01", &"A10", &"A15", &"A19"]:
		var s0 := AirSettings.settings(id, 0.0)
		var s1 := AirSettings.settings(id, 185.0)
		var s2 := AirSettings.settings(id, 1000.0)
		var m1: Dictionary = AirSettings.S[id].m1
		for k in s0:
			var a := float(s0[k])
			var b := float(m1[k])
			assert_almost_eq(float(s1[k]), a + (b - a) * 185.0 / 365.0, 1e-5, "%s.%s at 185" % [id, k])
			assert_almost_eq(float(s2[k]), a + (b - a) * 1000.0 / 1180.0, 1e-5, "%s.%s at 1000" % [id, k])
	assert_eq(AirSettings.settings(&"A01", 0.0), AirSettings.S[&"A01"].s0, "mastery 0: the approved values")


func test_a_push_turns_flame_only_in_its_first_30_frames() -> void:
	var rules: AirRulesDef = load("res://content/rules/air_rules.tres")
	assert_eq(int(rules.turn_win), 30)
	var air := AirField.new()
	var q := air.add_push({"caster_id": 1, "from": Vector2.ZERO, "angle": 0.0})
	for f in 30:
		air.step()
	assert_true(air.push_live(q, rules.turn_win), "frame 30: still turning")
	air.step()
	assert_false(air.push_live(q, rules.turn_win), "frame 31: no more")
	var held := [true]
	var g := air.add_push({"caster_id": 1, "from": Vector2.ZERO, "angle": 0.0, "held": func(): return held[0]})
	for f in 120:
		air.step()
	assert_true(air.push_live(g, rules.turn_win), "a held Gust turns flame while held")
	held[0] = false
	assert_false(air.push_live(g, rules.turn_win))


func _unit(id: int, pos: Vector2) -> Enemy:
	var d := EnemyDef.new()
	d.stats = StatBlock.make({Stat.Id.HP: 100})
	var e := Enemy.new(id, d, Vector2i(pos))
	e.move.pos = pos
	return e


func test_gust_re_picks_its_target_as_its_aim_moves() -> void:
	var caster := Hero.new()
	caster.id = 1
	caster.move.pos = Vector2.ZERO
	var east := _unit(2, Vector2(4, 0))
	var south := _unit(3, Vector2(0, 4))
	var actors := [caster, east, south]
	var fx := FireEffects.new()
	var aim := [0.0]
	fx.air.add_push({"caster_id": 1, "from": AirField.cell_of(Vector2.ZERO), "angle": 0.0, "mode": 1.0,
			"held": func(): return true, "aim": func(): return aim[0]})
	var e := FireEffect.new()
	assert_eq(int(fx._push_for(e, actors).target_id), 2, "aimed east: the east enemy")
	aim[0] = PI / 2.0
	assert_eq(int(fx._push_for(e, actors).target_id), 3, "turned south while held: re-picked")


func test_a_ten_degree_tie_goes_to_the_nearer() -> void:
	var caster := Hero.new()
	caster.id = 1
	var far := _unit(2, Vector2(8, 0))
	var near := _unit(3, Vector2(cos(0.15), sin(0.15)) * 3.0) # 8.6 degrees off
	assert_eq(FireEffects.pick_target(caster, Vector2.ZERO, 0.0, [caster, far, near]), near)
	var wide := _unit(4, Vector2(cos(0.3), sin(0.3)) * 2.0) # 17 degrees off: not a tie
	assert_eq(FireEffects.pick_target(caster, Vector2.ZERO, 0.0, [caster, far, wide]), far)


func test_starving_air_never_heals_or_heats_allies() -> void:
	# The GPU skips ally flame and water inside a no-ally element (AirField.flags_of bit 1).
	for id in [&"A07", &"A12"]:
		var air := AirField.new()
		AirKinds.start(air, id, Vector2(10, 10), Vector2(40, 10), 0.0)
		assert_false(air.els.is_empty(), String(id))
		for el in air.els:
			assert_eq(AirField.flags_of(el) & 1, 1, "%s: no ally" % id)
	# and the host's mist heal leaves Starve out (test_air_host_rules covers Stolen Breath)
	assert_false("Push" in AirHostRules.verbs(&"A12") or "Spin" in AirHostRules.verbs(&"A12"))


func test_the_sphere_flings_on_its_casters_next_cast() -> void:
	var fx := FireEffects.new()
	AirKinds.start(fx.air, &"A11", Vector2(10, 10), Vector2(10, 10), 0.0, 1.0, Callable(), 7)
	var sphere: Dictionary = fx.air.els[0]
	fx.air.step()
	fx.on_events([{"type": "cast", "source": 8, "ability": &"F03"}], {})
	assert_eq(int(sphere.get("fling", 0)), 0, "someone else's cast: nothing")
	fx.on_events([{"type": "cast", "source": 7, "ability": &"F03"}], {})
	assert_eq(int(sphere.fling), 45, "its caster's: flung out all round")
	assert_eq(AirField.flags_of(sphere) & 32, 32)


func test_wind_fists_are_drawn_bolder_than_air_palm() -> void:
	# 2026-12-09 playtest: Wind Fists too faint. Its front is drawn x2 and each punch
	# throws wisps off the fist; Air Palm keeps its look.
	var palm := AirField.new()
	var pp := AirParticles.new()
	AirKinds.start(palm, &"A01", Vector2(10, 10), Vector2(40, 10), 0.0, 1.0, Callable(), -1, Callable(), {"parts": pp})
	assert_eq(float(palm.fronts[0].get("bold", 1.0)), 1.0, "Air Palm: unchanged")
	assert_eq(pp.parts.size(), 0)
	var fists := AirField.new()
	var fp := AirParticles.new()
	AirKinds.start(fists, &"A24", Vector2(10, 10), Vector2(40, 10), 0.0, 1.0, Callable(), -1, Callable(), {"parts": fp})
	assert_eq(float(fists.fronts[0].bold), AirKinds.WIND_FISTS_BOLD)
	assert_eq(fp.parts.size(), AirKinds.WIND_FISTS_WISPS)
	for w in fp.parts:
		assert_eq(str(w.k), "wisp")
		assert_gt(float(w.vx), 0.0, "the wisps fly along the aim")
	assert_eq(float(AirSettings.settings(&"A24", 0.0).str), 2.0, "stronger wind (was 1.6)")
	assert_eq(float(AirSettings.settings(&"A24", 0.0).range), 28.0, "reaches further (was 22)")
