class_name WaterWaves
extends Node
## The height-field waves on the GPU (Water Pulse, Water Dash, Tidal Resurgence; the
## bench's waveItems). Each wave in flight takes a slot: a 256 x 128 art-px window that
## follows it, rendered by water_wave.gdshader into its colour and data (pass A), then cut
## into one strip per tile diagonal (pass B) that WorldView draws in its back-to-front
## pass, so walls and units in front cover the water. Nothing here is gameplay.

const SLOTS := 8
const WIN := Vector2i(256, 128)
const BANDS := 16
const SHADER := preload("res://view/water/shaders/water_wave.gdshader")

var _slots: Array = [] ## {used, a_col, a_dat, b, m: [ShaderMaterial x3], diag0, win, front_tile}


func _ready() -> void:
	for i in SLOTS:
		var s := {"used": false, "m": [], "diag0": 0, "win": Vector2.ZERO, "front_tile": Vector2i.ZERO}
		s.a_col = _vp("w%d_col" % i, WIN, 0, s)
		s.a_dat = _vp("w%d_dat" % i, WIN, 1, s)
		s.b = _vp("w%d_band" % i, Vector2i(WIN.x, WIN.y * BANDS), 2, s)
		(s.m[2] as ShaderMaterial).set_shader_parameter("t_col", (s.a_col as SubViewport).get_texture())
		(s.m[2] as ShaderMaterial).set_shader_parameter("t_dat", (s.a_dat as SubViewport).get_texture())
		_slots.append(s)


func _vp(name_: String, size: Vector2i, pass_id: int, s: Dictionary) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = name_
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("pass", pass_id)
	m.set_shader_parameter("win_size", Vector2(WIN))
	m.set_shader_parameter("bands", BANDS)
	var r := ColorRect.new()
	r.material = m
	r.size = Vector2(size)
	vp.add_child(r)
	add_child(vp)
	s.m.append(m)
	return vp


func alloc() -> int:
	for i in SLOTS:
		if not _slots[i].used:
			_slots[i].used = true
			for vp in [_slots[i].a_col, _slots[i].a_dat, _slots[i].b]:
				(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
			return i
	return -1


## Takes slot `i` (WaterEffects keeps slots in order: the n-th wave on screen in slot n).
func alloc_at(i: int) -> void:
	_slots[i].used = true
	for vp in [_slots[i].a_col, _slots[i].a_dat, _slots[i].b]:
		(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS


func release(i: int) -> void:
	if i < 0 or i >= SLOTS:
		return
	_slots[i].used = false
	for vp in [_slots[i].a_col, _slots[i].a_dat, _slots[i].b]:
		(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED


func in_use() -> int:
	var n := 0
	for s in _slots:
		if s.used:
			n += 1
	return n


## Sets slot `i`'s wave. `P`: the bench's wave params {X, Y (the crest's middle, ground
## px), gx, gy, H, w, ep, Lb, F, lip, trail, bow, film, t}; `h_art`: the ground's height
## (art px); `done_k`: behindK's done; `pal`: WaterPal; `op`: opacity.
func set_wave(i: int, P: Dictionary, h_art: float, done_k: float, pal: Dictionary, op: float) -> void:
	var s: Dictionary = _slots[i]
	var g := Vector2(P.gx, P.gy)
	var pd := Vector2(-g.y, g.x)
	var fr := Vector2(P.X, P.Y)
	var a0 := -float(P.Lb) - float(P.trail)
	var a1 := float(P.F) + float(P.lip) + float(P.bow) + 1.0
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var dlo := 1 << 30
	for a in [a0, a1]:
		for l in [-0.5 * float(P.w), 0.5 * float(P.w)]:
			var gp: Vector2 = fr + g * a + pd * l
			var sp := Vector2(gp.x, gp.y * 0.5 - h_art)
			lo = lo.min(sp)
			hi = hi.max(sp)
			var tp := WaterPaint.tiles_of(gp)
			dlo = mini(dlo, roundi(tp.x) + roundi(tp.y))
	var hmax := float(P.H) * 1.1 + float(P.film) + 3.0
	lo.y -= hmax
	hi.y += 2.0
	# The window: the wave's box, the front kept in it when the trail is longer.
	var c := (lo + hi) * 0.5
	var fs := Vector2(fr.x, fr.y * 0.5 - h_art)
	var win := (c - Vector2(WIN) * 0.5).floor()
	win.x = clampf(win.x, fs.x - WIN.x + 24.0, fs.x - 24.0)
	win.y = clampf(win.y, fs.y - WIN.y + 8.0, fs.y - hmax - 4.0)
	s.win = win
	s.diag0 = dlo - 1
	var ft := WaterPaint.tiles_of(fr)
	s.front_tile = Vector2i(roundi(ft.x), roundi(ft.y))
	for k in 3:
		var m: ShaderMaterial = s.m[k]
		m.set_shader_parameter("win", win)
		m.set_shader_parameter("h_art", h_art)
		m.set_shader_parameter("front", fr)
		m.set_shader_parameter("gdir", g)
		for key in ["H", "w", "ep", "Lb", "F", "lip", "trail", "bow", "film", "t"]:
			m.set_shader_parameter(key, float(P.get(key, 0.0)))
		m.set_shader_parameter("done_k", done_k)
		m.set_shader_parameter("diag0", s.diag0)
		m.set_shader_parameter("op", op)
		m.set_shader_parameter("c_out", pal.out)
		m.set_shader_parameter("c_body", pal.body)
		m.set_shader_parameter("c_hi", pal.hi)
		m.set_shader_parameter("c_wet", WaterPal.WET_C)


## One item per tile diagonal of every wave in use: {"wwave", "band", "pos", "rect"}.
func items(grid: GridModel) -> Array:
	var out := []
	var S := PixelCamera.ART_SCALE
	for i in SLOTS:
		var s: Dictionary = _slots[i]
		if not s.used:
			continue
		var rect := Rect2(s.win * S, Vector2(WIN) * S)
		var ft: Vector2i = s.front_tile
		for b in BANDS:
			var d: int = s.diag0 + b
			var dd := d - (ft.x + ft.y)
			var x := ft.x + (dd >> 1) if dd >= 0 else ft.x - ((-dd + 1) >> 1)
			var tile := Vector2i(x, d - x)
			if grid != null and not grid.in_bounds(tile):
				continue
			out.append({"wwave": i, "band": b, "pos": Vector2(tile), "rect": rect})
	return out


func draw(canvas: CanvasItem, item: Dictionary) -> void:
	var s: Dictionary = _slots[int(item.wwave)]
	var tex: Texture2D = (s.b as SubViewport).get_texture()
	canvas.draw_texture_rect_region(tex, item.rect, Rect2(0, int(item.band) * WIN.y, WIN.x, WIN.y))
