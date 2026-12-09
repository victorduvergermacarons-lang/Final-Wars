class_name AirKinds
extends RefCounted
## The Air abilities' looks (air physics): each ability's run() of air-ability-reference.html,
## adding its fronts and elements to the AirField. Settings at Air Mastery x blend the
## approved mastery-0 values toward the limit by g = x / (180 + x).
## Every Air ability (phase 3). Gameplay is the host's; these follow its events and, for
## what moves on the host (Tornado, the riders, the sphere's holder), its positions through
## `world`:
##   "parts": AirParticles (dust, wisps, feathers, rain)
##   "pos": Callable(actor id) -> Variant: the actor's cell point now, or null
##   "vel": Callable(actor id) -> Vector2: its velocity in cells a frame
##   "entity": Callable(kind, caster id) -> Dictionary: the host's live area (its "pos" in
##             world tiles, "wet" for a Storm Front), {} once it has ended
##   "gliders": Callable() -> Array: cell points of the viewer's side gliding now (Weightless)
##   "target": the target's actor id (Air Sphere, Updraft, Suffocate, Stolen Breath)

## Wind Fists (A24): its front's opacity multiplier and the wisps each punch throws.
const WIND_FISTS_BOLD := 2.0
const WIND_FISTS_WISPS := 3


static func has(id: StringName) -> bool:
	return AirSettings.has(id)


## Starts an ability's air: `from` the caster's cell (world cells), `to` the aim's,
## `side` the caster's side for the viewer. A held ability (Gust) puffs while
## `held.call()` is true. Returns the cast's state.
static func start(air: AirField, id: StringName, from: Vector2, to: Vector2, mastery: float, side := 1.0,
		held: Callable = Callable(), caster_id := -1, aim: Callable = Callable(), world := {}) -> Dictionary:
	var P := AirSettings.settings(&"A21" if id == &"A15" and bool(world.get("eye", false)) else id, mastery)
	var a := (to - from).angle() if to.distance_to(from) > 0.01 else 0.0
	var c := {"id": id, "P": P, "a": a, "from": from, "to": to, "side": side, "ct": 0, "rng": RandomNumberGenerator.new()}
	(c.rng as RandomNumberGenerator).seed = hash([id, from, to])
	var hand := from + Vector2(cos(a), sin(a)) * 3.0
	if held.is_valid():
		world = world.duplicate()
		world.held = held # a held channel's look lasts while it flows (Suffocate)
	# Push abilities turn enemy flame back (in their first frames, or while held: air physics phase 2).
	if id in [&"A01", &"A05"]:
		air.add_push({"caster_id": caster_id, "from": from, "angle": a, "side": side, "mode": 1.0})
	elif id == &"A02" or id == &"A25":
		air.add_push({"caster_id": caster_id, "from": from, "angle": a, "side": side, "mode": 1.0, "held": held, "aim": aim})
	match id:
		&"A01", &"A24":
			var front := {"ox": hand.x, "oy": hand.y, "a": a, "c": P.spd, "th": 3.0, "s0": P.str, "range": P.range,
					"span": P.arc * PI / 360.0, "carry": P.carry, "wake": 0.2, "side": side}
			if id == &"A24":
				# Wind Fists drawn bolder, with wisps shot off the fist (2026-12-09 playtest:
				# too faint). WIND_FISTS_BOLD: the front's opacity x that.
				front.bold = WIND_FISTS_BOLD
				var sp: float = P.spd * 0.9
				for k in WIND_FISTS_WISPS:
					var off := (float(k) - float(WIND_FISTS_WISPS - 1) * 0.5) * 1.5
					_wisp(world, hand.x - sin(a) * off, hand.y + cos(a) * off, 9.0 + float(k % 2) * 3.0,
							cos(a) * sp, sin(a) * sp, float(P.range) / sp)
			air.add_front(front)
			var life := maxi(1, roundi(P.range / (P.spd * 0.6)))
			for sg in [-1.0, 1.0]:
				air.add_el({"k": "vort", "x": hand.x - sin(a) * 2.5 * sg, "y": hand.y + cos(a) * 2.5 * sg, "gam": -sg * P.eddy, "rc": 2.0,
						"dx": cos(a) * P.spd * 0.6, "dy": sin(a) * P.spd * 0.6, "life": life, "fin": 4, "fout": 18, "side": side})
		&"A02", &"A25":
			air.runners.append(func(_f: int) -> bool:
				if not held.is_valid() or not bool(held.call()):
					return false
				var rng: RandomNumberGenerator = c.rng
				var aa := float(aim.call()) if aim.is_valid() else float(c.a)
				# From the caster as it is now (2026-12-06, user: Airflow's air didn't come
				# out of the middle of the hero once he had moved).
				var now_at = world.pos.call(caster_id) if world.has("pos") and caster_id >= 0 else null
				if now_at is Vector2:
					c.from = now_at
				var hnd: Vector2 = c.from + Vector2(cos(aa), sin(aa)) * 3.0
				var n: float = P.rate
				while n > 0.0:
					if n < 1.0 and rng.randf() > n:
						break
					n -= 1.0
					# Even on both sides of the aim, each puff curling outward (2026-12-06,
					# user: it looked lopsided).
					c.ct = -int(c.ct) if int(c.ct) != 0 else 1
					var sg := float(c.ct)
					var ang: float = aa + sg * rng.randf() * 0.5 * float(P.cone) * PI / 180.0
					var v: Vector2 = Vector2(cos(ang), sin(ang)) * float(P.spd)
					air.add_el({"k": "blob", "x": hnd.x, "y": hnd.y, "vx": v.x, "vy": v.y, "dx": v.x, "dy": v.y, "str": 1.0,
							"rc": P.size, "gam": -sg * rng.randf() * P.curl, "life": maxi(1, roundi(P.range / P.spd)),
							"fin": 4, "fout": 14, "side": side})
				return true)
		&"A05":
			air.add_front({"ox": hand.x, "oy": hand.y, "a": a, "c": P.spd, "th": P.thick, "s0": P.str, "range": P.range,
					"span": P.arc * PI / 360.0, "wake": 0.3, "carry": P.carry, "side": side})
		&"A06":
			# At the aim, where the host pulls and the area is shown (2026-12-06, user: it was
			# drawn a tile ahead of the hero); it lasts through its three pulls.
			air.add_el({"k": "vort", "x": to.x, "y": to.y, "gam": P.spin, "q": -P.pull, "rc": P.rc, "lift": P.lift,
					"life": maxi(1, roundi((AirEntities.VORTEX_PULL_EVERY * 2.0 + 0.6) * 60.0)), "vis": "vortex", "side": side})
		_:
			_more(air, id, P, c, from, to, a, hand, side, caster_id, world)
	return c


static func _secs(t: float) -> int:
	return maxi(1, roundi(t * 60.0))


static func _parts(world: Dictionary) -> AirParticles:
	return world.get("parts") as AirParticles


## Where an actor is now (cells), else `fallback`.
static func _pos(world: Dictionary, id: int, fallback: Vector2) -> Vector2:
	var f: Callable = world.get("pos", Callable())
	if id < 0 or not f.is_valid():
		return fallback
	var p: Variant = f.call(id)
	return p if p is Vector2 else fallback


static func _dust(world: Dictionary, x: float, y: float, n: int, sp: float) -> void:
	var pp := _parts(world)
	if pp != null:
		pp.dust(x, y, n, sp)


static func _wisp(world: Dictionary, x: float, y: float, z: float, vx: float, vy: float, life: float) -> void:
	var pp := _parts(world)
	if pp != null:
		pp.add_part("wisp", x, y, z, vx, vy, 0.0, life)


## The other abilities' run() of the bench.
static func _more(air: AirField, id: StringName, P: Dictionary, c: Dictionary, from: Vector2, to: Vector2, a: float,
		hand: Vector2, side: float, caster_id: int, world: Dictionary) -> void:
	var rng: RandomNumberGenerator = c.rng
	var ca := cos(a)
	var sa := sin(a)
	var target_id := int(world.get("target", -1))
	match id:
		&"A22": # Air Blade: a thin cutting blade
			air.add_front({"ox": hand.x, "oy": hand.y, "a": a, "c": P.spd, "th": 1.2, "s0": P.str, "range": P.range,
					"span": P.width * PI / 360.0, "cut": P.cut, "gap": P.gap, "blade": true, "side": side})
		&"A04": # Wind Snare: a tight gust flying straight, spinning flame round it
			var life := _secs(float(P.range) / float(P.spd) / 60.0)
			var sn := air.add_el({"k": "snare", "x": hand.x, "y": hand.y, "dx": ca * P.spd, "dy": sa * P.spd, "vx": ca * P.spd,
					"vy": sa * P.spd, "str": 1.0, "R": P.R, "gam": P.spin, "q": P.heat, "rc": P.R, "lift": P.cool,
					"life": life, "fin": 1, "fout": 4, "vis": "snare", "side": side})
			air.runners.append(func(_f: int) -> bool:
				if not air.els.has(sn):
					return false
				if int(sn.age) % 2 == 0:
					_wisp(world, float(sn.x) + (rng.randf() - 0.5) * float(P.R), float(sn.y) + (rng.randf() - 0.5) * float(P.R),
							8.0 + rng.randf() * 6.0, float(sn.dx) * 0.2, float(sn.dy) * 0.2, 18.0)
				return true)
		&"A07": # Stolen Breath: air drawn out of a wide circle at the target, pale wisps spiralling in
			var tg := _pos(world, target_id, to)
			var L := _secs(P.max)
			var v := air.add_el({"k": "void", "no_ally": true, "x": tg.x, "y": tg.y, "rc": P.rv * 0.5, "rv": P.rv, "ox": P.left,
					"q": 0.0, "gam": P.draw * 0.6, "life": L + 20, "fin": 15, "fout": 20, "vis": "drain", "side": side})
			air.runners.append(func(_f: int) -> bool:
				var ct := int(v.age)
				if ct >= L or not air.els.has(v):
					return false
				var n := float(P.rate) * 2.0
				while n > 0.0:
					if n < 1.0 and rng.randf() > n:
						break
					n -= 1.0
					var t := rng.randf() * TAU
					var r := float(P.rv) * (0.6 + rng.randf() * 0.5)
					_wisp(world, float(v.x) + cos(t) * r, float(v.y) + sin(t) * r, 6.0 + rng.randf() * 10.0,
							-sin(t) * float(P.draw) - cos(t) * 0.3, cos(t) * float(P.draw) - sin(t) * 0.3, 30.0 + rng.randf() * 20.0)
				return true)
		&"A09": # Air Scooter: a spinning ball under the hero, blowing outward, eddies in its wake
			var L := _secs(P.dur)
			var b := air.add_el({"k": "vort", "x": from.x, "y": from.y, "gam": P.spin, "q": P.blow, "rc": P.ball * 0.7, "lift": 0.15,
					"life": L, "fin": 8, "fout": 10, "vis": "ball", "side": side,
					"follow": func(e: Dictionary) -> void:
						var p := _pos(world, caster_id, Vector2(e.x, e.y))
						e.x = p.x
						e.y = p.y
						e.hz = float(P.ball) * 1.4 * minf(1.0, minf(float(e.age) / 8.0, float(L - int(e.age)) / 8.0))})
			air.runners.append(func(_f: int) -> bool:
				var ct := int(b.age)
				if ct >= L or not air.els.has(b):
					return false
				if ct % 5 == 0:
					air.add_el({"k": "vort", "x": b.x, "y": b.y, "gam": (0.7 if ct % 10 else -0.7), "rc": 2.0, "life": 30, "fin": 2,
							"fout": 20, "side": side})
				return true)
		&"A17": # Storm Front: a wall rolling forward; rain behind it once the host says it is wet
			var ent: Callable = world.get("entity", Callable())
			air.add_front({"line": true, "ox": from.x + ca * 3.0, "oy": from.y + sa * 3.0, "a": a, "c": P.spd, "th": 4.0,
					"s0": P.str, "range": P.range, "hw": P.width / 2.0, "wake": 0.5, "carry": 0.3, "side": side,
					"each": func(q: Dictionary, _s: float) -> void:
						var wet := false
						if ent.is_valid():
							wet = bool((ent.call("storm_front", caster_id) as Dictionary).get("wet", false))
						var qa := float(q.a)
						var qc := cos(qa)
						var qs := sin(qa)
						var pp := _parts(world)
						var n := float(P.rain) if wet else 0.0
						while n > 0.0 and pp != null:
							if n < 1.0 and rng.randf() > n:
								break
							n -= 1.0
							var d := float(q.r) - 2.0 - rng.randf() * 16.0
							var l := (rng.randf() - 0.5) * float(q.hw) * 2.0
							if d < 0.0:
								continue
							pp.add_drop(float(q.ox) + qc * d - qs * l, float(q.oy) + qs * d + qc * l, 40.0 + rng.randf() * 8.0,
									qc * 0.3, qs * 0.3, -1.6, 2, side)
						if rng.randf() < float(P.gusts):
							var d := float(q.r) - 4.0 - rng.randf() * 10.0
							var l := (rng.randf() - 0.5) * float(q.hw) * 2.0
							air.add_el({"k": "vort", "x": float(q.ox) + qc * d - qs * l, "y": float(q.oy) + qs * d + qc * l,
									"gam": (-1.0 if rng.randf() < 0.5 else 1.0) * (1.0 + rng.randf() * 0.8), "rc": 2.5,
									"dx": qc * 0.3, "dy": qs * 0.3, "life": 50, "fin": 8, "fout": 30, "side": side})})
		&"A11": # Air Sphere: a spinning bubble round its holder, moving with him
			var holder := target_id if target_id >= 0 else caster_id
			var foe := bool(world.get("foe", false))
			var p0 := _pos(world, holder, to)
			air.add_el({"k": "shell", "caster": caster_id, "foe": foe, "x": p0.x, "y": p0.y, "R": P.R, "th": 1.4, "gam": P.spin, "q": P.push * 0.3,
					"life": _secs(P.dur), "fin": 10, "fout": 25, "carry": 0.0, "vis": "sphere", "side": side,
					"follow": func(e: Dictionary) -> void:
						var p := _pos(world, holder, Vector2(e.x, e.y))
						e.x = p.x
						e.y = p.y})
		&"A14": # Wind Walk: bursts at take-off and landing, a streak of wind along the dash
			var L := _secs(P.dashT)
			var burst := func(x: float, y: float) -> void:
				air.add_front({"ox": x, "oy": y, "a": 0.0, "c": 0.9, "th": 1.5, "s0": P.burst, "range": 9.0, "low": true, "side": side})
				_dust(world, x, y, 8, 0.5)
			burst.call(from.x, from.y)
			var u := (to - from).normalized() if to.distance_to(from) > 0.01 else Vector2.RIGHT
			var ct := [0]
			air.runners.append(func(_f: int) -> bool:
				ct[0] += 1
				var t := float(ct[0]) / float(L)
				var t2 := t * t * (3.0 - 2.0 * t)
				var p := from.lerp(to, t2)
				air.add_el({"k": "blob", "x": p.x, "y": p.y, "vx": u.x * P.wake, "vy": u.y * P.wake, "str": 1.0, "rc": 2.2,
						"life": 24, "fin": 1, "fout": 18, "side": side})
				if ct[0] >= L:
					burst.call(to.x, to.y)
					return false
				return true)
		&"A16": # Updraft: a column of rising air at the target
			var tg := _pos(world, target_id, to)
			air.add_el({"k": "vort", "x": tg.x, "y": tg.y, "gam": P.spin, "q": -P.pull, "rc": P.rc, "lift": P.lift,
					"life": _secs(2.0), "vis": "updraft", "side": side})
		&"A12": # Suffocate: air spun out of a wide sphere round the target and held out
			var tg := _pos(world, target_id, to)
			air.add_el({"k": "void", "tgt": target_id, "no_ally": true, "damp": true, "x": tg.x, "y": tg.y, "rc": P.rv * 0.8, "rv": P.rv, "ox": P.left,
					"q": P.push, "life": _secs(1.0) + 25, "fin": 15, "fout": 25, "vis": "suffocate", "side": side,
					"follow": func(e: Dictionary) -> void:
						# Held (2026-12-06, user): the sphere stays while Square is held.
						var hd: Callable = world.get("held", Callable())
						if hd.is_valid() and bool(hd.call()):
							e.life = maxi(int(e.life), int(e.age) + int(e.fout) + 2)
						var p := _pos(world, target_id, Vector2(e.x, e.y))
						e.x = p.x
						e.y = p.y})
		&"A19": # Sky Dancer: a downwash under the hero, a streak of wind behind, wisps
			var L := _secs(P.dur)
			var vel: Callable = world.get("vel", Callable())
			var b := air.add_el({"k": "vort", "x": from.x, "y": from.y, "q": P.down, "rc": 3.0, "lift": -0.3, "life": L, "fin": 15,
					"fout": 15, "side": side,
					"follow": func(e: Dictionary) -> void:
						var p := _pos(world, caster_id, Vector2(e.x, e.y))
						e.x = p.x
						e.y = p.y})
			air.runners.append(func(_f: int) -> bool:
				var ct := int(b.age)
				if ct >= L or not air.els.has(b):
					return false
				var v: Vector2 = vel.call(caster_id) if vel.is_valid() else Vector2.ZERO
				var sp := v.length()
				if sp > 0.05 and ct % 2 == 0:
					air.add_el({"k": "blob", "x": b.x, "y": b.y, "vx": v.x / sp * P.trail, "vy": v.y / sp * P.trail, "dx": v.x * 0.3,
							"dy": v.y * 0.3, "str": 1.0, "rc": 2.2, "life": 30, "fin": 2, "fout": 22, "side": side})
				if ct % 3 == 0:
					_wisp(world, float(b.x), float(b.y), float(P.height) + 8.0, 0.0, 0.0, 24.0)
				return true)
		&"A10": # Tornado: a spinning column with suction at its foot, where the host has it
			var ent: Callable = world.get("entity", Callable())
			air.add_el({"k": "vort", "x": to.x, "y": to.y, "gam": P.spin, "q": -P.pull, "rc": P.rc, "lift": P.lift,
					"life": _secs(5.0), "ph": rng.randf() * 9.0, "vis": "tornado", "side": side,
					"follow": func(e: Dictionary) -> void:
						if not ent.is_valid():
							return
						var en: Dictionary = ent.call("tornado", caster_id)
						if en.is_empty():
							e.life = mini(int(e.life), int(e.age) + int(e.fout))
							return
						var p := AirField.cell_of(Vector2(en.pos))
						e.x = lerpf(float(e.x), p.x, 0.3)
						e.y = lerpf(float(e.y), p.y, 0.3)})
		&"A13": # Cyclone Spin: rings of spinning air thrown out all round
			var n := roundi(float(P.rings))
			# Every ring thrown as the spin starts (2026-12-06, user: a second round of
			# rings came after the spin): a few frames apart, not P.gap.
			var g := 3
			for k in n:
				air.add_front({"ox": from.x, "oy": from.y, "a": 0.0, "c": P.spd, "th": 4.0, "s0": P.str, "range": P.range,
						"spin": P.spin, "wake": 0.15, "carry": P.carry, "delay": k * g, "side": side, "thin": true})
		&"A18": # Pressure Lock: a ring closing in, then the air pressed down and held
			var r0 := float(P.R) * 1.6
			var pe := [null]
			from = to # it closes on the aimed point (the bench's tg)
			air.add_front({"ox": from.x, "oy": from.y, "a": 0.0, "r": r0, "r0": r0, "c": -float(P.ring), "th": 2.5, "s0": P.str,
					"sign": -1.0, "carry": 0.3, "side": side,
					"on_end": func(_q: Dictionary) -> void:
						pe[0] = air.add_el({"k": "press", "x": from.x, "y": from.y, "R": P.R, "th": 2.0, "down": P.down, "q": P.rim,
								"starve": 0.6, "life": _secs(2.0), "fin": 6, "fout": 20, "carry": 0.3, "vis": "press", "side": side})
						_dust(world, from.x, from.y, 0, 0.0)})
			var ct := [0]
			air.runners.append(func(_f: int) -> bool:
				ct[0] += 1
				var e: Variant = pe[0]
				if e == null:
					return ct[0] < 600
				if not air.els.has(e):
					return false
				if ct[0] % 3 == 0:
					var t := rng.randf() * TAU
					_dust(world, from.x + cos(t) * float(P.R), from.y + sin(t) * float(P.R), 1, 0.5)
				return true)
		&"A20": # Weightless: feathers drifting round every gliding ally (the glide itself is AirMove)
			var L := _secs(P.dur)
			var gl: Callable = world.get("gliders", Callable())
			var ct := [0]
			air.runners.append(func(_f: int) -> bool:
				ct[0] += 1
				if ct[0] >= L:
					return false
				var pts: Array = gl.call() if gl.is_valid() else []
				var pp := _parts(world)
				if pts.is_empty() or pp == null:
					return true
				var n := float(P.feath)
				while n > 0.0:
					if n < 1.0 and rng.randf() > n:
						break
					n -= 1.0
					var al: Vector2 = pts[rng.randi() % pts.size()]
					pp.add_part("feather", al.x + (rng.randf() - 0.5) * 8.0, al.y + (rng.randf() - 0.5) * 8.0, 18.0 + rng.randf() * 14.0,
							0.0, 0.0, 0.0, 120.0)
				return true)
		&"A15", &"A21": # Hurricane (and the Eye of the Storm): a huge slow spin, rain and gusts
			var L := _secs(AirEntities.HURRICANE_SECONDS) # as long as the host's storm (3 s since 2026-12-06)
			var h := air.add_el({"k": "vort", "x": to.x, "y": to.y, "gam": P.spin, "q": -0.15, "rc": P.R * 0.3, "lift": 0.15,
					"life": L, "fin": 40, "fout": 50, "vis": "hurricane", "R": P.R, "side": side})
			var eye := id == &"A21" or bool(world.get("eye", false))
			air.runners.append(func(_f: int) -> bool:
				var ct := int(h.age)
				if ct >= L or not air.els.has(h):
					return false
				# Centred on its caster as he moves (2026-12-01): the vortex, rain, gusts and eye.
				var ctr := _pos(world, caster_id, Vector2(h.x, h.y))
				h.x = ctr.x
				h.y = ctr.y
				var mid := ctr
				var am := minf(1.0, minf(float(ct) / 40.0, float(L - ct) / 50.0))
				var pp := _parts(world)
				var n := float(P.rain) * am
				while n > 0.0 and pp != null:
					if n < 1.0 and rng.randf() > n:
						break
					n -= 1.0
					var r := sqrt(rng.randf()) * float(P.R)
					var t := rng.randf() * TAU
					pp.add_drop(mid.x + cos(t) * r, mid.y + sin(t) * r, 44.0 + rng.randf() * 8.0, 0.0, 0.0, -1.6, 1, side)
				if rng.randf() < float(P.gusts) * am:
					var r := sqrt(rng.randf()) * float(P.R) * 0.9
					var t := rng.randf() * TAU
					air.add_el({"k": "vort", "x": mid.x + cos(t) * r, "y": mid.y + sin(t) * r,
							"gam": (-1.0 if rng.randf() < 0.5 else 1.0) * (1.0 + rng.randf() * 0.8), "rc": 2.5,
							"life": 40 + rng.randi() % 30, "fin": 8, "fout": 25, "side": side})
				if eye and P.has("eyeT"):
					var Te := _secs(P.eyeT)
					if ct == L - Te - 10:
						air.add_el({"k": "vort", "x": mid.x, "y": mid.y, "gam": float(P.spin) * 0.5, "q": -float(P.eyePull) * 0.3,
								"rc": 6.0, "lift": 0.8, "life": Te + 10, "fin": 10, "fout": 8, "vis": "eye", "side": side})
				return true)


## The bench's gPuff for a gliding hero (Air Step, Weightless): a puff of air when it turns
## to a new direction (one of 8) and every half second while gliding fast enough, wisps
## behind. Judged from its velocity (cells a frame), so every player's glide puffs alike.
## `st`: this hero's state between steps.
static func glide_step(air: AirField, parts: AirParticles, p: Vector2, v: Vector2, P: Dictionary, st: Dictionary, side: float) -> void:
	var sp := v.length()
	var ct := int(st.get("ct", 0)) + 1
	st.ct = ct
	var puff := false
	if sp > 0.1:
		var di := roundi(v.angle() / (PI / 4.0))
		if di != int(st.get("ld", 99)):
			puff = true
			st.ld = di
	else:
		st.ld = 99
	if puff or (ct % 30 == 29 and sp > 0.1):
		air.add_front({"ox": p.x, "oy": p.y, "a": 0.0, "c": maxf(0.4, float(P.puffR) / 12.0), "th": 1.5, "s0": P.puff,
				"range": P.puffR, "carry": 0.25, "low": true, "side": side})
		if parts != null:
			parts.dust(p.x, p.y, 6, 0.4)
	if ct % 3 == 0 and sp > 0.15 and parts != null:
		parts.add_part("wisp", p.x, p.y, 4.0, -v.x * 0.3, -v.y * 0.3, 0.0, 20.0)
