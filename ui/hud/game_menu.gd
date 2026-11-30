class_name GameMenu
extends PanelContainer
## The Escape menu: Resume, Leave game, and four tabs: the message log
## (everything that has happened this session), the controls (keyboard and
## controller, and every how-to), the volumes
## (Sound), and test settings (game speed). Plain boxes
## for now (Godot's default look), not the menu book.

## The Controls tab: one row per control, keyboard and controller (from
## InputActions, so it always matches the game), then how things work.
const CONTROL_ROWS := [
	["Move", "WASD (two keys walk along the grid)", "Left stick (any angle)"],
	["Aim", "The mouse", "Right stick, or auto-lock (Gameplay test tab)"],
	["Square: weapon or stance move (talks near people out of combat)", &"action_slot_1"],
	["Stance move (Y / Triangle)", &"action_slot_2"],
	["Stance move (A / Cross)", &"action_slot_3"],
	["Stance move (B / Circle)", &"action_slot_4"],
	["Switch stance (tap); hold 2 s: the stance's ultimate", &"element_power"],
	["Timing bar (an ultimate's bar)", &"timing_press"],
	["Talk, use, pick up; release when dead", &"interact"],
	["Next target", &"target_next"],
	["Clear target, cancel aim", &"cancel_aim"],
	["Health potion", &"potion_health"],
	["Mana potion", &"potion_mana"],
	["Menu book (inventory)", &"toggle_inventory"],
	["Cancel cast, close menus, this menu", &"target_clear"],
]

const CONTROLS_NOTES := """[b]Your element's stances[/b] (the wheel, bottom right, shows them; R / R1 switches, held 2 s: the ultimate, then Space / R2 in its timing bar)
Fire: Y Fire Dart (hold 1 s: Fire Whip) · A Flame Dash (tap 2 tiles, hold up to 6) · B Punch, Punch, Kick · ultimate Combustion Blast
Blaze: Square Blazing Combo · Y Fire Stream while held · A Jet Propulsion (fly 3 s over rocks, rivers and holes) · B Fire Breath (next attack +50%) · ultimate Lightning Bolt (ricochets)
Water: Y Water Whip · A Water Pulse · B Healing Touch · ultimate Tidal Resurgence (revives allies around you)
Ice: Y Frost Shard · A Ice Slide · B Frost Ring · ultimate Ice Prison (freezes enemies around you)
Earth: Y Stone Fist (hold: Rock Throw; punch your pillar to slide it) · A Stone Skin, tap up to 3 times (hold: taunt) · B hold to raise a pillar in front · ultimate Unbreakable Defense
Quake: Square Stone Fist · Y hold: a seismic wave growing wider and longer (slows) · A Earth Leap · B Sinkhole in front (holds enemies 2 s) · ultimate Seismic Blast (the 9 tiles in front)
Air: Y Air Blast · A Air Step, a long dash that fills a wind dot · B Air Palm; Palm and Blast spend the dots · ultimate Tornado (pulls enemies in, 5 s)
Gale: Square Wind Fists · Y Airflow while held (pushes back) · A Air Scooter on / off (a hit knocks you off) · B Cyclone Spin · ultimate Suffocate (10 s: hold Square to drain an enemy)
Heals on allies: press, choose an ally with the left stick or arrows, press again.
Weapons on Square (first stances): sword Slash (hold: Lunge), bow Quick Shot (hold: Aimed Shot), hammer Smash (hold: Ground Slam).
Held moves show their area in red as it grows; let go early and it goes off at that size.
Attacks go where you aim: no target needed. Dashes go the way you walk.
Mouse wheel: zoom.

[b]Menus with a controller[/b]
D-pad or left stick: move between buttons and items · Cross: select (an item: equip, use, learn, sell in a shop) · Circle: close · L1 / R1: the book's pages or this menu's tabs

[b]Menus[/b] (the menu book)
P Spellbook · T Ability trees · C Character · B Inventory · L Quests
Drag an ability from the Spellbook or the trees onto a slot of the wheel (bottom right).
Drag the book's top edge to move it.

[b]Inventory[/b]
Drag to move or equip · right-click to equip or take off
Shift+click to split a stack · Ctrl+right-click to destroy
Drop a scroll (or your weapon) on the learning slot to learn its ability.

[b]Shop[/b]
Right-click an item in your bag to sell it. Drag the shop by its title to move it."""


## The Controls tab's text.
static func controls_text() -> String:
	var table := "[table=3][cell][b]Action[/b]   [/cell][cell][b]Keyboard / mouse[/b]   [/cell][cell][b]Controller[/b][/cell]"
	for row in CONTROL_ROWS:
		var keys: String
		var pad: String
		if row.size() == 3:
			keys = row[1]
			pad = row[2]
		else:
			keys = InputActions.hint(row[1], InputDevice.Kind.KEYBOARD)
			pad = InputActions.hint(row[1], InputDevice.Kind.GAMEPAD)
		table += "[cell]%s   [/cell][cell]%s   [/cell][cell]%s[/cell]" % [row[0], keys if keys != "" else "—",
				pad if pad != "" else "—"]
	return "[b]Controls[/b] (keyboard and mouse · controller)\n" + table + "[/table]\n\n" + CONTROLS_NOTES

var hud: Hud
var _tabs: TabContainer
var _log: RichTextLabel
var _shown_lines := -1
var _controls: RichTextLabel
var _controls_revision := -1
var _speed_slider: HSlider
var _speed_box: SpinBox
var _dungeon_testing: CheckBox
var _timing_bars: CheckBox
## The Sound tab: a volume slider per audio bus, saved per player.
var sound: SettingsWindow


func _init(p_hud: Hud) -> void:
	hud = p_hud
	custom_minimum_size = Vector2(640, 460)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.1, 0.96)
	bg.border_color = Color(0.35, 0.35, 0.4)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	bg.set_content_margin_all(14)
	add_theme_stylebox_override("panel", bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := Label.new()
	title.text = "Menu"
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	buttons.add_child(_button("Resume (Esc)", func(): visible = false))
	buttons.add_child(_button("Leave game", func(): hud.leave_requested.emit()))
	var tabs := TabContainer.new()
	_tabs = tabs
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	_log = _text_tab(tabs, "Log")
	_log.scroll_following = true
	_controls = _text_tab(tabs, "Controls")
	sound = SettingsWindow.new()
	sound.name = "Sound"
	sound.embedded = true
	sound.settings_path = hud.settings_path
	tabs.add_child(sound)
	tabs.add_child(_speed_tab())
	visible = false


## L1 / R1 with a controller: the previous / next tab, wrapping around.
func turn_tab(direction: int) -> void:
	if _tabs != null and _tabs.get_tab_count() > 0:
		_tabs.current_tab = posmod(_tabs.current_tab + direction, _tabs.get_tab_count())


## "Gameplay test": the game speed (CombatRules.game_speed), as a slider
## and a box for an exact value. Sent to the host, which applies it to everyone.
func _speed_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Gameplay test"
	page.add_theme_constant_override("separation", 10)
	var about := Label.new()
	about.text = "Game speed: the whole game runs at this speed, in and out of combat:\nwalking, steps, cooldowns, wind-ups, casts, projectiles, buffs, regen and respawns,\nfor heroes and enemies alike. ×2 = twice as fast, ×0.1 = ten times slower.\nApplies to everyone in the session (debug builds only)."
	page.add_child(about)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	var label := Label.new()
	label.text = "Game speed ×"
	row.add_child(label)
	_speed_slider = HSlider.new()
	_speed_slider.min_value = CombatRules.GAME_SPEED_MIN
	_speed_slider.max_value = CombatRules.GAME_SPEED_MAX
	_speed_slider.step = 0.05
	_speed_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speed_slider.focus_mode = Control.FOCUS_NONE
	row.add_child(_speed_slider)
	_speed_box = SpinBox.new()
	_speed_box.min_value = CombatRules.GAME_SPEED_MIN
	_speed_box.max_value = CombatRules.GAME_SPEED_MAX
	_speed_box.step = 0.01
	_speed_box.custom_minimum_size.x = 100
	row.add_child(_speed_box)
	page.add_child(_button("Reset to ×1", func(): _set_speed(1.0)))

	# Where the timing bar (right-click on its green / yellow zones) is drawn.
	page.add_child(HSeparator.new())
	var place_row := HBoxContainer.new()
	place_row.add_theme_constant_override("separation", 10)
	page.add_child(place_row)
	var place_label := Label.new()
	place_label.text = "Timing bar"
	place_row.add_child(place_label)
	var place := OptionButton.new()
	place.focus_mode = Control.FOCUS_NONE
	place.add_item("Under your hero", TimingBarView.Place.BELOW_HERO)
	place.add_item("At the bottom of the screen", TimingBarView.Place.ACTION_BAR)
	place.select(place.get_item_index(hud.timing_bar.place))
	place.item_selected.connect(func(i: int): hud.set_timing_bar_place(place.get_item_id(i)))
	place_row.add_child(place)
	# Both modes move at the same speed (the full bar = FULL_SECONDS).
	var mode := OptionButton.new()
	mode.focus_mode = Control.FOCUS_NONE
	mode.add_item("Bar length follows the ability (full bar = %d s)" % int(TimingBarView.FULL_SECONDS), TimingBarView.Mode.LENGTH)
	mode.add_item("Zones slide to a fixed hit line", TimingBarView.Mode.SCROLL)
	mode.select(mode.get_item_index(hud.timing_bar.mode))
	mode.item_selected.connect(func(i: int): hud.set_timing_bar_mode(mode.get_item_id(i)))
	page.add_child(mode)
	# How the controller aims when the right stick is let go.
	var aim_row := HBoxContainer.new()
	aim_row.add_theme_constant_override("separation", 10)
	page.add_child(aim_row)
	var aim_label := Label.new()
	aim_label.text = "Controller aim"
	aim_row.add_child(aim_label)
	var aim := OptionButton.new()
	aim.focus_mode = Control.FOCUS_NONE
	aim.add_item("Auto-lock: the nearest enemy ahead (the right stick overrides)", ClientState.PadAim.AUTO_LOCK)
	aim.add_item("Twin-stick: always the right stick", ClientState.PadAim.TWIN_STICK)
	aim.select(aim.get_item_index(hud.client.pad_aim))
	aim.item_selected.connect(func(i: int): hud.set_pad_aim(aim.get_item_id(i)))
	aim_row.add_child(aim)
	# The timing bar mechanic itself, on or off (off: abilities go off at once).
	_timing_bars = CheckBox.new()
	_timing_bars.focus_mode = Control.FOCUS_NONE
	_timing_bars.text = "Timing bars: play abilities through their timing bar (off: they go off at once)"
	_timing_bars.set_pressed_no_signal(hud.session.rules().timing_bars_enabled)
	_timing_bars.toggled.connect(func(on: bool):
		hud.session.send_intent({"type": "timing_bars", "on": on}))
	page.add_child(_timing_bars)
	# Dungeons: the smallest party allowed in (CombatRules.min_dungeon_party).
	page.add_child(HSeparator.new())
	_dungeon_testing = CheckBox.new()
	_dungeon_testing.focus_mode = Control.FOCUS_NONE
	_dungeon_testing.text = "Dungeon testing: enter dungeons with any party size (the real game needs %d players)" \
			% hud.session.rules().dungeon_min_party
	_dungeon_testing.set_pressed_no_signal(hud.session.rules().dungeon_testing)
	_dungeon_testing.toggled.connect(func(on: bool):
		hud.session.send_intent({"type": "dungeon_testing", "on": on}))
	page.add_child(_dungeon_testing)
	# Fire physics: low graphics keeps the old flame sprites (saved per player).
	var low_fire := CheckBox.new()
	low_fire.focus_mode = Control.FOCUS_NONE
	low_fire.text = "Low graphics fire: flame sprites instead of the fire physics"
	low_fire.set_pressed_no_signal(FireEffects.low_graphics)
	low_fire.toggled.connect(func(on: bool): hud.set_fire_low_graphics(on))
	page.add_child(low_fire)
	# Fire quality: Low halves the fluid's pressure and extension passes and redraws the
	# flames every other frame; Auto picks Low on integrated graphics.
	var fq_row := HBoxContainer.new()
	var fq_label := Label.new()
	fq_label.text = "Fire quality:"
	fq_row.add_child(fq_label)
	var fq := OptionButton.new()
	fq.focus_mode = Control.FOCUS_NONE
	fq.add_item("Auto (now %s)" % ("Low: integrated graphics" if FireSim.integrated_graphics() else "High"), FireSim.Quality.AUTO)
	fq.add_item("High", FireSim.Quality.HIGH)
	fq.add_item("Low (faster: simpler swirl, flames redrawn 30 times a second)", FireSim.Quality.LOW)
	fq.select(fq.get_item_index(FireSim.quality))
	fq.item_selected.connect(func(i: int): hud.set_fire_quality(fq.get_item_id(i)))
	fq_row.add_child(fq)
	page.add_child(fq_row)
	for d in [["Show water rope points (only on your screen)", "debug_rope_points"],
			["Show the water rope's return path", "debug_rope_path"]]:
		var box := CheckBox.new()
		box.focus_mode = Control.FOCUS_NONE
		box.text = d[0]
		var key: String = d[1]
		box.set_pressed_no_signal(WorldView.debug_rope_points if key == "debug_rope_points" else WorldView.debug_rope_path)
		box.toggled.connect(func(on: bool):
			if key == "debug_rope_points":
				WorldView.debug_rope_points = on
			else:
				WorldView.debug_rope_path = on)
		page.add_child(box)
	# Lighting prototype (maps with lighting: goto lighting_test): only on this screen.
	page.add_child(HSeparator.new())
	for d in [["Lighting: day and night, lamps, shadows (maps with lighting; only on your screen)", "lighting"],
			["Normal maps: sprites and tiles that have one catch the light by their shape", "normals"]]:
		var box := CheckBox.new()
		box.focus_mode = Control.FOCUS_NONE
		box.text = d[0]
		var key: String = d[1]
		box.set_pressed_no_signal(WorldLighting.enabled if key == "lighting" else WorldLighting.normal_maps)
		box.toggled.connect(func(on: bool):
			if key == "lighting":
				WorldLighting.set_enabled(on)
			else:
				WorldLighting.set_normal_maps(on))
		page.add_child(box)
	var cost_row := HBoxContainer.new()
	var cost_label := Label.new()
	cost_label.text = "Lighting cost (only on your screen):"
	cost_row.add_child(cost_label)
	var cost_pick := OptionButton.new()
	cost_pick.focus_mode = Control.FOCUS_NONE
	for c in [["Auto (cheapest on integrated graphics)", WorldLighting.Cost.AUTO], ["Full", WorldLighting.Cost.FULL],
			["Saver (lamp shadows only, fire merged)", WorldLighting.Cost.SAVER],
			["Saver, fire as a glow", WorldLighting.Cost.SAVER_GLOW]]:
		cost_pick.add_item(c[0], c[1])
	cost_pick.select(cost_pick.get_item_index(WorldLighting.cost))
	cost_pick.item_selected.connect(func(i: int): hud.set_lighting_cost(cost_pick.get_item_id(i)))
	cost_row.add_child(cost_pick)
	page.add_child(cost_row)
	var hours := HBoxContainer.new()
	var hours_label := Label.new()
	hours_label.text = "Time of day (every player):"
	hours.add_child(hours_label)
	for h in ["dawn", "day", "dusk", "night", "run"]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = h.capitalize() if h != "run" else "Let it run"
		var line := "time %s" % (h if h == "run" else "hold " + h)
		b.pressed.connect(func(): hud.session.send_intent({"type": "debug", "line": line}))
		hours.add_child(b)
	page.add_child(hours)
	show_speed(hud.session.rules().game_speed)
	# Dragging sends only on release, so the host isn't flooded while dragging.
	_speed_slider.value_changed.connect(func(v: float): _speed_box.set_value_no_signal(v))
	_speed_slider.drag_ended.connect(func(changed: bool):
		if changed:
			_set_speed(_speed_slider.value))
	_speed_box.value_changed.connect(_set_speed)
	return page


## Shows the timing bars setting without sending it.
func show_timing_bars(on: bool) -> void:
	if _timing_bars != null:
		_timing_bars.set_pressed_no_signal(on)


## Shows the dungeon testing setting without sending it.
func show_dungeon_testing(on: bool) -> void:
	if _dungeon_testing != null:
		_dungeon_testing.set_pressed_no_signal(on)


## Shows `value` without sending it (the host's answer, or the value on opening).
func show_speed(value: float) -> void:
	_speed_slider.set_value_no_signal(value)
	_speed_box.set_value_no_signal(value)


func _set_speed(value: float) -> void:
	show_speed(value)
	hud.session.send_intent({"type": "game_speed", "value": value})


static func speed_text(value: float) -> String:
	return String.num(value, 2)


func _process(_delta: float) -> void:
	if not visible:
		return
	if _controls_revision != InputDevice.revision:
		_controls_revision = InputDevice.revision
		_controls.text = controls_text()
	var lines: Array[String] = hud.client.history
	if lines.size() != _shown_lines:
		_shown_lines = lines.size()
		_log.text = "\n".join(lines) if not lines.is_empty() else "Nothing has happened yet."


static func _text_tab(tabs: TabContainer, tab_name: String) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.name = tab_name
	t.bbcode_enabled = true
	t.selection_enabled = true
	t.add_theme_constant_override("line_separation", 3)
	tabs.add_child(t)
	return t


static func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b
