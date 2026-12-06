class_name EarthCracksView
extends Node
## The cracks of every EarthCracks set, drawn each frame on the GPU into an iso
## picture of a window of ground (WINDOW tiles a side, one art pixel per pixel,
## the window kept round the camera): each stamp's disc in whole cells, the light
## lip first, then the dark core over it (earth_crack.gdshader). The world view
## then lays each cracked tile's top from it in the back-to-front pass, at the
## tile's height and heave, so the cracks ride the moving tiles.

const WINDOW := 48
const ORIGIN_X := WINDOW * 16 # cell (0, 0) of the window
const SIZE := Vector2i(WINDOW * 32 + 4, WINDOW * 16 + 4)

var _vp: SubViewport
var _lip: Node2D
var _core: Node2D
## The window's first tile (its cell (0, 0) is this tile's corner).
var origin := Vector2i.ZERO
var _pts := PackedVector2Array()
var _idx := PackedInt32Array()
var _cols := PackedColorArray()
var _uvs := PackedVector2Array()
## Tiles holding crack pixels this frame.
var tiles := {}


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.name = "EarthCracks"
	_vp.size = SIZE
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var shader: Shader = load("res://view/earth/shaders/earth_crack.gdshader")
	_lip = _layer("Lip", shader, true)
	_core = _layer("Core", shader, false)


func _layer(n: String, shader: Shader, lip: bool) -> Node2D:
	var node := Node2D.new()
	node.name = n
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("lip", lip)
	m.set_shader_parameter("origin_x", float(ORIGIN_X))
	node.material = m
	node.draw.connect(func(): _flush(node))
	_vp.add_child(node)
	return node


func texture() -> Texture2D:
	return _vp.get_texture()


## Builds this frame's picture from every set's showing stamps, the window round
## tile `centre` (moved only when it drifts a quarter of the window).
func update(sets: Array, frame: int, centre: Vector2i) -> void:
	if (centre - (origin + Vector2i(WINDOW / 2, WINDOW / 2))).abs().x > WINDOW / 4 \
			or (centre - (origin + Vector2i(WINDOW / 2, WINDOW / 2))).abs().y > WINDOW / 4:
		origin = centre - Vector2i(WINDOW / 2, WINDOW / 2)
	_pts.clear()
	_idx.clear()
	_cols.clear()
	_uvs.clear()
	tiles.clear()
	var o := Vector2(origin * 16)
	for s: EarthCracks in sets:
		for k in s.alive_stamps(frame):
			var cs := Vector2(roundf(k.x), roundf(k.y)) - o
			if cs.x < 0.0 or cs.y < 0.0 or cs.x >= WINDOW * 16 or cs.y >= WINDOW * 16:
				continue
			var r: float = k.r
			var R := r + 1.0
			var x0 := (cs.x - R) - (cs.y + R) + ORIGIN_X - 1.0
			var x1 := (cs.x + R) - (cs.y - R) + ORIGIN_X + 2.0
			var y0 := floorf((cs.x + cs.y - 2.0 * R) / 2.0) - 1.0
			var y1 := floorf((cs.x + cs.y + 2.0 * R) / 2.0) + 2.0
			var first := _pts.size()
			for p in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]:
				_pts.append(p)
				_uvs.append(cs)
				_cols.append(Color(r / 8.0, 0, 0, 1))
			for t in [0, 1, 2, 0, 2, 3]:
				_idx.append(first + t)
			# The tiles its disc (and lip) reaches.
			for dy in [-R, R]:
				for dx in [-R, R]:
					tiles[EarthSim.tile_of(k.x + dx, k.y + dy)] = true
	var any := not _idx.is_empty()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if any else SubViewport.UPDATE_DISABLED
	if any:
		_lip.queue_redraw()
		_core.queue_redraw()


func _flush(node: Node2D) -> void:
	if not _idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(), _idx, _pts, _cols, _uvs)


## Draws tile `t`'s cracks on `canvas`, its top's centre at `top` (world px): the
## picture's diamond for that tile, mapped pixel for pixel.
func draw_tile(canvas: CanvasItem, t: Vector2i, top: Vector2) -> void:
	var a := t - origin
	if a.x < 0 or a.y < 0 or a.x >= WINDOW or a.y >= WINDOW:
		return
	# The tile's top vertex in the picture (its cell (16a, 16b)), and the diamond
	# of its cells' pixels (a cell is 2 px wide: x from -15 to +17).
	var X := float(16 * a.x - 16 * a.y + ORIGIN_X)
	var Y := float(8 * (a.x + a.y))
	var vp := [Vector2(X + 1, Y), Vector2(X + 17, Y + 8), Vector2(X + 1, Y + 16), Vector2(X - 15, Y + 8)]
	var s := PixelCamera.ART_SCALE
	var size := Vector2(SIZE)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for p: Vector2 in vp:
		# The picture's tile top vertex is the tile's top vertex on screen, 8 art px
		# above its centre.
		pts.append(top + (p - Vector2(X, Y + 8)) * s)
		uvs.append(p / size)
	canvas.draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, texture())
