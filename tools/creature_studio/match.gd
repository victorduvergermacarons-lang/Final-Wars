extends SceneTree
## Matches a rig to its "match" sheets (the wolf's old art). Writes the rig file
## after every pass that lowers the difference, and logs to <out>/match_log.md.
##   godot --headless --path . -s res://tools/creature_studio/match.gd -- <id> score <out_dir>
##   godot --headless --path . -s res://tools/creature_studio/match.gd -- <id> loop <out_dir> [max passes]
##   godot --headless --path . -s res://tools/creature_studio/match.gd -- <id> skeleton <out_dir>
## "loop" alternates shape and animation passes and stops after 5 passes in a
## row without improvement; "skeleton" then tries skeleton passes and the
## variants named in the rig's "skeleton_trials".

var out_dir := ""
var log_path := ""


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var id := a[0]
	var mode := a[1] if a.size() > 1 else "score"
	out_dir = a[2] if a.size() > 2 else "user://match"
	DirAccess.make_dir_recursive_absolute(out_dir)
	log_path = out_dir.path_join("match_log.md")
	var rig := CreatureRigData.load_id(id)
	var m := RigMatcher.new(rig)
	var best := m.full_score(m.doc)
	_log("start: " + RigMatcher.describe(best))
	match mode:
		"score":
			_images(m, "score")
		"loop":
			best = _loop(m, rig.path, best, int(a[3]) if a.size() > 3 else 40)
			_images(m, "loop")
		"skeleton":
			best = _skeleton(m, rig.path, best)
			_images(m, "skeleton")
	quit()


func _loop(m: RigMatcher, path: String, best: Dictionary, max_passes: int) -> Dictionary:
	var kinds := ["shapes", "anim"]
	var misses := 0
	var k := 0
	while misses < 5 and k < max_passes:
		var kind: String = kinds[k % 2]
		var keep := m.doc.duplicate(true)
		var t := Time.get_ticks_msec()
		m.variation = k + 1
		if kind == "anim":
			m.pass_anim()
		else:
			m.pass_rig(kind)
		m.fill_view_offsets()
		var s := m.full_score(m.doc)
		var better: bool = float(s.total) < float(best.total) - maxf(float(best.total) * 0.002, 5.0)
		_log("pass %d %s (%.0f s): %s -> %s" % [k + 1, kind, (Time.get_ticks_msec() - t) / 1000.0,
				RigMatcher.describe(s), "kept" if better else "no improvement (%d in a row)" % (misses + 1)])
		if better:
			best = s
			misses = 0
			RigJson.write(path, m.doc)
		else:
			m.doc = keep
			misses += 1
		k += 1
	return best


func _skeleton(m: RigMatcher, path: String, best: Dictionary) -> Dictionary:
	# The user's guess first, then the skeleton pass, each followed by an
	# animation pass so the poses can follow the new bones.
	for trial in m.doc.get("skeleton_trials", []):
		var keep := m.doc.duplicate(true)
		for e in trial.set:
			RigMatcher._set_at(m.doc, e[0], e[1])
		m.pass_anim()
		var s := m.full_score(m.doc)
		var better: bool = float(s.total) < float(best.total) - maxf(float(best.total) * 0.002, 5.0)
		_log("trial %s: %s -> %s" % [trial.name, RigMatcher.describe(s), "kept" if better else "not better"])
		if better:
			best = s
			RigJson.write(path, m.doc)
		else:
			m.doc = keep
	var keep2 := m.doc.duplicate(true)
	m.pass_rig("skeleton")
	m.pass_anim()
	var s2 := m.full_score(m.doc)
	var better2: bool = float(s2.total) < float(best.total) - maxf(float(best.total) * 0.002, 5.0)
	_log("skeleton pass + anim pass: %s -> %s" % [RigMatcher.describe(s2), "kept" if better2 else "not better"])
	if better2:
		best = s2
		RigJson.write(path, m.doc)
	else:
		m.doc = keep2
	return best


func _images(m: RigMatcher, tag: String) -> void:
	for d in m.rows:
		m.compare_image(m.doc, d).save_png(out_dir.path_join("%s_compare_%s.png" % [tag, d]))


func _log(line: String) -> void:
	print(line)
	var f := FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
	f.seek_end()
	f.store_line("- %s %s" % [Time.get_time_string_from_system(), line])
	f.close()
