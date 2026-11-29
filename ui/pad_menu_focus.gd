class_name PadMenuFocus
extends Node
## A controller in the title menus (user, 2026-11-29): added under a menu screen
## (MainMenu, ElementScreen), the first push of the D-pad, a stick or a face button
## puts the focus on its first button (Godot's ui_* actions then move it: D-pad or
## left stick, Cross presses, Circle runs `on_cancel` if set). The screen on top
## wins: a menu under an open element screen leaves the pad to it.

## The screen whose controls take the focus.
var root: Node
## Circle / B: back (the element screen's Back), or nothing.
var on_cancel: Callable = Callable()


func _init(p_root: Node, p_on_cancel: Callable = Callable()) -> void:
	root = p_root
	on_cancel = p_on_cancel


func _ready() -> void:
	InputActions.ensure_registered() # ui_* get their pad events


func _input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	if not _on_top():
		return
	if event is InputEventJoypadMotion and absf(event.axis_value) < 0.5:
		return
	var vp := root.get_viewport()
	if vp == null:
		return
	var owner := vp.gui_get_focus_owner()
	if owner == null or not root.is_ancestor_of(owner):
		var first := first_focusable(root)
		if first != null:
			first.grab_focus()
			vp.set_input_as_handled() # this push only finds the menu
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B \
			and on_cancel.is_valid():
		on_cancel.call()
		vp.set_input_as_handled()


## Whether no other menu screen (a CanvasLayer with a PadMenuFocus) sits above this one.
func _on_top() -> bool:
	if root is CanvasLayer:
		for n in root.get_tree().get_nodes_in_group(&"pad_menu_screens"):
			if n != root and n is CanvasLayer and n.is_inside_tree() and n.layer >= root.layer \
					and n.get_index() > root.get_index() and n.get_parent() == root.get_parent():
				return false
			if n != root and root.is_ancestor_of(n):
				return false # a screen opened inside this one (the element screen)
	return true


func _enter_tree() -> void:
	root.add_to_group(&"pad_menu_screens")


## The first visible control in `node` that can take the focus (a button, a list).
static func first_focusable(node: Node) -> Control:
	for c in node.get_children():
		if c is Control and not (c as Control).is_visible_in_tree():
			continue
		if (c is BaseButton or c is Range) and (c as Control).focus_mode != Control.FOCUS_NONE \
				and not (c is BaseButton and (c as BaseButton).disabled):
			return c
		var inner := first_focusable(c)
		if inner != null:
			return inner
	return null
