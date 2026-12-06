class_name WaterIce
extends RefCounted
## The Water bench's Frozen block and its shatter (FRZ row; iceShape, drawBlock, shatter):
## an organic block of ice grown over the unit from metaball lumps with a few crystal
## spikes, lit from the top left, its back faces faint behind the unit and its front faces
## see-through over it. Built once per freeze (a few hundred pixels), drawn every frame.
## Bigger at the limit (block half-width 10 -> 14, top 4 -> 7, jag 2 -> 3, chunks 16 -> 24).


## The block's pixels: {"pix": PackedFloat32Array [x, y, kind, colour index]..., "H"}.
## Kinds: 0 face, 1 crystal, 2 edge. Colour index: 0 out, 1 shade, 2 body, 3 hi, 4 mixed.
static func shape(unit_h: float, mastery: float, seed_: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var rnd := func() -> float: return rng.randf()
	var H := unit_h + WaterLook.v(&"FRZ", "top", mastery)
	var bw := WaterLook.v(&"FRZ", "bw", mastery)
	var jag := WaterLook.v(&"FRZ", "jag", mastery)
	var L := []
	var n := 7 + int(rnd.call() * 3.0)
	for k in n:
		var t := float(k) / (n - 1)
		var side: float = (1.0 if k % 2 == 1 else -1.0) * (0.25 + rnd.call() * 0.55)
		L.append({"cx": side * bw * 0.6 * (1.0 - t * 0.35) + (rnd.call() - 0.5) * jag, "cy": -(3.0 + t * (H - 9.0)),
				"rx": bw * (0.8 - 0.28 * t) + rnd.call() * 2.0, "ry": 4.5 + rnd.call() * 3.0 + (1.0 - t) * 2.0})
	L.append({"cx": (rnd.call() - 0.5) * 3.0, "cy": -H + 5.0, "rx": bw * 0.5 + 1.0, "ry": 5.0})
	var CR := []
	var np := 3 + int(rnd.call() * 3.0)
	for k in np:
		var up := k == 0
		var sd := -1.0 if rnd.call() < 0.5 else 1.0
		var a: float = -PI / 2.0 + (rnd.call() - 0.5) * 0.6 if up else -PI / 2.0 + sd * (0.55 + rnd.call() * 0.8)
		CR.append({"x": (rnd.call() - 0.5) * 3.0 if up else sd * bw * (0.55 + rnd.call() * 0.3),
				"y": -H + 4.0 if up else -(H * 0.3 + rnd.call() * H * 0.5), "dx": cos(a), "dy": sin(a),
				"len": 4.0 + rnd.call() * 4.0 if up else 3.0 + rnd.call() * 5.0, "w": 1.3 + rnd.call() * 1.1})
	var field := func(x: float, y: float) -> float:
		var v := 0.0
		for o in L:
			var dx: float = (x - o.cx) / o.rx
			var dy: float = (y - o.cy) / o.ry
			var d := 1.0 - dx * dx - dy * dy
			if d > 0.0:
				v += d * d
		return v
	var in_cr := func(x: float, y: float) -> Variant:
		for c in CR:
			var ex: float = x - c.x
			var ey: float = y - c.y
			var u: float = ex * c.dx + ey * c.dy
			if u < -1.5 or u > c.len:
				continue
			if absf(-ex * c.dy + ey * c.dx) < c.w * (1.0 - maxf(0.0, u) / c.len) + 0.2:
				return c
		return null
	var TH := 0.16
	var inside := func(x: float, y: float) -> bool: return field.call(x, y) > TH or in_cr.call(x, y) != null
	var R_ := ceili(bw * 1.7 + 5.0)
	var sd_ := int(rng.randf() * 97.0)
	var pix := PackedFloat32Array()
	for yi in range(-ceili(H) - 10, 4):
		var y := float(yi)
		for xi in range(-R_, R_ + 1):
			var x := float(xi)
			var fv: float = field.call(x, y)
			var cr = null if fv > TH else in_cr.call(x, y)
			if fv <= TH and cr == null:
				continue
			var edge: bool = not inside.call(x - 1, y) or not inside.call(x + 1, y) or not inside.call(x, y - 1) or not inside.call(x, y + 1)
			var col := 0
			var kind := 0
			if edge:
				col = 0
				kind = 2
			elif cr != null:
				col = 3 if (x - cr.x) * (-cr.dy) + (y - cr.y) * cr.dx < 0.0 else 1
				kind = 1
			else:
				var gx: float = field.call(x + 1, y) - field.call(x - 1, y)
				var gy: float = field.call(x, y + 1) - field.call(x, y - 1)
				var gl := sqrt(gx * gx + gy * gy)
				if gl <= 0.0:
					gl = 1.0
				var lit := (gx + gy) / gl
				var fac := (((xi * 3 + yi * 2 + sd_) % 13) + 13) % 13 == 0
				col = 3 if lit > 0.55 else (2 if lit > -0.25 else 1)
				if fac and lit > -0.4:
					col = 3
				if fv > 1.1 and lit < 0.2:
					col = 4
				kind = 0
			pix.append(x)
			pix.append(y)
			pix.append(kind)
			pix.append(col)
	return {"pix": pix, "H": H}


static func colour(i: int) -> Color:
	match i:
		0: return WaterPal.I_OUT
		1: return WaterPal.I_SH
		2: return WaterPal.I_BODY
		3: return WaterPal.I_HI
	return WaterPaint.mix(WaterPal.I_BODY, WaterPal.I_SH, 0.4)


## Draws block `z` ({shape, t (frames), T, grow (frames), thaw (frames or -1)}) over a unit
## whose feet are at art px (x, y): `part` "back" (faint, behind the unit) or "front".
static func paint_block(wp: WaterPaint, z: Dictionary, x: float, y: float, part: String, mastery: float) -> void:
	var sh: Dictionary = z.shape
	var H: float = sh.H
	var h: float = H * WaterRopeMath.ramp(float(z.t), float(z.grow))
	var op := WaterLook.op(&"FRZ", mastery)
	if float(z.get("thaw", -1.0)) >= 0.0:
		op *= 1.0 - float(z.thaw) / maxf(1.0, WaterLook.v(&"FRZ", "thaw", mastery) * WaterLook.FPS)
	var fo := WaterLook.v(&"FRZ", "front", mastery) * op
	var to := WaterLook.v(&"FRZ", "topOp", mastery) * op
	var cut := -h - 1.0
	var growing := float(z.t) < float(z.grow)
	var P: PackedFloat32Array = sh.pix
	var xi := roundf(x)
	var yi := roundf(y)
	var i := 0
	if part == "back":
		while i < P.size():
			if P[i + 1] >= cut:
				wp.bl(xi + P[i], yi + P[i + 1], WaterPal.I_OUT if int(P[i + 2]) == 2 else WaterPal.I_SH, 0.3 * op)
			i += 4
		return
	while i < P.size():
		var yy := P[i + 1]
		if yy >= cut:
			var k := int(P[i + 2])
			var ci := int(P[i + 3])
			var c := colour(ci)
			var a: float = op if k == 2 else (minf(1.0, to + 0.2) if k == 1 else (minf(1.0, fo + 0.25) if ci == 3 else fo))
			if growing and yy < cut + 1.5:
				c = WaterPal.I_HI
				a = op
			wp.bl(xi + P[i], yi + yy, c, a)
		i += 4
	# Cracks as it ends.
	var T := float(z.get("T", 1e9))
	if float(z.t) > T - 24.0 or float(z.get("thaw", -1.0)) >= 0.0:
		var cn := 1.0 if float(z.get("thaw", -1.0)) >= 0.0 else (float(z.t) - (T - 24.0)) / 24.0
		var xs := [-5.0, 2.0, 6.0]
		var ys := [10.0, 20.0, 14.0]
		for k in 3:
			if cn > float(k) / 3.0:
				wp.line(xi + xs[k], yi - ys[k], xi + xs[k] + 2.0, yi - ys[k] + 4.0, WaterPal.I_HI, 0.9 * op)


## The shatter (the bench's shatter): chunks thrown out, sparkles and a ring.
static func shatter(parts: WaterParts, X: float, Y: float, z: float, unit_h: float, mastery: float) -> void:
	var n := roundi(WaterLook.v(&"FRZ", "chunks", mastery))
	var sp := WaterLook.v(&"FRZ", "speed", mastery)
	var bw := WaterLook.v(&"FRZ", "bw", mastery)
	var H := unit_h + WaterLook.v(&"FRZ", "top", mastery)
	for k in n:
		var a := parts.rnd() * TAU
		var h := parts.rnd() * H
		parts.add({"k": "chunk", "X": X + cos(a) * bw * 0.8, "Y": Y + sin(a) * bw * 0.8, "z": z + h,
				"vx": cos(a) * sp * (0.5 + parts.rnd() * 0.8), "vy": sin(a) * sp * (0.5 + parts.rnd() * 0.8),
				"vz": 0.4 + parts.rnd() * 1.8 * sp, "l": 0.0, "L": 40.0 + parts.rnd() * 20.0,
				"sz": 3 if parts.rnd() < 0.35 else 2, "hi": k % 3 == 0, "gnd": false})
	parts.sparkle(X, Y, z, 5, 20.0, H)
	parts.add({"k": "ring", "X": X, "Y": Y, "z": z, "l": 0.0, "L": maxf(4.0, roundf(WaterLook.v(&"FRZ", "flash", mastery)) + 4.0)})


## A frost spike (the bench's drawSpike): `hh` art px tall, `w` wide at its foot, leaning.
static func spike(wp: WaterPaint, sx: float, sy: float, hh: float, w: float, lean: float) -> void:
	if hh < 1.0:
		return
	for y in int(ceilf(hh)):
		var t := float(y) / hh
		var ww := w * (1.0 - t)
		var x0 := sx + lean * t
		for x in range(-ceili(ww), ceili(ww) + 1):
			if absf(x) > ww + 0.3:
				continue
			var edge := absf(x) > ww - 0.7
			wp.px(x0 + x, sy - y, WaterPal.I_OUT if edge else (WaterPal.I_HI if x < 0 else (WaterPal.I_BODY if x == 0 else WaterPal.I_SH)))
	wp.px(sx + lean, sy - hh, WaterPal.I_OUT)


## A cheap per-pixel noise (0..1) at art pixel (x, y), at three scales (the bench's NZ,
## NZ3, NZ5 tables).
static func nz(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10007) / 10007.0


static func nzs(x: int, y: int, cell: float) -> float:
	var qx := float(x) / cell
	var qy := float(y) / cell
	var ix := floori(qx)
	var iy := floori(qy)
	var fx_ := qx - ix
	var fy := qy - iy
	var ux := fx_ * fx_ * (3.0 - 2.0 * fx_)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	return lerpf(lerpf(nz(ix, iy), nz(ix + 1, iy), ux), lerpf(nz(ix, iy + 1), nz(ix + 1, iy + 1), ux), uy)


## Ground frost over the pixels of a shape: `inside(X, Y)` (ground px) -> 0 (outside) or a
## coverage 0..1; drawn as ice body / shade with noise, behind what stands there.
static func frost_floor(wp: WaterPaint, grid_z: Callable, box: Rect2, inside: Callable, hi_edge: Callable = Callable()) -> void:
	var x0 := floori(box.position.x)
	var y0 := floori(box.position.y)
	for y in range(y0, ceili(box.end.y)):
		for x in range(x0, ceili(box.end.x)):
			var X := float(x)
			var Y := float(y) * 2.0
			var a: float = inside.call(X, Y)
			if a <= 0.0:
				continue
			if nzs(x, y, 3.0) > a * 1.3:
				continue
			var z: float = grid_z.call(X, Y)
			var c := WaterPal.I_BODY if nzs(x, y, 5.0) > 0.55 else WaterPal.I_SH
			if hi_edge.is_valid() and bool(hi_edge.call(X, Y)):
				c = WaterPal.I_HI
			wp.at(X, Y)
			wp.bl(x, float(y) - z, c, 0.65)
