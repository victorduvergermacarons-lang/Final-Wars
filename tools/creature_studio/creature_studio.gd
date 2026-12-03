extends Control
## Creature Studio: preview, check and re-export the creature animations made by
## the creature tool. Open tools/creature_studio/creature_studio.tscn and press
## F6 (Run Current Scene).
##
## Left: pickers (creature, animation, facing or all 8), speed, pause, frame
## step, slow motion, overlays (rig, foot contacts, anchors, shadow), the
## export / import buttons. Middle: the animation, enlarged, beside the approved
## reference. Bottom: a test field on the game's grass with the hero for scale:
## steer the creature with WASD or the arrow keys (8 directions), hold Shift to
## run; it walks, runs and idles, picking its facing from where it goes.
##
## Time: everything follows a clock that advances by the frame's delta × speed,
## and the test field moves in fixed 0.05 s steps (the game's tick), so what you
## see doesn't depend on the frame rate.

const TICK := 0.05
const DIR_NAMES := ["se", "s", "sw", "w", "nw", "n", "ne", "e"]
const HERO_SHEET := "res://assets/heroes/pl01/idle.png"

var ids: PackedStringArray
var id := ""
var rig: CreatureRigData
var animator: RigAnimator
var renderer: RigRenderer
var meta: Dictionary = {}
var sheets: Dictionary = {} # anim -> ImageTexture
var flash: Dictionary = {}
var ref_tex: Texture2D
var hero_tex: Texture2D
var ground_tex: Texture2D

var anim := "idle"
var dir := "se"
var all_dirs := false
var clock := 0.0
var speed := 1.0
var paused := false
var slow := false
var show_rig := false
var show_contacts := false
var show_anchors := false
var show_shadow := true
var zoom := 4

# Test field: the creature's ground position (true px, creature space x/y as grid).
var field_pos := Vector2.ZERO
var field_prev := Vector2.ZERO
var field_vel := Vector2.ZERO
var field_dir := "se"
var field_odometer := 0.0
var field_anim := "idle"
var field_acc := 0.0
var field_clock := 0.0

var _ui := {}
var _thread: Thread
var _status := ""
var _file_dialog: FileDialog
var _import_kind := ""


func _ready() -> void:
	ids = CreatureRigData.list_ids()
	var hero := CreatureRigData.load_png(ProjectSettings.globalize_path(HERO_SHEET))
	if hero != null:
		hero_tex = ImageTexture.create_from_image(hero.get_region(Rect2i(0, 48, 48, 48)))
	_build_ui()
	if not ids.is_empty():
		_load_creature(ids[0])


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(8, 8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 8)
	scroll.custom_minimum_size = Vector2(262, 0)
	add_child(scroll)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 0)
	scroll.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Creature Studio"
	box.add_child(title)
	_ui.creature = _option(box, "Creature", ids, func(i): _load_creature(ids[i]))
	_ui.anim = _option(box, "Animation", PackedStringArray(), func(i): _set_anim(_ui.anim.get_item_text(i)))
	var dirs := PackedStringArray(["All 8 facings"])
	for d in DIR_NAMES:
		dirs.append(d.to_upper())
	_ui.dir = _option(box, "Facing", dirs, func(i):
		all_dirs = i == 0
		if i > 0:
			dir = DIR_NAMES[i - 1])
	_ui.dir.select(1)
	var sl := HSlider.new()
	sl.min_value = 0.1
	sl.max_value = 2.0
	sl.step = 0.05
	sl.value = 1.0
	sl.value_changed.connect(func(v): speed = v; _ui.speed_label.text = "Speed ×%.2f" % v)
	_ui.speed_label = Label.new()
	_ui.speed_label.text = "Speed ×1.00"
	box.add_child(_ui.speed_label)
	box.add_child(sl)
	var row := HBoxContainer.new()
	box.add_child(row)
	_ui.pause = _button(row, "Pause", func():
		paused = not paused
		_ui.pause.text = "Play" if paused else "Pause")
	_button(row, "< Frame", func(): _step(-1))
	_button(row, "Frame >", func(): _step(1))
	_check(box, "Slow motion (×0.25)", false, func(v): slow = v)
	_check(box, "Show rig", false, func(v): show_rig = v)
	_check(box, "Show foot contacts", false, func(v): show_contacts = v)
	_check(box, "Show anchors", false, func(v): show_anchors = v)
	_check(box, "Show shadow", true, func(v): show_shadow = v)
	var zrow := HBoxContainer.new()
	box.add_child(zrow)
	_button(zrow, "Zoom -", func(): zoom = maxi(1, zoom - 1))
	_button(zrow, "Zoom +", func(): zoom = mini(8, zoom + 1))
	_ui.frame_label = Label.new()
	box.add_child(_ui.frame_label)
	box.add_child(HSeparator.new())
	_button(box, "Re-export this creature", func(): _run_export(false))
	_button(box, "Re-export all creatures", func(): _run_export(true))
	_button(box, "Import Aseprite edits…", func(): _pick_import("aseprite"))
	_button(box, "Import edited sheet PNG…", func(): _pick_import("sheet"))
	_button(box, "Open export folders", func():
		OS.shell_open(ProjectSettings.globalize_path("res://art/creatures/" + id))
		OS.shell_open(ProjectSettings.globalize_path("res://assets/creatures/" + id + "/v2")))
	_button(box, "Reload rig file", func(): _load_creature(id))
	_ui.status = Label.new()
	_ui.status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_ui.status.custom_minimum_size = Vector2(240, 0)
	box.add_child(_ui.status)
	var help := Label.new()
	help.text = "Test field: WASD / arrows to walk,\nhold Shift to run."
	box.add_child(help)
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.size = Vector2i(800, 500)
	_file_dialog.file_selected.connect(_on_import_file)
	add_child(_file_dialog)


func _option(parent: Control, label: String, items: PackedStringArray, cb: Callable) -> OptionButton:
	var l := Label.new()
	l.text = label
	parent.add_child(l)
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.item_selected.connect(cb)
	parent.add_child(o)
	return o


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _check(parent: Control, text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(cb)
	parent.add_child(c)
	return c


func _load_creature(new_id: String) -> void:
	id = new_id
	rig = CreatureRigData.load_id(id)
	if rig == null:
		_status = "No rig for %s" % id
		return
	animator = RigAnimator.new(rig)
	renderer = RigRenderer.new(rig, animator, false)
	sheets.clear()
	flash.clear()
	meta = {}
	var mp := "res://assets/creatures/%s/v2/%s.json" % [id, id]
	if FileAccess.file_exists(mp):
		var m = JSON.parse_string(FileAccess.get_file_as_string(mp))
		if m is Dictionary:
			meta = m
	for a in meta.get("animations", {}):
		var e: Dictionary = meta.animations[a]
		var img := CreatureRigData.load_png(ProjectSettings.globalize_path("res://assets/creatures/%s/v2/%s" % [id, e.sheet]))
		if img != null:
			sheets[a] = ImageTexture.create_from_image(img)
		var fimg := CreatureRigData.load_png(ProjectSettings.globalize_path("res://assets/creatures/%s/v2/no_shadow/%s" % [id, e.sheet]))
		if fimg != null:
			flash[a] = ImageTexture.create_from_image(fimg)
	ref_tex = null
	if not rig.references.is_empty():
		ref_tex = ImageTexture.create_from_image(rig.references[0].image)
	var ex := CreatureExporter.new(id)
	ground_tex = ImageTexture.create_from_image(ex.ground(640, 260))
	_ui.anim.clear()
	for a in rig.animation_names():
		_ui.anim.add_item(a)
	_set_anim("idle" if rig.animations.has("idle") else rig.animation_names()[0])
	_ui.anim.select(maxi(rig.animation_names().find(anim), 0))
	_status = "%s: %d animations%s" % [id, rig.animations.size(), "" if not sheets.is_empty() else " (not exported yet: press Re-export)"]
	field_pos = Vector2.ZERO
	field_prev = Vector2.ZERO


func _set_anim(a: String) -> void:
	anim = a
	clock = 0.0


func _frames(a: String) -> int:
	return int(meta.get("animations", {}).get(a, {}).get("frames", rig.frame_count(a) if rig != null else 1))


func _fps(a: String) -> float:
	return float(meta.get("animations", {}).get(a, {}).get("fps", animator.fps(a) if animator != null else 10.0))


func _frame_at(a: String, t: float) -> int:
	var n := maxi(_frames(a), 1)
	var f := int(floor(t * _fps(a) + 0.0001))
	if rig.loops(a):
		return posmod(f, n)
	return clampi(f, 0, n - 1)


func _step(k: int) -> void:
	paused = true
	_ui.pause.text = "Play"
	clock = maxf(0.0, (_frame_at(anim, clock) + k) / _fps(anim) + 0.0001)
	if not rig.loops(anim):
		clock = minf(clock, (_frames(anim) - 1) / _fps(anim) + 0.0001)


func _process(delta: float) -> void:
	if _thread != null and not _thread.is_alive():
		var res = _thread.wait_to_finish()
		_thread = null
		_status = str(res)
		_load_creature(id)
	var rate := speed * (0.25 if slow else 1.0)
	if not paused and rig != null:
		clock += delta * rate
		if not rig.loops(anim) and clock > _frames(anim) / _fps(anim) + 0.6:
			clock = 0.0 # one-shots replay after a short hold
	_field_update(delta * rate)
	if rig != null:
		_ui.frame_label.text = "%s %s  frame %d / %d  (%.1f fps)" % [anim, "all" if all_dirs else dir, _frame_at(anim, clock) + 1, _frames(anim), _fps(anim)]
	_ui.status.text = _status
	queue_redraw()


# --- Test field ------------------------------------------------------------------

func _field_update(dt: float) -> void:
	if rig == null:
		return
	field_acc += dt
	while field_acc >= TICK:
		field_acc -= TICK
		field_clock += TICK
		field_prev = field_pos
		var key := Vector2(
				float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
				float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
		var running := Input.is_key_pressed(KEY_SHIFT)
		var a := "run" if running and rig.animations.has("run") else "walk"
		if not rig.animations.has(a):
			a = "run"
		if key.length() > 0.0 and rig.animations.has(a):
			# Screen direction -> one of the 8 facings -> grid direction.
			var ang := atan2(key.y, key.x) # screen angle, 0 = right
			var k := posmod(roundi(ang / (PI / 4.0)), 8)
			var screen_dirs := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
			field_dir = screen_dirs[k]
			var grid := Vector2.from_angle(RigRenderer.facing_angle(field_dir))
			var px_s := float(rig.doc.get("speeds", {}).get(a, 2.0)) * 22.627417
			field_pos += grid * px_s * TICK
			field_odometer += px_s * TICK
			field_anim = a
		else:
			field_anim = "idle"


## Screen position (relative to the field's centre) of a ground point.
static func _ground_screen(p: Vector2) -> Vector2:
	var s := RigRenderer.screen_basis() * Vector3(p.x, p.y, 0)
	return Vector2(s.x, s.y)


# --- Drawing -------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.17, 0.16))
	if rig == null:
		return
	var origin := Vector2(280, 16)
	var fs := Vector2(rig.frame_size) * zoom
	# Reference, enlarged to the same art scale.
	if ref_tex != null:
		var rs := ref_tex.get_size() * zoom
		draw_rect(Rect2(origin, rs), Color(0.55, 0.62, 0.45))
		draw_texture_rect(ref_tex, Rect2(origin, rs), false)
		draw_string(ThemeDB.fallback_font, origin + Vector2(0, rs.y + 14), "Approved reference", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		origin.x += rs.x + 16
	var f := _frame_at(anim, clock)
	if all_dirs:
		var small := mini(zoom, 3)
		var cell := Vector2(rig.frame_size) * small
		for j in DIR_NAMES.size():
			var p := origin + Vector2((j % 4) * (cell.x + 4), (j / 4) * (cell.y + 18))
			_draw_frame(anim, DIR_NAMES[j], f, p, small)
			draw_string(ThemeDB.fallback_font, p + Vector2(2, cell.y + 13), DIR_NAMES[j].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	else:
		_draw_frame(anim, dir, f, origin, zoom)
	_draw_field(Vector2(280, size.y - 290))


func _draw_frame(a: String, d: String, f: int, pos: Vector2, k: int) -> void:
	var fsz := Vector2(rig.frame_size)
	draw_rect(Rect2(pos, fsz * k), Color(0.55, 0.62, 0.45))
	var tex: Texture2D = sheets.get(a) if show_shadow else flash.get(a)
	if tex == null:
		draw_string(ThemeDB.fallback_font, pos + Vector2(6, 20), "not exported", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		return
	var row: int = RigRenderer.ROW_ORDER.find(d)
	var src := Rect2(Vector2(f * fsz.x, row * fsz.y), fsz)
	draw_texture_rect_region(tex, Rect2(pos, fsz * k), src)
	var feet := pos + rig.feet * k
	if show_rig:
		var u := animator.frame_u(a, f)
		var pose := animator.frame_pose(a, f)
		for seg in renderer.joints(pose, d):
			draw_line(pos + (seg[0] as Vector2) * k, pos + (seg[1] as Vector2) * k, Color(1, 0.9, 0.2, 0.9), 2.0)
			draw_circle(pos + (seg[1] as Vector2) * k, 2.5, Color(1, 0.4, 0.1))
	if show_contacts or show_anchors:
		var an: Dictionary = meta.get("anchors", {})
		var on: Array = meta.get("contacts", {}).get(a, [])
		var contact_now: Array = on[f] if f < on.size() else []
		for name in an:
			var per: Array = an[name].get(a, {}).get(d, [])
			if f >= per.size():
				continue
			var p := feet + Vector2(float(per[f][0]), -float(per[f][1])) * k
			if str(name).begins_with("foot_"):
				if show_contacts:
					var down := contact_now.has(str(name).substr(5))
					draw_circle(p, 4.0, Color(0.2, 1, 0.3) if down else Color(1, 0.25, 0.2))
			elif show_anchors:
				draw_circle(p, 3.5, Color(0.3, 0.8, 1))
				draw_string(ThemeDB.fallback_font, p + Vector2(5, -4), str(name), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.9, 1))


func _draw_field(pos: Vector2) -> void:
	var k := 2
	if ground_tex == null:
		return
	var area := Vector2(ground_tex.get_size()) * k
	draw_texture_rect(ground_tex, Rect2(pos, area), false)
	var centre := pos + area * 0.5
	if hero_tex != null:
		var hp := centre + Vector2(-90, -10) * k
		draw_texture_rect(hero_tex, Rect2(hp - Vector2(24, 38) * k, Vector2(48, 48) * k), false)
	# The creature: interpolated between ticks, wrapped inside the field.
	var p := field_prev.lerp(field_pos, clampf(field_acc / TICK, 0.0, 1.0))
	var s := _ground_screen(p)
	var half := area / (2.0 * k) - Vector2(30, 30)
	s = Vector2(fposmod(s.x + half.x, half.x * 2) - half.x, fposmod(s.y + half.y, half.y * 2) - half.y)
	var a := field_anim if sheets.has(field_anim) else "idle"
	var f := 0
	var e: Dictionary = meta.get("animations", {}).get(a, {})
	if e.has("distance_per_frame"):
		f = int(field_odometer / float(e.distance_per_frame)) % maxi(int(e.frames), 1)
	else:
		f = _frame_at(a, field_clock)
	var tex: Texture2D = sheets.get(a)
	if tex == null:
		return
	var fsz := Vector2(rig.frame_size)
	var row: int = RigRenderer.ROW_ORDER.find(field_dir)
	var top_left := centre + (s.round() - rig.feet) * k
	draw_texture_rect_region(tex, Rect2(top_left, fsz * k), Rect2(Vector2(f * fsz.x, row * fsz.y), fsz))
	draw_string(ThemeDB.fallback_font, pos + Vector2(6, 16), "Test field (%s %s)" % [a, field_dir.to_upper()], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)


# --- Export / import -------------------------------------------------------------

func _run_export(all: bool) -> void:
	if _thread != null:
		return
	_status = "Exporting… (about a minute per creature)"
	_thread = Thread.new()
	var which := PackedStringArray() if all else PackedStringArray([id])
	_thread.start(func():
		var code := CreatureTool.export_creatures(which, true)
		return "Export finished" if code == 0 else "Export finished with problems (see the output panel)")


func _pick_import(kind: String) -> void:
	_import_kind = kind
	_file_dialog.clear_filters()
	if kind == "aseprite":
		_file_dialog.add_filter("*.aseprite, *.ase", "Aseprite")
		_file_dialog.current_path = ProjectSettings.globalize_path("res://art/creatures/%s/%s.aseprite" % [id, id])
	else:
		_file_dialog.add_filter("*.png", "Sheet")
		_file_dialog.current_path = ProjectSettings.globalize_path("res://assets/creatures/%s/v2/%s-%s.png" % [id, id, anim])
	_file_dialog.popup_centered()


func _on_import_file(path: String) -> void:
	if _thread != null:
		return
	var kind := _import_kind
	var cid := id
	var a := anim
	_status = "Importing %s…" % path.get_file()
	_thread = Thread.new()
	_thread.start(func():
		var ex := CreatureExporter.new(cid)
		var n := ex.import_aseprite(path) if kind == "aseprite" else ex.import_sheet(a, path)
		if n < 0:
			return "Import failed: " + "; ".join(ex.log_lines)
		CreatureTool.export_creatures(PackedStringArray([cid]), true)
		return "Imported: %d hand-edited frames; re-exported" % n)
