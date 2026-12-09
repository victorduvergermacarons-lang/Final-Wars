extends Node
## How big a map can be (2026-11-29): the Wilds (64 x 64; River Lowlands, 80 x 64, since the Wilds were retired) tiled 1-4 times each way,
## with a wolf per 300 walkable tiles, played solo with the whole game (view, HUD, sound).
## Per size: load (session + view), the first frames (the cached ground drawn), a steady
## frame, the sim's tick, path searches across the map, and memory.
##   xvfb-run -a godot --path . res://tools/perf/map_size_profile.tscn [-- 1,2,3,4]

func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _big(k: int) -> ZoneDef:
	var src: ZoneDef = ContentDB.zones[&"river_lowlands"]
	var z: ZoneDef = src.duplicate()
	z.id = StringName("big_%d" % k)
	z.display_name = "Big %d" % k
	for f in ["height_rows", "walk_rows", "terrain_rows", "prop_rows", "sight_rows"]:
		var rows: PackedStringArray = src.get(f)
		var out := PackedStringArray()
		for ry in k:
			for r in rows:
				out.append(r.repeat(k))
		z.set(f, out)
	z.edges = []
	z.exits = []
	z.npcs = []
	var spawns: Array[EnemySpawn] = []
	var walk := z.walk_rows
	var count := 0
	for y in range(2, walk.size() - 2, 3):
		for x in range(2, walk[y].length() - 2, 3):
			if walk[y][x] == "." and (x * 7 + y * 13) % 100 == 0:
				var s := EnemySpawn.new()
				s.enemy = ContentDB.enemies[&"wolf"]
				s.tile = Vector2i(x, y)
				spawns.append(s)
				count += 1
	z.enemy_spawns = spawns if OS.get_environment("NO_WOLVES") != "1" else ([] as Array[EnemySpawn])
	return z


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ks: Array = [1, 2, 3, 4] if args.is_empty() else Array(args[0].split(",")).map(func(x): return int(x))
	for k in ks:
		await _one(int(k))
	get_tree().quit()


func _one(k: int) -> void:
	var z := _big(k)
	ContentDB.zones[z.id] = z
	var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC)
	var t0 := Time.get_ticks_usec()
	var game := Game.new()
	game.settings_path = "user://map_size_profile.cfg"
	game.start_zone = z.id
	add_child(game)
	game.start_solo(CharacterData.new_character("Big", ContentDB.heroes[&"adventurer"]))
	await _frames(1)
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	await _frames(3)
	var first_ms := (Time.get_ticks_usec() - t0) / 1000.0
	await _frames(20)
	t0 = Time.get_ticks_usec()
	await _frames(60)
	var frame_ms := (Time.get_ticks_usec() - t0) / 1000.0 / 60.0
	var proc_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs := Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	print("[MAP]   frame detail: process %.2f ms, draw calls %d, objects %d" % [proc_ms, calls, objs])
	var world: World = game.session.world
	var sim := world.zone_of(world.heroes()[0].id)
	t0 = Time.get_ticks_usec()
	for i in 40:
		world.step()
	var tick_ms := (Time.get_ticks_usec() - t0) / 1000.0 / 40.0
	# A long path search: corner to corner.
	var w := sim.grid.width
	var d := sim.grid.depth
	t0 = Time.get_ticks_usec()
	var path := Pathfinder.find_path(sim.grid, Vector2i(3, d - 3), Vector2i(w - 4, 3), 2, {}, -1, 10000000)
	var path_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var mem := (Performance.get_monitor(Performance.MEMORY_STATIC) - mem0) / 1048576.0
	print("[MAP] %3d x %3d (%5d tiles, %3d wolves): load %6.0f ms | first frames %6.0f ms | frame %6.2f ms | sim tick %5.2f ms | corner-to-corner path %6.1f ms (%d steps) | memory +%5.1f MB"
			% [w, d, w * d, sim.enemies().size(), load_ms, first_ms, frame_ms, tick_ms, path_ms, path.size(), mem])
	game.queue_free()
	ContentDB.zones.erase(z.id)
	await _frames(5)
