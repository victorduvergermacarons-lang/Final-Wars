class_name IcePrisonLook
extends WaterKind
## Ice Prison (W13), the bench's A.W13: the hoop's water lifts into an arc and spreads out
## to the prison's radius (`up` frames), drops; then a ring of frost runs out over the ground
## and a frost disk covers it, fading over 150 frames (the host freezes, then wets the
## ground). Each frozen enemy's block is the shared Frozen look.

const HOOP_R := 20.0

var ring := WaterChain.new()
var wave := -1.0
var disk := 0.0
var c0 := Vector3.ZERO


func begin() -> void:
	ring.closed = true
	c0 = hero()


func step() -> bool:
	var Up := roundf(v("up"))
	var h := hero()
	var R2 := hv("r") * tile_px()
	if ct <= Up:
		var k := WaterRopeMath.ramp(ct, Up)
		var r := lerpf(HOOP_R, R2, k)
		var z := lerpf(16.0, 34.0, sin(PI * clampf(ct / Up, 0.0, 1.0)) * 0.8)
		var pts := []
		for i in 33:
			var a := float(i) / 33.0 * TAU + fx.f * 0.03
			pts.append(Vector3(cos(a) * r, sin(a) * r, z))
		ring.set_pts(pts)
		ring.fr = fx.f
		var th := 2.2 * v("rw0") * 2.0
		ring.rad_f = func(_u: float, _uu: float) -> float: return th
	else:
		ring.set_pts([])
	if ct == int(Up + 4):
		c0 = h
		wave = 0.0
		disk = 1.0
		fx.parts.sparkle(h.x, h.y, h.z + 2.0, 12, R2, 6.0)
	if wave >= 0.0:
		wave += 3.0
		if wave > R2 + 8.0:
			wave = -1.0
	if disk > 0.0 and ct > Up + 4:
		disk = maxf(0.0, 1.0 - (ct - Up - 4.0) / 150.0)
	ct += 1
	return ct < Up + 160


var frost: WaterFrostTex


func paint(wp: WaterPaint) -> void:
	var h := hero()
	if ring.n() > 0:
		WaterChain.paint(wp, ring.pieces(h.x, h.y, h.z), WaterPal.icy(scheme, mastery, fx.f, WaterRopeMath.ramp(ct, roundf(v("up")))), op(), fx.f)
	var R2 := hv("r") * tile_px()
	if disk > 0.0:
		if frost == null:
			frost = WaterFrostTex.new()
			var cs := WaterPaint.scr(c0.x, c0.y, 0.0)
			var c := c0
			frost.set_static(fx.ground_z, Rect2(cs.x - R2 - 6.0, cs.y - R2 * 0.5 - 4.0, R2 * 2.0 + 12.0, R2 + 8.0),
					func(X: float, Y: float) -> float:
						return 1.6 if Vector2(X - c.x, Y - c.y).length() <= R2 + WaterIce.nzs(int(X), int(Y * 0.5), 5.0) * 5.0 else 0.0)
		frost.update(v("disk") * disk * op())
		frost.paint(wp)
	if wave >= 0.0:
		var th := roundi(v("ring"))
		wp.force_layer = "behind"
		for k in 96:
			var t := float(k) / 96.0 * TAU
			for s in th:
				var r := wave - s
				if r <= 0.0:
					continue
				var X := c0.x + cos(t) * r
				var Y := c0.y + sin(t) * r
				var sp := WaterPaint.scr(X, Y, fx.ground_z(X, Y))
				wp.at(X, Y)
				wp.bl(sp.x, sp.y, WaterPal.I_HI if s < 1 else WaterPal.I_BODY, 0.8 * (1.0 - float(s) / th))
		wp.force_layer = ""
