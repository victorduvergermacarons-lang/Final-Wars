class_name FrostRingLook
extends WaterKind
## Frost Ring (W26), the bench's A.W26: the hoop's water spreads out to the ring's radius at
## the ground (`out` frames), then a ring of frost spikes rises at its edge and a frost
## disk covers the ground inside, fading; the spikes break into chips after `hold` s.

var ring := WaterChain.new()
var spk: Array = []
var disk := 0.0
var c0 := Vector3.ZERO


func begin() -> void:
	c0 = hero()
	ring.closed = true


func step() -> bool:
	var O := roundf(v("out"))
	var h := hero()
	var R2 := hv("r") * tile_px()
	var hold := roundf(v("hold") * WaterLook.FPS)
	if ct <= O + 1:
		var k := WaterRopeMath.ramp(ct, O)
		var r := lerpf(13.0, R2, k)
		var z := lerpf(18.0, 3.0, k)
		var pts := []
		for i in 32:
			var a := float(i) / 32.0 * TAU
			pts.append(Vector3(cos(a) * r, sin(a) * r, z))
		ring.set_pts(pts)
		ring.fr = fx.f
		var th := lerpf(2.2 * v("rw0") * 2.0, 2.2 * v("rw") * 2.0, k)
		ring.rad_f = func(_u: float, _uu: float) -> float: return th
	else:
		ring.set_pts([])
	if ct == int(O + 2):
		c0 = h
		var n := roundi(v("spikes"))
		for i in n:
			var a := float(i) / n * TAU + rnd() * 0.1
			var r := R2 * (0.9 + rnd() * 0.15)
			spk.append({"x": h.x + cos(a) * r, "y": h.y + sin(a) * r, "h": v("sh") * (0.6 + rnd() * 0.6), "t": 0.0, "lean": (rnd() - 0.5) * 2.0})
		disk = 1.0
	for s in spk:
		s.t += 1.0
	if disk > 0.0 and ct > O + 2:
		disk = maxf(0.0, 1.0 - (ct - O - 2) / (hold + 30.0))
	if ct == int(O + 2 + hold):
		for s in spk:
			fx.parts.chips(s.x, s.y, fx.ground_z(s.x, s.y) + s.h * 0.5, 2, 0.0, 0.0, 0.6)
		spk.clear()
	ct += 1
	return ct < O + hold + 40


var frost: WaterFrostTex


func paint(wp: WaterPaint) -> void:
	var h := hero()
	if ring.n() > 0:
		WaterChain.paint(wp, ring.pieces(h.x, h.y, h.z), pal(), op(), fx.f)
	if disk > 0.0:
		if frost == null:
			frost = WaterFrostTex.new()
			var R2 := hv("r") * tile_px()
			var cs := WaterPaint.scr(c0.x, c0.y, 0.0)
			var c := c0
			frost.set_static(fx.ground_z, Rect2(cs.x - R2 - 6.0, cs.y - R2 * 0.5 - 4.0, R2 * 2.0 + 12.0, R2 + 8.0),
					func(X: float, Y: float) -> float:
						var d := Vector2(X - c.x, Y - c.y).length()
						return 1.6 if d <= R2 + WaterIce.nzs(int(X), int(Y * 0.5), 5.0) * 5.0 else 0.0,
					func(X: float, Y: float) -> bool: return Vector2(X - c.x, Y - c.y).length() > R2 - 3.0)
		frost.update(v("disk") * disk * op())
		frost.paint(wp)
	for s in spk:
		var sp := WaterPaint.scr(s.x, s.y, fx.ground_z(s.x, s.y))
		wp.at(s.x, s.y)
		WaterIce.spike(wp, sp.x, sp.y, s.h * WaterRopeMath.ramp(s.t, 6.0), 2.0, s.lean)
