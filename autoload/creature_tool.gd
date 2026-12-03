extends Node
## Command-line entry of the creature animation tool (tools/creature_studio). Does
## nothing in a normal game run; only these options (after "--") wake it up:
##   godot --headless --path . -- --export-creatures [id ...]   bake sheets, metadata, Aseprite, review images
##   godot --headless --path . -- --creature-self-test          check every creature, exit code 1 on failure
##   godot --headless --path . -- --import-creature <id> [file.aseprite]   bring hand edits back in
## Add --no-reviews to skip the contact sheets and GIFs (faster).


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := ""
	for m in ["--export-creatures", "--creature-self-test", "--import-creature"]:
		if args.has(m):
			mode = m
	if mode == "":
		return
	var code := 0
	match mode:
		"--export-creatures":
			code = export_creatures(_ids_after(args, mode), not args.has("--no-reviews"))
		"--creature-self-test":
			code = self_test(_ids_after(args, mode))
		"--import-creature":
			var rest := _ids_after(args, mode)
			if rest.is_empty():
				printerr("--import-creature needs a creature id")
				code = 1
			else:
				var path := rest[1] if rest.size() > 1 else CreatureExporter.ART_ROOT + rest[0] + "/" + rest[0] + ".aseprite"
				var ex := CreatureExporter.new(rest[0])
				code = 0 if ex.ok() and ex.import_aseprite(path) >= 0 else 1
				print("\n".join(ex.log_lines))
				if code == 0:
					code = export_creatures(PackedStringArray([rest[0]]), not args.has("--no-reviews"))
	get_tree().quit(code)


func _ids_after(args: PackedStringArray, mode: String) -> PackedStringArray:
	var out := PackedStringArray()
	for i in range(args.find(mode) + 1, args.size()):
		if args[i].begins_with("--"):
			break
		out.append(args[i])
	return out


## Exports the given creatures (all with a rig when none are given). 0 = fine.
static func export_creatures(ids: PackedStringArray, reviews := true) -> int:
	if ids.is_empty():
		ids = CreatureRigData.list_ids()
	var failed := 0
	for id in ids:
		var t := Time.get_ticks_msec()
		for v in _variants(id):
			var ex := CreatureExporter.new(id, v)
			if not ex.ok():
				printerr("No rig for creature '%s'" % id)
				failed += 1
				continue
			var problems := ex.export_all(reviews)
			print("\n".join(ex.log_lines))
			for p in problems:
				printerr("  PROBLEM: " + p)
			failed += 1 if not problems.is_empty() else 0
		print("%s exported in %.1f s" % [id, (Time.get_ticks_msec() - t) / 1000.0])
	return 1 if failed > 0 else 0


static func _variants(id: String) -> Array:
	var rig := CreatureRigData.load_id(id)
	var out: Array = [""]
	if rig != null:
		for v in rig.variants:
			out.append(str(v))
	return out


## Checks every creature: it bakes twice to the same pixels, those pixels are the
## ones in the exported files, no frame is cut off, every number is valid and the
## metadata matches the sheets. 0 = all fine.
static func self_test(ids: PackedStringArray) -> int:
	if ids.is_empty():
		ids = CreatureRigData.list_ids()
	var fails := PackedStringArray()
	var checks := 0
	for id in ids:
		for v in _variants(id):
			var ex := CreatureExporter.new(id, v)
			if not ex.ok():
				fails.append("%s: no rig" % id)
				continue
			var name := ex.stem()
			var a := ex.bake()
			var b := CreatureExporter.new(id, v).bake()
			checks += 1
			var ha := ex.hash_bake(a)
			if ha != ex.hash_bake(b):
				fails.append("%s: two bakes gave different pixels" % name)
			ex.apply_edits(a)
			for p in ex.check(a):
				fails.append("%s: %s" % [name, p])
			checks += 1
			fails.append_array(_check_files(ex, a))
			checks += 1
			print("%s: baked %d animations x 8 facings, hash %s" % [name, a.size(), ha.substr(0, 12)])
	print("Creature self-test: %d checks on %d creatures, %d problems" % [checks, ids.size(), fails.size()])
	for f in fails:
		printerr("  FAIL: " + f)
	return 0 if fails.is_empty() else 1


## The exported files match a fresh bake: same metadata, same sheet sizes, same
## pixels.
static func _check_files(ex: CreatureExporter, baked: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var name := ex.stem()
	var meta_path := ex.asset_dir() + name + ".json"
	if not FileAccess.file_exists(meta_path):
		return PackedStringArray(["%s: not exported yet (%s missing)" % [name, meta_path]])
	var meta = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if not meta is Dictionary:
		return PackedStringArray(["%s: metadata isn't valid JSON" % name])
	var fresh := ex.metadata(baked)
	if str(meta.get("hash", "")) != str(fresh.hash):
		out.append("%s: the exported files are not what the rig makes now (re-export: --export-creatures %s)" % [name, ex.id])
	var fw := int(meta.frame_size[0])
	var fh := int(meta.frame_size[1])
	for a in meta.animations:
		var e: Dictionary = meta.animations[a]
		for k in ["fps", "distance_per_frame", "tiles_per_frame"]:
			if e.has(k) and (is_nan(float(e[k])) or is_inf(float(e[k])) or float(e[k]) <= 0.0):
				out.append("%s %s: %s = %s" % [name, a, k, e[k]])
		for sub in ["", "no_shadow/"]:
			var img := CreatureRigData.load_png(ProjectSettings.globalize_path(ex.asset_dir() + sub + str(e.sheet)))
			if img == null:
				out.append("%s: missing sheet %s%s" % [name, sub, e.sheet])
				continue
			if img.get_width() != fw * int(e.frames) or img.get_height() != fh * (meta.rows as Array).size():
				out.append("%s: %s%s is %dx%d, metadata says %d frames of %dx%d in %d rows" % [name, sub, e.sheet,
						img.get_width(), img.get_height(), e.frames, fw, fh, (meta.rows as Array).size()])
			elif sub == "" and baked.has(a):
				var sheet := ex.sheet_image(baked, a, "image")
				if sheet.get_data() != img.get_data():
					out.append("%s: %s differs from a fresh bake" % [name, e.sheet])
		for anchor in meta.anchors:
			var per: Dictionary = meta.anchors[anchor].get(a, {})
			for d in per:
				if (per[d] as Array).size() != int(e.frames):
					out.append("%s %s: anchor %s %s has %d frames, sheet %d" % [name, a, anchor, d, (per[d] as Array).size(), e.frames])
	return out
