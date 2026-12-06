class_name WaterParts
extends RefCounted
## The Water bench's particles and foam (addP, splashAt, chips, sparkle, pluses, foamBurst,
## foamStep, foamSmall, drawParts, drawFoam), stepped 60 times a second. Positions are
## ground px (absolute) with z in absolute art px (8 a level); `ground_z(gx, gy)` gives
## the ground's height there.

const MAX := 2000

var parts: Array = []  ## {k, X, Y, z, vx, vy, vz, l, L, ...}
var foam: Array = []   ## {x, y, z, vx, vy, vz, r, l, L}
var ground_z: Callable = func(_gx: float, _gy: float) -> float: return 0.0
var rng := RandomNumberGenerator.new()


func rnd() -> float:
	return rng.randf()


func add(o: Dictionary) -> void:
	if parts.size() < MAX:
		parts.append(o)


func splash_at(X: float, Y: float, z: float, n: int, sp := 1.0) -> void:
	for k in n:
		var a := rnd() * TAU
		var s := (0.3 + rnd() * 0.9) * sp
		add({"k": "drop", "X": X, "Y": Y, "z": z, "vx": cos(a) * s, "vy": sin(a) * s, "vz": 0.6 + rnd() * 1.2, "l": 0.0, "L": 30.0 + rnd() * 20.0})


func chips(X: float, Y: float, z: float, n: int, dx := 0.0, dy := 0.0, sp := 1.0) -> void:
	for k in n:
		var a := rnd() * TAU
		var s := (0.3 + rnd() * 0.9) * sp
		add({"k": "chunk", "X": X, "Y": Y, "z": z, "vx": cos(a) * s + dx, "vy": sin(a) * s + dy, "vz": 0.4 + rnd() * 1.4,
				"l": 0.0, "L": 30.0 + rnd() * 20.0, "sz": 2, "hi": k % 3 == 0, "gnd": false})


func sparkle(X: float, Y: float, z: float, n: int, sx := 10.0, sz := 10.0) -> void:
	for k in n:
		add({"k": "spark", "X": X + (rnd() - 0.5) * sx, "Y": Y + (rnd() - 0.5) * sx * 0.6, "z": z + rnd() * sz, "l": 0.0, "L": 8.0 + rnd() * 8.0})


func pluses(X: float, Y: float, z: float) -> void:
	for k in 3:
		add({"k": "plus", "X": X + (rnd() - 0.5) * 10.0, "Y": Y + (rnd() - 0.5) * 4.0, "z": z + 20.0 + rnd() * 14.0, "l": -k * 6.0, "L": 40.0})


## Drops thrown back off a tall block (splashWall).
func splash_wall(X: float, Y: float, gx: float, gy: float, H: float, n: int) -> void:
	for k in n:
		var l := (rnd() - 0.5) * 2.0
		add({"k": "drop", "X": X - gy * l * 6.0, "Y": Y + gx * l * 6.0, "z": ground_z.call(X, Y) + 1.0 + rnd() * H,
				"vx": -gx * (0.3 + rnd() * 0.9) + (rnd() - 0.5) * 0.8, "vy": -gy * (0.3 + rnd() * 0.9) + (rnd() - 0.5) * 0.8,
				"vz": 1.4 + rnd() * 2.2, "l": 0.0, "L": 40.0 + rnd() * 16.0})


## A burst of white water against a block (foamBurst; CRASH_V 4): `n` blobs across the
## width `w`, up to `H` high, thrown back along -(gx, gy).
## `z0`: the ground the wave ran on (art px; the block itself is higher).
func foam_burst(X: float, Y: float, gx: float, gy: float, w: float, H: float, n: int, z0 := NAN) -> void:
	var px_ := -gy
	var py_ := gx
	if is_nan(z0):
		z0 = ground_z.call(X, Y)
	for k in n:
		var l := (rnd() - 0.5) * w
		foam.append({"x": X - gx * 3.0 + px_ * l, "y": Y - gy * 3.0 + py_ * l, "z": z0 + 2.0 + rnd() * H,
				"vx": -gx * (0.4 + rnd() * 0.9) + px_ * (rnd() - 0.5) * 0.8, "vy": -gy * (0.4 + rnd() * 0.9) + py_ * (rnd() - 0.5) * 0.8,
				"vz": 1.2 + rnd() * 1.6, "r": 1.0 + rnd() * 1.5, "l": 0.0, "L": 34.0 + rnd() * 16.0, "g": z0})


func foam_small(X: float, Y: float, Z: float, vx: float, vy: float, n: int) -> void:
	for k in n:
		foam.append({"x": X + (rnd() - 0.5) * 2.0, "y": Y + (rnd() - 0.5) * 2.0, "z": Z + (rnd() - 0.5) * 2.0,
				"vx": vx * 0.3 + (rnd() - 0.5) * 0.5, "vy": vy * 0.3 + (rnd() - 0.5) * 0.5, "vz": 0.2 + rnd() * 0.4,
				"r": 0.6 + rnd() * 0.8, "l": 0.0, "L": 16.0 + rnd() * 10.0, "g": ground_z.call(X, Y)})


## One frame (the bench's particle and foam step).
func step() -> void:
	for p in foam:
		p.l += 1.0
		p.x += p.vx
		p.y += p.vy
		p.z = maxf(float(p.g), p.z + p.vz)
		p.vx *= 0.9
		p.vy *= 0.9
		p.vz = p.vz * 0.86 - 0.03
		p.r += 0.06
		if int(p.l) == roundi(p.L * 0.6) and rnd() < 0.6:
			add({"k": "drop", "X": p.x, "Y": p.y, "z": p.z, "vx": 0.0, "vy": 0.0, "vz": -0.2, "l": 0.0, "L": 30.0})
	foam = foam.filter(func(p): return p.l < p.L)
	for o in parts:
		o.l += 1.0
		if o.l < 0.0:
			continue
		match o.k:
			"drop":
				o.vx *= 0.92
				o.vy *= 0.92
				o.vz -= 0.12
				o.X += o.vx
				o.Y += o.vy
				o.z += o.vz
				var g: float = ground_z.call(o.X, o.Y)
				if o.z <= g:
					o.z = g
					if not o.get("land", false):
						o.land = true
						o.L = minf(o.L, o.l + 14.0)
					o.vx = 0.0
					o.vy = 0.0
					o.vz = 0.0
			"chunk":
				o.vz -= 0.15
				o.X += o.vx
				o.Y += o.vy
				o.z += o.vz
				var g: float = ground_z.call(o.X, o.Y)
				if o.z <= g:
					o.z = g
					o.vz *= -0.3
					o.vx *= 0.45
					o.vy *= 0.45
					o.gnd = true
			"rain":
				o.z += o.vz
				var g: float = ground_z.call(o.X, o.Y)
				if o.z <= g:
					o.z = g
					if not o.get("land", false):
						o.land = true
						o.L = o.l + 6.0
					o.vz = 0.0
			"mote", "plus", "bmist":
				o.z += 0.3 if o.k == "plus" else 0.15
				o.X += float(o.get("vx", 0.0))
				o.Y += float(o.get("vy", 0.0))
	parts = parts.filter(func(o): return o.l < o.L)


## Draws everything (drawParts, drawFoam). `pal`: the water palette; `streak`: Healing
## Rain's streak length; `moon_c`: the Moon mote colour.
func paint(wp: WaterPaint, pal: Dictionary, streak := 3.0, moon_c := Color("E3F0FB")) -> void:
	var bp := WaterPal.blood(0.0, 0.0)
	for o in parts:
		if o.l < 0.0:
			continue
		var s := WaterPaint.scr(o.X, o.Y, o.z)
		var q: float = o.l / o.L
		wp.at(o.X, o.Y)
		match o.k:
			"drop":
				var g: float = ground_z.call(o.X, o.Y)
				var gs := WaterPaint.scr(o.X, o.Y, g)
				if o.z > g + 1.0:
					wp.shade(gs.x, gs.y, 0.75)
				if o.get("land", false):
					if q < 0.85:
						wp.px(gs.x - 1, gs.y, pal.out)
						wp.px(gs.x, gs.y, pal.body)
						wp.px(gs.x + 1, gs.y, pal.out)
				else:
					wp.px(s.x, s.y + 1, pal.out)
					wp.px(s.x, s.y, pal.drop)
			"rain":
				if o.get("land", false):
					wp.px(s.x - 1, s.y, WaterPal.HI)
					wp.px(s.x + 1, s.y, WaterPal.HI)
				else:
					for k in roundi(streak):
						wp.bl(s.x, s.y - k, WaterPal.DROP if k > 0 else WaterPal.HI, 0.85)
					var g: float = ground_z.call(o.X, o.Y)
					var gs := WaterPaint.scr(o.X, o.Y, g)
					wp.shade(gs.x, gs.y, 0.85)
			"chunk":
				var melt := q > 0.75
				var c: Color = WaterPal.DROP if melt else (WaterPal.I_HI if o.hi else WaterPal.I_BODY)
				wp.rect(s.x + 1, s.y + 1, o.sz, 1, WaterPal.I_OUT)
				wp.px(s.x, s.y, c)
				if int(o.sz) > 2:
					wp.px(s.x + 1, s.y, c)
					wp.px(s.x, s.y - 1, WaterPal.I_HI)
				if not o.gnd:
					var gs := WaterPaint.scr(o.X, o.Y, ground_z.call(o.X, o.Y))
					wp.shade(gs.x, gs.y, 0.75)
			"spark":
				wp.px(s.x, s.y, WaterPal.I_HI)
				if q < 0.4:
					wp.px(s.x - 1, s.y, WaterPal.I_HI)
					wp.px(s.x + 1, s.y, WaterPal.I_HI)
					wp.px(s.x, s.y - 1, WaterPal.I_HI)
					wp.px(s.x, s.y + 1, WaterPal.I_HI)
			"ring":
				var r: float = 4.0 + o.l * 2.2
				for k in 28:
					var a := float(k) / 28.0 * TAU
					wp.bl(s.x + cos(a) * r, s.y - 14.0 + sin(a) * r * 0.5, WaterPal.I_HI, 0.8 * (1.0 - q))
			"mote":
				wp.bl(s.x, s.y, moon_c, 0.9 * (1.0 - q))
			"plus":
				var a := 1.0 - q
				wp.bl(s.x, s.y, WaterPal.HEAL, a)
				wp.bl(s.x - 1, s.y, WaterPal.HEAL, a)
				wp.bl(s.x + 1, s.y, WaterPal.HEAL, a)
				wp.bl(s.x, s.y - 1, WaterPal.HEAL, a)
				wp.bl(s.x, s.y + 1, WaterPal.HEAL, a)
			"bmist":
				wp.bl(s.x, s.y, bp.hi, 0.6 * (1.0 - q))
	if foam.is_empty():
		return
	var fc := WaterPaint.mix(pal.hi, WaterPal.FOAM_W, 0.5)
	for p in foam:
		var s := WaterPaint.scr(p.x, p.y, p.z)
		var q: float = p.l / p.L
		var a := (1.0 - q) * 0.85
		wp.at(p.x, p.y)
		wp.disc_a(s.x, s.y, p.r, fc, a)
		if p.r > 1.6:
			wp.disc_a(s.x - 0.5, s.y - 0.5, p.r * 0.5, WaterPal.FOAM_W, a * 0.8)
