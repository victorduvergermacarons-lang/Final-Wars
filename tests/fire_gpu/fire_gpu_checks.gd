extends Node
## Fire physics GPU checks (they need a renderer, so they run apart from the headless
## unit tests: tests/fire_gpu/run_fire_gpu_checks.sh, under xvfb or on a desktop).
## 1. The fluid matches the reference: Fire Stream at Fire Mastery 0 against the dummy,
##    150 steps: about as many burning cells (the reference: 176-182 across its random
##    runs) and the same hottest cell (0.657).
## 2. Ground fire only on the host's tiles, never past their time, put out by water.

var fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("[%s] %s" % ["FIRE GPU OK" if ok else "FIRE GPU FAIL", what])
	if not ok:
		fails += 1


func _steps(sim: FireSim, slot: int, n: int, each: Callable) -> void:
	for i in n:
		sim.due(slot, 1.0 / 60.0 + 1e-6)
		each.call(i)
		sim.run()
		await get_tree().process_frame


func _run() -> void:
	FireSim.quality = FireSim.Quality.LOW if OS.get_environment("FIRE_QUALITY") == "low" else FireSim.Quality.HIGH
	var sim := FireSim.new()
	add_child(sim)
	await get_tree().process_frame
	# 1. Fire Stream, as the reference bench casts it
	var look: FireLookDef = load("res://content/effects/fire/F12.tres")
	var p := look.settings(0.0)
	var s := sim.alloc(1.0)
	var aim := Vector2(1, -1).normalized()
	var hero := Vector2(24, 104)
	var dummy := hero + aim * 34.0
	sim.set_units(s, [Vector3(dummy.x, dummy.y, 2.6)])
	var params := p.duplicate()
	params["contact"] = 1
	params["aim"] = aim
	sim.set_params(s, params)
	await _steps(sim, s, 150, func(f):
		var wob := 0.04 * sin(f * 0.21) + 0.03 * sin(f * 0.53 + 1.0)
		var sp := hero + aim * 6.5
		sim.emit(s, sp.x, sp.y, aim.x, aim.y, 1.25, float(p.temp), float(p.launch), wob))
	var fa := sim.read("fa")
	var n := 0
	var hot := 0.0
	for y in FireSim.SW:
		for x in FireSim.SW:
			var v := fa.get_pixel(x, y).r
			if v > 0.05:
				n += 1
			hot = maxf(hot, v)
	_check(n >= 150 and n <= 215, "Fire Stream, 150 steps: %d burning cells (the reference: 176-182)" % n)
	_check(absf(hot - 0.657) < 0.03, "the hottest cell %.3f (the reference: 0.657)" % hot)
	sim.release(s)
	# 2. Ground fire: tiles (2..5, 2..5) burn for 240 steps; a patch reaching far beyond them
	var g := sim.alloc(1.0)
	var left := PackedFloat32Array()
	var fade := PackedFloat32Array()
	left.resize(64)
	fade.resize(64)
	for ty in 8:
		for tx in 8:
			left[ty * 8 + tx] = 240.0 if (tx >= 2 and tx <= 5 and ty >= 2 and ty <= 5) else 0.0
			fade[ty * 8 + tx] = 300.0
	var elapsed := [0]
	# As FireEffect does from the host clock: the steps left fall as time passes.
	var tick := func():
		var l := PackedFloat32Array(left)
		for i in l.size():
			l[i] = maxf(0.0, l[i] - float(elapsed[0])) if l[i] > 0.0 else 0.0
		sim.set_tiles(g, l, fade)
		elapsed[0] += 1
	sim.set_params(g, {"ground": true, "gspread": 14.0, "gh": 10.0})
	await _steps(sim, g, 60, func(f):
		tick.call()
		if f == 0:
			sim.patch(g, 64.0, 64.0, 60.0, 10.0, 4.0))
	var g1 := sim.read("g1")
	var outside := 0
	var inside := 0
	for y in FireSim.SW:
		for x in FireSim.SW:
			var c := g1.get_pixel(x, y)
			var on := c.r > 0.0 or (c.a > 0.5 and c.a < 1.5)
			var tile := Vector2i(x / 16, y / 16)
			var allowed := tile.x >= 2 and tile.x <= 5 and tile.y >= 2 and tile.y <= 5
			if on and not allowed:
				outside += 1
			if on and allowed:
				inside += 1
	_check(inside > 2000 and outside == 0, "ground fuel only on the host's tiles: %d cells on them, %d off them" % [inside, outside])
	# water on the ground at the middle of tile (3, 3)
	await _steps(sim, g, 2, func(f):
		tick.call()
		if f == 0:
			sim.water_ground(g, 56.0, 56.0, 6.0))
	g1 = sim.read("g1")
	var g2 := sim.read("g2")
	var lit := 0
	var wet := 0
	for y in range(52, 61):
		for x in range(52, 61):
			var c := g1.get_pixel(x, y)
			if c.a > 0.5 and c.a < 1.5:
				lit += 1
			if g2.get_pixel(x, y).b > 0.5:
				wet += 1
	_check(lit == 0 and wet > 40, "water put the ground fire out where it lay: %d cells still lit, %d wet" % [lit, wet])
	# the host's time runs out: 240 steps from the start
	await _steps(sim, g, 200, func(_f): tick.call())
	g1 = sim.read("g1")
	var still := 0
	for y in FireSim.SW:
		for x in FireSim.SW:
			var c := g1.get_pixel(x, y)
			if c.a > 0.5 and c.a < 1.5:
				still += 1
	_check(still == 0, "nothing burns past the host's time: %d cells burning after it" % still)
	print("FIRE GPU CHECKS: %d failed" % fails)
	get_tree().quit(1 if fails > 0 else 0)
