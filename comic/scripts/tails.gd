extends RefCounted
## What hangs on a vampire and has bones of its own: the skirts of a coat (CoatFL1, CoatFL2: front left, from the waist
## to the knee and on to the hem; FR, BL, BR) and long hair (Hair1, Hair2). Not simulated: every frame each piece hangs
## straight down, trails behind the way he goes, and is pushed out by the leg it lies on.

const PIECES := [["FL", "Left", true], ["FR", "Right", true], ["BL", "Left", false], ["BR", "Right", false]]

const WAYS_OUT := [Vector3.DOWN, Vector3(1, -1, 0), Vector3(-1, -1, 0), Vector3(0, -1, 1), Vector3(0, -1, -1), Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]

const FALLS_OPEN := Vector3(0.40, 0.30, 0.95) # radians: down, out to the side, and its lower half down
const HIGHEST := 2.3 # radians a front of the coat is carried up by a thigh

var a # body_anim.gd
var skel: Skeleton3D
var exact := false # it goes sideways just as far as the thigh under it (doorman.gd)
var fly := 0.0 # 0..1: the coat stands out behind her, as high as her hips (vesper_fight.gd)
var wrap := 0.0 # how far the left front, which lies over the right one, is carried by the right thigh too
var _coat := [] # [upper bone, lower bone, thigh, shin, front, side, rest way of the thigh]
var _hair := PackedInt32Array()
var _front := -1 # her hair over her shoulders: it lies on her breast
var _hips := -1
var _head := -1
var _rest := {} # bone -> its turn at rest, in skeleton space
static var _ends := {} # mesh -> the same as _end, found once
var _end := {} # bone -> the outermost points on it
var _swing := Vector2.ZERO # how far it trails: ahead (+) and to his left (+), radians
var _swing_v := Vector2.ZERO
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO


func setup(anim, mesh: MeshInstance3D) -> void:
	a = anim
	skel = a.skel
	_hips = a.joint("Hips")
	_head = a.joint("Head")
	for p in PIECES:
		var u := skel.find_bone("Coat%s1" % p[0])
		if u >= 0:
			var th: int = a.joint(p[1] + "UpLeg")
			var way := (skel.get_bone_global_rest(a.joint(p[1] + "Leg")).origin - skel.get_bone_global_rest(th).origin).normalized()
			_coat.append([u, skel.find_bone("Coat%s2" % p[0]), p[1] + "UpLeg", p[1] + "Leg", p[2], 1.0 if p[1] == "Left" else -1.0, way])
	_front = skel.find_bone("HairF")
	for n in ["Hair1", "Hair2"]:
		if skel.find_bone(n) >= 0:
			_hair.append(skel.find_bone(n))
	for i in skel.get_bone_count():
		_rest[i] = skel.get_bone_global_rest(i).basis.get_rotation_quaternion()
	if not _ends.has(mesh.mesh):
		_ends[mesh.mesh] = _outermost(mesh)
	_end = _ends[mesh.mesh]


## For every bone here the outermost points of the cloth on it, seen from the bone: what must not go through the street.
func _outermost(mesh: MeshInstance3D) -> Dictionary:
	var out := {}
	var mine := {} # as the skin counts its bones
	for i in mesh.skin.get_bind_count():
		var b: int = skel.find_bone(mesh.skin.get_bind_name(i)) if mesh.skin.get_bind_name(i) != &"" else mesh.skin.get_bind_bone(i)
		if skel.get_bone_name(b).begins_with("Coat") or skel.get_bone_name(b).begins_with("Hair"):
			mine[i] = b
			out[b] = PackedVector3Array()
	var arr: Array = mesh.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var on: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var each := on.size() / v.size()
	for i in v.size():
		for k in each:
			if w[i * each + k] > 0.5 and mine.has(on[i * each + k]):
				out[mine[on[i * each + k]]].append(mesh.skin.get_bind_pose(on[i * each + k]) * v[i])
	for b in out:
		var few := PackedVector3Array()
		for way in WAYS_OUT:
			var best := Vector3.ZERO
			var most := -INF
			for p in out[b]:
				var d: float = (skel.get_bone_global_rest(b).basis * p).dot(way)
				if d > most:
					most = d
					best = p
			if not few.has(best):
				few.append(best)
		out[b] = few
	return out


## Turns a piece up about its upper end till no corner of it is in the street (his own feet stand at 0).
func _on_street(bone: int) -> void:
	var g := skel.get_bone_global_pose(bone)
	if g.origin.y > 1.25:
		return
	var was := g.basis
	for again in 3:
		var low := 0.012
		var worst := Vector3.ZERO
		for p in _end[bone]:
			var r: Vector3 = g.basis * p
			if g.origin.y + r.y < low:
				low = g.origin.y + r.y
				worst = r
		if worst == Vector3.ZERO:
			break
		var flat := Vector3(worst.x, 0, worst.z)
		if flat.length() < 0.02:
			flat = g.basis * Vector3.BACK * 0.02
			flat.y = 0.0
		var axis := flat.cross(Vector3.UP).normalized()
		var is_at := asin(clampf(worst.y / worst.length(), -1.0, 1.0))
		var to := asin(clampf((0.014 - g.origin.y) / worst.length(), -1.0, 1.0))
		g.basis = Basis(axis, to - is_at) * g.basis
	if g.basis != was:
		var par := skel.get_bone_global_pose(skel.get_bone_parent(bone)).basis
		skel.set_bone_pose_rotation(bone, (par.inverse() * g.basis).get_rotation_quaternion())


static func _turn(ahead: float, left: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, -ahead) * Quaternion(Vector3.BACK, left)


func _put(bone: int, parent: int, turn: Quaternion) -> void:
	skel.set_bone_pose_rotation(bone, (_rest[parent] as Quaternion).inverse() * turn * _rest[bone])


## How far ahead of straight down a limb points. A knee higher than the hip counts on past level (doorman.gd).
func _ahead(v: Vector3, least: float) -> float:
	return atan2(v.z, -v.y if exact and v.z > 0.25 else maxf(-v.y, least))


## `go`: how he moves, metres a second, in his own space (+Z ahead). After the pose is shown.
func update(delta: float, go: Vector3) -> void:
	delta = minf(delta, 0.033)
	var want := Vector2(-go.z, -go.x) * 0.085
	want = want.limit_length(0.75)
	_swing_v += ((want - _swing) * 70.0 - _swing_v * 9.0) * delta
	_swing += _swing_v * delta
	_sway_v += ((want * 0.8 - _sway) * 55.0 - _sway_v * 7.0) * delta
	_sway += _sway_v * delta
	if not _coat.is_empty():
		var hips: Quaternion = (a.bone_at("Hips").basis.get_rotation_quaternion() * (_rest[_hips] as Quaternion).inverse()).normalized()
		var back := hips.inverse()
		var down := back * Vector3.DOWN
		var hang := Vector2(clampf(atan2(down.z, -down.y), -1.1, 1.1), clampf(atan2(down.x, -down.y), -0.8, 0.8)) + _swing
		for c in _coat:
			var th: Vector3 = back * a.bone_at(c[2]).basis.get_rotation_quaternion() * (_rest[a.joint(c[2])] as Quaternion).inverse() * (c[6] as Vector3)
			var sh: Vector3 = back * a.bone_at(c[3]).basis.get_rotation_quaternion() * (_rest[a.joint(c[3])] as Quaternion).inverse() * (c[6] as Vector3)
			var thigh := _ahead(th, 0.02)
			var shin := _ahead(sh, 0.05)
			var side: float = clampf((atan2(th.x, maxf(-th.y, 0.3)) - atan2(c[6].x, -c[6].y)) * 0.62 + _swing.y * 0.4, -0.5, 0.5)
			if exact:
				side = clampf(asin(clampf(th.x, -1.0, 1.0)) - asin(clampf(c[6].x, -1.0, 1.0)) + _swing.y * 0.4, -0.7, 0.7)
			if wrap > 0.0 and c[4] and c[2] == "LeftUpLeg":
				var other: Quaternion = back * a.bone_at("RightUpLeg").basis.get_rotation_quaternion() * (_rest[a.joint("RightUpLeg")] as Quaternion).inverse()
				var o: Vector3 = other * (c[6] as Vector3)
				var lifted := _ahead(o, 0.02)
				var lies := wrap * (1.0 - smoothstep(1.4, 1.65, lifted)) # (that knee comes up through the opening: the coat falls apart over it)
				thigh = maxf(thigh, lifted * lies)
				o = back * a.bone_at("RightLeg").basis.get_rotation_quaternion() * (_rest[a.joint("RightLeg")] as Quaternion).inverse() * (c[6] as Vector3)
				shin = maxf(shin, _ahead(o, 0.05) * lies)
			var up: float
			var low: float
			if c[4]:
				up = clampf(maxf(thigh + 0.07 * smoothstep(0.1, 0.5, thigh), minf(hang.x, 0.25)), -0.10, HIGHEST if exact else 1.75)
				low = clampf(maxf(shin, lerpf(up, hang.x, 0.75)), -0.30, 1.6)
				if exact and c[2] == "RightUpLeg": # (his stamp: so high up it falls open, down along the outside of the thigh: make/doorman/thighs.py)
					var high := smoothstep(1.5, 1.7, thigh)
					up -= FALLS_OPEN.x * high
					side += FALLS_OPEN.y * high * c[5]
					low = lerpf(low, thigh - FALLS_OPEN.z, high)
			else:
				up = clampf(minf(thigh - 0.07 * smoothstep(0.1, 0.5, -thigh), hang.x), -1.5, 0.10)
				low = clampf(minf(shin, lerpf(up, hang.x, 0.6)), -1.7, 0.25)
				up = lerpf(up, -1.35, fly)
				low = lerpf(low, -1.62, fly)
			side += 0.42 * fly * c[5]
			var t1 := _turn(up, side)
			_put(c[0], _hips, t1)
			_on_street(c[0])
			_put(c[1], c[0], t1.inverse() * _turn(low, side * 0.8))
			_on_street(c[1])
	if _front >= 0:
		var chest: Transform3D = a.bone_at("Spine") * skel.get_bone_global_rest(a.joint("Spine")).affine_inverse() * skel.get_bone_global_rest(_front)
		var on: Transform3D = a.bone_at("Head").affine_inverse() * chest
		skel.set_bone_pose_position(_front, on.origin)
		skel.set_bone_pose_rotation(_front, on.basis.get_rotation_quaternion())
		_on_street(_front)
	if _hair.size() > 1:
		var head: Quaternion = (a.bone_at("Head").basis.get_rotation_quaternion() * (_rest[_head] as Quaternion).inverse()).normalized()
		var d := head.inverse() * Vector3.DOWN
		var h := Vector2(clampf(atan2(d.z, -d.y), -1.2, 0.30), clampf(atan2(d.x, -d.y), -0.5, 0.5)) + _sway * Vector2(0.9, 0.7)
		h.x = clampf(h.x, -1.3, 0.22)
		var t := _turn(h.x * 0.6, h.y * 0.6)
		_put(_hair[0], _head, t)
		_on_street(_hair[0])
		_put(_hair[1], _hair[0], t.inverse() * _turn(h.x, h.y))
		_on_street(_hair[1])
