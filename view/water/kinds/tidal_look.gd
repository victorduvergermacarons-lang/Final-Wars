class_name TidalLook
extends WaterKind
## Tidal Resurgence (W23), the bench's A.W23 with TIDE_V 15: the river (or pouch) water runs
## to the hero's feet, then a wave like Water Pulse's rolls to each fallen ally within reach
## (the host's list: "allies" [[id, stop tiles, blocked], ...]). A wave a tall block stops
## bursts into foam and goes no further. A wave that arrives wraps its ally in a whirl of
## water (simplified from the bench's vortex bubble: two spinning rings and flecks), holds
## it, then flings it outward as the host revives the ally (pluses).

var o := Vector3.ZERO
var src := {}
var feed := WaterChain.new()
var ws: Array = [] ## {q, g, D, s, H, tr, st, t, pr, fade, cx, cy, H0, w_mul, rings, fl}


func begin() -> void:
	o = hero()
	src = source()
	for a in e.get("allies", []):
		var q: Actor = fx.actor(int(a[0]))
		if q == null:
			continue
		var qg := fx.unit_ground(q.id, q.move.pos)
		var dv := Vector2(qg.x - o.x, qg.y - o.y)
		var D := maxf(1.0, dv.length())
		var stop := float(a[1]) * tile_px() if bool(a[2]) else INF
		ws.append({"q": q.id, "g": dv / D, "D": D, "s": v("start"), "H": 0.0, "tr": 0.0, "st": "run", "t": 0, "pr": 0.0,
				"fade": 1.0, "stop": stop, "w_mul": 1.0, "rings": [WaterChain.new(), WaterChain.new()], "fl": [], "end": 0.0, "up": false})


func step() -> bool:
	var h := hero()
	var rh := v("rh")
	var T := roundf(v("colT") * WaterLook.FPS)
	var FT := maxf(1.0, roundf(v("feedT")))
	var U_ := maxf(1.0, roundf(v("rise")))
	var moving := ct >= FT + U_
	var tail := WaterRopeMath.ramp(ct - FT - U_, maxf(2.0, v("feedOut"))) if moving else 0.0
	if tail < 0.97:
		var riv: bool = src.k == "river"
		var S0 := Vector3(src.X, src.Y, src.z) if riv else Vector3(h.x + POUCH.x, h.y + POUCH.y, h.z + POUCH.z)
		var E := Vector3(h.x, h.y + 2.0, h.z + 1.0)
		var reach := WaterRopeMath.ramp(ct, FT)
		var pts := []
		for k in 15:
			var u := lerpf(tail, reach, float(k) / 14.0)
			pts.append(S0.lerp(E, u) + Vector3(0, 0, (10.0 if riv else 4.0) * sin(PI * u)))
		feed.set_pts(pts)
		feed.fr = fx.f
		var th := v("feed") * (1.0 - tail * 0.6)
		var ff := fx.f
		feed.rad_f = func(u: float, _uu: float) -> float: return th * (0.7 + 0.3 * sin(u * 14.0 - ff * 0.6))
		if riv and ct % 3 == 0:
			fx.parts.splash_at(S0.x, S0.y, S0.z + 1.0, 1, 0.5)
	else:
		feed.set_pts([])
	if ct < FT + U_:
		for w in ws:
			w.H = 0.0 if ct < FT else rh * 0.55 * WaterRopeMath.ramp(ct - FT, U_)
		ct += 1
		return true
	var busy := false
	for w in ws:
		w.t += 1
		var q: Actor = fx.actor(int(w.q))
		match String(w.st):
			"blocked":
				w.H *= 0.65
				w.w_mul = 1.0 + 0.6 * WaterRopeMath.ramp(w.t, 30)
				w.fade = 1.0 - WaterRopeMath.ramp(w.t - 26, 40)
				if w.t < 6:
					fx.parts.foam_burst(w.cx, w.cy, w.g.x, w.g.y, v("ww"), w.H0, 10, o.z)
				if w.t >= 70:
					w.st = "done"
					w.fade = 0.0
			"run":
				w.s += v("speed")
				var g: Vector2 = w.g
				if w.s >= float(w.stop):
					w.s = float(w.stop)
					w.st = "blocked"
					w.t = 0
					w.cx = o.x + g.x * w.s
					w.cy = o.y + g.y * w.s
					w.H0 = w.H
					continue
				var pr := clampf(w.s / w.D, 0.0, 1.0)
				w.pr = pr
				w.H = rh * (lerpf(0.55, 1.0, WaterRopeMath.ramp(pr, 0.3)) if pr < 0.3 else (1.0 if pr < 0.633 else 1.0 - 0.75 * WaterRopeMath.ramp(pr - 0.633, 0.367)))
				w.tr = minf(v("trail"), maxf(0.0, w.s - v("start")) * 0.8)
				var pd := Vector2(-g.y, g.x)
				var ww := v("ww")
				var bow := v("bow")
				var sp := v("spray")
				while sp > 0.0:
					if sp < 1.0 and rnd() > sp:
						break
					sp -= 1.0
					var l := (rnd() - 0.5) * ww * 0.9
					var u := 2.0 * l / ww
					fx.parts.add({"k": "drop", "X": o.x + g.x * (w.s + bow * (1.0 - u * u)) + pd.x * l, "Y": o.y + g.y * (w.s + bow * (1.0 - u * u)) + pd.y * l,
							"z": o.z + w.H * (0.9 + rnd() * 0.2), "vx": g.x * (1.0 + rnd()) + (rnd() - 0.5) * 0.6, "vy": g.y * (1.0 + rnd()) + (rnd() - 0.5) * 0.6,
							"vz": 0.6 + rnd() * 1.2, "l": 0.0, "L": 30.0})
				if w.s >= w.D - 6.0:
					w.st = "wrap"
					w.t = 0
					if q != null:
						var qg := fx.unit_ground(q.id, q.move.pos)
						fx.parts.splash_at(qg.x, qg.y, qg.z + 6.0, 8, 1.0)
						fx.parts.foam_burst(qg.x - g.x * 5.0, qg.y - g.y * 5.0, g.x, g.y, 16.0, 14.0, 30, qg.z)
					for k in 26:
						var a := rnd() * TAU
						var r := sqrt(rnd()) * 0.85
						w.fl.append(Vector2(cos(a) * r, sin(a) * r))
			"wrap":
				var FF := 30.0
				var HOLD := maxf(T, 26.0)
				var EN := 24.0
				w.pr = minf(1.0, w.t / FF)
				w.H = rh * (1.0 - WaterRopeMath.ramp(w.t, 6))
				w.fade = maxf(0.0, 1.0 - w.t / 14.0)
				var qg := fx.unit_ground(int(w.q), q.move.pos if q != null else Vector2.ZERO)
				if ct % 6 == 0:
					fx.parts.add({"k": "spark", "X": qg.x + (rnd() - 0.5) * 16.0, "Y": qg.y + (rnd() - 0.5) * 6.0, "z": qg.z + rnd() * 14.0, "l": 0.0, "L": 30.0})
				if w.t < FF and w.t % 3 == 0:
					var a := rnd() * TAU
					fx.parts.add({"k": "drop", "X": qg.x + cos(a) * 13.0, "Y": qg.y + sin(a) * 11.0, "z": qg.z + 2.0 + rnd() * 12.0,
							"vx": -sin(a) * 0.7, "vy": cos(a) * 0.7, "vz": 0.3 + rnd() * 0.5, "l": 0.0, "L": 22.0})
				if w.t >= FF + HOLD:
					w.end = minf(1.0, (w.t - FF - HOLD) / EN)
					for k in 3:
						var a := rnd() * TAU
						var r: float = 13.0 + w.end * 8.0
						fx.parts.add({"k": "drop", "X": qg.x + cos(a) * r, "Y": qg.y + sin(a) * r * 0.85, "z": qg.z + 3.0 + rnd() * 12.0,
								"vx": cos(a) * 1.4 - sin(a) * 1.2, "vy": sin(a) * 1.4 + cos(a) * 1.2, "vz": 0.4 + rnd() * 0.8, "l": 0.0, "L": 30.0})
					if w.end >= 0.45 and not w.up:
						w.up = true
						fx.parts.pluses(qg.x, qg.y, qg.z)
					if w.end >= 1.0:
						w.st = "done"
				_spin(w, qg)
		if w.st != "done":
			busy = true
	ct += 1
	return busy or ct < FT + U_ + 10


## The whirl round the ally: two rings tilted against each other, spinning, sized by how far
## the wrap has closed (pr) and flung outward at the end.
func _spin(w: Dictionary, qg: Vector3) -> void:
	var k := WaterRopeMath.ramp(w.pr, 1.0) * (1.0 - float(w.end))
	for si in 2:
		var c: WaterChain = w.rings[si]
		if k <= 0.02:
			c.set_pts([])
			continue
		c.closed = true
		var pts := []
		var tilt := 0.55 if si == 0 else -0.55
		var R := 13.0 * (1.0 + float(w.end) * 0.6)
		for i in 28:
			var a := float(i) / 28.0 * TAU + fx.f * (0.22 if si == 0 else -0.18)
			pts.append(Vector3(cos(a) * R, sin(a) * R * 0.85, 9.0 + sin(a) * tilt * 9.0 + (1.0 - k) * 6.0))
		c.set_pts(pts)
		c.fr = fx.f
		var th := 2.0 * k
		c.rad_f = func(u: float, _uu: float) -> float: return th * (0.75 + 0.25 * sin(u * TAU * 3.0))


func wave_list() -> Array:
	var out := []
	for w in ws:
		if (w.H < 0.3 and w.fade <= 0.01) or w.st == "done":
			continue
		var nk := clampf((float(w.pr) - 1.0 / 3.0) * 1.5, 0.0, 1.0)
		var P := {"X": o.x + w.g.x * w.s, "Y": o.y + w.g.y * w.s, "gx": w.g.x, "gy": w.g.y, "H": w.H,
				"w": v("ww") * lerpf(1.0, v("wEnd"), nk) * float(w.w_mul), "ep": lerpf(2.6, 1.6, nk), "Lb": v("back"), "F": v("face"),
				"lip": v("lip") * clampf((w.H - 4.0) / 8.0, 0.0, 1.0), "trail": w.tr, "bow": v("bow"), "film": v("film") * w.fade, "t": fx.f}
		out.append({"P": P, "done_k": 1.0 - float(w.fade) if w.st != "run" else 0.0, "h": o.z})
	return out


func paint(wp: WaterPaint) -> void:
	if feed.n() > 0:
		WaterChain.paint(wp, feed.pieces(0.0, 0.0, 0.0), pal(), op(), fx.f)
	for w in ws:
		if w.st != "wrap":
			continue
		var q: Actor = fx.actor(int(w.q))
		if q == null:
			continue
		var qg := fx.unit_ground(q.id, q.move.pos)
		var list := []
		for c: WaterChain in w.rings:
			if c.n() > 0:
				list.append({"chain": c, "ox": qg.x, "oy": qg.y, "oz": qg.z})
		if not list.is_empty():
			WaterChain.paint(wp, WaterChain.merge(list), pal(), op(), fx.f)
		# Flecks spinning inside the whirl.
		var C := pal()
		var k := WaterRopeMath.ramp(w.pr, 1.0) * (1.0 - float(w.end))
		var s := WaterPaint.scr(qg.x, qg.y, qg.z + 10.0)
		wp.force_layer = "front"
		wp.at(qg.x, qg.y)
		for p: Vector2 in w.fl:
			var a := atan2(p.y, p.x) + fx.f * 0.2
			var r := p.length()
			wp.bl(s.x + cos(a) * r * 13.0, s.y + sin(a) * r * 9.0, C.hi, 0.8 * k * op())
		wp.force_layer = ""
