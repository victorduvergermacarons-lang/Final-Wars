class_name WaterRopeMath
extends RefCounted
## Small helpers shared by the Water bench's looks (the bench's ramp, lerp, Catmull-Rom,
## polylines with lengths).


## The bench's ramp: 0 before t = 0, smoothstep to 1 at t = len.
static func ramp(t: float, length: float) -> float:
	if length <= 0.0:
		return 1.0 if t >= 0.0 else 0.0
	var q := clampf(t / length, 0.0, 1.0)
	return q * q * (3.0 - 2.0 * q)


static func ang_d(a: float, b: float) -> float:
	return absf(wrapf(a - b, -PI, PI))


## A polyline with cumulative lengths: {"pts": Array[Vector3], "cum": PackedFloat32Array, "L"}.
static func poly(pts: Array) -> Dictionary:
	var cum := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + (pts[i - 1] as Vector3).distance_to(pts[i]))
	return {"pts": pts, "cum": cum, "L": cum[cum.size() - 1] if cum.size() > 0 else 0.0}


## The point at share s (0..1) of a polyline's length.
static func along(P: Dictionary, s: float) -> Vector3:
	var pts: Array = P.pts
	if pts.is_empty():
		return Vector3.ZERO
	var t := clampf(s, 0.0, 1.0) * float(P.L)
	var cm: PackedFloat32Array = P.cum
	var lo := 0
	var hi := cm.size() - 1
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if cm[m] < t:
			lo = m
		else:
			hi = m
	var seg := cm[hi] - cm[lo]
	if seg <= 0.0:
		seg = 1.0
	var k := (t - cm[lo]) / seg
	return (pts[lo] as Vector3).lerp(pts[hi], k)
