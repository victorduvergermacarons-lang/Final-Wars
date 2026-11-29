extends SceneTree
## One-off (2026-11-29, user: Seismic Stomp only draws aggro, so a simple red area that
## blinks instead of lifting the tiles): a translucent red ellipse with a brighter rim,
## the size of its 1.6-tile circle on the ground (a tile is 32 x 16 art px), as
## assets/effects/taunt_area.png.
##   godot --headless --path . -s res://tools/once/make_taunt_area.gd


func _init() -> void:
	var rx := 1.6 * 32.0
	var ry := 1.6 * 16.0
	var w := int(rx * 2.0) + 4
	var h := int(ry * 2.0) + 4
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var c := Vector2(w, h) * 0.5
	for y in h:
		for x in w:
			var d := Vector2((x + 0.5 - c.x) / rx, (y + 0.5 - c.y) / ry).length()
			if d <= 1.0:
				var rim := d > 0.88
				img.set_pixel(x, y, Color(1.0, 0.2, 0.15, 0.85) if rim else Color(0.9, 0.1, 0.08, 0.32))
	img.save_png(ProjectSettings.globalize_path("res://assets/effects/taunt_area.png"))
	print("wrote taunt_area.png %dx%d" % [w, h])
	quit(0)
