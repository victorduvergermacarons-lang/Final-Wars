class_name PassiveRow
extends Control
## The element's passives under the ability wheel (2026-11-30, user request: Fire's
## Scorch and Overheat, one at a time). The one on is gold; a click on another turns it
## on (R3 / G steps through them, PlayerInput.next_passive). Hidden while the hero knows
## none.

const HEIGHT := 22.0
const GAP := 6.0
const GOLD := Color(1.0, 0.82, 0.25)

var hud: Hud
var _font: Font
var _boxes: Array = [] # [{"id", "rect"}] from the last draw


func _init(p_hud: Hud) -> void:
	hud = p_hud
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(0, HEIGHT)


func known() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var hero: Hero = hud.session.local_hero() if hud.session != null else null
	if hero == null:
		return out
	for id in ElementKits.passives(hero.element):
		var a := hero.find_ability(id)
		if a != null:
			out.append(a)
	return out


func _process(_delta: float) -> void:
	var list := known()
	visible = not list.is_empty()
	if visible:
		queue_redraw()


func _draw() -> void:
	_boxes.clear()
	var hero: Hero = hud.session.local_hero()
	var list := known()
	if hero == null or list.is_empty():
		return
	var key := InputActions.hint(&"next_passive")
	var x := 0.0
	var label := "Passive (%s):" % key
	_text(label, Vector2(x, 15), 11, Color(0.8, 0.8, 0.85))
	x += _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + GAP
	for a in list:
		var w := _font.get_string_size(a.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
		var r := Rect2(Vector2(x, 1), Vector2(w, HEIGHT - 2))
		var on := hero.passive == a.id
		draw_rect(r, Color(0.25, 0.18, 0.05, 0.9) if on else Color(0.1, 0.1, 0.12, 0.8))
		draw_rect(r, GOLD if on else Color(0.45, 0.45, 0.5), false, 1.0)
		_text(a.display_name, r.position + Vector2(6, 15), 12, GOLD if on else Color(0.75, 0.75, 0.78))
		_boxes.append({"id": a.id, "rect": r})
		x += w + GAP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for b in _boxes:
			if (b.rect as Rect2).has_point(event.position) and hud.input != null:
				hud.input.next_passive(b.id)
		accept_event()


func _text(t: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string_outline(_font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color.BLACK)
	draw_string(_font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
