class_name RigRenderer
extends RefCounted
## Draws a posed rig onto the pixel grid, in one of the 8 facings.
##
## Projection: the game's own 2:1 view. A grid axis is (16, 8) art px per tile on
## screen, so in true px (22.63 per tile) world X/Y map to screen with 0.7071 and
## 0.3536, and height with 0.8660 (a 30° camera). SE faces grid +x, S faces
## grid (+x, +y) (straight down the screen), and so on, 45° apart: every facing
## lines up with the grid by construction.
##
## Colours: every surface point takes its colour from the approved reference.
## The point is found where it sat in the reference's pose and facing; if the
## reference shows it, that pixel's colour (a material and a ramp step) is used,
## else the mirror point's on the other side, else the solid's own material. The
## step is then moved by how much more or less light the point gets now than in
## the reference (a fixed light from above, slightly toward the camera), so the
## reference view reproduces the reference and other views are lit the same way.
##
## Pixels: 4×4 samples per pixel; a pixel is filled when at least half its
## samples hit the body, and takes the most common colour among them (no blended
## colours). Single stray pixels are removed and pinholes filled.

const SX := 0.70710678
const SY := 0.35355339
const SZ := 0.86602540
const DX := 0.61237244
const DZ := 0.5
const DIRS := ["se", "s", "sw", "w", "nw", "n", "ne", "e"]
## The sheet row order (the hero's).
const ROW_ORDER := ["sw", "se", "nw", "ne", "s", "e", "n", "w"]

var rig: CreatureRigData
var ss := 4 # samples per pixel per axis
var light := Vector3(0, 0, 1)
var tone_gain := 2.0
## How much of a step the light must change before a pixel changes step (0.5 = plain rounding).
var tone_deadzone := 0.7
## At most this many ramp steps away from the reference's colour, so a creature
## lying on its side or seen from behind keeps its own colours.
var max_shift := 1.0
var shadow_color := Color8(21, 29, 40)
var shadow_alpha := 0.42
var shadow_soft := 0.45
var min_cover := 0.5
## Debugging: colour each pixel by where its colour came from (green the
## reference, blue its mirror point, red the solid's own material, yellow a mark).
var debug_source := false
var debug_mirror_only := false
var profile := false
var prof := {}
## Active palette swap (rig "variants" name) or "".
var variant := ""

var _refs: Array = [] # prepared references: {"facing", "zbuf", "w", "h", "img", "origin", "parts": [{A, o, N}], "rest": [{L (unit->creature), n (normal matrix creature)}]}
var _palette_ints: Dictionary = {}
var _fallback: Dictionary = {} # part id -> {"mat", "idx", "lit"} # material -> PackedInt32Array of RGBA8 ints (after variant)


func _init(r: CreatureRigData, animator: RigAnimator = null, with_references := true) -> void:
	rig = r
	var st := rig.style
	ss = int(st.get("supersample", 4))
	var l: Dictionary = st.get("light", {})
	light = _light_dir(float(l.get("toward_camera", 0.45)), float(l.get("up", 0.85)), float(l.get("right", -0.3)))
	tone_gain = float(st.get("tone_gain", 2.0))
	tone_deadzone = float(st.get("tone_deadzone", 0.7))
	max_shift = float(st.get("max_shift", 1.0))
	var sh: Dictionary = st.get("shadow", {})
	shadow_color = Color.html(str(sh.get("color", "#151d28")))
	shadow_alpha = float(sh.get("alpha", 0.42))
	shadow_soft = float(sh.get("soft", 0.45))
	min_cover = float(st.get("min_cover", 0.5))
	set_variant("")
	if not with_references:
		return
	if animator == null:
		animator = RigAnimator.new(rig)
	_prepare_references(animator)


func set_variant(name: String) -> void:
	variant = name
	_palette_ints.clear()
	var swap: Dictionary = rig.variants.get(name, {}) if name != "" else {}
	for m in rig.materials:
		var ramp: Array = rig.materials[m].ramp
		if swap.has(m):
			ramp = []
			for c in swap[m]:
				ramp.append(Color.html(str(c)))
		var ints := PackedInt32Array()
		for c in ramp:
			ints.append((c as Color).to_rgba32())
		_palette_ints[m] = ints


static func _light_dir(cam: float, up: float, right: float) -> Vector3:
	var v := Vector3(DX, DX, DZ) * cam + Vector3(-SY, -SY, SZ) * up + Vector3(SX, -SX, 0) * right
	return v.normalized()


static func facing_angle(dir: String) -> float:
	return DIRS.find(dir) * PI / 4.0


## Creature (forward, left, up) -> world (grid x, grid y, up) for a facing.
static func facing_basis(dir: String) -> Basis:
	var a := facing_angle(dir)
	return Basis(Vector3(cos(a), sin(a), 0), Vector3(sin(a), -cos(a), 0), Vector3(0, 0, 1))


## World -> screen (x right, y down, depth toward the camera), as a Basis.
static func screen_basis() -> Basis:
	return Basis(Vector3(SX, SY, DX), Vector3(-SX, SY, DX), Vector3(0, -SZ, DZ))


## A creature-space point on screen, relative to the feet point (x right, y down).
static func project(dir: String, p: Vector3) -> Vector2:
	var s := screen_basis() * (facing_basis(dir) * p)
	return Vector2(s.x, s.y)


## Unit sphere -> creature space for each solid in `pose`: [Transform3D] per part.
func _part_transforms(pose: RigPose) -> Array:
	var out: Array = []
	for p in rig.parts:
		var bt: Transform3D = pose.bones.get(p.bone, Transform3D.IDENTITY)
		var sc: Vector3 = pose.scales.get(p.bone, Vector3.ONE)
		var rot: Vector3 = p.rot
		var local := Transform3D(RigPose.euler(rot.x, rot.y, rot.z).scaled_local(p.radii), p.center)
		var scale_t := Transform3D(Basis.from_scale(sc), Vector3.ZERO)
		out.append(bt * scale_t * local)
	return out


func _prepare_references(animator: RigAnimator) -> void:
	for r in rig.references:
		var img: Image = r.image
		var w := img.get_width()
		var h := img.get_height()
		var pose_name := str(r.pose)
		var pose: RigPose = animator.frame_pose(pose_name, 0) if rig.animations.has(pose_name) else RigPose.solve(rig, {}, {})
		var parts := _part_transforms(pose)
		var fb := facing_basis(r.facing)
		var sb := screen_basis()
		var origin: Vector2 = r.origin
		var zbuf := PackedFloat32Array()
		zbuf.resize(w * ss * h * ss)
		zbuf.fill(-1.0e9)
		var prep: Array = []
		for i in parts.size():
			var t: Transform3D = parts[i]
			var a: Basis = sb * fb * t.basis
			var o: Vector3 = sb * (fb * t.origin) + Vector3(origin.x, origin.y, 0)
			prep.append(_prep_part(a, o, fb, t))
			_splat_depth(a, o, zbuf, PackedInt32Array(), -1, w, h)
		_refs.append({"facing": r.facing, "fb": fb, "zbuf": zbuf, "w": w, "h": h, "img": img, "origin": origin,
				"parts": prep, "use": bool(r.use_colours)})
	_part_fallbacks()


## For every solid, the colour the reference mostly gives it (material, mean ramp
## step and how lit those points were there), from points spread over its
## surface: what points the reference never shows get, so they match their
## neighbours instead of a generic tone.
func _part_fallbacks() -> void:
	_fallback.clear()
	var pts := _sphere_points(96)
	for pid in rig.parts.size():
		var mats := {}
		for ref in _refs:
			if not ref.use:
				continue
			for q in pts:
				var hit := _ref_lookup(ref, pid, q, false)
				if hit.is_empty():
					hit = _ref_lookup(ref, pid, q, true)
				if hit.is_empty():
					continue
				var m := str(hit.mat)
				var acc: Array = mats.get(m, [0, 0.0, 0.0])
				acc[0] += 1
				acc[1] += float(hit.idx)
				acc[2] += float(hit.lit)
				mats[m] = acc
		var best := ""
		var bn := 0
		for m in mats:
			if int(mats[m][0]) > bn and not rig.materials.get(m, {}).get("unlit", false):
				bn = int(mats[m][0])
				best = m
		if best != "":
			_fallback[pid] = {"mat": best, "idx": float(mats[best][1]) / bn, "lit": float(mats[best][2]) / bn}


static func _sphere_points(n: int) -> Array:
	var out: Array = []
	var golden := PI * (3.0 - sqrt(5.0))
	for i in n:
		var y := 1.0 - (float(i) + 0.5) / float(n) * 2.0
		var r := sqrt(1.0 - y * y)
		var t := golden * i
		out.append(Vector3(cos(t) * r, sin(t) * r, y))
	return out


## What the renderer keeps per solid for one view: screen map (A, o), world map
## (W, c) and the normal map (N); L is the solid in creature space.
static func _prep_part(a: Basis, o: Vector3, fb: Basis, t: Transform3D) -> Dictionary:
	var w := fb * t.basis
	return {"A": a, "o": o, "Ainv": a.inverse(), "W": w, "c": fb * t.origin, "Winv": w.inverse(),
			"N": w.inverse().transposed(), "L": t}


## The surface normal (world, unit) at unit-sphere point `q` of solid `pid`:
## rows of spheres use the tube they stand for, smooth groups blend their
## members' normals where they overlap, other solids are plain ellipsoids.
func _normal(prep: Array, pid: int, q: Vector3) -> Vector3:
	var part: Dictionary = rig.parts[pid]
	var pr: Dictionary = prep[pid]
	var axis: Vector3 = part.axis
	if axis != Vector3.ZERO:
		var along := q.dot(axis)
		var cap: int = part.cap
		var n := q
		if not ((cap == 1 and along > 0.0) or (cap == -1 and along < 0.0)):
			n = q - axis * along
		if n.length_squared() < 1e-8:
			n = q
		return ((pr.N as Basis) * n).normalized()
	var group := str(part.smooth)
	if group == "" or not rig.smooth_groups.has(group):
		return ((pr.N as Basis) * q).normalized()
	var p: Vector3 = (pr.W as Basis) * q + (pr.c as Vector3)
	var sum := Vector3.ZERO
	for j in rig.smooth_groups[group]:
		var pj: Dictionary = prep[j]
		var qj: Vector3 = (pj.Winv as Basis) * (p - (pj.c as Vector3))
		var f := qj.length_squared()
		if f > 4.0:
			continue
		var w := exp(-3.0 * (f - 1.0))
		sum += ((pj.N as Basis) * qj).normalized() * w
	if sum.length_squared() < 1e-10:
		return ((pr.N as Basis) * q).normalized()
	return sum.normalized()


func _tick(name: String, t0: int) -> void:
	if profile:
		prof[name] = int(prof.get(name, 0)) + (Time.get_ticks_usec() - t0) / 1000


## Rasterises one solid's depth into `zbuf` (and its id into `ids` when given).
func _splat_depth(a: Basis, o: Vector3, zbuf: PackedFloat32Array, ids: PackedInt32Array, id: int, w: int, h: int) -> void:
	var ainv := a.inverse()
	var c2 := ainv * Vector3(0, 0, 1)
	var qa := c2.dot(c2)
	# Screen extent: the norm of each row of A.
	var ex := Vector3(a.x.x, a.y.x, a.z.x).length()
	var ey := Vector3(a.x.y, a.y.y, a.z.y).length()
	var x0 := maxi(int(floor((o.x - ex) * ss)), 0)
	var x1 := mini(int(ceil((o.x + ex) * ss)), w * ss - 1)
	var y0 := maxi(int(floor((o.y - ey) * ss)), 0)
	var y1 := mini(int(ceil((o.y + ey) * ss)), h * ss - 1)
	var inv := 1.0 / float(ss)
	var ws := w * ss
	for sy in range(y0, y1 + 1):
		var y := (float(sy) + 0.5) * inv
		for sx in range(x0, x1 + 1):
			var x := (float(sx) + 0.5) * inv
			var base := ainv * Vector3(x - o.x, y - o.y, -o.z)
			var qb := 2.0 * base.dot(c2)
			var qc := base.dot(base) - 1.0
			var disc := qb * qb - 4.0 * qa * qc
			if disc < 0.0:
				continue
			var d := (-qb + sqrt(disc)) / (2.0 * qa)
			var k := sy * ws + sx
			if d > zbuf[k]:
				zbuf[k] = d
				if id >= 0:
					ids[k] = id


## Which pixels of a w×h canvas the body covers (1 = covered), with the
## creature's origin at `origin`: the fitter's silhouette, no colours.
func silhouette(pose: RigPose, dir: String, origin: Vector2, w: int, h: int) -> PackedByteArray:
	var parts := _part_transforms(pose)
	var fb := facing_basis(dir)
	var sb := screen_basis()
	var zbuf := PackedFloat32Array()
	zbuf.resize(w * ss * h * ss)
	zbuf.fill(-1.0e9)
	for t in parts:
		var tt: Transform3D = t
		_splat_depth(sb * fb * tt.basis, sb * (fb * tt.origin) + Vector3(origin.x, origin.y, 0), zbuf, PackedInt32Array(), -1, w, h)
	var out := PackedByteArray()
	out.resize(w * h)
	var ws := w * ss
	var need := int(ceil(min_cover * ss * ss))
	for y in h:
		for x in w:
			var hits := 0
			for j in ss:
				var row := (y * ss + j) * ws + x * ss
				for i in ss:
					if zbuf[row + i] > -1.0e8:
						hits += 1
			out[y * w + x] = 1 if hits >= need else 0
	return out


## Renders `pose` facing `dir`: {"image", "body", "anchors", "joints"}.
## "image" has the shadow, "body" hasn't (the hit flash).
func render(pose: RigPose, dir: String, blink := false, with_shadow := true) -> Dictionary:
	var w := rig.frame_size.x
	var h := rig.frame_size.y
	var ws := w * ss
	var hs := h * ss
	var _t := Time.get_ticks_usec()
	_cur_dir = dir
	var parts := _part_transforms(pose)
	var fb := facing_basis(dir)
	var sb := screen_basis()
	var origin := origin_for(dir)
	var zbuf := PackedFloat32Array()
	zbuf.resize(ws * hs)
	zbuf.fill(-1.0e9)
	var ids := PackedInt32Array()
	ids.resize(ws * hs)
	ids.fill(-1)
	var prep: Array = []
	for i in parts.size():
		var t: Transform3D = parts[i]
		var a: Basis = sb * fb * t.basis
		var o: Vector3 = sb * (fb * t.origin) + Vector3(origin.x, origin.y, 0)
		prep.append(_prep_part(a, o, fb, t))
		_splat_depth(a, o, zbuf, ids, i, w, h)
	_tick("splat", _t)
	_t = Time.get_ticks_usec()
	# Colour of every covered sample.
	var cols := PackedInt32Array()
	cols.resize(ws * hs)
	var inv := 1.0 / float(ss)
	var bone_local_cache := {}
	for k in ws * hs:
		var pid := ids[k]
		if pid < 0:
			continue
		var sx := k % ws
		var sy := k / ws
		var pr: Dictionary = prep[pid]
		var q: Vector3 = (pr.Ainv as Basis) * Vector3((float(sx) + 0.5) * inv - pr.o.x, (float(sy) + 0.5) * inv - pr.o.y, zbuf[k] - pr.o.z)
		cols[k] = _colour(pid, q, _normal(prep, pid, q), blink)
	_tick("colour", _t)
	_t = Time.get_ticks_usec()
	var body := _downsample(ids, cols, w, h)
	_cleanup(body, w, h)
	_tick("down", _t)
	_t = Time.get_ticks_usec()
	var img := body
	if with_shadow:
		_shadow_dir = dir
		img = _with_shadow(body, parts, w, h)
	_tick("shadow", _t)
	return {"image": img, "body": body, "anchors": anchors(pose, dir), "joints": joints(pose, dir)}


## The colour (RGBA8 int) of a surface point: part `pid`, unit-sphere point `q`,
## world normal `nw` (not normalised).
func _colour(pid: int, q: Vector3, n: Vector3, blink: bool) -> int:
	var part: Dictionary = rig.parts[pid]
	var lit := n.dot(light)
	# Marks (eyes, nose, spots) on the bone win.
	if not rig.marks.is_empty():
		var rot: Vector3 = part.rot
		var p_bone: Vector3 = (part.center as Vector3) + RigPose.euler(rot.x, rot.y, rot.z) * ((part.radii as Vector3) * q)
		for m in rig.marks:
			if m.bone != part.bone:
				continue
			var d: Vector3 = (p_bone - (m.center as Vector3)) / (m.radii as Vector3)
			if d.length_squared() <= 1.0:
				var mat := str(m.material)
				if blink and str(m.blink) != "":
					mat = str(m.blink)
				if debug_source:
					return Color(1, 1, 0).to_rgba32()
				if m.index != null and not (blink and str(m.blink) != ""):
					return _ramp(mat, float(m.index))
				return _lit(mat, lit, null, 0.0)
	# The approved reference(s): one drawn facing this way first.
	for ref in _refs_for(_cur_dir):
		if not ref.use:
			continue
		var hit := {} if debug_mirror_only else _ref_lookup(ref, pid, q, false)
		var mirrored := false
		if hit.is_empty():
			hit = _ref_lookup(ref, pid, q, true)
			mirrored = true
		if not hit.is_empty():
			if debug_source:
				var shade := clampf(0.5 + 0.5 * lit, 0.2, 1.0)
				return (Color(0, 0, shade) if mirrored else Color(0, shade, 0)).to_rgba32()
			var mat := str(hit.mat)
			if rig.materials.get(mat, {}).get("unlit", false):
				return _ramp(mat, float(hit.idx))
			return _ramp(mat, float(hit.idx) + _shift(lit - float(hit.lit)))
	if debug_source:
		return Color(1, 0, 0).to_rgba32()
	if _fallback.has(pid):
		var fb: Dictionary = _fallback[pid]
		return _ramp(str(fb.mat), roundf(float(fb.idx)) + _shift(lit - float(fb.lit)))
	return _lit(str(part.material), lit, null, 0.0)


## Ramp steps to move for a change in light: whole steps only, and only once
## the change is clearly over most of a step (a dead zone), so the small
## differences between overlapping solids can't flip pixels back and forth
## into stripes.
func _shift(d_lit: float) -> float:
	var d := tone_gain * d_lit
	return clampf(signf(d) * floorf(absf(d) + 1.0 - tone_deadzone), -max_shift, max_shift)


func _lit(mat: String, lit: float, _unused, _u2: float) -> int:
	var m: Dictionary = rig.materials.get(mat, {})
	if m.is_empty():
		return Color.MAGENTA.to_rgba32()
	if m.unlit:
		return _ramp(mat, float(m.base))
	return _ramp(mat, float(m.base) + tone_gain * (lit - 0.5))


func _ramp(mat: String, idx: float) -> int:
	var ints: PackedInt32Array = _palette_ints.get(mat, PackedInt32Array())
	if ints.is_empty():
		return Color.MAGENTA.to_rgba32()
	return ints[clampi(roundi(idx), 0, ints.size() - 1)]


## Where the point sat in the reference: its material, ramp step and how lit it
## was there, or {} if the reference doesn't show it.
func _ref_lookup(ref: Dictionary, pid: int, q: Vector3, mirrored: bool) -> Dictionary:
	var rp: Dictionary = ref.parts[pid]
	var s: Vector3
	var n_ref: Vector3
	if not mirrored:
		s = (rp.A as Basis) * q + (rp.o as Vector3)
		n_ref = _normal(ref.parts, pid, q)
	else:
		# The mirror point on the other side of the body (left <-> right).
		var c: Vector3 = (rp.L as Transform3D) * q
		c.y = -c.y
		var fb: Basis = ref.fb
		var nc: Vector3 = fb.inverse() * _normal(ref.parts, pid, q)
		nc.y = -nc.y
		s = screen_basis() * (fb * c) + Vector3(ref.origin.x, ref.origin.y, 0)
		n_ref = (fb * nc).normalized()
	var w: int = ref.w
	var h: int = ref.h
	var sx := int(floor(s.x * ss))
	var sy := int(floor(s.y * ss))
	if sx < 0 or sy < 0 or sx >= w * ss or sy >= h * ss:
		return {}
	var z: float = (ref.zbuf as PackedFloat32Array)[sy * w * ss + sx]
	if s.z < z - 0.6:
		return {} # hidden in the reference
	var img: Image = ref.img
	var px := clampi(int(floor(s.x)), 0, w - 1)
	var py := clampi(int(floor(s.y)), 0, h - 1)
	var c := img.get_pixel(px, py)
	if c.a < 0.5:
		c = _nearest_opaque(img, px, py)
		if c.a < 0.5:
			return {}
	var key := Color(c.r, c.g, c.b).to_html(false)
	var entry = rig.palette_map.get(key)
	if entry == null:
		entry = _nearest_palette(c)
		rig.palette_map[key] = entry
	return {"mat": str(entry[0]), "idx": float(entry[1]), "lit": n_ref.dot(light)}


static func _nearest_opaque(img: Image, x: int, y: int) -> Color:
	for r in [1, 2]:
		var best := Color(0, 0, 0, 0)
		var bd := 1.0e9
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var xx := x + dx
				var yy := y + dy
				if xx < 0 or yy < 0 or xx >= img.get_width() or yy >= img.get_height():
					continue
				var c := img.get_pixel(xx, yy)
				var d := float(dx * dx + dy * dy)
				if c.a >= 0.5 and d < bd:
					bd = d
					best = c
		if best.a >= 0.5:
			return best
	return Color(0, 0, 0, 0)


func _nearest_palette(c: Color) -> Array:
	var best := ["", 0]
	var bd := 1.0e9
	for m in rig.materials:
		var ramp: Array = rig.materials[m].ramp
		for i in ramp.size():
			var r: Color = ramp[i]
			var d := (r.r - c.r) * (r.r - c.r) + (r.g - c.g) * (r.g - c.g) + (r.b - c.b) * (r.b - c.b)
			if d < bd:
				bd = d
				best = [m, i]
	return best


## Majority colour per pixel; empty when under `min_cover` of its samples hit.
func _downsample(ids: PackedInt32Array, cols: PackedInt32Array, w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var ws := w * ss
	var need := int(ceil(min_cover * ss * ss))
	for y in h:
		for x in w:
			var counts := {}
			var hits := 0
			var best_c := 0
			var best_n := 0
			for j in ss:
				var row := (y * ss + j) * ws + x * ss
				for i in ss:
					var k := row + i
					if ids[k] < 0:
						continue
					hits += 1
					var c := cols[k]
					var n := int(counts.get(c, 0)) + 1
					counts[c] = n
					if n > best_n:
						best_n = n
						best_c = c
			if hits >= need:
				img.set_pixel(x, y, Color.hex(best_c))
	return img


## Removes pixels with no filled 4-neighbour and fills pinholes.
static func _cleanup(img: Image, w: int, h: int) -> void:
	var drop: Array = []
	var fill: Array = []
	for y in h:
		for x in w:
			var on := img.get_pixel(x, y).a > 0.5
			var n4 := 0
			var cols := {}
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var xx: int = x + d.x
				var yy: int = y + d.y
				if xx >= 0 and yy >= 0 and xx < w and yy < h:
					var c := img.get_pixel(xx, yy)
					if c.a > 0.5:
						n4 += 1
						var key := c.to_rgba32()
						cols[key] = int(cols.get(key, 0)) + 1
			if on and n4 == 0:
				drop.append(Vector2i(x, y))
			elif not on and n4 == 4:
				var best := 0
				var bn := -1
				for key in cols:
					if cols[key] > bn:
						bn = cols[key]
						best = key
				fill.append([Vector2i(x, y), best])
	for p in drop:
		img.set_pixelv(p, Color(0, 0, 0, 0))
	for f in fill:
		img.set_pixelv(f[0], Color.hex(f[1]))


## The body over its soft ground shadow. The shadow is each solid's outline
## straight down on the ground (lighter for solids high above it); where
## outlines overlap the darkest wins, in a few steps of darkness so it stays
## still from frame to frame.
func _with_shadow(body: Image, parts: Array, w: int, h: int) -> Image:
	var dark := PackedFloat32Array()
	dark.resize(w * h)
	var fb := facing_basis(_shadow_dir)
	var fbi := fb.inverse()
	var org := origin_for(_shadow_dir)
	for t in parts:
		var tt: Transform3D = t
		var wl := tt.basis
		var inv := wl.inverse()
		var qm := inv.transposed() * inv
		# Schur complement: the ellipsoid's outline seen from straight above.
		var qzz := qm.z.z
		if absf(qzz) < 1e-9:
			continue
		var qa := qm.x.x - qm.z.x * qm.x.z / qzz
		var qb := qm.y.x - qm.z.x * qm.y.z / qzz
		var qc := qm.y.y - qm.z.y * qm.y.z / qzz
		var det := qa * qc - qb * qb
		if det <= 1e-9:
			continue
		var bottom := tt.origin.z - Vector3(wl.x.z, wl.y.z, wl.z.z).length()
		var weight := clampf(1.0 - maxf(bottom, 0.0) / 24.0, 0.25, 1.0)
		# Bounding box of the outline (grown by the soft edge), on screen.
		var grow := sqrt(1.0 + shadow_soft)
		var ex := sqrt(qc / det) * grow
		var ey := sqrt(qa / det) * grow
		var cx := tt.origin.x
		var cy := tt.origin.y
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for corner in [Vector2(-ex, -ey), Vector2(ex, -ey), Vector2(-ex, ey), Vector2(ex, ey)]:
			var g: Vector3 = fb * Vector3(cx + corner.x, cy + corner.y, 0.0)
			var sc := Vector2(SX * (g.x - g.y), SY * (g.x + g.y)) + origin_for(_shadow_dir)
			lo = lo.min(sc)
			hi = hi.max(sc)
		var x0 := maxi(int(floor(lo.x)), 0)
		var x1 := mini(int(ceil(hi.x)), w - 1)
		var y0 := maxi(int(floor(lo.y)), 0)
		var y1 := mini(int(ceil(hi.y)), h - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var sx := float(x) + 0.5 - org.x
				var sy := float(y) + 0.5 - org.y
				var c := fbi * Vector3((sx / SX + sy / SY) * 0.5, (sy / SY - sx / SX) * 0.5, 0.0)
				var dx := c.x - cx
				var dy := c.y - cy
				var v := qa * dx * dx + 2.0 * qb * dx * dy + qc * dy * dy
				var k := clampf((1.0 + shadow_soft - v) / shadow_soft, 0.0, 1.0) * weight
				var i := y * w + x
				if k > dark[i]:
					dark[i] = k
	var out := body.duplicate() as Image
	var levels := 8.0
	for y in h:
		for x in w:
			var d := dark[y * w + x]
			if d <= 0.0 or body.get_pixel(x, y).a > 0.5:
				continue
			var a := floorf(d * levels) / levels * shadow_alpha
			if a > 0.0:
				out.set_pixel(x, y, Color(shadow_color.r, shadow_color.g, shadow_color.b, a))
	return out


var _shadow_dir := "se"
var _cur_dir := "se"
var _ref_order := {}


## The references in the order a facing looks them up: those drawn facing that
## way first, then the others in file order.
func _refs_for(dir: String) -> Array:
	if not _ref_order.has(dir):
		var same: Array = []
		var rest: Array = []
		for r in _refs:
			(same if str(r.facing) == dir else rest).append(r)
		_ref_order[dir] = same + rest
	return _ref_order[dir]


## Where the creature's origin is drawn in the frame for a facing: the feet
## point plus the rig's whole-pixel offset for that facing ("view_offsets", e.g.
## to stand where an older sheet's art stood).
func origin_for(dir: String) -> Vector2:
	return rig.feet + Vector2(view_offset(dir))


func view_offset(dir: String) -> Vector2i:
	return rig.view_offsets.get(dir, Vector2i.ZERO)


## Anchor points on screen, relative to the feet point (x right, y up), the hero
## anchors' format: name -> [x, y].
func anchors(pose: RigPose, dir: String) -> Dictionary:
	var out := {}
	for n in rig.anchors:
		var a: Dictionary = rig.anchors[n]
		var p := project(dir, pose.point(a.bone, a.pos)) + Vector2(view_offset(dir))
		out[n] = [snappedf(p.x, 0.5), snappedf(-p.y, 0.5)]
	for leg in rig.legs:
		var j: PackedVector3Array = pose.leg_joints.get(leg.name, PackedVector3Array())
		if j.is_empty():
			continue
		var foot := j[j.size() - 1]
		var p := project(dir, Vector3(foot.x, foot.y, 0.0)) + Vector2(view_offset(dir))
		out["foot_" + str(leg.name)] = [snappedf(p.x, 0.5), snappedf(-p.y, 0.5)]
	return out


## Bone joints on screen (pixel coordinates in the frame) for the rig overlay:
## [[from, to], ...].
func joints(pose: RigPose, dir: String) -> Array:
	var out: Array = []
	var o := origin_for(dir)
	for b in rig.bones:
		if pose.bones.has(b.parent):
			out.append([o + project(dir, (pose.bones[b.parent] as Transform3D).origin), o + project(dir, (pose.bones[b.name] as Transform3D).origin)])
	for leg in rig.legs:
		var j: PackedVector3Array = pose.leg_joints.get(leg.name, PackedVector3Array())
		for i in j.size() - 1:
			out.append([o + project(dir, j[i]), o + project(dir, j[i + 1])])
	return out
