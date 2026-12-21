extends CharacterBody3D
## The hero (task 1 stand-in): turns toward where he is told to go and walks, runs or sprints there.
## Input comes from main.gd as a stick in camera space; the picture of him from assets/characters/hero.scn.

const WS = preload("res://scripts/world_scale.gd")
const HeroAnim = preload("res://scripts/hero_anim.gd")
const Street = preload("res://scripts/street.gd")

const ACCEL := 7.0
const STOP := 11.0
const TURN := 9.0 # how quickly he turns, per second
const STICK_WALK := 0.72 # stick tilt up to here walks, past it he runs

var model: Node3D
var anim := HeroAnim.new()
var mats: Array[ShaderMaterial] = []
var stick := Vector2.ZERO # x right, y forward, length 0..1
var sprint := false
var cam_yaw := 0.0
var heading := PI # model yaw; the model faces +Z
var pace := 0.0
var ground_speed := 0.0


func _init() -> void:
	name = "Hero"
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 3
	wall_min_slide_angle = 0.0
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.30
	s.height = WS.HERO_H
	c.shape = s
	c.position.y = WS.HERO_H * 0.5
	add_child(c)


func setup(spill: Texture2D) -> void:
	model = load("res://assets/characters/hero.scn").instantiate()
	add_child(model)
	anim.setup(model)
	var mi: MeshInstance3D = model.get_node("Skeleton3D/Mesh")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	for i in mi.mesh.get_surface_count():
		var part := (mi.mesh as ArrayMesh).surface_get_name(i)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/character.gdshader")
		for t in ["albedo", "normal", "orm"]:
			var p := "res://assets/characters/hero_%s_%s.jpg" % [part, t]
			if ResourceLoader.exists(p):
				m.set_shader_parameter(t + "_tex", load(p))
		m.set_shader_parameter("spill_map", spill)
		m.set_shader_parameter("has_orm", 0.0 if part == "jacket" else 1.0)
		m.set_shader_parameter("gloss", {"jacket": 0.62, "body": 0.4, "head": 0.35, "hand": 0.3}[part])
		if part == "jacket":
			m.set_shader_parameter("tint", Color(0.62, 0.60, 0.58))
		mi.set_surface_override_material(i, m)
		mats.append(m)
	anim.update(0.0, 0.0)
	model.scale = Vector3.ONE * (WS.HERO_H / posed_height())


## Feet to hair top in the current pose at model scale 1 (hair top from the rest mesh over the head bone).
func posed_height() -> float:
	var sk := anim.skel
	var head := sk.find_bone("Head")
	var mi: MeshInstance3D = sk.get_node("Mesh")
	var over := mi.mesh.get_aabb().end.y - sk.get_bone_global_rest(head).origin.y
	var foot := minf(sk.get_bone_global_pose(sk.find_bone("LeftToeBase")).origin.y, sk.get_bone_global_pose(sk.find_bone("RightToeBase")).origin.y)
	var rest_foot := sk.get_bone_global_rest(sk.find_bone("LeftToeBase")).origin.y
	return sk.get_bone_global_pose(head).origin.y + over - (foot - rest_foot)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var want := Vector3.ZERO
	var tilt := minf(stick.length(), 1.0)
	if tilt > 0.08:
		var dir := Vector3(stick.x, 0, -stick.y).normalized().rotated(Vector3.UP, cam_yaw)
		var target := HeroAnim.SPRINT if sprint else (lerpf(0.7, HeroAnim.WALK, clampf(tilt / 0.5, 0, 1)) if tilt < STICK_WALK else HeroAnim.RUN)
		var yaw := atan2(dir.x, dir.z)
		var off := absf(wrapf(yaw - heading, -PI, PI))
		heading = lerp_angle(heading, yaw, 1.0 - exp(-TURN * delta))
		pace = move_toward(pace, target * (0.35 if off > 1.9 else 1.0), ACCEL * delta)
	else:
		pace = move_toward(pace, 0.0, STOP * delta)
	want = Vector3(sin(heading), 0, cos(heading)) * pace
	velocity = want
	var from := global_position
	move_and_slide()
	global_position.y = Street.ground_y(global_position.x, global_position.z)
	var step := global_position - from
	step.y = 0.0
	ground_speed = lerpf(ground_speed, step.length() / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta)) if pace > 0.02 else 0.0
	if get_slide_collision_count() > 0:
		pace = minf(pace, maxf(ground_speed + 0.4, 0.3))
	if model != null:
		model.rotation.y = heading
		anim.update(delta, ground_speed)


func place(p: Vector3, yaw: float) -> void:
	global_position = Vector3(p.x, Street.ground_y(p.x, p.z), p.z)
	heading = yaw
	pace = 0.0
	ground_speed = 0.0
	if model != null:
		model.rotation.y = yaw
