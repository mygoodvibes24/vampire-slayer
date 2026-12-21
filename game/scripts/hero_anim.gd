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
const STEP_IN := 0.13 # seconds: a boot that has to change place as a swing starts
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
var _boots := {} # foot -> where it stood when this swing began
var _swing_t := 0.0
var _pins := {} # foot -> its spot on the street, or none while he walks
var _step := {} # foot -> [from, seconds into the step]


func setup(m: Node3D) -> void:
	model = m
	stretch(m.get_node("AnimationPlayer").get_animation("walk"), LONGER_WALK)
	setup_clips(m, ["idle", "walk", "run", "sprint", "idle_sword", "walk_sword", "run_sword", "sprint_sword", "quick1", "quick2", "quick3", "heavy"])
	idle = clips.idle
	var h: Vector3 = (idle.a as Animation).position_track_interpolate(idle.pos, 0.0)
	centre = Vector2(h.x, h.z)
	for c in CLIPS:
		gaits.append(clips[c[0]])
	sheath.setup(m, self)
	var grip := sheath.grip
	for n in Swings.ALL:
		var on: Array = Swings.ALL[n].hit
		moves[n] = {"st": steps(clips[n]), "path": blade_path(clips[n], on[0], on[1], grip, BLADE[0], BLADE[1])}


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
	mix(b, tb, w)
	if sheath.armed():
		mix(clips[_name(a) + "_sword"], ta)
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
	sheath.update(delta)
	show_pose()
	sheath.place()


## A moment of a swing. k, extra, gone: see body_anim.gd plant(); share_f / share_b: how far the front
## and back foot are through the added step.
func swing(n: String, time: float, k: float, extra: float, gone: float, share_f: float, share_b: float, delta: float) -> void:
	t += delta
	_pins.clear()
	var m: Dictionary = Swings.ALL[n]
	mix(clips[n], time, 1.0, PackedFloat32Array(), true)
	fade_in(delta)
	_swing_t += delta
	var st: Dictionary = moves[n].st
	var r := at(st.root, time)
	var x := model.global_transform
	for s in ["Left", "Right"]:
		var p := at(st[s.to_lower()], time)
		var is_front: bool = s == m.front
		var share := share_f if is_front else share_b
		var lift := 0.0
		if not (is_front and m.clip_step):
			lift = sin(PI * share) * minf(extra, 0.5) * 0.16
		var to := x * Vector3(p.x - r.x, 0, (p.y - r.y) * k + extra * share - gone)
		# from where the boot stood when the swing began: one stays there till the clip lifts it, the
		# other takes a quick step to its place
		if not _boots.has(s):
			_boots[s] = x * _shown(s)
		var there := smoothstep(m.stands[1], m.stands[2], time) if s == m.stands[0] else smoothstep(0.0, STEP_IN, _swing_t)
		if there < 1.0:
			var was: Vector3 = _boots[s]
			var far := Vector2(to.x - was.x, to.z - was.z).length()
			lift = maxf(lift, sin(PI * there) * clampf(far * 0.3, 0.0, 0.12))
			to = was.lerp(to, there)
		to = x.affine_inverse() * to
		leg_to(s, Vector2(to.x, to.z), 1.0, lift)
	_finish(delta)


## A new swing starts from the pose on screen.
func begin(secs: float) -> void:
	ease_from_here(secs)
	_boots.clear()
	_swing_t = 0.0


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
