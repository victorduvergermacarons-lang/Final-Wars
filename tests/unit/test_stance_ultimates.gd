extends GutTest
## The two stances per element and their ultimates (2026-11-28): ultimates keep
## their timing bar while combat is instant, held channels, toggles, hovering over
## water and holes, immunity with reflect, the tornado's aura, chained lightning,
## the mass revive, the freeze, the seismic blast and the sinkhole.

const ContentDBScript := preload("res://autoload/content_db.gd")

var db
var world: WorldSim
var hero: Hero
var foe: Enemy
var hd: HeroDef


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func before_each() -> void:
	var rules: CombatRules = db.rules.duplicate()
	rules.out_of_combat_hp_regen_percent = 0.0
	rules.out_of_combat_mana_regen_percent = 0.0
	rules.in_combat_mana_regen_percent = 0.0
	rules.in_combat_hp_regen_percent = 0.0
	rules.party_scaling = false
	rules.action_combat = true
	rules.timing_bars_enabled = true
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
	foe = world.add_enemy(_dummy(), Vector2i(6, 5))
	hd = HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 500, Stat.Id.MAG_ATK: 10, Stat.Id.PHYS_ATK: 10,
			Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	world.step()


func _dummy() -> EnemyDef:
	var def := EnemyDef.new()
	def.id = &"dummy"
	def.stats = StatBlock.make({Stat.Id.HP: 2000})
	def.aggro_radius = 0
	return def


func _a(id: String) -> AbilityDef:
	return db.abilities[StringName(id)]


## In the Water stance of a kit mode (1 the rope, 2 the hoop), full of water.
func _water(n: int) -> void:
	hero.stance_tree = "Water"
	hero.stance = n
	hero.stance_water = WaterBending.full(n)


func _lost(actor: Actor) -> float:
	return actor.current_stats(world.now).hp - actor.hp


func test_an_ultimate_keeps_its_timing_bar_while_combat_is_instant() -> void:
	world.cast(hero, _a("F18"), hero)
	assert_eq(hero.casting.get("kind"), "timing", "Combustion Blast waits for its bar")
	hero.casting = {}
	world.advance(0.3)
	world.cast(hero, _a("F01"), null, Vector2(6, 5))
	assert_true(hero.casting.is_empty(), "an ordinary attack still goes off at once")
	assert_gt(_lost(foe), 0.0)


func test_every_ultimate_has_a_bar_and_a_cooldown() -> void:
	for id in ["F18", "F17", "W23", "W13", "E27", "E20", "A15", "A26"]:
		var a := _a(id)
		assert_true(a.ultimate, id)
		assert_not_null(a.timing_bar, "%s has a timing bar" % id)
		assert_gt(a.cooldown_seconds, 10.0, id)


func test_a_held_stream_lasts_while_held_and_ends_when_let_go() -> void:
	world.cast(hero, _a("F12"), null, Vector2(9, 5))
	assert_eq(hero.casting.get("kind"), "channel", "Fire Stream channels")
	world.advance(1.0)
	var mid := _lost(foe)
	assert_gt(mid, 0.0, "it burns while held")
	world.submit(hero.id, {"type": "cancel_cast"})
	world.step()
	assert_true(hero.casting.is_empty(), "letting go ends it")
	world.advance(1.0)
	assert_eq(_lost(foe), mid, "nothing more once let go")


func test_jet_propulsion_flies_until_turned_off() -> void:
	# Held on L3 / Shift since 2026-11-30 (user): it flies until cast again (let go),
	# then lands with its burst.
	hero.mastered[&"F11"] = _a("F11")
	hero.mana = 9999.0
	world.cast(hero, _a("F11"), hero)
	assert_true(hero.buffs.is_flying(world.now), "flying")
	world.advance(3.2)
	assert_true(hero.buffs.is_flying(world.now), "still flying after the old 3 s")
	var scorched := _lost(foe) # the jets scorch what is below them (playtest 2026-12-08)
	world.submit(hero.id, {"type": "cast", "ability": &"F11", "target": hero.id})
	world.step()
	world.step()
	assert_false(hero.buffs.is_flying(world.now), "turned off: down at once")
	assert_eq(_lost(foe), scorched, "turned off by hand: no burst (2026-11-30)")


func test_jet_propulsion_bursts_when_its_mana_runs_out() -> void:
	hero.mastered[&"F11"] = _a("F11")
	hero.mana = 9999.0
	world.cast(hero, _a("F11"), hero)
	hero.mana = 0.0
	world.advance(0.2)
	assert_false(hero.buffs.is_flying(world.now), "out of mana: down")
	assert_gt(_lost(foe), 0.0, "with its burst around")


func test_hovering_crosses_water_and_holes_and_lands_on_ground_after() -> void:
	var g := world.grid
	var water := Vector2i(7, 7)
	g.set_tile(water, 0, false)
	g.set_water(water, true)
	var hole := Vector2i(8, 7)
	g.remove_tile(hole)
	assert_true(Mover.blocks(g, water, 0, 2, false), "water stops a walker")
	assert_false(Mover.blocks(g, water, 0, 2, false, 1, false, false, true), "a hovering unit crosses it")
	assert_false(Mover.blocks(g, hole, 0, 2, false, 1, false, false, true), "and holes")
	assert_true(Mover.blocks(g, Vector2i(-1, 7), 0, 2, false, 1, false, false, true), "never the map's outside")
	hero.buffs.apply(db.buffs[&"air_scooter"], world.now)
	hero.move.place(water)
	world.step()
	assert_eq(hero.tile(), water, "hovering over the water")
	hero.buffs.remove(&"air_scooter")
	world.step()
	assert_ne(hero.tile(), water, "the hover ends: set on the nearest ground")


func test_unbreakable_defense_takes_nothing_and_throws_half_back() -> void:
	world.cast(hero, _a("E27"), hero)
	hero.casting = {}
	hero.buffs.apply(db.buffs[&"unbreakable"], world.now, 0.0, hero.id)
	var hp := hero.hp
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(world.ctx, foe, hero, &"bite", 40.0, false, events)
	assert_eq(hero.hp, hp, "no damage taken")
	assert_eq(_lost(foe), 20.0, "half of it back at the attacker")
	world.advance(3.1)
	AbilityResolver.deal_damage(world.ctx, foe, hero, &"bite", 40.0, false, events)
	assert_lt(hero.hp, hp, "3 s later it's over")


func test_the_air_scooter_falls_off_when_hit_and_fills_wind_charges() -> void:
	world.cast(hero, _a("A09"), hero)
	assert_true(hero.buffs.has(&"air_scooter", world.now))
	world.advance(4.1)
	assert_eq(hero.element_points, 2, "a wind charge every 2 s")
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(world.ctx, foe, hero, &"bite", 5.0, false, events)
	assert_false(hero.buffs.has(&"air_scooter", world.now), "a hit knocks you off")
	assert_true(AirMove.mode(hero, world.now).is_empty(), "and the ride ends (air physics)")


func test_the_tornado_pulls_enemies_in_and_hurts_them() -> void:
	foe.move.place(Vector2i(9, 5))
	hero.buffs.apply(db.buffs[&"tornado"], world.now, 0.0, hero.id)
	var d0 := foe.move.pos.distance_to(hero.move.pos)
	world.advance(1.2)
	assert_lt(foe.move.pos.distance_to(hero.move.pos), d0, "pulled toward you")
	assert_gt(_lost(foe), 0.0, "and hurt")
	world.advance(5.0)
	var hp := foe.hp
	world.advance(1.0)
	assert_eq(foe.hp, hp, "it lasts 5 s")


func test_lightning_ricochets_to_nearby_enemies() -> void:
	var b := world.add_enemy(_dummy(), Vector2i(8, 5))
	var c := world.add_enemy(_dummy(), Vector2i(10, 6))
	var far := world.add_enemy(_dummy(), Vector2i(14, 14))
	world.rules.timing_bars_enabled = false
	world.cast(hero, _a("F17"), foe)
	assert_gt(_lost(foe), 0.0)
	assert_eq(_lost(b), 0.0, "the ricochet comes a moment later (2026-11-29)")
	world.advance(0.1)
	assert_gt(_lost(b), 0.0, "first jump")
	assert_eq(_lost(c), 0.0, "one hop at a time")
	world.advance(0.1)
	assert_gt(_lost(c), 0.0, "second jump")
	assert_eq(_lost(far), 0.0, "too far to jump to")


func test_tidal_resurgence_revives_fallen_allies_around_you() -> void:
	var friend := world.add_hero(hd)
	friend.move.place(Vector2i(7, 6))
	friend.hp = 0.0
	friend.die()
	world.rules.timing_bars_enabled = false
	_water(1)
	world.cast(hero, _a("W23"), hero)
	# Since the Water bench port (2026-12-06) a wave rolls to them first and the ally stands
	# up as the water lets go (about 1.5 s after it arrives).
	assert_false(friend.alive, "not at once")
	world.advance(4.0)
	assert_true(friend.alive, "back on their feet")
	assert_gt(friend.hp, 0.0)


func test_ice_prison_freezes_enemies_around_you() -> void:
	var far := world.add_enemy(_dummy(), Vector2i(12, 5))
	world.rules.timing_bars_enabled = false
	_water(2)
	world.cast(hero, _a("W13"), hero)
	world.advance(0.3) # the hoop flares first (the bench's 10 frames + 4)
	assert_true(foe.buffs.is_stunned(world.now), "frozen")
	assert_false(far.buffs.is_stunned(world.now), "out of reach")


func test_seismic_blast_heaves_the_tiles_in_front_and_stuns() -> void:
	foe.move.place(Vector2i(7, 5))
	world.rules.timing_bars_enabled = false
	world.cast(hero, _a("E20"), null, Vector2i(7, 5))
	assert_eq(world.grid.height_at(Vector2i(7, 5)), 0, "the cracks rumble first (earth bench: 1 s)")
	assert_false(foe.buffs.is_stunned(world.now))
	world.advance(1.05)
	assert_eq(world.grid.height_at(Vector2i(7, 5)), 1, "the ground heaves up")
	assert_true(foe.buffs.is_stunned(world.now), "stunned")
	assert_gt(_lost(foe), 0.0)
	world.advance(1.0)
	assert_eq(world.grid.height_at(Vector2i(7, 5)), 0, "and back down")


func test_the_sinkhole_holds_enemies_in_place() -> void:
	foe.move.place(Vector2i(7, 5))
	world.cast(hero, _a("E06"), null, Vector2(7, 5))
	assert_false(foe.buffs.is_rooted(world.now), "the tile rumbles first (earth bench: 0.47 s)")
	world.advance(0.5)
	assert_true(foe.buffs.is_rooted(world.now), "stuck")
	world.advance(2.1)
	assert_false(foe.buffs.is_rooted(world.now), "for 2 s")


func test_a_growing_cone_gets_longer_and_wider() -> void:
	var small := _a("E11").sized(0.4)
	assert_lt(small.hitbox.reach, _a("E11").hitbox.reach)
	assert_lt(small.hitbox.angle, _a("E11").hitbox.angle)
