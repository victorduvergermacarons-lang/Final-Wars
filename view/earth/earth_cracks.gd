class_name EarthCracks
extends RefCounted
## One set of cracks (the bench's spawnCracks / growCracks / crackMask): cracks
## grow as wandering lines, each step stamping a small disc (in ground cells) with
## its distance along the crack; the set seals once opened (`open`):
## - "tips": stays open `stay` s, then seals from the tips back toward the start
##   over P.crrec s (approved: snap open, seal from the tips);
## - "hero": seals from the start outward;
## - "follow": seals `seal_lag` cells behind a front moving at the wave's speed
##   (Earthquake: the cracks close about 1.5 tiles behind the crest).
## The discs (alive_stamps) are drawn on the GPU (EarthCracksView): solid crack
## pixels, ground × 0.32, a light lip on their left.

var r: RandomNumberGenerator
var sim: EarthSim
var cracks: Array = [] # {x, y, a, len, d0, max, w, sp, seg, key, tight}
var stamps: Array = [] # {x, y, r, d, key}
var max_d := 0.0
## The frame the sealing clock starts (INF: held open, e.g. while charging).
var opened := INF
var stay := -1.0 # seconds open before sealing (< 0: P.crstay)
var mode := "tips"
var seal_lag := 24.0
var wspd: float = EarthSim.P.wspd


func _init(p_sim: EarthSim, p_r: RandomNumberGenerator) -> void:
	sim = p_sim
	r = p_r


## Opens the sealing clock now (or at `frame`).
func open(at: int = -1) -> void:
	opened = float(sim.frame if at < 0 else at)


## Cracks from (x, y): o = {n, len (tiles), a0, spread (a fan: n cracks over this
## angle about a0; else all round), sp (cells a step, default 4), w (width),
## exact (lengths and speed as given), stamp (a crushed spot of that radius)}.
func spawn(x: float, y: float, o: Dictionary) -> void:
	var n := int(o.get("n", 0))
	var sp := float(o.get("sp", 4.0))
	var fan := o.has("spread")
	var exact := bool(o.get("exact", false))
	for k in n:
		var a: float
		var off := 0.0
		if fan:
			a = float(o.a0) + float(o.spread) * ((float(k) / (n - 1) - 0.5) if n > 1 else 0.0) + (r.randf() - 0.5) * 0.25
			off = 3.0 + r.randf() * 6.0
		else:
			a = r.randf() * 0.4 + float(k) / n * TAU + float(o.get("a0", 0.0))
		var length := float(o.len) * 16.0 * ((0.85 + 0.15 * r.randf()) if exact else (0.6 + 0.6 * r.randf()))
		cracks.append({"x": x + cos(a) * off, "y": y + sin(a) * off, "a": a, "len": 0.0, "d0": 0.0, "max": length,
				"w": float(o.get("w", 1.5)), "sp": sp if exact else (1.4 + r.randf() * 0.6) * sp, "seg": -1,
				"key": 0.0, "tight": fan})
	var st := float(o.get("stamp", 0.0))
	if st > 0.0:
		for j in range(-4, 5):
			for i in range(-4, 5):
				var d := Vector2(i, j).length()
				if d < st and r.randf() < 0.45:
					stamps.append({"x": x + i, "y": y + j, "r": 0.5, "d": d, "key": r.randf()})


## Two growth steps of every crack (the bench's growCracks), branching now and then.
func grow() -> void:
	for q in range(cracks.size() - 1, -1, -1):
		var c: Dictionary = cracks[q]
		if c.len >= c.max:
			cracks.remove_at(q)
			continue
		for s in 2:
			c.a += (r.randf() - 0.5) * (0.2 if c.tight else 0.35)
			c.x += cos(c.a) * c.sp * 0.5
			c.y += sin(c.a) * c.sp * 0.5
			c.len += c.sp * 0.5
			var D: float = c.d0 + c.len
			var sg := floori(D / 4.0)
			if sg != int(c.seg):
				c.seg = sg
				c.key = r.randf()
			stamps.append({"x": c.x, "y": c.y, "r": c.w * maxf(0.0, 1.0 - c.len / c.max) + 0.35, "d": D, "key": c.key})
			max_d = maxf(max_d, D)
			if r.randf() < 0.025 and c.w > 0.8 and cracks.size() < 60:
				cracks.append({"x": c.x, "y": c.y, "a": c.a + (-1.0 if r.randf() < 0.5 else 1.0) * (0.5 + r.randf() * 0.4),
						"len": 0.0, "d0": D, "max": (c.max - c.len) * 0.6, "w": c.w * 0.6, "sp": c.sp, "seg": -1,
						"key": 0.0, "tight": c.tight})


## Whether the set has sealed completely by `frame`.
func done(frame: int) -> bool:
	if opened == INF:
		return false
	var T := frame - opened
	if mode == "follow":
		return T * wspd - seal_lag > max_d + 2.0 and cracks.is_empty()
	return _seal(frame) >= 1.0 and cracks.is_empty()


func _seal(frame: int) -> float:
	if opened == INF:
		return 0.0
	var s := EarthSim.P.crstay if stay < 0.0 else stay
	return clampf((frame - opened - s * 60.0) / (EarthSim.P.crrec * 60.0), 0.0, 1.0)


## The discs showing at `frame`: [{x, y, r}] (cells; the mask's crackMask).
func alive_stamps(frame: int) -> Array:
	var out := []
	var M := maxf(max_d, 1.0)
	var p := _seal(frame)
	var cut := -INF
	if mode == "follow" and opened != INF:
		cut = (frame - opened) * wspd - seal_lag
	for k in stamps:
		var d: float = k.d
		match mode:
			"tips":
				if p > 0.0 and d > M * (1.0 - p):
					continue
			"hero":
				if p > 0.0 and d < M * p:
					continue
			"follow":
				if d < cut:
					continue
		out.append(k)
	return out
