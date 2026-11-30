extends GutTest
## Jet Propulsion (F11) flies over rocks and rivers (user, 2026-11-28).

var db
var world: WorldSim
var hero: Hero


func before_all() -> void:
	db = load("res://autoload/content_db.gd").new()


func after_all() -> void:
	db.free()


## Row 5: the hero at x 3, a river at x 6-7 (unwalkable, a level lower), a rock at x 10
## (unwalkable, blocks sight), a house wall at x 14 (unwalkable, 4 levels up, blocks sight).
func before_each() -> void:
	var rules: CombatRules = db.rules.duplicate()
	rules.party_scaling = false
	var zone := ZoneDef.new()
	zone.id = &"jet"
	var heights: PackedStringArray = []
	var walk: PackedStringArray = []
	var sight: PackedStringArray = []
	for y in 12:
		var h := ""
		var w := ""
		var s := ""
		for x in 20:
			var river := x == 6 or x == 7
			var rock := x == 10
			var house := x == 14
			h += "4" if house else ("0" if river else "1")
			w += "#" if (river or rock or house) else "."
			s += "#" if (rock or house) else "."
		heights.append(h)
		walk.append(w)
		sight.append(s)
	zone.height_rows = heights
	zone.walk_rows = walk
	zone.sight_rows = sight
	zone.graveyards = [Vector2i(0, 0)]
	zone.hero_spawns = [Vector2i(3, 5)]
	world = WorldSim.new(zone, rules, 3)
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 900, Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	hero.move.place(Vector2i(3, 5))
	hero.move.ground_h = 1
	TreeRules.master(hero, db.abilities[&"F11"])
	world.step()


func _fly_east(seconds: float) -> void:
	world.submit(hero.id, {"type": "cast", "ability": &"F11", "target": hero.id})
	world.step()
	assert_true(hero.buffs.is_flying(world.now), "flying")
	hero.wish = Vector2.RIGHT
	world.advance(seconds)


func test_flies_over_a_river_and_a_rock() -> void:
	_fly_east(2.8)
	assert_gt(hero.move.pos.x, 10.6, "past the river and the rock")


func test_a_tall_house_still_stops_it() -> void:
	hero.move.place(Vector2i(11, 5))
	_fly_east(2.9)
	assert_lt(hero.move.pos.x, 14.0, "a wall 3 levels up stops the flight")


func test_lands_on_walkable_ground_after_crossing() -> void:
	_fly_east(1.2)
	hero.wish = Vector2.ZERO
	# Let go (2026-11-30: it flies while its button is held): cast again, it lands.
	world.submit(hero.id, {"type": "cast", "ability": &"F11", "target": hero.id})
	world.advance(2.5)
	assert_false(hero.buffs.is_flying(world.now))
	assert_true(world.grid.is_walkable(hero.tile()), "never left standing in the river or on the rock")
