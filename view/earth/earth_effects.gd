class_name EarthEffects
extends RefCounted
## The Earth abilities' looks (earth bench, 2026-12-05) in the world view: the
## shared EarthSim, the abilities playing (EarthKind), and the GPU pictures they are
## drawn from (EarthAtlas for rocks, chunks, puffs and plates; EarthCracksView for
## cracks). Started from the host's events (holds and casts carry the look's data:
## `earth` on the event, WorldSim._add_earth_look), stepped 60 times a second of
## game time, each player's own. Gameplay is the host's.

const LOOK_PATH := "res://content/effects/earth/%s.tres"
const KINDS := {
	"crush": preload("res://view/earth/kinds/earth_crush.gd"),
	"boulder": preload("res://view/earth/kinds/earth_boulder.gd"),
	"fist": preload("res://view/earth/kinds/earth_fist.gd"),
	"slide": preload("res://view/earth/kinds/earth_slide.gd"),
	"throw": preload("res://view/earth/kinds/earth_throw.gd"),
	"stomp": preload("res://view/earth/kinds/earth_stomp.gd"),
	"pillar": preload("res://view/earth/kinds/earth_pillar.gd"),
	"quake": preload("res://view/earth/kinds/earth_quake.gd"),
	"leap": preload("res://view/earth/kinds/earth_leap.gd"),
	"sink": preload("res://view/earth/kinds/earth_sink.gd"),
	"blast": preload("res://view/earth/kinds/earth_blast.gd"),
	"unbreak": preload("res://view/earth/kinds/earth_unbreak.gd"),
}
## Host events the looks follow besides their own: a punched pillar sliding
## (pillar_slide, then terrain per tile, pushed when it crashes), pillars coming down.
## Damage cracks a stone-skinned hero's top band (StoneSkin).
## A taunt by an Earth ability (Seismic Stomp) puts a red "!" over the enemy.
const FOLLOWED := ["hold_end", "pillar_slide", "terrain", "terrain_end", "pushed", "damage", "taunt"]

var sim := EarthSim.new()
## Stone Skin and Unbreakable on the heroes.
var stone := StoneSkin.new(sim)
var atlas: EarthAtlas
var cracks_view: EarthCracksView
var kinds: Array = [] # EarthKind
var _acc := 0.0
var _items: Array = []
var _looks := {}
## Actors by id this frame (kinds follow their caster or target).
var actors := {}
## Enemies an Earth taunt holds: id -> frames left (the red "!", WorldView).
var taunted := {}
## Low graphics: no outer heave ring, no crest chunks.
var low := false
## Stepped by hand (benches): the world view leaves the stepping to them.
var manual := false


## `parent` hosts the GPU pictures (WorldView).
func attach(parent: Node) -> void:
	atlas = EarthAtlas.new()
	atlas.name = "EarthAtlasHost"
	parent.add_child(atlas)
	cracks_view = EarthCracksView.new()
	cracks_view.name = "EarthCracksHost"
	parent.add_child(cracks_view)


func set_grid(grid: GridModel) -> void:
	sim.grid = grid


## The look of an ability (content/effects/earth/<id>.tres), or null.
func look(id: StringName) -> EarthLookDef:
	if not _looks.has(id):
		var path := LOOK_PATH % id
		_looks[id] = load(path) if ResourceLoader.exists(path) else null
	return _looks[id]


static func has_look(id: StringName) -> bool:
	return ResourceLoader.exists(LOOK_PATH % id)


## Starts the look an event carries (`earth` on a hold or cast event), or hands a
## cast to the hold it ends.
func on_event(e: Dictionary) -> void:
	var data: Dictionary = e.get("earth", {})
	var type := str(e.get("type", ""))
	if type == "taunt":
		if has_look(StringName(str(e.get("ability", "")))):
			taunted[int(e.get("target", -1))] = roundi(float(e.get("seconds", 3.0)) * 60.0)
		return
	if type == "damage":
		var tgt := int(e.get("target", -1))
		var unbroken := false
		for k in kinds:
			if k.look.kind == "unbreak" and k.caster_id == tgt and not k.done:
				k.hit_back(actors.get(int(e.get("source", -1))))
				unbroken = true
		if not unbroken and float(e.get("amount", 1.0)) > 0.0:
			stone.hit(tgt)
		return
	if type in ["pillar_slide", "terrain", "terrain_end", "pushed"]:
		_follow(type, e)
		return
	if type == "hold_end":
		for k in kinds:
			if k.caster_id == int(e.get("source", -1)) and k.ability == StringName(str(e.get("ability", ""))) and k.rel < 0:
				if not bool(e.get("cast", false)):
					k.cancel()
		return
	if data.is_empty():
		return
	var ab := StringName(str(data.get("ability", e.get("ability", ""))))
	if type in ["cast", "release"]:
		for k in kinds:
			if k.caster_id == int(data.get("source", -1)) and k.ability == ab and k.rel < 0 and not k.done:
				k.release(data)
				return
	start(ab, data, type == "hold")


## Starts `ab`'s look from its event data; `held`: the hold began (no release yet).
func start(ab: StringName, data: Dictionary, held := false) -> EarthKind:
	var lk := look(ab)
	if lk == null or not KINDS.has(lk.kind):
		return null
	var k: EarthKind = KINDS[lk.kind].new()
	data = data.duplicate()
	data["ability"] = ab
	k.setup(self, lk, data)
	if not held:
		k.rel = 0
	kinds.append(k)
	return k


func _follow(type: String, e: Dictionary) -> void:
	var src := int(e.get("source", -1))
	match type:
		"pillar_slide":
			# The caster's last punch slid its pillar: the slide plays instead of the rock.
			for i in range(kinds.size() - 1, -1, -1):
				var k = kinds[i]
				if k.caster_id == src and k.look.kind == "fist" and k.t < 30:
					k.slide(e)
					break
			for k in kinds:
				if k.look.kind == "pillar" and k.caster_id == src and k.tile == e.get("tile"):
					k.moved_away()
		"terrain":
			if StringName(str(e.get("ability", ""))) == &"E03":
				for k in kinds:
					if k.look.kind == "slide" and k.caster_id == src and not (e.get("tiles", []) as Array).is_empty():
						k.moved(e.tiles[0])
		"terrain_end":
			for k in kinds:
				if k.look.kind == "pillar":
					k.ended(e.get("tiles", []))
		"pushed":
			if StringName(str(e.get("ability", ""))) == &"E25":
				var hit = actors.get(int(e.get("target", -1)))
				for k in kinds:
					if k.look.kind == "slide" and k.caster_id == src:
						k.crash(hit.move.pos if hit != null else Vector2(e.get("to", Vector2i.ZERO)))


## Stone Fist into a pillar: its slide look, from the punch's look.
func start_slide(fist: EarthKind, ev: Dictionary) -> EarthKind:
	var lk := look(fist.ability)
	var k: EarthKind = KINDS["slide"].new()
	var data := {"source": fist.caster_id, "ability": fist.ability, "from": EarthSim.world(fist.from),
			"to": Vector2(ev.get("tile", Vector2i.ZERO)), "mastery": fist.mastery, "seed": fist.r.seed + 1}
	k.setup(self, lk, data)
	k.rel = 0
	k.begin(ev)
	kinds.append(k)
	return k


## Art px a hero is drawn up by an Earth look (Earth Leap's arc).
func lift_px(actor_id: int) -> float:
	var out := 0.0
	for k in kinds:
		if k.has_method("lift_of"):
			out = maxf(out, k.lift_of(actor_id))
	return out


## Advances by `dt` seconds of game time (whole 60 Hz frames), then prepares this
## frame's pictures. `centre`: the tile the crack window stays round (the camera's).
## CPU microseconds the last advance took (stepping and preparing; the earth bench's
## stress run reads it).
var last_us := 0
## Of which: steps run (60 a second of game time) and the microseconds preparing the
## drawing (once a frame).
var last_steps := 0
var last_prep_us := 0


func advance(dt: float, p_actors: Array, centre: Vector2i) -> void:
	var t0 := Time.get_ticks_usec()
	actors.clear()
	for a in p_actors:
		actors[a.id] = a
	_acc += dt * 60.0
	var n := 0
	while _acc >= 1.0 and n < 8:
		_step()
		_acc -= 1.0
		n += 1
	if n == 8:
		_acc = 0.0
	var t1 := Time.get_ticks_usec()
	_prepare(centre)
	last_us = Time.get_ticks_usec() - t0
	last_prep_us = Time.get_ticks_usec() - t1
	last_steps = n


func _step() -> void:
	sim.base.clear()
	sim.jit.clear()
	for k in kinds:
		k.step()
		for tile in k.base:
			sim.base[tile] = float(sim.base.get(tile, 0.0)) + float(k.base[tile])
		for tile in k.jit:
			sim.jit[tile] = true
	kinds = kinds.filter(func(k): return not k.done)
	for id in taunted.keys():
		taunted[id] -= 1
		if taunted[id] <= 0 or not actors.has(id) or not actors[id].alive:
			taunted.erase(id)
	stone.step()
	sim.step()


## Whether anything is playing or showing.
func active() -> bool:
	return not kinds.is_empty() or not sim.idle() or not stone.heroes.is_empty() or not taunted.is_empty()


# --- Drawing ----------------------------------------------------------------------

## Art px of a cell point `z` up, split into a whole pixel and the rest.
static func _split(x: float, y: float, z: float) -> Array:
	var a := Vector2(x - y, (x + y) * 0.5 - 8.0 - z)
	var b := a.floor()
	return [b, a - b]


func _prepare(centre: Vector2i) -> void:
	_items.clear()
	if atlas == null:
		return
	atlas.begin()
	var s := PixelCamera.ART_SCALE
	for o in sim.pieces:
		var sc := EarthSim.scale_of(o)
		if sc <= 0.01:
			continue
		if o.has("v"):
			var verts := PackedVector2Array()
			var c := cos(float(o.a))
			var sn := sin(float(o.a))
			for v: Vector2 in o.v:
				verts.append(Vector2(v.x * c - v.y * sn, v.x * sn + v.y * c) * sc)
			var at := _split(o.x, o.y, float(o.z) - float(o.r) * (1.0 - sc) * 0.5)
			var cell := atlas.rock(verts, o.a, int(o.seed), at[1])
			_add_cell(cell, o, at[0], -1.0)
			if sc > 0.3:
				_shadow(o.x, o.y, o.z, maxf(1.0, roundf(o.r * 0.8 * sc)))
		elif o.has("tex"):
			var at2 := _split(o.x, o.y, float(o.z) - float(o.r) * (1.0 - sc) * 0.5)
			var cell2 := atlas.plate(o.tex, o.src, o.pivot, o.a, sc, at2[1], o.code, o.flip)
			_add_cell(cell2, o, at2[0], -1.0)
	for k in kinds:
		for rk in k.rocks:
			var verts2 := PackedVector2Array()
			var c2 := cos(float(rk.a))
			var s2 := sin(float(rk.a))
			for v: Vector2 in rk.shape:
				var w: Vector2 = v * float(rk.sc)
				verts2.append(Vector2(w.x * c2 - w.y * s2, w.x * s2 + w.y * c2))
			var at3 := _split(rk.x, rk.y, rk.z)
			var cell3 := atlas.rock(verts2, rk.a, int(rk.get("seed", 1)), at3[1])
			var clip := -1.0
			if rk.get("clip", false):
				# Rising out of the ground: nothing below the ground line shows.
				clip = floorf((rk.x + rk.y) * 0.5 - 8.0 - sim.gz(rk.x, rk.y)) + 1.0
			_add_cell(cell3, rk, at3[0], clip)
			_shadow(rk.x, rk.y, rk.z, roundf(float(rk.sc) * 0.7))
	for o in sim.puffs:
		var al := EarthSim.puff_alpha(o)
		if al <= 0.0:
			continue
		var at4 := _split(o.x, o.y, float(o.z) + float(o.r) * 0.5)
		var cell4 := atlas.puff(o.r, al, at4[1])
		_add_cell(cell4, o, at4[0], -1.0)
	for gr in sim.grit:
		var at5 := _split(gr.x, gr.y, gr.z)
		var tile := EarthSim.tile_of(gr.x, gr.y)
		_items.append({"earth": "grit", "pos": Vector2(tile), "c": gr.c,
				"rect": Rect2(at5[0] * s, Vector2(s, s))})
	stone.prepare(atlas, func(cell: int, o: Dictionary, at: Vector2): _add_cell(cell, o, at, -1.0))
	atlas.finish()
	cracks_view.update(sim.crack_sets, sim.frame, centre)
	for tile in cracks_view.tiles:
		_items.append({"earth": "crack", "pos": Vector2(tile), "tile": tile, "behind": true})


func _add_cell(cell: int, o: Dictionary, at: Vector2, clip_y: float) -> void:
	if cell < 0:
		return
	var s := PixelCamera.ART_SCALE
	var src := EarthAtlas.cell_rect(cell)
	var dst := Rect2((at - Vector2(EarthAtlas.CELL / 2, EarthAtlas.CELL / 2)) * s, src.size * s)
	if clip_y >= 0.0:
		var keep := clip_y - (at.y - EarthAtlas.CELL / 2)
		if keep <= 0.0:
			return
		if keep < src.size.y:
			src.size.y = keep
			dst.size.y = keep * s
	var tile := EarthSim.tile_of(o.x, o.y)
	_items.append({"earth": "cell", "pos": Vector2(tile), "src": src, "rect": dst})


## The bench's shadow(): a short dark line under something in the air.
func _shadow(x: float, y: float, z: float, w: float) -> void:
	var g := sim.gz(x, y)
	if z - g > 48.0:
		return
	var at := Vector2(roundf(x - y), roundf((x + y) * 0.5 - 8.0 - g))
	var hw := maxf(1.0, roundf(w * (1.0 - (z - g) / 70.0)))
	var s := PixelCamera.ART_SCALE
	_items.append({"earth": "shadow", "pos": Vector2(EarthSim.tile_of(x, y)), "behind": true,
			"rect": Rect2((at + Vector2(-hw, 0)) * s, Vector2(hw * 2 + 1, 1) * s),
			"rect2": Rect2((at + Vector2(-hw + 2, 1)) * s, Vector2(maxf(0.0, hw * 2 - 3), 1) * s)})


## This frame's draw items, each on its tile (WorldView files them).
func items() -> Array:
	return _items


## Draws one item on `canvas`; `top_of(tile)` is a tile top's centre on screen.
func draw(canvas: CanvasItem, item: Dictionary, top_of: Callable) -> void:
	match str(item.earth):
		"cell":
			canvas.draw_texture_rect_region(atlas.texture(), item.rect, item.src)
		"grit":
			canvas.draw_rect(item.rect, item.c)
		"shadow":
			canvas.draw_rect(item.rect, Color(0, 0, 0, 0.3))
			if (item.rect2 as Rect2).size.x > 0.0:
				canvas.draw_rect(item.rect2, Color(0, 0, 0, 0.2))
		"crack":
			cracks_view.draw_tile(canvas, item.tile, top_of.call(item.tile))


## The screen box an item covers (for the cover redraw over the terrain cache).
func rect_of(item: Dictionary, top_of: Callable) -> Rect2:
	if item.earth == "crack":
		var top: Vector2 = top_of.call(item.tile)
		return Rect2(top - Vector2(34, 18), Vector2(68, 36))
	return item.rect


## Screen shake for `hero_id`'s own casts (whole art px).
func shake_for(hero_id: int) -> float:
	return float(sim.shake.get(hero_id, 0.0))
