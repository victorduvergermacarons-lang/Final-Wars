extends GutTest
## Act I milestone 2, the zones: every linked map edge leads where it says and
## back, players spread over different zones at once, released heroes from the
## roads and towns beyond respawn at the Crossing's shrine, and the music follows
## the zone's region as you walk between regions.

const ContentDBScript := preload("res://autoload/content_db.gd")
const SETTINGS := "user://test_act1_zones_settings.cfg"

var db
var world: World


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func before_each() -> void:
	world = World.new(db.zones.values(), db.rules, 3, &"town", db.quests)
	world.enable_debug(db)


func _hero(hero_name: String) -> Hero:
	return world.add_saved_hero(CharacterData.new_character(hero_name, db.heroes[&"adventurer"]), db)


func _zone_id(h: Hero) -> StringName:
	return world.zone_of(h.id).zone.id


## Walks `h` (in its zone) to `goal` on foot (out of combat).
func _walk(h: Hero, goal: Vector2i) -> bool:
	var sim := world.zone_of(h.id)
	var path := Pathfinder.find_path(sim.grid, h.tile(), goal, 2, sim.occupied_tiles(h), -1, 20000)
	for i in range(1, path.size()):
		world.submit(h.id, {"type": "step", "to": path[i]})
		world.advance(db.rules.walk_tile_seconds + 0.05)
	return h.tile() == goal


## Tiles on zone `z`'s side `side` from which walking off leads into the next zone.
func _edge_tiles(z: ZoneDef, side: Vector2i) -> Array:
	var grid := GridModel.from_zone(z)
	var out := []
	for y in grid.depth:
		for x in grid.width:
			var p := Vector2i(x, y)
			if grid.is_walkable(p) and not grid.in_bounds(p + side):
				out.append(p)
	return out


# --- The map --------------------------------------------------------------------

const TIDEREACH_ZONES := [&"blackwater_run", &"lunhaven", &"river_lowlands", &"weaverfall", &"canopy_walk",
		&"moonwave_estuary", &"moonwater_lagoon", &"ark_landing", &"glowfen_ponds", &"cleared_lands",
		&"drowned_dig", &"moon_tide"]


func test_every_zone_has_its_region_and_music() -> void:
	var expect := {&"town": Regions.Id.HEARTLAND, &"crossing": Regions.Id.HEARTLAND, &"greenfields": Regions.Id.HEARTLAND,
			&"deepcut_road": Regions.Id.BEDRUN, &"deepcut": Regions.Id.BEDRUN,
			&"windsteppe": Regions.Id.VAEL,
			&"silent_shaft": Regions.Id.BEDRUN}
	for id in TIDEREACH_ZONES:
		expect[id] = Regions.Id.TIDEREACH
	assert_eq(db.zones.size(), expect.size(), "every zone is listed here")
	for id in expect:
		assert_eq(db.zones[id].region, expect[id], "%s is in %s" % [id, Regions.display_name(expect[id])])
	for id in [&"town", &"crossing", &"deepcut"]:
		assert_eq(db.zones[id].music_context, MusicTrackDef.Context.TOWN, "%s is a town" % id)
	for id in [&"deepcut_road", &"windsteppe"]:
		assert_eq(db.zones[id].music_context, MusicTrackDef.Context.EXPLORE, "%s is the open road" % id)
	assert_eq(db.zones[&"silent_shaft"].music_context, MusicTrackDef.Context.DUNGEON, "the Silent Shaft is a dungeon")
	var keys := SoundCatalog.new(db).keys()
	for k in [&"ambience_town", &"ambience_crossing", &"ambience_deepcut", &"ambience_deepcut_road",
			&"ambience_windsteppe", &"ambience_ark_landing"]:
		assert_true(keys.has(k), "%s is a sound key" % k)


func test_the_zones_have_what_the_brief_asks_for() -> void:
	var decor := func(id: StringName, kind: ZoneDecor.Kind) -> int:
		return db.zones[id].decor.filter(func(d): return d.kind == kind).size()
	var npcs := func(id: StringName) -> Array:
		return db.zones[id].npcs.map(func(n): return n.npc.id)
	var terrain := func(id: StringName, name: String) -> int:
		var z: ZoneDef = db.zones[id]
		var n := 0
		for row in z.terrain_rows:
			for c in row:
				if z.terrain_legend.get(c, "") == name:
					n += 1
		return n
	# Millbrook: a blue river (since the Act I rework), a well, eight cottages
	# (Heartland art), the healer's hut, apple trees in the orchard.
	assert_eq(terrain.call(&"town", "grey_water"), 0, "Millbrook: the river runs blue")
	assert_gt(terrain.call(&"town", "water"), 30, "the river")
	assert_eq(decor.call(&"town", ZoneDecor.Kind.WELL), 1, "a well")
	var art := func(id: StringName, file: String) -> int:
		return db.zones[id].decor.filter(func(d): return d.art != null and d.art.resource_path.ends_with(file)).size()
	assert_eq(art.call(&"town", "HL-01-1.png") + art.call(&"town", "HL-01-2.png"), 8, "eight cottages")
	assert_eq(art.call(&"town", "HL-01-3.png"), 1, "the healer's hut")
	assert_gte(art.call(&"town", "HL-03-2.png"), 4, "apple trees")
	assert_eq(art.call(&"crossing", "HL-02-1.png"), 1, "the Floor Guild Hall")
	assert_eq(art.call(&"crossing", "HL-02-2.png"), 1, "the Crossed Keys Inn")
	assert_true(npcs.call(&"town").has(&"healer_wenna"))
	# The Crossing: guild hall and board, vendors, inn, the shrine.
	for n in [&"guild_board", &"warden_dorne", &"trader_tamsin", &"apothecary_odo", &"innkeeper_bram"]:
		assert_true(npcs.call(&"crossing").has(n), "the Crossing has %s" % n)
	assert_eq(decor.call(&"crossing", ZoneDecor.Kind.SHRINE), 1, "the graveyard shrine")
	assert_false(db.zones[&"crossing"].graveyards.is_empty())
	assert_true(db.npcs[&"trader_tamsin"].sells.size() > 0 and db.npcs[&"apothecary_odo"].sells.size() > 0, "two vendors")
	# Deepcut: red canyon, mine entrance, steward, Mine Board, ore carts, the stream.
	assert_gt(terrain.call(&"deepcut", "red_rock"), 200, "red canyon walls")
	assert_gte(decor.call(&"deepcut", ZoneDecor.Kind.MINE), 1, "a mine entrance")
	assert_gte(decor.call(&"deepcut", ZoneDecor.Kind.CART), 3, "ore carts")
	assert_gt(terrain.call(&"deepcut", "grey_water"), 40, "the polluted stream")
	for n in [&"mine_board", &"steward_brann", &"collapsed_shaft"]:
		assert_true(npcs.call(&"deepcut").has(n), "Deepcut has %s" % n)
	# Windsteppe: gers, cairns, dry wells, stags (in place of the herds since 2026-11-19), iron wolves.
	assert_gte(decor.call(&"windsteppe", ZoneDecor.Kind.GER), 6, "felt tents")
	assert_gte(decor.call(&"windsteppe", ZoneDecor.Kind.CAIRN), 5, "stone cairns")
	assert_gte(decor.call(&"windsteppe", ZoneDecor.Kind.DRY_WELL), 2, "dry wells")
	assert_eq(ContentDB.zones[&"windsteppe"].enemy_spawns.filter(func(s): return s.enemy.id == &"stag").size(), 4, "stags")
	var wolves: Array = db.zones[&"windsteppe"].enemy_spawns.filter(func(s): return s.enemy.id == &"iron_wolf")
	assert_gte(wolves.size(), 4, "iron wolves")
	assert_true(wolves.all(func(s): return not s.patrol.is_empty()), "that roam")
	# Height levels: every new zone has cliffs (3+ levels) and somewhere higher to stand.
	for id in [&"town", &"crossing", &"deepcut_road", &"deepcut", &"windsteppe"]:
		var grid := GridModel.from_zone(db.zones[id])
		var cliff := false
		var high := false
		for y in grid.depth:
			for x in grid.width:
				var p := Vector2i(x, y)
				if grid.is_walkable(p) and grid.height_at(p) >= 2:
					high = true
				for d in GridModel.DIRECTIONS:
					if grid.in_bounds(p + d) and grid.height_at(p) - grid.height_at(p + d) >= 3:
						cliff = true
		assert_true(cliff and high, "%s uses height: cliffs %s, high ground %s" % [id, cliff, high])


## Walking the Road to Deepcut never pulls an enemy (2026-12-08 playtest): every
## spawn, and every patrol point, is farther from every road tile (path or ford)
## than its aggro radius plus a margin of 2 tiles, and stands on walkable ground
## reachable from the road.
const ROAD_AGGRO_MARGIN := 2


func test_enemies_on_the_road_to_deepcut_stay_out_of_aggro_range_of_the_road() -> void:
	var z: ZoneDef = db.zones[&"deepcut_road"]
	var grid := GridModel.from_zone(z)
	var road: Array[Vector2i] = []
	for y in z.terrain_rows.size():
		for x in z.get_width():
			if z.terrain_at(Vector2i(x, y)) in ["path", "ford"]:
				road.append(Vector2i(x, y))
	assert_gt(road.size(), 100, "the road")
	assert_gt(z.enemy_spawns.size(), 0)
	for s in z.enemy_spawns:
		var points: Array[Vector2i] = [s.tile]
		points.append_array(s.patrol)
		for p in points:
			var nearest := 1 << 30
			for r in road:
				nearest = mini(nearest, GridModel.distance(p, r))
			assert_gt(nearest, s.enemy.aggro_radius + ROAD_AGGRO_MARGIN,
					"%s at %s is %d tiles from the road (aggro %d)" % [s.enemy.id, p, nearest, s.enemy.aggro_radius])
			assert_true(grid.is_walkable(p), "%s stands on walkable ground at %s" % [s.enemy.id, p])
			var path := Pathfinder.find_path(grid, road[0], p, 2, {}, -1, 20000)
			assert_false(path.is_empty(), "%s at %s can be reached from the road" % [s.enemy.id, p])


## Greenfields, through Millbrook's east (screen south-east) side, sits between
## Millbrook's fields (10) and farms (14): no level-1 wolves there any more.
func test_greenfields_enemies_fit_their_place_beside_millbrook() -> void:
	for s in db.zones[&"greenfields"].enemy_spawns:
		var lv: int = s.level if s.level > 0 else s.enemy.level
		if s.enemy.elite:
			assert_gte(lv, 14, "%s, an elite" % s.enemy.id)
			continue
		assert_between(lv, 10, 14, "%s at %s is level %d" % [s.enemy.id, s.tile, lv])


func test_the_crossing_is_the_hub() -> void:
	var links := func(id: StringName) -> Array:
		return db.zones[id].edges.map(func(e): return e.to_zone)
	assert_eq(links.call(&"crossing").size(), 3)
	for id in [&"town", &"deepcut_road", &"ark_landing"]:
		assert_true(links.call(&"crossing").has(id), "the Crossing leads to %s" % id)
	assert_eq(links.call(&"deepcut_road"), [&"crossing", &"deepcut"])
	assert_eq(links.call(&"deepcut"), [&"deepcut_road"])
	assert_eq(links.call(&"windsteppe"), [&"town"])
	for id in [&"greenfields", &"windsteppe", &"crossing"]:
		assert_true(links.call(&"town").has(id), "Millbrook still leads to %s" % id)


func test_every_linked_edge_leads_there_and_back() -> void:
	var h := _hero("Walker")
	for z: ZoneDef in db.zones.values():
		for edge in z.edges:
			var tiles := _edge_tiles(z, edge.side).filter(func(p): return z.edge_toward(edge.side, p) == edge)
			assert_gte(tiles.size(), 2, "%s has a way to %s" % [z.id, edge.to_zone])
			var from: Vector2i = tiles[tiles.size() / 2]
			world.move_hero(h.id, z.id, from)
			h.move.place(from)
			world.advance(0.1)
			world.submit(h.id, {"type": "step", "to": from + edge.side})
			world.advance(0.3)
			assert_eq(_zone_id(h), edge.to_zone, "%s %s -> %s" % [z.id, from, edge.to_zone])
			var arrived := h.tile()
			world.submit(h.id, {"type": "step", "to": arrived - edge.side})
			world.advance(0.3)
			assert_eq(_zone_id(h), z.id, "and back from %s %s to %s" % [edge.to_zone, arrived, z.id])
			assert_lte(GridModel.distance(h.tile(), from), 2, "%s: back where it left (%s, left from %s)" % [z.id, h.tile(), from])


# --- Co-op across zones -----------------------------------------------------------

func test_players_can_be_in_different_zones() -> void:
	var ann := _hero("Ann")
	var bob := _hero("Bob")
	var cara := _hero("Cara")
	# Ann takes the south gate to the Crossing, Bob the east side to Greenfields.
	var town := world.zone(&"town")
	assert_true(_walk(ann, Vector2i(9, town.grid.depth - 1)), "Ann at the south gate")
	world.submit(ann.id, {"type": "step", "to": Vector2i(9, town.grid.depth)})
	var events := world.advance(0.3)
	assert_eq(_zone_id(ann), &"crossing")
	assert_eq(ann.tile(), Vector2i(9, 0), "on the Crossing's north gate")
	assert_true(events.any(func(e): return e.type == "zone_change" and e.target == ann.id and e.to == &"crossing"))
	assert_true(_walk(bob, Vector2i(town.grid.width - 1, 9)))
	world.submit(bob.id, {"type": "step", "to": Vector2i(town.grid.width, 9)})
	world.advance(0.3)
	assert_eq(_zone_id(bob), &"greenfields")
	assert_eq(_zone_id(cara), &"town", "Cara stays home")
	# Each sees only their own zone.
	for pair in [[ann, &"crossing"], [bob, &"greenfields"], [cara, &"town"]]:
		var snap := Snapshot.capture(world.zone_of(pair[0].id), pair[0].id)
		assert_eq(snap.zone, pair[1])
		var heroes: Array = snap.actors.filter(func(d): return d.kind == Snapshot.KIND_HERO)
		assert_eq(heroes.size(), 1, "%s sees only themselves" % pair[0].display_name)
	# Events are tagged with their zone, so each client only gets its own.
	world.submit(ann.id, {"type": "face", "dir": Vector2i.DOWN})
	events = world.advance(0.2)
	for e in events:
		assert_has([&"crossing", &"greenfields", &"town", &"windsteppe", &"deepcut", &"deepcut_road"]
				+ TIDEREACH_ZONES, e.zone)
	# Ann carries on east to Deepcut while Bob comes back: zones fill and empty.
	world.move_hero(ann.id, &"crossing", Vector2i(37, 19))
	assert_true(_walk(ann, Vector2i(39, 19)))
	world.submit(ann.id, {"type": "step", "to": Vector2i(40, 19)})
	world.advance(0.3)
	assert_eq(_zone_id(ann), &"deepcut_road")
	assert_eq(ann.tile(), Vector2i(0, 10), "the road's west end (row 19 - 9)")
	world.submit(bob.id, {"type": "step", "to": Vector2i(-1, bob.tile().y)})
	world.advance(0.3)
	assert_eq(_zone_id(bob), &"town", "Bob is back in Millbrook with Cara")
	assert_eq(world.zone(&"town").heroes().size(), 2)
	assert_eq(world.zone(&"deepcut_road").heroes().size(), 1)
	assert_true(world.zone(&"crossing").heroes().is_empty())


func test_quest_progress_needs_the_party_in_the_same_zone() -> void:
	var ann := _hero("Ann")
	var bob := _hero("Bob")
	for h in [ann, bob]:
		h.level = 4
		QuestLog.accept(h, db.quests[&"act1_03_wells_for_the_windsteppe"])
	world.move_hero(ann.id, &"windsteppe", Vector2i(30, 16))
	world.move_hero(bob.id, &"crossing", Vector2i(17, 20))
	var steppe := world.zone(&"windsteppe")
	var wolf: Enemy = steppe.add_enemy(db.enemies[&"iron_wolf"], steppe.find_free_tile_near(ann.tile() + Vector2i(2, 0)))
	wolf.threat.add(ann.id, 1.0)
	var hits: Array[Dictionary] = []
	AbilityResolver.deal_damage(steppe.ctx, ann, wolf, &"S01", 9999.0, false, hits)
	steppe._emit_resolved(hits)
	var q: QuestDef = db.quests[&"act1_03_wells_for_the_windsteppe"]
	assert_eq(QuestLog.progress(ann, q, 1), 1, "Ann's kill counts for Ann")
	assert_eq(QuestLog.progress(bob, q, 1), 0, "not for Bob, two zones away")


# --- Death and the shrine ------------------------------------------------------------

func test_released_heroes_respawn_at_the_crossing_shrine() -> void:
	var crossing := world.zone(&"crossing")
	var shrine: Vector2i = crossing.zone.graveyards[0]
	# (The Windsteppe, off Millbrook's side since the world grid, sends you to Millbrook:
	# test_a_released_hero_leaves_the_fight_behind.)
	for zid in [&"deepcut_road", &"deepcut", &"crossing"]:
		var h := _hero("Fallen")
		var sim := world.zone(zid)
		world.move_hero(h.id, zid, sim.zone.hero_spawns[0])
		h.die()
		world.submit(h.id, {"type": "release"})
		var events := world.step()
		assert_eq(_zone_id(h), &"crossing", "died in %s: back at the Crossing" % zid)
		assert_lte(GridModel.distance(h.tile(), shrine), 1, "at the shrine")
		assert_true(h.alive)
		assert_almost_eq(h.hp, roundf(h.current_stats(world.now).hp * db.rules.release_fraction), 1.0, "at half health")
		assert_true(events.any(func(e): return e.type == "release" and e.target == h.id and e.zone == &"crossing"),
				"the release is announced in the Crossing")
		if zid != &"crossing":
			assert_true(events.any(func(e): return e.type == "zone_change" and e.target == h.id and e.to == &"crossing"))
			assert_null(sim.get_actor(h.id), "gone from %s" % zid)
		world.remove_hero(h.id)


func test_millbrook_keeps_its_graveyard_and_greenfields_sends_you_there() -> void:
	var h := _hero("Local")
	h.die()
	world.submit(h.id, {"type": "release"})
	world.step()
	assert_eq(_zone_id(h), &"town")
	var grave: Vector2i = world.zone(&"town").zone.graveyards[0]
	assert_eq(h.tile(), grave)
	# By the village well, not among the farm wolves (2026-12-08 playtest).
	var well: ZoneDecor = null
	for d in db.zones[&"town"].decor:
		if d.label == "Village Well":
			well = d
	assert_not_null(well)
	assert_lte(GridModel.distance(grave, well.tile), 2, "next to the village well")
	for s in db.zones[&"town"].enemy_spawns:
		assert_gt(GridModel.distance(grave, s.tile), s.enemy.aggro_radius + 4, "%s at %s is far from the graveyard" % [s.enemy.id, s.tile])
	world.move_hero(h.id, &"greenfields", Vector2i(2, 25))
	h.die()
	world.submit(h.id, {"type": "release"})
	world.step()
	assert_eq(_zone_id(h), &"town", "Greenfields, south-east of Millbrook, sends you back to Millbrook")
	assert_lte(GridModel.distance(h.tile(), grave), 1)


func test_a_released_hero_leaves_the_fight_behind() -> void:
	var ann := _hero("Ann")
	var bob := _hero("Bob")
	for h in [ann, bob]:
		world.move_hero(h.id, &"windsteppe", Vector2i(52, 21))
	var steppe := world.zone(&"windsteppe")
	var wolf: Enemy = steppe.add_enemy(db.enemies[&"iron_wolf"], Vector2i(50, 21))
	wolf.threat.add(ann.id, 5.0)
	wolf.threat.add(bob.id, 1.0)
	ann.die()
	world.submit(ann.id, {"type": "release"})
	world.step()
	assert_eq(_zone_id(ann), &"town", "the Windsteppe sends you to Millbrook, its neighbour")
	assert_false(wolf.threat.ids().has(ann.id), "the wolf forgets Ann")
	assert_true(wolf.threat.ids().has(bob.id), "Bob is still in the fight on the Windsteppe")
	assert_eq(_zone_id(bob), &"windsteppe")


# --- Debug ------------------------------------------------------------------------

func test_goto_takes_you_to_any_zone() -> void:
	var h := _hero("Tester")
	world.submit(h.id, {"type": "debug", "line": "goto ark_landing"})
	world.step()
	assert_eq(_zone_id(h), &"ark_landing")
	assert_eq(h.tile(), db.zones[&"ark_landing"].hero_spawns[0])
	world.submit(h.id, {"type": "debug", "line": "goto nowhere"})
	var events := world.step()
	assert_eq(_zone_id(h), &"ark_landing")
	assert_true(events.any(func(e): return e.type == "debug" and not e.ok), "an unknown zone is refused")


# --- Music on the move ---------------------------------------------------------------

func test_music_switches_by_region_when_walking_between_regions() -> void:
	var game := Game.new()
	game.settings_path = SETTINGS
	add_child_autofree(game)
	game.start_solo(CharacterData.new_character("Listener", ContentDB.heroes[&"adventurer"]))
	var session: LocalSession = game.session
	await wait_process_frames(3)
	# Millbrook: its own track, or the Crossing's song the world plays there once (item 36).
	assert_has([&"town_millbrook", &"town_crossing"], Audio.current_track.id, "Millbrook's music")
	# Ark Landing (debug goto), Tidereach's way in, plays the water track.
	session.send_intent({"type": "debug", "line": "goto ark_landing"})
	await wait_physics_frames(4)
	await wait_seconds(0.4)
	assert_eq(session.zone().id, &"ark_landing")
	assert_eq(Audio.region, Regions.Id.TIDEREACH)
	assert_eq(Audio.current_track.id, &"explore_tidereach", "Tidereach: its own explore music")
	await wait_seconds(1.8)
	assert_almost_eq(Audio.music_fade(), 1.0, 0.01, "faded in")
	# Walk south-east out of Ark Landing into the Heartland (the Crossing).
	var hero := session.local_hero()
	var edge := Vector2i(session.grid().width - 1, 7)
	hero.move.place(edge)
	await wait_physics_frames(2)
	var water_player: int = Audio._active
	session.send_intent({"type": "step", "to": edge + Vector2i.RIGHT})
	await wait_physics_frames(8)
	await wait_seconds(0.4)
	assert_eq(session.zone().id, &"crossing", "walked into the Heartland")
	assert_eq(Audio.current_track.id, &"town_crossing", "the Crossing's own song")
	assert_ne(Audio._active, water_player, "crossfading on the other player")
	assert_gt(Audio._fade[water_player], 0.0, "the water track is still fading out...")
	assert_lt(Audio._fade[water_player], 1.0)
	await wait_seconds(1.8)
	assert_almost_eq(Audio._fade[water_player], 0.0, 0.01, "...and gone")
	assert_almost_eq(Audio.music_fade(), 1.0, 0.01, "the Crossing's song is in")
	game.free()
	await wait_process_frames(1)
