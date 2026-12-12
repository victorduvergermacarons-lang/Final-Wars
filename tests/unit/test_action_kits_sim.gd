extends GutTest
## The host side of the Hades-style kits (2026-11-22): instant hero combat, attacks
## without a target, Stone Skin's stacks, Air's wind charges, Raise Pillar's height
## from the hold and Stone Fist sliding the pillar.

var world: World
var sim: WorldSim
var hero: Hero
var wolf: Enemy


func before_each() -> void:
	ContentDB.rules.action_combat = true
	world = World.new(ContentDB.zones.values(), ContentDB.rules, 5, &"town", ContentDB.quests)
	hero = world.add_saved_hero(CharacterData.new_character("Kit", ContentDB.heroes[&"adventurer"]), ContentDB)
	for id in [&"F01", &"W02", &"E02", &"E03", &"E25", &"A01", &"A03", &"A05", &"W25", &"W26"]:
		hero.mastered[id] = ContentDB.abilities[id]
	sim = world.zone_of(hero.id)
	hero.move.place(Vector2i(6, 7))
	hero.face(Vector2i.RIGHT)
	hero.mana = hero.current_stats(0.0).mana
	world.step()


func after_each() -> void:
	ContentDB.rules.action_combat = false


func _cast(id: StringName, aim: Vector2, charge := 0.0) -> Array:
	var intent := {"type": "cast", "ability": id, "target": -1, "aim": aim}
	if charge > 0.0:
		intent.charge = charge
	world.submit(hero.id, intent)
	return world.step()


func _wolf_at(offset: Vector2i) -> Enemy:
	wolf = sim.add_enemy(ContentDB.enemies[&"wolf"], hero.tile() + offset)
	wolf.threat.add(hero.id, 1.0)
	return wolf


static func _of(events: Array, type: String) -> Array:
	return events.filter(func(e): return e.type == type)


func test_hero_attacks_go_off_at_once_with_a_short_gcd() -> void:
	_wolf_at(Vector2i(1, 0))
	var hp := wolf.hp
	_cast(&"F01", wolf.move.pos)
	assert_true(hero.casting.is_empty(), "no bar, cast time or wind-up")
	assert_lt(wolf.hp, hp, "the punch landed without a target")
	assert_almost_eq(hero.cooldowns.gcd_remaining(world.now), ContentDB.rules.action_gcd_seconds - 0.05, 0.06)


func test_the_fire_kick_pauses_the_combo() -> void:
	# 2026-12-05 (user): after Punch, Punch, Kick, a pause before punching again.
	hero.mastered[&"F02"] = ContentDB.abilities[&"F02"]
	_wolf_at(Vector2i(1, 0))
	_cast(&"F02", wolf.move.pos)
	var lock := float(ContentDB.abilities[&"F02"].locks_cooldowns[&"F01"])
	assert_gte(lock, 1.0, "a pause of a second or more")
	assert_almost_eq(hero.cooldowns.ability_remaining(&"F01", world.now), lock - 0.05, 0.06, "the punch waits")
	assert_almost_eq(hero.cooldowns.ability_remaining(&"F02", world.now), lock - 0.05, 0.06, "and the kick")
	world.advance(lock)
	assert_eq(hero.cooldowns.ability_remaining(&"F01", world.now), 0.0, "then the combo can start again")


func test_a_punch_does_not_pause_the_combo() -> void:
	_wolf_at(Vector2i(1, 0))
	_cast(&"F01", wolf.move.pos)
	assert_lt(hero.cooldowns.ability_remaining(&"F01", world.now), 0.5)


## Water in the stance of its kit mode (1 the rope, 2 the hoop), full.
func _water(n: int) -> void:
	hero.stance_tree = "Water"
	hero.stance = n
	hero.stance_water = WaterBending.full(n)


func test_water_whip_throws_the_rope_at_its_target() -> void:
	# Targeted again since the merge with the water physics (the rope flies to a
	# target; the kit picks the enemy nearest the aim).
	_wolf_at(Vector2i(3, 0))
	_water(1)
	var hp := wolf.hp
	world.submit(hero.id, {"type": "cast", "ability": &"W02", "target": wolf.id, "aim": wolf.move.pos})
	world.step()
	world.advance(0.6)
	assert_lt(wolf.hp, hp, "the rope lands")


func test_stone_skin_stacks_a_shield_each_press() -> void:
	# 2026-12-12 (the user's Earth plan): a shield of 20% of max health per press, up to
	# three, and no defense bonus.
	var base := hero.current_stats(world.now).phys_def
	var max_hp := hero.current_stats(world.now).hp
	_cast(&"E02", hero.move.pos)
	var one := hero.buffs.shield_total()
	for i in 3:
		world.advance(0.4)
		_cast(&"E02", hero.move.pos)
	assert_almost_eq(one, max_hp * 0.2, 1.0, "one press: a fifth of max health")
	assert_almost_eq(hero.buffs.shield_total(), max_hp * 0.6, 1.0, "three presses (a fourth adds nothing)")
	assert_eq(hero.buffs.stacks(&"stone_skin", world.now), 3)
	assert_eq(hero.current_stats(world.now).phys_def, base, "no defense bonus")

func test_air_step_dashes_and_fills_a_wind_charge() -> void:
	# A dash again (2026-12-01, user), 3 charges; it still fills a wind charge.
	var start := hero.move.pos
	_cast(&"A03", hero.move.pos + Vector2(5, 0))
	world.advance(0.5)
	assert_gt(hero.move.pos.x - start.x, 1.0, "dashed")
	# PT-46 (2026-12-08 playtest): a little further, 2.2 tiles (1.7).
	assert_almost_eq(hero.move.pos.x - start.x, 2.2, 0.05, "2.2 tiles")
	assert_almost_eq(ContentDB.abilities[&"A03"].hitbox.reach, 2.2, 0.001, "aimed at its full 2.2 tiles")
	assert_true(hero.air_move.is_empty(), "no glide movement")
	assert_eq(hero.element_points, 1)


func test_air_palm_spends_the_charges_for_more_damage_and_a_stun() -> void:
	_wolf_at(Vector2i(1, 0))
	var hp := wolf.hp
	_cast(&"A01", wolf.move.pos)
	var plain := hp - wolf.hp
	world.advance(4.5)
	wolf.hp = hp
	wolf.move.place(hero.tile() + Vector2i(1, 0))
	hero.element_points = 3
	_cast(&"A01", wolf.move.pos)
	assert_eq(hero.element_points, 0, "all spent")
	assert_gt(hp - wolf.hp, plain * 1.5, "+30% per charge")
	assert_true(wolf.buffs.has(&"wind_stun", world.now), "a full spend stuns")


func test_raise_pillar_grows_with_the_hold() -> void:
	var t := hero.tile() + Vector2i(1, 0)
	var ground := sim.grid.height_at(t)
	_cast(&"E03", Vector2(t), 1.3)
	assert_eq(sim.grid.height_at(t), ground + 3, "1 level + 1 per 0.6 s held")


func test_stone_fist_slides_your_pillar_five_tiles() -> void:
	var t := hero.tile() + Vector2i(1, 0)
	var ground := sim.grid.height_at(t)
	_cast(&"E03", Vector2(t))
	assert_eq(sim.grid.height_at(t), ground + 3, "3 levels (2026-12-12)")
	world.advance(0.3)
	_cast(&"E25", Vector2(t) + Vector2(1, 0))
	world.advance(1.0)
	assert_eq(sim.grid.height_at(t), ground, "it left its tile")
	var moved := false
	for i in range(2, 8):
		var s := hero.tile() + Vector2i(i, 0)
		if sim.grid.in_bounds(s) and sim.changed_terrain().any(func(c): return c[0] == s):
			moved = true
	assert_true(moved, "it stands further along now")


func test_stone_fist_lands_where_it_is_aimed_all_eight_ways() -> void:
	# PT-15 (2026-12-08 playtest: "always goes left"): the hit, the look's flight and
	# the hero's turn all follow the aim, in each of the eight directions.
	var start := hero.tile()
	for d in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
			Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]:
		world.advance(1.3) # its 1.2 s cooldown (2026-12-12)
		hero.move.place(start)
		var dir := Vector2(d).normalized()
		var foe := sim.add_enemy(ContentDB.enemies[&"wolf"], start + d)
		foe.move.pos = hero.move.pos + dir * 1.0
		var other := sim.add_enemy(ContentDB.enemies[&"wolf"], start - d)
		other.move.pos = hero.move.pos - dir * 1.0
		var hp := foe.hp
		var hp_other := other.hp
		var events := _cast(&"E25", hero.move.pos + dir * 1.4)
		assert_lt(foe.hp, hp, "the wolf aimed at %s is hit" % d)
		assert_eq(other.hp, hp_other, "not the one behind (%s)" % d)
		var casts := _of(events, "cast").filter(func(e): return e.has("earth"))
		assert_eq(casts.size(), 1, "the cast carries its look")
		if casts.size() == 1:
			var look: Dictionary = casts[0].earth
			var flies: Vector2 = (look.to - look.from).normalized()
			assert_almost_eq(flies.angle_to(dir), 0.0, 0.05, "the rock flies %s" % d)
		assert_almost_eq(angle_difference(hero.facing_angle, dir.angle()), 0.0, 0.05, "the hero turns %s" % d)
		sim.remove_enemy(foe.id)
		sim.remove_enemy(other.id)


func test_the_earth_punch_art_punches_toward_the_facing() -> void:
	# PT-15: the earth_punch sheet's south-east, east and north-west rows punched to
	# the screen's left; they show the south-west, west and north-east rows mirrored.
	var art: CreatureArtDef = load("res://content/heroes/pl01_art.tres")
	for pair in [["se", "sw"], ["e", "w"], ["nw", "ne"]]:
		var pick := art.mirrored({"anim": "earth_punch", "dir": pair[0], "frame": 3})
		assert_eq(pick.dir, pair[1], "%s drawn from %s" % pair)
		assert_true(pick.get("flip", false), "%s mirrored" % pair[0])
	for dir in ["sw", "w", "ne", "s", "n"]:
		assert_false(art.mirrored({"anim": "earth_punch", "dir": dir, "frame": 3}).get("flip", false), dir)


func test_ice_mode_abilities_work() -> void:
	_wolf_at(Vector2i(1, 0))
	_water(2)
	var hp := wolf.hp
	_cast(&"W26", hero.move.pos)
	world.advance(0.4) # the ring lands on the bench's frames (out + 2) since the Water bench port
	assert_lt(wolf.hp, hp, "Frost Ring hits around you")
	assert_true(wolf.buffs.has(&"water_frost_slow", world.now), "and chills")
	var from := hero.move.pos
	world.advance(0.5)
	_cast(&"W25", from + Vector2(0, 4))
	world.advance(0.6)
	assert_gt(hero.move.pos.distance_to(from), 2.0, "Ice Slide dashes")


func test_mana_costs_are_scaled_once() -> void:
	# User, 2026-11-29: a quarter of every mana cost in the game (default_rules.tres).
	var shipped: CombatRules = ResourceLoader.load("res://content/rules/default_rules.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	assert_eq(shipped.mana_cost_scale, 0.25)
	var dart: AbilityDef = ContentDB.abilities[&"F03"]
	var base := dart.mana_cost
	ContentDB.rules.mana_cost_scale = 0.25
	ContentDB._scale_mana_costs()
	ContentDB._scale_mana_costs() # a reload never scales twice
	assert_almost_eq(dart.mana_cost, base * 0.25, 0.001)
	ContentDB.rules.mana_cost_scale = 1.0
	ContentDB._scale_mana_costs()
	assert_almost_eq(dart.mana_cost, base, 0.001)


func test_the_stance_button_s_pose_is_seen_by_everyone() -> void:
	hero.element = &"fire"
	world.submit(hero.id, {"type": "pose", "mode": "Blaze"})
	world.step()
	assert_eq(hero.anim.act, &"pose:Blaze")
	world.submit(hero.id, {"type": "pose", "mode": "Ice"})
	var events := world.step()
	assert_eq(hero.anim.act, &"pose:Blaze", "not a Fire mode: refused")


