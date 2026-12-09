extends GutTest
## The Burrowing Wyrm (Act I rework, 2026-12-09): it bites what stands in front
## of it, and dives after a hero too far away: underground it can't be targeted
## and leaves a "tunnel" trail, then the ground bulges under the hero for a second
## (the emerge circle), it bursts out (damage, a 1 s stun) and throws the tile up
## a level. Its dug earth takes the colour of the ground it's under.

var world: WorldSim
var hero: Hero
var wyrm: Enemy
var def: EnemyDef


func before_each() -> void:
	ContentDB.rules.timing_bars_enabled = false
	ContentDB.rules.party_scaling = false
	var zone := ZoneDef.new()
	zone.id = &"road"
	var rows: PackedStringArray = []
	var walk: PackedStringArray = []
	for y in 40:
		rows.append("0".repeat(40))
		walk.append(".".repeat(40))
	zone.height_rows = rows
	zone.walk_rows = walk
	zone.graveyards = [Vector2i(0, 0)]
	zone.hero_spawns = [Vector2i(10, 20)]
	world = WorldSim.new(zone, ContentDB.rules, 3)
	def = ContentDB.enemies[&"burrowing_wyrm"]
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 5000, Stat.Id.MANA: 500, Stat.Id.PHYS_DEF: 10, Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	hero.move.place(Vector2i(10, 20))
	wyrm = world.add_enemy(def, Vector2i(18, 20))


func after_each() -> void:
	ContentDB.rules.timing_bars_enabled = true
	ContentDB.rules.party_scaling = true


func _run(seconds: float) -> Array:
	var seen := []
	for i in roundi(seconds / world.rules.tick_seconds):
		seen.append_array(world.step())
	return seen


func _pull() -> void:
	wyrm.threat.add(hero.id, 10.0)


func test_data_and_art() -> void:
	assert_not_null(def.emerge_ability)
	assert_eq(def.emerge_ability.telegraph_seconds, 1.0)
	var art: CreatureArtDef = def.art
	assert_eq(art.rows.size(), 8)
	assert_eq(art.frame_count("burrow"), 10)
	assert_eq(art.frame_count("emerge"), 14)
	assert_eq(art.frame_count("bite"), 21)
	var hollowed: EnemyDef = ContentDB.enemies[&"hollowed_wyrm"]
	assert_gt(hollowed.level, def.level)
	assert_gt(hollowed.stats.hp, def.stats.hp)
	assert_true(hollowed.art.recolor, "Hollowed wyrms are drawn grey")


func test_it_dives_tunnels_unseen_and_emerges_under_the_hero() -> void:
	_pull()
	world.step()
	assert_eq(wyrm.burrow_phase, &"dive", "a hero 8 tiles off: it dives")
	_run(def.dive_seconds + 0.1)
	assert_eq(wyrm.burrow_phase, &"under")
	assert_true(wyrm.evading, "underground it can't be targeted")
	var start := wyrm.move.pos.distance_to(hero.move.pos)
	var tunnels := 0
	var emerged := false
	for i in 120:
		world.step()
		if wyrm.burrow_phase == &"emerge":
			emerged = true
			break
	assert_true(emerged, "it comes up within its tunnelling time")
	assert_lt(wyrm.move.pos.distance_to(hero.move.pos), start, "it tunnelled toward the hero")
	assert_true(wyrm.evading, "still hidden while the ground bulges")
	assert_false(world.pending_hits().is_empty(), "the emerge circle is telegraphed")
	var hp := hero.hp
	var h0 := world.grid.height_at(wyrm.tile())
	_run(def.emerge_ability.telegraph_seconds + 0.1)
	assert_lt(hero.hp, hp, "it bursts out under the hero")
	assert_true(hero.buffs.is_stunned(world.now), "and stuns them")
	assert_false(wyrm.evading, "out of the ground it can be hit again")
	assert_eq(world.grid.height_at(wyrm.tile()), h0 + def.emerge_levels, "its tile is thrown up")
	_run(def.emerge_seconds)
	assert_eq(wyrm.burrow_phase, &"", "back on the surface")


func test_tunnel_events_mark_each_tile() -> void:
	_pull()
	var events := _run(def.dive_seconds + 2.0)
	var types := events.map(func(e): return e.type)
	assert_true(types.has("burrow"))
	var tiles := events.filter(func(e): return e.type == "tunnel").map(func(e): return e.tile)
	assert_gt(tiles.size(), 2, "a trail tile for each tile dug under")
	for i in range(1, tiles.size()):
		assert_ne(tiles[i], tiles[i - 1], "one event per new tile")


func test_it_bites_a_hero_beside_it_instead_of_diving() -> void:
	hero.move.place(Vector2i(17, 20))
	_pull()
	var hp := hero.hp
	_run(1.5)
	assert_eq(wyrm.burrow_phase, &"", "no need to dive")
	assert_lt(hero.hp, hp, "it bit")


func test_dirt_takes_the_colour_of_the_ground() -> void:
	var road: ZoneDef = ContentDB.zones[&"deepcut_road"]
	var ts: TilesetData = ContentDB.tilesets[road.tileset]
	var grass := Vector2i(-1, -1)
	var red := Vector2i(-1, -1)
	for y in road.terrain_rows.size():
		for x in road.terrain_rows[y].length():
			var t := road.terrain_at(Vector2i(x, y))
			if grass.x < 0 and t.begins_with("grass"):
				grass = Vector2i(x, y)
			if red.x < 0 and (t.contains("red") or t.contains("canyon")):
				red = Vector2i(x, y)
	assert_ne(grass, Vector2i(-1, -1), "the road has grass")
	assert_ne(red, Vector2i(-1, -1), "and red earth")
	var g := DirtColor.for_tile(road, grass, ContentDB.tilesets)
	var r := DirtColor.for_tile(road, red, ContentDB.tilesets)
	assert_ne(g, DirtColor.PLACEHOLDER)
	assert_gt(g.g, g.b, "dirt on grass is greenish")
	assert_gt(r.r, r.g, "dirt on red earth is red")
	assert_ne(g, r)
	assert_eq(DirtColor.for_tile(null, Vector2i.ZERO, ContentDB.tilesets), DirtColor.PLACEHOLDER)


## Playtest 2026-12-08: once it has surfaced it never walks; it only moves by
## tunnelling (its art lives in its mound).
func test_a_surfaced_wyrm_never_walks() -> void:
	assert_true(def.moves_only_underground)
	hero.move.place(Vector2i(16, 20)) # 2 tiles off: out of its bite
	wyrm.burrow_ready_at = 1000.0 # burrowing on cooldown: it can't dive
	_pull()
	var start := wyrm.move.pos
	for i in roundi(4.0 / world.rules.tick_seconds):
		world.step()
		assert_eq(wyrm.burrow_phase, &"", "it stays up")
		assert_false(wyrm.move.is_moving(world.now), "and never walks on the surface")
	assert_eq(wyrm.move.pos, start, "it stands where it came up")


func test_after_emerging_it_stays_put_until_it_dives_again() -> void:
	_pull()
	_run(def.dive_seconds + 0.1)
	for i in 160:
		world.step()
		if wyrm.burrow_phase == &"":
			break
	assert_eq(wyrm.burrow_phase, &"", "it came up")
	wyrm.burrow_ready_at = 1000.0
	hero.move.place(Vector2i(2, 2)) # the hero runs off
	var up := wyrm.move.pos
	_run(3.0)
	assert_eq(wyrm.move.pos, up, "it doesn't chase on the surface")


func test_it_tunnels_home_when_it_evades() -> void:
	wyrm.home_tile = Vector2i(30, 20)
	wyrm.state = Enemy.State.COMBAT
	var events := _run(0.2) # no threat: it evades
	assert_eq(wyrm.state, Enemy.State.EVADING)
	events.append_array(_run(9.0))
	var types := events.map(func(e): return e.type)
	assert_true(types.has("burrow"), "it digs down to go home")
	assert_true(types.has("tunnel"), "leaving a trail")
	assert_lt(wyrm.move.pos.distance_to(Vector2(30, 20)), 0.6, "it reached home")
	assert_eq(wyrm.burrow_phase, &"", "and came up there")
	assert_eq(wyrm.state, Enemy.State.IDLE)


func test_other_burrowers_still_walk() -> void:
	assert_false(ContentDB.enemies[&"glowfen_spitter"].moves_only_underground)
	assert_false(ContentDB.enemies[&"riverwyrm"].moves_only_underground)
	for id in [&"hollowed_wyrm", &"hollowed_wyrmling", &"hollow_broodmother"]:
		assert_true(ContentDB.enemies[id].moves_only_underground, id)
