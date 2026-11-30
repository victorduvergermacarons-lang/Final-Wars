extends SceneTree
## One-off (2026-11-29, user: the Air Scooter's ball a bit smaller): the 32x32 ball
## shrunk to 24x24 (nearest neighbour, art pixels kept whole) as air_scooter_ball_small.png.
##   godot --headless --path . -s res://tools/once/small_scooter_ball.gd


func _init() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/effects/air_scooter_ball.png"))
	img.resize(24, 24, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path("res://assets/effects/air_scooter_ball_small.png"))
	print("wrote air_scooter_ball_small.png")
	quit(0)
