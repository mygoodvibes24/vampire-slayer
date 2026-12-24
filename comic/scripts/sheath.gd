extends RefCounted
## The sword's life on his back: the scabbard, the draw that runs into the first swing, and the
## unhurried put-away over the right shoulder. It moves only the right arm, on top of whatever the rest
## of him is doing, so he can walk, run or swing through all of it.
##
## The sword is always in one of two places: on the scabbard's line (`out` metres pulled) or in his
## fist. It changes from one to the other only while the hand is on the hilt, so nothing jumps.

const Characters = preload("res://scripts/characters.gd")
const Hands = preload("res://scripts/hands.gd")

signal drew
signal sheathed

enum { BACK, REACH, PULL, HAND, STOW, LET_GO }

const REACH_T := 0.10 # seconds: hand to hilt
const PULL_T := 0.09
const INTO := 0.12 # out of the pull and into the swing
const OUT := 0.36 # metres pulled along the scabbard before the blade swings free of its slot
const OVER_T := 0.72 # sheathing: over the shoulder until the blade lies along the scabbard
const SLIDE_T := 0.36
const REST_T := 0.10 # the hand stays on the hilt a moment
const LET_GO_T := 0.42
## the way over the shoulder, standing at rest: [grip, blade's direction, elbow's direction, share of the time]
const WAY := [
	[Vector3(-0.38, 1.24, 0.30), Vector3(-0.12, 0.9, 0.42), Vector3(-0.75, -0.65, -0.1), 0.0],
	[Vector3(-0.40, 1.72, 0.16), Vector3(0.05, 0.75, -0.65), Vector3(-0.85, 0.1, 0.35), 0.5],
]
const ELBOW := Vector3(-0.72, 0.55, 0.45) # with the hand on the hilt

var anim: RefCounted # hero_anim.gd
var mode := BACK
var w := 0.0 # how much of the arm is ours
var out := 0.0
var clock := 0.0
var off := 0.0 # how far the hand is from the hilt it should hold, metres (the checks read this)
var sword: Node3D
var fist := Hands.new() # the hand that draws
var close := 0.0 # 0 open .. 1 round the grip
var scabbard: Node3D
var grip: Transform3D # in the hand bone's space
var mount: Transform3D # the sheathed sword, in the spine bone's space
var bone := ""
var ride := 0.0 # what `worn` goes to
var worn := 0.0 # 0 on foot .. 1 riding: the strap let down and out, so that the hilt stands clear of his face from in front
var _rest_inv: Transform3D
var _aside := Vector3.ZERO # how the scabbard is pushed off his legs: axis times angle, in the spine bone's space
var _way: Array = []


func setup(model: Node3D, a: RefCounted) -> void:
	anim = a
	var body: Dictionary = Characters.ALL.hero
	grip = body.grip
	bone = body.mount_bone
	var g := model.get_node("Skeleton3D/Gear")
	sword = g.get_node("Sword")
	scabbard = g.get_node("Scabbard")
	var sk: Skeleton3D = anim.skel
	fist.setup(sk, "Right")
	fist.pose(0.0)
	_rest_inv = sk.get_bone_global_rest(anim.joint(bone)).affine_inverse()
	mount = _rest_inv * (body.mount as Transform3D)
	# the turns between the marks are the shortest ones, worked back from the scabbard
	var end := mount.translated_local(Vector3(0, 0, -OUT))
	_way = [[end.origin, end.basis.get_rotation_quaternion(), ELBOW, 1.0]]
	for i in range(WAY.size() - 1, -1, -1):
		var next: Quaternion = _way[0][1]
		var to: Vector3 = (_rest_inv.basis * WAY[i][1]).normalized()
		_way.push_front([_rest_inv * WAY[i][0], Quaternion((next * Vector3.BACK).normalized(), to) * next, WAY[i][2], WAY[i][3]])


## Is the sword (all but) in his hand: he carries it rather than wearing it.
func armed() -> bool:
	return mode == PULL or mode == HAND or mode == STOW


func on_back() -> bool:
	return mode == BACK or mode == LET_GO


## Seconds before the blade is free to strike.
func lead() -> float:
	match mode:
		BACK:
			return REACH_T + PULL_T + INTO * 0.6
		REACH:
			return (1.0 - w) * REACH_T + PULL_T + INTO * 0.6
		LET_GO:
			return (1.0 - w) * REACH_T + PULL_T + INTO * 0.6
		PULL:
			return (1.0 - out / OUT) * PULL_T + INTO * 0.6
		STOW:
			return INTO * 0.6 + (0.0 if clock < OVER_T else (1.0 - out / OUT) * PULL_T)
	return w * INTO * 0.6


## Sword in hand as fast as it goes, from wherever it is now.
func draw() -> void:
	match mode:
		BACK, LET_GO:
			mode = REACH
		STOW:
			if clock < OVER_T:
				mode = HAND
			else:
				mode = PULL
				drew.emit()


func stow() -> void:
	if mode == HAND:
		mode = STOW
		clock = 0.0
		w = 0.0


func reset() -> void:
	mode = BACK
	w = 0.0
	out = 0.0
	close = 0.0
	worn = ride


## Moves on by delta and lays the right arm over the pose being built.
func update(delta: float) -> void:
	clock += delta
	match mode:
		REACH:
			w = minf(w + delta / REACH_T, 1.0)
			if w >= 1.0:
				mode = PULL
				drew.emit()
		PULL:
			out = minf(out + delta * OUT / PULL_T, OUT)
			if out >= OUT:
				mode = HAND
		HAND:
			w = maxf(w - delta / INTO, 0.0)
			out = OUT
		STOW:
			w = minf(clock / 0.30, 1.0)
			if clock >= OVER_T:
				if clock - delta < OVER_T:
					sheathed.emit()
				w = 1.0
				out = OUT * (1.0 - smoothstep(0.0, 1.0, (clock - OVER_T) / SLIDE_T))
			if clock >= OVER_T + SLIDE_T + REST_T:
				mode = LET_GO
				out = 0.0
		LET_GO:
			w = maxf(w - delta / LET_GO_T, 0.0)
			if w <= 0.0:
				mode = BACK
		BACK:
			w = 0.0
	# the fingers close as the hand comes to the hilt and let go of it at the end
	var shut := mode == HAND or mode == PULL or mode == STOW or (mode == REACH and w > 0.6)
	close = move_toward(close, 1.0 if shut else 0.0, delta * (18.0 if shut else 5.0))
	off = 0.0
	if w > 0.0:
		var x: Transform3D = anim.bone_at(bone)
		var to: Transform3D = x * _hung().translated_local(Vector3(0, 0, -out))
		var elbow := ELBOW
		if mode == STOW and clock < OVER_T:
			var at := _along(smoothstep(0.0, 1.0, clock / OVER_T))
			to = x * (at[0] as Transform3D)
			elbow = at[1]
		var share := smoothstep(0.0, 1.0, w)
		var hand := to * grip.affine_inverse()
		anim.arm_to("Right", hand, share, x.basis * _rest_inv.basis * elbow, 0.30 * share)
		if share > 0.999:
			off = anim.bone_at("RightHand").origin.distance_to(hand.origin)
			if mode == PULL and off > 0.012: # as far as his arm goes in this pose: it is out
				mode = HAND
			if mode == HAND: # (it goes with his hand now)
				off = 0.0


func _along(f: float) -> Array:
	var i := 0
	while i < _way.size() - 2 and f > _way[i + 1][3]:
		i += 1
	var a: Array = _way[i]
	var b: Array = _way[i + 1]
	var k: float = (f - a[3]) / (b[3] - a[3])
	var p0: Vector3 = _way[maxi(i - 1, 0)][0]
	var p3: Vector3 = _way[mini(i + 2, _way.size() - 1)][0]
	return [Transform3D(Basis((a[1] as Quaternion).slerp(b[1], k)), (a[0] as Vector3).cubic_interpolate(b[0], p0, p3, k)), (a[2] as Vector3).slerp(b[2], k)]


## A raised or trailing thigh pushes the end of the scabbard away; it turns about the strap. Not while his hand
## is at the hilt.
func _clear(x: Transform3D, delta: float) -> Transform3D:
	var want := Vector3.ZERO
	if mode == HAND or mode == BACK or mode == LET_GO:
		var pivot := x * Vector3(0, 0, 0.12)
		var y := x
		for k in 2:
			for s in ["Left", "Right"]:
				var p := Geometry3D.get_closest_points_between_segments(y * Vector3(0, 0, 0.45), y * Vector3(0, 0, 0.9), anim.bone_at(s + "UpLeg").origin, anim.bone_at(s + "Leg").origin)
				var off_ := p[0] - p[1]
				var gap := off_.length() - 0.112
				if gap < 0.0 and off_.length() > 0.001:
					var out_: Vector3 = (off_.normalized() + x.basis.x * -0.4).normalized() # (rather off his back than round it)
					var arm := p[0] - pivot
					var turn := arm.cross(out_).normalized() * minf(-gap / arm.length(), 0.6)
					want += turn
					y = Transform3D(Basis(Quaternion(turn.normalized(), turn.length())) * y.basis, pivot + Quaternion(turn.normalized(), turn.length()) * (y.origin - pivot))
	var spin: Basis = anim.bone_at(bone).basis.orthonormalized()
	_aside = _aside.lerp(spin.inverse() * want, 1.0 - exp(-28.0 * delta))
	if _aside.length() < 0.002:
		return x
	var a := spin * _aside
	var r := Quaternion(a.normalized(), a.length())
	var at := x * Vector3(0, 0, 0.12)
	return Transform3D(Basis(r) * x.basis, at + r * (x.origin - at))


## Where the sheathed sword is, in the spine bone's space.
func _hung() -> Transform3D:
	var k := smoothstep(0.0, 1.0, worn)
	return mount if k <= 0.0 else mount * Transform3D(Basis(Vector3.RIGHT, -0.35 * k), Vector3(0, 0, 0.45)) * Transform3D(Basis(), Vector3(0, -0.04 * k, 0.16 * k - 0.45))


## Puts sword, scabbard and fingers where the finished pose has them.
func place(delta: float) -> void:
	var hand: Transform3D = anim.bone_at("RightHand")
	worn = move_toward(worn, ride, delta * 1.6)
	var x := _clear(anim.bone_at(bone) * _hung(), delta)
	scabbard.transform = x
	var held := mode == HAND or (mode == STOW and clock < OVER_T)
	sword.transform = hand * grip if held else x.translated_local(Vector3(0, 0, -out))
	fist.pose(smoothstep(0.0, 1.0, close))
