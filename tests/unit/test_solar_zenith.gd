extends GutTest
## Solar Zenith (F21): a self buff for 12 s halving the cooldowns of Fire abilities
## used meanwhile; other abilities and the global cooldown are untouched (2026-11-28).

var world: World
var hero: Hero


func before_each() -> void:
	ContentDB.rules.timing_bars_enabled = false
	world = World.new(ContentDB.zones.values(), ContentDB.rules, 5, &"town", ContentDB.quests)
	hero = world.add_saved_hero(CharacterData.new_character("Sol", ContentDB.heroes[&"adventurer"]), ContentDB)
	for id in [&"F21", &"F04", &"W01"]:
		hero.mastered[id] = ContentDB.abilities[id]
	hero.mana = 999.0
	world.step()


func after_each() -> void:
	ContentDB.rules.timing_bars_enabled = true


func test_it_is_a_built_self_cast() -> void:
	var a: AbilityDef = ContentDB.abilities[&"F21"]
	assert_true(a.implemented, "in the game")
	assert_eq(a.targeting, AbilityDef.TargetingMode.SELF)
	assert_false(a.on_gcd)


func test_halves_fire_cooldowns_only() -> void:
	world.submit(hero.id, {"type": "cast", "ability": &"F21", "target": -1})
	world.step()
	assert_true(hero.buffs.has(&"solar_zenith", world.now), "on the caster")
	world.submit(hero.id, {"type": "cast", "ability": &"F04", "target": -1})
	world.step()
	var f04: AbilityDef = ContentDB.abilities[&"F04"]
	assert_almost_eq(hero.cooldowns.ability_remaining(&"F04", world.now), f04.cooldown_seconds * 0.5, 0.1, "Fire: halved")
	hero.hp = 1
	world.submit(hero.id, {"type": "cast", "ability": &"W01", "target": hero.id})
	world.step()
	var w01: AbilityDef = ContentDB.abilities[&"W01"]
	var left := hero.cooldowns.ability_remaining(&"W01", world.now)
	if left > 0.0:
		assert_almost_eq(left, w01.cooldown_seconds, 0.2, "Water: unchanged")
	assert_almost_eq(hero.buffs.cooldown_multiplier(world.now), 1.0, 0.001, "the global cooldown unchanged")
