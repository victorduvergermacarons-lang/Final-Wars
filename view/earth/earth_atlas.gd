class_name EarthAtlas
extends Node
## Rocks, chunks, dust puffs and Stone Skin plates, drawn each frame one art pixel
## per pixel into cells of an off-screen picture (one SubViewport), on the GPU:
## rocks and chunks through earth_rock.gdshader, puffs through earth_puff.gdshader,
## plates as their texture turned with nearest sampling. The world view then puts
## each cell in its place in the back-to-front pass (draw_texture_rect_region), so
## walls and units in front still cover them, and every pixel stays a whole art
## pixel whatever the camera's zoom.

const CELL := 32
const COLS := 32
const SIZE := CELL * COLS
## The last two rows of cells hold the stone heroes' frames instead (StoneSkin).
const CELLS := COLS * (COLS - 2)
const SLOT_Y := CELL * (COLS - 2)
const SLOT_W := 48
const SLOTS := SIZE / SLOT_W

var _vp: SubViewport
var _rocks: Node2D
var _puffs: Node2D
var _plates: Node2D
var _next := 0
# Batched geometry for one draw call per layer.
var _rp := PackedVector2Array()
var _ri := PackedInt32Array()
var _rc := PackedColorArray()
var _ru := PackedVector2Array()
var _pp := PackedVector2Array()
var _pi := PackedInt32Array()
var _pc := PackedColorArray()
var _pu := PackedVector2Array()
var _plate_list: Array = [] # {tex, src, pivot, centre, angle, scale, code, flip}
## Stone heroes' frames: one node each (its own uniforms), in use this frame.
var _slots: Array[Node2D] = []
var _slot_used := 0
var _stone: Shader
## Cells refused this frame (the atlas was full).
var overflow := 0


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.name = "EarthAtlas"
	_vp.size = Vector2i(SIZE, SIZE)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_rocks = _layer("Rocks", load("res://view/earth/shaders/earth_rock.gdshader"))
	_puffs = _layer("Puffs", load("res://view/earth/shaders/earth_puff.gdshader"))
	_stone = load("res://view/earth/shaders/stone_skin.gdshader")
	_plates = _layer("Plates", _stone)
	(_plates.material as ShaderMaterial).set_shader_parameter("mode", 1)
	_rocks.draw.connect(func(): _flush(_rocks, _rp, _ri, _rc, _ru))
	_puffs.draw.connect(func(): _flush(_puffs, _pp, _pi, _pc, _pu))
	_plates.draw.connect(_draw_plates)


func _layer(n: String, shader: Shader) -> Node2D:
	var node := Node2D.new()
	node.name = n
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if shader != null:
		var m := ShaderMaterial.new()
		m.shader = shader
		node.material = m
	_vp.add_child(node)
	return node


func texture() -> Texture2D:
	return _vp.get_texture()


## Empties the atlas for a new frame.
func begin() -> void:
	_next = 0
	overflow = 0
	_rp.clear()
	_ri.clear()
	_rc.clear()
	_ru.clear()
	_pp.clear()
	_pi.clear()
	_pc.clear()
	_pu.clear()
	_plate_list.clear()
	_slot_used = 0


## Draws everything added this frame (renders the atlas once, before the world).
func finish() -> void:
	var any := _next > 0 or _slot_used > 0
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if any else SubViewport.UPDATE_DISABLED
	if any:
		_rocks.queue_redraw()
		_puffs.queue_redraw()
		_plates.queue_redraw()
	for i in _slots.size():
		_slots[i].visible = i < _slot_used
		if i < _slot_used:
			_slots[i].queue_redraw()


static func cell_rect(i: int) -> Rect2:
	return Rect2((i % COLS) * CELL, (i / COLS) * CELL, CELL, CELL)


func _cell() -> int:
	if _next >= CELLS:
		overflow += 1
		return -1
	_next += 1
	return _next - 1


func _centre(i: int, frac: Vector2) -> Vector2:
	return cell_rect(i).position + Vector2(CELL / 2, CELL / 2) + frac


## A rock: `verts` its outline about its centre in art px (turned and scaled),
## lit as the bench's fillPoly. Its centre sits `frac` past the cell's middle
## pixel corner. Returns its cell (-1: none free).
func rock(verts: PackedVector2Array, angle: float, seed: int, frac: Vector2) -> int:
	var rm := 0.0
	for v in verts:
		rm = maxf(rm, v.length())
	var i := _cell()
	if i < 0:
		return -1
	var c := _centre(i, frac)
	var a := wrapf(angle, 0.0, TAU) / TAU
	var info := Color(a, float(seed % 256) / 255.0, minf(rm, 31.0) / 32.0, 1.0)
	if rm < 0.75:
		# Too small to cover a pixel centre: the bench draws one plum pixel.
		var o := c.floor()
		_quad(_rp, _ri, _rc, _ru, [o, o + Vector2(1, 0), o + Vector2(1, 1), o + Vector2(0, 1)],
				[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], info)
		return i
	if rm > 1.6:
		# The outline: the whole polygon in outline colours, the body over it 1 px in.
		var edge := info
		edge.a = 0.0
		_poly(_rp, _ri, _rc, _ru, c, verts, edge)
		var inner := inset(verts, 1.0)
		if inner.size() >= 3:
			_poly(_rp, _ri, _rc, _ru, c, inner, info)
	else:
		_poly(_rp, _ri, _rc, _ru, c, verts, info)
	return i


## A dust puff of radius `r` at opacity `alpha` (eight steps, the bench's drawPuff).
func puff(r: float, alpha: float, frac: Vector2) -> int:
	if r < 0.5 or alpha <= 0.0:
		return -1
	var i := _cell()
	if i < 0:
		return -1
	var c := _centre(i, frac)
	var R := minf(ceilf(r) + 1.0, CELL / 2 - 1)
	var info := Color(alpha, minf(r, 31.0) / 32.0, 0.0, 1.0)
	var pts := [c + Vector2(-R, -R), c + Vector2(R + 1, -R), c + Vector2(R + 1, R + 1), c + Vector2(-R, R + 1)]
	var uvs := []
	for p in pts:
		uvs.append(p - c)
	_quad(_pp, _pi, _pc, _pu, pts, uvs, info)
	return i


## A Stone Skin plate (a piece of a hero's frame, stone_skin.gdshader mode 1):
## `src` of `tex`, turned `angle` about `pivot` (in src pixels), scaled `scale`,
## mirrored when `flip`; `code`: which plate (StoneSkin.plates).
func plate(tex: Texture2D, src: Rect2, pivot: Vector2, angle: float, scale: float, frac: Vector2,
		code: Color = Color.WHITE, flip := false) -> int:
	var i := _cell()
	if i < 0:
		return -1
	_plate_list.append({"tex": tex, "src": src, "pivot": pivot, "centre": _centre(i, frac), "angle": angle,
			"scale": scale, "code": code, "flip": flip})
	return i


func _draw_plates() -> void:
	for p in _plate_list:
		_plates.draw_set_transform(p.centre, p.angle, Vector2(-p.scale if p.flip else p.scale, p.scale))
		var src: Rect2 = p.src
		_plates.draw_texture_rect_region(p.tex, Rect2(-p.pivot, src.size), src, p.code)
	_plates.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A stone hero's frame (`cell` of `tex`) through stone_skin.gdshader (mode 0) with
## uniforms `u`; returns the atlas rect it lands in (size 0: no slot free).
func hero_slot(tex: Texture2D, cell: Rect2, u: Dictionary) -> Rect2:
	if _slot_used >= SLOTS or cell.size.x > SLOT_W:
		return Rect2()
	if _slot_used >= _slots.size():
		var node := Node2D.new()
		node.name = "Hero%d" % _slots.size()
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var m := ShaderMaterial.new()
		m.shader = _stone
		node.material = m
		node.draw.connect(_draw_slot.bind(node))
		_vp.add_child(node)
		_slots.append(node)
	var n := _slots[_slot_used]
	var at := Rect2(_slot_used * SLOT_W, SLOT_Y, cell.size.x, cell.size.y)
	_slot_used += 1
	var m: ShaderMaterial = n.material
	for k in u:
		m.set_shader_parameter(k, u[k])
	n.set_meta("job", [tex, cell, at])
	return at


func _draw_slot(node: Node2D) -> void:
	var job: Array = node.get_meta("job", [])
	if not job.is_empty():
		node.draw_texture_rect_region(job[0], job[2], job[1])


static func _poly(pts: PackedVector2Array, idx: PackedInt32Array, cols: PackedColorArray, uvs: PackedVector2Array,
		c: Vector2, verts: PackedVector2Array, info: Color) -> void:
	var first := pts.size()
	for v in verts:
		pts.append(c + v)
		uvs.append(v)
		cols.append(info)
	for k in range(1, verts.size() - 1): # a fan: the chunks are convex
		idx.append(first)
		idx.append(first + k)
		idx.append(first + k + 1)


static func _quad(pts: PackedVector2Array, idx: PackedInt32Array, cols: PackedColorArray, uvs: PackedVector2Array,
		corners: Array, corner_uvs: Array, info: Color) -> void:
	var first := pts.size()
	for k in 4:
		pts.append(corners[k])
		uvs.append(corner_uvs[k])
		cols.append(info)
	for t in [0, 1, 2, 0, 2, 3]:
		idx.append(first + t)


func _flush(node: Node2D, pts: PackedVector2Array, idx: PackedInt32Array, cols: PackedColorArray,
		uvs: PackedVector2Array) -> void:
	if idx.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(), idx, pts, cols, uvs)


## A convex polygon moved `d` px inward along every edge (empty when it vanishes):
## the body inside the rock's 1-px outline.
static func inset(verts: PackedVector2Array, d: float) -> PackedVector2Array:
	var n := verts.size()
	var area := 0.0
	for k in n:
		area += verts[k].cross(verts[(k + 1) % n])
	var sgn := 1.0 if area > 0.0 else -1.0
	var lines := []
	for k in n:
		var a := verts[k]
		var b := verts[(k + 1) % n]
		var e := (b - a)
		if e.length() < 1e-4:
			continue
		var nrm := Vector2(-e.y, e.x).normalized() * sgn # inward
		lines.append([a + nrm * d, e])
	var out := PackedVector2Array()
	var m := lines.size()
	for k in m:
		var l0: Array = lines[(k - 1 + m) % m]
		var l1: Array = lines[k]
		var den: float = (l0[1] as Vector2).cross(l1[1])
		if absf(den) < 1e-5:
			out.append(l1[0])
			continue
		var t: float = ((l1[0] as Vector2) - (l0[0] as Vector2)).cross(l1[1]) / den
		out.append((l0[0] as Vector2) + (l0[1] as Vector2) * t)
	# Collapsed (inside out) or grown past the original: nothing inside the outline.
	var area2 := 0.0
	for k in out.size():
		area2 += out[k].cross(out[(k + 1) % out.size()])
	if out.size() < 3 or area2 * area <= 0.0 or absf(area2) >= absf(area):
		return PackedVector2Array()
	return out
