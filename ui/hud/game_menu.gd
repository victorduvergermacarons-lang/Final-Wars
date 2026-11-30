class_name GameMenu
extends PanelContainer
## The Escape menu: Resume, Keybinds, Leave game, and five tabs: the message log
## (everything that has happened this session), the controls (every how-to that
## used to sit on screen and in the menus), how keybinding works, the volumes
## (Sound), and test settings (game speed). Plain boxes
## for now (Godot's default look), not the menu book.

const CONTROLS := """[b]Moving and fighting[/b]
WASD or the arrow keys: move (two keys walk along the grid) · the mouse: face that way
E: talk to the person next to you · right-click someone to talk
Click someone, or Tab, to target · Esc: clear the target
1–9, 0: use the action bar · Ctrl+1–6 (or < >): switch action bar page
Bending stances: a stance slot (your element's stances 1–5 start on keys 1–5) enters that
stance; in a stance, keys 1–4 cast its four abilities (the panel above the bar), 5–0 keep
their slots (another stance there switches to it), and Shift leaves the stance
Aimed abilities go where the mouse points
Hold an aimed ability's key to aim, release to cast (or press it again) · Esc or right-click: cancel
Timing bar: right-click, Space or the ability's key again on a green zone for full power, on a yellow zone for
a sure critical strike; on a blue zone press and hold until it ends. Walking while
casting slows you down; Esc cancels the cast, and another ability's key switches to
that one
R: release to the graveyard when dead · mouse wheel: zoom

[b]Menus[/b] (the menu book)
P Spellbook · T Ability trees · C Character · B Inventory · L Quests
Drag the book's top edge to move it.

[b]Spellbook and trees[/b]
Drag an ability onto the action bar.

[b]Character[/b]
Permanent Mastery unlocks a tree's abilities, each at its own level; Mastery from gear only adds power.

[b]Inventory[/b]
Drag to move or equip · right-click to equip or take off
Shift+click to split a stack · Ctrl+right-click to destroy
Drop a scroll (or your weapon) on the learning slot to learn its ability.

[b]Shop[/b]
Right-click an item in your bag to sell it. Drag the shop by its title to move it.

[b]Escape[/b]
Esc cancels aiming, then closes open menus, then clears your target, then opens
this menu."""

const KEYBINDS := """[b]Keybinds[/b]
Press [b]Keybinds[/b] above, then hover an action bar slot and press the key you want
for it. Esc, or the Keybinds button again, finishes.

Movement, targeting and menu keys are reserved and can't be bound to a slot.
Your keybinds and action bar layout are saved on this computer."""

var hud: Hud
var _log: RichTextLabel
var _shown_lines := -1
var _bind: Button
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
	_bind = _button("Keybinds", func():
		hud.set_bind_mode(not hud.bind_mode)
		visible = false)
	buttons.add_child(_bind)
	buttons.add_child(_button("Leave game", func(): hud.leave_requested.emit()))
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	_log = _text_tab(tabs, "Log")
	_log.scroll_following = true
	_text_tab(tabs, "Controls").text = CONTROLS
	_text_tab(tabs, "Keybinds").text = KEYBINDS
	sound = SettingsWindow.new()
	sound.name = "Sound"
	sound.embedded = true
	sound.settings_path = hud.settings_path
	tabs.add_child(sound)
	tabs.add_child(_speed_tab())
	visible = false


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
	place.add_item("Above the action bar", TimingBarView.Place.ACTION_BAR)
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
	_bind.text = "Done binding" if hud.bind_mode else "Keybinds"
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
