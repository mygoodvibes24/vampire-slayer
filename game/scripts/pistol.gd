extends RefCounted
## The pistol: ten silver rounds, carried in the left hand, worn muzzle down on the outside of the left thigh.
## Like the sword (sheath.gd) it is laid over whatever the rest of him does: it moves the left arm, and turns the
## chest so that the arm can get there. hero.gd says when it is out, what it points at and when it goes off.
##
## `point` (a place in the world) is what the barrel is laid on; `up` is how far the arm has come up to it.
## The gun is always in the holster or in his fist and changes from one to the other only while the hand is at
## the holster. The reload is done with the hand that holds it, since the other has the sword: the empty
## magazine drops, the gun goes down on a full one in the pouch at his belt.

const Characters = preload("res://scripts/characters.gd")
const Hands = preload("res://scripts/hands.gd")

signal drew
signal holstered
signal dropped(at: Transform3D) # the empty magazine
signal loaded # the full one is in
signal racked # and the slide goes home

enum { HOLSTER, REACH, PULL, HAND, STOW, LET_GO }

const ROUNDS := 10
const REACH_T := 0.09
const PULL_T := 0.06
const RAISE_T := 0.10 # seconds from anywhere to pointing
const STOW_T := 0.34
const LET_GO_T := 0.35
const OUT := 0.15 # metres up out of the holster before it swings free
const MUZZLE := Vector3(0, 0.0665, 0.168)
const PORT := Vector3(-0.016, 0.072, 0.036)
const EMPTY_AT := 0.20 # seconds into the reload
const LOAD_AT := 0.62
const RACK_AT := 0.92
const RELOAD_T := 1.12
const BLADED := 0.52 # radians: his left shoulder leads when he shoots
const PALETTE := [Color(0.055, 0.058, 0.064), Color(0.26, 0.27, 0.29), Color(0.022, 0.021, 0.021), Color(0.72, 0.74, 0.78), Color(0.075, 0.045, 0.028), Color(0.15, 0.095, 0.055), Color(0.62, 0.42, 0.16), Color(0.004, 0.004, 0.004)]
const STUFF := [Color(1, 0.42, 0.75), Color(1, 0.35, 0.9), Color(1, 0.85, 0), Color(1, 0.15, 1), Color(1, 0.62, 0), Color(1, 0.5, 0), Color(1, 0.3, 0.9), Color(1, 1, 0)]
## the reload, in his hips' own turn: [seconds, the grip, where the barrel points, the gun's top]
const WAY := [
	[0.12, Vector3(0.24, 1.24, 0.36), Vector3(-0.25, 0.55, 1.0), Vector3(0.75, 0.8, 0)],
	[0.24, Vector3(0.24, 1.25, 0.35), Vector3(-0.30, 0.50, 1.0), Vector3(0.95, 0.5, 0)],
	[0.50, Vector3(0.155, 1.185, 0.20), Vector3(0.10, 0.10, 1.0), Vector3(0.05, 1, 0)],
	[0.62, Vector3(0.150, 1.095, 0.175), Vector3(0.10, 0.02, 1.0), Vector3(0.05, 1, 0)],
	[0.70, Vector3(0.150, 1.095, 0.175), Vector3(0.10, 0.02, 1.0), Vector3(0.05, 1, 0)],
	[0.88, Vector3(0.22, 1.23, 0.34), Vector3(-0.20, 0.35, 1.0), Vector3(0.3, 1, 0)],
	[1.12, Vector3(0.23, 1.20, 0.34), Vector3(-0.15, 0.10, 1.0), Vector3(0.15, 1, 0)],
]

var anim: RefCounted # hero_anim.gd
var mode := HOLSTER
var rounds := ROUNDS
var point = null # a place in the world, or null
var style := "hip" # how the arm is held to it: "hip", "eye" (sights up before his eyes) or "close" (against a chest)
var want_up := false
var up := 0.0
var w := 0.0 # how much of the arm is ours for draw, reload and putting away
var clock := 0.0
var reload := -1.0 # seconds into it, -1: not
var gun: Node3D
var slide: Node3D
var mag: MeshInstance3D
var case_mesh: Mesh
var mag_mesh: Mesh
var mat: ShaderMaterial
var grip: Transform3D # in the left hand bone's space
var off := 0.0 # how far his hand is from the grip while it goes from one to the other (the checks read it)
var strain := 0.0 # radians the barrel is off the line to `point` (the checks)
var _holster: Transform3D # the gun in it, in the thigh bone's space
var _hold: Transform3D # the same, skeleton space at rest
var _fist := Hands.new()
var _close := 0.0
var _kick := 0.0 # recoil: radians the muzzle is thrown up, a spring
var _kick_v := 0.0
var _slide := 0.0 # 0 shut .. 1 back
var _pos := Vector3.ZERO # where the grip is held, eased
var _dir := Vector3.ZERO
var _fresh := true
var _lay_was: Transform3D


func setup(model: Node3D, a: RefCounted, spill: Texture2D) -> void:
	anim = a
	var sk: Skeleton3D = anim.skel
	var from: Node = load("res://assets/characters/dominic/pistol.glb").instantiate()
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/character.gdshader")
	mat.set_shader_parameter("spill_map", spill)
	mat.set_shader_parameter("albedo_tex", _spots(PALETTE))
	mat.set_shader_parameter("orm_tex", _spots(STUFF))
	mat.set_shader_parameter("normal_tex", _spots([Color(0.5, 0.5, 1)]))
	for k in [["metal", -1.0], ["gloss", 0.45], ["rim", 0.5], ["lift", 1.0]]:
		mat.set_shader_parameter(k[0], k[1])
	var part := func(n: String) -> MeshInstance3D:
		var p: MeshInstance3D = from.find_child(n, true, false)
		p.owner = null
		p.get_parent().remove_child(p)
		p.set_surface_override_material(0, mat)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return p
	gun = part.call("Pistol")
	slide = part.call("Slide")
	gun.add_child(slide)
	slide.transform = Transform3D()
	mag = part.call("Magazine")
	mag_mesh = mag.mesh
	var c: MeshInstance3D = part.call("Case")
	case_mesh = c.mesh
	sk.get_node("Gear").add_child(gun)
	mag.free()
	c.free()
	for n in [["Holster", "LeftUpLeg", Vector3.ZERO], ["Pouch", "Hips", Vector3(0.135, 1.035, 0.150)]]:
		var on := BoneAttachment3D.new()
		on.name = n[0] + "On"
		on.bone_name = anim.names.get(n[1], n[1])
		sk.add_child(on)
		var p: MeshInstance3D = part.call(n[0])
		on.add_child(p)
		p.transform = sk.get_bone_global_rest(anim.joint(n[1])).affine_inverse() * Transform3D(Basis(Vector3.UP, 0.35 if n[0] == "Pouch" else 0.0), n[2])
	from.free()
	# holstered: barrel straight down, the gun's top ahead (tools/characters/pistol.py has the same place)
	_hold = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0.236, 0.925, 0.020))
	_holster = sk.get_bone_global_rest(anim.joint("LeftUpLeg")).affine_inverse() * _hold
	# in the fist: the barrel along the hand, the gun's top to the thumb's side
	grip = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)) * Basis(Vector3.RIGHT, 0.10), Vector3(0.027, 0.086, -0.004))
	_fist.setup(sk, "Left")
	_fist.pose(0.0)
	place(0.0)


static func _spots(l: Array) -> ImageTexture:
	var im := Image.create(maxi(l.size(), 1), 1, false, Image.FORMAT_RGB8)
	for i in l.size():
		im.set_pixel(i, 0, l[i])
	return ImageTexture.create_from_image(im)


## Out of the holster: he has it, or all but.
func out() -> bool:
	return mode == PULL or mode == HAND or mode == STOW


func in_hand() -> bool:
	return mode == HAND or (mode == STOW and clock < STOW_T * 0.8)


func ready() -> bool:
	return mode == HAND and up > 0.97


## Seconds before it can go off.
func lead() -> float:
	match mode:
		HOLSTER, LET_GO, REACH:
			return (1.0 - w) * REACH_T + PULL_T + RAISE_T
		PULL:
			return PULL_T + RAISE_T
	return (1.0 - up) * RAISE_T


func draw() -> void:
	match mode:
		HOLSTER, LET_GO:
			mode = REACH
			clock = 0.0
		STOW:
			mode = HAND


func stow() -> void:
	if mode == HAND:
		mode = STOW
		clock = 0.0


func reset() -> void:
	mode = HOLSTER
	w = 0.0
	up = 0.0
	rounds = ROUNDS
	reload = -1.0
	point = null
	want_up = false
	_kick = 0.0
	_kick_v = 0.0
	_slide = 0.0
	_close = 0.0


func begin_reload() -> bool:
	if reload >= 0.0 or rounds >= ROUNDS or mode != HAND:
		return false
	reload = 0.0
	return true


## Broken off by something more pressing; once the magazine is in, it is in.
func end_reload() -> void:
	reload = -1.0


func muzzle() -> Vector3:
	return gun.global_transform * MUZZLE


## It went off.
func fired() -> void:
	rounds -= 1
	_kick_v += 5.2
	_slide = 1.0


# ---------------------------------------------------------------- every frame
## Before the head and the sword arm are laid on: the clocks, and the chest that turns to bring the arm round.
func twist(delta: float) -> void:
	clock += delta
	match mode:
		REACH:
			w = minf(w + delta / REACH_T, 1.0)
			if w >= 1.0:
				mode = PULL
				clock = 0.0
				drew.emit()
		PULL:
			if clock >= PULL_T:
				mode = HAND
		STOW:
			w = minf(w + delta / 0.2, 1.0)
			if clock >= STOW_T:
				mode = LET_GO
				holstered.emit()
		LET_GO:
			w = maxf(w - delta / LET_GO_T, 0.0)
			if w <= 0.0:
				mode = HOLSTER
		HAND:
			if reload < 0.0:
				w = maxf(w - delta / 0.16, 0.0)
	if reload >= 0.0:
		var was := reload
		reload += delta
		w = move_toward(w, 1.0 if reload < RELOAD_T - 0.18 else 0.0, delta / 0.14)
		if was < EMPTY_AT and reload >= EMPTY_AT:
			dropped.emit(gun.global_transform)
		if was < LOAD_AT and reload >= LOAD_AT:
			rounds = ROUNDS
			loaded.emit()
		if reload >= EMPTY_AT and reload < RACK_AT:
			_slide = 1.0
		elif was < RACK_AT and reload >= RACK_AT:
			racked.emit()
		if reload >= RELOAD_T:
			reload = -1.0
	elif mode == HAND and rounds == 0:
		_slide = 1.0 # it stays back on an empty gun
	if _slide > 0.0 and (rounds > 0 or reload >= RACK_AT) and not (reload >= EMPTY_AT and reload < RACK_AT):
		_slide = maxf(_slide - delta / 0.07, 0.0)
	var go := want_up and point != null and mode == HAND and reload < 0.0
	up = move_toward(up, 1.0 if go else 0.0, delta / (RAISE_T if go else 0.24))
	_kick_v += (-_kick * 420.0 - _kick_v * 26.0) * minf(delta, 0.02)
	_kick += _kick_v * minf(delta, 0.02)
	if up <= 0.0 or point == null:
		_fresh = true
		return
	var share := smoothstep(0.0, 1.0, up)
	var chest: Basis = anim.bone_at("Spine").basis * (anim.skel.get_bone_global_rest(anim.joint("Spine")) as Transform3D).basis.inverse()
	var face := chest * Vector3.BACK
	var to := _to()
	var now := wrapf(atan2(to.x, to.z) - atan2(face.x, face.z), -PI, PI) # from his chest to it, to his left
	var turn := 0.0
	if style == "eye":
		turn = now - BLADED
	else: # as little as lets the arm get there
		turn = now - clampf(now, 0.10, 1.35)
	turn = clampf(turn, -1.35, 1.35) * share
	for b in ["Spine02", "Spine01", "Spine"]:
		anim.over(b, Quaternion(Vector3.UP, turn / 3.0))
	if absf(_kick) > 0.001: # the shot goes through his shoulder into his back
		anim.over("Spine01", Quaternion(Vector3.UP, _kick * 0.22) * Quaternion(Vector3.RIGHT, -_kick * 0.20))


## From his chest to the point, in his own space.
func _to() -> Vector3:
	return (anim.model.global_transform.affine_inverse() * (point as Vector3)) - (anim.bone_at("Spine") as Transform3D).origin


## After the sword arm: the left arm.
func arm(delta: float) -> void:
	off = 0.0
	strain = 0.0
	var shut := mode == HAND or mode == PULL or mode == STOW or (mode == REACH and w > 0.6)
	_close = move_toward(_close, 1.0 if shut else 0.0, delta * (18.0 if shut else 5.0))
	var hips: Transform3D = anim.bone_at("Hips")
	var hip_yaw: Vector3 = hips.basis * (anim.skel.get_bone_global_rest(anim.joint("Hips")) as Transform3D).basis.inverse() * Vector3.BACK
	var turned := Basis(Vector3.UP, atan2(hip_yaw.x, hip_yaw.z))
	if w > 0.0:
		var to: Transform3D
		var elbow := turned * Vector3(0.55, 0.35, -1.0)
		if reload >= 0.0 or (mode == HAND and _reload_tail):
			var at := _along(clampf(reload if reload >= 0.0 else RELOAD_T, 0.0, RELOAD_T))
			var o: Vector3 = Vector3(hips.origin.x, hips.origin.y - (anim.rest[0] as Vector3).y, hips.origin.z)
			to = Transform3D(turned * at.basis, turned * at.origin + o)
			elbow = turned * Vector3(0.75, -0.6, -0.35)
			_reload_tail = true
		else:
			_reload_tail = false
			to = (anim.bone_at("LeftUpLeg") as Transform3D) * _holster
			if mode == PULL or mode == HAND:
				to = to.translated_local(Vector3(0, 0, -OUT * (clampf(clock / PULL_T, 0.0, 1.0) if mode == PULL else 1.0)))
			elif mode == STOW:
				to = to.translated_local(Vector3(0, 0, -OUT * (1.0 - smoothstep(STOW_T * 0.55, STOW_T, clock))))
		var hand := to * grip.affine_inverse()
		anim.arm_to("Left", hand, smoothstep(0.0, 1.0, w), elbow)
		if w > 0.999 and mode != HAND:
			off = (anim.bone_at("LeftHand") as Transform3D).origin.distance_to(hand.origin)
	else:
		_reload_tail = false
	if up > 0.0 and point != null:
		_point(delta)


var _reload_tail := false


## The arm to what the gun is laid on.
func _point(delta: float) -> void:
	var inv: Transform3D = anim.model.global_transform.affine_inverse()
	var at: Vector3 = inv * (point as Vector3)
	var sh: Vector3 = (anim.bone_at("LeftArm") as Transform3D).origin
	var long: float = (anim.rest[anim.joint("LeftForeArm")] as Vector3).length() + (anim.rest[anim.joint("LeftHand")] as Vector3).length()
	var d := (at - sh).normalized()
	var p: Vector3
	match style:
		"eye": # on the line from his eyes, as far out as the arm goes
			var head: Transform3D = anim.bone_at("Head")
			var eye := head.origin + Vector3(0, 0.075, 0)
			d = (at - eye).normalized()
			var side := d.cross(Vector3.UP).normalized()
			var from := eye + side * 0.055 + Vector3.DOWN * 0.115
			var o := from - sh
			var reach := long * 0.94
			var b := o.dot(d)
			p = from + d * (-b + sqrt(maxf(b * b - o.length_squared() + reach * reach, 0.0)))
		"close": # an inch from him, the elbow still bent
			p = at - d * (MUZZLE.z + 0.05)
			var o := p - sh
			p = sh + o.normalized() * clampf(o.length(), long * 0.55, long * 0.96)
		_:
			p = sh + Vector3.DOWN * 0.05 + d * long * 0.90
	_pos = p if _fresh else _pos.lerp(p, 1.0 - exp(-26.0 * delta))
	if at.distance_to(_pos) < 0.2: # (it has come right up to him)
		at = _pos + d * 0.2
	var line := (at - _pos).normalized()
	_dir = line if _fresh or _dir == Vector3.ZERO else _dir.slerp(line, 1.0 - exp(-34.0 * delta)).normalized()
	_fresh = false
	var roll := 0.0 if style == "eye" else 0.22
	var top := (Vector3.UP + _dir.cross(Vector3.UP) * -roll) # canted a little when it is not at his eyes
	var g := _lay(_dir, top)
	# the barrel, not the grip, is on the line
	g = _lay(Quaternion(line, (at - _pos - g * Vector3(0, MUZZLE.y, 0)).normalized()) * _dir, top)
	strain = (g * Vector3.BACK).angle_to(at - (_pos + g * Vector3(0, MUZZLE.y, 0)))
	g = g * Basis(Vector3.RIGHT, -_kick)
	var gt := Transform3D(g, _pos - _dir * _kick * 0.24 + Vector3.UP * _kick * 0.06)
	var hand := gt * grip.affine_inverse()
	var chest: Basis = anim.bone_at("Spine").basis * (anim.skel.get_bone_global_rest(anim.joint("Spine")) as Transform3D).basis.inverse()
	anim.arm_to("Left", hand, smoothstep(0.0, 1.0, up), chest * Vector3(0.55, -0.9, -0.1), 0.12 * up)


func _lay(d: Vector3, top: Vector3) -> Basis:
	var y := (top - d * top.dot(d)).normalized()
	return Basis(y.cross(d), y, d)


func _along(t: float) -> Transform3D:
	var i := 0
	while i < WAY.size() - 2 and t > WAY[i + 1][0]:
		i += 1
	var a: Array = WAY[i]
	var b: Array = WAY[i + 1]
	var k := smoothstep(0.0, 1.0, clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0))
	var qa := _lay((a[2] as Vector3).normalized(), a[3]).get_rotation_quaternion()
	var qb := _lay((b[2] as Vector3).normalized(), b[3]).get_rotation_quaternion()
	return Transform3D(Basis(qa.slerp(qb, k)), (a[1] as Vector3).lerp(b[1], k))


## Puts the gun and his fingers where the finished pose has them.
func place(_delta: float) -> void:
	if in_hand():
		gun.transform = (anim.bone_at("LeftHand") as Transform3D) * grip
	else:
		var z := 0.0
		if mode == PULL:
			z = -OUT * clampf(clock / PULL_T, 0.0, 1.0)
		elif mode == STOW:
			z = -OUT * (1.0 - smoothstep(STOW_T * 0.55, STOW_T, clock))
		gun.transform = ((anim.bone_at("LeftUpLeg") as Transform3D) * _holster).translated_local(Vector3(0, 0, z))
	slide.position.z = -0.030 * _slide
	_fist.pose(smoothstep(0.0, 1.0, _close), 0.45)
