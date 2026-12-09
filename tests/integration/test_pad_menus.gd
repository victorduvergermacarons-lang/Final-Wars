extends GutTest
## Menus with a controller (2026-11-28, PadNavigation): an open menu takes the
## controller (focus on its first button or slot, the hero stands still), L1 / R1
## turn the book's pages and the Escape menu's tabs, Cross on a bag item does what a
## right-click does, Circle closes; the title menu has an Exit Game button.

const SETTINGS := "user://test_pad_menus_settings.cfg"

var game: Game
var hud: Hud


func before_each() -> void:
	InputDevice.set_kind(InputDevice.Kind.GAMEPAD)
	game = Game.new()
	game.settings_path = SETTINGS
	add_child(game)
	game.start_solo(CharacterData.new_character("Pad", ContentDB.heroes[&"adventurer"]))
	hud = game.get_node("Hud")
	await wait_process_frames(2)


func after_each() -> void:
	InputDevice.set_kind(InputDevice.Kind.KEYBOARD)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _press(button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	Input.parse_input_event(e)
	var up := e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await wait_process_frames(2)


func test_an_open_menu_takes_the_controller() -> void:
	assert_false(hud.client.pad_menu, "no menu: the controller plays")
	hud._toggle(hud.inventory_window)
	await wait_process_frames(2)
	assert_true(hud.client.pad_menu, "the book has it")
	var owner := hud.get_viewport().gui_get_focus_owner()
	assert_not_null(owner, "something has focus")
	assert_true(hud.book.is_ancestor_of(owner) or hud.inventory_window.is_ancestor_of(owner), "in the menu")
	hud.close_menus()
	await wait_process_frames(2)
	assert_false(hud.client.pad_menu, "closed: back to the game")
	assert_eq(hud.inventory_window.find_children("*", "ItemSlotView", true, false)[0].focus_mode,
			Control.FOCUS_NONE, "slots give their focus back")


func test_l1_and_r1_turn_the_books_pages() -> void:
	hud._toggle(hud.inventory_window)
	await wait_process_frames(2)
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	assert_true(hud._spellbook.visible, "R1: the next page (Spellbook)")
	await _press(JOY_BUTTON_LEFT_SHOULDER)
	assert_true(hud.inventory_window.visible, "L1: back")


func test_l1_and_r1_switch_the_escape_menus_tabs() -> void:
	hud.game_menu.visible = true
	await wait_process_frames(2)
	var tabs: TabContainer = hud.game_menu._tabs
	var at := tabs.current_tab
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq(tabs.current_tab, (at + 1) % tabs.get_tab_count())
	await _press(JOY_BUTTON_LEFT_SHOULDER)
	assert_eq(tabs.current_tab, at)


func test_circle_closes_the_menu() -> void:
	hud._toggle(hud.inventory_window)
	await wait_process_frames(2)
	await _press(JOY_BUTTON_B)
	assert_false(hud.book.visible)


func test_cross_on_a_bag_item_does_what_a_right_click_does() -> void:
	var hero: Hero = game.session.local_hero()
	var helm: ItemDef = ContentDB.items[&"iron_helm"]
	hero.bag.add(helm)
	await wait_process_frames(2)
	hud._toggle(hud.inventory_window)
	await wait_process_frames(2)
	var slot: ItemSlotView = null
	for s in hud.inventory_window.find_children("*", "ItemSlotView", true, false):
		if s.kind == ItemSlotView.Kind.BAG and s.item() == helm:
			slot = s
	assert_not_null(slot)
	slot.grab_focus()
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.pressed = true
	slot._gui_input(accept)
	# The equip lands on the next host tick (20 a second), not within a set number of frames.
	await wait_seconds(0.15)
	assert_eq(hero.equipped_in(EquipSlot.Id.HEAD), helm, "Cross put it on")


func test_the_title_menu_has_an_exit_button() -> void:
	var menu := MainMenu.new()
	menu.store = CharacterStore.new("user://test_pad_menus_chars")
	add_child(menu)
	await wait_process_frames(1)
	var found := menu.find_children("*", "Button", true, false).any(func(b): return b.text == "Exit Game")
	assert_true(found)
	menu.free()


func test_a_controller_works_the_title_menu_and_the_element_screen() -> void:
	# 2026-11-29 (user): the first pad press puts the focus on the menu's first
	# button; Circle on the element screen goes back.
	var menu := MainMenu.new()
	menu.store = CharacterStore.new("user://test_pad_menus_chars")
	add_child(menu)
	await wait_process_frames(2)
	get_viewport().gui_release_focus()
	var down := InputEventJoypadButton.new()
	down.button_index = JOY_BUTTON_DPAD_DOWN
	down.pressed = true
	Input.parse_input_event(down)
	await wait_process_frames(2)
	var owner := get_viewport().gui_get_focus_owner()
	assert_not_null(owner, "a button took the focus")
	assert_true(owner != null and menu.is_ancestor_of(owner), "in the title menu")
	menu._new_name.text = "Padtest"
	menu._on_create()
	await wait_process_frames(2)
	assert_not_null(menu.element_screen, "the element screen is open")
	get_viewport().gui_release_focus()
	Input.parse_input_event(down)
	await wait_process_frames(2)
	owner = get_viewport().gui_get_focus_owner()
	assert_true(owner != null and menu.element_screen.is_ancestor_of(owner), "the element screen has the pad")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	Input.parse_input_event(back)
	await wait_process_frames(3)
	assert_null(menu.element_screen, "Circle: back")
	menu.free()


func test_the_d_pad_moves_between_the_title_menu_s_buttons() -> void:
	var menu := MainMenu.new()
	menu.store = CharacterStore.new("user://test_pad_menus_chars")
	add_child(menu)
	await wait_process_frames(2)
	get_viewport().gui_release_focus()
	var seen := {}
	for i in 6:
		var down := InputEventJoypadButton.new()
		down.button_index = JOY_BUTTON_DPAD_DOWN
		down.pressed = true
		Input.parse_input_event(down)
		await wait_process_frames(2)
		var up := InputEventJoypadButton.new()
		up.button_index = JOY_BUTTON_DPAD_DOWN
		up.pressed = false
		Input.parse_input_event(up)
		await wait_process_frames(2)
		var owner := get_viewport().gui_get_focus_owner()
		if owner != null:
			seen[owner] = true
	assert_gt(seen.size(), 3, "the D-pad walks through several buttons")
	menu.free()


## PT-10 (2026-12-09): moving down Hilda's goods with the stick scrolls the list.
func test_the_shop_scrolls_to_the_focused_item() -> void:
	var hilda: Npc = null
	for n in game.session.zone_sim().npcs():
		if n.def.id == &"hilda":
			hilda = n
	assert_not_null(hilda, "Hilda is in town")
	game.session.local_hero().move.place(hilda.tile() + Vector2i(0, 1))
	hud.vendor_window.open(hilda)
	await wait_process_frames(4)
	assert_true(hud.client.pad_menu, "the shop has the controller")
	var buys := hud.vendor_window._list.find_children("*", "Button", true, false)
	assert_gt(buys.size(), 8, "a long list")
	(buys.back() as Control).grab_focus()
	await wait_process_frames(3)
	assert_gt(hud.vendor_window._scroll.scroll_vertical, 0, "scrolled down to it")
