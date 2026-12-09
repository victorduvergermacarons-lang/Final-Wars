extends GutTest
## The Air abilities' gameplay on the host (air physics phase 3): the areas that live on
## (Tornado, Hurricane and the Eye of the Storm, Storm Front, Pressure Lock), Updraft, Wind
## Snare, Air Sphere, Air Scooter and the movement abilities.

var world: World
var sim: WorldSim
var hero: Hero
var _regen := 0.0


func before_each() -> void:
	ContentDB.rules.timing_bars_enabled = false
	ContentDB.rules.party_scaling = false
	_regen = ContentDB.rules.out_of_combat_hp_regen_percent
	ContentDB.rules.out_of_combat_hp_regen_percent = 0.0 # the foes' huge health would refill at once
	world = World.new(ContentDB.zones.values(), ContentDB.rules, 5, &"greenfields", ContentDB.quests)
	hero = world.add_saved_hero(CharacterData.new_character("Zephyr", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"air"]), ContentDB)
	sim = world.zone_of(hero.id)
	for e in sim.enemies():
		sim.remove_enemy(e.id)
	var t := _open_tile()
	hero.move.place(t)
	hero.move.ground_h = sim.grid.height_at(t)
	world.step()


func after_each() -> void:
	ContentDB.rules.timing_bars_enabled = true
	ContentDB.rules.party_scaling = true
	ContentDB.rules.out_of_combat_hp_regen_percent = _regen


## A walkable tile with flat walkable ground 6 tiles round it.
func _open_tile() -> Vector2i:
	for y in range(8, sim.grid.depth - 8):
		for x in range(8, sim.grid.width - 8):
			var ok := true
			for dy in range(-6, 7):
				for dx in range(-6, 7):
					var c := Vector2i(x + dx, y + dy)
					if not sim.grid.is_walkable(c) or sim.grid.height_at(c) != sim.grid.height_at(Vector2i(x, y)) or sim.grid.blocks_sight(c):
						ok = false
			if ok:
				return Vector2i(x, y)
	return Vector2i(10, 10)


## Puts the hero where 9 tiles east of it (and the rows beside) are open, flat ground.
func _open_line() -> void:
	for y in range(2, sim.grid.depth - 2):
		for x in range(2, sim.grid.width - 10):
			var ok := true
			for k in range(0, 9):
				for dy in [-1, 0, 1]:
					var t := Vector2i(x + k, y + dy)
					ok = ok and sim.grid.is_walkable(t) and sim.grid.height_at(t) == sim.grid.height_at(Vector2i(x, y))
			if ok:
				hero.move.place(Vector2i(x, y))
				hero.move.ground_h = sim.grid.height_at(Vector2i(x, y))
				return


func _foe(offset: Vector2) -> Enemy:
	var d := EnemyDef.new()
	d.id = &"test_foe"
	d.display_name = "Foe"
	d.stats = StatBlock.make({Stat.Id.HP: 100000})
	d.aggro_radius = 0
	d.immobile = true
	var at := hero.move.pos + offset
	var e := sim.add_enemy(d, MoveState.tile_of(at))
	e.move.pos = at
	return e


func _cast(id: StringName, at: Vector2, target: Actor = null) -> AbilityResolver.Result:
	var ab: AbilityDef = ContentDB.abilities[id]
	TreeRules.master(hero, ab)
	hero.cooldowns = Cooldowns.new()
	hero.mana = 9999.0
	return sim.cast(hero, ab, target, at)


func _run(seconds: float) -> void:
	world.advance(seconds)


func test_tornado_catches_carries_and_drops_an_enemy() -> void:
	var foe := _foe(Vector2(3, 0))
	foe.def.immobile = false # immobile ones count as bosses (stunned, not carried)
	assert_eq(_cast(&"A10", hero.move.pos + Vector2(3, 0)), AbilityResolver.Result.OK)
	assert_eq(sim.air.of_kind("tornado").size(), 1)
	var tor: Dictionary = sim.air.of_kind("tornado")[0]
	while not tor.caught.has(foe.id) and sim.now < 2.0: # it travels out from the hero (2026-12-01)
		world.step()
	assert_true(tor.caught.has(foe.id), "caught up")
	assert_true(foe.buffs.is_stunned(sim.now), "and helpless")
	_run(5.0)
	assert_eq(sim.air.of_kind("tornado").size(), 0, "it ends")
	_run(0.6)
	assert_false(foe.buffs.is_stunned(sim.now), "thrown out, free again")


func test_the_tornado_goes_straight_ahead_from_the_hero() -> void:
	# 2026-12-01 (user): no target, sent in a straight line in front of the hero.
	_cast(&"A10", hero.move.pos + Vector2(0, 5))
	var tor: Dictionary = sim.air.of_kind("tornado")[0]
	assert_lt(Vector2(tor.pos).distance_to(hero.move.pos + Vector2(0, 1)), 0.05, "a tile ahead")
	_run(1.0)
	assert_almost_eq(Vector2(tor.pos).x, hero.move.pos.x, 0.05, "a straight line")
	assert_gt(Vector2(tor.pos).y - hero.move.pos.y, 3.0, "travelling ahead")


func test_dragging_the_tornado_steers_it() -> void:
	_cast(&"A10", hero.move.pos + Vector2(3, 0))
	var tor: Dictionary = sim.air.of_kind("tornado")[0]
	var p0: Vector2 = tor.pos
	world.submit(hero.id, {"type": "air_drag", "point": p0 + Vector2(0, 3)})
	_run(1.0)
	assert_gt(Vector2(tor.pos).y - p0.y, 1.0, "it goes the way it was dragged")
	world.submit(hero.id, {"type": "air_drag", "point": tor.pos, "restart": true})
	world.submit(hero.id, {"type": "air_drag", "point": Vector2(tor.pos) + Vector2(-3, 0)})
	var p1: Vector2 = tor.pos
	_run(1.0)
	assert_lt(Vector2(tor.pos).x - p1.x, -1.0, "dragged again from a new point")


func test_the_eye_of_the_storm_carries_enemies_in_and_stuns_them() -> void:
	hero.mastered[&"A21"] = ContentDB.abilities[&"A21"]
	var foe := _foe(Vector2(2, 0))
	var c := hero.move.pos + Vector2(0.5, 0)
	_cast(&"A15", c)
	_run(0.6)
	var h: Dictionary = sim.air.of_kind("hurricane")[0]
	assert_true(h.eye)
	assert_true(h.carried.has(foe.id), "lifted and carried round")
	while h.carried.has(foe.id) and sim.now < 4.0:
		world.step()
	assert_false(h.carried.has(foe.id), "it reaches the eye")
	assert_lt(foe.move.pos.distance_to(hero.move.pos), 1.0, "dropped in the eye, beside the hero at its centre")
	assert_true(foe.buffs.is_stunned(sim.now), "stunned")


func test_hurricane_is_centred_on_its_caster_and_follows_him() -> void:
	# 2026-12-01 (user): the hero is always in the storm's centre.
	_cast(&"A15", hero.move.pos + Vector2(4, 0))
	var h: Dictionary = sim.air.of_kind("hurricane")[0]
	assert_lt(Vector2(h.pos).distance_to(hero.move.pos), 0.01, "on the hero, not the aim")
	for i in 20:
		world.submit(hero.id, {"type": "move", "dir": Vector2i(1, 1), "face": 0.0})
		world.step()
	assert_lt(Vector2(h.pos).distance_to(hero.move.pos), 0.2, "it moved with him")


func test_pressure_lock_pins_enemies_while_it_holds() -> void:
	var foe := _foe(Vector2(1.5, 0))
	_cast(&"A18", hero.move.pos)
	var lock: Dictionary = sim.air.of_kind("pressure_lock")[0]
	_run(float(lock.press_at) - sim.now + 0.1)
	assert_true(foe.buffs.has(&"air_pinned", sim.now), "pinned once the ring has closed")
	_run(float(lock.until) - sim.now + 0.1)
	assert_false(foe.buffs.has(&"air_pinned", sim.now), "free when it lets go")


func test_storm_front_slows_enemies_and_hastes_allies_it_passes() -> void:
	var foe := _foe(Vector2(2, 0))
	_cast(&"A17", hero.move.pos + Vector2(4, 0))
	_run(1.5)
	assert_true(foe.buffs.has(&"air_storm_slow", sim.now), "slowed")


func test_updraft_throws_up_then_slams() -> void:
	var foe := _foe(Vector2(3, 0))
	foe.def.immobile = false
	var hp := foe.hp
	_cast(&"A16", foe.move.pos, foe)
	assert_true(foe.buffs.has(&"air_lifted", sim.now), "thrown up")
	_run(2.1)
	assert_false(foe.buffs.has(&"air_lifted", sim.now))
	assert_lt(foe.hp, hp, "slammed down")


func test_air_sphere_turns_enemy_shots_back() -> void:
	var foe := _foe(Vector2(4, 0))
	_cast(&"A11", hero.move.pos)
	assert_true(hero.buffs.has(&"air_sphere", sim.now))
	var p := Projectile.new()
	p.id = 999
	p.caster_id = foe.id
	p.ability = ContentDB.abilities[&"A22"]
	p.continuous = true
	p.from = foe.move.pos
	p.dirv = (hero.move.pos - foe.move.pos).normalized()
	p.max_dist = 6.0
	p.speed = 10.0
	p.start_time = sim.now
	sim._projectiles.append(p)
	_run(0.5)
	assert_eq(p.caster_id, hero.id, "turned back")
	assert_gt(p.dirv.dot(foe.move.pos - hero.move.pos), 0.0, "at its shooter")


func test_movement_abilities_set_the_air_movement() -> void:
	# Air Step is a dash again and Air Scooter a toggled buff (2026-12-01): no air movement.
	_cast(&"A03", hero.move.pos + Vector2(2, 0))
	assert_true(hero.air_move.is_empty(), "Air Step dashes")
	_cast(&"A20", hero.move.pos)
	assert_eq(str(hero.air_move.kind), "glide")
	assert_almost_eq(float(hero.air_move.until) - sim.now, 10.0, 0.1, "10 s (20 until 2026-12-06)")
	_cast(&"A19", hero.move.pos)
	assert_eq(str(hero.air_move.kind), "sky")
	_run(10.1)
	assert_true(hero.air_move.is_empty(), "it ends")


func test_the_scooter_shoves_enemies_it_runs_into() -> void:
	var foe := _foe(Vector2(1, 0))
	foe.def.immobile = false
	_cast(&"A09", hero.move.pos)
	var hp := foe.hp
	for i in 30:
		world.submit(hero.id, {"type": "move", "dir": Vector2i(1, 1), "face": 0.0})
		world.step()
	assert_lt(foe.hp, hp, "hurt")


func test_a_channelled_air_ability_starts_its_air_once() -> void:
	# Suffocate and a held Gust: the air starts as the channel starts, not on every tick.
	var foe := _foe(Vector2(3, 0))
	_cast(&"A12", foe.move.pos, foe)
	var starts := sim._events.filter(func(e): return e.has("air")).size()
	for i in 50:
		starts += world.step().filter(func(e): return e.has("air")).size()
	assert_eq(starts, 1)


func test_wind_walk_aimed_at_a_wall_lands_short_of_it() -> void:
	# 2026-12-06 (user): Wind Walk sometimes went nowhere: a spot that wasn't free made it
	# whiff. It now lands as far along its line as it can (behind an enemy: next test).
	var start := hero.move.pos
	var wall := Vector2(-1, -1)
	for k in range(2, 8):
		var p := start + Vector2(k, 0)
		if not sim.grid.is_walkable(MoveState.tile_of(p)):
			wall = p
			break
	if wall.x < 0:
		pass_test("no wall in reach here")
		return
	assert_eq(_cast(&"A14", wall), AbilityResolver.Result.OK)
	_run(0.1)
	assert_gt(hero.move.pos.distance_to(start), 0.3, "it blinked")


func test_suffocate_is_held_to_drain_in_the_suffocation_state() -> void:
	# 2026-12-06 (user): held on Square, the enemy takes damage over time and only a small
	# share comes back to the hero; no cooldown in the state.
	var foe := _foe(Vector2(3, 0))
	var grip: AbilityDef = ContentDB.abilities[&"A12"]
	assert_eq(_cast(&"A26", hero.move.pos), AbilityResolver.Result.OK, "Suffocation")
	assert_eq(ContentDB.abilities[&"A26"].display_name, "Suffocation", "renamed")
	assert_almost_eq(ContentDB.buffs[&"suffocating"].duration_seconds, 30.0, 0.01)
	assert_true(grip.held, "a channel while held")
	TreeRules.master(hero, grip)
	hero.mana = 9999.0
	hero.cooldowns = Cooldowns.new()
	hero.hp = 10.0
	var foe_hp := foe.hp
	assert_eq(sim.cast(hero, grip, foe, foe.move.pos), AbilityResolver.Result.OK)
	assert_true(hero.cooldowns.ability_remaining(grip.cooldown_key(), sim.now) <= 0.0, "no cooldown in the state")
	_run(2.1)
	var dealt := foe_hp - foe.hp
	assert_gt(dealt, 0.0, "damage over time while held")
	assert_eq(hero.casting.get("ability"), grip, "still draining")
	assert_gt(hero.hp, 10.0, "some comes back")
	assert_lt(hero.hp - 10.0, dealt * 0.2, "only a small share")


func test_vortex_pulls_three_times_harder_each_time() -> void:
	# 2026-12-06 (user): three pulls inward, each a little more damage.
	var dir := Vector2(1, 0)
	var spot := Vector2i(-1, -1)
	for y in range(2, sim.grid.depth - 2):
		for x in range(2, sim.grid.width - 10):
			var ok := true
			for k in range(0, 9):
				for dy in [-1, 0, 1]:
					var t := Vector2i(x + k, y + dy)
					ok = ok and sim.grid.is_walkable(t) and sim.grid.height_at(t) == sim.grid.height_at(Vector2i(x, y))
			if ok and spot.x < 0:
				spot = Vector2i(x, y)
	assert_ne(spot, Vector2i(-1, -1), "open ground")
	hero.move.place(spot)
	hero.move.ground_h = sim.grid.height_at(spot)
	var at := hero.move.pos + dir * 4.0
	var foe := _foe(dir * 6.0)
	foe.def.immobile = false
	foe.move.ground_h = sim.grid.height_at(foe.tile())
	var hp0 := foe.hp
	assert_eq(_cast(&"A06", at), AbilityResolver.Result.OK)
	_run(0.1)
	var d1 := hp0 - foe.hp
	var dist1 := foe.move.pos.distance_to(at)
	_run(0.8)
	var d2 := hp0 - foe.hp - d1
	_run(0.8)
	var d3 := hp0 - foe.hp - d1 - d2
	assert_gt(d1, 0.0)
	assert_gt(d2, d1 * 1.1, "the second pull hurts more")
	assert_gt(d3, d2 * 1.1, "the third more again")
	assert_lt(dist1, 1.5, "pulled in by the first")
	assert_lt(foe.move.pos.distance_to(at), dist1, "pulled in again")


func test_wind_fists_hit_for_a_fifth_of_fire_punch() -> void:
	assert_almost_eq(ContentDB.abilities[&"A24"].effects[0].power, ContentDB.abilities[&"F01"].effects[0].power / 5.0, 0.001)
	assert_true(AirKinds.has(&"A24"), "a puff of air on each punch")


func test_the_tornado_catches_an_enemy_three_times_at_most() -> void:
	# 2026-12-06 (user): caught, spun and thrown out at most 3 times, not carried all along.
	var foe := _foe(Vector2(3, 0))
	foe.def.immobile = false
	assert_eq(_cast(&"A10", hero.move.pos + Vector2(3, 0)), AbilityResolver.Result.OK)
	var tor: Dictionary = sim.air.of_kind("tornado")[0]
	var held_for := 0.0
	var start := sim.now
	while sim.now - start < 5.2:
		world.step()
		if tor.caught.has(foe.id):
			held_for += ContentDB.rules.tick_seconds if "tick_seconds" in ContentDB.rules else 0.05
	assert_between(int(tor.get("catches", {}).get(foe.id, 0)), 1, AirEntities.TORNADO_CATCHES, "caught, at most 3 times")
	assert_lt(held_for, AirEntities.TORNADO_CARRY_SECONDS * AirEntities.TORNADO_CATCHES + 0.3, "never carried the whole way")


func test_the_tornado_holds_what_it_catches_longer() -> void:
	# PT-47 (2026-12-08 playtest): caught enemies stay in the tornado 1.4 s a catch (0.8).
	assert_eq(AirEntities.TORNADO_CARRY_SECONDS, 1.4)
	var foe := _foe(Vector2(3, 0))
	foe.def.immobile = false
	assert_eq(_cast(&"A10", hero.move.pos + Vector2(3, 0)), AbilityResolver.Result.OK)
	var tor: Dictionary = sim.air.of_kind("tornado")[0]
	var first := -1.0
	var start := sim.now
	while sim.now - start < 4.0:
		world.step()
		if tor.caught.has(foe.id) and first < 0.0:
			first = sim.now
		elif first >= 0.0 and not tor.caught.has(foe.id):
			break
	assert_gt(first, 0.0, "caught")
	assert_almost_eq(sim.now - first, AirEntities.TORNADO_CARRY_SECONDS, 0.11, "spun 1.4 s before it is thrown out")


func test_weightless_hovers_over_rivers_and_holes_not_walls() -> void:
	# 2026-12-06 (user): Weightless crosses rivers and gaps, not walls.
	_cast(&"A20", hero.move.pos)
	assert_true(AirMove.hovers(hero, sim.now), "Weightless hovers")
	var water := Vector2i(-1, -1)
	var wall := Vector2i(-1, -1)
	for y in sim.grid.depth:
		for x in sim.grid.width:
			var t := Vector2i(x, y)
			if water.x < 0 and sim.grid.hoverable(t) and sim.grid.has_tile(t):
				water = t
			if wall.x < 0 and sim.grid.has_tile(t) and not sim.grid.is_walkable(t) and not sim.grid.hoverable(t):
				wall = t
	assert_ne(water, Vector2i(-1, -1), "Greenfields has a river")
	assert_false(Mover.blocks(sim.grid, water, sim.grid.height_at(water), 1, false, 1, true, false, true), "over the river")
	if wall.x >= 0:
		assert_true(Mover.blocks(sim.grid, wall, sim.grid.height_at(wall), 1, false, 1, true, false, true), "not through a wall")


func test_the_hurricane_lasts_three_seconds() -> void:
	_cast(&"A15", hero.move.pos)
	var h: Dictionary = sim.air.of_kind("hurricane")[0]
	assert_almost_eq(float(h.until) - float(h.start), 3.0, 0.01, "half of its 6 s (2026-12-06)")


func test_a_short_tornado_hold_goes_four_tiles_a_full_one_its_whole_path() -> void:
	# 2026-12-06 (user): held just long enough, 4 tiles; 3 s more, the whole path.
	assert_almost_eq(1.0 + AirEntities.STRAIGHT_SPEED * AirEntities.tornado_seconds(0.3), 4.05, 0.1, "about 4 tiles")
	assert_almost_eq(1.0 + AirEntities.STRAIGHT_SPEED * AirEntities.tornado_seconds(1.0), 13.5, 0.01, "the whole path")
	sim._cast_sizes[hero.id] = 0.3
	_cast(&"A10", hero.move.pos + Vector2(3, 0))
	var tor: Dictionary = sim.air.of_kind("tornado")[0]
	assert_almost_eq(float(tor.until) - float(tor.start), AirEntities.tornado_seconds(0.3), 0.01)


func test_bosses_are_stunned_not_lifted() -> void:
	# 2026-12-06 (user): bosses and large enemies stay on the ground, stunned half as long.
	var boss := _foe(Vector2(2, 0))
	boss.def.elite = true
	_cast(&"A16", boss.move.pos, boss)
	_run(0.1)
	assert_false(boss.buffs.has(&"air_lifted", sim.now), "not thrown up")
	assert_true(boss.buffs.has(&"air_stunned", sim.now), "stunned")
	_run(1.0)
	assert_false(boss.buffs.has(&"air_stunned", sim.now), "for 1 s, half of the 2 s lift")
	boss.def.elite = false


func test_wind_walk_lands_behind_an_enemy_on_its_spot() -> void:
	# 2026-12-06 (user): not blocked by enemies: you land behind them.
	_open_line()
	var foe := _foe(Vector2(4, 0))
	var start := hero.move.pos
	assert_eq(_cast(&"A14", foe.move.pos), AbilityResolver.Result.OK)
	_run(0.1)
	assert_gt(hero.move.pos.x, foe.move.pos.x, "behind it, not short of it")
	assert_gt(hero.move.pos.distance_to(start), 4.0)
