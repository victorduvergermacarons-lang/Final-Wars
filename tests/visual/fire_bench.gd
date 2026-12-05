extends Node
## Fire physics bench: an ability's look on the GPU fluid against a dummy, in the game's
## own world view, at Fire Mastery 0, 185 and 1000, near and far (the reference
## bench's distances), with frame times.
##   SHOTS_DIR=<dir> FIRE_ABILITY=F12 godot --path . res://tests/visual/fire_bench.tscn
## FIRE_STRESS=1: four casters on the same spot, for the frame time on your machine.
## From the Godot editor: open this scene, tick "Stress" on the FireBench node (or set
## "Ability"), and run it with F6; the times show in the Output panel.

## Four casters at once (same as FIRE_STRESS=1).
@export var stress := false
## The ability to show (same as FIRE_ABILITY), F12 when empty.
@export var ability_id := ""

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var ability := StringName(OS.get_environment("FIRE_ABILITY")) if OS.get_environment("FIRE_ABILITY") != "" else &"F12"
var game: Game
var world: World
var hero: Hero
var view: WorldView
var dummy: Enemy
const DIR := Vector2(1, -1) # straight right on screen


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _spot(sim: WorldSim, reach: int) -> Vector2i:
	for y in range(reach + 2, sim.grid.depth - 4):
		for x in range(4, sim.grid.width - reach - 4):
			var t := Vector2i(x, y)
			var ok := true
			for k in range(-2, reach + 2):
				for side in [-1, 0, 1]:
					var c := t + Vector2i(k, -k) + Vector2i(side, side)
					if not sim.grid.in_bounds(c) or not sim.grid.is_walkable(c) or sim.grid.height_at(c) != sim.grid.height_at(t) \
							or sim.grid.blocks_sight(c) or sim.is_occupied(c):
						ok = false
			if ok:
				return t
	return Vector2i(8, 8)


func _run() -> void:
	# The node's settings (from the editor) pick the mode, so they're read first.
	if ability_id != "":
		ability = StringName(ability_id)
	game = Game.new()
	game.settings_path = "user://fire_bench.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Ember", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"]))
	world = game.session.world
	hero = world.heroes()[0]
	view = game.get_node("WorldView")
	var sim := world.zone_of(hero.id)
	var t := _spot(sim, 6)
	hero.move.place(t)
	hero.move.ground_h = sim.grid.height_at(t)
	var dd := EnemyDef.new()
	dd.id = &"bench_dummy"
	dd.display_name = "Dummy"
	dd.immobile = true
	dd.collider_radius = 0.3
	dd.stats = StatBlock.make({Stat.Id.HP: 100000})
	dd.aggro_radius = 0
	dummy = sim.add_enemy(dd, t + Vector2i(2, -2))
	await _frames(10)
	if ability == &"stress":
		await _stress_bench(sim, t)
		get_tree().quit()
		return
	if ability == &"all" or OS.get_environment("FIRE_LIST") != "":
		await _all_bench(sim, t)
		get_tree().quit()
		return
	if ability == &"ground":
		await _ground_bench(sim, t)
		get_tree().quit()
		return
	if ability == &"far_beam":
		await _far_beam_bench(sim, t)
		get_tree().quit()
		return
	if ability == &"wheel_reach":
		await _wheel_bench(sim, t)
		get_tree().quit()
		return
	if ability == &"walk_breath" or ability == &"far_fireball" or ability == &"whip_drag":
		await _follow_bench(sim, t)
		get_tree().quit()
		return
	var look: FireLookDef = load("res://content/effects/fire/%s.tres" % ability)
	stress = stress or OS.get_environment("FIRE_STRESS") == "1" or "--stress" in OS.get_cmdline_user_args()
	var ms_idle := await _frame_ms(20)
	print("frame time with no fire: %.2f ms" % ms_idle)
	var dists := [look.near, look.far] if OS.get_environment("FIRE_QUICK") != "1" else [look.near]
	for dist in dists:
		var at := Vector2(t) + DIR.normalized() * (float(dist) / 16.0)
		dummy.move.place(at)
		dummy.move.pos = at
		for m in ([0, 185, 1000] if OS.get_environment("FIRE_QUICK") != "1" else [1000]):
			var casters := 4 if stress else 1
			for c in casters:
				var e := view.fire.start(look, hero.id, Vector2(t), float(sim.grid.height_at(t)), at, float(m))
				if e == null:
					continue
				view.fire.set_walls(e, sim.grid)
				e.hold_steps = 190
				e.done_after = 190
				e.tail_steps = 60
			await _frames(40)
			var ms := await _frame_ms(20)
			await _shot("fire_%s_%s_m%d" % [String(ability), "near" if dist == look.near else "far", m], Vector2(t))
			print("%s %s mastery %d: %.2f ms a frame (%d effects, %d GPU steps run)" % [ability, "near" if dist == look.near else "far", m, ms,
					view.fire.effects.size(), view.fire.sim.frames_run])
			view.fire.clear()
			await _frames(2)
	print("Fire bench done. Screenshots in ", out_dir)
	get_tree().quit()


func _frame_ms(n: int) -> float:
	var t0 := Time.get_ticks_usec()
	await _frames(n)
	return (Time.get_ticks_usec() - t0) / 1000.0 / n


func _shot(name: String, centre: Vector2) -> void:
	await _frames(1)
	var img := get_viewport().get_texture().get_image()
	if OS.get_environment("FIRE_FULL") == "1":
		img.save_png(out_dir + name + "_full.png")
	# The camera follows the hero: the hero is at the screen's centre, the fire to its right.
	var c := Vector2i(img.get_size() / 2) + Vector2i(140, -40)
	var r := Rect2i(c.x - 300, c.y - 170, 600, 300).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png(out_dir + name + ".png")


## FIRE_ABILITY=far_beam: Combustion Blast (F18) cast for real at the dummy 10 tiles away
## (its window is centred on the target, the caster far outside it); full-screen shots as
## the laser and the beam cross and as it explodes. The beam must reach from the hero.
func _far_beam_bench(sim: WorldSim, t: Vector2i) -> void:
	TreeRules.master(hero, ContentDB.abilities[&"F18"])
	Mastery.add_permanent(hero, "Fire", 500)
	hero.mana = 9999.0
	var at := Vector2(t) + DIR.normalized() * 10.0
	dummy.move.place(at)
	dummy.move.pos = at
	view.camera.step_zoom(-1) # hero and target both on screen
	await _frames(5)
	world.submit(hero.id, {"type": "cast", "ability": &"F18", "target": -1, "aim": at})
	for when in [0.5, 0.75, 0.85, 1.05]:
		while world.zone_of(hero.id).now < float(when) + _cast_at(sim):
			await _frames(1)
		await _frames(1)
		get_viewport().get_texture().get_image().save_png(out_dir + "far_beam_F18_%.2fs.png" % when)
		print("far beam %.2f s" % when)


## FIRE_ABILITY=ground: the hero casts Burning Ground (F08) on the dummy's spot; shots
## as the front spreads, burns, goes out and leaves char.
func _ground_bench(sim: WorldSim, t: Vector2i) -> void:
	TreeRules.master(hero, ContentDB.abilities[&"F08"])
	hero.mana = 9999.0
	var at := Vector2(t) + DIR.normalized() * 2.5
	dummy.move.place(at)
	dummy.move.pos = at
	world.submit(hero.id, {"type": "cast", "ability": &"F08", "target": -1, "aim": at})
	var t0 := Time.get_ticks_msec()
	for when in [0.4, 1.0, 2.5, 4.5, 6.5, 12.0]:
		while world.zone_of(hero.id).now < float(when) + _cast_at(sim):
			if OS.get_environment("FIRE_HOOKS") == "1" and world.zone_of(hero.id).now > 3.5 + _cast_at(sim) \
					and world.zone_of(hero.id).now < 4.0 + _cast_at(sim):
				# a line of water lying across the fire, and a gust blowing over it (the hooks)
				var pts := []
				for i in 12:
					pts.append({"pos": at + Vector2(-1.2 + i * 0.2, 1.2 - i * 0.2) + Vector2(0.4, 0.4), "z": 0.0, "ground": true})
				view.fire.extra_water = pts
				if view.fire._gusts.is_empty() and view.fire.extra_water.size() < 13:
					view.fire._gusts.append({"from": at + Vector2(-2, -2), "to": at + Vector2(2, 2), "left": 30})
			await _frames(1)
		view.fire.extra_water = []
		await _shot("ground_F08_%04.1fs" % when, Vector2(t))
		print("ground %.1f s: zones %d, fire windows %d, burnt plants %d" % [when, world.zone_of(hero.id).ground_zones().size(),
				view.fire.effects.size(), view.fire.burnt.size()])


var _cast_t := -1.0


func _cast_at(sim: WorldSim) -> float:
	if _cast_t < 0.0:
		_cast_t = sim.now
	return _cast_t



## Seconds after the cast for each look's three shots (its moments).
const MOMENTS := {"F01": [0.05, 0.1, 0.25], "F02": [0.08, 0.15, 1.0], "F09": [0.15, 0.45, 0.75], "F03": [0.08, 0.16, 0.3],
	"F04": [0.2, 0.45, 0.8], "F12": [0.5, 1.5, 2.4], "F23": [0.2, 4.0, 8.35], "F06": [0.4, 0.76, 0.95],
	"F11": [0.4, 1.5, 3.1], "F15": [0.25, 0.52, 1.2], "F07": [0.2, 0.45, 0.8], "F10": [0.15, 0.3, 0.6],
	"F16": [0.5, 2.0, 4.5], "F14": [0.3, 0.7, 1.2], "F18": [0.2, 0.95, 1.3]}


## FIRE_ABILITY=all (or FIRE_LIST=F01,F06,...): every Fire look through the host's cast
## event path (start_from_event), at Fire Mastery 1000 against the dummy at the look's
## near distance; shots at a quarter, half and most of the way through.
func _all_bench(sim: WorldSim, t: Vector2i) -> void:
	var ids := ["F01", "F02", "F09", "F03", "F04", "F12", "F23", "F06", "F11", "F15", "F07", "F10", "F16", "F14", "F18"]
	if OS.get_environment("FIRE_LIST") != "":
		ids = OS.get_environment("FIRE_LIST").split(",")
	var m := float(OS.get_environment("FIRE_MASTERY")) if OS.get_environment("FIRE_MASTERY") != "" else 1000.0
	for id in ids:
		var look := FireEffects.look_of(StringName(id))
		var at := Vector2(t) + DIR.normalized() * (float(look.near) / 16.0)
		dummy.move.place(at)
		dummy.move.pos = at
		await _frames(2)
		var ev := {"type": "cast", "fire": true, "ability": StringName(id), "source": hero.id, "target": dummy.id,
				"from": Vector2(t), "to": at, "h": float(sim.grid.height_at(t)), "mastery": m}
		var e := view.fire.start_from_event(ev, ContentDB.abilities, sim.grid)
		if e == null:
			print(id, ": no look")
			continue
		var steps := FireKinds.length(e)
		var k := 0
		for sec in MOMENTS.get(id, [0.25, 0.5, 1.0]):
			while e.ct < int(float(sec) * 60.0 * look.time_scale) and view.fire.effects.has(e):
				await _frames(1)
			await _shot("look_%s_m%d_%d" % [id, int(m), k], Vector2(t))
			k += 1
		print("%s (%s): %d steps" % [id, look.kind, steps])
		view.fire.clear()
		await _frames(3)



## FIRE_ABILITY=stress: four Fire heroes casting the heaviest abilities for real (host
## gameplay and looks): two overlapping Infernos, Fire Stream, Breath of Fire,
## Combustion Blast and Fireball, over and over for FIRE_SECONDS (12). Prints the frame
## time (average, 95th percentile, worst), the fire's own CPU time a frame and the most
## windows in use. Run it on your machine for the real numbers.
func _stress_bench(sim: WorldSim, t: Vector2i) -> void:
	var seconds := float(OS.get_environment("FIRE_SECONDS")) if OS.get_environment("FIRE_SECONDS") != "" else 12.0
	var heroes: Array = [hero]
	for n in ["Ash", "Cinder", "Blaze"]:
		heroes.append(world.add_saved_hero(CharacterData.new_character(n, ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"]), ContentDB))
	var spots := [Vector2i(0, 0), Vector2i(0, 2), Vector2i(-2, 1), Vector2i(1, 3)]
	for i in heroes.size():
		var h: Hero = heroes[i]
		var at: Vector2i = sim.find_free_tile_near(t + spots[i])
		h.move.place(at)
		h.move.ground_h = sim.grid.height_at(at)
		for id in ["F07", "F12", "F14", "F16", "F18"]:
			TreeRules.master(h, ContentDB.abilities[StringName(id)])
		Mastery.add_permanent(h, "Fire", 600)
	var target := Vector2(t) + DIR.normalized() * 3.0
	dummy.move.place(target)
	dummy.move.pos = target
	var plans := [["F16", "F16"], ["F12"], ["F14"], ["F18", "F07"]]
	var aims := [[target, target + Vector2(1.5, 0.5)], [target], [target], [target, target]]
	var k := [0, 0, 0, 0]
	await _frames(10)
	var ms_idle := await _frame_ms(30)
	FireEffects.windows_peak = 0
	FireEffects.dropped = 0
	var times: Array = []
	var cpu: Array = []
	var gpu: Array = []
	var per_pass := {}
	view.fire.sim.measure(true)
	var t_end := Time.get_ticks_msec() + int(seconds * 1000.0)
	var next_cast := 0
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < t_end:
		if Time.get_ticks_msec() >= next_cast:
			next_cast = Time.get_ticks_msec() + 250
			for i in heroes.size():
				var h: Hero = heroes[i]
				h.mana = 9999.0
				if not h.casting.is_empty():
					continue
				var plan: Array = plans[i]
				var id: String = plan[k[i] % plan.size()]
				var aim: Vector2 = aims[i][k[i] % plan.size()]
				if h.cooldowns.ability_remaining(StringName(id), sim.now) > 0.0:
					continue # each casts as soon as its ability is ready (real cooldowns)
				world.submit(h.id, {"type": "cast", "ability": StringName(id), "target": dummy.id if id == "F12" else -1, "aim": aim})
				k[i] += 1
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		cpu.append(FireEffects.cpu_us / 1000.0)
		gpu.append(view.fire.sim.measured_ms())
		for pm in view.fire.sim.measured_passes():
			per_pass[pm[0]] = float(per_pass.get(pm[0], 0.0)) + float(pm[1])
		last = now
	times.sort()
	var avg := 0.0
	for x in times:
		avg += x
	avg /= maxf(1.0, times.size())
	var cavg := 0.0
	for x in cpu:
		cavg += x
	cavg /= maxf(1.0, cpu.size())
	var pass_cpu := 0.0
	var pass_gpu := 0.0
	for v in gpu:
		pass_cpu += v.x
		pass_gpu += v.y
	pass_cpu /= maxf(1.0, gpu.size())
	pass_gpu /= maxf(1.0, gpu.size())
	print("STRESS fire passes: %.2f ms GPU, %.2f ms CPU (render submission) a frame, as Godot measures them" % [pass_gpu, pass_cpu])
	# The passes that cost the most, by group (the 16 pressure passes as one "a_j*" line).
	var groups := {}
	for n in per_pass:
		var g: String = n
		for pre in ["a_j", "e"]:
			if n.begins_with(pre) and n.substr(pre.length()).is_valid_int():
				g = pre + "*"
		groups[g] = float(groups.get(g, 0.0)) + float(per_pass[n]) / maxf(1.0, gpu.size())
	var ranked := groups.keys()
	ranked.sort_custom(func(a, b): return groups[a] > groups[b])
	var top := []
	for g in ranked.slice(0, 10):
		top.append("%s %.2f" % [g, groups[g]])
	print("STRESS slowest fire passes (GPU ms a frame): " + ", ".join(top))
	print("STRESS fire quality: %s (%s; adapter %s)" % ["Low" if FireSim.low_quality() else "High",
			FireSim.Quality.keys()[FireSim.quality], RenderingServer.get_video_adapter_name()])
	print("STRESS no fire: %.2f ms a frame" % ms_idle)
	print("STRESS 4 heroes, 2 Infernos: %.2f ms average, %.2f ms 95th percentile, %.2f ms worst (%d frames)" % [avg,
			times[int(times.size() * 0.95)], times[times.size() - 1], times.size()])
	print("STRESS fire CPU (GDScript side): %.2f ms average a frame; windows in use at most %d of %d; looks skipped %d" % [cavg,
			FireEffects.windows_peak, FireSim.SLOTS, FireEffects.dropped])
	await _shot("stress", Vector2(t))


## FIRE_ABILITY=walk_breath: Breath of Fire (F14) held for real while the hero walks 2 s one
## way, then turns round and walks back; FIRE_ABILITY=far_fireball: Fireball (F07) at a
## point at its full range. Full-screen shots every 0.25 s (2026-12-04: windows follow
## what they draw; the breath must always come from the hero and never be cut off).
func _follow_bench(sim: WorldSim, t: Vector2i) -> void:
	Mastery.add_permanent(hero, "Fire", 500)
	hero.mana = 9999.0
	dummy.move.place(Vector2i(1, 1))
	dummy.move.pos = Vector2(1, 1)
	# open ground 5 tiles all round, so the hero can walk
	var best := t
	for y in range(6, sim.grid.depth - 6):
		for x in range(6, sim.grid.width - 6):
			var c := Vector2i(x, y)
			var ok := true
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var q := c + Vector2i(dx, dy)
					if not sim.grid.is_walkable(q) or sim.grid.blocks_sight(q) or sim.grid.height_at(q) != sim.grid.height_at(c) or sim.is_occupied(q):
						ok = false
						break
				if not ok:
					break
			if ok:
				best = c
				break
		if best != t:
			break
	print("follow bench: hero at ", best, " (was ", t, ")")
	t = best
	hero.move.place(t)
	hero.move.ground_h = sim.grid.height_at(t)
	view.camera.step_zoom(-1)
	await _frames(5)
	if ability == &"whip_drag":
		await _whip_drag(t)
		return
	var id := "fireball" if ability == &"far_fireball" else "breath"
	var t0 := world.zone_of(hero.id).now
	if ability == &"far_fireball":
		TreeRules.master(hero, ContentDB.abilities[&"F07"])
		world.submit(hero.id, {"type": "cast", "ability": &"F07", "target": -1, "aim": Vector2(t) + Vector2(1, -1).normalized() * 7.0})
	else:
		TreeRules.master(hero, ContentDB.abilities[&"F14"])
		world.submit(hero.id, {"type": "cast", "ability": &"F14", "target": -1, "aim": Vector2(t) + Vector2(4, 0), "steered": true})
	var k := 0
	var seq := 0
	while world.zone_of(hero.id).now < t0 + 4.8:
		var el := world.zone_of(hero.id).now - t0
		if id == "breath":
			var back := el > 2.4
			var dir := Vector2i(1, -1) if back else Vector2i(-1, 1) # screen: down-left, then up-right
			var aim := hero.move.pos + (Vector2(-4, 0) if back else Vector2(4, 0))
			seq += 1
			world.submit(hero.id, {"type": "move", "dir": dir, "face": 0.0, "seq": seq})
			world.submit(hero.id, {"type": "channel_aim", "aim": aim})
		if el >= 0.25 * k:
			print("  %.2f s hero %s, fire windows at %s" % [el, hero.move.pos, view.fire.effects.map(func(x): return x.origin)])
			await _frames(1)
			get_viewport().get_texture().get_image().save_png(out_dir + "follow_%s_%02d.png" % [id, k])
			k += 1
		await _frames(1)
	print("follow bench %s: %d shots" % [id, k])


## FIRE_ABILITY=wheel_reach: Flame Wheel let go at 30%, 65% and full size (Fire Mastery
## 0 and 1000): how far its flames reach from the hero, in tiles, against the damage
## circle's radius, every 0.1 s until they are gone; shots at 0.15, 0.3 and 0.5 s.
func _wheel_bench(sim: WorldSim, t: Vector2i) -> void:
	dummy.move.place(Vector2(t) + Vector2(6, -6))
	var ab: AbilityDef = ContentDB.abilities[&"F10"]
	for m in [0.0, 1000.0]:
		for size in [0.3, 0.65, 1.0]:
			var ev := {"type": "cast", "fire": true, "ability": &"F10", "source": hero.id, "from": Vector2(t),
					"to": Vector2(t) + Vector2(1, -1), "h": float(sim.grid.height_at(t)), "mastery": m, "size": size}
			var e := view.fire.start_from_event(ev, ContentDB.abilities, sim.grid)
			var want: float = ab.hitbox.radius * float(size)
			var line := "F10 m%d size %.2f (damage radius %.2f tiles):" % [int(m), size, want]
			var last := -1
			var gone := -1.0
			while view.fire.effects.has(e) and e.ct < 300:
				await _frames(1)
				if e.ct / 6 == last:
					continue
				last = e.ct / 6
				var img := view.fire.sim.read("fa")
				var o := Vector2i((e.slot % FireSim.COLS) * FireSim.SW, (e.slot / FireSim.COLS) * FireSim.SW)
				var ds := []
				for y in FireSim.SW:
					for x in FireSim.SW:
						if img.get_pixel(o.x + x, o.y + y).r > 0.05:
							ds.append(Vector2(x, y).distance_to(e.hero) / 16.0)
				ds.sort()
				var r: float = float(ds[int(ds.size() * 0.95)]) if ds.size() > 0 else 0.0
				line += " %.1fs:%.2f(%d)" % [e.ct / 60.0, r, ds.size()]
				if ds.is_empty() and e.ct > 10 and gone < 0.0:
					gone = e.ct / 60.0
					break
				for sec in [0.15, 0.3, 0.5]:
					if e.ct / 6 == int(sec * 10.0) and m > 0.0:
						await _shot("wheel_s%d_%d" % [int(size * 100), int(sec * 100)], Vector2(t))
			print(line, " | gone at %.1f s" % gone)
			view.fire.clear()
			await _frames(3)


## FIRE_ABILITY=whip_drag: Fire Whip cast for real at an enemy 4 tiles off (2026-12-05):
## the crack, the hold, the drag and the fire coming back; a shot every 0.05 s.
func _whip_drag(t: Vector2i) -> void:
	var sim := world.zone_of(hero.id)
	var d := EnemyDef.new()
	d.id = &"bench_foe"
	d.display_name = "Foe"
	d.collider_radius = 0.35
	d.stats = StatBlock.make({Stat.Id.HP: 100000})
	d.aggro_radius = 0
	var foe := sim.add_enemy(d, t + Vector2i(3, -3))
	foe.move.place(Vector2(t) + Vector2(1, -1).normalized() * 4.0)
	TreeRules.master(hero, ContentDB.abilities[&"F06"])
	await _frames(3)
	world.rules.game_speed = 0.2 # slowed, so the shots catch every moment
	var t0 := sim.now
	world.submit(hero.id, {"type": "cast", "ability": &"F06", "target": foe.id, "aim": foe.move.pos})
	var k := 0
	while sim.now < t0 + 0.9:
		var el := sim.now - t0
		if el >= 0.04 * k:
			print("  %.2f s foe %.2f tiles from the hero" % [el, foe.move.pos.distance_to(hero.move.pos)])
			await _frames(1)
			get_viewport().get_texture().get_image().save_png(out_dir + "whip_drag_%02d.png" % k)
			k += 1
		await _frames(1)
	print("whip drag bench: %d shots" % k)
