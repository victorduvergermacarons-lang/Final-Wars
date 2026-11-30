extends GutTest
## Lighting prototype (2026-11-30): the test map's height levels and scenery pieces.
## Draw order across levels (what covers a unit standing at a given height), the
## walk-under archway drawn after the units on its tile, scenery baked into walking,
## and the one-way ledge: the plateau (6) drops 3 levels to the terrace (3), which a
## hero (Jump 2) can jump down but never climb back, while the stairs go both ways.

const GATE := Vector2i(17, 13)
const GRID_DOWN := Vector2i(-1, 1) # S + A: grid +y
const GRID_UP := Vector2i(1, -1)   # W + D: grid -y
const GRID_LEFT := Vector2i(-1, -1) # W + A: grid -x

var zone: ZoneDef
var grid: GridModel


func before_each() -> void:
	zone = ContentDB.zones.get(&"lighting_test")
	assert_not_null(zone, "the prototype map loads in debug builds")
	grid = GridModel.from_zone(zone)


func _view() -> WorldView:
	var view := WorldView.new()
	view._zone = zone
	view._max_depth = zone.get_width() + zone.get_depth()
	view._max_height = 7
	return view


func test_three_levels_and_a_courtyard_wall() -> void:
	assert_eq(grid.height_at(Vector2i(5, 5)), 6, "plateau")
	assert_eq(grid.height_at(Vector2i(8, 14)), 3, "terrace")
	assert_eq(grid.height_at(Vector2i(25, 25)), 0, "ground")
	assert_eq(grid.height_at(Vector2i(12, 13)), 7, "courtyard wall: 4 levels above the terrace")
	assert_false(grid.is_walkable(Vector2i(12, 13)), "walls block")


func test_scenery_bakes_into_walking() -> void:
	assert_true(grid.is_walkable(GATE), "the archway's tile is walked under")
	assert_eq(grid.height_at(GATE), 3, "…at the terrace's height")
	assert_false(grid.is_walkable(Vector2i(26, 3)), "a tree's trunk blocks")
	assert_false(grid.is_walkable(Vector2i(5, 5)), "the Sunstone lamp's post blocks")
	assert_true(grid.is_walkable(Vector2i(13, 14)), "a torch on a wall face leaves the ground in front free")
	assert_true(grid.is_walkable(Vector2i(15, 12)), "…on either wall")
	assert_true(grid.is_walkable(Vector2i(17, 14)), "the courtyard is open toward the camera (no front walls)")
	assert_true(grid.is_walkable(Vector2i(14, 16)), "…on both sides")


func test_what_covers_a_unit_depends_on_its_height() -> void:
	var view := _view()
	var wall := Vector2i(12, 12) # the courtyard's west wall, height 7 (no torch on it)
	assert_true(view._covers(grid, wall, 3.0), "a wall covers a hero on the terrace behind it")
	assert_false(view._covers(grid, wall, 7.0), "…not one level with its top")
	var terrace := Vector2i(14, 18) # bare terrace ground, height 3
	assert_true(view._covers(grid, terrace, 0.0), "the terrace's cliff covers a unit below it")
	assert_false(view._covers(grid, terrace, 6.0), "…not one on the plateau behind it")
	assert_true(view._covers(grid, Vector2i(26, 3), 0.0), "a tree covers whoever is behind it on the ground")
	view.free()


func test_a_tree_s_drawing_reaches_above_its_tile() -> void:
	var view := _view()
	var tree := Vector2i(26, 3)
	var tile_only := Rect2(Iso.to_screen(Vector2(tree), 0.0) - Vector2(32, 48), Vector2(64, 80))
	var bounds := view._tile_bounds(grid, tree)
	assert_true(bounds.position.y < tile_only.position.y, "the tile's box includes the tree's crown")
	view.free()


func test_the_archway_is_drawn_after_the_units_on_its_tile() -> void:
	var view := _view()
	var items := view.scenery_items(grid)
	assert_eq(items.size(), 1, "one walk-under piece on the map")
	assert_eq(items[0].zsprite.tile, GATE)
	assert_false(items[0].get("behind", false), "drawn after the units on its tile, not before")
	var arch := view.zone_sprite_rect(grid, items[0].zsprite)
	var head := Iso.to_screen(Vector2(GATE), 3.0) - Vector2(0, 60) # a hero's head under the arch
	assert_true(arch.has_point(head), "its top is drawn over the head of a hero under it")
	view.free()


func test_the_ledge_goes_down_only_and_the_stairs_both_ways() -> void:
	assert_true(grid.can_step(Vector2i(5, 9), Vector2i(5, 10), 2), "plateau to terrace: a drop")
	assert_false(grid.can_step(Vector2i(5, 10), Vector2i(5, 9), 2), "terrace to plateau: 3 levels, too high")
	assert_true(grid.can_step(Vector2i(12, 4), Vector2i(11, 4), 2), "stairs up")
	assert_true(grid.can_step(Vector2i(10, 4), Vector2i(9, 4), 2), "…to the plateau")
	assert_true(grid.can_step(Vector2i(9, 4), Vector2i(10, 4), 2), "and back down")


func test_a_hero_jumps_off_the_ledge_and_cannot_walk_back_up() -> void:
	var world := WorldSim.new(zone, CombatRules.new(), 5)
	var hero := world.add_hero(ContentDB.heroes[&"adventurer"])
	hero.move.place(Vector2i(5, 8))
	hero.move.ground_h = 6
	world.step()
	world.submit(hero.id, {"type": "move", "dir": GRID_DOWN, "face": 0.0})
	world.advance(1.5)
	world.submit(hero.id, {"type": "move", "dir": Vector2i.ZERO, "face": 0.0})
	world.advance(0.5)
	assert_gte(MoveState.tile_of(hero.move.pos).y, 10, "off the ledge, onto the terrace")
	assert_eq(grid.height_at(MoveState.tile_of(hero.move.pos)), 3)
	world.submit(hero.id, {"type": "move", "dir": GRID_UP, "face": 0.0})
	world.advance(2.0)
	assert_gte(MoveState.tile_of(hero.move.pos).y, 10, "the cliff face stops it")
	assert_eq(grid.height_at(MoveState.tile_of(hero.move.pos)), 3, "still on the terrace")


func test_the_stairs_lead_up_to_the_plateau() -> void:
	var world := WorldSim.new(zone, CombatRules.new(), 5)
	var hero := world.add_hero(ContentDB.heroes[&"adventurer"])
	hero.move.place(Vector2i(14, 4))
	hero.move.ground_h = 3
	world.step()
	world.submit(hero.id, {"type": "move", "dir": GRID_LEFT, "face": 0.0})
	world.advance(2.5)
	assert_lte(MoveState.tile_of(hero.move.pos).x, 9, "up the stairs")
	assert_eq(grid.height_at(MoveState.tile_of(hero.move.pos)), 6, "on the plateau")


func test_the_building_s_two_torches_light_the_courtyard() -> void:
	var torches := []
	for sp: ZoneSprite in zone.sprites:
		if sp.light == &"torch" and (sp.tile == Vector2i(12, 14) or sp.tile == Vector2i(15, 11)):
			torches.append(sp)
	assert_eq(torches.size(), 2, "a torch on each of the building's walls")
	for sp: ZoneSprite in torches:
		var floor_tile := sp.tile + Vector2i(roundi(sp.offset.x * 2.0), roundi(sp.offset.y * 2.0))
		assert_true(grid.is_walkable(floor_tile), "its light sits on the courtyard floor in front of its wall")
		assert_eq(grid.height_at(floor_tile), 3, "…at the terrace's height")


func test_saver_lighting_merges_nearby_fire_into_one_light() -> void:
	var near := [{"ground": Vector2(0, 0), "pos": Vector2(0, -30), "fade": 1.0},
			{"ground": Vector2(20, 5), "pos": Vector2(20, -25), "fade": 0.5},
			{"ground": Vector2(600, 0), "pos": Vector2(600, -30), "fade": 0.8}]
	var merged := WorldLighting.merge_points(near, 2.5 * Iso.TILE_W * 0.71)
	assert_eq(merged.size(), 2, "the two close fires become one light, the far one stays")
	assert_almost_eq(float(merged[0].fade), 1.125, 0.001, "the brightest plus a quarter of the other")
	assert_true(Vector2(merged[0].ground).x > 0.0 and Vector2(merged[0].ground).x < 20.0, "placed between them")
	assert_eq(Vector2(merged[1].ground), Vector2(600, 0))


func test_auto_lighting_cost_picks_by_graphics() -> void:
	var before := WorldLighting.cost
	WorldLighting.set_cost(WorldLighting.Cost.AUTO)
	var expected := WorldLighting.Cost.SAVER_GLOW if FireSim.integrated_graphics() else WorldLighting.Cost.FULL
	assert_eq(WorldLighting.effective_cost(), expected, "Auto: the cheapest on integrated graphics, full otherwise")
	WorldLighting.set_cost(WorldLighting.Cost.SAVER)
	assert_eq(WorldLighting.effective_cost(), WorldLighting.Cost.SAVER, "a chosen cost is kept")
	WorldLighting.set_cost(before)
