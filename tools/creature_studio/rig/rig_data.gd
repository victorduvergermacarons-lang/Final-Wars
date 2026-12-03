class_name CreatureRigData
extends RefCounted
## One creature's rig, read from `content/creatures/rigs/<id>.json` (plus the shared
## `_style.json`): bones, IK legs, the solids drawn on them, colour ramps, the
## approved reference it is matched to, and its animations. Everything the
## creature tool draws comes from here; the code is shared by all creatures.
##
## Coordinates: creature space is (forward, left, up) in "true pixels", where one
## tile is 22.63 px along a grid axis, so a body drawn on screen keeps the game's
## 2:1 projection (RigRenderer.project). The origin is on the ground between the
## feet, and it lands on the frame's feet point.
##
## Names ending in "_l" with "mirror": true get a right-side copy ("_r") with the
## left coordinate negated, so symmetric parts are written once.

const RIG_DIR := "res://content/creatures/rigs/"

var id := ""
var path := ""
var doc: Dictionary = {}
var style: Dictionary = {}

var frame_size := Vector2i(64, 64)
var feet := Vector2(32, 46)
## Facing -> whole-pixel shift of where the creature is drawn in its frame.
var view_offsets: Dictionary = {}
## Body size factor (1 = the reference's own size); applied to every length.
var scale := 1.0

## Material name -> {"ramp": Array[Color] dark to light, "unlit": bool, "base": float}
var materials: Dictionary = {}
## Reference colour (Color.to_html(false)) -> [material, ramp index]
var palette_map: Dictionary = {}

## FK bones in parent-first order: {"name", "parent", "pos": Vector3, "rot": Vector3 (pitch, yaw, roll, degrees)}
var bones: Array = []
var bone_index: Dictionary = {}
## IK legs: {"name", "root" (bone), "hip": Vector3, "lengths": Array[float],
##   "kind": "front"|"hind"|"splay", "stance": Vector2 (forward, left on the ground),
##   "paw": float (paw length), "knee": 1 forward / -1 back}
var legs: Array = []
## Solids: {"bone", "center": Vector3, "radii": Vector3, "rot": Vector3, "material", "id"}
var parts: Array = []
## Smooth groups: name -> part ids whose normals blend where they overlap (one
## surface, e.g. the torso), set with "smooth" on ellipsoid parts.
var smooth_groups: Dictionary = {}
## Small spheres on a bone that recolour the surface: {"bone", "center", "radius", "material", "blink"}
var marks: Array = []
## Spring chains (tails, ears, gills): {"bones": [...], "stiffness", "damping", "gain", "axis_gain": Vector3}
var springs: Array = []
## Named points on bones written per frame: {"name": {"bone", "pos": Vector3}}
var anchors: Dictionary = {}
## Reference images: {"image": Image, "facing": String, "origin": Vector2, "path": String, "rect": Rect2i}
var references: Array = []
var animations: Dictionary = {}
## Channel groups: name -> [[channel, weight], ...]
var groups: Dictionary = {}
## Palette swaps (e.g. the Iron Wolf): name -> {material: [colours]}
var variants: Dictionary = {}
## Reference images loaded so far, by path (shared with rebuilt copies).
var _images: Dictionary = {}


static func load_id(creature_id: String) -> CreatureRigData:
	var d := CreatureRigData.new()
	var err := d.load_file(RIG_DIR + creature_id + ".json")
	if err != "":
		push_error(err)
		return null
	return d


## The creature ids that have a rig file.
static func list_ids() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(RIG_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".json") and not f.begins_with("_"):
			out.append(f.get_basename())
	out.sort()
	return out


func load_file(p: String) -> String:
	path = p
	if not FileAccess.file_exists(p):
		return "Creature rig not found: " + p
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not parsed is Dictionary:
		return "Creature rig is not valid JSON: " + p
	var st := {}
	var style_path := p.get_base_dir().path_join("_style.json")
	if FileAccess.file_exists(style_path):
		var s = JSON.parse_string(FileAccess.get_file_as_string(style_path))
		if s is Dictionary:
			st = s
	return load_doc(parsed, st, p.get_file().get_basename())


## Builds the rig from an already-parsed document (the fitter edits a copy and
## rebuilds). `images` reuses reference images already loaded.
func load_doc(d: Dictionary, base_style: Dictionary, default_id := "", images: Dictionary = {}) -> String:
	doc = d
	style = base_style
	_images = images
	if doc.has("style"):
		style = _merge(style, doc.style)
	id = str(doc.get("id", default_id))
	frame_size = _v2i(doc.get("frame", [64, 64]))
	feet = _v2(doc.get("feet", [32, 46]))
	view_offsets.clear()
	var vo: Dictionary = doc.get("view_offsets", {})
	for dk in vo:
		view_offsets[str(dk)] = Vector2i(int(vo[dk][0]), int(vo[dk][1]))
	scale = float(doc.get("scale", 1.0))
	_read_materials()
	_read_bones()
	_read_legs()
	_read_parts()
	_read_marks()
	for s in doc.get("springs", []):
		springs.append({"bones": s.get("bones", []), "stiffness": float(s.get("stiffness", 120.0)),
				"damping": float(s.get("damping", 10.0)), "gain": float(s.get("gain", 1.0)),
				"axes": _v3(s.get("axes", [1, 1, 0])), "limit": float(s.get("limit", 40.0))})
		if bool(s.get("mirror", false)):
			var r: Dictionary = springs[-1].duplicate(true)
			r.bones = (r.bones as Array).map(func(b): return _mirror_name(str(b)))
			springs.append(r)
	for n in doc.get("anchors", {}):
		var a: Dictionary = doc.anchors[n]
		anchors[n] = {"bone": str(a.bone), "pos": _v3(a.get("pos", [0, 0, 0])) * scale}
	groups = doc.get("groups", {})
	animations = doc.get("animations", {})
	variants = doc.get("variants", {})
	return _read_references()


func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	for k in b:
		if out.get(k) is Dictionary and b[k] is Dictionary:
			out[k] = _merge(out[k], b[k])
		else:
			out[k] = b[k]
	return out


func _read_materials() -> void:
	var src: Dictionary = doc.get("materials", {})
	for name in src:
		var m: Dictionary = src[name]
		var ramp: Array[Color] = []
		for c in m.get("ramp", []):
			ramp.append(Color.html(str(c)))
		materials[name] = {"ramp": ramp, "unlit": bool(m.get("unlit", false)),
				"base": float(m.get("base", (ramp.size() - 1) * 0.5)),
				"glow": bool(m.get("glow", false))}
		for i in ramp.size():
			var key := ramp[i].to_html(false)
			if not palette_map.has(key):
				palette_map[key] = [name, i]
	# Explicit reference colour -> [material, index] entries win.
	var pm: Dictionary = doc.get("palette_map", {})
	for k in pm:
		palette_map[Color.html(k).to_html(false)] = pm[k]


func _read_bones() -> void:
	for b in doc.get("bones", []):
		_add_bone(b)
		if bool(b.get("mirror", false)):
			_add_bone(_mirror_dict(b, ["pos"], ["rot"]))


func _add_bone(b: Dictionary) -> void:
	var e := {"name": str(b.name), "parent": str(b.get("parent", "")),
			"pos": _v3(b.get("pos", [0, 0, 0])) * scale, "rot": _v3(b.get("rot", [0, 0, 0]))}
	bone_index[e.name] = bones.size()
	bones.append(e)


func _read_legs() -> void:
	for l in doc.get("legs", []):
		_add_leg(l)
		if bool(l.get("mirror", false)):
			var m := _mirror_dict(l, ["hip"], [])
			m["stance"] = [float(l.stance[0]), -float(l.stance[1])]
			_add_leg(m)


func _add_leg(l: Dictionary) -> void:
	var lengths: Array = []
	for x in l.get("lengths", [6, 6]):
		lengths.append(float(x) * scale)
	var st: Array = l.get("stance", [0, 0])
	legs.append({"name": str(l.name), "root": str(l.root), "hip": _v3(l.hip) * scale,
			"lengths": lengths, "kind": str(l.get("kind", "front")),
			"stance": Vector2(float(st[0]), float(st[1])) * scale,
			"paw": float(l.get("paw", 2.0)) * scale, "knee": float(l.get("knee", -1.0)),
			"phase": float(l.get("phase", 0.0)), "side": -1.0 if str(l.name).ends_with("_r") else 1.0,
			"ankle": float(l.get("ankle", 1.0)) * scale,
			"end": str(l.get("end", "hind" if str(l.get("kind", "front")) == "hind" else "front"))})


func _read_parts() -> void:
	for p in doc.get("parts", []):
		_add_part(p)
		if bool(p.get("mirror", false)):
			_add_part(_mirror_dict(p, ["center", "from", "to"], ["rot"]))


func _add_part(p: Dictionary) -> void:
	var mat := str(p.get("material", doc.get("default_material", "body")))
	var bone := str(p.bone)
	var shape := str(p.get("shape", "ellipsoid"))
	if shape == "capsule":
		# A tapered limb: a row of spheres from "from" to "to", radius r0 -> r1,
		# optionally flattened sideways (radii scaled by "squash" [f, l, u]).
		var a := _v3(p.from) * scale
		var b := _v3(p.to) * scale
		var r: Array = p.get("r", [1, 1])
		var r0 := float(r[0]) * scale
		var r1 := float(r[1]) * scale
		var squash := _v3(p.get("squash", [1, 1, 1]))
		var n := maxi(2, ceili(a.distance_to(b) / maxf(minf(r0, r1) * 0.6, 0.25)) + 1)
		var rot := _v3(p.get("rot", [0, 0, 0]))
		for i in n:
			var k := float(i) / float(n - 1)
			var rad := lerpf(r0, r1, k)
			var radii := Vector3(rad, rad, rad) * squash
			# The tube's direction in the sphere's unit coordinates: the
			# renderer gives these spheres the smooth normal of the tube, not
			# the bumps of a row of balls.
			var axis := (RigPose.euler(rot.x, rot.y, rot.z).inverse() * (b - a)) / radii
			parts.append({"bone": bone, "center": a.lerp(b, k), "radii": radii, "rot": rot,
					"material": mat, "id": parts.size(), "group": str(p.get("name", bone)),
					"axis": axis.normalized() if axis.length() > 0.0001 else Vector3.ZERO,
					"cap": -1 if i == 0 else (1 if i == n - 1 else 0), "smooth": ""})
		return
	var smooth := str(p.get("smooth", ""))
	parts.append({"bone": bone, "center": _v3(p.get("center", [0, 0, 0])) * scale,
			"radii": _v3(p.get("radii", [1, 1, 1])) * scale, "rot": _v3(p.get("rot", [0, 0, 0])),
			"material": mat, "id": parts.size(), "group": str(p.get("name", bone)), "axis": Vector3.ZERO,
			"cap": 0, "smooth": smooth})
	if smooth != "":
		if not smooth_groups.has(smooth):
			smooth_groups[smooth] = []
		smooth_groups[smooth].append(parts.size() - 1)


func _read_marks() -> void:
	for m in doc.get("marks", []):
		_add_mark(m)
		if bool(m.get("mirror", false)):
			_add_mark(_mirror_dict(m, ["center"], []))


func _add_mark(m: Dictionary) -> void:
	marks.append({"bone": str(m.bone), "center": _v3(m.center) * scale, "radius": float(m.get("radius", 1.0)) * scale,
			"radii": _v3(m.get("radii", [m.get("radius", 1.0), m.get("radius", 1.0), m.get("radius", 1.0)])) * scale,
			"material": str(m.material), "index": m.get("index", null), "blink": str(m.get("blink", "")),
			"name": str(m.get("name", ""))})


func _read_references() -> String:
	for r in doc.get("references", []):
		var p := str(r.image)
		var img: Image = _images[p].duplicate() if _images.has(p) else load_png(p)
		if img != null:
			_images[p] = img.duplicate()
		if img == null:
			return "Reference image not found: " + p
		if r.has("rect"):
			var rc: Array = r.rect
			img = img.get_region(Rect2i(int(rc[0]), int(rc[1]), int(rc[2]), int(rc[3])))
		if bool(r.get("flip", false)):
			img.flip_x()
		var facing := str(r.get("facing", "se"))
		# "origin": "view" = where the rig draws that facing (feet + view offset):
		# for frames cut from sheets drawn at the rig's own frame size.
		var org: Vector2 = feet + Vector2(view_offsets.get(facing, Vector2i.ZERO)) if str(r.get("origin", "")) == "view" \
				else _v2(r.get("origin", [img.get_width() * 0.5, img.get_height() * 0.8]))
		references.append({"image": img, "facing": facing, "origin": org,
				"path": p, "use_colours": bool(r.get("colours", true)), "pose": str(r.get("pose", "idle"))})
	return ""


## A PNG read straight from disk (no import step), as RGBA8; null if missing.
static func load_png(p: String) -> Image:
	if not FileAccess.file_exists(p):
		return null
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(p)) != OK:
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


## The right-side copy of a left-side entry: names "_l" -> "_r", the left
## coordinate of `vec_keys` negated, yaw and roll of `rot_keys` negated.
func _mirror_dict(d: Dictionary, vec_keys: Array, rot_keys: Array) -> Dictionary:
	var m := d.duplicate(true)
	m.erase("mirror")
	for k in ["name", "bone", "parent", "root"]:
		if m.has(k):
			m[k] = _mirror_name(str(m[k]))
	for k in vec_keys:
		if m.has(k):
			var v: Array = m[k]
			m[k] = [v[0], -float(v[1]), v[2]]
	for k in rot_keys:
		if m.has(k):
			var v: Array = m[k]
			m[k] = [v[0], -float(v[1]), -float(v[2])]
	return m


static func _mirror_name(n: String) -> String:
	if n.ends_with("_l"):
		return n.substr(0, n.length() - 2) + "_r"
	if n.contains("_l."):
		return n.replace("_l.", "_r.")
	return n


func style_value(key: String, default = null):
	return style.get(key, default)


## Animation names in file order.
func animation_names() -> PackedStringArray:
	var out := PackedStringArray()
	for k in animations:
		out.append(str(k))
	return out


func anim(name: String) -> Dictionary:
	return animations.get(name, {})


func frame_count(name: String) -> int:
	return int(anim(name).get("frames", 1))


func fps(name: String) -> float:
	return float(anim(name).get("fps", 10.0))


func loops(name: String) -> bool:
	return bool(anim(name).get("loop", false))


static func _v3(a) -> Vector3:
	if a is Vector3:
		return a
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _v2(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func _v2i(a) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))
