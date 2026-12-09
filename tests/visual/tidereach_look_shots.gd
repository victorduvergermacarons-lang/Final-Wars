extends Node
## Close-ups of the Tidereach look (the jungle light, the draft's tiles), for a visual
## check beside the draft (needs a display or xvfb):
##   SHOTS_DIR=/tmp/look xvfb-run -a godot --path . res://tests/visual/tidereach_look_shots.tscn
## At 1920 x 1080 (4 screen px an art px, as the draft's own scale x 2). LOOK_LIGHT=0
## takes the same shots with the jungle light off.

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var game: Game


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	TileArt.freeze_water = true
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _view() -> WorldView:
	while true:
		var view: WorldView = game.get_node_or_null("WorldView")
		if view != null and view.is_built_for(game.session.grid()):
			return view
		await get_tree().process_frame
	return null


func _shot(name: String, frames := 30) -> void:
	for i in frames:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + name + ".png")
	print("shot ", name)


func _go(zone: StringName, tile: Vector2i, zoom := 0) -> WorldView:
	var session: LocalSession = game.session
	var hero := session.local_hero()
	session.process_mode = Node.PROCESS_MODE_INHERIT
	session.world.move_hero(hero.id, zone, tile)
	var view: WorldView = await _view()
	# The world stands still for the shot (nothing attacks the level-1 hero).
	session.process_mode = Node.PROCESS_MODE_DISABLED
	if OS.get_environment("LOOK_LIGHT") == "0":
		view.light.def = null
		view.light._image = null
		for c in view.light.get_children():
			c.queue_free()
		view.set_terrain_cache(false)
		view.set_terrain_cache(true)
	for z in absi(zoom):
		view.camera.step_zoom(signi(zoom))
	await get_tree().process_frame
	view.camera.follow(view.actor_screen_pos(hero), 0.0, true)
	return view


## A walkable tile next to the first decor of `arts` (by file name) in `zone`.
func _beside(zone: StringName, arts: Array, offset: Vector2i) -> Vector2i:
	var z: ZoneDef = ContentDB.zones[zone]
	for d in z.decor:
		if d.art != null and d.art.resource_path.get_file().get_basename() in arts:
			var p: Vector2i = d.front_tile() + offset
			if _walkable(zone, p):
				return p
	return Vector2i(-1, -1)


func _walkable(zone: StringName, p: Vector2i) -> bool:
	var z: ZoneDef = ContentDB.zones[zone]
	return p.y >= 0 and p.y < z.walk_rows.size() and p.x >= 0 and p.x < z.walk_rows[p.y].length() and z.walk_rows[p.y][p.x] == "."


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://look_shots_settings.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Ayla", ContentDB.heroes[&"adventurer"]))
	var only := OS.get_environment("SHOTS_ONLY")
	var shots := {
		# Under a big jungle tree's canopy (the hero darker, the shade round it).
		"look_canopy_shade": [&"river_lowlands", _beside(&"river_lowlands", ["JT-13-1"], Vector2i(-3, -2))],
		# In a gap of the canopy: a pool of light and its shaft.
		"look_shaft": [&"canopy_walk", Vector2i(-1, -1)],
		# Fireflies and mist round the glowing trees.
		"look_fireflies": [&"glowfen_ponds", _beside(&"glowfen_ponds", ["TR-04-2", "TR-04-1"], Vector2i(1, 1))],
		# Water: the black river and the silty white river.
		"look_black_water": [&"blackwater_run", Vector2i(35, 6)],
		"look_white_water": [&"river_lowlands", Vector2i(38, 28)],
		# Moss and undergrowth.
		"look_moss": [&"moonwater_lagoon", Vector2i(32, 32)],
		# A town: houses, no big tree over them.
		"look_houses": [&"weaverfall", Vector2i(23, 20)],
		"look_lunhaven": [&"lunhaven", Vector2i(31, 30)],
	}
	for name in shots:
		if only != "" and not (name in only.split(",")):
			continue
		var zone: StringName = shots[name][0]
		var tile: Vector2i = shots[name][1]
		if name == "look_shaft":
			var view0: WorldView = await _go(zone, Vector2i(31, 24))
			if not view0.light.gaps.is_empty():
				var g: Dictionary = view0.light.gaps[view0.light.gaps.size() / 2]
				var world: Vector2 = view0.light._origin + Vector2(g.x, g.y) * 2.0
				var t := Iso.from_screen(world, 0.0)
				tile = Vector2i(roundi(t.x), roundi(t.y))
		if tile.x < 0 or not _walkable(zone, tile):
			# Nearest walkable tile.
			var best := Vector2i(-1, -1)
			for r in 12:
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						if best.x < 0 and _walkable(zone, tile + Vector2i(dx, dy)):
							best = tile + Vector2i(dx, dy)
			tile = best
		await _go(zone, tile)
		await _shot(name)
	get_tree().quit()
