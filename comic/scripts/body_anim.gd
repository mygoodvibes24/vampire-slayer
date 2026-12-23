extends RefCounted
## What the hero and the vampires share to play their clips by hand: sampling a clip into a pose,
## cross-fading from whatever pose was last shown, planting the feet, and reading a clip's steps and
## the sword's path out of it once, when the street loads.
##
## The clips had their travel taken out, so a planted foot slides under him. `steps()` finds where each
## foot is planted and from that the ground his hips really cover; the body then moves by exactly that
## much, always under the hips, and the planted foot stays on its spot. A shorter step in (`k`) scales the
## ground covered and the feet's places together; a longer one (`extra`) is added to the body and to the
## foot that is in the air, never to the one that stands.

const RATE := 60.0 # steps() samples a second
const PATH_RATE := 120.0 # blade path samples a second

## The joints every clip and pose speaks of. A body whose bones are called something else says so in
## characters.gd ("bones": joint -> bone); bones it has besides these (fingers, more spine) stay at rest.
const JOINTS := ["Hips", "Spine02", "Spine01", "Spine", "neck", "Head",
	"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]

var skel: Skeleton3D
var names := {} # joint -> bone, where they differ
var clips := {} # name -> {a, rot, pos, len}
var q: Array[Quaternion] = [] # the pose being built: every bone's local turn
var hips := Vector3.ZERO
var centre := Vector2.ZERO # where a step clip's hips are held (x, z)
var rest: Array[Vector3] = [] # each bone's place in its parent
var rest_q: Array[Quaternion] = []
var own := PackedByteArray() # bones someone else turns (fingers, helpers)
var twists: Array[Dictionary] = []
var up_chain := {} # bone -> the bones from the hips to it
var _shown: Array[Quaternion] = [] # the last two poses on screen, and the seconds between them
var _shown_was: Array[Quaternion] = []
var _shown_hips := Vector3.ZERO
var _shown_dt := 0.0
var _dt := 0.0
var _off: Array = [] # per bone while a move eases in: [axis, polynomial] of what is left of the last one
var _off_hips := Vector3.ZERO
var _off_new := false
var _fade := 0.0
var _fade_len := 0.0


func setup_clips(model: Node3D, list: Array) -> void:
	skel = model.get_node("Skeleton3D")
	names = model.get_meta("bones", {})
	var ap: AnimationPlayer = model.get_node("AnimationPlayer")
	ap.active = false
	for i in skel.get_bone_count():
		q.append(skel.get_bone_rest(i).basis.get_rotation_quaternion())
		rest.append(skel.get_bone_rest(i).origin)
		rest_q.append(q[i])
		var bone := skel.get_bone_name(i)
		own.append(1 if bone.begins_with("Coat") or bone.begins_with("Hair") or bone.begins_with("Lip") or bone.begins_with("Brow") or bone.ends_with("Twist") or (bone.contains("Hand") and not bone.ends_with("Hand")) else 0)
	for s in ["Left", "Right"]:
		var at := skel.find_bone(s + "ForeArmTwist")
		if at >= 0:
			twists.append({"fore_twist": at, "arm_twist": skel.find_bone(s + "ArmTwist"), "arm": joint(s + "Arm"), "fore": joint(s + "ForeArm"), "hand": joint(s + "Hand"),
				"axis_arm": rest[joint(s + "ForeArm")].normalized(), "axis_fore": rest[joint(s + "Hand")].normalized(), "mid": 0.0})
	hips = rest[0]
	centre = Vector2(rest[0].x, rest[0].z)
	for n in list:
		clips[n] = tracks(ap.get_animation(n if ap.has_animation(n) else "ref/" + n))


## The bone that is this joint in this body.
func joint(n: String) -> int:
	return skel.find_bone(names.get(n, n))


func tracks(a: Animation) -> Dictionary:
	var rot := PackedInt32Array()
	rot.resize(skel.get_bone_count())
	rot.fill(-1)
	var pos := -1
	for i in a.get_track_count():
		var b := joint(String(a.track_get_path(i).get_concatenated_subnames()))
		if b < 0:
			continue
		if a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			rot[b] = i
		elif a.track_get_type(i) == Animation.TYPE_POSITION_3D and b == 0:
			pos = i
	return {"a": a, "rot": rot, "pos": pos, "len": a.length}


## Mixes a clip into the pose; `only` (bone -> share, or empty) limits it to some bones. A clip that
## travels by its own steps is `centred`: its hips stay over the body, which does the moving.
func mix(c: Dictionary, t: float, w := 1.0, only := PackedFloat32Array(), centred := false) -> void:
	if w <= 0.001:
		return
	var a: Animation = c.a
	var rot: PackedInt32Array = c.rot
	for i in rot.size():
		if rot[i] < 0:
			continue
		var ww := w if only.is_empty() else w * only[i]
		if ww <= 0.001:
			continue
		var r := a.rotation_track_interpolate(rot[i], t)
		q[i] = r if ww >= 0.999 else q[i].slerp(r, ww)
	if c.pos >= 0:
		var ww := w if only.is_empty() else w * only[0]
		var p := a.position_track_interpolate(c.pos, t)
		if centred:
			p = Vector3(centre.x, p.y, centre.y)
		hips = hips.lerp(p, ww)


## The next poses ease in from the one on screen now over `secs`.
##
## What is kept is not the old pose but how far it was from the new one and how fast every joint was going:
## that difference dies away while the new move already runs. So an arm that was swinging swings on into
## the next move, and nothing stops dead or jumps.
func ease_from_here(secs: float) -> void:
	_fade = secs
	_fade_len = secs
	_off_new = true


## The rest of a start `x` with speed `v` that has to be 0, and at rest, after `T`: its six factors.
static func _die(x: float, v: float, T: float) -> PackedFloat32Array:
	v = minf(v, x * 1.5 / T) # (swings on a little, never far)
	if v < 0.0:
		T = minf(T, -5.0 * x / v)
	if T < 0.005:
		return PackedFloat32Array([0, 0, 0, 0, 0, 0, 0.005])
	var a := maxf((-8.0 * v * T - 20.0 * x) / (T * T), 0.0)
	return PackedFloat32Array([x, v, a * 0.5, -(3.0 * a * T * T + 12.0 * v * T + 20.0 * x) / (2.0 * T * T * T),
		(3.0 * a * T * T + 16.0 * v * T + 30.0 * x) / (2.0 * pow(T, 4.0)), -(a * T * T + 6.0 * v * T + 12.0 * x) / (2.0 * pow(T, 5.0)), T])


static func _left(p: PackedFloat32Array, t: float) -> float:
	return 0.0 if t >= p[6] else p[0] + t * (p[1] + t * (p[2] + t * (p[3] + t * (p[4] + t * p[5]))))


func _start_fade() -> void:
	_off_new = false
	_off.resize(q.size())
	for i in q.size():
		_off[i] = null
		if own[i]:
			continue
		var d := (_shown[i] * q[i].inverse()).normalized()
		if d.w < 0.0:
			d = -d
		var x := d.get_angle()
		if x < 0.002:
			continue
		var axis := d.get_axis().normalized()
		var v := 0.0
		if _shown_dt > 0.0:
			var w := (_shown[i] * _shown_was[i].inverse()).normalized()
			if w.w < 0.0:
				w = -w
			if w.get_angle() > 0.0005:
				v = w.get_axis().normalized().dot(axis) * w.get_angle() / _shown_dt
		_off[i] = [axis, _die(x, v, _fade_len)]
	_off_hips = _shown_hips - hips


func fade_share() -> float:
	return 1.0 if _fade <= 0.0 else smoothstep(0.0, 1.0, 1.0 - _fade / _fade_len)


func fade_in(delta: float) -> void:
	_dt = delta
	if _fade <= 0.0:
		return
	if _shown.size() != q.size():
		_fade = 0.0
		return
	if _off_new:
		_start_fade()
	_fade -= delta
	if _fade <= 0.0:
		return
	var t := _fade_len - _fade
	for i in q.size():
		if _off[i] != null:
			q[i] = (Quaternion(_off[i][0], _left(_off[i][1], t)) * q[i]).normalized()
	hips += _off_hips * (1.0 - fade_share())


func show_pose() -> void:
	if _dt > 0.0 or _shown.is_empty():
		_shown_was = _shown if not _shown.is_empty() else q.duplicate()
		_shown_dt = _dt if not _shown.is_empty() else 0.0
		_dt = 0.0
	_shown = q.duplicate()
	_shown_hips = hips
	for i in q.size():
		if not own[i]:
			skel.set_bone_pose_rotation(i, q[i])
	skel.set_bone_pose_position(0, hips)
	for t in twists:
		_untwist(t)


## Bodies made here have two helper bones in each arm. A forearm cannot turn at the elbow: all of its roll,
## with the hand's, goes to the wrist, half of it by the middle of the forearm. The shoulder end of the upper
## arm likewise keeps back most of the arm's own roll.
func _untwist(t: Dictionary) -> void:
	var f: Vector3 = t.axis_fore
	var fore := roll_about(rest_q[t.fore].inverse() * q[t.fore], f)
	skel.set_bone_pose_rotation(t.fore, q[t.fore] * Quaternion(f, -fore))
	var hand: Quaternion = Quaternion(f, fore) * q[t.hand]
	skel.set_bone_pose_rotation(t.hand, hand)
	var all: float = wrapf(roll_about(hand * rest_q[t.hand].inverse(), f) - t.mid, -PI, PI) + t.mid
	skel.set_bone_pose_rotation(t.fore_twist, rest_q[t.fore_twist] * Quaternion(f, all * 0.52))
	var u: Vector3 = t.axis_arm
	skel.set_bone_pose_rotation(t.arm_twist, rest_q[t.arm_twist] * Quaternion(u, -0.65 * roll_about(rest_q[t.arm].inverse() * q[t.arm], u)))


## How far the right forearm and hand are rolled, and the wrist bent, degrees (tests/body_checks.gd).
func strain() -> Vector2:
	for t in twists:
		if t.hand == joint("RightHand"):
			var f: Vector3 = t.axis_fore
			var hand: Quaternion = Quaternion(f, roll_about(rest_q[t.fore].inverse() * q[t.fore], f)) * q[t.hand] * rest_q[t.hand].inverse()
			var roll := roll_about(hand, f)
			return Vector2(rad_to_deg(roll), rad_to_deg(absf(wrapf((Quaternion(f, -roll) * hand).normalized().get_angle(), -PI, PI))))
	return Vector2.ZERO


## How far a turn goes round an axis, radians.
static func roll_about(r: Quaternion, axis: Vector3) -> float:
	return wrapf(2.0 * atan2(Vector3(r.x, r.y, r.z).dot(axis), r.w), -PI, PI)


# ---------------------------------------------------------------- working out where things are
func chain(bone: String) -> PackedInt32Array:
	if not up_chain.has(bone):
		var l := PackedInt32Array()
		var b := joint(bone)
		while b >= 0:
			l.append(b)
			b = skel.get_bone_parent(b)
		l.reverse()
		up_chain[bone] = l
	return up_chain[bone]


## A bone in skeleton space, from the pose being built.
func bone_at(bone: String) -> Transform3D:
	var p := hips
	var r := q[0]
	var l := chain(bone)
	for i in range(1, l.size()):
		p += r * rest[l[i]]
		r = r * q[l[i]]
	return Transform3D(Basis(r), p)


## The same from a clip at time t, without touching the pose.
func clip_bone(c: Dictionary, t: float, bone: String) -> Transform3D:
	var a: Animation = c.a
	var p: Vector3 = a.position_track_interpolate(c.pos, t) if c.pos >= 0 else rest[0]
	var l := chain(bone)
	var r := a.rotation_track_interpolate(c.rot[0], t)
	for i in range(1, l.size()):
		p += r * rest[l[i]]
		r = r * (a.rotation_track_interpolate(c.rot[l[i]], t) if c.rot[l[i]] >= 0 else q[l[i]])
	return Transform3D(Basis(r.normalized()), p)


## Leans the whole of him over his planted boots: `lean` radians ahead (+) and to his left (+), `twist` his
## shoulders to the left against his hips, `dip` metres down. The boots stay as they are.
func weigh(lean: Vector2, twist: float, dip: float) -> void:
	if lean.length() < 0.002 and absf(twist) < 0.002 and absf(dip) < 0.001:
		return
	var feet := {}
	for s in ["Left", "Right"]:
		feet[s] = bone_at(s + "Foot")
	var tip := Quaternion(Vector3.RIGHT, lean.x * 0.45) * Quaternion(Vector3.BACK, -lean.y * 0.45)
	var g := q[0]
	q[0] = (tip * Quaternion(Vector3.UP, -twist * 0.35) * g).normalized()
	hips += Vector3(lean.y * 0.30, -dip, lean.x * 0.30)
	for b in [["Spine02", 0.2], ["Spine01", 0.2], ["Spine", 0.15]]:
		over(b[0], Quaternion(Vector3.UP, twist * 0.45) * Quaternion(Vector3.RIGHT, lean.x * b[1]) * Quaternion(Vector3.BACK, -lean.y * b[1]))
	for s in feet:
		ankle_to(s, feet[s].origin, feet[s].basis.get_rotation_quaternion())


## Turns a joint, and all that hangs on it, by `r` in skeleton space.
func over(j: String, r: Quaternion) -> void:
	var i := joint(j)
	var g := bone_at(j).basis.get_rotation_quaternion()
	q[i] = (q[i] * g.inverse() * r * g).normalized()


# ---------------------------------------------------------------- feet
## Reads a clip's steps: `root` = ground the hips cover (skeleton space, x and z) at each sample, `left` /
## `right` = where the ankle belongs on that ground, a planted boot on one spot.
## `by`: the joint whose places are kept (the ankle, or the ball of the foot).
func steps(c: Dictionary, by := "Foot") -> Dictionary:
	if (c.a as Animation).has_meta("root"): # a hand-posed clip was written with its steps
		var o := {}
		for m in (c.a as Animation).get_meta_list():
			o[String(m)] = c.a.get_meta(m)
		return o
	var n := int(ceil(c.len * RATE)) + 1
	var foot := {}
	var down := {}
	for s in ["Left", "Right"]:
		var p := PackedVector2Array()
		var h := PackedFloat32Array()
		for i in n:
			var t := minf(i / RATE, c.len - 0.0001)
			var ankle := clip_bone(c, t, s + "Foot").origin
			var ball := clip_bone(c, t, s + "ToeBase").origin
			p.append(Vector2(ankle.x, ankle.z) if by == "Foot" else Vector2(ball.x, ball.z))
			h.append(minf(ankle.y - skel.get_bone_global_rest(joint(s + "Foot")).origin.y, ball.y - skel.get_bone_global_rest(joint(s + "ToeBase")).origin.y))
		foot[s] = p
		down[s] = h
	var low := 9.0
	for i in n:
		low = minf(low, minf(down.Left[i], down.Right[i]))
	var weight := {"Left": PackedFloat32Array(), "Right": PackedFloat32Array()}
	for s in weight:
		for i in n:
			weight[s].append(1.0 - smoothstep(0.02, 0.055, down[s][i] - low))
	var root := PackedVector2Array([Vector2.ZERO])
	var last := Vector2.ZERO
	for i in range(1, n):
		var wl: float = minf(weight.Left[i], weight.Left[i - 1])
		var wr: float = minf(weight.Right[i], weight.Right[i - 1])
		if wl + wr > 0.05:
			last = -((foot.Left[i] - foot.Left[i - 1]) * wl + (foot.Right[i] - foot.Right[i - 1]) * wr) / (wl + wr)
		root.append(root[i - 1] + last)
	var out := {"n": n}
	for s in ["Left", "Right"]:
		var on: PackedFloat32Array = weight[s]
		# each planted stretch stands on its own average spot; between two of them the correction eases over
		var fix := PackedVector2Array()
		fix.resize(n)
		var marks := [] # [first, last, spot]
		var i := 0
		while i < n:
			if on[i] > 0.5:
				var j := i
				var sum := Vector2.ZERO
				while j < n and on[j] > 0.5:
					sum += root[j] + foot[s][j]
					j += 1
				if j - i >= 4:
					marks.append([i, j - 1, sum / (j - i)])
				i = j
			else:
				i += 1
		for k in marks.size():
			for j in range(marks[k][0], marks[k][1] + 1):
				fix[j] = marks[k][2] - (root[j] + foot[s][j])
			var from: int = marks[k - 1][1] if k > 0 else -1
			var a: Vector2 = fix[from] if from >= 0 else Vector2.ZERO
			var b: Vector2 = fix[marks[k][0]]
			for j in range(from + 1, marks[k][0]):
				fix[j] = a.lerp(b, float(j - from) / (marks[k][0] - from))
		if not marks.is_empty():
			var e: int = marks[-1][1]
			for j in range(e + 1, n):
				fix[j] = fix[e]
		var spot := PackedVector2Array()
		for j in n:
			spot.append(root[j] + foot[s][j] + fix[j])
		out[s.to_lower()] = spot
		out[s.to_lower() + "_on"] = marks.map(func(m): return Vector2(m[0] / RATE if m[0] > 0 else -1.0, m[1] / RATE))
	for i in n: # from the clip's own origin to its hips
		var h: Vector3 = (c.a as Animation).position_track_interpolate(c.pos, minf(i / RATE, c.len - 0.0001))
		root[i] += Vector2(h.x, h.z) - centre
	out.root = root
	return out


static func at(list: PackedVector2Array, t: float) -> Vector2:
	var f := clampf(t * RATE, 0.0, list.size() - 1.001)
	var i := int(f)
	return list[i].lerp(list[i + 1], f - i)


## Moves the ankle to (x, z) in skeleton space, `lift` metres higher than the pose has it; the boot keeps
## its angle.
func leg_to(side: String, xz: Vector2, w: float, lift := 0.0) -> void:
	if w <= 0.001:
		return
	var ankle := bone_at(side + "Foot").origin
	ankle_to(side, ankle.lerp(Vector3(xz.x, ankle.y + lift, xz.y), w))


## Two-bone leg to an ankle's place in skeleton space, the knee bending the way it does; the foot keeps its
## turn or takes `foot`.
func ankle_to(side: String, to: Vector3, foot = null) -> void:
	var l := chain(side + "Foot")
	var bu := l[l.size() - 3]
	var bl := l[l.size() - 2]
	var bf := l[l.size() - 1]
	var hq := q[0]
	var a := hips + hq * rest[bu]
	var uq := hq * q[bu]
	var knee := a + uq * rest[bl]
	var lq := uq * q[bl]
	var ankle := knee + lq * rest[bf]
	var fq: Quaternion = lq * q[bf] if foot == null else foot
	if to.distance_squared_to(ankle) < 1e-7 and foot == null:
		return
	var l1 := rest[bl].length()
	var l2 := rest[bf].length()
	var d := to - a
	var len := clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.9995)
	var dir := d.normalized()
	var bend := knee - a
	bend -= dir * bend.dot(dir)
	bend = bend.normalized() if bend.length_squared() > 1e-6 else hq * Vector3.BACK
	var c := clampf((l1 * l1 + len * len - l2 * l2) / (2.0 * l1 * len), -1.0, 1.0)
	var k2 := a + (dir * c + bend * sqrt(1.0 - c * c)) * l1
	var end := a + dir * len
	uq = Quaternion((knee - a).normalized(), (k2 - a).normalized()) * uq
	lq = uq * q[bl]
	lq = Quaternion((lq * rest[bf]).normalized(), (end - k2).normalized()) * lq
	q[bu] = (hq.inverse() * uq).normalized()
	q[bl] = (uq.inverse() * lq).normalized()
	q[bf] = (lq.inverse() * fq).normalized()


## How far his hips are down for a boot out of reach: they go there and come back in about a tenth of a second, never
## from one picture to the next (till then the boot hangs back a little).
const SINK_MOST := 0.20
var _sunk := 0.0
var _sunk_v := 0.0


func _sinks_to(want: float) -> float:
	var left := _dt if _dt > 0.0 else 0.0
	while left > 0.0:
		var h := minf(left, 0.005)
		left -= h
		_sunk_v += ((want - _sunk) * 784.0 - _sunk_v * 56.0) * h
		_sunk += _sunk_v * h
	return maxf(_sunk, 0.0)


## Puts the balls of the feet where they belong (skeleton space; side -> place). A heel comes up when its
## leg is too short for that, and past that the hips sink.
func balls_to(places: Dictionary) -> void:
	const HEEL := 0.85 # radians at most
	var how := {}
	var sink := 0.0
	for s in places:
		var foot := bone_at(s + "Foot")
		var toe := bone_at(s + "ToeBase")
		var sole := toe.origin - foot.origin
		var l := chain(s + "Foot")
		var hip := hips + q[0] * rest[l[l.size() - 3]]
		var most := (rest[l[l.size() - 2]].length() + rest[l[l.size() - 1]].length()) * 0.997
		var flat := Vector3(sole.x, 0, sole.z)
		var heel := 0.0
		var ankle: Vector3 = places[s] - sole
		if ankle.distance_to(hip) > most and flat.length() > 0.02:
			var ax := Vector3.UP.cross(flat.normalized())
			var lo := 0.0
			heel = HEEL
			for i in 7:
				var mid := (lo + heel) * 0.5
				if (places[s] - Basis(ax, mid) * sole).distance_to(hip) > most:
					lo = mid
				else:
					heel = mid
			ankle = places[s] - Basis(ax, heel) * sole
			how[s] = [ankle, Quaternion(ax, heel) * foot.basis.get_rotation_quaternion(), toe.basis.get_rotation_quaternion()]
			var d := ankle - hip
			if d.length() > most:
				sink = maxf(sink, -d.y - sqrt(maxf(most * most - d.x * d.x - d.z * d.z, 0.0)))
		else:
			how[s] = [ankle, foot.basis.get_rotation_quaternion(), toe.basis.get_rotation_quaternion()]
	hips.y -= _sinks_to(minf(sink, SINK_MOST))
	for s in how:
		ankle_to(s, how[s][0], how[s][1])
		var t := joint(s + "ToeBase")
		q[t] = (bone_at(s + "Foot").basis.get_rotation_quaternion().inverse() * how[s][2]).normalized()


## Two-bone arm: brings the hand bone to `to` (skeleton space), the elbow out along `elbow`; `w` is how
## much of it, each joint turning over from the pose that is there. `shrug` lifts the collarbone (radians).
func arm_to(side: String, to: Transform3D, w: float, elbow: Vector3, shrug := 0.0) -> void:
	if w <= 0.001:
		return
	var l := chain(side + "Hand")
	var bs := l[l.size() - 4]
	var bu := l[l.size() - 3]
	var bl := l[l.size() - 2]
	var bh := l[l.size() - 1]
	if shrug != 0.0:
		var sg := bone_at(side + "Shoulder").basis.get_rotation_quaternion()
		var parent := sg * q[bs].inverse()
		q[bs] = (parent.inverse() * Quaternion(Vector3.BACK, -shrug if side == "Right" else shrug) * sg).normalized()
	var up := bone_at(side + "Arm")
	var pq := up.basis.get_rotation_quaternion() * q[bu].inverse()
	var a := up.origin
	var l1 := rest[bl].length()
	var l2 := rest[bh].length()
	var d := to.origin - a
	var len := clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	var dir := d.normalized()
	var bend := elbow - dir * elbow.dot(dir)
	bend = bend.normalized() if bend.length_squared() > 1e-6 else Vector3.DOWN
	var c := clampf((l1 * l1 + len * len - l2 * l2) / (2.0 * l1 * len), -1.0, 1.0)
	var mid := a + (dir * c + bend * sqrt(1.0 - c * c)) * l1
	var uq := pq * q[bu]
	uq = Quaternion((uq * rest[bl]).normalized(), (mid - a).normalized()) * uq
	var lq := uq * q[bl]
	lq = Quaternion((lq * rest[bh]).normalized(), (a + dir * len - mid).normalized()) * lq
	var hq := to.basis.get_rotation_quaternion()
	# the forearm takes most of the hand's roll, so the wrist does not wring
	var rel := (lq * skel.get_bone_rest(bh).basis.get_rotation_quaternion()).inverse() * hq
	var ax := rest[bh].normalized()
	var local := skel.get_bone_rest(bh).basis.get_rotation_quaternion() * rel
	var tw := Quaternion(ax.x * local.dot(Quaternion(ax.x, ax.y, ax.z, 0)), ax.y * local.dot(Quaternion(ax.x, ax.y, ax.z, 0)), ax.z * local.dot(Quaternion(ax.x, ax.y, ax.z, 0)), local.w)
	if tw.length_squared() > 1e-4:
		lq = (lq * Quaternion.IDENTITY.slerp(tw.normalized(), 0.65)).normalized()
	var lu := (pq.inverse() * uq).normalized()
	var ll := (uq.inverse() * lq).normalized()
	var lh := (lq.inverse() * hq).normalized()
	q[bu] = q[bu].slerp(lu, w) if w < 0.999 else lu
	q[bl] = q[bl].slerp(ll, w) if w < 0.999 else ll
	q[bh] = q[bh].slerp(lh, w) if w < 0.999 else lh


# ---------------------------------------------------------------- the sword
## The blade's own path through a clip between two times: from the guard and to the tip, in skeleton
## space, PATH_RATE times a second. Hits are judged on this, so they are the same at any frame rate.
## With `limb` it is the way of that shin and boot instead.
func blade_path(c: Dictionary, on: float, off: float, grip: Transform3D, z0: float, z1: float, limb := []) -> Dictionary:
	var lo := PackedVector3Array()
	var hi := PackedVector3Array()
	var n := int(round((off - on) * PATH_RATE)) + 1
	for i in n:
		var t := on + i / PATH_RATE
		var p: Vector3 = (c.a as Animation).position_track_interpolate(c.pos, t)
		var over := Vector3(centre.x - p.x, 0, centre.y - p.z)
		if not limb.is_empty():
			var a := clip_bone(c, t, limb[0]).origin
			var b := clip_bone(c, t, limb[1]).origin
			lo.append(a + over)
			hi.append(b + over + (b - a).normalized() * 0.06)
			continue
		var h := clip_bone(c, t, "RightHand") * grip
		h.origin += over
		lo.append(h * Vector3(0, 0, z0))
		hi.append(h * Vector3(0, 0, z1))
	return {"on": on, "lo": lo, "hi": hi}
