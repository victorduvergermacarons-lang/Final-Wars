extends GutTest
## PT-44 (2026-12-09): a drop shows which button picks it up, in the glyph of the
## device in use: "[E] Pick up" over the one in reach, "Get closer, then [E]" when
## the mouse points at one out of reach. E picks a drop up before talking, so the
## talk prompt steps aside while a drop is in reach.

var session: LocalSession
var hero: Hero


func before_each() -> void:
	InputActions.ensure_registered()
	session = LocalSession.new()
	add_child(session)
	session.start(ContentDB.zones.values(), &"crossing", ContentDB.rules,
			CharacterData.new_character("Picker", ContentDB.heroes[&"adventurer"]))
	hero = session.local_hero()


func after_each() -> void:
	InputDevice.set_kind(InputDevice.Kind.KEYBOARD)
	session.free()


func _drop_at(offset: Vector2) -> int:
	var sim := session.zone_sim()
	return sim.drops.add(hero.id, ContentDB.items[&"minor_health_potion"], 1, hero.move.pos + offset,
			sim.now + 60.0, &"wolf")


func test_the_drop_in_reach_is_the_one_e_takes() -> void:
	assert_true(PlayerInput.drop_in_reach(session).is_empty(), "nothing on the ground")
	var far := _drop_at(Vector2(6, 0))
	assert_true(PlayerInput.drop_in_reach(session).is_empty(), "too far")
	var near := _drop_at(Vector2(0.5, 0))
	assert_eq(PlayerInput.drop_in_reach(session).id, near)
	assert_ne(far, near)


func test_the_prompt_names_the_button() -> void:
	var near := _drop_at(Vector2(0.5, 0))
	var reach := PlayerInput.drop_in_reach(session)
	var d := {"id": near}
	var key := "[%s]" % InputActions.hint(&"interact")
	assert_eq(WorldView.drop_prompt(d, reach, key, Vector2.INF, Vector2(0, 0), Vector2(0, -60)), key + " Pick up")
	assert_string_contains(key, "E", "the keyboard's E")
	var other := {"id": near + 100}
	assert_eq(WorldView.drop_prompt(other, reach, key, Vector2(0, -30), Vector2(0, 0), Vector2(0, -60)),
			"Get closer, then " + key, "the mouse on one out of reach")
	assert_eq(WorldView.drop_prompt(other, reach, key, Vector2(200, -30), Vector2(0, 0), Vector2(0, -60)), "",
			"the mouse elsewhere")


func test_a_controller_shows_its_own_button() -> void:
	InputDevice.set_kind(InputDevice.Kind.GAMEPAD)
	var pad := InputActions.hint(&"interact")
	InputDevice.set_kind(InputDevice.Kind.KEYBOARD)
	assert_ne(pad, InputActions.hint(&"interact"), "LB / L1, not E")
