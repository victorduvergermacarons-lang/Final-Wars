class_name WaterDashLook
extends WaterKind
## Water Dash (W27), the bench's A.W27: water pours from the river (or the pouch) under the
## hero, rises into a wave and carries the hero along the dash (the host moves the hero);
## the wave's sheet trails behind into wet ground. A tall block in the way bursts into foam.

var o := Vector2.ZERO
var g := Vector2.ZERO
var H := 0.0
var tr := 0.0
var fade := 1.0
var ww := 2.0
var wp := Vector2.ZERO
var src := {}
var feed := WaterChain.new()
var T2 := -1
var foam := {}
var base_h := 0.0
var last := Vector2.ZERO
var moved := 0


func begin() -> void:
	var h := hero()
	o = Vector2(h.x, h.y)
	base_h = h.z
	g = gdir()
	wp = o + g * 4.0
	src = source()
	last = o


func step() -> bool:
	var T := maxf(4.0, roundf(v("dur") * WaterLook.FPS))
	var h := hero()
	var P0 := maxf(1.0, roundf(v("pour")))
	var Hw := v("wh")
	var fk := 1.0 if ct < P0 else 1.0 - WaterRopeMath.ramp(ct - P0, 8.0)
	if fk > 0.02:
		var riv: bool = src.k == "river"
		var S0 := Vector3(src.X, src.Y, src.z) if riv else Vector3(h.x + POUCH.x, h.y + POUCH.y, h.z + POUCH.z)
		var E := Vector3(wp.x - g.x * 6.0, wp.y - g.y * 6.0, base_h + 1.0)
		var u0 := WaterRopeMath.ramp(ct, P0) if ct < P0 else 1.0
		var pts := []
		for k in 13:
			var u := float(k) / 12.0 * u0
			pts.append(S0.lerp(E, u) + Vector3(0, 0, (9.0 if riv else 3.0) * sin(PI * u)))
		feed.set_pts(pts)
		feed.fr = fx.f
		var th := 1.6 * fk
		var ff := fx.f
		feed.rad_f = func(u: float, _uu: float) -> float: return th * (0.7 + 0.3 * sin(u * 14.0 - ff * 0.6))
	else:
		feed.set_pts([])
	if ct < P0:
		H = 0.0
		ct += 1
		return true
	var c := ct - int(P0)
	var GF := maxf(1.0, v("grow"))
	var TT := float(T2) if T2 >= 0 else T
	if c <= TT:
		var X := h.x
		var Y := h.y
		# The host's dash stops at a wall: the wave bursts there.
		if T2 < 0 and c > 2 and Vector2(X, Y).distance_to(last) < 0.05 and Vector2(X, Y).distance_to(o) < hv("len") * tile_px() - 2.0:
			moved += 1
			if moved > 2:
				T2 = c
				foam = {"X": X + g.x * 8.0, "Y": Y + g.y * 8.0, "t": 0}
		last = Vector2(X, Y)
		var gk := WaterRopeMath.ramp(c, GF)
		var tq := float(c) / T
		ww = lerpf(3.0, v("ww"), gk)
		H = Hw * lerpf(0.3, 1.0, gk) * (1.0 - 0.55 * WaterRopeMath.ramp(tq - 0.7, 0.3) if tq > 0.7 else 1.0)
		wp = Vector2(X, Y) + g * 4.0
		tr = minf(v("trail"), Vector2(X, Y).distance_to(o))
		var sp := v("spray")
		while sp > 0.0:
			if sp < 1.0 and rnd() > sp:
				break
			sp -= 1.0
			var l := (rnd() - 0.5) * v("ww")
			fx.parts.add({"k": "drop", "X": wp.x + g.x * 2.0 - g.y * l, "Y": wp.y + g.y * 2.0 + g.x * l, "z": base_h + H * (0.8 + rnd() * 0.3),
					"vx": g.x * (0.6 + rnd()) + (rnd() - 0.5), "vy": g.y * (0.6 + rnd()) + (rnd() - 0.5), "vz": 0.8 + rnd(), "l": 0.0, "L": 30.0})
		if c == int(TT):
			for k in 7:
				var l := (float(k) / 6.0 - 0.5) * v("ww")
				fx.parts.splash_at(wp.x - g.y * l, wp.y + g.x * l, base_h + H * 0.5, 2, 0.8)
		ct += 1
		return true
	if not foam.is_empty() and int(foam.t) < 6:
		fx.parts.foam_burst(foam.X, foam.Y, g.x, g.y, v("ww"), Hw, 8, base_h)
		foam.t = int(foam.t) + 1
	H *= 0.65 if not foam.is_empty() else 0.8
	fade = 1.0 - WaterRopeMath.ramp(c - TT, 40.0 if not foam.is_empty() else 30.0)
	ct += 1
	return c < TT + 42


func wave_list() -> Array:
	if H < 0.3 and fade <= 0.01:
		return []
	var P := {"X": wp.x, "Y": wp.y, "gx": g.x, "gy": g.y, "H": H, "w": ww, "ep": 2.6, "Lb": maxf(5.0, v("back")), "F": 3.0,
			"lip": v("lip") * clampf((H - 3.0) / 6.0, 0.0, 1.0), "trail": tr, "bow": 3.0, "film": fade, "t": fx.f}
	return [{"P": P, "done_k": 1.0 - fade, "h": base_h}]


func paint(wp_: WaterPaint) -> void:
	if feed.n() > 0:
		WaterChain.paint(wp_, feed.pieces(0.0, 0.0, 0.0), pal(), op(), fx.f)
