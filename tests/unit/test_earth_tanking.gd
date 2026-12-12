extends GutTest
## The Earth (Stone Guard) tanking abilities: Rock Throw's ×3 threat, Seismic Shout's
## 10 s taunt within 6 tiles, Stone Skin's taunting shield, Earth Shield, Rumbling Taunt's 5 s taunt within 2 tiles, Metalbending
## (pull, Physical Defense down, a 3 s taunt only under Stone Skin or Earth Armor),
## and Stone Skin, Boulder Shield and Earth Armor.

const ContentDBScript := preload("res://autoload/content_db.gd")

var db
var world: WorldSim
var tank: Hero
var ally: Hero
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
	rules.timing_bars_enabled = false # these tests check effects
	var zone := ZoneDef.new()
	zone.id = &"arena"
	var heights: PackedStringArray = []
	var walk: PackedStringArray = []
	for y in 15:
		heights.append("0".repeat(15))
		walk.append(".".repeat(15))
	zone.height_rows = heights
	zone.walk_rows = walk
	zone.graveyards = [Vector2i(0, 0)]
	zone.hero_spawns = [Vector2i(5, 5)]
	world = WorldSim.new(zone, rules, 3)
	foe = world.add_enemy(_foe_def(), Vector2i(6, 5))
	tank = _hero(Vector2i(5, 5))
	ally = _hero(Vector2i(5, 9))
	world.step()


func _foe_def() -> EnemyDef:
	var def := EnemyDef.new()
	def.id = &"dummy"
	def.stats = StatBlock.make({Stat.Id.HP: 5000})
	def.aggro_radius = 0
	return def


func _hero(at: Vector2i) -> Hero:
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 500, Stat.Id.PHYS_ATK: 10, Stat.Id.JUMP: 2})
	var h := world.add_hero(hd)
	h.move.place(at)
	return h


func _a(id: String) -> AbilityDef:
	return db.abilities[StringName(id)]


func _lost(actor: Actor) -> float:
	return actor.current_stats(world.now).hp - actor.hp


func _forced_for(enemy: Enemy, seconds: float) -> void:
	assert_true(enemy.threat.is_forced(world.now + seconds - 0.1), "forced for %.1f s" % seconds)
	assert_false(enemy.threat.is_forced(world.now + seconds + 0.1), "and no longer")


# --- Rock Throw -------------------------------------------------------------------

func test_rock_throw_makes_three_times_its_damage_in_threat() -> void:
	foe.move.place(Vector2i(8, 5))
	world.cast(tank, _a("E01"), null, Vector2(8, 5))
	world.advance(0.4)
	var dealt := _lost(foe)
	assert_gt(dealt, 0.0)
	var def_mult := AbilityResolver.defense_threat_multiplier(world.ctx, tank)
	assert_almost_eq(foe.threat.get_threat(tank.id), dealt * 3.0 * def_mult, 0.01)


# --- Seismic Shout (was Seismic Stomp; 2026-12-12) ---------------------------------------

func test_seismic_shout_taunts_everything_within_6_tiles_for_10s_without_damage() -> void:
	var second := world.add_enemy(_foe_def(), Vector2i(10, 5)) # 5 tiles
	var far := world.add_enemy(_foe_def(), Vector2i(13, 5)) # 8 tiles
	for e in [foe, second, far]:
		e.threat.add(ally.id, 500.0)
	assert_eq(world.cast(tank, _a("E04"), null), AbilityResolver.Result.OK)
	world.advance(_a("E04").release_delay_seconds + 0.05)
	for e in [foe, second]:
		assert_eq(e.threat.target(), tank.id)
		_forced_for(e, 10.0)
		assert_eq(_lost(e), 0.0, "no damage")
	assert_eq(far.threat.target(), ally.id, "8 tiles away: not taunted")
	assert_eq(_a("E04").display_name, "Seismic Shout")
	assert_eq(_a("E04").effects.filter(func(e): return e.kind == AbilityEffect.Kind.DAMAGE).size(), 0)

func test_the_tank_keeps_aggro_after_a_stomp() -> void:
	foe.threat.add(ally.id, 100.0)
	world.cast(tank, _a("E04"), null)
	world.advance(_a("E04").release_delay_seconds + 0.05)
	foe.threat.add(ally.id, 5.0) # the damage dealer keeps hitting a little
	EnemyBrain.pick_target(world, foe)
	world.advance(11.0) # past the forced time
	assert_eq(EnemyBrain.pick_target(world, foe), tank.id, "the +10% lead holds it")


# --- Rumbling Taunt -----------------------------------------------------------------------

func test_rumbling_taunt_takes_everything_within_2_tiles_for_5s() -> void:
	var near := world.add_enemy(_foe_def(), Vector2i(7, 5)) # 2 tiles
	var far := world.add_enemy(_foe_def(), Vector2i(9, 5)) # 4 tiles
	for e in [foe, near, far]:
		e.threat.add(ally.id, 500.0)
	assert_eq(world.cast(tank, _a("E08"), null), AbilityResolver.Result.OK)
	for e in [foe, near]:
		assert_eq(e.threat.target(), tank.id)
		_forced_for(e, 5.0)
	assert_eq(far.threat.target(), ally.id)
	assert_eq(_a("E08").cooldown_seconds, 15.0, "the stance sheet's cooldown")
	assert_gt(tank.cooldowns.ability_remaining(&"E08", world.now), 14.0)


# --- Metalbending ---------------------------------------------------------------------------

func test_metalbending_bends_armor_and_slows_without_pulling() -> void:
	# Since the stance rework (2026-11-25): the sheet's debuff; the pull moved to Metal Cable.
	foe.move.place(Vector2i(9, 5)) # 4 tiles away
	foe.threat.add(ally.id, 500.0)
	var def_before := foe.current_stats(world.now).phys_def
	assert_eq(world.cast(tank, _a("E15"), foe), AbilityResolver.Result.OK)
	assert_eq(_a("E15").effects.filter(func(e): return e.kind == AbilityEffect.Kind.PULL).size(), 0, "no pull")
	assert_eq(foe.current_stats(world.now).phys_def, def_before - 20.0)
	assert_eq(foe.buffs.step_multiplier(world.now), 2.0, "half speed")
	assert_eq(foe.threat.target(), ally.id, "no taunt")
	assert_false(foe.threat.is_forced(world.now))


func test_metalbending_never_taunts_even_under_stone_skin() -> void:
	foe.move.place(Vector2i(9, 5))
	foe.threat.add(ally.id, 500.0)
	world.cast(tank, _a("E02"), null)
	world.advance(1.1) # the GCD
	assert_eq(world.cast(tank, _a("E15"), foe), AbilityResolver.Result.OK)
	assert_false(foe.threat.is_forced(world.now))


# --- Stone Skin, Boulder Shield, Earth Armor -----------------------------------------------------

func test_stone_skin_stacks_a_shield_of_a_fifth_of_max_health_and_no_defense() -> void:
	var def := tank.current_stats(world.now).phys_def
	var max_hp := tank.current_stats(world.now).hp
	world.cast(tank, _a("E02"), null)
	assert_almost_eq(tank.buffs.shield_total(), max_hp * 0.2, 1.0, "one: 20% of max health")
	for i in 3:
		world.advance(1.1)
		world.cast(tank, _a("E02"), null)
	assert_almost_eq(tank.buffs.shield_total(), max_hp * 0.6, 1.0, "at most three (a fourth adds nothing)")
	assert_eq(tank.buffs.stacks(&"stone_skin", world.now), 3)
	assert_eq(tank.current_stats(world.now).phys_def, def, "no defense bonus any more")
	# A hit takes a stack's worth off, and the stacks shown follow.
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(world.ctx, foe, tank, &"test", max_hp * 0.25, false, events)
	assert_eq(_lost(tank), 0.0, "absorbed")
	assert_eq(tank.buffs.stacks(&"stone_skin", world.now), 2)
	world.advance(10.0)
	assert_eq(tank.buffs.shield_total(), 0.0, "gone 10 s after the last")


func test_an_enemy_that_hits_stone_skin_is_taunted_onto_the_tank() -> void:
	foe.threat.add(ally.id, 500.0)
	world.cast(tank, _a("E02"), null)
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(world.ctx, foe, tank, &"test", 10.0, false, events)
	assert_eq(foe.threat.target(), tank.id, "it keeps hitting the shield")
	assert_true(foe.threat.is_forced(world.now + 2.9))
	assert_eq(events.filter(func(e): return e.type == "taunt").size(), 1)


func test_a_hit_with_no_shield_left_taunts_nobody() -> void:
	foe.threat.add(ally.id, 500.0)
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(world.ctx, foe, tank, &"test", 10.0, false, events)
	assert_eq(foe.threat.target(), ally.id)


# --- Earth Shield (the ultimate, was Unbreakable Defense; 2026-12-12) ----------------------

func test_earth_shield_gives_three_shields_to_the_caster_and_two_to_allies() -> void:
	ally.move.place(Vector2i(5, 7)) # 2 tiles: inside its 4
	var far := _hero(Vector2i(12, 12))
	var max_hp := tank.current_stats(world.now).hp
	assert_eq(world.cast(tank, _a("E27"), null), AbilityResolver.Result.OK)
	assert_almost_eq(tank.buffs.shield_total(), max_hp * 0.6, 1.0, "three shields")
	assert_almost_eq(ally.buffs.shield_total(), ally.current_stats(world.now).hp * 0.4, 1.0, "two shields")
	assert_eq(far.buffs.shield_total(), 0.0, "too far")
	assert_eq(_a("E27").display_name, "Earth Shield")


func test_earth_shield_hurts_attackers_only_while_a_shield_holds() -> void:
	world.cast(tank, _a("E27"), null)
	var events: Array[Dictionary] = []
	var before := foe.hp
	AbilityResolver.deal_damage(world.ctx, foe, tank, &"test", 20.0, false, events)
	assert_lt(foe.hp, before, "thrown back")
	# The shields used up: no more damage back.
	AbilityResolver.deal_damage(world.ctx, foe, tank, &"test", 400.0, false, events) # past the 300 of shields
	before = foe.hp
	AbilityResolver.deal_damage(world.ctx, foe, tank, &"test", 5.0, false, events)
	assert_eq(foe.hp, before, "no shield, no thorns")
	events = []
	AbilityResolver.deal_damage(world.ctx, foe, ally, &"test", 20.0, false, events)
	assert_eq(events.filter(func(e): return e.type == "damage" and e.target == foe.id).size(), 0, "only the caster's hits")

func test_earth_armor_is_a_big_defense_boost_that_slows() -> void:
	var def := tank.current_stats(world.now).phys_def
	world.cast(tank, _a("E14"), null)
	assert_eq(tank.current_stats(world.now).phys_def, def + 50.0)
	assert_eq(tank.buffs.step_multiplier(world.now), 2.0, "steps 50% slower")


func test_boulder_shield_absorbs_damage() -> void:
	world.cast(tank, _a("E07"), null)
	assert_true(tank.buffs.has(&"boulder_shield", world.now))
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(world.ctx, foe, tank, &"test", 10.0, false, events)
	assert_eq(_lost(tank), 0.0, "absorbed")


func test_other_earth_abilities_get_no_threat_bonus() -> void:
	for id in ["E03", "E05"]:
		for e in _a(id).effects:
			assert_eq(e.threat_multiplier, 1.0, id)
