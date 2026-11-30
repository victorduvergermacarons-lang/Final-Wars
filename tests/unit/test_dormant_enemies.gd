extends GutTest
## Enemies far from every hero rest (2026-11-30): an idle wanderer 30+ tiles from every
## hero stays put; one near a hero moves; a fighting one always runs; the dead still
## respawn on time.

var world: WorldSim
var hero: Hero


func before_each() -> void:
	var rules: CombatRules = ContentDB.rules.duplicate()
	rules.party_scaling = false
	var zone := ZoneDef.new()
	zone.id = &"plain"
	var heights: PackedStringArray = []
	var walk: PackedStringArray = []
	for y in 20:
		heights.append("0".repeat(80))
		walk.append(".".repeat(80))
	zone.height_rows = heights
	zone.walk_rows = walk
	zone.graveyards = [Vector2i(1, 1)]
	zone.hero_spawns = [Vector2i(2, 10)]
	world = WorldSim.new(zone, rules, 7)
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500})
	hero = world.add_hero(hd)
	hero.move.place(Vector2i(2, 10))


func _stag(tile: Vector2i) -> Enemy:
	return world.add_enemy(ContentDB.enemies[&"stag"], tile) # grazes and wanders when idle


func _moved(e: Enemy, seconds: float) -> float:
	var before := e.move.pos
	world.advance(seconds)
	return e.move.pos.distance_to(before)


func test_a_far_idle_enemy_rests_and_a_near_one_wanders() -> void:
	var far := _stag(Vector2i(60, 10))
	var near := _stag(Vector2i(10, 10))
	var far_moved := 0.0
	var near_moved := 0.0
	for i in 6:
		far_moved += _moved(far, 5.0)
	near.move.place(Vector2i(10, 10))
	for i in 6:
		near_moved += _moved(near, 5.0)
	assert_true(world.is_dormant(far.id), "58 tiles from the hero: resting")
	assert_eq(far_moved, 0.0, "it never moved")
	assert_false(world.is_dormant(near.id))
	assert_gt(near_moved, 0.0, "8 tiles away: it grazes and wanders")


func test_it_wakes_when_a_hero_comes_near() -> void:
	var far := _stag(Vector2i(60, 10))
	world.advance(1.0)
	assert_true(world.is_dormant(far.id))
	hero.move.place(Vector2i(45, 10))
	world.advance(0.1)
	assert_false(world.is_dormant(far.id), "15 tiles away now: awake")


func test_a_fighting_enemy_always_runs() -> void:
	var wolf := world.add_enemy(ContentDB.enemies[&"wolf"], Vector2i(60, 10))
	wolf.threat.add(hero.id, 10.0)
	world.advance(0.2)
	assert_false(world.is_dormant(wolf.id), "on someone's trail: never resting")


func test_the_dead_still_respawn_far_away() -> void:
	var wolf := world.add_enemy(ContentDB.enemies[&"wolf"], Vector2i(60, 10))
	wolf.hp = 0
	wolf.die()
	wolf.respawn_at = world.now + 1.0 # (set when a kill is handled)
	world.advance(2.0)
	assert_true(wolf.alive, "respawned with nobody near")
