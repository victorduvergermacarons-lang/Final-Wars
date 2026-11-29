class_name UltimateSlot
extends Control
## The current stance's ultimate, above the ability wheel (2026-11-29, user): its icon,
## a cooldown sweep with the seconds left, a gold ring filling while the stance button
## is held toward it, the button and its name under it.

const SIZE := Vector2(56, 56)
const GOLD := Color(1.0, 0.82, 0.25)

var hud: Hud
var _font: Font


func _init(p_hud: Hud) -> void:
	hud = p_hud
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	queue_redraw()


## The ultimate shown now, or null (no element stances).
func ultimate() -> AbilityDef:
	var hero: Hero = hud.session.local_hero() if hud.session != null else null
	return ElementKits.ultimate(hero, hud.client.kit_mode) if hero != null else null


func _draw() -> void:
	var ult := ultimate()
	if ult == null:
		return
	var hero: Hero = hud.session.local_hero()
	var now: float = hud.session.now()
	var rect := Rect2(Vector2.ZERO, SIZE)
	draw_rect(rect, Color(0.18, 0.14, 0.08, 0.85))
	draw_rect(rect, GOLD, false, 2.0)
	var icon := Icons.of_ability(ult)
	if icon != null:
		Icons.draw_fitted(self, icon, rect.grow(-3.0), Color.WHITE)
	var cd := hero.cooldowns.ability_remaining(ult.cooldown_key(), now)
	if cd > 0.0:
		var frac := hero.cooldowns.ability_fraction(ult.cooldown_key(), now)
		_sweep(rect, frac)
		var t := "%d" % ceili(cd)
		var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_text(t, Vector2((SIZE.x - w) * 0.5, SIZE.y * 0.5 + 6), 16, Color(1, 1, 0.6))
	var held: float = hud.input.stance_progress() if hud.input != null else -1.0
	if held >= 0.0:
		draw_arc(rect.get_center(), SIZE.x * 0.46, -PI / 2.0, -PI / 2.0 + TAU * held, 32, GOLD, 3.0)
	var key := "hold " + InputActions.hint(&"element_power")
	_text(key, Vector2(3, 12), 10, Color(0.95, 0.9, 0.75))
	var n := ult.display_name
	while n.length() > 3 and _font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > 120.0:
		n = n.left(n.length() - 2) + "."
	var nw := _font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_text(n, Vector2((SIZE.x - nw) * 0.5, SIZE.y + 12), 11, GOLD)


func _sweep(rect: Rect2, fraction: float) -> void:
	var c := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.5
	var pts := PackedVector2Array([c])
	for i in 25:
		var ang := -PI * 0.5 + TAU * fraction * i / 24.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * r)
	draw_colored_polygon(pts, Color(0, 0, 0, 0.6))


func _text(t: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string_outline(_font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color.BLACK)
	draw_string(_font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
