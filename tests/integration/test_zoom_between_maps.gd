extends GutTest
## PT-13 (2026-12-09): the camera's zoom carries over from one map to the next.

const SETTINGS := "user://test_zoom_maps_settings.cfg"

var game: Game


func before_each() -> void:
	game = Game.new()
	game.settings_path = SETTINGS
	add_child(game)
	game.start_solo(CharacterData.new_character("Zoom", ContentDB.heroes[&"adventurer"]))
	await wait_process_frames(2)


func after_each() -> void:
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func test_the_zoom_carries_over_to_the_next_map() -> void:
	var view: WorldView = game.get_node("WorldView")
	view.camera.stretch_override = 1.0 # headless windows are tiny
	view.camera.set_art_scale(2)
	var start := view.camera.art_scale
	view.camera.step_zoom(1)
	var zoomed := view.camera.art_scale
	assert_ne(zoomed, start, "zoomed in")
	var hero: Hero = game.session.local_hero()
	var here: StringName = game.session.world.zone_of(hero.id).zone.id
	var there: StringName = &"crossing" if here != &"crossing" else &"town"
	game.session.world.move_hero(hero.id, there, ContentDB.zones[there].hero_spawns[0])
	for i in 60:
		await wait_process_frames(1)
		var v: WorldView = game.get_node_or_null("WorldView")
		if v != null and v != view and v.is_built_for(game.session.grid()):
			break
	var new_view: WorldView = game.get_node("WorldView")
	assert_ne(new_view, view, "a new map")
	assert_eq(new_view.camera.art_scale, zoomed, "same zoom")
