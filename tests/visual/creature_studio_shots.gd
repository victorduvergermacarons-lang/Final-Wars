extends Node
## Drives Creature Studio (tools/creature_studio) the way a person would and takes
## screenshots, to check every control works (needs a display or xvfb):
##   SHOTS_DIR=/tmp/shots godot --path . res://tests/visual/creature_studio_shots.tscn

var out_dir := OS.get_environment("SHOTS_DIR").path_join("") if OS.get_environment("SHOTS_DIR") != "" else ProjectSettings.globalize_path("user://shots/")
var studio: Control
var problems := PackedStringArray()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1600, 900)
	studio = load("res://tools/creature_studio/creature_studio.tscn").instantiate()
	add_child(studio)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "studio_" + name + ".png")
	print("shot ", name)


func _check(cond: bool, what: String) -> void:
	if not cond:
		problems.append(what)
		printerr("PROBLEM: " + what)


func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	_check(studio.rig != null, "a creature is loaded")
	_check(not studio.sheets.is_empty(), "its exported sheets are loaded")
	await _shot("0_start")
	# Animation and facing pickers.
	studio._ui.anim.select(studio.rig.animation_names().find("run"))
	studio._ui.anim.item_selected.emit(studio._ui.anim.selected)
	_check(studio.anim == "run", "animation picker sets the animation")
	studio._ui.dir.select(0)
	studio._ui.dir.item_selected.emit(0)
	_check(studio.all_dirs, "facing picker: all 8")
	await get_tree().create_timer(0.3).timeout
	await _shot("1_run_all_dirs")
	studio._ui.dir.select(3)
	studio._ui.dir.item_selected.emit(3)
	_check(not studio.all_dirs and studio.dir == "sw", "facing picker: one facing")
	# Pause and frame steps.
	studio._ui.pause.pressed.emit()
	_check(studio.paused, "pause pauses")
	var f0: int = studio._frame_at(studio.anim, studio.clock)
	studio._step(1)
	_check(studio._frame_at(studio.anim, studio.clock) == (f0 + 1) % studio._frames("run"), "frame step forward")
	studio._step(-1)
	_check(studio._frame_at(studio.anim, studio.clock) == f0, "frame step back")
	var c: float = studio.clock
	await get_tree().create_timer(0.2).timeout
	_check(is_equal_approx(c, studio.clock), "the clock stays still while paused")
	studio._ui.pause.pressed.emit()
	_check(not studio.paused, "play resumes")
	# Overlays.
	studio.show_rig = true
	studio.show_contacts = true
	studio.show_anchors = true
	studio._ui.anim.select(studio.rig.animation_names().find("bite"))
	studio._ui.anim.item_selected.emit(studio._ui.anim.selected)
	studio._ui.pause.pressed.emit()
	studio._step(12)
	await _shot("2_bite_overlays")
	studio._ui.pause.pressed.emit()
	# Slow motion and speed.
	studio.slow = true
	var before: float = studio.clock
	await get_tree().create_timer(0.4).timeout
	var slow_rate: float = (studio.clock - before) / 0.4
	studio.slow = false
	_check(slow_rate < 0.4 and slow_rate > 0.1, "slow motion runs at about a quarter speed (%.2f)" % slow_rate)
	# Test field: walk, then run, with the keyboard.
	studio.show_rig = false
	studio.show_contacts = false
	studio.show_anchors = false
	Input.action_press("ui_right") # (unused by the studio; keys are read directly)
	var ev := InputEventKey.new()
	ev.keycode = KEY_D
	ev.physical_keycode = KEY_D
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().create_timer(0.6).timeout
	_check(studio.field_anim == "walk", "the test field walks with D held (%s)" % studio.field_anim)
	_check(studio.field_dir == "e", "walking right faces E (%s)" % studio.field_dir)
	await _shot("3_field_walk")
	var sh := InputEventKey.new()
	sh.keycode = KEY_SHIFT
	sh.physical_keycode = KEY_SHIFT
	sh.pressed = true
	Input.parse_input_event(sh)
	await get_tree().create_timer(0.4).timeout
	_check(studio.field_anim == "run", "Shift runs (%s)" % studio.field_anim)
	ev.pressed = false
	Input.parse_input_event(ev)
	sh.pressed = false
	Input.parse_input_event(sh)
	await get_tree().create_timer(0.3).timeout
	_check(studio.field_anim == "idle", "letting go idles (%s)" % studio.field_anim)
	print("Creature Studio check: %d problems" % problems.size())
	get_tree().quit(1 if not problems.is_empty() else 0)
