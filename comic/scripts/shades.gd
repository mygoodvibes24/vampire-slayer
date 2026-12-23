extends Node3D
## The red shadows of his body while he rages (rage.gd): his whole figure, sword and all, as it was a moment ago, five at
## the most, each gone within half a second. How much of one there is goes by how fast he and his sword were moving:
## hardly any when he stands. They stay behind him: what a trail toward the camera would put before him goes out to
## his sides instead. A light body draws them (tools/light_body.gd), one call each.

const MOST := 5
const EVERY := 0.085 # seconds
const LIVES := 0.48
const BEHIND := 0.14 # metres farther from the camera than he is, each one more
const ASIDE := 0.62 # of the way it would stand before him, so far it goes to the side

var hero: Node3D
var cam: Camera3D
var lot: Array = [] # {sk, mat, t, much, at, from, side}
var out := 0 # how many are to be seen (the checks read this)
var _next := 0
var _wait := 0.0
var _side := 1.0
var _was := Vector3.ZERO
var _tip_was := Vector3.ZERO
var _fast := 0.0


func setup(h: Node3D, c: Camera3D) -> void:
	name = "Shades"
	hero = h
	cam = c
	var mesh: Mesh = load("res://assets/hero/shade.res")
	var from: Skeleton3D = h.anim.skel
	var skin: Skin = (from.get_node("Mesh") as MeshInstance3D).skin.duplicate()
	var blade := from.get_bone_count()
	skin.add_bind(blade, Transform3D.IDENTITY)
	for i in MOST:
		var sk := Skeleton3D.new()
		for b in blade:
			sk.add_bone(from.get_bone_name(b))
		sk.add_bone("blade")
		add_child(sk)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/shade.gdshader")
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-1.5, -0.6, -1.5), Vector3(3, 3.2, 3))
		sk.add_child(mi)
		mi.skin = skin
		mi.skeleton = NodePath("..")
		sk.visible = false
		lot.append({"sk": sk, "mat": mat, "t": 9.0, "much": 0.0, "at": Vector3.ZERO, "from": Transform3D(), "side": 1.0})


func clear() -> void:
	for s in lot:
		s.t = 9.0
		s.sk.visible = false
	out = 0


func tick(delta: float, folk: Array) -> void:
	var sword: Transform3D = hero.anim.sheath.sword.global_transform
	var tip: Vector3 = sword * Vector3(0, 0, -0.7)
	if delta > 0.0:
		var here: Vector3 = hero.global_position
		var goes := (here - _was).length() / delta
		var cuts := (tip - _tip_was).length() / delta
		_was = here
		_tip_was = tip
		if goes > 30.0: # (he was put somewhere)
			clear()
			goes = 0.0
			cuts = 0.0
		_fast = maxf(_fast * exp(-delta * 7.0), clampf(maxf((goes - 0.6) / 3.0, (cuts - 1.2) / 7.0), 0.0, 1.0))
	_wait -= delta
	if hero.rage.on() and _wait <= 0.0 and delta > 0.0:
		_wait = EVERY
		_take(sword)
	out = 0
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var right := Vector3(-ahead.z, 0, ahead.x)
	var f := PackedVector4Array()
	for v in folk:
		if f.size() < 4 and v.visible and v.alive():
			var p: Vector3 = v.global_position
			f.append(Vector4(p.x, p.y, p.z, 1.9))
	f.resize(4)
	for s in lot:
		if s.t > LIVES and not s.sk.visible:
			continue
		s.t += delta
		s.sk.visible = s.t < LIVES
		if not s.sk.visible:
			continue
		out += 1
		var age: float = s.t / LIVES
		var off: Vector3 = s.at - hero.global_position
		var along := off.dot(ahead)
		var move: Vector3 = ahead * (maxf(along, 0.0) - along + BEHIND * (0.6 + 3.0 * age)) + right * s.side * minf(maxf(-along, 0.0) * ASIDE, 0.75)
		s.sk.global_transform = Transform3D(s.from.basis, s.from.origin + move)
		s.mat.set_shader_parameter("left", (1.0 - age) * s.much)
		s.mat.set_shader_parameter("folk", f)
		s.mat.set_shader_parameter("him", hero.global_position)


func _take(sword: Transform3D) -> void:
	var s: Dictionary = lot[_next]
	_next = (_next + 1) % MOST
	_side = -_side
	var from: Skeleton3D = hero.anim.skel
	var to: Skeleton3D = s.sk
	var n := from.get_bone_count()
	for b in n + 1:
		var x := from.get_bone_global_pose(b) if b < n else from.global_transform.affine_inverse() * sword
		to.set_bone_pose_position(b, x.origin)
		to.set_bone_pose_rotation(b, x.basis.get_rotation_quaternion())
		to.set_bone_pose_scale(b, x.basis.get_scale())
	s.t = 0.0
	s.much = 0.16 + 0.84 * _fast
	s.at = hero.global_position
	s.from = from.global_transform
	s.side = _side
