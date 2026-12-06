class_name WaterLook
extends RefCounted
## The Water and Ice abilities' approved look values (the Water bench,
## docs/reference/water-ability-reference-code.html; values in
## content/effects/water/water_bench.json, the bench's export). Every setting has a
## value at Water Mastery 0 (s0) and a limit; at Water Mastery x the value is
## s0 + (limit - s0) x g, g = x / (180 + x) (0.5 at 180, 0.85 at 1000).
##
## Units are the bench's, which are the water rope's: ground px (a tile edge is 22.63 px,
## a tile 32 x 16 art px on screen; WaterRopes.ground_of), heights in art px (8 a level),
## frames at 60 a second unless a setting's unit says s.
##
## Rows marked `guess_row` (the Moon / Blood looks, water sources, Wet, wet tiles, frozen
## tiles) are still guesses to tune in game.

## One tile edge in ground px (groundOf of a unit step: 16 * sqrt(2)).
const TILE_PX := 22.627417
## Frames a second the bench runs at.
const FPS := 60.0

const PATH := "res://content/effects/water/water_bench.json"

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed
	return _data


static func abilities() -> Dictionary:
	return data().get("abilities", {})


static func has(id: StringName) -> bool:
	return abilities().has(String(id))


## The growth share at this Water Mastery: x / (180 + x).
static func g(mastery: float) -> float:
	var m := maxf(mastery, 0.0)
	return m / (180.0 + m)


static func _pair(row: Dictionary, m: float) -> float:
	var s0 := float(row.get("s0", 0.0))
	var lim := float(row.get("limit", s0))
	return s0 + (lim - s0) * g(m)


## One look setting of an ability (or state row) at this Water Mastery.
static func v(id: StringName, key: String, mastery: float = 0.0) -> float:
	var a: Dictionary = abilities().get(String(id), {})
	var row: Dictionary = a.get("settings", {}).get(key, {})
	if row.is_empty():
		push_warning("WaterLook: no setting %s.%s" % [id, key])
		return 0.0
	return _pair(row, mastery)


## Every look setting of an ability at this Water Mastery: {key: value}.
static func settings(id: StringName, mastery: float = 0.0) -> Dictionary:
	var out := {}
	var a: Dictionary = abilities().get(String(id), {})
	for k in a.get("settings", {}):
		out[k] = _pair(a.settings[k], mastery)
	return out


## A hitbox value (the bench's gameplay shapes). Rows with "scales": false keep their
## Mastery 0 value.
static func hit(id: StringName, key: String, mastery: float = 0.0) -> float:
	var a: Dictionary = abilities().get(String(id), {})
	var row: Dictionary = a.get("hitboxes", {}).get(key, {})
	if row.is_empty():
		return 0.0
	if not bool(row.get("scales", true)):
		return float(row.get("s0", 0.0))
	return _pair(row, mastery)


## The ability's look opacity (Mastery-scaled).
static func op(id: StringName, mastery: float = 0.0) -> float:
	var a: Dictionary = abilities().get(String(id), {})
	var row: Dictionary = a.get("opacity", {})
	return _pair(row, mastery) if not row.is_empty() else 1.0


## "auto", "behind" or "front".
static func layer(id: StringName) -> String:
	return String(abilities().get(String(id), {}).get("layer", "auto"))


static func colours(id: StringName) -> Dictionary:
	return abilities().get(String(id), {}).get("colours", {})


static func is_guess(id: StringName) -> bool:
	return bool(abilities().get(String(id), {}).get("guess_row", false))


static func idle_look(id: StringName) -> String:
	var v = abilities().get(String(id), {}).get("idle_look", null)
	return String(v) if v != null else ""
