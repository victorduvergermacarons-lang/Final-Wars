class_name ExtractionLook
extends WaterKind
## Life Extraction (W29), the bench's A.W29: a stream of blood-dark water flows from each
## enemy the host drains (the cast event's "enemies") to the hero's pouch, bowed sideways,
## while the ground round the hero loses its colour and darkens. Lasts `dur` s, then fades.
## The ground tint is drawn as rows of grey over the circle (the bench reads and desaturates
## each floor pixel; our paint can only blend over, so it blends toward grey).

var st: Array = [] ## {q, c: WaterChain, off}
var amt := 0.0


func begin() -> void:
	for id in e.get("enemies", []):
		var c := WaterChain.new()
		c.no_shadow = true
		st.append({"q": int(id), "c": c, "off": 0.0})


func step() -> bool:
	var T := roundf(v("dur") * WaterLook.FPS)
	var h := hero()
	amt = minf(1.0, amt + 1.0 / 30.0) if ct < T else maxf(0.0, amt - 1.0 / 30.0)
	for s in st:
		var q: Actor = fx.actor(int(s.q))
		if q == null or not q.alive or ct >= T:
			s.c.set_pts([])
			continue
		var qg := fx.unit_ground(q.id, q.move.pos)
		var A0 := Vector3(qg.x - h.x, qg.y - h.y, qg.z - h.z + 16.0)
		var E := Vector3(-4.0, 2.0, 12.0)
		var D := maxf(1.0, Vector2(A0.x - E.x, A0.y - E.y).length())
		var nrm := Vector2(-(E.y - A0.y) / D, (E.x - A0.x) / D)
		var bow := v("bow") * D
		var path := []
		for k in 25:
			var u := float(k) / 24.0
			path.append(A0.lerp(E, u) + Vector3(nrm.x * bow * sin(PI * u), nrm.y * bow * sin(PI * u), 6.0 * sin(PI * u)))
		var P := WaterRopeMath.poly(path)
		s.off += v("flow")
		var sp := 4.0
		var n := int(floor(P.L / sp))
		var grow := minf(P.L, ct * v("flow") * 2.0)
		var pts := []
		for k in n + 1:
			var sv := k * sp + fmod(s.off, sp)
			if sv > grow:
				break
			pts.append(WaterRopeMath.along(P, sv / P.L))
		pts.reverse()
		s.c.set_pts(pts)
		s.c.fr = fx.f
		var r := v("r") * (1.25 if q.buffs.has(&"water_wet", fx._now) else 1.0)
		s.c.rad_f = func(u: float, _uu: float) -> float: return r * (0.6 + 0.4 * sin(PI * u))
		if ct % 14 == 0:
			fx.parts.add({"k": "spark", "X": qg.x + (rnd() - 0.5) * 8.0, "Y": qg.y, "z": qg.z + 10.0 + rnd() * 14.0, "l": 0.0, "L": 30.0})
	ct += 1
	return ct < T + 32


func paint(wp: WaterPaint) -> void:
	var h := hero()
	var list := []
	for s in st:
		if s.c.n() > 0:
			list.append({"chain": s.c, "ox": h.x, "oy": h.y, "oz": h.z})
	if not list.is_empty():
		WaterChain.paint(wp, WaterChain.merge(list), WaterPal.blood(mastery, fx.f), op(), fx.f)
	if amt <= 0.01:
		return
	# The ground losing its colour: rows of grey, then of black, over the circle.
	var R := hv("r") * tile_px()
	var ds := v("desat") * amt * op()
	var dk := v("dark") * amt
	var c := WaterPaint.scr(h.x, h.y, h.z)
	wp.force_layer = "behind"
	wp.at(h.x, h.y - R)
	var ry := R * 0.5
	var y := -ry
	while y <= ry:
		var w := floorf(R * sqrt(maxf(0.0, 1.0 - (y * y) / (ry * ry))))
		if w > 0.0:
			wp.rect(roundf(c.x - w), roundf(c.y + y), 2.0 * w + 1.0, 1.0, Color(0.5, 0.51, 0.5), ds * 0.85)
			wp.rect(roundf(c.x - w), roundf(c.y + y), 2.0 * w + 1.0, 1.0, Color.BLACK, dk)
		y += 1.0
	wp.force_layer = ""
