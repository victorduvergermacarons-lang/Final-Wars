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
	game.start_solo(TestCharacters.make(&"earth", ContentDB))
	world = game.session.world
	hero = world.heroes()[0]
	# Open ground: the Wilds' clearing (empty; the town is crowded with people and stalls).
	world.submit(hero.id, {"type": "debug", "line": "goto " + OS.get_environment("EARTH_ZONE") if OS.get_environment("EARTH_ZONE") != "" else "goto deepcut"})
	await _frames(20)
	view = game.get_node("WorldView")
	view.bare = OS.get_environment("EARTH_LABELS") != "1"
	# No mouse here: the player input would turn the hero toward it.
	var pin := game.get_node_or_null("PlayerInput")
	if pin != null:
		pin.process_mode = Node.PROCESS_MODE_DISABLED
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
	var real := TABLE.has(String(ability)) and OS.get_environment("EARTH_REAL") != "0"
	for m in _env_list("EARTH_MASTERY", [0, 180, 1000]):
		view.earth.kinds.clear()
		view.earth.sim = EarthSim.new(sim.grid)
		view.earth.stone = StoneSkin.new(view.earth.sim)
		if real:
			await _real(String(ability), int(m), frames)
			continue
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
				_debug(f)
			print("earth bench: shot %s m%d f%d" % [ability, m, f])
	print("Earth bench done. Screenshots in ", out_dir)
	get_tree().quit()


## Abilities cast for real through the host (the hero's animation, the host's
## terrain and events, the looks they start), with the earth bench's dummies (tiles
## ahead, to the right): "hold" frames before the release, "pre" casts before frame 0.
## The world is stepped by hand, a tick every 3 frames (20 a second).
const TABLE := {
	"E25": {"dummies": [[1.1, 0]], "aim": [1.1, 0]},
	"E25slide": {"ability": "E25", "dummies": [[4, 0]], "aim": [1, 0], "pre": {"ability": "E03", "aim": [1, 0], "frames": 90}},
	"E01": {"dummies": [[5, 0]], "aim": [5, 0], "hold": 42},
	"E04": {"dummies": [[1, 0], [0, 1], [2, -1], [3, 1]], "aim": [1, 0]},
	"E03": {"dummies": [], "aim": [1, 0], "hold": 72},
	"E27": {"dummies": [[1, 0]], "aim": [1, 0], "hits": [50, 95, 140]},
	"E11": {"dummies": [[2, 0], [4, 0.6], [1.4, -2]], "aim": [3, 0], "hold": 60},
	"E26": {"dummies": [[4.2, 0.5], [3, -1]], "aim": [4, 0], "hold": 20},
	"E06": {"dummies": [[2, 0]], "aim": [2, 0]},
	"E20": {"dummies": [[2, 0], [3, 1], [1, -1], [4.5, -0.5]], "aim": [2, 0]},
}
var _dummies: Array = []


func _tick() -> void:
	var events := world.step()
	var mine := events.filter(func(e): return e.get("zone", sim.key) == sim.key)
	if OS.get_environment("EARTH_DEBUG") == "1":
		for e in mine:
			if e.get("type", "") in ["cast", "damage", "error", "refused", "pushed", "terrain", "pillar_slide", "whiff"]:
				print("debug event ", e)
	if not mine.is_empty():
		game.session.events_received.emit(mine)


func _real(name: String, m: int, frames: Array) -> void:
	var row: Dictionary = TABLE[name]
	var ab := StringName(row.get("ability", name))
	for d in _dummies:
		sim.remove_enemy(d.id)
	_dummies.clear()
	# The last run's pillars and walls come down (they last 15 s).
	for change in sim._terrain:
		change.until = sim.now
	world.rules.timing_bars_enabled = false # ultimates go off at once here
	world.rules.game_speed = 0.0
	world.submit(hero.id, {"type": "debug", "line": "mastery earth %d" % m})
	world.submit(hero.id, {"type": "debug", "line": "heal"})
	hero.move.place(spot)
	hero.facing_angle = DIR.angle()
	for i in 4:
		_tick()
	for dd in row.dummies:
		var at := Vector2(spot) + DIR * float(dd[0]) + Vector2(-DIR.y, DIR.x) * float(dd[1])
		var e := sim.add_enemy(ContentDB.enemies[&"training_dummy"], Vector2i(at.round()))
		e.move.pos = at
		_dummies.append(e)
	hero.move.place(spot)
	hero.facing_angle = DIR.angle()
	var aim := Vector2(spot) + DIR * float(row.aim[0]) + Vector2(-DIR.y, DIR.x) * float(row.aim[1])
	var hold := int(OS.get_environment("EARTH_HOLD")) if OS.get_environment("EARTH_HOLD") != "" else int(row.get("hold", 0))
	var pre: Dictionary = row.get("pre", {})
	var f := -int(pre.get("frames", 0))
	if not pre.is_empty():
		var pa := Vector2(spot) + DIR * float(pre.aim[0])
		world.submit(hero.id, {"type": "cast", "ability": StringName(pre.ability), "target": -1, "aim": pa})
	if row.has("buff"):
		# Unbreakable is an ultimate with a timing bar: its buff and cast event by hand.
		hero.buffs.apply(ContentDB.buffs[StringName(row.buff)], world.now, 0.0, -1, {"duration": 3.0})
		view.earth.on_event({"type": "cast", "earth": world.zone_of(hero.id).earth_look(hero, ContentDB.abilities[ab], null)})
	for want in frames:
		while f < int(want):
			if f == 0 and not row.has("buff"):
				if hold > 0:
					world.submit(hero.id, {"type": "hold", "ability": ab, "on": true})
				else:
					world.submit(hero.id, _cast(ab, aim, 0.0))
			if hold > 0 and f == hold:
				world.submit(hero.id, _cast(ab, aim, float(hold) / 60.0))
			if row.has("hits") and f in row.hits:
				view.earth.on_event({"type": "damage", "target": hero.id, "source": _dummies[0].id, "amount": 0.0})
			if posmod(f, 3) == 0:
				_tick()
			view.earth.advance(1.0 / 60.0, game.session.actors(), spot)
			f += 1
		await _frames(2)
		_shot("earth_%s_m%d_f%03d" % [name, m, f])
		if OS.get_environment("EARTH_DEBUG") == "1":
			_debug(f)
		print("earth bench: shot %s m%d f%d" % [name, m, f])
	# Let everything settle before the next Mastery (pillars down, cooldowns over).
	for i in 400:
		if posmod(i, 3) == 0:
			_tick()
		view.earth.advance(1.0 / 60.0, game.session.actors(), spot)
	hero.buffs.clear()


## A cast intent; `held`: seconds the button was held (Raise Pillar's charge).
func _cast(ab: StringName, aim: Vector2, held: float) -> Dictionary:
	var size := float(OS.get_environment("EARTH_SIZE")) if OS.get_environment("EARTH_SIZE") != "" else 1.0
	return {"type": "cast", "ability": ab, "target": -1, "aim": aim, "charge": held, "size": size}


func _debug(f: int) -> void:
	var es: EarthSim = view.earth.sim
	var n := 0
	for c in es.crack_sets:
		n += c.alive_stamps(es.frame).size()
	var art: CreatureArtDef = ContentDB.heroes[&"adventurer"].art
	var pk := CreatureAnimator.new().pick_hero(hero, art, game.session.render_time())
	for d in _dummies:
		print("debug dummy at ", d.move.pos)
	print("debug hero: at %s angle %.2f pick %s act %s buffs %s stone %s" % [hero.move.pos, hero.facing_angle, pk, hero.anim.act, hero.buffs.ids(), view.earth.stone.heroes.values().map(func(h): return [h.bands.size(), h.get("slot"), h.want, h.get("tex")])])
	print("debug f%d: heave %s, shocks %d, stamps %d, crack tiles %d, items %d, pieces %d, kinds %d" % [f, str(es.heave),
			es.shocks.size(), n, view.earth.cracks_view.tiles.size(), view.earth.items().size(), es.pieces.size(),
			view.earth.kinds.size()])
	view.earth.cracks_view.texture().get_image().save_png(out_dir + "debug_cracks_f%03d.png" % f)
	view.earth.atlas.texture().get_image().save_png(out_dir + "debug_atlas_f%03d.png" % f)
	for o in es.pieces:
		print("debug piece r %.1f k %.2f z %.1f sc %.2f" % [o.r, o.k, o.z, EarthSim.scale_of(o)])


## The hero at the centre; a window 200 × 138 art px like the bench's canvas, a
## little ahead of the hero as the bench frames it.
func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var scale := roundi(view.camera.zoom.x * PixelCamera.ART_SCALE * view.camera.stretch())
	var c := Vector2i(img.get_size() / 2) + Vector2i(58, 12) * scale
	var w := Vector2i(200, 138) * scale
	var r := Rect2i(c - w / 2, w).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png(out_dir + name + ".png")
