class_name WaterBloodLook
extends WaterKind
## Bloodbending (W19), the bench's A.W19: red threads from the hero's hands to the seized
## enemy's head, arms and feet, waving and sagging, a pulse running down them once a
## second; the enemy twitches and is tinted red (WaterEffects.unit_modulate). Lasts while
## the host's seize lasts (the cast event's "until"). An elite (only slowed) gets no threads.

var until := 0.0
var pulse := -1
var thread_c := Color("8E1B25")
var pulse_c := Color("FF5A64")


func begin() -> void:
	until = float(e.get("until", at + v("dur")))
	var cs: Dictionary = WaterLook.colours(id)
	thread_c = Color(cs.get("thread", "#8E1B25"))
	pulse_c = Color(cs.get("pulse", "#FF5A64"))


func step() -> bool:
	if ct % 60 == 0:
		pulse = 0
	if pulse >= 0:
		pulse += 1
		if pulse > 30:
			pulse = -1
	ct += 1
	var q := fx.actor(target_id)
	return fx._now < until and q != null and q.alive and not e.get("elite", false)


func paint(wp: WaterPaint) -> void:
	var q := fx.actor(target_id)
	if q == null:
		return
	var h := hero()
	var hs := WaterPaint.scr(h.x, h.y, h.z)
	var qg := fx.unit_ground(target_id, q.move.pos)
	var qs := WaterPaint.scr(qg.x, qg.y, qg.z)
	var g := gdir()
	var face := Vector2(g.x, g.y * 0.5).normalized()
	var hands := [Vector2(hs.x + face.x * 8.0 - face.y * 5.0, hs.y - 25.0 + face.y * 3.0 + face.x * 2.0),
			Vector2(hs.x + face.x * 8.0 + face.y * 5.0, hs.y - 25.0 + face.y * 3.0 - face.x * 2.0)]
	var ends := [Vector2(qs.x, qs.y - 27.0), Vector2(qs.x - 6.0, qs.y - 16.0), Vector2(qs.x + 6.0, qs.y - 16.0),
			Vector2(qs.x - 2.0, qs.y - 2.0), Vector2(qs.x + 2.0, qs.y - 2.0)]
	var n := roundi(v("threads"))
	# Drawn over the enemy (in front of what stands on its tile).
	wp.force_layer = "front"
	wp.at(qg.x, qg.y)
	for k in n:
		var hand: Vector2 = hands[k % 2]
		var en: Vector2 = ends[k % ends.size()]
		var m := maxi(8, ceili(hand.distance_to(en)))
		for s in range(1, m + 1):
			var t := float(s) / m
			var sag := v("sag") * sin(PI * t)
			var wv := sin(t * 9.0 + fx.f * 0.25 + k * 1.7) * v("wave") * sin(PI * t)
			var x := lerpf(hand.x, en.x, t) + wv
			var y := lerpf(hand.y, en.y, t) + sag
			var hot := pulse >= 0 and absf(t - pulse / 30.0) < 0.06
			wp.bl(x, y, pulse_c if hot else thread_c, 1.0 if hot else 0.85)
		wp.bl(en.x, en.y, pulse_c, 0.9)
	wp.force_layer = ""
