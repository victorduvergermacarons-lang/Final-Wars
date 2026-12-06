class_name StoneSkin
extends RefCounted
## Stone Skin's look (the stone skin bench, look 3, approved 2026-12-05), each
## player's own, from the host's buffs: a buff whose look is &"stone_plates" covers
## one band of the hero per stack (legs, torso, head; stacks scaled to 3), one whose
## look is &"stone_plates_full" (Unbreakable) all three at once.
## - The stone on the body is one shader (stone_skin.gdshader, mode 0) over the
##   hero's current frame, drawn into a slot of the Earth atlas; the world view
##   draws the hero from that slot.
## - Plates flying on and dropping off are atlas cells of the same shader (mode 1):
##   each a brick of the current frame, found with Image.get_used_rect (native).
## - A stack ending drops its plates (chunk physics: shrink on landings, pebbles,
##   dust, then the pixel-step vanish); a hit cracks the top band 0.15 s, then its
##   plates burst off; the band flies on again while its stack lasts (the hit
##   doesn't take the stack: gameplay is the host's).

const LOOK := &"stone_plates"
const LOOK_FULL := &"stone_plates_full"
## The bench's starting values.
const P := {"ftime": 0.35, "stag": 0.45, "plate": 5, "ctime": 0.15, "bspeed": 1.0, "glint": 1.5, "tint": 0.85,
		"damt": 1.0, "dlife": 1.0, "rise": 0.5}
## Unbreakable's plates form faster (the bench's unbreak: addStack(S, 0.2, 0.3)).
const FULL := {"ftime": 0.2, "stag": 0.3}
const FEET_Y := 39 # the bench's rows: dy = y - 39

var sim: EarthSim
var r := RandomNumberGenerator.new()
## id -> {bands: [{t0, seed, crack}], glint, art, pick, tex, cell, feet (art px), x, y, z, flip, want, full}
var heroes := {}
var _images := {}
var _plates := {}


func _init(p_sim: EarthSim) -> void:
	sim = p_sim
	r.seed = 9127


## The bands a hero's buffs ask for (0 to 3), and whether all at once.
static func wanted(e: Actor, now: float) -> Array:
	var n := 0
	var full := false
	if not e.alive:
		return [0, false]
	for id in e.buffs.ids():
		var def: BuffDef = ContentDB.buffs.get(id)
		if def == null or not e.buffs.has(id, now):
			continue
		if def.look == LOOK_FULL:
			full = true
		elif def.look == LOOK:
			n = maxi(n, ceili(3.0 * e.buffs.stacks(id, now) / maxf(1.0, def.max_stacks)))
	return [3 if full else n, full]


## Called every rendered frame for each hero drawn with art: what it shows now.
## `feet`: its feet on screen (art px); `pos`: its position (tiles).
func track(e: Actor, art: CreatureArtDef, pick: Dictionary, feet: Vector2, pos: Vector2, now: float) -> void:
	var w := wanted(e, now)
	var st: Dictionary = heroes.get(e.id, {})
	if st.is_empty():
		if int(w[0]) == 0:
			return
		st = {"bands": [], "glint": -1, "want": 0, "full": false, "seen": 0}
		heroes[e.id] = st
	st.want = int(w[0])
	st.full = bool(w[1])
	st.art = art
	st.pick = pick
	var tex: Texture2D = art.sheets.get(pick.anim)
	st.tex = tex
	var row := art.rows.find(str(pick.dir))
	var n := art.frame_count(pick.anim)
	st.cell = Rect2(Vector2(mini(int(pick.frame), n - 1) * art.frame_size.x, maxi(row, 0) * art.frame_size.y),
			Vector2(art.frame_size))
	st.flip = bool(pick.get("flip", false))
	st.feet = feet
	var c := EarthSim.cells(pos)
	st.x = c.x
	st.y = c.y
	st.z = (c.x + c.y) * 0.5 - 8.0 - feet.y
	st.seen = Engine.get_process_frames()


## A hit on hero `id`: its top band cracks, then bursts off.
func hit(id: int) -> void:
	var st: Dictionary = heroes.get(id, {})
	if st.is_empty() or st.bands.is_empty():
		return
	var top: Dictionary = st.bands[-1]
	if int(top.get("crack", -1)) < 0:
		top.crack = sim.frame


## One frame (60 a second of game time).
func step() -> void:
	var t := sim.frame
	for id in heroes.keys():
		var st: Dictionary = heroes[id]
		if not st.has("tex") or Engine.get_process_frames() - int(st.get("seen", 0)) > 2:
			# Not drawn any more (left, off screen): forgotten without a show.
			heroes.erase(id)
			continue
		var span := _span(st)
		var bands: Array = st.bands
		# A cracked top band bursts off.
		if not bands.is_empty() and int(bands[-1].get("crack", -1)) >= 0 and t - int(bands[-1].crack) >= P.ctime * 60.0:
			bands.pop_back()
			_break(st, bands.size() + 1, true)
			st.glint = -1
		while bands.size() > st.want:
			bands.pop_back()
			_break(st, bands.size() + 1, false)
			st.glint = -1
		while bands.size() < st.want:
			bands.append({"t0": t, "seed": r.randi() % 1000000, "crack": -1})
			_puff(st.x, st.y, st.z, 2.0 + bands.size(), 0.3)
			sim.pebble(r, {"x": st.x + (r.randf() - 0.5) * 4.0, "y": st.y + (r.randf() - 0.5) * 4.0, "z": st.z}, 2)
			if not st.full:
				break # one stack a frame
		if bands.size() == 3 and int(st.glint) < 0 and (st.full or bands.all(func(b): return t - int(b.t0) >= span)):
			st.glint = t + 12 if st.full else t # Unbreakable: the glint at frame 12, as the bench
		if bands.is_empty():
			heroes.erase(id)


## Whether hero `id` is drawn from its stone slot.
func shows(id: int) -> bool:
	return heroes.has(id) and not (heroes[id].bands as Array).is_empty()


## This frame's pictures: each hero's slot, and the plates flying on.
## `add_cell(cell, o, at)`: hands an atlas cell to the drawing at art px `at`.
func prepare(atlas: EarthAtlas, add_cell: Callable) -> void:
	var t := sim.frame
	for id in heroes:
		var st: Dictionary = heroes[id]
		var bands: Array = st.bands
		if bands.is_empty():
			continue
		var span := _span(st)
		var bt := Vector3(-1, -1, -1)
		var bs := Vector3.ZERO
		var crack_band := 0
		var crack_t := 0.0
		for i in bands.size():
			bt[i] = float(t - int(bands[i].t0))
			bs[i] = float(bands[i].seed)
			if int(bands[i].crack) >= 0:
				crack_band = i + 1
				crack_t = float(t - int(bands[i].crack))
		var gl := -1.0
		if int(st.glint) >= 0:
			gl = fmod(float(t - int(st.glint)), P.glint * 60.0)
		var u := {"band_t": bt, "band_seed": bs, "crack_band": crack_band, "crack_t": crack_t, "glint_ph": gl,
				"tint": P.tint, "stagger": _stag(st), "form_span": span, "plate_w": P.plate, "feet_y": FEET_Y,
				"feet_x": int(st.art.feet.x), "cell": int(st.art.frame_size.x)}
		st.slot = atlas.hero_slot(st.tex, st.cell, u)
		# Plates still flying on.
		for i in bands.size():
			var b: Dictionary = bands[i]
			var bt0 := float(t - int(b.t0))
			if bt0 >= span:
				continue
			for pl in plates(st.tex, st.cell, i + 1):
				var g := _arrive(st, int(pl.p), float(b.seed), bt0)
				if g <= 0.0 or g >= 1.0:
					continue
				var q := _param(pl, int(b.seed))
				var ee := 1.0 - (1.0 - g) * (1.0 - g)
				var off := Vector2(q.ox * (1.0 - ee), q.oy * (1.0 - ee) - sin(ee * PI) * q.arc).round()
				var lx: float = pl.src.position.x - st.cell.position.x - st.art.feet.x
				var ly: float = pl.src.position.y - st.cell.position.y - FEET_Y
				var at := Vector2(lx + off.x, ly + off.y + 1.0)
				if st.flip:
					at.x = -at.x # the plate's right edge: drawn mirrored from there
				at = (st.feet + at).round()
				var cell := atlas.plate(st.tex, pl.src, Vector2.ZERO, 0.0, 1.0, Vector2.ZERO, pl.code, st.flip)
				add_cell.call(cell, st, at)


## The slot rect hero `id` was drawn into this frame (size 0: none).
func slot_of(id: int) -> Rect2:
	return heroes[id].get("slot", Rect2()) if heroes.has(id) else Rect2()


func _span(st: Dictionary) -> float:
	return maxf(1.0, (FULL.ftime if st.full else P.ftime) * 60.0)


func _stag(st: Dictionary) -> float:
	return FULL.stag if st.full else P.stag


func _arrive(st: Dictionary, p: int, seed: float, t: float) -> float:
	var dl := bench_hash(p, int(seed), 1) * _stag(st)
	var g := t / _span(st)
	return clampf((g - dl) / (1.0 - dl + 1e-6), 0.0, 1.0)


## The bench's plateParam: where a plate starts (beside the hero, at the ground) and its arc.
func _param(pl: Dictionary, seed: int) -> Dictionary:
	var p := int(pl.p)
	var h2 := bench_hash(p, seed, 2)
	var h3 := bench_hash(p, seed, 3)
	var cx: float = pl.cx
	var side := (-1.0 if h2 < 0.5 else 1.0) if absf(cx) < 1.0 else signf(cx)
	return {"ox": side * (4.0 + h2 * 9.0), "oy": -float(pl.cy) + 1.0 + h3 * 3.0, "arc": 3.0 + h3 * 3.0}


## A band's plates come off as pieces with the approved chunk physics (the bench's breakOff).
func _break(st: Dictionary, band: int, hard: bool) -> void:
	var n := 0
	var sy := 0.0
	for pl in plates(st.tex, st.cell, band):
		var cx: float = -pl.cx if st.flip else pl.cx
		var side := (-1.0 if r.randf() < 0.5 else 1.0) if absf(cx) < 1.0 else signf(cx)
		var sp: float = (0.55 if hard else 0.18) * P.bspeed * (0.6 + 0.8 * r.randf())
		var dpt := (r.randf() - 0.5) * sp * 0.8
		var h := side * sp
		var d := (r.randf() - 0.5) * 1.5
		var pivot := Vector2(pl.pcx, pl.pcy)
		sim.add_piece({"x": st.x + (cx + 0.5) * 0.5 + d, "y": st.y - (cx + 0.5) * 0.5 + d, "z": float(st.z) - float(pl.cy) - 1.5,
				"vx": h * 0.5 + dpt, "vy": -h * 0.5 + dpt,
				"vz": (0.5 + r.randf() * 0.9) * P.bspeed if hard else 0.1 + r.randf() * 0.35,
				"a": 0.0, "va": (r.randf() - 0.5) * (0.35 if hard else 0.15), "r": maxf(1.0, sqrt(float(pl.n) / PI)),
				"tex": st.tex, "src": pl.src, "pivot": pivot, "code": pl.code, "flip": st.flip}, r)
		n += 1
		sy += pl.cy
	if n > 0:
		_puff(st.x, st.y, float(st.z) - sy / n, 3.5 if hard else 2.0, 0.25)


## The bench's puff: 2 or 3 puffs about a point.
func _puff(x: float, y: float, z: float, R: float, sp: float) -> void:
	var k := 3 if R > 3.0 else 2
	for i in k:
		var a := r.randf() * TAU
		sim.add_puff(x + cos(a) * 1.5, y + sin(a) * 1.5, z, R * P.damt, (28.0 + R * 5.0) * P.dlife,
				cos(a) * sp * 0.3, sin(a) * sp * 0.3, 0.06 * P.rise)


## The plates of band `band` in frame `cell` of `tex` that hold any pixel:
## [{p (id), code (the shader's COLOR), src (the brick grown by its rim, in `tex`),
## cx, cy (its middle, bench px from the feet), pcx, pcy (that middle in src), n}].
func plates(tex: Texture2D, cell: Rect2, band: int) -> Array:
	var key := [tex, cell, band]
	if _plates.has(key):
		return _plates[key]
	var out := []
	if not _images.has(tex):
		_images[tex] = tex.get_image()
	var img: Image = _images[tex]
	var pw: int = P.plate
	var pv := maxi(3, roundi(pw * 0.8))
	var w := int(cell.size.x)
	var h := int(cell.size.y)
	var fx := w / 2
	var ry0 := (0 - FEET_Y + 400) / pv
	var ry1 := (h - 1 - FEET_Y + 400) / pv
	for ry in range(ry0, ry1 + 1):
		var y0 := ry * pv - 400
		var ys := []
		for j in pv:
			if _band_of(y0 + j) == band and y0 + j + FEET_Y >= 0 and y0 + j + FEET_Y < h:
				ys.append(y0 + j)
		if ys.is_empty():
			continue
		var off := (ry & 1) * (pw >> 1)
		var cx0 := (-fx + 400 + off) / pw
		var cx1 := (w - 1 - fx + 400 + off) / pw
		for cx in range(cx0, cx1 + 1):
			var x0 := cx * pw - 400 - off
			var lx := maxi(x0 + fx, 0)
			var lx1 := mini(x0 + pw + fx, w)
			var ly := int(ys[0]) + FEET_Y
			var ly1 := int(ys[-1]) + FEET_Y + 1
			if lx1 <= lx:
				continue
			var brick := Rect2i(int(cell.position.x) + lx, int(cell.position.y) + ly, lx1 - lx, ly1 - ly)
			var used := img.get_region(brick).get_used_rect()
			if used.size.x <= 0:
				continue
			var grown := Rect2i(brick.position - Vector2i.ONE, brick.size + Vector2i(2, 2)).intersection(
					Rect2i(Vector2i(cell.position), Vector2i(cell.size)))
			var mid := Vector2(brick.position + used.position) + Vector2(used.size) * 0.5
			var local := mid - cell.position
			out.append({"p": band * 100000 + ry * 300 + cx, "code": Color8(band, ry, cx),
					"src": Rect2(grown), "cx": local.x - fx - 0.5, "cy": local.y - FEET_Y - 0.5,
					"pcx": mid.x - grown.position.x, "pcy": mid.y - grown.position.y,
					"n": used.size.x * used.size.y})
	_plates[key] = out
	return out


static func _band_of(dy: int) -> int:
	return 1 if dy >= -10 else (2 if dy >= -21 else 3)


## The bench's hash(x, y, s), wrapping as JavaScript's ^ does.
static func bench_hash(x: int, y: int, s: int) -> float:
	var h := (((x + 4000) * 73856093) & 0xFFFFFFFF) ^ (((y + 4000) * 19349663) & 0xFFFFFFFF) ^ ((s * 83492791) & 0xFFFFFFFF)
	return float(h % 1000) / 1000.0
