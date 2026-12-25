extends "res://scripts/place.gd"
## Merrow Street in ink: the road from where Dominic comes in (z -98) to The Lantern (z 32, on his left), with Canal
## Street across it at -56. X across (his left is +), Z along, Y up, metres. The houses, the signs and all that stands
## about are made by make/street/ (docs/COMIC.md); what is solid and where the lamps are stands in street_plan.gd. Here
## it is put up: sky, ground, houses, haze round the lamps, steam, rain. The cars that drive are traffic.gd.

const WS = preload("res://scripts/world_scale.gd")
const Plan = preload("res://scripts/street_plan.gd")
const CROSS_Z := -56.0 # the middle of Canal Street
const FIRST_Z := -101.0 # he may walk from here
const LAST_Z := 46.0 # to here
const MOON := Vector3(-0.085, 0.262, 1.0) # (= shaders/street.gdshaderinc)
const DOOR := Vector3(12.0, WS.CURB, 32.0) # The Lantern's

var pan := ShaderMaterial.new() # the sky
var air: Environment
var town := ShaderMaterial.new()
var _houses: Array[MeshInstance3D] = []
var _open := false
var resting := false # its shapes are not in the memory: rest()
var stands := ShaderMaterial.new() # lamp posts, bins and the like
var leaves: Array[MeshInstance3D] = [] # the two doors of The Lantern, each at its hinge
var post: MeshInstance3D # the brass post its doorman tears out, and the rope that hangs on it
var rope: MeshInstance3D
var shut: CollisionShape3D # what stands in its arch while they are shut
var _post_on: CollisionShape3D
const HINGES := [Vector3(14.44, WS.CURB, 30.97), Vector3(14.44, WS.CURB, 33.03)]
const POST := Vector3(10.25, WS.CURB, 34.5)


static func ground_y(x: float, z: float) -> float:
	if x > 200.0: # (the opening's places lie out there: opening.gd)
		return 0.16 if x > 600.0 else 0.0
	var into := minf(absf(x) - WS.ROAD_HALF, absf(z - CROSS_Z) - WS.ROAD_HALF)
	return WS.CURB * smoothstep(-0.12, 0.12, into)


func top_y(x: float, z: float, _below := 99.0) -> float:
	return ground_y(x, z)


func under_y(_x: float, _z: float, _y: float) -> float:
	return 99.0


func field() -> Rect2:
	return Rect2(-WS.STREET_HALF, FIRST_Z, WS.STREET_HALF * 2.0, LAST_Z - FIRST_Z)


func holds(p: Vector3) -> bool:
	return absf(p.x) < 11.8 and p.z > FIRST_Z + 1.0 and p.z < LAST_Z - 1.0


func fit(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -11.5, 11.5), p.y, clampf(p.z, FIRST_Z + 1.0, LAST_Z - 1.0))


## Indoors there is no sky: one looks through a wall into the dark.
func enter() -> void:
	super()
	rest(false)
	air.background_mode = Environment.BG_SKY


func leave() -> void:
	super()
	air.background_mode = Environment.BG_COLOR


## Its houses are the biggest thing in the game: while he is under the ground for good they are let go, and read again when he comes
## back up, by whatever way (main.gd go()).
func rest(yes: bool) -> void:
	if yes == resting:
		return
	resting = yes
	var all: Node3D = null if yes else load("res://assets/street/street.glb").instantiate()
	for mi: MeshInstance3D in get_node("Houses").find_children("*", "MeshInstance3D", true, false):
		mi.mesh = null if yes else (all.get_node(get_node("Houses").get_path_to(mi)) as MeshInstance3D).mesh
	if all != null:
		all.free()


func tick(_delta: float, hero: Node3D) -> void:
	stands.set_shader_parameter("who", hero.global_position + Vector3.UP * 1.05)


func build() -> void:
	ground = ShaderMaterial.new()
	_sky()
	for m in [ground, town, stands]:
		dress(m)
	ground.shader = load("res://shaders/wet.gdshader")
	town.shader = load("res://shaders/town.gdshader")
	stands.shader = load("res://shaders/stands.gdshader")
	_ground()
	var all: Node3D = load("res://assets/street/street.glb").instantiate()
	all.name = "Houses"
	add_child(all)
	for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = stands if String(mi.name).begins_with("p") else town
		if String(mi.name).begins_with("post") or String(mi.name).begins_with("leaf") or String(mi.name).begins_with("rope"):
			mi.material_override = town
		if String(mi.name).begins_with("leaf"):
			leaves.append(mi)
		elif String(mi.name).begins_with("post"):
			post = mi
		elif String(mi.name).begins_with("rope"):
			rope = mi
		elif mi.material_override == town:
			_houses.append(mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	walls = StaticBody3D.new() # houses and ends, and whatever else stops the camera
	walls.collision_layer = 1
	add_child(walls)
	props = StaticBody3D.new() # lamp posts, bins, parked cars
	props.collision_layer = 2
	add_child(props)
	for s in Plan.SOLID:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		(c.shape as BoxShape3D).size = Vector3(s[4], s[5], s[6])
		c.position = Vector3(s[1], s[2], s[3])
		c.rotation.y = s[7]
		(walls if s[0] == 1 else props).add_child(c)
		if s[0] == 1 and s[1] > 0.0 and is_equal_approx(s[3], DOOR.z) and is_equal_approx(s[4], 6.0):
			shut = c
		elif Vector2(s[1] - POST.x, s[3] - POST.z).length() < 0.05:
			_post_on = c
	leaves.sort_custom(func(a, b): return String(a.name) < String(b.name))
	open_doors(0.0)
	stand_post(true)
	_air()


## The doors of The Lantern: 0 shut .. 1 thrown open, inwards; past that they stand a little beyond, as they swing. Once
## they are open one can walk in.
func open_doors(k: float) -> void:
	for i in 2:
		leaves[i].position = HINGES[i]
		leaves[i].rotation.y = k * (1.0 if i == 0 else -1.0) * 1.62
	shut.set_deferred("disabled", k > 0.5)


## The brass post at his right stands in its place, with the rope, or he has it.
func stand_post(yes: bool) -> void:
	if yes:
		post.transform = Transform3D(Basis(), POST)
	rope.visible = yes
	_post_on.set_deferred("disabled", not yes)


## The camera stands in a wall: what of the houses is between it and him is not drawn.
func open_up(yes: bool) -> void:
	if yes != _open:
		_open = yes
		for mi in _houses:
			mi.material_override = stands if yes else town


## The pictures the street's shaders share.
static func dress(m: ShaderMaterial) -> void:
	m.set_shader_parameter("paint", load("res://assets/street/paint.png"))
	m.set_shader_parameter("lights", load("res://assets/street/light.png"))
	m.set_shader_parameter("signs", load("res://assets/street/signs.png"))


func _sky() -> void:
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	air = e.environment
	air.background_color = Color(0.012, 0.004, 0.006)
	e.environment.background_mode = Environment.BG_SKY
	pan.shader = load("res://shaders/sky.gdshader")
	pan.set_shader_parameter("hills", load("res://assets/sky.png"))
	pan.set_shader_parameter("moon_at", MOON)
	e.environment.sky = Sky.new()
	e.environment.sky.sky_material = pan
	e.environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	e.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	add_child(e)


## Road, pavements with their kerbs, Canal Street, and the square before the cathedral.
func _ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat := func(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
		var at := z0
		while at < z1 - 0.01:
			var to := minf(at + 30.0, z1)
			var v := [Vector3(x0, y, at), Vector3(x1, y, at), Vector3(x1, y, to), Vector3(x0, y, to)]
			for i in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(v[i])
			at = to
	var stand := func(a: Vector2, b: Vector2) -> void: # a kerb's face, seen from the left of the way from a to b
		var v := [Vector3(a.x, 0, a.y), Vector3(a.x, WS.CURB, a.y), Vector3(b.x, WS.CURB, b.y), Vector3(b.x, 0, b.y)]
		for i in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
			st.add_vertex(v[i])
	var r := WS.ROAD_HALF
	var c0 := CROSS_Z - r
	var c1 := CROSS_Z + r
	flat.call(-r, r, -230.0, 215.0, 0.0)
	for s in [-1.0, 1.0]:
		var x0 := minf(s * r, s * 13.4)
		var x1 := maxf(s * r, s * 13.4)
		flat.call(x0, x1, -230.0, c0, WS.CURB)
		flat.call(x0, x1, c1, 124.0, WS.CURB)
		flat.call(minf(s * r, s * 80.0), maxf(s * r, s * 80.0), c0, c1, 0.0)
		flat.call(minf(s * r, s * 90.0), maxf(s * r, s * 90.0), 124.0, 215.0, 0.0)
		for z in [[-230.0, c0], [c1, 124.0]]:
			stand.call(Vector2(s * r, z[0]), Vector2(s * r, z[1]))
		for z in [c0, c1]:
			stand.call(Vector2(s * r, z), Vector2(s * 13.4, z))
	var g := MeshInstance3D.new()
	g.name = "Ground"
	g.mesh = st.commit()
	g.material_override = ground
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)


func _many(mesh: Mesh, shader: String, places: Array, tints := []) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not tints.is_empty()
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		if mm.use_colors:
			mm.set_instance_color(i, tints[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = shader.capitalize()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-40, -5, -240), Vector3(80, 60, 480))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	if shader == "steam":
		dress(m)
	mi.material_override = m
	add_child(mi)


## What hangs in the wet air: haze round the lamps and their cones, steam, rain.
func _air() -> void:
	var card := QuadMesh.new()
	var at := []
	var tint := []
	var cones := []
	for l in Plan.LAMPS:
		at.append(Transform3D(Basis.from_scale(Vector3.ONE * 4.6), Vector3(l[0], l[1], l[2])))
		tint.append(Color(0.95, 0.72, 0.52))
		cones.append(Transform3D(Basis(), Vector3(l[0], 0.0, l[2])))
	for g in Plan.GLOWS:
		at.append(Transform3D(Basis.from_scale(Vector3.ONE * g[3] * 1.6), Vector3(g[0], g[1], g[2])))
		tint.append(Color(g[4], g[5], g[6]))
	_many(card, "glow", at, tint)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.22
	cone.bottom_radius = 3.6
	cone.height = 8.7
	cone.radial_segments = 20
	cone.rings = 0
	cone.cap_top = false
	cone.cap_bottom = false
	for c in cones.size():
		cones[c].origin.y = 4.5
	_many(cone, "beam", cones)
	var up := QuadMesh.new()
	up.center_offset = Vector3(0, 0.5, 0)
	_many(up, "steam", Plan.STEAM.map(func(q): return Transform3D(Basis(), Vector3(q[0], q[1], q[2]))))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var drops := []
	for i in 70:
		drops.append(Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf())))
	_many(card, "rain", drops)
