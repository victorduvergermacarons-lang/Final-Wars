class_name PadNavigation
extends Node
## Menus with a controller (2026-11-28). While a controller is in use and a menu
## is open (the menu book, the shop, a conversation, the Escape menu, a loot roll,
## a trade or a request), its buttons and item slots take focus: the D-pad or left
## stick moves between them (Godot's ui_up / ui_down / ui_left / ui_right), Cross
## selects (ui_accept: a button presses, an item slot does what a right-click does:
## equip, use, learn, sell in a shop), Circle closes (ui_cancel), L1 / R1 turn the
## book's pages or the Escape menu's tabs. The focused item's tooltip shows beside it.
## Every control keeps FOCUS_NONE otherwise, so the keyboard (Space) never presses a
## button by accident.

## The right stick scrolls long texts: pixels a second at full tilt.
const STICK_SCROLL_SPEED := 900.0

var hud: Hud
## True while menus have the controller (PlayerInput leaves it alone).
var active := false
## Controls given focus while active: control -> its own focus mode.
var _given := {}
var _tip: PanelContainer
var _tip_for: Control


func _init(p_hud: Hud) -> void:
	hud = p_hud
	name = "PadNavigation"


func _ready() -> void:
	_tip = PanelContainer.new()
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	_tip.z_index = 100
	hud.add_child(_tip)


## The menus open now (roots whose buttons can take focus), front-most last.
func open_roots() -> Array[Control]:
	var out: Array[Control] = []
	for w in [hud.book, hud.vendor_window, hud.dialogue, hud.roll_window, hud.request_window,
			hud.trade_window, hud.quest_prompt, hud.act_end, hud.game_menu]:
		if w != null and w is Control and (w as Control).is_visible_in_tree():
			out.append(w)
	return out


func _process(delta: float) -> void:
	update()
	# The right stick scrolls the Escape menu's text tabs (Log, Controls) (PT-12).
	if active and hud.game_menu.visible:
		var text := hud.game_menu.shown_text()
		if text != null:
			stick_scroll(text, delta)


## Scrolls a text with the right stick (PT-12, 2026-12-09); true if it moved.
static func stick_scroll(text: RichTextLabel, delta: float) -> bool:
	var y := InputDevice.right_stick().y
	if y == 0.0:
		return false
	return scroll_text(text, y * STICK_SCROLL_SPEED * delta)


## Scrolls a text by `pixels` (down if positive); true if it moved.
static func scroll_text(text: RichTextLabel, pixels: float) -> bool:
	var bar := text.get_v_scroll_bar()
	var before := bar.value
	bar.value = clampf(bar.value + pixels, bar.min_value, maxf(bar.max_value - bar.page, bar.min_value))
	return bar.value != before


func update() -> void:
	var roots := open_roots() if InputDevice.using_pad() else ([] as Array[Control])
	var was := active
	active = not roots.is_empty()
	hud.client.pad_menu = active
	if not active:
		if was:
			_release()
		return
	var focusable: Array[Control] = []
	for r in roots:
		_collect(r, focusable)
	for c in focusable:
		if not _given.has(c):
			_given[c] = c.focus_mode
			c.focus_mode = Control.FOCUS_ALL
	for c in _given.keys():
		if not is_instance_valid(c) or not c.is_visible_in_tree():
			if is_instance_valid(c):
				c.focus_mode = _given[c]
			_given.erase(c)
	var owner := hud.get_viewport().gui_get_focus_owner()
	if (owner == null or not _given.has(owner)) and not focusable.is_empty():
		_first_of(roots.back(), focusable).grab_focus()
		owner = hud.get_viewport().gui_get_focus_owner()
	_show_tip(owner)


## The first focusable control in the front-most menu (else any).
func _first_of(root: Control, focusable: Array[Control]) -> Control:
	for c in focusable:
		if root.is_ancestor_of(c):
			return c
	return focusable[0]


static func _collect(node: Node, out: Array[Control]) -> void:
	for child in node.get_children():
		if not (child is Control) or not (child as Control).visible:
			continue
		if (child is BaseButton and not (child as BaseButton).disabled) or child is ItemSlotView or child is Range:
			out.append(child)
		_collect(child, out)


func _release() -> void:
	var owner := hud.get_viewport().gui_get_focus_owner()
	if owner != null and _given.has(owner):
		owner.release_focus()
	for c in _given:
		if is_instance_valid(c):
			c.focus_mode = _given[c]
	_given.clear()
	_tip.visible = false
	_tip_for = null


## L1 / R1 in a menu: the book's previous / next page, or the Escape menu's tabs;
## Circle closes. True if the event was used.
func handle(event: InputEvent) -> bool:
	if not active or not (event is InputEventJoypadButton) or not event.pressed:
		return false
	var dir := 0
	if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
		dir = -1
	elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		dir = 1
	elif event.button_index == JOY_BUTTON_B:
		hud.escape_pressed()
		return true
	if dir == 0:
		return false
	if hud.game_menu.visible:
		hud.game_menu.turn_tab(dir)
	elif hud.book.visible:
		hud.turn_page(dir)
	return true


func _show_tip(owner: Control) -> void:
	if owner == _tip_for:
		if owner != null:
			_place_tip(owner)
		return
	_tip_for = owner
	for c in _tip.get_children():
		c.queue_free()
	var tip: Object = owner._make_custom_tooltip("") if owner != null and owner.has_method("_make_custom_tooltip") else null
	if not (tip is Control):
		_tip.visible = false
		return
	_tip.add_child(tip)
	_tip.visible = true
	_tip.reset_size()
	_place_tip(owner)


func _place_tip(owner: Control) -> void:
	var r := owner.get_global_rect()
	var screen := hud.get_viewport().get_visible_rect().size
	var at := Vector2(r.end.x + 8.0, r.position.y)
	if at.x + _tip.size.x > screen.x:
		at.x = r.position.x - _tip.size.x - 8.0
	_tip.position = at.clamp(Vector2.ZERO, (screen - _tip.size).max(Vector2.ZERO))
