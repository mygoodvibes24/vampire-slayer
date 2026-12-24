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
const Pistol = preload("res://scripts/pistol.gd")
const WALK := 1.3
const RUN := 3.4
const SPRINT := 5.0

const CLIPS := [
	["walk", WALK, 1.57, 3.0, 0.104],
	["run", RUN, 2.86, 1.0, 0.092],
	["sprint", SPRINT, 2.29, 1.0, 0.492],
]
const HURTS := ["ref_hurt_front", "ref_hurt_back", "ref_hurt_left", "ref_hurt_right", "ref_thrown", "ref_held", "ref_break", "ref_dead", "ref_rage", "ref_rage_end", "ref_lifted", "ref_flung", "ref_flung_dead"]
const BACK := 96 # samples of the planted boot's speed per clip
const BLADE := [0.07, 0.930] # guard to tip along the grip, metres
## how much of the raised sword each bone takes while he still walks: trunk, arms and head, no legs
const UPPER := {"Spine02": 0.45, "Spine01": 0.7, "Spine": 0.9, "neck": 0.8, "Head": 0.8, "LeftShoulder": 1.0, "LeftArm": 1.0, "LeftForeArm": 1.0, "LeftHand": 1.0,
	"RightShoulder": 1.0, "RightArm": 1.0, "RightForeArm": 1.0, "RightHand": 1.0}

var model: Node3D
var idle: Dictionary
var gaits: Array = []
var sheath := Sheath.new()
var pistol := Pistol.new()
var throat = null # the throat his left hand is on (in the world), or null
var _on_throat := 0.0
var _throat_was := Vector3.ZERO
var backwards := false # he walks back or sideways with his eyes on something: the steps run the other way round
var back: Array = [] # per gait: metres (at his size) the planted boot goes back per step cycle, by clip share
var clock := 0.0 # step cycles
var t := 0.0
var speed := 0.0
var raise := 0.0 # 0..1 the sword goes up while the button is held
var moves := {} # swing -> {st, path}
var upper := PackedFloat32Array()
var ready := 0.0 # 0..1: standing sword in hand, he stands his own way
var watch = null # where he looks (a place in the world), or null
var stray := Vector3.ZERO # how far his body is off the foot it stands on (Swings "over"), in the world
var _look := Vector2.ZERO # turn and tilt of the head toward it now
var _boots := {} # foot -> {lock: the spot it stands on or left, down, off, t} through a move
var _swing_t := 0.0
var face: MeshInstance3D
var _lids := -1 # its blink shape
var _blink := 2.0 # seconds to the next one
var _breath := 0.0
var hunch := 0.0 # 0..1: he rages: low, ahead of himself, his chest going
var push := Vector2.ZERO # how hard he speeds up (+) or brakes, and turns to his left, m/s/s (hero.gd)
var lead := 0.0 # radians to his left he means to turn: his eyes are there first
var _weight := Vector3.ZERO # lean ahead, lean left, dip: springs, so he sways past and settles
var _weight_v := Vector3.ZERO
var _lag := 0.0 # his shoulders come round after his hips
var _lag_v := 0.0
var _pins := {} # foot -> its spot on the street, or none while he walks
var _slack := {} # foot -> how far it still is from where the walk has it
var _step := {} # foot -> [from, seconds into the step]
var leap: RefCounted # leap.gd: what is under him
var flying := false
var _air := 0.0 # 0 just off the ground .. 0.5 at the top .. 1 feet out for the landing
var _run_leap := 0.0 # how much of a running jump it is
var _lead_left := true
var _crouch := -1.0 # seconds since JUMP went down
var _crouch_len := 0.1
var _crouch_deep := 1.0
var _landing := -1.0 # seconds into it, standing
var _hard := 0.0
var binding := false
var hurts := {} # the clips of what happens to him -> the ground they cover
var bind := 0.0 # 0..1: his hands are at a bandage
var _slopes := {} # foot -> [height of what its heel and its ball are over], eased


func setup(m: Node3D, spill: Texture2D) -> void:
	model = m
	setup_clips(m, ["ref_idle", "walk", "run", "sprint", "walk_sword", "run_sword", "sprint_sword", "ref_stance", "ref_aim", "ref_crouch", "ref_jump", "ref_leap_left", "ref_leap_right", "ref_land", "ref_land_hard"] + ["ref_bind"] + HURTS + Swings.ALL.keys())
	for n in HURTS:
		hurts[n] = (clips[n].a as Animation).get_meta("root")
	upper.resize(skel.get_bone_count())
	for j in UPPER:
		upper[joint(j)] = UPPER[j]
	face = m.get_node("Skeleton3D/Mesh")
	_lids = face.find_blend_shape_by_name("blink")
	idle = clips.ref_idle
	var h: Vector3 = (idle.a as Animation).position_track_interpolate(idle.pos, 0.0)
	centre = Vector2(h.x, h.z)
	for c in CLIPS:
		gaits.append(clips[c[0]])
	sheath.setup(m, self)
	pistol.setup(m, self, spill)
	var grip := sheath.grip
	for n in Swings.ALL:
		var on: Array = Swings.ALL[n].hit
		if Swings.ALL[n].has("fire") or Swings.ALL[n].has("dash"):
			moves[n] = {"st": steps(clips[n], "ToeBase"), "path": {}, "aim": 0.0}
			continue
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
		# (it is the part of the sole on the street that has to stay put, not the ankle over it: heel, ball or toe-cap,
		# whichever is lowest just then)
		var raw := PackedFloat32Array()
		var dphase: float = float(CLIPS[g][3]) / BACK # step cycles per sample
		for s in ["Left", "Right"]:
			for part in [["Foot", -0.07], ["ToeBase", 0.0], ["ToeBase", 0.08]]:
				var rest: Vector3 = skel.get_bone_global_rest(joint(s + part[0])).origin
				var on: Vector3 = skel.get_bone_global_rest(joint(s + part[0])).affine_inverse() * Vector3(rest.x, 0.0, rest.z + part[1])
				var k: String = s + part[0] + str(part[1])
				z[k] = PackedFloat32Array()
				y[k] = PackedFloat32Array()
				for i in BACK:
					var p: Vector3 = clip_bone(c, c.len * i / BACK, s + part[0]) * on * model.scale.x
					z[k].append(p.z)
					y[k].append(p.y)
					low = minf(low, p.y)
		for i in BACK:
			var j := (i + 1) % BACK
			var best := ""
			for k in y:
				if best == "" or y[k][i] + y[k][j] < y[best][i] + y[best][j]:
					best = k
			raw.append((z[best][i] - z[best][j]) / dphase if y[best][i] < low + 0.03 else -1.0)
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
	if speed < 0.05 and v >= 0.05 and not _pins.is_empty(): # off the mark always with the same boot: it slides least
		clock = 0.7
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
				clock += dt * clampf(v / maxf(w * _back(0), 0.05), 0.55, 1.6) * (-1.0 if backwards else 1.0)
		tb = _when(0)
	else:
		var i := 0 if v < RUN else 1
		w = clampf((v - CLIPS[i][1]) / (CLIPS[i + 1][1] - CLIPS[i][1]), 0.0, 1.0)
		for k in parts:
			clock += dt * v / lerpf(_back(i), _back(i + 1), w) * (-1.0 if backwards else 1.0)
		a = gaits[i]
		b = gaits[i + 1]
		ta = _when(i)
		tb = _when(i + 1)
	mix(a, ta)
	ready = move_toward(ready, 1.0 if sheath.armed() else 0.0, delta * 3.0)
	if a == idle:
		mix(clips.ref_stance, fposmod(t, clips.ref_stance.len), smoothstep(0.0, 1.0, ready))
		if hunch > 0.0: # (low, his arms away from him, as the outbreak leaves him)
			mix(clips.ref_rage, clips.ref_rage.len - 0.01, 0.85 * smoothstep(0.0, 1.0, hunch) * smoothstep(0.0, 1.0, ready), PackedFloat32Array(), true)
		if pistol.up > 0.0:
			mix(clips.ref_aim, fposmod(t, clips.ref_aim.len), smoothstep(0.0, 1.0, pistol.up))
	mix(b, tb, w)
	if sheath.armed() and a != idle:
		mix(clips[_name(a) + "_sword"], ta)
	if sheath.armed():
		mix(clips[_name(b) + "_sword"], tb, w)
	if raise > 0.0: # coiling for the heavy cut: all of him when he stands, trunk and arms on the move
		var at := lerpf(Swings.WIND[0], Swings.WIND[1], raise)
		var much := smoothstep(0.0, 0.45, raise)
		var still := 1.0 - smoothstep(0.1, 0.9, v)
		mix(clips.ref_heavy, at, much * still, PackedFloat32Array(), true)
		mix(clips.ref_heavy, at, much * (1.0 - still), upper)
	if _landing >= 0.0:
		_landing += delta
		var w2 := 1.0 - smoothstep(0.6, 2.0, v)
		var l: Dictionary = clips.ref_land_hard if _hard > 0.55 else clips.ref_land
		if _landing >= l.len or w2 <= 0.0:
			_landing = -1.0
			ease_from_here(0.12)
		else:
			mix(l, _landing, w2, PackedFloat32Array(), true)
	if _crouch >= 0.0:
		_crouch += delta
		mix(clips.ref_crouch, 0.0, _crouch_deep * smoothstep(0.0, 1.0, minf(_crouch / _crouch_len, 1.0)) * (1.0 - smoothstep(0.3, 1.5, v)), PackedFloat32Array(), true)
	bind = move_toward(bind, 1.0 if binding else 0.0, delta * 5.0)
	if bind > 0.0:
		mix(clips.ref_bind, fposmod(t * (1.0 / 0.3 if sheath.armed() else 1.0), clips.ref_bind.len), smoothstep(0.0, 1.0, bind), upper)
	_sway(delta, v)
	fade_in(delta)
	if v < 0.12 and delta > 0.0:
		_stand(delta)
	else:
		_set_off(delta)
	_finish(delta)


## What his own weight does to him on the move: he leans into a start and into a turn, sits back on his heels
## when he stops and comes up from it; hips and shoulders work against each other with every step.
func _sway(delta: float, v: float) -> void:
	var want := Vector3(clampf(push.x * 0.021, -0.20, 0.17), clampf(push.y * 0.016, -0.17, 0.17), clampf(-push.x * 0.007, 0.0, 0.07))
	var parts := maxi(1, ceili(delta / 0.012))
	var h := delta / parts
	for i in parts:
		_weight_v += ((want - _weight) * 130.0 - _weight_v * 14.0) * h
		_weight += _weight_v * h
		_lag_v += ((clampf(-lead * 0.35, -0.3, 0.3) - _lag) * 110.0 - _lag_v * 15.0) * h
		_lag += _lag_v * h
	var stride := bone_at("LeftFoot").origin.z - bone_at("RightFoot").origin.z
	weigh(Vector2(_weight.x + 0.13 * hunch, _weight.y), _lag + stride * 0.20 * smoothstep(0.2, 1.2, v), _weight.z + 0.030 * hunch)


# ---------------------------------------------------------------- hurt
## One moment of a clip that is about all of him: struck, held, falling. hero.gd moves him by its steps.
func act(n: String, time: float, delta: float) -> void:
	t += delta
	speed = 0.0
	_pins.clear()
	_slack.clear()
	_landing = -1.0
	_crouch = -1.0
	_weight = Vector3.ZERO
	_weight_v = Vector3.ZERO
	bind = 0.0
	ready = 1.0 if sheath.armed() else 0.0
	mix(clips[n], time, 1.0, PackedFloat32Array(), true)
	fade_in(delta)
	_finish(delta)


## On the motorcycle: `on` (bike.gd) lays his whole pose; his eyes, his breath, his sword and his fists are his own.
func ride(delta: float, on: Node, k: float) -> void:
	t += delta
	speed = 0.0
	_pins.clear()
	_slack.clear()
	_boots.clear()
	_landing = -1.0
	_crouch = -1.0
	_weight = Vector3.ZERO
	_weight_v = Vector3.ZERO
	on.lay(self, k)
	if on.close < 0.0:
		pistol.twist(delta)
	fade_in(delta)
	_eyes(delta)
	_live(delta)
	sheath.update(delta)
	pistol.arm(delta)
	show_pose()
	_shown_x = model.global_transform
	sheath.place(delta)
	pistol.place(delta)
	if on.close >= 0.0: # (else his fists are the sword's and the pistol's as ever)
		pistol._fist.pose(on.close, 0.0, on.close * 0.9)
		sheath.fist.pose(on.close * (1.0 - on.hand_off * 0.6), 0.0, on.close * 0.9)


# ---------------------------------------------------------------- off the ground
## JUMP is down: his knees bend, or in a run his next step does.
func crouch(secs: float, running: bool) -> void:
	_crouch = 0.0
	_crouch_len = secs
	_crouch_deep = 0.25 if _fade > 0.0 else 0.5 # (straight out of a move there is no time for more)
	_landing = -1.0
	if running:
		_weight_v.z += 1.6


## Which knee is on its way forward: that one leads the jump, the other boot pushes off.
func left_next() -> bool:
	return bone_at("LeftFoot").origin.y >= bone_at("RightFoot").origin.y


func take_off(v: float, left: bool) -> void:
	flying = true
	_crouch = -1.0
	_landing = -1.0
	_air = 0.0
	_lead_left = left
	_run_leap = smoothstep(1.4, 3.0, v)
	_pins.clear()
	_slack.clear()
	ease_from_here(0.19 if _fade > 0.0 else 0.13)


## One moment of a flight.
func fly(delta: float, l: RefCounted, _v: float) -> void:
	t += delta
	_pins.clear()
	_slack.clear()
	ready = 1.0 if sheath.armed() else 0.0
	var to: float = 0.5 * (1.0 - clampf(l.vy / 5.5, 0.0, 1.0))
	if l.vy <= 0.0:
		to = 0.5 + 0.5 * (1.0 - clampf((l.to_land() - 0.03) / 0.27, 0.0, 1.0))
	_air = move_toward(_air, to, delta * 5.0)
	mix(clips.ref_jump, _air, 1.0, PackedFloat32Array(), true)
	mix(clips.ref_leap_left if _lead_left else clips.ref_leap_right, _air, _run_leap, PackedFloat32Array(), true)
	_weight = _weight.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
	_weight_v = Vector3.ZERO
	fade_in(delta)
	_finish(delta)


## Down: at a run the leading boot takes him on in stride, dipping; else his knees fold and he comes up again.
func land(hard: float, v: float, left: bool) -> void:
	flying = false
	_hard = hard
	if v > 1.0:
		_landing = -1.0
		clock = floorf(clock) + (0.90 if left else 0.40)
		_weight_v.z += 2.0 + 3.0 * hard
		_weight_v.x += 1.2 + 2.0 * hard
		ease_from_here(0.16)
	else:
		_landing = 0.0
		ease_from_here(0.14)


## His boots on whatever is under them, a sloping bonnet or a roof's edge, and never in it; his body follows a
## step up or down with his knees.
## Whether what is under a point falls away more steeply there than anything he can stand on.
func _brink(p: Vector3, root: float, g: float) -> bool:
	for d in [Vector2(0.02, 0), Vector2(-0.02, 0), Vector2(0, 0.02), Vector2(0, -0.02)]:
		if absf(leap.top_y(p.x + d.x, p.z + d.y, root + 0.45) - root - g) > 0.02 * leap.STEEP:
			return true
	return false


func _soles(delta: float) -> void:
	if leap == null:
		return
	var x := model.global_transform
	var scl := x.basis.get_scale().y
	var root := x.origin.y
	var up: bool = leap.on_top()
	if not up and not leap.air and leap.off == 0.0 and leap.landed_t > 0.3 and _slopes.is_empty():
		return
	var feet := {}
	var drop := 0.0
	var flat := true
	for s in ["Left", "Right"]:
		var foot := bone_at(s + "Foot")
		var ball := bone_at(s + "ToeBase").origin
		var a := x * foot.origin
		var b := x * ball
		var ga: float = leap.top_y(a.x, a.z, root + 0.45) - root
		var gb: float = leap.top_y(b.x, b.z, root + 0.45) - root
		var real := [ga / scl, gb / scl]
		if not leap.air:
			if gb < -0.30: # past an edge: it stays level
				gb = 0.0 if ga < -0.30 else ga
			if ga < -0.30:
				ga = gb
			if _brink(a, root, ga) or _brink(b, root, gb): # half over it: level, from the higher end
				ga = maxf(ga, gb)
				gb = ga
			var was: Array = _slopes.get(s, [0.0, 0.0])
			var k := 1.0 - exp(-24.0 * delta)
			_slopes[s] = [lerpf(was[0], ga / scl, k), lerpf(was[1], gb / scl, k)]
			flat = flat and absf(_slopes[s][0]) < 0.003 and absf(_slopes[s][1]) < 0.003
			var g: Array = _slopes[s]
			var sole := ball - foot.origin
			var side := Vector3.UP.cross(sole * Vector3(1, 0, 1)).normalized()
			var tilt := Quaternion(side, -atan2(g[1] - g[0], Vector2(sole.x, sole.z).length()))
			foot = Transform3D(Basis(tilt) * foot.basis, foot.origin + Vector3.UP * lerpf(g[0], g[1], 0.35))
			ball = foot.origin + tilt * sole
			drop = minf(drop, minf(g[0], g[1]))
		var low := maxf(real[0] - (foot.origin.y - skel.get_bone_global_rest(joint(s + "Foot")).origin.y), real[1] - (ball.y - skel.get_bone_global_rest(joint(s + "ToeBase")).origin.y))
		if low > 0.0 and low < 0.6:
			foot.origin.y += low
		feet[s] = foot
	if flat and not leap.air:
		_slopes.clear()
	hips.y += maxf(drop, -0.25) + leap.off / scl
	for s in feet:
		ankle_to(s, feet[s].origin, feet[s].basis.get_rotation_quaternion())


## Is this a move of the sword's, on his feet?
static func cuts(n: String) -> bool:
	var m: Dictionary = Swings.ALL.get(n, {"dash": true})
	return not (m.has("dash") or m.has("limb") or m.has("fire") or m.has("grab") or m.has("down"))


func _name(c: Dictionary) -> String:
	return "idle" if c == idle else CLIPS[gaits.find(c)][0]


func _finish(delta: float) -> void:
	_soles(delta)
	pistol.twist(delta)
	_eyes(delta)
	_live(delta)
	sheath.update(delta)
	pistol.arm(delta)
	_choke(delta)
	_no_leap(delta)
	_blow = _cutting
	_cutting = false
	show_pose()
	_shown_x = model.global_transform
	sheath.place(delta)
	pistol.place(delta)


## An arm never leaps either, whatever has just taken it over (sword, gun, sheath, a throat): where a joint is suddenly
## meant to be elsewhere, it goes on from where it is and is over there in a tenth of a second.
const ARM_LEAP := 1.0 # radians between two pictures of 1/60 s more, or less, than it was turning, in a blow; and out of one
const ARM_IN := 0.11
var _blow := false # the last picture was of one
var _cutting := false # in a blow, when arms are fast by themselves
var _arm := {} # joint -> [meant, how it was turning (axis * radians a second), offset's axis, what is left of it, its age,
# whether how it turns is known]


func in_blow() -> bool:
	return _blow and throat == null


func _no_leap(delta: float) -> void:
	if delta <= 0.0 or _shown.size() != q.size():
		return
	for side in ["Left", "Right"]:
		var l := chain(side + "Hand")
		for i in l.slice(l.size() - 3):
			var a: Array = _arm.get_or_add(i, [q[i], Vector3.ZERO, Vector3.UP, null, 0.0, true])
			var turned := _turned(a[0], q[i]) / delta
			var by := (turned - (a[1] as Vector3)).length() * delta
			if a[5] and by > (ARM_LEAP if _cutting else ARM_LEAP * 0.17) * maxf(delta * 60.0, 0.5):
				if by > 0.8: # (somewhere else altogether: how it turns there is not known yet)
					turned = a[1]
					a[5] = false
				var off := _turned(q[i], _shown[i])
				a[3] = null
				if off.length() > 0.02:
					a[2] = off.normalized()
					var going := (_turned(_shown_was[i], _shown[i]) / maxf(_shown_dt, 0.001) if _shown_was.size() == q.size() else Vector3.ZERO)
					a[3] = _die(off.length(), (going - turned).dot(a[2]), ARM_IN)
					a[4] = 0.0
			else:
				a[5] = true
			a[0] = q[i]
			a[1] = turned
			if a[3] != null:
				a[4] += delta
				var left := _left(a[3], a[4])
				if absf(left) < 0.001 and a[4] > 0.02:
					a[3] = null
				else:
					q[i] = (Quaternion(a[2], left) * q[i]).normalized()


## The turn from one pose of a joint to another, as axis * radians.
static func _turned(from: Quaternion, to: Quaternion) -> Vector3:
	var d := (to * from.inverse()).normalized()
	if d.w < 0.0:
		d = -d
	var by := d.get_angle()
	return Vector3.ZERO if by < 0.0005 else d.get_axis().normalized() * by


## His open left hand on a throat: the palm on it, the fingers up round it.
func _choke(delta: float) -> void:
	_on_throat = move_toward(_on_throat, 1.0 if throat != null else 0.0, delta * 8.0)
	if throat != null:
		_throat_was = model.global_transform.affine_inverse() * (throat as Vector3)
	if _on_throat <= 0.0:
		return
	var from := bone_at("LeftArm").origin
	var x := (_throat_was - from).normalized()
	var y := (Vector3.UP * 0.6 + Vector3.BACK * 0.8 + Vector3.RIGHT * 0.2)
	y = (y - x * y.dot(x)).normalized()
	var hand := Transform3D(Basis(x, y, x.cross(y)), _throat_was - x * 0.10 - y * 0.06)
	arm_to("Left", hand, smoothstep(0.0, 1.0, _on_throat), Vector3(0.8, -0.5, 0.0))


var gape := 0.0 # and in his rage: he roars, then breathes through it (hero.gd)
var say := 0.0 # how far his mouth is open: he speaks in a scene (cinema.gd)
var _said := 0.0
var phone := false # his left hand holds something to his ear
var _jaw := -1


## He breathes, faster after a run or a fight, and blinks.
func _live(delta: float) -> void:
	_breath += delta * TAU / lerpf(3.8 if sheath.on_back() and speed < 2.0 else 2.6, 0.95, hunch)
	var s := sin(_breath)
	for j in [["Spine01", -0.011], ["Spine", -0.007], ["neck", 0.014]]:
		var i := joint(j[0])
		var g := bone_at(j[0]).basis.get_rotation_quaternion()
		q[i] = (q[i] * g.inverse() * Quaternion(model_side(), j[1] * s * (1.0 + 1.4 * hunch)) * g).normalized()
	_said = move_toward(_said, maxf(say, gape), delta * 14.0)
	if _jaw < 0:
		_jaw = skel.find_bone("Jaw")
	if _jaw >= 0:
		q[_jaw] = skel.get_bone_rest(_jaw).basis.get_rotation_quaternion() * Quaternion(skel.get_bone_global_rest(_jaw).basis.inverse() * Vector3.RIGHT, _said * 0.17)
	if _lids >= 0:
		_blink -= delta
		if _blink < -0.16:
			_blink = randf_range(1.6, 5.5)
		face.set_blend_shape_value(_lids, clampf(1.0 - absf(_blink + 0.07) / 0.08, 0.0, 1.0))
	if phone:
		# fingers up along it, palm to his cheek (a hand's y is where the fingers go, its z where the palm looks)
		var up := Vector3(-0.12, 0.93, -0.10).normalized()
		var palm := Vector3(-0.98, 0.0, 0.12)
		palm = (palm - up * palm.dot(up)).normalized()
		arm_to("Left", Transform3D(Basis(up.cross(palm), up, palm), ear() + Vector3(0.058, -0.150, 0.012)), 1.0, Vector3(0.6, -0.8, 0.2))


func ear() -> Vector3:
	return bone_at("Head").origin + Vector3(0.088, 0.06, 0.055)


func model_side() -> Vector3:
	return (bone_at("Spine").basis * skel.get_bone_global_rest(joint("Spine")).basis.inverse() * Vector3.RIGHT).normalized()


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
	_slack.clear()
	_landing = -1.0
	_crouch = -1.0
	ready = 1.0 if sheath.armed() else 0.0
	var m: Dictionary = Swings.ALL[n]
	var kx: float = k if m.has("dash") else 1.0
	mix(clips[n], time, 1.0, PackedFloat32Array(), true)
	fade_in(delta)
	_cutting = true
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
		var here := Vector3((p.x - r.x) * kx, 0, (p.y - r.y) * k) # where the clip has the ball of this foot
		var pose := bone_at(s + "ToeBase").origin
		if not _boots.has(s):
			var was: Transform3D = _shown_x if _shown_x.origin.distance_squared_to(x.origin) < 0.25 else x # (he may have turned since)
			var on: Vector3 = was * _ball_shown(s)
			var now := inv * on
			var high := now.y - floor_y # (one still up from a kick does not stand where it is: it comes down under him)
			_boots[s] = {"lock": Vector3(on.x, x.origin.y, on.z) if high < 0.12 else x * here, "down": true, "off": Vector3.ZERO, "t": time, "high": maxf(high, 0.0) if high < 0.12 else 0.0,
				"at": on, "v": Vector3.ZERO, "want": on, "shown_v": Vector3.ZERO, "err": Vector3.ZERO, "err_v": Vector3.ZERO, "err_t": 9.0, "err_len": 0.1}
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
			var u := clampf((time - b.t) / clampf((land - b.t) * 0.85, 0.05, 0.08 if m.has("over") else (0.035 if m.has("dash") else 0.3)), 0.0, 1.0) if land > 0.0 else clampf((time - b.t) / 0.12, 0.0, 1.0)
			if hop:
				u = _swing_t / hop_time(extra)
			u = smoothstep(0.0, 1.0, u)
			places[s] = here + (to_come * u if land > 0.0 or hop else Vector3.ZERO) + (b.off as Vector3) * (1.0 - u)
			if hop:
				y = floor_y + sin(PI * _swing_t / hop_time(extra)) * (0.05 + 0.07 * absf(extra))
			b.high = y - floor_y
		places[s].y = y
		places[s] = inv * _boot_goes(b, x * (places[s] as Vector3), delta)
	balls_to(places)
	_finish(delta)


## A boot never leaps: where the place it is meant to be is suddenly another one (the next blow plants it, or has it
## elsewhere), it swings over there in a tenth of a second from where it is, and as fast as it was going.
const LEAPS := 0.11 # metres between two pictures of 1/60 s more than it was going

func _boot_goes(b: Dictionary, want: Vector3, delta: float) -> Vector3:
	if delta <= 0.0:
		return b.at
	var v: Vector3 = (want - b.want) / delta
	b.want = want
	b.err_t += delta
	if (v - (b.v as Vector3)).length() * delta > LEAPS * maxf(delta * 60.0, 0.5):
		b.err = (b.at as Vector3) + (b.shown_v as Vector3) * delta - want
		b.err_v = (b.shown_v as Vector3) - v
		b.err_t = 0.0
		b.err_len = clampf(0.05 + 0.09 * (b.err as Vector3).length() + 0.08 * (b.err_v as Vector3).length() / 60.0, 0.06, 0.14)
	b.v = v
	var f := clampf(b.err_t / b.err_len, 0.0, 1.0)
	var at: Vector3 = want + (b.err as Vector3) * (1.0 + f * f * (2.0 * f - 3.0)) + (b.err_v as Vector3) * (b.err_len * f * (1.0 - f) * (1.0 - f))
	at.y = maxf(at.y, minf(want.y, (b.at as Vector3).y)) # (and never through the street)
	b.shown_v = (at - (b.at as Vector3)) / delta
	b.at = at
	return at


var _shown_x := Transform3D() # where his body was in the last picture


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
	_sunk = 0.0
	_sunk_v = 0.0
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
	elif absf(lead) > 0.05:
		want.x = clampf(lead * 0.8, -0.8, 0.8)
	_look = _look.lerp(want, 1.0 - exp(-(7.0 if watch != null else 11.0) * delta))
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


## Off he goes: the boots leave the spots they stood on over a moment, not in one frame.
func _set_off(delta: float) -> void:
	var x := model.global_transform
	for s in _pins:
		_slack[s] = (_pins[s] - x * bone_at(s + "ToeBase").origin) * Vector3(1, 0, 1)
	_pins.clear()
	for s in _slack.keys():
		_slack[s] *= exp(-13.0 * delta)
		if _slack[s].length() < 0.004:
			_slack.erase(s)
			continue
		var p: Vector3 = bone_at(s + "Foot").origin + x.affine_inverse().basis * _slack[s]
		leg_to(s, Vector2(p.x, p.z), 1.0)


## Standing: the boots stay where they are; when the body has moved on, one at a time steps after it.
func _stand(delta: float) -> void:
	var x := model.global_transform
	var inv := x.affine_inverse()
	for s in ["Left", "Right"]:
		var ball := bone_at(s + "ToeBase").origin # (he turns on the ball of the foot)
		var want := x * ball
		if not _pins.has(s):
			_pins[s] = x * _ball_shown(s)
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
		var ankle := bone_at(s + "Foot").origin + p - ball
		leg_to(s, Vector2(ankle.x, ankle.z), 1.0, lift)
