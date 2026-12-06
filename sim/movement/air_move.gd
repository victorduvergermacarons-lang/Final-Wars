class_name AirMove
extends RefCounted
## The Air movement abilities (air physics phase 3): Air Step and Weightless (glide), Air
## Scooter (scooter) and Sky Dancer (sky), steered with the movement keys (W A S D, or the
## stick) in 8 directions. The bench's glideStep, scooter and Sky Dancer steps, run one 60 fps
## frame at a time inside each sim tick, in the bench's cells a frame; the hero's velocity is
## the result in tiles a second (x 60 / 16). The host and the client's prediction run the
## same code from Hero.air_move ({"kind", "P": the settings at the caster's Air Mastery,
## "until": host time}); the per-hero state (last direction, dash charge, build-up, the
## flight's height) lives in MoveState.air.

const C2T := 60.0 / 16.0 ## cells a frame -> tiles a second
const NONE := 99


## The hero's air movement now ({} if none).
static func mode(actor: Actor, now: float) -> Dictionary:
	if not (actor is Hero):
		return {}
	var am: Dictionary = (actor as Hero).air_move
	if am.is_empty() or now >= float(am.get("until", 0.0)):
		return {}
	# The scooter rides under its buff (kits: wind charges, a hit knocks you off)
	if str(am.get("kind", "")) == "scooter" and am.get("ability", "") == "A09" and not actor.buffs.has(&"air_scooter", now):
		return {}
	return am


## Weightless's glide hovers over water and holes, not walls (2026-12-06, user: cross
## rivers and gaps).
static func hovers(actor: Actor, now: float) -> bool:
	var am := mode(actor, now)
	return not am.is_empty() and str(am.kind) == "glide" and str(am.get("ability", "")) == "A20"


static func is_kind(actor: Actor, now: float, kind: String) -> bool:
	var am := mode(actor, now)
	return not am.is_empty() and str(am.kind) == kind


## 8 directions: the wish snapped to the nearest 45 degrees, or Vector2.ZERO.
static func dir8(wish: Vector2) -> Vector2:
	if wish.length() < 0.2:
		return Vector2.ZERO
	var a := roundf(wish.angle() / (PI / 4.0)) * (PI / 4.0)
	return Vector2(cos(a), sin(a))


## The new velocity (tiles a second) after `dt` seconds of the hero's air movement.
static func velocity(actor: Actor, wish: Vector2, dt: float, now: float) -> Vector2:
	var am := mode(actor, now)
	var m := actor.move
	if am.is_empty():
		m.air = {}
		return m.vel
	var P: Dictionary = am.P
	var st: Dictionary = m.air
	if st.get("kind", "") != am.kind or st.get("at", -1.0) != float(am.get("at", 0.0)):
		st = {"kind": am.kind, "at": float(am.get("at", 0.0)), "ld": NONE, "dc": 1.0, "bo": 0.0, "an": 0.0, "ac": 0.0,
				"ps": 0.0, "dec": 0, "ae": 0.0, "hz": 0.0, "ct": 0}
		m.air = st
	var v := m.vel / C2T
	var d := dir8(wish)
	var frames := maxi(1, roundi(dt * 60.0))
	var L := int(float(P.get("dur", 10.0)) * 60.0)
	for i in frames:
		match str(am.kind):
			"glide":
				v = _glide(v, d, P, st)
			"scooter":
				v = _scooter(v, d, P, st)
			"sky":
				v = _sky(v, d, P, st, L)
		st.ct = int(st.ct) + 1
	return v * C2T


static func _di(d: Vector2) -> int:
	return roundi(d.angle() / (PI / 4.0))


## The bench's glideStep: a dash on every new direction (weaker in a quick run: the dash
## charge), easing to top speed; letting go brakes firmly.
static func _glide(v: Vector2, d: Vector2, P: Dictionary, st: Dictionary) -> Vector2:
	if d != Vector2.ZERO:
		var di := _di(d)
		if di != int(st.ld):
			var b: float = (float(P.start) if int(st.ld) == NONE else float(P.burst)) * float(st.dc)
			st.dc = float(st.dc) * float(P.get("chain", 0.5))
			v += d * b
			st.ld = di
			st.puff = true # a small ring of air rolls out (the look)
		v += (d * float(P.top) - v) * float(P.acc)
	else:
		v *= 1.0 - float(P.fric)
		st.ld = NONE
	st.dc = minf(1.0, float(st.dc) + float(P.get("regain", 0.02)))
	var mx := float(P.top) + float(P.start)
	if v.length() > mx:
		v = v.normalized() * mx
	return v


## The bench's Air Scooter: a burst on the first press, quick to turn, build-up while a
## direction is held (shed in proportion to the turn), firm braking when let go.
static func _scooter(v: Vector2, d: Vector2, P: Dictionary, st: Dictionary) -> Vector2:
	if d != Vector2.ZERO:
		var di := _di(d)
		var an := d.angle()
		if int(st.ld) == NONE:
			v += d * float(P.start)
		elif di != int(st.ld):
			var t := absf(wrapf(an - float(st.an), -PI, PI))
			st.bo = float(st.bo) * (1.0 - t / PI)
		st.ld = di
		st.an = an
		st.bo = minf(float(P.bMax), float(st.bo) + float(P.bAcc))
		var sp := float(P.speed) + float(st.bo)
		v += (d * sp - v) * float(P.resp)
	else:
		v *= 1.0 - float(P.brake)
		st.bo = float(st.bo) * (1.0 - float(P.brake))
		st.ld = NONE
	var m := float(P.speed) + float(P.bMax) + float(P.start)
	if v.length() > m:
		v = v.normalized() * m
	return v


## The bench's Sky Dancer: bird flight. Holding a direction speeds the hero up that way
## (quick reversal), letting go slows it; speeding up swoops it down, slowing lifts it back
## up after a short delay. The flight's height (bench px) is st.hz.
static func _sky(v: Vector2, d: Vector2, P: Dictionary, st: Dictionary, L: int) -> Vector2:
	var rev := float(P.rev)
	if d != Vector2.ZERO:
		var vd := v.dot(d)
		if vd < 0.0:
			v -= d * vd * rev
		var vperp := v - d * v.dot(d)
		v -= vperp * rev * 0.5
		v += d * float(P.acc)
	else:
		v *= 1.0 - float(P.drag)
	var s := v.length()
	if s > float(P.top):
		v = v.normalized() * float(P.top)
		s = float(P.top)
	var acc := float(P.acc)
	st.ac = float(st.ac) + ((s - float(st.ps)) / acc - float(st.ac)) * 0.12
	st.ps = s
	st.dec = int(st.dec) + 1 if float(st.ac) < -0.05 else 0
	var ae := maxf(float(st.ac), float(st.ae)) if float(st.ac) < 0.0 and int(st.dec) < int(float(P.lag) * 60.0) else float(st.ac)
	st.ae = ae
	var ct := int(st.ct)
	var up := _sm(minf(minf(float(ct) / 30.0, float(L - ct) / 30.0), 1.0))
	var tz := float(P.height) * up - float(P.swoop) * clampf(ae, -1.0, 1.0) * up
	st.hz = float(st.hz) + (maxf(2.0, tz) - float(st.hz)) * 0.1
	return v


static func _sm(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The flight's drawn height in levels (bench px x 1.55 art px, 8 art px a level).
static func lift_levels(actor: Actor, now: float) -> float:
	if not is_kind(actor, now, "sky"):
		return 0.0
	return float(actor.move.air.get("hz", 0.0)) * 1.55 / 8.0
