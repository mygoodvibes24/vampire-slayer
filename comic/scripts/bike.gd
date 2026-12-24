extends Node3D
## Dominic's motorcycle and how he sits on it. It goes toward its own +Z; its 0,0,0 is on the road under its middle.
## The machine is made by make/street/bike.py, in parts that turn. `go()` moves wheels, springs and lean on; `mount()`
## gives his body over to it: hands on the grips, boots on the pegs, his back bent to the wind, all worked out from the
## places below, so that nothing slips when it leans or steers. `on` 0..1 swings him from standing on its left into the
## saddle, or out of it again. Rides: ride.gd. Scenes: opening.gd. Afterwards it stands on Merrow Street (main.gd).

const PARTS := {"Fork": Vector3(0, 0.98, 0.45), "WheelF": Vector3(0, 0.345, 0.80), "WheelR": Vector3(0, 0.335, -0.74), "Stand": Vector3(0.13, 0.22, -0.10)}
const AXIS := Vector3(0, 0.8757, -0.4829) # what the fork turns about (up it)
const GRIP := Vector3(0.384, 1.080, 0.207) # the middle of the left one
const GRIP_WAY := Vector3(0.698, -0.130, -0.704) # outward along it
const PEG := Vector3(0.232, 0.258, -0.020) # its top
const SEAT := Vector3(0.0, 0.915, -0.300) # where his hips are
const LAMP := Vector3(0, 0.885, 0.605)
const TAIL := Vector3(0, 0.755, -1.07)
const RADIUS := [0.345, 0.335]
const LEAN_STAND := 0.13 # radians to its left, on its stand
const BESIDE := Vector3(0.74, 0.0, -0.16) # where he stands before he gets on
const PARK := Vector3(7.75, 0, -84.6) # on Merrow Street, by the kerb where he begins
const PARK_YAW := 0.34

var parts := {}
var mat := ShaderMaterial.new()
var hero: Node3D
var speed := 0.0 # m/s
var yaw := 0.0
var lean := LEAN_STAND # radians to its left
var steer := 0.0 # radians to its left
var down := 1.0 # its stand
var lit := 0.0 # its lamps
var shake := 0.0 # the engine
var bounce := 0.0
var pitch := 0.0 # radians its nose is up
var on := 1.0 # 0: he stands on its left .. 1: he sits
var planted := 0.0 # 0..1: his boots are on the road
var kick := 0.0 # 0..1: his left boot goes to the stand
var close := 1.0 # his fists round the grips
var hand_off := 0.0 # (hero_anim.gd) his right hand is off the grip
var hang := 0.6 # 0 upright .. 1 low, in the wind
var watch = null # what he looks at (a place in the world), or null
var _under := MeshInstance3D.new() # its shadow, on Merrow Street (elsewhere the floor and the road know where it is)
var _turn := 0.0
var _t := 0.0


func _init() -> void:
	name = "Motorcycle"


func setup() -> void:
	mat.shader = load("res://shaders/bike.gdshader")
	var line := ShaderMaterial.new()
	line.shader = load("res://shaders/line.gdshader")
	line.set_shader_parameter("flat_", 1.0)
	line.set_shader_parameter("width", 0.0024)
	mat.next_pass = line
	var from: Node3D = load("res://assets/opening/bike.glb").instantiate()
	for mi: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.transform = Transform3D()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parts[n] = mi
	from.free()
	add_child(parts.Body)
	for n in ["Fork", "WheelR", "Stand"]:
		add_child(parts[n])
		parts[n].position = PARTS[n]
	parts.Fork.add_child(parts.WheelF)
	parts.WheelF.position = PARTS.WheelF - PARTS.Fork
	var q := PlaneMesh.new()
	q.size = Vector2(1.45, 3.1)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/under.gdshader")
	m.set_shader_parameter("paint", load("res://assets/street/paint.png"))
	_under.mesh = q
	_under.material_override = m
	_under.top_level = true
	_under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_under)
	settle()


## Put down somewhere, standing on its stand, dark.
func park(at: Vector3, way: float) -> void:
	global_position = at
	yaw = way
	speed = 0.0
	lean = LEAN_STAND
	steer = 0.30
	down = 1.0
	lit = 0.0
	shake = 0.0
	bounce = 0.0
	pitch = 0.0
	settle()


func settle() -> void:
	basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -lean) * Basis(Vector3.RIGHT, -pitch)
	parts.Body.position.y = bounce
	parts.Fork.transform = Transform3D(Basis(AXIS.normalized(), steer), PARTS.Fork + Vector3(0, bounce * 0.6, 0))
	parts.WheelF.position.y = PARTS.WheelF.y - PARTS.Fork.y - bounce * 0.6
	parts.WheelF.rotation.x = _turn / RADIUS[0]
	parts.WheelR.rotation.x = _turn / RADIUS[1]
	parts.Stand.rotation.x = (1.0 - down) * 1.75
	mat.set_shader_parameter("lamp", lit)
	_under.visible = global_position.x < 200.0
	if _under.visible:
		_under.global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position + Basis(Vector3.UP, yaw) * Vector3(0.12 + lean * 0.3, 0.014, 0.03))


## On by a moment: wheels, springs, the shiver of the engine.
func go(delta: float) -> void:
	_t += delta
	_turn = fposmod(_turn + speed * delta, TAU * RADIUS[0] * RADIUS[1] * 1000.0)
	var v := clampf(speed / 24.0, 0.0, 1.0)
	bounce = (sin(_t * 13.1) * 0.5 + sin(_t * 19.7 + 1.0) * 0.4 + sin(_t * 5.3) * 0.6) * 0.0050 * v + sin(_t * 66.0) * 0.0008 * shake
	settle()


func at(p: Vector3) -> Vector3:
	return global_transform * p


## Where the front of it points on the road.
func ahead() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


# ---------------------------------------------------------------- the rider
func mount(h: Node3D) -> void:
	hero = h
	h.attack_clear()
	h.velocity = Vector3.ZERO
	h.ground_speed = 0.0
	h.posed = _pose
	h.anim.sheath.ride = 1.0
	if on >= 1.0:
		h.anim.sheath.worn = 1.0
	h.anim.ease_from_here(0.25)


## Off it, his feet where they stand, and he is his own man again.
func dismount() -> void:
	if hero == null:
		return
	var h := hero
	hero = null
	h.posed = Callable()
	h.anim.watch = null
	h.anim.sheath.ride = 0.0
	var p := at(BESIDE)
	h.global_position = Vector3(p.x, global_position.y, p.z)
	h.heading = yaw
	h.model.transform = Transform3D(Basis(Vector3.UP, h.heading).scaled(h.model.scale), Vector3.ZERO)
	h.anim.pistol._fist.pose(0.0)
	h.anim.sheath.fist.pose(0.0)
	h.anim.ease_from_here(0.35)


func _pose(delta: float) -> void:
	var h := hero
	var k: float = h.model.scale.y
	# (on foot he stands upright, whichever way it leans)
	var s := smoothstep(0.15, 0.75, on)
	h.global_position = global_position
	h.heading = yaw
	h.model.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -lean * s) * Basis(Vector3.RIGHT, -pitch * s) * Basis.from_scale(Vector3.ONE * k), global_position)
	h.anim.watch = watch
	h.anim.ride(delta, self, k)


## His pose, in his own skeleton's space (the motorcycle's, by his size). hero_anim.gd calls it.
func lay(a: RefCounted, k: float) -> void:
	var v := clampf(speed / 24.0, 0.0, 1.0)
	a.mix(a.clips.ref_idle, 0.0)
	var stand_hips: Vector3 = a.hips
	var over := clampf(on, 0.0, 1.0) # his way from the ground to the saddle
	var sit := smoothstep(0.10, 0.95, over)
	var tilt := Basis(Vector3.BACK, -lean) * Basis(Vector3.RIGHT, -pitch)
	var s_tilt := Basis(Vector3.BACK, -lean * smoothstep(0.15, 0.75, on)) * Basis(Vector3.RIGHT, -pitch * smoothstep(0.15, 0.75, on))
	var to_me := s_tilt.inverse() * tilt # from the machine to him, while they do not lean alike
	var seat := to_me * (SEAT + Vector3(0, bounce * 1.1 + 0.02 * (1.0 - hang), -0.05 * hang)) / k
	var beside := Vector3(BESIDE.x, 0, BESIDE.z) / k + Vector3(0, stand_hips.y, 0)
	a.hips = beside.lerp(seat, sit) + Vector3(0, 0.13, 0) * sin(sit * PI)
	var bend := lerpf(0.0, lerpf(0.10, 0.40, hang) + sin(_t * 2.1) * 0.010 + sin(_t * 7.9) * 0.005 * v, sit) + 0.30 * sin(sit * PI)
	a.q[0] = Quaternion(Vector3.BACK, 0.42 * sin(sit * PI)) * Quaternion(Vector3.RIGHT, bend) * a.q[0]
	# his back rounds to it, and his neck brings his face up again
	var round_ := lerpf(0.35, 1.0, hang) * sit
	for b in [["Spine02", 0.14], ["Spine01", 0.17], ["Spine", 0.12]]:
		a.over(b[0], Quaternion(Vector3.RIGHT, b[1] * round_ + bounce * 1.2) * Quaternion(Vector3.UP, steer * 0.22) * Quaternion(Vector3.BACK, lean * 0.09 * sit))
	var up := bend + 0.43 * round_
	a.over("neck", Quaternion(Vector3.RIGHT, -up * 0.42) * Quaternion(Vector3.BACK, lean * 0.22 * sit))
	a.over("Head", Quaternion(Vector3.RIGHT, -up * 0.44) * Quaternion(Vector3.BACK, lean * 0.22 * sit))
	for s in ["Left", "Right"]:
		var x := 1.0 if s == "Left" else -1.0
		var rest: Transform3D = a.skel.get_bone_global_rest(a.joint(s + "Foot"))
		var sole: Vector3 = a.skel.get_bone_global_rest(a.joint(s + "ToeBase")).origin - rest.origin
		var ball_y: float = a.skel.get_bone_global_rest(a.joint(s + "ToeBase")).origin.y
		# the knee points out along the tank before the leg is laid
		a.over(s + "UpLeg", Quaternion(Vector3.UP, x * 0.20 * sit) * Quaternion(Vector3.RIGHT, -1.30 * maxf(sit, 0.12)))
		var peg := to_me * (Vector3(PEG.x * x, PEG.y + bounce * 0.8, PEG.z)) / k + Vector3(0, ball_y - 0.012, 0)
		var toe_in := Quaternion(Vector3.UP, x * 0.10) * Quaternion(Vector3.RIGHT, 0.10)
		var road := s_tilt.inverse() * Vector3(x * 0.330, 0.0, -0.03) / k + Vector3(0, ball_y, 0)
		var f := smoothstep(0.0, 1.0, planted)
		var ball: Vector3 = peg.lerp(road, f) + Vector3(x * 0.09, 0.04, 0) * sin(f * PI)
		var foot := toe_in.slerp(Quaternion(Vector3.UP, x * 0.22), f)
		if s == "Left" and kick > 0.0:
			ball = ball.lerp(Vector3(0.30, 0.20, -0.02) / k, sin(kick * PI))
		if over < 1.0:
			var g := Vector3(BESIDE.x + x * 0.115, 0, BESIDE.z + 0.02) / k + Vector3(0, ball_y, 0)
			if s == "Left": # it stays where it is till he sits
				var l := smoothstep(0.78, 1.0, over)
				ball = g.lerp(ball, l) + Vector3(0.04, 0.10, 0) * sin(l * PI)
				foot = Quaternion(Vector3.UP, 0.10).slerp(foot, l)
			else: # it goes round behind him over the saddle
				var l := smoothstep(0.06, 0.86, over)
				var arc := [g, Vector3(0.52, 0.70, -0.86) / k, Vector3(0.0, 1.10, -0.98) / k, Vector3(-0.46, 0.78, -0.62) / k, ball]
				var u := l * 4.0
				var i := mini(int(u), 3)
				ball = (arc[i] as Vector3).cubic_interpolate(arc[i + 1], arc[maxi(i - 1, 0)], arc[mini(i + 2, 4)], u - i)
				foot = Quaternion(Vector3.UP, -0.10).slerp(foot, l) * Quaternion(Vector3.RIGHT, 0.75 * sin(l * PI))
		a.ankle_to(s, ball - foot * sole, (foot * rest.basis.get_rotation_quaternion()).normalized())
		# his fists round the grips, wherever the fork has them
		var turned := Transform3D(Basis(AXIS.normalized(), steer), PARTS.Fork + Vector3(0, bounce * 0.6, 0)) * Transform3D(Basis(), -PARTS.Fork)
		var g_at := to_me * (turned * Vector3(GRIP.x * x, GRIP.y, GRIP.z)) / k
		var way := (to_me * (turned.basis * Vector3(GRIP_WAY.x * x, GRIP_WAY.y, GRIP_WAY.z))).normalized()
		var y := Vector3(0, -0.10, 1.0) # from the wrist over the bar
		y = (y - way * y.dot(way)).normalized()
		var hand := Basis(y.cross(-way), y, -way)
		var to := Transform3D(hand, g_at - hand * Vector3(0.026 * x, 0.0755, 0.0))
		var w := smoothstep(0.02, 0.22, over) if s == "Left" else smoothstep(0.55, 0.92, over)
		a.arm_to(s, to, w, Vector3(x * 0.85, -0.40, -0.35), 0.06 * sit)


## How far his fists and boots are from where they belong, metres.
func slip() -> float:
	var a: RefCounted = hero.anim
	var k: float = hero.model.scale.y
	var x_: Transform3D = global_transform.affine_inverse() * hero.model.global_transform
	var worst := 0.0
	for s in ["Left", "Right"]:
		var x := 1.0 if s == "Left" else -1.0
		var turned: Transform3D = parts.Fork.transform * Transform3D(Basis(), -PARTS.Fork)
		worst = maxf(worst, (x_ * (a.bone_at(s + "Hand") * Vector3(0.026 * x, 0.0755, 0.0))).distance_to(turned * Vector3(GRIP.x * x, GRIP.y, GRIP.z)))
		if planted <= 0.0 and kick <= 0.0:
			var ball_y: float = a.skel.get_bone_global_rest(a.joint(s + "ToeBase")).origin.y - 0.012
			worst = maxf(worst, (x_ * a.bone_at(s + "ToeBase").origin).distance_to(Vector3(PEG.x * x, PEG.y + bounce * 0.8 + ball_y * k, PEG.z)))
	return worst
