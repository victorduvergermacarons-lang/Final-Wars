extends GutTest
## The earth bench (2026-12-05): Mastery growth of the looks, the Sinkhole's depth,
## Seismic Stomp's square area and contact timing, Earth Leap, the Earthquake's
## wave, the quiet telegraphs, the taunt mark and the animator's holds and contact.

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
	rules.in_combat_hp_regen_percent = 0.0
	rules.party_scaling = false
	rules.action_combat = true
	rules.timing_bars_enabled = false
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
	foe = world.add_enemy(_dummy(), Vector2i(12, 12))
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 500, Stat.Id.PHYS_ATK: 10, Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	hero.facing_angle = 0.0
	world.step()


func _dummy() -> EnemyDef:
	var def := EnemyDef.new()
	def.id = &"dummy"
	def.stats = StatBlock.make({Stat.Id.HP: 5000})
	def.aggro_radius = 0
	return def


func _a(id: String) -> AbilityDef:
	return db.abilities[StringName(id)]


func _lost(actor: Actor) -> float:
	return actor.current_stats(world.now).hp - actor.hp


func _look(id: String) -> EarthLookDef:
	return load("res://content/effects/earth/%s.tres" % id)


# --- Mastery growth ---------------------------------------------------------------

func test_growth_is_half_at_180_and_85_percent_at_1000() -> void:
	assert_eq(EarthLookDef.growth(0.0), 0.0)
	assert_almost_eq(EarthLookDef.growth(180.0), 0.5, 0.0001)
	assert_almost_eq(EarthLookDef.growth(1000.0), 1000.0 / 1180.0, 0.0001)
	var s := _look("E06").settings(180.0)
	assert_almost_eq(float(s.depth), 12.0, 0.0001, "halfway between 8 and 16")


func test_every_earth_look_sets_its_limit_for_each_setting() -> void:
	for id in ["E01", "E02", "E03", "E04", "E06", "E11", "E20", "E25", "E26", "E27"]:
		var l := _look(id)
		assert_not_null(l, id)
		for k in l.m1:
			assert_true(l.s0.has(k), "%s: %s has a value at Mastery 0" % [id, k])


func test_sinkhole_depth_grows_with_mastery() -> void:
	# The bench's depth (px) at Earth Mastery 0, 125, 500 and 1000.
	var want := {0.0: 8.0, 125.0: 11.0, 500.0: 14.0, 1000.0: 15.0}
	for m in want:
		assert_eq(roundf(float(_look("E06").settings(m).depth)), want[m], "Mastery %d" % m)


# --- Seismic Stomp ----------------------------------------------------------------

func test_stomp_hits_a_5x5_square_on_its_contact_frame() -> void:
	var near := world.add_enemy(_dummy(), Vector2i(7, 7)) # a corner of the 5x5
	var out := world.add_enemy(_dummy(), Vector2i(8, 5)) # 3 tiles off: outside
	world.cast(hero, _a("E04"), null)
	assert_eq(_lost(near), 0.0, "not before the stomp lands")
	world.advance(_a("E04").release_delay_seconds + 0.05)
	assert_gt(_lost(near), 0.0, "the square's corner")
	assert_eq(_lost(out), 0.0)
	assert_eq(near.threat.target(), hero.id, "taunted")


func test_stomp_grows_to_7x7_at_1000_earth_mastery() -> void:
	hero.growth.set_stat(Stat.Id.EARTH_MASTERY, 1000)
	hero.refresh_stats()
	var edge := world.add_enemy(_dummy(), Vector2i(8, 8))
	world.cast(hero, _a("E04"), null)
	world.advance(_a("E04").release_delay_seconds + 0.05)
	assert_gt(_lost(edge), 0.0, "3 tiles off diagonally: inside the 7x7")
	assert_eq(HitboxResolver.self_radius(world.ctx, hero, _a("E04")), 3.0)


func test_the_stomp_lands_on_bend_taunts_contact_frame() -> void:
	var art: CreatureArtDef = db.heroes[&"adventurer"].art
	var e: Dictionary = art.ability_anim(&"E04")
	assert_almost_eq(_a("E04").release_delay_seconds, e.contact / art.anim_fps(e.anim), 0.001)


func test_an_earth_taunt_carries_its_seconds_and_marks_the_enemy() -> void:
	var near := world.add_enemy(_dummy(), Vector2i(6, 5))
	world.cast(hero, _a("E04"), null)
	var taunt: Array = world.advance(_a("E04").release_delay_seconds + 0.05).filter(func(e): return e.type == "taunt")
	assert_eq(taunt.size(), 1)
	assert_eq(float(taunt[0].seconds), 4.0)
	var fx := EarthEffects.new()
	fx.actors = {near.id: near}
	fx.on_event(taunt[0])
	assert_eq(int(fx.taunted[near.id]), 240, "4 s of frames")
	for i in 60: # a second of frames (advance steps at most 8 at a time)
		fx.advance(1.0 / 60.0, [near], Vector2i.ZERO)
	assert_eq(int(fx.taunted[near.id]), 180)
	fx.on_event({"type": "taunt", "target": 99, "ability": "taunt", "seconds": 3.0})
	assert_false(fx.taunted.has(99), "only Earth abilities' taunts")


# --- Earth Leap -------------------------------------------------------------------

func test_earth_leap_lands_where_aimed_and_hits_round_its_landing() -> void:
	var at := world.add_enemy(_dummy(), Vector2i(9, 6))
	world.cast(hero, _a("E26"), null, Vector2(9, 5))
	world.advance(_a("E26").release_delay_seconds + 0.45)
	assert_almost_eq(hero.move.pos.distance_to(Vector2(9, 5)), 0.0, 0.6, "4 tiles away")
	assert_gt(_lost(at), 0.0, "within 1.5 of the landing")


func test_earth_leap_reaches_no_further_than_4() -> void:
	world.cast(hero, _a("E26"), null, Vector2(13, 5))
	world.advance(_a("E26").release_delay_seconds + 0.45)
	assert_lt(hero.move.pos.distance_to(Vector2(5, 5)), 4.6)


# --- Earthquake -------------------------------------------------------------------

func test_earthquakes_wave_reaches_each_enemy_in_turn() -> void:
	assert_almost_eq(HitboxResolver.wave_delay(_a("E11"), 1.0), 0.25, 0.0001)
	assert_almost_eq(HitboxResolver.wave_delay(_a("E11"), 4.0), 0.25 + 3.0 / 5.25, 0.0001)
	var near := world.add_enemy(_dummy(), Vector2i(6, 5))
	var far := world.add_enemy(_dummy(), Vector2i(9, 5))
	world.cast(hero, _a("E11"), null, Vector2(9, 5))
	assert_eq(_lost(near), 0.0, "the ground rolls first")
	world.advance(0.35)
	assert_gt(_lost(near), 0.0, "a tile away: 0.25 s")
	assert_eq(_lost(far), 0.0, "not there yet")
	world.advance(0.6)
	assert_gt(_lost(far), 0.0, "4 tiles away: about 0.82 s")


func test_stepping_out_of_the_wave_dodges_it() -> void:
	var far := world.add_enemy(_dummy(), Vector2i(9, 5))
	world.cast(hero, _a("E11"), null, Vector2(9, 5))
	far.move.place(Vector2i(9, 12))
	world.advance(1.2)
	assert_eq(_lost(far), 0.0)


# --- Sinkhole and Seismic Blast -----------------------------------------------------

func test_sinkhole_and_blast_wait_without_red_telegraphs() -> void:
	assert_almost_eq(_a("E06").telegraph_seconds, 0.47, 0.001)
	assert_almost_eq(_a("E20").telegraph_seconds, 1.0, 0.001)
	for id in ["E06", "E20"]:
		assert_true(_a(id).quiet_telegraph, id)
		assert_true(WorldView._quiet({"ability": id}), id)
	assert_false(WorldView._quiet({"ability": "E05"}))


# --- The animator -----------------------------------------------------------------

func test_holds_stop_on_their_frame_then_carry_on() -> void:
	var art: CreatureArtDef = db.heroes[&"adventurer"].art
	var holds := [{"frame": 4, "from": 0.32, "to": 0.63}]
	var fps := art.anim_fps("bend_press")
	assert_eq(art.held_frame("bend_press", 0.1, holds), mini(floori(0.1 * fps), 4))
	assert_eq(art.held_frame("bend_press", 0.5, holds), 4, "held")
	assert_eq(art.held_frame("bend_press", 0.63 + 1.0 / fps + 0.001, holds), 5, "then on")


func test_contact_times_the_release() -> void:
	var art: CreatureArtDef = db.heroes[&"adventurer"].art
	var blast: Dictionary = art.ability_anim(&"E20")
	assert_eq(blast.contact, 7)
	assert_almost_eq(art.strike_seconds(&"E20"), 1.0, 0.001, "contact_at: the slam lands as the heave starts")
