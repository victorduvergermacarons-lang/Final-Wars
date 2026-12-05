extends Node
## Kit round 2 (2026-11-29): the ultimate slot above the wheel, names under the squares,
## Earth's toughness under the hero (Stone Skin 2/3), and the title menu's focus outline.
##   SHOTS_DIR=<dir> godot --path . res://tests/visual/kit_shots.tscn

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(4)
	get_viewport().get_texture().get_image().save_png(out_dir + name + ".png")
	print("shot ", name)


func _run() -> void:
	var menu := MainMenu.new()
	menu.store = CharacterStore.new("user://kit_shots_chars")
	add_child(menu)
	await _frames(4)
	PadMenuFocus.first_focusable(menu).grab_focus()
	await _shot("kit_1_title_focus")
	menu.free()
	var game := Game.new()
	game.settings_path = "user://kit_shots_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_path))
	add_child(game)
	game.start_solo(TestCharacters.make(&"earth", ContentDB))
	await _frames(10)
	var hero: Hero = game.session.local_hero()
	var sim: WorldSim = game.session.world.zone_of(hero.id)
	for i in 2:
		hero.buffs.apply(ContentDB.buffs[&"stone_skin"], sim.now)
	await _frames(10)
	await _shot("kit_2_wheel_and_toughness")
	# Each Tester's test stance: the grid of every built ability (2026-11-30), turned on
	# in the Gameplay test tab (2026-12-05).
	ElementKits.test_stance_on = true
	for e in TestCharacters.ELEMENTS:
		game.free()
		game = Game.new()
		game.settings_path = "user://kit_shots_settings.cfg"
		add_child(game)
		game.start_solo(TestCharacters.make(e, ContentDB))
		await _frames(10)
		game.client.kit_mode = 2
		await _frames(4)
		await _shot("kit_3_test_stance_%s" % e)
		if e == &"air":
			# The hover description (2026-12-01): Tornado's, shown as its tooltip would be.
			var grid: TestAbilityGrid = game.get_node("Hud").test_grid
			var panel: Control = grid._make_custom_tooltip("A10")
			panel.position = Vector2(40, 140)
			game.get_node("Hud").add_child(panel)
			await _frames(4)
			await _shot("kit_3_test_stance_air_tooltip")
	# Fire round 3 (2026-11-30): Square's punches, the passives under the wheel.
	game.free()
	game = Game.new()
	game.settings_path = "user://kit_shots_settings.cfg"
	add_child(game)
	game.start_solo(TestCharacters.make(&"fire", ContentDB))
	await _frames(10)
	game.session.local_hero().passive = &"F22"
	for m in [0, 1]:
		game.client.kit_mode = m
		await _frames(4)
		await _shot("kit_4_fire_round3_%d" % m)
	get_tree().quit()
