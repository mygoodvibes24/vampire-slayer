extends Node3D
## The doorman of The Lantern: his body and how he moves (his fight: door_keeper.gd). He stands guard and
## watches the hero, walks to a place, and reaches out with one huge hand. No boot of his ever slides: one that stands
## stays where it is till the clip lifts it, and one that is left standing wrong is put right with a step.

const Characters = preload("res://scripts/characters.gd")
const BodyAnim = preload("res://scripts/body_anim.gd")
const Tails = preload("res://scripts/tails.gd")
const Street = preload("res://scripts/street.gd")

signal stepped(at: Vector3) # a boot of his comes down
signal reached

enum { GUARD, WALK, REACH }

const NAMES := ["ref_doorman_guard", "ref_doorman_walk", "ref_doorman_reach"]
const WATCH := 14.0 # metres: he looks at who is this near
const TURN := 1.15 # radians a second, walking
const LOOK := Vector2(0.95, 0.40) # how far his head goes round, and down
const OFF := 0.07 # metres a boot may stand from where it belongs before he puts it right
const STEP := 0.50 # seconds of such a step
const FAR_OFF := 0.17 # so far and his leg is too short for it: in the middle of a blow as well, and quickly
const HASTY := 0.24
const FINGERS := ["Index", "Middle", "Ring", "Pinky", "Thumb"]
## how his fingers are bent, degrees at each joint, and spread: hanging, and out to take hold
const HANG := [[0, 5, -10, 2], [3, 7, -10, 0], [6, 9, -9, -1], [8, 11, -8, -3], [2, 4, 0, 0]]
const CLAW := [[-18, 34, 54, 9], [-12, 38, 58, 2], [-8, 40, 58, -5], [-6, 38, 56, -13], [-14, 16, 40, 0]]
const GRIP := [30, 16, 4] # and how much further they bend while they close on nothing

var names: Array = NAMES.duplicate() # his clips, by state (door_keeper.gd has more)
var hero: Node3D
var model: Node3D
var mesh: MeshInstance3D
var mat: ShaderMaterial
var anim := BodyAnim.new()
var tails := Tails.new()
var state := GUARD
var yaw := 0.0
var speed := 0.0 # metres a second he really goes
var open := 0.0 # his claws: 0 hanging .. 1 out to take hold
var grip := 0.0 # and how far the hand that reaches has closed
var _t := 0.0
var _to = null # where he walks
var _clips := []
var _root := Vector2.ZERO
var _boot := {} # side -> {at: Vector3 where it stands or is, on, from: where it was lifted, k: how far that step is}
var _look := Vector2.ZERO
var _bones := [] # [bone, rest turn, axis to bend, axis to spread, hanging, clawed, left]
var _went := Vector3.ZERO
var _toe := {} # side -> the tip of his sole, from its bone


func setup(at: Vector3, facing: float) -> void:
	model = Characters.make("doorman")
	add_child(model)
	mesh = model.get_node("Skeleton3D/Mesh")
	mat = Characters.vamp("doorman", {})[0]
	mesh.material_override = mat
	mesh.extra_cull_margin = 1.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anim.setup_clips(model, names)
	for n in names:
		_clips.append(anim.steps(anim.clips[n]))
	tails.exact = true # (his legs are thick and his coat is heavy: it goes wherever they go)
	tails.wrap = 1.3
	tails.setup(anim, mesh)
	for s in ["Left", "Right"]:
		var g: Transform3D = anim.skel.get_bone_global_rest(anim.joint(s + "ToeBase"))
		_toe[s] = g.affine_inverse() * Vector3(g.origin.x + (0.03 if s == "Left" else -0.03), 0.018, g.origin.z + 0.14)
	_fingers()
	place(at, facing)


func place(at: Vector3, facing: float) -> void:
	global_position = Vector3(at.x, Street.ground_y(at.x, at.z), at.z)
	yaw = facing
	model.rotation.y = yaw
	state = GUARD
	_t = 0.0
	_to = null
	_root = BodyAnim.at(_clips[GUARD].root, 0.0)
	_boot.clear()
	for s in ["Left", "Right"]:
		_boot[s] = {"at": _wants(s), "on": true, "from": Vector3.ZERO, "k": 0.0, "mends": false, "falls": false, "real": Vector3.ZERO}
	_pose(0.0)


## Back to his post, wherever he is.
func guard() -> void:
	if state != GUARD:
		_to = null
		_begin(GUARD, 0.0, 0.7)


## Walks there, and stands.
func walk_to(at: Vector3) -> void:
	_to = at
	if state != WALK:
		# (his right boot leaves the ground first, the left one stands about where it does at that moment)
		_begin(WALK, 0.66 * float(anim.clips[names[WALK]].len) - 0.5 * float(anim.clips[names[WALK]].len) + 0.02, 0.55)


## One long step, and his left hand comes out.
func reach() -> void:
	if state != REACH:
		_to = null
		_begin(REACH, 0.0, 0.35)


## The hand that reaches, for whoever wants to be out of it.
func hand_at() -> Vector3:
	return model.global_transform * anim.bone_at("LeftHand").origin


func _begin(what: int, at: float, ease_in: float) -> void:
	state = what
	_t = at
	_root = BodyAnim.at(_clips[what].root, at)
	anim.ease_from_here(ease_in)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if delta <= 0.0 or model == null:
		return
	var was := global_position
	var n: float = anim.clips[names[state]].len
	if state == WALK and _to != null:
		var way: Vector3 = ((_to as Vector3) - global_position) * Vector3(1, 0, 1)
		if way.length() < 0.5:
			guard()
		else:
			yaw += clampf(wrapf(atan2(way.x, way.z) - yaw, -PI, PI) * 2.5, -TURN, TURN) * delta
	n = anim.clips[names[state]].len
	_t += delta
	var c: Dictionary = _clips[state]
	var go := Vector2.ZERO
	if _t >= n:
		if state == REACH:
			reached.emit()
			_begin(GUARD, 0.0, 0.5)
			c = _clips[GUARD]
			n = anim.clips[names[GUARD]].len
		else:
			go = BodyAnim.at(c.root, n) - _root
			_t -= n
			_root = BodyAnim.at(c.root, 0.0)
	var now := BodyAnim.at(c.root, _t)
	go += now - _root
	_root = now
	var m := Vector3(go.x, 0, go.y).rotated(Vector3.UP, yaw)
	global_position += m
	if state == GUARD: # he comes to stand over his own boots
		var mid: Vector3 = ((_boot.Left.at + _boot.Right.at) - (_wants("Left") + _wants("Right"))) * 0.5 * Vector3(1, 0, 1)
		global_position += mid * (1.0 - exp(-2.5 * delta))
	global_position.y = lerpf(global_position.y, Street.ground_y(global_position.x, global_position.z), 1.0 - exp(-14.0 * delta))
	model.rotation.y = yaw
	speed = ((global_position - was) * Vector3(1, 0, 1)).length() / delta
	_went = _went.lerp((global_position - was) / delta, 0.25)
	_pose(delta)


## Where the clip has the ball of that boot, in the world.
func _wants(s: String) -> Vector3:
	var c: Dictionary = _clips[state]
	var b := BodyAnim.at(c[s.to_lower()], _t) - BodyAnim.at(c.root, _t)
	return global_position + Vector3(b.x, 0, b.y).rotated(Vector3.UP, yaw)


func _stands(s: String) -> bool:
	for r in _clips[state][s.to_lower() + "_on"]:
		if _t >= r.x and _t <= r.y:
			return true
	return false


## The rest of its way, in shares, a lifted boot has behind it (1: it comes down).
func _share(s: String) -> float:
	var from := -9.0
	var to := 9.0
	for r in _clips[state][s.to_lower() + "_on"]:
		if r.y < _t:
			from = maxf(from, r.y)
		if r.x > _t:
			to = minf(to, r.x)
	return clampf((_t - from) / maxf(to - from, 0.01), 0.0, 1.0)


func _boots(delta: float) -> void:
	for s in _boot:
		var b: Dictionary = _boot[s]
		var other: Dictionary = _boot["Right" if s == "Left" else "Left"]
		var want := _wants(s)
		var stands := _stands(s)
		if b.mends: # a step of his own, to where it belongs
			b.k += delta / (STEP if state == GUARD else HASTY)
			if b.k >= 1.0 or not stands:
				b.mends = false
				b.falls = false
				b.on = stands
				b.from = b.at - want
				if stands:
					b.at = Vector3(want.x, 0, want.z)
					stepped.emit(want)
				continue
			b.at = (b.from as Vector3).lerp(want, smoothstep(0.0, 1.0, b.k))
			continue
		if stands:
			if not b.on and _t < 0.1: # (where it really was a picture ago)
				b.at = Vector3(b.real.x, 0, b.real.z)
			if not b.on and ((b.at - want) * Vector3(1, 0, 1)).length() > 0.03: # (caught in the middle of a step: it comes down, it does not jump there)
				b.mends = true
				b.falls = true
				b.k = 0.5
				b.from = (b.at as Vector3) * 2.0 - want
			elif not b.on:
				b.on = true
				b.at = want
				stepped.emit(want)
			elif not other.mends and ((b.at - want) * Vector3(1, 0, 1)).length() > (OFF if state == GUARD else FAR_OFF) or state == GUARD and ((b.at - want) * Vector3(1, 0, 1)).length() > FAR_OFF:
				b.mends = true
				b.from = b.at
				b.k = 0.0
		else:
			if b.on:
				b.on = false
				b.from = b.at - want
			b.at = want + (b.from as Vector3) * (1.0 - smoothstep(0.0, 0.85, _share(s)))


func _pose(delta: float) -> void:
	var c: Dictionary = anim.clips[names[state]]
	anim.mix(c, _t, 1.0, PackedFloat32Array(), true)
	_eyes(delta)
	anim.fade_in(delta)
	if delta > 0.0:
		_boots(delta)
	var x := model.global_transform.affine_inverse()
	var places := {}
	for s in _boot:
		var b: Dictionary = _boot[s]
		var ball := anim.bone_at(s + "ToeBase").origin
		if b.on: # (one that stands is on the ground, also while he goes over from one move to another)
			ball.y = anim.skel.get_bone_global_rest(anim.joint(s + "ToeBase")).origin.y
		var p: Vector3 = x * (b.at as Vector3)
		var low := Street.ground_y(b.at.x, b.at.z) - global_position.y
		if not b.on: # (its toe hangs as it swings: over the ground, never through it)
			low += maxf(0.012 - ball.y - (anim.bone_at(s + "ToeBase").basis * (_toe[s] as Vector3)).y, 0.0)
		places[s] = Vector3(p.x, ball.y + low + (0.085 * sin(PI * b.k) if b.mends and not b.falls else 0.0), p.z)
	anim.balls_to(places)
	for s in _boot:
		_boot[s].real = model.global_transform * anim.bone_at(s + "ToeBase").origin
		var b: Dictionary = _boot[s]
		if b.on and not b.mends and delta > 0.0 and ((b.at - b.real) * Vector3(1, 0, 1)).length() > 0.02: # (his leg was too short, it is off the ground: the rest is a step)
			b.mends = true
			b.falls = true
			b.k = 0.5
			b.from = Vector3(b.real.x, 0, b.real.z) * 2.0 - b.at
	anim.show_pose()
	var want := _claw()
	open = want.x if delta <= 0.0 else move_toward(open, want.x, delta * 5.0)
	grip = open * want.y
	for b in _bones:
		var a: Array = b[4]
		var k: float = open if b[6] else open * 0.8
		model.get_node("Skeleton3D").set_bone_pose_rotation(b[0], (b[1] * Quaternion(b[3], deg_to_rad(lerpf(a[1], b[5][1], k))) * Quaternion(b[2], deg_to_rad(lerpf(a[0], b[5][0], k) + (b[7] * grip if b[6] else 0.0)))).normalized())
	tails.update(delta, _went.rotated(Vector3.UP, -yaw))


## His fingers now: how far they are out like claws, and how far they close.
func _claw() -> Vector2:
	if state != REACH:
		return Vector2.ZERO
	return Vector2(smoothstep(0.55, 1.15, _t) * (1.0 - smoothstep(2.75, 3.5, _t)), smoothstep(1.45, 2.85, _t))


## His head goes round to the hero, slowly, the neck with it; and stays looking when the rest of him turns.
func _eyes(delta: float) -> void:
	var want := Vector2.ZERO
	if hero != null and hero.global_position.distance_to(global_position) < WATCH:
		var to: Vector3 = hero.global_position + Vector3.UP * 1.62 - global_position - Vector3.UP * 2.1
		var round_ := wrapf(atan2(to.x, to.z) - yaw, -PI, PI)
		if absf(round_) < 2.0:
			want = Vector2(clampf(round_, -LOOK.x, LOOK.x), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -LOOK.y, 0.2))
	_look = want if delta <= 0.0 else _look.lerp(want, 1.0 - exp(-2.6 * delta))
	var face := anim.bone_at("Head").basis.get_rotation_quaternion() * anim.skel.get_bone_global_rest(anim.joint("Head")).basis.get_rotation_quaternion().inverse()
	var is_ := face * Vector3.BACK
	var off := Vector2(wrapf(_look.x - atan2(is_.x, is_.z), -PI, PI), _look.y - asin(clampf(is_.y, -1.0, 1.0))) * (1.0 if want != Vector2.ZERO else minf(_look.length() * 4.0, 1.0))
	for b in [["Spine", 0.10], ["neck", 0.35], ["Head", 0.55]]:
		anim.over(b[0], Quaternion(Vector3.UP, off.x * b[1]) * Quaternion(Vector3.UP.cross(Vector3(sin(_look.x), 0, cos(_look.x))), -off.y * b[1] * (0.0 if b[0] == "Spine" else 1.0)))


func _fingers() -> void:
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	for s in ["Left", "Right"]:
		var at := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(s + "Hand" + n)).origin
		var side := 1.0 if s == "Left" else -1.0
		var across: Vector3 = ((at.call("Index1") - at.call("Pinky1")) * -side).normalized() # bends towards the palm about this
		var palm: Vector3 = across.cross((at.call("Middle1") - at.call("")).normalized()).normalized()
		var tip := sk.get_bone_global_rest(sk.find_bone(s + "HandThumb3")).basis.y
		var hinge: Vector3 = ((at.call("Thumb3") - at.call("Thumb2")) as Vector3).cross(tip).normalized()
		for f in FINGERS.size():
			for j in 3:
				var b := sk.find_bone(s + "Hand" + FINGERS[f] + str(j + 1))
				var g := sk.get_bone_global_rest(b).basis.get_rotation_quaternion().inverse()
				_bones.append([b, sk.get_bone_rest(b).basis.get_rotation_quaternion(), g * (hinge if f == 4 else across), g * palm * side,
					[HANG[f][j], HANG[f][3] if j == 0 else 0], [CLAW[f][j], CLAW[f][3] if j == 0 else 0], s == "Left", GRIP[j]])
