extends RefCounted
## Finger poses for a body with three joints a finger, named <Side>HandIndex1 .. <Side>HandThumb3. Worked out
## from how the fingers lie at rest, so any such body can use them: a relaxed open hand and a fist round a
## sword's grip, and everything between the two.

const FINGERS := ["Index", "Middle", "Ring", "Pinky"]
const EASY := [[12, 20, 12], [16, 24, 14], [20, 27, 16], [24, 28, 18]] # degrees per joint: a hand at rest curls more towards the little finger
const FIST := [68.0, 84.0, 60.0] # round a grip 3 cm thick
const THUMB_EASY := [3.0, 8.0, 14.0]
const THUMB_FIST := [15.0, 34.0, 49.0]

var skel: Skeleton3D
var bones := PackedInt32Array()
var easy: Array[Quaternion] = []
var shut: Array[Quaternion] = []


## False when the body has no fingers.
func setup(sk: Skeleton3D, side: String) -> bool:
	skel = sk
	if sk.find_bone(side + "HandIndex1") < 0:
		return false
	var at := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(side + "Hand" + n)).origin
	var across: Vector3 = ((at.call("Index1") - at.call("Pinky1")) * (-1.0 if side == "Left" else 1.0)).normalized()
	var along: Vector3 = (at.call("Middle1") - at.call("")).normalized()
	for f in FINGERS.size():
		for j in 3:
			var more := 1.08 if f > 1 else 1.0
			_add(side + "Hand" + FINGERS[f] + str(j + 1), across, EASY[f][j], FIST[j] * more)
	# the thumb swings in at its root, then bends about its own hinge and lies over the first two fingers
	var s := 1.0 if side == "Left" else -1.0
	var tip := sk.get_bone_global_rest(sk.find_bone(side + "HandThumb3")).basis.y
	var hinge: Vector3 = ((at.call("Thumb3") - at.call("Thumb2")) as Vector3).cross(tip).normalized()
	for j in 3:
		_add(side + "HandThumb" + str(j + 1), across.cross(along).normalized() * s if j == 0 else hinge, THUMB_EASY[j], THUMB_FIST[j])
	return true


func _add(bone: String, axis: Vector3, open: float, closed: float) -> void:
	var b := skel.find_bone(bone)
	var g := skel.get_bone_global_rest(b).basis.get_rotation_quaternion()
	var r := skel.get_bone_rest(b).basis.get_rotation_quaternion()
	bones.append(b)
	easy.append((r * (g.inverse() * Quaternion(axis, deg_to_rad(open)) * g)).normalized())
	shut.append((r * (g.inverse() * Quaternion(axis, deg_to_rad(closed)) * g)).normalized())


## 0 open and easy .. 1 a fist.
## `trigger`: how straight the first finger stays, whatever the others do. `thumb`: the thumb's own, below 0 held away.
func pose(close: float, trigger := 0.0, thumb := INF) -> void:
	for i in bones.size():
		skel.set_bone_pose_rotation(bones[i], easy[i].slerp(shut[i], close * (1.0 - trigger) if i < 3 else thumb if i > 11 and thumb != INF else close))
