extends GutTest
## Static checks of every quest on the shipped content (Dec 13 playtest, 2026-12-12), so
## a quest can't silently become impossible:
## - its giver and hand-in exist and stand in a map reachable from Millbrook (a boss
##   fight's victory NPC counts: Caedan in the Silent Shaft);
## - every prerequisite / either-of / excluded id is a quest, there are no cycles, and
##   every quest can be reached from a fresh character (the 2-06 choice: either side);
## - every objective's enemy, NPC, map, tile, path and spot exists, each kill objective's
##   enemy spawns in some map (or is a boss), collect objectives have a dropper that spawns;
## - every map link works both ways and no map holds 30 enemies or more.
## Known orphans are listed in ORPHANED with the reason (reported in PLAYTEST_DEC13.md).

const ContentDBScript := preload("res://autoload/content_db.gd")
const START_ZONE := &"town"
## Quests whose objective can't be done in this build. Goblin Fetishes: the Goblin
## Shamans left Greenfields with the user's map edit (2026-11-17) and the testing
## grounds were retired (2026-11-19), so no fetish drops anywhere.
const ORPHANED := {&"goblin_fetishes": "no Goblin Shaman spawns in any map"}

var db
var npc_zone := {} # npc id -> zone id
var reachable_zones := {}


func before_all() -> void:
	db = ContentDBScript.new()
	for z in db.zones.values():
		for n in z.npcs:
			if n != null and n.npc != null:
				npc_zone[n.npc.id] = z.id
		if z.encounter != null and z.encounter.victory_npc != null:
			npc_zone[z.encounter.victory_npc.id] = z.id
	reachable_zones = _zones_from(START_ZONE)


func after_all() -> void:
	db.free()


func _links(z: ZoneDef) -> Array:
	var out := []
	for e in z.edges:
		if e != null and e.to_zone != &"":
			out.append(e.to_zone)
	for x in z.exits:
		if x != null and x.to_zone != &"":
			out.append(x.to_zone)
	return out


func _zones_from(start: StringName) -> Dictionary:
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var z: ZoneDef = db.zones.get(queue.pop_front())
		if z == null:
			continue
		for to in _links(z):
			if not seen.has(to):
				seen[to] = true
				queue.append(to)
	return seen


func _spawn_zones(enemy_id: StringName) -> Array:
	var out := []
	for z in db.zones.values():
		for s in z.enemy_spawns:
			if s != null and s.enemy != null and s.enemy.id == enemy_id and not out.has(z.id):
				out.append(z.id)
		if z.encounter != null and z.encounter.boss != null and z.encounter.boss.id == enemy_id and not out.has(z.id):
			out.append(z.id)
	return out


func test_givers_and_hand_ins_exist_in_reachable_maps() -> void:
	for q in db.quests.values():
		for who in [q.giver, q.turn_in_npc()]:
			assert_true(npc_zone.has(who), "%s: %s stands in a map" % [q.id, who])
			if npc_zone.has(who):
				assert_true(reachable_zones.has(npc_zone[who]), "%s: %s's map %s can be walked to" % [q.id, who, npc_zone[who]])


func test_prerequisites_exist_and_have_no_cycles() -> void:
	for q in db.quests.values():
		for list in [q.prerequisites, q.prerequisites_any, q.excludes]:
			for id in list:
				assert_true(db.quests.has(id), "%s names unknown quest %s" % [q.id, id])
		for id in q.excludes: # a choice shuts both ways
			if db.quests.has(id):
				assert_true(db.quests[id].excludes.has(q.id), "%s and %s exclude each other" % [q.id, id])
	for q in db.quests.values():
		assert_false(_reaches(q.id, q.id, {}), "%s depends on itself" % q.id)


func _reaches(from: StringName, target: StringName, seen: Dictionary) -> bool:
	var q: QuestDef = db.quests.get(from)
	if q == null:
		return false
	for id in q.prerequisites + q.prerequisites_any:
		if id == target:
			return true
		if not seen.has(id):
			seen[id] = true
			if _reaches(id, target, seen):
				return true
	return false


## Every quest can be reached from a fresh character: its prerequisites can all be
## done, and one of its either-of quests (the 2-06 choice) too.
func test_every_quest_is_reachable_from_a_fresh_character() -> void:
	var done := {}
	var changed := true
	while changed:
		changed = false
		for q in db.quests.values():
			if done.has(q.id):
				continue
			var ok: bool = q.prerequisites.all(func(id): return done.has(id))
			if not q.prerequisites_any.is_empty():
				ok = ok and q.prerequisites_any.any(func(id): return done.has(id))
			if ok:
				done[q.id] = true
				changed = true
	for q in db.quests.values():
		assert_true(done.has(q.id), "%s can be reached" % q.id)
	# Both sides of the 2-06 choice lead to 2-07.
	var last: QuestDef = db.quests[&"act2_07_the_drowned_dig"]
	assert_has(last.prerequisites_any, &"act2_06_enforce_the_deal")
	assert_has(last.prerequisites_any, &"act2_06_stand_firm")


func test_quest_levels_fit_the_acts() -> void:
	for q in db.quests.values():
		var id := String(q.id)
		if id.begins_with("act1_"):
			assert_between(q.min_level, 10, 20, "%s: Act I runs from 10 to 20" % id)
		elif id.begins_with("act2_"):
			assert_between(q.min_level, 20, 36, "%s: Act II runs from 20 to 36" % id)


func test_objectives_point_at_things_that_exist() -> void:
	for q in db.quests.values():
		for i in q.objectives.size():
			var o: QuestObjective = q.objectives[i]
			var what := "%s objective %d (%s)" % [q.id, i, o.text]
			if o.zone != &"":
				assert_true(db.zones.has(o.zone), "%s: map %s exists" % [what, o.zone])
				assert_true(reachable_zones.has(o.zone), "%s: map %s can be walked to" % [what, o.zone])
			if o.npc != &"":
				assert_true(npc_zone.has(o.npc), "%s: %s stands in a map" % [what, o.npc])
			var grid: GridModel = GridModel.from_zone(db.zones[o.zone]) if db.zones.has(o.zone) else null
			match o.kind:
				QuestObjective.Kind.KILL:
					assert_true(db.enemies.has(o.enemy), "%s: enemy %s exists" % [what, o.enemy])
					assert_false(_spawn_zones(o.enemy).is_empty(), "%s: %s spawns somewhere" % [what, o.enemy])
				QuestObjective.Kind.COLLECT:
					assert_not_null(o.item, "%s: its item" % what)
					if ORPHANED.has(q.id):
						continue
					var droppers := []
					for e in db.enemies.values():
						if e.loot != null and e.loot.entries.any(func(l): return l != null and l.item == o.item):
							droppers.append(e.id)
					assert_true(droppers.any(func(id): return not _spawn_zones(id).is_empty()),
							"%s: something that drops %s spawns" % [what, o.item.id if o.item else "?"])
				QuestObjective.Kind.REACH:
					if grid != null:
						assert_true(grid.is_walkable(o.tile), "%s: %s in %s can be stood on" % [what, o.tile, o.zone])
				QuestObjective.Kind.ESCORT:
					if grid != null:
						for p in o.path:
							assert_true(grid.is_walkable(p), "%s: path point %s walkable" % [what, p])
				QuestObjective.Kind.INVESTIGATE:
					assert_false(o.spots.is_empty(), "%s: has spots" % what)
					if grid != null:
						for p in o.spots:
							assert_true(p.x >= 0 and p.y >= 0 and p.x < grid.width and p.y < grid.depth, "%s: spot %s on the map" % [what, p])
				QuestObjective.Kind.DELIVER:
					assert_not_null(o.item, "%s: its item" % what)


## Kill objectives can be done by four players without long waits: the map holds at
## least as many of the enemy as the objective asks for (or it's a boss).
func test_kill_objectives_have_enough_enemies() -> void:
	for q in db.quests.values():
		for o in q.objectives:
			if o.kind != QuestObjective.Kind.KILL:
				continue
			var best := 0
			for z in db.zones.values():
				var n := 0
				for s in z.enemy_spawns:
					if s != null and s.enemy != null and s.enemy.id == o.enemy and (s.quest == &"" or s.quest == q.id):
						n += 1
				if z.encounter != null and z.encounter.boss != null and z.encounter.boss.id == o.enemy:
					n += 1
				best = maxi(best, n)
			assert_true(best >= mini(o.count, 4), "%s: %d %s to kill, at most %d in one map" % [q.id, o.count, o.enemy, best])


func test_map_links_work_both_ways() -> void:
	for z in db.zones.values():
		for to in _links(z):
			assert_true(db.zones.has(to), "%s links to unknown map %s" % [z.id, to])
			if db.zones.has(to):
				assert_has(_links(db.zones[to]), z.id, "%s -> %s: and back" % [z.id, to])


func test_every_map_is_reachable_and_under_30_enemies() -> void:
	for z in db.zones.values():
		assert_true(reachable_zones.has(z.id), "%s can be walked to from Millbrook" % z.id)
		assert_lt(z.enemy_spawns.size(), 30, "%s: under 30 enemies" % z.id)


func test_every_map_has_a_level_band() -> void:
	for z in db.zones.values():
		assert_ne(z.level_band, Vector2i.ZERO, "%s has a level band" % z.id)
		assert_true(z.level_band.x <= z.level_band.y, "%s: band low to high" % z.id)
