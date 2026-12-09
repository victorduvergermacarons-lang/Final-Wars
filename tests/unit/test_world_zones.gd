extends GutTest
## World: several zones, map edges that lead into each other, per-zone state.

const ContentDBScript := preload("res://autoload/content_db.gd")

var db
var world: World
var hero: Hero


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func before_each() -> void:
	world = World.new(db.zones.values(), db.rules, 1, &"town")
	hero = world.add_saved_hero(CharacterData.new_character("Zed", db.heroes[&"adventurer"]), db)


func _walk_to(target: Vector2i) -> void:
	var sim := world.zone_of(hero.id)
	var path := Pathfinder.find_path(sim.grid, hero.tile(), target, 2, sim.occupied_tiles(hero), -1, 10000)
	assert_false(path.is_empty(), "path to %s" % target)
	for i in range(1, path.size()):
		world.submit(hero.id, {"type": "step", "to": path[i]})
		world.advance(db.rules.walk_tile_seconds + 0.05)


func test_heroes_start_in_town() -> void:
	assert_eq(world.zone_of(hero.id).zone.id, &"town")
	assert_true(world.zone(&"town").zone.hero_spawns.has(hero.tile()))


func test_ids_are_unique_across_zones() -> void:
	var seen := {}
	for z in world.zone_ids():
		for id in world.zone(z).ctx.actors:
			assert_false(seen.has(id), "id %d used twice" % id)
			seen[id] = true


## Millbrook's east edge (to Greenfields): its last column.
func _east() -> int:
	return world.zone(&"town").grid.width - 1


func test_walking_off_the_edge_moves_the_hero() -> void:
	_walk_to(Vector2i(_east(), 12))
	world.submit(hero.id, {"type": "step", "to": Vector2i(_east() + 1, 12)})
	var events := world.advance(0.3)
	assert_eq(world.zone_of(hero.id).zone.id, &"greenfields")
	assert_eq(hero.tile(), Vector2i(0, 25), "on the very edge of the next map, same row + offset")
	assert_null(world.zone(&"town").get_actor(hero.id), "gone from town")
	assert_true(events.any(func(e): return e.type == "zone_change" and e.to == &"greenfields"))
	# Intents now go to the new zone; stepping onto the edge tile itself doesn't bounce you back.
	world.submit(hero.id, {"type": "step", "to": Vector2i(1, 25)})
	world.advance(0.3)
	assert_eq(hero.tile(), Vector2i(1, 25))
	world.submit(hero.id, {"type": "step", "to": Vector2i(0, 25)})
	world.advance(0.3)
	assert_eq(world.zone_of(hero.id).zone.id, &"greenfields")


func test_any_edge_tile_works_and_back_again() -> void:
	for row in [1, 5, 16]:
		_walk_to(Vector2i(_east(), row))
		world.submit(hero.id, {"type": "step", "to": Vector2i(_east() + 1, row)})
		world.advance(0.3)
		assert_eq(world.zone_of(hero.id).zone.id, &"greenfields", "row %d" % row)
		assert_eq(hero.tile(), Vector2i(0, row + 13))
		world.submit(hero.id, {"type": "step", "to": Vector2i(-1, row + 13)})
		world.advance(0.3)
		assert_eq(world.zone_of(hero.id).zone.id, &"town")
		assert_eq(hero.tile(), Vector2i(_east(), row))


func test_edges_without_a_neighbour_are_walls() -> void:
	world.move_hero(hero.id, &"greenfields", Vector2i(5, 29))
	world.submit(hero.id, {"type": "step", "to": Vector2i(5, 30)}) # Greenfields' south edge leads nowhere
	var events := world.advance(0.3)
	assert_eq(world.zone_of(hero.id).zone.id, &"greenfields")
	assert_eq(hero.tile(), Vector2i(5, 29))
	assert_true(events.any(func(e): return e.type == "rejected" and e.reason == "blocked"))


func test_edges_are_refused_in_combat() -> void:
	_walk_to(Vector2i(_east(), 9))
	hero.combat_until = world.now + 100.0
	world.submit(hero.id, {"type": "step", "to": Vector2i(_east() + 1, 9)})
	var events := world.advance(0.3)
	assert_eq(world.zone_of(hero.id).zone.id, &"town")
	assert_true(events.any(func(e): return e.type == "rejected" and e.reason == "in_combat"))


func test_events_carry_their_zone() -> void:
	var events := world.advance(0.2)
	world.submit(hero.id, {"type": "cast", "ability": &"heal", "target": hero.id})
	events = world.step()
	assert_true(events.all(func(e): return e.zone == &"town"))


func test_snapshot_only_contains_the_viewers_zone() -> void:
	var snap := Snapshot.capture(world.zone_of(hero.id), hero.id)
	assert_eq(snap.zone, &"town")
	var town_enemies: Array = world.zone(&"town").enemies().map(func(e): return e.id)
	var seen: Array = snap.actors.filter(func(d): return d.kind == Snapshot.KIND_ENEMY)
	assert_eq(seen.size(), town_enemies.size(), "Millbrook's own raiders (quest 1-01) and nothing else")
	assert_true(seen.all(func(d): return town_enemies.has(d.id)), "no wolves from Greenfields in the town snapshot")
	assert_eq(snap.actors.filter(func(d): return d.kind == Snapshot.KIND_HERO).size(), 1)


func test_release_uses_a_graveyard_in_the_same_zone() -> void:
	world.move_hero(hero.id, &"town", Vector2i(20, 20))
	hero.die()
	world.submit(hero.id, {"type": "release"})
	world.step()
	assert_eq(world.zone_of(hero.id).zone.id, &"town")
	assert_eq(hero.tile(), Vector2i(13, 11), "Millbrook's graveyard, by the village well")


func test_a_zone_without_a_graveyard_releases_to_its_hero_spawn() -> void:
	# Greenfields sends you to Millbrook since 2026-12-09; a copy of it that doesn't.
	var z: ZoneDef = db.zones[&"greenfields"].duplicate()
	z.id = &"bare_fields"
	z.respawn_zone = &""
	z.graveyards = []
	var w := World.new([z], db.rules, 3, &"bare_fields")
	var h := w.add_saved_hero(CharacterData.new_character("Bare", db.heroes[&"adventurer"]), db)
	w.move_hero(h.id, &"bare_fields", Vector2i(20, 8))
	h.die()
	w.submit(h.id, {"type": "release"})
	w.step()
	assert_eq(w.zone_of(h.id).zone.id, &"bare_fields")
	assert_lte(GridModel.distance(h.tile(), z.hero_spawns[0]), 1)


func test_dying_in_greenfields_respawns_in_millbrook() -> void:
	world.move_hero(hero.id, &"greenfields", Vector2i(20, 8))
	hero.die()
	world.submit(hero.id, {"type": "release"})
	world.step()
	assert_eq(world.zone_of(hero.id).zone.id, &"town", "Greenfields sends you home to Millbrook")
	assert_lte(GridModel.distance(hero.tile(), Vector2i(13, 11)), 1, "by the village well")


func test_world_steps_all_zones_on_one_clock() -> void:
	world.advance(1.0)
	for z in world.zone_ids():
		assert_almost_eq(world.zone(z).now, world.now, 0.0001)
