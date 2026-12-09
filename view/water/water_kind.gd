class_name WaterKind
extends RefCounted
## One Water or Ice ability's look while it plays (the bench's ACT entry), started from the
## host's cast event and stepped 60 times a second. Positions are absolute ground px with z
## in art px. Subclasses port the bench's cast(), step(ct), items() and ropes().

const POUCH := Vector3(-5, 3, 11) ## the hip pouch, from the hero's feet (ground px, art px up)

var id: StringName
var fx: WaterEffects
var caster_id := -1
var target_id := -1
var from := Vector2.ZERO  ## tile-space point the caster cast from
var to := Vector2.ZERO    ## its aim
var at := 0.0             ## host time
var mastery := 0.0
var scheme := ""
var rng := RandomNumberGenerator.new()
var ct := 0               ## frames since it started
var e: Dictionary = {}    ## the cast event
var alive := true
var waves: Array = []     ## WaterWaves slots this look holds


func setup(p_fx: WaterEffects, ev: Dictionary) -> void:
	fx = p_fx
	e = ev
	id = StringName(ev.get("look", ev.get("ability", ""))) # an enemy's borrowed look: its look's numbers
	caster_id = int(ev.get("source", -1))
	target_id = int(ev.get("target", -1))
	from = ev.get("from", Vector2.ZERO)
	to = ev.get("to", from)
	at = float(ev.get("at", 0.0))
	mastery = float(ev.get("mastery", 0.0))
	scheme = WaterPal.scheme_of(StringName(ev.get("scheme", "")))
	rng.seed = int(ev.get("seed", 1))


func v(key: String) -> float:
	return WaterLook.v(id, key, mastery)


func hv(key: String) -> float:
	return WaterLook.hit(id, key, mastery)


func op() -> float:
	return WaterLook.op(id, mastery)


func rnd() -> float:
	return rng.randf()


func pal() -> Dictionary:
	return WaterPal.water(scheme, mastery, fx.f)


## The caster's feet: ground px and art-px height (follows it as it moves).
func hero() -> Vector3:
	return fx.unit_ground(caster_id, from)


func tile_px() -> float:
	return WaterLook.TILE_PX


## The aim's direction as a ground-px unit vector.
func gdir() -> Vector2:
	var g := WaterPaint.ground_of(to) - WaterPaint.ground_of(from)
	return g.normalized() if g.length() > 0.001 else Vector2(0.70710678, 0.70710678)


## The water source the host chose (src: "river" / "stance" / "pouch").
func source() -> Dictionary:
	var h := hero()
	var k := String(e.get("src", "pouch"))
	if k == "river" and e.has("src_tile"):
		var t: Vector2 = Vector2(e.src_tile)
		# The river spot nearest the hero inside that tile (the bench clamps into the river tile).
		var tp := WaterPaint.tiles_of(Vector2(h.x, h.y))
		var p := Vector2(clampf(tp.x, t.x - 0.3, t.x + 0.3), clampf(tp.y, t.y - 0.35, t.y + 0.35))
		var g := WaterPaint.ground_of(p)
		return {"k": "river", "X": g.x, "Y": g.y, "z": fx.ground_z(g.x, g.y)}
	return {"k": "pouch", "X": h.x + POUCH.x, "Y": h.y + POUCH.y, "z": h.z + POUCH.z}


## Where an Ice ability's water came from (the host's e.src_ice): a wet tile (which dried:
## a little splash there) or the pouch. {k, X, Y, z} (absolute).
func ice_source() -> Dictionary:
	var h := hero()
	if String(e.get("src_ice", "pouch")) == "wet" and e.has("src_tile"):
		var g := WaterPaint.ground_of(Vector2(e.src_tile))
		return {"k": "wet", "X": g.x, "Y": g.y, "z": fx.ground_z(g.x, g.y)}
	return {"k": "pouch", "X": h.x + POUCH.x, "Y": h.y + POUCH.y, "z": h.z + POUCH.z}


## Called once at the start.
func begin() -> void:
	pass


## One frame. False when it is over.
func step() -> bool:
	return false


## Draws its water into the painter.
func paint(_wp: WaterPaint) -> void:
	pass


## The height-field waves it shows now: [{"P": the bench's wave params, "done_k", "h"}].
func wave_list() -> Array:
	return []
