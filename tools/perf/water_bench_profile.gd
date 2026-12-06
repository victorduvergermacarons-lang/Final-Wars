extends Node
## Frame time with four waterbenders casting the Water bench port's looks on Greenfields
## (by its river), against the same scene with nobody casting. Each hero casts the next
## ability of its list every 1.2 s (cooldowns, mana and water reset); two cast from the
## rope (Water stance), two from the hoop (Ice stance). Prints the average, the 95th
## percentile and the worst frame, and the time WaterEffects takes a frame (its CPU steps).
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . res://tools/perf/water_bench_profile.tscn

const ROPE := [&"W06", &"W20", &"W17", &"W29", &"W27", &"W11", &"W19", &"W23", &"W28"]
const HOOP := [&"W32", &"W26", &"W13", &"W09", &"W30", &"W31", &"W25"]
var EVERY := float(OS.get_environment("WP_EVERY")) if OS.has_environment("WP_EVERY") else 1.2
var FRAMES := int(OS.get_environment("WP_FRAMES")) if OS.has_environment("WP_FRAMES") else 600

var game: Game
var world: World
var sim: WorldSim
var heroes: Array[Hero] = []
var dummies: Array = []


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	game = Game.new()
	game.settings_path = "user://water_bench_profile.cfg"
	add_child(game)
	game.start_solo(CharacterData.new_character("Kanna", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"water"]))
	world = game.session.world
	world.rules.timing_bars_enabled = false
	var h0: Hero = world.heroes()[0]
	world.move_hero(h0.id, &"greenfields", Vector2i(9, 10))
	await _frames(4)
	sim = world.zone_of(h0.id)
	heroes.append(h0)
	var spots := [Vector2i(12, 10), Vector2i(9, 13), Vector2i(12, 13)]
	for i in 3:
		var h := world.add_saved_hero(CharacterData.new_character("Bender %d" % i, ContentDB.heroes[&"adventurer"], ContentDB.elements[&"water"]), ContentDB)
		world.move_hero(h.id, &"greenfields", spots[i])
		heroes.append(h)
	# Nobody else to fight (Greenfields' wolves and Grizzlehide would kill the heroes mid-run).
	for a in sim.ctx.actors.values():
		if a is Enemy:
			sim.remove_enemy(a.id)
	var dd := EnemyDef.new()
	dd.id = &"bench_dummy"
	dd.display_name = "Dummy"
	dd.immobile = true
	dd.training_dummy = true
	dd.stats = StatBlock.make({Stat.Id.HP: 1000000})
	dd.aggro_radius = 0
	for t in [Vector2i(14, 11), Vector2i(11, 15), Vector2i(15, 14), Vector2i(7, 12)]:
		dummies.append(sim.add_enemy(dd, t))
	for h in heroes:
		for id in ROPE + HOOP:
			if ContentDB.abilities.has(id):
				TreeRules.master(h, ContentDB.abilities[id])
	await _frames(30)
	var idle := await _measure(false)
	var busy := await _measure(true)
	print("WATER_PROFILE idle: %s" % _fmt(idle))
	print("WATER_PROFILE four casting: %s" % _fmt(busy))
	var w: WaterEffects = game.get_node("WorldView").water
	var keys := w.prof_by.keys()
	keys.sort_custom(func(a, b): return int(w.prof_by[a]) > int(w.prof_by[b]))
	for k in keys.slice(0, 20):
		print("WATER_PROFILE part %-16s %.1f ms in all" % [k, int(w.prof_by[k]) / 1000.0])
	get_tree().quit()


func _fmt(r: Dictionary) -> String:
	return "frame avg %.1f ms, p95 %.1f ms, worst %.1f ms; WaterEffects avg %.2f ms, p95 %.2f ms; looks up to %d" % [
			r.avg, r.p95, r.worst, r.w_avg, r.w_p95, r.looks]


func _measure(casting: bool) -> Dictionary:
	var times: Array[float] = []
	var wtimes: Array[float] = []
	var looks := 0
	var w: WaterEffects = game.get_node("WorldView").water
	var k := 0
	var last := Time.get_ticks_usec()
	var next_cast := 0.0
	for f in FRAMES:
		if casting and world.now >= next_cast:
			next_cast = world.now + EVERY / 4.0
			_cast(heroes[k % 4], k / 4)
			k += 1
		var w0 := w.prof_us
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		wtimes.append((w.prof_us - w0) / 1000.0)
		last = now
		looks = maxi(looks, w.looks.size())
	times.sort()
	wtimes.sort()
	var sum := 0.0
	for t in times:
		sum += t
	var wsum := 0.0
	for t in wtimes:
		wsum += t
	return {"avg": sum / times.size(), "p95": times[int(times.size() * 0.95)], "worst": times[-1],
			"w_avg": wsum / wtimes.size(), "w_p95": wtimes[int(wtimes.size() * 0.95)], "looks": looks}


func _cast(h: Hero, n: int) -> void:
	var ice := heroes.find(h) >= 2
	var list: Array = HOOP if ice else ROPE
	var id: StringName = list[n % list.size()]
	h.cooldowns = Cooldowns.new()
	h.mana = 9999
	h.water = 200
	h.stance_tree = "Water"
	h.stance = 2 if ice else 1
	h.stance_water = WaterBending.full(h.stance)
	h.passive = &"W34" if id in [&"W29", &"W19"] else &"W21"
	var target: Actor = dummies[n % dummies.size()]
	world.submit(h.id, {"type": "cast", "ability": id, "target": target.id, "aim": target.move.pos})
