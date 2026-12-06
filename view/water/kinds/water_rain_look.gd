class_name WaterRainLook
extends WaterKind
## Healing Rain (W17), the bench's A.W17 with CLOUD_V 2 (burst): the rope's water rises from
## the river (or the pouch) to the stance-1 circle, then spirals up and out, each point
## slowing to a stop over the zone and bursting into a puff of cloud; the puffs rain on the
## zone. The cloud follows the hero for the host's 10 s, then thins out.

const ORB := 24.0
const ZW := 16.0
const SEG := 4.4

var N := 24
var ch := WaterChain.new()
var end_k := 1.0
var puffs: Array = []
var specks: Array = []
var stop_at: Array = []
var stop_p: Array = []
var gone: Array = []
var brk: Array = []
var thr: Array = []
var ph := []
var n_gone := 0
var lead := {}
var aT := 0.0
var th_: Array = []
var rk: Array = []
var until := 0.0
var src := {}
var noise := {}


func begin() -> void:
	var h := hero()
	src = source()
	until = float(e.get("until", at + 10.0))
	N = maxi(8, roundi(v("water")))
	for k in N:
		stop_at.append(-1)
		stop_p.append(Vector3.ZERO)
		gone.append(false)
		brk.append(false)
		var lv := 0 if k % 8 == 7 else (1 if k % 4 == 3 else (2 if k % 2 == 1 else 3))
		thr.append(0.03 + lv * 0.28 + rnd() * 0.05)
	ph = [rnd() * 6.0, rnd() * 6.0, rnd() * 6.0]
	var S0 := Vector3(src.X - h.x, src.Y - h.y, 0.0) if src.k == "river" else POUCH
	var d := Vector2(S0.x, S0.y).length()
	var aP := atan2(S0.y, S0.x)
	var pts := []
	if d > ORB + 1.0:
		var off := acos(ORB / d)
		var c1 := aP + off
		var c2 := aP - off
		var dirf := func(a: float) -> float: return (cos(a) * ORB - S0.x) * sin(a) + (sin(a) * ORB - S0.y) * (-cos(a))
		aT = c1 if dirf.call(c1) > dirf.call(c2) else c2
		var T0 := Vector3(cos(aT) * ORB, sin(aT) * ORB, ZW)
		for k in 17:
			var u := float(k) / 16.0
			pts.append(S0.lerp(T0, u) + Vector3(0, 0, 3.0 * sin(PI * u)))
	else:
		aT = aP
		for k in 9:
			var u := float(k) / 8.0
			var r := lerpf(maxf(1.0, d), ORB, u)
			pts.append(Vector3(cos(aP) * r, sin(aP) * r, lerpf(S0.z, ZW, u)))
	lead = WaterRopeMath.poly(pts)
	for k in N:
		var w := float(k) / (N - 1) if N > 1 else 0.0
		th_.append(lerpf(v("turns"), v("turnsBack"), w) * TAU)
		rk.append(0.5 + 0.5 * sin(k * 2.39 + ph[2]))


func _pos_at(k: int, sd: float, spr: float) -> Vector3:
	var L0: float = lead.L
	if sd < L0:
		return WaterRopeMath.along(lead, sd / maxf(1e-6, L0))
	var ang := (sd - L0) / ORB
	var u := clampf(ang / float(th_[k]), 0.0, 1.0)
	var e_ := u * u * (3.0 - 2.0 * u)
	var a := aT - ang
	var r := lerpf(ORB, spr * lerpf(v("rIn"), 1.0, rk[k]), e_)
	return Vector3(cos(a) * r, sin(a) * r, ZW + (v("cz") - ZW) * u)


func _speck(p: Vector3, kk: int) -> void:
	for m in kk:
		var a := rnd() * TAU
		var vv := 0.35 + rnd() * 0.5
		specks.append({"p": p, "v": Vector3(cos(a) * vv, sin(a) * vv * 0.8, (rnd() - 0.3) * 0.5), "age": 0, "L": 8 + int(rnd() * 6), "t": 0})


func step() -> bool:
	var T := maxf(1.0, (until - at) * WaterLook.FPS)
	var zc := v("cz")
	var TT := maxf(20.0, v("riseT") * WaterLook.FPS)
	var ff := v("fragFrom")
	var spr := hv("zone") * tile_px() * 0.5 * v("spread")
	var X0 := v("slowAt")
	var XE := X0 + v("settle")
	var L0: float = lead.L
	var tOf := func(x: float) -> float: return clampf((x - X0) / (XE - X0), 0.0, 1.0)
	var gx := func(x: float) -> float: return x if x < X0 else X0 + (1.0 - X0) * (1.0 - pow(1.0 - tOf.call(x), 2.5))
	var LM := 0.0
	for k in N:
		LM = maxf(LM, (L0 + float(th_[k]) * ORB) * XE + k * SEG)
	var sTip := LM * WaterRopeMath.ramp(ct, TT)
	var P := []
	var SC := []
	var FZ := maxf(1.0, roundf(v("fizz")))
	for k in N:
		if gone[k]:
			P.append(null)
			continue
		if int(stop_at[k]) >= 0:
			var a := ct - int(stop_at[k])
			var p: Vector3 = stop_p[k]
			if a >= FZ:
				gone[k] = true
				n_gone += 1
				var R := 3.0 + rnd() * 2.5
				puffs.append({"p": p, "R": R, "r0": R * 0.75, "r": R * 0.75, "gT": 10.0, "age": 0, "ph": rnd() * 6.0})
				for m in 8:
					var ang := m / 8.0 * TAU + rnd() * 0.3
					var vv := 1.1 + rnd() * 0.3
					specks.append({"p": p, "v": Vector3(cos(ang) * vv, sin(ang) * vv * 0.8, 0.15), "age": 0, "L": 10, "t": 2})
				P.append(null)
				continue
			P.append(p)
			SC.append(1.25 + 0.25 * (a + 1) / FZ)
			continue
		var sk := sTip - k * SEG
		if sk < 0.0:
			P.append(null)
			continue
		var Lk := L0 + float(th_[k]) * ORB
		var x := sk / Lk
		var q := _pos_at(k, gx.call(x) * Lk, spr)
		var hh := clampf((q.z - ZW) / maxf(1.0, zc - ZW), 0.0, 1.0)
		var fr := clampf((hh - ff) / maxf(0.001, 1.0 - ff), 0.0, 1.0)
		if k < N - 1 and fr > float(thr[k]):
			brk[k] = true
		var p := Vector3(q.x, q.y, q.z + sin(k * 0.9 + ph[1]) * fr * 2.0)
		if x >= XE:
			stop_at[k] = ct
			stop_p[k] = p
			P.append(p)
			SC.append(1.25)
			continue
		var t: float = tOf.call(x)
		var scv := 1.0
		if t > v("fzFrom"):
			scv = 1.0 + 0.25 * (t - v("fzFrom")) / maxf(0.01, 1.0 - v("fzFrom"))
		P.append(p)
		SC.append(scv)
	for sp in specks:
		sp.age += 1
		sp.p += sp.v
		if int(sp.t) == 2:
			sp.v = Vector3(sp.v.x * 0.8, sp.v.y * 0.8, sp.v.z * 0.85 - 0.01)
		else:
			sp.v = Vector3(sp.v.x * 0.88, sp.v.y * 0.88, sp.v.z * 0.9 - 0.02)
	specks = specks.filter(func(sp): return sp.age < sp.L)
	for pf in puffs:
		pf.age += 1
		pf.r = lerpf(pf.r0, pf.R, WaterRopeMath.ramp(pf.age, pf.gT))
	var pts := []
	var conn := []
	var prev := -2
	for k in N:
		if P[k] == null:
			continue
		if not pts.is_empty():
			conn.append(prev == k - 1 and not brk[k - 1])
		pts.append(P[k])
		prev = k
	ch.set_pts(pts)
	for i in conn.size():
		ch.conn[i] = conn[i]
	ch.fr = fx.f
	var nP := pts.size()
	var sc := SC
	var f0 := fx.f
	ch.rad_f = func(u: float, _uu: float) -> float:
		var i := roundi(clampf(u, 0.0, 1.0) * maxf(0.0, nP - 1))
		return 1.8 * (0.85 + 0.15 * sin(u * 10.0 - f0 * 0.3)) * (float(sc[i]) if i < sc.size() else 1.0)
	ch.blob_k = v("ptK")
	var arrived := float(n_gone) / N
	end_k = 1.0 if ct < T else maxf(0.0, end_k - 0.04)
	var on := arrived if ct < T else minf(arrived, end_k)
	if ct < T and on > 0.15 and not puffs.is_empty():
		var h := hero()
		var n := v("rain") * on
		while n > 0.0:
			if n < 1.0 and rnd() > n:
				break
			n -= 1.0
			var pf: Dictionary = puffs[int(rnd() * puffs.size()) % puffs.size()]
			var X: float = h.x + pf.p.x + (rnd() - 0.5) * pf.r * 2.4
			var Y: float = h.y + pf.p.y + (rnd() - 0.5) * pf.r * 1.4
			fx.parts.add({"k": "rain", "X": X, "Y": Y, "z": h.z + pf.p.z - 2.0, "vz": -v("fall"), "l": 0.0, "L": 60.0})
	ct += 1
	return ct < T + 30


func _nz(x: int, y: int) -> float:
	var hsh := (x * 374761393 + y * 668265263) & 0x7fffffff
	hsh = ((hsh ^ (hsh >> 13)) * 1274126177) & 0x7fffffff
	return float(hsh % 10000) / 10000.0


func paint(wp: WaterPaint) -> void:
	var h := hero()
	if ch.n() > 0:
		WaterChain.paint(wp, ch.pieces(h.x, h.y, h.z), pal(), op(), fx.f)
	var C := pal()
	for p in puffs:
		var opc := v("cop") * lerpf(0.8, 1.0, WaterRopeMath.ramp(p.age, 8.0)) * end_k * op()
		if opc <= 0.01:
			continue
		var X: float = h.x + p.p.x + sin(fx.f * 0.02 + p.ph) * WaterRopeMath.ramp(p.age, 40.0)
		var Y: float = h.y + p.p.y
		var s := WaterPaint.scr(X, Y, h.z + p.p.z + sin(fx.f * 0.03 + p.ph) * WaterRopeMath.ramp(p.age, 40.0))
		var spk := 1.0 - WaterRopeMath.ramp(p.age, v("speckle"))
		var r: float = p.r
		wp.force_layer = "front"
		wp.at(X, Y)
		var yy := -r
		while yy <= r:
			var xx := -r * 1.4
			while xx <= r * 1.4:
				var d := (xx * xx) / (r * r * 1.96) + (yy * yy) / (r * r)
				if d <= 1.0:
					var X2 := roundi(s.x + xx)
					var Y2 := roundi(s.y + yy * 0.6)
					if not (spk > 0.0 and _nz(X2, Y2) < spk * (0.15 + d * 0.55)):
						var c: Color = C.hi if (yy < -r * 0.3 and xx < 0.0) else (C.body if (d > 0.7 and yy > 0.0) else C.drop)
						wp.bl(X2, Y2, c, minf(0.9, opc * 1.2 * (1.0 - d * 0.6)))
				xx += 1.0
			yy += 1.0
		wp.force_layer = ""
	for sp in specks:
		var s := WaterPaint.scr(h.x + sp.p.x, h.y + sp.p.y, h.z + sp.p.z)
		var k_ := 1.0 - float(sp.age) / float(sp.L)
		wp.at(h.x + sp.p.x, h.y + sp.p.y)
		wp.bl(roundi(s.x), roundi(s.y), C.hi if sp.age < 3 else C.drop, 0.9 * k_)
