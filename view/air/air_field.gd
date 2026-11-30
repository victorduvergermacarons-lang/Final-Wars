class_name AirField
extends RefCounted
## The air (air physics phase 1): the pressure fronts and flow elements of
## air-ability-reference.html, in world cells (16 a tile; the fire's cells), stepped at
## 60 steps per second of game time. Look only: the host's events start them.
##
## A world point w (tile units, tile (x, y)'s centre is (x, y)) is the cell point
## (w + 0.5) * 16, so a fire window with origin tile o sees it at (w + 0.5) * 16 - o * 16.
##
## The fire reads the air per cell on the GPU (FireSim's air pass evaluates the packed
## items, see pack()); everything else (the rope, drops, mist, wind streaks) samples
## the same shapes here (sample()), so nothing is read back from the GPU.
##
## Elements (the bench's addEl): kinds
##   vort  - a vortex: spin gam, in/outflow q, core rc, lift (rising inside the core)
##   blob  - a moving puff: (vx, vy) x str, curl gam, core rc, lift
##   shell - a spinning band at radius R, thickness th, pushing outward (q) beyond it
##   void  - air removed inside rv (air left `ox`), its air spinning in
##   press - air pushed down inside R (`down`), an outward push q at the rim, starve
## each with a life (frames), fade in `fin` and out `fout`, drift (dx, dy), wander, carry.
## Fronts (the bench's addFront): an arc (span < PI), a ring, a blade (cut) or a straight
## wall (line, half width hw) travelling from (ox, oy) at c cells a frame to `range`
## (inward when c < 0: Pressure Lock's closing ring), band th, wake, strength s0 falling to
## 30% at range, spin share, carry, cut, sign.

const CELLS_PER_TILE := 16.0
const STEPS_PER_SECOND := 60.0
const FLOATS := 20 ## per packed item (5 RGBA texels)
const KIND_VORT := 1
const KIND_BLOB := 2
const KIND_SHELL := 3
const KIND_VOID := 4
const KIND_PRESS := 5
const KIND_ARC := 10
const KIND_LINE := 11
const KINDS := {"vort": KIND_VORT, "blob": KIND_BLOB, "shell": KIND_SHELL, "void": KIND_VOID, "press": KIND_PRESS}

var els: Array = []    ## Dictionaries (see add_el)
var fronts: Array = [] ## Dictionaries (see add_front)
var frame := 0
var _acc := 0.0
## Casts in progress (AirKinds): Callable(frame) -> bool, called at the start of every step,
## kept while they return true (a held Gust adds its puffs each step).
var runners: Array = []
## Pushes turning enemy flame (air physics phase 2): {"caster_id", "from" (world cells),
## "angle", "side" (the caster's, for the viewer), "mode" (1 a push, the cut's share), "at"
## (the air frame it started), "held" (Callable: true while a held push is held), "aim"
## (Callable: the held push's angle now)}. A push turns flame in its first `turn_win`
## frames, or while held.
var pushes: Array = []


static func cell_of(world: Vector2) -> Vector2:
	return (world + Vector2(0.5, 0.5)) * CELLS_PER_TILE


static func world_of(cell: Vector2) -> Vector2:
	return cell / CELLS_PER_TILE - Vector2(0.5, 0.5)


## The bench's addEl. `side`: +1 if its caster is on the viewer's side, -1 if hostile to
## the viewer (the fire's owner is judged against it).
func add_el(o: Dictionary) -> Dictionary:
	var e := {"k": "vort", "x": 0.0, "y": 0.0, "gam": 0.0, "q": 0.0, "rc": 3.0, "lift": 0.0, "life": 60, "age": 0,
			"dx": 0.0, "dy": 0.0, "fin": 12, "fout": 25, "carry": 0.0, "vis": "", "side": 1.0,
			"vx": 0.0, "vy": 0.0, "str": 1.0, "R": 0.0, "th": 1.0, "rv": 0.0, "ox": 1.0, "down": 0.0, "starve": 0.0,
			"wander": 0.0, "ph": 0.0}
	e.merge(o, true)
	els.append(e)
	return e


## The bench's addFront.
func add_front(o: Dictionary) -> Dictionary:
	var q := {"ox": 0.0, "oy": 0.0, "a": 0.0, "r": 1.0, "r0": 1.0, "c": 1.0, "th": 3.0, "s0": 1.0, "range": 10.0,
			"spin": 0.0, "wake": 0.0, "carry": 0.0, "cut": 0.0, "delay": 0, "sign": 1.0, "span": PI + 0.01,
			"line": false, "hw": 0.0, "low": false, "blade": false, "side": 1.0, "s": 0.0}
	q.merge(o, true)
	fronts.append(q)
	return q


static func amp(e: Dictionary) -> float:
	return maxf(0.0, minf(1.0, minf(float(e.age) / float(e.fin), float(int(e.life) - int(e.age)) / float(e.fout))))


## How far an element's wind reaches (the bench's Rm).
static func reach(e: Dictionary) -> float:
	match str(e.k):
		"vort": return float(e.rc) * 7.0
		"blob": return float(e.rc) * 2.2
		"void": return float(e.rv) * 1.6 + 2.0
	return float(e.R) + float(e.th) * 3.0


## The bench's velAt: a vortex's own wind at (x, y) (spinning elements carry the others).
static func vel_at(e: Dictionary, x: float, y: float) -> Vector2:
	var dx := x - float(e.x)
	var dy := y - float(e.y)
	var r2 := dx * dx + dy * dy
	var r := sqrt(r2) + 1e-6
	var rc := float(e.rc)
	var rm := rc * 7.0
	if r > rm:
		return Vector2.ZERO
	var pr := 2.0 * r * rc / (r2 + rc * rc) * (1.0 - r / rm) * amp(e)
	return Vector2((-dy * float(e.gam) + dx * float(e.q)) / r * pr, (dx * float(e.gam) + dy * float(e.q)) / r * pr)


## Steps due for `dt` seconds of game time: at most one a frame, as the fire's windows
## (FireSim.due), so on a slow machine the air and the fire slow down together.
func advance(dt: float) -> int:
	_acc = minf(_acc + dt * STEPS_PER_SECOND, 2.0)
	if _acc >= 1.0:
		_acc -= 1.0
		step()
		return 1
	return 0


## One step of the bench's airStep, apart from writing the fields: ages, follows,
## carrying by spinning elements, wander; fronts travel, fade and end.
func step() -> void:
	frame += 1
	_memo.clear()
	_drop_old_pushes(30)
	for i in range(runners.size() - 1, -1, -1):
		var r: Callable = runners[i]
		if not r.is_valid() or not bool(r.call(frame)):
			runners.remove_at(i)
	for n in range(els.size() - 1, -1, -1):
		var e: Dictionary = els[n]
		e.age = int(e.age) + 1
		if int(e.age) > int(e.life):
			els.remove_at(n)
			continue
		if e.has("follow") and e.follow is Callable and (e.follow as Callable).is_valid():
			(e.follow as Callable).call(e)
			continue
		var mu := float(e.dx)
		var mv := float(e.dy)
		for o in els:
			if o != e and str(o.k) == "vort" and float(o.gam) > 0.5:
				var w := vel_at(o, float(e.x), float(e.y))
				mu += 0.5 * w.x
				mv += 0.5 * w.y
		var wd := float(e.wander)
		if wd != 0.0:
			mu += wd * sin(float(e.age) * 0.05 + float(e.ph))
			mv += wd * cos(float(e.age) * 0.043 + float(e.ph) * 1.3)
		e.x = float(e.x) + mu
		e.y = float(e.y) + mv
	for n in range(fronts.size() - 1, -1, -1):
		var q: Dictionary = fronts[n]
		if int(q.delay) > 0:
			q.delay = int(q.delay) - 1
			q.s = 0.0
			continue
		q.r = float(q.r) + float(q.c)
		var c := float(q.c)
		if (c > 0.0 and float(q.r) > float(q.range) + float(q.th)) or (c <= 0.0 and float(q.r) < 0.5):
			fronts.remove_at(n)
			if q.has("on_end") and q.on_end is Callable and (q.on_end as Callable).is_valid():
				(q.on_end as Callable).call(q)
			continue
		var prog := minf(1.0, float(q.r) / float(q.range)) if c > 0.0 else 1.0 - float(q.r) / float(q.r0)
		var fade := minf(1.0, (float(q.range) + float(q.th) - float(q.r)) / (2.0 * float(q.th))) if c > 0.0 else 1.0
		q.s = float(q.s0) * (1.0 - 0.7 * prog) * fade
		if q.has("each") and q.each is Callable and (q.each as Callable).is_valid():
			(q.each as Callable).call(q, float(q.s))


## Registers a push (see `pushes`) and returns it.
func add_push(o: Dictionary) -> Dictionary:
	var q := {"caster_id": -1, "from": Vector2.ZERO, "angle": 0.0, "side": 1.0, "mode": 1.0, "at": frame, "held": Callable(), "aim": Callable()}
	q.merge(o, true)
	pushes.append(q)
	return q


## Whether a push still turns flame: while held, else for its first `win` frames.
func push_live(q: Dictionary, win: int) -> bool:
	var held: Callable = q.held
	if held.is_valid():
		return bool(held.call())
	return frame - int(q.at) <= win


func _drop_old_pushes(win: int) -> void:
	pushes = pushes.filter(func(q): return push_live(q, win) or frame - int(q.at) <= win + 600)


func is_empty() -> bool:
	return els.is_empty() and fronts.is_empty()


func clear() -> void:
	els.clear()
	fronts.clear()
	runners.clear()
	pushes.clear()


## The air at a world-cell point, as the bench's fields hold it there:
## {"w": wind Vector2 (c/f), "lift": WL, "oxy": air left (1 = all), "spin": SPN, "cut": CUT,
##  "side": the side of the strongest wind there}. Walls aren't taken into account.
func sample(p: Vector2) -> Dictionary:
	var acc := Accum.new()
	var tor := false
	var shell = null
	var updraft = null
	for e in els:
		_el_at(e, p, acc)
		match str(e.vis):
			"tornado":
				tor = tor or p.distance_to(Vector2(e.x, e.y)) < float(e.rc) * 3.0
			"sphere":
				if absf(p.distance_to(Vector2(e.x, e.y)) - float(e.R)) < 1.6 and int(e.get("fling", 0)) <= 0:
					shell = e
			"updraft":
				if p.distance_to(Vector2(e.x, e.y)) < float(e.rc) * 3.0:
					updraft = e
	for q in fronts:
		_front_at(q, p, acc)
	return {"w": acc.w, "lift": acc.wl, "oxy": acc.oxy, "spin": acc.spn, "cut": acc.cut, "side": 1.0 if acc.side >= 0.0 else -1.0,
			"tor": tor, "shell": shell, "updraft": updraft}


## sample() on a grid of 2 cells (an eighth of a tile), remembered until the next step:
## for looks that need no more (wind streaks, dust, wisps, feathers, steam), so a crowd of
## them near each other costs one sample per spot (air physics phase 4).
## `size`: the grid's spacing in cells (2, or 4 for wind streaks and steam).
var _memo := {}
func sample_coarse(p: Vector2, size := 2) -> Dictionary:
	var f := 1.0 / float(size)
	var key := Vector3i(floori(p.x * f), floori(p.y * f), size)
	var s: Variant = _memo.get(key)
	if s == null:
		s = sample(Vector2(key.x, key.y) * float(size) + Vector2.ONE * float(size) * 0.5)
		_memo[key] = s
	return s


func wind_at(p: Vector2) -> Vector2:
	return sample(p).w


class Accum:
	var w := Vector2.ZERO
	var wl := 0.0
	var oxy := 1.0
	var spn := 0.0
	var cut := 0.0
	var side := 0.0
	var carry := 0.0


## One element's share at p (the bench's per-cell loop of airStep).
static func _el_at(e: Dictionary, p: Vector2, acc: Accum) -> void:
	var a := amp(e)
	if a <= 0.0:
		return
	var rm := reach(e)
	var dx := p.x - float(e.x)
	var dy := p.y - float(e.y)
	var r2 := dx * dx + dy * dy
	var r := sqrt(r2) + 1e-6
	if r > rm:
		return
	var rc := float(e.rc)
	var rc2 := rc * rc
	var gam := float(e.gam)
	var wu := 0.0
	var wv := 0.0
	match str(e.k):
		"vort":
			var pr := 2.0 * r * rc / (r2 + rc2) * (1.0 - r / rm) * a
			wu = (-dy * gam + dx * float(e.q)) / r * pr
			wv = (dx * gam + dy * float(e.q)) / r * pr
			acc.spn += absf(gam) * pr
			if float(e.lift) != 0.0:
				acc.wl += float(e.lift) * a * exp(-r2 / rc2)
		"blob":
			var w := a * exp(-r2 / rc2)
			wu = float(e.vx) * float(e.str) * w - dy / r * gam * w
			wv = float(e.vy) * float(e.str) * w + dx / r * gam * w
			acc.spn += absf(gam) * w
			if float(e.lift) != 0.0:
				acc.wl += float(e.lift) * w
		"shell":
			var bl := exp(-pow((r - float(e.R)) / float(e.th), 2.0)) * a
			var qo := float(e.q) if r > float(e.R) else -0.3 * float(e.q)
			wu = (-dy * gam + dx * qo) / r * bl
			wv = (dx * gam + dy * qo) / r * bl
			acc.spn += absf(gam) * bl
			if float(e.lift) != 0.0:
				acc.wl += float(e.lift) * bl
		"void":
			var pr := 2.0 * r * rc / (r2 + rc2) * maxf(0.0, 1.0 - r / rm) * a
			var qi := absf(float(e.q))
			var sg := gam if gam != 0.0 else qi * 1.5
			wu = (-dy * sg - dx * qi) / r * pr
			wv = (dx * sg - dy * qi) / r * pr
			acc.spn += absf(sg) * pr * 0.5
			var ins := clampf((float(e.rv) - r) / 1.5 + 0.5, 0.0, 1.0)
			if ins > 0.0:
				acc.oxy *= 1.0 - (1.0 - float(e.ox)) * ins * a
		"press":
			var ins := clampf((float(e.R) - r) / 2.0 + 0.5, 0.0, 1.0)
			var bl := exp(-pow((r - float(e.R)) / float(e.th), 2.0)) * a
			acc.wl -= float(e.down) * ins * a
			acc.oxy *= 1.0 - float(e.starve) * ins * a
			wu = dx / r * float(e.q) * bl
			wv = dy / r * float(e.q) * bl
	acc.w += Vector2(wu, wv)
	var m := absf(wu) + absf(wv)
	acc.side += float(e.side) * m
	if float(e.carry) > 0.0 and m > 0.0:
		acc.carry = maxf(acc.carry, float(e.carry))


## One front's share at p.
static func _front_at(q: Dictionary, p: Vector2, acc: Accum) -> void:
	if int(q.delay) > 0:
		return
	var s := float(q.s)
	if s == 0.0:
		return
	var a := float(q.a)
	var ca := cos(a)
	var sa := sin(a)
	var th := float(q.th)
	var wake := float(q.wake)
	var dx := p.x - float(q.ox)
	var dy := p.y - float(q.oy)
	var wu := 0.0
	var wv := 0.0
	if bool(q.line):
		var hw := float(q.hw)
		var d0 := maxf(0.0, float(q.r) - th * (4.0 + 3.0 * wake))
		var d1 := float(q.r) + th * 1.5
		var d := dx * ca + dy * sa
		var l := absf(-dx * sa + dy * ca)
		if d < d0 or d > d1:
			return
		var wa := clampf((hw - l) / 3.0 + 0.5, 0.0, 1.0)
		if wa <= 0.0:
			return
		var qq := (d - float(q.r)) / th
		var w := exp(-qq * qq * 2.0) if qq > -1.2 else 0.0
		if qq < -1.0:
			w += wake * 0.5 * maxf(0.0, 1.0 + (qq + 1.0) / 4.0)
		w *= wa
		if w < 0.01:
			return
		wu = ca * s * w
		wv = sa * s * w
	else:
		var wr := th * (4.0 + 3.0 * wake)
		var r0 := maxf(0.0, float(q.r) - wr)
		var r1 := float(q.r) + th * 1.5
		var d := sqrt(dx * dx + dy * dy)
		if d < r0 or d > r1 or d < 0.5:
			return
		var nx := dx / d
		var ny := dy / d
		var wa := 1.0
		var span := float(q.span)
		if span < PI:
			var ang := acos(clampf(nx * ca + ny * sa, -1.0, 1.0))
			wa = clampf((span - ang) / 0.1 + 0.5, 0.0, 1.0)
			if wa <= 0.0:
				return
		var qq := (d - float(q.r)) / th
		var w := exp(-qq * qq * 2.0) if qq > -1.2 else 0.0
		if float(q.c) > 0.0 and qq < -1.0:
			w += wake * 0.5 * maxf(0.0, 1.0 + (qq + 1.0) / 4.0)
		w *= wa
		if w < 0.01:
			return
		var tx := -ny
		var ty := nx
		var spin := float(q.spin)
		var sg := float(q.sign)
		wu = (nx * sg + tx * spin) * s * w
		wv = (ny * sg + ty * spin) * s * w
		if spin != 0.0:
			acc.spn += absf(spin) * s * w * 0.5
		if float(q.cut) > 0.0 and absf(qq) < 0.7:
			acc.cut = maxf(acc.cut, float(q.cut) * wa)
	acc.w += Vector2(wu, wv)
	var m := absf(wu) + absf(wv)
	acc.side += float(q.side) * m
	if float(q.carry) > 0.0:
		acc.carry = maxf(acc.carry, float(q.carry))


## A bounding circle (centre, radius) of an item's wind, in world cells.
static func bounds(it: Dictionary) -> Vector3:
	if it.has("k"):
		return Vector3(float(it.x), float(it.y), reach(it))
	var r := absf(float(it.r)) + float(it.th) * 1.5 + 1.0
	if bool(it.line):
		r += float(it.hw) + float(it.th) * 2.0
	return Vector3(float(it.ox), float(it.oy), r)


## The looks the fire's verb rules know (fire_core's vis codes) and the items that need them
## per cell: spins, spheres, starves, lifts and Wind Snare's gusts.
const VIS := {"vortex": 1, "tornado": 2, "eye": 3, "sphere": 4, "updraft": 5, "suffocate": 6, "drain": 7, "press": 8,
		"ball": 9, "hurricane": 10, "snare": 11}
const SPECIAL := [1, 2, 3, 4, 5, 6, 7, 8, 11]


## An element's flags for the fire: 1 leaves allies alone (no_ally), 2 smothers ally flame
## (damp), 4 on an enemy (foe), 8 lit by ally fire (lit), 16 a fire tornado (fire), 32 flinging.
static func flags_of(e: Dictionary) -> int:
	var f := 0
	if bool(e.get("no_ally", false)): f |= 1
	if bool(e.get("damp", false)): f |= 2
	if bool(e.get("foe", false)): f |= 4
	if bool(e.get("lit", false)): f |= 8
	if bool(e.get("fire", false)): f |= 16
	if int(e.get("fling", 0)) > 0: f |= 32
	return f


## The items whose wind can reach a fire window (origin tile `o`, 128 cells a side; a
## window drawn shifted, as a ring following its caster, passes its origin plus the shift),
## packed for the GPU in its local cells: FLOATS floats each (see fire_core's AIR pass).
## {"items": [...], "special": n}: the first n are the special items (SPECIAL).
func pack(o: Vector2, max_items: int) -> Dictionary:
	var off := o * CELLS_PER_TILE
	var special := []
	var plain := []
	var box := Rect2(off, Vector2(128, 128))
	for e in els:
		if amp(e) <= 0.0:
			continue
		var b := bounds(e)
		if not box.grow(b.z).has_point(Vector2(b.x, b.y)):
			continue
		var k: int = KINDS.get(str(e.k), 0)
		var rr := float(e.R) if str(e.k) != "void" else float(e.rv)
		var vis: int = VIS.get(str(e.vis), 0)
		var row := PackedFloat32Array([k, float(e.x) - off.x, float(e.y) - off.y, amp(e), float(e.gam), float(e.q), float(e.rc), float(e.lift),
				reach(e), rr, float(e.th), float(e.ox), float(e.down), float(e.starve), float(e.vx) * float(e.str), float(e.vy) * float(e.str),
				float(e.carry), float(e.side), vis, flags_of(e)])
		if vis in SPECIAL or bool(e.get("no_ally", false)) or bool(e.get("damp", false)):
			special.append(row)
		else:
			plain.append(row)
	for q in fronts:
		if int(q.delay) > 0 or float(q.s) == 0.0:
			continue
		var b := bounds(q)
		if not box.grow(b.z).has_point(Vector2(b.x, b.y)):
			continue
		plain.append(PackedFloat32Array([KIND_LINE if bool(q.line) else KIND_ARC, float(q.ox) - off.x, float(q.oy) - off.y, float(q.r),
				float(q.th), float(q.s), cos(float(q.a)), sin(float(q.a)), float(q.span), float(q.spin), float(q.wake), float(q.carry),
				float(q.cut), float(q.sign), float(q.hw), signf(float(q.c)), float(q.side), 0.0, 0.0, 0.0]))
	special = special.slice(0, mini(12, max_items))
	var items := special + plain
	return {"items": items.slice(0, max_items), "special": special.size()}
