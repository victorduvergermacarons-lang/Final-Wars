extends GutTest
## Air casts in play show the air physics' look (Air Palm, Gust, Air Blast): the host's
## cast event carries "air" with where it went, and the view starts its air.

const ContentDBScript := preload("res://autoload/content_db.gd")

var db
var world: WorldSim
var hero: Hero
var foe: Enemy


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func before_each() -> void:
	var rules: CombatRules = db.rules.duplicate()
	rules.party_scaling = false
	rules.action_combat = true # as the game plays: instant hero casts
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
	var def := EnemyDef.new()
	def.id = &"dummy"
	def.stats = StatBlock.make({Stat.Id.HP: 5000})
	def.aggro_radius = 0
	def.immobile = true
	foe = world.add_enemy(def, Vector2i(6, 5))
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 500, Stat.Id.MANA: 900, Stat.Id.PHYS_ATK: 10, Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	for id in ["A01", "A02", "A05"]:
		TreeRules.master(hero, db.abilities[StringName(id)])
	world.step()


func _cast_event(id: String) -> Dictionary:
	world.advance(0.5) # past the global cooldown of the last cast
	world.cancel_cast(hero, "test") # Gust's held channel ends (let go)
	world._events.clear()
	hero.mana = 900.0
	world.cast(hero, db.abilities[StringName(id)], foe, foe.move.pos)
	for e in world._events:
		# Gust is a held channel since the air physics: its air starts as the channel starts.
		if e.get("type", "") in ["cast", "cast_start"] and e.get("ability", &"") == StringName(id) and e.has("air"):
			return e
	return {}


func test_air_casts_carry_the_air_look() -> void:
	for id in ["A01", "A02", "A05"]:
		var e := _cast_event(id)
		assert_true(e.get("air", false), "%s's cast carries the air look" % id)
		assert_false(e.get("fire", false))
		assert_true(e.has("from") and e.has("to") and e.has("mastery"))


func test_the_view_starts_the_air_and_drops_the_old_sprites() -> void:
	var fx := FireEffects.new()
	fx.on_events([_cast_event("A01")], db.abilities)
	assert_gt(fx.air.fronts.size(), 0, "Air Palm's front is in the air")
	assert_true(FireEffects.draws(&"A05"), "Air Blast's old wind sprites give way to the air")
	var gust := FireEffects.new()
	gust.on_events([_cast_event("A02")], db.abilities)
	assert_eq(gust.air.runners.size(), 1, "Gust puffs while it is held")
