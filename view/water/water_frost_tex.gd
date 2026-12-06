class_name WaterFrostTex
extends RefCounted
## Ground frost as textures instead of one draw op per art pixel (2026-12-06, performance:
## four waterbenders painting frost disks per pixel cost tens of ms a frame). The pixels are
## baked into one small texture per tile diagonal (every tile of a diagonal sorts the same in
## WorldView's back-to-front pass, as the fire's bands), rebuilt only when the frost changes;
## each frame only the strips go into WaterPaint.
##
## Static shapes (Ice Prison's and Frost Ring's disks, Frost Spikes' patch): set_static() once
## with each pixel's coverage at full strength, then update(a) as the frost fades (refilled
## when a moves by STEP). Changing shapes (Frost Breath): begin(), add() each pixel, commit().

const STEP := 1.0 / 20.0
const COLS := [WaterPal.I_BODY, WaterPal.I_SH, WaterPal.I_HI]
const ALPHA := 0.65

## k -> {"tex", "img", "data": PackedByteArray, "w", "h", "pos": Vector2, "gx", "gy",
##       "off": PackedInt32Array, "thr": PackedFloat32Array, "col": PackedByteArray (rgba)}
var strips := {}
var _a := -1.0
var _pend := {} ## dynamic: k -> {"x": PackedFloat32Array, "y", "gx", "c": PackedColorArray, "a": PackedFloat32Array}


static func _k(gy: float) -> int:
	return roundi(gy / 16.0) # the tile diagonal of a ground point


## A shape's pixels (the frost_floor rule): `inside(X, Y)` -> coverage at full strength
## (0 outside), `hi_edge(X, Y)` -> the highlight edge.
func set_static(grid_z: Callable, box: Rect2, inside: Callable, hi_edge: Callable = Callable()) -> void:
	var groups := {}
	for y in range(floori(box.position.y), ceili(box.end.y)):
		for x in range(floori(box.position.x), ceili(box.end.x)):
			var X := float(x)
			var Y := float(y) * 2.0
			var m: float = inside.call(X, Y)
			if m <= 0.0:
				continue
			var z: float = grid_z.call(X, Y)
			var c := 0 if WaterIce.nzs(x, y, 5.0) > 0.55 else 1
			if hi_edge.is_valid() and bool(hi_edge.call(X, Y)):
				c = 2
			var k := _k(Y)
			if not groups.has(k):
				groups[k] = []
			groups[k].append([x, roundf(float(y) - z), X, WaterIce.nzs(x, y, 3.0) / 1.3 / m, c])
	strips.clear()
	for k in groups:
		var list: Array = groups[k]
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var gx := 0.0
		for p in list:
			lo = Vector2(minf(lo.x, p[0]), minf(lo.y, p[1]))
			hi = Vector2(maxf(hi.x, p[0]), maxf(hi.y, p[1]))
			gx += float(p[2])
		var w := int(hi.x - lo.x) + 1
		var h := int(hi.y - lo.y) + 1
		var off := PackedInt32Array()
		var thr := PackedFloat32Array()
		var col := PackedByteArray()
		for p in list:
			off.append(((int(p[1] - lo.y)) * w + int(p[0] - lo.x)) * 4)
			thr.append(p[3])
			var cc: Color = COLS[int(p[4])]
			col.append_array([cc.r8, cc.g8, cc.b8, int(ALPHA * 255.0)])
		var data := PackedByteArray()
		data.resize(w * h * 4)
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
		strips[k] = {"tex": ImageTexture.create_from_image(img), "img": img, "data": data, "w": w, "h": h, "pos": lo,
				"gx": gx / list.size(), "gy": float(k) * 16.0, "off": off, "thr": thr, "col": col}


## Shows the static shape at strength `a` (a pixel shows while its noise / mask is under a).
func update(a: float) -> void:
	var q := roundf(a / STEP) * STEP
	if is_equal_approx(q, _a):
		return
	_a = q
	for k in strips:
		var s: Dictionary = strips[k]
		var data: PackedByteArray = s.data
		data.fill(0)
		var off: PackedInt32Array = s.off
		var thr: PackedFloat32Array = s.thr
		var col: PackedByteArray = s.col
		for i in off.size():
			if thr[i] <= q:
				var o := off[i]
				var c := i * 4
				data[o] = col[c]
				data[o + 1] = col[c + 1]
				data[o + 2] = col[c + 2]
				data[o + 3] = col[c + 3]
		s.data = data
		(s.img as Image).set_data(s.w, s.h, false, Image.FORMAT_RGBA8, data)
		(s.tex as ImageTexture).update(s.img)


## Dynamic shapes: begin(), add() every pixel, commit().
func begin() -> void:
	_pend.clear()


func add(x: float, y_drawn: float, gx: float, gy: float, c: Color, alpha: float) -> void:
	var k := _k(gy)
	var g: Dictionary = _pend.get(k, {})
	if g.is_empty():
		g = {"x": PackedFloat32Array(), "y": PackedFloat32Array(), "gx": 0.0, "c": PackedColorArray(), "a": PackedFloat32Array()}
		_pend[k] = g
	g.x.append(x)
	g.y.append(y_drawn)
	g.gx = float(g.gx) + gx
	g.c.append(c)
	g.a.append(alpha)


func commit() -> void:
	strips.clear()
	for k in _pend:
		var g: Dictionary = _pend[k]
		var xs: PackedFloat32Array = g.x
		var ys: PackedFloat32Array = g.y
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for i in xs.size():
			lo = Vector2(minf(lo.x, xs[i]), minf(lo.y, ys[i]))
			hi = Vector2(maxf(hi.x, xs[i]), maxf(hi.y, ys[i]))
		var w := int(hi.x - lo.x) + 1
		var h := int(hi.y - lo.y) + 1
		var data := PackedByteArray()
		data.resize(w * h * 4)
		var cs: PackedColorArray = g.c
		var al: PackedFloat32Array = g.a
		for i in xs.size():
			var o := ((int(ys[i] - lo.y)) * w + int(xs[i] - lo.x)) * 4
			data[o] = cs[i].r8
			data[o + 1] = cs[i].g8
			data[o + 2] = cs[i].b8
			data[o + 3] = int(clampf(al[i], 0.0, 1.0) * 255.0)
		var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
		strips[k] = {"tex": ImageTexture.create_from_image(img), "pos": lo, "gx": float(g.gx) / xs.size(), "gy": float(k) * 16.0}
	_pend.clear()


## The strips into WaterPaint (behind what stands on each diagonal), tinted by `mod`.
func paint(wp: WaterPaint, mod := Color.WHITE) -> void:
	wp.force_layer = "behind"
	for k in strips:
		var s: Dictionary = strips[k]
		wp.at(s.gx, s.gy)
		wp.tex(s.tex, s.pos, mod)
	wp.force_layer = ""


func is_empty() -> bool:
	return strips.is_empty()
