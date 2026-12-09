class_name TestAbilityGrid
extends Control
## The Testers' test stance (2026-11-30, user request): every built ability of the
## element in rows of up to ROW squares, each row named by the stance it belongs to
## (its two stances, then "Not on a stance"). Click a square to use it
## (PlayerInput.test_fire: aimed at the nearest enemy). Shown bottom right, in place of
## the wheel's squares, while the test stance is on.

const ROW := 10
const CELL := Vector2(44, 44)
const GAP := 4.0
const NAME_H := 13.0
const LABEL_W := 118.0
const LINE_H := CELL.y + NAME_H + GAP
const MARGIN := Vector2(16, 40) # from the screen's bottom-right corner (the wheel's note under it)

var hud: Hud
var _font: Font
var _rows: Array = [] # [{"label", "abilities"}], wrapped to ROW a line
var _key := ""
var _hover := -1


func _init(p_hud: Hud) -> void:
	hud = p_hud
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = " " # tooltips come from _get_tooltip
	_font = ThemeDB.fallback_font
	visible = false


func _hero() -> Hero:
	return hud.session.local_hero() if hud.session != null else null


func _process(_delta: float) -> void:
	var hero := _hero()
	# hidden while the menu book is open, like the wheel (playtest 2026-12-08)
	var on := hero != null and ElementKits.is_test_mode(hero, hud.client.kit_mode) \
			and not hud.book.visible
	if visible != on:
		visible = on
	if not on:
		return
	var key := "%d:%s" % [hero.id, hero.element]
	if key != _key:
		_key = key
		_rows = lines(ElementKits.test_rows(hero))
		size = Vector2(LABEL_W + ROW * (CELL.x + GAP), _rows.size() * LINE_H)
		custom_minimum_size = size
	var parent := get_parent() as Control
	if parent != null:
		position = parent.size - size - MARGIN
	queue_redraw()


## The rows wrapped to ROW squares a line; a continued row has no label.
static func lines(rows: Array) -> Array:
	var out: Array = []
	for r in rows:
		var abilities: Array = r.abilities
		var i := 0
		while i < abilities.size() or i == 0:
			out.append({"label": r.label if i == 0 else "", "abilities": abilities.slice(i, i + ROW)})
			i += ROW
			if abilities.is_empty():
				break
	return out


func cell_rect(line: int, col: int) -> Rect2:
	return Rect2(Vector2(LABEL_W + col * (CELL.x + GAP), line * LINE_H), CELL)


## The ability under `pos` (local), or null.
func ability_at(pos: Vector2) -> AbilityDef:
	for l in _rows.size():
		var abilities: Array = _rows[l].abilities
		for c in abilities.size():
			if cell_rect(l, c).has_point(pos):
				return abilities[c]
	return null


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var a := ability_at(event.position)
		_hover = a.get_instance_id() if a != null else -1
	if event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var a := ability_at(event.position)
		if a != null and hud.input != null:
			hud.input.test_fire(a)
		accept_event()


func _get_tooltip(at_position: Vector2) -> String:
	var a := ability_at(at_position)
	return String(a.id) if a != null else "" # the tooltip itself: _make_custom_tooltip


## The full description of a square's ability (2026-12-01, user request): what it does
## (the sheet's Effect and Targeting Details), then in numbers for this hero now
## (ItemTooltip.ability_lines: aim, range, mana, cooldown, each effect, scaling), where it
## sits in the kits, and how to use it from here.
func _make_custom_tooltip(for_text: String) -> Object:
	var a: AbilityDef = ContentDB.abilities.get(StringName(for_text))
	var hero := _hero()
	if a == null or hero == null:
		return null
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(TOOLTIP_WIDTH, 0)
	for font in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		l.add_theme_font_size_override(font, ItemTooltip.TOOLTIP_FONT_SIZE)
	l.text = "\n".join(description_lines(a, hero, hud.session.rules(), hud.session.now(), ElementKits.test_rows(hero)))
	# On paper, like item tooltips: its colours are ink colours.
	l.add_theme_color_override("default_color", UiPalette.INK)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiPalette.paper_panel())
	box.add_child(l)
	return box


const TOOLTIP_WIDTH := 360.0


## The tooltip's lines (BBCode), apart for tests.
static func description_lines(a: AbilityDef, hero: Hero, rules: CombatRules, now: float, rows: Array = []) -> PackedStringArray:
	var out: PackedStringArray = []
	var icon := Icons.of_ability(a)
	var title := "[b]%s[/b]  (%s, %s tier %d)" % [a.display_name, a.id, a.tree, a.tier]
	out.append((Icons.bbcode(icon) + "  " if icon != null else "") + title)
	var row: Dictionary = a.sheet if a.sheet is Dictionary else {}
	var details := str(row.get("targeting_details", ""))
	var lines := ItemTooltip.ability_lines(a, hero, rules, now)
	out.append_array(lines) # starts with the Effect text (the ability's description)
	if details != "":
		out.append("[color=%s]Aim: %s[/color]" % [ItemTooltip.GREY, details])
	var where := ""
	for r in rows:
		if r.label != "" and r.abilities.has(a):
			where = r.label
	if where != "":
		out.append("In the kits: %s" % where)
	out.append("[color=%s]Click: use it (at the nearest enemy, else 3 tiles ahead)[/color]" % ItemTooltip.GREY)
	return out


func _draw() -> void:
	var hero := _hero()
	if hero == null:
		return
	var now: float = hud.session.now()
	draw_rect(Rect2(Vector2(-6, -6), size + Vector2(12, 8)), Color(0.05, 0.05, 0.07, 0.6))
	for l in _rows.size():
		var row: Dictionary = _rows[l]
		if row.label != "":
			_text(row.label, Vector2(0, l * LINE_H + CELL.y * 0.5 + 5), 13, Color(1.0, 0.85, 0.45))
		var abilities: Array = row.abilities
		for c in abilities.size():
			_cell(hero, abilities[c], cell_rect(l, c), now)


func _cell(hero: Hero, a: AbilityDef, r: Rect2, now: float) -> void:
	var known := hero.find_ability(a.id) != null
	draw_rect(r, Color(0.16, 0.13, 0.1, 0.9))
	var icon := Icons.of_ability(a)
	if icon != null:
		Icons.draw_fitted(self, icon, r.grow(-2.0), Color.WHITE if known else Color(0.4, 0.4, 0.4))
	var cd := hero.cooldowns.ability_remaining(a.cooldown_key(), now)
	if cd > 0.0:
		_sweep(r, hero.cooldowns.ability_fraction(a.cooldown_key(), now))
		var t := "%d" % ceili(cd)
		var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(t, r.position + Vector2((r.size.x - w) * 0.5, r.size.y * 0.5 + 5), 14, Color(1, 1, 0.6))
	var border := Color(1.0, 0.82, 0.25) if a.get_instance_id() == _hover else Color(0.5, 0.45, 0.35)
	draw_rect(r, border, false, 1.0)
	var n := a.display_name
	while n.length() > 3 and _font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x > CELL.x + GAP:
		n = n.left(n.length() - 2) + "."
	var nw := _font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	_text(n, r.position + Vector2((r.size.x - nw) * 0.5, r.size.y + 10), 9, Color(0.92, 0.92, 0.95))


func _sweep(rect: Rect2, fraction: float) -> void:
	var c := rect.get_center()
	var rad := minf(rect.size.x, rect.size.y) * 0.5
	var pts := PackedVector2Array([c])
	for i in 25:
		var ang := -PI * 0.5 + TAU * fraction * i / 24.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, Color(0, 0, 0, 0.6))


func _text(t: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string_outline(_font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color.BLACK)
	draw_string(_font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
