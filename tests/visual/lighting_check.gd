extends "res://tests/visual/lighting_demo.gd"
## The lighting prototype on your own computer (2026-11-30): the demo's scene played live,
## in real time, four times (as the game looks now, the full lighting, and its two cheaper
## versions), measuring each pass on your graphics card. At the end it shows the results on
## screen and saves them to lighting_check.txt in the game's user folder (the path is shown).
## Open it in the Godot editor and press F6, or:
##   godot --path . res://tests/visual/lighting_check.tscn
## Esc quits at any time; the measurements skip the first second of each pass (warm-up).

const WARMUP_SECONDS := 1.0
## Since 2026-11-30 (after the first run on the minimum laptop): the full lighting and the
## two cheaper ways to draw it, all with normal maps (they cost nothing measurable).
const CHECK_MODES := [
	["1 / 4   As the game looks now", false, false, 0],
	["2 / 4   Full lighting", true, true, 0],
	["3 / 4   Saver: lamp shadows only, fire merged into 4 lights", true, true, 1],
	["4 / 4   Saver, fire as a glow (no fire lights)", true, true, 2]]

var _pass_name := ""
var _pass_start := 0.0
var _times: Array = [] # frame times (ms) of the current pass
var _gpu: Array = [] # GPU times (ms) of the current pass
var _results: Array = [] # [name, frames, avg ms, 1% low fps, avg gpu ms]
var _done := false


func _ready() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_run.call_deferred()


func pass_modes() -> Array:
	return CHECK_MODES


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().quit()


## Real time, whatever the frame rate (the recording counts frames at 30 a second).
func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _walk(t: Vector2i) -> void:
	world.submit(hero.id, {"type": "step", "to": t})
	var until := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if MoveState.tile_of(hero.move.pos) == t and hero.move.vel.length() < 0.05:
			break


func _pass(m: Array) -> void:
	_end_pass()
	_pass_name = String(m[0])
	_pass_start = Time.get_ticks_msec() / 1000.0
	_times.clear()
	_gpu.clear()
	await super(m)
	_end_pass()


func _process(d: float) -> void:
	super(d)
	if _done or _pass_name == "":
		return
	if Time.get_ticks_msec() / 1000.0 - _pass_start < WARMUP_SECONDS:
		return
	_times.append(d * 1000.0)
	_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))


func _end_pass() -> void:
	if _pass_name == "" or _times.is_empty():
		_pass_name = ""
		return
	var total := 0.0
	for t in _times:
		total += t
	var avg := total / _times.size()
	var sorted := _times.duplicate()
	sorted.sort()
	var worst: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))]
	var g := 0.0
	for t in _gpu:
		g += t
	g /= maxf(1.0, _gpu.size())
	_results.append([_pass_name, _times.size(), avg, 1000.0 / maxf(0.001, worst), g])
	_pass_name = ""


func _finish() -> void:
	_done = true
	ability_label.text = ""
	var lines := PackedStringArray()
	lines.append("Lighting check: results")
	lines.append("Graphics: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	lines.append("Window: %d x %d" % [get_window().size.x, get_window().size.y])
	lines.append("")
	for r in _results:
		lines.append("%s" % String(r[0]).strip_edges().replace("   ", "  "))
		lines.append("    %.0f fps on average (%.1f ms a frame), %.0f fps in the slowest 1%%, GPU %.1f ms a frame" % [
				1000.0 / maxf(0.001, r[2]), r[2], r[3], r[4]])
	var path := ProjectSettings.globalize_path("user://lighting_check.txt")
	var f := FileAccess.open("user://lighting_check.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	lines.append("")
	lines.append("Saved to: " + path)
	lines.append("Press Esc to quit.")
	print("\n".join(lines))
	label.text = ""
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.8)
	box.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(60, 60)
	var text := Label.new()
	text.text = "\n".join(lines)
	text.add_theme_font_size_override("font_size", 24)
	text.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	panel.add_child(text)
	label.get_parent().add_child(panel)
	if OS.get_environment("LIGHTING_CHECK_QUIT") != "": # automated runs
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png("user://lighting_check.png")
		get_tree().quit()
