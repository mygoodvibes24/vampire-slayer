extends "res://scripts/body_anim.gd"
## The hero's body: idle, walk, run and sprint blended by ground speed with one shared step clock; the
## raise and the swings of the sword; the sword worn, drawn and carried (sheath.gd).
##
## The step clock runs at whatever rate makes the planted boot go back exactly as fast as he goes
## forward at that moment, so it stays put. Standing still, each boot is pinned to its spot and only
## moves by taking a small step.
##
## CLIPS: [clip, ground speed it stands for (m/s), metres covered per full step cycle in the clip at
## his real size, cycles in the clip, clip share where the left foot is planted mid-stride].
## The measured columns come from tests/gait_probe.gd.

const Swings = preload("res://scripts/swings.gd")
const Sheath = preload("res://scripts/sheath.gd")
const WALK := 1.3
const RUN := 3.4
const SPRINT := 5.0
const LONGER_WALK := 1.38 # the clip is a slow stroll with short steps: its thighs swing this much wider

const CLIPS := [
	["walk", WALK, 1.46, 3.0, 0.108],
	["run", RUN, 2.78, 1.0, 0.084],
	["sprint", SPRINT, 2.16, 1.0, 0.48],
]
const BACK := 96 # samples of the planted boot's speed per clip
const BLADE := [0.07, 0.875] # guard to tip along the grip, metres
## how much of the raised sword each bone takes while he still walks: trunk, arms and head, no legs
const UPPER := [0.0, 0.45, 0.7, 0.9, 0.8, 0.8, 0.8, 0.8, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0]

var model: Node3D
var idle: Dictionary
var gaits: Array = []
var sheath := Sheath.new()
var back: Array = [] # per gait: metres (at his size) the planted boot goes back per step cycle, by clip share
var clock := 0.0 # step cycles
var t := 0.0
var speed := 0.0
var raise := 0.0 # 0..1 the sword goes up while the button is held
var moves := {} # swing -> {st, path}
var upper := PackedFloat32Array(UPPER)
var ready := 0.0 # 0..1: standing sword in hand, he stands his own way
var watch = null # where he looks (a place in the world), or null
var stray := Vector3.ZERO # how far his body is off the foot it stands on (Swings "over"), in the world
var _look := Vector2.ZERO # turn and tilt of the head toward it now
var _boots := {} # foot -> {lock: the spot it stands on or left, down, off, t} through a move
var _swing_t := 0.0
var _pins := {} # foot -> its spot on the street, or none while he walks
var _step := {} # foot -> [from, seconds into the step]


func setup(m: Node3D) -> void:
	model = m
	stretch(m.get_node("AnimationPlayer").get_animation("walk"), LONGER_WALK)
	setup_clips(m, ["idle", "walk", "run", "sprint", "idle_sword", "walk_sword", "run_sword", "sprint_sword", "heavy", "ref_stance"] + Swings.ALL.keys().filter(func(n): return n != "heavy"))
	idle = clips.idle
	var h: Vector3 = (idle.a as Animation).position_track_interpolate(idle.pos, 0.0)
	centre = Vector2(h.x, h.z)
	for c in CLIPS:
		gaits.append(clips[c[0]])
	sheath.setup(m, self)
	var grip := sheath.grip
	for n in Swings.ALL:
		var on: Array = Swings.ALL[n].hit
		moves[n] = {"st": steps(clips[n], "ToeBase"), "path": blade_path(clips[n], on[0], on[1], grip, BLADE[0], BLADE[1], Swings.ALL[n].get("limb", []))}
		moves[n].aim = _line(moves[n].path, Swings.ALL[n], m.scale.x)


## Call once the model has its real size: how fast each gait's planted boot goes back.
func measure_gaits() -> void:
	back.clear()
	for g in gaits.size():
		var c: Dictionary = gaits[g]
		var z := {}
		var y := {}
		var low := 9.0
		for s in ["Left", "Right"]:
			z[s] = PackedFloat32Array()
			y[s] = PackedFloat32Array()
			for i in BACK:
				var p := clip_bone(c, c.len * i / BACK, s + "Foot").origin * model.scale.x
				z[s].append(p.z)
				y[s].append(p.y)
				low = minf(low, p.y)
		var raw := PackedFloat32Array()
		var dphase: float = float(CLIPS[g][3]) / BACK # step cycles per sample
		for i in BACK:
			var s := "Left" if y.Left[i] < y.Right[i] else "Right"
			var j := (i + 1) % BACK
			raw.append((z[s][i] - z[s][j]) / dphase if y[s][i] < low + 0.045 else -1.0)
		var nominal: float = CLIPS[g][2]
		var smooth := PackedFloat32Array()
		for i in BACK:
			var sum := 0.0
			var n := 0
			for k in range(-1, 2):
				var r := raw[posmod(i + k, BACK)]
				if r > 0.0:
					sum += r
					n += 1
			smooth.append(clampf(sum / n if n > 0 else nominal, nominal * 0.55, nominal * 1.7))
		back.append(smooth)


func _when(i: int) -> float:
	var c: Array = CLIPS[i]
	return fposmod(clock / float(c[3]) + float(c[4]), 1.0) * gaits[i].len


func _back(i: int) -> float:
	if back.is_empty():
		return CLIPS[i][2]
	var f: float = _when(i) / gaits[i].len * BACK
	var k := int(f)
	return lerpf(back[i][k % BACK], back[i][(k + 1) % BACK], f - k)


## Standing, walking, running; `v` is the real ground speed this frame.
func update(delta: float, v: float) -> void:
	speed = v
	t += delta * (0.3 if sheath.armed() else 1.0) # sword in hand he stands dead still, bar his breath
	var a := idle
	var ta := fposmod(t, idle.len)
	var b: Dictionary = gaits[0]
	var w := 0.0
	var tb := 0.0
	# (in small steps: at 30 frames a second the boot's speed changes a good deal within one)
	var parts := maxi(1, ceili(delta / 0.009))
	var dt := delta / parts
	if v <= WALK:
		w = smoothstep(0.0, 1.0, clampf(v / WALK, 0.0, 1.0))
		if v > 0.05:
			for i in parts:
				clock += dt * clampf(v / maxf(w * _back(0), 0.05), 0.55, 1.6)
		tb = _when(0)
	else:
		var i := 0 if v < RUN else 1
		w = clampf((v - CLIPS[i][1]) / (CLIPS[i + 1][1] - CLIPS[i][1]), 0.0, 1.0)
		for k in parts:
			clock += dt * v / lerpf(_back(i), _back(i + 1), w)
		a = gaits[i]
		b = gaits[i + 1]
		ta = _when(i)
		tb = _when(i + 1)
	mix(a, ta)
	ready = move_toward(ready, 1.0 if sheath.armed() else 0.0, delta * 3.0)
	if a == idle:
		mix(clips.ref_stance, fposmod(t, clips.ref_stance.len), smoothstep(0.0, 1.0, ready))
	mix(b, tb, w)
	if sheath.armed() and a != idle:
		mix(clips[_name(a) + "_sword"], ta)
	if sheath.armed():
		mix(clips[_name(b) + "_sword"], tb, w)
	if raise > 0.0: # coiling for the heavy cut: all of him when he stands, trunk and arms on the move
		var at := lerpf(Swings.WIND[0], Swings.WIND[1], raise)
		var much := smoothstep(0.0, 0.45, raise)
		var still := 1.0 - smoothstep(0.1, 0.9, v)
		mix(clips.heavy, at, much * still, PackedFloat32Array(), true)
		mix(clips.heavy, at, much * (1.0 - still), upper)
	fade_in(delta)
	if v < 0.12 and delta > 0.0:
		_stand(delta)
	else:
		_pins.clear()
	_finish(delta)


func _name(c: Dictionary) -> String:
	return "idle" if c == idle else CLIPS[gaits.find(c)][0]


func _finish(delta: float) -> void:
	_eyes(delta)
	sheath.update(delta)
	show_pose()
	sheath.place()


## Radians to the side he must stand turned for a move's blade to come through the middle of someone at
## the distance it is meant for: the least that will do. Worked out from the clip, so any body has its own.
func _line(path: Dictionary, m: Dictionary, scl: float) -> float:
	if m.ideal <= 0.0:
		return 0.0
	var best := 0.0
	var best_gap := 9.0
	for i in 31:
		var b := (i + 1) / 2 * 0.02 * (1.0 if i % 2 else -1.0)
		var least := 9.0
		var at_him: Vector3 = Vector3(sin(b), 0, cos(b)) * m.ideal * m.get("dir", 1.0) / scl
		for j in path.lo.size():
			var p := Geometry3D.get_closest_points_between_segments(path.lo[j], path.hi[j], at_him + Vector3.UP * 0.4, at_him + Vector3.UP * 1.6 / scl)
			least = minf(least, p[0].distance_to(p[1]))
		if least < 0.08:
			return b
		if least < best_gap - 0.01:
			best_gap = least
			best = b
	return best


## Seconds the foot he stands on needs to come along when a kick is `extra` metres farther than its own step.
static func hop_time(extra: float) -> float:
	return 0.12 + 0.07 * absf(extra)


## A moment of a move. `k` shortens its own step; `extra` metres (body space) are added to it, of which
## `gone` are behind him now, along `way` (1 ahead, -1 behind).
func swing(n: String, time: float, k: float, extra: float, gone: float, way: float, delta: float) -> void:
	t += delta
	_pins.clear()
	ready = 1.0 if sheath.armed() else 0.0
	var m: Dictionary = Swings.ALL[n]
	mix(clips[n], time, 1.0, PackedFloat32Array(), true)
	fade_in(delta)
	_swing_t += delta
	var st: Dictionary = moves[n].st
	var r := at(st.root, time)
	var x := model.global_transform
	var inv := x.affine_inverse()
	var to_come := Vector3(0, 0, (extra - gone) * way) # the added step still ahead: a landing boot goes there
	var floor_y := skel.get_bone_global_rest(joint("LeftToeBase")).origin.y
	var places := {}
	stray = Vector3.ZERO
	for s in ["Left", "Right"]:
		var p := at(st[s.to_lower()], time)
		var here := Vector3(p.x - r.x, 0, (p.y - r.y) * k) # where the clip has the ball of this foot
		var pose := bone_at(s + "ToeBase").origin
		if not _boots.has(s):
			var now := _ball_shown(s)
			_boots[s] = {"lock": x * Vector3(now.x, 0, now.z), "down": true, "off": Vector3.ZERO, "t": time, "high": now.y - floor_y}
		var b: Dictionary = _boots[s]
		var down := false
		var land := -1.0 # when it next comes down
		for q in st[s.to_lower() + "_on"]:
			if time >= q.x and time <= q.y:
				down = true
			elif q.x > time and land < 0.0:
				land = q.x
		var push: bool = m.has("over") and absf(extra) > 0.05 and _swing_t < hop_time(extra)
		var hop: bool = push and m.over == s
		if push and not hop and b.down and b.high < 0.05: # and the other pushes him off till that one is down
			down = true
		if hop: # the foot he stands on has to come along
			down = false
		var y := maxf(pose.y, floor_y)
		if down:
			if not b.down:
				b.down = true
				b.lock = x * (here + to_come)
			b.high = move_toward(b.high, 0.0, delta * 4.0)
			y = floor_y + maxf(b.high, 0.0)
			places[s] = inv * Vector3(b.lock.x, x.origin.y, b.lock.z)
			if m.get("over", "") == s:
				stray = b.lock - x * (here + to_come)
				stray.y = 0.0
		else:
			if b.down:
				b.down = false
				b.off = inv.basis * (b.lock - x * here)
				b.t = time - delta
			var u := clampf((time - b.t) / clampf((land - b.t) * 0.85, 0.05, 0.08 if m.has("over") else 0.3), 0.0, 1.0) if land > 0.0 else clampf((time - b.t) / 0.12, 0.0, 1.0)
			if hop:
				u = _swing_t / hop_time(extra)
			u = smoothstep(0.0, 1.0, u)
			places[s] = here + (to_come * u if land > 0.0 or hop else Vector3.ZERO) + (b.off as Vector3) * (1.0 - u)
			if hop:
				y = floor_y + sin(PI * _swing_t / hop_time(extra)) * (0.03 + 0.06 * absf(extra))
			b.high = y - floor_y
		places[s].y = y
	balls_to(places)
	_finish(delta)


## Where the ball of a foot is in the pose now on screen.
func _ball_shown(side: String) -> Vector3:
	var p := skel.get_bone_pose_position(chain(side + "ToeBase")[0])
	var r := skel.get_bone_pose_rotation(chain(side + "ToeBase")[0])
	var l := chain(side + "ToeBase")
	for i in range(1, l.size()):
		p += r * rest[l[i]]
		r = r * skel.get_bone_pose_rotation(l[i])
	return p


## A new swing starts from the pose on screen.
func begin(secs: float) -> void:
	ease_from_here(secs)
	_boots.clear()
	_swing_t = 0.0


## Neck, then head, turn to whoever is next; no further than a neck goes.
func _eyes(delta: float) -> void:
	var want := Vector2.ZERO
	var head := bone_at("Head")
	if watch != null:
		var inv := model.global_transform.affine_inverse()
		var to: Vector3 = inv * (watch as Vector3) - head.origin
		var face := head.basis * skel.get_bone_global_rest(joint("Head")).basis.inverse() * Vector3.BACK
		var chest := bone_at("Spine").basis * skel.get_bone_global_rest(joint("Spine")).basis.inverse() * Vector3.BACK
		var c := atan2(chest.x, chest.z)
		var off := wrapf(atan2(to.x, to.z) - c, -PI, PI)
		if absf(off) < 1.9:
			want.x = wrapf(c + clampf(off, -1.25, 1.25) - atan2(face.x, face.z), -PI, PI)
			want.y = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.35, 0.35) * 0.8
	_look = _look.lerp(want, 1.0 - exp(-7.0 * delta))
	if _look.length() < 0.004:
		return
	for b in [["neck", 0.4], ["Head", 0.6]]: # (the neck carries the head along: it ends on the whole turn)
		var i := joint(b[0])
		var g := bone_at(b[0]).basis.get_rotation_quaternion()
		var share: float = b[1]
		var parent := g * q[i].inverse()
		var f := (g * skel.get_bone_global_rest(i).basis.get_rotation_quaternion().inverse()) * Vector3.BACK
		var side := Vector3.UP.cross(f * Vector3(1, 0, 1)).normalized()
		q[i] = (parent.inverse() * Quaternion(Vector3.UP, _look.x * share) * Quaternion(side, -_look.y * share) * g).normalized()


## Standing: the boots stay where they are; when the body has moved on, one at a time steps after it.
func _stand(delta: float) -> void:
	var x := model.global_transform
	var inv := x.affine_inverse()
	for s in ["Left", "Right"]:
		var want := x * bone_at(s + "Foot").origin
		if not _pins.has(s):
			_pins[s] = x * _shown(s)
			_step[s] = [_pins[s], -1.0]
		var other := "Right" if s == "Left" else "Left"
		var st: Array = _step[s]
		var lift := 0.0
		var spot: Vector3 = _pins[s]
		if st[1] < 0.0:
			var off := Vector2(want.x - spot.x, want.z - spot.z).length()
			if off > 0.09 and (not _step.has(other) or _step[other][1] < 0.0):
				st[0] = spot
				st[1] = 0.0
		if st[1] >= 0.0:
			st[1] += delta
			var f := clampf(st[1] / 0.24, 0.0, 1.0)
			spot = (st[0] as Vector3).lerp(want, smoothstep(0.0, 1.0, f))
			lift = sin(PI * f) * 0.05
			_pins[s] = spot
			if f >= 1.0:
				st[1] = -1.0
		var p := inv * Vector3(spot.x, want.y, spot.z)
		leg_to(s, Vector2(p.x, p.z), 1.0, lift)


## Where the ankle is in the pose now on screen.
func _shown(side: String) -> Vector3:
	var p := skel.get_bone_pose_position(0)
	var r := skel.get_bone_pose_rotation(0)
	var l := chain(side + "Foot")
	for i in range(1, l.size()):
		p += r * rest[l[i]]
		r = r * skel.get_bone_pose_rotation(l[i])
	return p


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
			var q0: Quaternion = a.track_get_key_value(i, j)
			if q0.dot(mid) < 0.0:
				q0 = -q0
			sum += Vector4(q0.x, q0.y, q0.z, q0.w)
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
