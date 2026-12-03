class_name RigPose
extends RefCounted
## Turns channel values (bone angles and offsets) and foot targets into a
## Transform3D per bone, in creature space (forward, left, up). FK for the bone
## tree, analytic IK for the legs. Pure arithmetic: the same inputs always give
## the same pose.
##
## Channels (degrees for angles, true px for offsets):
##   "<bone>.pitch" nose-up positive, ".yaw" turn left positive, ".roll" left side
##   up positive, ".x/.y/.z" offset along the parent's (forward, left, up), ".s"
##   uniform scale of the bone's own solids, ".sx/.sy/.sz" per axis.
##   "body.*" is the root bone (the first bone in the file).
## Leg targets: leg name -> {"foot": Vector3 (ankle/wrist joint), "paw": pitch degrees}.

## Bone name -> Transform3D (creature space).
var bones: Dictionary = {}
## Bone name -> Vector3 scale of its solids.
var scales: Dictionary = {}
## Leg name -> PackedVector3Array of joints (hip, ..., ankle) and the ground contact flag.
var leg_joints: Dictionary = {}
var contacts: Dictionary = {}
## Eyes shut this frame.
var blink := false


## Euler angles (degrees) -> Basis, applied roll, then pitch, then yaw.
static func euler(pitch: float, yaw: float, roll: float) -> Basis:
	var p := deg_to_rad(pitch)
	var y := deg_to_rad(yaw)
	var r := deg_to_rad(roll)
	var by := Basis(Vector3(cos(y), sin(y), 0), Vector3(-sin(y), cos(y), 0), Vector3(0, 0, 1))
	var bp := Basis(Vector3(cos(p), 0, sin(p)), Vector3(0, 1, 0), Vector3(-sin(p), 0, cos(p)))
	var br := Basis(Vector3(1, 0, 0), Vector3(0, cos(r), sin(r)), Vector3(0, -sin(r), cos(r)))
	return by * bp * br


static func solve(rig: CreatureRigData, ch: Dictionary, legs_in: Dictionary) -> RigPose:
	var pose := RigPose.new()
	for i in rig.bones.size():
		var b: Dictionary = rig.bones[i]
		var n: String = b.name
		var key := "body" if i == 0 else n
		var rot: Vector3 = b.rot
		var basis := euler(rot.x + _c(ch, key, "pitch"), rot.y + _c(ch, key, "yaw"), rot.z + _c(ch, key, "roll"))
		var pos: Vector3 = b.pos + Vector3(_c(ch, key, "x"), _c(ch, key, "y"), _c(ch, key, "z"))
		var local := Transform3D(basis, pos)
		var parent: String = b.parent
		pose.bones[n] = (pose.bones[parent] * local) if pose.bones.has(parent) else local
		var s := float(ch.get(key + ".s", 1.0))
		pose.scales[n] = Vector3(s * float(ch.get(key + ".sx", 1.0)), s * float(ch.get(key + ".sy", 1.0)),
				s * float(ch.get(key + ".sz", 1.0)))
	var root_basis: Basis = (pose.bones[rig.bones[0].name] as Transform3D).basis
	for leg in rig.legs:
		_solve_leg(rig, pose, leg, legs_in.get(leg.name, {}), root_basis)
	return pose


static func _c(ch: Dictionary, key: String, axis: String) -> float:
	return float(ch.get(key + "." + axis, 0.0))


## Solves one leg: joints from the hip to the ankle/wrist on the target, then a
## frame per segment ("<leg>.0", ".1", ".2") and the paw ("<leg>.paw").
static func _solve_leg(rig: CreatureRigData, pose: RigPose, leg: Dictionary, target: Dictionary, root_basis: Basis) -> void:
	var root_t: Transform3D = pose.bones.get(leg.root, Transform3D.IDENTITY)
	var hip: Vector3 = root_t * (leg.hip as Vector3)
	var lengths: Array = leg.lengths
	var foot: Vector3 = target.get("foot", Vector3(leg.stance.x, leg.stance.y, float(leg.paw) * 0.0))
	var fwd := Vector3(root_basis.x.x, root_basis.x.y, 0.0)
	if fwd.length() < 0.01:
		fwd = Vector3(1, 0, 0)
	fwd = fwd.normalized()
	var side := float(leg.side)
	var pole: Vector3
	match str(leg.kind):
		"splay":
			# Sprawling legs (frog, axolotl): the knee points out and up.
			pole = (root_basis.y * side * 1.0 + Vector3(0, 0, 0.8) + fwd * float(leg.knee) * 0.4).normalized()
		_:
			pole = fwd * float(leg.knee)
	var joints := PackedVector3Array()
	joints.append(hip)
	if lengths.size() >= 3:
		# Dog-like hind leg: the cannon bone stays parallel to the thigh, so solve
		# hip -> hock with two bones, then hang the cannon bone off the hock.
		var l1: float = lengths[0]
		var l2: float = lengths[1]
		var l3: float = lengths[2]
		var d := (Vector3(0, 0, -1) + fwd * 0.6 * float(leg.knee)).normalized()
		var knee := hip
		var hock := foot
		for _i in 5:
			hock = foot - d * l3
			knee = _two_bone(hip, hock, l1, l2, pole)
			var nd := (knee - hip).normalized()
			d = nd if nd.length() > 0.5 else d
		hock = foot - d * l3
		knee = _two_bone(hip, hock, l1, l2, pole)
		var hock_dir := (hock - knee)
		hock = knee + hock_dir.normalized() * l2
		joints.append(knee)
		joints.append(hock)
		joints.append(hock + (foot - hock).normalized() * l3)
	else:
		var l1: float = lengths[0]
		var l2: float = lengths[1] if lengths.size() > 1 else 0.0
		var elbow := _two_bone(hip, foot, l1, l2, pole)
		joints.append(elbow)
		joints.append(elbow + (foot - elbow).normalized() * l2)
	pose.leg_joints[leg.name] = joints
	var left := root_basis.y.normalized()
	for i in joints.size() - 1:
		var a: Vector3 = joints[i]
		var b: Vector3 = joints[i + 1]
		var down := b - a
		var u := -down.normalized() if down.length() > 0.001 else Vector3(0, 0, 1)
		var l := (left - u * left.dot(u)).normalized()
		var f := l.cross(u)
		var t := Transform3D(Basis(f, l, u), a)
		pose.bones["%s.%d" % [leg.name, i]] = t
		pose.scales["%s.%d" % [leg.name, i]] = Vector3.ONE
	# Paw: level with the body's heading, pitched by the target's "paw" (toes curl
	# down while the foot is in the air).
	var ankle: Vector3 = joints[joints.size() - 1]
	var paw_basis := Basis(fwd, Vector3(-fwd.y, fwd.x, 0.0), Vector3(0, 0, 1))
	if str(leg.kind) == "splay":
		# Splayed feet point a little outward.
		paw_basis = paw_basis * euler(0, 25.0 * side, 0)
	paw_basis = paw_basis * euler(float(target.get("paw", 0.0)), float(target.get("paw_yaw", 0.0)), 0)
	pose.bones["%s.paw" % leg.name] = Transform3D(paw_basis, ankle)
	pose.scales["%s.paw" % leg.name] = Vector3.ONE
	pose.contacts[leg.name] = bool(target.get("contact", true))


## The middle joint of a two-bone chain from `a` reaching for `b`, bending
## toward `pole`. Out of reach: the chain points straight at the target.
static func _two_bone(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var ab := b - a
	var d := ab.length()
	if d < 0.0001:
		return a + pole.normalized() * l1
	var u := ab / d
	d = clampf(d, absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sin_a := sqrt(1.0 - cos_a * cos_a)
	var w := pole - u * pole.dot(u)
	if w.length() < 0.0001:
		w = Vector3(0, 0, 1) - u * u.z
	w = w.normalized()
	return a + u * (l1 * cos_a) + w * (l1 * sin_a)


## A point given in a bone's frame, in creature space.
func point(bone: String, local: Vector3) -> Vector3:
	return (bones.get(bone, Transform3D.IDENTITY) as Transform3D) * local
