extends Node
## Stone Skin screenshots (SHOTS_DIR, default user://shots/):
## - stone_grid_<anim>.png: the shader alone, 1 art px per px: rows 0 to 3 stacks,
##   columns the 8 facings (SW, SE, NW, NE, S, E, N, W), frame STONE_FRAME (idle 0,
##   run 2); tools/stone_skin_check.py compares it with the bench's look in Python.
## - stone_game_*.png: in the game: the plates flying on, 3 stacks with the glint,
##   a hit (crack, then burst, then flying on again) and the drop-off.
##   xvfb-run -a godot --path . res://tests/visual/stone_skin_shots.tscn

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var game: Game
var world: World
var hero: Hero
var view: WorldView
var sim: WorldSim


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	var art: CreatureArtDef = ContentDB.heroes[&"adventurer"].art
	for anim in ["idle", "run"]:
		await _grid(art, anim, int(OS.get_environment("STONE_FRAME")) if OS.get_environment("STONE_FRAME") != "" \
				else (0 if anim == "idle" else 2))
	await _in_game()
	print("Stone Skin shots done in ", out_dir)
	get_tree().quit()


## The shader over every facing, 0 to 3 bands, one frame of `anim`.
func _grid(art: CreatureArtDef, anim: String, frame: int) -> void:
	var w := art.frame_size.x
	var vp := SubViewport.new()
	vp.size = Vector2i(w * 8, w * 4)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var shader: Shader = load("res://view/earth/shaders/stone_skin.gdshader")
	var tex: Texture2D = art.sheets[anim]
	for n in 4:
		for d in 8:
			var node := Node2D.new()
			node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var m := ShaderMaterial.new()
			m.shader = shader
			var bt := Vector3(-1, -1, -1)
			for i in n:
				bt[i] = 1000.0
			m.set_shader_parameter("band_t", bt)
			m.set_shader_parameter("feet_x", int(art.feet.x))
			node.material = m
			var src := Rect2(frame * w, d * w, w, w)
			var dst := Rect2(d * w, n * w, w, w)
			node.draw.connect(func(): node.draw_texture_rect_region(tex, dst, src))
			vp.add_child(node)
	await RenderingServer.frame_post_draw
	await _frames(2)
	vp.get_texture().get_image().save_png(out_dir + "stone_grid_%s.png" % anim)
	# The hero's own frames beside it, for the check.
	var plain := tex.get_image()
	var raw := Image.create(w * 8, w, false, Image.FORMAT_RGBA8)
	for d in 8:
		raw.blit_rect(plain, Rect2i(frame * w, d * w, w, w), Vector2i(d * w, 0))
	raw.save_png(out_dir + "stone_raw_%s.png" % anim)
	vp.queue_free()


func _in_game() -> void:
	game = Game.new()
	game.settings_path = "user://stone_shots.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Stone", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"earth"]))
	world = game.session.world
	hero = world.heroes()[0]
	world.submit(hero.id, {"type": "debug", "line": "goto deepcut"})
	await _frames(20)
	view = game.get_node("WorldView")
	sim = world.zone_of(hero.id)
	var spot := Vector2i(9, 15)
	hero.move.place(spot)
	hero.move.ground_h = sim.grid.height_at(spot)
	hero.facing_angle = Vector2(1, 1).angle()
	await _frames(10)
	view.earth.manual = true
	var buff: BuffDef = ContentDB.buffs[&"stone_skin"]
	var f := 0
	# Three stacks, a second apart; shots while the plates fly on.
	var plan := {0: "stack", 6: "shot", 12: "shot", 60: "stack", 70: "shot", 120: "stack", 128: "shot", 200: "shot",
			230: "shot", 260: "hit", 264: "shot", 272: "shot", 276: "shot", 284: "shot", 300: "shot", 330: "drop",
			334: "shot", 344: "shot", 360: "shot", 400: "shot"}
	while f <= 400:
		var what: String = plan.get(f, "")
		match what:
			"stack":
				hero.buffs.apply(buff, world.now, 0.0, -1, {"duration": 999.0})
			"hit":
				view.earth.stone.hit(hero.id)
			"drop":
				hero.buffs.remove(buff.id)
		view.earth.advance(1.0 / 60.0, game.session.actors(), spot)
		await _frames(1)
		if what in ["shot", "stack", "hit", "drop"] and what != "stack":
			await _frames(1)
			_shot("stone_game_f%03d" % f)
		f += 1


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var scale := roundi(view.camera.zoom.x * PixelCamera.ART_SCALE * view.camera.stretch())
	var c := Vector2i(img.get_size() / 2) + Vector2i(0, -10) * scale
	var w := Vector2i(100, 70) * scale
	img.get_region(Rect2i(c - w / 2, w).intersection(Rect2i(Vector2i.ZERO, img.get_size()))).save_png(out_dir + name + ".png")
