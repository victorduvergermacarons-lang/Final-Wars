class_name FireSim
extends Node
## The fire fluid on the GPU (fire physics phase 1): the two-fluid simulation of
## fire-ability-reference.html as a chain of shader passes on SubViewports.
##
## Every fire effect gets a slot: a 128 x 128 cell window (8 x 8 tiles, 16 cells a
## tile) in a 4 x 2 atlas of half-float textures. Sibling SubViewports render in tree
## order, so each pass reads the passes before it this frame; the first passes read
## the last ones' textures from the frame before (the state). The fluid steps 60 times
## per second of game time: a frame with a step due renders the chain once
## (UPDATE_ONCE), a frame without renders nothing. A slot at playback speed 0.5
## steps every other time; its passes copy its state through.
##
## Nothing here is gameplay: the host's events start effects, and each player runs
## the look on their own GPU.

const SW := 128                 ## cells per slot side
const COLS := 4
const ROWS := 3 ## 12 windows: four heroes casting with two Infernos and their ground fire (phase 4)
const SLOTS := COLS * ROWS
const ATLAS := Vector2i(SW * COLS, SW * ROWS)
const MAX_SOURCES := 64 ## per window a step (Inferno queues ~80 ground patches; phase 5)
const MAX_UNITS := 8
## Air items (AirField.pack) a window takes a step (the shader's AIR pass loops over 48).
const MAX_AIR := 48
## Steps after the air last reached a window during which its air rules run (the wind
## coupling, the still air slowing down): the fire is as before where no air has been.
const AIR_TAIL := 600
const PRM_W := 20 ## 16..18: the air's push on the window (air physics); 19: the window's move (shift), the caster (splash back)
const BAND_W := 260
const BAND_H := 128
const BANDS := 15
const FLOOR_H := 16
const STEPS_PER_SECOND := 60.0
const ZC := 13.0 ## the reference's chest height (px above the floor)
const SHADER_PATH := "res://view/fire/shaders/fire_core.gdshaderinc"

## Rings of the velocity extension each step (the reference runs up to 18, as many as
## the fastest fire cell moves; 12 covers every approved setting).
@export var extension_passes := 12
## Jacobi passes of the air's pressure: the reference runs 8 Gauss-Seidel sweeps, and Jacobi
## needs about twice as many to match them (checked against the reference: 16 keeps
## the flame within its run-to-run spread).
@export var pressure_passes := 16
@export var height_scale := 1.55

## Fire quality (Escape menu, Gameplay test; saved per player, 2026-11-28). High: the
## fluid as built. Low: 8 pressure passes instead of 16, 6 extension rings instead of 12,
## and the flames redrawn every other frame (30 times a second at 60). Auto: Low on
## integrated or software graphics (by the adapter's name: Godot can't tell the adapter's
## type on the OpenGL renderer), High otherwise.
enum Quality { AUTO, HIGH, LOW }
static var quality := Quality.AUTO
const LOW_PRESSURE := 8
const LOW_EXTENSION := 6


## Whether this machine's graphics count as integrated (or software).
static func integrated_graphics() -> bool:
	if _integrated < 0:
		_integrated = 1 if _guess_integrated() else 0
	return _integrated == 1


static var _integrated := -1


static func _guess_integrated() -> bool:
	var t := RenderingServer.get_video_adapter_type()
	if t == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or t == RenderingDevice.DEVICE_TYPE_CPU:
		return true
	if t == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return false
	var name := RenderingServer.get_video_adapter_name().to_lower()
	if name.contains("llvmpipe") or name.contains("softpipe") or name.contains("swiftshader") or name.contains("microsoft basic"):
		return true
	if name.contains("intel") and not name.contains("arc"):
		return true # Iris, UHD, HD Graphics
	if name.contains("radeon(tm) graphics") or name.contains("radeon graphics") or name.contains("vega"):
		return true # AMD processor graphics
	return name.contains("mali") or name.contains("adreno") or name.contains("powervr") or name.contains("apple")


static func low_quality() -> bool:
	return quality == Quality.LOW or (quality == Quality.AUTO and integrated_graphics())


var _wired_low := false
var _skip := {} # passes that don't run at the current quality
var _alive_img: Image = null # FASTEST's last read (flames_left)
var _alive_frame := -1000
var blue_ramp := false
## The three optimizations of the fire-optimization branch (they don't change the look;
## off: every pass over every window in use, as before, for comparisons):
## 1. a window whose flames are gone stops its fluid passes (ground passes and floor go on);
## 2. each window's passes run only over the box where its fire can be (grows, never shrinks);
## 3. fluid and ground sources are separate lists.
@export var optimize := true
## Each optimization alone (benches and checks): FIRE_OPT=sleep,box,split picks them.
var opt_sleep := true
var opt_box := true
var opt_split := true
## Steps after a window's last flame or air source before its fluid sleeps. Flames go on
## without sources (they re-light against a unit they touch), and an ability's window is
## freed 180 steps after its last emission anyway, so this is long: what sleeps is the
## ground fire's windows, which never get a flame (fire_opt_check: 180 cut Fire Stream's,
## Breath of Fire's and Flame Wheel's last flames).
const FLUID_TAIL := 600
## Steps after the last water on the ground before a window without ground fire stops
## its ground passes: the time wet ground takes to dry (the ground step's 1/600).
const WET_TAIL := 600
## Cells added round every source's reach in the fluid's box.
const BOX_MARGIN := 32
## Frames a window is rendered whole after it is taken, so every pass outside its box holds
## the values of an empty window.
const FULL_FRAMES := 2

## slot -> {"rate", "acc", "steps", "air"} while in use
var _slots := {}
var _prm := Image.create(PRM_W, SLOTS, false, Image.FORMAT_RGBAF)
var _src := Image.create(MAX_SOURCES * 4, SLOTS, false, Image.FORMAT_RGBAF)
var _gsrc := Image.create(MAX_SOURCES * 4, SLOTS, false, Image.FORMAT_RGBAF)
var _gsrc_tex: ImageTexture
var _air_el := Image.create(MAX_AIR * 5, SLOTS, false, Image.FORMAT_RGBAF)
var _air_el_tex: ImageTexture
var _air := {}             # slot -> this step's packed air items
## The flames' sides drawn as outlines (green, red, gold; air physics).
var side_outlines := true
var _wall := Image.create(ATLAS.x, ATLAS.y, false, Image.FORMAT_R8)
## Per tile of every slot: steps the host's fire has left there (r) and its char fade (g).
var _tile := Image.create(COLS * 8, ROWS * 8, false, Image.FORMAT_RGBAF)
var _tile_tex: ImageTexture
var _prm_tex: ImageTexture
var _src_tex: ImageTexture
var _wall_tex: ImageTexture
var _wall_dirty := false
var _passes := {}          # name -> SubViewport
var _slot_rects: Array = [] # per atlas pass: its rect for each window
var _slot_kind: Array = []  # per atlas pass: "sol", "fluid", "ground", "band" or "floor"
var _order: Array = []     # names in render order
var _sources := {}         # slot -> Array of PackedFloat32Array(16) for this step (the fluid's)
var _gsources := {}        # slot -> the ground fire's sources this step (patches, water on the ground)
var _params := {}          # slot -> Dictionary of P values
var _units := {}           # slot -> Array of Vector3 (x, y, r) in local cells
var _stepping := {}        # slot -> true when it steps this frame
var _ran := false
var frames_run := 0


func _ready() -> void:
	_prm.fill(Color(0, 0, 0, 0))
	_src.fill(Color(0, 0, 0, 0))
	_wall.fill(Color(0, 0, 0, 0))
	_prm_tex = ImageTexture.create_from_image(_prm)
	_src_tex = ImageTexture.create_from_image(_src)
	_gsrc.fill(Color(0, 0, 0, 0))
	_gsrc_tex = ImageTexture.create_from_image(_gsrc)
	_air_el.fill(Color(0, 0, 0, 0))
	_air_el_tex = ImageTexture.create_from_image(_air_el)
	_wall_tex = ImageTexture.create_from_image(_wall)
	_tile.fill(Color(0, 0, 0, 0))
	_tile_tex = ImageTexture.create_from_image(_tile)
	_build()
	_apply_quality()
	_warm_up()


## Draws every pass once while the world loads, so the driver compiles the fire's shaders
## then and not on the first Fire cast (a stall of a second or more on integrated graphics):
## an empty window is taken, stepped once (its clear frame) and given back.
func _warm_up() -> void:
	var s := alloc(1.0)
	_stepping[s] = true
	run()
	release(s)




## The band image atlas (art px, transparent where nothing burns).
func bands_texture() -> Texture2D:
	return _passes.band.get_texture()


## The floor strips atlas: the burnt and burning ground, drawn under what stands on it.
func floor_texture() -> Texture2D:
	return _passes.floor.get_texture()


## Where the floor strip of band `b` of `slot` sits in floor_texture().
static func floor_rect(slot: int, b: int) -> Rect2:
	return Rect2((slot % COLS) * BAND_W, ((slot / COLS) * BANDS + b) * FLOOR_H, BAND_W, FLOOR_H)


## Where band `b` of `slot` sits in bands_texture().
static func band_rect(slot: int, b: int) -> Rect2:
	var sx := slot % COLS
	var sy := slot / COLS
	return Rect2(sx * BAND_W, (sy * BANDS + b) * BAND_H, BAND_W, BAND_H)


## The art-px offset of a band's top left from the top vertex of the slot's cell (0, 0).
static func band_offset(b: int) -> Vector2:
	return Vector2(-128, b * 8 - 112)


## A free slot, or -1. `rate` is the effect's playback speed (steps per 60 per second).
func alloc(rate: float = 1.0) -> int:
	for s in SLOTS:
		if not _slots.has(s):
			_slots[s] = {"rate": rate, "acc": 0.0, "steps": 0, "frames": 0, "fluid_last": -100000, "wet_last": -100000,
					"air_last": -100000, "fbox": Rect2i(), "gbox": Rect2i()}
			_params[s] = {}
			_units[s] = []
			_sources[s] = []
			_gsources[s] = []
			_clear_walls(s)
			_clear_slot(s)
			return s
	return -1


func release(slot: int) -> void:
	_slots.erase(slot)
	_shift.erase(slot)
	_params.erase(slot)
	_units.erase(slot)
	_sources.erase(slot)
	_gsources.erase(slot)
	_air.erase(slot)
	_prm.set_pixel(4, slot, Color(0, 0, 0, 0))
	_prm.set_pixel(0, slot, Color(0, 0, 0, 0))
	_tile.fill_rect(Rect2i((slot % COLS) * 8, (slot / COLS) * 8, 8, 8), Color(0, 0, 0, 0))


func in_use(slot: int) -> bool:
	return _slots.has(slot)


func set_rate(slot: int, rate: float) -> void:
	if _slots.has(slot):
		_slots[slot].rate = rate


## P values for the slot's steps (the reference's P: heat, hts, thrust, tts, cool,
## widen, push, fade, brk, boom; plus "contact" 0/1/2, "bmul", "aim", "origin" (the caster,
## local cells: the contact explosion splashes back toward it) and "wind").
func set_params(slot: int, p: Dictionary) -> void:
	_params[slot] = p


## This step's air on the window (AirField.pack for its origin): wakes its fluid and grows
## its box over the air's reach, so the wind gets to the fire there.
func set_air(slot: int, items: Array) -> void:
	if not _slots.has(slot):
		return
	_air[slot] = items.slice(0, MAX_AIR)
	if items.is_empty():
		return
	var st: Dictionary = _slots[slot]
	st.air_last = st.steps + 1
	st.fluid_last = st.steps + 1
	for it in _air[slot]:
		var c := Vector2(it[1], it[2])
		var r: float = (float(it[8]) if int(it[0]) < 10 else absf(float(it[3])) + float(it[4]) * 1.5 + float(it[14]) + 4.0)
		_grow(slot, "fbox", Rect2i(Vector2i((c - Vector2(r, r)).floor()), Vector2i(ceili(2 * r) + 1, ceili(2 * r) + 1)))


static func _unit4(u) -> Vector4:
	if u is Vector4:
		return u
	return Vector4(u.x, u.y, u.z, 0.0)


## Round units (local cells) the fire flows around and bursts against: Vector3 (x, y, r) or
## Vector4 with their side (+1 the viewer's side, -1 hostile; flame glances off its own side).
func set_units(slot: int, units: Array) -> void:
	_units[slot] = units.slice(0, MAX_UNITS)


## Walls by tile: `solid[ty * 8 + tx]` true for a solid tile of the window (a fill per
## tile, much cheaper than set_walls' cell by cell; a window that moves sets them again).
func set_wall_tiles(slot: int, solid: Array) -> void:
	_clear_walls(slot)
	var ox := (slot % COLS) * SW
	var oy := (slot / COLS) * SW
	for i in 64:
		if solid[i]:
			_wall.fill_rect(Rect2i(ox + (i % 8) * 16, oy + (i / 8) * 16, 16, 16), Color(1, 0, 0))


## The window moves by `d` tiles (FireEffect.shift_window, 2026-12-04: windows follow
## what they draw): this step reads the last step's state that far along, so the fire
## stays where it was in the world; what comes in over the edge is empty. Call only on a
## frame the slot steps (after due()).
func shift(slot: int, d: Vector2i) -> void:
	if not _slots.has(slot) or d == Vector2i.ZERO:
		return
	var c := d * 16
	_shift[slot] = _shift.get(slot, Vector2i.ZERO) + c
	var st: Dictionary = _slots[slot]
	for key in ["fbox", "gbox"]:
		var b: Rect2i = st[key]
		if b.size.x > 0:
			# the passes only redraw inside the box: it covers where the fire was (to empty
			# it) as well as where it lies now
			var moved := Rect2i(b.position - c, b.size).intersection(Rect2i(0, 0, SW, SW))
			if moved.size.x > 0 and moved.size.y > 0:
				st[key] = b.merge(moved)


var _shift := {} # slot -> cells this frame's state is read along (Vector2i)


## Walls: `cells` is a PackedByteArray of SW * SW (1 = solid).
func set_walls(slot: int, cells: PackedByteArray) -> void:
	var ox := (slot % COLS) * SW
	var oy := (slot / COLS) * SW
	for y in SW:
		for x in SW:
			_wall.set_pixel(ox + x, oy + y, Color(float(cells[x + y * SW]), 0, 0))
	_wall_dirty = true


## The ground fire's tiles: `left[ty * 8 + tx]` steps the host's fire has left on that
## tile of the window (0: it doesn't burn), `fade[...]` the steps its char takes to fade.
func set_tiles(slot: int, left: PackedFloat32Array, fade: PackedFloat32Array) -> void:
	var ox := (slot % COLS) * 8
	var oy := (slot / COLS) * 8
	for ty in 8:
		for tx in 8:
			_tile.set_pixel(ox + tx, oy + ty, Color(left[ty * 8 + tx], fade[ty * 8 + tx], 0, 0))
			if left[ty * 8 + tx] > 0.0 and _slots.has(slot):
				# fuel only goes on tiles the host burns: the ground fire stays in them
				_grow(slot, "gbox", Rect2i(tx * 16 - 1, ty * 16 - 1, 18, 18))


func _clear_walls(slot: int) -> void:
	_wall.fill_rect(Rect2i((slot % COLS) * SW, (slot / COLS) * SW, SW, SW), Color(0, 0, 0, 0))
	_wall_dirty = true


var _clear_pending := {}


func _clear_slot(slot: int) -> void:
	_clear_pending[slot] = true


## How many steps the slot takes this frame (0 or 1): call once per frame before
## adding its sources. `dt` is game time (the game speed already applied).
func due(slot: int, dt: float) -> int:
	if not _slots.has(slot):
		return 0
	var st: Dictionary = _slots[slot]
	st.acc = minf(st.acc + dt * STEPS_PER_SECOND * float(st.rate), 2.0)
	if st.acc >= 1.0:
		st.acc -= 1.0
		_stepping[slot] = true
		return 1
	return 0


## Sources for this step (local cells; see fire_core's inject pass).
func emit(slot: int, sx: float, sy: float, ax: float, ay: float, rad: float, temp: float, launch: float,
		wob: float = 0.0, zz: float = 0.0, ah: float = 0.0, d0: float = 0.0, bt: float = 0.0) -> void:
	_push(slot, [1, sx, sy, ax, ay, rad, temp, launch, wob, zz, ah, d0, bt, 0, 0, 0])


func pburst(slot: int, cx: float, cy: float, r: float, t: float, s: float, zz: float = 0.0, ring: bool = false) -> void:
	_push(slot, [2, cx, cy, r, t, s, zz, 1.0 if ring else 0.0, 0, 0, 0, 0, 0, 0, 0, 0])


## One flame cell (lick, burnUnit).
func point(slot: int, x: float, y: float, t: float, b: float, d: float, z0: float, fu: float, fv: float) -> void:
	_push(slot, [3, x, y, t, b, d, z0, fu, fv, 0, 0, 0, 0, 0, 0, 0])


## Ground fuel in a noisy disc of radius `r` for `sec` seconds (capped by the tiles'
## time), lit within `ign` (the reference's gpatch).
func patch(slot: int, cx: float, cy: float, r: float, sec: float, ign: float) -> void:
	_push(slot, [5, cx, cy, r, sec, ign, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])


## Water on the ground: no heat, no flame, wet.
func water_ground(slot: int, cx: float, cy: float, r: float) -> void:
	_push(slot, [6, cx, cy, r, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])


## Water in the air: flame cells within `r` lose `k` of their heat.
func water_air(slot: int, cx: float, cy: float, r: float, k: float) -> void:
	_push(slot, [7, cx, cy, r, k, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])


## The air: mode 0 a radial push, 1 a swirl (inferno), 2 a push (ux, uy) in a square.
func air(slot: int, cx: float, cy: float, r: float, mode: int, k: float, ux: float = 0.0, uy: float = 0.0) -> void:
	_push(slot, [4, cx, cy, r, mode, k, ux, uy, 0, 0, 0, 0, 0, 0, 0, 0])


func _push(slot: int, v: Array) -> void:
	if not _slots.has(slot):
		return
	var type := int(v[0])
	var st: Dictionary = _slots[slot]
	var now: int = st.steps + 1 # the step these sources go into
	var split := optimize and opt_split
	var to_fluid := type != 5 or not split
	var to_ground := type == 5 or type == 6 or not split
	if to_fluid and _sources[slot].size() < MAX_SOURCES:
		_sources[slot].append(v)
		if type <= 4: # flames and air wake the fluid; water only cools what is there
			st.fluid_last = now
			_grow(slot, "fbox", _reach(slot, v))
	if to_ground and _gsources[slot].size() < MAX_SOURCES:
		_gsources[slot].append(v)
		if type == 6:
			st.wet_last = now
			var r := ceili(float(v[3])) + 2
			_grow(slot, "gbox", Rect2i(floori(float(v[1])) - r, floori(float(v[2])) - r, 2 * r + 1, 2 * r + 1))


## Where a fluid source's fire (and the air it moves) can get to, in local cells.
func _reach(slot: int, v: Array) -> Rect2i:
	var c := Vector2(float(v[1]), float(v[2]))
	var box := Rect2(c, Vector2.ZERO)
	match int(v[0]):
		1: # emit: the flames fly along dir with launch, sped up by thrust for tts
			var p: Dictionary = _params.get(slot, {})
			var speed := float(v[7]) + maxf(float(p.get("thrust", 0.1)) * float(p.get("tts", 0.25)) * 60.0, 1.5)
			var dir := Vector2(float(v[3]), float(v[4]))
			box = box.expand(c + dir * speed * 90.0).grow(float(v[5]))
		2: # pburst: the dome and how far its burst throws the flames
			box = box.grow(float(v[3]) + float(v[5]) * 40.0)
		4: # air
			box = box.grow(float(v[3]))
		3: # a lick on a unit: the burning body's flames spread round it (Overheat's 8 s)
			box = box.grow(24.0)
	var r := box.grow(BOX_MARGIN)
	return Rect2i(Vector2i(r.position.floor()), Vector2i(r.size.ceil()) + Vector2i.ONE)


func _grow(slot: int, key: String, r: Rect2i) -> void:
	var st: Dictionary = _slots[slot]
	var b: Rect2i = st[key]
	r = r.intersection(Rect2i(0, 0, SW, SW))
	if r.size.x <= 0 or r.size.y <= 0:
		return
	st[key] = r if b.size.x <= 0 else b.merge(r)


## Uploads this frame's parameters and sources and renders the chain if any slot steps.
## Call after every effect has added its sources.
## Wires the chain for the current quality: at Low the air's gradient reads the 8th
## pressure pass and the extension's end the 6th ring; the passes after them don't run.
func _apply_quality() -> void:
	_wired_low = low_quality()
	var jac := LOW_PRESSURE if _wired_low else pressure_passes
	var ext := LOW_EXTENSION if _wired_low else extension_passes
	_skip.clear()
	for i in range(mini(jac, pressure_passes), pressure_passes):
		_skip["a_j%d" % i] = true
	for i in range(mini(ext, extension_passes) + 1, extension_passes + 1):
		_skip["e%d" % i] = true
	(_passes.air.get_child(0).material as ShaderMaterial).set_shader_parameter("t_a",
			_passes["a_j%d" % (mini(jac, pressure_passes) - 1)].get_texture())
	(_passes.ext.get_child(0).material as ShaderMaterial).set_shader_parameter("t_a",
			_passes["e%d" % mini(ext, extension_passes)].get_texture())
	for n in ["band", "floor"]:
		(_passes[n].get_child(0).material as ShaderMaterial).set_shader_parameter("new_look", 0 if _wired_low else 1)


func run() -> void:
	if low_quality() != _wired_low:
		_apply_quality()
	_ran = not _stepping.is_empty() or not _clear_pending.is_empty()
	for s in SLOTS:
		var st: bool = _stepping.has(s)
		var used: bool = _slots.has(s)
		var steps := 0
		if used:
			if st:
				_slots[s].steps += 1
			steps = _slots[s].steps
		var p: Dictionary = _params.get(s, {})
		var srcs: Array = _sources.get(s, []) if st else []
		var gsrcs: Array = _gsources.get(s, []) if st else []
		var airs: Array = _air.get(s, []) if st else []
		var aim: Vector2 = p.get("aim", Vector2.RIGHT)
		var units: Array = _units.get(s, [])
		var fluid := used and _fluid_on(s)
		_prm.set_pixel(0, s, Color(1.0 if st else 0.0, 1.0 if (steps % 2) == 1 else 0.0, float(steps), float(srcs.size())))
		_prm.set_pixel(1, s, Color(float(p.get("heat", 0.0)), float(p.get("hts", 0.0)) * 60.0, float(p.get("thrust", 0.0)), float(p.get("tts", 0.0)) * 60.0))
		_prm.set_pixel(2, s, Color(float(p.get("cool", 0.05)), float(p.get("widen", 0.1)), float(p.get("push", 2.0)), float(p.get("fade", 0.02))))
		_prm.set_pixel(3, s, Color(float(p.get("brk", 0.75)), float(p.get("boom", 1.0)) * float(p.get("bmul", 1.0)), float(p.get("contact", 0)), float(units.size())))
		_prm.set_pixel(4, s, Color(aim.x, aim.y, float(p.get("wind", 0.0)), 1.0 if used else 0.0))
		var ts: float = _slots[s].rate if used else 1.0
		_prm.set_pixel(6, s, Color(float(p.get("gspread", 10.0)) / (60.0 * maxf(ts, 0.01)) * 1.15, float(p.get("gh", 10.0)),
				1.0 if bool(p.get("ground", false)) else 0.0, ts))
		for k in MAX_UNITS:
			var u: Vector4 = _unit4(units[k]) if k < units.size() else Vector4.ZERO
			_prm.set_pixel(8 + k, s, Color(u.x, u.y, u.z, u.w))
		for i in srcs.size():
			var v: Array = srcs[i]
			for t in 4:
				_src.set_pixel(i * 4 + t, s, Color(v[t * 4], v[t * 4 + 1], v[t * 4 + 2], v[t * 4 + 3]))
		for i in gsrcs.size():
			var v: Array = gsrcs[i]
			for t in 4:
				_gsrc.set_pixel(i * 4 + t, s, Color(v[t * 4], v[t * 4 + 1], v[t * 4 + 2], v[t * 4 + 3]))
		# t5: (a slot taken anew starts empty: its state passes write zeros; ground sources;
		# the fluid is awake: the bands draw its flames)
		_prm.set_pixel(5, s, Color(1.0 if _clear_pending.has(s) else 0.0, float(gsrcs.size()), 1.0 if fluid else 0.0,
				float(p.get("owner", 1.0))))
		var aired: bool = used and steps - int(_slots[s].air_last) <= AIR_TAIL
		_prm.set_pixel(7, s, Color(float(airs.size()), 1.0 if aired else 0.0, float(p.get("temp", 0.85)), float(p.get("air_special", 0))))
		# the push this window feels (FireEffects.push_params): turn mode, target, direction, caster, side
		var push: Dictionary = p.get("air_push", {})
		var tg: Vector2 = push.get("target", Vector2.ZERO)
		var pd: Vector2 = push.get("dir", Vector2.RIGHT)
		var pc: Vector2 = push.get("caster", Vector2(-1000, -1000))
		_prm.set_pixel(16, s, Color(float(push.get("mode", 0.0)), tg.x, tg.y, 1.0 if push.has("target") else 0.0))
		_prm.set_pixel(17, s, Color(pd.x, pd.y, pc.x, pc.y))
		var near_air: bool = used and steps - int(_slots[s].air_last) <= 120
		var shv: Vector2i = _shift.get(s, Vector2i.ZERO) if (_ran and used) else Vector2i.ZERO
		var org: Vector2 = p.get("origin", Vector2(-1000, -1000))
		_prm.set_pixel(19, s, Color(float(shv.x), float(shv.y), org.x, org.y))
		_prm.set_pixel(18, s, Color(float(push.get("side", 1.0)), 1.0 if bool(push.get("staggered", false)) else 0.0,
				1.0 if near_air else 0.0, 1.0 if bool(p.get("vortex", false)) else 0.0))
		for i in airs.size():
			var v: PackedFloat32Array = airs[i]
			for t in 5:
				_air_el.set_pixel(i * 5 + t, s, Color(v[t * 4], v[t * 4 + 1], v[t * 4 + 2], v[t * 4 + 3]))
	_prm_tex.update(_prm)
	_src_tex.update(_src)
	_gsrc_tex.update(_gsrc)
	_air_el_tex.update(_air_el)
	_tile_tex.update(_tile)
	if _wall_dirty:
		_wall_tex.update(_wall)
		_wall_dirty = false
	(_passes.band.get_child(0).material as ShaderMaterial).set_shader_parameter("use_occ", 1 if optimize else 0)
	(_passes.band.get_child(0).material as ShaderMaterial).set_shader_parameter("side_outlines", 1 if side_outlines else 0)
	for n in _order:
		var vp: SubViewport = _passes[n]
		if _skip.has(n):
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		elif (n == "band" or n == "floor") and _wired_low and (frames_run % 2) == 1 and _clear_pending.is_empty():
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED # Low: the flames redrawn every other frame
		else:
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE if _ran else SubViewport.UPDATE_DISABLED
	if _ran:
		frames_run += 1
		for k in SLOTS:
			_place_rects(k)
			if _slots.has(k):
				_slots[k].frames += 1
	_clear_pending.clear()
	if _ran:
		_shift.clear()
	_stepping.clear()
	for s in _sources:
		_sources[s] = []
	for s in _gsources:
		_gsources[s] = []
	for s in _air:
		_air[s] = []


## Whether a window's fluid runs this frame (optimization 1): while taken anew, and until
## FLUID_TAIL steps after its last flame or air source.
func _fluid_on(slot: int) -> bool:
	var st: Dictionary = _slots[slot]
	if not optimize or not opt_sleep or _clear_pending.has(slot) or st.frames < FULL_FRAMES:
		return true
	return st.steps - int(st.fluid_last) <= FLUID_TAIL


## Whether a window's ground passes run: while taken anew, while it has ground fire, and
## while water it got on the ground dries.
func _ground_on(slot: int) -> bool:
	var st: Dictionary = _slots[slot]
	if not optimize or not opt_sleep or _clear_pending.has(slot) or st.frames < FULL_FRAMES:
		return true
	return bool(_params.get(slot, {}).get("ground", false)) or st.steps - int(st.wet_last) <= WET_TAIL


## Sizes and shows this window's rect in every per-window pass (optimization 2).
func _place_rects(k: int) -> void:
	var used := _slots.has(k)
	var whole := used and (not optimize or not opt_box or _clear_pending.has(k) or int(_slots[k].frames) < FULL_FRAMES)
	var fluid := used and _fluid_on(k)
	var ground := used and _ground_on(k)
	var fbox: Rect2i = Rect2i(0, 0, SW, SW) if whole else (_slots[k].fbox if used else Rect2i())
	var gbox: Rect2i = Rect2i(0, 0, SW, SW) if whole else (_slots[k].gbox if used else Rect2i())
	# the bands and floor draw the boxes of what runs
	var draw := Rect2i()
	if fluid and fbox.size.x > 0:
		draw = fbox
	var with_ground: bool = used and (whole or bool(_params.get(k, {}).get("ground", false)))
	if with_ground and gbox.size.x > 0:
		draw = gbox if draw.size.x <= 0 else draw.merge(gbox)
	var col := k % COLS
	var row := k / COLS
	for i in _slot_rects.size():
		var r: ColorRect = _slot_rects[i][k]
		var n: String = _slot_kind[i]
		var box: Rect2i
		var on := used
		match n:
			"sol":
				box = Rect2i(0, 0, SW, SW)
			"ground":
				box = gbox
				on = ground
			"band", "floor":
				on = used and draw.size.x > 0 and (n == "band" or with_ground)
				if on:
					# a band holds the cells of one tile diagonal; across, a column is at gx - gy
					var b0 := (draw.position.x >> 4) + (draw.position.y >> 4)
					var b1 := ((draw.end.x - 1) >> 4) + ((draw.end.y - 1) >> 4)
					var x0 := clampi(draw.position.x - (draw.end.y - 1) - 12 + 128, 0, BAND_W)
					var x1 := clampi((draw.end.x - 1) - draw.position.y + 12 + 128, 0, BAND_W)
					var hh := BAND_H if n == "band" else FLOOR_H
					if whole:
						b0 = 0
						b1 = BANDS - 1
						x0 = 0
						x1 = BAND_W
					_set_rect(r, Vector2(col * BAND_W + x0, (row * BANDS + b0) * hh), Vector2(x1 - x0, (b1 - b0 + 1) * hh))
				if r.visible != on:
					r.visible = on
				continue
			_:
				box = fbox
				on = fluid
		on = on and box.size.x > 0
		if on:
			_set_rect(r, Vector2(col * SW + box.position.x, row * SW + box.position.y), Vector2(box.size))
		if r.visible != on:
			r.visible = on


## Moves a pass's rect only when it changes: every write redraws its canvas item.
static func _set_rect(r: ColorRect, pos: Vector2, size: Vector2) -> void:
	if r.position != pos:
		r.position = pos
	if r.size != size:
		r.size = size


func ran_this_frame() -> bool:
	return _ran


# --- The chain -------------------------------------------------------------

func _shader(pass_id: int) -> Shader:
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nrender_mode blend_disabled;\n#define PASS %d\n#include \"%s\"\n" % [pass_id, SHADER_PATH]
	return sh


## One pass: a SubViewport of `size` with one rect running pass `pass_id`;
## `inputs` maps sampler names to the names of earlier (or later) passes.
func _pass(name: String, pass_id: int, size: Vector2i, inputs: Dictionary, extra := {}, hdr := true) -> void:
	var vp := SubViewport.new()
	vp.name = name
	vp.size = size
	vp.use_hdr_2d = hdr
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	var m := ShaderMaterial.new()
	m.shader = _shader(pass_id)
	# Passes over the whole atlas draw one rect per window, hidden while the window is
	# unused, so the GPU only works on the fires there are (phase 4). Small passes (the
	# contact sums) keep one rect.
	var per_slot := size == ATLAS or name == "band" or name == "floor"
	var count := SLOTS if per_slot else 1
	var rects: Array = []
	for k in count:
		var r := ColorRect.new()
		r.material = m
		if not per_slot:
			r.size = Vector2(size)
		else:
			var col := k % COLS
			var row := k / COLS
			if name == "band":
				r.position = Vector2(col * BAND_W, row * BANDS * BAND_H)
				r.size = Vector2(BAND_W, BANDS * BAND_H)
			elif name == "floor":
				r.position = Vector2(col * BAND_W, row * BANDS * FLOOR_H)
				r.size = Vector2(BAND_W, BANDS * FLOOR_H)
			else:
				r.position = Vector2(col * SW, row * SW)
				r.size = Vector2(SW, SW)
			r.visible = false
		vp.add_child(r)
		rects.append(r)
	if per_slot:
		_slot_rects.append(rects)
		_slot_kind.append("sol" if name == "sol" else "ground" if name in ["gi1", "gi2", "g1", "g2"] else name if name in ["band", "floor"] else "fluid")
	add_child(vp)
	_passes[name] = vp
	_order.append(name)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	vp.set_meta("inputs", inputs)


func _build() -> void:
	var A := ATLAS
	_pass("sol", 0, A, {})
	# The air this step (air physics): wind, lift, air left; spin, cut, side, carry.
	_pass("aw1", 36, A, {})
	_pass("aw2", 37, A, {})
	var aw := {"t_w1": "aw1", "t_w2": "aw2"}
	# The state of the last frame is read by name: fa, fb, fc, fd (P4, P5, P6, FD) and air (the gradient).
	var prev := {"t_fa": "fa", "t_fb": "fb", "t_fc": "fc", "t_fd": "fd", "t_air": "air", "t_sol": "sol"}
	prev.merge(aw)
	_pass("i_fa", 1, A, prev)
	_pass("i_fb", 2, A, prev)
	_pass("i_fc", 3, A, prev)
	_pass("i_air", 4, A, prev)
	_pass("i_fd", 38, A, prev)
	var inj := {"t_fa": "i_fa", "t_fb": "i_fb", "t_fc": "i_fc", "t_fd": "i_fd", "t_air": "i_air", "t_sol": "sol"}
	inj.merge(aw)
	_pass("f_fa", 5, A, inj)
	_pass("f_fb", 6, A, inj)
	_pass("f_air", 7, A, inj)
	_pass("f_ct1", 8, A, inj)
	_pass("f_ct2", 9, A, inj)
	_pass("f_fc", 39, A, inj)
	_pass("f_fd", 40, A, inj)
	# This step's contact sums (128 -> 32 -> 8 -> 2 -> 1 per slot, ct2 beside ct1 at every level),
	# then its explosion, before the smoothing: the reference's order (fire-splashback, 2026-12).
	_pass("r1", 27, Vector2i(COLS * 64, ROWS * 32), {"t_a": "f_ct1", "t_b": "f_ct2"}, {"lvl_in": 128})
	_pass("r2", 27, Vector2i(COLS * 16, ROWS * 8), {"t_a": "r1"}, {"lvl_in": 32})
	_pass("r3", 27, Vector2i(COLS * 4, ROWS * 2), {"t_a": "r2"}, {"lvl_in": 8})
	_pass("r4", 27, Vector2i(COLS * 2, ROWS * 1), {"t_a": "r3"}, {"lvl_in": 2})
	var bm := {"t_fa": "f_fa", "t_fb": "f_fb", "t_fc": "f_fc", "t_fd": "f_fd", "t_air": "f_air", "t_a": "r4", "t_sol": "sol"}
	_pass("b_fa", 42, A, bm)
	_pass("b_fb", 43, A, bm)
	_pass("b_air", 44, A, bm)
	_pass("b_fd", 45, A, bm)
	_pass("s_fa", 10, A, {"t_a": "b_fa", "t_b": "b_fb", "t_fd": "b_fd", "t_sol": "sol"})
	# The window's fastest flame (128 -> 32 -> 8 -> 2 -> 1 per slot): the rings it needs.
	_pass("m1", 46, Vector2i(COLS * 32, ROWS * 32), {"t_a": "s_fa", "t_sol": "sol"}, {"lvl_in": 128})
	_pass("m2", 46, Vector2i(COLS * 8, ROWS * 8), {"t_a": "m1"}, {"lvl_in": 32})
	_pass("m3", 46, Vector2i(COLS * 2, ROWS * 2), {"t_a": "m2"}, {"lvl_in": 8})
	_pass("m4", 46, Vector2i(COLS, ROWS), {"t_a": "m3"}, {"lvl_in": 2})
	_pass("e0", 11, A, {"t_a": "s_fa", "t_sol": "sol"})
	var last := "e0"
	for i in extension_passes:
		var n := "e%d" % (i + 1)
		_pass(n, 12, A, {"t_a": last, "t_sol": "sol", "t_g": "m4"}, {"ring": i + 1})
		last = n
	_pass("ext", 13, A, {"t_a": last, "t_b": "b_air", "t_sol": "sol"})
	_pass("a_curl", 14, A, {"t_a": "b_air", "t_sol": "sol"})
	_pass("a_vort", 15, A, {"t_a": "a_curl", "t_b": "b_fb", "t_c": "s_fa", "t_sol": "sol"})
	_pass("a_adv", 16, A, {"t_a": "a_vort", "t_sol": "sol"})
	_pass("a_div", 17, A, {"t_a": "a_adv", "t_sol": "sol"})
	last = "a_div"
	for i in pressure_passes:
		var n := "a_j%d" % i
		_pass(n, 18, A, {"t_a": last, "t_sol": "sol"})
		last = n
	_pass("air", 19, A, {"t_a": last, "t_sol": "sol"})
	_pass("tr", 20, A, {"t_a": "ext", "t_sol": "sol"})
	_pass("p1", 21, A, {"t_a": "s_fa", "t_b": "ext", "t_e": "tr", "t_sol": "sol"})
	_pass("p2", 22, A, {"t_a": "s_fa", "t_c": "b_fb", "t_e": "tr", "t_sol": "sol"})
	_pass("p3", 23, A, {"t_a": "s_fa", "t_d": "f_fc", "t_e": "tr", "t_g": "p1", "t_sol": "sol"})
	var fin := {"t_a": "s_fa", "t_c": "p2", "t_d": "p1", "t_e": "tr", "t_g": "p3", "t_sol": "sol", "t_w2": "aw2", "t_fd": "b_fd"}
	var f4 := fin.duplicate(); f4["t_b"] = "i_fa"
	var f5 := fin.duplicate(); f5["t_b"] = "i_fb"
	var f6 := fin.duplicate(); f6["t_b"] = "i_fc"
	_pass("fa", 24, A, f4)
	_pass("fb", 25, A, f5)
	_pass("fc", 26, A, f6)
	_pass("fd", 41, A, {"t_a": "s_fa", "t_b": "b_fd", "t_d": "p1", "t_e": "tr", "t_sol": "sol", "t_fd": "b_fd"})
	# The ground fire (phase 2): inject, then step, after this frame's air.
	var gprev := {"t_g1": "g1", "t_g2": "g2", "t_sol": "sol"}
	_pass("gi1", 30, A, gprev)
	_pass("gi2", 31, A, gprev)
	_pass("g1", 32, A, {"t_g1": "gi1", "t_g2": "gi2", "t_air": "air", "t_sol": "sol"})
	_pass("g2", 33, A, {"t_g1": "gi1", "t_g2": "gi2", "t_air": "air", "t_sol": "sol"})
	# What can draw where (the band pass skips the rest; fire-optimization, 2026-11-28).
	_pass("occ", 35, Vector2i(COLS * 256, ROWS * BANDS), {"t_fa": "fa", "t_g1": "g1"}, {}, false)
	_pass("floor", 34, Vector2i(COLS * BAND_W, ROWS * BANDS * FLOOR_H), {"t_g1": "g1", "t_g2": "g2"}, {}, false)
	_pass("band", 29, Vector2i(COLS * BAND_W, ROWS * BANDS * BAND_H), {"t_fa": "fa", "t_fb": "fb", "t_fc": "fc", "t_fd": "fd", "t_g1": "g1", "t_air": "air", "t_occ": "occ"},
			{"height_scale": height_scale}, false)
	for n in _order:
		var vp: SubViewport = _passes[n]
		var m: ShaderMaterial = vp.get_child(0).material
		var ins: Dictionary = vp.get_meta("inputs")
		for k in ins:
			m.set_shader_parameter(k, _passes[ins[k]].get_texture())
		m.set_shader_parameter("t_air_el", _air_el_tex)
		m.set_shader_parameter("t_prm", _prm_tex)
		m.set_shader_parameter("t_src", _src_tex)
		m.set_shader_parameter("t_gsrc", _gsrc_tex)
		m.set_shader_parameter("t_wall", _wall_tex)
		m.set_shader_parameter("t_tile", _tile_tex)
	_passes.band.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_passes.floor.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS


## Turns on Godot's per-viewport render timing for every pass (benches).
func measure(on: bool) -> void:
	for n in _order:
		RenderingServer.viewport_set_measure_render_time(_passes[n].get_viewport_rid(), on)


## The fire passes' last measured render time: [CPU ms, GPU ms] summed over the chain
## (the GPU figure is 0 where the driver doesn't report it).
func measured_ms() -> Vector2:
	var c := 0.0
	var g := 0.0
	for n in _order:
		var rid: RID = _passes[n].get_viewport_rid()
		c += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		g += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	return Vector2(c, g)


## Each pass's last measured GPU time (ms), for the benches: [[name, ms], ...].
func measured_passes() -> Array:
	var out := []
	for n in _order:
		out.append([n, RenderingServer.viewport_get_measured_render_time_gpu(_passes[n].get_viewport_rid())])
	return out


## The air's rules (AirRulesDef.shader_params) on every pass that reads them.
func set_air_rules(params: Dictionary) -> void:
	for n in _order:
		var m: ShaderMaterial = _passes[n].get_child(0).material
		for k in params:
			m.set_shader_parameter(k, params[k])


func set_blue(on: bool) -> void:
	blue_ramp = on
	(_passes.band.get_child(0).material as ShaderMaterial).set_shader_parameter("blue_ramp", 1 if on else 0)


## Reads one state texture back (tests and benches only: it stalls the GPU).
## Whether a window still shows flames (its hottest cell above the drawing's 0.05). Read back
## from the tiny FASTEST texture, at most every 15 frames: only asked of an effect that has run
## past its tail (FireEffects), so it rarely costs a read.
func flames_left(slot: int) -> bool:
	if not _slots.has(slot) or not _fluid_on(slot):
		return false
	if _alive_img == null or frames_run - _alive_frame >= 15:
		_alive_img = read("m4")
		_alive_frame = frames_run
	return _alive_img.get_pixel(slot % COLS, slot / COLS).g > 0.05


func read(name: String) -> Image:
	return _passes[name].get_texture().get_image()
