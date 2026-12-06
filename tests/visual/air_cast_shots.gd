extends Node
## Air casts in play (2026-11-30): an Air hero casts Air Palm, Gust and Air Blast at a
## dummy through the host, and the view shows the air physics' look.
##   SHOTS_DIR=<dir> godot --path . res://tests/visual/air_cast_shots.tscn

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	var game := Game.new()
	game.settings_path = "user://air_cast_shots.cfg"
	game.start_zone = &"greenfields"
	add_child(game)
	game.start_solo(CharacterData.new_character("Zephyr", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"air"]))
	var world: World = game.session.world
	var hero: Hero = world.heroes()[0]
	var sim: WorldSim = world.zone_of(hero.id)
	for en in sim.enemies():
		sim.remove_enemy(en.id)
	var t := Vector2i(12, 18)
	# AIR_COVER=1 (2026-12-01): behind high ground, so the tiles in front must cover the air.
	if OS.get_environment("AIR_COVER") == "1":
		for y in sim.grid.depth:
			for x in sim.grid.width:
				var p := Vector2i(x, y)
				if t != Vector2i(12, 18):
					break
				if sim.grid.is_walkable(p) and sim.grid.is_walkable(p + Vector2i(3, 0)) 						and sim.grid.height_at(p) == sim.grid.height_at(p + Vector2i(3, 0)) 						and sim.grid.in_bounds(p + Vector2i(2, 2)) and sim.grid.height_at(p + Vector2i(2, 2)) >= sim.grid.height_at(p) + 3:
					t = p
		print("AIR COVER spot ", t)
	hero.move.place(t)
	hero.move.ground_h = sim.grid.height_at(t)
	var dd := EnemyDef.new()
	dd.id = &"shots_dummy"
	dd.display_name = "Dummy"
	dd.immobile = true
	dd.stats = StatBlock.make({Stat.Id.HP: 100000})
	dd.aggro_radius = 0
	var foe := sim.add_enemy(dd, t + Vector2i(3, 0))
	# AIR_SPIN=1 (2026-12-06): Cyclone Spin's rings, with no water about.
	if OS.get_environment("AIR_SPIN") == "1":
		TreeRules.master(hero, ContentDB.abilities[&"A13"])
		await _frames(30)
		hero.mana = hero.current_stats(sim.now).mana
		game.session.send_intent({"type": "cast", "ability": &"A13", "target": hero.id})
		for at in [8, 16, 30]:
			await _frames(8 if at < 30 else 14)
			get_viewport().get_texture().get_image().save_png(out_dir + "spin_%03d.png" % at)
		get_tree().quit()
		return
	# AIR_FLOW=1 (2026-12-06): Airflow held, its air even on both sides of the aim.
	if OS.get_environment("AIR_FLOW") == "1":
		TreeRules.master(hero, ContentDB.abilities[&"A25"])
		await _frames(30)
		hero.mana = hero.current_stats(sim.now).mana
		game.session.send_intent({"type": "cast", "ability": &"A25", "target": -1, "aim": foe.move.pos})
		for at in [20, 40, 80]:
			await _frames(20 if at < 80 else 40)
			get_viewport().get_texture().get_image().save_png(out_dir + "flow_%03d.png" % at)
		get_tree().quit()
		return
	# AIR_LIFT=1 (2026-12-06): a boar thrown up by Updraft, a few levels up and turned a
	# quarter round (head up), against one only pushed along the ground.
	if OS.get_environment("AIR_LIFT") == "1":
		var boar := sim.add_enemy(ContentDB.enemies[&"boar"], t + Vector2i(0, -3))
		boar.def.aggro_radius = 0
		sim.remove_enemy(foe.id)
		TreeRules.master(hero, ContentDB.abilities[&"A16"])
		await _frames(30)
		get_viewport().get_texture().get_image().save_png(out_dir + "lift_00.png")
		hero.mana = hero.current_stats(sim.now).mana
		game.session.send_intent({"type": "cast", "ability": &"A16", "target": boar.id, "aim": boar.move.pos})
		for at in [10, 30, 60, 100]:
			await _frames(10 if at == 10 else (20 if at == 30 else (30 if at == 60 else 40)))
			get_viewport().get_texture().get_image().save_png(out_dir + "lift_%03d.png" % at)
		get_tree().quit()
		return
	for id in [&"A01", &"A02", &"A05"]:
		TreeRules.master(hero, ContentDB.abilities[id])
	await _frames(30)
	for id in [&"A01", &"A02", &"A05"]:
		hero.mana = hero.current_stats(sim.now).mana
		game.session.send_intent({"type": "cast", "ability": id, "target": foe.id, "aim": foe.move.pos})
		print("AIR CAST %s" % id)
		for at in [4, 10, 20]:
			await _frames(at - (0 if at == 4 else (4 if at == 10 else 10)))
			var fe: FireEffects = game.get_node("WorldView").fire
			print("  frame %d: sim %s, low %s, fronts %d, elements %d, tracers %d" % [at, fe.sim != null, FireEffects.low_graphics, fe.air.fronts.size(), fe.air.els.size(), fe.air_parts.tracers.size()])
			get_viewport().get_texture().get_image().save_png(out_dir + "cast_%s_%02d.png" % [id, at])
		await _frames(90)
	# The hero standing on the Air Scooter's ball (2026-12-01).
	TreeRules.master(hero, ContentDB.abilities[&"A09"])
	hero.mana = hero.current_stats(sim.now).mana
	game.session.send_intent({"type": "cast", "ability": &"A09", "target": hero.id})
	await _frames(20)
	get_viewport().get_texture().get_image().save_png(out_dir + "scooter_ride.png")
	get_tree().quit()
