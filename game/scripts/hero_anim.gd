extends RefCounted
## The hero's idle, walk, run and sprint, blended by ground speed with one shared step clock, so the
## planted foot moves back exactly as fast as he goes forward: no sliding at any speed.
##
## CLIPS: [clip, ground speed it stands for (m/s), metres covered per full step cycle in the clip at
## his real size, cycles in the clip, clip share where the left foot is planted mid-stride].
## The measured columns come from tests/gait_probe.gd.

const WALK := 1.3
const RUN := 3.4
const SPRINT := 5.0
const LONGER_WALK := 1.38 # the clip is a slow stroll with short steps: its thighs swing this much wider

const CLIPS := [
	["walk", WALK, 1.46, 3.0, 0.108],
	["run", RUN, 2.78, 1.0, 0.084],
	["sprint", SPRINT, 2.16, 1.0, 0.48],
]

var skel: Skeleton3D
var idle: Dictionary
var gaits: Array = []
var clock := 0.0 # step cycles
var t := 0.0
var speed := 0.0


func setup(model: Node3D) -> void:
	skel = model.get_node("Skeleton3D")
	var ap: AnimationPlayer = model.get_node("AnimationPlayer")
	ap.active = false
	stretch(ap.get_animation("walk"), LONGER_WALK)
	idle = _tracks(ap.get_animation("idle"))
	for c in CLIPS:
		gaits.append(_tracks(ap.get_animation(c[0])))


func _tracks(a: Animation) -> Dictionary:
	var rot := PackedInt32Array()
	rot.resize(skel.get_bone_count())
	rot.fill(-1)
	var pos := -1
	for i in a.get_track_count():
		var b := skel.find_bone(String(a.track_get_path(i).get_concatenated_subnames()))
		if b < 0:
			continue
		if a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			rot[b] = i
		elif a.track_get_type(i) == Animation.TYPE_POSITION_3D and skel.get_bone_name(b) == "Hips":
			pos = i
	return {"a": a, "rot": rot, "pos": pos}


func _when(i: int) -> float:
	var c: Array = CLIPS[i]
	var len: float = gaits[i].a.length
	return fposmod(clock / float(c[3]) + float(c[4]), 1.0) * len


## `v` is the real ground speed this frame.
func update(delta: float, v: float) -> void:
	speed = v
	t += delta
	var a := idle
	var ta := fposmod(t, idle.a.length)
	var b: Dictionary = gaits[0]
	var w := 0.0
	var tb := 0.0
	if v <= WALK:
		w = smoothstep(0.0, 1.0, clampf(v / WALK, 0.0, 1.0))
		clock += delta * WALK / float(CLIPS[0][2]) if v > 0.05 else 0.0
		tb = _when(0)
	else:
		var i := 0 if v < RUN else 1
		w = clampf((v - CLIPS[i][1]) / (CLIPS[i + 1][1] - CLIPS[i][1]), 0.0, 1.0)
		clock += delta * v / lerpf(CLIPS[i][2], CLIPS[i + 1][2], w)
		a = gaits[i]
		b = gaits[i + 1]
		ta = _when(i)
		tb = _when(i + 1)
	_pose(a, ta, b, tb, w)


func _pose(a: Dictionary, ta: float, b: Dictionary, tb: float, w: float) -> void:
	var an: Animation = a.a
	var bn: Animation = b.a
	var ar: PackedInt32Array = a.rot
	var br: PackedInt32Array = b.rot
	for i in ar.size():
		if ar[i] < 0 or br[i] < 0:
			continue
		var q: Quaternion
		if w <= 0.001:
			q = an.rotation_track_interpolate(ar[i], ta)
		elif w >= 0.999:
			q = bn.rotation_track_interpolate(br[i], tb)
		else:
			q = an.rotation_track_interpolate(ar[i], ta).slerp(bn.rotation_track_interpolate(br[i], tb), w)
		skel.set_bone_pose_rotation(i, q)
	skel.set_bone_pose_position(0, an.position_track_interpolate(a.pos, ta).lerp(bn.position_track_interpolate(b.pos, tb), w))


## Widens the thighs' swing about its middle by `k` (once per shared clip).
static func stretch(a: Animation, k: float) -> void:
	if a.has_meta("stretched"):
		return
	a.set_meta("stretched", true)
	for bone in ["LeftUpLeg", "RightUpLeg"]:
		var i := a.find_track(NodePath("Skeleton3D:" + bone), Animation.TYPE_ROTATION_3D)
		if i < 0:
			continue
		var n := a.track_get_key_count(i)
		var mid: Quaternion = a.track_get_key_value(i, 0)
		var sum := Vector4.ZERO
		for j in n:
			var q: Quaternion = a.track_get_key_value(i, j)
			if q.dot(mid) < 0.0:
				q = -q
			sum += Vector4(q.x, q.y, q.z, q.w)
		sum = sum.normalized()
		mid = Quaternion(sum.x, sum.y, sum.z, sum.w)
		for j in n:
			var d: Quaternion = mid.inverse() * (a.track_get_key_value(i, j) as Quaternion)
			if d.w < 0.0:
				d = -d
			var ang := d.get_angle()
			if ang > 0.0001:
				d = Quaternion(d.get_axis(), ang * k)
			a.track_set_key_value(i, j, (mid * d).normalized())
