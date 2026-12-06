class_name EarthLookDef
extends Resource
## How an Earth ability looks (earth bench, 2026-12-05): its settings at Earth
## Mastery 0 (`s0`) and at the limit (`m1`, the bench's value at Mastery 1000). A
## setting at Earth Mastery x is s0 + (m1 - s0) * g, g = x / (180 + x)
## (`settings`, `growth`): half the difference at 180, 85% at 1000.
## Look only: the ability's gameplay is in its ability data.

## The ability (E11).
@export var id: StringName
## The bench's kind: fist, slide, throw, skin, stomp, pillar, unbreak, quake, leap,
## sink, blast.
@export var kind := ""
## Still being tuned on the bench (Stone Fist, Stone Fist into a pillar, Rock Throw):
## shown in the game as it stands, to be confirmed.
@export var provisional := false
@export var s0 := {}
@export var m1 := {}


## Mastery growth: 0 at none, 0.5 at 180, toward 1 (0.85 at 1000).
static func growth(mastery: float) -> float:
	var x := maxf(mastery, 0.0)
	return x / (180.0 + x)


## Every setting at this Earth Mastery. "g" is the growth itself, for the bench's
## thresholds (more chunks "at the limit" = g above 0, "from the middle" = above 0.5).
func settings(mastery: float) -> Dictionary:
	var g := growth(mastery)
	var o := {"g": g}
	for k in s0:
		var a := float(s0[k])
		o[k] = a + (float(m1.get(k, a)) - a) * g
	return o
