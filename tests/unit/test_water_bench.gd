extends GutTest
## The Water bench port (2026-12-06): the Mastery curve, the bench's settings, wet ground
## behind a wave's crest, the Wet and Frozen rules, tall blocks stopping waves (and a stopped
## Tidal Resurgence wave reviving nobody), Water Jet's reach, Healing Rain's zone and where
## ice takes its water from. Played on the bench's own 9 x 9 map
## (tests/fixtures/water_bench_zone.tres: the river on row 6, a 2-high block at (6, 2)).

const ZONE := "res://tests/fixtures/water_bench_zone.tres"

var world: World
var sim: WorldSim
var hero: Hero
var dummy: EnemyDef


func before_each() -> void:
	ContentDB.rules.party_scaling = false
	ContentDB.rules.timing_bars_enabled = false
	var z: ZoneDef = load(ZONE)
	z.bake_walkability(ContentDB.tilesets[z.tileset])
	world = World.new([z], ContentDB.rules, 5, z.id, ContentDB.quests)
	hero = world.add_saved_hero(CharacterData.new_character("Mira", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"water"]), ContentDB)
	sim = world.zone_of(hero.id)
	hero.move.place(Vector2(3.0, 3.9))
	hero.mana = 9999
	hero.water = 200
	dummy = EnemyDef.new()
	dummy.id = &"bench_dummy"
	dummy.display_name = "Dummy"
	dummy.immobile = true
	dummy.training_dummy = true
	dummy.stats = StatBlock.make({Stat.Id.HP: 1000000})
	dummy.aggro_radius = 0
	world.step()


func after_each() -> void:
	ContentDB.rules.party_scaling = true
	ContentDB.rules.timing_bars_enabled = true


# --- Mastery -----------------------------------------------------------------------

func test_mastery_growth_is_m_over_180_plus_m() -> void:
	assert_almost_eq(WaterLook.g(0.0), 0.0, 1e-6)
	assert_almost_eq(WaterLook.g(180.0), 0.5, 1e-6)
	assert_almost_eq(WaterLook.g(490.0), 490.0 / 670.0, 1e-6)
	assert_almost_eq(WaterLook.g(1000.0), 1000.0 / 1180.0, 1e-6)


func test_settings_go_from_s0_toward_the_limit() -> void:
	# Water Pulse's speed: 2.8 at 0, 4.1 at the limit (the approved bench values).
	var s0 := 2.8
	var lim := 4.1
	for m in [0.0, 185.0, 1000.0]:
		assert_almost_eq(WaterLook.v(&"W06", "speed", m), s0 + (lim - s0) * WaterLook.g(m), 1e-4, "at Mastery %d" % m)
	assert_almost_eq(WaterLook.hit(&"W06", "len", 0.0), 5.0, 1e-4)
	assert_almost_eq(WaterLook.hit(&"W06", "len", 1000.0), 5.0 + 1.5 * WaterLook.g(1000.0), 1e-4)


# --- Waves ---------------------------------------------------------------------------

func test_a_wave_wets_only_behind_its_crest() -> void:
	var w := sim.water.add_wave(sim, hero, {"ability": &"W06", "from": Vector2(1.0, 1.0), "dir": Vector2(1.0, 0.0),
			"speed": 4.0, "len": 5.0, "w": 1.0, "start": 0.0, "back": 1.0, "bow": 0.0, "hit": null})
	world.advance(0.6)
	var s := float(w.s)
	assert_between(s, 1.5, 3.0, "the crest is on its way")
	assert_true(sim.wet.is_wet(MoveState.tile_of(Vector2(1.0 + s - 1.2, 1.0))), "behind the crest: wet")
	assert_false(sim.wet.is_wet(MoveState.tile_of(Vector2(1.0 + s + 0.6, 1.0))), "ahead of the crest: dry")


func test_a_tall_block_stops_a_wave() -> void:
	var stop := WaterHostRules.wave_stop(sim.grid, Vector2(3.0, 2.0), Vector2(1.0, 0.0), 5.0, 1.0, 0)
	assert_lt(stop, 3.0, "the 2-high block at (6, 2) stops it")
	var free := WaterHostRules.wave_stop(sim.grid, Vector2(1.0, 4.0), Vector2(1.0, 0.0), 5.0, 1.0, 0)
	assert_almost_eq(free, 5.0, 0.001, "open ground: the whole way")


func test_a_tidal_wave_stopped_by_a_block_revives_nobody() -> void:
	var ally := world.add_saved_hero(CharacterData.new_character("Ash", ContentDB.heroes[&"adventurer"]), ContentDB)
	var far := world.add_saved_hero(CharacterData.new_character("Bo", ContentDB.heroes[&"adventurer"]), ContentDB)
	hero.move.place(Vector2(3.0, 2.0))
	ally.move.place(Vector2(8.0, 2.0)) # behind the block
	far.move.place(Vector2(3.0, 0.5))  # in the open
	for a in [ally, far]:
		a.hp = 0.0
		a.alive = false
	TreeRules.master(hero, ContentDB.abilities[&"W23"])
	hero.stance_tree = "Water"
	hero.stance = 1
	hero.stance_water = WaterBending.full(1)
	world.submit(hero.id, {"type": "cast", "ability": &"W23", "target": -1, "aim": hero.move.pos})
	world.advance(6.0)
	assert_true(far.alive, "the open wave revived its ally")
	assert_false(ally.alive, "the blocked wave didn't")


# --- Wet and Frozen ------------------------------------------------------------------

func test_only_enemies_get_wet() -> void:
	var e := sim.add_enemy(dummy, Vector2i(5, 4))
	assert_true(sim.water.wet_unit(sim, e))
	assert_true(WaterHostRules.is_wet(sim, e))
	assert_false(sim.water.wet_unit(sim, hero), "allies are never Wet")


func test_an_enemy_on_a_wet_tile_is_wet() -> void:
	var e := sim.add_enemy(dummy, Vector2i(5, 4))
	sim.wet.wet_tile(sim.grid, sim.zone, e.tile(), sim.now + 12.0)
	world.step()
	assert_true(WaterHostRules.is_wet(sim, e))


func test_freezing_needs_wet_and_a_thaw_leaves_it_wet() -> void:
	var e := sim.add_enemy(dummy, Vector2i(5, 4))
	assert_false(sim.water.freeze_unit(sim, hero, e), "dry: no freeze")
	sim.water.wet_unit(sim, e)
	assert_true(sim.water.freeze_unit(sim, hero, e))
	assert_true(WaterHostRules.is_frozen(sim, e))
	assert_false(WaterHostRules.is_wet(sim, e), "Wet goes once frozen")
	# Moon Stance (the default Water passive) holds the ice 20% longer.
	world.advance(WaterLook.v(&"FRZ", "dur") * WaterHostRules.MOON_FREEZE + 0.2)
	assert_false(WaterHostRules.is_frozen(sim, e), "thawed")
	assert_true(WaterHostRules.is_wet(sim, e), "a thaw leaves it Wet")
	assert_true(sim.wet.is_wet(e.tile()), "and its tile wet")
	assert_false(sim.water.freeze_unit(sim, hero, e), "the lockout")


func test_the_next_hit_shatters_a_frozen_enemy() -> void:
	var e := sim.add_enemy(dummy, Vector2i(5, 4))
	sim.water.wet_unit(sim, e)
	sim.water.freeze_unit(sim, hero, e)
	world.advance(0.2)
	var hp := e.hp
	var events: Array[Dictionary] = []
	AbilityResolver.deal_damage(sim.ctx, hero, e, &"W02", 1.0, false, events)
	sim._emit_resolved(events)
	assert_false(WaterHostRules.is_frozen(sim, e), "shattered")
	assert_lt(e.hp, hp - 30.0, "the shatter's damage")


func test_frozen_tiles_melt_into_wet_tiles() -> void:
	var t := Vector2i(4, 4)
	sim.wet.wet_tile(sim.grid, sim.zone, t, sim.now + 12.0)
	sim.wet.freeze_wet(t, sim.now, Vector2(4.0, 4.0))
	assert_true(sim.wet.is_frozen(t))
	world.advance(30.0)
	assert_false(sim.wet.is_frozen(t), "melted")


# --- Reaches -------------------------------------------------------------------------

func test_water_jet_reaches_6_tiles() -> void:
	var hb: HitboxDef = ContentDB.abilities[&"W11"].hitbox
	assert_eq(hb.shape, HitboxDef.Shape.RECT)
	assert_almost_eq(hb.reach, 6.0, 0.01)


func test_healing_rain_zone_grows_from_3_to_4_tiles() -> void:
	assert_almost_eq(WaterLook.hit(&"W17", "zone", 0.0), 3.0, 0.01)
	assert_almost_eq(WaterLook.hit(&"W17", "zone", 1000.0), 3.0 + 1.0 * WaterLook.g(1000.0), 0.01)


# --- Ice sources ---------------------------------------------------------------------

func test_ice_takes_the_nearest_wet_tile_on_its_line_and_dries_it() -> void:
	var t := Vector2i(4, 4)
	sim.wet.wet_tile(sim.grid, sim.zone, t, sim.now + 12.0)
	var src := WaterHostRules.take_ice_source(sim, Vector2(3.0, 4.0), Vector2(7.0, 4.0))
	assert_eq(src.kind, "wet")
	assert_eq(src.tile, t)
	assert_false(sim.wet.is_wet(t), "it dried")
	assert_eq(WaterHostRules.take_ice_source(sim, Vector2(3.0, 4.0), Vector2(7.0, 4.0)).kind, "pouch", "none left: the pouch")


## PT-20 (2026-12-09 playtest): switching stance never sets off Octopus Arms. The sheet
## makes it stance 5's entry cast; as a kit move (Square hold, the rope) it isn't one.
func test_switching_stance_never_casts_octopus_arms() -> void:
	TreeRules.master(hero, ContentDB.abilities[&"W20"])
	TreeRules.master(hero, ContentDB.abilities[&"W25"])
	assert_false(ContentDB.abilities[&"W20"].entry_cast, "a kit move is no entry cast")
	var events := []
	for n in [2, 1, 2, 1]:
		world.submit(hero.id, {"type": "stance", "tree": "Water", "stance": n})
		events.append_array(world.step())
		events.append_array(world.advance(0.3))
	assert_eq(hero.stance, 1)
	assert_false(events.any(func(e): return e.get("ability", &"") == &"W20"), "no arms")
	assert_eq(hero.cooldowns.ability_remaining(ContentDB.abilities[&"W20"].cooldown_key(), sim.now), 0.0)
