class_name WorldLighting
extends Node2D
## A map's lighting (lighting prototype, 2026-11-30), made by WorldView for zones with a
## LightingDef: Godot's 2D lights on the world canvas.
## - Day and night: a CanvasModulate tint following the shared clock (session.render_time,
##   the host's sim time, plus the rules' day_offset / day_fixed from every snapshot), so
##   every player sees the same hour.
## - Point lights: the map's lamps and torches (ZoneSprite.light), flickering, stronger at
##   night; fire abilities carry a light while they're on screen (Fire projectiles, a
##   flash where a Fire ability goes off or a Fireball bursts).
## - Shadows: walls, cliffs and pillars block the lights along the top edges of their
##   faces (LightOccluder2D lines built from the heights), so the face itself is lit and
##   what lies behind it, or below a cliff, is dark.
## - Sun shadows (by day), darker low ground, and units' shadows away from the nearest
##   strong light are drawn by WorldView with what this node works out.
## Every number is in the LightingDef.

## Lighting on or off for this player (the Escape menu's Gameplay test tab).
static var enabled := true
## Normal maps on or off (same tab); the art falls back to flat drawing without them.
static var normal_maps := true
## Bumped whenever a switch above changes, so views rebuild what they cached.
static var generation := 0
## How much the lighting may cost (2026-11-30, after the check on the minimum laptop):
## FULL as built; SAVER: shadows only from the big lamps, a smaller shadow texture, fire
## merged into a few shadowless lights; SAVER_GLOW: SAVER, and fire painted as a glow
## instead of lights. Numbers in the LightingDef ("Saver"). AUTO (the default, saved per
## player): SAVER_GLOW on integrated or software graphics (FireSim's test, as the fire's
## Auto quality), FULL otherwise.
enum Cost { FULL, SAVER, SAVER_GLOW, AUTO }
static var cost := Cost.AUTO


## The cost in use: AUTO resolved for this machine.
static func effective_cost() -> Cost:
	if cost == Cost.AUTO:
		return Cost.SAVER_GLOW if FireSim.integrated_graphics() else Cost.FULL
	return cost

const LIGHT_TEX_SIZE := 256

var def: LightingDef
var view: Node2D # WorldView
var session
var _modulate: CanvasModulate
var _map_lights: Array = [] # {node, kind, phase, base}
var _fire_pool: Array[PointLight2D] = []
var _flashes: Array = [] # {pos (screen), until, start}
var _occluders: Node2D
var _light_tex: Texture2D
## The day time (0–1) and night amount (0–1) this frame.
var day_t := 0.0
var night := 0.0
var _shade_step := -1
var _last_generation := -1


func setup(p_view: Node2D, p_session, p_def: LightingDef) -> void:
	view = p_view
	session = p_session
	def = p_def
	name = "Lighting"
	_light_tex = _make_light_texture()
	_modulate = CanvasModulate.new()
	add_child(_modulate)
	_occluders = Node2D.new()
	_occluders.name = "Occluders"
	add_child(_occluders)
	_build_map_lights()
	_build_occluders()
	for i in def.max_fire_lights:
		var l := _new_light(def.kind(def.fire_kind))
		l.visible = false
		_fire_pool.append(l)
	# The fire glow (Cost.SAVER_GLOW): its own canvas layer following the camera, so the
	# night tint doesn't dim it; drawn additively, under the HUD.
	_glow_layer = CanvasLayer.new()
	_glow_layer.layer = 1
	_glow_layer.follow_viewport_enabled = true
	add_child(_glow_layer)
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.draw.connect(_draw_glow)
	_glow_layer.add_child(_glow)
	session.events_received.connect(_on_events)


static func set_enabled(on: bool) -> void:
	if enabled != on:
		enabled = on
		generation += 1


static func set_cost(c: int) -> void:
	cost = c as Cost


static func set_normal_maps(on: bool) -> void:
	if normal_maps != on:
		normal_maps = on
		generation += 1
		_wrapped.clear()


## Whether this map's lighting is on right now.
func active() -> bool:
	return enabled and def != null


# --- Every frame ----------------------------------------------------------------

## Day time, tint, lamps and fire lights for the render clock `t`. Returns true when
## the terrain's shading (sun shadows, darker low ground) moved a step and the cached
## ground must be drawn again.
func update(t: float) -> bool:
	var started := Time.get_ticks_usec()
	var on := active()
	_modulate.visible = on
	_occluders.visible = on and def.shadows_enabled and _shadows_on
	var rules: CombatRules = session.rules()
	day_t = rules.day_fixed if rules.day_fixed >= 0.0 else def.day_time(t, rules.day_offset)
	night = def.night_at(day_t)
	_modulate.color = def.tint_at(day_t)
	for ml in _map_lights:
		var l: PointLight2D = ml.node
		l.visible = on
		if on:
			_shine(l, ml.kind, t, ml.phase)
	if effective_cost() != _applied_cost:
		_apply_cost()
	_update_fire(t, on)
	var redraw := false
	var step := shade_step()
	if step != _shade_step or generation != _last_generation:
		_shade_step = step
		_last_generation = generation
		redraw = true
	cpu_ms = (Time.get_ticks_usec() - started) / 1000.0
	return redraw


## This frame's update() in milliseconds (the profiler reads it).
var cpu_ms := 0.0


func _shine(l: PointLight2D, kind: LightKindDef, t: float, phase: float, fade: float = 1.0) -> void:
	var f := 1.0
	if kind.flicker_amount > 0.0:
		var w := t * kind.flicker_speed + phase
		var n := (sin(w) * 0.5 + sin(w * 2.31 + 1.7) * 0.3 + sin(w * 5.13 + 0.4) * 0.2)
		f = 1.0 + kind.flicker_amount * n
	l.color = kind.color
	l.energy = maxf(0.0, lerpf(kind.energy_day, kind.energy_night, night) * f * fade)
	var r := radius_px(kind) * (1.0 + kind.flicker_radius * (f - 1.0) / maxf(0.001, kind.flicker_amount))
	l.texture_scale = r / (LIGHT_TEX_SIZE * 0.5)


func radius_px(kind: LightKindDef) -> float:
	return kind.radius_tiles * Iso.TILE_W * 0.71


## Shadows on or off for every light here (the profiler measures their cost).
var _shadows_on := true
var _applied_cost := -1
var _glow_layer: CanvasLayer
var _glow: Node2D
var _glow_items: Array = [] # {pos (canvas), size, color}


func set_shadows(on: bool) -> void:
	_shadows_on = on
	_apply_cost()
	_occluders.visible = on


## Which lights cast shadows, and the shadow texture's size, for the current cost.
func _apply_cost() -> void:
	_applied_cost = effective_cost()
	var saver := _applied_cost != Cost.FULL
	RenderingServer.canvas_set_shadow_texture_size(def.saver_shadow_atlas if saver else def.full_shadow_atlas)
	for ml in _map_lights:
		var kind: LightKindDef = ml.kind
		var allowed := kind.casts_shadows and (not saver or def.saver_shadow_kinds.has(String(ml.kind_name)))
		(ml.node as PointLight2D).shadow_enabled = _shadows_on and allowed
	for l in _fire_pool:
		l.shadow_enabled = _shadows_on and not saver


# --- Map lights -------------------------------------------------------------------

func _new_light(kind: LightKindDef) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _light_tex
	l.scale = Vector2(1.0, def.light_squash)
	l.shadow_enabled = def.shadows_enabled and kind != null and kind.casts_shadows
	l.shadow_filter = def.shadow_filter as Light2D.ShadowFilter
	l.shadow_filter_smooth = def.shadow_smooth
	l.height = def.normal_light_height * 100.0
	if kind != null:
		l.color = kind.color
	add_child(l)
	return l


## The screen point of a scenery piece's light (its flame or crystal).
func sprite_light_point(sp: ZoneSprite) -> Vector2:
	var grid: GridModel = session.grid()
	var s := PixelCamera.ART_SCALE
	var base := Iso.to_screen(Vector2(sp.tile) + sp.offset, float(grid.height_at(sp.tile)) + sp.lift).round()
	return base - sp.feet * s + sp.light_at * s


## The floor point under a scenery piece's light: where its pool of light is centred and
## where its shadows are cast from. Godot casts 2D shadows from the light's screen
## position, so a light up on a lamp's head (above a wall's top edge on screen) would be
## boxed in by that edge; on the floor it lights the wall's face and not what's behind.
## A light on a wall face (an offset) stands on the ground in front of that face.
func sprite_ground_point(sp: ZoneSprite) -> Vector2:
	var grid: GridModel = session.grid()
	var floor_tile := sp.tile
	if sp.offset != Vector2.ZERO:
		floor_tile = sp.tile + Vector2i(roundi(sp.offset.x * 2.0), roundi(sp.offset.y * 2.0))
	var h := grid.height_at(floor_tile) if grid.in_bounds(floor_tile) else grid.height_at(sp.tile)
	return Iso.to_screen(Vector2(sp.tile) + sp.offset * 1.25, float(h))


## Where a scenery piece's light node stands. A free-standing lamp: the floor point
## under it (above). A torch on a wall face: up the face, just under its flame and
## below the wall's top edge (its shadow line), so the glow is centred on the torch
## and lights the wall around it as well as the floor in front.
func sprite_light_anchor(sp: ZoneSprite) -> Vector2:
	if sp.offset == Vector2.ZERO:
		return sprite_ground_point(sp)
	var grid: GridModel = session.grid()
	var floor_tile := sp.tile + Vector2i(roundi(sp.offset.x * 2.0), roundi(sp.offset.y * 2.0))
	var floor_h := float(grid.height_at(floor_tile) if grid.in_bounds(floor_tile) else grid.height_at(sp.tile))
	var top := float(grid.height_at(sp.tile))
	var h := clampf(top + sp.lift - WALL_LIGHT_BELOW_FLAME, floor_h, top - 0.5)
	return Iso.to_screen(Vector2(sp.tile) + sp.offset * 1.25, h)


## Levels a wall torch's light sits under its flame.
const WALL_LIGHT_BELOW_FLAME := 0.4


func _build_map_lights() -> void:
	var zone: ZoneDef = session.zone()
	var i := 0
	for sp: ZoneSprite in zone.sprites:
		if sp == null or sp.light == &"" or def.kind(sp.light) == null:
			continue
		var kind := def.kind(sp.light)
		var l := _new_light(kind)
		l.position = sprite_light_anchor(sp)
		_map_lights.append({"node": l, "kind": kind, "kind_name": sp.light, "phase": float(i) * 1.7,
				"ground": sprite_ground_point(sp), "tile": sp.tile})
		i += 1


# --- Fire lights ------------------------------------------------------------------

func _is_fire(ability_id) -> bool:
	var ab: AbilityDef = ContentDB.abilities.get(StringName(str(ability_id)))
	return ab != null and ab.tree == "Fire"


const FLASH_SECONDS := 0.55
## A burning zone's light, as a share of a fire light's full energy.
const ZONE_LIGHT := 0.8
## How far along a Fire channel (tiles) its light is placed at most (halfway along this).
const CHANNEL_LIGHT_REACH := 4.0


func _on_events(events: Array) -> void:
	if not active():
		return
	var t: float = session.render_time()
	var grid: GridModel = session.grid()
	for e in events:
		var type: String = e.get("type", "")
		if type == "cast" and _is_fire(e.get("ability", "")):
			var a = _actor(int(e.get("source", -1)))
			if a != null:
				var at: Vector2 = view.actor_screen_pos(a) + Vector2(0, -36)
				var target = _actor(int(e.get("target", -1)))
				if target != null and target != a:
					at = at.lerp(view.actor_screen_pos(target) + Vector2(0, -30), 0.6)
				_flashes.append({"pos": at, "start": t, "until": t + FLASH_SECONDS})
		elif type == "fx" and _is_fire(e.get("ability", "")) and e.get("from") is Vector2 and e.get("to") == e.get("from"):
			var p: Vector2 = e.from # a landing (Fireball's burst)
			var tile := MoveState.tile_of(p)
			_flashes.append({"pos": Iso.to_screen(p, float(grid.height_at(tile)) + 1.0), "start": t,
					"until": t + FLASH_SECONDS * 1.4})


func _actor(id: int):
	if id < 0:
		return null
	for a in session.actors():
		if a.id == id:
			return a
	return null


## Where the fire lights are this frame: [{pos, fade}].
var fire_points: Array = []


func _update_fire(t: float, on: bool) -> void:
	fire_points.clear()
	_flashes = _flashes.filter(func(f): return t < f.until)
	if on:
		var grid: GridModel = session.grid()
		for p in session.projectiles():
			if not _is_fire(p.get("ability", "")):
				continue
			var pos = _projectile_pos(p, t)
			if pos == null:
				continue
			var tile := MoveState.tile_of(pos)
			var h := float(grid.height_at(tile)) if grid.in_bounds(tile) else 0.0
			fire_points.append({"pos": Iso.to_screen(pos, h + 1.5), "ground": Iso.to_screen(pos, h), "fade": 1.0})
		# Burning ground from Fire abilities (Fireball's and Combustion Blast's fire, Burning
		# Ground, Inferno, Flame Dash's trail): a light at the zone's middle while it burns,
		# fading over its last second.
		var now: float = session.now()
		for z in session.ground_zones():
			var tiles: Array = z.get("tiles", [])
			if tiles.is_empty() or not _is_fire(z.get("ability", "")):
				continue
			var left := float(z.get("until", 0.0)) - now
			if left <= 0.0:
				continue
			var mid := Vector2.ZERO
			for tt in tiles:
				mid += Vector2(tt)
			mid /= float(tiles.size())
			var mt := Vector2i(roundi(mid.x), roundi(mid.y))
			var zh := float(grid.height_at(mt)) if grid.in_bounds(mt) else 0.0
			fire_points.append({"pos": Iso.to_screen(mid, zh + 1.0), "ground": Iso.to_screen(mid, zh),
					"fade": clampf(left, 0.0, 1.0) * ZONE_LIGHT})
		# A Fire channel (Fire Stream): a light between the caster and where it aims.
		for a in session.actors():
			if a.casting.is_empty() or a.casting.get("kind", "") != "channel":
				continue
			var cab = a.casting.get("ability")
			if not (cab is AbilityDef) or (cab as AbilityDef).tree != "Fire":
				continue
			var from: Vector2 = a.move.pos
			var aim = a.casting.get("aim")
			var to: Vector2 = Vector2(aim) if (aim is Vector2 or aim is Vector2i) else from
			if to.distance_to(from) > CHANNEL_LIGHT_REACH:
				to = from + (to - from).normalized() * CHANNEL_LIGHT_REACH
			var cp: Vector2 = from.lerp(to, 0.5)
			var ct := MoveState.tile_of(cp)
			var ch := float(grid.height_at(ct)) if grid.in_bounds(ct) else 0.0
			fire_points.append({"pos": Iso.to_screen(cp, ch + 1.0), "ground": Iso.to_screen(cp, ch), "fade": 1.0})
		for f in _flashes:
			var k := clampf((t - f.start) / maxf(0.01, f.until - f.start), 0.0, 1.0)
			var fade := (1.0 - k) * (1.0 - k) * minf(1.0, k * 8.0 + 0.4)
			fire_points.append({"pos": f.pos, "ground": f.pos + Vector2(0, 30), "fade": fade})
	var kind := def.kind(def.fire_kind)
	var limit := _fire_pool.size()
	var cost_now := effective_cost()
	if cost_now != Cost.FULL:
		fire_points = merge_points(fire_points, def.fire_merge_tiles * Iso.TILE_W * 0.71)
		limit = mini(limit, def.saver_fire_lights)
	var glow := cost_now == Cost.SAVER_GLOW
	_glow_items.clear()
	for i in fire_points.size():
		var fp: Dictionary = fire_points[i]
		fp.energy = 0.0
		if kind == null or i >= limit:
			continue
		var f := 1.0
		if kind.flicker_amount > 0.0:
			var w := t * kind.flicker_speed + float(i) * 2.3
			f = 1.0 + kind.flicker_amount * (sin(w) * 0.5 + sin(w * 2.31 + 1.7) * 0.3 + sin(w * 5.13 + 0.4) * 0.2)
		fp.energy = maxf(0.0, lerpf(kind.energy_day, kind.energy_night, night) * f * float(fp.fade))
		if glow:
			var r := radius_px(kind)
			var c: Color = kind.color * (fp.energy * def.glow_strength)
			c.a = 1.0
			_glow_items.append({"pos": get_global_transform() * Vector2(fp.ground), "size": Vector2(r * 2.0, r * 2.0 * def.light_squash),
					"color": c})
	for i in _fire_pool.size():
		var l := _fire_pool[i]
		if not glow and i < mini(fire_points.size(), limit) and kind != null:
			l.visible = true
			l.position = fire_points[i].ground
			_shine(l, kind, t, float(i) * 2.3, fire_points[i].fade)
		else:
			l.visible = false
	_glow.visible = on and glow
	_glow.queue_redraw()


func _draw_glow() -> void:
	for g in _glow_items:
		var size: Vector2 = g.size
		_glow.draw_texture_rect(_light_tex, Rect2(Vector2(g.pos) - size * 0.5, size), false, g.color)


## Fire points within `merge_px` (screen pixels, the 2:1 squash undone) of each other
## become one: placed at their brightness-weighted middle, as bright as the brightest
## plus a little for each other. Brightest first.
static func merge_points(points: Array, merge_px: float) -> Array:
	var clusters: Array = []
	for p in points:
		var g: Vector2 = p.ground
		var fade := float(p.fade)
		var joined := false
		for c in clusters:
			var d: Vector2 = (g - c.ground) * Vector2(1.0, 2.0)
			if d.length() <= merge_px:
				var w := float(c.weight) + fade
				if w > 0.0:
					c.ground = (Vector2(c.ground) * float(c.weight) + g * fade) / w
					c.pos = (Vector2(c.pos) * float(c.weight) + Vector2(p.pos) * fade) / w
				c.weight = w
				c.fade = minf(1.5, maxf(float(c.fade), fade) + 0.25 * minf(float(c.fade), fade))
				joined = true
				break
		if not joined:
			clusters.append({"ground": g, "pos": p.pos, "fade": fade, "weight": fade})
	clusters.sort_custom(func(a, b): return float(a.fade) > float(b.fade))
	return clusters


static func _projectile_pos(p: Dictionary, t: float) -> Variant:
	var start := float(p.get("start", 0.0))
	var speed := float(p.get("speed", 0.0))
	var travelled := maxf(0.0, (t - start) * speed)
	if p.has("dirv"):
		var from: Vector2 = p.from
		return from + (p.dirv as Vector2) * minf(travelled, float(p.get("length", 0.0)))
	var origin = p.get("origin")
	var dir = p.get("dir")
	if origin is Vector2i and dir is Vector2i:
		return Vector2(origin) + Vector2(dir) * minf(travelled, float(p.get("length", 0)))
	return null


# --- Shadows from walls and cliffs ------------------------------------------------

## LightOccluder2D lines along the top edge of every face at least
## `occluder_min_step` levels tall (walls, cliffs, pillars, the stairs' sides are
## shorter): lights behind a face are cut off by its top, so the face is lit from in
## front and what lies behind (or below a cliff, seen from above) is dark.
func _build_occluders() -> void:
	for c in _occluders.get_children():
		c.queue_free()
	var grid: GridModel = session.grid()
	for seg in occluder_segments(grid, def.occluder_min_step):
		var occ := LightOccluder2D.new()
		var poly := OccluderPolygon2D.new()
		poly.closed = false
		poly.polygon = PackedVector2Array(seg)
		occ.occluder = poly
		_occluders.add_child(occ)


## Screen-space segments [a, b] along the top edges of faces `min_step` or more levels
## tall, merged along each row of tiles.
static func occluder_segments(grid: GridModel, min_step: int) -> Array:
	var out := []
	# Edges facing +x / -x run along y; facing +y / -y run along x. Merge runs of the
	# same height and direction.
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var along := Vector2i(0, 1) if d.x != 0 else Vector2i(1, 0)
		var n_lines := grid.width if d.x != 0 else grid.depth
		var n_steps := grid.depth if d.x != 0 else grid.width
		for line in n_lines:
			var run_start := -1
			var run_h := -1
			for k in n_steps + 1:
				var p := Vector2i(line, k) if d.x != 0 else Vector2i(k, line)
				var h := -1
				if k < n_steps and grid.in_bounds(p) and grid.has_tile(p):
					var q: Vector2i = p + d
					if grid.in_bounds(q) and grid.has_tile(q) and grid.height_at(p) - grid.height_at(q) >= min_step:
						h = grid.height_at(p)
				if h != run_h:
					if run_h >= 0:
						out.append(_edge(Vector2i(line, run_start) if d.x != 0 else Vector2i(run_start, line),
								Vector2i(line, k - 1) if d.x != 0 else Vector2i(k - 1, line), d, run_h))
					run_start = k
					run_h = h
	return out


static func _edge(first: Vector2i, last: Vector2i, d: Vector2i, h: int) -> Array:
	var side := Vector2(d) * 0.5
	var along := Vector2(0, 0.5) if d.x != 0 else Vector2(0.5, 0)
	var a := Vector2(first) + side - along
	var b := Vector2(last) + side + along
	return [Iso.to_screen(a, float(h)), Iso.to_screen(b, float(h))]


# --- Shading drawn with the terrain ------------------------------------------------

## A step of the terrain's time-dependent shading (sun shadows' strength, the depth
## darkening): the cached ground is drawn again when it changes (8 steps a day).
func shade_step() -> int:
	if not active():
		return -1
	return roundi(night * 8.0)


## How dark a tile's blocks are drawn for its height (lower ground darker).
func height_shade(h: int, top: int) -> Color:
	if not active() or def.depth_darken_per_level <= 0.0:
		return Color.WHITE
	var amount := def.depth_darken_per_level * float(maxi(0, top - h)) \
			* lerpf(def.depth_by_day, 1.0, float(_shade_step) / 8.0)
	var v := clampf(1.0 - amount, 0.3, 1.0)
	return Color(v, v, v)


var _sun_cache := {} # tile -> sun_shadow result


func forget_shading() -> void:
	_sun_cache.clear()


func sun_shadow_cached(grid: GridModel, zone: ZoneDef, q: Vector2i) -> Array:
	if not _sun_cache.has(q):
		_sun_cache[q] = sun_shadow(grid, zone, q)
	return _sun_cache[q]


## Sun shadow on tile `q` (screen polygons at its height and their colour), from every
## taller tile and scenery piece upwind of it.
func sun_shadow(grid: GridModel, zone: ZoneDef, q: Vector2i) -> Array:
	if not active() or not def.sun_shadows:
		return []
	var alpha := def.sun_shadow_alpha * (1.0 - float(_shade_step) / 8.0)
	if alpha <= 0.01:
		return []
	var g := grid.height_at(q)
	var square := _square(Vector2(q), 0.5)
	var polys := []
	var reach := ceili(def.sun_dir.length() * 9.0) + 1
	for dy in range(-reach, 2):
		for dx in range(-reach, 2):
			var p := q + Vector2i(dx, dy)
			if p == q or not grid.in_bounds(p) or not grid.has_tile(p):
				continue
			var hp := grid.height_at(p)
			var half := 0.5
			for sp: ZoneSprite in zone.sprites_at(p):
				if sp.texture != null and not sp.over and sp.light == &"" or (sp.texture != null and sp.blocks):
					hp = maxi(hp, grid.height_at(p) + int(sp.texture.get_height() / 8.0 * 0.8))
					half = 0.3
			if hp - g < 1:
				continue
			var off := def.sun_dir * float(hp - g)
			var hull := Geometry2D.convex_hull(_square(Vector2(p), half) + _square(Vector2(p) + off, half))
			for part in Geometry2D.intersect_polygons(hull, square):
				polys.append(part)
	if polys.is_empty():
		return []
	var merged: Array = [polys[0]]
	for i in range(1, polys.size()):
		var next := []
		var acc = polys[i]
		for m in merged:
			var u := Geometry2D.merge_polygons(m, acc)
			if u.size() == 1:
				acc = u[0]
			else:
				next.append(m)
		next.append(acc)
		merged = next
	var out := []
	var area := 0.0
	for poly in merged:
		area += absf(_area(poly))
		var screen := PackedVector2Array()
		for v in poly:
			screen.append(Iso.to_screen(v, float(g)))
		out.append(screen)
	# [screen polygons, their colour, the share of the tile they cover]
	return [out, Color(0.05, 0.05, 0.12, alpha), clampf(area, 0.0, 1.0)]


static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


static func _square(c: Vector2, half: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(-half, -half), c + Vector2(half, -half), c + Vector2(half, half),
			c + Vector2(-half, half)])


# --- Unit shadows -----------------------------------------------------------------

## The strongest light reaching feet at screen point `feet`: {"dir": unit vector on
## screen from the light's floor point toward the feet, "strength": 0–1}, or {}.
func unit_shadow(feet: Vector2) -> Dictionary:
	if not active() or not def.unit_shadows:
		return {}
	var best := {}
	var best_s := def.unit_shadow_min_energy
	for ml in _map_lights:
		var l: PointLight2D = ml.node
		_consider(feet, ml.ground, l.energy, radius_px(ml.kind), best, best_s)
		if best.has("strength") and best.strength > best_s:
			best_s = best.strength
	var kind := def.kind(def.fire_kind)
	if kind != null:
		for fp in fire_points:
			_consider(feet, fp.ground, float(fp.get("energy", 0.0)), radius_px(kind), best, best_s)
			if best.has("strength") and best.strength > best_s:
				best_s = best.strength
	return best


func _consider(feet: Vector2, ground: Vector2, energy: float, radius: float, best: Dictionary, floor_s: float) -> void:
	var d := (feet - ground) * Vector2(1.0, 1.0 / maxf(0.1, def.light_squash))
	var dist := d.length()
	if dist >= radius or dist < 2.0:
		return
	var k := 1.0 - dist / radius
	var s := energy * k * k
	if s > floor_s:
		best["dir"] = (feet - ground).normalized()
		best["strength"] = s


# --- Normal maps ------------------------------------------------------------------

static var _wrapped := {} # texture -> CanvasTexture (or the texture itself)


## `tex` with its normal map (a `<name>_n.png` beside it) when normal maps are on, else
## `tex` itself. Godot lights a picture with a normal map by its angle to the light and
## one without at full strength, so on a lit map every picture gets one: art without its
## own map gets a flat one (a single pixel facing straight up), and only the bumps differ.
## Cached.
static func with_normals(tex: Texture2D) -> Texture2D:
	if tex == null or not (normal_maps and enabled) or tex is CanvasTexture:
		return tex
	if _wrapped.has(tex):
		return _wrapped[tex]
	var ct := CanvasTexture.new()
	ct.diffuse_texture = tex
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var path := tex.resource_path
	var n_path := path.get_basename() + "_n.png" if path.ends_with(".png") else ""
	ct.normal_texture = load(n_path) if n_path != "" and ResourceLoader.exists(n_path) else _flat_normal()
	_wrapped[tex] = ct
	return ct


static var _flat: ImageTexture


static func _flat_normal() -> Texture2D:
	if _flat == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.set_pixel(0, 0, Color(0.5, 0.5, 1.0, 1.0))
		_flat = ImageTexture.create_from_image(img)
	return _flat


func _make_light_texture() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = LIGHT_TEX_SIZE
	tex.height = LIGHT_TEX_SIZE
	return tex
