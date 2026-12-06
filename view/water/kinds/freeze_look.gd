class_name FreezeLook
extends WaterKind
## Freeze (W31), the bench's A.W31: on a dry enemy, a thin run of water goes from the ice
## source to it first (`wetRun` frames) and wets it; then the ice block (WaterEffects, from
## the host's frozen state). A dry target that could not freeze sparkles and is chilled.

var ch := WaterChain.new()
var src := {}
var wet_first := false


func begin() -> void:
	wet_first = bool(e.get("wet_first", false))
	if wet_first:
		src = ice_source()
		if src.k == "wet":
			fx.parts.splash_at(src.X, src.Y, src.z + 1.0, 4, 0.6)


func step() -> bool:
	var q := fx.actor(target_id)
	if wet_first and q != null:
		var R_ := maxf(4.0, roundf(v("wetRun")))
		var qg := fx.unit_ground(target_id, q.move.pos)
		var S0 := Vector3(src.X, src.Y, src.z + 1.0)
		var E := Vector3(qg.x, qg.y, qg.z + 10.0)
		var head := WaterRopeMath.ramp(ct, R_)
		var tail := WaterRopeMath.ramp(ct - R_ - 2.0, 16.0)
		if tail >= 0.999:
			ch.set_pts([])
		else:
			var pts := []
			for k in 19:
				var u := lerpf(tail, head, k / 18.0)
				pts.append(S0.lerp(E, u) + Vector3(0, 0, 6.0 * sin(PI * u)))
			ch.set_pts(pts)
			ch.fr = fx.f
			var th := v("thin")
			ch.rad_f = func(_u: float, _uu: float) -> float: return th
	if q != null and ct == (roundi(v("wetRun")) + 2 if wet_first else 2) and not q.buffs.has(&"water_frozen", fx._now):
		var qg := fx.unit_ground(target_id, q.move.pos)
		fx.parts.sparkle(qg.x, qg.y, qg.z, 4, 10.0, 6.0)
	ct += 1
	return ct < (roundi(v("wetRun")) + 40 if wet_first else 24)


func paint(wp: WaterPaint) -> void:
	if ch.n() > 0:
		WaterChain.paint(wp, ch.pieces(0.0, 0.0, 0.0), pal(), op(), fx.f)
