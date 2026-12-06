class_name IceSlideLook
extends WaterKind
## Ice Slide (W25), the bench's A.W25: an ice trail under the skating hero (the host moves
## the hero), ice chips kicked back; the trail melts away over `life` s.

var trail: Array = []  ## {x, y, l, L}
var lp := Vector2.INF
var g := Vector2.ZERO


func begin() -> void:
	g = gdir()


func step() -> bool:
	var T := maxf(4.0, roundf(v("dur") * WaterLook.FPS))
	var h := hero()
	var life := v("life") * WaterLook.FPS
	if ct <= T + 2:
		var X := Vector2(h.x, h.y)
		if lp == Vector2.INF:
			lp = X
			trail.append({"x": X.x, "y": X.y, "l": life, "L": life})
		var dd := X.distance_to(lp)
		var ns := maxi(1, ceili(dd / 1.2))
		if dd > 0.01:
			for m in range(1, ns + 1):
				var q := lp.lerp(X, float(m) / ns)
				trail.append({"x": q.x, "y": q.y, "l": life, "L": life})
		lp = X
		if dd > 0.01:
			var n := v("chips")
			while n > 0.0:
				if n < 1.0 and rnd() > n:
					break
				n -= 1.0
				fx.parts.chips(X.x - g.x * 3.0, X.y - g.y * 3.0, h.z + 1.0, 1, -g.x * 0.8, -g.y * 0.8, 0.6)
	for t in trail:
		t.l -= 1.0
	trail = trail.filter(func(t): return t.l > 0.0)
	ct += 1
	return ct <= T + 2 or not trail.is_empty()


func paint(wp: WaterPaint) -> void:
	var w := v("w")
	var ry := maxf(0.6, w * 0.6) + 0.5
	var rx := ry * 2.0
	wp.force_layer = "behind"
	var seen := {}
	for t in trail:
		var life: float = t.l / t.L
		var s := WaterPaint.scr(t.x, t.y, fx.ground_z(t.x, t.y))
		wp.at(t.x, t.y)
		for yy in range(-ceili(ry), int(ry) + 1):
			for xx in range(-ceili(rx), int(rx) + 1):
				var e2 := (xx / rx) * (xx / rx) + (yy / ry) * (yy / ry)
				if e2 > 1.0:
					continue
				var x := roundi(s.x + xx)
				var y := roundi(s.y + yy)
				var key := Vector2i(x, y)
				if seen.has(key) or WaterIce.nzs(x, y, 3.0) > life * 1.3:
					continue
				seen[key] = true
				wp.px(x, y, WaterPal.I_SH if e2 > 0.6 else (WaterPal.I_HI if WaterIce.nzs(x, y, 5.0) > 0.7 else WaterPal.I_BODY))
	wp.force_layer = ""
