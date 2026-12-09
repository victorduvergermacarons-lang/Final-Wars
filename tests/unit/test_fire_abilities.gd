extends GutTest
## Fire physics, phase 3: the gameplay of the Fire abilities built with the look
## (Fire Stream, Overheat, Jet Propulsion, Phoenix Kick, Flame Wheel, Inferno, Breath of
## Fire, Combustion Blast) and the changed ones (Fire Whip's constant hit time, Fireball
## at the aimed point, no draft bars).

const ContentDBScript := preload("res://autoload/content_db.gd")

var db
var world: WorldSim
var hero: Hero
var foe: Enemy


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func before_each() -> void:
	var rules: CombatRules = db.rules.duplicate()
	rules.out_of_combat_hp_regen_percent = 0.0
	rules.out_of_combat_mana_regen_percent = 0.0
	rules.in_combat_mana_regen_percent = 0.0
	rules.party_scaling = false
	var zone := ZoneDef.new()
	zone.id = &"arena"
	var heights: PackedStringArray = []
	var walk: PackedStringArray = []
	for y in 20:
		heights.append("0".repeat(20))
		walk.append(".".repeat(20))
	zone.height_rows = heights
	zone.walk_rows = walk
	zone.graveyards = [Vector2i(0, 0)]
	zone.hero_spawns = [Vector2i(5, 5)]
	world = WorldSim.new(zone, rules, 3)
	var def := EnemyDef.new()
	def.id = &"dummy"
	def.stats = StatBlock.make({Stat.Id.HP: 5000})
	def.aggro_radius = 0
	def.immobile = true
	foe = world.add_enemy(def, Vector2i(8, 5))
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 900, Stat.Id.MAG_ATK: 10, Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	for id in ["F06", "F07", "F10", "F11", "F12", "F14", "F15", "F16", "F18", "F23"]:
		TreeRules.master(hero, _a(id))
	hero.growth.set_stat(Stat.Id.FIRE_MASTERY, 0) # learning them gave Fire Mastery: start at none
	hero.refresh_stats()
	world.step()


func _a(id: String) -> AbilityDef:
	return db.abilities[StringName(id)]


func _lost(actor: Actor) -> float:
	return actor.current_stats(world.now).hp - actor.hp


func _cast(id: String, target: Actor = null, aim: Variant = null) -> AbilityResolver.Result:
	hero.mana = 900.0
	return world.cast(hero, _a(id), target, aim)


func test_no_draft_bars_on_kick_dart_whip_fireball_combo() -> void:
	for id in ["F02", "F03", "F06", "F07", "F09"]:
		assert_null(_a(id).timing_bar, id)


func test_fire_whip_cracks_0_19_s_after_the_cast_near_or_far() -> void:
	# Twice as fast again since 2026-11-30 (user; 0.375 s before, 0.75 s at first).
	for spot in [Vector2i(6, 5), Vector2i(9, 5)]:
		foe.move.place(spot)
		foe.hp = foe.current_stats(world.now).hp
		hero.cooldowns = Cooldowns.new()
		assert_eq(_cast("F06", null, Vector2(spot)), AbilityResolver.Result.OK)
		world.advance(0.14)
		assert_eq(_lost(foe), 0.0, "not yet at %s" % spot)
		world.advance(0.1)
		assert_gt(_lost(foe), 0.0, "cracked at %s" % spot)


func test_fire_stream_reaches_further_with_fire_mastery() -> void:
	foe.move.place(Vector2i(9, 5)) # 4 tiles away
	_cast("F12", null, Vector2(9, 5))
	world.advance(2.1)
	assert_eq(_lost(foe), 0.0, "about 2.25 tiles at no Mastery")
	hero.growth.set_stat(Stat.Id.FIRE_MASTERY, 1000)
	hero.refresh_stats()
	hero.cooldowns = Cooldowns.new()
	_cast("F12", null, Vector2(9, 5))
	world.advance(2.1)
	assert_gt(_lost(foe), 0.0, "about 5.2 tiles at 1000")


func test_overheat_grows_each_second_then_bursts_around_the_target() -> void:
	var near := world.add_enemy(foe.def, Vector2i(9, 6))
	assert_eq(_cast("F23", foe), AbilityResolver.Result.OK)
	world.advance(1.05)
	var first := _lost(foe)
	world.advance(1.0)
	var second := _lost(foe) - first
	assert_gt(second, first, "the second tick burns more than the first")
	assert_eq(_lost(near), 0.0, "the burst waits for the end")
	world.advance(6.5)
	assert_gt(_lost(near), 0.0, "the end bursts on the tiles around it")


func test_jet_propulsion_flies_then_lands_on_walkable_ground() -> void:
	# Flies while its button is held since 2026-11-30: cast again (let go), it lands.
	assert_eq(_cast("F11"), AbilityResolver.Result.OK)
	assert_true(hero.buffs.is_flying(world.now))
	world.advance(3.2)
	world.submit(hero.id, {"type": "cast", "ability": &"F11", "target": hero.id})
	world.advance(0.2)
	assert_false(hero.buffs.is_flying(world.now))
	assert_true(world.grid.is_walkable(hero.tile()))


func test_jet_propulsion_scorches_enemies_right_below() -> void:
	# PT-17 (2026-12-08 playtest): the jets hurt enemies under the flying hero, a little
	# each second (about Burning Ground's rate); enemies further off aren't touched.
	foe.move.place(hero.tile() + Vector2i(1, 0))
	var def := EnemyDef.new()
	def.id = &"far_dummy"
	def.stats = StatBlock.make({Stat.Id.HP: 5000})
	def.aggro_radius = 0
	def.immobile = true
	var far := world.add_enemy(def, hero.tile() + Vector2i(4, 0))
	assert_eq(_cast("F11"), AbilityResolver.Result.OK)
	world.advance(2.1)
	assert_true(hero.buffs.is_flying(world.now))
	var lost := _lost(foe)
	assert_gt(lost, 0.0, "the enemy below is scorched")
	assert_lt(lost, 40.0, "a modest amount (two or three ticks)")
	assert_eq(_lost(far), 0.0, "not one 4 tiles off")
	var scorch: AbilityDef = ContentDB.buffs[&"jet_propulsion"].aura_ability
	assert_almost_eq(ContentDB.buffs[&"jet_propulsion"].aura_tick_seconds, 1.0, 0.001, "every second")
	assert_almost_eq(scorch.effects[0].power, 0.2, 0.001)


func test_jet_propulsion_flies_standing_up_in_every_facing() -> void:
	# PT-17: as on the fire branches, the hero stands (idle / run, 8 facings) lifted on
	# the jets; the bend_flight sheet (lying flat, south-west and south-east only) is off.
	var art: CreatureArtDef = load("res://content/heroes/pl01_art.tres")
	assert_false(art.buff_anims.has("jet_propulsion"), "no flight loop while flying")
	assert_true(art.ability_anim(&"F11").is_empty(), "no flight animation on the cast")


func test_phoenix_kick_lands_a_tile_short_and_hits_around_when_it_lands() -> void:
	foe.move.place(Vector2i(10, 5))
	assert_eq(_cast("F15", foe), AbilityResolver.Result.OK)
	# The landing waits as a pending hit: a snapshot must carry it (it has no tiles: it crashed, 2026-11-28).
	assert_eq(world.pending_hits().size(), 1, "the landing hit is pending")
	var snap := Snapshot.capture(world, hero.id)
	assert_not_null(snap)
	assert_eq(_lost(foe), 0.0, "nothing until it comes down")
	world.advance(0.6)
	assert_almost_eq(hero.move.pos.distance_to(foe.move.pos), 1.0, 0.2, "a tile short of it")
	assert_gt(_lost(foe), 0.0, "the crash")


func test_flame_wheel_hits_everyone_around() -> void:
	foe.move.place(Vector2i(6, 5))
	var other := world.add_enemy(foe.def, Vector2i(4, 5))
	assert_eq(_cast("F10"), AbilityResolver.Result.OK)
	world.advance(0.1)
	assert_gt(_lost(foe), 0.0)
	assert_gt(_lost(other), 0.0)


func test_flame_wheel_throws_one_round_of_flames_sized_to_its_circle() -> void:
	# 2026-12-05 (user): one spin, a bigger circle, flames dying sooner the shorter the hold.
	assert_eq(_a("F10").hitbox.radius, 2.0)
	var look: FireLookDef = load("res://content/effects/fire/F10.tres")
	var p := look.settings(0.0)
	assert_eq(float(p.wrev), 1.0, "a single turn")
	assert_lt(float(p.wspin), 0.5, "a quick one")
	var full := p.duplicate()
	FireEffects.size_wheel(full, 2.0, 1.0)
	var small := p.duplicate()
	small["frad"] = float(small.frad) * 0.3
	FireEffects.size_wheel(small, 2.0, 0.3)
	assert_lt(float(full.wrad) + float(full.frad), 32.0, "the flames start inside the 2-tile circle")
	assert_lt(float(small.wrad), float(full.wrad))
	assert_gt(float(small.cool), float(full.cool), "a short hold's flames cool sooner")
	assert_gt(float(small.fade), float(full.fade))
	assert_lt(float(small.launch), float(full.launch), "and fly slower")


func test_inferno_burns_the_tiles_of_its_block_circle() -> void:
	var tiles := CastResolver.block_circle_tiles(world.grid, Vector2(10, 10), 2.5)
	assert_eq(tiles.size(), 25, "centred on a tile: 25 tiles hold a block of the 2.5-tile circle")
	assert_true(Vector2i(12, 10) in tiles and not (Vector2i(13, 10) in tiles))
	foe.move.place(Vector2i(8, 6))
	assert_eq(_cast("F16", null, Vector2(8, 8)), AbilityResolver.Result.OK)
	world.advance(1.1)
	assert_gt(_lost(foe), 0.0, "it burns from the cast, no warning (2026-12-01: the hold is the warning)")


func test_inferno_reaches_3_tiles_and_its_preview_is_the_tiles_it_burns() -> void:
	# 2026-12-01 (user): a bit bigger, and the red area while held the size of the spell.
	assert_eq(_a("F16").block_circle, 3.0)
	var at := Vector2(10, 10)
	var pv := AimPreview.preview(world.grid, world.rules, [hero], hero, _a("F16"), at, null, world.now)
	var want := CastResolver.block_circle_tiles(world.grid, at, 3.0)
	assert_eq(pv.tiles.size(), want.size())
	for t in want:
		assert_true(t in pv.tiles)


func test_fire_punch_and_kick_hit_half_as_hard() -> void:
	# 2026-12-01 (user): half their damage.
	assert_almost_eq(_a("F01").effects[0].power, 0.5, 0.001)
	assert_almost_eq(_a("F02").effects[0].power, 0.4, 0.001)
	assert_almost_eq(_a("F02").effects[1].power, 0.3, 0.001)


func test_fireball_explodes_on_the_first_enemy_in_its_path() -> void:
	foe.move.place(Vector2i(8, 5))
	var events := []
	assert_eq(_cast("F07", null, Vector2(12, 5)), AbilityResolver.Result.OK)
	for i in 30:
		events.append_array(world.step())
	var booms := events.filter(func(e): return e.type == "explosion")
	assert_eq(booms.size(), 1)
	assert_lt(Vector2(booms[0].at).distance_to(foe.move.pos), 0.01, "on the enemy, not at the aim behind it")
	assert_gt(_lost(foe), 0.0)


func test_the_drawn_fireball_bursts_where_the_host_says() -> void:
	var fx := FireEffects.new()
	var e := FireEffect.new()
	e.look = load("res://content/effects/fire/F07.tres")
	e.caster_id = hero.id
	e.proj = {"x": 10.0, "y": 10.0, "dx": 1.0, "dy": 0.0, "d": 0.0, "R": 999.0, "end": 0, "t": 0}
	fx.effects.append(e)
	fx.on_events([{"type": "explosion", "source": hero.id, "ability": &"F07", "at": Vector2(3, 0)}], {})
	assert_true(e.proj.has("boom"), "the host's burst point")
	assert_eq(Vector2(e.proj.boom), e.to_local(Vector2(3, 0)))


func test_breath_of_fire_reaches_5_tiles_and_lowers_magic_defense() -> void:
	foe.move.place(Vector2i(10, 5)) # 5 tiles
	assert_eq(_cast("F14", null, Vector2(10, 5)), AbilityResolver.Result.OK)
	world.advance(0.4) # a held channel since 2026-11-30: its first tick
	assert_gt(_lost(foe), 0.0)
	assert_true(foe.buffs.has(&"breath_scorched", world.now))


func test_fireball_bursts_at_the_aimed_point() -> void:
	foe.move.place(Vector2i(9, 7)) # off the line, but beside the aimed point
	assert_eq(_cast("F07", null, Vector2(9, 6)), AbilityResolver.Result.OK)
	world.advance(1.0)
	assert_gt(_lost(foe), 0.0, "it burst where it was aimed, catching the dummy beside it")


func test_combustion_blast_explodes_after_1_s() -> void:
	pending("Combustion Blast is the Fire ultimate (an explosion around you) until the user decides between the two (merge, 2026-11-29)")
	return
	foe.move.place(Vector2i(14, 5))
	assert_eq(_cast("F18", null, Vector2(14, 5)), AbilityResolver.Result.OK)
	world.advance(0.9)
	assert_eq(_lost(foe), 0.0)
	world.advance(0.2)
	assert_gt(_lost(foe), 0.0)


func test_cast_events_carry_the_fire_look() -> void:
	_cast("F10")
	var ev: Array = world._events.filter(func(e): return e.get("type", "") == "cast" and e.get("fire", false))
	assert_eq(ev.size(), 1)
	if ev.size() == 1:
		assert_true(ev[0].has("from") and ev[0].has("to") and ev[0].has("mastery") and ev[0].has("at"))


func test_fire_whip_hits_the_selected_enemy_wherever_the_mouse_is() -> void:
	# Selected foe at (8, 5), the mouse far off to the side: the whip goes at the foe,
	# follows it as it moves before the crack, hits it and pulls it (2026-11-28).
	foe.move.place(Vector2i(8, 5))
	assert_eq(_cast("F06", foe, Vector2(5, 12)), AbilityResolver.Result.OK)
	world.advance(0.1)
	foe.move.place(Vector2(8, 6)) # it steps aside before the crack
	world.advance(0.6)
	assert_gt(_lost(foe), 0.0, "hit")
	assert_lt(foe.move.pos.distance_to(hero.move.pos), Vector2(8, 6).distance_to(hero.move.pos) - 0.5, "pulled toward the caster")


func test_fire_whip_drags_its_enemy_to_punching_distance() -> void:
	# 2026-12-05 (user): the whip drags what it hits right up to you, to punch it.
	foe.move.place(Vector2i(9, 5)) # 4 tiles away
	assert_eq(_cast("F06", foe, Vector2(9, 5)), AbilityResolver.Result.OK)
	world.advance(0.25) # it cracks at 0.18 s, then holds the enemy a beat (0.25 s)
	assert_gt(_lost(foe), 0.0, "the whip has touched it")
	world.advance(0.15)
	assert_almost_eq(foe.move.pos.distance_to(hero.move.pos), 4.0, 0.05, "not dragged yet, 0.2 s after the hit")
	world.advance(0.6) # then draws it in over 0.3 s
	assert_gt(_lost(foe), 0.0, "hit")
	var gap := foe.move.pos.distance_to(hero.move.pos) - foe.move.radius - hero.move.radius
	assert_lt(gap, 0.3, "dragged up to the hero")
	assert_lt(foe.move.pos.distance_to(hero.move.pos), _a("F01").hitbox.reach, "within the punch's reach")


func test_fire_whip_without_a_target_follows_the_mouse() -> void:
	foe.move.place(Vector2i(8, 5))
	assert_eq(_cast("F06", null, Vector2(5, 12)), AbilityResolver.Result.OK)
	world.advance(1.0)
	assert_eq(_lost(foe), 0.0, "aimed away from it: missed")


func test_fire_stream_flows_up_to_4_s_draining_15_mana_a_second() -> void:
	# 4 s since the merge with the element kits (user, 2026-11-29; was 10 s).
	foe.move.place(Vector2i(7, 5))
	hero.mana = 900.0
	assert_eq(world.cast(hero, _a("F12"), null, Vector2(7, 5)), AbilityResolver.Result.OK)
	world.advance(3.5)
	assert_almost_eq(hero.mana, 900.0 - 52.5, 4.0, "15 a second")
	assert_false(hero.casting.is_empty(), "still flowing at 3.5 s")
	world.advance(1.0)
	assert_true(hero.casting.is_empty(), "over at 4 s")


func test_fire_stream_follows_the_aim_and_stops_when_let_go() -> void:
	var other := world.add_enemy(foe.def, Vector2i(5, 7))
	foe.move.place(Vector2i(7, 5))
	hero.mana = 900.0
	assert_eq(world.cast(hero, _a("F12"), null, Vector2(7, 5)), AbilityResolver.Result.OK)
	world.advance(1.0)
	assert_gt(_lost(foe), 0.0, "burning the first")
	assert_eq(_lost(other), 0.0)
	world.submit(hero.id, {"type": "channel_aim", "aim": Vector2(5, 7)})
	world.advance(1.0)
	assert_gt(_lost(other), 0.0, "turned onto the other")
	world.submit(hero.id, {"type": "cancel_cast"})
	world.step()
	assert_true(hero.casting.is_empty(), "let go: it stops")


func test_fire_stream_stops_when_mana_runs_out() -> void:
	foe.move.place(Vector2i(7, 5))
	assert_eq(world.cast(hero, _a("F12"), null, Vector2(7, 5)), AbilityResolver.Result.OK)
	hero.mana = 10.0
	world.advance(1.5)
	assert_true(hero.casting.is_empty(), "out of mana")


func test_flame_dash_burns_from_under_its_feet_along_the_whole_dash_for_6_s() -> void:
	foe.move.place(Vector2i(15, 15))
	TreeRules.master(hero, _a("F05"))
	var start := hero.tile()
	assert_eq(_cast("F05", null, Vector2(start) + Vector2(3, 0)), AbilityResolver.Result.OK)
	world.advance(0.6)
	var tiles := {}
	var until := 0.0
	for z in world.ground_zones():
		if z.get("ability", &"") == &"F05":
			for t in z.tiles:
				tiles[t] = true
			until = maxf(until, float(z.until))
	assert_true(tiles.has(start), "under its feet where it started")
	for k in range(1, 3):
		assert_true(tiles.has(start + Vector2i(k, 0)), "along the dash: %d" % k)
	assert_almost_eq(until - world.now, 6.0 - 0.6, 0.3, "burns 6 s")


func test_phoenix_kick_sets_its_path_and_landing_burning_for_4_s() -> void:
	foe.move.place(Vector2i(10, 5))
	var start := hero.tile()
	assert_eq(_cast("F15", foe), AbilityResolver.Result.OK)
	world.advance(0.6)
	var tiles := {}
	var until := 0.0
	for z in world.ground_zones():
		if z.get("ability", &"") == &"F15":
			for t in z.tiles:
				tiles[t] = true
			until = maxf(until, float(z.until))
	assert_true(tiles.has(start + Vector2i(1, 0)), "along the leap")
	assert_true(tiles.has(hero.tile()), "where it landed")
	assert_almost_eq(until - world.now, 4.0 - 0.1, 0.3, "burns 4 s")
	var after_land := _lost(foe)
	world.advance(2.0)
	assert_gt(_lost(foe), after_land, "the fire hurts the foe beside the landing")


func test_phoenix_kicks_look_goes_where_the_hero_lands() -> void:
	# 2026-11-30 (user: the landing and the impact didn't match): the look went toward the
	# mouse while the hero leapt at the enemy; it now carries the leap's real landing.
	foe.move.place(Vector2i(10, 5))
	assert_eq(_cast("F15", foe, Vector2(5, 12)), AbilityResolver.Result.OK)
	var ev: Array = world._events.filter(func(e): return e.get("type", "") == "cast" and e.get("fire", false) \
			and e.get("ability", &"") == &"F15")
	assert_eq(ev.size(), 1)
	if ev.size() == 1:
		assert_eq(Vector2(ev[0].to), foe.move.pos, "drawn at the enemy, not the mouse")
		assert_true(ev[0].has("land"), "with where the leap lands")
		world.advance(0.6)
		assert_lt(Vector2(ev[0].land).distance_to(hero.move.pos), 0.3, "where the hero really landed")


## 2026-12-04 (user: Breath of Fire turned elsewhere): a channel the client steers keeps
## the last aim it was sent, from its first tick; it no longer swings to the mouse's angle.
func test_a_steered_breath_keeps_its_aim() -> void:
	hero.mana = 900.0
	world.submit(hero.id, {"type": "cast", "ability": &"F14", "target": -1, "aim": Vector2(8, 5), "steered": true})
	world.step()
	assert_eq(hero.casting.get("ability"), _a("F14"), "breathing")
	hero.aim_angle = PI * 0.5 # the mouse points elsewhere
	world.advance(1.0)
	assert_eq(hero.casting.aim, Vector2(8, 5), "still at the enemy")
	world.submit(hero.id, {"type": "channel_aim", "aim": Vector2(5, 8)})
	world.advance(1.0)
	assert_eq(hero.casting.aim, Vector2(5, 8), "steered: the new aim, kept")


## 2026-12-04 (user: the breath came out of a square, and far-thrown fire was cut off):
## its window follows the hero as they walk and turn, by whole tiles, and stays one window.
func test_the_breath_window_follows_the_hero() -> void:
	var fe := FireEffects.new()
	fe.sim = FireSim.new()
	add_child_autofree(fe.sim)
	var e := fe.start(FireEffects.look_of(&"F14"), hero.id, hero.move.pos, 0.0, Vector2(8, 5), 0.0)
	e.hold_steps = 300
	e.done_after = 350
	var o0 := e.origin
	hero.casting = {"ability": _a("F14"), "kind": "channel", "aim": Vector2(12, 5)}
	for y in [6, 7, 8, 9, 10]:
		hero.move.place(Vector2i(5, y))
		for k in 3: # a few steps: at most 2 tiles a step
			fe._follow(e, [hero])
			fe._keep_in_window(e)
	assert_eq(fe.effects.size(), 1, "still one window")
	assert_ne(e.origin, o0, "the window moved")
	assert_lt(e.to_world(e.hero).distance_to(hero.move.pos), 0.1, "it flows from the hero")
	var want := (Vector2(64, 64) - Vector2(cos(e.aim), sin(e.aim)) * 56.6).clamp(Vector2(12, 12), Vector2(116, 116))
	assert_lte(absf(e.hero.x - want.x), FireEffects.KEEP_SLACK)
	assert_lte(absf(e.hero.y - want.y), FireEffects.KEEP_SLACK)
	# turned right round: the window slides to put the hero behind the new way
	e.aim = PI
	for k in 6:
		fe._follow(e, [hero])
		fe._keep_in_window(e)
	assert_gt(e.hero.x, 64.0, "the hero now near the far side, the breath has room ahead")
	hero.casting = {}


## Shifting a window keeps every local point where it is in the world.
func test_a_shifted_window_keeps_its_points_in_the_world() -> void:
	var e := FireEffect.new()
	e.origin = Vector2i(3, 4)
	e.hero = Vector2(20, 30)
	e.tg = Vector2(90, 40)
	e.proj = {"x": 50.0, "y": 60.0, "boom": Vector2(70, 60)}
	e.parts = [{"x": 10.0, "y": 11.0}]
	var w_hero := e.to_world(e.hero)
	var w_tg := e.to_world(e.tg)
	var w_proj := e.to_world(Vector2(e.proj.x, e.proj.y))
	var w_part := e.to_world(Vector2(e.parts[0].x, e.parts[0].y))
	e.shift_window(null, Vector2i(2, -1))
	assert_eq(e.origin, Vector2i(5, 3))
	assert_almost_eq(e.to_world(e.hero), w_hero, Vector2(0.001, 0.001))
	assert_almost_eq(e.to_world(e.tg), w_tg, Vector2(0.001, 0.001))
	assert_almost_eq(e.to_world(Vector2(e.proj.x, e.proj.y)), w_proj, Vector2(0.001, 0.001))
	assert_almost_eq(e.to_world(Vector2(e.parts[0].x, e.parts[0].y)), w_part, Vector2(0.001, 0.001))


## A fireball's window keeps its head inside: it flies its whole range and bursts there,
## not at the window's edge.
func test_a_fireball_window_follows_its_head() -> void:
	var fe := FireEffects.new()
	fe.sim = FireSim.new()
	add_child_autofree(fe.sim)
	var e := fe.start(FireEffects.look_of(&"F07"), hero.id, hero.move.pos, 0.0, hero.move.pos + Vector2(8, 0), 0.0)
	var o0 := e.origin
	var ended := false
	for k in 200:
		if e.proj.is_empty() and k > 0:
			break
		fe._follow(e, [hero])
		fe._keep_in_window(e)
		FireKinds.step(e, fe.sim)
		e.ct += 1
		e.f += 1
		if not e.proj.is_empty() and int(e.proj.end) != 0 and not ended:
			ended = true
			assert_gte(float(e.proj.d), float(e.proj.R) - 1.0, "flew its whole range, not stopped at the window's edge")
	assert_true(ended, "it ended")
	assert_gt(e.origin.x, o0.x, "the window moved along with the fireball")


## 2026-12-04 (user: the breath came out of a square): a Fire channel's look starts once,
## as the channel starts; its ticks (a "cast" each) carry none (they started a new look in
## a new window 4 times a second and filled every window).
func test_a_fire_channel_starts_its_look_once() -> void:
	hero.mana = 900.0
	world.submit(hero.id, {"type": "cast", "ability": &"F14", "target": -1, "aim": Vector2(8, 5), "steered": true})
	var evs: Array = []
	for i in 40:
		evs.append_array(world.step())
	var looks: Array = evs.filter(func(e): return e.get("fire", false) and e.get("ability", &"") == &"F14")
	var ticks: Array = evs.filter(func(e): return e.get("type", "") == "cast" and e.get("ability", &"") == &"F14")
	assert_gt(ticks.size(), 3, "it ticked")
	assert_eq(looks.size(), 1, "one look for the whole breath")
	if looks.size() == 1:
		assert_eq(looks[0].type, "cast_start")
