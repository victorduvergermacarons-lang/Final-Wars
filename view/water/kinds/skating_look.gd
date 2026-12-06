class_name SkatingLook
extends WaterKind
## Ice Skating (W33), the bench's A.W33: while the hero skates (the host's `ice_skating`
## buff), every other frame its blades leave two marks that fade over `marks` s, and the
## water under and just ahead of it freezes into a strip that melts over `sLife` s. The
## movement itself is the host's (a faster glide that crosses water).

var marks: Array = [] ## {x, y, l, L}
var strip: Array = [] ## {x, y, l, L}
var last := Vector2.INF


func begin() -> void:
	pass


func step() -> bool:
	var q := fx.actor(caster_id)
	var on := q != null and q.alive and (q.buffs.has(&"ice_skating", fx._now) or ct < 20)
	for m in marks:
		m.l -= 1.0
	marks = marks.filter(func(m): return m.l > 0.0)
	for s in strip:
		s.l -= 1.0
	strip = strip.filter(func(s): return s.l > 0.0)
	if on:
		var h := hero()
		var p := Vector2(h.x, h.y)
		var vv := p - last if last.x != INF else Vector2.ZERO
		last = p
		if vv.length() > 0.08 and ct % 2 == 0:
			var g := vv.normalized()
			var L := v("marks") * WaterLook.FPS
			for sd in [-1.0, 1.0]:
				marks.append({"x": h.x - g.y * 2.0 * sd - g.x * 2.0, "y": h.y + g.x * 2.0 * sd - g.y * 2.0, "l": L, "L": L})
		var ahead := p + (vv.normalized() * 10.0 if vv.length() > 0.08 else Vector2.ZERO)
		if ct % 3 == 0 and (_water_at(p) or _water_at(ahead)):
			strip.append({"x": h.x, "y": h.y, "l": v("sLife") * WaterLook.FPS, "L": v("sLife") * WaterLook.FPS})
	ct += 1
	return on or not marks.is_empty() or not strip.is_empty()


func _water_at(gp: Vector2) -> bool:
	if fx._grid == null:
		return false
	var t := WaterPaint.tiles_of(gp)
	var ti := Vector2i(floori(t.x + 0.5), floori(t.y + 0.5))
	return fx._grid.in_bounds(ti) and fx._grid.is_water(ti)


func paint(wp: WaterPaint) -> void:
	var r := v("strip")
	wp.force_layer = "behind"
	for s in strip:
		var k := clampf(float(s.l) / float(s.L), 0.0, 1.0)
		var sp := WaterPaint.scr(s.x, s.y, fx.ground_z(s.x, s.y))
		wp.at(s.x, s.y)
		var yy := -r
		while yy <= r:
			var w := floorf(r * 2.0 * sqrt(maxf(0.0, 1.0 - yy * yy / (r * r))))
			if w > 0.0:
				wp.rect(roundf(sp.x - w), roundf(sp.y + yy * 0.5), 2.0 * w + 1.0, 1.0, WaterPal.I_BODY, 0.55 * k)
			yy += 2.0
	for m in marks:
		var k := float(m.l) / float(m.L)
		var sp := WaterPaint.scr(m.x, m.y, fx.ground_z(m.x, m.y))
		wp.at(m.x, m.y)
		wp.bl(sp.x, sp.y, WaterPal.I_HI, 0.6 * k)
	wp.force_layer = ""
