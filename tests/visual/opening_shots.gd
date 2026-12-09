extends Node
## Screenshots of the opening (a Multiplayer character): a backstory panel per
## element, the montage's shots, the ready screen and the cut into the fight.
##   SHOTS_DIR=/tmp/shots godot --path . res://tests/visual/opening_shots.tscn

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1280, 720)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + name + ".png")
	print("shot ", name)


func _run() -> void:
	for element in [&"earth", &"water", &"fire", &"air"]:
		var game := Game.new()
		game.settings_path = "user://opening_shots_settings.cfg"
		add_child(game)
		game.start_solo(CharacterData.new_character("Ayla", ContentDB.heroes[&"adventurer"], ContentDB.elements[element],
				null, &"multiplayer"))
		for i in 20:
			await get_tree().process_frame
		var screen: OpeningScreen = game.find_child("*", true, false) if false else _find(game)
		await _shot("opening_%s_1" % element)
		if element == &"fire":
			screen.next()
			screen.next()
			await _shot("opening_fire_3")
			screen.skip()
			for k in OpeningScreen.SHOTS.size():
				screen._t = k * OpeningScreen.SHOT_SECONDS + 1.5
				await _shot("opening_montage_%d" % k)
			screen.skip()
			await _shot("opening_ready")
			screen.start_fight()
			for i in 40:
				await get_tree().process_frame
			await _shot("opening_fight")
		game.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _find(n: Node) -> OpeningScreen:
	if n is OpeningScreen:
		return n
	for c in n.get_children():
		var f := _find(c)
		if f != null:
			return f
	return null
