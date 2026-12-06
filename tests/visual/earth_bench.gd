extends Node
## Earth bench: an Earth ability's look (EarthEffects) in the game's own world view,
## stepped frame by frame, with screenshots at chosen frames and Earth Mastery.
##   SHOTS_DIR=<dir> EARTH_ABILITY=E11 EARTH_MASTERY=0,180,1000 EARTH_FRAMES=20,40,80 \
##     xvfb-run -a godot --path . res://tests/visual/earth_bench.tscn
## EARTH_HOLD: the hold's frames before the release (held abilities), EARTH_SIZE its
## size. EARTH_STRESS=1: four earthbenders casting Seismic Blast and Earthquake at
## Mastery 1000, for the frame time.

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var game: Game
var world: World
var hero: Hero
var view: WorldView
var sim: WorldSim
var spot := Vector2i.ZERO
## The aim on screen: south-east, as the bench (grid +x).
const DIR := Vector2(1, 0)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


static func _env_list(name: String, fallback: Array) -> Array:
	var v := OS.get_environment(name)
	if v == "":
		return fallback
	var out := []
	for s in v.split(","):
		out.append(s.to_float() if "." in s else s.to_int())
	return out


func _flat_spot(reach: int) -> Vector2i:
	for y in range(reach + 3, sim.grid.depth - reach - 3):
		for x in range(reach + 3, sim.grid.width - reach - 3):
			var t := Vector2i(x, y)
			var ok := true
			for j in range(-reach, reach + 1):
				for i in range(-reach, reach + 1):
					var c := t + Vector2i(i, j)
					if not sim.grid.is_walkable(c) or sim.grid.height_at(c) != sim.grid.height_at(t) \
							or sim.grid.blocks_sight(c) or sim.is_occupied(c) or sim.zone.prop_at(c) != "":
						ok = false
			if ok:
				return t
	return Vector2i(8, 8)


func _run() -> void:
	print("earth bench: starting the game")
	game = Game.new()
	game.settings_path = "user://earth_bench.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Stone", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"earth"]))
	world = game.session.world
	hero = world.heroes()[0]
	# Open ground: the Wilds' clearing (empty; the town is crowded with people and stalls).
	world.submit(hero.id, {"type": "debug", "line": "goto " + OS.get_environment("EARTH_ZONE") if OS.get_environment("EARTH_ZONE") != "" else "goto deepcut"})
	await _frames(20)
	view = game.get_node("WorldView")
	sim = world.zone_of(hero.id)
	spot = _flat_spot(4)
	if spot == Vector2i(8, 8):
		spot = _flat_spot(3)
	hero.move.place(spot)
	hero.move.ground_h = sim.grid.height_at(spot)
	hero.facing_angle = DIR.angle()
	print("earth bench: game started at ", spot)
	await _frames(10)
	print("earth bench: first frames drawn")
	view.earth.manual = true
	var ability := StringName(OS.get_environment("EARTH_ABILITY") if OS.get_environment("EARTH_ABILITY") != "" else "bench_crush")
	var frames := _env_list("EARTH_FRAMES", [10, 30, 60, 120])
	var hold := int(OS.get_environment("EARTH_HOLD")) if OS.get_environment("EARTH_HOLD") != "" else 0
	var size := float(OS.get_environment("EARTH_SIZE")) if OS.get_environment("EARTH_SIZE") != "" else 1.0
	for m in _env_list("EARTH_MASTERY", [0, 180, 1000]):
		view.earth.kinds.clear()
		view.earth.sim = EarthSim.new(sim.grid)
		var dist := 2.0 if ability == &"bench_crush" else 3.0
		var data := {"source": hero.id, "from": Vector2(spot), "to": Vector2(spot) + DIR * dist,
				"mastery": float(m), "seed": 7, "size": size, "face": DIR.angle()}
		var k := view.earth.start(ability, data, hold > 0)
		if k == null:
			push_error("no earth look for %s" % ability)
			break
		var f := 0
		for want in frames:
			while f < int(want):
				if hold > 0 and f == hold:
					k.release(data)
				view.earth.advance(1.0 / 60.0, game.session.actors(), spot)
				f += 1
			await _frames(2)
			_shot("earth_%s_m%d_f%03d" % [ability, m, f])
			if OS.get_environment("EARTH_DEBUG") == "1":
				var es: EarthSim = view.earth.sim
				var n := 0
				for c in es.crack_sets:
					n += c.alive_stamps(es.frame).size()
				print("debug f%d: heave %s, shocks %d, stamps %d, crack tiles %d, items %d, pieces %d" % [f, str(es.heave),
						es.shocks.size(), n, view.earth.cracks_view.tiles.size(), view.earth.items().size(), es.pieces.size()])
				view.earth.cracks_view.texture().get_image().save_png(out_dir + "debug_cracks_f%03d.png" % f)
				view.earth.atlas.texture().get_image().save_png(out_dir + "debug_atlas_f%03d.png" % f)
			print("earth bench: shot %s m%d f%d" % [ability, m, f])
	print("Earth bench done. Screenshots in ", out_dir)
	get_tree().quit()


## The hero at the centre; a window 200 × 138 art px like the bench's canvas, a
## little ahead of the hero as the bench frames it.
func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var scale := roundi(view.camera.zoom.x * PixelCamera.ART_SCALE * view.camera.stretch())
	var c := Vector2i(img.get_size() / 2) + Vector2i(58, 12) * scale
	var w := Vector2i(200, 138) * scale
	var r := Rect2i(c - w / 2, w).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png(out_dir + name + ".png")
