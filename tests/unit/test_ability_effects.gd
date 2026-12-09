extends GutTest
## Effect sprites from the approved art (stance rework phase 3, 2026-11-23): every
## ability in content/effects/ability_effects.json has its effects; projectiles are
## pre-rotated; held effects ride on the ability's buffs; Scorch draws flames in
## code with a debuff icon; the `fx` debug command plays an ability's effects.

var world: World
var sim: WorldSim
var hero: Hero


func before_each() -> void:
	ContentDB.rules.timing_bars_enabled = false
	world = World.new(ContentDB.zones.values(), ContentDB.rules, 5, &"town", ContentDB.quests)
	hero = world.add_saved_hero(CharacterData.new_character("Rook", ContentDB.heroes[&"adventurer"]), ContentDB)
	sim = world.zone_of(hero.id)
	sim.debug_content = ContentDB
	world.step()


func after_each() -> void:
	ContentDB.rules.timing_bars_enabled = true


func _table() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ContentDB.ABILITY_EFFECTS_PATH))


func test_every_listed_effect_exists_and_is_linked() -> void:
	var table := _table()
	var count := 0
	for id in table:
		if id.begins_with("_"):
			continue
		var a: AbilityDef = ContentDB.abilities.get(StringName(id))
		assert_not_null(a, id)
		if WaterAbilities.PORTED.has(StringName(id)):
			continue # drawn by the Water bench port (view/water/), not by effect sprites
		for role in table[id]:
			var fx: FxDef = ContentDB.effects.get(StringName(table[id][role]))
			assert_not_null(fx, "%s %s" % [id, role])
			if fx == null:
				continue
			if not fx.front and fx.tile_mode == FxDef.TileMode.NONE and not (fx.ribbon and fx.path == FxDef.Path.ROPE): # the rope is drawn in code
				assert_not_null(fx.sheet, "%s has its picture" % fx.id)
			elif fx.front:
				assert_true(ContentDB.effects.has(fx.head_fx), "%s's front piece" % fx.id)
			assert_eq(a.get(ContentDB.FX_ROLES[role]), fx.id, "%s %s" % [id, role])
			count += 1
	assert_gt(count, 35)


func test_projectiles_are_pre_rotated_from_their_drawn_direction() -> void:
	for id in [&"fireball", &"fire_dart", &"frost_shard", &"metal_shards", &"air_blade"]:
		var fx: FxDef = ContentDB.effects[id]
		assert_true(fx.rotate, id)
		assert_not_null(fx.rot_sheet, "%s has its turned cells" % id)
		if fx.rot_sheet != null:
			assert_eq(fx.rot_sheet.get_width(), fx.rot_sheet.get_height() * fx.rot_steps, "%s: one cell per turn" % id)
	assert_eq(ContentDB.effects[&"fireball"].drawn_angle, 90.0, "the Fireball is drawn facing south")
	assert_eq(ContentDB.effects[&"fire_dart"].drawn_angle, 90.0, "so is the Fire Dart")
	assert_false(ContentDB.effects[&"tornado"].rotate, "a tornado flies upright")


func test_held_effects_ride_on_the_abilities_buffs() -> void:
	# Air Step is a dash again (2026-12-01); its glide buff carries no held effect.
	assert_false(ContentDB.abilities[&"A03"].gameplay_by_rules)
	# PT-6 (2026-12-08 playtest): the faint puff stayed round the hero the glide
	# buff's whole 10 s after each Air Step.
	assert_eq(ContentDB.abilities[&"A03"].fx_held, &"", "Air Step holds no effect")
	assert_eq(ContentDB.buffs[&"air_glide"].fx, &"", "nor does its glide buff")
	var scorched: BuffDef = ContentDB.buffs[&"scorched"]
	assert_eq(scorched.code_fx, "flames", "Scorch: flames in code until its art is approved")
	assert_not_null(scorched.icon, "and a debuff icon")
	assert_string_contains(scorched.icon_text, "15%")


func test_painter_draws_buffs_projectiles_and_zones() -> void:
	# The sprites are the low graphics fallback since the fire physics (2026-11-28).
	FireEffects.low_graphics = true
	var painter := FxPainter.new()
	var art_for := func(_a): return null
	hero.buffs.apply(ContentDB.buffs[&"scorched"], sim.now, 0.0, hero.id)
	var proj := {"ability": "F07", "origin": hero.tile(), "from": hero.move.pos, "dirv": Vector2.RIGHT,
			"length": 6.0, "start": sim.now, "speed": 12.0}
	var zone := {"ability": "F05", "tiles": [hero.tile(), hero.tile() + Vector2i(1, 0)], "until": sim.now + 3.0}
	var items := painter.items(sim.now + 0.25, [hero], [], ContentDB.abilities, ContentDB.effects, art_for,
			{"projectiles": [proj], "zones": [zone], "buffs": ContentDB.buffs})
	var codes := items.filter(func(i): return i.get("code", "") == "flames")
	assert_eq(codes.size(), 1, "Scorch's flames on the hero")
	var flying := items.filter(func(i): return i.has("fx") and i.fx.id == &"fireball")
	assert_eq(flying.size(), 1, "the Fireball in flight")
	if flying.size() == 1:
		assert_almost_eq(flying[0].pos.x, hero.move.pos.x + 3.0, 0.01, "12 tiles/s for 0.25 s")
	assert_eq(items.filter(func(i): return i.has("fx") and i.fx.id == &"flame_dash_trail").size(), 2,
			"the trail on each burning tile")
	# With the fire physics on, the fire draws them instead of the sprites.
	FireEffects.low_graphics = false
	items = painter.items(sim.now + 0.25, [hero], [], ContentDB.abilities, ContentDB.effects, art_for,
			{"projectiles": [proj], "zones": [zone], "buffs": ContentDB.buffs})
	assert_eq(items.filter(func(i): return i.has("fx") and i.fx.id in [&"fireball", &"flame_dash_trail"]).size(), 0,
			"no flame sprites under the fire physics")


func test_frost_spikes_are_drawn_by_the_water_bench_port() -> void:
	# Since the Water bench port (2026-12-06) the spikes are its look (FrostSpikesLook) and the
	# rules time the hit: no ice_spikes sprite, a water look on the cast.
	hero.mastered[&"W09"] = ContentDB.abilities[&"W09"]
	hero.mana = 999
	hero.water = 200
	hero.stance_tree = "Water"
	hero.stance = 2
	hero.stance_water = WaterBending.full(2)
	world.submit(hero.id, {"type": "cast", "ability": &"W09", "target": -1, "aim": hero.move.pos + Vector2(3, 0)})
	var look := false
	for i in 40:
		for e in world.step():
			assert_false(e.get("type", "") == "fx" and e.get("fx", &"") == &"ice_spikes", "no sprite")
			if e.get("type", "") == "cast" and e.get("water", false) and e.get("ability", &"") == &"W09":
				look = true
	assert_true(look, "the cast carries the water look")


func _debug(line: String, aim: Vector2) -> Array[Dictionary]:
	world.submit(hero.id, {"type": "debug", "line": line, "aim": aim})
	return world.step()


func test_fx_command_plays_an_abilitys_effects_toward_the_cursor() -> void:
	var events := _debug("fx Fireball", hero.move.pos + Vector2(4, 0))
	var fx := events.filter(func(e): return e.get("type", "") == "fx")
	assert_eq(fx.size(), 1, "its flight")
	if fx.size() == 1:
		assert_eq(fx[0].fx, &"fireball")
		assert_gt(float(fx[0].fly), 0.0, "flies at its speed")
	events = _debug("fx W01", hero.move.pos + Vector2(2, 0))
	fx = events.filter(func(e): return e.get("type", "") == "fx")
	assert_eq(fx.map(func(e): return e.fx), [&"water_heal_helix"], "the rope's helix (water physics, 2026-11-28)")
	events = _debug("fx F22", hero.move.pos)
	assert_eq(events.filter(func(e): return e.get("code", "") == "flames").size(), 1, "Scorch's code flames")
	var before := hero.hp
	_debug("fx E21", hero.move.pos + Vector2(20, 0))
	assert_eq(hero.hp, before, "no damage")


func test_fx_command_holds_a_stance() -> void:
	_debug("fx Water:5", hero.move.pos)
	assert_eq([hero.stance_tree, hero.stance], ["Water", 5])
