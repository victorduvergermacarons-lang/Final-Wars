extends GutTest
## The air model (air physics phase 1): AirField against the bench's formulas.


func _full(e: Dictionary) -> void:
	e.age = int(e.fin) # past its fade-in
	e.life = 10000


func test_world_and_cells_round_trip() -> void:
	assert_eq(AirField.cell_of(Vector2(0, 0)), Vector2(8, 8), "tile (0, 0)'s centre is cell (8, 8)")
	assert_eq(AirField.world_of(AirField.cell_of(Vector2(3.25, -1.5))), Vector2(3.25, -1.5))


func test_vortex_spins_at_its_core_as_the_bench_does() -> void:
	var f := AirField.new()
	var e := f.add_el({"k": "vort", "x": 50.0, "y": 50.0, "gam": 2.0, "rc": 4.0})
	_full(e)
	# at r = rc: pr = 2 r rc / (r^2 + rc^2) (1 - r / (7 rc)) = 6/7; wind = gam x pr, tangential
	var s := f.sample(Vector2(54, 50))
	assert_almost_eq(s.w.x, 0.0, 1e-4)
	assert_almost_eq(s.w.y, 2.0 * 6.0 / 7.0, 1e-3, "counter-clockwise for gam > 0")
	assert_almost_eq(s.spin, 2.0 * 6.0 / 7.0, 1e-3)
	assert_eq(f.sample(Vector2(50 + 4 * 7 + 1, 50)).w, Vector2.ZERO, "cut off at 7 core radii")


func test_sink_pulls_in_and_lift_is_gaussian() -> void:
	var f := AirField.new()
	var e := f.add_el({"k": "vort", "x": 0.0, "y": 0.0, "q": -1.0, "rc": 5.0, "lift": 1.0})
	_full(e)
	assert_lt(f.sample(Vector2(5, 0)).w.x, 0.0, "q < 0 draws air in")
	assert_almost_eq(f.sample(Vector2(5, 0)).lift, exp(-1.0), 1e-3)


func test_fades_in_and_out() -> void:
	var e := {"age": 6, "life": 100, "fin": 12, "fout": 25}
	assert_almost_eq(AirField.amp(e), 0.5, 1e-6)
	e.age = 90
	assert_almost_eq(AirField.amp(e), 10.0 / 25.0, 1e-6)


func test_elements_expire_and_drift() -> void:
	var f := AirField.new()
	f.add_el({"k": "blob", "x": 0.0, "y": 0.0, "dx": 1.0, "life": 3})
	f.step(); f.step(); f.step()
	assert_eq(f.els.size(), 1)
	assert_almost_eq(float(f.els[0].x), 3.0, 1e-6)
	f.step()
	assert_true(f.els.is_empty(), "gone after its life")


func test_spinning_elements_carry_the_others() -> void:
	var f := AirField.new()
	var v := f.add_el({"k": "vort", "x": 0.0, "y": 0.0, "gam": 2.0, "rc": 4.0})
	_full(v)
	var b := f.add_el({"k": "blob", "x": 4.0, "y": 0.0, "life": 100})
	f.step()
	assert_gt(float(b.y), 0.0, "a puff beside a vortex is carried round it at half its wind")


func test_front_falls_to_thirty_percent_at_range() -> void:
	var f := AirField.new()
	var q := f.add_front({"ox": 0.0, "oy": 0.0, "a": 0.0, "c": 1.0, "th": 3.0, "s0": 3.0, "range": 30.0, "span": 0.3})
	f.step()
	assert_almost_eq(float(q.s), 3.0 * (1.0 - 0.7 * 2.0 / 30.0), 1e-4, "r = 2 after a step")
	for i in 28:
		f.step()
	assert_almost_eq(float(q.r), 30.0, 1e-4)
	assert_almost_eq(float(q.s), 3.0 * 0.3 * minf(1.0, 3.0 / 6.0), 1e-4, "30% at range, fading over its band")
	var s := f.sample(Vector2(30, 0))
	assert_gt(s.w.x, 0.0, "it pushes outward along its axis")
	assert_eq(f.sample(Vector2(0, 30)).w, Vector2.ZERO, "outside its arc")


func test_blade_cuts_only_in_its_edge() -> void:
	var f := AirField.new()
	var q := f.add_front({"ox": 0.0, "oy": 0.0, "c": 3.0, "th": 1.2, "s0": 2.4, "range": 100.0, "span": 0.2, "cut": 0.8})
	f.step()
	assert_almost_eq(f.sample(Vector2(float(q.r), 0)).cut, 0.8, 1e-4)
	assert_eq(f.sample(Vector2(float(q.r) - 3.0, 0)).cut, 0.0)


func test_closing_ring_ends_and_calls_back() -> void:
	var f := AirField.new()
	var ended := [false]
	f.add_front({"r": 4.0, "r0": 4.0, "c": -1.5, "sign": -1.0, "on_end": func(_q): ended[0] = true})
	for i in 4:
		f.step()
	assert_true(ended[0])
	assert_true(f.fronts.is_empty())


func test_void_removes_air_and_press_pushes_down() -> void:
	var f := AirField.new()
	_full(f.add_el({"k": "void", "x": 0.0, "y": 0.0, "rc": 4.5, "rv": 9.0, "ox": 0.45, "gam": 0.72}))
	assert_almost_eq(f.sample(Vector2(1, 0)).oxy, 0.45, 1e-4)
	assert_almost_eq(f.sample(Vector2(30, 0)).oxy, 1.0, 1e-6)
	var g := AirField.new()
	_full(g.add_el({"k": "press", "x": 0.0, "y": 0.0, "R": 10.0, "th": 2.0, "down": 0.8, "q": 0.8, "starve": 0.6}))
	assert_almost_eq(g.sample(Vector2(0, 0)).lift, -0.8, 1e-4)
	assert_almost_eq(g.sample(Vector2(0, 0)).oxy, 0.4, 1e-4)


func test_pack_keeps_what_reaches_the_window() -> void:
	var f := AirField.new()
	_full(f.add_el({"k": "vort", "x": 200.0, "y": 200.0, "gam": 1.0, "rc": 4.0}))
	_full(f.add_el({"k": "vort", "x": 2000.0, "y": 200.0, "gam": 1.0, "rc": 4.0}))
	var items: Array = f.pack(Vector2(10, 10), 48).items # the window covers cells 160..288
	assert_eq(items.size(), 1)
	assert_eq(int(items[0][0]), AirField.KIND_VORT)
	assert_almost_eq(float(items[0][1]), 40.0, 1e-6, "in the window's local cells")


func test_pack_puts_the_special_items_first() -> void:
	var f := AirField.new()
	_full(f.add_el({"k": "blob", "x": 50.0, "y": 50.0, "rc": 3.0}))
	_full(f.add_el({"k": "vort", "x": 60.0, "y": 60.0, "gam": 2.0, "rc": 4.0, "vis": "vortex"}))
	_full(f.add_el({"k": "void", "x": 70.0, "y": 70.0, "rc": 4.5, "rv": 9.0, "ox": 0.45, "vis": "drain", "no_ally": true}))
	var p := f.pack(Vector2.ZERO, 48)
	assert_eq(int(p.special), 2)
	assert_eq(int(p.items[0][18]), 1, "the vortex first")
	assert_eq(int(p.items[1][19]) & 1, 1, "the drain leaves allies alone")
	assert_eq(int(p.items[2][0]), AirField.KIND_BLOB)
