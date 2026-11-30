extends Node
## Air physics bench (phase 1): the air on the game's own fire and water, laid out as
## air-ability-reference.html: you (an Air hero), an enemy firebender about 5.6 tiles off
## running Fire Stream at you, and an ally waterbender beside you holding the stance 1
## rope. Air Palm, Gust (held), Air Blast and Vortex are cast at the enemy fire and at the
## ally water, at Air Mastery 0 and 1000; screenshots at a few moments and frame times.
##   SHOTS_DIR=<dir> godot --path . res://tests/visual/air_bench.tscn
## AIR_ONLY=A01,A06 picks abilities; AIR_MASTERY=0 one mastery; AIR_REAL=1 casts through the
## game (the host's cast, its event, the view's look) instead of starting the look directly.

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var game: Game
var world: World
var sim: WorldSim
var hero: Hero
var ally: Hero
var view: WorldView
var foe: Enemy
var stream: FireEffect
var held := false
## The bench's offsets from the hero, in cells: the enemy firebender (104, 64) - (24, 104),
## the ally waterbender (22, 122) - (24, 104), the enemy fire target (50, 91) - (24, 104).
const FOE := Vector2(80, -40)
const ALLY := Vector2(-2, 18)
const E_FIRE := Vector2(26, -13)
const A_WATER := Vector2(2, 12) # beside the ally waterbender's rope (the bench's aWater)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _frame_ms(n: int) -> Vector2:
	var t0 := Time.get_ticks_usec()
	var worst := 0.0
	var last := t0
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	return Vector2((Time.get_ticks_usec() - t0) / 1000.0 / n, worst)


func _open(t: Vector2i) -> bool:
	for dy in range(-5, 4):
		for dx in range(-2, 8):
			var c := t + Vector2i(dx, dy)
			if not sim.grid.in_bounds(c) or not sim.grid.is_walkable(c) or sim.grid.height_at(c) != sim.grid.height_at(t) \
					or sim.grid.blocks_sight(c):
				return false
	return true


func _spot() -> Vector2i:
	for y in range(6, sim.grid.depth - 5):
		for x in range(3, sim.grid.width - 9):
			if _open(Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(8, 8)


func _world(cells: Vector2) -> Vector2:
	return hero.move.pos + cells / 16.0


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://air_bench.cfg"
	game.start_zone = &"greenfields"
	add_child(game)
	game.start_solo(CharacterData.new_character("Zephyr", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"air"]))
	world = game.session.world
	hero = world.heroes()[0]
	view = game.get_node("WorldView")
	sim = world.zone_of(hero.id)
	for en in sim.enemies():
		sim.remove_enemy(en.id) # nothing else in the scene (the wolf pack lives here)
	var t := _spot()
	hero.move.place(t)
	hero.move.ground_h = sim.grid.height_at(t)
	# The ally waterbender, holding the stance 1 rope.
	ally = world.add_saved_hero(CharacterData.new_character("Brook", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"water"]),
			ContentDB, sim.zone.id)
	ally.move.place(_world(ALLY))
	ally.move.pos = _world(ALLY)
	# The enemy firebender: a still enemy that never fights back.
	var dd := EnemyDef.new()
	dd.id = &"bench_firebender"
	dd.display_name = "Enemy firebender"
	dd.immobile = true
	dd.collider_radius = 0.3
	dd.stats = StatBlock.make({Stat.Id.HP: 100000})
	dd.aggro_radius = 0
	foe = sim.add_enemy(dd, MoveState.tile_of(_world(FOE)))
	foe.move.place(_world(FOE))
	foe.move.pos = _world(FOE)
	await _frames(10)
	var only := OS.get_environment("AIR_ONLY")
	var ids: Array = [&"A01", &"A02", &"A05", &"A06"] if only == "" else Array(only.split(",")).map(func(x): return StringName(x))
	var masteries := [0, 1000] if OS.get_environment("AIR_MASTERY") == "" else [int(OS.get_environment("AIR_MASTERY"))]
	_water_on()
	_stream_on()
	await _frames(90)
	var base := await _frame_ms(30)
	print("AIR BENCH: no air, a Fire Stream and a rope: %.2f ms a frame (worst %.2f)" % [base.x, base.y])
	await _shot("air_none")
	for id in ids:
		for m in masteries:
			for tgt in ["efire", "awater"]:
				_water_on()
				var to := E_FIRE if tgt == "efire" else A_WATER
				var from := AirField.cell_of(hero.move.pos)
				held = true
				if OS.get_environment("AIR_REAL") == "1":
					# Through the game: the host's cast, its event, the view's look (phase 3).
					Mastery.add_permanent(hero, "Air", float(m) - Mastery.permanent(hero, "Air"))
					hero.refresh_stats()
					var aim := _world(to)
					if id in [&"A07", &"A12", &"A16", &"A11"]:
						aim = foe.move.pos
					world.submit(hero.id, {"type": "debug", "line": "cast %s" % id, "aim": aim}) # as a player would
				else:
					AirKinds.start(view.fire.air, id, from, from + to, float(m), 1.0, func(): return held, hero.id)
				var ms := Vector2.ZERO
				var n := 0
				if OS.get_environment("AIR_DEBUG") == "1":
					for i in 12:
						await _frames(1)
						var air: AirField = view.fire.air
						var fr: Dictionary = air.fronts[0] if not air.fronts.is_empty() else {}
						print("AIR DEBUG frame %d: air frame %d, %d fronts (r %s, s %s), %d elements, %d shape points, %d windows, hero cell %s" % [i, air.frame,
								air.fronts.size(), fr.get("r", "-"), fr.get("s", "-"), air.els.size(), view.fire.air_parts.shape_points(air).size(),
								view.fire.effects.size(), AirField.cell_of(hero.move.pos)])
					n = 12
				for at in ([14, 22, 32, 50] if OS.get_environment("AIR_DEBUG") == "1" else [6, 14, 24, 45, 80]):
					var d := await _frame_ms(at - n)
					ms = Vector2(maxf(ms.x, d.x), maxf(ms.y, d.y))
					n = at
					if id == &"A02" and at >= 45:
						held = false
					await _shot("air_%s_m%d_%s_%02d" % [id, m, tgt, at])
				held = false
				print("AIR BENCH %s mastery %d at %s: %.2f ms a frame on average while it acts (worst frame %.2f); %d fronts, %d elements, %d tracers" % [
						id, m, tgt, ms.x, ms.y, view.fire.air.fronts.size(), view.fire.air.els.size(), view.fire.air_parts.tracers.size()])
				await _frames(150)
	print("AIR BENCH done. Screenshots in ", out_dir)
	get_tree().quit()


func _water_on() -> void:
	sim.set_stance(ally, "Water", 1)
	ally.stance_water = 24


## The enemy's Fire Stream at you, on for good (mastery 490, as the bench's).
func _stream_on() -> void:
	var look: FireLookDef = load("res://content/effects/fire/F12.tres")
	stream = view.fire.start(look, foe.id, foe.move.pos, float(foe.move.ground_h), hero.move.pos, 490.0)
	view.fire.set_walls(stream, sim.grid)
	stream.caster_id = -1 # no live caster: nothing ends its channel
	stream.side_fixed = -1.0 # the enemy's flame
	stream.hold_steps = 1000000
	stream.done_after = 1000000


func _shot(name: String) -> void:
	await _frames(1)
	var img := get_viewport().get_texture().get_image()
	# The hero is at the screen's centre; the enemy is ~480 px right and ~80 px up.
	var c := Vector2i(img.get_size() / 2) + Vector2i(230, -60)
	var r := Rect2i(c.x - 420, c.y - 230, 840, 400).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png(out_dir + name + ".png")
