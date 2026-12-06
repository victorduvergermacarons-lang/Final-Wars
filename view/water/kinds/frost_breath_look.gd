class_name FrostBreathLook
extends WaterKind
## Frost Breath (W32), the bench's A.W32: frost mist streams from the hero's mouth over the
## cone while the host's channel lasts, and frost builds on the ground under it, fading after.

var mist: Array = []
var frost := {}   ## 2 x 2 art pixel block (its top-left) -> 0..1
var frost_z := {} ## block -> [ground height, [pixel, noise, colour, glint] x 4], worked out once
var tex := WaterFrostTex.new()
var flowing := true
var aim_g := Vector2.ZERO


func begin() -> void:
	aim_g = WaterPaint.ground_of(to)


func step() -> bool:
	var a := fx.actor(caster_id)
	if flowing:
		if a == null or not a.alive or (ct > 6 and (a.casting.is_empty() or String(a.casting.get("ability").id if a.casting.get("ability") is AbilityDef else a.casting.get("ability", "")) != "W32")):
			flowing = false
		elif a.casting.get("aim") is Vector2:
			aim_g = WaterPaint.ground_of(a.casting.aim)
	var h := hero()
	var gd := (aim_g - Vector2(h.x, h.y))
	var g := gd.normalized() if gd.length() > 0.01 else gdir()
	var a0 := g.angle()
	var half := deg_to_rad(hv("arc")) * 0.5
	var Lc := hv("len") * tile_px()
	if flowing:
		var n := v("rate")
		while n > 0.0:
			if n < 1.0 and rnd() > n:
				break
			n -= 1.0
			var an := a0 + (rnd() * 2.0 - 1.0) * half * 0.9
			var sp := v("speed") * (0.7 + rnd() * 0.5)
			mist.append({"p": Vector3(h.x + g.x * 4.0, h.y + g.y * 4.0, h.z + 28.0), "v": Vector3(cos(an) * sp, sin(an) * sp, -0.25 - rnd() * 0.2),
					"l": 0.0, "L": v("life") * (0.8 + rnd() * 0.4), "s": rnd()})
		# Frost builds on the ground under the cone (the bench's FROST map, per art pixel).
		var reach := minf(Lc, ct * v("speed") * 1.2) if ct % 3 == 0 else -1.0
		# (every third frame, three frames' worth: the loop is per pixel)
		var build := v("frost") / WaterLook.FPS * 3.0
		var hs := WaterPaint.scr(h.x, h.y, 0.0)
		var R := ceili(reach + 8.0) if reach >= 0.0 else -1
		# In 2 x 2 blocks, the cheap tests first (performance: the loop is per art pixel).
		for y in range(-ceili(R * 0.5), ceili(R * 0.5) + 1, 2):
			for x in range(-R, R + 1, 2):
				var X := hs.x + x
				var Y := (hs.y + y) * 2.0
				var dx := X - h.x
				var dy := Y - h.y
				var d := sqrt(dx * dx + dy * dy)
				if d > reach + 8.0 or d < 4.0:
					continue
				var ad := WaterRopeMath.ang_d(atan2(dy, dx), a0)
				if ad > half * 1.15:
					continue
				var px_ := Vector2i(roundi(hs.x + x), roundi(hs.y + y))
				if d > reach + WaterIce.nzs(px_.x, px_.y, 5.0) * 8.0:
					continue
				if ad > half * (0.85 + WaterIce.nzs(px_.x, px_.y, 3.0) * 0.3):
					continue
				frost[px_] = minf(1.0, float(frost.get(px_, 0.0)) + build * (1.0 - d / (Lc + 10.0)) * 1.4)
	# Decay and redraw every third frame (three frames' worth): the frost is per art pixel.
	if ct % 3 == 0:
		var dec := 3.0 / maxf(1.0, v("decay") * WaterLook.FPS) * (0.15 if flowing else 1.0)
		for k in frost.keys():
			frost[k] = float(frost[k]) - dec
			if frost[k] <= 0.0:
				frost.erase(k)
				frost_z.erase(k)
		_bake()
	for m in mist:
		m.l += 1.0
		m.p += m.v
		m.p.z = maxf(fx.ground_z(m.p.x, m.p.y) + 4.0, m.p.z)
		m.v.x *= 0.975
		m.v.y *= 0.975
	mist = mist.filter(func(m): return m.l < m.L)
	ct += 1
	return flowing or not mist.is_empty() or not frost.is_empty()


func _bake() -> void:
	tex.begin()
	var o := op()
	var hi := (int(fx.f) >> 3) & 1
	for k: Vector2i in frost:
		var a := minf(1.0, float(frost[k])) * o * 1.3
		var inf: Array = frost_z.get(k, [])
		if inf.is_empty():
			# Per block, once: its ground height and each pixel's noise and colour.
			inf = [fx.ground_z(float(k.x), float(k.y) * 2.0)]
			for q: Vector2i in [k, k + Vector2i(1, 0), k + Vector2i(0, 1), k + Vector2i(1, 1)]:
				var c := WaterPal.I_BODY if WaterIce.nzs(q.x, q.y, 5.0) > 0.55 else WaterPal.I_SH
				inf.append([q, WaterIce.nzs(q.x, q.y, 3.0), c, WaterIce.nz(q.x, q.y) > 0.97])
			frost_z[k] = inf
		var z: float = inf[0]
		for n in range(1, 5):
			var e_: Array = inf[n]
			if float(e_[1]) > a:
				continue
			var q: Vector2i = e_[0]
			tex.add(q.x, roundf(float(q.y) - z), q.x, float(q.y) * 2.0, WaterPal.I_HI if hi and e_[3] else e_[2], 0.65)
	tex.commit()


func paint(wp: WaterPaint) -> void:
	tex.paint(wp)
	for m in mist:
		var q: float = m.l / m.L
		var s := WaterPaint.scr(m.p.x, m.p.y, m.p.z)
		wp.at(m.p.x, m.p.y)
		wp.disc_a(s.x, s.y, 0.8 + q * 2.5, WaterPal.I_HI if m.s > 0.6 else WaterPal.I_BODY, 0.55 * (1.0 - q) * op())
		if q < 0.5 and m.s > 0.85:
			wp.px(s.x, s.y, WaterPal.WHITE)
