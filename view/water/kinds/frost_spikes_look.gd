class_name FrostSpikesLook
extends WaterKind
## Frost Spikes (W09), the bench's A.W09 (no pillar): a blob of water arcs from the ice
## source to the middle of the 3 x 3 tiles (`arc` frames), then spikes erupt on every tile
## (but water) with a frost sheet under them; they break into chips after `stay` s and the
## frost fades.

var blob := WaterChain.new()
var spk: Array = []
var disk := 0.0
var src := {}
var tiles: Array = []
var cg := Vector3.ZERO


func begin() -> void:
	src = ice_source()
	if src.k == "wet":
		fx.parts.splash_at(src.X, src.Y, src.z + 1.0, 4, 0.6)
	var ct_: Vector2i = e.get("center", Vector2i(to.round()))
	var hh := roundi(hv("zone")) >> 1
	for i in range(-hh, hh + 1):
		for j in range(-hh, hh + 1):
			tiles.append(ct_ + Vector2i(i, j))
	var g := WaterPaint.ground_of(Vector2(ct_))
	cg = Vector3(g.x, g.y, fx.ground_z(g.x, g.y))


func step() -> bool:
	var A_ := roundf(v("arc"))
	if ct <= A_:
		var u := WaterRopeMath.ramp(ct, A_)
		var s := Vector3(lerpf(src.X, cg.x, u), lerpf(src.Y, cg.y, u), lerpf(src.z + 1.0, cg.z + 2.0, u) + 18.0 * sin(PI * u))
		var pts := []
		for k in 5:
			pts.append(Vector3(s.x - (cg.x - src.X) / A_ * k * 0.8, s.y - (cg.y - src.Y) / A_ * k * 0.8, s.z + k * 0.6))
		blob.set_pts(pts)
		blob.fr = fx.f
	if ct == int(A_):
		blob.set_pts([])
		var per := roundi(v("per"))
		for t: Vector2i in tiles:
			if fx._grid != null and (not fx._grid.in_bounds(t) or fx._grid.is_water(t)):
				continue
			var tg := WaterPaint.ground_of(Vector2(t))
			for k in per:
				spk.append({"x": tg.x + (rnd() - 0.5) * 16.0, "y": tg.y + (rnd() - 0.5) * 16.0, "h": v("sh") * (0.6 + rnd() * 0.6),
						"t": 0.0, "lean": (rnd() - 0.5) * 3.0, "w": (1.5 + rnd()) * v("sw")})
		disk = 1.0
		fx.parts.sparkle(cg.x, cg.y, cg.z + 2.0, 10, 40.0, 10.0)
	var stay := roundf(v("stay") * WaterLook.FPS)
	for s in spk:
		s.t += 1.0
	if ct == int(A_ + stay):
		for s in spk:
			fx.parts.chips(s.x, s.y, fx.ground_z(s.x, s.y) + s.h * 0.4, 2, 0.0, 0.0, 0.5)
		spk.clear()
	if disk > 0.0 and ct > A_:
		disk = maxf(0.0, 1.0 - (ct - A_) / (stay + 90.0))
	ct += 1
	return ct < A_ + stay + 5 or disk > 0.0


var frost: WaterFrostTex


func paint(wp: WaterPaint) -> void:
	if blob.n() > 0:
		WaterChain.paint(wp, blob.pieces(0.0, 0.0, 0.0), pal(), op(), fx.f)
	if disk > 0.0:
		if frost == null:
			frost = WaterFrostTex.new()
			var tl := {}
			for t in tiles:
				tl[t] = true
			var cs := WaterPaint.scr(cg.x, cg.y, 0.0)
			var R := tile_px() * 2.4
			frost.set_static(fx.ground_z, Rect2(cs.x - R * 1.5, cs.y - R * 0.8, R * 3.0, R * 1.6),
					func(X: float, Y: float) -> float:
						var tp := WaterPaint.tiles_of(Vector2(X, Y))
						return 1.6 if tl.has(Vector2i(roundi(tp.x), roundi(tp.y))) else 0.0,
					func(X: float, Y: float) -> bool: return WaterIce.nzs(int(X), int(Y), 5.0) > 0.6)
		frost.update(v("disk") * disk * op())
		frost.paint(wp)
	for s in spk:
		var sp := WaterPaint.scr(s.x, s.y, fx.ground_z(s.x, s.y))
		wp.at(s.x, s.y)
		WaterIce.spike(wp, sp.x, sp.y, s.h * WaterRopeMath.ramp(s.t, 5.0), s.w, s.lean)
