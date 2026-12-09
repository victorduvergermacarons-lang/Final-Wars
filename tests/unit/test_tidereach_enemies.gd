extends GutTest
## Tidereach's enemies (Act II, 2026-12-09): every one fights a hero without
## errors, the Mire Slime splits into two slimelets when it dies, the art data
## matches its sheets (SE and NE drawn, SW and NW mirrored).

const IDS := [&"moon_jaguar", &"swamp_alligator", &"glowfen_spitter", &"mire_slime", &"mire_slimelet",
		&"giant_hornet", &"hornet_nest", &"crown_harpy", &"jaguar_warrior", &"jaguar_moonseer",
		&"sunburnt_tidecaller", &"riverwyrm"]

var world: WorldSim
var hero: Hero


func before_each() -> void:
	ContentDB.rules.timing_bars_enabled = false
	ContentDB.rules.party_scaling = false
	var zone := ZoneDef.new()
	zone.id = &"lowlands"
	var rows: PackedStringArray = []
	var walk: PackedStringArray = []
	for y in 40:
		rows.append("0".repeat(40))
		walk.append(".".repeat(40))
	zone.height_rows = rows
	zone.walk_rows = walk
	zone.graveyards = [Vector2i(0, 0)]
	zone.hero_spawns = [Vector2i(10, 20)]
	world = WorldSim.new(zone, ContentDB.rules, 5)
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 90000, Stat.Id.MANA: 500, Stat.Id.PHYS_DEF: 40,
			Stat.Id.PHYS_ATK: 400, Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	hero.move.place(Vector2i(10, 20))


func after_each() -> void:
	ContentDB.rules.timing_bars_enabled = true
	ContentDB.rules.party_scaling = true


func _run(seconds: float) -> Array:
	var seen := []
	for i in roundi(seconds / world.rules.tick_seconds):
		seen.append_array(world.step())
	return seen


func test_all_load_with_levels_in_act_two() -> void:
	for id in IDS:
		var def: EnemyDef = ContentDB.enemies.get(id)
		assert_not_null(def, String(id))
		assert_between(def.level, 20, 36, String(id))
		assert_false(def.abilities.is_empty(), String(id))


func test_each_fights_a_hero() -> void:
	for id in IDS:
		before_each()
		var e := world.add_enemy(ContentDB.enemies[id], Vector2i(13, 20))
		e.threat.add(hero.id, 10.0)
		var seen := _run(12.0)
		var hits := seen.filter(func(ev): return ev.type == "damage" and ev.target == hero.id)
		assert_gt(hits.size(), 0, "%s hits the hero" % id)


func test_the_mire_slime_splits_in_two() -> void:
	var slime := world.add_enemy(ContentDB.enemies[&"mire_slime"], Vector2i(13, 20))
	slime.threat.add(hero.id, 10.0)
	_run(0.5)
	slime.hp = 1.0
	slime.take_damage(10.0) if slime.has_method("take_damage") else null
	if slime.alive:
		slime.die()
		world._on_death(slime)
	_run(0.2)
	var lets := world.enemies().filter(func(e): return e.def.id == &"mire_slimelet" and e.alive)
	assert_eq(lets.size(), 2, "two slimelets")
	for l in lets:
		assert_true(l.temporary, "they never come back")
		assert_true(l.threat.ids().has(hero.id), "they go for whoever fought the slime")


func test_art_sheets_have_four_rows() -> void:
	# The mire slime has the dark-outline sheets since 2026-12-09: eight rows
	# (test_creature_art_sheets.gd checks it).
	for id in [&"moon_jaguar", &"swamp_alligator", &"glowfen_spitter", &"riverwyrm"]:
		var art: CreatureArtDef = ContentDB.enemies[id].art
		assert_eq(art.rows, PackedStringArray(["sw", "se", "nw", "ne"]), String(id))
		for anim in art.sheets:
			var tex: Texture2D = art.sheets[anim]
			assert_eq(tex.get_height(), art.frame_size.y * 4, "%s %s" % [id, anim])


## Playtest 2026-12-08 (PT-48): alligators lie in wait and notice heroes from 6 tiles.
func test_the_swamp_alligator_notices_heroes_from_six_tiles() -> void:
	var def: EnemyDef = ContentDB.enemies[&"swamp_alligator"]
	assert_eq(def.aggro_radius, 6.0)
	var e := world.add_enemy(def, Vector2i(15, 20))
	hero.move.place(Vector2i(10, 20))
	_run(1.0)
	assert_true(e.threat.has(hero.id), "a hero 5 tiles away is noticed")
