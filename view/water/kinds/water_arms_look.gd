class_name WaterArmsLook
extends WaterKind
## Octopus Arms (W20), the bench's A.W20: arms rise from a ground ring round the hero, sway
## while they wait, reach out to strike (when the host says so: "water_arm" events) and
## fade. The ring joins them; water feeds the ring from the river or the pouch. One look per
## caster: a second cast adds arms to it.

const D8 := [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]

var arms: Array = [] ## {n, a, ph, age, st, strikes, ch: WaterChain, tgt, t, fade}
var ring := WaterChain.new()
var feed := WaterChain.new()
var src := {}
var feed_t := 0
var over := false


func begin() -> void:
	ring.closed = true
	_add(e)


## Another cast (more arms), or the first.
func add_cast(ev: Dictionary) -> void:
	e = ev
	_add(ev)


func _add(ev: Dictionary) -> void:
	src = source()
	feed_t = 0
	for pair in ev.get("arms", []):
		var slot := int(pair[1])
		var d: Vector2 = D8[slot % 8]
		var ch := WaterChain.new()
		ch.sun = Vector2(-0.96, -0.28)
		ch.left_hi = 1
		arms.append({"n": int(pair[0]), "a": atan2(d.y, d.x), "ph": rnd() * 6.0, "age": 0, "st": "grow", "strikes": 1,
				"ch": ch, "tgt": -1, "t": 0, "fade": 0})
	if ev.get("eight", false):
		for r in arms:
			if r.st != "fade":
				r.strikes = 2


func on_arm(ev: Dictionary) -> void:
	for r in arms:
		if int(r.n) != int(ev.get("arm", -1)):
			continue
		match String(ev.get("state", "")):
			"strike":
				r.st = "strike"
				r.t = 0
				r.tgt = int(ev.get("target", -1))
			"fade":
				if r.st != "fade":
					r.st = "fade"
					r.fade = 0


func end_all() -> void:
	for r in arms:
		if r.st != "fade":
			r.st = "fade"
			r.fade = 0


func step() -> bool:
	var h := hero()
	var Hh := v("H")
	var ring_r := v("ring")
	var grow := v("grow")
	var sk := v("strike")
	var rk := 0.0
	for r in arms:
		var vv: float = WaterRopeMath.ramp(r.age, grow) if r.st == "grow" else (1.0 - WaterRopeMath.ramp(r.fade, 24.0) if r.st == "fade" else 1.0)
		rk = maxf(rk, vv)
	if rk > 0.02:
		var pts := []
		for k in 36:
			var a := float(k) / 36.0 * TAU
			var rr := ring_r * (1.0 + 0.035 * sin(a * 3.0 + fx.f * 0.035))
			pts.append(Vector3(cos(a) * rr, sin(a) * rr, 0.6))
		ring.set_pts(pts)
		ring.left_hi = 2
		var th := v("base") * rk
		var ff := fx.f
		ring.rad_f = func(u: float, _uu: float) -> float: return th * (1.0 + 0.08 * sin(u * TAU * 2.0 - ff * 0.03))
		ring.fr = 0.0
	else:
		ring.set_pts([])
	# The water feeding the ring.
	feed_t += 1
	var FT := maxf(6.0, roundf(grow * 0.8))
	if feed_t < FT + 14.0:
		var riv: bool = src.k == "river"
		var S0 := Vector3(src.X - h.x, src.Y - h.y, 0.0) if riv else POUCH
		var aa := atan2(S0.y, S0.x)
		var E := Vector3(cos(aa) * ring_r, sin(aa) * ring_r, 0.6)
		var u0 := WaterRopeMath.ramp(feed_t, FT * 0.7)
		var pts := []
		for k in 13:
			var u := float(k) / 12.0 * u0
			pts.append(Vector3(lerpf(S0.x, E.x, u), lerpf(S0.y, E.y, u), lerpf(S0.z, E.z, u) + (8.0 if riv else 3.0) * sin(PI * u)))
		feed.set_pts(pts)
		feed.fr = fx.f
		var th2 := 1.7 * (1.0 - WaterRopeMath.ramp(feed_t - FT, 14.0))
		var ff2 := fx.f
		feed.rad_f = func(u: float, _uu: float) -> float: return th2 * (0.75 + 0.25 * sin(u * 14.0 - ff2 * 0.6))
	else:
		feed.set_pts([])
	for r in arms:
		r.age += 1
		var A0 := Vector2(cos(r.a), sin(r.a)) * ring_r
		var out := Vector2(cos(r.a), sin(r.a))
		if r.st == "grow" and r.age > grow:
			r.st = "wait"
		var tip := {}
		if r.st == "strike":
			r.t += 1
			var q: Actor = fx.actor(int(r.tgt))
			if int(r.t) == roundi(sk * 0.6) and q != null:
				var qg := fx.unit_ground(q.id, q.move.pos)
				fx.parts.splash_at(qg.x, qg.y, qg.z + 16.0, 6, 1.0)
			if q != null:
				var qg2 := fx.unit_ground(q.id, q.move.pos)
				tip = {"x": qg2.x - h.x, "y": qg2.y - h.y, "z": qg2.z - h.z + 16.0, "k": sin(PI * clampf(float(r.t) / sk, 0.0, 1.0))}
			if r.t >= sk:
				r.strikes -= 1
				r.st = "wait" if r.strikes > 0 else "fade"
				r.fade = 0
		if r.st == "fade":
			r.fade += 1
		var gp: float = WaterRopeMath.ramp(r.age, grow) if r.st == "grow" else 1.0
		var fd: float = WaterRopeMath.ramp(r.fade, 24.0) if r.st == "fade" else 0.0
		var pts := []
		for i in 10:
			var t := float(i) / 9.0 * gp
			var sw := sin(fx.f * 0.045 + r.ph + t * 2.2) * v("sway") * t
			var lean := v("lean") * t * t
			var p := Vector3(A0.x + out.x * lean - out.y * sw, A0.y + out.y * lean + out.x * sw,
					maxf(0.0, Hh * sin(t * PI * 0.5) * (1.0 - fd) - fd * 4.0))
			if t > 0.75:
				var c := (t - 0.75) / 0.25
				p.x += out.x * c * 4.0
				p.y += out.y * c * 4.0
				p.z -= c * c * 5.0
			if not tip.is_empty():
				var w := pow(t, 1.6) * float(tip.k)
				p = p.lerp(Vector3(tip.x, tip.y, tip.z), w)
			pts.append(p)
		r.ch.set_pts(pts)
		r.ch.fr = fx.f
		var thk := v("thick")
		r.ch.rad_f = func(u: float, _uu: float) -> float: return maxf(0.5, thk * (1.0 - u * 0.75)) * (1.0 - fd * 0.6)
		if r.st == "fade" and r.fade == 24:
			fx.parts.splash_at(h.x + A0.x, h.y + A0.y, h.z + 1.0, 6, 0.8)
	arms = arms.filter(func(r): return not (r.st == "fade" and r.fade > 26))
	ct += 1
	return arms.size() > 0 or ct < 30


func paint(wp: WaterPaint) -> void:
	var h := hero()
	var list := []
	for r in arms:
		if r.ch.n() > 0:
			list.append({"chain": r.ch, "ox": h.x, "oy": h.y, "oz": h.z})
	if ring.n() > 0:
		list.append({"chain": ring, "ox": h.x, "oy": h.y, "oz": h.z})
	if not list.is_empty():
		WaterChain.paint(wp, WaterChain.merge(list), pal(), op(), fx.f)
	if feed.n() > 0:
		WaterChain.paint(wp, feed.pieces(h.x, h.y, h.z), pal(), op(), fx.f)
	# Arms holding a second strike glow at their foot.
	for r in arms:
		if r.strikes > 1 and r.st != "fade":
			var A0 := Vector2(cos(r.a), sin(r.a)) * v("ring")
			var s := WaterPaint.scr(h.x + A0.x, h.y + A0.y, h.z)
			wp.at(h.x + A0.x, h.y + A0.y)
			for k in 10:
				var t := float(k) / 10.0 * TAU + fx.f * 0.1
				wp.bl(s.x + cos(t) * 4.0, s.y + sin(t) * 2.0, pal().hi, 0.7)
