class_name WaterJetLook
extends WaterKind
## Water Jet (W11), the bench's A.W11 with JET_V 2: water rises from the river (or the
## pouch) to a start point between the river spot, the hero and the aim, and leaves it as
## a stream of points flying along the aim (turning at most `turn` a frame), dropping as
## they go; a point dies on the first enemy, the ground (wetting it) or its range. The
## jet's head swells (JET_V 2). It flows while the host's channel lasts.

var P: Array = []       ## {p: Vector3, v: Vector3, age}
var ch := WaterChain.new()
var dir := Vector2.ZERO
var O := Vector3.ZERO   ## the start point (absolute)
var S0 := Vector3.ZERO  ## the source point (absolute)
var src := {}
var feed_k := 0.0
var flowing := true
var aim_g := Vector2.ZERO


func begin() -> void:
	src = source()
	aim_g = WaterPaint.ground_of(to)
	S0 = _src_pt()
	O = _goal()


## The host's channel moved its aim (channel_aim) or ended.
func set_aim(t: Vector2) -> void:
	aim_g = WaterPaint.ground_of(t)


func stop() -> void:
	flowing = false


func _src_pt() -> Vector3:
	var h := hero()
	if src.k == "river":
		return Vector3(src.X, src.Y, src.z)
	return Vector3(h.x + POUCH.x, h.y + POUCH.y, h.z + POUCH.z)


func _hand() -> Vector3:
	var h := hero()
	var g := (aim_g - Vector2(h.x, h.y)).normalized()
	return Vector3(g.x * 6.0, g.y * 6.0, 20.0)


func _goal() -> Vector3:
	var h := hero()
	if src.k == "river":
		return Vector3((src.X + h.x + aim_g.x) / 3.0, (src.Y + h.y + aim_g.y) / 3.0, h.z + v("oz"))
	var hp := _hand()
	var d := aim_g - Vector2(h.x, h.y)
	var l := maxf(d.length(), 0.001)
	return Vector3(h.x + hp.x + d.x / l * v("out"), h.y + hp.y + d.y / l * v("out"), h.z + hp.z)


static func _spring(a: Vector3, b: Vector3, k: float) -> Vector3:
	return a + (b - a) * k


## Follows the host's channel: its aim while it flows; it stops with the channel.
func _follow_channel() -> void:
	if not flowing:
		return
	if e.has("look_seconds"): # an enemy's jet: flows for its time, no channel
		flowing = ct < roundi(float(e.look_seconds) * 60.0)
		return
	var a := fx.actor(caster_id)
	if a == null or not a.alive:
		flowing = false
		return
	var c: Dictionary = a.casting
	if ct > 6 and (c.is_empty() or StringName(_ability_of(c)) != id):
		flowing = false
		return
	if c.get("aim") is Vector2:
		set_aim(c.aim)


static func _ability_of(c: Dictionary) -> String:
	var ab = c.get("ability")
	if ab is AbilityDef:
		return String(ab.id)
	return String(ab) if ab != null else ""


func step() -> bool:
	_follow_channel()
	var sp := v("flow")
	var src_d := Vector2(O.x - S0.x, O.y - S0.y).length() / tile_px()
	var range_k := clampf(1.0 - maxf(0.0, src_d - v("srcFree")) * v("srcLoss"), v("srcMin"), 1.0)
	var maxL := hv("len") * tile_px() * range_k
	var life := maxf(4.0, roundf(maxL / sp))
	var w := hv("w") * tile_px()
	if flowing:
		S0 = _spring(S0, _src_pt(), v("follow"))
		O = _spring(O, _goal(), v("follow"))
	var td := Vector2(aim_g.x - O.x, aim_g.y - O.y)
	td = td.normalized() if td.length() > 0.001 else Vector2(0.7, 0.7)
	if dir == Vector2.ZERO:
		dir = td
	else:
		var a0 := dir.angle()
		var da := wrapf(td.angle() - a0, -PI, PI)
		var tr := v("turn")
		dir = Vector2.from_angle(a0 + clampf(da, -tr, tr))
	var riv: bool = src.k == "river"
	if flowing or feed_k > 0.0:
		P.push_front({"p": O, "v": Vector3(dir.x * sp, dir.y * sp, 0.0), "age": 0})
	var keep := []
	var dr := v("drop")
	var enemies := fx.enemies_of(caster_id)
	for p in P:
		p.age += 1
		p.p += p.v
		p.v.z -= dr
		var dead := false
		for q in enemies:
			var qg := fx.unit_ground(q.id, q.move.pos)
			if Vector2(qg.x - p.p.x, qg.y - p.p.y).length() < w * 0.5 + 5.0 and p.p.z < qg.z + 30.0 and p.p.z > qg.z - 2.0:
				dead = true
				break
		if not dead and p.p.z <= fx.ground_z(p.p.x, p.p.y) + 0.5:
			dead = true
		if not dead and p.age >= life:
			dead = true
		if dead:
			if rnd() < 0.5 * v("spray"):
				fx.parts.add({"k": "drop", "X": p.p.x, "Y": p.p.y, "z": maxf(fx.ground_z(p.p.x, p.p.y) + 1.0, p.p.z),
						"vx": -p.v.x * 0.15 + (rnd() - 0.5) * 1.4, "vy": -p.v.y * 0.15 + (rnd() - 0.5) * 1.4, "vz": 0.5 + rnd() * 1.2, "l": 0.0, "L": 26.0})
			continue
		keep.append(p)
	P = keep
	var rise := maxf(1.0, v("riseF"))
	feed_k = minf(1.0, feed_k + 1.0 / rise) if flowing else maxf(0.0, feed_k - 1.0 / rise)
	var fp := []
	if feed_k > 0.0:
		var bk := v("bend")
		var C1 := Vector3(S0.x, S0.y, S0.z + (bk if riv else 3.0))
		var C2 := Vector3(O.x - dir.x * bk, O.y - dir.y * bk, O.z)
		var dl := S0.distance_to(O) + bk
		var n := maxi(4, ceili(dl / sp))
		var kA := 0 if flowing else roundi((1.0 - feed_k) * n)
		var kB := roundi(feed_k * n) if flowing else n
		for k in range(kA, kB):
			var u := float(k) / n
			var m := 1.0 - u
			fp.append(S0 * (m * m * m) + C1 * (3.0 * m * m * u) + C2 * (3.0 * m * u * u) + O * (u * u * u))
		if riv and ct % 3 == 0 and flowing:
			fx.parts.splash_at(S0.x, S0.y, S0.z + 1.0, 1, 0.6)
	var jet := P.map(func(p): return p.p)
	var pts: Array = fp + jet
	ch.set_pts(pts)
	ch.fr = fx.f
	for i in range(fp.size(), pts.size() - 1):
		if (pts[i] as Vector3).distance_to(pts[i + 1]) > sp * 2.2:
			ch.conn[i] = false
	if not fp.is_empty() and not jet.is_empty() and (fp[-1] as Vector3).distance_to(jet[0]) > sp * 2.2:
		ch.conn[fp.size() - 1] = false
	var r := v("r")
	var fr_ := v("feedR") * maxf(0.5, feed_k)
	var nf := fp.size()
	var nt := maxi(1, pts.size() - 1)
	var ff := fx.f
	ch.rad_f = func(u: float, _uu: float) -> float:
		var i := u * nt
		if i < nf:
			return lerpf(fr_, r * 0.85, clampf((i - (nf - 4)) / 4.0, 0.0, 1.0)) * (0.8 + 0.2 * sin(u * 16.0 - ff * 0.7))
		var jt := (i - nf) / maxf(1.0, nt - nf)
		var k := 1.0 + 0.9 * WaterRopeMath.ramp(jt - 0.8, 0.2) * (1.0 + 0.15 * sin(ff * 0.5))
		return r * k * (0.8 + 0.2 * sin(u * 9.0 - ff * 0.5))
	ct += 1
	return flowing or not P.is_empty() or feed_k > 0.0


func paint(wp: WaterPaint) -> void:
	if ch.n() > 0:
		WaterChain.paint(wp, ch.pieces(0.0, 0.0, 0.0), pal(), op(), fx.f)
