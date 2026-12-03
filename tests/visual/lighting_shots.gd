extends Node
## Screenshots of the lighting prototype (2026-11-30) on the lighting test map:
## day, dusk and night with normal maps on and off, the same view with no lighting,
## the hero behind and under the archway, the building's torches lighting the courtyard (walls stop the light),
## and a Fire Punch at night (its light and the hero's shadow).
##   SHOTS_DIR=<dir> godot --path . res://tests/visual/lighting_shots.tscn
## (on a server: under xvfb). SHOTS_ONLY=<name part> takes only matching shots.

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" \
		else ProjectSettings.globalize_path("user://shots/lighting/")
var only := OS.get_environment("SHOTS_ONLY")
var game: Game
var world: World
var hero: Hero
var sim: WorldSim
var dummy: Enemy


func _ready() -> void:
	WorldLighting.set_cost(int(OS.get_environment("SHOTS_LIGHTING_COST")) if OS.get_environment("SHOTS_LIGHTING_COST") != "" \
			else WorldLighting.Cost.FULL)
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	TileArt.freeze_water = true
	WorldView.freeze_pulses = true
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if only != "" and not name.contains(only):
		return
	await _frames(3)
	get_viewport().get_texture().get_image().save_png(out_dir + name + ".png")
	print("shot ", name)


func _place(t: Vector2i) -> void:
	hero.move.place(t)
	hero.move.ground_h = sim.grid.height_at(t)
	await _frames(4)


func _hour(t: float) -> void:
	world.rules.day_fixed = t
	await _frames(3)


func _calm(id: StringName) -> EnemyDef:
	var d: EnemyDef = ContentDB.enemies[id].duplicate()
	d.aggro_radius = 0
	return d


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://lighting_shots.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Lumen", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"]))
	world = game.session.world
	hero = world.heroes()[0]
	TreeRules.master(hero, ContentDB.abilities[&"F01"])
	world.zone_of(hero.id).request_zone_move(hero.id, &"lighting_test")
	await _frames(20)
	sim = world.zone_of(hero.id)
	world.rules.timing_bars_enabled = false
	sim.add_enemy(_calm(&"wolf"), Vector2i(21, 12))
	sim.add_enemy(_calm(&"salamander_hound"), Vector2i(20, 15))
	await _place(Vector2i(20, 13))
	# The same view at three hours, normal maps on and off, and with no lighting.
	for h in [["day", 0.25], ["dusk", 0.5], ["night", 0.8]]:
		await _hour(h[1])
		WorldLighting.set_normal_maps(true)
		await _shot("lt1_%s_normals" % h[0])
		WorldLighting.set_normal_maps(false)
		await _shot("lt1_%s_flat" % h[0])
	WorldLighting.set_normal_maps(true)
	WorldLighting.set_enabled(false)
	await _shot("lt1_no_lighting")
	WorldLighting.set_enabled(true)
	# The archway: the hero just inside the courtyard (behind it), then under it.
	await _hour(0.5)
	await _place(Vector2i(16, 13))
	await _shot("lt2_behind_archway")
	await _place(Vector2i(17, 13))
	await _shot("lt3_under_archway")
	# The building's two torches at night light the courtyard in front of their walls;
	# the walls stop the light, so the terrace behind them stays dark.
	await _hour(0.8)
	await _place(Vector2i(15, 14))
	await _shot("lt4_building_torches")
	# The plateau and its ledge at night, the Sunstone lamp up top.
	await _place(Vector2i(6, 9))
	await _shot("lt5_plateau_ledge_night")
	# Fire Punch at night: its light, and the hero's shadow away from it.
	await _place(Vector2i(26, 18))
	dummy = sim.add_enemy(ContentDB.enemies[&"training_dummy"], Vector2i(27, 18))
	await _frames(4)
	hero.mana = 999.0
	world.submit(hero.id, {"type": "cast", "ability": &"F01", "target": dummy.id})
	await _frames(2)
	await _shot("lt6_fire_punch_night")
	print("Lighting shots done: ", out_dir)
	get_tree().quit()
