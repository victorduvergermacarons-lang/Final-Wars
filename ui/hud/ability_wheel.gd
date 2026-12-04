class_name AbilityWheel
extends Control
## The ability wheel (bottom right, 2026-11-22): the four slots laid out like a
## controller's face buttons, each with its ability, cooldown and button.
##   slot 1 the weapon        = left   (X, left click)
##   slot 2 ranged attacks    = top    (Y, right click)
##   slot 3 dash / defense    = bottom (A, Q)
##   slot 4 the rest          = right  (B, Shift)
## New abilities go to their own slot (Hud.wheel_slot_of, the sheet's Wheel Slot).
## Under it, a reminder of the element button and the timing bar button.

const GAP := 6.0
## Where each slot sits, in slot sizes from the top-left of the wheel.
const PLACES := [Vector2(0, 1), Vector2(1, 0), Vector2(1, 2), Vector2(2, 1)]
const NOTE_HEIGHT := 18.0

var hud: Hud
var slots: Array[SlotButton] = []
## The stance's ultimate, above the wheel (2026-11-29).
var ultimate: UltimateSlot
var passive_row: PassiveRow
## Room above the wheel for it (its square and its name).
## (84 since 2026-12-04: room for the top square's hold bar under the ultimate's name.)
const ULT_ROW := 84.0
var _note: Label
var _shown_revision := -1


func _init(p_hud: Hud) -> void:
	hud = p_hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Each square has its name under it (2026-11-29): rows are that much taller.
	var step := SlotButton.SIZE + Vector2(GAP, GAP + SlotButton.NAME_HEIGHT)
	custom_minimum_size = Vector2(SlotButton.SIZE.x * 3.0 + GAP * 2.0,
			ULT_ROW + step.y * 3.0 - GAP + NOTE_HEIGHT + PassiveRow.HEIGHT)
	size = custom_minimum_size
	for i in ActionBarModel.SLOT_COUNT:
		var b := SlotButton.new(i, hud)
		b.position = PLACES[i] * step + Vector2(0, ULT_ROW)
		b.size = SlotButton.SIZE
		add_child(b)
		slots.append(b)
	_note = Label.new()
	_note.position = Vector2(0, ULT_ROW + step.y * 3.0 - GAP)
	ultimate = UltimateSlot.new(hud)
	ultimate.position = Vector2((custom_minimum_size.x - UltimateSlot.SIZE.x) * 0.5, 0)
	add_child(ultimate)
	_note.size = Vector2(custom_minimum_size.x, NOTE_HEIGHT)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", 11)
	_note.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85))
	_note.add_theme_color_override("font_outline_color", Color.BLACK)
	_note.add_theme_constant_override("outline_size", 3)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_note)
	# The element's passives under the note (2026-11-30), right-aligned with the wheel.
	passive_row = PassiveRow.new(hud)
	passive_row.size = Vector2(260, PassiveRow.HEIGHT)
	passive_row.position = Vector2(custom_minimum_size.x - 260.0, ULT_ROW + step.y * 3.0 - GAP + NOTE_HEIGHT)
	add_child(passive_row)


func _process(_delta: float) -> void:
	# The test stance (2026-11-30): its grid replaces the squares (TestAbilityGrid).
	var hero: Hero = hud.session.local_hero() if hud.session != null else null
	var test := hero != null and ElementKits.is_test_mode(hero, hud.client.kit_mode)
	for s in slots:
		s.visible = not test
	ultimate.visible = not test
	var text := note_text()
	if text != _note.text:
		_note.text = text


## The line under the wheel (2026-11-28): the stance and what the stance button
## does (tap: switch, hold: the ultimate, with how far the hold has come).
func note_text() -> String:
	var mode: String = hud.input.mode_name() if hud.input != null else ""
	var hero: Hero = hud.session.local_hero()
	if hero == null or mode == "":
		return ""
	var ult := ElementKits.ultimate(hero, hud.client.kit_mode)
	var key := InputActions.hint(&"element_power")
	var held: float = hud.input.stance_progress() if hud.input != null else -1.0
	if held >= 0.0 and ult != null:
		return "%s: %d%%" % [ult.display_name, int(held * 100.0)]
	# The ultimate has its own slot above the wheel (2026-11-29): only the stance here.
	var text := "%s stance  %s: switch" % [mode, key]
	# The element's flight, held (2026-11-30: Fire's Jet Propulsion on L3 / Shift).
	if ElementKits.flight(hero) != null:
		text += "  %s: %s" % [InputActions.hint(&"flight"), ElementKits.flight(hero).display_name]
	return text
