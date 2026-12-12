extends GutTest
## The first ~30 tree abilities (Milestone 3 §5): their behavior files load
## through ContentDB, every one can be cast and does what its sheet row says.

const ContentDBScript := preload("res://autoload/content_db.gd")
const FIRST := ["F01", "F02", "F03", "F04", "F05", "F06", "F07", "F08", "F09", "F22",
		"F10", "F11", "F12", "F14", "F15", "F16", "F18", "F23", # fire physics, 2026-11-28
		"F21", # Solar Zenith, a self buff (2026-11-28)
		"W01", "W02", "W03", "W04", "W05", "W06", "W07", "W08", "W09",
		"A01", "A02", "A03", "A05", "E01", "E02", "E03", "E04", "E05",
		"S01", "S04", "B01", "B02", "H01", "H02", "E25", "W25", "W26",
		# 2026-11-28: the second stances and the ultimates
		"F17", "W13", "W23", "E06", "E27", "E11", "E20", "E26",
		"A09", "A10", "A12", "A13", "A24", "A25", "A26",
		# air physics, 2026-11-30: the rest of Air
		"A04", "A06", "A07", "A11", "A14", "A15", "A16", "A17", "A18", "A19", "A20", "A22"]
## Built later for tanking (2026-11-17, tests/unit/test_earth_tanking.gd).
const EARTH_TANKING := ["E07", "E08", "E14", "E15", "W12"] # E02 Stone Skin is in FIRST; W12 built 2026-11-25
## Built by the Water bench port (2026-12-06; their shapes: tests/unit/test_water_bench.gd).
const WATER_BENCH := ["W11", "W17", "W19", "W20", "W21", "W27", "W28", "W29", "W30", "W31", "W32", "W33", "W34"]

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
	rules.timing_bars_enabled = false # these tests check effects; test_timing_bar.gd checks bars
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
	var def := EnemyDef.new()
	def.id = &"dummy"
	def.stats = StatBlock.make({Stat.Id.HP: 2000})
	def.aggro_radius = 0
	foe = world.add_enemy(def, Vector2i(6, 5))
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 500, Stat.Id.MAG_ATK: 10, Stat.Id.PHYS_ATK: 10,
			Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	# Water to bend (the Water Pouch and the Water stance 1 rope, 2026-11-26).
	hero.bag.add(ContentDB.items[Hero.WATER_POUCH])
	hero.water = 200
	hero.stance_water = 24
	world.step()
	foe.face(Vector2i(-1, 0))


func _a(id: String) -> AbilityDef:
	return db.abilities[StringName(id)]


func _lost(actor: Actor) -> float:
	return actor.current_stats(world.now).hp - actor.hp


func test_the_first_abilities_are_implemented_and_the_rest_are_not() -> void:
	var built: Array = FIRST + EARTH_TANKING + WATER_BENCH
	for id in built:
		assert_true(_a(id).implemented, id)
	var others: Array = db.tree.ids().filter(func(id): return not String(id) in built)
	assert_eq(others.size(), 166 - built.size())
	for id in others:
		assert_false(db.abilities[StringName(id)].implemented, String(id))


func test_behavior_keeps_sheet_numbers() -> void:
	var fireball := _a("F07")
	assert_eq(fireball.display_name, "Fireball")
	assert_eq(fireball.cooldown_seconds, 8.0, "cooldown from the sheet")
	assert_eq(fireball.tree, "Fire")
	assert_eq(fireball.tier, 4, "stance 4 since the stance rework")


func test_every_first_ability_can_be_cast() -> void:
	for id in FIRST:
		before_each()
		var a := _a(id)
		var target: Actor = foe
		var aim: Variant = null
		if a.target == AbilityDef.TargetType.ALLY or a.target == AbilityDef.TargetType.SELF:
			target = hero
		if a.targeting == AbilityDef.TargetingMode.GROUND:
			target = null
			aim = Vector2(7, 5) if id != "F05" else Vector2(5, 8)
		elif a.targeting == AbilityDef.TargetingMode.SKILLSHOT:
			aim = Vector2(foe.tile())
		var result := world.cast(hero, a, target, aim)
		assert_eq(result, AbilityResolver.Result.OK, "%s casts" % id)


func test_fire_punch_and_slash_hit_an_adjacent_enemy() -> void:
	world.cast(hero, _a("F01"), foe)
	var after_punch := _lost(foe)
	assert_gt(after_punch, 0.0)
	world.advance(1.1) # GCD
	world.cast(hero, _a("S01"), foe)
	assert_gt(_lost(foe), after_punch)


func test_fire_kick_burns_over_time() -> void:
	world.cast(hero, _a("F02"), foe)
	var up_front := _lost(foe)
	world.advance(3.1)
	assert_gt(_lost(foe), up_front, "the burn ticks")


## Since 2026-11-28 Sun Warrior's Breath is the Blaze stance's Fire Breath: no
## cost, no cooldown, the next attack deals +50%.
func test_fire_breath_boosts_the_next_attack_only() -> void:
	assert_eq(_a("F04").display_name, "Sun Warrior's Breath")
	assert_eq(ContentDB_items_name("sun_warriors_breath_scroll"), "Sun Warrior's Breath Scroll")
	world.cast(hero, _a("F01"), foe)
	var plain := _lost(foe)
	var mana := hero.mana
	world.cast(hero, _a("F04"), hero)
	assert_eq(hero.mana, mana, "no mana")
	assert_true(hero.buffs.has(&"fire_breath", world.now), "the breath doesn't use its own charge")
	assert_true(hero.cooldowns.can_use(_a("F04"), world.now + 0.3), "no cooldown")
	world.advance(2.1)
	var before := _lost(foe)
	world.cast(hero, _a("F01"), foe)
	assert_almost_eq(_lost(foe) - before, plain * 1.5, 2.0, "+50% on the next hit")
	assert_false(hero.buffs.has(&"fire_breath", world.now), "used up")


func ContentDB_items_name(id: String) -> String:
	return db.items[StringName(id)].display_name


func test_flame_dash_burns_the_tiles_behind() -> void:
	world.cast(hero, _a("F05"), null, Vector2(5, 8))
	assert_eq(hero.tile(), Vector2i(5, 8))
	assert_eq(world.ground_zones().size(), 1)
	assert_true(Vector2i(5, 6) in world.ground_zones()[0].tiles)
	assert_gt(hero.cooldowns.ability_remaining(&"F05", world.now), 0.0)


func test_flame_dash_gets_a_charge_per_300_fire_mastery() -> void:
	hero.growth.set_stat(Stat.Id.FIRE_MASTERY, 300)
	hero.refresh_stats()
	assert_eq(world.cast(hero, _a("F05"), null, Vector2(5, 7)), AbilityResolver.Result.OK)
	world.advance(1.1)
	assert_eq(world.cast(hero, _a("F05"), null, Vector2(5, 9)), AbilityResolver.Result.OK, "second charge")


func test_fire_whip_hits_every_enemy_in_the_line() -> void:
	var second := world.add_enemy(foe.def, Vector2i(8, 5))
	world.cast(hero, _a("F06"), null, Vector2(8, 5))
	world.advance(0.8) # the lash cracks 0.75 s after the cast (fire physics)
	assert_gt(_lost(foe), 0.0)
	assert_gt(_lost(second), 0.0)


## Stance rework: Fireball flies and explodes on the first enemy in its path; every
## unit within 1 tile of the impact is hit.
func test_fireball_explodes_on_the_first_enemy_in_its_path() -> void:
	var beside := world.add_enemy(foe.def, Vector2i(6, 6)) # beside the first, off the line
	var behind := world.add_enemy(foe.def, Vector2i(9, 5)) # further along, out of the blast
	world.cast(hero, _a("F07"), null, Vector2(10, 5))
	assert_eq(_lost(foe), 0.0, "it flies first")
	world.advance(0.3)
	assert_gt(_lost(foe), 0.0, "the first enemy in its path")
	assert_gt(_lost(beside), 0.0, "and everyone within 1 tile of it")
	assert_eq(_lost(behind), 0.0, "it stopped there")


func test_fireball_explodes_where_it_lands_if_it_hits_nothing() -> void:
	foe.move.place(Vector2i(12, 12))
	var near_end := world.add_enemy(foe.def, Vector2i(5, 13))
	world.cast(hero, _a("F07"), null, Vector2(5, 14)) # straight down past the dummy, 7 tiles
	world.advance(1.0)
	assert_gt(_lost(near_end), 0.0, "at the end of its flight it still explodes")


func test_fire_whip_drags_only_the_first_enemy_to_the_hero() -> void:
	var still: EnemyDef = foe.def.duplicate()
	still.immobile = true # they'd walk to the hero once hit
	var first := world.add_enemy(still, Vector2i(8, 5))
	var second := world.add_enemy(still, Vector2i(10, 5))
	foe.move.place(Vector2i(12, 12))
	world.cast(hero, _a("F06"), null, Vector2(10, 5))
	world.advance(2.0) # the crack, the 0.25 s hold, then the drag (2026-12-05)
	foe = first
	assert_lt(foe.move.pos.distance_to(hero.move.pos), 0.8, "the first one hit is dragged to punching distance")
	assert_almost_eq(second.move.pos.x, 10.0, 0.05, "the one behind it only takes the lash")
	assert_gt(_lost(second), 0.0)


func test_earth_wall_digs_a_trench_in_front() -> void:
	for x in range(3, 8):
		for y in range(7, 11):
			world.grid.set_tile(Vector2i(x, y), 1, true)
	world.cast(hero, _a("E05"), null, Vector2(5, 8))
	for x in [4, 5, 6]:
		assert_eq(world.grid.height_at(Vector2i(x, 8)), 3, "the wall: +2")
		assert_eq(world.grid.height_at(Vector2i(x, 9)), 0, "the trench in front: -1")
	assert_eq(world.grid.height_at(Vector2i(5, 10)), 1, "only one row")
	world.advance(12.5)
	assert_eq(world.grid.height_at(Vector2i(5, 9)), 1, "back when the wall falls")
	assert_eq(world.grid.height_at(Vector2i(5, 8)), 1)


func test_weightless_glides_over_gaps_and_down_without_falling() -> void:
	# Air physics (2026-11-30): a glide steered with the movement keys. Air Step is a dash
	# again since 2026-12-01, so Weightless carries the glide here.
	var start := hero.move.pos
	world.cast(hero, _a("A20"), null, start + Vector2(0, -3))
	assert_eq(str(hero.air_move.get("kind", "")), "glide", "for 20 s")
	world.grid.remove_tile(Vector2i(6, 5))
	foe.move.place(Vector2i(12, 12))
	var hb := hero.move.pos
	for i in 20:
		world.submit(hero.id, {"type": "move", "dir": Vector2i(1, 1), "face": 0.0})
		world.step()
	assert_gt(hero.move.pos.x, hb.x + 1.2, "across the hole at (6, 5)")
	world.advance(20.5)
	assert_true(hero.air_move.is_empty())


func test_air_step_drops_from_any_height_without_falling() -> void:
	for x in range(0, 15):
		for y in range(0, 15):
			world.grid.set_tile(Vector2i(x, y), 8 if x <= 5 else 0, true)
	hero.move.place(Vector2i(5, 5))
	hero.move.ground_h = 8
	foe.move.place(Vector2i(12, 12))
	world.cast(hero, _a("A03"), null, Vector2(2, 5))
	world.advance(0.6)
	hero.move.place(Vector2i(5, 5))
	hero.move.ground_h = 8
	var hp := hero.hp
	for i in 15:
		world.submit(hero.id, {"type": "move", "dir": Vector2i(1, 1), "face": 0.0})
		world.step()
	assert_false(hero.move.falling(), "a glide down, not a fall")
	world.advance(1.0)
	assert_eq(hero.hp, hp, "no fall damage from 8 levels")


func test_scorch_burns_a_little_and_makes_the_target_take_more() -> void:
	foe.move.place(Vector2i(9, 5)) # 4 tiles away: within its range of 5
	world.cast(hero, _a("F22"), foe)
	assert_true(foe.buffs.has(&"scorched", world.now))
	assert_almost_eq(foe.buffs.damage_taken_multiplier(world.now), 1.15, 0.001, "+15% damage taken")
	world.advance(6.2)
	var burned := _lost(foe)
	assert_between(burned, 1.0, 30.0, "very small damage each second for 6 s")
	assert_false(foe.buffs.has(&"scorched", world.now), "gone after 6 s")


func test_burning_ground_burns_while_standing_in_it() -> void:
	world.cast(hero, _a("F08"), null, Vector2(7, 5))
	world.advance(6.1)
	var burned := _lost(foe)
	assert_gt(burned, 0.0)
	world.advance(2.0)
	assert_eq(_lost(foe), burned, "gone after 6 s")


func test_blazing_combo_hits_three_times_and_knocks_back() -> void:
	world.cast(hero, _a("F09"), foe)
	assert_eq(foe.tile(), Vector2i(7, 5))
	assert_gt(_lost(foe), 0.0)


func test_rock_throw_lands_after_its_arc() -> void:
	foe.move.place(Vector2i(8, 5))
	world.cast(hero, _a("E01"), null, Vector2(8, 5))
	assert_eq(_lost(foe), 0.0)
	world.advance(0.35)
	assert_gt(_lost(foe), 0.0)


func test_raise_pillar_two_levels_at_500_mastery_but_not_three() -> void:
	world.cast(hero, _a("E03"), null, Vector2(6, 7))
	assert_eq(world.grid.height_at(Vector2i(6, 7)), 1)
	before_each()
	hero.growth.set_stat(Stat.Id.EARTH_MASTERY, 1200)
	hero.refresh_stats()
	world.cast(hero, _a("E03"), null, Vector2(6, 7))
	assert_eq(world.grid.height_at(Vector2i(6, 7)), 2)


func test_seismic_stomp_taunts_adjacent_enemies() -> void:
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 500})
	var tank := world.add_hero(hd)
	tank.move.place(Vector2i(7, 6))
	foe.threat.add(hero.id, 100.0)
	assert_eq(world.cast(tank, _a("E04"), null), AbilityResolver.Result.OK)
	world.advance(_a("E04").release_delay_seconds + 0.05) # the stomp lands on bend_taunt's contact frame
	assert_eq(foe.threat.target(), tank.id)


func test_earth_wall_can_be_climbed_with_enough_jump() -> void:
	world.cast(hero, _a("E05"), null, Vector2(5, 8))
	for x in [4, 5, 6]:
		assert_eq(world.grid.height_at(Vector2i(x, 8)), 2)
		assert_true(world.grid.is_walkable(Vector2i(x, 8)), "a wall is just high ground")
	assert_true(world.grid.can_step(Vector2i(5, 7), Vector2i(5, 8), 2), "Jump 2 climbs it")
	assert_false(world.grid.can_step(Vector2i(5, 7), Vector2i(5, 8), 1), "a Wolf (Jump 1) can't")


func test_earth_wall_lifts_an_enemy_and_hurts_it() -> void:
	foe.move.place(Vector2i(6, 8))
	var before := _lost(foe)
	world.cast(hero, _a("E05"), null, Vector2(5, 8))
	assert_eq(world.grid.height_at(foe.tile()), 2, "rides up with the wall")
	assert_between(_lost(foe) - before, 1.0, 15.0, "a small amount of damage")


func test_healing_touch_and_soothing_mist_heal() -> void:
	hero.hp = 100
	world.cast(hero, _a("W01"), hero)
	world.advance(_a("W01").release_delay_seconds + 0.05) # the rope winds round first (1.2 s)
	assert_gt(hero.hp, 100.0)
	var after := hero.hp
	hero.stance_tree = "Water" # Soothing Mist: Water stance 2
	hero.stance = 2
	hero.stance_water = 33
	world.cast(hero, _a("W05"), hero)
	world.advance(12.1)
	assert_gt(hero.hp, after, "mist heals over time")


func test_flow_state_is_haste() -> void:
	world.cast(hero, _a("W03"), hero)
	assert_almost_eq(hero.buffs.cooldown_multiplier(world.now), 0.75, 0.001)
	assert_almost_eq(hero.buffs.step_multiplier(world.now), 0.75, 0.001)


func test_frost_shard_and_ice_spikes_slow() -> void:
	foe.move.place(Vector2i(9, 5))
	world.cast(hero, _a("W04"), null, Vector2(9, 5))
	world.advance(0.4)
	assert_gt(_lost(foe), 0.0)
	assert_gt(foe.buffs.step_multiplier(world.now), 1.0)
	before_each()
	world.cast(hero, _a("W09"), null, Vector2(7, 5))
	world.advance(0.45)
	assert_gt(foe.buffs.step_multiplier(world.now), 1.0)


func test_water_pulse_pushes_along_the_wave() -> void:
	world.cast(hero, _a("W06"), null, Vector2(8, 5))
	# The wave rolls there on the bench's frames since the Water bench port: wait for the hit,
	# then for the push to slide (the wolf walks back afterwards).
	for i in 60:
		world.step()
		if _lost(foe) > 0.0:
			break
	world.advance(0.3)
	assert_eq(foe.tile(), Vector2i(7, 5))
	assert_gt(_lost(foe), 0.0)


func test_leeching_tide_heals_half_the_damage() -> void:
	hero.hp = 100
	world.cast(hero, _a("W07"), foe)
	assert_almost_eq(hero.hp - 100.0, roundf(_lost(foe) * 0.5), 1.0)


func test_tidal_blessing_adds_both_defenses() -> void:
	var before := hero.current_stats(world.now)
	world.cast(hero, _a("W08"), hero)
	var after := hero.current_stats(world.now)
	assert_eq(after.phys_def - before.phys_def, 20.0)
	assert_eq(after.mag_def - before.mag_def, 20.0)


func test_air_palm_and_air_blast_knock_back() -> void:
	world.cast(hero, _a("A01"), null, foe.move.pos)
	world.advance(0.3)
	assert_eq(foe.tile(), Vector2i(7, 5))
	world.grid.set_tile(Vector2i(9, 5), 0, false)
	world.advance(4.1)
	var before := _lost(foe)
	world.cast(hero, _a("A05"), null, foe.move.pos) # a projectile now (2026-11-22)
	var pushed: Array = world.advance(0.8).filter(func(e): return e.type == "pushed")
	assert_eq(pushed.size(), 1)
	assert_eq(pushed[0].to, Vector2i(8, 5), "stopped by the wall")
	assert_gt(_lost(foe) - before, 25.0, "damage plus impact")


func test_gust_interrupts_a_cast() -> void:
	foe.casting = {"kind": "cast", "ability": _a("F01"), "end": world.now + 5.0, "start": world.now, "target": -1,
			"aim": null, "next_tick": world.now + 5.0, "bonus": 1.0}
	world.cast(hero, _a("A02"), null, foe.move.pos)
	world.advance(0.3)
	assert_true(foe.casting.is_empty())


## Free movement, phase 4: every implemented ability's shape (docs/FREE_MOVEMENT_PLAN.md §6).
func test_each_ability_has_the_planned_hitbox() -> void:
	var H := HitboxDef.Shape
	var want := {"F01": H.CONE, "F02": H.CONE, "F03": H.PROJECTILE, "F04": H.NONE, "F05": H.DASH,
		"F06": H.RECT, "F07": H.PROJECTILE, "F08": H.TILES, "F09": H.CONE, "F22": H.TARGETED, "W01": H.TARGETED,
		"W02": H.TARGETED, "W03": H.TARGETED, "W04": H.PROJECTILE, "W05": H.TARGETED, "W06": H.RECT,
		"W07": H.TARGETED, "W08": H.TARGETED, "W09": H.TILES, "A01": H.CONE, "A02": H.CONE,
		"A03": H.DASH, "A05": H.PROJECTILE, "E01": H.LOB, "E02": H.NONE, "E03": H.TILES, "E04": H.SELF_CIRCLE,
		"E05": H.TILES, "S01": H.CONE, "S04": H.DASH, "B01": H.PROJECTILE, "B02": H.PROJECTILE,
		"H01": H.CONE, "H02": H.SELF_CIRCLE, "E25": H.CONE, "W25": H.DASH, "W26": H.SELF_CIRCLE,
		# fire physics (2026-11-28)
		"F10": H.SELF_CIRCLE, "F14": H.CONE, "F15": H.TARGETED, "F16": H.TILES, "F23": H.TARGETED, "F21": H.NONE,
		# the second stances and the ultimates (2026-11-28)
		"F11": H.NONE, "F12": H.RECT, "F17": H.TARGETED, "F18": H.SELF_CIRCLE, "W13": H.SELF_CIRCLE,
		"W23": H.SELF_CIRCLE, "E06": H.CIRCLE, "E27": H.NONE, "E11": H.CONE, "E20": H.TILES, "E26": H.LEAP,
		"A09": H.NONE, "A10": H.SELF_CIRCLE, "A12": H.TARGETED, "A13": H.SELF_CIRCLE, "A24": H.CONE, "A25": H.RECT,
		"A26": H.NONE, # the Gale ultimate (2026-12-06)
		# air physics (2026-11-30)
		"A04": H.PROJECTILE, "A06": H.CIRCLE, "A07": H.TARGETED, "A11": H.CIRCLE, "A14": H.BLINK, "A15": H.SELF_CIRCLE,
		"A16": H.TARGETED, "A17": H.CIRCLE, "A18": H.CIRCLE, "A19": H.NONE, "A20": H.SELF_CIRCLE, "A22": H.PROJECTILE}
	assert_eq(want.size(), FIRST.size())
	for id in FIRST:
		var hb: HitboxDef = _a(id).hitbox
		assert_not_null(hb, id)
		assert_eq(hb.shape, want[id], "%s is a %s" % [id, hb.shape_name()])
	assert_eq(_a("S01").hitbox.angle, 100.0)
	assert_eq(_a("F03").hitbox.speed, 16.0)
	assert_true(_a("F07").uses_hitbox(), "Fireball is a projectile in continuous space")
	assert_eq(_a("F07").impact_radius, 1.0, "that explodes")
	assert_eq(_a("F06").hitbox.reach, 5.0, "Fire Whip: a 5-tile line")
	assert_false(_a("F08").uses_hitbox(), "Burning Ground stays on the tiles")


func test_slash_aims_at_the_mouse_at_any_angle() -> void:
	foe.move.pos = Vector2(5.8, 5.7) # off the grid line, down-right of the hero
	world.cast(hero, _a("S01"), null, Vector2(7, 7))
	assert_gt(_lost(foe), 0.0, "in the cone toward the mouse")
	world.advance(2.1)
	var hp := foe.hp
	world.cast(hero, _a("S01"), null, Vector2(3, 3))
	assert_eq(foe.hp, hp, "swinging the other way misses")


func test_fire_whip_follows_the_mouse() -> void:
	foe.move.place(Vector2i(7, 6)) # not on any of the 8 directions from (5, 5)
	world.cast(hero, _a("F06"), null, Vector2(9, 7))
	world.advance(0.8)
	assert_gt(_lost(foe), 0.0)


func test_knockbacks_slide_in_continuous_space() -> void:
	foe.move.pos = Vector2(6.0, 5.4)
	world.cast(hero, _a("A01"), foe)
	# Where the slide ends (enemies still settle on tile centres until phase 5).
	var pushed := foe.move.to_point - Vector2(6.0, 5.4)
	assert_almost_eq(pushed.length(), 1.0, 0.11, "one tile")
	assert_almost_eq(pushed.angle(), (Vector2(6.0, 5.4) - hero.move.pos).angle(), 0.05, "straight away from the caster")


func test_lunge_steps_in_and_strikes() -> void:
	foe.move.place(Vector2i(8, 5))
	world.cast(hero, _a("S04"), foe)
	assert_eq(hero.tile(), Vector2i(7, 5))
	assert_gt(_lost(foe), 0.0)


func test_quick_shot_hits_at_range() -> void:
	foe.move.place(Vector2i(10, 5))
	world.cast(hero, _a("B01"), null, foe.move.pos)
	world.advance(0.6)
	assert_gt(_lost(foe), 0.0)


func test_aimed_shot_draws_for_a_second() -> void:
	foe.move.place(Vector2i(10, 5))
	world.cast(hero, _a("B02"), null, Vector2(10, 5))
	assert_false(hero.casting.is_empty(), "drawing")
	world.advance(1.5)
	assert_gt(_lost(foe), 0.0)


func test_smash_winds_up_and_can_be_stepped_away_from() -> void:
	world.cast(hero, _a("H01"), foe)
	assert_eq(_lost(foe), 0.0, "winding up")
	foe.move.place(Vector2i(6, 7))
	world.advance(0.4)
	assert_eq(_lost(foe), 0.0, "stepped away")


func test_ground_slam_hits_all_around() -> void:
	var second := world.add_enemy(foe.def, Vector2i(4, 4))
	world.cast(hero, _a("H02"), null)
	assert_gt(_lost(foe), 0.0)
	assert_gt(_lost(second), 0.0)
