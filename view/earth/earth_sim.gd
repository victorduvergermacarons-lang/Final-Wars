class_name EarthSim
extends RefCounted
## The Earth looks' shared physics (earth bench, earth-physics-abilities.md, approved
## 2026-12-05), ported from earth-abilities-bench-code.html: rocks and their Voronoi
## chunks, pebbles, billow dust, cracks that snap open and seal, and whole-tile heave.
## Look only, each player's own (from the host's events); the ground it rests on is
## the map's (its heights and the heave below).
##
## Units as on the bench: ground cells (16 a tile edge, the fire's cells), art pixels
## up (`z`, 8 a level), frames at 60 a second of game time. A cell point (x, y) is
## world point (x / 16 - 0.5, y / 16 - 0.5): tile (tx, ty) covers cells 16 tx .. 16 tx + 16.

## The bench's approved values (earth-physics-abilities.md) and its sliders as set.
const P := {"shake": 2.0, "damt": 1.4, "chunks": 7, "spray": 1.0, "bounce": 0.3, "stay": 0.1, "wspd": 1.4,
	"wwid": 8.0, "crstay": 0.2, "crrec": 1.0, "fcurve": 2.5, "vtime": 0.6, "hitshr": 0.2, "shed": 0.33,
	"dlife": 1.0, "rise": 0.5, "dsize": 1.0, "travel": 1.0, "land": 0.9, "hitc": 1.0}
## The game's rock sprite (assets/effects/rock.png): pebbles' colours.
const ROCK := [Color8(181, 139, 97), Color8(149, 102, 89), Color8(83, 56, 64), Color8(38, 21, 26)]
const MAX_PUFFS := 260
const MAX_GRIT := 300
const MAX_PIECES := 400

var grid: GridModel
## Frames stepped so far (60 a second of game time).
var frame := 0
## Chunks and plates: {x, y, z, vx, vy, vz, a, va, v (polygon) | pts (plate pixels),
## r, k, rest, rt, l, vs, sb, seed}.
var pieces: Array = []
var grit: Array = [] # {x, y, z, vx, vy, vz, c, l, L}
var puffs: Array = [] # {x, y, z, r, R, l, L, vx, vy, vz}
var crack_sets: Array = [] # EarthCracks
var shocks: Array = [] # {t0, x, y, l0, l1, reach, spd, r0, cone}
## Kinds' own offsets this frame: tile -> art px (summed) and rumbling tiles.
var base := {}
var jit := {}
## Whole-pixel heave of every moved tile this frame (tile -> art px, + up).
var heave := {}
var _th := {} # tile -> the shock heave last frame (dust when it drops back)
## Screen shake per caster (art px), decaying ×0.85 a frame.
var shake := {}
var dropped := 0 # pieces and puffs refused when full


func _init(p_grid: GridModel = null) -> void:
	grid = p_grid


# --- Ground -------------------------------------------------------------------

static func tile_of(x: float, y: float) -> Vector2i:
	return Vector2i(floori(x / 16.0), floori(y / 16.0))


## The centre of a tile, in cells.
static func cell_of_tile(t: Vector2i) -> Vector2:
	return Vector2(t.x * 16 + 8, t.y * 16 + 8)


## Cells of a world point (tiles) and back.
static func cells(p: Vector2) -> Vector2:
	return (p + Vector2(0.5, 0.5)) * 16.0


static func world(c: Vector2) -> Vector2:
	return c / 16.0 - Vector2(0.5, 0.5)


## Ground height under a cell point, art px (the bench's gAt): the map's level × 8
## plus this frame's heave. Off the map or in a hole: a wall.
func gz(x: float, y: float) -> float:
	var t := tile_of(x, y)
	if grid == null:
		return float(heave.get(t, 0))
	if not grid.in_bounds(t) or not grid.has_tile(t):
		return 999.0
	return grid.height_at(t) * 8.0 + float(heave.get(t, 0))


## World screen position (Iso, world px) of a cell point `z` art px up.
static func screen_of(x: float, y: float, z: float) -> Vector2:
	return Vector2(2.0 * (x - y), x + y - 16.0 - 2.0 * z)


func heave_at(t: Vector2i) -> int:
	return int(heave.get(t, 0))


# --- Rocks and chunks (approved: Voronoi fracture, solid chunks only) -----------

## A rock outline of `n` points, radius about 1 (the bench's rockShape).
static func rock_shape(r: RandomNumberGenerator, n: int) -> PackedVector2Array:
	var v := PackedVector2Array()
	var o := r.randf() * TAU
	for k in n:
		var a := o + float(k) / n * TAU
		var q := 0.82 + 0.22 * r.randf()
		v.append(Vector2(cos(a) * q, sin(a) * q * 0.85))
	return v


## The half of `poly` on the near side of the line through (mx, my) with normal n.
static func _clip(poly: PackedVector2Array, m: Vector2, n: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		var da := (a - m).dot(n)
		var db := (b - m).dot(n)
		if da <= 0.0:
			out.append(a)
		if (da <= 0.0) != (db <= 0.0):
			out.append(a + (b - a) * (da / (da - db)))
	return out


## Breaks `shape` into up to `n` convex chunks: [{c (centre), v (points about it), r}].
static func fracture(r: RandomNumberGenerator, shape: PackedVector2Array, n: int) -> Array:
	var rad := 0.0
	for p in shape:
		rad = maxf(rad, p.length())
	var seeds: Array[Vector2] = []
	for k in n:
		var a := r.randf() * TAU
		var d := rad * 0.75 * sqrt(r.randf())
		seeds.append(Vector2(cos(a), sin(a)) * d)
	var out := []
	for k in n:
		var poly := shape
		for j in n:
			if j == k or poly.size() <= 2:
				continue
			poly = _clip(poly, (seeds[k] + seeds[j]) * 0.5, seeds[j] - seeds[k])
		if poly.size() < 3:
			continue
		var c := Vector2.ZERO
		for p in poly:
			c += p
		c /= poly.size()
		var v := PackedVector2Array()
		var rr := 0.0
		for p in poly:
			v.append(p - c)
			rr = maxf(rr, (p - c).length())
		if rr < 0.7:
			continue
		out.append({"c": c, "v": v, "r": rr})
	return out


## Shatters a rock of `shape` × `sc` at (x, y, z) into `n` chunks thrown out
## (`spray`), carried by (vx, vy) and thrown up by `up` (the bench's shatter).
func shatter(r: RandomNumberGenerator, shape: PackedVector2Array, x: float, y: float, z: float, sc: float, n: int,
		spray: float, vx: float, vy: float, up: float = 1.0) -> void:
	var scaled := PackedVector2Array()
	for p in shape:
		scaled.append(p * sc)
	for c in fracture(r, scaled, n):
		var cc: Vector2 = c.c
		var l := cc.length()
		if l == 0.0:
			l = 1.0
		var sp := spray * (0.5 + 0.6 * r.randf())
		var side := (r.randf() - 0.5) * 1.2
		var ox := cc.x / l
		add_piece({"x": x + cc.x / 2.0, "y": y - cc.x / 2.0, "z": z - cc.y,
				"vx": ox * 0.5 * sp + side * 0.5 * sp + vx, "vy": -ox * 0.5 * sp + side * 0.5 * sp + vy,
				"vz": (-cc.y / l) * sp * 1.1 + 0.8 * sp * up + r.randf() * 0.5,
				"a": 0.0, "va": (r.randf() - 0.5) * 0.4, "v": c.v, "r": float(c.r), "seed": r.randi() % 256}, r)


func add_piece(o: Dictionary, r: RandomNumberGenerator) -> void:
	if pieces.size() >= MAX_PIECES:
		dropped += 1
		return
	o.merge({"k": 1.0, "rest": false, "rt": 0, "l": 0, "vs": 0.0, "sb": 0, "r": 1.0, "rng": r}, false)
	pieces.append(o)


## One step of a chunk (the bench's phys): gravity 0.14 px a frame², hard landings
## shrink it (never under 35%), raise a cloud its size and shed pebbles; it bounces
## (0.3), slides to rest, then vanishes.
func _phys(o: Dictionary) -> void:
	if o.rest:
		o.z = gz(o.x, o.y)
		o.rt += 1
		return
	o.x += o.vx
	o.y += o.vy
	o.z += o.vz
	o.vz -= 0.14
	o.a += o.va
	o.l += 1
	var g := gz(o.x, o.y)
	if o.z <= g:
		if o.z < g - 6.0: # into a wall or a ledge: back off it
			o.x -= o.vx
			o.y -= o.vy
			o.vx *= -0.3
			o.vy *= -0.3
			o.z = maxf(o.z, minf(gz(o.x, o.y), o.z + 6.0))
			return
		o.z = g
		var r: RandomNumberGenerator = o.rng
		if o.vz < -0.9:
			dust(r, o.x, o.y, g, 1.0, 0, 0, "small", o.r * o.k * minf(1.0, 0.55 + 0.25 * -o.vz))
			o.k = maxf(0.35, o.k - P.hitshr * minf(1.0, -o.vz / 2.0))
			pebble(r, o, 2)
		if o.vz < -0.7 and P.bounce > 0.0:
			o.vz = -o.vz * P.bounce
			o.vx *= 0.6
			o.vy *= 0.6
			o.va *= 0.5
		else:
			o.vz = 0.0
			o.vx *= 0.7
			o.vy *= 0.7
			o.va *= 0.6
			if o.has("pts"):
				o.a *= 0.5
			if Vector2(o.vx, o.vy).length() < 0.05:
				o.rest = true
				o.vs = P.stay * 60.0


## How far a resting chunk is through vanishing (0 to 1; the bench's vp).
static func vanish_progress(o: Dictionary) -> float:
	return maxf(0.0, (o.rt - o.vs) / (P.vtime * 60.0)) if o.rest else 0.0


## A chunk's drawn scale: shrunk by its landings, then a whole pixel at a time.
static func scale_of(o: Dictionary) -> float:
	var p := minf(1.0, vanish_progress(o))
	var rr := 0.0 if p >= 1.0 else ceilf(o.r * o.k * (1.0 - p) - 1e-6)
	return rr / o.r


func _vanish(o: Dictionary) -> void:
	var p := vanish_progress(o)
	if p <= 0.0:
		return
	var b := floori(p * 4.0)
	if b > int(o.sb):
		o.sb = b
		var r: RandomNumberGenerator = o.rng
		pebble(r, o, 1 + r.randi() % 2)
		if b >= 4 or r.randf() < 0.5:
			dust(r, o.x, o.y, o.z, 1.0, 0, 0, "small", o.r * o.k * 0.5)


## Sheds pebbles off `o` (a third of the bench's earlier amount: Shedding 0.33×).
func pebble(r: RandomNumberGenerator, o: Dictionary, n: float) -> void:
	var m := n * P.shed
	var count := floori(m) + (1 if r.randf() < m - floorf(m) else 0)
	for k in count:
		if grit.size() >= MAX_GRIT:
			return
		var a := r.randf() * TAU
		grit.append({"x": o.x, "y": o.y, "z": float(o.z) + 1.0, "vx": cos(a) * 0.3, "vy": sin(a) * 0.3,
				"vz": 0.5 + r.randf() * 0.6, "c": ROCK[1 + r.randi() % 2], "l": 0, "L": 24.0 + r.randf() * 12.0})


## A pebble with its own path (the pillar's rubble).
func add_grit(o: Dictionary) -> void:
	if grit.size() < MAX_GRIT:
		o.merge({"l": 0}, false)
		grit.append(o)


func _step_grit() -> void:
	for q in range(grit.size() - 1, -1, -1):
		var g: Dictionary = grit[q]
		g.l += 1
		g.x += g.vx
		g.y += g.vy
		g.z += g.vz
		g.vz -= 0.12
		var h := gz(g.x, g.y)
		if g.z < h:
			g.z = h
			g.vz = -g.vz * 0.3
			g.vx *= 0.6
			g.vy *= 0.6
		if g.l >= g.L:
			grit.remove_at(q)


# --- Dust (approved: billow puffs that fade out) --------------------------------

func add_puff(x: float, y: float, z: float, R: float, L: float, vx: float, vy: float, vz: float) -> void:
	if puffs.size() > MAX_PUFFS:
		dropped += 1
		return
	puffs.append({"x": x, "y": y, "z": z, "r": R * 0.35, "R": R, "l": 0, "L": L, "vx": vx, "vy": vy, "vz": vz})


## The bench's dust(): `kind` small (a landing cloud `size` big), impact (9 big
## puffs), hit (4) or tile (2); `s` scales the count (and an impact's size).
func dust(r: RandomNumberGenerator, x: float, y: float, z: float, s: float, dx: float, dy: float, kind: String,
		size: float = 0.0) -> void:
	s *= P.damt
	if s <= 0.0:
		return
	if kind == "small":
		var R := size * P.land * P.dsize
		if R < 0.8:
			return
		add_puff(x, y, z, R, (28.0 + R * 5.0) * P.dlife, 0, 0, 0.06 * P.rise)
		if R > 3.5:
			add_puff(x + (r.randf() - 0.5) * R * 0.6, y + (r.randf() - 0.5) * R * 0.6, z, R * 0.7,
					(24.0 + R * 4.0) * P.dlife, (r.randf() - 0.5) * 0.1, (r.randf() - 0.5) * 0.1, 0.06 * P.rise)
		return
	var base_n := 9 if kind == "impact" else 4 if kind == "hit" else 2 if kind == "tile" else 1
	var n := maxi(1, roundi(base_n * minf(1.5, s)))
	var j := 5.0 if kind == "impact" else 1.5 if kind == "hit" else 2.0
	for k in n:
		var a := r.randf() * TAU
		var q := r.randf() * j
		var sp := (0.3 if kind == "impact" else 0.12) * (0.5 + r.randf()) * P.travel
		var size0 := 4.0 if kind == "impact" else 2.3 * P.hitc if kind == "hit" else 2.2
		var size1 := 1.8 * P.hitc if kind == "hit" else 2.5
		var R := (size0 + r.randf() * size1) * P.dsize * (minf(1.0, s) if kind == "impact" else 1.0)
		add_puff(x + cos(a) * q, y + sin(a) * q, z + r.randf() * 2.0, R, (75.0 if kind == "impact" else 50.0) * P.dlife,
				cos(a) * sp + dx * 0.1 * P.travel, sin(a) * sp + dy * 0.1 * P.travel, 0.12 * P.rise)


func _step_dust() -> void:
	for q in range(puffs.size() - 1, -1, -1):
		var o: Dictionary = puffs[q]
		o.l += 1
		o.x += o.vx
		o.y += o.vy
		o.vx *= 0.965
		o.vy *= 0.965
		o.z += o.vz
		o.vz *= 0.98
		var q2: float = o.l / o.L
		var target: float = o.R * (1.0 + 0.25 * q2) * ((1.0 - 0.5 * (q2 - 0.7) / 0.3) if q2 > 0.7 else 1.0)
		o.r += (target - o.r) * 0.12
		if o.l >= o.L:
			puffs.remove_at(q)


## A puff's opacity now: (1 − life share)^2.5, in eight flat steps.
static func puff_alpha(o: Dictionary) -> float:
	var a := pow(maxf(0.0, 1.0 - float(o.l) / float(o.L)), P.fcurve)
	return ceilf(a * 8.0) / 8.0


# --- Cracks (approved: snap open, seal from the tips) ---------------------------

func add_cracks(c: EarthCracks) -> EarthCracks:
	crack_sets.append(c)
	return c


# --- Tile heave (approved: whole tiles, an expanding ring) ----------------------

## A ring from (x, y): lift l0 px next to it falling to l1 at `reach` tiles, at
## `spd` cells a frame from radius r0; `cone` [dir x, dir y, half angle] limits it.
func add_shock(sh: Dictionary) -> void:
	sh.merge({"t0": frame, "spd": P.wspd, "r0": 0.0, "cone": []}, false)
	shocks.append(sh)


func _shock_val(sh: Dictionary, cx: float, cy: float) -> float:
	var T := float(frame - int(sh.t0))
	if T < 0.0:
		return 0.0
	var R: float = sh.r0 + T * sh.spd
	var reach: float = sh.reach * 16.0
	var d := Vector2(cx - sh.x, cy - sh.y).length()
	if d < 8.0 or d > reach + 0.5:
		return 0.0
	var cone: Array = sh.cone
	if not cone.is_empty():
		var u := Vector2(cx - sh.x, cy - sh.y) / d
		if u.dot(Vector2(cone[0], cone[1])) < cos(float(cone[2])):
			return 0.0
	var q := clampf((d - 16.0) / maxf(1.0, reach - 16.0), 0.0, 1.0)
	var A: float = sh.l0 + (sh.l1 - sh.l0) * q
	var x := (d - R) / P.wwid
	return A * exp(-x * x)


## This frame's heave: every shock's ring at each tile's centre, the kinds' own
## offsets and rumbles. A tile dropping back from 3 px or more raises dust.
func _compose_heave(r: RandomNumberGenerator) -> void:
	shocks = shocks.filter(func(sh): return (frame - int(sh.t0)) * float(sh.spd) < float(sh.reach) * 16.0 + 3.0 * P.wwid + 40.0)
	var hv := {}
	for sh in shocks:
		var c := tile_of(sh.x, sh.y)
		var n := ceili(float(sh.reach)) + 1
		for j in range(-n, n + 1):
			for i in range(-n, n + 1):
				var t := c + Vector2i(i, j)
				var v := _shock_val(sh, t.x * 16 + 8.0, t.y * 16 + 8.0)
				if v > 0.0:
					hv[t] = maxf(float(hv.get(t, 0.0)), v)
	var out := {}
	for t in hv:
		var h := roundi(hv[t])
		var before := int(_th.get(t, 0))
		if before >= 3 and h <= 1 and h < before:
			var g := grid.height_at(t) * 8.0 if grid != null and grid.in_bounds(t) else 0.0
			dust(r, t.x * 16 + 8.0, t.y * 16 + 8.0, g + float(base.get(t, 0.0)), before / 8.0 * 0.6, 0, 0, "tile")
		if h != 0:
			out[t] = h
	for t in _th:
		if not hv.has(t) and int(_th[t]) >= 3:
			var g := grid.height_at(t) * 8.0 if grid != null and grid.in_bounds(t) else 0.0
			dust(r, t.x * 16 + 8.0, t.y * 16 + 8.0, g, int(_th[t]) / 8.0 * 0.6, 0, 0, "tile")
	_th = out.duplicate()
	for t in base:
		out[t] = int(out.get(t, 0)) + roundi(base[t])
	for t in jit:
		if ((frame >> 1) + t.x * 7 + t.y * 13) & 1:
			out[t] = int(out.get(t, 0)) + 1
	heave = {}
	for t in out:
		if int(out[t]) != 0:
			heave[t] = int(out[t])


# --- Stepping -------------------------------------------------------------------

var _r := RandomNumberGenerator.new()


## One frame of everything shared (kinds step themselves first and fill base/jit).
func step() -> void:
	_compose_heave(_r)
	for c in crack_sets:
		c.grow()
	crack_sets = crack_sets.filter(func(c): return not c.done(frame))
	for q in range(pieces.size() - 1, -1, -1):
		var o: Dictionary = pieces[q]
		_phys(o)
		if o.rest:
			_vanish(o)
		if vanish_progress(o) >= 1.0 or int(o.l) > 900:
			pieces.remove_at(q)
	_step_grit()
	_step_dust()
	for id in shake.keys():
		shake[id] *= 0.85
		if shake[id] < 0.05:
			shake.erase(id)
	frame += 1


func add_shake(caster_id: int, px: float) -> void:
	shake[caster_id] = maxf(float(shake.get(caster_id, 0.0)), px)


## Nothing left to step or draw.
func idle() -> bool:
	return pieces.is_empty() and grit.is_empty() and puffs.is_empty() and crack_sets.is_empty() \
			and shocks.is_empty() and heave.is_empty() and base.is_empty() and jit.is_empty()
