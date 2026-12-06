class_name WaterPulseLook
extends WaterKind
## Water Pulse (W06), the bench's A.W06 with CRASH_V 4: the feed stream from the river (or
## the pouch) reaches the wave's back, the wave rises ahead of the hero and rolls along the
## line, highest from 30% to two thirds of the way, then dropping; from a third of the way it
## narrows to wEnd and its edges sink; the wet sheet trails behind it into wet ground (the
## host wets the tiles). A tall block stops it in a foam burst.

var o := Vector2.ZERO  ## where it started (ground px)
var g := Vector2.ZERO  ## its direction (ground px, unit)
var s := 0.0
var H := 0.0
var trail := 0.0
var fade := 1.0
var pr := 0.0
var done := false
var end := -1
var crash := {}
var w_mul := 1.0
var feed := WaterChain.new()
var src := {}
var stop := INF
var hit := {}
var base_h := 0.0


func begin() -> void:
	var h := hero()
	o = Vector2(h.x, h.y)
	base_h = h.z
	g = gdir()
	s = v("start")
	src = source()
	stop = float(e.get("stop", INF)) * tile_px() if e.has("stop") else INF


func front() -> Vector2:
	return o + g * s


func step() -> bool:
	var L := hv("len") * tile_px()
	var w := hv("w") * tile_px()
	var FT := maxi(1, roundi(v("feedT")))
	var U_ := maxi(1, roundi(v("rise")))
	var Hc := v("crest")
	var h := hero()
	var fr := front()
	var moving := ct >= FT + U_
	var tail := WaterRopeMath.ramp(ct - FT - U_, maxf(2.0, v("feedOut"))) if moving else 0.0
	var fk := 1.0 - tail * 0.6
	if tail < 0.97:
		var riv: bool = src.k == "river"
		var S0 := Vector3(src.X, src.Y, src.z - base_h) if riv else Vector3(h.x + POUCH.x, h.y + POUCH.y, h.z - base_h + POUCH.z)
		var bk := v("back") * 0.6 if moving else 4.0
		var E := Vector3(fr.x - g.x * bk, fr.y - g.y * bk, 1.0)
		var reach := WaterRopeMath.ramp(ct, FT)
		var pts := []
		var n := 14
		for k in n + 1:
			var u := lerpf(tail, reach, float(k) / n)
			pts.append(Vector3(lerpf(S0.x, E.x, u), lerpf(S0.y, E.y, u), lerpf(S0.z, E.z, u) + (10.0 if riv else 4.0) * sin(PI * u)))
		feed.set_pts(pts)
		feed.fr = fx.f
		var th := v("feed") * fk
		var ff := fx.f
		feed.rad_f = func(u: float, _uu: float) -> float: return th * (0.7 + 0.3 * sin(u * 14.0 - ff * 0.6))
		if riv and ct % 3 == 0:
			fx.parts.splash_at(S0.x, S0.y, base_h + S0.z + 1.0, 1, 0.5)
	else:
		feed.set_pts([])
	if ct < FT + U_:
		H = 0.0 if ct < FT else Hc * 0.55 * WaterRopeMath.ramp(ct - FT, U_)
		ct += 1
		return true
	if not done:
		s += v("speed")
		var blocked := s >= stop
		if blocked:
			s = stop
		pr = clampf(s / L, 0.0, 1.0)
		H = Hc * (lerpf(0.55, 1.0, WaterRopeMath.ramp(pr, 0.3)) if pr < 0.3 else (1.0 if pr < 0.633 else 1.0 - 0.75 * WaterRopeMath.ramp(pr - 0.633, 0.367)))
		trail = minf(v("trail"), maxf(0.0, s - v("start")) * 0.8)
		var f2 := front()
		var pd := Vector2(-g.y, g.x)
		var bow := v("bow")
		var sp := v("spray")
		while sp > 0.0:
			if sp < 1.0 and rnd() > sp:
				break
			sp -= 1.0
			var l := (rnd() - 0.5) * w * 0.9
			var u := 2.0 * l / w
			fx.parts.add({"k": "drop", "X": f2.x + g.x * bow * (1.0 - u * u) + pd.x * l, "Y": f2.y + g.y * bow * (1.0 - u * u) + pd.y * l,
					"z": base_h + H * (0.9 + rnd() * 0.2), "vx": g.x * (1.0 + rnd()) + (rnd() - 0.5) * 0.6, "vy": g.y * (1.0 + rnd()) + (rnd() - 0.5) * 0.6,
					"vz": 0.6 + rnd() * 1.2, "l": 0.0, "L": 30.0})
		# Splash on each enemy as the crest reaches it (the hit itself is the host's).
		for a in fx.enemies_of(caster_id):
			if hit.has(a.id):
				continue
			var q := fx.unit_ground(a.id, a.move.pos)
			var rel := Vector2(q.x, q.y) - o
			var al := rel.dot(g)
			var lat := absf(rel.dot(pd))
			if al < s + bow + 4.0 and al > s - 8.0 and lat < w * 0.5 + 3.0:
				hit[a.id] = true
				fx.parts.splash_at(q.x, q.y, q.z + 12.0, 8, 1.0)
		if s >= L or blocked:
			done = true
			end = ct
			if blocked:
				crash = {"t": 0, "X": f2.x, "Y": f2.y, "H0": H, "w0": w}
			for k in 9:
				var l := (float(k) / 8.0 - 0.5) * w
				fx.parts.splash_at(f2.x + pd.x * l + g.x * bow, f2.y + pd.y * l + g.y * bow, base_h + H * 0.5, 2, 0.9)
	else:
		var t := ct - end
		if not crash.is_empty():
			# CRASH_V 4: the crest explodes into a dome of white water that hangs, then rains
			# down into a spreading pool.
			H *= 0.65
			w_mul = 1.0 + 0.6 * WaterRopeMath.ramp(t, 30)
			fade = 1.0 - WaterRopeMath.ramp(t - 26, 40)
			if t < 6:
				fx.parts.foam_burst(crash.X, crash.Y, g.x, g.y, crash.w0, v("crest"), 10, base_h)
		else:
			H *= 0.8
			fade = 1.0 - WaterRopeMath.ramp(t, 30)
	ct += 1
	return not done or ct < end + (70 if not crash.is_empty() else 32)


func wave_params() -> Dictionary:
	var fr := front()
	var k := clampf((pr - 1.0 / 3.0) * 1.5, 0.0, 1.0)
	return {"X": fr.x, "Y": fr.y, "gx": g.x, "gy": g.y, "H": H,
			"w": hv("w") * tile_px() * lerpf(1.0, v("wEnd"), k) * w_mul, "ep": lerpf(2.6, 1.6, k),
			"Lb": v("back"), "F": v("face"), "lip": v("lip") * clampf((H - 4.0) / 8.0, 0.0, 1.0), "trail": trail,
			"bow": v("bow"), "film": v("film") * fade, "t": fx.f}


func wave_list() -> Array:
	if H < 0.3 and (not done or fade <= 0.01):
		return []
	return [{"P": wave_params(), "done_k": (1.0 - fade) if done else 0.0, "h": base_h}]


func paint(wp: WaterPaint) -> void:
	if feed.n() > 0:
		WaterChain.paint(wp, feed.pieces(0.0, 0.0, base_h), pal(), op(), fx.f)
