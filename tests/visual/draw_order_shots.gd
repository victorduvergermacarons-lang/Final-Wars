extends Node
## Back-to-front drawing around houses and the hero (playtest 2026-12-08, items 2–5, 43):
## the hero at points between tiles around Millbrook's houses (Seer Ilyth's, Maren
## Voss's), behind a house and behind trees, each shot with the terrain cache and with a
## full redraw (do_<name>_cache.png, do_<name>_full.png).
##   SHOTS_DIR=/tmp/do xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . res://tests/visual/draw_order_shots.tscn
## SHOTS_SPOTS="name:x,y;name:x,y" overrides the spots (points in tile units, the hero's
## feet; "zone@" before the point shoots another map, e.g. "inn:crossing@20.5,14.2").
## SHOTS_FADE=0 turns the see-through circle off.

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var game: Game

const SPOTS := [
	# Seer Ilyth's house (13..15, 16..18) and the tiles by it.
	["ilyth_npc", "town", Vector2(17.0, 16.6)],
	["ilyth_front", "town", Vector2(16.0, 18.4)],
	["ilyth_corner", "town", Vector2(16.45, 19.45)],
	["ilyth_behind", "town", Vector2(13.6, 15.2)],
	["ilyth_behind_right", "town", Vector2(15.4, 15.3)],
	["ilyth_behind_left", "town", Vector2(12.3, 17.5)],
	# Maren Voss's house (18..20, 24..26), the plinth behind it.
	["maren_npc", "town", Vector2(22.0, 24.6)],
	["maren_front", "town", Vector2(19.5, 27.4)],
	["maren_behind", "town", Vector2(18.6, 23.3)],
	# Between tiles on open ground, and by raised tiles.
	["between", "town", Vector2(10.5, 20.5)],
	["between2", "town", Vector2(11.45, 21.5)],
	["ledge", "town", Vector2(11.5, 12.6)],
	["ledge2", "town", Vector2(16.4, 11.4)],
	# Behind trees.
	["tree", "town", Vector2(29.55, 10.3)],
	["tree2", "town", Vector2(30.3, 10.2)],
	["well", "town", Vector2(13.6, 9.2)],
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	TileArt.freeze_water = true
	WorldView.freeze_pulses = true
	JungleLight.off = OS.get_environment("SHOTS_LIGHT") == "0" # the Tidereach jungle light
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _view() -> WorldView:
	while true:
		var view: WorldView = game.get_node_or_null("WorldView")
		if view != null and view.is_built_for(game.session.grid()):
			return view
		await get_tree().process_frame
	return null


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _crop(name: String, w := 720, h := 540) -> void:
	await _frames(3)
	var img := get_viewport().get_texture().get_image()
	var c := img.get_size() / 2
	img.get_region(Rect2i(c - Vector2i(w / 2, h * 3 / 5), Vector2i(w, h))).save_png(out_dir + name + ".png")
	print("shot ", name)


func _spots() -> Array:
	var env := OS.get_environment("SHOTS_SPOTS")
	if env == "":
		return SPOTS
	var out := []
	for s in env.split(";"):
		var name := s.get_slice(":", 0)
		var rest := s.get_slice(":", 1)
		var zone := "town"
		if rest.contains("@"):
			zone = rest.get_slice("@", 0)
			rest = rest.get_slice("@", 1)
		out.append([name, zone, Vector2(float(rest.get_slice(",", 0)), float(rest.get_slice(",", 1)))])
	return out


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://draw_order_settings.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Bernard", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"]))
	var session: LocalSession = game.session
	var hero := session.local_hero()
	var view := await _view()
	if OS.get_environment("SHOTS_FADE") == "0":
		view.see_through.enabled = false
	if OS.get_environment("SHOTS_SEAM") != "":
		if OS.get_environment("SHOTS_SEAM_ZONE") != "": # another map than the town (e.g. a Tidereach one)
			var box := OS.get_environment("SHOTS_SEAM").split(",")
			session.world.move_hero(hero.id, StringName(OS.get_environment("SHOTS_SEAM_ZONE")),
					Vector2i(int(float(box[0])), int(float(box[1]))))
			await _frames(5)
			view = await _view()
		await _seams(view, hero)
		get_tree().quit()
		return
	for spot in _spots():
		var zone := StringName(spot[1])
		if session.zone_sim().zone.id != zone:
			session.world.submit(hero.id, {"type": "debug", "command": "goto %s" % zone})
			await _frames(20)
			view = await _view()
			if OS.get_environment("SHOTS_FADE") == "0":
				view.see_through.enabled = false
		for e in session.zone_sim().enemies(): # nothing fighting in the pictures
			session.zone_sim().remove_enemy(e.id)
		var p: Vector2 = spot[2]
		hero.move.place(p)
		hero.move.ground_h = session.zone_sim().grid.height_at(MoveState.tile_of(p))
		await _frames(20) # the see-through fades in
		view.camera.follow(view.actor_screen_pos(hero), 0.0, true)
		view.set_terrain_cache(true)
		await _crop("do_%s_cache" % spot[0])
		view.set_terrain_cache(false)
		await _crop("do_%s_full" % spot[0])
		view.set_terrain_cache(true)
	get_tree().quit()


## SHOTS_SEAM="x0,y0,x1,y1,step": the hero at every point of that box (town), each
## drawn twice with the terrain cache: the pass over the cache without the actors
## (seam_<n>_a.png) and no pass at all (seam_<n>_b.png). The two must match: any
## difference is a tile drawn again out of order around the hero.
func _seams(view: WorldView, hero: Actor) -> void:
	var session: LocalSession = game.session
	for e in session.zone_sim().enemies():
		session.zone_sim().remove_enemy(e.id)
	var v := OS.get_environment("SHOTS_SEAM").split(",")
	var step := float(v[4])
	var n := 0
	var grid: GridModel = session.zone_sim().grid
	var y := float(v[1])
	while y <= float(v[3]) + 0.001:
		var x := float(v[0])
		while x <= float(v[2]) + 0.001:
			var p := Vector2(x, y)
			var t := MoveState.tile_of(p)
			if grid.in_bounds(t) and grid.is_walkable(t):
				hero.move.place(p)
				hero.move.ground_h = grid.height_at(t)
				view.see_through.enabled = false
				await _frames(3)
				view.camera.follow(view.actor_screen_pos(hero), 0.0, true)
				WorldView.debug_hide_actors = true
				await _crop("seam_%d_a" % n, 400, 400)
				WorldView.debug_hide_actors = false
				WorldView.debug_no_overlay = true
				await _crop("seam_%d_b" % n, 400, 400)
				WorldView.debug_no_overlay = false
				print("seam ", n, " ", p)
				n += 1
			x += step
		y += step
