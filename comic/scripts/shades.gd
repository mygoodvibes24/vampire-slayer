extends Node3D
## The red shadows of his body while he rages (rage.gd): his whole figure, sword and all, as it was a moment ago, five at
## the most, each gone within half a second. How much of one there is goes by how fast he and his sword were moving:
## none when he stands. They stay behind him: what a trail toward the camera would put before him comes out beside
## him instead, on the side the blade comes from, all of them on that one side, each a little farther than the one
## after it and never clear of his body: a smear that hangs on him, not a second man. A light body draws them (tools/light_body.gd), one call each.

const MOST := 5
const EVERY := 0.085 # seconds
const LIVES := 0.48
const BEHIND := 0.14 # metres farther from the camera than he is, each one more
const ASIDE := 0.45 # of the way it would stand before him, so far it goes to the side,
const HANGS := 0.30 # metres, and never farther: still half behind him
const JOINS := 0.85 # of the way its head was from where his is now, so far it is drawn to him: one head, many arms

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
var _swept := Vector3.ZERO # how the blade goes, against him


func setup(h: Node3D, c: Camera3D) -> void:
	name = "Shades"
	process_priority = 100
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
		lot.append({"sk": sk, "mat": mat, "t": 9.0, "much": 0.0, "at": Vector3.ZERO, "head": Vector3.ZERO, "from": Transform3D(), "side": 1.0})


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
		_swept = (tip - _tip_was - here + _was) / delta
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
	var head := _head()
	var f := PackedVector4Array()
	for v in folk:
		if f.size() < 4 and v.visible and v.alive():
			var p: Vector3 = v.global_position
			f.append(Vector4(p.x, p.y, p.z, 1.9))
	f.resize(4)
	if _swept.length() > 1.5:
		_side = -signf(_swept.dot(right)) if absf(_swept.dot(right)) > 0.8 else _side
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
		var move: Vector3 = ahead * (maxf(along, 0.0) - along + BEHIND * (0.6 + 3.0 * age)) + right * s.side * minf(maxf(-along, 0.0) * ASIDE, HANGS) * smoothstep(0.0, 0.5, age)
		var up: Vector3 = (head - s.head) * JOINS
		move += Vector3.UP * up.y + right * (up.dot(right))
		move += ahead * maxf((head - s.head - move).dot(ahead) + BEHIND, 0.0) # (nor before his face when he leans in)
		move += ahead * maxf(BEHIND * 0.6 - (s.from.origin + move - hero.global_position).dot(ahead), 0.0) # (his boots hold where they are while he goes on: then his bones are a little behind him)
		s.sk.global_transform = Transform3D(s.from.basis, s.from.origin + move)
		s.mat.set_shader_parameter("left", (1.0 - age) * s.much)
		s.mat.set_shader_parameter("folk", f)
		s.mat.set_shader_parameter("him", hero.global_position + ahead * maxf((head - hero.global_position).dot(ahead), 0.0))


## After everybody has moved: he may have gone on, or been thrown back, since tick() put them behind him.
func _process(_delta: float) -> void:
	if out == 0 or hero == null:
		return
	var ahead := cam.global_basis.z * Vector3(-1, 0, -1)
	if ahead.length() < 0.01:
		return
	ahead = ahead.normalized()
	for s in lot:
		if s.sk.visible:
			var short: float = BEHIND * 0.6 - (s.sk.global_position - hero.global_position).dot(ahead)
			if short > 0.0:
				s.sk.global_position += ahead * short
			s.mat.set_shader_parameter("him", hero.global_position + ahead * maxf((_head() - hero.global_position).dot(ahead), 0.0))


func _head() -> Vector3:
	return hero.anim.skel.global_transform * hero.anim.skel.get_bone_global_pose(hero.anim.joint("Head")).origin


func _take(sword: Transform3D) -> void:
	var s: Dictionary = lot[_next]
	_next = (_next + 1) % MOST
	var from: Skeleton3D = hero.anim.skel
	var to: Skeleton3D = s.sk
	var n := from.get_bone_count()
	for b in n + 1:
		var x := from.get_bone_global_pose(b) if b < n else from.global_transform.affine_inverse() * sword
		to.set_bone_pose_position(b, x.origin)
		to.set_bone_pose_rotation(b, x.basis.get_rotation_quaternion())
		to.set_bone_pose_scale(b, x.basis.get_scale())
	s.t = 0.0
	s.much = _fast * lerpf(0.55, 1.0, _fast)
	s.at = hero.global_position
	s.head = _head()
	s.from = from.global_transform
	s.side = _side
