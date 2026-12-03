class_name RigFitter
extends RefCounted
## Fits a rig's proportions to its approved reference(s): nudges part centres
## and sizes, bone and hip positions, stances and the reference origin, one
## number at a time, keeping each change that makes the rig's outline overlap
## the reference's better. Changes are kept small (positions within ±2.5 px,
## sizes 0.75–1.3×; parts on the midline stay on it) and pull back toward the hand-measured start, and mirrored
## parts stay symmetric (only the left one is stored), so the rig keeps the
## shape it was measured to have and only its outline is refined.
##
## The rig file's "fit" entry: {"views": [reference indices] (default [0]),
## "freeze": [substrings of parameter names not to change]}.

var base_doc: Dictionary
var style: Dictionary
var id: String
var params: Array = [] # {"path": Array, "v0": float, "lo": float, "hi": float, "step": float, "name": String}
var images: Dictionary = {}
var masks: Array = [] # per view: {"mask": PackedByteArray, "w", "h", "facing", "pose", "ref": int}
var log_lines := PackedStringArray()


func _init(rig: CreatureRigData) -> void:
	base_doc = rig.doc.duplicate(true)
	style = rig.style.duplicate(true)
	id = rig.id
	images = rig._images
	var fit: Dictionary = base_doc.get("fit", {})
	var views: Array = fit.get("views", [0])
	for vi in views:
		var r: Dictionary = rig.references[int(vi)]
		var img: Image = r.image
		var m := PackedByteArray()
		m.resize(img.get_width() * img.get_height())
		for y in img.get_height():
			for x in img.get_width():
				m[y * img.get_width() + x] = 1 if img.get_pixel(x, y).a > 0.5 else 0
		masks.append({"mask": m, "w": img.get_width(), "h": img.get_height(), "facing": str(r.facing),
				"pose": str(r.pose), "ref": int(vi)})
	_collect(fit.get("freeze", []))


func _collect(freeze: Array) -> void:
	var d := base_doc
	for i in (d.get("parts", []) as Array).size():
		var p: Dictionary = d.parts[i]
		var tag := "part%d(%s)" % [i, p.bone]
		# Parts on the midline (not mirrored) stay on it: their left/right
		# coordinate isn't fitted, or the body would turn lopsided.
		var axes := [0, 1, 2] if bool(p.get("mirror", false)) else [0, 2]
		if str(p.get("shape", "ellipsoid")) == "capsule":
			for k in ["from", "to"]:
				for a in axes:
					_pos(["parts", i, k, a], "%s.%s%d" % [tag, k, a], freeze)
			for a in 2:
				_size(["parts", i, "r", a], "%s.r%d" % [tag, a], freeze)
		else:
			for a in axes:
				_pos(["parts", i, "center", a], "%s.c%d" % [tag, a], freeze)
			for a in 3:
				_size(["parts", i, "radii", a], "%s.r%d" % [tag, a], freeze)
	for i in (d.get("bones", []) as Array).size():
		for a in ([0, 1, 2] if bool(d.bones[i].get("mirror", false)) else [0, 2]):
			_pos(["bones", i, "pos", a], "bone:%s.%d" % [d.bones[i].name, a], freeze)
	for i in (d.get("legs", []) as Array).size():
		for a in 3:
			_pos(["legs", i, "hip", a], "leg:%s.hip%d" % [d.legs[i].name, a], freeze)
		for a in 2:
			_pos(["legs", i, "stance", a], "leg:%s.stance%d" % [d.legs[i].name, a], freeze)
	for vi in masks.size():
		var ri: int = masks[vi].ref
		for a in 2:
			# Whole pixels: the frame's feet point is a whole pixel, so the
			# reference origin must be one too for the views to line up.
			_pos(["references", ri, "origin", a], "origin%d.%d" % [ri, a], freeze)
			var p: Dictionary = params[params.size() - 1]
			p.v0 = roundf(float(p.v0))
			p.whole = true
			_set_at(base_doc, p.path, p.v0)


func _frozen(name: String, freeze: Array) -> bool:
	for f in freeze:
		if name.contains(str(f)):
			return true
	return false


func _pos(path: Array, name: String, freeze: Array) -> void:
	if _frozen(name, freeze):
		return
	var v := float(_get_at(base_doc, path))
	params.append({"path": path, "v0": v, "lo": v - 2.5, "hi": v + 2.5, "step": 1.0, "name": name})


func _size(path: Array, name: String, freeze: Array) -> void:
	if _frozen(name, freeze):
		return
	var v := float(_get_at(base_doc, path))
	params.append({"path": path, "v0": v, "lo": v * 0.75, "hi": v * 1.3, "step": 0.5, "name": name})


static func _get_at(d, path: Array):
	var x = d
	for k in path:
		x = x[k]
	return x


static func _set_at(d, path: Array, v) -> void:
	var x = d
	for i in path.size() - 1:
		x = x[path[i]]
	x[path[path.size() - 1]] = v


## Overlap (0..1) of the rig built from `doc` with every fitted view, minus the
## pull toward the start.
func score(doc: Dictionary, values: PackedFloat32Array) -> float:
	var rig := CreatureRigData.new()
	if rig.load_doc(doc, style, id, images) != "":
		return -1.0
	var anim := RigAnimator.new(rig)
	var ren := RigRenderer.new(rig, anim, false)
	var total := 0.0
	for m in masks:
		var pose: RigPose = anim.pose_at(str(m.pose), 0.0) if rig.animations.has(str(m.pose)) else RigPose.solve(rig, {}, {})
		var origin: Vector2 = rig.references[int(m.ref)].origin
		var sil := ren.silhouette(pose, str(m.facing), origin, int(m.w), int(m.h))
		var mask: PackedByteArray = m.mask
		var both := 0
		var either := 0
		for k in sil.size():
			var a := mask[k]
			var b := sil[k]
			if a == 1 or b == 1:
				either += 1
				if a == 1 and b == 1:
					both += 1
		total += float(both) / maxf(float(either), 1.0)
	var reg := 0.0
	for i in params.size():
		var p: Dictionary = params[i]
		var span := maxf(float(p.hi) - float(p.lo), 0.001)
		reg += pow((values[i] - float(p.v0)) / span, 2.0)
	return total / maxf(masks.size(), 1.0) - 0.02 * reg


## Coordinate descent at shrinking steps. Returns the fitted document.
func run(max_sweeps := 3) -> Dictionary:
	var doc := base_doc.duplicate(true)
	var values := PackedFloat32Array()
	for p in params:
		values.append(float(p.v0))
	var best := score(doc, values)
	log_lines.append("start %.4f with %d parameters" % [best, params.size()])
	for scale in [1.0, 0.5, 0.25]:
		for sweep in max_sweeps:
			var improved := false
			for i in params.size():
				var p: Dictionary = params[i]
				var step: float = 1.0 if p.get("whole", false) else float(p.step) * scale
				for dir in [1.0, -1.0]:
					var v: float = clampf(values[i] + dir * step, float(p.lo), float(p.hi))
					if is_equal_approx(v, values[i]):
						continue
					var old := values[i]
					values[i] = v
					_set_at(doc, p.path, snappedf(v, 0.05))
					var s := score(doc, values)
					if s > best + 0.0005:
						best = s
						improved = true
						break
					values[i] = old
					_set_at(doc, p.path, snappedf(old, 0.05))
			log_lines.append("step %.2f sweep %d: %.4f" % [scale, sweep, best])
			if not improved:
				break
	for i in params.size():
		var p: Dictionary = params[i]
		if absf(values[i] - float(p.v0)) > 0.01:
			log_lines.append("  %s: %.2f -> %.2f" % [p.name, p.v0, values[i]])
	return doc
