extends Node
## The hold's cooldown bar and art on the wheel (2026-12-04): golden while ready,
## grey growing while it recharges, and a held button showing the hold's art.
##   SHOTS_DIR=<dir> godot --path . res://tests/visual/hold_bar_shots.tscn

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
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir + name + ".png")
	# The wheel alone, bottom right, for a closer look.
	img.get_region(Rect2i(img.get_width() - 420, img.get_height() - 520, 420, 520)).save_png(out_dir + name + "_wheel.png")
	print("shot ", name)


func _run() -> void:
	var game := Game.new()
	game.settings_path = "user://hold_bar_shots_settings.cfg"
	add_child(game)
	game.start_solo(TestCharacters.make(&"fire", ContentDB))
	await _frames(10)
	var hero: Hero = game.session.local_hero()
	var now: float = game.session.now()
	await _shot("hold_1_ready")
	# Fireball (Triangle's hold) and Phoenix Kick (Square's hold) recharging part way.
	hero.cooldowns.trigger(ContentDB.abilities[&"F07"], now - 2.0, 0.0)
	hero.cooldowns.trigger(ContentDB.abilities[&"F15"], now - 12.0, 0.0)
	await _shot("hold_2_recharging")
	# Circle held: the square shows Inferno.
	var input: PlayerInput = game.get_node("PlayerInput")
	input.press_button(3)
	input._pressed[3].start -= 0.5
	await _shot("hold_3_holding_circle")
	get_tree().quit()
