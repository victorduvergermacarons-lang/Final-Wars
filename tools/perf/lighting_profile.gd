extends Node
## The lighting prototype's cost (2026-11-30): the lighting test map at night, three
## heroes (the local one and two more, as three players online would put on screen)
## casting Fire Punch and Fireball at training dummies, measured with lighting off,
## lighting on, and lighting with normal maps. Needs a renderer (a window; on a server
## run it under xvfb):
##   godot --path . res://tools/perf/lighting_profile.tscn
## Prints the average and 95th-percentile frame time, the GPU time Godot measures for
## the viewport, and the lighting's own CPU time a frame, for each mode.
## Online, each player's machine draws its own lighting; only two numbers (the day's
## offset and hold) travel in each snapshot, so the cost per machine is what this shows.

const FRAMES := 240
const WARMUP := 40
const MODES := [["off", false, false, true], ["lighting, no shadows", true, false, false],
	["lighting", true, false, true], ["lighting + normal maps", true, true, true]]

var game: Game
var world: World
var heroes: Array = []
var dummies: Array = []
var mode := 0
var frame := 0
var times: Array = []
var gpu: Array = []
var cpu: Array = []
var last := 0
var results := []


func _ready() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game = Game.new()
	game.settings_path = "user://lighting_profile.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Lumen", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"]))
	world = game.session.world
	var first: Hero = world.heroes()[0]
	world.zone_of(first.id).request_zone_move(first.id, &"lighting_test")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_setup.call_deferred()


func _setup() -> void:
	await get_tree().create_timer(0.5).timeout
	var first: Hero = world.heroes()[0]
	var sim := world.zone_of(first.id)
	heroes = [first]
	for n in ["Ash", "Cinder"]:
		heroes.append(world.add_saved_hero(CharacterData.new_character(n, ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"]),
				ContentDB, &"lighting_test"))
	var spots := [Vector2i(19, 13), Vector2i(21, 9), Vector2i(23, 13)]
	for i in heroes.size():
		var h: Hero = heroes[i]
		h.move.place(spots[i])
		h.move.ground_h = sim.grid.height_at(spots[i])
		for id in [&"F01", &"F07"]:
			TreeRules.master(h, ContentDB.abilities[id])
		dummies.append(sim.add_enemy(ContentDB.enemies[&"training_dummy"], spots[i] + Vector2i(1, 0)))
	world.rules.day_fixed = 0.8
	world.rules.timing_bars_enabled = false
	_start_mode()


func _start_mode() -> void:
	WorldLighting.set_cost(WorldLighting.Cost.FULL) # the lighting as built (the check compares the cheaper ones)
	WorldLighting.set_enabled(MODES[mode][1])
	WorldLighting.set_normal_maps(MODES[mode][2])
	var view := game.get_node_or_null("WorldView")
	if view != null and view.lighting != null:
		view.lighting.set_shadows(MODES[mode][3])
	frame = 0
	times.clear()
	gpu.clear()
	cpu.clear()
	last = Time.get_ticks_usec()


func _process(_d: float) -> void:
	if heroes.is_empty():
		return
	var now := Time.get_ticks_usec()
	frame += 1
	if frame % 12 == 0:
		for i in heroes.size():
			var h: Hero = heroes[i]
			h.mana = 999.0
			h.cooldowns = Cooldowns.new()
			var ab: StringName = &"F01" if (frame / 12 + i) % 3 != 0 else &"F07"
			world.submit(h.id, {"type": "cast", "ability": ab, "target": dummies[i].id,
					"aim": Vector2(dummies[i].move.pos) + Vector2(0, -3)})
	if frame > WARMUP:
		times.append((now - last) / 1000.0)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		var view := game.get_node_or_null("WorldView")
		if view != null and view.lighting != null:
			cpu.append(view.lighting.cpu_ms)
	last = now
	if frame >= WARMUP + FRAMES:
		_report()


func _report() -> void:
	times.sort()
	var avg := 0.0
	for t in times:
		avg += t
	avg /= times.size()
	var g := 0.0
	for t in gpu:
		g += t
	g /= maxf(1.0, gpu.size())
	var c := 0.0
	for t in cpu:
		c += t
	c /= maxf(1.0, cpu.size())
	var line := "LIGHTING %-24s %6.2f ms average, %6.2f ms 95th percentile, GPU %5.2f ms, lighting CPU %5.3f ms" % [
			MODES[mode][0], avg, times[int(times.size() * 0.95)], g, c]
	print(line)
	results.append(line)
	mode += 1
	if mode >= MODES.size():
		print("LIGHTING renderer: %s" % RenderingServer.get_video_adapter_name())
		get_tree().quit()
		return
	_start_mode()
