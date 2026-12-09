class_name FireEffects
extends RefCounted
## The fire effects on screen (fire physics): owned by WorldView like the water ropes.
## Starts effects, steps them on the GPU fluid (FireSim) at 60 steps per second of
## game time, and hands WorldView one item per tile diagonal of each effect's window
## (its band of fire), filed under a tile of that diagonal so walls and units in front
## of it cover it in the back-to-front pass.

var sim: FireSim
var effects: Array[FireEffect] = []
## The air (air physics): stepped here at 60 per second of game time; each stepping window
## gets the fronts and elements that reach it.
var air := AirField.new()
var air_rules: AirRulesDef = load("res://content/rules/air_rules.tres")
## The air's droplets, mist, steam, dust, feathers, wisps and wind streaks.
var air_parts := AirParticles.new(air_rules)
## The player looking (their hero's actor id): flames are their side's or hostile to them.
var viewer_id := -1

## CPU time (µs) the fire's GDScript side took this frame (syncing zones, stepping the
## looks, uploading their sources), and the most windows in use at once: for benches.
static var cpu_us := 0
## The air's share of cpu_us (its step, particles and looks), µs.
static var air_us := 0
## Where the air's time went last frame (µs): field step, particles, fire hooks, packing.
static var prof := {"field": 0, "parts": 0, "on_fire": 0, "pack": 0}
static var windows_peak := 0
## Looks that found every window taken (and were skipped).
static var dropped := 0

## Low graphics: no fluid fire; burning zones keep the old flame sprites (FxPainter).
static var low_graphics := false

## Ground zones that burn (by the ability that made them) and how their fire looks:
## spread speed (cells/s) and flame height (px). Inferno and Fireball use their own
## look's settings. The host owns which tiles burn and until when; this is the look.
## Zones laid along a path: lit on every tile at once (Flame Dash: the fire starts under
## the hero's feet and catches all along the dash, 2026-11-28), not from their middle.
## Zones that catch on every tile at once: a trail, and Inferno on release (2026-12-01).
const TRAIL_LOOKS := [&"F05", &"F16"]
const GROUND_LOOKS := {
	&"F05": {"gspread": 12.0, "gh": 7.0},        # Flame Dash's trail
	&"F08": {"gspread": 14.0, "gh": 10.0},       # Burning Ground
	&"F16": {},                                  # Inferno (its look)
	&"F07": {},                                  # Fireball (its look)
	&"F18": {},                                  # Combustion Blast (its look)
	&"F15": {},                                  # Phoenix Kick's fire drops (its look)
	&"F11": {},                                  # Jet Propulsion's splash (its look)
	&"sunfire_breath": {"gspread": 16.0, "gh": 10.0},
	&"searing_dive": {"gspread": 14.0, "gh": 9.0},
	&"ember_trail": {"gspread": 10.0, "gh": 6.0},
}
## Char fades in 30 s on grass, plants and wood, in 5 s on everything else (stone,
## earth). Seconds.
const CHAR_FADE_LONG := 30.0
const CHAR_FADE_SHORT := 5.0
const LONG_FADE_TERRAINS := ["grass", "meadow", "dark_grass", "dense_grass", "tall_grass", "bush", "steppe",
		"steppe_dry", "roof_thatch"]
const WOOD_PROPS := ["logs", "stump"]
## Plants that burn away, and grow back a minute after the fire.
const REGROW_TERRAINS := ["tall_grass", "dense_grass"]
const REGROW_PROPS := ["flowers", "weeds"]
const REGROW_SECONDS := 60.0
## Burnt plants: tile -> when they grow back (host clock).
var burnt := {}
var _zones_seen := {}
## Air abilities pushing the fire's air: [{"from", "to", "left"}] (steps left).
var _gusts: Array = []
## The host's Air areas that live on (session.air_areas(), set each frame by the view).
var air_areas: Array = []
## Every unit, from the last advance() (the Air looks follow them).
var _actors: Array = []
## Each gliding hero's puff state (AirKinds.glide_step), by actor id.
var _glide_st := {}
## The host's time now (set with air_areas), for areas already running when we saw them.
var now := 0.0
## The live areas that have their look, by area id; casts seen ("kind:caster" -> our time).
var _area_looks := {}
var _area_casts := {}
const AREA_ABILITY := {"tornado": &"A10", "hurricane": &"A15", "storm_front": &"A17", "pressure_lock": &"A18"}
## Water for the fire this frame (WaterRopes.water_points).
var water: Array = []
## Extra water for benches and tests (kept; added to `water`).
var extra_water: Array = []
## Rain and spray from the air that reached flame this frame (air physics).
var _air_water: Array = []


## `parent` hosts the GPU passes (WorldView).
func attach(parent: Node) -> void:
	sim = FireSim.new()
	sim.name = "FireSim"
	parent.add_child(sim)
	sim.set_air_rules(air_rules.shader_params())


## Starts `look` for a caster at world point `pos` (ground height `h`) aiming at
## world point `at`, at this Fire Mastery. Returns null when every slot is taken.
func start(look: FireLookDef, caster_id: int, pos: Vector2, h: float, at: Vector2, mastery: float) -> FireEffect:
	if sim == null:
		return null
	var slot := _alloc(look.time_scale)
	if slot < 0:
		dropped += 1
		return null
	var e := FireEffect.new()
	e.look = look
	e.p = look.settings(mastery)
	e.slot = slot
	e.caster_id = caster_id
	var dir := (at - pos)
	if dir.length() < 0.01:
		dir = Vector2.RIGHT
	e.origin = FireEffect.place_origin(pos, dir)
	if look.kind in ["wheel", "jet"]:
		# A full ring round the hero: the window is centred on them (2026-11-28) and
		# follows them as drawn (2026-11-29). Jet Propulsion's flames too (2026-11-30):
		# its window stayed where the hero took off, so flying a few tiles away took the
		# flames at the feet out of it (they showed only sometimes).
		e.origin = Vector2i(roundi(pos.x - 3.5), roundi(pos.y - 3.5))
		e.follows = true
		e.cast_pos = pos
	if look.kind == "inferno":
		# Centred on its circle (2026-12-01): round the hero the window sat to one side and
		# cut the circle off.
		e.origin = Vector2i(roundi(at.x - 3.5), roundi(at.y - 3.5))
	if look.kind == "combust":
		# Its explosion is at the target, up to 12 tiles off (its beam is drawn in code):
		# the window is centred there, or a far explosion fell outside it (2026-11-28).
		e.origin = Vector2i(roundi(at.x - 3.5), roundi(at.y - 3.5))
	e.mastery = mastery
	e.place_dir = dir.normalized()
	e.base_h = h
	e.hero = e.to_local(pos)
	e.start = e.hero
	e.tg = e.to_local(at)
	e.aim = atan2(dir.y, dir.x)
	e.aim_t = e.aim
	if look.kind == "combo":
		e.p_punch = (load("res://content/effects/fire/F01.tres") as FireLookDef).settings(mastery)
		e.p_kick = (load("res://content/effects/fire/F02.tres") as FireLookDef).settings(mastery)
	if look.kind == "jet":
		# Flies while its button is held (2026-11-30): the flames last until the flight
		# ends (_end_jet), not a fixed 3 s.
		e.p["jdur"] = JET_MAX_SECONDS
	e.done_after = FireKinds.length(e)
	effects.append(e)
	return e


## The longest a held Jet Propulsion's flames run without the flight ending.
const JET_MAX_SECONDS := 600.0
## A jet whose flight buff hasn't reached this client by then had none (refused, or over).
const JET_WAIT_STEPS := 60


## A hero already flying when this view began (2026-12-01, user: crossing into another map
## with Jet Propulsion on kept the flight but lost its flames; also a player arriving
## late): the jet's flames start again under them.
func _late_jets(actors: Array) -> void:
	if low_graphics:
		return
	for a in actors:
		if not a.alive or not a.buffs.ids().has(&"jet_propulsion"):
			continue
		var has := false
		for e in effects:
			if e.caster_id == a.id and e.look.kind == "jet":
				has = true
				break
		if has:
			continue
		var m := Mastery.total(a, "Fire", now) if a is Hero else 0.0
		var e := start(look_of(&"F11"), a.id, a.move.pos, a.move.ground_h, a.move.pos + a.facing_vector(), m)
		if e != null:
			e.set_meta("flew", true)
			if _grid != null:
				set_walls(e, _grid)


## Jet Propulsion's flames: once the caster's flight is over (let go, out of mana), they
## come down as at the end of the old 3 s flight.
func _end_jet(e: FireEffect, a: Actor) -> void:
	if float(e.p.jdur) < JET_MAX_SECONDS:
		return # already ending
	var up := a.buffs.ids().has(&"jet_propulsion")
	if up:
		e.set_meta("flew", true)
	if up or (not e.has_meta("flew") and e.ct < JET_WAIT_STEPS):
		return
	e.p["jdur"] = e.ct / 60.0
	e.done_after = FireKinds.length(e)


static var _has_look := {}
var _viewer: Actor # the local hero, from the last advance
var _grid: GridModel # the map's grid, for windows started mid-way (a stream turning)


## Whether the fire physics draws this ability (then its old sprite effects are skipped,
## unless on low graphics).
static func draws(id: StringName) -> bool:
	if low_graphics:
		return false
	if not _has_look.has(id):
		_has_look[id] = ResourceLoader.exists("res://content/effects/fire/%s.tres" % id) or AirKinds.has(id)
	return _has_look[id]


## How high (art px) a fire look lifts this unit as drawn: Jet Propulsion's flight and
## Phoenix Kick's leap. Look only: the host's unit stays on its ground.
func lift_px(actor_id: int) -> float:
	for e in effects:
		if e.caster_id == actor_id and e.hz > 0.0 and e.look.kind in ["jet", "phoenix"]:
			return e.hz * (sim.height_scale if sim != null else 1.0)
	return 0.0


## The look of an ability (content/effects/fire/<id>.tres), or null.
static func look_of(id: StringName) -> FireLookDef:
	var path := "res://content/effects/fire/%s.tres" % id
	return load(path) if ResourceLoader.exists(path) else null


## A Fire ability went off on the host ("cast" with "fire": WorldSim._add_fire_look):
## start its look on this player's GPU.
func start_from_event(ev: Dictionary, abilities: Dictionary, grid: GridModel) -> FireEffect:
	if low_graphics:
		return null
	var look := look_of(StringName(ev.get("ability", "")))
	if look == null:
		return null
	var e := start(look, int(ev.get("source", -1)), Vector2(ev.from), float(ev.get("h", 0.0)), Vector2(ev.to), float(ev.get("mastery", 0.0)))
	if e == null:
		return null
	e.target_id = int(ev.get("target", -1))
	var ab: AbilityDef = abilities.get(StringName(ev.get("ability", "")))
	# A held area let go early is that much smaller (2026-11-30: Flame Wheel, Inferno).
	var size := clampf(float(ev.get("size", 1.0)), 0.05, 1.0)
	if size < 1.0:
		for key in ["frad", "irad"]:
			if e.p.has(key):
				e.p[key] = float(e.p[key]) * size
	if look.kind == "wheel" and ab != null and ab.hitbox != null and ab.hitbox.radius > 0.0:
		# The ring is drawn the size of the damage area (2026-11-30, user): its flames burn
		# from wrad out about frad, so the ring sits frad inside the hit circle's edge.
		FireEffects.size_wheel(e.p, ab.hitbox.radius, size)
	if ev.has("land"):
		e.set_meta("land", Vector2(ev.land)) # Phoenix Kick: where the leap really lands
	if look.kind == "breathfire" and ab != null and ab.channel_seconds > 0.0:
		# Held (2026-11-30): it breathes while the channel flows, turning with its aim.
		e.hold_steps = roundi(ab.channel_seconds * 60.0 * look.time_scale)
		e.done_after = e.hold_steps + 50
	if look.kind == "stream":
		var secs := ab.channel_seconds if ab != null and ab.channel_seconds > 0.0 else 2.0
		e.hold_steps = roundi(secs * 60.0 * look.time_scale)
		e.done_after = e.hold_steps
	set_walls(e, grid)
	return e


## Burning zones from the host: each gets the ground fire in a window holding its tiles
## (a window already there takes it when they fit). Returns the tiles whose plants just
## burnt or grew back (WorldView redraws them).
func sync_ground(zones: Array, now: float, grid: GridModel, zone: ZoneDef) -> Array:
	_grid = grid
	var changed := []
	if sim == null:
		return changed
	for z in zones:
		var ab := StringName(z.get("ability", ""))
		if not GROUND_LOOKS.has(ab) or low_graphics:
			continue
		var tiles: Array = z.get("tiles", [])
		if tiles.is_empty():
			continue
		var key := "%s|%s|%s|%s" % [z.get("source", -1), ab, z.get("until", 0.0), tiles[0]]
		if _zones_seen.has(key):
			continue
		_zones_seen[key] = float(z.until)
		var e := _ground_window(tiles, ab, grid, zone)
		if e == null:
			continue
		e.ground = true
		for t in tiles:
			e.ground_until[t] = maxf(float(e.ground_until.get(t, 0.0)), float(z.until))
			# An ability's own window lays its fuel itself (its ragged patches): the zone only
			# says where and until when. A plain burning zone is fueled tile by tile.
			if e.look.kind == "ground":
				e.ground_new.append(t)
			if zone != null and _plant_burns(zone, t):
				if not burnt.has(t):
					changed.append(t)
				burnt[t] = maxf(float(burnt.get(t, 0.0)), float(z.until) + REGROW_SECONDS)
		if TRAIL_LOOKS.has(ab):
			e.ground_light.append_array(tiles) # a trail catches on every tile it crossed, from where it started
		else:
			e.ground_light.append(_middle(tiles))
		e.done_after = maxi(e.done_after, e.ct + int((float(z.until) - now) * 60.0) + 60)
		e.tail_steps = maxi(e.tail_steps, int((CHAR_FADE_LONG + 3.0) * 60.0))
	for t in burnt.keys():
		if now >= float(burnt[t]):
			burnt.erase(t)
			changed.append(t)
	for k in _zones_seen.keys():
		if now > float(_zones_seen[k]) + 5.0:
			_zones_seen.erase(k)
	for e in effects:
		e.now = now
	return changed


static func _plant_burns(zone: ZoneDef, t: Vector2i) -> bool:
	return zone.terrain_at(t) in REGROW_TERRAINS or zone.prop_at(t) in REGROW_PROPS


## The tile in the middle of a set (the one nearest its centre): where the fire is lit.
static func _middle(tiles: Array) -> Vector2i:
	var c := Vector2.ZERO
	for t in tiles:
		c += Vector2(t)
	c /= float(tiles.size())
	var best: Vector2i = tiles[0]
	for t in tiles:
		if Vector2(t).distance_to(c) < Vector2(best).distance_to(c):
			best = t
	return best


func _ground_window(tiles: Array, ab: StringName, grid: GridModel, zone: ZoneDef) -> FireEffect:
	var lo := Vector2i(tiles[0])
	var hi := lo
	for t in tiles:
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	for e in effects:
		if e.look.kind != "ground" and e.look.id != ab:
			continue
		var a := e.origin + Vector2i(1, 1)
		var b := e.origin + Vector2i(6, 6)
		if lo.x >= a.x and lo.y >= a.y and hi.x <= b.x and hi.y <= b.y:
			return e
	var look := FireLookDef.new()
	look.id = ab
	look.kind = "ground"
	var gl: Dictionary = GROUND_LOOKS.get(ab, {})
	if gl.is_empty():
		var own: FireLookDef = load("res://content/effects/fire/%s.tres" % ab) if ResourceLoader.exists("res://content/effects/fire/%s.tres" % ab) else null
		gl = own.settings(0.0) if own != null else {}
	look.s0 = {"gspread": float(gl.get("gspread", 12.0)), "gh": float(gl.get("gh", 10.0)), "cool": 0.05, "fade": 0.03}
	look.m1 = look.s0
	var slot := _alloc(1.0)
	if slot < 0:
		dropped += 1
		return null
	var e := FireEffect.new()
	e.look = look
	e.p = look.settings(0.0)
	e.slot = slot
	e.ground = true
	var mid := (Vector2(lo) + Vector2(hi)) * 0.5
	e.origin = Vector2i(roundi(mid.x) - 3, roundi(mid.y) - 3)
	var h := 0.0
	if grid != null and grid.in_bounds(_middle(tiles)):
		h = float(grid.height_at(_middle(tiles)))
	e.base_h = h
	e.hero = Vector2(64, 64)
	e.zone = zone
	e.grid = grid
	e.tail_steps = int((CHAR_FADE_LONG + 3.0) * 60.0) # the char stays, then fades
	effects.append(e)
	set_walls(e, grid)
	return e


## An Air ability went off: its wind pushes the fire's air from `from` toward `to`.
func on_events(events: Array, abilities: Dictionary, grid: GridModel = null) -> void:
	for ev in events:
		if str(ev.get("type", "")) == "explosion":
			_boom_fireball(ev)
			continue
		if str(ev.get("type", "")) in ["cast", "cast_start"]:
			_fling_spheres(int(ev.get("source", -1)))
		if str(ev.get("type", "")) in ["cast", "cast_start"] and bool(ev.get("air", false)):
			start_air(ev)
			continue
		if str(ev.get("type", "")) in ["cast", "release"] and bool(ev.get("fire", false)) 				and StringName(ev.get("ability", "")) == &"F16":
			end_hold_inferno(int(ev.get("source", -1)))
		if str(ev.get("type", "")) == "cast_start" and bool(ev.get("fire", false)):
			start_from_event(ev, abilities, grid) # a channel: its look starts once, as it starts
			continue
		if str(ev.get("type", "")) in ["cast", "release"] and bool(ev.get("fire", false)):
			# An ability released ahead of its hit (Fire Whip) starts its look at the release.
			var ab: AbilityDef = abilities.get(StringName(ev.get("ability", "")))
			var delayed := ab != null and ab.release_delay_seconds > 0.0
			if (str(ev.type) == "release") == delayed:
				start_from_event(ev, abilities, grid)
			continue
		if str(ev.get("type", "")) != "fx" or not ev.has("from") or not ev.has("to"):
			continue
		var ab: AbilityDef = abilities.get(StringName(ev.get("ability", "")))
		if ab == null or ab.tree != "Air":
			continue
		_gusts.append({"from": Vector2(ev.from), "to": Vector2(ev.to), "left": 20})


## Inferno held (2026-12-01, user): its rain falls round the hero while the button is
## held, as wide as the hold has grown (this player's own screen: the host only hears of
## it on release); the burning starts with the cast. One per caster.
var _pre_inferno := {}


func hold_inferno(caster_id: int, pos: Vector2, h: float, radius_tiles: float, mastery: float) -> void:
	if low_graphics:
		return
	var e: FireEffect = _pre_inferno.get(caster_id)
	if e == null or not effects.has(e):
		e = start(look_of(&"F16"), caster_id, pos, h, pos, mastery)
		if e == null:
			return
		e.set_meta("pre", true)
		e.done_after = 1 << 30
		_pre_inferno[caster_id] = e
	e.tg = e.to_local(pos)
	e.p["irad"] = radius_tiles * FireEffect.CELLS_PER_TILE


## The hold is over (cast or let go): no more rain from it.
func end_hold_inferno(caster_id: int) -> void:
	var e: FireEffect = _pre_inferno.get(caster_id)
	_pre_inferno.erase(caster_id)
	if e != null and effects.has(e):
		e.set_meta("pre", false)
		e.set_meta("pre_done", true)
		e.done_after = e.ct + 1


## The host's Fireball burst where it touched the first enemy or a wall (2026-12-01, user:
## it seemed to fly through enemies, burning after the damage): the drawn fireball of that
## caster bursts there, when it gets there, not on its own reckoning.
func _boom_fireball(ev: Dictionary) -> void:
	if not ev.get("at") is Vector2:
		return
	var cid := int(ev.get("source", -1))
	for e in effects:
		if e.caster_id == cid and e.look.kind == "fireball" and not e.proj.is_empty() 				and int(e.proj.end) == 0 and not e.proj.has("boom"):
			e.proj["boom"] = e.to_local(ev.at)
			return


## An Air ability's look (air physics phase 3), from its cast event: from the caster's
## point toward the aim, at the caster's Air Mastery, sided for this viewer; what moves on
## the host (the caster, the target, Tornado) is followed through `world`.
func start_air(ev: Dictionary) -> void:
	var id := StringName(ev.get("ability", ""))
	if not AirKinds.has(id):
		return
	var cid := int(ev.get("source", -1))
	var viewer := _actor_of(viewer_id)
	var side := _side(cid, viewer, _actors)
	var caster := _actor_of(cid)
	var target := _actor_of(int(ev.get("target", -1)))
	var held := func() -> bool:
		var a := _actor_of(cid)
		return a != null and a.alive and not a.casting.is_empty() and (a.casting.ability as AbilityDef).id == id
	var aim := func() -> float:
		var a := _actor_of(cid)
		if a == null:
			return 0.0
		var p: Variant = a.casting.get("aim") if not a.casting.is_empty() else null
		if p is Vector2 and (p as Vector2).distance_to(a.move.pos) > 0.01:
			return ((p as Vector2) - a.move.pos).angle()
		return a.facing_vector().angle()
	var world := {"parts": air_parts, "target": target.id if target != null else -1,
			"foe": target != null and caster != null and target.is_hostile_to(caster), "eye": bool(ev.get("eye", false)),
			"pos": func(aid: int) -> Variant:
				var a := _actor_of(aid)
				return AirField.cell_of(a.move.pos) if a != null else null,
			"vel": func(aid: int) -> Vector2:
				var a := _actor_of(aid)
				return a.move.vel * AirField.CELLS_PER_TILE / AirField.STEPS_PER_SECOND if a != null else Vector2.ZERO,
			"entity": func(kind: String, caster_id: int) -> Dictionary:
				for en in air_areas:
					if str(en.get("kind", "")) == kind and int(en.get("caster", -1)) == caster_id:
						return en
				return {},
			"gliders": func() -> Array:
				var out := []
				for a in _actors:
					if a is Hero and a.alive and str((a as Hero).air_move.get("kind", "")) == "glide" \
							and (viewer == null or not a.is_hostile_to(viewer)):
						out.append(AirField.cell_of(a.move.pos))
				return out}
	for kind in AREA_ABILITY:
		if AREA_ABILITY[kind] == id:
			_area_casts["%s:%d" % [kind, cid]] = now
	var n0 := air.els.size()
	AirKinds.start(air, id, AirField.cell_of(Vector2(ev.get("from", Vector2.ZERO))), AirField.cell_of(Vector2(ev.get("to", Vector2.ZERO))),
			float(ev.get("mastery", 0.0)), side, held, cid, aim, world)
	# Already running (we came after its cast): its elements start that far along.
	var late := int(ev.get("late_frames", 0))
	for k in range(n0, air.els.size()):
		air.els[k].age = mini(int(air.els[k].age) + late, int(air.els[k].life) - 1)


## Areas that were up before we saw their cast (a player joining, or walking into the zone):
## their look starts from the host's area, that far along.
func _late_areas() -> void:
	var live := {}
	for en in air_areas:
		var aid := int(en.get("id", -1))
		live[aid] = true
		if _area_looks.has(aid):
			continue
		if now - float(en.get("start", now)) < 0.5:
			continue # its cast event may still be on its way
		var kind := str(en.get("kind", ""))
		var cid := int(en.get("caster", -1))
		_area_looks[aid] = true
		var key := "%s:%d" % [kind, cid]
		if not AREA_ABILITY.has(kind) or (_area_casts.has(key) and now - float(_area_casts[key]) < 2.0):
			continue # its cast started the look
		var p := Vector2(en.get("pos", Vector2.ZERO))
		var c := _actor_of(cid)
		start_air({"type": "cast", "air": true, "ability": AREA_ABILITY[kind], "source": cid,
				"from": c.move.pos if c != null else p, "to": p, "mastery": float(en.get("mastery", 0.0)),
				"eye": bool(en.get("eye", false)), "late_frames": roundi(maxf(0.0, now - float(en.get("start", now))) * 60.0)})
	for aid in _area_looks.keys():
		if not live.has(aid):
			_area_looks.erase(aid)


## The bench's startCast: its caster's next cast flings an Air Sphere's catch (fire and
## mist) out all round, and the sphere goes a second later.
func _fling_spheres(caster_id: int) -> void:
	if caster_id < 0:
		return
	for el in air.els:
		if str(el.vis) == "sphere" and int(el.get("caster", -1)) == caster_id and int(el.age) > 0 \
				and AirField.amp(el) > 0.0 and int(el.get("fling", 0)) <= 0:
			el.fling = 45
			el.life = mini(int(el.life), int(el.age) + 60)


func _actor_of(id: int) -> Actor:
	if id < 0:
		return null
	for a in _actors:
		if a.id == id:
			return a
	return null


## Air Step and Weightless: every gliding hero puffs (AirKinds.glide_step).
func _glides(viewer: Actor) -> void:
	var seen := {}
	for a in _actors:
		if not (a is Hero) or not a.alive:
			continue
		var am: Dictionary = (a as Hero).air_move
		if str(am.get("kind", "")) != "glide":
			continue
		seen[a.id] = true
		var st: Dictionary = _glide_st.get(a.id, {})
		_glide_st[a.id] = st
		var side := _side(a.id, viewer, _actors)
		AirKinds.glide_step(air, air_parts, AirField.cell_of(a.move.pos), a.move.vel * AirField.CELLS_PER_TILE / AirField.STEPS_PER_SECOND,
				am.get("P", {}), st, side)
	for id in _glide_st.keys():
		if not seen.has(id):
			_glide_st.erase(id)


## This step's air and water on the effect: gusts push its air along their line;
## water in the air cools flame cells, water on the ground puts the fire out there.
func _hooks(e: FireEffect) -> void:
	for g in _gusts:
		var a := e.to_local(g.from)
		var b := e.to_local(g.to)
		var d := b - a
		if d.length() < 0.5:
			continue
		var dir := d.normalized()
		var n := clampi(int(d.length() / 16.0) + 1, 1, 6)
		for i in n:
			var c := a + d * (float(i) + 0.5) / float(n)
			if c.x < -10 or c.y < -10 or c.x > FireSim.SW + 10 or c.y > FireSim.SW + 10:
				continue
			sim.air(e.slot, c.x, c.y, 10.0, 2, 0.06, dir.x, dir.y)
	var k := 0
	for w in water + extra_water + _air_water:
		var lp := e.to_local(w.pos)
		if lp.x < 0 or lp.y < 0 or lp.x >= FireSim.SW or lp.y >= FireSim.SW:
			continue
		if bool(w.ground):
			sim.water_ground(e.slot, lp.x, lp.y, 3.0)
		else:
			sim.water_air(e.slot, lp.x, lp.y, 2.5, 0.35)
		k += 1
		if k >= 12:
			break


## Walls for a new effect: tiles of its window that rise more than a level above its
## ground, block sight, or don't exist.
func set_walls(e: FireEffect, grid: GridModel) -> void:
	var solid := []
	solid.resize(64)
	for ty in 8:
		for tx in 8:
			var t := e.origin + Vector2i(tx, ty)
			var s := false
			if grid != null:
				s = not grid.in_bounds(t) or not grid.has_tile(t) or grid.blocks_sight(t) \
						or float(grid.height_at(t)) > e.base_h + 1.0
			solid[ty * 8 + tx] = s
	sim.set_wall_tiles(e.slot, solid)


## A window for a new look. With all of them taken, a new cast takes the window of a
## look that has stopped emitting and is only burning out (2026-12-04, user: casts
## whose look never showed): an ability's own look before the burnt ground's char,
## the one furthest into its fade first. -1 only when every look still emits.
func _alloc(rate: float) -> int:
	var slot := sim.alloc(rate)
	if slot >= 0:
		return slot
	var best: FireEffect = null
	for e in effects:
		if e.ct <= e.done_after:
			continue
		if best == null or (best.ground and not e.ground) 				or (best.ground == e.ground and e.ct - e.done_after > best.ct - best.done_after):
			best = e
	if best == null:
		return -1
	sim.release(best.slot)
	effects.erase(best)
	evicted += 1
	return sim.alloc(rate)


## Looks whose fading tail gave its window to a new cast (see _alloc).
static var evicted := 0


## Ends every effect at once.
func clear() -> void:
	for e in effects:
		sim.release(e.slot)
	effects.clear()
	_zones_seen.clear()


## Steps every effect that is due (dt: game time) and renders the passes.
## `actors`: every unit, for the bodies fire flows around.
func advance(dt: float, actors: Array) -> void:
	if sim == null:
		return
	var t0 := Time.get_ticks_usec()
	_actors = actors
	_late_areas()
	_late_jets(actors)
	var ta := Time.get_ticks_usec()
	var air_steps := air.advance(dt)
	prof.field = Time.get_ticks_usec() - ta
	if air_steps > 0:
		air_parts.units = _air_units(actors)
		var vw: Actor = null
		for a in actors:
			if a.id == viewer_id:
				vw = a
		_glides(vw)
	var tp := Time.get_ticks_usec()
	for i in air_steps:
		air_parts.step(air, _burning)
	prof.parts = Time.get_ticks_usec() - tp
	_air_water.clear()
	for c in air_parts.on_fire:
		_air_water.append({"pos": AirField.world_of(c), "ground": false})
	tp = Time.get_ticks_usec()
	if air_steps > 0 and not air.is_empty():
		_air_on_fire()
	prof.on_fire = Time.get_ticks_usec() - tp
	air_us = Time.get_ticks_usec() - ta
	var viewer: Actor = null
	for a in actors:
		if a.id == viewer_id:
			viewer = a
	_viewer = viewer
	_actors = actors
	for e in effects.duplicate():
		# an effect waits past its tail while its flames still burn (up to a cap), so a fire that
		# burns long isn't cut off (fire-splashback, 2026-12)
		if e.finished() and (e.ground or e.past_cap() or not sim.flames_left(e.slot)):
			sim.release(e.slot)
			effects.erase(e)
			continue
		if sim.due(e.slot, dt) > 0:
			e.owner = e.side_fixed if e.side_fixed != 0.0 else _side(e.caster_id, viewer, actors)
			_follow(e, actors)
			_keep_in_window(e)
			var tk := Time.get_ticks_usec()
			var pk := air.pack(Vector2(e.origin) + e.follow, FireSim.MAX_AIR)
			prof.pack = Time.get_ticks_usec() - tk
			sim.set_air(e.slot, pk.items)
			e.air_special = int(pk.special)
			e.push = _push_for(e, actors)
			e.vortex = _has_vis(e, "vortex")
			e.units = _units(e, actors, viewer)
			sim.set_units(e.slot, e.units)
			_hooks(e)
			e.step(sim)
	for g in _gusts:
		g.left -= 1
	_gusts = _gusts.filter(func(g): return g.left > 0)
	sim.run()
	cpu_us = Time.get_ticks_usec() - t0
	windows_peak = maxi(windows_peak, effects.size())


## The units the air's particles know (mist heals, torn water flies): world cells and side.
func _air_units(actors: Array) -> Array:
	var viewer: Actor = null
	for a in actors:
		if a.id == viewer_id:
			viewer = a
	var out := []
	for a in actors:
		if not a.alive:
			continue
		var side := 1.0
		if viewer != null and a != viewer and a.is_hostile_to(viewer):
			side = -1.0
		out.append({"id": a.id, "pos": AirField.cell_of(a.move.pos), "side": side, "z": 0.0})
	return out


## Points along an effect's flame (world cells): its caster, along its aim, and its target.
func _flame_points(e: FireEffect) -> Array:
	var out := []
	var dir := Vector2(cos(e.aim), sin(e.aim))
	for k in range(0, 96, 8):
		out.append(AirField.cell_of(e.to_world(e.hero + dir * float(k)) + e.follow))
	out.append(AirField.cell_of(e.to_world(e.tg) + e.follow))
	return out


## What the air does to the fire as a whole each step (the bench's ampT and lift heat):
## ally fire the wind touches is heated for heat_time; a lift (Updraft, Tornado, the eye)
## with ally fire inside it lights up (a Tornado becomes a fire tornado for good).
func _air_on_fire() -> void:
	var lifts := air.els.filter(func(el): return str(el.vis) in ["updraft", "tornado", "eye"] and AirField.amp(el) > 0.0)
	for el in lifts:
		el.lit = bool(el.get("fire", false))
	for e in effects:
		if e.ground:
			continue
		var pts := _flame_points(e)
		var touched := false
		for c in pts:
			var a := air.sample(c)
			if float(a.side) * e.owner > 0.0 and (a.w.length() > 0.15 or float(a.spin) > 0.4):
				touched = true
				break
		if touched:
			e.heated_until = air.frame + int(air_rules.heat_time * 60.0)
		e.heated_by_air = air_rules.heat_amt if air.frame < e.heated_until else 0.0
		for el in lifts:
			if float(el.side) * e.owner <= 0.0:
				continue
			var n := 0
			for c in pts:
				if c.distance_to(Vector2(el.x, el.y)) < float(el.rc) * 2.5:
					n += 1
			if n >= 2:
				el.lit = true
				if str(el.vis) == "tornado":
					el.fire = true # ally fire caught in it: a fire tornado


## The push this window feels (air physics phase 2): the newest push still turning flame,
## with its target (picked as the bench's pickTarget), in the window's local cells. With no
## live push, turned flame keeps flying at the last target.
func _push_for(e: FireEffect, actors: Array) -> Dictionary:
	var by_id := {}
	for a in actors:
		by_id[a.id] = a
	var live: Dictionary = {}
	for q in air.pushes:
		if air.push_live(q, int(air_rules.turn_win)):
			live = q
	var out := {}
	if live.is_empty():
		if e.push.has("target_id"):
			var t: Actor = by_id.get(int(e.push.target_id))
			if t != null and t.alive:
				out = {"mode": 0.0, "side": e.push.get("side", 1.0), "target_id": t.id, "target": e.to_local(t.move.pos),
						"staggered": is_staggered(t, now_of(t))}
		return out
	var caster: Actor = by_id.get(int(live.caster_id))
	var ang: float = float(live.angle)
	var aim: Callable = live.aim
	if aim.is_valid():
		ang = float(aim.call())
	var from_w: Vector2 = AirField.world_of(live.from) if caster == null else caster.move.pos
	out = {"mode": float(live.mode), "side": float(live.side), "dir": Vector2(cos(ang), sin(ang)), "caster": e.to_local(from_w)}
	var t := pick_target(caster, from_w, ang, actors)
	if t != null:
		out["target_id"] = t.id
		out["target"] = e.to_local(t.move.pos)
		out["staggered"] = is_staggered(t, now_of(t))
	return out


static func now_of(_a: Actor) -> float:
	return Time.get_ticks_msec() / 1000.0


## Whether an actor is staggered by its own turned magic (the host's buff, air physics).
static func is_staggered(a: Actor, _now: float) -> bool:
	return a.buffs.ids().has(&"air_staggered")


## The bench's pickTarget: the enemy of the caster whose direction from it is closest to the
## casting angle; two within 10 degrees of each other: the nearer.
static func pick_target(caster: Actor, from: Vector2, ang: float, actors: Array) -> Actor:
	var best: Actor = null
	var ba := 9.0
	var bd := 1e9
	for a in actors:
		if not a.alive or a == caster:
			continue
		if caster != null and not a.is_hostile_to(caster):
			continue
		var d: Vector2 = a.move.pos - from
		var t := absf(wrapf(d.angle() - ang, -PI, PI))
		var dl := d.length()
		if t < ba - 0.17 or (absf(t - ba) <= 0.17 and dl < bd):
			best = a
			ba = t
			bd = dl
	return best


func _has_vis(e: FireEffect, vis: String) -> bool:
	for el in air.els:
		if str(el.vis) == vis and AirField.amp(el) > 0.0:
			var l := e.to_local(AirField.world_of(Vector2(el.x, el.y)) - e.follow)
			if l.x > -16 and l.y > -16 and l.x < FireSim.SW + 16 and l.y < FireSim.SW + 16:
				return true
	return false


## Whether a world-cell point is in a window holding flames (rain and spray steam there).
func _burning(x: float, y: float) -> bool:
	for e in effects:
		var l := e.to_local(AirField.world_of(Vector2(x, y)) - e.follow)
		if l.x >= 0.0 and l.y >= 0.0 and l.x < FireSim.SW and l.y < FireSim.SW and not e.ground:
			return true
	return false


## +1 if the caster is on the viewer's side (or unknown), -1 if hostile to the viewer.
static func _side(caster_id: int, viewer: Actor, actors: Array) -> float:
	if viewer == null or caster_id == viewer.id:
		return 1.0
	for a in actors:
		if a.id == caster_id:
			return -1.0 if a.is_hostile_to(viewer) else 1.0
	return 1.0


## The caster and the target move: the look follows them.
func _follow(e: FireEffect, actors: Array) -> void:
	for a in actors:
		if a.id == e.caster_id and a.alive and e.follows:
			e.follow = a.move.pos - e.cast_pos # the ring rides with its caster; its centre stays put in the window
			if e.look.kind == "jet":
				_end_jet(e, a)
		elif a.id == e.caster_id and a.alive:
			e.hero = e.to_local(a.move.pos)
			if e.look.kind in ["stream", "breathfire"]:
				_follow_channel(e, a)
		elif a.id == e.target_id and a.alive and e.target_id >= 0:
			e.tg = e.to_local(a.move.pos)


## Windows follow what they draw (2026-12-04, user: the breath came out of a square, and
## far-thrown fire was cut off at its edge): a stream or breath keeps its caster where the
## window was placed for its aim, a dart or fireball keeps its head 2 tiles inside. The
## window moves by whole tiles (its tile diagonals stay the world's), at most 2 a step.
const KEEP_SLACK := 12.0   ## cells the caster may drift before the window moves
const KEEP_MARGIN := 32.0  ## cells a projectile's head stays inside the window's edges
const KEEP_MAX_TILES := 2


func _keep_in_window(e: FireEffect) -> void:
	var d := Vector2i.ZERO
	match e.look.kind:
		"stream", "breathfire":
			if e.hold_steps > 0 and e.ct >= e.hold_steps:
				return # no longer flowing: what is left burns out where it is
			var dir := Vector2(cos(e.aim), sin(e.aim))
			var want := (Vector2(64, 64) - dir * 56.6).clamp(Vector2(12, 12), Vector2(116, 116))
			var dev := e.hero - want
			d = Vector2i(_tiles_for(dev.x), _tiles_for(dev.y))
		"dart", "fireball":
			if e.proj.is_empty() or int(e.proj.end) != 0:
				return
			d = Vector2i(_tiles_out(float(e.proj.x), float(e.proj.dx)), _tiles_out(float(e.proj.y), float(e.proj.dy)))
	if d == Vector2i.ZERO:
		return
	d = d.clamp(Vector2i(-KEEP_MAX_TILES, -KEEP_MAX_TILES), Vector2i(KEEP_MAX_TILES, KEEP_MAX_TILES))
	e.shift_window(sim, d)
	if _grid != null:
		set_walls(e, _grid)


## Whole tiles to move for a drift of `dev` cells past KEEP_SLACK (0 within it).
static func _tiles_for(dev: float) -> int:
	if absf(dev) <= KEEP_SLACK:
		return 0
	return int(signf(dev)) * maxi(1, roundi(absf(dev) / FireEffect.CELLS_PER_TILE))


## Whole tiles to move so a point `v` cells across the window, heading `dv`, keeps
## KEEP_MARGIN ahead of it inside the window (never back: the shot starts near a corner).
static func _tiles_out(v: float, dv: float) -> int:
	if dv < 0.0 and v < KEEP_MARGIN:
		return -ceili((KEEP_MARGIN - v) / FireEffect.CELLS_PER_TILE)
	if dv > 0.0 and v > FireSim.SW - KEEP_MARGIN:
		return ceili((v - (FireSim.SW - KEEP_MARGIN)) / FireEffect.CELLS_PER_TILE)
	return 0


## Fire Stream follows its caster's mouse while the host's channel flows (its aim is in
## the caster's cast state) and stops when the channel ends (let go, out of mana).
func _follow_channel(e: FireEffect, a: Actor) -> void:
	var c: Dictionary = a.casting
	if not c.is_empty() and c.get("ability") != null and String(c.ability.tree) == "Fire" and c.get("aim") is Vector2:
		var d: Vector2 = e.to_local(c.aim) - e.hero
		if d.length() > 0.5:
			e.aim_t = d.angle()
		e.tg = e.to_local(c.aim)
		# (Turning or walking used to hand the flow over to a new window, which made it seem
		# to come out of a square: the window follows instead, _keep_in_window.)
	elif e.ct > 30 and e.ct < e.hold_steps:
		e.hold_steps = e.ct # the channel ended early: the stream stops flowing
		e.done_after = e.ct


## The units the window's fire flows around: (x, y, radius, side) in local cells; the side
## is the viewer's (+1 theirs, -1 hostile): flame glances off units of its own side.
func _units(e: FireEffect, actors: Array, viewer: Actor = null) -> Array:
	var out := []
	for a in actors:
		if a.id == e.caster_id or not a.alive:
			continue
		var lp := e.to_local(a.move.pos - e.follow)
		if lp.x < -8 or lp.y < -8 or lp.x > FireSim.SW + 8 or lp.y > FireSim.SW + 8:
			continue
		var side := 1.0
		if viewer != null and a != viewer and a.is_hostile_to(viewer):
			side = -1.0
		out.append(Vector4(lp.x, lp.y, a.move.radius * FireEffect.UNIT_CELLS_PER_TILE, side))
	return out


## One item per tile diagonal of every effect: {"fireband", "band", "pos", "rect"}.
## `screen_of(world point, height)` gives screen positions (Iso.to_screen).
func items(grid: GridModel) -> Array:
	var out := []
	for e in effects:
		var top := Iso.to_screen(Vector2(e.origin) - Vector2(0.5, 0.5) + e.follow, e.base_h)
		var moved := Vector2i(roundi(e.follow.x), roundi(e.follow.y))
		for b in FireSim.BANDS:
			var tile := Vector2i(-1, -1)
			var i0 := clampi(b / 2, maxi(0, b - 7), mini(7, b))
			for k in 8:
				for sgn in [1, -1]:
					var i: int = i0 + int(sgn) * k
					if i < maxi(0, b - 7) or i > mini(7, b):
						continue
					var t := e.origin + moved + Vector2i(i, b - i)
					if grid == null or grid.in_bounds(t):
						tile = t
						break
				if tile.x >= 0:
					break
			if tile.x < 0:
				continue
			var off := FireSim.band_offset(b) * PixelCamera.ART_SCALE
			var rect := Rect2(top + off, Vector2(FireSim.BAND_W, FireSim.BAND_H) * PixelCamera.ART_SCALE)
			out.append({"fireband": e.slot, "band": b, "pos": Vector2(tile), "rect": rect})
			out.append({"fireparts": e, "band": b, "pos": Vector2(tile), "rect": rect, "top": top})
			if e.ground:
				var frect := Rect2(top + Vector2(-128, b * 8) * PixelCamera.ART_SCALE, Vector2(FireSim.BAND_W, FireSim.FLOOR_H) * PixelCamera.ART_SCALE)
				out.append({"firefloor": e.slot, "band": b, "pos": Vector2(tile), "rect": frect, "behind": true})
	return out


func draw(canvas: CanvasItem, item: Dictionary) -> void:
	if item.has("firefloor"):
		canvas.draw_texture_rect_region(sim.floor_texture(), item.rect, FireSim.floor_rect(int(item.firefloor), int(item.band)))
		return
	if item.has("fireparts"):
		_draw_parts(canvas, item)
		return
	canvas.draw_texture_rect_region(sim.bands_texture(), item.rect, FireSim.band_rect(int(item.fireband), int(item.band)))


# --- Particles and heads, drawn in code with the reference's ramps ------------

const RAMP := [Color8(255, 251, 230), Color8(255, 226, 122), Color8(255, 176, 48), Color8(242, 102, 28), Color8(200, 50, 26), Color8(110, 28, 22)]
const RAMP_BLUE := [Color8(244, 251, 255), Color8(191, 230, 255), Color8(108, 195, 255), Color8(47, 128, 232), Color8(29, 75, 176), Color8(20, 40, 94)]
const GOLD := [Color8(255, 246, 200), Color8(255, 224, 122), Color8(246, 192, 74), Color8(201, 138, 38)]
const BAY := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


func _ramp(q: int) -> Color:
	return (RAMP_BLUE if sim.blue_ramp else RAMP)[clampi(q, 0, 5)]


## The band a local point belongs to (its tile diagonal).
static func band_of(x: float, y: float) -> int:
	return (int(floor(x)) >> 4) + (int(floor(y)) >> 4)


## The band Combustion Blast's beam is drawn with: the caster's, kept inside the window.
## The window is centred on the target (up to 12 tiles off), so a caster more than about
## 4 tiles away stands outside it, in a band no item draws: the beam never showed.
static func beam_band(e: FireEffect) -> int:
	return clampi(band_of(e.hero.x, e.hero.y), 0, FireSim.BANDS - 1)


func _px(canvas: CanvasItem, top: Vector2, x: float, y: float, c: Color, w := 1, h := 1) -> void:
	var s := PixelCamera.ART_SCALE
	canvas.draw_rect(Rect2(top + Vector2(roundf(x), roundf(y)) * s, Vector2(w, h) * s), c)


## Screen (art px from the window's top vertex) of a local point `z` px above the floor.
func _sp(x: float, y: float, z: float) -> Vector2:
	return Vector2(x - y, (x + y) * 0.5 - z * sim.height_scale)


func _draw_parts(canvas: CanvasItem, item: Dictionary) -> void:
	var e: FireEffect = item.fireparts
	var b: int = item.band
	var top: Vector2 = item.top
	for o in e.parts:
		if band_of(o.x, o.y) != b:
			continue
		var p := _sp(o.x, o.y, o.z)
		var q := float(o.l) / float(o.L)
		match int(o.k):
			0:
				var c: Color = GOLD[mini(3, int(q * 4.0))]
				_px(canvas, top, p.x, p.y, c, 2 if q < 0.5 else 1)
			2:
				_px(canvas, top, p.x, p.y, _ramp(mini(4, 1 + int(q * 3.0))))
				_px(canvas, top, p.x, p.y - 1, _ramp(1))
			4:
				for k in 4:
					_px(canvas, top, p.x, p.y - k, _ramp(1 + k))
			_:
				var c := _ramp(mini(4, 1 + int(q * 4.0)))
				_px(canvas, top, p.x, p.y, c, 2 if (o.k == 3 and q < 0.4) else 1)
	# Fire Whip: its segments, each with the band of its middle (the reference's drawSeg)
	var wp := e.whip_pts
	var wt := maxi(1, roundi(float(e.p.get("wthick", 2.0))))
	for k in range(wp.size() - 1):
		var a: Vector3 = wp[k]
		var c: Vector3 = wp[k + 1]
		if band_of((a.x + c.x) * 0.5, (a.y + c.y) * 0.5) != b:
			continue
		var p0 := _sp(a.x, a.y, a.z)
		var p1 := _sp(c.x, c.y, c.z)
		_line(canvas, top, p0 - Vector2(0, wt >> 1), p1 - Vector2(0, wt >> 1), _ramp(3), wt + 1)
		_line(canvas, top, p0, p1, _ramp(1), maxi(1, wt - 1))
	# Combustion Blast: the first laser and the beam, from the eyes, drawn with the hero's band
	if (e.streak > 0.0 or e.beam > 0.0) and beam_band(e) == b:
		_draw_beam(canvas, top, e)
	# Inferno's warning: the dotted, blinking outline of its blocks, on the floor
	if not e.marker.is_empty(): # blinking while warned, dim while it burns
		_draw_marker(canvas, top, e, b)
	var hd := e.head
	if not hd.is_empty() and band_of(hd.x, hd.y) == b:
		var p := _sp(hd.x, hd.y, FireSim.ZC)
		if not bool(hd.get("ball", false)):
			# the dart: a short streak, hot at its tip
			var d := _sp(hd.dx, hd.dy, 0.0) - _sp(0, 0, 0)
			d = d.normalized() if d.length() > 0.0 else Vector2.RIGHT
			var size := float(hd.size)
			var L := int(3.0 + size * 2.0)
			var t := maxi(1, roundi(size / 2.0))
			for k in range(L, -1, -1):
				var w := t + 1 if k < 2 else t
				_px(canvas, top, p.x - d.x * k, p.y - d.y * k, _ramp(mini(4, int(float(k) / L * 4.0))), w, w)
		else:
			# the fireball: a ball, white at its heart; its rim dithered only at Low quality (at
			# High, as the fluid, no checker: the rim is trimmed round instead, 2026-12)
			var r := float(hd.size) + (0.5 if (e.f & 2) != 0 else 0.0)
			var n := int(ceil(r))
			var dith := FireSim.low_quality()
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					var dd := Vector2(i, j).length() / r
					if dd > 1.0:
						continue
					var X := roundi(p.x + i)
					var Y := roundi(p.y + j)
					if dith and dd > 0.8 and BAY[(X & 3) | ((Y & 3) << 2)] > 10:
						continue
					if not dith and dd > 0.93:
						continue
					_px(canvas, top, X, Y, _ramp(0 if dd < 0.35 else 1 if dd < 0.6 else 2 if dd < 0.85 else 3))



func _line(canvas: CanvasItem, top: Vector2, a: Vector2, b: Vector2, c: Color, t: int) -> void:
	var n := maxi(1, ceili(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for k in n + 1:
		var q := float(k) / n
		_px(canvas, top, roundf(a.x + (b.x - a.x) * q), roundf(a.y + (b.y - a.y) * q), c, t, t)


func _draw_beam(canvas: CanvasItem, top: Vector2, e: FireEffect) -> void:
	var a := _sp(e.hero.x, e.hero.y, 21.0 + e.hz)
	var z := _sp(e.tg.x, e.tg.y, FireKinds.ZC)
	var n := maxi(40, roundi(a.distance_to(z)))
	var st := e.streak
	var ci := 0 if st > 0.8 else 1 if st > 0.5 else 2 if st > 0.3 else 3 if st > 0.2 else 4
	for k in n + 1:
		var q := float(k) / n
		var X := roundf(a.x + (z.x - a.x) * q)
		var Y := roundf(a.y + (z.y - a.y) * q)
		if e.beam > 0.0 and q <= e.beam and q >= e.btail:
			var hd := e.beam - q < 0.06
			_px(canvas, top, X, Y, _ramp(0) if hd else _ramp(1))
			_px(canvas, top, X, Y - 1, _ramp(0) if hd else _ramp(2))
			_px(canvas, top, X, Y + 1, _ramp(3))
			continue
		if st <= 0.0 or (st < 0.5 and randf() > st * 1.8):
			continue
		_px(canvas, top, X, Y + (1.0 if randf() < 0.25 else 0.0), _ramp(0) if (q > 0.92 and st > 0.5) else _ramp(ci))


const MARK := Color8(216, 69, 44)
const MARK2 := Color8(122, 36, 24)


func _draw_marker(canvas: CanvasItem, top: Vector2, e: FireEffect, b: int) -> void:
	var t := float(e.marker.t)
	if t < 1.0 and ((e.f >> 3) & 1) == 0:
		return
	var c := MARK if t < 1.0 else MARK2
	var inside := {}
	for bc in e.blocks:
		inside[Vector2i(int(bc.x) >> 3, int(bc.y) >> 3)] = true
	for bk in inside:
		# the edges of a block that has no neighbour on that side, dotted
		var x0: int = bk.x * 8
		var y0: int = bk.y * 8
		for side in [[Vector2i(-1, 0), Vector2i(0, 0), Vector2i(0, 1)], [Vector2i(1, 0), Vector2i(8, 0), Vector2i(0, 1)],
				[Vector2i(0, -1), Vector2i(0, 0), Vector2i(1, 0)], [Vector2i(0, 1), Vector2i(0, 8), Vector2i(1, 0)]]:
			if inside.has(bk + side[0]):
				continue
			for k in 8:
				var X: int = x0 + side[1].x + side[2].x * k
				var Y: int = y0 + side[1].y + side[2].y * k
				if (X + Y) % 3 == 2 or band_of(X, Y) != b:
					continue
				var sp := _sp(X, Y, 0.0)
				_px(canvas, top, sp.x, sp.y, c)


# --- Heat haze (Overheat): rows of pixels shifted sideways over the target ----------

var _haze_nodes := {}
const HAZE_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float haze = 0.0;
uniform float t = 0.0;
uniform float px = 2.0; // screen pixels per art pixel
void fragment() {
	float r = floor(FRAGCOORD.y / px);
	float off = round(sin(r * 0.9 + t * 0.35) * haze * 1.6) * px;
	COLOR = texture(screen_tex, (FRAGCOORD.xy - vec2(off, 0.0)) * SCREEN_PIXEL_SIZE);
	if (off == 0.0) COLOR.a = 0.0;
}
"""


## Places a shimmering rect over each Overheat target (in `parent`'s canvas, above the world).
func update_haze(parent: Node2D, screen_scale: float) -> void:
	var live := {}
	for e in effects:
		if e.haze < 0.03:
			continue
		live[e] = true
		var r: ColorRect = _haze_nodes.get(e)
		if r == null:
			r = ColorRect.new()
			var m := ShaderMaterial.new()
			var sh := Shader.new()
			sh.code = HAZE_SHADER
			m.shader = sh
			r.material = m
			r.z_index = 50
			parent.add_child(r)
			_haze_nodes[e] = r
		var hw := maxf(4.0, roundf(9.0 * float(e.p.get("ohsize", 1.0))))
		var hr := maxf(8.0, roundf(30.0 * float(e.p.get("ohsize", 1.0))))
		var feet := Iso.to_screen(e.to_world(e.tg), e.base_h)
		var s := PixelCamera.ART_SCALE
		r.position = feet + Vector2(-hw, -2.0 - hr) * s
		r.size = Vector2(hw * 2.0 + 1.0, hr) * s
		(r.material as ShaderMaterial).set_shader_parameter("haze", e.haze)
		(r.material as ShaderMaterial).set_shader_parameter("t", float(e.f))
		(r.material as ShaderMaterial).set_shader_parameter("px", s * screen_scale)
	for e in _haze_nodes.keys():
		if not live.has(e):
			_haze_nodes[e].queue_free()
			_haze_nodes.erase(e)


## A ring's settings for the size it was let go at (Flame Wheel, Combustion Blast). The
## ring is drawn the size of the damage area (2026-11-30, user): its flames burn from
## wrad out about frad, so the ring sits frad inside the hit circle's edge. Thrown flames
## (`wlife`, Flame Wheel since 2026-12-05) fly on past where they start, so they start
## 15% further in, and the shorter the hold the sooner they die and the slower they fly
## (`wlife`: how much faster they cool and fade at the smallest size, 30%), so the fire
## seen matches the damage circle (measured: FIRE_ABILITY=wheel_reach in the fire bench).
static func size_wheel(p: Dictionary, radius: float, size: float) -> void:
	var edge := radius * size * 16.0 # 16 fire cells a tile
	var inset := 0.15 * edge if p.has("wlife") else 0.0
	p["wrad"] = maxf(edge - float(p.get("frad", 0.0)) - inset, 2.0)
	if p.has("wlife") and size < 1.0:
		var u := clampf((size - 0.3) / 0.7, 0.0, 1.0)
		var k := lerpf(float(p.wlife), 1.0, u)
		p["cool"] = float(p.cool) * k
		p["fade"] = float(p.fade) * k
		p["launch"] = float(p.launch) * lerpf(0.6, 1.0, u)
