extends GutTest
## Playtest 2026-12-08 (PT-49, PT-50): Tidereach's water attacks borrow the hero Water
## looks of the Water bench (AbilityDef.water_look): the Mire Slime's Mire Lash a Water
## Jet, its Lunge Slam and Bog Puddle a Water Pulse; the tidecallers', moonseers' and
## the Riverwyrm's water too; moonseers call Healing Rain on themselves.

const LOOKS := {
	&"mire_lash": &"W11", &"slime_slam": &"W06", &"bog_puddle": &"W06",
	&"tide_bolt": &"W11", &"tide_crash": &"W06", &"moon_bolt": &"W11",
	&"tidal_surge": &"W06", &"moon_rain": &"W17",
}

var world: WorldSim
var hero: Hero


func before_each() -> void:
	ContentDB.rules.timing_bars_enabled = false
	ContentDB.rules.party_scaling = false
	var zone := ZoneDef.new()
	zone.id = &"plain"
	var rows: PackedStringArray = []
	var walk: PackedStringArray = []
	for y in 30:
		rows.append("0".repeat(30))
		walk.append(".".repeat(30))
	zone.height_rows = rows
	zone.walk_rows = walk
	zone.graveyards = [Vector2i(0, 0)]
	zone.hero_spawns = [Vector2i(10, 15)]
	world = WorldSim.new(zone, ContentDB.rules, 5)
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 90000, Stat.Id.PHYS_DEF: 40, Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	hero.move.place(Vector2i(10, 15))


func after_each() -> void:
	ContentDB.rules.timing_bars_enabled = true
	ContentDB.rules.party_scaling = true


func _casts_of(enemy_id: StringName, ability: StringName, at: Vector2i, seconds: float = 14.0) -> Array:
	var e := world.add_enemy(ContentDB.enemies[enemy_id], at)
	e.threat.add(hero.id, 10.0)
	var out := []
	for i in roundi(seconds / world.rules.tick_seconds):
		for ev in world.step():
			if ev.type == "cast" and StringName(ev.get("ability", "")) == ability and ev.source == e.id:
				out.append(ev)
	return out


func test_every_borrowed_look_exists() -> void:
	var fx := WaterEffects.new()
	for id in LOOKS:
		var ab: AbilityDef = ContentDB.abilities[id]
		assert_eq(ab.water_look, LOOKS[id], String(id))
		assert_true(WaterLook.has(ab.water_look), "%s: %s is a Water look" % [id, ab.water_look])
		assert_true(fx.kinds.has(ab.water_look), "%s: the view draws %s" % [id, ab.water_look])


func test_the_mire_slimes_lash_is_drawn_as_a_water_jet() -> void:
	var casts := _casts_of(&"mire_slime", &"mire_lash", Vector2i(13, 15))
	assert_gt(casts.size(), 0, "the slime lashes")
	var ev: Dictionary = casts[0]
	assert_true(ev.get("water", false))
	assert_eq(StringName(ev.look), &"W11")
	var fx := WaterEffects.new()
	fx.manual = true
	fx.on_events([ev])
	assert_eq(fx.looks.size(), 1, "a look starts")
	assert_true(fx.looks[0] is WaterJetLook)
	assert_eq(fx.looks[0].id, &"W11", "with the jet's numbers")


func test_moonseers_heal_themselves_under_healing_rain() -> void:
	var e := world.add_enemy(ContentDB.enemies[&"jaguar_moonseer"], Vector2i(15, 15))
	e.threat.add(hero.id, 10.0)
	e.hp = e.current_stats(world.now).hp * 0.5
	var healed := false
	var rain := false
	for i in roundi(10.0 / world.rules.tick_seconds):
		for ev in world.step():
			if ev.type == "cast" and StringName(ev.get("ability", "")) == &"moon_rain" and ev.source == e.id:
				rain = ev.get("water", false) and StringName(ev.look) == &"W17"
			if ev.type == "heal" and ev.get("target", -1) == e.id:
				healed = true
	assert_true(rain, "it calls Healing Rain (drawn as the hero's)")
	assert_true(healed, "and heals")
