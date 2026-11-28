extends Node
## Where a frame with no fire goes (fire-optimization, step 3): the whole game (world
## view, HUD, sound, the session's ticks) at 1920 x 1080, idle in town and in a fight
## with wolves, then the same with one part switched off at a time.
##   xvfb-run -a godot --path . res://tools/perf/frame_profile.tscn
## Prints per configuration: frame ms, script process ms, render CPU ms of the window,
## its GPU ms (where the driver reports it), draw calls and canvas items drawn.

var game: Game
var world: World
var hero: Hero


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _measure(label: String, n := 40) -> void:
	await _frames(20)
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var t0 := Time.get_ticks_usec()
	var proc := 0.0
	var phys := 0.0
	var rc := 0.0
	var rg := 0.0
	var calls := 0.0
	var items := 0.0
	for i in n:
		await get_tree().process_frame
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		rc += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		rg += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		items += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("[FRAME] %-34s frame %6.2f ms | process %5.2f | physics %5.2f | render cpu %5.2f gpu %6.2f | draw calls %5.0f | objects %5.0f"
			% [label, ms, proc / n, phys / n, rc / n, rg / n, calls / n, items / n])


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://frame_profile.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Prof", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"]))
	world = game.session.world
	hero = world.heroes()[0]
	await _frames(30)
	var view: WorldView = game.get_node("WorldView")
	var hud: Node = game.get_node_or_null("Hud")
	if hud == null:
		for c in game.get_children():
			if c is Hud:
				hud = c
	await _measure("town, idle")
	await _parts(view, hud, "town")
	# a fight: four wolves on the hero
	var sim := world.zone_of(hero.id)
	for k in 4:
		sim.add_enemy(ContentDB.enemies[&"wolf"], hero.tile() + Vector2i(2 + k % 2, 1 - k))
	hero.hp = 1000000
	await _frames(60)
	await _measure("town, 4 wolves fighting")
	await _parts(view, hud, "fight")
	get_tree().quit()


func _parts(view: WorldView, hud: Node, tag: String) -> void:
	if hud != null:
		hud.visible = false
		hud.set_process(false)
		await _measure(tag + ": no HUD")
		hud.visible = true
		hud.set_process(true)
	for c in view._chunks:
		c.visible = false
	await _measure(tag + ": cached ground hidden")
	for c in view._chunks:
		c.visible = true
	view.visible = false
	await _measure(tag + ": world view hidden")
	view.visible = true
	view.set_process(false)
	await _measure(tag + ": world view not processed")
	view.set_process(true)
	for c in game.get_children():
		if c is SoundDirector:
			c.set_process(false)
			await _measure(tag + ": no sound director")
			c.set_process(true)
