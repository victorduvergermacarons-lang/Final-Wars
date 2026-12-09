class_name OpeningScreen
extends Control
## The opening of a Multiplayer character (Act I rework, 2026-12-09), over the world:
## 1. its backstory: still panels for its element, each with a line of text, on
##    a background in the element's colours (the panels are placeholders drawn in
##    code until their art exists, docs/missing-art.md);
## 2. the journey to the Heartland: a montage of five short loops (walking, a
##    campfire, walking, a campfire, a wagon ride), about 18 s;
## 3. ready: it sends opening_ready and lists the party with their markers
##    (watching / ready). The host has the Start button; it sends opening_start and
##    the host cuts everyone still in the opening into the Millbrook fight.
## A host who has no opening of their own sees only the small ready panel.

const PANEL_SECONDS := 8.0
const SHOT_SECONDS := 3.6

const STORIES := {
	&"earth": ["Bedrun: the mountain cities, where the Floor of the world is cut into stairs and every stone has a name.",
			"You grew up on the scaffolds of the Sunstone mines, listening to the rock the way sailors listen to weather.",
			"Then the seams went quiet. Pickaxes rang on stone that no longer answered. Bedrun called it bad luck.",
			"You did not. When the Floor Guild posted for earthbenders in the Heartland, you took the first cart south."],
	&"water": ["Tidereach: tide-towns on stilts, where a child learns to swim before it learns to walk.",
			"You were a mender's apprentice, drawing fever out of fishermen with river water and patience.",
			"This year the river came down grey, and the fevers did not break. The elders blamed the sea.",
			"A letter from the Floor Guild asked for healers in the Heartland. You packed your pouch and followed the river upstream."],
	&"fire": ["Ashkara: the furnace cities under the ash-sky, where fire is a craft, a prayer and a weapon.",
			"You trained in the forges, learning that a flame obeys breath before it obeys anger.",
			"The forges need Sunstone, and Sunstone comes from the Heartland roads. Lately the roads have bled.",
			"When the Floor Guild offered work keeping those roads safe, you took it. Someone has to see where the fire goes."],
	&"air": ["Vael: the high steppe, where the wind carries songs between camps and nothing is ever truly still.",
			"You rode with the herds, reading weather in the grass and calling the wind to turn a stampede.",
			"The wells of the Windsteppe are drying. The old stones say the land is being drained from below.",
			"The Floor Guild sent word that it digs wells for the steppe. You went to see if their promise holds."],
}
const DEFAULT_STORY := ["The Heartland: farms and timber villages between the four nations, crossed by the Sunstone Road.",
		"You have heard the Floor Guild is hiring: relief missions, fair pay, a place to belong.",
		"Something is wrong with the land: rivers greying, wells drying, mines falling silent.",
		"You set out for the Crossing to find out what."]
const COLORS := {&"earth": [Color(0.24, 0.17, 0.1), Color(0.62, 0.42, 0.2)],
		&"water": [Color(0.06, 0.14, 0.26), Color(0.26, 0.55, 0.8)],
		&"fire": [Color(0.22, 0.05, 0.03), Color(0.85, 0.36, 0.12)],
		&"air": [Color(0.12, 0.17, 0.22), Color(0.72, 0.84, 0.92)]}
## The montage: [caption, scene].
const SHOTS := [["The road out of home.", "walk_day"], ["A fire on the first night.", "camp"],
		["Hills, then farmland: the Heartland.", "walk_dusk"], ["Another fire. Millbrook is a day away.", "camp_stars"],
		["A carter's wagon, the last miles.", "wagon"]]

var hud: Hud
var phase := ""  # "story", "montage", "ready", "host" (host panel only), "" hidden
var _t := 0.0
var _panel := 0
var _ready_sent := false
var _caption: Label
var _text: Label
var _next: Button
var _skip: Button
var _start: Button
var _party: Label
var _box: VBoxContainer


func _init(p_hud: Hud) -> void:
	hud = p_hud
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.position = Vector2(-360, -210)
	_box.custom_minimum_size = Vector2(720, 0)
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 16)
	_caption.add_theme_color_override("font_color", Color(1, 0.92, 0.7))
	_box.add_child(_caption)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.custom_minimum_size = Vector2(720, 0)
	_text.add_theme_font_size_override("font_size", 22)
	_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_text.add_theme_constant_override("outline_size", 6)
	_box.add_child(_text)
	_party = Label.new()
	_party.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_party.add_theme_font_size_override("font_size", 18)
	_party.add_theme_color_override("font_outline_color", Color.BLACK)
	_party.add_theme_constant_override("outline_size", 5)
	_box.add_child(_party)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	_next = Button.new()
	_next.text = "Next"
	_next.pressed.connect(next)
	row.add_child(_next)
	_skip = Button.new()
	_skip.text = "Skip"
	_skip.pressed.connect(skip)
	row.add_child(_skip)
	_start = Button.new()
	_start.text = "Start the fight"
	_start.pressed.connect(start_fight)
	row.add_child(_start)


func _hero() -> Hero:
	return hud.session.local_hero() if hud.session != null else null


func is_host() -> bool:
	return hud.session is LocalSession


## Heroes in the local zone still in the opening.
func party() -> Array:
	return hud.session.actors().filter(func(a): return a is Hero and (a as Hero).opening > 0)


func _process(delta: float) -> void:
	var hero := _hero()
	if hero == null:
		return
	var others := party()
	if hero.opening > 0 and phase in ["", "host"]:
		phase = "story"
		_t = 0.0
		_panel = 0
		_ready_sent = false
	elif hero.opening == 0 and phase in ["story", "montage", "ready"]:
		phase = "" # the host started the fight
	if hero.opening == 0:
		phase = "host" if is_host() and not others.is_empty() else ""
	visible = phase != ""
	mouse_filter = Control.MOUSE_FILTER_STOP if phase in ["story", "montage", "ready"] else Control.MOUSE_FILTER_IGNORE
	if not visible:
		return
	_t += delta
	match phase:
		"story":
			if _t >= PANEL_SECONDS:
				next()
		"montage":
			if _t >= SHOT_SECONDS * SHOTS.size():
				_to_ready()
	_layout(hero, others)
	queue_redraw()


func next() -> void:
	match phase:
		"story":
			_panel += 1
			_t = 0.0
			if _panel >= _story().size():
				phase = "montage"
		"montage":
			_to_ready()


func skip() -> void:
	match phase:
		"story":
			phase = "montage"
			_t = 0.0
		"montage":
			_to_ready()


func _to_ready() -> void:
	phase = "ready"
	_t = 0.0
	if not _ready_sent:
		_ready_sent = true
		hud.session.send_intent({"type": "opening_ready"})


func start_fight() -> void:
	if is_host():
		hud.session.send_intent({"type": "opening_start"})


func _story() -> Array:
	var hero := _hero()
	return STORIES.get(hero.element if hero != null else &"", DEFAULT_STORY)


func _layout(hero: Hero, others: Array) -> void:
	_next.visible = phase in ["story", "montage"]
	_skip.visible = phase in ["story", "montage"]
	_start.visible = is_host() and phase in ["ready", "host"]
	_party.visible = phase in ["ready", "host"]
	match phase:
		"story":
			var story := _story()
			_caption.text = "%s  ·  %d / %d" % [String(hero.element).capitalize() if hero.element != &"" else "Prologue",
					_panel + 1, story.size()]
			_text.text = story[mini(_panel, story.size() - 1)]
		"montage":
			var i := mini(int(_t / SHOT_SECONDS), SHOTS.size() - 1)
			_caption.text = "The journey"
			_text.text = SHOTS[i][0]
		"ready", "host":
			_caption.text = "Millbrook"
			_text.text = "Everyone arrives in Millbrook's fields together." if phase == "ready" \
					else "Some of the party are still on the road."
			var marks := []
			for a in others:
				marks.append("%s: %s" % [a.display_name, "ready" if (a as Hero).opening == 2 else "watching"])
			_party.text = "  ·  ".join(marks)
			if not is_host():
				_party.text += "\nWaiting for the host to start."
	_box.position = Vector2(size.x * 0.5 - 360, size.y - (230 if phase == "host" else 210))


# --- Drawing -------------------------------------------------------------------------

func _draw() -> void:
	match phase:
		"story":
			_draw_story()
		"montage":
			_draw_montage()
		"ready":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.08, 0.85))
		"host":
			draw_rect(Rect2(Vector2(size.x * 0.5 - 380, size.y - 240), Vector2(760, 130)), Color(0, 0, 0, 0.55))


func _draw_story() -> void:
	var hero := _hero()
	var cols: Array = COLORS.get(hero.element if hero != null else &"", [Color(0.1, 0.12, 0.1), Color(0.5, 0.6, 0.35)])
	var dark: Color = cols[0]
	var light: Color = cols[1]
	# A distinct background: the element's dark colour, banded toward its light one.
	var bands := 24
	for i in bands:
		var k := float(i) / bands
		draw_rect(Rect2(0, size.y * k, size.x, size.y / bands + 1), dark.lerp(light, k * k * 0.5))
	# The still panel (placeholder art): a framed picture of the element.
	var frame := Rect2(size.x * 0.5 - 260, size.y * 0.1, 520, 300)
	draw_rect(frame.grow(6), Color(0.92, 0.85, 0.68))
	draw_rect(frame, dark.darkened(0.3))
	var c := frame.get_center()
	var seed_i := _panel
	match hero.element if hero != null else &"":
		&"earth":
			for i in 5: # mountains
				var x := frame.position.x + 40 + i * 110
				draw_colored_polygon(PackedVector2Array([Vector2(x - 90, frame.end.y), Vector2(x, frame.position.y + 60 + ((i + seed_i) % 3) * 30),
						Vector2(x + 90, frame.end.y)]), light.darkened(0.2 + 0.1 * (i % 2)))
		&"water":
			for i in 6: # waves
				var y := frame.position.y + 120 + i * 30
				var pts := PackedVector2Array()
				for x in range(0, 521, 20):
					pts.append(Vector2(frame.position.x + x, y + sin(x * 0.05 + i + _t + seed_i) * 8))
				draw_polyline(pts, light.lightened(0.1 * i), 4)
		&"fire":
			for i in 7: # flames
				var x := frame.position.x + 50 + i * 70
				var h := 90 + ((i * 37 + seed_i * 11) % 80) + sin(_t * 6 + i) * 10
				draw_colored_polygon(PackedVector2Array([Vector2(x - 30, frame.end.y), Vector2(x, frame.end.y - h),
						Vector2(x + 30, frame.end.y)]), light.lerp(Color(1, 0.9, 0.4), 0.3 * (i % 3)))
		&"air":
			for i in 5: # wind lines over the grass
				var y := frame.position.y + 50 + i * 45
				var pts := PackedVector2Array()
				for x in range(0, 401, 20):
					pts.append(Vector2(frame.position.x + 60 + x + fmod(_t * 60 + i * 40, 60), y + sin(x * 0.03 + i) * 10))
				draw_polyline(pts, light, 3)
			draw_rect(Rect2(frame.position.x, frame.end.y - 40, 520, 40), Color(0.6, 0.62, 0.35))
		_:
			draw_circle(c, 60, light)
	draw_string(get_theme_default_font(), frame.position + Vector2(10, 22), "[placeholder panel]",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.5))


func _draw_montage() -> void:
	var i := mini(int(_t / SHOT_SECONDS), SHOTS.size() - 1)
	var local := fmod(_t, SHOT_SECONDS)
	var scene: String = SHOTS[i][1]
	var night := scene.begins_with("camp")
	var sky_top := Color(0.08, 0.1, 0.2) if night else (Color(0.95, 0.6, 0.35) if scene == "walk_dusk" else Color(0.45, 0.7, 0.95))
	var sky_low := Color(0.15, 0.15, 0.25) if night else Color(0.95, 0.88, 0.7)
	for b in 16:
		var k := float(b) / 16
		draw_rect(Rect2(0, size.y * 0.6 * k, size.x, size.y * 0.6 / 16 + 1), sky_top.lerp(sky_low, k))
	if scene == "camp_stars":
		for s in 40:
			draw_circle(Vector2(fmod(s * 97.0, size.x), fmod(s * 53.0, size.y * 0.55)), 1.5, Color(1, 1, 0.9, 0.5 + 0.5 * sin(_t * 3 + s)))
	# Hills scrolling past.
	var scroll := 0.0 if night else local * 40.0
	for layer in 2:
		var pts := PackedVector2Array([Vector2(0, size.y)])
		for x in range(0, int(size.x) + 41, 40):
			pts.append(Vector2(x, size.y * (0.4 + 0.08 * layer) + sin((x + scroll * (1 + layer)) * 0.006 + layer) * 30))
		pts.append(Vector2(size.x, size.y))
		var g := Color(0.25, 0.4, 0.22) if layer == 0 else Color(0.35, 0.55, 0.28)
		draw_colored_polygon(pts, g.darkened(0.6) if night else g)
	draw_rect(Rect2(0, size.y * 0.56, size.x, size.y * 0.44), Color(0.45, 0.36, 0.24).darkened(0.5 if night else 0.0))
	var feet := Vector2(size.x * 0.5, size.y * 0.64)
	var hero := _hero()
	if night:
		# The campfire, flickering, the hero sitting beside it.
		var glow := 0.8 + 0.2 * sin(_t * 9)
		draw_circle(feet + Vector2(60, 0), 90 * glow, Color(1, 0.6, 0.2, 0.12))
		for k in 3:
			var h := (40 + k * 12) * (0.8 + 0.3 * sin(_t * 11 + k))
			draw_colored_polygon(PackedVector2Array([feet + Vector2(45 + k * 8, 4), feet + Vector2(55 + k * 8, -h),
					feet + Vector2(65 + k * 8, 4)]), Color(1, 0.5 + 0.15 * k, 0.15))
		draw_rect(Rect2(feet + Vector2(35, 2), Vector2(50, 8)), Color(0.35, 0.22, 0.12))
		_draw_hero(hero, feet, "idle", "se")
	elif scene == "wagon":
		var bob := sin(_t * 8) * 2
		draw_rect(Rect2(feet + Vector2(-110, -40 + bob), Vector2(200, 34)), Color(0.45, 0.3, 0.15))
		draw_colored_polygon(PackedVector2Array([feet + Vector2(-100, -40 + bob), feet + Vector2(-80, -110 + bob),
				feet + Vector2(60, -110 + bob), feet + Vector2(80, -40 + bob)]), Color(0.9, 0.86, 0.74))
		for x in [-80.0, 60.0]:
			draw_circle(feet + Vector2(x, 0), 22, Color(0.2, 0.13, 0.08))
			draw_circle(feet + Vector2(x, 0), 10, Color(0.45, 0.3, 0.15))
		_draw_hero(hero, feet + Vector2(110, -6 + bob), "idle", "se")
	else:
		_draw_hero(hero, feet, "run", "se")
	draw_rect(Rect2(0, size.y - 230, size.x, 230), Color(0, 0, 0, 0.45)) # under the captions


## The local hero's sprite, big, cycling the animation.
func _draw_hero(hero: Hero, feet: Vector2, anim: String, dir: String) -> void:
	var def: HeroDef = ContentDB.heroes.get(hero.def_id) if hero != null else null
	var art: CreatureArtDef = def.art if def != null else null
	if art == null or not art.sheets.has(anim):
		draw_circle(feet - Vector2(0, 40), 30, Color(0.8, 0.8, 0.9))
		return
	var tex: Texture2D = art.sheets[anim]
	var n := maxi(art.frame_count(anim), 1)
	var frame := int(_t * (10.0 if anim == "run" else art.anim_fps(anim))) % n
	var row := maxi(art.rows.find(dir), 0)
	var s := 4.0
	var fs := Vector2(art.frame_size)
	draw_texture_rect_region(tex, Rect2(feet - art.feet * s, fs * s), Rect2(Vector2(frame * fs.x, row * fs.y), fs))
