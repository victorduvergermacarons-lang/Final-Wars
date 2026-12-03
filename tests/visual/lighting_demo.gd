extends Node
## The lighting prototype's demo video (2026-11-30): one scripted scene shown three times,
## frame for frame the same, in three render modes:
##   1. as the game looks now (no lighting, no normal maps)
##   2. with the new lighting (day and night tint, lamps and torches, shadows)
##   3. with the new lighting and normal maps
## A fixed camera at night; the hero walks along the terrace, under the archway into the
## courtyard (lit by the two torches on its walls), and uses six Fire abilities on a
## training dummy, each named on screen: Fire Punch, Fire Dart, Fireball, Fire Stream,
## Flame Wheel and Combustion Blast.
## Record it with Godot's movie writer, then make an MP4:
##   godot --path . --write-movie demo.avi --fixed-fps 30 res://tests/visual/lighting_demo.tscn
##   ffmpeg -i demo.avi -c:v libx264 -pix_fmt yuv420p -crf 18 demo.mp4

const MODES := [
	["1 / 3   As the game looks now", false, false],
	["2 / 3   New lighting (no normal maps)", true, false],
	["3 / 3   New lighting + normal maps", true, true]]
const NIGHT := 0.78
const START := Vector2i(19, 9)
## The walk: tiles to reach in turn (each a "step" intent), then the punch.
const PATH := [Vector2i(18, 10), Vector2i(18, 13), Vector2i(17, 13), Vector2i(15, 13)]
const DUMMY := Vector2i(14, 13)
## The ranged abilities are cast from a few tiles away, the ones around the hero up close.
const RANGED_AT := Vector2i(17, 14)
const CLOSE_AT := Vector2i(15, 14)
## [ability id, seconds to watch it]: from where the walk ends (beside the dummy).
const CLOSE_FIRST := [[&"F01", 2.0]]
const RANGED := [[&"F03", 1.8], [&"F07", 2.6], [&"F12", 4.6]]
const CLOSE := [[&"F10", 2.6], [&"F18", 4.0]]
const CAMERA_AT := Vector2i(16, 12)

var game: Game
var world: World
var hero: Hero
var sim: WorldSim
var dummy: Enemy
var label: Label
var ability_label: Label


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	TileArt.freeze_water = true
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Seconds of the recording (Godot's movie writer runs at a fixed 30 frames a second,
## however slowly it renders).
const FPS := 30.0


## The fixed view: held every frame (the camera otherwise eases toward its target).
func _process(_d: float) -> void:
	if game == null or world == null:
		return
	var view := game.get_node_or_null("WorldView") as WorldView
	if view != null and view.camera != null:
		view.camera.follow(Iso.to_screen(Vector2(CAMERA_AT), 3.0), 0.0, true)


func _seconds(s: float) -> void:
	await _frames(roundi(s * FPS))


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://lighting_demo.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Lumen", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"]))
	world = game.session.world
	hero = world.heroes()[0]
	for e in CLOSE_FIRST + RANGED + CLOSE:
		TreeRules.master(hero, ContentDB.abilities[e[0]])
	world.zone_of(hero.id).request_zone_move(hero.id, &"lighting_test")
	await _frames(10)
	sim = world.zone_of(hero.id)
	world.rules.timing_bars_enabled = false
	world.rules.day_fixed = NIGHT
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 10)
	label.position = Vector2(440, 24)
	layer.add_child(label)
	ability_label = Label.new()
	ability_label.add_theme_font_size_override("font_size", 30)
	ability_label.add_theme_color_override("font_color", Color(1, 0.7, 0.35))
	ability_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	ability_label.add_theme_constant_override("outline_size", 10)
	ability_label.position = Vector2(440, 76)
	layer.add_child(ability_label)
	WorldView.camera_follows = false
	# DEMO_PASS=<1-3> records only that pass (checks).
	var only := OS.get_environment("DEMO_PASS")
	var modes := pass_modes()
	for i in modes.size():
		if only == "" or only == str(i + 1):
			await _pass(modes[i])
	await _finish()


## The end of the run: the recording quits (the live check, lighting_check.gd, shows its
## results instead).
func _finish() -> void:
	get_tree().quit()


## The passes: [label, lighting, normal maps, (cost)].
func pass_modes() -> Array:
	return MODES


func _pass(m: Array) -> void:
	label.text = m[0]
	WorldLighting.set_enabled(m[1])
	WorldLighting.set_normal_maps(m[2])
	WorldLighting.set_cost(m[3] if m.size() > 3 else WorldLighting.Cost.FULL)
	hero.move.place(START)
	hero.move.ground_h = sim.grid.height_at(START)
	hero.mana = 999.0
	hero.cooldowns = Cooldowns.new()
	if dummy == null:
		dummy = sim.add_enemy(ContentDB.enemies[&"training_dummy"], DUMMY)
	ability_label.text = ""
	await _seconds(2.0)
	for t in PATH:
		await _walk(t)
	await _seconds(0.4)
	await _casts(CLOSE_FIRST)
	await _walk(RANGED_AT)
	await _casts(RANGED)
	await _walk(CLOSE_AT)
	await _casts(CLOSE)
	ability_label.text = ""
	await _seconds(1.0)


func _walk(t: Vector2i) -> void:
	world.submit(hero.id, {"type": "step", "to": t})
	for i in 150:
		await _frames(1)
		if MoveState.tile_of(hero.move.pos) == t and hero.move.vel.length() < 0.05:
			break


func _casts(list: Array) -> void:
	for e in list:
		var id: StringName = e[0]
		hero.mana = 999.0
		hero.cooldowns = Cooldowns.new()
		ability_label.text = ContentDB.abilities[id].display_name
		world.submit(hero.id, {"type": "cast", "ability": id, "target": dummy.id,
				"aim": Vector2(DUMMY)})
		if OS.get_environment("DEMO_LOG") != "":
			await _frames(2)
			print("DEMO cast %s: casting=%s, mana=%.0f" % [id, hero.casting.get("kind", ""), hero.mana])
			get_viewport().get_texture().get_image().save_png(OS.get_environment("DEMO_LOG").path_join("%s.png" % id))
		await _seconds(e[1])
