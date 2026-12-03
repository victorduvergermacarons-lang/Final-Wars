extends Node
## The creature tool's sheets in the game, beside the old art (needs a display or xvfb):
##   SHOTS_DIR=/tmp/shots CREATURE=wolf godot --path . res://tests/visual/creature_v2_shots.tscn
## Top row: the creature in all 8 facings (SE, S, SW, W, NW, N, NE, E) with the
## new sheets. Bottom row: the same creature with its old art (if any) in its 4
## facings, and the hero for scale. Shots: idle, walking, running, the attack
## wind-up, a hit, dying, dead.

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var creature := OS.get_environment("CREATURE") if OS.get_environment("CREATURE") != "" else "wolf"
## Old art to compare with, by creature.
const OLD_ART := {"wolf": "res://content/creatures/wolf_art.tres", "boar": "res://content/creatures/boar_art.tres"}
var game: Game


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	TileArt.freeze_water = true
	WorldView.freeze_pulses = true
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _view() -> WorldView:
	while true:
		var view: WorldView = game.get_node_or_null("WorldView")
		if view != null and view.is_built_for(game.session.grid()):
			return view
		await get_tree().process_frame
	return null


func _shot(name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "%s_%s.png" % [creature, name])
	print("shot ", name)


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://creature_v2_shots_settings.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Kael", ContentDB.heroes[&"adventurer"]))
	var session: LocalSession = game.session
	var me := session.local_hero()
	session.world.move_hero(me.id, &"windsteppe", Vector2i(30, 38))
	var view: WorldView = await _view()
	var sim := session.zone_sim()
	for e in sim.enemies():
		sim.remove_enemy(e.id)
	await get_tree().create_timer(2.5).timeout
	var def: EnemyDef = ContentDB.enemies[StringName(creature)]
	var new_ones: Array[Enemy] = []
	for i in 8:
		var e := sim.add_enemy(def, Vector2i(22 + i * 2, 32 - i * 0))
		e.face_angle(i * PI / 4.0)
		new_ones.append(e)
	var old_ones: Array[Enemy] = []
	if OLD_ART.has(creature):
		var old_def: EnemyDef = def.duplicate()
		old_def.art = load(OLD_ART[creature])
		for i in 4:
			var e := sim.add_enemy(old_def, Vector2i(24 + i * 3, 36))
			e.face(GridModel.DIRECTIONS[i])
			old_ones.append(e)
	session.rules().game_speed = 0.0001
	await get_tree().create_timer(0.1).timeout
	for i in 6:
		await get_tree().process_frame
		view.camera.follow(view.actor_screen_pos(new_ones[3]).lerp(view.actor_screen_pos(new_ones[4]), 0.5) + Vector2(0, 30), 0.0, true)
	await _shot("0_idle")
	var all := new_ones + old_ones
	for e in all:
		e.move.vel = e.facing_vector() * 1.2
	await _shot("1_walk")
	for e in all:
		e.state = Enemy.State.COMBAT
		e.move.vel = e.facing_vector() * 3.0
	await _shot("2_run")
	var t: float = session.render_time()
	var attack: AbilityDef = def.abilities[0] if not def.abilities.is_empty() else null
	for e in all:
		e.move.vel = Vector2.ZERO
		if attack != null:
			e.casting = {"ability": attack, "kind": "windup", "start": t - 0.12, "end": t + 1.0, "aim": e.move.pos + e.facing_vector(), "target": -1}
	await _shot("3_attack")
	for e in all:
		e.casting = {}
		e.state = Enemy.State.IDLE
		view._animator.note_hit(e.id, session.render_time() - 0.05)
	await _shot("4_hit")
	t = session.render_time()
	for e in all:
		e.alive = false
		e.died_at = t - 0.45
	await _shot("5_dying")
	for e in all:
		e.died_at = t - 1.6
	await _shot("6_dead")
	get_tree().quit()
