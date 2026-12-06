class_name WaterGround
extends Node
## Wet and frozen tiles as drawn (the Water bench's tileOverlay, WETT and FRZT rows): every
## tile next to a wet tile, or frozen, gets a 32 x 17 cell in an atlas that
## water_ground.gdshader fills on the GPU from the host's wet and frozen tiles (WetTiles
## snapshot). WorldView draws a tile's cell right over the tile, under what stands on it.
## The frost's cracks and sparkles are drawn in code (few pixels).

const COLS := 32
const MAX_CELLS := 512
const CELL := Vector2i(32, 17)
const SHADER := preload("res://view/water/shaders/water_ground.gdshader")

var _vp: SubViewport
var _rect: ColorRect
var _mat: ShaderMaterial
var _img: Image
var _tex: ImageTexture
var cells: Array = [] ## {"tile": Vector2i, "h": int}
var _cracks := {}     ## Vector2i -> Array of polylines (ground px offsets from the tile's centre)
var _f := 0.0


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.name = "WetTiles"
	_vp.size = Vector2i(COLS * CELL.x, (MAX_CELLS / COLS) * CELL.y)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.size = Vector2(_vp.size)
	_vp.add_child(_rect)
	add_child(_vp)
	_img = Image.create(MAX_CELLS * 4, 1, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_img)
	_mat.set_shader_parameter("t_data", _tex)
	_mat.set_shader_parameter("cols", COLS)
	_mat.set_shader_parameter("rows", MAX_CELLS / COLS)


## Rebuilds the cells from the host's wet and frozen tiles at time `now` (host seconds),
## `f` the frame counter. `water_tile(t)`: whether a tile is water (never wet).
func update(snap: Dictionary, now: float, f: float, grid: GridModel, mastery_ops := {}) -> void:
	_f = f
	cells.clear()
	var wet := {}
	for r in snap.get("w", []):
		var t := Vector2i(int(r[0]), int(r[1]))
		wet[t] = maxf(0.0, float(r[2]) - now)
	var frz := {}
	for r in snap.get("f", []):
		frz[Vector2i(int(r[0]), int(r[1]))] = r
	var want := {}
	for t: Vector2i in wet:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				want[t + Vector2i(dx, dy)] = true
	for t in frz:
		want[t] = true
	if want.is_empty():
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var melt := WaterLook.v(&"FRZT", "melt")
	var spread := WaterLook.v(&"FRZT", "spread")
	var data := PackedFloat32Array()
	data.resize(MAX_CELLS * 16)
	for t: Vector2i in want:
		if cells.size() >= MAX_CELLS:
			break
		if grid != null and (not grid.in_bounds(t) or not grid.has_tile(t)):
			continue
		var i := cells.size()
		cells.append({"tile": t, "h": grid.height_at(t) if grid != null else 0})
		var o := i * 16
		var k := 0
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				data[o + k] = float(wet.get(t + Vector2i(dx, dy), 0.0))
				k += 1
		var fr: Array = frz.get(t, [])
		if not fr.is_empty():
			var left := float(fr[2]) - now
			var age := (now - float(fr[3])) * WaterLook.FPS
			data[o + 9] = clampf(left / maxf(0.01, melt), 0.0, 1.0)
			data[o + 10] = age * spread
			var cg := WaterPaint.ground_of(Vector2(t))
			var og := WaterPaint.ground_of(Vector2(float(fr[4]), float(fr[5])))
			data[o + 14] = og.x - cg.x
			data[o + 15] = og.y - cg.y
		data[o + 11] = 1.0 if (grid != null and grid.is_water(t)) else 0.0
		data[o + 12] = t.x
		data[o + 13] = t.y
	_img = Image.create_from_data(MAX_CELLS * 4, 1, false, Image.FORMAT_RGBAF, data.to_byte_array())
	_tex.update(_img)
	_mat.set_shader_parameter("cells", cells.size())
	_mat.set_shader_parameter("f", f)
	_mat.set_shader_parameter("dark", WaterLook.v(&"WETT", "dark"))
	_mat.set_shader_parameter("shim", WaterLook.v(&"WETT", "shim"))
	_mat.set_shader_parameter("fade", WaterLook.v(&"WETT", "fade"))
	_mat.set_shader_parameter("edge", WaterLook.v(&"WETT", "edge"))
	_mat.set_shader_parameter("rnd_sz", WaterLook.v(&"WETT", "round"))
	_mat.set_shader_parameter("frost", WaterLook.v(&"FRZT", "frost"))
	_mat.set_shader_parameter("op_w", WaterLook.op(&"WETT"))
	_mat.set_shader_parameter("op_f", WaterLook.op(&"FRZT"))
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_frozen = frz
	_now = now


var _frozen := {}
var _now := 0.0


## One item per cell, drawn over its tile and under its actors: {"wtile", "pos", "behind", "rect"}.
func items() -> Array:
	var out := []
	var S := PixelCamera.ART_SCALE
	for i in cells.size():
		var t: Vector2i = cells[i].tile
		var top := Iso.to_screen(Vector2(t) - Vector2(0.5, 0.5), float(cells[i].h))
		out.append({"wtile": i, "pos": Vector2(t), "behind": true, "rect": Rect2(top - Vector2(16, 0) * S, Vector2(CELL) * S)})
	return out


func draw(canvas: CanvasItem, item: Dictionary) -> void:
	var i := int(item.wtile)
	canvas.draw_texture_rect_region(_vp.get_texture(), item.rect,
			Rect2((i % COLS) * CELL.x, (i / COLS) * CELL.y, CELL.x, CELL.y))


## The frost's cracks (three short polylines a tile, inside the spread) and its sparkles.
func paint_frost(wp: WaterPaint, parts: WaterParts, grid: GridModel) -> void:
	var melt := WaterLook.v(&"FRZT", "melt")
	var spread := WaterLook.v(&"FRZT", "spread")
	var cr := WaterLook.v(&"FRZT", "cracks")
	var op := WaterLook.op(&"FRZT")
	for t: Vector2i in _frozen:
		var r: Array = _frozen[t]
		var life := clampf((float(r[2]) - _now) / maxf(0.01, melt), 0.0, 1.0)
		var age := (_now - float(r[3])) * WaterLook.FPS
		var R := age * spread
		var h := float(grid.height_at(t)) * 8.0 if grid != null else 0.0
		var cg := WaterPaint.ground_of(Vector2(t))
		var og := WaterPaint.ground_of(Vector2(float(r[4]), float(r[5])))
		if not _cracks.has(t):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(t)
			var cs := []
			for n in 3:
				var x := (rng.randf() - 0.5) * 14.0
				var y := (rng.randf() - 0.5) * 6.0
				var a := rng.randf() * 6.28
				var pts := [Vector2(x, y)]
				for k in 4:
					a += (rng.randf() - 0.5) * 1.4
					x += cos(a) * 3.0
					y += sin(a) * 1.5
					pts.append(Vector2(x, y))
				cs.append(pts)
			_cracks[t] = cs
		var sc := WaterPaint.scr(cg.x, cg.y, h)
		wp.at(cg.x, cg.y - 15.0) # under what stands on the tile
		if cr > 0.0:
			for cs in _cracks[t]:
				for m in cs.size() - 1:
					var a: Vector2 = cs[m]
					var b: Vector2 = cs[m + 1]
					# Back to ground px to test the spread.
					var ga := Vector2(cg.x + a.x, cg.y + a.y * 2.0)
					if ga.distance_to(og) > R:
						continue
					wp.line(sc.x + a.x, sc.y + a.y, sc.x + b.x, sc.y + b.y, WaterPal.I_HI, clampf(cr, 0.0, 1.0) * op * life)
		var tile_r := 16.0
		if age > tile_r * 2.0 and parts.rnd() < WaterLook.v(&"FRZT", "spark") / WaterLook.FPS / 6.0:
			var gp := cg + Vector2((parts.rnd() - 0.5) * 22.0, (parts.rnd() - 0.5) * 22.0)
			parts.add({"k": "spark", "X": gp.x, "Y": gp.y, "z": h + 1.0, "l": 0.0, "L": 10.0})


func clear_cache() -> void:
	_cracks.clear()
