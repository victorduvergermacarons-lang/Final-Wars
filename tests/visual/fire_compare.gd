extends Node
## Fire physics, phase 5: our GPU fire next to the reference bench, cast for cast.
## Runs one look the way fire-ability-reference.html sets its bench up (hero at cell
## (24, 104), aim up-right, the dummy at the look's near distance, every tile allowed to
## burn) and saves what the game draws (bands, floor, particles, heads, whip, beam) on a
## canvas laid out like the reference's, at the given steps.
##   godot --path . res://tests/visual/fire_compare.tscn -- F12 1000 30,90 <out_dir> [height_scale]
## tools: the reference side is drawn by the bench's own script (see docs/fire-physics.md).

const HERO := Vector2(24, 104)
const DR := 2.6


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := StringName(args[0] if args.size() > 0 else "F12")
	var mastery := float(args[1]) if args.size() > 1 else 1000.0
	var steps: Array = Array((args[2] if args.size() > 2 else "60").split(",")).map(func(x): return int(x))
	var out := args[3] if args.size() > 3 else "user://"
	var hs := float(args[4]) if args.size() > 4 else 1.0
	var look := FireEffects.look_of(id)
	var fe := FireEffects.new()
	fe.sim = FireSim.new()
	fe.sim.height_scale = hs
	add_child(fe.sim)
	await get_tree().process_frame
	var e := FireEffect.new()
	e.look = look
	e.p = look.settings(mastery)
	if look.kind == "combo":
		e.p_punch = FireEffects.look_of(&"F01").settings(mastery)
		e.p_kick = FireEffects.look_of(&"F02").settings(mastery)
	e.slot = fe.sim.alloc(look.time_scale)
	e.origin = Vector2i.ZERO
	e.hero = HERO
	e.start = HERO
	var d := float(look.near)
	var dummy := HERO + Vector2(d / sqrt(2.0), -d / sqrt(2.0))
	e.tg = dummy
	e.target_id = 1
	e.aim = atan2(dummy.y - HERO.y, dummy.x - HERO.x)
	e.aim_t = e.aim
	e.hold_steps = 100000
	e.done_after = 100000
	e.tail_steps = 100000
	for ty in 8:
		for tx in 8:
			e.ground_until[Vector2i(tx, ty)] = 1.0e9
	fe.effects.append(e)
	var canvas := _Canvas.new()
	canvas.fe = fe
	canvas.e = e
	var vp := SubViewport.new()
	vp.size = Vector2i(260, 180) * PixelCamera.ART_SCALE
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.add_child(canvas)
	add_child(vp)
	var n := 0
	for target in steps:
		while n < int(target):
			e.units = [Vector3(dummy.x, dummy.y, DR)]
			fe.sim.set_units(e.slot, e.units)
			fe.sim.due(e.slot, 1.0 / (60.0 * maxf(FireKinds.rate(e), 0.01)) + 1e-6)
			e.step(fe.sim)
			fe.sim.run()
			await get_tree().process_frame
			n += 1
		canvas.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		if OS.get_environment("FIRE_DEBUG") == "1":
			var fa := fe.sim.read("fa")
			var lit := 0
			for y in FireSim.SW:
				for x in FireSim.SW:
					if fa.get_pixel(x, y).r > 0.05:
						lit += 1
			print("compare %s step %d: %d burning cells, %d sources queued, %d parts" % [id, target, lit, e.patches.size(), e.parts.size()])
		var img := vp.get_texture().get_image()
		img.save_png("%s/gpu_%s_%d.png" % [out, id, target])
	print("compare %s: %s steps done" % [id, steps])
	get_tree().quit()


class _Canvas extends Node2D:
	var fe: FireEffects
	var e: FireEffect

	func _draw() -> void:
		var s := PixelCamera.ART_SCALE
		var top := Vector2(130, 34) * s # the reference canvas's OX, OY
		for b in FireSim.BANDS:
			draw_texture_rect_region(fe.sim.floor_texture(), Rect2(top + Vector2(-128, b * 8) * s,
					Vector2(FireSim.BAND_W, FireSim.FLOOR_H) * s), FireSim.floor_rect(e.slot, b))
		for b in FireSim.BANDS:
			draw_texture_rect_region(fe.sim.bands_texture(), Rect2(top + FireSim.band_offset(b) * s,
					Vector2(FireSim.BAND_W, FireSim.BAND_H) * s), FireSim.band_rect(e.slot, b))
			fe.draw(self, {"fireparts": e, "band": b, "top": top})
