extends GutTest
## Millbrook's wildlife spawns once per world (EnemySpawn.once, remembered in the
## world's flags); the beasts of quests 1-01 and 1-05 are quest spawns
## (EnemySpawn.quest), there only while someone needs them (2026-12-08 playtest).

const ContentDBScript := preload("res://autoload/content_db.gd")
const Q01 := &"act1_01_guild_comes_to_millbrook"
const Q05 := &"act1_05_beasts_on_the_farms"

var db
var world: World


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func before_each() -> void:
	world = World.new(db.zones.values(), db.rules, 3, &"town", db.quests)


func _hero(hero_name: String) -> Hero:
	return world.add_saved_hero(CharacterData.new_character(hero_name, db.heroes[&"adventurer"]), db)


func _town() -> WorldSim:
	return world.zone(&"town")


func _once_spawns() -> Array:
	return db.zones[&"town"].enemy_spawns.filter(func(s): return s.once)


func _quest_spawns(q: StringName) -> Array:
	return db.zones[&"town"].enemy_spawns.filter(func(s): return s.quest == q)


func _kill(sim: WorldSim, enemy: Enemy, by: Hero) -> void:
	enemy.threat.add(by.id, 1.0)
	enemy.die()
	sim._on_death(enemy)


func test_millbrooks_wolves_and_boars_spawn_once_and_patrol() -> void:
	var once := _once_spawns()
	assert_eq(once.size(), 9, "every wolf and boar around Millbrook")
	var z: ZoneDef = db.zones[&"town"]
	var grid := GridModel.from_zone(z)
	var gates: Array[Vector2i] = []
	for e in z.edges:
		var side: Vector2i = e.side
		for y in grid.depth:
			for x in grid.width:
				var p := Vector2i(x, y)
				if grid.is_walkable(p) and not grid.in_bounds(p + side):
					gates.append(p)
	var keep_clear: Array[Vector2i] = []
	keep_clear.append_array(z.hero_spawns)
	keep_clear.append_array(z.graveyards)
	for s in once:
		assert_true(s.enemy.id in [&"wolf", &"boar"], str(s.enemy.id))
		assert_gte(s.patrol.size(), 3, "%s at %s patrols" % [s.enemy.id, s.tile])
		for p in s.patrol:
			assert_true(grid.is_walkable(p), "patrol point %s is walkable" % p)
			assert_false(Pathfinder.find_path(grid, s.tile, p, 2, {}, -1, 20000).is_empty(), "and reachable from %s" % s.tile)
			for g in gates:
				assert_gt(GridModel.distance(p, g), s.enemy.aggro_radius + 2, "%s's patrol at %s stays off the gate at %s" % [s.enemy.id, p, g])
			for c in keep_clear:
				assert_gt(GridModel.distance(p, c), s.enemy.aggro_radius + 3, "%s's patrol at %s stays away from %s" % [s.enemy.id, p, c])


func test_a_once_spawn_never_comes_back_and_the_world_remembers() -> void:
	var ann := _hero("Ann")
	var town := _town()
	var wolf: Enemy = town.enemies().filter(func(e): return e.once_flag != "")[0]
	var flag := wolf.once_flag
	assert_true(flag.begins_with("cleared:town:wolf@") or flag.begins_with("cleared:town:boar@"), flag)
	_kill(town, wolf, ann)
	assert_true(world.world_flags.has(flag), "saved with the world's flags")
	world.advance(600.0)
	assert_null(town.get_actor(wolf.id), "gone for good, corpse and all")
	world.remove_hero(ann.id)
	world.advance(60.0) # an empty zone brings its dead back at once: not this one
	assert_eq(town.enemies().filter(func(e): return e.once_flag == flag).size(), 0)
	# A new session with the saved flags: it isn't there either.
	var again := World.new(db.zones.values(), db.rules, 3, &"town", db.quests)
	again.world_flags = world.world_flags.duplicate()
	assert_eq(again.zone(&"town").enemies().filter(func(e): return e.once_flag == flag).size(), 1, "made at load...")
	# A zone no hero has entered sleeps from the start (2026-12-11), so its first
	# real tick is the one after a hero arrives.
	again.add_saved_hero(CharacterData.new_character("Bea", db.heroes[&"adventurer"]), db)
	again.step()
	assert_eq(again.zone(&"town").enemies().filter(func(e): return e.once_flag == flag).size(), 0, "...and gone on the first tick")
	assert_eq(again.zone(&"town").enemies().filter(func(e): return e.once_flag != "").size(), 8, "the others are still there")


func test_quest_beasts_come_only_while_someone_needs_them() -> void:
	assert_eq(_quest_spawns(Q01).filter(func(s): return s.enemy.id == &"wolf").size(), 3, "1-01: three wolves")
	assert_eq(_quest_spawns(Q01).filter(func(s): return s.enemy.id == &"boar").size(), 2, "1-01: two boars")
	assert_eq(_quest_spawns(Q05).filter(func(s): return s.enemy.id == &"wolf").size(), 4, "1-05: four wolves")
	assert_eq(_quest_spawns(Q05).filter(func(s): return s.enemy.id == &"boar").size(), 3, "1-05: three boars")
	var town := _town()
	var count := func() -> int: return town.enemies().size()
	var base: int = count.call()
	assert_eq(base, _once_spawns().size(), "no quest beasts without the quest")
	var ann := _hero("Ann")
	ann.level = 12
	QuestLog.accept(ann, db.quests[Q05])
	world.step()
	assert_eq(count.call(), base + 7, "1-05's beasts come")
	for e in town.enemies():
		if e.once_flag == "":
			assert_eq(e.level, 14, "at the farms' level")
	# A kill respawns while the quest is on.
	var wolf: Enemy = town.enemies().filter(func(e): return e.once_flag == "" and e.def.id == &"wolf")[0]
	_kill(town, wolf, ann)
	assert_true(QuestLog.progress(ann, db.quests[Q05], 0) >= 1, "it counts")
	world.advance(wolf.respawn_delay() + 1.0)
	assert_true(wolf.alive, "back while the quest needs it")
	# Done with the beasts (all kills in), they leave.
	ann.quest_state[String(Q05)].progress = [4, 3, 2]
	world.step()
	assert_eq(count.call(), base, "gone once no one needs them")


func test_quest_beasts_stay_while_another_party_member_needs_them() -> void:
	var ann := _hero("Ann")
	var bob := _hero("Bob")
	for h in [ann, bob]:
		h.level = 10
		QuestLog.accept(h, db.quests[Q01])
	world.step()
	var town := _town()
	var quest_beasts := func() -> int: return town.enemies().filter(func(e): return e.once_flag == "").size()
	assert_eq(quest_beasts.call(), 5)
	QuestLog.abandon(ann, db.quests[Q01])
	world.step()
	assert_eq(quest_beasts.call(), 5, "Bob still needs them")
	world.move_hero(bob.id, &"crossing", db.zones[&"crossing"].hero_spawns[0])
	world.step()
	assert_eq(quest_beasts.call(), 0, "no one here needs them")


## Item 36: the Crossing's song plays once in Millbrook, the first time the party is
## there out of the opening and out of combat; once per world (a world flag).
func _arrivals(events: Array) -> Array:
	return events.filter(func(e): return e.get("type", "") == "arrival_music")


func test_millbrook_plays_the_crossings_song_once_per_world() -> void:
	assert_eq(db.zones[&"town"].arrival_music, &"town_crossing")
	var h := _hero("Ada")
	h.opening = 1
	assert_eq(_arrivals(world.step()).size(), 0, "not during the opening")
	h.opening = 0
	var first := _arrivals(world.step())
	assert_eq(first.size(), 1, "the first tick after it")
	assert_eq(first[0].track, &"town_crossing")
	assert_true(_town().world_flags.has("arrival_music:town"), "remembered with the world")
	assert_eq(_arrivals(world.step()).size(), 0, "only once")
	_hero("Bo")
	assert_eq(_arrivals(world.step()).size(), 0, "not again for a second hero")


func test_no_other_zone_plays_an_arrival_song() -> void:
	for id in db.zones:
		if id != &"town":
			assert_eq(db.zones[id].arrival_music, &"", String(id))
