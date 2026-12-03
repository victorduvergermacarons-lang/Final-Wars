class_name RigMatcher
extends RefCounted
## Matches a rig and its animations to existing sprite sheets (the wolf's old
## in-game art), frame by frame, in the facings those sheets have. The rig
## file's "match" entry names them:
##   "match": {"rows": ["sw", "se", "nw", "ne"], "sheets": {anim: "res://….png"}}
## (sheets without shadow or effects, one row per facing in "rows" order, the
## rig's frame size; the animations must have the same frame counts.)
##
## Score: for every frame of every matched animation in every facing, the
## pixels that differ: covered in one and not the other, or covered in both but
## a different colour. Lower is better.
##
## Passes (each keeps a change only if the difference goes down):
##   "shapes":   the solids' centres and sizes, and each facing's whole-pixel
##               placement (rig "view_offsets");
##   "anim":     per frame, the pose channels (body, spine, neck, head, jaw,
##               ears, tail, feet), added on top of the animation's own tracks
##               as "per_frame" values, fitted to that frame's 4 views at once;
##   "skeleton": bone positions, leg lengths, hips and stances.
## Searching compares outlines only (fast, 2×2 samples a pixel); the full score
## counts colours too.

const POSE_CHANNELS := {
	"body.x": 1.5, "body.y": 1.0, "body.z": 1.5, "body.pitch": 8.0, "body.roll": 10.0, "body.yaw": 8.0,
	"spine.pitch": 6.0, "chest.pitch": 6.0, "neck.pitch": 8.0, "neck.yaw": 8.0,
	"head.pitch": 8.0, "head.yaw": 8.0, "jaw.pitch": 10.0, "ear_l.pitch": 15.0, "ear_r.pitch": 15.0,
	"tail1.pitch": 12.0, "tail1.yaw": 12.0, "tail2.pitch": 12.0, "tail3.pitch": 12.0,
	"front_l.fx": 1.5, "front_l.fy": 1.0, "front_l.fz": 1.5,
	"front_r.fx": 1.5, "front_r.fy": 1.0, "front_r.fz": 1.5,
	"hind_l.fx": 1.5, "hind_l.fy": 1.0, "hind_l.fz": 1.5,
	"hind_r.fx": 1.5, "hind_r.fy": 1.0, "hind_r.fz": 1.5,
	"legs_body": 0.25,
}

var id := ""
var doc: Dictionary
var style: Dictionary
var images: Dictionary = {}
var rows: Array = []
var fw := 64
var fh := 64
## anim -> dir -> Array of {"mask": PackedByteArray, "img": Image}
var targets: Dictionary = {}
var log_lines := PackedStringArray()
## Samples per pixel per axis while searching.
var search_ss := 2
## Which try this is: shuffles the parameter order and picks which half of the
## frames the rig passes sample, so a repeated pass isn't the same search.
var variation := 0


func _init(rig: CreatureRigData) -> void:
	id = rig.id
	doc = rig.doc.duplicate(true)
	style = rig.style.duplicate(true)
	images = rig._images
	fw = rig.frame_size.x
	fh = rig.frame_size.y
	var m: Dictionary = doc.get("match", {})
	rows = m.get("rows", ["sw", "se", "nw", "ne"])
	var sheets: Dictionary = m.get("sheets", {})
	for a in sheets:
		var img := CreatureRigData.load_png(ProjectSettings.globalize_path(str(sheets[a])))
		if img == null:
			push_error("Match sheet missing: %s" % sheets[a])
			continue
		var n := img.get_width() / fw
		var per := {}
		for r in rows.size():
			var frames: Array = []
			for i in n:
				var f := img.get_region(Rect2i(i * fw, r * fh, fw, fh))
				var mask := PackedByteArray()
				mask.resize(fw * fh)
				for y in fh:
					for x in fw:
						mask[y * fw + x] = 1 if f.get_pixel(x, y).a > 0.5 else 0
				frames.append({"mask": mask, "img": f})
			per[rows[r]] = frames
		targets[str(a)] = per


func build(d: Dictionary, with_refs := false) -> Array:
	var rig := CreatureRigData.new()
	rig.load_doc(d, style, id, images)
	var an := RigAnimator.new(rig)
	var ren := RigRenderer.new(rig, an, with_refs)
	if not with_refs:
		ren.ss = search_ss
	return [rig, an, ren]


# --- Scores ------------------------------------------------------------------------

## Outline difference of one frame over every matched facing.
func frame_outline(b: Array, a: String, i: int) -> int:
	var an: RigAnimator = b[1]
	var ren: RigRenderer = b[2]
	var pose := an.frame_pose(a, i)
	var total := 0
	for d in rows:
		var sil := ren.silhouette(pose, d, ren.origin_for(d), fw, fh)
		var mask: PackedByteArray = targets[a][d][i].mask
		for k in sil.size():
			if sil[k] != mask[k]:
				total += 1
	return total


## Outline difference summed over `frames` ([[anim, i], ...]).
func outline_sum(d: Dictionary, frames: Array) -> int:
	var b := build(d)
	var t := 0
	for f in frames:
		t += frame_outline(b, str(f[0]), int(f[1]))
	return t


## The full score: outline and colour differences, per animation and in all.
func full_score(d: Dictionary) -> Dictionary:
	var b := build(d, true)
	var an: RigAnimator = b[1]
	var ren: RigRenderer = b[2]
	var out := {"outline": 0, "colour": 0, "total": 0, "frames": 0, "per_anim": {}}
	for a in targets:
		var pa := {"outline": 0, "colour": 0, "frames": 0}
		var n: int = (targets[a][rows[0]] as Array).size()
		for i in n:
			var pose := an.frame_pose(a, i)
			for dname in rows:
				var body: Image = ren.render(pose, dname, pose.blink, false).body
				var tg: Image = targets[a][dname][i].img
				for y in fh:
					for x in fw:
						var p := body.get_pixel(x, y)
						var q := tg.get_pixel(x, y)
						var pa_on := p.a > 0.5
						var qa_on := q.a > 0.5
						if pa_on != qa_on:
							pa.outline += 1
						elif pa_on and p.to_rgba32() != q.to_rgba32():
							pa.colour += 1
				pa.frames += 1
		out.per_anim[a] = pa
		out.outline += pa.outline
		out.colour += pa.colour
		out.frames += pa.frames
	out.total = out.outline + out.colour
	return out


static func describe(s: Dictionary) -> String:
	var parts := PackedStringArray()
	for a in s.per_anim:
		var p: Dictionary = s.per_anim[a]
		parts.append("%s %.0f" % [a, float(p.outline + p.colour) / maxf(p.frames, 1)])
	return "total %d (outline %d, colour %d) = %.1f px per frame [%s]" % [s.total, s.outline, s.colour,
			float(s.total) / maxf(s.frames, 1), ", ".join(parts)]


## A spread of frames for the shape and skeleton passes (every other frame,
## the even ones or the odd ones by `variation`).
func sample_frames() -> Array:
	var out: Array = []
	for a in targets:
		var n: int = (targets[a][rows[0]] as Array).size()
		for i in range(variation % 2, n, 2):
			out.append([a, i])
	return out


func _shuffled(arr: Array) -> Array:
	if variation == 0:
		return arr
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + variation
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out


# --- Passes ---------------------------------------------------------------------------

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


## Shape (or skeleton) parameters: [{"path", "v0", "lo", "hi", "step", "whole"}]
func _params(kind: String) -> Array:
	var ps: Array = []
	var d := doc
	if kind == "shapes":
		for i in (d.get("parts", []) as Array).size():
			var p: Dictionary = d.parts[i]
			var axes := [0, 1, 2] if bool(p.get("mirror", false)) else [0, 2]
			if str(p.get("shape", "ellipsoid")) == "capsule":
				for k in ["from", "to"]:
					for a in axes:
						ps.append(_pos(["parts", i, k, a]))
				for a in 2:
					ps.append(_size(["parts", i, "r", a]))
			else:
				for a in axes:
					ps.append(_pos(["parts", i, "center", a]))
				for a in 3:
					ps.append(_size(["parts", i, "radii", a]))
		if not d.has("view_offsets"):
			d["view_offsets"] = {}
		for r in rows:
			if not d.view_offsets.has(r):
				d.view_offsets[r] = [0, 0]
			for a in 2:
				var e := _pos(["view_offsets", r, a])
				e.whole = true
				e.lo = float(e.v0) - 8.0
				e.hi = float(e.v0) + 8.0
				ps.append(e)
	else:
		for i in (d.get("bones", []) as Array).size():
			for a in ([0, 1, 2] if bool(d.bones[i].get("mirror", false)) else [0, 2]):
				ps.append(_pos(["bones", i, "pos", a]))
		for i in (d.get("legs", []) as Array).size():
			for a in 3:
				ps.append(_pos(["legs", i, "hip", a]))
			for a in 2:
				ps.append(_pos(["legs", i, "stance", a]))
			for a in (d.legs[i].lengths as Array).size():
				ps.append(_size(["legs", i, "lengths", a]))
	return ps


func _pos(path: Array) -> Dictionary:
	var v := float(_get_at(doc, path))
	return {"path": path, "v0": v, "lo": v - 3.0, "hi": v + 3.0, "step": 1.0, "whole": false}


func _size(path: Array) -> Dictionary:
	var v := float(_get_at(doc, path))
	return {"path": path, "v0": v, "lo": v * 0.6, "hi": v * 1.6, "step": maxf(v * 0.2, 0.3), "whole": false}


## Coordinate descent on shape or skeleton parameters, outline over sampled frames.
func pass_rig(kind: String, sweeps := 2) -> void:
	var ps := _shuffled(_params(kind))
	var frames := sample_frames()
	var d := doc.duplicate(true)
	var best := float(outline_sum(d, frames))
	var start := best
	for scale in [1.0, 0.5, 0.25]:
		for _s in sweeps:
			var improved := false
			for p in ps:
				var cur := float(_get_at(d, p.path))
				var step: float = 1.0 if p.whole else float(p.step) * scale
				if p.whole and scale < 1.0:
					continue
				for dir in [1.0, -1.0]:
					var v: float = clampf(cur + dir * step, float(p.lo), float(p.hi))
					if is_equal_approx(v, cur):
						continue
					_set_at(d, p.path, int(v) if p.whole else snappedf(v, 0.05))
					var s := float(outline_sum(d, frames)) + _reg(p, v)
					if s < best - 0.5:
						best = s
						cur = v
						improved = true
						break
					_set_at(d, p.path, int(cur) if p.whole else snappedf(cur, 0.05))
			if not improved:
				break
	log_lines.append("%s pass: sampled outline %d -> %d" % [kind, int(start), int(best)])
	doc = d


func _reg(p: Dictionary, v: float) -> float:
	var span := maxf(float(p.hi) - float(p.lo), 0.001)
	return 40.0 * pow((v - float(p.v0)) / span, 2.0)


## Fits each frame's pose: per-frame values of POSE_CHANNELS on top of the
## animation's tracks, searched frame by frame against its 4 views.
func pass_anim(sweeps := 2) -> void:
	var d := doc.duplicate(true)
	var before := 0
	var after := 0
	for a in targets:
		var anim: Dictionary = d.animations[a]
		anim["no_springs"] = true
		if not anim.has("tracks"):
			anim["tracks"] = {}
		var n: int = (targets[a][rows[0]] as Array).size()
		var tracks: Dictionary = anim.tracks
		for c in POSE_CHANNELS:
			var tr = tracks.get(c, null)
			if tr == null:
				tr = {}
			elif tr is Array:
				tr = {"keys": tr}
			elif tr is float or tr is int:
				tr = {"keys": [[0, float(tr)]]}
			if not tr.has("per_frame") or (tr.per_frame as Array).size() != n:
				var pf: Array = []
				pf.resize(n)
				pf.fill(0.0)
				tr["per_frame"] = pf
			tracks[c] = tr
		for i in n:
			var b := build(d)
			var best := float(frame_outline(b, a, i))
			before += int(best)
			for scale in [1.0, 0.5, 0.25]:
				for _s in sweeps:
					var improved := false
					for c in _shuffled(POSE_CHANNELS.keys()):
						var pf: Array = tracks[c].per_frame
						var cur := float(pf[i])
						var step: float = float(POSE_CHANNELS[c]) * scale
						for dir in [1.0, -1.0]:
							var v: float = cur + float(dir) * step
							if c == "legs_body":
								v = clampf(v, 0.0, 1.0)
							pf[i] = snappedf(v, 0.01)
							var s := float(frame_outline(build(d), a, i)) + _pose_reg(c, v, pf, i)
							if s < best - 0.5:
								best = s
								cur = v
								improved = true
								break
							pf[i] = snappedf(cur, 0.01)
					if not improved:
						break
			after += int(best)
		log_lines.append("anim %s: frames fitted" % a)
	log_lines.append("anim pass: outline %d -> %d (with the pull toward smooth poses)" % [before, after])
	doc = d


## A small pull toward 0 and toward the neighbouring frames, so poses stay
## sensible where the outline doesn't care.
func _pose_reg(c: String, v: float, pf: Array, i: int) -> float:
	var unit := float(POSE_CHANNELS[c])
	var r := 0.4 * pow(v / (unit * 6.0), 2.0)
	var nb := 0.0
	var cnt := 0
	if i > 0:
		nb += float(pf[i - 1])
		cnt += 1
	if i + 1 < pf.size():
		nb += float(pf[i + 1])
		cnt += 1
	if cnt > 0:
		r += 0.3 * pow((v - nb / cnt) / (unit * 4.0), 2.0)
	return r


## Facings the old sheets don't have get the average placement of their two
## neighbours.
func fill_view_offsets() -> void:
	var vo: Dictionary = doc.get("view_offsets", {})
	var pairs := {"s": ["sw", "se"], "e": ["se", "ne"], "n": ["ne", "nw"], "w": ["nw", "sw"]}
	for k in pairs:
		var a: Array = vo.get(pairs[k][0], [0, 0])
		var b: Array = vo.get(pairs[k][1], [0, 0])
		vo[k] = [roundi((float(a[0]) + float(b[0])) * 0.5), roundi((float(a[1]) + float(b[1])) * 0.5)]
	doc["view_offsets"] = vo


## A side-by-side picture: old frame | new frame | difference, for one facing of
## every matched animation (every frame), enlarged.
func compare_image(d: Dictionary, dname: String, k := 3) -> Image:
	var b := build(d, true)
	var an: RigAnimator = b[1]
	var ren: RigRenderer = b[2]
	var maxn := 1
	for a in targets:
		maxn = maxi(maxn, (targets[a][dname] as Array).size())
	var out := Image.create_empty(maxn * fw * k, targets.size() * 3 * fh * k, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.55, 0.62, 0.45))
	var row := 0
	for a in targets:
		var n: int = (targets[a][dname] as Array).size()
		for i in n:
			var pose := an.frame_pose(a, i)
			var body: Image = ren.render(pose, dname, pose.blink, false).body
			var tg: Image = targets[a][dname][i].img
			var diff := Image.create_empty(fw, fh, false, Image.FORMAT_RGBA8)
			for y in fh:
				for x in fw:
					var p := body.get_pixel(x, y).a > 0.5
					var q := tg.get_pixel(x, y).a > 0.5
					if p and q:
						diff.set_pixel(x, y, Color(0.35, 0.35, 0.35) if body.get_pixel(x, y).to_rgba32() == tg.get_pixel(x, y).to_rgba32() else Color(0.95, 0.8, 0.2))
					elif q:
						diff.set_pixel(x, y, Color(0.2, 0.5, 1.0))
					elif p:
						diff.set_pixel(x, y, Color(1.0, 0.25, 0.2))
			var j := 0
			for img in [tg, body, diff]:
				var big := (img as Image).duplicate() as Image
				big.resize(fw * k, fh * k, Image.INTERPOLATE_NEAREST)
				out.blend_rect(big, Rect2i(0, 0, fw * k, fh * k), Vector2i(i * fw * k, (row * 3 + j) * fh * k))
				j += 1
		row += 1
	return out
