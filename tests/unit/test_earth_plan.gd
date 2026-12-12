extends GutTest
## The user's Earth stance plan (design/Earth_Stance_Plan.xlsx, built 2026-12-12): Stone
## Fist on Square in place of the weapon, held Stone Punch pushing pillars and the
## Protection Wall, Rock Throw straight, held Boulder Crush following its target, Stone
## Skin's taunting shield, held Seismic Shout, a 3-high pillar, the held Protection Wall
## shielding the allies behind it, and the Earth Shield ultimate.

const ContentDBScript := preload("res://autoload/content_db.gd")
const X := 0
const Y := 1
const A := 2
const B := 3

var db
var world: WorldSim
var hero: Hero
var ally: Hero
var foe: Enemy


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func before_each() -> void:
	var rules: CombatRules = db.rules.duplicate()
	rules.out_of_combat_hp_regen_percent = 0.0
	rules.out_of_combat_mana_regen_percent = 0.0
	rules.in_combat_mana_regen_percent = 0.0
	rules.timing_bars_enabled = false
	var zone := ZoneDef.new()
	zone.id = &"arena"
	var heights: PackedStringArray = []
	var walk: PackedStringArray = []
	for y in 20:
		heights.append("0".repeat(20))
		walk.append(".".repeat(20))
	zone.height_rows = heights
	zone.walk_rows = walk
	zone.graveyards = [Vector2i(0, 0)]
	zone.hero_spawns = [Vector2i(5, 5)]
	world = WorldSim.new(zone, rules, 3)
	foe = world.add_enemy(_foe_def(), Vector2i(9, 5))
	hero = _hero(Vector2i(5, 5))
	ally = _hero(Vector2i(4, 5))
	hero.element = &"earth"
	world.step()


func _foe_def() -> EnemyDef:
	var def := EnemyDef.new()
	def.id = &"dummy"
	def.stats = StatBlock.make({Stat.Id.HP: 5000})
	def.aggro_radius = 0
	return def


func _hero(at: Vector2i) -> Hero:
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 500, Stat.Id.PHYS_ATK: 10, Stat.Id.JUMP: 2})
	var h := world.add_hero(hd)
	h.move.place(at)
	return h


func _a(id: String) -> AbilityDef:
	return db.abilities[StringName(id)]


func _lost(actor: Actor) -> float:
	return actor.current_stats(world.now).hp - actor.hp


# --- The buttons -----------------------------------------------------------------------

func test_the_earth_stance_buttons_follow_the_plan() -> void:
	var x := ElementKits.entry(hero, X, 0)
	assert_false(x.get("weapon", false), "no weapon on Square any more")
	assert_eq(x.tap.id, &"E25", "Square: Stone Fist")
	assert_eq(x.hold.id, &"E28", "held: Stone Punch")
	var y := ElementKits.entry(hero, Y, 0)
	assert_eq(y.tap.id, &"E01", "Triangle: Rock Throw")
	assert_eq(y.hold.id, &"E23", "held: Boulder Crush")
	var a := ElementKits.entry(hero, A, 0)
	assert_eq(a.tap.id, &"E02", "Cross: Stone Skin")
	assert_eq(a.hold.id, &"E04", "held: Seismic Shout")
	var b := ElementKits.entry(hero, B, 0)
	assert_eq(b.tap.id, &"E03", "Circle: Raise Pillar")
	assert_eq(b.hold.id, &"E05", "held: Protection Wall")
	assert_eq(ElementKits.ultimate(hero, 0).id, &"E27", "the ultimate: Earth Shield")


func test_every_ability_of_the_plan_is_built_and_named() -> void:
	var names := {"E25": "Stone Fist", "E28": "Stone Punch", "E01": "Rock Throw", "E23": "Boulder Crush",
			"E02": "Stone Skin", "E04": "Seismic Shout", "E03": "Raise Pillar", "E05": "Protection Wall",
			"E27": "Earth Shield"}
	for id in names:
		assert_true(_a(id).implemented, id)
		assert_eq(_a(id).display_name, names[id], id)


# --- Boulder Crush ----------------------------------------------------------------------

func test_the_boulder_follows_its_target_and_lands_where_it_is() -> void:
	foe.threat.add(hero.id, 1.0)
	assert_eq(world.cast(hero, _a("E23"), null, foe.move.pos), AbilityResolver.Result.OK)
	assert_eq(_lost(foe), 0.0, "it hovers first")
	# The target walks away; the boulder goes with it.
	foe.move.place(Vector2i(12, 8))
	world.advance(0.5)
	var hit: Array = world.pending_hits().filter(func(h): return h.ability == &"E23")
	assert_eq(hit.size(), 1)
	assert_true(hit[0].drop, "drawn as a falling boulder")
	assert_almost_eq((hit[0].to as Vector2).distance_to(foe.move.pos), 0.0, 0.2, "over the target, wherever it walks")
	assert_gt((hit[0].to as Vector2).distance_to(Vector2(9, 5)), 2.0, "not where it was cast")
	world.advance(0.6)
	assert_gt(_lost(foe), 0.0, "it landed on the target")
	assert_true(foe.buffs.has(&"boulder_stun", world.now), "stunned")
	assert_almost_eq(foe.buffs.remaining(&"boulder_stun", world.now), 3.0, 0.2, "for 3 s")


func test_a_bigger_hold_makes_a_bigger_boulder() -> void:
	var small := _a("E23").sized(0.3)
	assert_lt(small.hitbox.radius, _a("E23").hitbox.radius)


# --- Stone Skin -------------------------------------------------------------------------

func test_stone_skin_shows_on_the_health_bar_and_on_every_screen() -> void:
	world.cast(hero, _a("E02"), null)
	var d: Dictionary = hero.buffs.shields_dict()
	assert_almost_eq(float(d.get(&"stone_skin", 0.0)), 100.0, 1.0, "20% of 500")
	var mirror := ActiveBuffs.new()
	mirror.set_expiry(db.buffs[&"stone_skin"], world.now + 5.0)
	mirror.set_shield(&"stone_skin", d[&"stone_skin"])
	assert_almost_eq(mirror.shield_total(), 100.0, 1.0, "a client's copy")


# --- Raise Pillar, Protection Wall, Stone Punch -----------------------------------------

func test_the_protection_wall_shields_everyone_behind_it() -> void:
	hero.move.place(Vector2i(5, 5))
	ally.move.place(Vector2i(4, 4)) # behind the wall's left end
	var front := _hero(Vector2i(5, 8)) # on the far side
	assert_eq(world.cast(hero, _a("E05"), null, Vector2(5, 6)), AbilityResolver.Result.OK)
	for x in [4, 5, 6]:
		assert_eq(world.grid.height_at(Vector2i(x, 6)), 3, "3 levels high")
	assert_almost_eq(hero.buffs.shield_total(), 100.0, 1.0, "the caster")
	assert_almost_eq(ally.buffs.shield_total(), 100.0, 1.0, "the same as a Stone Skin")
	assert_eq(front.buffs.shield_total(), 0.0, "not in front of it")


func test_stone_punch_pushes_the_wall_as_one_piece() -> void:
	foe.move.place(Vector2i(15, 15))
	world.cast(hero, _a("E05"), null, Vector2(5, 6))
	world.advance(1.0)
	assert_eq(world.cast(hero, _a("E28"), null, Vector2(5, 7)), AbilityResolver.Result.OK)
	world.advance(1.0)
	for x in [4, 5, 6]:
		assert_eq(world.grid.height_at(Vector2i(x, 6)), 0, "left its place")
		assert_eq(world.grid.height_at(Vector2i(x, 9)), 3, "3 tiles further, whole")


func test_stone_punch_pushes_a_pillar_three_tiles_into_an_enemy() -> void:
	world.cast(hero, _a("E03"), null, Vector2(6, 5))
	assert_eq(world.grid.height_at(Vector2i(6, 5)), 3)
	foe.move.place(Vector2i(9, 5))
	world.advance(1.0)
	world.cast(hero, _a("E28"), null, Vector2(7, 5))
	world.advance(1.0)
	assert_eq(world.grid.height_at(Vector2i(6, 5)), 0)
	assert_eq(world.grid.height_at(Vector2i(8, 5)), 3, "stopped beside the enemy")
	assert_gt(_lost(foe), 0.0, "and it hurt")


func test_a_boulder_is_one_look() -> void:
	world.cast(hero, _a("E23"), null, foe.move.pos)
	var events: Array = world._events.duplicate()
	events.append_array(world.advance(1.5))
	var looks := events.filter(func(e): return e.has("earth") and StringName(str(e.earth.get("ability", ""))) == &"E23")
	print("[LOOKS] ", looks.map(func(e): return e.type))
	assert_eq(looks.size(), 1, "one rock")

func test_the_held_boulder_hangs_over_the_enemy_it_will_hit() -> void:
	world._intent_hold(hero, &"E23", true)
	var hold: Array = world._events.filter(func(e): return e.type == "hold")
	assert_eq(hold.size(), 1)
	var fx := EarthEffects.new()
	fx.set_grid(world.grid)
	fx.actors = {hero.id: hero, foe.id: foe}
	fx.manual = true
	fx.on_event(hold[0])
	for i in 60:
		fx.advance(1.0 / 60.0, [hero, foe], Vector2i.ZERO)
	var rock: Dictionary = fx.kinds[0].rocks[0]
	var over := EarthSim.cells(foe.move.pos)
	assert_lt(Vector2(rock.x, rock.y).distance_to(over), 4.0, "over the enemy, not the hero")
	assert_gt(Vector2(rock.x, rock.y).distance_to(EarthSim.cells(hero.move.pos)), 40.0)