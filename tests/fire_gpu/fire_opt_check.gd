extends Node
## The fire optimizations change nothing you can see (fire-optimization branch): every Fire
## look runs twice from the same random seed, with FireSim.optimize off and on, through its
## whole life (its flames, the tail after them, its ground fire), and the bands and floor it
## draws are compared every 10 steps.
##   xvfb-run -a godot --path . res://tests/fire_gpu/fire_opt_check.tscn [-- F12,F16 1000]
## Prints one line per look: the pixels that differ at worst, and the steps the window's
## fluid slept.

const HERO := Vector2(24, 104)
const EVERY := 10


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	FireSim.quality = FireSim.Quality.LOW if OS.get_environment("FIRE_QUALITY") == "low" else FireSim.Quality.HIGH
	var args := OS.get_cmdline_user_args()
	var ids: Array = []
	if args.size() > 0 and args[0] != "all":
		ids = Array(args[0].split(","))
	else:
		for f in DirAccess.get_files_at("res://content/effects/fire/"):
			if f.ends_with(".tres"):
				ids.append(f.get_basename())
		ids.sort()
	var mastery := float(args[1]) if args.size() > 1 else 1000.0
	var worst := 0
	for id in ids:
		var off: Array = await _play(StringName(id), mastery, false)
		var on: Array = await _play(StringName(id), mastery, OS.get_environment("OPT_SELF") != "1")
		var most := 0
		var at := -1
		var lit := 0
		for img in off[0]:
			lit = maxi(lit, _lit(img))
		for i in mini(off[0].size(), on[0].size()):
			var d := _diff(off[0][i], on[0][i])
			if d > 0 and OS.get_environment("OPT_LIST") == "1":
				print("  step %d: %d/255, lit %d vs %d" % [i * EVERY, d, _lit(off[0][i]), _lit(on[0][i])])
			if d > most:
				most = d
				at = i * EVERY
		worst = maxi(worst, most)
		print("[FIRE OPT] %s: %d steps, drawn over up to %d pixels, at worst about %d pixels differ%s; fluid asleep %d steps" % [id, off[0].size() * EVERY, lit, most,
				(" (step %d)" % at) if most > 0 else "", on[1]])
	print("[FIRE OPT] done: at worst about %d pixels differ" % worst)
	get_tree().quit()


func _lit(a: Image) -> int:
	var r := a.get_used_rect()
	return r.size.x * r.size.y


## 0 when the images are the same, else the largest difference of a channel (0-255).
func _diff(a: Image, b: Image) -> int:
	if a.get_data() == b.get_data():
		return 0
	# about how many pixels differ (the mean difference over the image, in whole pixels)
	var m: Dictionary = a.compute_image_metrics(b, false)
	return maxi(1, int(round(float(m.get("mean", 0.0)) * a.get_width() * a.get_height() / 255.0)))


## [images every EVERY steps, steps the fluid slept]
func _play(id: StringName, mastery: float, optimize: bool) -> Array:
	seed(12345)
	var look := FireEffects.look_of(id)
	var sim := FireSim.new()
	sim.optimize = optimize
	var only := OS.get_environment("FIRE_OPT")
	if only != "":
		sim.opt_sleep = "sleep" in only
		sim.opt_box = "box" in only
		sim.opt_split = "split" in only
	add_child(sim)
	await get_tree().process_frame
	var e := FireEffect.new()
	e.look = look
	e.p = look.settings(mastery)
	if look.kind == "combo":
		e.p_punch = FireEffects.look_of(&"F01").settings(mastery)
		e.p_kick = FireEffects.look_of(&"F02").settings(mastery)
	e.slot = sim.alloc(look.time_scale)
	e.hero = HERO
	e.start = HERO
	var d := float(look.near)
	var dummy := HERO + Vector2(d / sqrt(2.0), -d / sqrt(2.0))
	e.tg = dummy
	e.target_id = 1
	e.aim = atan2(dummy.y - HERO.y, dummy.x - HERO.x)
	e.aim_t = e.aim
	if look.kind == "stream":
		e.hold_steps = 120
	e.done_after = FireKinds.length(e)
	for ty in 8:
		for tx in 8:
			e.ground_until[Vector2i(tx, ty)] = 6.0
	# as FireEffects frees it (e.finished()): an ability's window, ground fire or not
	var total := e.done_after + e.tail_steps + 1
	var shots: Array = []
	var slept := 0
	for n in total:
		e.now = float(n) / 60.0
		e.units = [Vector3(dummy.x, dummy.y, 2.6)]
		sim.set_units(e.slot, e.units)
		sim.due(e.slot, 1.0 / (60.0 * maxf(FireKinds.rate(e), 0.01)) + 1e-6)
		e.step(sim)
		sim.run()
		if optimize and not sim._fluid_on(e.slot):
			slept += 1
		await get_tree().process_frame
		if n % EVERY == 0:
			await RenderingServer.frame_post_draw
			var img := Image.create(FireSim.BAND_W, FireSim.BANDS * (FireSim.BAND_H + FireSim.FLOOR_H), false, Image.FORMAT_RGBA8)
			var bands := sim.bands_texture().get_image()
			var floor_ := sim.floor_texture().get_image()
			for b in FireSim.BANDS:
				img.blit_rect(bands, Rect2i(FireSim.band_rect(e.slot, b)), Vector2i(0, b * FireSim.BAND_H))
				img.blit_rect(floor_, Rect2i(FireSim.floor_rect(e.slot, b)), Vector2i(0, FireSim.BANDS * FireSim.BAND_H + b * FireSim.FLOOR_H))
			shots.append(img)
	sim.queue_free()
	return [shots, slept]
