extends Node
## The 8 Dec 2026 playtest's interface fixes (PT-9 to PT-52) at 1080p:
##   SHOTS_DIR=<dir> godot --path . res://tests/visual/pt_ui_shots.tscn

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var game: Game


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	TileArt.freeze_water = true
	WorldView.freeze_pulses = true
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	get_viewport().get_texture().get_image().save_png(out_dir + name + ".png")
	print("shot ", name)


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://pt_ui_shots_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_path))
	add_child(game)
	game.start_solo(TestCharacters.make(&"water", ContentDB))
	await _frames(10)
	var hud: Hud = game.get_node("Hud")
	var hero: Hero = game.session.local_hero()
	# PT-9: the quest tracker above the ability wheel.
	var n := 0
	for id in ContentDB.quests:
		if n < 3 and QuestLog.accept(hero, ContentDB.quests[id]).size() >= 0:
			n += 1
	await _shot("pt9_tracker_above_wheel")
	# PT-11: Hilda's shop beside the book.
	var hilda: Npc = null
	for npc in game.session.zone_sim().npcs():
		if npc.def.id == &"hilda":
			hilda = npc
	hero.move.place(hilda.tile() + Vector2i(0, 1))
	hud.vendor_window.open(hilda)
	hud.inventory_window.visible = true
	await _shot("pt11_shop_beside_book")
	hud.vendor_window.close()
	hud.close_menus()
	hud.dialogue.visible = false
	# PT-44: the pickup prompt over the drop in reach, with the keyboard then a controller.
	hero.move.place(hilda.tile() + Vector2i(2, 4))
	var sim: WorldSim = game.session.zone_sim()
	sim.drops.add(hero.id, ContentDB.items[&"minor_health_potion"], 2, hero.move.pos + Vector2(0.6, 0.3),
			sim.now + 120.0, &"wolf")
	sim.drops.add(hero.id, ContentDB.items[&"iron_helm"], 1, hero.move.pos + Vector2(4, 0),
			sim.now + 120.0, &"wolf")
	await _frames(20)
	await _shot("pt44_pickup_prompt_keyboard")
	InputDevice.set_kind(InputDevice.Kind.GAMEPAD)
	await _shot("pt44_pickup_prompt_controller")
	InputDevice.set_kind(InputDevice.Kind.KEYBOARD)
	for d in sim.drops.for_owner(hero.id):
		sim.drops.remove(d.id)
	# PT-45: the aim's outline for each hitbox shape (as PlayerInput._update_aim sets
	# it), a held ability's red one, and one out of range.
	var point := hero.move.pos + Vector2(3.5, 1.0)
	for shape in [HitboxDef.Shape.RECT, HitboxDef.Shape.PROJECTILE, HitboxDef.Shape.CIRCLE,
			HitboxDef.Shape.CONE, HitboxDef.Shape.LOB]:
		var ability := _ability_with(shape)
		if ability == null:
			continue
		var p := AimPreview.preview(game.session.grid(), game.session.rules(), game.session.actors(), hero,
				ability, point, null, game.session.now())
		game.client.aim = {"ability": ability, "tiles": p.tiles, "point": point, "valid": true,
				"outline": p.get("outline", PackedVector2Array())}
		await _shot("pt45_aim_%s" % HitboxDef.Shape.keys()[shape].to_lower())
		if shape == HitboxDef.Shape.RECT:
			game.client.aim.color = PlayerInput.HOLD_AIM_COLOR
			await _shot("pt45_aim_rect_held")
			game.client.aim.erase("color")
			game.client.aim.valid = false
			await _shot("pt45_aim_rect_out_of_range")
	# A Fire ground ability (its outline follows the tiles that will burn).
	var fire: AbilityDef = ContentDB.abilities.get(FireEffects.GROUND_LOOKS.keys()[0])
	if fire != null:
		var fp := AimPreview.preview(game.session.grid(), game.session.rules(), game.session.actors(), hero,
				fire, point, null, game.session.now())
		game.client.aim = {"ability": fire, "tiles": fp.tiles, "point": point, "valid": true,
				"outline": fp.get("outline", PackedVector2Array())}

		await _shot("pt45_aim_fire_ground")
	game.client.aim = {}
	# PT-12 and PT-52: the console's help scrolls; Tab lists the zones for goto.
	hud.console.open()
	hud.console._submit("help")
	await _frames(6)
	hud.console.input.text = "goto "
	hud.console.input.caret_column = 5
	hud.console.complete()
	hud.console.input.text = "goto d"
	hud.console.input.caret_column = 6
	hud.console.complete()
	await _shot("pt52_console_tab")
	hud.console.close()
	get_tree().quit()


## Any ability (not passive) whose hitbox has this shape, ids in order.
func _ability_with(shape: int) -> AbilityDef:
	var ids := ContentDB.abilities.keys()
	ids.sort()
	for id in ids:
		var a: AbilityDef = ContentDB.abilities[id]
		if a.hitbox != null and a.hitbox.shape == shape and not a.passive and a.tree != "Fire":
			return a
	return null
