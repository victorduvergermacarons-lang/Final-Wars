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
	assert_false(foe.buffs.is_stunned(sim.now), "dropped, free again")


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
	while h.carried.has(foe.id) and sim.now < 6.0:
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
	assert_almost_eq(float(hero.air_move.until) - sim.now, 20.0, 0.1)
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


func test_wind_walk_aimed_at_an_enemy_lands_short_of_it() -> void:
	# 2026-12-06 (user): Wind Walk sometimes went nowhere: a spot that wasn't free (a
	# unit, a wall) made it whiff. It now lands as far along its line as it can.
	var foe := _foe(Vector2(5, 0))
	var start := hero.move.pos
	assert_eq(_cast(&"A14", foe.move.pos), AbilityResolver.Result.OK)
	_run(0.1)
	assert_gt(hero.move.pos.distance_to(start), 2.5, "it blinked")
	assert_lt(hero.move.pos.distance_to(foe.move.pos), 2.0, "up to the enemy")


func test_suffocate_has_no_cooldown_in_the_suffocation_state() -> void:
	# 2026-12-06 (user): in the state Suffocate is always ready, pressed again and again.
	ContentDB.rules.action_combat = true # a new press takes over from a channel (instant hero combat)
	var foe := _foe(Vector2(3, 0))
	var other := _foe(Vector2(0, 3))
	var grip: AbilityDef = ContentDB.abilities[&"A12"]
	assert_eq(_cast(&"A26", hero.move.pos), AbilityResolver.Result.OK, "Suffocation")
	assert_eq(ContentDB.abilities[&"A26"].display_name, "Suffocation", "renamed")
	assert_true(hero.buffs.has(&"suffocating", sim.now))
	TreeRules.master(hero, grip)
	hero.mana = 9999.0
	hero.cooldowns = Cooldowns.new()
	hero.hp = 10.0
	var foe_hp := foe.hp
	assert_eq(sim.cast(hero, grip, foe, foe.move.pos), AbilityResolver.Result.OK)
	assert_lt(foe.hp, foe_hp, "each press drains at once (2026-12-06)")
	assert_gt(hero.hp, 10.0, "and heals the hero")
	assert_true(hero.cooldowns.ability_remaining(grip.cooldown_key(), sim.now) <= 0.0, "no cooldown in the state")
	# Pressed again at once (instant hero combat: it goes off on the press), then on another.
	hero.cooldowns.trigger_gcd(sim.now, 0.0)
	assert_eq(sim.cast(hero, grip, foe, foe.move.pos), AbilityResolver.Result.OK, "again, no wait")
	hero.cooldowns.trigger_gcd(sim.now, 0.0)
	assert_eq(sim.cast(hero, grip, other, other.move.pos), AbilityResolver.Result.OK, "chained onto another")
	ContentDB.rules.action_combat = false


func test_wind_fists_hit_for_a_fifth_of_fire_punch() -> void:
	assert_almost_eq(ContentDB.abilities[&"A24"].effects[0].power, ContentDB.abilities[&"F01"].effects[0].power / 5.0, 0.001)
	assert_true(AirKinds.has(&"A24"), "a puff of air on each punch")
