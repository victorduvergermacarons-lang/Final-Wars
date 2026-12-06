extends Node
## The Water bench port beside the bench (2026-12-06): the game on a copy of the bench's
## 9 x 9 map (tests/fixtures/water_bench_zone.tres: grass, the river on row 6, a 2-high
## block at (6, 2)), the hero and dummies where the bench puts them, each look stepped the
## same frames as the bench (60 a second; the host ticks every third frame). Each shot is
## cropped to the bench's 304 x 214 view and saved as <name>_f<n>_game.png;
## tools/bench/water_bench_capture.js saves the bench's, tools/bench/side_by_side.py pairs them.
##   SHOTS_DIR=/tmp/wb SHOTS_PLAN=tests/visual/water_bench_plan.json \
##     xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . res://tests/visual/water_bench_shots.tscn
## SHOTS_ONLY=name1,name2: only those shots.

const ZONE := "res://tests/fixtures/water_bench_zone.tres"
## The bench's units (u, v in its tiles; the game's tile point is u - 0.5, v - 0.5).
const UNITS := {"hero": Vector2(3.5, 4.4), "a1": Vector2(2.3, 3.1), "a2": Vector2(2.2, 5.4),
		"d1": Vector2(5.7, 4.5), "d2": Vector2(6.5, 2.5), "d3": Vector2(4.6, 7.7), "d4": Vector2(5.2, 3.0)}

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://wb/")
var plan_path := OS.get_environment("SHOTS_PLAN") if OS.get_environment("SHOTS_PLAN") != "" else "res://tests/visual/water_bench_plan.json"
var only := OS.get_environment("SHOTS_ONLY").split(",", false)
var game: Game
var world: World
var sim: WorldSim
var hero: Hero
var units := {} ## bench id -> Actor


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


static func game_pt(u: Vector2) -> Vector2:
	return u - Vector2(0.5, 0.5)


## Bench ground px -> the game's tile point.
static func bench_ground_to_game(X: float, Y: float) -> Vector2:
	return game_pt(Vector2((X + Y) / 32.0, (Y - X) / 32.0))


func view() -> WorldView:
	return game.get_node("WorldView")


func _run() -> void:
	var z: ZoneDef = load(ZONE)
	z.bake_walkability(ContentDB.tilesets[z.tileset])
	ContentDB.zones[z.id] = z
	game = Game.new()
	game.settings_path = "user://water_bench_shots.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Kanna", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"water"]))
	world = game.session.world
	hero = world.heroes()[0]
	world.rules.game_speed = 0.000001 # the harness ticks the host itself
	world.move_hero(hero.id, z.id, Vector2i(3, 4))
	await _frames(4)
	sim = world.zone_of(hero.id)
	for id in WaterAbilities.ALL_LOOKS:
		if ContentDB.abilities.has(id):
			TreeRules.master(hero, ContentDB.abilities[id])
	var dd := EnemyDef.new()
	dd.id = &"bench_dummy"
	dd.display_name = "Dummy"
	dd.immobile = true
	dd.training_dummy = true
	dd.stats = StatBlock.make({Stat.Id.HP: 1000000})
	dd.aggro_radius = 0
	units.hero = hero
	for k in ["d1", "d2", "d3", "d4"]:
		units[k] = sim.add_enemy(dd, Vector2i(game_pt(UNITS[k]).round()))
	for k in ["a1", "a2"]:
		var a := world.add_saved_hero(CharacterData.new_character("Ally " + k, ContentDB.heroes[&"adventurer"]), ContentDB)
		world.move_hero(a.id, z.id, Vector2i(game_pt(UNITS[k]).round()))
		units[k] = a
	await _frames(4)
	var plan: Array = JSON.parse_string(FileAccess.get_file_as_string(plan_path))
	for shot in plan:
		if not only.is_empty() and not only.has(shot.name):
			continue
		await _play(shot)
	print("water bench shots done")
	get_tree().quit()


func _reset() -> void:
	for k in units:
		var a: Actor = units[k]
		a.move.place(game_pt(UNITS[k]))
		a.move.ground_h = sim.grid.height_at(a.tile())
		a.buffs.clear()
		a.alive = true
		a.casting = {}
	sim.wet = WetTiles.new()
	sim.water = WaterHostRules.new()
	hero.cooldowns = Cooldowns.new()
	hero.mana = 9999
	hero.water = 200
	hero.stance_tree = "Water"
	hero.stance = 1
	hero.stance_water = WaterBending.full(1)


func _reset_view() -> void:
	var w: WaterEffects = view().water
	w.manual = true
	w.looks.clear()
	w.parts = WaterParts.new()
	w.parts.ground_z = func(gx: float, gy: float) -> float: return w.ground_z(gx, gy)
	w.blocks.clear()


func _tick() -> void:
	game.session._physics_process(world.rules.tick_seconds / world.time_scale())


func _aim_of(shot: Dictionary) -> Vector2:
	var a = shot.get("aim", "d1")
	if a is String:
		return (units[a] as Actor).move.pos
	return bench_ground_to_game(float(a[0]), float(a[1]))


func _play(shot: Dictionary) -> void:
	_reset()
	var m := float(shot.get("m", 0.0))
	Mastery.add_permanent(hero, "Water", m - Mastery.total(hero, "Water", sim.now))
	hero.passive = &"W21" if shot.get("scheme", "") == "moon" else (&"W34" if shot.get("scheme", "") == "blood" else &"")
	if int(shot.get("stance", 1)) == 2:
		hero.stance = 2
		hero.stance_water = WaterBending.full(2)
	for k in shot.get("down", []):
		var q: Actor = units[k]
		q.hp = 0.0
		q.alive = false
	var aim := _aim_of(shot)
	hero.facing_angle = (aim - hero.move.pos).angle()
	await _frames(2)
	_reset_view()
	match String(shot.get("game", "cast")):
		"wet_tiles":
			for t in shot.get("tiles", []):
				sim.wet.wet_tile(sim.grid, sim.zone, Vector2i(int(t[0]), int(t[1])), sim.now + WaterLook.v(&"WETT", "dur"))
		"freeze":
			var q: Actor = units[shot.get("aim", "d1")]
			sim.water.freeze_unit(sim, hero, q, false)
		"cast":
			var ab := StringName(shot.ab)
			# Ultimates go off on the press, as in the bench (their timing bar off).
			world.rules.timing_bars_enabled = not ContentDB.abilities[ab].ultimate
			var target: Actor = units.get(shot.get("aim", "")) if shot.get("aim") is String else null
			world.submit(hero.id, {"type": "cast", "ability": ab, "target": target.id if target != null else -1, "aim": aim})
	_tick()
	var frames: Array = shot.frames
	var last := int(frames.max())
	var w: WaterEffects = view().water
	w.manual = true
	# One physics frame so the (rebuilt) view hands the looks its actors (manual: no stepping).
	await get_tree().physics_frame
	for k in last + 1:
		if frames.has(float(k)) or frames.has(k):
			await _shot("%s_f%d_game" % [shot.name, k])
		w._frame()
		# The stance ropes too (WorldView steps them by game time, which barely moves here).
		var v := view()
		v.ropes.hide = w.hides_rope
		v.ropes.advance(1.0 / 60.0, sim.now, sim.ctx.actors.values().filter(func(a): return a is Hero), sim.grid, sim.zone,
				func(_h): return true, world.rules.water_near_tiles)
		if k % 3 == 2:
			_tick()
		w._now = sim.now


func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var xf := get_viewport().get_canvas_transform()
	var S := PixelCamera.ART_SCALE
	var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size # the window's stretch
	var r := Rect2((xf * (Vector2(-152, -64) * S)) * k, Vector2(304, 214) * S * xf.get_scale() * k)
	var ri := Rect2i(r.position.round(), r.size.round())
	img = img.get_region(ri)
	img.resize(304, 214, Image.INTERPOLATE_NEAREST)
	img.save_png(out_dir + name + ".png")
	if OS.has_environment("WB_DUMP"):
		var gr: WaterGround = view().water.ground
		print("ground cells ", gr.cells.size(), " snap ", view().water._wet_snap)
		gr._vp.get_texture().get_image().save_png(out_dir + name + "_ground.png")
		var wv: WaterWaves = view().water.waves
		for key in ["a_col", "a_dat", "b"]:
			(wv._slots[0][key] as SubViewport).get_texture().get_image().save_png(out_dir + name + "_" + key + ".png")
	var w: WaterEffects = view().water
	print("shot ", name, " f=", w.f, " hero=", hero.move.pos)
