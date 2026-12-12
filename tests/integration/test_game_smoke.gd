extends GutTest
## Runs the real solo game scene headless and drives it through the HUD and
## input layers, to catch errors there and check the pieces are wired up.

const SETTINGS := "user://test_settings.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func test_solo_game_runs_with_hud() -> void:
	var game := Game.new()
	game.settings_path = SETTINGS
	add_child(game)
	game.start_solo(CharacterData.new_character("Tester", ContentDB.heroes[&"adventurer"]))
	var session: LocalSession = game.session
	var hero := session.local_hero()
	var input: PlayerInput = game.get_node("PlayerInput")
	var hud: Hud = game.get_node("Hud")

	# Movement intent.
	var start := hero.tile()
	session.send_intent({"type": "step", "to": start + Vector2i.UP})
	await wait_physics_frames(30)
	assert_ne(hero.tile(), start, "hero moved")

	# Heroes start without a weapon: Fire Punch (the scroll in the learning slot)
	# has no slot of its own, so it went to B.
	assert_eq(game.client.action_bar.slots[3], &"F01")
	assert_false(game.client.action_bar.slots.has(&"S01"), "no sword, no Slash")

	# Put Mender's Scroll in the learning slot: Healing Touch joins the bar.
	session.send_intent({"type": "learn", "bag_index": hero.bag.index_of(ContentDB.items[&"menders_scroll"])})
	await wait_physics_frames(6)
	assert_eq(hero.learning_item.id, &"menders_scroll")
	var heal_slot := game.client.action_bar.slots.find(&"W01")
	assert_gt(heal_slot, -1, "Healing Touch on the bar")

	hero.bag.add(ContentDB.items[Hero.WATER_POUCH]) # stance water comes from the pouch
	hero.water = 200
	# Out of its stance, its key enters Water stance 1 and doesn't cast; pressed again
	# it heals, and the hero stays in the stance.
	hero.hp -= 30
	var hp := hero.hp
	input.use_slot(heal_slot)
	await wait_physics_frames(6)
	assert_eq([hero.stance_tree, hero.stance], ["Water", 1])
	assert_lt(hero.hp - hp, 5.0, "entering the stance cast nothing (only regeneration)")
	assert_eq(hero.cooldowns.gcd_remaining(session.now()), 0.0, "entering doesn't start the global cooldown")
	await wait_physics_frames(20) # the rope's first point of water
	input.use_slot(heal_slot)
	await wait_physics_frames(6)
	assert_gt(hero.cooldowns.gcd_remaining(session.now()), 0.0, "the second press casts")
	assert_eq(hero.stance, 1, "still in the stance")
	# Fire has no stances (2026-11-28): Fire Punch's key never enters one (with nobody next
	# to the hero it isn't cast either; test_stances casts it at a wolf).
	TreeRules.master(hero, ContentDB.abilities[&"F01"]) # its scroll left the learning slot
	input.use_slot(0)
	await wait_physics_frames(6)
	assert_ne(hero.stance_tree, "Fire", "no Fire stance")
	session.send_intent({"type": "stance", "tree": "", "stance": 0})
	await wait_physics_frames(4)

	# Equip a new sword from the inventory window (out of combat): Lunge appears on the bar.
	hero.wear(ContentDB.items[&"rusty_shortsword"])
	await wait_physics_frames(6)
	hero.bag.add(ContentDB.items[&"travelers_longsword"])
	Mastery.add_permanent(hero, "Sword", 50) # Lunge unlocks a step in (stance rework)
	hud._toggle(hud.inventory_window)
	hud._toggle(hud._character)
	hud._toggle(hud._spellbook)
	hud._toggle(hud.quest_log)
	await wait_process_frames(2)
	var sword_index := hero.bag.index_of(ContentDB.items[&"travelers_longsword"])
	assert_gt(sword_index, -1)
	var main_hand: ItemSlotView = null
	for v in hud.inventory_window.find_children("*", "ItemSlotView", true, false):
		if v.kind == ItemSlotView.Kind.EQUIP and v.index == EquipSlot.Id.MAIN_HAND:
			main_hand = v
	main_hand._drop_data(Vector2.ZERO, {"item_from": ItemSlotView.Kind.BAG, "index": sword_index})
	await wait_physics_frames(6)
	await wait_process_frames(2)
	assert_eq(hero.equipped_in(EquipSlot.Id.MAIN_HAND).id, &"travelers_longsword")
	assert_eq(game.client.action_bar.slots[0], &"S01", "the first weapon's art took X")
	assert_eq(hero.bag.count_of(ContentDB.items[&"rusty_shortsword"]), 1, "the old sword went to the bag")
	assert_true(game.client.action_bar.has_anywhere(&"S04"))
	assert_true(game.client.action_bar.has_anywhere(&"S01"), "Slash's slot stays (dimmed)")
	var tooltip = main_hand._make_custom_tooltip("")
	assert_not_null(tooltip, "tooltip builds")
	tooltip.free()

	# The layout was saved to the settings file.
	var reloaded := ActionBarModel.new()
	SettingsStore.load_action_bar(reloaded, SETTINGS, "Tester") # each character's own bar
	assert_eq(reloaded.slots, game.client.action_bar.slots)

	# Talking to Hilda opens the dialogue box; walking away closes it.
	hero.move.place(Vector2i(10, 9)) # Hilda stands at (10, 8)
	hero.face(Vector2i.UP)
	input.talk_to_nearest()
	await wait_physics_frames(6)
	await wait_process_frames(1)
	assert_true(hud.dialogue.visible, "dialogue opened")
	assert_eq(hud.dialogue.current_npc().def.id, &"hilda")
	# Buy a potion from Hilda, put it on the action bar and drink it.
	hero.gold = 100
	hud.vendor_window.open(hud.dialogue.current_npc())
	hud.vendor_window.buy_item(&"minor_health_potion")
	await wait_physics_frames(6)
	var potion: ItemDef = ContentDB.items[&"minor_health_potion"]
	assert_eq(hero.bag.count_of(potion), 1, "bought")
	assert_eq(hero.gold, 80)
	var slot: SlotButton = hud.find_children("*", "SlotButton", true, false)[3]
	slot._drop_data(Vector2.ZERO, {"item_from": ItemSlotView.Kind.BAG, "index": hero.bag.index_of(potion)})
	assert_eq(game.client.action_bar.slots[3], &"item:minor_health_potion")
	hero.hp = 10
	input.use_slot(3)
	await wait_physics_frames(6)
	assert_gt(hero.hp, 50.0, "drank it")
	assert_eq(hero.bag.count_of(potion), 0)
	# Dragging it off the bar (dropped anywhere but a slot) clears the slot.
	slot._dragged_entry = game.client.action_bar.slots[3]
	slot.drop_off_bar()
	assert_eq(game.client.action_bar.slots[3], &"", "dragged off the bar")

	hero.move.place(Vector2i(22, 18))
	await wait_process_frames(2)
	assert_false(hud.dialogue.visible, "closed after walking away")
	assert_false(hud.vendor_window.visible, "shop closes with the conversation")

	# Captain Rowan offers a quest ("!"); accept it through the dialogue buttons.
	hero.level = 12 # his quests are level 12 since 2026-12-09 (playtest)
	await wait_process_frames(3)
	assert_eq(game.client.npc_markers.get(&"rowan"), "!", "Rowan has a quest")
	hero.move.place(Vector2i(10, 27))
	hero.face(Vector2i.RIGHT)
	assert_eq((PlayerInput.talk_target(session) as Npc).def.id, &"rowan", "the [E] Talk prompt shows on Rowan")
	input.talk_to_nearest()
	await wait_physics_frames(6)
	await wait_process_frames(1)
	assert_eq(hud.dialogue.current_npc().def.id, &"rowan")
	var offer := _option(hud, "! Wolves at the Gate")
	assert_not_null(offer, "quest offered in the dialogue")
	offer.pressed.emit()
	await wait_process_frames(1)
	_option(hud, "Accept").pressed.emit()
	await wait_physics_frames(6)
	await wait_process_frames(2)
	assert_true(QuestLog.is_active(hero, &"wolves_at_the_gate"))
	assert_string_contains(hud._tracker.text, "Wolves at the Gate", "tracked on screen")
	assert_eq(game.client.npc_markers.get(&"rowan", ""), "", "no more to offer until it's done")
	hero.move.place(Vector2i(22, 18))
	await wait_process_frames(2)

	# Walking off the town's east edge switches the map.
	var old_view := game.get_node("WorldView")
	hero.move.place(Vector2i(31, 9))
	session.send_intent({"type": "step", "to": Vector2i(32, 9)})
	await wait_physics_frames(30)
	assert_eq(session.zone().id, &"greenfields")
	var new_view := game.get_node_or_null("WorldView")
	assert_not_null(new_view)
	assert_ne(new_view, old_view, "the view was rebuilt for the new zone")
	assert_eq(session.actors().filter(func(a): return a is Enemy).size(), 14, "now seeing Greenfields' enemies (10, the boar by the gate + the wolf pack)")

	# Saving writes the hero's progress to the store.
	game.store = CharacterStore.new("user://test_smoke_characters")
	game.save_now()
	assert_eq(game.store.load_character("Tester").equipped["5"], "travelers_longsword")
	game.store.delete("Tester")

	game.free()
	await wait_process_frames(1)


func _option(hud: Hud, text: String) -> Button:
	for b in hud.dialogue.find_children("*", "Button", true, false):
		if b.text == text and not b.is_queued_for_deletion():
			return b
	return null
