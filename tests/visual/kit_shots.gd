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
	# The Fire Tester's test stances (2026-11-30).
	game.free()
	game = Game.new()
	game.settings_path = "user://kit_shots_settings.cfg"
	add_child(game)
	game.start_solo(TestCharacters.make(&"fire", ContentDB))
	await _frames(10)
	for m in [2, 3]:
		game.client.kit_mode = m
		await _frames(4)
		await _shot("kit_3_fire_test_%d" % (m - 1))
	get_tree().quit()
