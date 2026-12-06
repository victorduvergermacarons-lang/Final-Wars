class_name IcePunchLook
extends WaterKind
## Ice Punch (W30), the bench's A.W30: water runs from the ice source to the fist and freezes
## (`form` frames), the punch lands (`punch` frames), chips fly and a frost arc puffs out
## over the cone. The knuckles sprite slot is empty in the bench (nothing drawn).

var ch := WaterChain.new()
var src := {}
var puff := -1
var g := Vector2.ZERO


func begin() -> void:
	src = ice_source()
	g = gdir()
	if src.k == "wet":
		fx.parts.splash_at(src.X, src.Y, src.z + 1.0, 4, 0.6)


func step() -> bool:
	var F := roundf(v("form"))
	var P := roundf(v("punch"))
	var h := hero()
	if ct <= F + 2:
		var S0 := Vector3(src.X, src.Y, src.z + 1.0)
		var E := Vector3(h.x + g.x * v("out"), h.y + g.y * v("out") * 1.2, h.z + 19.0)
		var u0 := WaterRopeMath.ramp(ct, maxf(1.0, F * 0.8))
		var pts := []
		for k in 11:
			var u := float(k) / 10.0 * u0
			pts.append(S0.lerp(E, u) + Vector3(0, 0, 5.0 * sin(PI * u)))
		ch.set_pts(pts.slice(maxi(0, roundi(ct / maxf(1.0, F) * 10.0) - 3)))
		ch.fr = fx.f
		ch.rad_f = func(u: float, _uu: float) -> float: return 1.2 * (0.6 + 0.4 * u)
	else:
		ch.set_pts([])
	if ct == int(F + P):
		var fxp := Vector2(h.x, h.y) + g * v("reach")
		fx.parts.chips(fxp.x, fxp.y, h.z + 18.0, roundi(v("chips")), g.x * 0.8, g.y * 0.8, 0.8)
		puff = 0
	if puff >= 0:
		puff += 1
	ct += 1
	return ct < F + P + 24


func paint(wp: WaterPaint) -> void:
	if ch.n() > 0:
		var k := WaterRopeMath.ramp(ct - roundf(v("form")) * 0.4, roundf(v("form")) * 0.6)
		WaterChain.paint(wp, ch.pieces(0.0, 0.0, 0.0), WaterPal.icy(scheme, mastery, fx.f, k), op(), fx.f)
	if puff < 0 or puff > 18:
		return
	var h := hero()
	var r := hv("len") * tile_px() * (0.5 + puff / 36.0)
	var a0 := g.angle()
	var opc := v("frost") * (1.0 - puff / 18.0) * op()
	wp.force_layer = "front"
	wp.at(h.x + g.x * r, h.y + g.y * r)
	for k in 30:
		var a := a0 + (k / 29.0 - 0.5) * deg_to_rad(hv("arc"))
		var s := WaterPaint.scr(h.x + cos(a) * r, h.y + sin(a) * r, h.z + 14.0 + sin(k) * 3.0)
		wp.bl(s.x, s.y, WaterPal.I_HI, opc)
		wp.bl(s.x + 1, s.y, WaterPal.I_BODY, opc * 0.6)
	wp.force_layer = ""
