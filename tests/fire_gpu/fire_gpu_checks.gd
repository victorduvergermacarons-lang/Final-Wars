extends Node
## Fire physics GPU checks (they need a renderer, so they run apart from the headless
## unit tests: tests/fire_gpu/run_fire_gpu_checks.sh, under xvfb or on a desktop).
## 1. The fluid matches the reference: Fire Stream at Fire Mastery 0 against the dummy,
##    150 steps: about as many burning cells (the reference: 176-182 across its random
##    runs) and the same hottest cell (0.657).
## 2. Ground fire only on the host's tiles, never past their time, put out by water.
## 3. Air physics: a Vortex over an enemy Fire Stream holds flame in its spin and flings
##    some back out (the spin's pulses), and its air reaches the window.
## 4. A window that moves (FireSim.shift) keeps its fire where it was in the world: the
##    flames and the ground fire move the other way across the window by exactly a tile.
## 5. Burn-out and splash back (fire-splashback, 2026-12): a Fire Stream at Fire Mastery
##    1000 on the dummy, stopped after 31 steps, burns out like the bench (about 110 steps
##    after it stops), and its contact explosion sprays back and to the sides, never on
##    past the dummy: from 40 steps after the stop the middle behind it is (nearly) empty.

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
	await _check_vortex(sim)
	await _check_shift(sim)
	await _check_burnout(sim)
	print("FIRE GPU CHECKS: %d failed" % fails)
	get_tree().quit(1 if fails > 0 else 0)


## 3. A Vortex (Air Mastery 0) over an enemy Fire Stream: the spin holds flame (SH, the fd
## texture's alpha) and its pulses fling some out (SF, blue).
func _check_vortex(sim: FireSim) -> void:
	var rules: AirRulesDef = load("res://content/rules/air_rules.tres")
	sim.set_air_rules(rules.shader_params())
	var look: FireLookDef = load("res://content/effects/fire/F12.tres")
	var p := look.settings(0.0)
	var s := sim.alloc(1.0)
	var o := Vector2i((s % FireSim.COLS) * FireSim.SW, (s / FireSim.COLS) * FireSim.SW) # the slot's place in the atlas
	var aim := Vector2(1, -1).normalized()
	var hero := Vector2(24, 104)
	var params := p.duplicate()
	params["aim"] = aim
	params["owner"] = -1.0 # the enemy's flame
	sim.set_params(s, params)
	var air := AirField.new()
	var mid := hero + aim * 30.0
	var held_max := [0.0] # lambdas capture by value: written through arrays
	var flung := [0]
	await _steps(sim, s, 260, func(f):
		var sp := hero + aim * 6.5
		sim.emit(s, sp.x, sp.y, aim.x, aim.y, 1.25, float(p.temp), float(p.launch), 0.0)
		if f == 60:
			AirKinds.start(air, &"A06", mid - aim * 20.0, mid, 0.0, 1.0)
		air.step()
		var pk := air.pack(Vector2.ZERO, FireSim.MAX_AIR)
		sim.set_air(s, pk.items)
		params["air_special"] = int(pk.special)
		params["vortex"] = not air.els.is_empty()
		sim.set_params(s, params)
		if f > 80 and f % 20 == 0:
			var fd := sim.read("fd")
			var w1 := sim.read("aw1") if OS.get_environment("AIR_DBG") == "1" else null
			if w1 != null:
				var mx := Vector4.ZERO
				var mw := 0.0
				for y in range(0, FireSim.SW, 2):
					for x in range(0, FireSim.SW, 2):
						var c := fd.get_pixel(o.x + x, o.y + y)
						mx = Vector4(minf(mx.x, c.r), maxf(mx.y, absf(c.g)), maxf(mx.z, c.b), maxf(mx.w, c.a))
						var wc := w1.get_pixel(o.x + x, o.y + y)
						mw = maxf(mw, Vector2(wc.r, wc.g).length())
				print("AIRDBG f=%d fd min OW %.2f max |TS| %.2f SF %.2f SH %.2f; wind max %.2f; els %d special %d" % [f, mx.x, mx.y, mx.z, mx.w, mw, air.els.size(), pk.special])
			var n := 0
			for y in range(0, FireSim.SW, 2):
				for x in range(0, FireSim.SW, 2):
					var c := fd.get_pixel(o.x + x, o.y + y)
					held_max[0] = maxf(held_max[0], c.a)
					if c.b > 0.0:
						n += 1
			flung[0] = maxi(flung[0], n))
	_check(held_max[0] > 0.05, "the Vortex's spin holds enemy flame (spin hold up to %.2f)" % held_max[0])
	_check(flung[0] > 0, "and its pulses fling some out (%d flung cells at most, every second cell)" % flung[0])
	sim.release(s)


## The burning cells of a slot in a state texture: their count and centre (local cells).
func _burning(img: Image, slot: int, ground: bool) -> Vector3:
	var o := Vector2i((slot % FireSim.COLS) * FireSim.SW, (slot / FireSim.COLS) * FireSim.SW)
	var n := 0
	var sum := Vector2.ZERO
	for y in FireSim.SW:
		for x in FireSim.SW:
			var c := img.get_pixel(o.x + x, o.y + y)
			var on := (c.a > 0.5 and c.a < 1.5) if ground else c.r > 0.05
			if on:
				n += 1
				sum += Vector2(x, y)
	var m := sum / maxf(float(n), 1.0)
	return Vector3(float(n), m.x, m.y)


## 4. A window moved a tile along x mid-fire: its fire stays put in the world.
func _check_shift(sim: FireSim) -> void:
	var look: FireLookDef = load("res://content/effects/fire/F12.tres")
	var p := look.settings(0.0)
	var s := sim.alloc(1.0)
	var left := PackedFloat32Array()
	var fade := PackedFloat32Array()
	left.resize(64)
	fade.resize(64)
	var set_tiles := func(x0: int):
		for ty in 8:
			for tx in 8:
				left[ty * 8 + tx] = 9000.0 if (tx >= x0 and tx <= x0 + 2 and ty >= 3 and ty <= 5) else 0.0
				fade[ty * 8 + tx] = 300.0
		sim.set_tiles(s, left, fade)
	var params := p.duplicate()
	params["aim"] = Vector2.RIGHT
	params["ground"] = true
	params["gspread"] = 14.0
	params["gh"] = 10.0
	sim.set_params(s, params)
	set_tiles.call(3)
	await _steps(sim, s, 60, func(f):
		if f == 0:
			sim.patch(s, 72.0, 72.0, 40.0, 100.0, 40.0)
		if f < 40:
			sim.emit(s, 40.0, 70.0, 1.0, 0.0, 1.25, float(p.temp), float(p.launch), 0.0))
	var b_f := _burning(sim.read("fa"), s, false)
	var b_g := _burning(sim.read("g1"), s, true)
	# the window moves a tile along +x: the host's tiles are a tile further left in it
	await _steps(sim, s, 1, func(_f):
		sim.shift(s, Vector2i(1, 0))
		set_tiles.call(2))
	var a_f := _burning(sim.read("fa"), s, false)
	var a_g := _burning(sim.read("g1"), s, true)
	var dg := a_g.y - b_g.y
	var df := a_f.y - b_f.y
	_check(b_g.x > 200 and absf(dg + 16.0) < 1.5 and absf(a_g.x - b_g.x) < b_g.x * 0.1,
			"a moved window keeps its ground fire in the world: %d -> %d cells, moved %.1f cells (want -16)" % [b_g.x, a_g.x, dg])
	_check(b_f.x > 30 and absf(df + 16.0) < 4.0,
			"and its flames: %d -> %d cells, moved %.1f cells (want about -16)" % [b_f.x, a_f.x, df])
	sim.release(s)


## 5. Burn-out and splash back.
func _check_burnout(sim: FireSim) -> void:
	var look: FireLookDef = load("res://content/effects/fire/F12.tres")
	var p := look.settings(1000.0)
	var s := sim.alloc(1.0)
	var aim := Vector2(1, -1).normalized()
	var hero := Vector2(24, 104)
	var dummy := hero + aim * (float(look.near) + 2.0)
	sim.set_units(s, [Vector3(dummy.x, dummy.y, 2.6)])
	var params := p.duplicate()
	params["contact"] = 1
	params["aim"] = aim
	params["origin"] = hero
	sim.set_params(s, params)
	var behind := [0]
	var front := [0]
	await _steps(sim, s, 31, func(f):
		var wob := 0.04 * sin(f * 0.21) + 0.03 * sin(f * 0.53 + 1.0)
		var sp := hero + aim * 6.5
		sim.emit(s, sp.x, sp.y, aim.x, aim.y, 1.25, float(p.temp), float(p.launch), wob))
	var out_at := -1
	var alive_mid := false
	for i in 260:
		await _steps(sim, s, 1, func(_f): pass)
		if i == 20:
			alive_mid = sim.flames_left(s)
		var fa := sim.read("fa")
		var ox := (s % 4) * FireSim.SW
		var oy := (s / 4) * FireSim.SW
		var n := 0
		for y in FireSim.SW:
			for x in FireSim.SW:
				if fa.get_pixel(ox + x, oy + y).r > 0.05:
					n += 1
					var rel := Vector2(x, y) - dummy
					var al := rel.dot(aim)
					var pp := absf(rel.dot(Vector2(-aim.y, aim.x)))
					if al > 3.0 and i >= 40 and i < 60:
						if pp < 2.5:
							behind[0] += 1 # straight behind the dummy (its shadow's middle)
						else:
							front[0] += 1 # past it, off to the sides
		if n == 0:
			out_at = i + 1
			break
	_check(out_at > 0 and out_at <= 140, "a Fire Stream stopped after 31 steps burns out %d steps later (the bench: about 110)" % out_at)
	await _steps(sim, s, 16, func(_f): pass) # past flames_left's 15-frame cache
	_check(alive_mid and not sim.flames_left(s), "flames_left: true while it burns (%s), false once out" % alive_mid)
	var share := float(behind[0]) / maxf(1.0, float(behind[0] + front[0]))
	_check(share < 0.05, "splash back: the middle behind the dummy is empty: %d%% of the fire past it (%d cells; %d to the sides), steps 40-60 after it stops" % [int(round(share * 100.0)), behind[0], front[0]])
	sim.release(s)
