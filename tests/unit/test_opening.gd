extends GutTest
## The opening (Act I rework, 2026-12-09): a new Multiplayer character watches its
## backstory and the journey, marks itself ready, and the host cuts everyone still
## in the opening into the Millbrook fight together.

var world: World


func _data(name: String, mode: StringName) -> Dictionary:
	return CharacterData.new_character(name, ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"], null, mode)


func before_each() -> void:
	world = World.new(ContentDB.zones.values(), ContentDB.rules, 7, &"town", ContentDB.quests)


func test_only_new_multiplayer_characters_have_an_opening_and_it_is_saved() -> void:
	var mp := CharacterData.restore(1, _data("Ash", &"multiplayer"), ContentDB)
	var solo := CharacterData.restore(2, _data("Bo", &"solo"), ContentDB)
	assert_eq(mp.opening, 1)
	assert_eq(solo.opening, 0)
	mp.opening = 0
	assert_eq(CharacterData.restore(3, CharacterData.capture(mp), ContentDB).opening, 0, "done stays done")


func test_ready_then_the_host_starts_the_fight_for_everyone() -> void:
	var host := world.add_saved_hero(_data("Host", &"multiplayer"), ContentDB)
	world.set_host(host.id)
	var guest := world.add_saved_hero(_data("Guest", &"multiplayer"), ContentDB)
	world.submit(guest.id, {"type": "opening_ready"})
	world.advance(0.1)
	assert_eq(guest.opening, 2, "the guest is ready")
	assert_eq(host.opening, 1, "the host is still watching")
	world.submit(guest.id, {"type": "opening_start"})
	world.advance(0.1)
	assert_eq(guest.opening, 2, "only the host starts it")
	var before := world.zone_of(host.id).ctx.actors.values().filter(func(a): return a is Enemy).size()
	world.submit(host.id, {"type": "opening_start"})
	world.advance(0.1)
	assert_eq(host.opening, 0)
	assert_eq(guest.opening, 0, "everyone cuts in together, ready or not")
	var sim := world.zone_of(host.id)
	assert_eq(sim.zone.id, &"town", "the fight is in Millbrook")
	for h in [host, guest]:
		assert_lte(GridModel.distance(h.tile(), WorldSim.OPENING_TILE), 3, "%s stands in the south fields" % h.display_name)
	var wolves: Array = sim.ctx.actors.values().filter(func(a): return a is Enemy and a.temporary)
	assert_eq(sim.ctx.actors.values().filter(func(a): return a is Enemy).size() - before, WorldSim.OPENING_WOLVES)
	assert_eq(wolves.size(), WorldSim.OPENING_WOLVES)
	for w in wolves:
		assert_eq(w.level, WorldSim.OPENING_LEVEL)
	world.advance(1.5)
	assert_true(host.in_combat(sim.now) or guest.in_combat(sim.now), "the pack comes for them")
