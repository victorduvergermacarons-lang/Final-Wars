class_name WaterPal
extends RefCounted
## The Water bench's palettes (waterPal, icePal, bloodPal, icyPal) and the Moon / Blood
## scheme looks (SCHEME, a guessed row): Moon lifts the highlights and adds a pale glow
## round the water; Blood tints it toward the blood colours, pulsing.

const OUT := Color("0C447C")
const BODY := Color("378ADD")
const HI := Color("9DC5EE")
const DROP := Color("85B7EB")
const I_OUT := Color("0C447C")
const I_SH := Color("7DB3E3")
const I_BODY := Color("C2E2F7")
const I_HI := Color("F5FAFE")
const WET_C := Color("16324e")
const WHITE := Color("ffffff")
const FOAM_W := Color("F4FAFF")
const HEAL := Color("7fe3a0")
const RED := Color("e0342a")
const GREY := Color("8a8a8a")
const DARK_OUT := Color("082A4D")
const DARK_BODY := Color("2A5F99")
const DARK_HI := Color("6E9BCF")


## {"out", "body", "hi", "drop", "glow", "glow_w", "glow_c", "op"} for a scheme ("" / "moon"
## / "blood") at this Water Mastery and frame (the blood pulse).
static func water(scheme: String, mastery: float, f: float) -> Dictionary:
	var p := {"out": OUT, "body": BODY, "hi": HI, "drop": DROP, "glow": 0.0, "glow_w": 1.0, "glow_c": WHITE, "op": 1.0}
	var cols := WaterLook.colours(&"SCHEME")
	if scheme == "blood":
		var t := clampf(WaterLook.v(&"SCHEME", "bloodTint", mastery) * (1.0 - WaterLook.v(&"SCHEME", "bloodPulse", mastery) * 0.5 * (1.0 + sin(f * 0.08))), 0.0, 1.0)
		p.out = WaterPaint.mix(p.out, Color(cols.get("bOut", "#3E0A12")), t)
		p.body = WaterPaint.mix(p.body, Color(cols.get("bBody", "#A3242F")), t)
		p.hi = WaterPaint.mix(p.hi, Color(cols.get("bHi", "#E27A7E")), t)
		p.drop = WaterPaint.mix(p.drop, Color(cols.get("bDrop", "#C2444E")), t)
	elif scheme == "moon":
		var mc := Color(cols.get("moonC", "#E3F0FB"))
		p.hi = WaterPaint.mix(p.hi, mc, WaterLook.v(&"SCHEME", "moonHi", mastery))
		p.glow = WaterLook.v(&"SCHEME", "moonGlow", mastery)
		p.glow_w = WaterLook.v(&"SCHEME", "moonW", mastery)
		p.glow_c = mc
	return p


static func ice() -> Dictionary:
	return {"out": I_OUT, "body": I_BODY, "hi": I_HI, "drop": I_SH, "glow": 0.0, "glow_w": 1.0, "glow_c": WHITE, "op": 1.0}


## The Blood colours at full (Bloodbending, Life Extraction), without glow.
static func blood(mastery: float, f: float) -> Dictionary:
	var p := water("blood", mastery, f)
	p.glow = 0.0
	return p


## Water turning to ice, k 0..1.
static func icy(scheme: String, mastery: float, f: float, k: float) -> Dictionary:
	var w := water(scheme, mastery, f)
	var i := ice()
	return {"out": WaterPaint.mix(w.out, i.out, k), "body": WaterPaint.mix(w.body, i.body, k), "hi": WaterPaint.mix(w.hi, i.hi, k),
			"drop": w.drop, "glow": 0.0, "glow_w": 1.0, "glow_c": WHITE, "op": 1.0}


## "moon" / "blood" / "" from a hero's passive (W21 Moon Stance, W34 Blood Stance).
static func scheme_of(passive: StringName) -> String:
	if passive == &"W21":
		return "moon"
	if passive == &"W34":
		return "blood"
	return ""
