class_name AirParticles
extends RefCounted
## The air's small things (air physics phase 1): droplets and rain, mist, steam, dust,
## feathers, wisps, smoke and the wind streaks, moved by the air as the bench's partStep
## moves them. World cells (16 a tile), heights in the bench's px above the ground
## (drawn x height_scale art px, as the fire). Look only; each player runs their own.

const MAX_DROPS := 800
const MAX_STEAM := 150 # 350 until 2026-12-06 (Hurricane lag)
const MAX_PARTS := 900
const MAX_TRACERS := 260 # 420 until 2026-12-06
## Tracers tried a step (the bench's 70 over its field), here spread over the air's items.
const TRACER_TRIES := 70

## The bench's colours.
const C_AIR := Color8(238, 246, 251)
const C_AIR2 := Color8(169, 199, 221)
const C_DROP := Color8(93, 162, 232)
const C_BLUE := Color8(58, 111, 156)
const C_RAIN := Color8(156, 196, 230)
const C_STEAM := Color8(214, 219, 224)
const C_MIST := Color8(220, 245, 228)
const C_DUST := Color8(168, 154, 122)
const C_SMOKE := Color8(107, 102, 96)
const C_ICE := Color8(234, 246, 255)
const C_WH := Color8(194, 226, 247)
const C_WB := Color8(58, 132, 214)
const C_GREEN := Color8(143, 227, 154)
const C_RED := Color8(255, 107, 94)
const C_GOLD := Color8(255, 211, 107)
const C_CLOUD := Color8(89, 98, 107)
const C_CLOUD2 := Color8(61, 68, 75)

var rules: AirRulesDef
var height_scale := 1.55
## {x, y, z, vx, vy, vz, rain (0 / 1 / 2 healing), own, ice, dump}
var drops: Array = []
## {x, y, z, vx, vy, life, max}
var steam: Array = []
## {k, x, y, z, vx, vy, vz, l, L, ph, own}: dust, mist, feather, wisp, smoke, ember, plus, puddle
var parts: Array = []
## {x, y, z, h (PackedVector3Array), life, max, s}
var tracers: Array = []
## Splashes {x, y, t, ice}
var splash: Array = []
## Drops that reached flame low down this step: world cells (the fire cools there: FireEffects.extra_water).
var on_fire: Array = []
## The units the mist heals and torn water flies at this step: {"id", "pos" (world cells),
## "side" (+1 the viewer's side, -1 hostile), "z" (bench px)}.
var units: Array = []
var rng := RandomNumberGenerator.new()


func _init(r: AirRulesDef = null, seed := 0) -> void:
	rules = r if r != null else AirRulesDef.new()
	rng.seed = seed


func rnd() -> float:
	return rng.randf()


func add_drop(x: float, y: float, z: float, vx: float, vy: float, vz: float, rain := 0, own := 0.0) -> void:
	if drops.size() < MAX_DROPS:
		drops.append({"x": x, "y": y, "z": z, "vx": vx, "vy": vy, "vz": vz, "rain": rain, "own": own, "ice": false, "dump": false})


func add_steam(x: float, y: float, z: float) -> void:
	if steam.size() < MAX_STEAM:
		steam.append({"x": x, "y": y, "z": z, "vx": 0.0, "vy": 0.0, "life": 0.0, "max": 50.0 + rnd() * 40.0})


## At most this much mist at once (air physics phase 4: a rope torn apart in a storm made
## 800; the heal is the host's, the mist only shows it).
const MAX_MIST := 256
var _mist := 0
func add_part(k: String, x: float, y: float, z: float, vx: float, vy: float, vz: float, L: float, own := 0.0) -> Dictionary:
	if parts.size() >= MAX_PARTS or (k == "mist" and _mist >= MAX_MIST):
		return {}
	if k == "mist":
		_mist += 1
	var o := {"k": k, "x": x, "y": y, "z": z, "vx": vx, "vy": vy, "vz": vz, "l": 0, "L": L, "ph": rnd() * 6.0, "own": own}
	parts.append(o)
	return o


func dust(x: float, y: float, n: int, sp: float) -> void:
	for k in n:
		var a := rnd() * TAU
		var s := sp * (0.4 + rnd() * 0.8)
		add_part("dust", x + cos(a) * 0.8, y + sin(a) * 0.8, 0.5 + rnd(), cos(a) * s, sin(a) * s, 0.15 + rnd() * 0.25, 18.0 + rnd() * 14.0)


func is_empty() -> bool:
	return drops.is_empty() and steam.is_empty() and parts.is_empty() and tracers.is_empty() and splash.is_empty()


func clear() -> void:
	drops.clear(); steam.clear(); parts.clear(); tracers.clear(); splash.clear()


## One step (the bench's partStep). `burning(x, y)` is true where the fire may be (a window
## holding flames): drops low down there cool it and turn to steam.
static var prof := {}
func step(air: AirField, burning: Callable = Callable()) -> void:
	var t0 := Time.get_ticks_usec()
	var R := rules
	on_fire.clear()
	for k in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[k]
		# Rain needs no more than the streaks' grid (2026-12-06: a Hurricane's rain sampled
		# every drop exactly, about 14 ms a frame); bent water keeps the exact wind.
		var s := air.sample_coarse(Vector2(d.x, d.y), 4) if d.rain else air.sample(Vector2(d.x, d.y))
		var w: Vector2 = s.w
		var wl: float = s.lift
		var sp: float = s.spin
		var o: float = s.oxy
		d.vx += R.ddrag * (w.x - d.vx)
		d.vy += R.ddrag * (w.y - d.vy)
		d.vz += -0.12 + (wl + sp * R.spin_lift) * R.wlift * 0.12
		if d.rain and d.vz < -1.8:
			d.vz = -1.8
		if d.has("seek"): # torn water flies back at its caster
			var sk: Vector2 = d.seek - Vector2(d.x, d.y)
			var sl := sk.length() + 1.0
			d.vx += R.seek * sk.x / sl
			d.vy += R.seek * sk.y / sl
		d.x += d.vx; d.y += d.vy; d.z += d.vz
		if d.dump:
			if d.z <= 0.0:
				add_part("puddle", d.x, d.y, 0.0, 0.0, 0.0, 0.0, 200.0 + rnd() * 120.0)
				drops.remove_at(k)
			continue
		if not d.ice and sp > 0.3 and d.z > R.ice_z:
			d.ice = true # lifted high in a spin: it freezes
		var rel := Vector2(w.x - d.vx, w.y - d.vy).length()
		var wm := w.length()
		if not d.ice and not d.rain and (wm > R.mist_wind or sp > 0.4) and (rel > R.mist_at or rnd() < R.mist_rate * 0.5) and float(d.own) < 1.15:
			for n in 2:
				add_part("mist", d.x, d.y, d.z, d.vx * 0.5, d.vy * 0.5, 0.05, 150.0 + rnd() * 60.0, 1.0)
			drops.remove_at(k)
			continue
		if o < 0.5 and not d.ice and float(d.own) < 0.0 and rnd() < 0.05 * R.enemy_mul * (1.0 - o):
			add_steam(d.x, d.y, d.z) # starved: it boils off
			drops.remove_at(k)
			continue
		if burning.is_valid() and d.z < 24.0 and burning.call(d.x, d.y) and rnd() < 0.3:
			on_fire.append(Vector2(d.x, d.y)) # rain and spray on flame: it cools there and steams
			add_steam(d.x, d.y, d.z)
			drops.remove_at(k)
			continue
		if d.z <= 0.0:
			splash.append({"x": d.x, "y": d.y, "t": 8, "ice": d.ice})
			drops.remove_at(k)
	prof.drops = Time.get_ticks_usec() - t0
	_mist = 0
	for o in parts:
		if o.k == "mist":
			_mist += 1
	t0 = Time.get_ticks_usec()
	for k in range(splash.size() - 1, -1, -1):
		splash[k].t -= 1
		if splash[k].t <= 0:
			splash.remove_at(k)
	for k in range(steam.size() - 1, -1, -1):
		var s: Dictionary = steam[k]
		var a := air.sample_coarse(Vector2(s.x, s.y), 4)
		s.vx += 0.25 * (a.w.x - s.vx) + (rnd() - 0.5) * 0.03
		s.vy += 0.25 * (a.w.y - s.vy) + (rnd() - 0.5) * 0.03
		s.x += s.vx; s.y += s.vy
		s.z += 0.12 + maxf(-0.1, float(a.lift) * 0.6)
		if float(a.oxy) < 0.6:
			s.life += 3.0 # starved: steam collapses
		s.life += 1.0
		if s.life > s.max:
			steam.remove_at(k)
	prof.steam = Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	for k in range(parts.size() - 1, -1, -1):
		var o: Dictionary = parts[k]
		var a := air.sample_coarse(Vector2(o.x, o.y), 2 if o.k == "mist" else 4) # mist close, the rest on the streaks' grid
		var w: Vector2 = a.w
		var wl: float = a.lift
		var sp: float = a.spin
		o.l = int(o.l) + 1
		match str(o.k):
			"dust":
				o.vx += 0.2 * (w.x - o.vx); o.vy += 0.2 * (w.y - o.vy)
				o.vz += -0.03 + wl * 0.08 + sp * 0.04
				o.vx *= 0.95; o.vy *= 0.95
			"mist":
				_step_mist(o, w, wl, a)
			"ember":
				o.vz -= 0.04; o.vx *= 0.97; o.vy *= 0.97
			"smoke":
				o.vx += 0.2 * (w.x - o.vx); o.vy += 0.2 * (w.y - o.vy); o.vz = 0.15
			"plus":
				o.vz = 0.25; o.vx = 0.0; o.vy = 0.0
			"puddle":
				o.vx = 0.0; o.vy = 0.0; o.vz = 0.0
			"feather":
				o.vx += 0.15 * (w.x - o.vx) + cos(float(o.l) * 0.08 + float(o.ph)) * 0.02
				o.vy += 0.15 * (w.y - o.vy) + sin(float(o.l) * 0.06 + float(o.ph)) * 0.02
				o.vz = -0.08 + wl * 0.25 + sin(float(o.l) * 0.1 + float(o.ph)) * 0.05
			"wisp":
				o.vx += 0.3 * (w.x - o.vx); o.vy += 0.3 * (w.y - o.vy)
				o.vz = sin(float(o.l) * 0.15 + float(o.ph)) * 0.08 + (0.05 if float(o.z) < 10.0 else 0.0)
		o.x += o.vx; o.y += o.vy; o.z += o.vz
		if float(o.z) < 0.0:
			o.z = 0.0; o.vz = 0.0
		if int(o.l) >= int(o.L):
			parts.remove_at(k)
	prof.parts = Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	_step_tracers(air)
	prof.tracers = Time.get_ticks_usec() - t0


## Healing mist (the bench's mist kinds): orbiting an air sphere (flung out when it flings),
## an area that heals every ally in it once (`area`, at `area_at` frames), or drifting to the
## nearest ally and healing the first it reaches (an updraft's only on the water's side).
## Healing itself is the host's (air physics); this is the look and a "+" where it lands.
func _step_mist(o: Dictionary, w: Vector2, wl: float, a: Dictionary) -> void:
	var R := rules
	if o.has("orb"):
		var e = o.orb
		if e == null or AirField.amp(e) <= 0.0:
			o.erase("orb")
		elif int(e.get("fling", 0)) > 0:
			var ang: float = o.oa
			o.vx = cos(ang) * R.fling_v * 0.7; o.vy = sin(ang) * R.fling_v * 0.7; o.vz = 0.02
			o.erase("orb")
			o.l = mini(int(o.l), 60)
		else:
			o.oa = float(o.oa) + 0.06 * signf(float(e.gam) + 1e-6)
			o.x = float(e.x) + cos(o.oa) * float(e.R) - o.vx
			o.y = float(e.y) + sin(o.oa) * float(e.R) - o.vy
			o.z = 6.0 + sin(float(o.oa) * 3.0) * 3.0
			o.vx = 0.0; o.vy = 0.0; o.vz = 0.0
			o.l = mini(int(o.l), 40)
		return
	if o.has("area"):
		if float(o.vz) > 0.0 and float(o.l) > float(o.area_at) * 0.8:
			o.vz = -0.08
		o.vx *= 0.95; o.vy *= 0.95
		if int(o.l) == int(o.area_at):
			for u in units:
				if float(u.side) * float(o.own) > 0.0 and (u.pos as Vector2).distance_to(Vector2(o.x, o.y)) < float(o.area):
					add_part("plus", u.pos.x + (rnd() - 0.5) * 2.0, u.pos.y + (rnd() - 0.5) * 2.0, float(u.z) + 24.0, 0.0, 0.0, 0.25, 40.0, 1.0)
					o.used = true
		return
	o.vx += 0.3 * (w.x - o.vx); o.vy += 0.3 * (w.y - o.vy)
	o.vz = 0.03 + wl * 0.5
	if float(a.oxy) < 0.6:
		o.l = int(o.l) + 4 # starved: mist collapses
	if bool(o.get("used", false)) or int(o.l) <= 20:
		return
	var best = null
	var bd := 1e9
	for u in units:
		if float(u.side) * float(o.own) <= 0.0 or not _up_ok(o, u):
			continue
		var d := (u.pos as Vector2).distance_to(Vector2(o.x, o.y))
		if d < bd:
			bd = d
			best = u
	if best != null and bd < 80.0:
		var st := minf(0.45, 0.15 + bd * 0.01)
		o.x += st * (best.pos.x - o.x) / bd
		o.y += st * (best.pos.y - o.y) / bd
		if bd < R.heal_r and float(o.z) < float(best.z) + 30.0:
			o.used = true
			o.l = maxi(int(o.l), int(o.L) - 20)
			add_part("plus", best.pos.x, best.pos.y, float(best.z) + 24.0, 0.0, 0.0, 0.25, 40.0, 1.0)


## An updraft's mist heals only allies on the water's side of the column (within 90 degrees).
static func _up_ok(o: Dictionary, u: Dictionary) -> bool:
	if not o.has("up"):
		return true
	var up: Array = o.up
	var d: Vector2 = u.pos - Vector2(up[0], up[1])
	var l := d.length()
	if l < 0.001:
		return true
	return (d.x * float(up[2]) + d.y * float(up[3])) / l > 0.0


## The wind streaks: started at random where the wind blows, carried by it, gone where it dies.
func _step_tracers(air: AirField) -> void:
	var boxes := []
	for it in air.els + air.fronts:
		if bool(it.get("thin", false)) and rnd() < 0.75:
			continue # a quarter of the wind streaks round a thin front (Cyclone Spin, 2026-12-06)
		var b := AirField.bounds(it)
		if b.z > 0.0:
			boxes.append(b)
	if not boxes.is_empty():
		for n in TRACER_TRIES:
			if tracers.size() >= MAX_TRACERS:
				break
			var b: Vector3 = boxes[rng.randi() % boxes.size()]
			var x := b.x + (rnd() * 2.0 - 1.0) * b.z
			var y := b.y + (rnd() * 2.0 - 1.0) * b.z
			var a := air.sample_coarse(Vector2(x, y), 4)
			var ws: float = a.w.length()
			var wl: float = a.lift
			if (ws > 0.3 or wl > 0.3) and rnd() < minf(1.0, (ws + wl) * 0.6):
				tracers.append({"x": x, "y": y, "z": 2.0 + rnd() * 14.0, "h": PackedVector3Array(), "life": 0, "max": 22.0 + rnd() * 24.0, "s": ws})
	for k in range(tracers.size() - 1, -1, -1):
		var t: Dictionary = tracers[k]
		var a := air.sample_coarse(Vector2(t.x, t.y), 4)
		var h: PackedVector3Array = t.h
		h.append(Vector3(t.x, t.y, t.z))
		if h.size() > 5:
			h.remove_at(0)
		t.h = h
		t.x += a.w.x; t.y += a.w.y
		t.z = maxf(0.0, float(t.z) + float(a.lift) * 1.2)
		t.s = a.w.length() + maxf(0.0, float(a.lift))
		t.life = int(t.life) + 1
		if int(t.life) > int(t.max) or float(t.s) < 0.12 or float(t.z) > 70.0:
			tracers.remove_at(k)


# --- Drawing ----------------------------------------------------------------

## One item per tile holding something: {"airparts": self, "pos": tile, "list": [...]},
## the list's entries [kind, data]. With `air`, its fronts and shapes are drawn too
## (the bench's drawFronts and drawEls, as points [x, y, z, colour, alpha]).
func items(air: AirField = null) -> Array:
	var by := {}
	var put := func(x: float, y: float, kind: String, d) -> void:
		var t := MoveState.tile_of(AirField.world_of(Vector2(x, y)))
		if not by.has(t):
			by[t] = {"airparts": self, "pos": Vector2(t), "list": []}
		by[t].list.append([kind, d])
	for d in drops:
		put.call(d.x, d.y, "drop", d)
	for o in parts:
		put.call(o.x, o.y, "part", o)
	for s in steam:
		put.call(s.x, s.y, "steam", s)
	for s in splash:
		put.call(s.x, s.y, "splash", s)
	for t in tracers:
		put.call(t.x, t.y, "tracer", t)
	if air != null:
		for q in shape_points(air):
			put.call(q[0], q[1], "pt", q)
	return by.values()


## The air's own shapes as points: the fronts' lines and the elements' looks (`vis`).
func shape_points(air: AirField) -> Array:
	var out := []
	for q in air.fronts:
		if int(q.delay) > 0:
			continue
		_front_points(q, out)
	for e in air.els:
		_el_points(e, out)
	return out


func _ring(out: Array, x: float, y: float, r: float, z: float, c: Color, a: float, n: int, ph := 0.0, gaps := false) -> void:
	n = maxi(n, 1)
	for k in n:
		var t := float(k) / float(n) * TAU + ph
		if gaps and sin(t * 3.0) < -0.3:
			continue
		out.append([x + r * cos(t), y + r * sin(t), z, c, a])


func _front_points(q: Dictionary, out: Array) -> void:
	var a := float(q.a)
	var ca := cos(a)
	var sa := sin(a)
	var r := float(q.r)
	if bool(q.line):
		var hw := float(q.hw)
		var n := roundi(hw * 2.0)
		for k in n + 1:
			var l := -hw + k
			var x := float(q.ox) + ca * r - sa * l
			var y := float(q.oy) + sa * r + ca * l
			var edge := minf(1.0, (hw - absf(l)) / 8.0)
			for z in [4, 9, 14, 19]:
				if (k + z) % 5 != 0:
					out.append([x, y, float(z), C_AIR, 0.55 * edge])
		return
	var span := float(q.span)
	var a0 := a - span if span < PI else 0.0
	var a1 := a + span if span < PI else TAU
	var n := ceili((a1 - a0) * maxf(1.0, r) / 0.8)
	var fade := minf(1.0, (float(q.range) + float(q.th) - r) / (2.0 * float(q.th))) if float(q.c) > 0.0 else 1.0
	# `bold`: drawn that much more opaque, no dot skipped (Wind Fists, 2026-12-09 playtest:
	# its punches of air were too faint to see).
	var bold := float(q.get("bold", 1.0))
	var al := (0.85 if bool(q.blade) else 0.45) * fade * bold
	var thin := bool(q.get("thin", false)) # every other dot dropped (Cyclone Spin, 2026-12-06)
	for k in n + 1:
		if thin and k % 2 == 1:
			continue
		var t := a0 + (a1 - a0) * float(k) / float(n)
		var x := float(q.ox) + r * cos(t)
		var y := float(q.oy) + r * sin(t)
		var edge := minf(1.0, (span - absf(t - a)) / (span * 0.35)) if span < PI else 1.0
		if bool(q.low):
			out.append([x, y, 0.0, C_AIR, 0.7 * fade])
			out.append([x, y, 1.0, C_AIR2, 0.5 * fade])
		elif bool(q.blade):
			for z in range(6, 17):
				out.append([x, y, float(z), C_AIR, al * edge * (1.0 - absf(z - 11) / 6.0)])
		else:
			var Z: Array = [3, 7] if float(q.spin) != 0.0 else ([2, 5] if float(q.sign) < 0.0 else [4, 9, 14])
			if thin:
				Z = [5] # one layer (Cyclone Spin: a quarter of the dots in all, 2026-12-06)
			for m in Z.size():
				if (k + m * 3) % 7 == 0 and bold <= 1.0:
					continue
				var z := float(Z[m]) + roundf(sin(t * 5.0 + m * 2.0 + r * 0.3))
				out.append([x, y, z, C_AIR if m == 1 or thin else C_AIR2, al * edge * (1.1 if m == 1 or thin else 0.8)])


func _el_points(e: Dictionary, out: Array) -> void:
	var a := AirField.amp(e)
	if a <= 0.0:
		return
	var age := float(e.age)
	var x := float(e.x)
	var y := float(e.y)
	var rc := float(e.rc)
	match str(e.vis):
		"vortex":
			for rg in 4:
				_ring(out, x, y, rc * (0.6 + rg * 0.55), 2.0 + rg * 1.5, C_AIR, 0.42 * a * (1.0 - rg * 0.15), 10 + rg * 4,
						-age * 0.2 * (1.0 - rg * 0.15) + rg, true)
		"tornado":
			for rg in 8:
				var sx0 := sin(age * 0.07 + rg * 0.6) * rg * 0.35
				_ring(out, x + sx0, y, rc * (0.45 + rg * 0.3), 2.0 + rg * 5.0, C_AIR2 if rg > 5 else C_AIR, 0.5 * a, 8 + rg * 2,
						-age * 0.25 * (1.0 - rg * 0.05) + rg * 0.9, true)
		"updraft", "eye":
			for k in 16:
				var t := k * 2.4
				var r := rc * (0.3 + 0.6 * float((k * 37) % 10) / 10.0)
				var z0 := fmod(age * 1.4 + k * 9.0, 46.0)
				for z in range(int(z0), int(z0) + 7):
					out.append([x + r * cos(t), y + r * sin(t), float(z) + 2.0, C_AIR, 0.32 * a * (1.0 - z0 / 46.0)])
		"suffocate", "drain":
			var R0 := float(e.rv)
			for z in [6, 14, 22]:
				var zz := float(z) + (-6.0 if str(e.vis) == "drain" else 0.0)
				_ring(out, x, y, R0 * (1.0 if z == 14 else 0.8), zz, C_AIR, (0.55 if z == 14 else 0.3) * a * (0.7 + 0.3 * sin(age * 0.2)), 40, age * 0.02)
		"sphere":
			var Rr := float(e.R)
			var hz := Rr * 1.4
			for k in range(-4, 5):
				var hh := float(k) / 4.0
				var r := Rr * sqrt(1.0 - hh * hh * 0.92)
				_ring(out, x, y, r, hz * (1.0 + hh) * 0.9 + 2.0, C_AIR if k == 0 else C_AIR2, (0.55 if k == 0 else 0.35) * a,
						maxi(10, roundi(r * 6.0)), age * 0.05 * (1.0 if k % 2 else -1.0), true)
		"ball":
			var r := rc / 0.7
			for k in 3:
				_ring(out, x, y, r * (1.0 - k * 0.25), float(e.get("hz", 2.0)) * 0.5 + k * 1.5, C_AIR2 if k else C_AIR, 0.7 * a, 14, -age * 0.5 + k, true)
		"press":
			var R := float(e.R)
			var pul := 0.6 + 0.4 * sin(age * 0.25)
			_ring(out, x, y, R, 0.0, C_AIR, 0.65 * a * pul, roundi(R * 8.0))
			_ring(out, x, y, R * 0.97, 1.0, C_AIR2, 0.4 * a, roundi(R * 8.0))
		"hurricane":
			var Rr := float(e.R)
			for arm in 4:
				for k in 70:
					var t := float(k) / 70.0
					var r := Rr * (0.15 + 0.85 * t)
					var th := arm * 1.571 - age * 0.012 - t * 3.2
					out.append([x + r * cos(th), y + r * sin(th), 44.0 + float((k * 7) % 4), C_CLOUD if (k & 1) else C_CLOUD2, 0.55 * a * (1.0 - t * 0.5)])


## Screen position (canvas px) of a world-cell point z bench px above ground level h.
func screen(x: float, y: float, z: float, h: float) -> Vector2:
	var p := Iso.to_screen(AirField.world_of(Vector2(x, y)), h) - Vector2(0, z * height_scale * PixelCamera.ART_SCALE)
	var s := PixelCamera.ART_SCALE
	return (p / s).round() * s


func _px(canvas: CanvasItem, p: Vector2, c: Color, a := 1.0, dx := 0, dy := 0) -> void:
	if a <= 0.0:
		return
	var s := PixelCamera.ART_SCALE
	canvas.draw_rect(Rect2(p + Vector2(dx, dy) * s, Vector2(s, s)), Color(c, c.a * clampf(a, 0.0, 1.0)))


static func own_color(o: float) -> Color:
	if o >= 1.15:
		return C_GOLD
	if o > 0.2:
		return C_GREEN
	if o < -0.2:
		return C_RED
	return C_BLUE


## Draws one item; `h` is the ground height (levels) of its tile.
func draw(canvas: CanvasItem, item: Dictionary, h: float) -> void:
	for e in item.list:
		var kind: String = e[0]
		if kind == "pt":
			var q: Array = e[1]
			_px(canvas, screen(q[0], q[1], q[2], h), q[3], q[4])
			continue
		var d: Dictionary = e[1]
		match kind:
			"drop":
				var p := screen(d.x, d.y, d.z, h)
				if d.ice:
					_px(canvas, p, C_ICE); _px(canvas, p, C_WH, 1.0, 1, 0); _px(canvas, p, C_AIR2, 1.0, 0, 1)
				elif d.rain:
					_px(canvas, p, C_RAIN); _px(canvas, p, C_RAIN, 1.0, 0, -1)
				else:
					_px(canvas, p, C_DROP); _px(canvas, p, own_color(float(d.own)), 1.0, 0, 1)
			"steam":
				var p := screen(d.x, d.y, d.z, h)
				var a := 0.55 * (1.0 - float(d.life) / float(d.max))
				_px(canvas, p, C_STEAM, a)
				if float(d.life) < float(d.max) * 0.6:
					_px(canvas, p, C_STEAM, a * 0.7, 1, 0); _px(canvas, p, C_STEAM, a * 0.6, 0, -1)
			"splash":
				var p := screen(d.x, d.y, (8 - int(d.t)) >> 2, h)
				var c := C_ICE if d.ice else C_DROP
				_px(canvas, p, c, 1.0, -1, 0); _px(canvas, p, c, 1.0, 1, 0)
			"tracer":
				_draw_tracer(canvas, d, h)

			"part":
				_draw_part(canvas, d, h)


func _draw_part(canvas: CanvasItem, o: Dictionary, h: float) -> void:
	var p := screen(o.x, o.y, o.z, h)
	var q := float(o.l) / float(o.L)
	match str(o.k):
		"dust":
			_px(canvas, p, C_DUST, 0.7 * (1.0 - q))
		"mist":
			_px(canvas, p, C_MIST, 0.6 * (1.0 - q)); _px(canvas, p, C_MIST, 0.4 * (1.0 - q), 1, 0); _px(canvas, p, C_MIST, 0.25 * (1.0 - q), 0, -1)
		"ember":
			_px(canvas, p, Color8(255, 176, 48) if (int(o.l) & 2) else Color8(255, 226, 122))
		"smoke":
			_px(canvas, p, C_SMOKE, 0.5 * (1.0 - q)); _px(canvas, p, C_SMOKE, 0.3 * (1.0 - q), 1, -1)
		"puddle":
			var a := 0.55 * minf(1.0, (float(o.L) - float(o.l)) / 60.0)
			_px(canvas, p, C_WB, a, -1, 0); _px(canvas, p, C_DROP, a); _px(canvas, p, C_WB, a, 1, 0)
		"plus":
			var a := 1.0 - q
			for v in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				_px(canvas, p, Color8(127, 227, 160), a, v.x, v.y)
		"feather":
			_px(canvas, p, C_AIR); _px(canvas, p, C_AIR2, 1.0, 1 if ((int(o.l) >> 4) & 1) else -1, 0)
		"wisp":
			var a := 0.9 * (1.0 - q * q)
			var w := roundi(sin(float(o.l) * 0.3 + float(o.ph)) * 1.5)
			_px(canvas, p, C_AIR, a); _px(canvas, p, C_AIR, a * 0.8, 1, w); _px(canvas, p, C_AIR2, a * 0.6, -1, -w)


func _draw_tracer(canvas: CanvasItem, t: Dictionary, h: float) -> void:
	var pts: PackedVector3Array = t.h
	var n := pts.size()
	if n < 2:
		return
	var life := minf(1.0, minf(float(t.life) / 6.0, (float(t.max) - float(t.life)) / 8.0))
	var a0 := minf(0.85, 0.25 + float(t.s) * 0.3) * life
	var last := screen(t.x, t.y, t.z, h)
	var s := PixelCamera.ART_SCALE
	for k in range(n - 1, -1, -1):
		var p := screen(pts[k].x, pts[k].y, pts[k].z, h)
		var c := C_AIR if k > n - 3 else C_AIR2
		var steps := maxi(1, int(maxf(absf(p.x - last.x), absf(p.y - last.y)) / s))
		for i in steps + 1:
			var at := (last + (p - last) * float(i) / float(steps)) / s
			_px(canvas, at.round() * s, c, a0 * float(k + 1) / float(n))
		last = p


## The screen box of one tile's pieces (WorldView redraws the terrain in front of it, so
## walls and ledges cover the air as they cover units). Tracers count their whole trail.
func rect_of(item: Dictionary, h: float) -> Rect2:
	var box := Rect2()
	var first := true
	for e in item.list:
		var pts: Array = []
		if e[0] == "pt":
			var q: Array = e[1]
			pts.append(screen(q[0], q[1], q[2], h))
		else:
			var d: Dictionary = e[1]
			pts.append(screen(d.x, d.y, d.get("z", 0.0), h))
			if e[0] == "tracer":
				for v in (d.h as PackedVector3Array):
					pts.append(screen(v.x, v.y, v.z, h))
		for p in pts:
			if first:
				box = Rect2(p, Vector2.ZERO)
				first = false
			else:
				box = box.expand(p)
	var pad := 3.0 * PixelCamera.ART_SCALE # a piece's own few pixels round its point
	return box.grow(pad)
