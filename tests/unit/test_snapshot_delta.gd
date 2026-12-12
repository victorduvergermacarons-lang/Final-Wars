extends GutTest
## Delta snapshots (Snapshot.strip / fill): the host leaves out what equals the
## last keyframe; the client fills it back in and ends up with the same world.

const ContentDBScript := preload("res://autoload/content_db.gd")
const LEGACY_HERO := preload("res://tests/fixtures/legacy_adventurer.tres")

var db
var world: WorldSim
var hero: Hero
var other: Hero
var mirror: ClientWorld


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func before_each() -> void:
	var zone: ZoneDef = db.zones[&"greenfields"]
	world = WorldSim.new(zone, db.rules, 7)
	hero = world.add_hero(LEGACY_HERO)
	hero.display_name = "Ann"
	other = world.add_hero(LEGACY_HERO)
	other.display_name = "Bo"
	hero.move.place(Vector2i(10, 20))
	other.move.place(Vector2i(15, 20))
	mirror = ClientWorld.new(zone, db.rules, db)
	mirror.local_hero_id = hero.id


## A snapshot sent over the wire (so nothing is shared with the host's dicts).
func _wire(snap: Dictionary) -> Dictionary:
	return bytes_to_var(var_to_bytes(snap))


func test_a_delta_leaves_out_what_did_not_change_and_is_smaller() -> void:
	var full := Snapshot.capture(world, hero.id)
	var kf := Snapshot.keyframe_of(full)
	world.step()
	var delta := Snapshot.capture(world, hero.id)
	Snapshot.strip(delta, kf)
	assert_true(delta.delta)
	var d: Dictionary = delta.actors[0]
	assert_false(d.has("name"))
	assert_false(d.has("stats"))
	assert_true(d.has("move"), "positions always go")
	assert_false(d.private.has("bag"))
	assert_true(d.private.has("ack"))
	assert_lt(var_to_bytes(delta).size(), var_to_bytes(full).size() / 2)


func test_the_client_rebuilds_the_same_world_from_deltas() -> void:
	var full := Snapshot.capture(world, hero.id)
	var kf := Snapshot.keyframe_of(full)
	mirror.apply_snapshot(_wire(full))
	other.display_name = "Bo the Brave" # a change after the keyframe
	world.step()
	var delta := Snapshot.capture(world, hero.id)
	Snapshot.strip(delta, kf)
	mirror.apply_snapshot(_wire(delta))
	assert_eq(mirror.actors().size(), world.ctx.actors.size())
	var h := mirror.local_hero()
	assert_eq(h.display_name, "Ann")
	assert_true(h.stats.equals(hero.stats))
	assert_true(h.base_stats.equals(hero.base_stats))
	assert_eq(mirror.get_actor(other.id).display_name, "Bo the Brave")
	var wolf := mirror.get_actor(world.enemies()[0].id) as Enemy
	assert_eq(wolf.spawn_tile, world.enemies()[0].spawn_tile)
	# The same delta again (the change is repeated until the next keyframe).
	world.step()
	var again := Snapshot.capture(world, hero.id)
	Snapshot.strip(again, kf)
	mirror.apply_snapshot(_wire(again))
	assert_eq(mirror.get_actor(other.id).display_name, "Bo the Brave")


func test_a_lost_delta_changes_nothing() -> void:
	var full := Snapshot.capture(world, hero.id)
	var kf := Snapshot.keyframe_of(full)
	mirror.apply_snapshot(_wire(full))
	other.display_name = "Bo the Brave"
	world.step()
	world.step() # the delta of this tick is "lost"; the next one still carries the name
	var delta := Snapshot.capture(world, hero.id)
	Snapshot.strip(delta, kf)
	mirror.apply_snapshot(_wire(delta))
	assert_eq(mirror.get_actor(other.id).display_name, "Bo the Brave")


func test_without_its_keyframe_an_actor_waits_for_the_next() -> void:
	var kf := Snapshot.keyframe_of(Snapshot.capture(world, hero.id))
	world.step()
	var delta := Snapshot.capture(world, hero.id)
	Snapshot.strip(delta, kf)
	mirror.apply_snapshot(_wire(delta)) # the keyframe never arrived
	assert_eq(mirror.actors().size(), 0, "nothing half-built")
	mirror.apply_snapshot(_wire(Snapshot.capture(world, hero.id)))
	assert_eq(mirror.actors().size(), world.ctx.actors.size())
