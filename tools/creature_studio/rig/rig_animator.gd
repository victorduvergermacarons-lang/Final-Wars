class_name RigAnimator
extends RefCounted
## Evaluates a creature's animations into poses, frame by frame.
##
## An animation (in the rig file) has "frames", "fps", "loop", and:
##   "tracks": channel -> keys [[u, value, ease?], ...] and/or {"keys": [...],
##       "osc": [amplitude, cycles, phase]} (u = 0..1 over the animation; a loop's
##       last frame is u = (n - 1) / n, a one-shot's is u = 1);
##   "extends": another animation whose tracks are used where this one has none;
##   "gait": {"type": walk|trot|gallop|bound|crawl, "distance": true px per cycle,
##       "duty", "lift", "bob", "pitch", "flex", "phases": {leg: phase}};
##   "events": {"name": frame} (hit, call, launch...).
## Channels are RigPose's, plus group names (rig "groups"), "<leg>.fx/.fy/.fz"
## (foot target offsets, true px), "<leg>.paw" (paw pitch), "legs_body" (0..1:
## feet follow the body instead of the ground: lying down, leaping) and "blink".
## Spring chains (tails, ears) add follow-through, simulated at a fixed 1/120 s
## from the pose's own motion; a loop is simulated for three cycles and the last
## one is used, so it closes without a seam. Everything is deterministic.

const SPRING_DT := 1.0 / 120.0

## Gait leg phases by leg end and side.
const GAITS := {
	"walk": {"duty": 0.62, "bobs": 2, "hind_l": 0.0, "front_l": 0.25, "hind_r": 0.5, "front_r": 0.75},
	"trot": {"duty": 0.45, "bobs": 2, "hind_l": 0.0, "front_r": 0.0, "hind_r": 0.5, "front_l": 0.5},
	"gallop": {"duty": 0.32, "bobs": 1, "hind_l": 0.0, "hind_r": 0.1, "front_r": 0.42, "front_l": 0.52},
	"bound": {"duty": 0.3, "bobs": 1, "hind_l": 0.0, "hind_r": 0.04, "front_l": 0.5, "front_r": 0.54},
	"crawl": {"duty": 0.55, "bobs": 2, "hind_l": 0.0, "front_r": 0.0, "hind_r": 0.5, "front_l": 0.5},
}

var rig: CreatureRigData
## Cached spring offsets: anim name -> Array (per frame) of {channel: degrees}.
var _spring_cache: Dictionary = {}


func _init(r: CreatureRigData) -> void:
	rig = r


## Frames per second: walks and runs play by distance in the game, so their rate
## is the one that keeps the feet planted at the creature's speed (rig
## "speeds", tiles per second); other animations use their "fps".
func fps(anim: String) -> float:
	var a := rig.anim(anim)
	var g: Dictionary = a.get("gait", {})
	if not g.is_empty() and not a.has("fps"):
		var speed := float(rig.doc.get("speeds", {}).get(anim, 2.0)) * 22.627417
		var per_frame := float(g.get("distance", 16.0)) * rig.scale / float(rig.frame_count(anim))
		return snappedf(speed / maxf(per_frame, 0.001), 0.01)
	return rig.fps(anim)


## True px the body travels per frame (walks and runs), 0 for the rest.
func distance_per_frame(anim: String) -> float:
	var g: Dictionary = rig.anim(anim).get("gait", {})
	if g.is_empty():
		return 0.0
	return float(g.get("distance", 16.0)) * rig.scale / float(rig.frame_count(anim))


func duration(anim: String) -> float:
	var n := rig.frame_count(anim)
	return float(n) / fps(anim)


## u (0..1) of frame `i` of `anim`.
func frame_u(anim: String, i: int) -> float:
	var n := rig.frame_count(anim)
	if rig.loops(anim):
		return float(i) / float(n)
	return float(i) / float(maxi(n - 1, 1))


## The pose of frame `i` (springs included).
func frame_pose(anim: String, i: int) -> RigPose:
	var ch := channels(anim, frame_u(anim, i))
	var springs: Array = _springs(anim)
	if i < springs.size():
		var add: Dictionary = springs[i]
		for k in add:
			ch[k] = float(ch.get(k, 0.0)) + float(add[k])
	var pose := RigPose.solve(rig, ch, ch["__legs"])
	pose.blink = float(ch.get("blink", 0.0)) > 0.5
	return pose


## A pose at any u, without springs (the preview's rig overlay between frames).
func pose_at(anim: String, u: float) -> RigPose:
	var ch := channels(anim, u)
	return RigPose.solve(rig, ch, ch["__legs"])


## Channel values at `u`: tracks, groups and the gait. "__legs" holds the leg
## targets for RigPose, "__contacts" which feet are on the ground.
func channels(anim: String, u: float) -> Dictionary:
	var a := rig.anim(anim)
	var tracks := _tracks(anim)
	var ch := {}
	var nframes := rig.frame_count(anim)
	var loop := rig.loops(anim)
	for name in tracks:
		var tr = tracks[name]
		var v := sample(tr, u)
		if tr is Dictionary and tr.has("per_frame"):
			v += per_frame_value(tr.per_frame, u, nframes, loop)
		_add(ch, str(name), v)
	var gait: Dictionary = a.get("gait", {})
	var legs := {}
	var contacts := {}
	var gait_feet := {}
	if not gait.is_empty():
		gait_feet = _gait(gait, u, ch)
	var root_rest := Transform3D(RigPose.euler(rig.bones[0].rot.x, rig.bones[0].rot.y, rig.bones[0].rot.z), rig.bones[0].pos)
	var root_now := Transform3D(RigPose.euler(rig.bones[0].rot.x + float(ch.get("body.pitch", 0.0)),
			rig.bones[0].rot.y + float(ch.get("body.yaw", 0.0)), rig.bones[0].rot.z + float(ch.get("body.roll", 0.0))),
			rig.bones[0].pos + Vector3(float(ch.get("body.x", 0.0)), float(ch.get("body.y", 0.0)), float(ch.get("body.z", 0.0))))
	var follow := clampf(float(ch.get("legs_body", 0.0)), 0.0, 1.0)
	for leg in rig.legs:
		var n: String = leg.name
		var ankle := float(leg.get("ankle", 1.0))
		var foot := Vector3(leg.stance.x, leg.stance.y, ankle)
		var paw := float(ch.get(n + ".paw", 0.0))
		var g: Dictionary = gait_feet.get(n, {})
		foot += g.get("offset", Vector3.ZERO)
		paw += float(g.get("paw", 0.0))
		foot += Vector3(float(ch.get(n + ".fx", 0.0)), float(ch.get(n + ".fy", 0.0)), float(ch.get(n + ".fz", 0.0)))
		if follow > 0.0:
			var on_body := root_now * (root_rest.affine_inverse() * foot)
			foot = foot.lerp(on_body, follow)
		var contact: bool = g.get("contact", foot.z <= ankle + 0.35)
		legs[n] = {"foot": foot, "paw": paw, "contact": contact}
		contacts[n] = contact
	ch["__legs"] = legs
	ch["__contacts"] = contacts
	return ch


## Tracks of `anim`, falling back to its "extends" chain for missing channels.
func _tracks(anim: String) -> Dictionary:
	var a := rig.anim(anim)
	var out: Dictionary = {}
	var base := str(a.get("extends", ""))
	if base != "" and base != anim:
		out = _tracks(base).duplicate()
		for k in a.get("drop", []):
			out.erase(k)
	var own: Dictionary = a.get("tracks", {})
	for k in own:
		out[k] = own[k]
	return out


## Adds `v` to a channel, expanding group names into their weighted channels.
func _add(ch: Dictionary, name: String, v: float) -> void:
	if rig.groups.has(name):
		for pair in rig.groups[name]:
			_add(ch, str(pair[0]), v * float(pair[1]))
		return
	ch[name] = float(ch.get(name, 0.0)) + v


## A "per_frame" list's value at u: exactly the frame's value on each frame,
## straight lines between (wrapping round for loops). Fitted poses live here.
static func per_frame_value(vals: Array, u: float, n: int, loop: bool) -> float:
	if vals.is_empty():
		return 0.0
	var p := u * float(n) if loop else u * float(maxi(n - 1, 1))
	var i0 := int(floor(p + 0.0001))
	var f := clampf(p - float(i0), 0.0, 1.0)
	if f < 0.0002:
		f = 0.0
	var m := vals.size()
	var a := float(vals[posmod(i0, m) if loop else clampi(i0, 0, m - 1)])
	var b := float(vals[posmod(i0 + 1, m) if loop else clampi(i0 + 1, 0, m - 1)])
	return lerpf(a, b, f)


## A track's value at u: keys (eased between keys) plus an optional oscillation.
static func sample(track, u: float) -> float:
	var v := 0.0
	var keys: Array = []
	if track is Array:
		keys = track
	elif track is Dictionary:
		keys = track.get("keys", [])
		if keys.is_empty() and not track.has("osc"):
			return 0.0
		if track.has("osc"):
			var o: Array = track.osc
			v += float(o[0]) * sin(TAU * (float(o[1]) * u + (float(o[2]) if o.size() > 2 else 0.0)))
	elif track is float or track is int:
		return float(track)
	if keys.is_empty():
		return v
	if u <= float(keys[0][0]):
		return v + float(keys[0][1])
	for i in range(1, keys.size()):
		var k1: Array = keys[i]
		if u <= float(k1[0]):
			var k0: Array = keys[i - 1]
			var span := float(k1[0]) - float(k0[0])
			var x := (u - float(k0[0])) / span if span > 0.0 else 1.0
			return v + lerpf(float(k0[1]), float(k1[1]), ease_value(x, str(k1[2]) if k1.size() > 2 else "smooth"))
	return v + float(keys[keys.size() - 1][1])


static func ease_value(x: float, kind: String) -> float:
	x = clampf(x, 0.0, 1.0)
	match kind:
		"linear":
			return x
		"in":
			return x * x
		"out":
			return 1.0 - (1.0 - x) * (1.0 - x)
		"step":
			return 0.0 if x < 1.0 else 1.0
		"snap":
			# Fast start, settles: strikes and snaps.
			return 1.0 - pow(1.0 - x, 3.0)
		"back":
			# Overshoots a little, then settles (follow-through on a hit).
			var s := 1.7
			var y := x - 1.0
			return 1.0 + y * y * ((s + 1.0) * y + s)
	return x * x * (3.0 - 2.0 * x)


## Foot offsets for a gait at u, and the body motion that goes with it (added to
## `ch`). Stance feet slide back at exactly the walking speed, so once the game
## moves the sprite by the distance walked they stay planted on the ground.
func _gait(g: Dictionary, u: float, ch: Dictionary) -> Dictionary:
	var type := str(g.get("type", "walk"))
	var table: Dictionary = GAITS.get(type, GAITS.walk)
	var duty := float(g.get("duty", table.duty))
	var dist := float(g.get("distance", 16.0)) * rig.scale
	var sweep := dist * duty
	var lift := float(g.get("lift", 2.0)) * rig.scale
	var curl := float(g.get("curl", 40.0))
	var phases: Dictionary = g.get("phases", {})
	var out := {}
	for leg in rig.legs:
		var end := str(leg.get("end", leg.kind))
		var key := "%s_%s" % [end, "l" if float(leg.side) > 0.0 else "r"]
		var ph := float(phases.get(leg.name, phases.get(key, table.get(key, 0.0))))
		var p := fposmod(u - ph, 1.0)
		var off := Vector3.ZERO
		var paw := 0.0
		var contact := true
		if p < duty:
			off.x = sweep * (0.5 - p / duty)
		else:
			contact = false
			var s := (p - duty) / (1.0 - duty)
			off.x = sweep * (-0.5 + (0.5 - 0.5 * cos(PI * s)))
			# The foot rises fast and comes down a little later than halfway.
			var arc := sin(PI * pow(s, 0.8))
			off.z = lift * arc * float(g.get(end + "_lift", 1.0))
			paw = -curl * sin(PI * s)
		if type == "crawl":
			off.y = float(leg.side) * float(g.get("splay", 0.0)) * (1.0 if contact else 0.4)
		out[leg.name] = {"offset": off, "paw": paw, "contact": contact}
	var bobs := float(table.bobs)
	var bob := float(g.get("bob", 0.6)) * rig.scale
	var bob_phase := float(g.get("bob_phase", 0.0))
	_add(ch, "body.z", -bob * cos(TAU * (bobs * u - bob_phase)))
	if g.has("pitch"):
		_add(ch, "body.pitch", float(g.pitch) * sin(TAU * (u - float(g.get("pitch_phase", 0.0)))))
	if g.has("flex") and rig.groups.has("spine_flex"):
		_add(ch, "spine_flex", float(g.flex) * sin(TAU * (u - float(g.get("flex_phase", 0.0)))))
	if g.has("sway") and rig.groups.has("spine_sway"):
		_add(ch, "spine_sway", float(g.sway) * sin(TAU * (u - float(g.get("sway_phase", 0.0)))))
	if g.has("head_bob"):
		_add(ch, "head.pitch", float(g.head_bob) * cos(TAU * (bobs * u - bob_phase - 0.15)))
	return out


## Foot contacts of frame i (leg name -> on the ground).
func frame_contacts(anim: String, i: int) -> Dictionary:
	return channels(anim, frame_u(anim, i))["__contacts"]


## Frames where a foot touches down (footstep sounds, dust).
func footstep_frames(anim: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := rig.frame_count(anim)
	var loop := rig.loops(anim)
	var prev := frame_contacts(anim, n - 1) if loop else {}
	for i in n:
		var c := frame_contacts(anim, i)
		for leg in c:
			if c[leg] and not bool(prev.get(leg, true)):
				if not out.has(i):
					out.append(i)
		prev = c
	return out


# --- Springs -----------------------------------------------------------------

## Per-frame spring offsets of `anim` (cached).
func _springs(anim: String) -> Array:
	if _spring_cache.has(anim):
		return _spring_cache[anim]
	var result: Array = []
	var n := rig.frame_count(anim)
	if rig.springs.is_empty() or bool(rig.anim(anim).get("no_springs", false)):
		for i in n:
			result.append({})
		_spring_cache[anim] = result
		return result
	var loop := rig.loops(anim)
	var length := duration(anim) if loop else float(n - 1) / fps(anim)
	length = maxf(length, 0.001)
	var start := -2.0 * length if loop else -0.5
	var state := {} # "chain/bone" -> [pitch, yaw, vpitch, vyaw] (radians)
	var hist: Array = [] # last three tip positions per chain bone
	var t := start
	var steps := int(ceil((length - start) / SPRING_DT)) + 2
	var frame_times := PackedFloat32Array()
	for i in n:
		frame_times.append(frame_u(anim, i) * length)
	var samples: Array = [] # [time, {channel: deg}]
	var prev_pos := {}
	var prev_vel := {}
	for s in steps:
		var u := _u_at(t, length, loop)
		var pose := pose_at(anim, u)
		var out := {}
		for ci in rig.springs.size():
			var chain: Dictionary = rig.springs[ci]
			var names: Array = chain.bones
			for bi in names.size():
				var bn := str(names[bi])
				if not pose.bones.has(bn):
					continue
				var bt: Transform3D = pose.bones[bn]
				var tip: Vector3
				if bi + 1 < names.size() and pose.bones.has(str(names[bi + 1])):
					tip = (pose.bones[str(names[bi + 1])] as Transform3D).origin
				else:
					tip = bt * Vector3(-3.0, 0, 0) * rig.scale if not chain.has("tip") else bt * (chain.tip as Vector3)
				var key := "%d/%s" % [ci, bn]
				var vel := Vector3.ZERO
				var acc := Vector3.ZERO
				if prev_pos.has(key):
					vel = (tip - prev_pos[key]) / SPRING_DT
					if prev_vel.has(key):
						acc = (vel - prev_vel[key]) / SPRING_DT
				prev_pos[key] = tip
				prev_vel[key] = vel
				var arm := tip - bt.origin
				var jp := (-bt.basis.y.normalized()).cross(arm)
				var jy := bt.basis.z.normalized().cross(arm)
				var st: Array = state.get(key, [0.0, 0.0, 0.0, 0.0])
				var k := float(chain.stiffness)
				var c := float(chain.damping)
				var gain := float(chain.gain) * 0.0004
				var axes: Vector3 = chain.axes
				var force := -acc
				var tp := gain * axes.x * jp.dot(force)
				var ty := gain * axes.y * jy.dot(force)
				# Semi-implicit Euler: stable at this step size.
				st[2] += (-k * st[0] - c * st[2] + tp) * SPRING_DT
				st[3] += (-k * st[1] - c * st[3] + ty) * SPRING_DT
				st[0] += st[2] * SPRING_DT
				st[1] += st[3] * SPRING_DT
				var lim := deg_to_rad(float(chain.limit))
				st[0] = clampf(st[0], -lim, lim)
				st[1] = clampf(st[1], -lim, lim)
				state[key] = st
				out[bn + ".pitch"] = float(out.get(bn + ".pitch", 0.0)) + rad_to_deg(st[0])
				out[bn + ".yaw"] = float(out.get(bn + ".yaw", 0.0)) + rad_to_deg(st[1])
		samples.append([t, out])
		t += SPRING_DT
	# Pick the sample nearest each frame's time (the last cycle for loops).
	var si := 0
	for i in n:
		var ft := frame_times[i]
		while si + 1 < samples.size() and float(samples[si + 1][0]) <= ft + SPRING_DT * 0.5:
			si += 1
		result.append(samples[si][1])
	_spring_cache[anim] = result
	return result


static func _u_at(t: float, length: float, loop: bool) -> float:
	if loop:
		return fposmod(t / length, 1.0)
	return clampf(t / length, 0.0, 1.0)
