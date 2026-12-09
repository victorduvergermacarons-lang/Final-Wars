extends GutTest
## Every map keeps fewer than 30 enemies at any time (Act I rework / Tidereach
## brief, 2026-12-09): its spawns, plus the most each summoner can have out
## (EnemyDef.summon_max) and what each splitter leaves when it dies (split_count,
## and what those can call in turn), plus a boss encounter's adds.

const CAP := 29


static func most_from(def: EnemyDef) -> int:
	var n := 1 + (def.summon_max if def.summon_enemy != null else 0)
	if def.split_into != null: # the splitter is gone once its parts come
		n = maxi(n, def.split_count * most_from(def.split_into))
	return n


func test_no_zone_can_hold_more_than_29_enemies() -> void:
	for id in ContentDB.zones:
		var z: ZoneDef = ContentDB.zones[id]
		var total := 0
		for s in z.enemy_spawns:
			if s.enemy != null:
				total += most_from(s.enemy)
		if z.encounter != null and z.encounter.adds != null:
			total += z.encounter.max_adds
		assert_lte(total, CAP, "%s can hold %d enemies" % [id, total])


func test_the_count_includes_summons_and_splits() -> void:
	assert_eq(most_from(ContentDB.enemies[&"wolf"]), 1)
	assert_eq(most_from(ContentDB.enemies[&"hornet_nest"]), 5, "the nest and 4 hornets")
	assert_eq(most_from(ContentDB.enemies[&"mire_slime"]), 2, "its two slimelets, once it has split")
