class_name WaterChain
extends RefCounted
## The Water bench's chain of water points (Chain) and its shared renderer (ropePieces,
## drawStamps, drawBlob, mergePieces): rippled slices lit by a sun at the top left, an
## outline away from the sun, highlight pixels on the lit side, ground shadows that darken
## what is under them, loose blobs, drops, puddles and mist. Every water effect made of
## points (feeds, jets, arms, rings, streams) is a WaterChain drawn through here.
##
## Points are ground px (absolute, WaterPaint) with z in art px above a base height given
## when drawing (the ground under the effect). Per-chain options: sun, left_hi (highlights
## only on the left: the bench's leftHi, used by the octopus ring), no_shadow, blob_k,
## rad_f (Callable(f, u) -> radius), wscale, rboost.

const RIPPLE_LEN := 12.0
const HOOP_RIPPLE_LEN := 14.0
const RIPPLE_AMP := 0.7
const HOOP_RIPPLE_AMP := 0.8
const RIPPLE_SPEED := 0.12
const HOOP_RIPPLE_SPEED := 0.08
const HOOP_BASE_R := 2.0
const THICK := 1.5
const BODY_GROW := 0.2
const FACE_T := 0.75
const HI_MIN_R := 1.6
const HI2_MIN_R := 2.1
const SHADE2_MIN_R := 1.6
const SOAK_TIME := 110.0
const SHADOW_DARKEN := 0.3
const SUN := Vector2(-0.70710678, -0.70710678)


class Pt:
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var px := 0.0
	var py := 0.0
	var pz := 0.0
	var dark := 0.0
	var gone := false
	var id := 0


var R: Array = []          ## Pt
var conn: Array = []       ## bool per link
var strength: Array = []   ## strength per link
var fr := 0.0              ## the frame counter (ripples)
var sb := -1.0             ## stance-2 blend (hoop) or -1
var wrap := false
var wrap_str := 0.0
var closed := false
var drops: Array = []      ## {x, y, z}
var lost: Array = []       ## {x, y, l}
var mists: Array = []      ## {x, y, z, l, L0, k}
var wscale := 1.0
var rboost := 1.0
var rad_f: Callable
var no_shadow := false
var sun := SUN
var left_hi := 0
var blob_k := 1.0
var st := ""


## Sets the points (Vector3 ground x, y, z or Dictionaries with x, y, z, dark), all linked.
func set_pts(pts: Array) -> void:
	while R.size() < pts.size():
		var p := Pt.new()
		var q = pts[R.size()]
		p.id = R.size()
		p.x = _x(q)
		p.y = _y(q)
		p.z = _z(q)
		p.px = p.x
		p.py = p.y
		p.pz = p.z
		R.append(p)
	R.resize(pts.size())
	for i in pts.size():
		var p: Pt = R[i]
		var q = pts[i]
		p.px = p.x
		p.py = p.y
		p.pz = p.z
		p.x = _x(q)
		p.y = _y(q)
		p.z = _z(q)
		p.dark = float(q.get("dark", 0.0)) if q is Dictionary else 0.0
	conn = []
	strength = []
	for i in maxi(0, pts.size() - 1):
		conn.append(true)
		strength.append(1.0)
	wrap = closed and pts.size() > 2
	wrap_str = 1.0


static func _x(q) -> float:
	return q.x if q is Vector3 else float(q.x)


static func _y(q) -> float:
	return q.y if q is Vector3 else float(q.y)


static func _z(q) -> float:
	return q.z if q is Vector3 else float(q.z)


func n() -> int:
	return R.size()


## The bench's rope radius along the chain (f 0..1) at frame fr.
static func rad(f: float, fr_: float) -> float:
	return 0.5 + 1.3 * sin(PI * (0.12 + f * 0.82)) + sin(f * 4.0 - fr_ * 0.06) * 0.15


static func _ramp(t: float, length: float) -> float:
	if length <= 0.0:
		return 1.0 if t >= 0.0 else 0.0
	var q := clampf(t / length, 0.0, 1.0)
	return q * q * (3.0 - 2.0 * q)


## The draw pieces of this chain at origin (ox, oy) ground px and base height oz (art px):
## {"stamps", "blobs", "drops", "shadows", "puddles", "mists"} (the bench's ropePieces).
func pieces(ox := 0.0, oy := 0.0, oz := 0.0) -> Dictionary:
	var out := {"stamps": [], "blobs": [], "drops": [], "shadows": [], "puddles": [], "mists": []}
	var P := R
	var count := P.size()
	if count == 0 and drops.is_empty() and lost.is_empty() and mists.is_empty():
		return out
	var pr := func(p: Pt) -> Vector2: return WaterPaint.scr(ox + p.x, oy + p.y, oz + p.z)
	var is_gone := func(i: int) -> bool: return (P[i] as Pt).gone
	var lk := func(i: int) -> bool: return conn[i] and float(strength[i]) >= 0.35 and not is_gone.call(i) and not is_gone.call(i + 1)
	var b := _ramp(sb, 1.0) if sb >= 0.0 else 0.0
	var is_closed := wrap and wrap_str >= 0.35 and count > 2
	var segs := []
	var g0 := 0
	while g0 < count and is_gone.call(g0):
		g0 += 1
	var nL := count - g0
	for i in count - 1:
		if lk.call(i):
			segs.append([i, i + 1])
	if is_closed:
		segs.append([count - 1, 0])
	var lit := func(i: int) -> bool:
		return not is_gone.call(i) and (is_closed or (i > 0 and lk.call(i - 1)) or (i < count - 1 and lk.call(i)))
	var shw := 3 if b > 0.5 else (1 if wscale < 0.7 else 2)
	if not no_shadow:
		for sg in segs:
			var a: Pt = P[sg[0]]
			var c: Pt = P[sg[1]]
			if a.z < 1.5 and c.z < 1.5:
				continue
			var sa := WaterPaint.scr(ox + a.x, oy + a.y, oz)
			var sc := WaterPaint.scr(ox + c.x, oy + c.y, oz)
			var k0 := maxi(1, ceili(sa.distance_to(sc)))
			for k in k0 + 1:
				var t := float(k) / k0
				out.shadows.append([sa.lerp(sc, t), shw, ox + lerpf(a.x, c.x, t), oy + lerpf(a.y, c.y, t)])
		for i in count:
			var p: Pt = P[i]
			if not is_gone.call(i) and not lit.call(i) and p.z > 1.5:
				out.shadows.append([WaterPaint.scr(ox + p.x, oy + p.y, oz) - Vector2(1, 0), 3, ox + p.x, oy + p.y])
	for d in drops:
		if float(d.z) > 1.0:
			out.shadows.append([WaterPaint.scr(ox + d.x, oy + d.y, oz), 1, ox + d.x, oy + d.y])
	for l in lost:
		out.puddles.append([WaterPaint.scr(ox + l.x, oy + l.y, oz), float(l.l) / SOAK_TIME, ox + l.x, oy + l.y])
	var total := 0.0
	for sg in segs:
		total += (pr.call(P[sg[0]]) as Vector2).distance_to(pr.call(P[sg[1]]))
	var rl := lerpf(RIPPLE_LEN, HOOP_RIPPLE_LEN, b)
	var kw := TAU * maxf(1.0, roundf(total / rl)) / total if is_closed and total > 0.0 else TAU / rl
	var r_amp := lerpf(RIPPLE_AMP, HOOP_RIPPLE_AMP, b) * rboost
	var rsp := lerpf(RIPPLE_SPEED, HOOP_RIPPLE_SPEED, b)
	var arc := 0.0
	for sg in segs:
		var i: int = sg[0]
		var a: Pt = P[i]
		var c: Pt = P[sg[1]]
		var sa: Vector2 = pr.call(a)
		var sc: Vector2 = pr.call(c)
		var L := sa.distance_to(sc)
		var tx := (sc.x - sa.x) / L if L > 0.0 else 1.0
		var ty := (sc.y - sa.y) / L if L > 0.0 else 0.0
		var qx := -ty
		var qy := tx
		var k0 := maxi(1, ceili(L))
		for s in k0:
			var k := float(s) / k0
			var f := clampf((i - g0 + k) / maxf(1.0, nL - 1.0), 0.0, 1.0)
			var u := (arc + k * L) / (total if total > 0.0 else 1.0)
			var ph := (arc + k * L) * kw - fr * rsp
			var amp := r_amp if is_closed else r_amp * (0.4 + 0.6 * sin(PI * f))
			var x := sa.x + (sc.x - sa.x) * k + qx * amp * sin(ph)
			var y := sa.y + (sc.y - sa.y) * k + qy * amp * sin(ph)
			var rx := tx + qx * amp * kw * cos(ph)
			var ry := ty + qy * amp * kw * cos(ph)
			var rlen := sqrt(rx * rx + ry * ry)
			if rlen <= 0.0:
				rlen = 1.0
			rx /= rlen
			ry /= rlen
			var nx := -ry
			var ny := rx
			if nx * sun.x + ny * sun.y < 0.0:
				nx = -nx
				ny = -ny
			var hoop_r := HOOP_BASE_R * THICK + sin(u * TAU * 3.0 - fr * 0.05) * 0.15
			var radius: float
			if rad_f.is_valid():
				radius = rad_f.call(f, u)
			elif is_closed and b > 0.0:
				radius = hoop_r
			else:
				radius = lerpf(rad(f, fr) + BODY_GROW, hoop_r * (0.5 + 0.5 * sin(PI * clampf(f, 0.04, 0.96))), b)
			radius = maxf(0.55, radius * wscale)
			out.stamps.append({"gx": ox + lerpf(a.x, c.x, k), "gy": oy + lerpf(a.y, c.y, k), "x": x, "y": y, "r": radius,
					"nx": nx, "ny": ny, "face": nx * SUN.x + ny * SUN.y, "dark": lerpf(a.dark, c.dark, k), "lh": left_hi,
					"z": lerpf(a.z, c.z, k)})
		arc += L
	for i in count:
		if not is_gone.call(i) and not lit.call(i):
			var p: Pt = P[i]
			var s: Vector2 = pr.call(p)
			var rr: float
			if rad_f.is_valid():
				rr = rad_f.call(float(i) / maxf(1.0, count - 1.0), 0.0)
			else:
				rr = rad(float(i) / maxf(1.0, count - 1.0), fr) * 0.75 + BODY_GROW * 0.6
			out.blobs.append({"gx": ox + p.x, "gy": oy + p.y, "x": s.x, "y": s.y, "r": maxf(0.8, rr * wscale * blob_k), "gnd": p.z < 1.5})
	if (st == "fly" or st == "return") and count > 0:
		var s0: Vector2 = pr.call(P[0])
		out.blobs.append({"gx": ox + (P[0] as Pt).x, "gy": oy + (P[0] as Pt).y, "x": s0.x, "y": s0.y, "r": 1.5, "gnd": false})
	for d in drops:
		var s := WaterPaint.scr(ox + d.x, oy + d.y, oz + d.z)
		out.drops.append({"gx": ox + d.x, "gy": oy + d.y, "x": s.x, "y": s.y})
	for m in mists:
		var s := WaterPaint.scr(ox + m.x, oy + m.y, oz + m.z)
		out.mists.append({"gx": ox + m.x, "gy": oy + m.y, "x": s.x, "y": s.y, "q": float(m.l) / float(m.L0), "k": int(m.get("k", 0))})
	return out


## Several chains' pieces drawn as one body of water (one outline pass, one body pass...),
## so their joins merge: entries {"chain", "ox", "oy", "oz"}.
static func merge(list: Array) -> Dictionary:
	var o := {"stamps": [], "blobs": [], "drops": [], "shadows": [], "puddles": [], "mists": []}
	for e in list:
		var p: Dictionary = (e.chain as WaterChain).pieces(float(e.get("ox", 0.0)), float(e.get("oy", 0.0)), float(e.get("oz", 0.0)))
		for k in o:
			o[k].append_array(p[k])
	return o


## Paints pieces with palette `pal` (WaterPal) and opacity: shadows and puddles first, then
## per tile the stamps (outline, body, shade, highlights), blobs, drops and mists.
static func paint(wp: WaterPaint, pc: Dictionary, pal: Dictionary, op := 1.0, frame := 0.0) -> void:
	for s in pc.shadows:
		wp.at(s[2], s[3])
		for k in int(s[1]):
			wp.shade(s[0].x + k, s[0].y, 1.0 - SHADOW_DARKEN)
	for l in pc.puddles:
		wp.at(l[2], l[3])
		var w := maxf(1.0, roundf(5.0 * l[1]))
		if l[1] > 0.25:
			wp.rect(l[0].x - w / 2.0, l[0].y, w, 1, pal.out, op)
			wp.rect(l[0].x - w / 2.0, l[0].y - 1, w, 1, pal.body, op)
		else:
			wp.bl(l[0].x, l[0].y, pal.out, op)
	var groups := {}
	for s in pc.stamps:
		_group(groups, s).s.append(s)
	for b in pc.blobs:
		_group(groups, b).b.append(b)
	for d in pc.drops:
		_group(groups, d).d.append(d)
	for m in pc.mists:
		_group(groups, m).m.append(m)
	for key in groups:
		var g: Dictionary = groups[key]
		wp.at(g.gx, g.gy)
		_stamps(wp, g.s, pal, op)
		for b in g.b:
			_blob(wp, b, pal, op)
		for d in g.d:
			wp.bl(d.x, d.y + 1, pal.out, op)
			wp.bl(d.x + 1, d.y + 1, pal.out, op)
			wp.bl(d.x, d.y, pal.drop, op)
			wp.bl(d.x + 1, d.y, pal.drop, op)
			wp.bl(d.x, d.y, pal.hi, op)
		for mm in g.m:
			if mm.q < 0.3 and ((mm.k + (int(frame) >> 2)) & 1) == 1:
				continue
			wp.bl(mm.x, mm.y, pal.hi if mm.q > 0.55 else pal.drop, op)
			if mm.q > 0.7:
				wp.bl(mm.x + 1, mm.y, pal.hi, op)


static func _group(groups: Dictionary, piece: Dictionary) -> Dictionary:
	var p := WaterPaint.tiles_of(Vector2(piece.gx, piece.gy))
	var key := Vector2i(roundi(p.x), roundi(p.y))
	var key2 := "%d,%d,%d" % [key.x, key.y, 1 if (p.x + p.y) < float(key.x + key.y) else 0]
	var g: Dictionary = groups.get(key2, {})
	if g.is_empty():
		g = {"gx": piece.gx, "gy": piece.gy, "s": [], "b": [], "d": [], "m": []}
		groups[key2] = g
	return g


## The bench's drawStamps: glow, outline (offset away from the sun), body, a shade pixel on
## the dark side, highlight pixels on the lit side (left only with left_hi).
static func _stamps(wp: WaterPaint, S2: Array, p: Dictionary, op: float) -> void:
	if S2.is_empty():
		return
	var oc := func(q: Dictionary) -> Color: return WaterPaint.mix(p.out, WaterPal.DARK_OUT, 0.8) if q.dark > 0.5 else p.out
	var bc := func(q: Dictionary) -> Color: return WaterPal.DARK_BODY if q.dark > 0.5 and p.body == WaterPal.BODY else p.body
	var hc := func(q: Dictionary) -> Color: return WaterPal.DARK_HI if q.dark > 0.5 and p.hi == WaterPal.HI else p.hi
	if float(p.get("glow", 0.0)) > 0.0:
		for q in S2:
			wp.disc_a(q.x, q.y, q.r + float(p.get("glow_w", 1.0)) - 0.5, p.glow_c, p.glow * 0.35 * op)
	for q in S2:
		wp.disc_a(q.x - q.nx, q.y - q.ny, q.r, oc.call(q), op)
	for q in S2:
		wp.disc_a(q.x, q.y, q.r, bc.call(q), op)
	for q in S2:
		if q.face > FACE_T and q.r > SHADE2_MIN_R:
			wp.bl(q.x - q.nx * (q.r - 0.45), q.y - q.ny * (q.r - 0.45), oc.call(q), op)
	for q in S2:
		if int(q.lh) != 0 and (q.nx > -0.3 or (int(q.lh) == 1 and q.z < 5.0)):
			continue
		var r: float = q.r
		if r > HI_MIN_R:
			wp.bl(q.x + q.nx * (r - 1.0), q.y + q.ny * (r - 1.0), hc.call(q), op)
			if q.face > FACE_T and r > HI2_MIN_R:
				wp.bl(q.x + q.nx * (r - 2.0), q.y + q.ny * (r - 2.0), hc.call(q), op)
		elif r > 0.9:
			if q.face > 0.3:
				wp.bl(q.x + q.nx * maxf(0.0, r - 1.0), q.y + q.ny * maxf(0.0, r - 1.0), hc.call(q), op)
		elif q.face > FACE_T:
			wp.bl(q.x, q.y, hc.call(q), op)


## The bench's drawBlob: a loose ball of water, lit; flat on the ground when landed.
static func _blob(wp: WaterPaint, b: Dictionary, p: Dictionary, op: float) -> void:
	if b.gnd:
		wp.rect(b.x - 1, b.y, 4, 1, p.out, op)
		wp.rect(b.x - 1, b.y - 1, 4, 1, p.body, op)
		return
	wp.disc_a(b.x - SUN.x, b.y - SUN.y, b.r, p.out, op)
	wp.disc_a(b.x, b.y, b.r, p.body, op)
	if b.r > SHADE2_MIN_R:
		wp.bl(b.x - SUN.x * (b.r - 0.45), b.y - SUN.y * (b.r - 0.45), p.out, op)
	if b.r > HI_MIN_R - 0.4:
		wp.bl(b.x + SUN.x * (b.r - 1.0), b.y + SUN.y * (b.r - 1.0), p.hi, op)
