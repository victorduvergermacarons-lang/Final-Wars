class_name WaterEffects
extends RefCounted
## Every Water and Ice look of the Water bench port, for WorldView: the abilities' looks
## (WaterKind, started from the host's cast events), the particles and foam, the frozen
## blocks over units, wet units' drips and tint, the wet and frozen ground (WaterGround,
## GPU) and the height-field waves (WaterWaves, GPU). Stepped 60 times a second of game
## time; items go into WorldView's back-to-front pass on the tile under them.
##
## Look only: the host decides every hit, wet tile, freeze and revive; each player builds
## the water from the events and snapshots.

const STEP := 1.0 / 60.0
const HERO_H := 34.0
const UNIT_H := 29.0

var paint := WaterPaint.new()
var parts := WaterParts.new()
var ground: WaterGround
var waves: WaterWaves
var looks: Array = []      ## WaterKind
var blocks := {}           ## actor id -> {"shape", "t", "T", "grow", "thaw", "mastery"}
var drips := {}            ## actor id -> frames to the next drip
var f := 0.0               ## the frame counter
var _acc := 0.0
var _actors := {}          ## id -> Actor (this frame)
var _grid: GridModel
var _now := 0.0
var _wet_snap := {}
var _viewer := -1
var manual := false        ## tests step _frame() themselves
var prof_us := 0           ## CPU time spent in advance() and items(), summed (profiling)
var prof_by := {}          ## look id or part -> CPU usec, summed (profiling)
## Looks a cast event starts (ability id -> script). Filled by the phases.
var kinds := {
	&"W06": WaterPulseLook,
	&"W20": WaterArmsLook,
	&"W11": WaterJetLook,
	&"W27": WaterDashLook,
	&"W19": WaterBloodLook,
	&"W17": WaterRainLook,
	&"W30": IcePunchLook,
	&"W31": FreezeLook,
	&"W32": FrostBreathLook,
	&"W25": IceSlideLook,
	&"W26": FrostRingLook,
	&"W09": FrostSpikesLook,
	&"W23": TidalLook,
	&"W29": ExtractionLook,
	&"W13": IcePrisonLook,
	&"W33": SkatingLook,
}


func attach(parent: Node) -> void:
	ground = WaterGround.new()
	ground.name = "WaterGround"
	parent.add_child(ground)
	waves = WaterWaves.new()
	waves.name = "WaterWaves"
	parent.add_child(waves)
	parts.ground_z = func(gx: float, gy: float) -> float: return ground_z(gx, gy)


## The ground's height (art px) under ground point (gx, gy).
func ground_z(gx: float, gy: float) -> float:
	if _grid == null:
		return 0.0
	var p := WaterPaint.tiles_of(Vector2(gx, gy))
	var t := Vector2i(roundi(p.x), roundi(p.y))
	return float(_grid.height_at(t)) * 8.0 if _grid.in_bounds(t) else 0.0


## A unit's feet: ground px and art-px height. `fallback`: a tile point if it is gone.
func unit_ground(id: int, fallback: Vector2) -> Vector3:
	var a: Actor = _actors.get(id)
	var p := a.move.pos if a != null else fallback
	var g := WaterPaint.ground_of(p)
	var h := float(a.move.ground_h) * 8.0 if a != null else ground_z(g.x, g.y)
	return Vector3(g.x, g.y, h)


func actor(id: int) -> Actor:
	return _actors.get(id)


func enemies_of(id: int) -> Array:
	var me: Actor = _actors.get(id)
	if me == null:
		return []
	return _actors.values().filter(func(a): return a.alive and a != me and a.is_hostile_to(me) and not (a is Npc))


func on_events(events: Array) -> void:
	for ev in events:
		var et := String(ev.get("type", ""))
		if ev.get("water", false) and (et == "cast" or et == "cast_start"):
			# An enemy's water attack borrows a hero look (AbilityDef.water_look).
			var k = kinds.get(StringName(ev.get("look", ev.get("ability", ""))))
			# Octopus Arms: a second cast adds arms to the caster's look.
			if k == WaterArmsLook:
				var mine := _look_of(&"W20", int(ev.get("source", -1)))
				if mine != null:
					(mine as WaterArmsLook).add_cast(ev)
					continue
			# Ice Skating is a toggle: one look per skater, which ends with the buff.
			if k == SkatingLook and _look_of(&"W33", int(ev.get("source", -1))) != null:
				continue
			if k != null:
				var look: WaterKind = k.new()
				look.setup(self, ev)
				look.begin()
				looks.append(look)
		elif et == "water_state":
			_on_state(ev)
		elif et == "water_arm":
			var arms := _look_of(&"W20", int(ev.get("source", -1)))
			if arms != null:
				(arms as WaterArmsLook).on_arm(ev)
		elif et == "water_arms_end":
			var arms := _look_of(&"W20", int(ev.get("source", -1)))
			if arms != null:
				(arms as WaterArmsLook).end_all()
		elif et == "heal" and String(ev.get("ability", "")).begins_with("W17"):
			var a: Actor = _actors.get(int(ev.get("target", -1)))
			if a != null:
				var q := unit_ground(a.id, a.move.pos)
				parts.pluses(q.x, q.y, q.z)


## Whether `hero_id`'s stance rope gives way to one of its looks (the bench drains the rope
## for the abilities whose idle look is "none").
func hides_rope(hero_id: int) -> bool:
	for l: WaterKind in looks:
		if l.caster_id == hero_id and WaterLook.idle_look(l.id) == "none":
			return true
	return false


func _look_of(ability: StringName, caster: int) -> WaterKind:
	for l: WaterKind in looks:
		if l.id == ability and l.caster_id == caster:
			return l
	return null


func _on_state(ev: Dictionary) -> void:
	var id := int(ev.get("target", -1))
	var a: Actor = _actors.get(id)
	match String(ev.get("state", "")):
		"frozen":
			_new_block(id, float(ev.get("until", _now + 2.0)) - float(ev.get("at", _now)))
			if a != null:
				var q := unit_ground(id, a.move.pos)
				parts.sparkle(q.x, q.y, q.z + 4.0, 6, 14.0, 30.0)
		"shatter":
			if a != null:
				var q := unit_ground(id, a.move.pos)
				WaterIce.shatter(parts, q.x, q.y, q.z, _unit_h(a), float(blocks.get(id, {}).get("mastery", 0.0)))
			blocks.erase(id)
		"thaw":
			if blocks.has(id) and float(blocks[id].thaw) < 0.0:
				blocks[id].thaw = 0.0
			if a != null:
				var q := unit_ground(id, a.move.pos)
				parts.splash_at(q.x, q.y, q.z + 18.0, roundi(WaterLook.v(&"WET", "splash")), 1.2)
		"dried":
			pass


func _new_block(id: int, seconds: float, mastery := 0.0) -> void:
	var a: Actor = _actors.get(id)
	blocks[id] = {"shape": WaterIce.shape(_unit_h(a), mastery, id * 7919 + int(f)), "t": 0.0,
			"T": seconds * 60.0, "grow": maxf(1.0, roundf(WaterLook.v(&"FRZ", "grow") * 60.0)), "thaw": -1.0, "mastery": mastery}


func _unit_h(a: Actor) -> float:
	return HERO_H if a is Hero else UNIT_H


## Steps every look 60 times a second of game time.
func advance(dt: float, now: float, actors: Array, grid: GridModel, wet_snap: Dictionary, viewer_id: int) -> void:
	var t0 := Time.get_ticks_usec()
	_advance(dt, now, actors, grid, wet_snap, viewer_id)
	prof_us += Time.get_ticks_usec() - t0


func _advance(dt: float, now: float, actors: Array, grid: GridModel, wet_snap: Dictionary, viewer_id: int) -> void:
	_grid = grid
	_now = now
	_wet_snap = wet_snap
	_viewer = viewer_id
	_actors.clear()
	for a in actors:
		_actors[a.id] = a
	if manual:
		return
	_acc += dt
	var n := 0
	while _acc >= STEP and n < 8:
		_acc -= STEP
		n += 1
		_frame()
	if n == 8:
		_acc = 0.0


func _prof(key: String, t0: int) -> void:
	prof_by[key] = int(prof_by.get(key, 0)) + Time.get_ticks_usec() - t0


func _frame() -> void:
	f += 1.0
	var tp := Time.get_ticks_usec()
	parts.step()
	_prof("parts step", tp)
	var keep := []
	for look: WaterKind in looks:
		var t0 := Time.get_ticks_usec()
		if look.step():
			keep.append(look)
		_prof(String(look.id) + " step", t0)
	looks = keep
	# Frozen blocks: grow, then thaw (from the buffs too, for players who arrived late).
	for a: Actor in _actors.values():
		var frozen := a.buffs.has(&"water_frozen", _now)
		if frozen and not blocks.has(a.id):
			# Late (no frozen event yet, or a player arriving): as far grown as the buff is old.
			var left := a.buffs.remaining(&"water_frozen", _now)
			var total := WaterLook.v(&"FRZ", "dur") if WaterLook.has(&"FRZ") else 2.0
			_new_block(a.id, left)
			blocks[a.id].t = minf(blocks[a.id].grow, maxf(0.0, total - left) * 60.0)
		# Wet units drip.
		if a.buffs.has(&"water_wet", _now) and a.alive:
			var left := a.buffs.remaining(&"water_wet", _now)
			drips[a.id] = float(drips.get(a.id, 0.0)) - 1.0
			if drips[a.id] <= 0.0:
				drips[a.id] = maxf(2.0, roundf(WaterLook.v(&"WET", "drip") * 60.0 * (2.0 if left < 1.0 else 1.0) * (0.6 + parts.rnd() * 0.8)))
				var q := unit_ground(a.id, a.move.pos)
				parts.add({"k": "drop", "X": q.x + (parts.rnd() - 0.5) * 8.0, "Y": q.y + (parts.rnd() - 0.5) * 3.0,
						"z": q.z + 6.0 + parts.rnd() * 18.0, "vx": 0.0, "vy": 0.0, "vz": -0.2, "l": 0.0, "L": 40.0})
		else:
			drips.erase(a.id)
	for id in blocks.keys():
		var z: Dictionary = blocks[id]
		z.t += 1.0
		var a: Actor = _actors.get(id)
		if a == null or not a.alive:
			blocks.erase(id)
			continue
		if not a.buffs.has(&"water_frozen", _now) and float(z.thaw) < 0.0:
			z.thaw = 0.0
		if float(z.thaw) >= 0.0:
			z.thaw += 1.0
			if int(z.thaw) % 6 == 0:
				var q := unit_ground(id, a.move.pos)
				parts.add({"k": "drop", "X": q.x + (parts.rnd() - 0.5) * 16.0, "Y": q.y + (parts.rnd() - 0.5) * 6.0,
						"z": q.z + parts.rnd() * 20.0, "vx": 0.0, "vy": 0.0, "vz": 0.0, "l": 0.0, "L": 40.0})
			if z.thaw >= maxf(1.0, WaterLook.v(&"FRZ", "thaw") * 60.0):
				blocks.erase(id)


## Everything to draw this frame, for WorldView's back-to-front pass.
func items(grid: GridModel) -> Array:
	var t0 := Time.get_ticks_usec()
	var out := _items(grid)
	prof_us += Time.get_ticks_usec() - t0
	return out


func _items(grid: GridModel) -> Array:
	paint.clear()
	var out := []
	if ground != null:
		var tg := Time.get_ticks_usec()
		ground.update(_wet_snap, _now, f, grid)
		out.append_array(ground.items())
		paint.force_layer = "behind"
		ground.paint_frost(paint, parts, grid)
		paint.force_layer = ""
		_prof("ground", tg)
	# Waves on the GPU.
	var used := 0
	for look: WaterKind in looks:
		for wv in look.wave_list():
			if waves == null or used >= WaterWaves.SLOTS:
				break
			waves.set_wave(used, wv.P, float(wv.h), float(wv.done_k), look.pal(), look.op())
			used += 1
	if waves != null:
		for i in WaterWaves.SLOTS:
			if i < used:
				if not waves._slots[i].used:
					waves.alloc_at(i)
			elif waves._slots[i].used:
				waves.release(i)
		out.append_array(waves.items(grid))
	for look: WaterKind in looks:
		var t1 := Time.get_ticks_usec()
		look.paint(paint)
		_prof(String(look.id) + " paint", t1)
	# Frozen blocks: the back faint behind the unit, the front over it.
	var tb := Time.get_ticks_usec()
	for id in blocks:
		var a: Actor = _actors.get(id)
		if a == null:
			continue
		var q := unit_ground(id, a.move.pos)
		var sp := WaterPaint.scr(q.x, q.y, q.z)
		paint.force_layer = "behind"
		paint.at(q.x, q.y)
		WaterIce.paint_block(paint, blocks[id], sp.x, sp.y, "back", float(blocks[id].mastery))
		paint.force_layer = "front"
		paint.at(q.x, q.y)
		WaterIce.paint_block(paint, blocks[id], sp.x, sp.y, "front", float(blocks[id].mastery))
		paint.force_layer = ""
	_prof("blocks", tb)
	var tpp := Time.get_ticks_usec()
	parts.paint(paint, WaterPal.water("", 0.0, f), 3.0)
	_prof("parts paint", tpp)
	for b in paint.buckets.values():
		out.append({"wpaint": b, "pos": b.pos, "behind": b.behind})
	return out


func draw(canvas: CanvasItem, item: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	_draw_item(canvas, item)
	_prof("draw", t0)
	prof_us += Time.get_ticks_usec() - t0


func _draw_item(canvas: CanvasItem, item: Dictionary) -> void:
	if item.has("wpaint"):
		WaterPaint.draw(canvas, item.wpaint)
	elif item.has("wwave"):
		waves.draw(canvas, item)
	elif item.has("wtile"):
		ground.draw(canvas, item)


func rect_of(item: Dictionary) -> Rect2:
	if item.has("wpaint"):
		return WaterPaint.rect_of(item.wpaint)
	return item.rect


## How a unit is tinted (the bench's unitColor, as a multiply): Wet darkens toward the
## water's deep blue by WET "sheen"; Frozen lightens is drawn as the block's front faces.
func unit_modulate(a: Actor) -> Color:
	if a != null and (a.buffs.has(&"water_bloodbent", _now) or a.buffs.has(&"water_blood_slow", _now)):
		var tk := WaterLook.v(&"W19", "tint")
		return Color.WHITE.lerp(Color(1.0, 0.35, 0.38), tk)
	if a == null or not a.buffs.has(&"water_wet", _now):
		return Color.WHITE
	var k := minf(1.0, a.buffs.remaining(&"water_wet", _now) / 0.5) * WaterLook.v(&"WET", "sheen") * WaterLook.op(&"WET")
	return Color.WHITE.lerp(Color(0.55, 0.66, 0.82), clampf(k / 0.32, 0.0, 1.0))
