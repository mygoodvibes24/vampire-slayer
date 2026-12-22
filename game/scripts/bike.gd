extends Node3D
## Dominic's motorcycle (tools/ride/bike.py) and how he sits on it. It goes towards +Z; its own 0,0,0 is on the road
## under its middle. `ride()` moves it, `sit()` puts him on it: hands on the grips, boots on the pegs, his back bent to
## the wind, all worked out from the bike's own measures, so that nothing slips when it leans, steers or bounces.
## It is a film's prop: it stands parked in the street afterwards (long_night.gd) and nobody can ride it in play.

const DIR := "res://assets/ride/"
const LAMP := Vector3(0, 0.915, 0.665) # the headlamp's glass
const BEAM := Vector3(0, -0.105, 1.0)
const GRIP := Vector3(0.343, 1.0385, 0.325) # the middle of the left one, and which way it runs
const GRIP_WAY := Vector3(0.898, -0.124, -0.422)
const PEG := Vector3(0.232, 0.352, -0.065)
const SEAT := Vector3(0.0, 0.905, -0.225) # where his hips are
const RADIUS := [0.335, 0.330] # front, rear
const LEAN_STAND := 0.135 # radians to its left, on its stand

var body: Node3D
var fork: Node3D
var front: Node3D
var rear: Node3D
var stand: Node3D
var mat: ShaderMaterial
var glass: ShaderMaterial
var tail: MeshInstance3D
var glow: MultiMeshInstance3D # the shine round the headlamp
var cone: MeshInstance3D # its light in the wet air
var lit := 0.0 # how bright the headlamp is
var speed := 0.0 # m/s
var lean := 0.0 # radians to its left
var yaw := 0.0
var steer := 0.0
var down := 1.0 # the stand: 1 down, 0 up
var head := Vector3(0, 1.45, 0.05) # where his head was last, seen from the motorcycle
var shake := 0.0 # the engine: how hard it shakes
var bounce := 0.0
var kick := 0.0 # 0..1: his left boot goes down to the stand
var planted := 0.0 # 0..1: his boots are on the road
var close := 1.0 # his hands: how far shut round the grips
var hang := 1.0 # 0: only sits there .. 1 bent to the wind
var watch = null # where he looks (a place in the world), or null
var hand_off := 0.0 # 0..1: his right hand is off the grip, at `hand_to`
var hand_to := Transform3D()
var _t := 0.0
var _turn := 0.0
var _fork_rest: Transform3D
var _hero: Node3D


func _init() -> void:
	name = "Motorcycle"


func setup(spill: Texture2D) -> void:
	var from: Node3D = load(DIR + "bike.glb").instantiate()
	add_child(from)
	var part := func(n: String) -> Node3D: return from.find_child(n, true, false)
	body = part.call("Body")
	fork = part.call("Fork")
	front = part.call("WheelF")
	rear = part.call("WheelR")
	stand = part.call("Stand")
	_fork_rest = fork.transform
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/character.gdshader")
	mat.set_shader_parameter("spill_map", spill)
	for t in ["albedo", "orm", "normal"]:
		mat.set_shader_parameter(t + "_tex", load(DIR + "bike_%s.jpg" % t))
	for k in [["metal", -1.0], ["gloss", 0.7], ["rim", 0.55], ["lift", 0.45]]:
		mat.set_shader_parameter(k[0], k[1])
	glass = ShaderMaterial.new()
	glass.shader = load("res://shaders/ride_glass.gdshader")
	for m in from.find_children("*", "MeshInstance3D", true, false):
		m.material_override = glass if m.name == "Lamp" else mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the tail lamp: a small card that burns
	tail = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.074, 0.040)
	tail.mesh = q
	tail.position = Vector3(0, 0.717, -1.0235)
	tail.rotation.y = PI
	var red := ShaderMaterial.new()
	red.shader = glass.shader
	red.set_shader_parameter("col", Vector3(1.0, 0.03, 0.015))
	tail.material_override = red
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tail)
	var mm := MultiMesh.new() # (halo.gdshader reads size and colour from there)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 2
	glow = MultiMeshInstance3D.new()
	glow.multimesh = mm
	var h := ShaderMaterial.new()
	h.shader = load("res://shaders/halo.gdshader")
	h.render_priority = 3
	glow.material_override = h
	glow.custom_aabb = AABB(Vector3(-3, -2, -4), Vector3(6, 5, 8))
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	cone = MeshInstance3D.new()
	cone.mesh = _cone()
	var c := ShaderMaterial.new()
	c.shader = load("res://shaders/ride_beam.gdshader")
	c.render_priority = 2
	cone.material_override = c
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.layers = 2 # (not in the road's mirror)
	add_child(cone)
	light(0.0)
	settle()


func _cone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 5:
		for i in 20:
			for q in [[i, ring], [i, ring + 1], [i + 1, ring + 1], [i, ring], [i + 1, ring + 1], [i + 1, ring]]:
				var a: float = TAU * q[0] / 20.0
				var l: float = pow(q[1] / 5.0, 1.6)
				var r := 0.075 + l * 1.75
				st.set_uv(Vector2(q[0] / 20.0, l))
				st.set_normal(Vector3(cos(a), sin(a), -0.15).normalized())
				st.add_vertex(Vector3(cos(a) * r, sin(a) * r * 0.72, l * 13.0))
	return st.commit()


## The headlamp, 0 out .. 1; `on_road`: how strong its light on the world is.
func light(much: float, on_road := 620.0) -> void:
	lit = much
	glass.set_shader_parameter("power", 0.02 + 14.0 * much)
	tail.material_override.set_shader_parameter("power", 3.0 * minf(much * 3.0, 1.0))
	glow.visible = much > 0.01
	cone.visible = much > 0.01
	cone.material_override.set_shader_parameter("power", much)
	set_meta("on_road", on_road)


## Everything of it in its place for now, and its light with it.
func settle() -> void:
	var up := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -lean)
	global_basis = up
	body.position.y = bounce * 0.6
	fork.transform = _fork_rest * Transform3D(Basis(Vector3.UP, steer), Vector3(0, bounce * 0.35, 0))
	front.rotation.x = _turn / RADIUS[0]
	rear.rotation.x = _turn / RADIUS[1]
	stand.rotation = Vector3((1.0 - down) * 1.42, 0, 0)
	var way := (global_basis * (Basis(Vector3.UP, steer * 0.9) * BEAM)).normalized()
	var at := global_transform * LAMP
	cone.transform = Transform3D(Basis(Vector3.UP, steer * 0.9) * Basis(Vector3.RIGHT, 0.105), LAMP)
	if lit > 0.01:
		RenderingServer.global_shader_parameter_set("ride_beam", Vector4(at.x, at.y, at.z, lit * float(get_meta("on_road", 620.0))))
		RenderingServer.global_shader_parameter_set("ride_way", Vector4(way.x, way.y, way.z, 0))
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		var face := 1.0
		if cam != null: # (a lamp that looks at one blinds; from behind there is only a rim of light)
			face = smoothstep(-0.15, 0.95, way.dot((cam.global_position - at).normalized()))
		var mm := glow.multimesh
		mm.set_instance_transform(0, Transform3D(Basis(), LAMP))
		mm.set_instance_color(0, Color(1.0, 0.86, 0.62) * (0.10 + 0.55 * face * face) * lit)
		mm.set_instance_custom_data(0, Color(0.8 + 1.0 * face, 0, 0, 0))
		mm.set_instance_transform(1, Transform3D(Basis(), Vector3(0, 0.717, -1.03)))
		mm.set_instance_color(1, Color(0.9, 0.05, 0.025) * 0.55 * lit)
		mm.set_instance_custom_data(1, Color(0.55, 0, 0, 0))
	else:
		RenderingServer.global_shader_parameter_set("ride_beam", Vector4.ZERO)


## On by a moment: wheels, springs, the shiver of the engine.
func go(delta: float) -> void:
	_t += delta
	_turn += speed * delta
	var v := clampf(speed / 20.0, 0.0, 1.0)
	bounce = (sin(_t * 11.3) * 0.5 + sin(_t * 17.9 + 1.0) * 0.35 + sin(_t * 5.1) * 0.6) * 0.0055 * v + sin(_t * 71.0) * 0.0007 * shake
	settle()


# ---------------------------------------------------------------- the rider
func mount(h: Node3D) -> void:
	_hero = h
	h.posed = _pose


func dismount() -> void:
	if _hero != null:
		for m in _hero.mats:
			m.set_shader_parameter("wind", 0.0)
		_hero.posed = Callable()
		_hero.model.transform = Transform3D(Basis(Vector3.UP, _hero.heading).scaled(_hero.model.scale), Vector3.ZERO)
		_hero.anim._pins.clear()
		_hero.anim.watch = null
		_hero.pistol._fist.pose(0.0)
		_hero.anim.sheath.fist.pose(0.0)
	_hero = null


func _pose(delta: float) -> void:
	var h := _hero
	var k: float = h.model.scale.y
	h.global_position = global_position
	h.heading = yaw
	h.model.global_transform = Transform3D(global_basis.orthonormalized() * Basis.from_scale(Vector3.ONE * k), global_position)
	var a: RefCounted = h.anim
	a.watch = watch
	a.ride(delta, self, k)
	head = global_transform.affine_inverse() * (h.model.global_transform * (a.bone_at("Head").origin + Vector3(0, 0.05, 0.05)))
	for m in h.mats:
		m.set_shader_parameter("wind", 0.0075 * clampf(speed / 20.0, 0.0, 1.0))


## His pose, in his own skeleton's space (the bike's, divided by his scale). hero_anim.gd calls it.
func lay(a: RefCounted, k: float) -> void:
	var v := clampf(speed / 20.0, 0.0, 1.0)
	var sway := sin(_t * 2.3) * 0.010 + sin(_t * 7.7) * 0.004 * v
	a.mix(a.clips.ref_idle, 0.0)
	var over := bounce * 0.9
	a.hips = Vector3(lean * -0.05, SEAT.y + over + 0.012 * (1.0 - hang), SEAT.z) / k
	var bend := lerpf(0.10, 0.34, hang) + sway
	a.q[0] = Quaternion(Vector3.BACK, lean * 0.12) * Quaternion(Vector3.RIGHT, bend) * a.q[0]
	# his back rounds to it, and his neck brings his face up again
	for b in [["Spine02", 0.15], ["Spine01", 0.17], ["Spine", 0.10]]:
		a.over(b[0], Quaternion(Vector3.RIGHT, b[1] * lerpf(0.35, 1.0, hang) + bounce * 1.5) * Quaternion(Vector3.UP, steer * 0.25) * Quaternion(Vector3.BACK, lean * 0.10))
	var up := bend + 0.42 * lerpf(0.35, 1.0, hang)
	a.over("neck", Quaternion(Vector3.RIGHT, -up * 0.42) * Quaternion(Vector3.BACK, lean * 0.20))
	a.over("Head", Quaternion(Vector3.RIGHT, -up * 0.40 + 0.03) * Quaternion(Vector3.BACK, lean * 0.18) * Quaternion(Vector3.UP, clampf(lean * 0.35, -0.2, 0.2)))
	for s in ["Left", "Right"]:
		var x := 1.0 if s == "Left" else -1.0
		# legs: knees to the tank, the balls of his boots on the pegs
		a.over(s + "UpLeg", Quaternion(Vector3.UP, x * 0.42) * Quaternion(Vector3.RIGHT, -1.35))
		var rest: Transform3D = a.skel.get_bone_global_rest(a.joint(s + "Foot"))
		var sole: Vector3 = a.skel.get_bone_global_rest(a.joint(s + "ToeBase")).origin - rest.origin
		var foot := Quaternion(Vector3.UP, x * 0.10) * Quaternion(Vector3.RIGHT, 0.10)
		var ball := Vector3(PEG.x * x, PEG.y + over * 0.6, PEG.z) / k + Vector3(0, 0.036, 0.0)
		var on_road := Vector3(x * 0.335, 0.036 * k, 0.02) / k
		var off := planted
		if s == "Left" and kick > 0.0:
			var to := Vector3(0.265, 0.17, 0.03) / k # behind the stand, and it goes forward with it
			ball = ball.lerp(to, sin(kick * PI))
		if off > 0.0:
			# (straight up from the road, whichever way the bike leans)
			var f := smoothstep(0.0, 1.0, off)
			on_road.y += tan(lean) * on_road.x * 1.0
			ball = ball.lerp(on_road, f) + Vector3(x * 0.06, 0.05, 0) * sin(f * PI)
			foot = foot.slerp(Quaternion(Vector3.UP, x * 0.25), f)
		a.ankle_to(s, ball - foot * sole, (foot * rest.basis.get_rotation_quaternion()).normalized())
		# arms: his fists round the grips, wherever the fork has them
		var g := Vector3(GRIP.x * x, GRIP.y, GRIP.z)
		var way := Vector3(GRIP_WAY.x * x, GRIP_WAY.y, GRIP_WAY.z).normalized()
		var turned := Transform3D(fork.transform * _fork_rest.affine_inverse())
		g = turned * g
		way = (turned.basis * way).normalized()
		var y := Vector3(0, 0.10, 1.0) # from the wrist over the bar
		y = (y - way * y.dot(way)).normalized()
		var hand := Basis(y.cross(-way), y, -way)
		var to := Transform3D(hand, g / k - hand * Vector3(0.027 * x, 0.091, 0.0))
		if s == "Right" and hand_off > 0.0:
			var f := smoothstep(0.0, 1.0, hand_off)
			to = Transform3D(Basis(to.basis.get_rotation_quaternion().slerp(hand_to.basis.get_rotation_quaternion(), f)), to.origin.lerp(hand_to.origin / k, f) + Vector3(0, 0.05, -0.04) * sin(f * PI))
		a.arm_to(s, to, 1.0, Vector3(x * 0.80, -0.55, -0.30), 0.10)


## How far his hands and boots are from where they belong, metres (the checks).
func slip() -> float:
	var a: RefCounted = _hero.anim
	var k: float = _hero.model.scale.y
	var worst := 0.0
	for s in ["Left", "Right"]:
		var x := 1.0 if s == "Left" else -1.0
		var g: Vector3 = (fork.transform * _fork_rest.affine_inverse()) * Vector3(GRIP.x * x, GRIP.y, GRIP.z)
		if s == "Left" or hand_off <= 0.0:
			worst = maxf(worst, (a.bone_at(s + "Hand") * Vector3(0.027 * x, 0.091, 0.0) * k).distance_to(g))
		if planted <= 0.0 and kick <= 0.0:
			worst = maxf(worst, (a.bone_at(s + "ToeBase").origin * k).distance_to(Vector3(PEG.x * x, PEG.y + 0.036 * k + bounce * 0.54, PEG.z)))
	return worst
