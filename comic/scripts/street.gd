extends Node3D
## A stand-in street, of the size of the real one (world_scale.gd): flat boxes in ink, a red sky with its moon, wet ground.
## The real one is a later task.

const WS = preload("res://scripts/world_scale.gd")
const LONG := 90.0

var ground := ShaderMaterial.new()
var walls: StaticBody3D # houses and ends (way.gd asks)


static func ground_y(x: float, _z: float) -> float:
	return WS.CURB * smoothstep(-0.12, 0.12, absf(x) - WS.ROAD_HALF)


func top_y(x: float, z: float, _below := 99.0) -> float:
	return ground_y(x, z)


func under_y(_x: float, _z: float, _y: float) -> float:
	return 99.0


func top_kind(_x: float, _z: float, _y: float) -> String:
	return ""


func build() -> void:
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_SKY
	var pan := ShaderMaterial.new()
	pan.shader = load("res://shaders/sky.gdshader")
	pan.set_shader_parameter("hills", load("res://assets/sky.png"))
	e.environment.sky = Sky.new()
	e.environment.sky.sky_material = pan
	e.environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	e.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	add_child(e)
	ground.shader = load("res://shaders/wet.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := WS.ROAD_HALF
	for q in [[-26.0, -r, WS.CURB, WS.CURB], [-r, -r + 0.001, WS.CURB, 0.0], [-r + 0.001, r - 0.001, 0.0, 0.0], [r - 0.001, r, 0.0, WS.CURB], [r, 26.0, WS.CURB, WS.CURB]]:
		var v := [Vector3(q[0], q[2], LONG), Vector3(q[0], q[2], -LONG), Vector3(q[1], q[3], -LONG), Vector3(q[1], q[3], LONG)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[i])
	var g := MeshInstance3D.new()
	g.mesh = st.commit()
	g.material_override = ground
	add_child(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var town := ShaderMaterial.new()
	town.shader = load("res://shaders/town.gdshader")
	walls = StaticBody3D.new()
	walls.collision_layer = 1
	add_child(walls)
	st = SurfaceTool.new() # (all the houses in one draw call)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sd in [-1.0, 1.0]:
		var at := -LONG
		while at < LONG:
			var wide := rng.randf_range(9.0, 14.0)
			var box := BoxMesh.new()
			box.size = Vector3(9, rng.randf_range(15.0, 30.0), wide - 0.3)
			st.append_from(box, 0, Transform3D(Basis(), Vector3(sd * (WS.STREET_HALF + 4.5), box.size.y * 0.5, at + wide * 0.5)))
			at += wide
		_wall(walls, Vector3(sd * (WS.STREET_HALF + 4.5), 10, 0), Vector3(9, 40, LONG * 2.0))
	var h := MeshInstance3D.new()
	h.mesh = st.commit()
	h.material_override = town
	add_child(h)
	for z in [-1.0, 1.0]:
		_wall(walls, Vector3(0, 10, z * 42.0), Vector3(60, 40, 2)) # (he does not walk out of it)


func _wall(on: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	c.position = at
	on.add_child(c)
