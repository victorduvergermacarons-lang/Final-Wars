extends GutTest
## The Earth Golem (the Silent Shaft's boss, Act I rework 2026-12-09): asleep as
## rubble until a hero comes near or hits it; then every 20 s it turns to still
## stone (Patience: stunned, a fifth of the damage, melee thrown back); below 60%
## Hollowed Wyrmlings climb out of the floor cracks; below 25% it enrages. It
## stomps heroes who crowd it and walls off heroes far away. A wipe sends it back
## to the start of its phase; its death ends the fight.

const ContentDBScript := preload("res://autoload/content_db.gd")

var db
var rules: CombatRules
var sim: WorldSim
var heroes: Array[Hero] = []


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func before_each() -> void:
	rules = db.rules.duplicate()
	rules.timing_bars_enabled = false
	sim = WorldSim.new(db.zones[&"silent_shaft"], rules, 7)
	heroes.clear()


## `n` very sturdy heroes in the chamber, at the door (out of its wake radius).
func _party(n: int, at := Vector2i(49, 14)) -> void:
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 1.0e7, Stat.Id.MANA: 100, Stat.Id.JUMP: 2})
	for i in n:
		var h := sim.add_hero(hd)
		h.display_name = "H%d" % i
		h.move.place(sim.find_free_tile_near(at + Vector2i(0, i)))
		heroes.append(h)
	sim.step()


func _enc() -> BossEncounter:
	return sim.encounter


func _boss() -> Enemy:
	return _enc().boss(sim)


func _hit(target: Enemy, amount: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for h in heroes:
		AbilityResolver.deal_damage(sim.ctx, h, target, &"S01", amount / heroes.size(), false, events)
	sim._emit_resolved(events)
	return events


func _events(seconds: float) -> Array:
	return sim.advance(seconds)


func _wake() -> void:
	_hit(_boss(), 1.0)
	_events(0.2)
	_events(_enc().def.wake_seconds + 0.1)


func _to_fraction(f: float) -> Array:
	var b := _boss()
	_hit(b, b.hp - roundf(b.stats.hp * f) + 1.0)
	return sim.advance(0.1)


func test_the_encounter_finds_its_golem() -> void:
	assert_not_null(_enc())
	assert_eq(_boss().def.id, &"earth_golem")
	assert_true(_boss().def.elite and _boss().def.dungeon_boss)
	assert_eq(_boss().level, 20)
	assert_true(_boss().dormant, "it lies asleep")
	for id in [&"foreman", &"grey_heart", &"grey_husk", &"grey_overseer", &"human_husk"]:
		assert_false(db.enemies.has(id), "%s is gone" % id)


func test_it_sleeps_until_a_hero_comes_near() -> void:
	_party(1, Vector2i(48, 14))
	_events(1.0)
	assert_true(_boss().dormant, "8 tiles off: still asleep")
	heroes[0].move.place(Vector2i(54, 14))
	var events := _events(0.5)
	assert_false(_boss().dormant)
	assert_true(events.any(func(e): return e.type == "boss_wake"))
	assert_gt(_boss().busy_until, sim.now - 0.5, "it rises before it fights")


func test_hitting_it_wakes_it() -> void:
	_party(1)
	_hit(_boss(), 5.0)
	var events := _events(0.3)
	assert_false(_boss().dormant)
	assert_true(events.any(func(e): return e.type == "boss_wake"))


func test_patience_every_twenty_seconds() -> void:
	_party(1)
	_wake()
	var events := []
	for i in 300: # 20 s, then it waits for a punch to finish
		events = _events(0.1)
		if events.any(func(e): return e.type == "boss_patience"):
			break
	assert_true(events.any(func(e): return e.type == "boss_patience"))
	var b := _boss()
	assert_true(b.buffs.is_stunned(sim.now), "still stone")
	var hp := b.hp
	_hit(b, 100.0)
	assert_between(hp - b.hp, 1.0, 21.0, "about a fifth of the damage gets through")


func test_patience_throws_melee_back() -> void:
	_party(1, Vector2i(55, 14))
	_wake()
	for i in 300:
		if _boss().buffs.has(&"golem_patience", sim.now):
			break
		_events(0.1)
	assert_true(_boss().buffs.has(&"golem_patience", sim.now))
	var h := heroes[0]
	var hp := h.hp
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(sim.ctx, h, _boss(), &"S01", 100.0, false, events, "", 1.0, true)
	sim._emit_resolved(events)
	assert_lt(h.hp, hp, "the blow comes back")


func test_adds_climb_out_of_the_cracks_in_phase_two() -> void:
	_party(1)
	_wake()
	_to_fraction(0.55)
	assert_eq(_enc().phase, 2)
	var events := _events(3.0)
	var adds: Array = []
	for e in events:
		if e.type == "boss_adds":
			adds.append_array(e.adds)
	assert_gt(adds.size(), 0)
	var add := sim.get_actor(adds[0]) as Enemy
	assert_eq(add.def.id, &"hollowed_wyrmling")
	var near_crack := false
	for c in _enc().def.crack_tiles:
		if add.tile().distance_to(c) <= 2.5:
			near_crack = true
	assert_true(near_crack, "out of a floor crack")


func test_it_enrages_below_a_quarter() -> void:
	_party(1)
	_wake()
	_to_fraction(0.2)
	assert_eq(_enc().phase, 3)
	assert_true(_boss().buffs.has(&"golem_fury", sim.now))


func test_stomp_when_crowded() -> void:
	_party(2, Vector2i(55, 13))
	_wake()
	var events := _events(3.0)
	assert_true(events.any(func(e): return e.type == "cast" and e.get("ability", &"") == &"golem_stomp"))


func test_wall_against_a_far_hero() -> void:
	_party(1)
	_wake()
	var wall: Array = []
	for i in 80: # keep the hero at range
		heroes[0].move.place(Vector2i(49, 14))
		_boss().move.place(Vector2i(56, 14))
		wall.append_array(_events(0.1).filter(func(e): return e.type == "boss_wall"))
	assert_false(wall.is_empty(), "a wall between it and the hero at range")
	assert_eq(BossEncounter.wall_tiles(Vector2i(56, 14), Vector2i(49, 14)),
			[Vector2i(54, 15), Vector2i(54, 14), Vector2i(54, 13)] as Array[Vector2i])


func test_a_wipe_resets_it_to_its_phase() -> void:
	_party(1)
	_wake()
	_to_fraction(0.5)
	_enc().on_wipe(sim)
	assert_eq(_boss().hp, roundf(_boss().stats.hp * 0.6))


func test_its_death_ends_the_fight_and_caedan_comes() -> void:
	_party(1)
	_wake()
	_hit(_boss(), _boss().hp * 10.0 + 1.0e6)
	var events := _events(0.2)
	assert_true(_enc().defeated)
	assert_true(events.any(func(e): return e.type == "boss_defeated"))
	assert_true(sim.npcs().any(func(n): return n.def.id == &"caedan_shaft"))


func test_party_scaling() -> void:
	_party(4)
	var b := _boss()
	assert_almost_eq(b.stats.hp, roundf(b.def.stats.hp * (1.0 + 0.45 * 3)), 1.0)
