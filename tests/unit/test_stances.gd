extends GutTest
## Stances (stance rework, 2026-11-23): a stance key enters a stance (the host keeps
## it, every player sees it), its branch abilities cast from it and the hero stays in
## it; Shift (stance 0), death and crowd control drop it; entering never starts the
## global cooldown; a stance's entry cast goes off as it is entered when ready.
## Fire has no stances since 2026-11-28: its abilities cast straight away.

var world: World
var sim: WorldSim
var hero: Hero
var wolf: Enemy


func before_each() -> void:
	ContentDB.rules.timing_bars_enabled = false
	world = World.new(ContentDB.zones.values(), ContentDB.rules, 5, &"town", ContentDB.quests)
	hero = world.add_saved_hero(CharacterData.new_character("Rook", ContentDB.heroes[&"adventurer"]), ContentDB)
	for id in [&"F01", &"F02", &"F03", &"W01", &"W02", &"E01", &"E04"]:
		hero.mastered[id] = ContentDB.abilities[id]
	hero.mana = hero.current_stats(0.0).mana
	hero.bag.add(ContentDB.items[Hero.WATER_POUCH]) # Water stances draw on the pouch
	hero.water = 200
	sim = world.zone_of(hero.id)
	for d in GridModel.DIRECTIONS:
		var t: Vector2i = hero.tile() + d
		if sim.grid.in_bounds(t) and sim.grid.is_walkable(t) and not sim.is_occupied(t) \
				and absi(sim.grid.height_at(t) - sim.grid.height_at(hero.tile())) <= 1:
			wolf = sim.add_enemy(ContentDB.enemies[&"wolf"], t)
			break
	wolf.threat.add(hero.id, 1.0)
	world.step()


func after_each() -> void:
	ContentDB.rules.timing_bars_enabled = true


func _stance(tree: String, n: int, target := -1) -> Array[Dictionary]:
	world.submit(hero.id, {"type": "stance", "tree": tree, "stance": n, "target": target})
	return world.step()


static func _of(events: Array, type: String) -> Array:
	return events.filter(func(e): return e.type == type)


func test_entering_a_stance_without_the_global_cooldown() -> void:
	_stance("Water", 1)
	assert_eq([hero.stance_tree, hero.stance], ["Water", 1])
	assert_eq(hero.cooldowns.gcd_remaining(world.now), 0.0, "entering doesn't start the global cooldown")
	var snap := Snapshot.capture(sim, hero.id)
	var mine: Dictionary = snap.actors.filter(func(a): return a.id == hero.id)[0]
	assert_eq(mine.stance[0], "Water", "every player sees it")
	assert_eq(mine.stance[1], 1)


func test_casting_keeps_the_stance_and_another_key_switches() -> void:
	_stance("Water", 1)
	world.advance(0.3) # the rope's first point (stance 1 fills a point every 8.5 frames)
	hero.hp = 50
	world.submit(hero.id, {"type": "cast", "ability": &"W01", "target": hero.id})
	world.step()
	assert_lt(hero.cooldowns.ability_remaining(&"W01", world.now) - 0.0, 5.0)
	assert_gt(hero.cooldowns.gcd_remaining(world.now), 0.0, "casting starts the global cooldown")
	assert_eq([hero.stance_tree, hero.stance], ["Water", 1], "the hero stays in the stance")
	_stance("Earth", 1)
	assert_eq([hero.stance_tree, hero.stance], ["Water", 1], "Earth has no host stance since the merge with the element kits")
	_stance("", 0)
	assert_eq(hero.stance, 0, "Shift leaves")


func test_an_unknown_element_is_refused() -> void:
	world.submit(hero.id, {"type": "stance", "tree": "Air", "stance": 1, "target": -1})
	var events := world.step()
	assert_eq(hero.stance, 0, "no Air stance")
	# Only Water holds a stance on the host since the merge with the element kits
	# (2026-11-29); Earth and Air's two stances are the kits' modes.
	assert_true(_of(events, "rejected").any(func(e): return e.get("reason", "") == "no_such_stance"))


func test_crowd_control_drops_the_stance() -> void:
	_stance("Water", 1)
	hero.buffs.apply(ContentDB.buffs[&"searing_dive_stun"], world.now, 0.0, wolf.id)
	world.step()
	assert_eq(hero.stance, 0, "a stun drops it")
	_stance("Water", 1)
	assert_eq(hero.stance, 0, "and it can't be taken up while stunned")
	world.advance(2.0)
	_stance("Water", 1)
	assert_eq(hero.stance, 1)
	sim.emit({"type": "pushed", "source": wolf.id, "target": hero.id})
	assert_eq(hero.stance, 0, "a knockback drops it")
	_stance("Water", 1)
	hero.hp = 0.0
	hero.die()
	world.step()
	assert_eq(hero.stance, 0, "death drops it")


func test_fire_has_no_stance() -> void:
	var events := _stance("Fire", 1, wolf.id)
	assert_eq(hero.stance, 0, "there is no Fire stance to enter")
	assert_true(_of(events, "rejected").any(func(e): return e.get("reason", "") == "no_such_stance"))
	assert_false(ContentDB.abilities[&"F01"].entry_cast, "Fire Punch is an ordinary ability")
	assert_eq(ContentDB.abilities[&"F01"].stance, 0)
	assert_eq(ContentDB.abilities[&"F01"].sheet_stance, 1, "the sheet's stance is kept as layout")
	assert_false(PlayerInput.needs_stance(hero, ContentDB.abilities[&"F02"]), "pressing a Fire ability casts it")


func test_a_fire_ability_casts_with_no_stance_and_drops_another() -> void:
	var hp := wolf.hp
	world.submit(hero.id, {"type": "cast", "ability": &"F01", "target": wolf.id})
	world.step()
	assert_lt(wolf.hp, hp, "Fire Punch went off")
	assert_eq(hero.stance, 0, "and took no stance")
	_stance("Water", 1)
	world.advance(1.2)
	assert_eq([hero.stance_tree, hero.stance], ["Water", 1])
	world.submit(hero.id, {"type": "cast", "ability": &"F02", "target": wolf.id})
	var events := world.step()
	assert_true(_of(events, "cast").any(func(e): return e.ability == &"F02"), "Fire Kick went off")
	assert_eq(hero.stance, 0, "casting Fire leaves the Water stance (user, 2026-11-28)")


func test_earth_has_no_host_stance() -> void:
	# Since the merge with the element kits (2026-11-29): no Earth stance, so no entry
	# cast either (Seismic Stomp is a kit move: Stone Skin's hold).
	var events := _stance("Earth", 1)
	assert_false(_of(events, "cast").any(func(e): return e.ability == &"E04"), "no Seismic Stomp")
	assert_eq(hero.stance, 0)


func test_casting_a_bending_ability_from_elsewhere_takes_its_stance() -> void:
	world.submit(hero.id, {"type": "cast", "ability": &"W02", "target": wolf.id})
	world.step()
	assert_eq([hero.stance_tree, hero.stance], ["Water", 1], "an old action bar slot: Water Whip's stance")


func test_stance_abilities_by_key() -> void:
	assert_eq(WorldSim.stance_ability(ContentDB.abilities, "Water", 1, 1).id, &"W01", "1 then 1: Healing Touch")
	assert_eq(WorldSim.stance_ability(ContentDB.abilities, "Water", 1, 3).id, &"W12", "1 then 3: Water Shield")
	assert_eq(WorldSim.stance_ability(ContentDB.abilities, "Water", 4, 4).id, &"W19", "4 then 4: Bloodbending")
	assert_null(WorldSim.stance_ability(ContentDB.abilities, "Fire", 1, 1), "no Fire stances")


# --- Stance looks (what a held stance shows around the hero) ---

func _art() -> CreatureArtDef:
	return ContentDB.heroes[&"adventurer"].art


func test_every_stance_has_a_look_or_a_ring() -> void:
	var art := _art()
	var unapproved := []
	for n in range(1, 6):
		assert_eq(art.stance_look("Fire", n), "", "Fire stance looks are gone")
	for tree in ["Earth", "Water", "Air"]:
		for n in range(1, 6):
			var key := art.stance_look(tree, n)
			if key == "":
				unapproved.append("%s:%d" % [tree, n])
			elif key == "none":
				continue # nothing drawn (Earth: the Stone Skin shell is its look)
			elif key.begins_with("look:"):
				assert_true(art.looks.has(StringName(key.trim_prefix("look:"))), key)
			else:
				var fx: FxDef = ContentDB.effects.get(StringName(key))
				assert_not_null(fx, key)
				if fx != null:
					assert_not_null(fx.sheet, key)
	# The ones still waiting for approved art (a faint ring meanwhile).
	assert_eq(unapproved, ["Water:1", "Water:4", "Air:1", "Air:2", "Air:4"])


## Earth bench (2026-12-06): Earth's stances draw nothing of their own; the hero's stance
## look is the Stone Skin shell its stacks build (StoneSkin).
func test_earth_stances_draw_nothing_of_their_own() -> void:
	var art := _art()
	for n in range(1, 6):
		assert_eq(art.stance_look("Earth", n), "none", "Earth stance %d" % n)
	for look in [&"stone_25", &"stone_50", &"stone_75", &"stone"]:
		assert_false(art.looks.has(look), "the old recolour %s is gone" % look)


func test_held_stance_gives_its_items_and_a_ring_when_unapproved() -> void:
	var painter := FxPainter.new()
	var art_for := func(_a): return _art()
	sim.set_stance(hero, "Air", 1)
	var items := painter.stance_items(1.0, [hero], ContentDB.effects, art_for)
	assert_true(items.size() == 2 and items[0].has("ring"), "a faint ring until the art is approved")
	assert_true(items[0].behind and not items[1].behind, "split around the hero: its front half in front")
	sim.set_stance(hero, "Earth", 2)
	assert_eq(painter.stance_items(1.0, [hero], ContentDB.effects, art_for).size(), 0, "Earth: nothing (the Stone Skin shell)")
	sim.set_stance(hero, "", 0)
	assert_eq(painter.stance_items(1.0, [hero], ContentDB.effects, art_for).size(), 0, "no stance, nothing")


func test_motion_comes_from_the_host_time_of_the_stance() -> void:
	var fx: FxDef = ContentDB.effects[&"stance_water_sphere"]
	var a: Dictionary = FxPainter.held_items(fx, 0.0, hero)[0]
	var b: Dictionary = FxPainter.held_items(fx, 0.5 / fx.motion_hz, hero)[0]
	assert_almost_eq((a.offset + b.offset).length(), 0.0, 0.001, "half a turn: the other side")
	assert_ne(a.behind, b.behind, "it passes behind the hero")
