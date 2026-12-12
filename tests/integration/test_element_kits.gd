extends GutTest
## The Hades-style element kits on the buttons (2026-11-22): taps, holds, the Fire
## combo, Water / Ice, the two-press heal, Earth's charged pillar, the weapon on X,
## and the four test characters.

var session: LocalSession
var client: ClientState
var view: WorldView
var input: PlayerInput
var hero: Hero

const X := 0
const Y := 1
const A := 2
const B := 3


func before_each() -> void:
	InputActions.ensure_registered()
	ContentDB.rules.action_combat = true
	session = LocalSession.new()
	add_child(session)
	session.start(ContentDB.zones.values(), &"crossing", ContentDB.rules,
			TestCharacters.make(&"fire", ContentDB))
	hero = session.local_hero()
	client = ClientState.new()
	view = WorldView.new()
	add_child(view)
	view.setup(session, client, ContentDB.zones[&"crossing"])
	input = PlayerInput.new()
	add_child(input)
	input.setup(session, client, view)
	hero.move.place(Vector2i(27, 18))
	input.mouse_override = Iso.to_screen(hero.move.pos + Vector2(3, 0), session.grid().height_at(hero.tile()))
	await wait_physics_frames(2)


func after_each() -> void:
	ContentDB.rules.action_combat = false
	ElementKits.test_stance_on = false
	input.free()
	view.free()
	session.free()


func _element(id: StringName) -> void:
	hero.element = id
	for a in ElementKits.all_ability_ids(id):
		hero.mastered[a] = ContentDB.abilities[a]
	client.kit_mode = 0
	if id == &"water":
		_water()


## Water: in the rope (stance 1, full) with a full Water Pouch (merge with the
## water physics, 2026-11-29: Water mode is stance 1, Ice mode the hoop, stance 2).
func _water() -> void:
	if not hero.has_water_pouch():
		hero.bag.add(ContentDB.items[Hero.WATER_POUCH])
	hero.water = 200
	hero.stance_tree = "Water"
	hero.stance = 1
	hero.stance_water = WaterBending.full(1)


func _cooling(id: StringName) -> bool:
	return hero.cooldowns.ability_remaining(ContentDB.abilities[id].cooldown_key(), session.now()) > 0.0


func _tap(slot: int) -> void:
	input.press_button(slot)
	input.release_button(slot)
	await wait_physics_frames(3)


## Holds `slot` as if for `seconds` (the hold's start moved back), then lets go.
func _hold(slot: int, seconds: float) -> void:
	input.press_button(slot)
	input._pressed[slot].start -= seconds
	input._update_holds()
	input.release_button(slot)
	await wait_physics_frames(3)


func test_fire_y_tap_is_fire_dart_and_hold_is_fireball() -> void:
	# Fire round 3 (2026-11-30): the hold is Fireball (was Fire Whip).
	await _tap(Y)
	assert_true(_cooling(&"F03"), "a tap: Fire Dart")
	assert_false(_cooling(&"F07"))
	await wait_seconds(0.3)
	await _hold(Y, 1.1)
	assert_true(_cooling(&"F07"), "held 1 s: Fireball")


## Fire round 3 (2026-11-30): Square is the punch combo (no weapon), held Phoenix Kick.
func test_fire_square_is_punch_punch_kick_and_held_phoenix_kick() -> void:
	await _tap(X)
	assert_true(_cooling(&"F01"), "1: Fire Punch")
	await wait_seconds(0.45)
	await _tap(X)
	assert_false(_cooling(&"F02"), "2: Fire Punch again")
	await wait_seconds(0.45)
	await _tap(X)
	assert_true(_cooling(&"F02"), "3: Fire Kick")
	var foe := session.world.zone_of(hero.id).add_enemy(_dummy(), hero.tile() + Vector2i(3, 0))
	input.mouse_override = Iso.to_screen(foe.move.pos, session.grid().height_at(foe.tile()))
	await wait_seconds(0.3)
	await _hold(X, 1.1)
	assert_true(_cooling(&"F15"), "held 1 s: Phoenix Kick")


func test_fire_circle_is_burning_ground_and_held_inferno() -> void:
	await _tap(B)
	assert_true(_cooling(&"F08"), "a tap: Burning Ground")
	await wait_seconds(0.3)
	await _hold(B, 1.1)
	assert_true(_cooling(&"F16"), "held 1 s: Inferno")


func test_blaze_buttons() -> void:
	client.kit_mode = 1
	hero.mana = 9999.0
	await _tap(Y)
	await wait_seconds(0.3) # it cracks 0.19 s after the cast; paid then
	assert_true(_cooling(&"F06"), "Triangle tapped: Fire Whip (2026-11-30)")
	await wait_seconds(0.3)
	await _tap(A)
	assert_true(hero.buffs.ids().has(&"fire_breath"), "Cross: Sun Warrior's Breath (no cooldown: its buff)")
	await wait_seconds(0.3)
	await _hold(A, 1.1)
	assert_true(_cooling(&"F21"), "Cross held: Solar Zenith")
	await wait_seconds(0.3)
	await _tap(B)
	assert_true(_cooling(&"F10"), "Circle: Flame Wheel")
	assert_eq(input.kit_entry(B).grow.id, &"F10", "held: it grows")
	assert_eq(input.kit_entry(X).hold.id, &"F15", "Square as in Fire")


func test_no_element_puts_the_weapon_on_square_any_more() -> void:
	# 2026-12-12 (the user's Earth plan): Earth was the last to use the weapon there.
	for el in [&"fire", &"water", &"earth", &"air"]:
		_element(el)
		assert_false(input.kit_entry(X).get("weapon", false), "%s: its own move" % el)


func test_earth_square_is_stone_fist_and_held_stone_punch() -> void:
	_element(&"earth")
	await _tap(X)
	assert_true(_cooling(&"E25"), "a tap: Stone Fist")
	await wait_seconds(1.3)
	await _hold(X, 1.1)
	assert_true(_cooling(&"E28"), "held 1 s: Stone Punch")


func test_an_earth_hold_needs_its_full_second() -> void:
	_element(&"earth")
	input.press_button(X)
	input._pressed[X].start -= 0.6
	input._update_holds()
	assert_false(_cooling(&"E28"), "0.6 s isn't enough")
	assert_gt(input.hold_progress(X), 0.3, "the ring fills")

func test_water_switches_to_ice_with_rt() -> void:
	_element(&"water")
	assert_eq(input.mode_name(), "Water")
	assert_true(input.switch_mode())
	assert_eq(input.mode_name(), "Ice")
	await wait_physics_frames(3)
	assert_eq(hero.stance, 2, "Ice is the hoop")
	await _tap(B)
	assert_true(_cooling(&"W26"), "Ice B: Frost Ring")
	await wait_seconds(0.3)
	await _tap(Y)
	assert_true(_cooling(&"W04"), "Ice Y: Frost Shard")


## An ally in the party, beside the hero (so a heal asks whom to heal).
func _add_ally() -> Hero:
	var w: World = session.world
	var ally: Hero = w.add_saved_hero(CharacterData.new_character("Brook", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"water"]), ContentDB, &"crossing")
	ally.move.place(hero.tile() + Vector2i(1, 0))
	return ally


func test_healing_touch_takes_two_presses_and_the_hero_stands_still() -> void:
	_element(&"water")
	_add_ally()
	hero.hp -= 40.0
	await _tap(B)
	assert_false(client.ally_select.is_empty(), "first press: choose an ally")
	assert_eq(client.target_id, hero.id, "starting on yourself")
	assert_false(_cooling(&"W01"), "nothing cast yet")
	await _tap(B)
	assert_true(client.ally_select.is_empty())
	await wait_seconds(1.3) # the water winds round and heals 1.2 s after the cast (water physics)
	assert_true(_cooling(&"W01"), "second press: healed")


## PT-18 (2026-12-09 playtest, a PS4 pad): Circle froze the Water hero and never healed.
## Alone, Circle heals yourself at once, through the controller's own button events.
func test_circle_heals_yourself_at_once_when_alone_with_a_controller() -> void:
	_element(&"water")
	hero.hp -= 40.0
	var before := hero.hp
	InputDevice.set_kind(InputDevice.Kind.GAMEPAD)
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = JOY_BUTTON_B
		ev.pressed = down
		Input.parse_input_event(ev)
		await wait_physics_frames(2)
	InputDevice.set_kind(InputDevice.Kind.KEYBOARD)
	assert_true(client.ally_select.is_empty(), "nobody to choose: no frozen choice")
	await wait_seconds(1.4)
	assert_true(_cooling(&"W01"), "healed")
	assert_gt(hero.hp, before + 5.0, "the heal landed")


## PT-18: a heal that can't go says why and never holds the hero still.
func test_a_heal_that_cant_go_says_why_and_never_freezes() -> void:
	_element(&"water")
	_add_ally()
	hero.stance_water = 0 # the rope is out (a whip): no water for the heal
	await _tap(B)
	assert_true(client.ally_select.is_empty(), "no choice started")
	assert_eq(client.error_text, "Not enough water")
	hero.stance_water = WaterBending.full(1)
	_cooldown(&"W01", 2.0)
	await _tap(B)
	assert_true(client.ally_select.is_empty(), "still recharging: no choice started")
	assert_string_contains(client.error_text, "ready in")


## PT-18: an ally choice left alone ends by itself, so the hero can walk again.
func test_an_ally_choice_left_alone_ends_by_itself() -> void:
	_element(&"water")
	_add_ally()
	await _tap(B)
	assert_false(client.ally_select.is_empty())
	client.ally_select.at -= PlayerInput.ALLY_SELECT_SECONDS + 0.1
	await wait_physics_frames(2)
	assert_true(client.ally_select.is_empty(), "the choice timed out")


func test_earth_pillar_grows_with_the_hold_in_front_of_you() -> void:
	_element(&"earth")
	hero.face(Vector2i.RIGHT)
	var t := hero.tile() + Vector2i(1, 0)
	var ground := session.grid().height_at(t)
	input.press_button(B)
	input._pressed[B].start -= 1.3
	input.release_button(B)
	await wait_physics_frames(3)
	assert_eq(session.grid().height_at(t), ground + 3, "held 1.3 s: three levels")


func test_earth_a_taps_stack_stone_skin() -> void:
	_element(&"earth")
	for i in 3:
		await _tap(A)
		await wait_seconds(0.35)
	assert_eq(hero.buffs.stacks(&"stone_skin", session.now()), 3)


func test_the_test_characters_have_their_whole_kit() -> void:
	for e in TestCharacters.ELEMENTS:
		var d := TestCharacters.make(e, ContentDB)
		assert_eq(d.level, TestCharacters.LEVEL)
		assert_eq(d.element, String(e))
		for id in ElementKits.all_ability_ids(e):
			assert_true(d.mastered.has(String(id)), "%s knows %s" % [e, id])


func test_a_dash_goes_the_way_you_walk_not_where_you_aim() -> void:
	# The cursor is to the grid right (before_each); walking grid down (S+A).
	input._held = Vector2i(-1, 1)
	var p := input.point_for(ContentDB.abilities[&"F05"])
	var dir := (p - hero.move.pos).normalized()
	assert_almost_eq(dir.angle(), Mover.screen_to_grid(Vector2i(-1, 1)).angle(), 0.05, "Flame Dash along the walk")
	input._held = Vector2i.ZERO
	var fireball := input.point_for(ContentDB.abilities[&"F03"])
	assert_gt(fireball.x - hero.move.pos.x, 1.0, "an attack still goes where you aim")

func test_a_hold_let_go_early_goes_off_smaller() -> void:
	input.press_button(Y)
	input._pressed[Y].start -= 0.6
	input._update_holds()
	assert_true(client.aim.get("hold", false), "holding shows the growing area")
	assert_eq(client.aim.get("color"), PlayerInput.HOLD_AIM_COLOR, "in red")
	var part: float = (client.aim.ability as AbilityDef).hitbox.reach
	assert_lt(part, ContentDB.abilities[&"F07"].hitbox.reach, "not full size yet")
	input.release_button(Y)
	await wait_physics_frames(3)
	assert_true(client.aim.is_empty(), "the area goes when you let go")
	assert_true(_cooling(&"F07"), "let go early: Fireball all the same")
	assert_false(_cooling(&"F03"), "not the tap")


func test_the_area_grows_with_the_hold() -> void:
	input.press_button(Y)
	input._pressed[Y].start -= 0.4
	input._update_holds()
	var small: float = (client.aim.ability as AbilityDef).hitbox.reach
	input._pressed[Y].start -= 0.4
	input._update_holds()
	var big: float = (client.aim.ability as AbilityDef).hitbox.reach
	assert_gt(big, small)


func _dash_distance(seconds: float) -> float:
	hero.move.place(Vector2i(27, 18))
	hero.face(Vector2i.RIGHT)
	hero.cooldowns = Cooldowns.new()
	var from := hero.move.pos
	input.press_button(A)
	input._pressed[A].start -= seconds
	input._update_holds()
	input.release_button(A)
	await wait_physics_frames(3)
	return (hero.move.to_point if hero.move.gliding else hero.move.pos).distance_to(from)


func test_flame_dash_goes_a_third_of_its_reach_on_a_tap_and_up_to_four_held() -> void:
	# 2/3 as long since 2026-11-29 (user): 1.3 tiles on a tap, up to 4 held (was 2 and 6).
	var tap := await _dash_distance(0.0)
	assert_almost_eq(tap, 1.33, 0.3, "a tap: about 1.3 tiles")
	await wait_seconds(0.3)
	var held := await _dash_distance(1.1)
	assert_gt(held, tap + 1.2, "held: further (up to 4)")


func test_punches_and_the_kick_step_forward() -> void:
	var from := hero.move.pos
	await _tap(X)
	var punch := hero.move.to_point.distance_to(from) if hero.move.gliding else hero.move.pos.distance_to(from)
	assert_almost_eq(punch, 0.35, 0.06, "a punch steps a little")
	await wait_seconds(0.45)
	await _tap(X)
	await wait_seconds(0.45)
	from = hero.move.pos
	await _tap(X)
	var kick := hero.move.to_point.distance_to(from) if hero.move.gliding else hero.move.pos.distance_to(from)
	assert_gt(kick, punch + 0.2, "the kick steps further")


# --- Two stances per element (2026-11-28) -----------------------------------------

func test_the_stance_button_switches_on_a_tap() -> void:
	hero.display_name = "Mara" # not the Tester: no test stances
	assert_eq(input.mode_name(), "Fire")
	input.press_stance_button()
	input.release_stance_button()
	assert_eq(input.mode_name(), "Blaze", "tap: the other stance")
	input.press_stance_button()
	input.release_stance_button()
	assert_eq(input.mode_name(), "Fire", "and back")


func test_holding_the_stance_button_runs_the_ultimate_bar_and_casts_when_it_fills() -> void:
	# 2026-12-01 (user): the bar runs while R1 is held, R2 plays it, and the ultimate goes
	# off as the hold fills (the bar's end), not on the R2 press.
	ContentDB.rules.timing_bars_enabled = true
	hero.mana = 999.0
	input.press_stance_button()
	input._stance_down -= 0.3
	input._update_stance_button()
	await wait_physics_frames(3)
	assert_eq(hero.casting.get("kind"), "timing", "past a tap: Combustion Blast's bar runs")
	assert_eq(hero.casting.ability.id, &"F18")
	var bar: TimingBarDef = hero.casting.ability.timing_bar
	var zone: Vector2 = bar.zones[0]
	session.send_intent({"type": "timing_press", "at": (zone.x + zone.y) / 2.0})
	await wait_physics_frames(3)
	assert_eq(hero.casting.get("kind"), "timing", "played in the zone: it waits for the bar's end")
	await wait_seconds(bar.seconds + 0.2)
	assert_true(hero.casting.is_empty(), "the bar ended: the ultimate went off")
	assert_gt(hero.cooldowns.ability_remaining(ContentDB.abilities[&"F18"].cooldown_key(), session.now()), 0.0, "paid")
	assert_eq(input.mode_name(), "Fire", "no switch after an ultimate")
	ContentDB.rules.timing_bars_enabled = false


func test_letting_go_of_the_stance_button_early_stops_the_ultimate_bar() -> void:
	ContentDB.rules.timing_bars_enabled = true
	hero.mana = 999.0
	input.press_stance_button()
	input._stance_down -= 0.5
	input._update_stance_button()
	await wait_physics_frames(3)
	assert_eq(hero.casting.get("kind"), "timing")
	input.release_stance_button()
	await wait_physics_frames(3)
	assert_true(hero.casting.is_empty(), "let go early: the bar stops")
	assert_eq(hero.cooldowns.ability_remaining(ContentDB.abilities[&"F18"].cooldown_key(), session.now()), 0.0, "nothing paid")
	assert_eq(input.mode_name(), "Fire", "and no stance switch")
	ContentDB.rules.timing_bars_enabled = false


func test_fireball_held_aims_at_the_nearest_enemy() -> void:
	var sim: WorldSim = session.world.zone_of(hero.id)
	var foe := sim.add_enemy(_dummy(), hero.tile() + Vector2i(0, 3))
	input.mouse_override = Iso.to_screen(hero.move.pos + Vector2(-3, 0), session.grid().height_at(hero.tile()))
	var e: Dictionary = input.kit_entry(Y)
	var out: Dictionary = input.aimed(e, "hold_aim", e.hold)
	assert_lt(Vector2(out.aim_at).distance_to(foe.move.pos), 0.01, "at the foe, not the mouse")


func test_every_element_has_two_stances_each_with_an_ultimate() -> void:
	for e in TestCharacters.ELEMENTS:
		_element(e)
		var modes := ElementKits.modes(e)
		assert_eq(modes.size(), 2, String(e))
		for m in modes.size():
			assert_not_null(ElementKits.ultimate(hero, m), "%s %s has an ultimate" % [e, modes[m]])
			assert_true(ElementKits.ultimate(hero, m).ultimate)


func test_the_second_stance_puts_its_own_move_on_square() -> void:
	_element(&"earth")
	assert_false(input.kit_entry(X).get("weapon", false), "stance 1: Stone Fist since 2026-12-12")
	assert_eq(input.kit_entry(X).tap.id, &"E25")
	client.kit_mode = 1
	assert_false(input.kit_entry(X).get("weapon", false), "Quake: its own move")
	assert_eq(input.kit_entry(X).tap.id, &"E25", "Stone Fist")


func test_a_held_stream_ends_when_the_button_is_let_go() -> void:
	_element(&"air") # Airflow, on Air's Triangle held since 2026-12-06
	hero.mana = 999.0
	input.press_button(Y)
	await wait_seconds(0.35)
	assert_eq(hero.casting.get("ability").id, &"A25", "Airflow while held")
	input.release_button(Y)
	await wait_physics_frames(3)
	assert_true(hero.casting.is_empty(), "let go: it stops")


func test_the_gale_ultimate_opens_the_suffocation_state() -> void:
	# 2026-12-06 (user): for 45 s Square is Suffocate, Triangle Pressure Lock, Circle
	# Stolen Breath; Cross stays Wind Walk / Weightless.
	_element(&"air")
	client.kit_mode = 1
	assert_eq(ElementKits.ultimate(hero, 1).id, &"A26")
	assert_eq(input.kit_entry(X).tap.id, &"A24", "Wind Fists before")
	hero.mana = 999.0
	session.world.zone_of(hero.id).cast(hero, ContentDB.abilities[&"A26"], hero)
	assert_true(hero.buffs.has(&"suffocating", session.now()))
	assert_almost_eq(ContentDB.buffs[&"suffocating"].duration_seconds, 30.0, 0.01)
	assert_eq(input.kit_entry(X).held.id, &"A12", "Square held: Suffocate")
	assert_eq(input.kit_entry(Y).tap.id, &"A18", "Triangle: Pressure Lock")
	assert_eq(input.kit_entry(B).tap.id, &"A13", "Circle: still Cyclone Spin (Stolen Breath off, 2026-12-06)")
	assert_eq(input.kit_entry(A).tap.id, &"A14", "Cross: still Wind Walk")
	assert_false(ContentDB.abilities[&"A12"].ultimate, "Suffocate is an ordinary ability now")


func test_square_never_talks_only_l1_does() -> void:
	# 2026-12-05 (user): Square near someone attacked or talked; only L1 (E) talks now.
	var npc: Actor = null
	for a in session.actors():
		if a is Npc:
			npc = a
			break
	assert_not_null(npc, "someone to talk to at the Crossing")
	hero.move.place(npc.tile() + Vector2i(1, 0))
	await wait_physics_frames(2)
	InputDevice.set_kind(InputDevice.Kind.GAMEPAD)
	await _tap(X)
	InputDevice.set_kind(InputDevice.Kind.KEYBOARD)
	assert_true(_cooling(&"F01"), "Square punches, even next to someone")


func test_testers_saved_before_get_the_new_abilities() -> void:
	var store := CharacterStore.new("user://test_kit_testers")
	var old := TestCharacters.make(&"earth", ContentDB)
	old.mastered = (old.mastered as Array).filter(func(id): return id != "E26")
	store.save(old)
	TestCharacters.ensure(store, ContentDB)
	assert_true((store.load_character(TestCharacters.name_for(&"earth")).mastered as Array).has("E26"), "topped up")
	for e in TestCharacters.ELEMENTS:
		store.delete(TestCharacters.name_for(e))


func test_water_whip_picks_the_nearest_enemy_itself() -> void:
	# User, 2026-11-29: no target needed; with nobody near the aim, the nearest enemy.
	_element(&"water")
	var wolf := session.world.zone_of(hero.id).add_enemy(ContentDB.enemies[&"wolf"], hero.tile() + Vector2i(3, 0))
	var hp := wolf.hp
	input.mouse_override = Iso.to_screen(hero.move.pos + Vector2(0, -4), session.grid().height_at(hero.tile()))
	client.target_id = -1
	await _tap(X) # Water Whip is on Square since the Water bench port (2026-12-06)
	await wait_seconds(0.8)
	assert_lt(wolf.hp, hp, "the rope found the wolf behind the hero")


func test_fast_presses_still_do_the_whole_fire_combo() -> void:
	# 2026-11-29: the kick, pressed during the punch's global cooldown, waits for it.
	hero.mana = 999.0
	for i in 3:
		await _tap(X)
		await wait_seconds(0.12)
	await wait_seconds(0.5)
	assert_true(_cooling(&"F02"), "the third press kicked")


func test_a_full_fire_combo_pauses_then_starts_again_from_the_punch() -> void:
	# 2026-12-05 (user): after Punch, Punch, Kick, a pause before punching again; a press
	# in the pause doesn't count, so the next combo is whole.
	hero.mana = 999.0
	for i in 3:
		await _tap(X)
		await wait_seconds(0.45)
	assert_true(_cooling(&"F02"), "the kick")
	var punched := hero.cooldowns.ability_remaining(&"F01", session.now())
	assert_gt(punched, 0.5, "the punch waits too")
	await _tap(X)
	assert_almost_eq(hero.cooldowns.ability_remaining(&"F01", session.now()), punched - 0.05, 0.3, "a press in the pause does nothing")
	await wait_seconds(punched + 0.1)
	await _tap(X)
	await wait_seconds(0.45)
	await _tap(X)
	await wait_seconds(0.1)
	assert_lt(hero.cooldowns.ability_remaining(&"F02", session.now()), 0.05, "two punches, no kick yet")


func test_earth_leap_s_landing_moves_forward_while_held() -> void:
	_element(&"earth")
	assert_true(input.switch_mode())
	assert_eq(input.mode_name(), "Quake")
	input.press_button(A)
	input._pressed[A].start -= 0.25 # growing (full at 0.33 s, earth bench)
	var near := input.forward_point(hero, (input._growing(input._pressed[A]).ability as AbilityDef).sized(input._growing(input._pressed[A]).size))
	input._pressed[A].start -= 0.2
	var far := input.forward_point(hero, (input._growing(input._pressed[A]).ability as AbilityDef).sized(input._growing(input._pressed[A]).size))
	assert_gt(far.distance_to(hero.move.pos), near.distance_to(hero.move.pos), "held longer: further ahead")
	input.release_button(A)


## The Testers' test stance (2026-11-30, user request): a third stance with every built
## ability of the element in a grid, rows named by stance; other heroes don't get it.
func test_the_test_stance_is_only_there_once_turned_on() -> void:
	# 2026-12-05 (user): not in the base game; the Gameplay test tab turns it on.
	var t := Hero.new()
	t.element = &"fire"
	t.display_name = TestCharacters.name_for(&"fire")
	ElementKits.test_stance_on = false
	assert_false(ElementKits.modes_of(t).has(ElementKits.test_stance()), "off: the two stances only")
	ElementKits.test_stance_on = true
	assert_true(ElementKits.modes_of(t).has(ElementKits.test_stance()), "on: the Tester's third stance")


func test_every_tester_has_a_test_stance_listing_every_built_ability() -> void:
	ElementKits.test_stance_on = true
	for e in TestCharacters.ELEMENTS:
		var t := Hero.new()
		t.element = e
		t.display_name = TestCharacters.name_for(e)
		var names := ElementKits.modes_of(t)
		assert_eq(names.size(), 3, String(e))
		assert_eq(names[2], "Test")
		assert_true(ElementKits.is_test_mode(t, 2))
		var listed := {}
		var rows := ElementKits.test_rows(t)
		assert_eq(rows[0].label, "%s stance" % names[0])
		assert_eq(rows[1].label, "%s stance" % names[1])
		for r in rows:
			for a in r.abilities:
				assert_false(listed.has(a.id), "%s listed once" % a.id)
				listed[a.id] = true
		var known: Array = TestCharacters.make(e, ContentDB).mastered
		for a in ElementKits.tree_abilities(e, ContentDB.abilities):
			assert_true(listed.has(a.id), "%s %s is in the grid" % [a.id, a.display_name])
			assert_true(known.has(String(a.id)), "the %s knows %s" % [t.display_name, a.id])
		for line in TestAbilityGrid.lines(rows):
			assert_lte(line.abilities.size(), TestAbilityGrid.ROW)
	var other := Hero.new()
	other.element = &"fire"
	other.display_name = "Mara"
	assert_eq(ElementKits.modes_of(other), ["Fire", "Blaze"], "only the Tester gets it")
	client.kit_mode = 0
	for i in 3:
		input.switch_mode()
	assert_eq(input.mode_name(), "Fire", "R cycles Fire, Blaze, Test, back to Fire")


func test_the_test_stance_casts_from_its_grid_not_its_buttons() -> void:
	ElementKits.test_stance_on = true
	client.kit_mode = 2
	hero.mana = 9999.0
	input.press_button(B)
	input.release_button(B)
	await wait_physics_frames(4)
	assert_false(_cooling(&"F01"), "its buttons do nothing")
	input.test_fire(ContentDB.abilities[&"F10"])
	await wait_physics_frames(4)
	assert_true(_cooling(&"F10"), "Flame Wheel went off from the grid")


func _dummy() -> EnemyDef:
	var d := EnemyDef.new()
	d.id = &"kit_dummy"
	d.display_name = "Dummy"
	d.immobile = true
	d.aggro_radius = 0
	d.stats = StatBlock.make({Stat.Id.HP: 100000})
	return d


# --- Fire round 3 (2026-11-30): flight held, passives -------------------------------

func test_jet_propulsion_toggles_on_the_flight_button() -> void:
	# A press takes off, the next lands (user, 2026-11-30; it was held for a while that day).
	hero.mana = 999.0
	input.press_flight()
	input.release_flight()
	await wait_physics_frames(4)
	assert_true(hero.buffs.is_flying(session.now()), "pressed once: flying, let go or not")
	await wait_seconds(3.5)
	assert_true(hero.buffs.is_flying(session.now()), "still flying past the old 3 s")
	input.press_flight()
	await wait_physics_frames(4)
	assert_false(hero.buffs.is_flying(session.now()), "pressed again: lands")


func test_jet_propulsion_is_faster_than_walking_and_draws_mana() -> void:
	var jet: BuffDef = ContentDB.buffs[&"jet_propulsion"]
	assert_lt(jet.step_cooldown_multiplier, 1.0, "faster than walking")
	assert_lt(jet.mana_regen_percent, 0.0, "draws mana")
	hero.mana = 0.5
	input.press_flight()
	await wait_seconds(1.0)
	assert_false(hero.buffs.is_flying(session.now()), "out of mana: it lands")


func test_a_passive_is_applied_by_fire_hits_one_at_a_time() -> void:
	var sim: WorldSim = session.world.zone_of(hero.id)
	var foe := sim.add_enemy(_dummy(), hero.tile() + Vector2i(1, 0))
	input.mouse_override = Iso.to_screen(foe.move.pos, session.grid().height_at(foe.tile()))
	input.next_passive(&"F22")
	await wait_physics_frames(3)
	assert_eq(hero.passive, &"F22", "Scorch on")
	await _tap(X)
	await wait_physics_frames(3)
	assert_true(foe.buffs.ids().has(&"scorched"), "a punch scorches")
	input.next_passive()
	await wait_physics_frames(3)
	assert_eq(hero.passive, &"F23", "R3 / G: the next one, Overheat")
	await wait_seconds(0.5)
	await _tap(X)
	await wait_physics_frames(3)
	assert_true(foe.buffs.ids().has(&"overheat_burn"), "a punch starts Overheat's burn")


func test_the_jet_flames_follow_the_hero_and_end_with_the_flight() -> void:
	var fx := FireEffects.new()
	var e := FireEffect.new()
	e.look = load("res://content/effects/fire/F11.tres")
	e.p = e.look.settings(0.0)
	e.p["jdur"] = FireEffects.JET_MAX_SECONDS
	e.ct = 120
	e.follows = true
	fx._end_jet(e, hero)
	assert_almost_eq(float(e.p.jdur), 2.0, 0.01, "no flight on the hero: the flames come down now")


# --- Fire round 4 (2026-11-30) ----------------------------------------------------

func test_breath_of_fire_flows_while_triangle_is_held_at_the_nearest_enemy() -> void:
	client.kit_mode = 1
	hero.mana = 9999.0
	var sim: WorldSim = session.world.zone_of(hero.id)
	# The mouse points away from the enemy: the breath finds it all the same.
	var foe := sim.add_enemy(_dummy(), hero.tile() + Vector2i(0, -3)) # clear of the village well
	input.mouse_override = Iso.to_screen(hero.move.pos + Vector2(0, 4), session.grid().height_at(hero.tile()))
	input.press_button(Y)
	input._pressed[Y].start -= 0.3
	input._update_holds()
	await wait_seconds(0.6)
	assert_eq(hero.casting.get("ability").id, &"F14", "held: Breath of Fire flows")
	var host: Hero = sim.get_actor(hero.id)
	assert_lt((host.casting.aim as Vector2).distance_to(foe.move.pos), 0.5, "aimed at the enemy, not where the mouse points (its damage: test_fire_abilities)")
	input.release_button(Y)
	await wait_physics_frames(4)
	assert_true(hero.casting.is_empty(), "let go: it stops")
	assert_false(_cooling(&"F06"), "not the tap")


func test_burning_ground_lands_on_the_nearest_enemy_in_a_plus() -> void:
	var sim: WorldSim = session.world.zone_of(hero.id)
	var foe := sim.add_enemy(_dummy(), hero.tile() + Vector2i(3, 1))
	await _tap(B)
	var tiles := []
	for z in sim.ground_zones():
		if z.get("ability", &"") == &"F08":
			tiles = z.tiles
	assert_eq(tiles.size(), 5, "a plus of 5 tiles")
	assert_true(tiles.has(foe.tile()), "on the enemy")
	assert_eq(ContentDB.abilities[&"F08"].cooldown_seconds, 4.0, "quicker")


func test_inferno_burns_around_the_hero_and_grows_with_the_hold() -> void:
	var sim: WorldSim = session.world.zone_of(hero.id)
	hero.mana = 9999.0
	await _hold(B, 1.0)
	await wait_seconds(1.0) # its warning
	var small := []
	for z in sim.ground_zones():
		if z.get("ability", &"") == &"F16":
			small = z.tiles
	assert_true(small.has(hero.tile()), "around the hero")
	var full := CastResolver.block_circle_tiles(session.grid(), hero.move.pos, ContentDB.abilities[&"F16"].block_circle)
	assert_lt(small.size(), full.size(), "held 1 of 2.5 s: smaller than full")


func test_flame_wheel_grows_for_2_5_seconds() -> void:
	# Twice as fast since 2026-11-30 (user; 5 s before).
	var e := input.kit_entry(B) if client.kit_mode == 1 else {}
	client.kit_mode = 1
	e = input.kit_entry(B)
	assert_eq(float(e.seconds), 2.5)
	input.press_button(B)
	input._pressed[B].start -= 1.25
	var g := input._growing(input._pressed[B])
	assert_almost_eq(float(g.size), 0.65, 0.05, "halfway: between 30% and full")
	input.release_button(B)


# --- Fire round 5 (2026-11-30) ----------------------------------------------------

func test_another_ability_lands_the_flight_quietly() -> void:
	var sim: WorldSim = session.world.zone_of(hero.id)
	var foe := sim.add_enemy(_dummy(), hero.tile() + Vector2i(0, -1))
	hero.mana = 999.0
	input.press_flight()
	await wait_physics_frames(4)
	assert_true(hero.buffs.is_flying(session.now()), "flying")
	var hp := foe.hp
	await _tap(A) # Flame Dash (it may wait out take-off's global cooldown first)
	await wait_seconds(0.5)
	assert_false(hero.buffs.is_flying(session.now()), "an ability pressed: landed")
	input.press_flight()
	await wait_physics_frames(4)
	input.press_flight()
	await wait_physics_frames(4)
	assert_false(hero.buffs.is_flying(session.now()), "pressed again: landed")
	assert_eq(foe.hp, hp, "no landing burst either time")


func test_dashes_go_through_enemies() -> void:
	var sim: WorldSim = session.world.zone_of(hero.id)
	var host: Hero = sim.get_actor(hero.id)
	host.move.place(Vector2i(27, 18))
	var foe := sim.add_enemy(_dummy(), Vector2i(27, 17))
	host.mana = 999.0
	var r := sim.cast(host, ContentDB.abilities[&"A03"] if host.find_ability(&"A03") != null else ContentDB.abilities[&"F05"], null, Vector2(27, 14))
	assert_eq(r, AbilityResolver.Result.OK)
	var end: Vector2 = host.move.to_point if host.move.gliding else host.move.pos
	assert_lt(end.y, foe.move.pos.y, "past the enemy in its way")
	assert_gt(end.distance_to(foe.move.pos), foe.move.radius + host.move.radius - 0.05, "not inside it")


## The test grid's hover description (2026-12-01): every Air ability (21 since the air
## physics) is in the Air Tester's grid, and each square describes what it does.
func test_the_air_testers_grid_holds_every_air_ability_with_a_full_description() -> void:
	var t := Hero.new()
	t.element = &"air"
	t.display_name = TestCharacters.name_for(&"air")
	var listed := {}
	var rows := ElementKits.test_rows(t)
	for r in rows:
		for a in r.abilities:
			listed[a.id] = true
	for id in ["A02", "A04", "A06", "A07", "A10", "A11", "A14", "A15", "A16", "A17", "A18", "A19", "A20", "A22"]: # A21 (Eye of the Storm) is a passive upgrade of Hurricane
		assert_true(listed.has(StringName(id)), "%s in the Air grid" % id)
	var tornado: AbilityDef = ContentDB.abilities[&"A10"]
	var text := "\n".join(TestAbilityGrid.description_lines(tornado, hero, ContentDB.rules, 0.0, rows))
	assert_string_contains(text, "Tornado")
	assert_string_contains(text, "drag", "what it does, from the sheet")
	assert_string_contains(text, "In the kits: Gale stance", "where it sits (Circle held, 2026-12-01)")
	var hurricane := "
".join(TestAbilityGrid.description_lines(ContentDB.abilities[&"A15"], hero, ContentDB.rules, 0.0, rows))
	assert_string_contains(hurricane, "In the kits: Air stance")


# --- Air kit round (2026-12-01) ---------------------------------------------------

func test_air_buttons_round_3() -> void:
	# 2026-12-06 (user): Air: Wind Fists / hold Storm Front, Air Blast / held Airflow;
	# Gale: Wind Fists / hold Vortex, Air Blade / hold Wind Snare, Wind Walk / hold
	# Weightless on Cross.
	_element(&"air")
	assert_eq(input.kit_entry(X).get("tap"), ContentDB.abilities[&"A24"], "Wind Fists on Air's Square")
	assert_false(input.kit_entry(X).weapon)
	assert_eq(input.kit_entry(X).get("hold").id, &"A06", "Square held: Vortex (2026-12-06)")
	assert_eq(input.kit_entry(Y).get("held").id, &"A25", "Triangle held: Airflow (Gust off the buttons)")
	assert_eq(input.kit_entry(B).get("tap").id, &"A01", "Circle's tap: Air Palm")
	assert_eq(input.kit_entry(B).get("hold").id, &"A16", "Circle's hold: Updraft")
	assert_eq(ElementKits.ultimate(hero, 0).id, &"A15", "Hurricane is the Air ultimate")
	client.kit_mode = 1
	assert_eq(input.kit_entry(X).get("tap").id, &"A24", "Gale's Square: Wind Fists")
	assert_eq(input.kit_entry(X).get("hold").id, &"A06", "held: Vortex")
	assert_eq(input.kit_entry(Y).get("tap").id, &"A22", "Gale's Triangle: Air Blade")
	assert_eq(input.kit_entry(Y).get("hold").id, &"A04", "held: Wind Snare")
	assert_eq(input.kit_entry(A).get("tap").id, &"A14", "Gale's Cross: Wind Walk")
	assert_eq(input.kit_entry(A).get("hold").id, &"A17", "Cross held: Storm Front (2026-12-06)")
	client.kit_mode = 0
	assert_eq(input.kit_entry(A).get("hold").id, &"A20", "Air's Cross held: Weightless")
	assert_almost_eq(float(input.kit_entry(A).seconds), 4.0, 0.01, "held 4 s")
	client.kit_mode = 1
	assert_eq(input.kit_entry(B).get("hold").id, &"A10", "Gale's Circle held: Tornado")


func test_weightless_shows_its_whole_circle_while_held() -> void:
	_element(&"air")
	hero.mana = 999.0
	input.press_button(A)
	await wait_seconds(0.5)
	assert_true(client.aim.get("hold", false), "a red area while held")
	assert_eq(client.aim.ability.id, &"A20")
	assert_almost_eq(client.aim.ability.hitbox.radius, 4.0, 0.01, "the whole 4 tiles, not growing")
	assert_eq(client.aim.color, PlayerInput.HOLD_HELP_COLOR, "blue: it only helps (2026-12-06)")
	input.release_button(A)


func test_weightless_leaves_nothing_behind_after_its_glide() -> void:
	# 2026-12-09 playtest: the frame rate dropped after a Weightless descent.
	_element(&"air")
	hero.mana = 999.0
	input.press_button(A)
	await wait_seconds(4.3)
	input.release_button(A)
	await wait_seconds(0.3)
	assert_eq(str(hero.air_move.get("ability", "")), "A20", "gliding")
	assert_false(client.aim.get("hold", false), "the held circle is gone once it goes off")
	await wait_seconds(10.5)
	assert_true(hero.air_move.is_empty(), "the glide is over")
	assert_false(client.aim.get("hold", false), "no held area left drawn")
	var fx: FireEffects = input.view.fire
	assert_eq(fx._glide_st.size(), 0, "no glide puffs left running")
	assert_eq(fx.air.fronts.size(), 0, "no puffs of air left")
	assert_eq(fx.effects.size(), 0, "no fire windows taken")


func test_holding_cross_for_a_recharging_weightless_never_dashes() -> void:
	# 2026-12-06 (user): holding Cross must not set off Air Step's dash.
	_element(&"air")
	hero.mana = 999.0
	hero.cooldowns.trigger(ContentDB.abilities[&"A20"], session.now(), 0.0)
	var at := hero.move.pos
	input.press_button(A)
	await wait_seconds(0.5)
	input.release_button(A)
	await wait_seconds(0.4)
	assert_lt(hero.move.pos.distance_to(at), 0.3, "no dash")
	assert_eq(hero.cooldowns.charges_left(ContentDB.abilities[&"A03"].cooldown_key(), 3, session.now()), 3, "Air Step unused")


func test_weightless_only_goes_off_after_a_full_hold() -> void:
	# 2026-12-06 (user): let go before 4 s, nothing (it went off at any length).
	_element(&"air")
	hero.mana = 999.0
	input.press_button(A)
	await wait_seconds(1.5)
	input.release_button(A)
	await wait_seconds(0.3)
	assert_true(hero.cooldowns.ability_remaining(&"A20", session.now()) <= 0.0, "not cast")
	assert_true(hero.air_move.is_empty() or str(hero.air_move.get("ability", "")) != "A20", "no glide")


func test_tornado_goes_where_its_path_is_shown() -> void:
	# 2026-12-06 (user): it went the way the hero faced, not along the red line.
	_element(&"air")
	client.kit_mode = 1
	hero.mana = 999.0
	input.press_button(B)
	await wait_seconds(1.3)
	var shown: Vector2 = client.aim.point
	await wait_seconds(3.0) # to its full 4 s, where it goes off by itself
	var tornado: Array = session.world.zone_of(hero.id).air.of_kind("tornado")
	assert_eq(tornado.size(), 1, "sent")
	if tornado.size() == 1:
		var dir: Vector2 = tornado[0].dir
		assert_almost_eq(dir.angle_to(shown - hero.move.pos), 0.0, 0.2, "along the path shown")
	input.release_button(B)


func test_tornado_shows_its_path_while_held() -> void:
	# 2026-12-06 (user): the line it travels, not a small area round the hero.
	_element(&"air")
	client.kit_mode = 1
	hero.mana = 999.0
	input.press_button(B)
	await wait_seconds(1.3) # past its 1 s minimum
	assert_eq(client.aim.ability.id, &"A10")
	assert_eq(client.aim.ability.hitbox.shape, HitboxDef.Shape.RECT)
	assert_lt(client.aim.ability.hitbox.reach, 13.5 * 0.5, "short at first (2026-12-06: it grows with the hold)")
	assert_gt(client.aim.ability.hitbox.reach, 3.5)
	assert_gt(PackedVector2Array(client.aim.outline).size(), 2, "drawn")
	var real: HitboxDef = ContentDB.abilities[&"A10"].hitbox
	assert_true(real == null or real.shape != HitboxDef.Shape.RECT, "the real Tornado unchanged")
	input.release_button(B)


func test_air_step_is_a_dash_with_three_charges_back_in_three_seconds() -> void:
	var step: AbilityDef = ContentDB.abilities[&"A03"]
	assert_eq(step.charges_base, 3)
	assert_almost_eq(step.cooldown_seconds, 3.0, 0.01)
	assert_true(step.effects.any(func(e): return e.kind == AbilityEffect.Kind.DASH_TO), "a dash")


func test_air_scooter_toggles_on_shift_and_r3_and_ends_on_a_cast() -> void:
	_element(&"air")
	hero.mana = 999.0
	assert_eq(ElementKits.flight(hero).id, &"A09")
	input.press_flight()
	await wait_physics_frames(4)
	assert_true(hero.buffs.has(&"air_scooter", session.now()), "pressed once: riding")
	input.press_flight()
	await wait_physics_frames(4)
	assert_false(hero.buffs.has(&"air_scooter", session.now()), "pressed again: off")
	await wait_seconds(1.1)
	input.next_passive() # R3 / G: Air has no passives, so it rides too
	await wait_physics_frames(4)
	assert_true(hero.buffs.has(&"air_scooter", session.now()), "R3: riding")
	await _tap(Y) # Air Blast
	await wait_seconds(0.5)
	assert_false(hero.buffs.has(&"air_scooter", session.now()), "a cast ends the ride")
	var ride: BuffDef = ContentDB.buffs[&"air_scooter"]
	assert_true(ride.ends_on_damage, "a hit ends it")
	assert_almost_eq(1.0 / ride.step_cooldown_multiplier, 1.2 / ContentDB.buffs[&"jet_propulsion"].step_cooldown_multiplier, 0.01, "20% faster than Jet Propulsion")


func test_a_targeted_spell_with_nobody_in_reach_still_goes_off() -> void:
	# 2026-12-01 (user): spells don't need targets. No enemy near: Updraft whiffs (paid, shown).
	_element(&"air")
	hero.mana = 999.0
	await _hold(B, 1.1)
	await wait_physics_frames(3)
	assert_true(_cooling(&"A16"), "Updraft went off at nothing")


## The square shows the hold's ability once held past a tap (2026-12-04), and the
## hold's cooldown bar reads that ability.
func test_a_held_button_shows_the_hold_ability() -> void:
	input.press_button(Y)
	assert_null(input.held_ability(Y), "still a tap: the tap's art")
	input._pressed[Y].start -= 0.3
	assert_eq(input.held_ability(Y), ContentDB.abilities[&"F07"], "held: Fireball's art")
	input.release_button(Y)
	await wait_physics_frames(3)
	assert_null(input.held_ability(Y), "let go: back to the tap")
	assert_eq(SlotButton._hold_ability(input.kit_entry(Y)), ContentDB.abilities[&"F07"], "the bar follows Fireball")
	assert_gt(hero.cooldowns.ability_fraction(ContentDB.abilities[&"F07"].cooldown_key(), session.now()), 0.0, "recharging")


## Puts `id` on cooldown with `remaining` seconds left.
func _cooldown(id: StringName, remaining: float) -> void:
	var a: AbilityDef = ContentDB.abilities[id]
	hero.cooldowns.trigger(a, session.now() - (a.cooldown_seconds - remaining), 0.0)


## 2026-12-04 (user): a hold still recharging when it reached full size was sent, refused,
## and never went off once recharged. It now waits at full size and goes off the moment it can.
func test_a_hold_still_recharging_goes_off_the_moment_it_can_while_held() -> void:
	_cooldown(&"F07", 1.0)
	input.press_button(Y)
	input._pressed[Y].start -= 1.1 # held past full size
	input._update_holds()
	assert_false(input._pressed[Y].fired, "Fireball still recharging: it waits")
	await wait_seconds(1.3)
	assert_true(input._pressed[Y].fired, "recharged while held: it went off")
	assert_gt(hero.cooldowns.ability_remaining(&"F07", session.now()), 5.0, "a fresh cooldown: Fireball was cast")
	input.release_button(Y)
	await wait_physics_frames(3)
	assert_false(_cooling(&"F03"), "no Fire Dart on letting go")


func test_letting_go_of_a_hold_still_recharging_gives_the_tap() -> void:
	_cooldown(&"F07", 5.0)
	await _hold(Y, 1.1)
	assert_true(_cooling(&"F03"), "Fire Dart instead: the press did something")


## 2026-12-04 (user): a refused press changed things anyway (it landed the flight).
func test_a_refused_cast_changes_nothing() -> void:
	hero.mana = 999.0
	input.press_flight()
	await wait_physics_frames(4)
	assert_true(hero.buffs.is_flying(session.now()), "flying")
	_cooldown(&"F07", 5.0)
	session.send_intent({"type": "cast", "ability": &"F07", "target": -1, "aim": hero.move.pos + Vector2(3, 0)})
	await wait_physics_frames(4)
	assert_true(hero.buffs.is_flying(session.now()), "Fireball refused (cooldown): still flying")


## 2026-12-04 (user): every press acts at once; one during a held channel was refused as busy.
func test_a_press_during_a_held_channel_takes_over() -> void:
	client.kit_mode = 1
	hero.mana = 9999.0
	input.press_button(Y)
	input._pressed[Y].start -= 0.3
	input._update_holds()
	await wait_seconds(0.5)
	assert_eq(hero.casting.get("ability").id, &"F14", "Breath of Fire flows")
	await _tap(X)
	assert_true(_cooling(&"F01"), "the punch went off")
	assert_true(hero.casting.is_empty(), "and the breath stopped")
	input.release_button(Y)


func test_a_channel_let_go_before_it_could_start_never_flows() -> void:
	client.kit_mode = 1
	hero.mana = 9999.0
	_cooldown(&"F14", 0.25) # within the input buffer
	input.press_button(Y)
	input._pressed[Y].start -= 0.3
	input._update_holds()
	input.release_button(Y)
	await wait_seconds(0.6)
	assert_true(hero.casting.is_empty(), "let go: the buffered breath never starts")


## 2026-12-04 (user: Breath of Fire turned elsewhere): it stays on the enemy it picked,
## even when another comes closer, and with none keeps its way unless you walk.
func test_the_breath_stays_on_its_enemy() -> void:
	client.kit_mode = 1
	hero.mana = 9999.0
	var sim: WorldSim = session.world.zone_of(hero.id)
	var first := sim.add_enemy(_dummy(), hero.tile() + Vector2i(0, -3))
	input.press_button(Y)
	input._pressed[Y].start -= 0.3
	input._update_holds()
	assert_eq(int(input._pressed[Y].locked), first.id)
	var second := sim.add_enemy(_dummy(), hero.tile() + Vector2i(2, 0)) # closer
	await wait_seconds(0.4)
	var host: Hero = sim.get_actor(hero.id)
	assert_lt((host.casting.aim as Vector2).distance_to(first.move.pos), 0.5, "still on the first")
	var p: Dictionary = input._pressed[Y]
	p.locked = -1
	first.alive = false
	second.alive = false
	var way: Vector2 = p.dir
	hero.aim_angle = way.angle() + PI # facing (the mouse) turned round
	p.sent = -10.0
	input._steer_channel(p)
	await wait_physics_frames(3)
	assert_lt((host.casting.aim - hero.move.pos).normalized().distance_to(way), 0.05, "no enemy, not walking: its way kept")
	input.release_button(Y)


func test_held_areas_are_blue_only_for_abilities_that_help() -> void:
	assert_true(PlayerInput.helps_allies(ContentDB.abilities[&"A20"]), "Weightless")
	assert_true(PlayerInput.helps_allies(ContentDB.abilities[&"F21"]), "Solar Zenith (a self buff)")
	assert_false(PlayerInput.helps_allies(ContentDB.abilities[&"A06"]), "Vortex")
	assert_false(PlayerInput.helps_allies(ContentDB.abilities[&"A17"]), "Storm Front hurts enemies")
	assert_false(PlayerInput.helps_allies(ContentDB.abilities[&"F16"]), "Inferno")


func test_wind_walk_goes_the_way_you_move() -> void:
	# 2026-12-06 (user): the way the hero moves, else the way he faces; never the cursor.
	assert_true(PlayerInput.is_dash(ContentDB.abilities[&"A14"]), "aimed like a dash")


func test_storm_front_shows_the_ground_it_sweeps() -> void:
	_element(&"air")
	client.kit_mode = 1
	hero.mana = 999.0
	input.press_button(A)
	await wait_seconds(0.5)
	assert_eq(client.aim.ability.id, &"A17")
	assert_eq(client.aim.ability.hitbox.shape, HitboxDef.Shape.RECT, "a rectangle, not a circle")
	assert_gt(client.aim.ability.hitbox.width, 2.0)
	input.release_button(A)
