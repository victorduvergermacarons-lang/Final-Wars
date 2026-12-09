extends GutTest
## Solo / Multiplayer characters (Act I rework, 2026-12-09): a Multiplayer character
## starts at level 10 with the stats of a hero who levelled from 1 to 10 wearing its
## starting kit, no extra items, no AP and a fresh character's Mastery. Solo
## characters start at level 1 as before. The mode is saved.


func _data(element: StringName, mode: StringName) -> Dictionary:
	return CharacterData.new_character("Ash", ContentDB.heroes[&"adventurer"], ContentDB.elements[element],
			null, mode)


func test_solo_starts_at_level_1() -> void:
	var hero := CharacterData.restore(1, _data(&"fire", &"solo"), ContentDB)
	assert_eq(hero.level, 1)
	assert_eq(hero.mode, &"solo")


func test_multiplayer_starts_at_level_10_with_levelled_stats() -> void:
	for element in [&"earth", &"water", &"fire", &"air"]:
		var solo := CharacterData.restore(1, _data(element, &"solo"), ContentDB)
		var mp := CharacterData.restore(2, _data(element, &"multiplayer"), ContentDB)
		assert_eq(mp.level, 10, "%s: level 10" % element)
		assert_eq(mp.mode, &"multiplayer", "the mode is saved")
		assert_eq(mp.xp, 0.0)
		# The same as a solo hero levelled 1 -> 10 the ordinary way, less Mastery.
		var levelled := CharacterData.restore(3, _data(element, &"solo"), ContentDB)
		var ap_before := levelled.ap.duplicate()
		for i in 9:
			Leveling.level_up(levelled, ContentDB.rules)
		for id in Stat.Id.values():
			if Mastery.STATS.values().has(id):
				continue
			assert_almost_eq(mp.stats.get_stat(id), levelled.stats.get_stat(id), 0.01,
					"%s: %s as if levelled" % [element, Stat.Id.keys()[id]])
		var gained := 0.0
		for id in Stat.Id.values():
			if not Mastery.STATS.values().has(id):
				gained += mp.stats.get_stat(id) - solo.stats.get_stat(id)
		assert_gt(gained, 20.0, "%s: well above a level-1 hero (+%d stat points)" % [element, gained])
		assert_eq(mp.hp, mp.stats.hp, "full health")
		for tree in Mastery.TREES:
			assert_eq(Mastery.permanent(mp, tree), Mastery.permanent(solo, tree), "%s: %s Mastery of a fresh hero" % [element, tree])
		assert_eq(mp.ap, solo.ap, "%s: no AP" % element)
		assert_ne(levelled.ap, ap_before, "(levelling the ordinary way does give AP)")
		assert_eq(mp.bag.to_array(), solo.bag.to_array(), "%s: no extra items" % element)
		assert_eq(mp.equipment().size(), solo.equipment().size())


func test_element_screen_picks_the_mode() -> void:
	var screen := ElementScreen.new("Ash")
	add_child_autofree(screen)
	assert_eq(screen.mode, &"solo", "Solo by default")
	screen.mode_buttons[&"multiplayer"].button_pressed = true
	assert_eq(screen.mode, &"multiplayer")
	screen.mode_buttons[&"solo"].button_pressed = true
	assert_eq(screen.mode, &"solo")
