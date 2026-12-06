extends GutTest
## The air's gameplay on the host (air physics phase 2): stagger, mist heal, water ripped,
## cut and pinned (AirHostRules).

var world: World
var sim: WorldSim
var hero: Hero
var ally: Hero


func before_each() -> void:
	ContentDB.rules.timing_bars_enabled = false
	ContentDB.rules.party_scaling = false
	world = World.new(ContentDB.zones.values(), ContentDB.rules, 5, &"greenfields", ContentDB.quests)
	hero = world.add_saved_hero(CharacterData.new_character("Zephyr", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"air"]), ContentDB)
	ally = world.add_saved_hero(CharacterData.new_character("Brook", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"water"]), ContentDB)
	sim = world.zone_of(hero.id)
	for e in sim.enemies():
		sim.remove_enemy(e.id)
	hero.move.pos = Vector2(10, 10)
	ally.move.pos = Vector2(10, 11)
	world.step()


func after_each() -> void:
	ContentDB.rules.timing_bars_enabled = true
	ContentDB.rules.party_scaling = true


func _foe(at: Vector2) -> Enemy:
	var d := EnemyDef.new()
	d.id = &"test_firebender"
	d.display_name = "Firebender"
	d.immobile = true
	d.stats = StatBlock.make({Stat.Id.HP: 1000})
	d.aggro_radius = 0
	var e := sim.add_enemy(d, MoveState.tile_of(at))
	e.move.pos = at
	return e


func _channel(e: Actor, at: Vector2) -> void:
	e.casting = {"ability": ContentDB.abilities[&"F12"], "aim": at, "kind": "channel"}


func test_a_push_across_a_close_flame_staggers_its_caster() -> void:
	var foe := _foe(Vector2(13, 10)) # 3 tiles off
	_channel(foe, hero.move.pos)
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A01"], Vector2(12, 10), 0.0)
	assert_true(foe.buffs.has(&"air_staggered", sim.now), "staggered")
	assert_true(foe.casting.is_empty(), "his stream stops")


func test_no_stagger_from_far_or_without_a_push() -> void:
	var far := _foe(Vector2(14, 10)) # 4 tiles off: beyond 3.5
	_channel(far, hero.move.pos)
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A01"], Vector2(12, 10), 0.0)
	assert_false(far.buffs.has(&"air_staggered", sim.now), "too far")
	var near := _foe(Vector2(12, 9))
	_channel(near, hero.move.pos)
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A06"], Vector2(11, 10), 0.0) # Vortex: a spin
	assert_false(near.buffs.has(&"air_staggered", sim.now), "spin never turns fire back")


## A boss winding up its flame breath: a push blows the fire back (shorter, narrower
## cone) instead of interrupting it (2026-12-06, user).
func _breathing_drake(at: Vector2, aim: Vector2) -> Enemy:
	var d: EnemyDef = ContentDB.enemies[&"sunscale_drake"].duplicate()
	d.aggro_radius = 0
	d.immobile = true
	var e := sim.add_enemy(d, MoveState.tile_of(at))
	e.move.pos = at
	e.casting = {"ability": ContentDB.abilities[&"sunfire_breath"], "aim": aim, "kind": "windup",
			"start": sim.now, "end": sim.now + 0.3, "target": -1, "bonus": 1.0}
	return e


func test_a_push_blows_a_boss_breath_back() -> void:
	var drake := _breathing_drake(Vector2(13, 10), Vector2(8, 10))
	var full: float = ContentDB.abilities[&"sunfire_breath"].hitbox.reach
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A01"], Vector2(12, 10), 0.0)
	assert_false(drake.casting.is_empty(), "the breath still comes")
	assert_true(drake.casting.get("deflected", false), "blown back")
	var ab: AbilityDef = drake.casting.ability
	assert_almost_eq(ab.hitbox.reach, full * AirHostRules.DEFLECT_REACH, 0.001, "shorter")
	assert_almost_eq(ContentDB.abilities[&"sunfire_breath"].hitbox.reach, full, 0.001, "the ability itself unchanged")
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A01"], Vector2(12, 10), 0.0)
	assert_almost_eq((drake.casting.ability as AbilityDef).hitbox.reach, full * AirHostRules.DEFLECT_REACH, 0.001, "only once")


func test_a_blown_back_breath_misses_what_it_would_have_reached() -> void:
	# The hero 4 tiles in front of the drake (inside 5.3, outside 5.3 x 0.45).
	ally.move.pos = Vector2(10, 14)
	var drake := _breathing_drake(Vector2(13, 10), Vector2(8, 10))
	hero.move.pos = Vector2(9.6, 10)
	var hp := hero.hp
	AirHostRules.deflect(sim, drake, hero)
	for i in 10:
		world.step()
	assert_true(drake.casting.is_empty(), "it went off")
	assert_eq(hero.hp, hp, "out of the shortened cone")


func test_a_push_on_ally_water_heals_the_caster_and_the_waterbender() -> void:
	sim.set_stance(ally, "Water", 1)
	ally.stance_water = 24
	hero.hp = 10.0
	ally.hp = 10.0
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A01"], Vector2(10, 12), 0.0)
	var want := roundf(0.25 * ContentDB.rules.tier_heal_base[ContentDB.abilities[&"A01"].tier - 1])
	assert_almost_eq(hero.hp, 10.0 + want, 0.01, "the caster")
	assert_almost_eq(ally.hp, 10.0 + want, 0.01, "the waterbender")
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A07"], Vector2(10, 11), 0.0) # Stolen Breath: starve
	assert_almost_eq(ally.hp, 10.0 + want, 0.01, "starve never heals allies")


func test_spin_rips_enemy_water_and_keeps_him_out_of_water_stances() -> void:
	# a duel makes the waterbender hostile to the caster
	ally.duel_with = hero.id
	hero.duel_with = ally.id
	ally.duel_live = true
	hero.duel_live = true
	sim.set_stance(ally, "Water", 1)
	ally.stance_water = 24
	var pouch := ally.water
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A06"], ally.move.pos, 0.0)
	assert_eq(ally.stance_water, 0)
	assert_eq(ally.stance, 0, "out of the stance")
	assert_eq(ally.water, mini(pouch + 24, ContentDB.rules.water_pouch_capacity), "the water back in the pouch")
	assert_eq(sim._water_stance_refusal(ally, "Water", 1), "water_ripped", "can't take a Water stance for a while")


func test_pressure_lock_pins_water_only_below_the_casters_air_mastery() -> void:
	sim.set_stance(ally, "Water", 1)
	ally.stance_water = 24
	Mastery.add_permanent(hero, "Air", 600.0 - Mastery.permanent(hero, "Air"))
	hero.refresh_stats()
	AirHostRules.on_cast(sim, hero, ContentDB.abilities[&"A18"], ally.move.pos, Mastery.total(hero, "Air", sim.now))
	assert_eq(ally.stance_water, 0, "Water Mastery below the caster's Air Mastery: pinned")


func test_area_follows_the_mastery() -> void:
	var a0 := AirHostRules.area(&"A01", 0.0, Vector2.ZERO, Vector2(1, 0))
	var a1 := AirHostRules.area(&"A01", 1000.0, Vector2.ZERO, Vector2(1, 0))
	assert_almost_eq(float(a0.reach), 30.0 / 16.0, 1e-4)
	assert_gt(float(a1.reach), float(a0.reach))
	assert_true(AirHostRules.covers(a0, Vector2(1.5, 0), 0.3))
	assert_false(AirHostRules.covers(a0, Vector2(0, 1.5), 0.3), "outside the palm's arc")
