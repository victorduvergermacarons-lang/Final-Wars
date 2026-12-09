extends Node
## Renders the Act I zones to PNGs for a visual check (needs a display or xvfb):
##   SHOTS_DIR=/tmp/shots godot --path . res://tests/visual/zone_shots.tscn
## For each zone: an overview from the middle, zoomed out, then close-ups.
## GATE_SHOTS=1: instead, a close-up of each gate the world grid moved (2026-12-09),
## named gate_<zone>_<which>.

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var game: Game

## Zone -> tiles to look at (the first one is the overview).
const VIEWS := {
	&"town": [Vector2i(16, 16), Vector2i(14, 12), Vector2i(5, 24), Vector2i(24, 18)],
	&"crossing": [Vector2i(20, 20), Vector2i(10, 10), Vector2i(17, 22), Vector2i(31, 31), Vector2i(8, 27)],
	&"deepcut_road": [Vector2i(30, 21), Vector2i(8, 10), Vector2i(30, 8), Vector2i(50, 10), Vector2i(13, 19), Vector2i(30, 30)],
	&"deepcut": [Vector2i(32, 30), Vector2i(34, 13), Vector2i(12, 13), Vector2i(26, 11), Vector2i(50, 14), Vector2i(30, 47), Vector2i(4, 30)],
	&"windsteppe": [Vector2i(28, 22), Vector2i(16, 21), Vector2i(30, 17), Vector2i(38, 34)],
	&"greenfields": [Vector2i(15, 15), Vector2i(8, 4)],
	&"blackwater_run": [Vector2i(35, 6), Vector2i(44, 24), Vector2i(66, 9)],
	&"lunhaven": [Vector2i(31, 30), Vector2i(12, 12), Vector2i(31, 6), Vector2i(30, 31), Vector2i(31, 29)],
	&"river_lowlands": [Vector2i(38, 28), Vector2i(74, 21)],
	&"weaverfall": [Vector2i(23, 20), Vector2i(7, 23), Vector2i(41, 6)],
	&"canopy_walk": [Vector2i(31, 24)],
	&"moonwave_estuary": [Vector2i(44, 30)],
	&"moonwater_lagoon": [Vector2i(32, 32)],
	&"ark_landing": [Vector2i(15, 15)],
	&"glowfen_ponds": [Vector2i(24, 24)],
	&"cleared_lands": [Vector2i(30, 28)],
	&"drowned_dig": [Vector2i(32, 22), Vector2i(48, 20)],
	&"moon_tide": [Vector2i(32, 20)],
	&"silent_shaft": [Vector2i(33, 15), Vector2i(12, 14), Vector2i(36, 12), Vector2i(38, 23), Vector2i(55, 15), Vector2i(35, 34), Vector2i(53, 40)],
}


## The gates the world grid (2026-12-09) added, moved or closed: zone -> {which: tile}.
const GATES := {
	&"town": {"ne_to_windsteppe": Vector2i(15, 2)},
	&"windsteppe": {"sw_from_millbrook": Vector2i(42, 40), "old_east_road": Vector2i(50, 21)},
	&"crossing": {"nw_to_ark": Vector2i(2, 19)},
	&"deepcut": {"nw_river_exit": Vector2i(3, 30)},
	&"blackwater_run": {"se_old_deepcut_road": Vector2i(68, 9)},
	&"ark_landing": {"se_to_crossing": Vector2i(29, 7), "nw_to_lunhaven": Vector2i(2, 19), "sw_to_cleared": Vector2i(19, 24), "ne_old_gate": Vector2i(15, 2)},
	&"cleared_lands": {"ne_from_ark": Vector2i(19, 3), "nw_old_gate": Vector2i(2, 31), "sw_old_gate": Vector2i(36, 60)},
	&"lunhaven": {"sw_boardwalk": Vector2i(31, 60)},
	&"weaverfall": {"ne_new_cut": Vector2i(5, 9), "ne_old_cut": Vector2i(41, 9), "se_to_lunhaven": Vector2i(45, 25)},
	&"moonwave_estuary": {"sw_to_lagoon": Vector2i(44, 53)},
}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	TileArt.freeze_water = true
	WorldView.freeze_pulses = true
	get_window().size = Vector2i(1280, 720)
	_run.call_deferred()


func _view() -> WorldView:
	while true:
		var view: WorldView = game.get_node_or_null("WorldView")
		if view != null and view.is_built_for(game.session.grid()):
			return view
		await get_tree().process_frame
	return null


func _shot(name: String) -> void:
	for i in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + name + ".png")
	print("shot ", name)


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://zone_shots_settings.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Ayla", ContentDB.heroes[&"adventurer"]))
	var session: LocalSession = game.session
	var hero := session.local_hero()
	var only := OS.get_environment("SHOTS_ONLY") # e.g. "silent_shaft": just that zone
	if OS.get_environment("GATE_SHOTS") != "":
		for zone_id in GATES:
			for which in GATES[zone_id]:
				session.world.move_hero(hero.id, zone_id, GATES[zone_id][which])
				var view: WorldView = await _view()
				await get_tree().process_frame
				view.camera.follow(view.actor_screen_pos(hero), 0.0, true)
				await _shot("gate_%s_%s" % [zone_id, which])
		get_tree().quit()
		return
	for zone_id in VIEWS:
		if only != "" and not (String(zone_id) in only.split(",")):
			continue
		var spots: Array = VIEWS[zone_id]
		var key: StringName = zone_id
		if session.world.is_dungeon(zone_id): # the party's own copy
			key = session.world.dungeon_instance(ContentDB.zones[zone_id], hero.id).key
		for i in spots.size():
			session.world.move_hero(hero.id, key, spots[i])
			var view: WorldView = await _view()
			for z in 4:
				view.camera.step_zoom(-1 if i == 0 else 1)
			if i > 0:
				view.camera.step_zoom(-1)
			await get_tree().process_frame
			view.camera.follow(view.actor_screen_pos(hero), 0.0, true)
			await _shot("zone_%s_%d" % [zone_id, i])
	get_tree().quit()
