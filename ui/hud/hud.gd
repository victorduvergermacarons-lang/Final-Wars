class_name Hud
extends CanvasLayer

## The player clicked "Leave game" (save and return to the main menu).
signal leave_requested
## An act of the story ended for the local hero (Game saves the character then).
signal act_completed(act: int)
## In-game HUD: unit frames, the ability wheel, the menu book, the
## shop sheet, the quest tracker, death panel, mid-screen errors, and the Escape
## menu (message log, controls, keybinds, leave game).

const ERROR_SECONDS := 2.0
## The quest tracker on the right: its width and text size.
const TRACKER_WIDTH := 260.0
const TRACKER_FONT_SIZE := 15
## Space kept between the quest tracker and the ability wheel under it, and the
## highest the tracker goes (below the top of the screen).
const TRACKER_GAP := 12.0
const TRACKER_TOP := 10.0
const REASONS := {
	"debug_disabled": "The host doesn't allow test settings (debug builds only)",
	"out_of_range": "Out of range",
	"no_line_of_sight": "Target not in line of sight",
	"not_enough_mana": "Not enough mana",
	"no_water": "Not enough water",
	"not_enough_water": "Not enough water",
	"pouch_full": "Your Water Pouch is full",
	"no_pouch": "You have no Water Pouch",
	"on_cooldown": "Not ready yet",
	"invalid_target": "Invalid target",
	"in_combat": "You can't do that in combat",
	"blocked": "Can't go there",
	"occupied": "Someone is in the way",
	"unknown_ability": "You can't use that right now",
	"caster_dead": "You are dead",
	"bag_full": "Your bag is full",
	"cannot_equip": "You can't equip that there",
	"too_far": "You're too far away",
	"no_npc": "There's no one to talk to here",
	"no_loot": "That loot is gone",
	"not_enough_gold": "You don't have enough gold",
	"cant_sell": "The trader won't buy that",
	"not_sold_here": "That isn't sold here",
	"not_usable": "You can't use that",
	"no_quest": "You don't have that quest",
	"wrong_npc": "That's not who you need to talk to",
	"quest_active": "You're already on that quest",
	"quest_done": "You've already done that quest",
	"level_too_low": "You need a higher level for that quest",
	"quest_excluded": "You chose the other path",
	"prerequisite": "You need to finish an earlier quest first",
	"quest_not_ready": "That quest isn't finished yet",
	"choose_reward": "Choose a reward first",
	"dungeon_needs_quest": "You need the quest for this place first",
	"dungeon_party_too_small": "You need a party of %d to go in",
	"busy": "One of you is already trading",
	"already_asked": "You've already asked",
	"bound": "That item is bound to you",
	"cant_trade": "That can't be traded",
	"trade_full": "The trade window is full",
	"not_locked": "Both sides must offer first",
	"no_target": "There's nobody to ask",
	"no_duel_here": "No duels in dungeons",
	"duelling": "One of you is already in a duel",
}

var session
var client: ClientState
var input: PlayerInput
var test_grid: TestAbilityGrid
var settings_path := SettingsStore.DEFAULT_PATH

## Whose action bar this is (the character's name): each character keeps its own.
var hotbar_owner := ""
## The bag item under the mouse, and the item being dragged (ItemSlotView): the
## equipment slots it would go in light up.
var hovered_item: ItemDef
var dragged_item: ItemDef

var _root: Control
## The menu book; open menu windows are on its pages.
var book: BookView
## The menu open in the book (one at a time; each fills both pages), or null.
var _open_menu: Control
var _party: VBoxContainer
var _party_frames := {} # hero id -> UnitFrame
var inventory_window: InventoryWindow
var dialogue: DialogueBox
## Co-op: quests a party member just accepted, offered to you.
var quest_prompt: QuestPrompt
var boss_loot: BossLootSummary
var roll_window: RollWindow
var request_window: RequestWindow
var trade_window: TradeWindow
var player_menu: PopupMenu
var _menu_hero := -1
## "Return to the duel area: 7" while the local duelist is outside the boundary.
var duel_warning: Label
## "End of Act I": the party's records, then back to the Crossing.
var act_end: ActEndScreen
var opening: OpeningScreen
var _act_end_pending := {}
var vendor_window: VendorWindow
var quest_log: QuestLogWindow
var _tracker: RichTextLabel
var _tracker_panel: PanelContainer
var _tracker_fold: Button
var _tracker_dragging := false
## The Escape menu (log, controls, keybinds, leave game).
var game_menu: GameMenu
## Menus with a controller (focus, Cross to select, L1 / R1 to turn pages).
var pad_nav: PadNavigation
var timing_bar: TimingBarView
var _action_bar: AbilityWheel
var _spellbook: SpellbookPanel
var trees_window: AbilityTreeWindow
var console: DebugConsole
var _character: CharacterSheet
var _death: PanelContainer
var _error: Label


func setup(p_session, p_client: ClientState, p_input: PlayerInput, p_settings_path: String = SettingsStore.DEFAULT_PATH,
		p_hotbar_owner: String = "") -> void:
	session = p_session
	client = p_client
	input = p_input
	settings_path = p_settings_path
	hotbar_owner = p_hotbar_owner
	SettingsStore.load_action_bar(client.action_bar, settings_path, hotbar_owner)
	var aim := int(SettingsStore.load_ui("pad_aim", ClientState.PadAim.AUTO_LOCK, settings_path))
	client.pad_aim = aim if aim in ClientState.PadAim.values() else ClientState.PadAim.AUTO_LOCK
	var style := int(SettingsStore.load_ui("aim_style", AimStyles.Style.SKILLSHOT, settings_path))
	client.aim_style = style if style in AimStyles.Style.values() else AimStyles.Style.SKILLSHOT
	client.action_bar.changed.connect(_on_bar_changed)
	session.events_received.connect(_on_events)
	_build()
	if input != null:
		input.player_menu_requested.connect(open_player_menu)


## Where the timing bar's "bottom of the screen" place is: a line across the bottom
## centre (the timing bar sits above it). The ability wheel is in the corner.
func action_bar_rect() -> Rect2:
	var screen: Vector2 = _root.size if _root != null else Vector2(1280, 720)
	return Rect2(screen.x / 2.0, screen.y - 24.0, 0.0, 0.0)


## The ability wheel (bottom right).
func ability_wheel() -> AbilityWheel:
	return _action_bar


## Puts the timing bar under the hero or above the action bar, and saves the choice.
## The controller's aim setting (Gameplay test tab), saved for this player.
func set_pad_aim(mode: int) -> void:
	client.pad_aim = mode
	SettingsStore.save_ui("pad_aim", mode, settings_path)


## The look of your own aim areas (Gameplay test tab), saved for this player.
func set_aim_style(style: int) -> void:
	client.aim_style = style
	SettingsStore.save_ui("aim_style", style, settings_path)


func set_timing_bar_place(place: int) -> void:
	timing_bar.place = place
	SettingsStore.save_ui("timing_bar_place", place, settings_path)


## The fire's quality (FireSim.Quality: Auto, High, Low), and saves the choice.
func set_fire_quality(q: int) -> void:
	FireSim.quality = q as FireSim.Quality
	SettingsStore.save_ui("fire_quality", q, settings_path)


## Fire physics or the old flame sprites (FireEffects.low_graphics), and saves the choice.
## The Testers' test stance on or off (ElementKits.test_stance_on), saved; turned off
## while in it, the hero goes back to their first stance.
func set_test_stance(on: bool) -> void:
	var hero: Hero = session.local_hero()
	if not on and hero != null and ElementKits.is_test_mode(hero, client.kit_mode):
		client.kit_mode = 0
	ElementKits.test_stance_on = on
	SettingsStore.save_ui("test_stance", on, settings_path)


func set_fire_low_graphics(on: bool) -> void:
	FireEffects.low_graphics = on
	SettingsStore.save_ui("fire_low_graphics", on, settings_path)


## The timing bar's mode (TimingBarView.Mode: the bar's length follows the ability,
## or zones slide toward a fixed hit line), and saves the choice.
func set_timing_bar_mode(mode: int) -> void:
	timing_bar.mode = mode
	SettingsStore.save_ui("timing_bar_mode", mode, settings_path)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# The menu book, under the rest of the HUD (frames, action bar and buttons stay
	# usable on top). Menu windows are written on its pages (_update_book).
	book = BookView.new()
	book.visible = false
	book.close_requested.connect(close_menus)
	book.turn_requested.connect(_turn_page)
	_root.add_child(book)

	# Top-left: me, my target, then the rest of the party.
	var top := HBoxContainer.new()
	top.position = Vector2(10, 10)
	top.add_theme_constant_override("separation", 10)
	_root.add_child(top)
	var left := VBoxContainer.new()
	top.add_child(left)
	left.add_child(UnitFrame.new(self, func(): return session.local_hero(), 240, true))
	_party = VBoxContainer.new()
	left.add_child(_party)
	top.add_child(UnitFrame.new(self, func(): return session.get_actor(client.target_id), 220))

	# Bottom-right: the ability wheel (four slots laid out like a pad's face buttons:
	# attack left, special top, cast bottom, mobility right).
	_action_bar = AbilityWheel.new(self)
	_action_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_action_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_action_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_action_bar.position = -_action_bar.custom_minimum_size - Vector2(16, 16)
	_root.add_child(_action_bar)
	# The Testers' test stance (2026-11-30): every built ability of the element in rows,
	# shown while that stance is on.
	test_grid = TestAbilityGrid.new(self)
	_root.add_child(test_grid)

	# The local hero's timing bar (right-click on its zones), under the hero or
	# above the action bar.
	timing_bar = TimingBarView.new(self)
	FireEffects.low_graphics = bool(SettingsStore.load_ui("fire_low_graphics", false, settings_path))
	ElementKits.test_stance_on = bool(SettingsStore.load_ui("test_stance", false, settings_path))
	var fq := int(SettingsStore.load_ui("fire_quality", FireSim.Quality.AUTO, settings_path))
	FireSim.quality = (fq if fq in FireSim.Quality.values() else FireSim.Quality.AUTO) as FireSim.Quality
	var saved_place := int(SettingsStore.load_ui("timing_bar_place", TimingBarView.Place.BELOW_HERO, settings_path))
	timing_bar.place = saved_place if saved_place in TimingBarView.Place.values() else TimingBarView.Place.BELOW_HERO
	var saved_mode := int(SettingsStore.load_ui("timing_bar_mode", TimingBarView.Mode.LENGTH, settings_path))
	timing_bar.mode = saved_mode if saved_mode in TimingBarView.Mode.values() else TimingBarView.Mode.LENGTH
	_root.add_child(timing_bar)

	# Menus fill the book's two pages, one at a time (see _update_book).
	_character = CharacterSheet.new(self)
	_character.visible = false
	inventory_window = InventoryWindow.new(self)
	inventory_window.visible = false
	vendor_window = VendorWindow.new(self)
	_spellbook = SpellbookPanel.new(self)
	_spellbook.visible = false
	quest_log = QuestLogWindow.new(self)
	quest_log.visible = false
	for w in [_character, inventory_window, _spellbook, quest_log]:
		book.spread.add_child(w)
	# The shop is a sheet of its own, above the book, so it stays open beside
	# your inventory.
	_root.add_child(vendor_window)

	# Debug console (`), top centre.
	console = DebugConsole.new(self)
	console.visible = false
	console.set_anchors_preset(Control.PRESET_CENTER_TOP)
	console.grow_horizontal = Control.GROW_DIRECTION_BOTH
	console.position.y += 80
	_root.add_child(console)

	# Ability trees: a big window across both pages.
	trees_window = AbilityTreeWindow.new(self)
	trees_window.visible = false
	book.spread.add_child(trees_window)

	# Quest tracker on the right edge: a paper note in ink (QuestText's colours are
	# for paper) with a button that folds it down to its heading.
	_tracker_panel = PanelContainer.new()
	_tracker_panel.theme = UiPalette.paper_theme()
	var tracker_bg := UiPalette.paper_panel(8)
	tracker_bg.bg_color = Color(UiPalette.PAPER, 0.92)
	_tracker_panel.add_theme_stylebox_override("panel", tracker_bg)
	_tracker_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_tracker_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tracker_panel.position.x -= 10
	_root.add_child(_tracker_panel)
	_root.move_child(_tracker_panel, 0) # behind every window
	var tracker_box := VBoxContainer.new()
	_tracker_panel.add_child(tracker_box)
	# The heading is its handle: drag it to move the tracker anywhere.
	var tracker_head := HBoxContainer.new()
	tracker_head.mouse_filter = Control.MOUSE_FILTER_STOP
	tracker_head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	tracker_head.tooltip_text = "Drag to move the quest list"
	tracker_head.gui_input.connect(_on_tracker_drag)
	tracker_box.add_child(tracker_head)
	var tracker_title := Label.new()
	tracker_title.text = "Quests"
	tracker_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tracker_title.add_theme_font_size_override("font_size", 16)
	tracker_title.add_theme_color_override("font_color", UiPalette.LEATHER_DARK)
	tracker_head.add_child(tracker_title)
	_tracker_fold = _small_button("–", func(): _fold_tracker(_tracker.visible))
	_tracker_fold.tooltip_text = "Fold or unfold the quest list"
	_tracker_fold.add_theme_font_size_override("font_size", 14)
	tracker_head.add_child(_tracker_fold)
	_tracker = RichTextLabel.new()
	_tracker.bbcode_enabled = true
	_tracker.fit_content = true
	_tracker.scroll_active = false
	_tracker.custom_minimum_size = Vector2(TRACKER_WIDTH, 0)
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for font in ["normal_font_size", "bold_font_size"]:
		_tracker.add_theme_font_size_override(font, TRACKER_FONT_SIZE)
	tracker_box.add_child(_tracker)

	# Death panel and mid-screen error.
	_death = PanelContainer.new()
	_death.set_anchors_preset(Control.PRESET_CENTER)
	var death_box := VBoxContainer.new()
	_death.add_child(death_box)
	var dead_label := Label.new()
	dead_label.text = "You have died."
	dead_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_box.add_child(dead_label)
	death_box.add_child(_small_button("Release to graveyard (%s)" % InputActions.hint(&"interact"), func(): session.send_intent({"type": "release"})))
	var wait_label := Label.new()
	wait_label.text = "…or wait for an ally to resurrect you."
	death_box.add_child(wait_label)
	_death.visible = false
	_root.add_child(_death)
	dialogue = DialogueBox.new(self)
	dialogue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialogue.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialogue.position.y -= 130
	_root.add_child(dialogue)
	dialogue.opened.connect(_on_dialogue_opened)
	dialogue.closed.connect(func(): vendor_window.close())
	quest_prompt = QuestPrompt.new(self)
	quest_prompt.set_anchors_preset(Control.PRESET_CENTER_TOP)
	quest_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	quest_prompt.position.y += 70
	_root.add_child(quest_prompt)
	boss_loot = BossLootSummary.new(self)
	boss_loot.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_loot.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boss_loot.position.y += 150
	_root.add_child(boss_loot)
	roll_window = RollWindow.new(self)
	roll_window.set_anchors_preset(Control.PRESET_CENTER)
	roll_window.grow_horizontal = Control.GROW_DIRECTION_BOTH
	roll_window.grow_vertical = Control.GROW_DIRECTION_BOTH
	roll_window.position.y += 60 # below the boss loot summary
	_root.add_child(roll_window)
	trade_window = TradeWindow.new(self)
	trade_window.set_anchors_preset(Control.PRESET_CENTER)
	trade_window.grow_horizontal = Control.GROW_DIRECTION_BOTH
	trade_window.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(trade_window)
	request_window = RequestWindow.new(self)
	request_window.set_anchors_preset(Control.PRESET_CENTER)
	request_window.grow_horizontal = Control.GROW_DIRECTION_BOTH
	request_window.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(request_window)
	player_menu = PopupMenu.new()
	player_menu.add_item("Trade", 0)
	player_menu.add_item("Duel", 1)
	player_menu.id_pressed.connect(_on_player_menu)
	_root.add_child(player_menu)
	duel_warning = Label.new()
	duel_warning.set_anchors_preset(Control.PRESET_CENTER_TOP)
	duel_warning.position.y = 180
	duel_warning.grow_horizontal = Control.GROW_DIRECTION_BOTH
	duel_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duel_warning.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	duel_warning.add_theme_color_override("font_outline_color", Color.BLACK)
	duel_warning.add_theme_constant_override("outline_size", 5)
	duel_warning.add_theme_font_size_override("font_size", 24)
	duel_warning.visible = false
	_root.add_child(duel_warning)
	_error = Label.new()
	_error.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_error.position.y = 140
	_error.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.add_theme_color_override("font_color", Color(1, 0.3, 0.25))
	_error.add_theme_color_override("font_outline_color", Color.BLACK)
	_error.add_theme_constant_override("outline_size", 5)
	_error.add_theme_font_size_override("font_size", 20)
	_error.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_error)

	# The shop sheet over everything else, then the Escape menu (messages, controls,
	# keybinds, leave game) in the middle of the screen over it all.
	_root.move_child(vendor_window, -1)
	game_menu = GameMenu.new(self)
	game_menu.set_anchors_preset(Control.PRESET_CENTER)
	game_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	game_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(game_menu)
	act_end = ActEndScreen.new(self)
	_root.add_child(act_end)
	opening = OpeningScreen.new(self)
	_root.add_child(opening)
	pad_nav = PadNavigation.new(self)
	add_child(pad_nav)


static func _is_bending(a: AbilityDef) -> bool:
	return a != null and WorldSim.BENDING_TREES.has(a.tree)


func _process(_delta: float) -> void:
	if not _act_end_pending.is_empty() and not dialogue.visible:
		close_menus()
		act_end.open(_act_end_pending)
		_act_end_pending = {}
	_update_book()
	_update_duel_warning()
	var hero: Hero = session.local_hero()
	if hero == null:
		return
	# Every learned ability sits on the bar (as before the stance rework; since
	# 2026-11-28): pressing one of another stance enters that stance first.
	var ids: Array[StringName] = []
	for a in hero.available_abilities():
		if not a.passive:
			ids.append(a.id)
	client.action_bar.auto_place(ids, wheel_slot_of)
	_death.visible = not hero.alive
	_sync_party(hero)
	_update_quest_markers(hero)
	var tracker_text := QuestText.tracker_bbcode(hero, ContentDB.quests)
	if tracker_text != _tracker.text:
		_tracker.text = tracker_text
		_shrink_tracker.call_deferred()
	_tracker_panel.visible = _tracker.text != "" and not _tracker_covered()
	book.clear_left = _shop_edge()
	if _tracker_panel.visible:
		_keep_tracker_above_wheel()
	var age := Time.get_ticks_msec() / 1000.0 - client.error_at
	_error.text = client.error_text if age < ERROR_SECONDS else ""
	_error.modulate.a = clampf((ERROR_SECONDS - age) / 0.5, 0.0, 1.0)


## Where an ability first goes on the wheel: weapon arts on X (the weapon in hand),
## else its sheet Wheel Slot (Y ranged, A dash / defense), else -1 (B, then any).
static func wheel_slot_of(id: StringName) -> int:
	var a: AbilityDef = ContentDB.abilities.get(id)
	if a == null:
		return -1
	if a.needs_weapon():
		return 0
	return a.wheel_slot


func _sync_party(me: Hero) -> void:
	var present := {}
	for a in session.actors():
		if a is Hero and a.id != me.id:
			present[a.id] = true
			if not _party_frames.has(a.id):
				var id: int = a.id
				var frame := UnitFrame.new(self, func(): return session.get_actor(id), 200)
				_party_frames[id] = frame
				_party.add_child(frame)
	for id in _party_frames.keys():
		if not present.has(id):
			_party_frames[id].queue_free()
			_party_frames.erase(id)


## A controller in a menu: L1 / R1 turn pages or tabs, Circle closes (before the
## focused control or the game sees them).
func _input(event: InputEvent) -> void:
	if pad_nav != null and pad_nav.handle(event):
		get_viewport().set_input_as_handled()


## Circle with a controller in a menu: what Esc does (close the menu, the shop,
## the conversation, the Escape menu).
func escape_pressed() -> void:
	if not _escape():
		client.target_id = -1


## The previous (-1) or next (+1) menu of the book (its arrows; L1 / R1).
func turn_page(direction: int) -> void:
	_turn_page(direction)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"target_clear") and _escape():
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_console"):
		if console.visible:
			console.close()
		else:
			console.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_spellbook"):
		_toggle(_spellbook)
	elif event.is_action_pressed(&"toggle_trees"):
		_toggle(trees_window)
	elif event.is_action_pressed(&"toggle_character"):
		_toggle(_character)
	elif event.is_action_pressed(&"toggle_inventory"):
		_toggle(inventory_window)
	elif event.is_action_pressed(&"toggle_quest_log"):
		_toggle(quest_log)


## Esc, WoW-style: the Escape menu closes if open; otherwise open windows close
## (menu book, shop, conversation); otherwise, with nothing targeted, the menu
## opens. Returns false to leave Esc to PlayerInput (cancel aiming, clear target).
func _escape() -> bool:
	if game_menu.visible:
		game_menu.visible = false
		return true
	if input != null and input.is_aiming() and not input.is_aiming_bar():
		return false
	# Then your own cast (walking doesn't cancel one any more).
	var hero: Hero = session.local_hero()
	if hero != null and not hero.casting.is_empty():
		session.send_intent({"type": "cancel_cast"})
		return true
	var closed := false
	if book.visible:
		close_menus()
		closed = true
	for w in [vendor_window, dialogue]:
		if w.visible:
			w.close()
			closed = true
	if closed:
		return true
	if client.target_id != -1:
		return false
	game_menu.visible = true
	return true


## The NPC who comes in when a boss encounter ends (its BossEncounterDef).
func _victory_npc_id(_e: Dictionary) -> StringName:
	var zone: ZoneDef = session.zone()
	if zone != null and zone.encounter != null and zone.encounter.victory_npc != null:
		return zone.encounter.victory_npc.id
	return &""


## Dragging the quest tracker by its heading; it stays on screen.
func _on_tracker_drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_tracker_dragging = event.pressed
		if event.pressed and _tracker_panel.anchor_left != 0.0:
			# From its place on the right edge to a free position (same spot).
			var at := _tracker_panel.position
			_tracker_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
			_tracker_panel.position = at
		_tracker_panel.accept_event()
	elif event is InputEventMouseMotion and _tracker_dragging:
		var screen := _root.size
		_tracker_panel.position = (_tracker_panel.position + event.relative).clamp(
				Vector2.ZERO, screen - _tracker_panel.size).round()


## Folds the quest tracker down to its heading, or unfolds it.
func _fold_tracker(fold: bool) -> void:
	_tracker.visible = not fold
	_tracker_fold.text = "+" if fold else "–"
	_shrink_tracker()


## Fits the tracker's frame to what it shows. Before it is moved it is anchored to
## the right edge with no size of its own, so it always fits; once dragged it has a
## fixed size, and a Control never shrinks by itself, so folding (or a shorter
## quest list) left the full-size frame behind. Keeps where the player put it:
## a moved tracker keeps its top-left corner; one still on the right edge keeps
## its right edge and vertical centre.
func _shrink_tracker() -> void:
	var at := _tracker_panel.position
	var old_size := _tracker_panel.size
	_tracker_panel.reset_size()
	if _tracker_panel.anchor_left != 0.0: # still on the right edge
		at += Vector2(old_size.x - _tracker_panel.size.x, (old_size.y - _tracker_panel.size.y) / 2.0)
	_tracker_panel.position = at.clamp(Vector2.ZERO, (_root.size - _tracker_panel.size).max(Vector2.ZERO)).round()


func _toggle(panel: Control) -> void:
	panel.visible = not panel.visible
	Audio.play(&"ui_open" if panel.visible else &"ui_close")


## The windows written in the book.
func _book_windows() -> Array[Control]:
	return [_character, inventory_window, _spellbook, quest_log, trees_window]


## Shows the book while a menu is open. Each menu fills both pages, so one is
## open at a time: opening another closes the one before.
func _update_book() -> void:
	var fresh: Array[Control] = []
	for w in _book_windows():
		if w.visible and w != _open_menu:
			fresh.append(w)
	if not fresh.is_empty():
		_open_menu = fresh.back()
	elif _open_menu != null and not _open_menu.visible:
		_open_menu = null
	for w in _book_windows():
		if w.visible and w != _open_menu:
			_close_menu(w)
	book.visible = _open_menu != null
	# The ability wheel (with its ultimate, passives and notes) hides while the book is
	# open: it covered the bag page's corner (playtest 2026-12-08).
	if _action_bar != null:
		_action_bar.visible = not book.visible
	if book.visible:
		book.page_art = (_open_menu as BookSpread).page_art
		var order := _page_order()
		var at := order.find(_open_menu)
		book.set_turn_labels(_page_name(order[posmod(at - 1, order.size()) if at >= 0 else -1]),
				_page_name(order[posmod(at + 1, order.size()) if at >= 0 else 0]))
		book.fit_pages()


## The menus the book's arrows turn through, in order.
func _page_order() -> Array[Control]:
	return [_character, inventory_window, _spellbook, trees_window, quest_log]


func _page_name(w: Control) -> String:
	return {_character: "Character", inventory_window: "Inventory", _spellbook: "Spellbook",
			trees_window: "Trees", quest_log: "Quests"}.get(w, "")


## The book's arrows: the previous (-1) or next (+1) menu, wrapping around.
func _turn_page(direction: int) -> void:
	var order := _page_order()
	var at := order.find(_open_menu)
	var to: Control = order[posmod(at + direction, order.size())] if at >= 0 \
			else order[0 if direction > 0 else order.size() - 1]
	to.visible = true
	_update_book()


## Closes every menu in the book (its Close button).
func close_menus() -> void:
	for w in _book_windows():
		_close_menu(w)


func _close_menu(w: Control) -> void:
	w.visible = false


func _on_bar_changed() -> void:
	SettingsStore.save_action_bar(client.action_bar, settings_path, hotbar_owner)


func _on_events(events: Array) -> void:
	var me: int = session.local_hero_id
	for e in events:
		if e.type == "debug" and e.get("target", -1) == me:
			console.show_result(e)
			continue
		if e.type == "rejected" and e.get("intent", "") == "debug" and e.get("target", -1) == me:
			console.show_result({"ok": false, "text": "The host doesn't allow debug commands (debug builds only)."})
			continue
		match e.type:
			"timing_result":
				if e.source == me:
					timing_bar.show_result(e.grade, e.at, float(e.get("accuracy", -1.0)))
			"game_speed":
				# The host set it in its own rules; a remote client copies it (the host's
				# own copy is the same object).
				session.rules().game_speed = e.value
				game_menu.show_speed(e.value)
				client.say("Game speed: ×%s." % GameMenu.speed_text(e.value))
			"dungeon_testing":
				session.rules().dungeon_testing = e.on
				game_menu.show_dungeon_testing(e.on)
				client.say("Dungeon testing %s." % ("on: any party size may enter" if e.on else "off"))
			"timing_bars":
				session.rules().timing_bars_enabled = e.on
				game_menu.show_timing_bars(e.on)
				client.say("Timing bars %s." % ("on" if e.on else "off: abilities go off at once"))
			"way_out":
				client.say("The last of them falls. A way out glows open in the Foreman's chamber.")
			"lift":
				if e.target == me:
					client.say("The lift rattles along its shaft.")
			"joined":
				client.say("%s joined the game." % e.name)
			"left":
				client.say("%s left the game." % e.name)
			"world_flag":
				var announce := ContentDB.dialogue.text("quest.%s.world_flag" % e.get("quest", ""))
				if announce != "":
					client.say(announce)
			"enrage":
				var who = session.get_actor(e.get("source", -1))
				var buff: BuffDef = ContentDB.buffs.get(e.get("buff", &""))
				if who != null and buff != null:
					client.say("%s flies into %s!" % [who.display_name, buff.display_name])
			"zone_reset":
				client.say("The shrine glows: every creature returns to its pen and lingering effects fade.")
			"dialogue":
				# Someone else's conversation: the rest of the party sees a bubble.
				var talker: Actor = session.get_actor(e.npc)
				if talker is Npc and e.get("target", -1) != me:
					client.bubble(talker.id, ContentDB.dialogue.text(
							(talker as Npc).def.greeting_line(session.world_flags(), ContentDB.dialogue), "…"))
			"escort_started", "escort_arrived", "escort_failed", "escort_needs_quest":
				_on_escort_event(e)
			"boss_defeated":
				client.say("The Golem crumbles into the rock it came from. Footsteps on the stair: someone is coming down.")
				var npc_def: NpcDef = ContentDB.npcs.get(_victory_npc_id(e))
				if npc_def != null:
					client.bubble(int(e.get("npc", -1)), ContentDB.dialogue.text("npc.%s.greeting" % npc_def.id, "…"))
			"party_wipe":
				client.say("Your party has fallen. Everyone wakes at the entrance…")
		if e.get("target", -2) != me:
			continue
		if e.type == "quest_shared":
			var from: Actor = session.get_actor(e.get("source", -1))
			quest_prompt.offer(StringName(e.quest), from.display_name if from != null else "A party member")
			continue
		if e.type == "examined":
			dialogue.open_line("quest.%s.spot.%d.%d" % [e.quest, e.objective, e.spot],
					"You examine the spot closely.", e.tile)
			continue
		var quest_msg := QuestText.event_message(e, ContentDB.quests)
		if quest_msg != "":
			client.say(quest_msg)
			_quest_line_for(e)
			continue
		match e.type:
			"rejected":
				if e.reason == "dungeon_party_too_small":
					client.error(REASONS[e.reason] % int(e.get("need", 3)))
				elif e.reason != "not_ready" and e.reason != "water_forming": # (said over the hero, PT-19)
					client.error(REASONS.get(e.reason, String(e.reason).capitalize()))
			"pouch_filled":
				if int(e.get("target", -1)) == session.local_hero_id:
					client.say("Water Pouch filled (%d / %d)." % [int(e.water), session.rules().water_pouch_capacity])
			"no_water":
				if int(e.get("target", -1)) == session.local_hero_id:
					client.error("Not enough water: fill your Water Pouch at water with E" if e.get("pouch", false)
							else "Not enough water: you have no Water Pouch")
			"water_return":
				if int(e.get("source", -1)) == session.local_hero_id and e.get("ability", &"") == &"W02":
					var share := float(e.get("share", 0.0))
					timing_bar.show_result("perfect" if share >= 1.0 else ("miss" if share <= 0.0 else "good"),
							float(e.get("t", -1.0)) if share > 0.0 else -1.0, share)
					client.say("%d of %d water came back." % [int(e.points), int(e.sent)])
			"pouch_filling":
				if int(e.get("target", -1)) == session.local_hero_id:
					if e.on:
						client.say("Filling your Water Pouch… (stand still)")
					else:
						client.error({"moved": "You moved: the pouch stopped filling",
								"hit": "You were hit: the pouch stopped filling"}.get(e.get("why", ""), "The pouch stopped filling"))
			"act_complete":
				_act_end_pending = e # opens once the hand-in conversation is over
				client.say("%s is complete." % ActEndScreen.TITLES.get(int(e.act), "Act %d" % int(e.act)))
				act_completed.emit(int(e.act))
			"level_up":
				client.say("You reached level %d!" % e.level)
			"mastered":
				var a: AbilityDef = ContentDB.abilities.get(StringName(e.ability))
				client.say("You mastered %s! It stays usable without its item." % (a.display_name if a else e.ability))
			"death":
				client.say("You died.")
			"release":
				client.say("You return at the graveyard.")
			"resurrect":
				client.say("You have been resurrected.")
			"loot":
				var parts: PackedStringArray = []
				if e.gold > 0:
					parts.append("%d gold" % e.gold)
				for pair in e.items:
					var item: ItemDef = ContentDB.items.get(StringName(str(pair[0])))
					parts.append(_icon_of(item) + (item.display_name if item else str(pair[0])) + (" ×%d" % pair[1] if pair[1] > 1 else ""))
				if not parts.is_empty():
					client.say("You loot " + ", ".join(parts) + ".")
			"looted":
				# The party feed: "<Player> looted <Item> [Rarity]".
				var it: ItemDef = ContentDB.items.get(StringName(str(e.item)))
				if it != null:
					client.say("%s looted %s%s%s [%s]" % [e.name, _icon_of(it), it.display_name,
							" x%d" % e.count if int(e.count) > 1 else "", Rarity.NAMES[it.rarity]])
			"drop":
				var dropped: ItemDef = ContentDB.items.get(StringName(str(e.item)))
				if dropped != null and dropped.rarity >= Rarity.Id.RARE:
					client.say("A %s item dropped for you: %s%s." % [Rarity.NAMES[dropped.rarity], _icon_of(dropped),
							dropped.display_name])
			"boss_loot":
				boss_loot.show_summary(e)
			"request_declined":
				if e.target == me:
					client.say("Your request wasn't answered." if e.get("reason", "") == "timeout"
							else "%s declined." % e.get("name", "They"))
			"trade_open":
				if e.source == me or e.target == me:
					client.say("Trade opened between %s and %s." % [e.a_name, e.b_name])
			"trade_done":
				if e.a == me or e.b == me:
					var mine_gave = e.a_gave if e.a == me else e.b_gave
					var got = e.b_gave if e.a == me else e.a_gave
					client.say("Trade complete. You gave %s and got %s." % [TradeWindow._list(mine_gave),
							TradeWindow._list(got)])
			"trade_cancelled":
				if e.a == me or e.b == me:
					var why := {"declined": "%s declined" % e.get("by", "someone"), "left": "a player left",
							"too_far": "you moved out of range", "in_combat": "combat started",
							"bag_full": "a bag couldn't hold the goods", "dead": "a player died"}
					client.say("Trade cancelled: %s. Everything went back to its owner." % why.get(e.reason, e.reason))
			"duel_start":
				client.say("Duel: %s against %s. It begins in %d…" % [e.a_name, e.b_name,
						roundi(session.rules().party_play.duel_countdown)])
			"duel_fight":
				if e.source == me or e.target == me:
					client.say("Fight!")
			"duel_out":
				if e.target == me:
					client.error("Return to the duel area within %d s or you forfeit" % roundi(e.seconds))
			"duel_end":
				var mine_hero: Actor = session.local_hero()
				if mine_hero != null and mine_hero.move.pos.distance_to(e.flag) <= float(e.radius):
					match e.reason:
						"fled":
							client.say("%s has fled from %s in a duel." % [e.loser_name, e.winner_name])
						"left":
							client.say("%s left; %s wins the duel." % [e.loser_name, e.winner_name])
						_:
							client.say("%s has defeated %s in a duel." % [e.winner_name, e.loser_name])
			"roll_start":
				var rolled: ItemDef = ContentDB.items.get(StringName(str(e.item)))
				if rolled != null:
					client.say("Roll for %s [%s] from %s." % [rolled.display_name, Rarity.NAMES[rolled.rarity], e.boss])
			"roll_result":
				for line in roll_lines(e):
					client.say(line)
				var won: ItemDef = ContentDB.items.get(StringName(str(e.item)))
				if won != null and int(e.winner) >= 0:
					boss_loot.add_line("%s won the roll for [color=%s]%s[/color]" % [e.winner_name,
							Rarity.COLORS[won.rarity].to_html(false), won.display_name])
			"claim_stored":
				var kept: ItemDef = ContentDB.items.get(StringName(str(e.item)))
				client.say("%s is away: %s waits in their claim box." % [e.name, kept.display_name if kept else e.item])
			"claimed":
				var got_item: ItemDef = ContentDB.items.get(StringName(str(e.item)))
				client.say("From your claim box: %s." % (got_item.display_name if got_item else e.item))
			"buy":
				var bought: ItemDef = ContentDB.items.get(StringName(str(e.item)))
				client.say("You buy %s for %d gold." % [bought.display_name if bought else e.item, e.gold])
			"sell":
				var sold: ItemDef = ContentDB.items.get(StringName(str(e.item)))
				client.say("You sell %s%s for %d gold." % [sold.display_name if sold else e.item,
						" ×%d" % e.count if e.count > 1 else "", e.gold])
			"dialogue":
				var npc: Actor = session.get_actor(e.npc)
				if npc is Npc:
					dialogue.open(npc)


func _update_duel_warning() -> void:
	var me: int = session.local_hero_id
	var left := -1.0
	for d in session.duels():
		var out: Dictionary = d.get("out", {})
		if out.has(me):
			left = float(out[me])
	duel_warning.visible = left >= 0.0
	if duel_warning.visible:
		duel_warning.text = "Return to the duel area: %d" % ceili(left)


## Right-click on another player (their unit frame or the hero in the world):
## Trade and Duel.
func open_player_menu(hero_id: int, at: Vector2) -> void:
	_menu_hero = hero_id
	player_menu.position = Vector2i(at)
	player_menu.popup()


func _on_player_menu(id: int) -> void:
	ask(_menu_hero, "trade" if id == 0 else "duel")


## Asks another player to trade or duel.
func ask(hero_id: int, kind: String) -> void:
	session.send_intent({"type": kind + "_request", "target": hero_id})
	var other: Actor = session.get_actor(hero_id)
	if other != null:
		client.say("You ask %s to %s." % [other.display_name, "trade" if kind == "trade" else "duel"])


## An item's icon for a feed line in the Escape menu's Log (rich text), with a space.
static func _icon_of(item: ItemDef) -> String:
	var icon := Icons.of_item(item)
	return Icons.bbcode(icon) + " " if icon != null else ""


## The party feed lines of a settled boss roll: "Mara: Need 87 (+25) = 112" for
## each player, then the winner (or that everyone passed).
static func roll_lines(e: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var item: ItemDef = ContentDB.items.get(StringName(str(e.item)))
	var name := item.display_name if item != null else str(e.item)
	for l in e.lines:
		match l.choice:
			"pass":
				out.append("%s: Pass%s" % [l.name, " (no answer)" if l.timeout else ""])
			_:
				out.append("%s: %s %d (+%d) = %d" % [l.name, String(l.choice).capitalize(), l.roll, l.bonus, l.total])
	if int(e.winner) >= 0:
		out.append("%s wins %s." % [e.winner_name, name])
	else:
		out.append("Everyone passed on %s." % name)
	return out


## What an NPC says when a quest event happens in your conversation with them:
## accepting, handing in, delivering, using an object.
func _quest_line_for(e: Dictionary) -> void:
	var def: QuestDef = ContentDB.quests.get(StringName(str(e.get("quest", ""))))
	var talking := dialogue.current_npc()
	if def == null or not dialogue.visible or talking == null:
		return
	match e.type:
		"quest_accepted":
			QuestDialogue.show_accepted(self, def)
		"quest_completed":
			dialogue.open(talking) # back to the main page with fresh options
		"delivered":
			dialogue.show_line(def.line_id("deliver.%d" % e.objective), "Thank you. I'll take it from here.")
		"quest_progress":
			var o: QuestObjective = def.objectives[e.objective]
			if o.npc != talking.def.id:
				return
			if o.kind == QuestObjective.Kind.INTERACT and ContentDB.dialogue.has(def.line_id("interact.%d" % e.objective)):
				dialogue.show_line(def.line_id("interact.%d" % e.objective), "", Callable(), DialogueLines.HERO)
			elif o.kind == QuestObjective.Kind.TALK and ContentDB.dialogue.has(def.line_id("talk.%d" % e.objective)):
				# What the person says when the quest sends you to them (their own words).
				dialogue.show_line(def.line_id("talk.%d" % e.objective), "")


## Escorts: the escortee speaks up (its line in your conversation, a bubble for
## everyone), and the log says how it went.
func _on_escort_event(e: Dictionary) -> void:
	var def: QuestDef = ContentDB.quests.get(StringName(str(e.get("quest", ""))))
	var npc: Actor = session.get_actor(e.get("source", -1))
	if def == null or npc == null:
		return
	var i := def.escort_objective()
	match e.type:
		"escort_started":
			var said := ContentDB.dialogue.text(def.line_id("escort.%d" % i), "Let's go. Keep close!")
			client.bubble(npc.id, said)
			client.say("%s sets off. Keep it safe!" % npc.display_name)
			if dialogue.visible and dialogue.npc_id == npc.id:
				dialogue.show_line(def.line_id("escort.%d" % i), said, func(): dialogue.add_option("Goodbye", dialogue.close))
		"escort_arrived":
			client.say("%s made it safely." % npc.display_name)
		"escort_failed":
			client.error("%s was lost!" % npc.display_name)
		"escort_needs_quest":
			# Playtest 2026-12-08 (PT-30): say why it stays put (only to the hero who asked).
			if e.get("target", -1) != session.local_hero_id:
				return
			var giver: NpcDef = ContentDB.npcs.get(def.giver)
			var said := "%s won't set off without its escort." % npc.display_name
			client.bubble(npc.id, said)
			client.say("%s Take %s from %s first." % [said, def.title, giver.display_name if giver != null else "its giver"])


## Whether an open window overlaps the quest tracker (then the tracker hides,
## so its text never mixes with a menu's).
func _tracker_covered() -> bool:
	if book.visible:
		return true
	var area := _tracker_panel.get_global_rect()
	for w in [dialogue, vendor_window]:
		if w.visible and w.get_global_rect().intersects(area):
			return true
	return false


## Where the shop sheet ends on the left of the screen, so the book moves right to
## clear it (PT-11); 0 when the shop is closed or was dragged to the right half.
func _shop_edge() -> float:
	if not vendor_window.visible:
		return 0.0
	var r := vendor_window.get_global_rect()
	return r.end.x if r.get_center().x < _root.size.x * 0.5 else 0.0


## The tracker on the right edge sits above the ability wheel (and the test stance's
## grid) when its centred place would run into them (PT-9, 2026-12-09). A tracker the
## player dragged stays where they put it.
func _keep_tracker_above_wheel() -> void:
	if _tracker_panel.anchor_left == 0.0 or _tracker_dragging:
		return
	var area := _tracker_panel.get_global_rect()
	var below := INF
	for w in [_action_bar, test_grid]:
		if w != null and w.is_visible_in_tree():
			var r: Rect2 = w.get_global_rect()
			if r.position.x < area.end.x and r.end.x > area.position.x:
				below = minf(below, r.position.y)
	var screen_h := _root.get_global_rect().size.y
	var y := tracker_top(screen_h, area.size.y, below)
	if absf(y - area.position.y) > 0.5:
		_tracker_panel.global_position.y = y


## Where the tracker's top goes on the right edge: centred on the screen, raised so
## its bottom stays TRACKER_GAP above `below` (the top of the wheel), never above
## TRACKER_TOP.
static func tracker_top(screen_h: float, height: float, below: float) -> float:
	var y := roundf((screen_h - height) / 2.0)
	if below < INF:
		y = minf(y, below - TRACKER_GAP - height)
	return maxf(y, TRACKER_TOP)


## "!" / "?" over quest givers, for the local hero.
func _update_quest_markers(hero: Hero) -> void:
	client.npc_markers.clear()
	for npc in ContentDB.npcs.values():
		var m := QuestLog.npc_marker(hero, ContentDB.quests, npc.id)
		if m != "":
			client.npc_markers[npc.id] = m


## Adds the NPC's extra conversation options (shop, quests…).
func _on_dialogue_opened(npc: Npc) -> void:
	QuestDialogue.add_options(self, npc)
	if not npc.def.sells.is_empty():
		dialogue.add_option("Browse goods", func():
			vendor_window.open(npc)
			inventory_window.visible = true # your bag, to sell from
			dialogue.visible = false) # out of the way (not closed: the shop stays open)


func _small_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b
