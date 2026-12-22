extends Node3D
## The way to Merrow Street (docs/CAMPAIGN.md, the opening of The Long Night): Dominic's cellar under a clock repair
## shop, its hidden door, the wet road, the bridge, the dark city ahead, and his arrival. long_night.gd plays it as one
## film. All of it stands far from the street (z -1000, -2000 and -4000), is built when it is asked for and freed when
## the film is over; only the motorcycle stays, parked by the kerb.
##
## Its light is its own (street_light.gdshaderinc `riding()`): two lamps, the sky and the headlamp, set shot by shot
## with `air()`, `key()` and `fill()`. Nothing in here can be walked on or bumped into.

const Bike = preload("res://scripts/bike.gd")
const Kit = preload("res://scripts/mesh_kit.gd")
const DIR := "res://assets/ride/"
const LAIR := Vector3(0, 0, -1000) # (tools/ride/lair.py at z 300)
const YARD := Vector3(0, 0, -2000)
const ROAD := -4000.0
const STAND := Vector3(1.8, 0, -993.4) # the motorcycle in the cellar
const BENCH := Vector3(-3.72, 0, -995.95) # where he stands at the bench
const LANE := -1.95 # his side of the road
const BRIDGE := [470.0, 758.0]
const BAY := 12.0
const CITY := 1750.0 # how far along the road its towers begin
const PARK := Vector3(-7.05, 0, -93.2) # by the kerb of Merrow Street
const PARK_YAW := -0.10
const COMES := 31.0 # metres of Merrow Street he rides in on
const COMES_T := 5.2
const HOT := Color(1.0, 0.80, 0.56)

var main: Node
var bike: Bike
var where := ""
var lair := Node3D.new()
var yard := Node3D.new()
var road := Node3D.new()
var door: MeshInstance3D # the cellar's
var gate := Node3D.new() # the same door, from the yard
var cars: Array = [] # {mm, i, u, lat, v, size} coming the other way
var u := 0.0 # how far along the road he is
var v := 0.0
var gas := 0.0 # how hard the engine pulls (its sound)
var running := false
var _road_mat: ShaderMaterial
var _lair_mat: ShaderMaterial
var _halo: MultiMesh
var _u_was := 0.0
var _smooth_lean := 0.0
var _far := 900.0
var _hidden := false


func _init() -> void:
	name = "Ride"


func setup(m: Node, b: Bike) -> void:
	main = m
	bike = b
	_far = main.cam.far
	for n: Node3D in [lair, yard, road]:
		n.visible = false
		add_child(n)
	_build_lair()
	_build_yard()
	_build_road()


# ---------------------------------------------------------------- light
static func put(n: String, value: Vector4) -> void:
	RenderingServer.global_shader_parameter_set(n, value)


static func dark() -> void:
	put("ride_air", Vector4(0, 0, 0, -1))
	put("ride_beam", Vector4.ZERO)
	put("ride_key", Vector4.ZERO)
	put("ride_fill", Vector4.ZERO)


func air(col: Color, thick: float, sky: Color, fires := 0.0) -> void:
	put("ride_air", Vector4(col.r, col.g, col.b, thick))
	put("ride_sky", Vector4(sky.r, sky.g, sky.b, fires))


func key(at: Vector3, col: Color, power: float, far := false) -> void:
	put("ride_key", Vector4(at.x, at.y, at.z, power))
	put("ride_key_col", Vector4(col.r, col.g, col.b, 1.0 if far else 0.0))


func fill(at: Vector3, col: Color, power: float) -> void:
	put("ride_fill", Vector4(at.x, at.y, at.z, power))
	put("ride_fill_col", Vector4(col.r, col.g, col.b, 0.0))


## Which of the places is there: "lair", "yard", "road", or "street" (Merrow Street, in its own light), or "": over.
func go_to(n: String) -> void:
	where = n
	lair.visible = n == "lair"
	yard.visible = n == "yard"
	road.visible = n == "road"
	var away := n in ["lair", "yard", "road"]
	main.street.visible = not away
	main.traffic.visible = not away
	main.mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED if n == "lair" else SubViewport.UPDATE_ALWAYS
	main.sound.indoors(n == "lair")
	main.cam.far = 4200.0 if away else _far
	main.mirror.cam.far = main.cam.far
	match n:
		"lair":
			air(Color(0.020, 0.0165, 0.0135), 0.012, Color(0.040, 0.033, 0.028))
			key(LAIR + Vector3(-4.12, 1.90, 4.35), Color(1.0, 0.72, 0.42), 9.5)
			fill(LAIR + Vector3(-0.8, 1.3, 0.6), Color(1.0, 0.50, 0.18), 1.0)
		"yard":
			air(Color(0.021, 0.028, 0.046), 0.010, Color(0.034, 0.044, 0.070))
			key(YARD + Vector3(420, 620, 560), Color(0.42, 0.56, 0.95), 0.34, true)
			fill(YARD + Vector3(-5.2, 1.0, 1.6), Color(1.0, 0.62, 0.30), 0.0)
		"road":
			air(Color(0.020, 0.027, 0.044), 0.0052, Color(0.030, 0.038, 0.060), 1.0)
			key(Vector3(0, 0, 0), Color.BLACK, 0.0)
			fill(Vector3.ZERO, Color.BLACK, 0.0)
		_:
			dark()


# ---------------------------------------------------------------- the cellar
func _solid(mesh: Mesh, mat: Material, to: Node3D, layers := 1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = layers
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi


func _shader(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	return m


func _build_lair() -> void:
	var lib: MeshLibrary = load(DIR + "lair.res")
	_lair_mat = _shader("club")
	_lair_mat.set_shader_parameter("albedo_arr", main.street.albedo_arr)
	_lair_mat.set_shader_parameter("normal_arr", main.street.normal_arr)
	_lair_mat.set_shader_parameter("papers", load(DIR + "papers.jpg"))
	for i in 2:
		_lair_mat.set_shader_parameter("light%d" % i, load(DIR + "lair_light%d.jpg" % i))
		_lair_mat.set_shader_parameter("env%d" % i, load(DIR + "lair_env%d.jpg" % i))
	_lair_mat.set_shader_parameter("two", 1.0)
	_lair_mat.set_shader_parameter("room", Vector4(-5, 5, -1000, -989))
	_lair_mat.set_shader_parameter("high", 3.05)
	_lair_mat.set_shader_parameter("spill_map", main.street.spill_tex)
	_solid(lib.get_item_mesh(0), _lair_mat, lair, 2)
	door = _solid(lib.get_item_mesh(1), _lair_mat, lair, 2)
	_solid(lib.get_item_mesh(2), _shader("ride_flame"), lair, 2)


## The cellar: `beam` 0..1, the headlamp on its walls; `open` 0..1, its door; and the dark under him and the bike.
func room(beam: float, open: float) -> void:
	put("ride_room", Vector4(2.1 - 0.4 * beam, 2.6 * beam, 0, 0)) # (the one light comes to the other: the work lamp still burns)
	door.position.x = -open * 3.0
	var h: Vector3 = main.hero.global_position
	var b := bike.global_position
	var ahead := bike.global_basis.z
	var l := [Vector4(h.x, 0, h.z, 0.55 if main.hero.model.visible and not main.hero.posed.is_valid() else 0.0), Vector4(b.x, 0, b.z, 1.1), Vector4(b.x + ahead.x * 0.72, 0, b.z + ahead.z * 0.72, 0.9), Vector4(b.x - ahead.x * 0.70, 0, b.z - ahead.z * 0.70, 1.0)]
	while l.size() < 8:
		l.append(Vector4.ZERO)
	_lair_mat.set_shader_parameter("folk", l)


# ---------------------------------------------------------------- the shop and its yard
func _build_yard() -> void:
	var st: Node3D = main.street
	var k := Kit.new()
	var brick := Color(0.40, 0.27, 0.21)
	var trim := Color(0.30, 0.29, 0.27)
	var paint := Color(0.05, 0.10, 0.08)
	var glass := Color(0.02, 0.022, 0.026)
	# (its front looks towards +x; u runs towards -z)
	var f := Kit.Frame.new(YARD + Vector3(-7.0, 0, 4.4), Vector3.RIGHT)
	k.rect(f, 0, 8.8, 0, 9.6, 0, brick, Kit.BRICK, 0.2)
	k.box(f, -0.1, 8.9, 9.6, 10.1, -0.4, 0.35, trim, Kit.STONE, 0.2)
	k.box(f, -0.05, 8.85, 3.35, 3.60, 0, 0.22, trim, Kit.STONE, 0.2)
	for y in [4.4, 7.1]:
		for i in 3:
			var c := 1.6 + i * 2.8
			k.box(f, c - 0.62, c + 0.62, y - 0.14, y, 0, 0.14, trim, Kit.STONE, 0.2)
			k.rect(f, c - 0.55, c + 0.55, y, y + 1.65, 0.012, glass, Kit.GLASS, 0.8)
			k.box(f, c - 0.62, c + 0.62, y + 1.65, y + 1.85, 0, 0.10, trim, Kit.STONE, 0.2)
			for u_ in [c - 0.58, c, c + 0.58]:
				k.box(f, u_ - 0.03, u_ + 0.03, y, y + 1.65, 0, 0.05, paint, Kit.PAINT, 0.3)
			k.box(f, c - 0.55, c + 0.55, y + 0.80, y + 0.86, 0, 0.05, paint, Kit.PAINT, 0.3)
	# the shopfront
	k.box(f, 0.5, 8.3, 0.0, 0.62, 0, 0.16, paint, Kit.PLANKS, 0.35)
	k.box(f, 0.4, 8.4, 2.62, 3.20, 0, 0.26, paint, Kit.PAINT, 0.4)
	for u_ in [0.45, 2.55, 4.15, 6.2, 8.2]:
		k.box(f, u_, u_ + 0.14, 0, 2.62, 0, 0.18, paint, Kit.PAINT, 0.4)
	k.rect(f, 0.6, 4.2, 0.62, 2.62, 0.03, glass, Kit.GLASS, 0.9)
	k.rect(f, 6.3, 8.2, 0.62, 2.62, 0.03, glass, Kit.GLASS, 0.9)
	k.box(f, 4.55, 5.75, 0.0, 2.2, 0, 0.05, Color(0.09, 0.045, 0.03), Kit.PLANKS, 0.4)
	k.rect(f, 4.75, 5.55, 1.1, 2.0, 0.055, glass, Kit.GLASS, 0.9)
	k.box(f, 4.35, 6.0, 0.0, 0.16, 0, 0.5, trim, Kit.STONE, 0.3)
	# the wall beside it, with a door nobody knows of
	var g := Kit.Frame.new(YARD + Vector3(-7.0, 0, 13.4), Vector3.RIGHT)
	k.rect(g, 0, 2.6, 0, 4.4, 0, brick * 0.9, Kit.BRICK, 0.2)
	k.rect(g, 5.6, 9.0, 0, 4.4, 0, brick * 0.9, Kit.BRICK, 0.2)
	k.rect(g, 2.6, 5.6, 2.6, 4.4, 0, brick * 0.9, Kit.BRICK, 0.2)
	k.box(g, 0, 9.0, 4.4, 4.6, -0.3, 0.1, trim, Kit.STONE, 0.2)
	k.box(g, -0.6, 5.9, 2.66, 2.80, 0, 0.12, Color(0.10, 0.06, 0.045), Kit.RUST, 0.3)
	for u_ in [2.6, 5.6]: # the way down, black
		var s := 1.0 if u_ < 4.0 else -1.0
		var a := [g.at(u_, 0, 0), g.at(u_, 0, -6), g.at(u_, 2.6, -6), g.at(u_, 2.6, 0)]
		if s > 0.0:
			k.quad(a[1], a[0], a[3], a[2], Color(0.05, 0.045, 0.04), Kit.CONCRETE, 0.2)
		else:
			k.quad(a[0], a[1], a[2], a[3], Color(0.05, 0.045, 0.04), Kit.CONCRETE, 0.2)
	k.quad(g.at(2.6, 2.6, 0), g.at(5.6, 2.6, 0), g.at(5.6, 2.6, -6), g.at(2.6, 2.6, -6), Color(0.10, 0.09, 0.08), Kit.CONCRETE, 0.2)
	k.quad(g.at(2.6, 0.02, 0.3), g.at(5.6, 0.02, 0.3), g.at(5.6, 0.02, -6), g.at(2.6, 0.02, -6), Color(0.28, 0.27, 0.26), Kit.CONCRETE, 0.5)
	k.rect(g, 2.6, 5.6, 0, 2.6, -6, Color(0.01, 0.01, 0.01), Kit.PAINT, 0.1)
	# what else stands in this lane
	for b in [[-14.0, 8.6, 7.2, Color(0.30, 0.30, 0.31), Kit.CONCRETE], [-24.0, 9.6, 5.6, Color(0.33, 0.24, 0.20), Kit.BRICK], [24.5, 10.8, 6.8, Color(0.28, 0.25, 0.23), Kit.BRICK], [36.0, 11.0, 9.0, Color(0.24, 0.24, 0.25), Kit.CONCRETE]]:
		var q := Kit.Frame.new(YARD + Vector3(-7.0, 0, b[0] + b[1]), Vector3.RIGHT)
		k.box(q, 0, b[1], 0, b[2], -8.0, 0, b[3], b[4], 0.2)
		for i in 3:
			k.rect(q, 1.0 + i * 3.0, 2.2 + i * 3.0, b[2] - 2.6, b[2] - 1.2, 0.012, glass, Kit.GLASS, 0.8)
	k.box(f, 0, 8.8, 0, 9.6, -8.0, -0.01, brick * 0.8, Kit.BRICK, 0.2)
	for z in [-9.0, 17.5]: # poles of the dead line
		k.tube(YARD + Vector3(-5.0, 0, z), YARD + Vector3(-5.0, 8.6, z), 0.13, 0.10, 7, Color(0.16, 0.115, 0.08), Kit.PLANKS, 0.2)
		k.bar(YARD + Vector3(-6.0, 8.1, z), YARD + Vector3(-4.0, 8.1, z), 0.10, Color(0.16, 0.115, 0.08), Kit.PLANKS, 0.2)
	for x in [-5.9, -4.1]:
		for i in 6:
			var a := func(q: float) -> Vector3: return YARD + Vector3(x, 8.15 - sin(q * PI) * 0.7, lerpf(-9.0, 17.5, q))
			k.tube(a.call(i / 6.0), a.call((i + 1) / 6.0), 0.012, 0.012, 3, Color(0.03, 0.03, 0.03))
	k.commit(yard, "Shop", st.mats.city, st.mats.glow, st.mats.cards)
	# the door itself: bricks on the outside
	var d := Kit.new()
	var o := Kit.Frame.new(Vector3.ZERO, Vector3.RIGHT)
	d.box(o, 0, 3.2, 0.03, 2.68, 0.0, 0.10, brick * 0.88, Kit.BRICK, 0.2, true, true)
	for u_ in [0.5, 2.7]:
		d.box(o, u_ - 0.05, u_ + 0.05, 2.55, 2.84, 0.10, 0.14, Color(0.12, 0.07, 0.05), Kit.RUST, 0.3)
	d.commit(gate, "Gate", st.mats.city, st.mats.glow, st.mats.cards)
	gate.position = g.at(2.5, 0, 0.02)
	yard.add_child(gate)
	# the sign, and the cellar's light in a grating at the foot of the wall
	var sign := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([f.at(2.05, 2.68, 0.27), f.at(6.75, 2.68, 0.27), f.at(6.75, 3.14, 0.27), f.at(2.05, 3.14, 0.27)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([f.n, f.n, f.n, f.n])
	a[Mesh.ARRAY_TANGENT] = PackedFloat32Array([0, 0, -1, 1, 0, 0, -1, 1, 0, 0, -1, 1, 0, 0, -1, 1])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(86, 224) / 255.0, Vector2(166, 224) / 255.0, Vector2(166, 206) / 255.0, Vector2(86, 206) / 255.0])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 3, 2, 0, 2, 1])
	sign.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var sm := _shader("character")
	sm.set_shader_parameter("spill_map", st.spill_tex)
	sm.set_shader_parameter("albedo_tex", load(DIR + "papers.jpg"))
	sm.set_shader_parameter("orm_tex", main.hero.pistol._spots([Color(1.0, 0.7, 0.0)]))
	sm.set_shader_parameter("normal_tex", main.hero.pistol._spots([Color(0.5, 0.5, 1.0)]))
	for q in [["metal", -1.0], ["gloss", 0.3], ["rim", 0.0], ["lift", 0.6]]:
		sm.set_shader_parameter(q[0], q[1])
	_solid(sign, sm, yard)
	var w := SurfaceTool.new()
	w.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var u0 := 1.0 + i * 0.22
		for q in [[u0, 0.10], [u0, 0.44], [u0 + 0.17, 0.44], [u0, 0.10], [u0 + 0.17, 0.44], [u0 + 0.17, 0.10]]:
			w.set_color(Color(1.0, 0.55, 0.22, 0.22 + 0.10 * sin(i * 2.0)))
			w.set_uv(Vector2(0, i))
			w.add_vertex(f.at(q[0], q[1], 0.165))
	_solid(w.commit(), _shader("ride_flame"), yard)
	yard.add_child(_ground_strip(func(z: float) -> float: return 0.0, YARD.z - 70.0, YARD.z + 90.0, 8, func(_z: float) -> bool: return true, 34.0))
	_dome(yard)


func _dome(to: Node3D) -> void:
	var s := SphereMesh.new()
	s.radius = 3600.0
	s.height = 7200.0
	s.radial_segments = 24
	s.rings = 12
	var m: ShaderMaterial = main.street.mats.sky.duplicate()
	m.render_priority = -10
	var mi := _solid(s, m, to)
	mi.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000)


# ---------------------------------------------------------------- the road
## How far the road's middle lies to the left at `s` metres along.
static func bend(s: float) -> float:
	var on := smoothstep(-60.0, 40.0, s) * (1.0 - smoothstep(300.0, 430.0, s))
	return 13.0 * sin(s / 45.0) * on


static func yaw_at(s: float) -> float:
	return atan((bend(s + 0.5) - bend(s - 0.5)))


## A place on the road: `s` along, `lat` to the left, `y` up.
static func at(s: float, lat := 0.0, y := 0.0) -> Vector3:
	var a := yaw_at(s)
	return Vector3(bend(s) + lat * cos(a), y, ROAD + s - lat * sin(a))


## How hard it bends there, 1/m (to the left: positive).
static func turn(s: float) -> float:
	return (yaw_at(s + 2.0) - yaw_at(s - 2.0)) / 4.0


func _ground_strip(mid: Callable, z0: float, z1: float, step: float, earth: Callable, wide := 130.0) -> MeshInstance3D:
	var b := Kit.Batch.new()
	var lats := [wide, 9.0, 4.2, 0.0, -4.2, -9.0, -wide]
	var n := int((z1 - z0) / step)
	for i in n + 1:
		var z := z0 + (z1 - z0) * i / n
		var a: float = atan(float(mid.call(z + 0.5)) - float(mid.call(z - 0.5)))
		var on: bool = earth.call(z)
		for l: float in lats:
			var x: float = l if on or absf(l) < 5.0 else signf(l) * 5.0
			var y := -0.05 - 0.02 * absf(x) if absf(l) > 8.0 and on else 0.0
			b.v.append(Vector3(float(mid.call(z)) + x * cos(a), y, z - x * sin(a)))
			b.n.append(Vector3.UP)
			b.c.append(Color(1.0 if on else 0.0, 0, 0))
			b.uv.append(Vector2(x, z - z0))
	for i in n:
		for j in lats.size() - 1:
			var q := i * lats.size() + j
			var w: int = q + lats.size()
			b.ix.append_array([q, w + 1, q + 1, q, w, w + 1])
	var m := _shader("ride_road")
	m.set_shader_parameter("albedo_arr", main.street.albedo_arr)
	m.set_shader_parameter("normal_arr", main.street.normal_arr)
	m.set_shader_parameter("reflection", main.mirror.get_texture())
	m.set_shader_parameter("spill_map", main.street.spill_tex)
	var mi := _solid(b.mesh(false), m, self, 2)
	mi.get_parent().remove_child(mi)
	return mi


## The same thing many times: `places` are transforms.
func _many(k: Kit, places: Array, n: String, layers := 1) -> void:
	var hold := Node3D.new()
	var st: Node3D = main.street
	k.commit(hold, n, st.mats.city, st.mats.glow, st.mats.cards)
	for c: MeshInstance3D in hold.get_children():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = c.mesh
		mm.instance_count = places.size()
		for i in places.size():
			mm.set_instance_transform(i, places[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = n
		mi.multimesh = mm
		mi.layers = layers
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road.add_child(mi)
	hold.free()


func _build_road() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var bridge := func(z: float) -> bool: return z - ROAD < BRIDGE[0] or z - ROAD > BRIDGE[1]
	road.add_child(_ground_strip(func(z: float) -> float: return bend(z - ROAD), ROAD - 90.0, ROAD + 1100.0, 5.0, bridge))
	_road_mat = road.get_child(0).material_override
	# trees without a leaf
	var bark := Color(0.17, 0.14, 0.115)
	for kind in 3:
		var k := Kit.new()
		var h: float = [8.5, 7.0, 10.0][kind]
		var top := Vector3(r.randf_range(-0.5, 0.5), h * 0.42, r.randf_range(-0.5, 0.5))
		k.tube(Vector3(0, -0.4, 0), top, 0.24, 0.15, 6, bark, Kit.PLANKS, 0.2)
		for i in 5:
			var a := TAU * i / 5.0 + r.randf_range(-0.4, 0.4)
			var out := Vector3(cos(a), r.randf_range(0.7, 1.5), sin(a)).normalized()
			var from := (top as Vector3).lerp(Vector3(0, h * 0.25, 0), i * 0.10)
			var elbow := from + out * h * r.randf_range(0.18, 0.28)
			k.tube(from, elbow, 0.10, 0.05, 4, bark, Kit.PLANKS, 0.2)
			for j in 3:
				var way := (out + Vector3(r.randf_range(-0.8, 0.8), r.randf_range(-0.1, 0.8), r.randf_range(-0.8, 0.8))).normalized()
				var tip := elbow + way * h * r.randf_range(0.14, 0.26)
				k.tube(elbow, tip, 0.045, 0.012, 3, bark, Kit.PAINT, 0.2)
				k.tube(elbow.lerp(tip, 0.5), elbow.lerp(tip, 0.5) + (way + Vector3(r.randf_range(-1, 1), 0.4, r.randf_range(-1, 1))).normalized() * h * 0.11, 0.022, 0.006, 3, bark, Kit.PAINT, 0.2)
		var where_: Array = []
		for i in 40:
			var s := -70.0 + i * 13.2 + r.randf_range(-5, 5) + kind * 4.0
			if s > BRIDGE[0] - 22.0:
				continue
			var side := 1.0 if (i + kind) % 2 == 0 else -1.0
			var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.75, 1.15))
			where_.append(Transform3D(b, at(s, side * r.randf_range(7.6, 15.0), -0.2)))
		_many(k, where_, "Trees%d" % kind)
	# the dead line beside it
	var p := Kit.new()
	p.tube(Vector3(0, -0.3, 0), Vector3(0, 8.4, 0), 0.14, 0.10, 6, Color(0.16, 0.12, 0.085), Kit.PLANKS, 0.2)
	p.bar(Vector3(-1.0, 7.9, 0), Vector3(1.0, 7.9, 0), 0.10, Color(0.16, 0.12, 0.085), Kit.PLANKS, 0.2)
	var poles: Array = []
	for i in 14:
		var s := -60.0 + i * 37.0
		poles.append(Transform3D(Basis(Vector3.UP, yaw_at(s)), at(s, -6.6)))
	_many(p, poles, "Poles")
	# posts with a reflector, and a rail in the bends
	p = Kit.new()
	p.box(Kit.Frame.new(Vector3.ZERO, Vector3.FORWARD), -0.05, 0.05, 0, 0.95, -0.03, 0.03, Color(0.34, 0.34, 0.33), Kit.PAINT, 0.4, false, true)
	p.box(Kit.Frame.new(Vector3.ZERO, Vector3.FORWARD), -0.04, 0.04, 0.74, 0.86, 0.03, 0.036, Color(0.9, 0.35, 0.10), Kit.PAINT, 0.9, false)
	var posts: Array = []
	for i in 40:
		var s := -50.0 + i * 25.0
		if s > BRIDGE[0] - 5.0:
			continue
		for side in [-1.0, 1.0]:
			posts.append(Transform3D(Basis(Vector3.UP, yaw_at(s)), at(s, side * 4.95)))
	_many(p, posts, "Posts")
	p = Kit.new()
	var steel := Color(0.36, 0.37, 0.38)
	var fr := Kit.Frame.new(Vector3.ZERO, Vector3.LEFT)
	p.box(fr, -2.02, 2.02, 0.50, 0.60, 0, 0.05, steel, Kit.PAINT, 0.6, true, true)
	p.box(fr, -2.02, 2.02, 0.66, 0.76, 0, 0.05, steel, Kit.PAINT, 0.6, true, true)
	p.box(fr, -2.02, 2.02, 0.58, 0.68, 0, 0.015, steel * 0.7, Kit.RUST, 0.4, false, true)
	p.box(fr, -0.06, 0.06, 0, 0.74, -0.12, 0, steel * 0.6, Kit.RUST, 0.3, false, true)
	var rails: Array = []
	for i in 100:
		var s := 40.0 + i * 4.0
		for side in [-1.0, 1.0]:
			if side * turn(s) < -0.0022: # (on the outside of the bend)
				rails.append(Transform3D(Basis(Vector3.UP, yaw_at(s) + (0.0 if side > 0.0 else PI)), at(s, side * 5.5)))
	_many(p, rails, "Rails")
	# the bridge: one bay of its iron, many times; the river is only dark
	p = Kit.new()
	var iron := Color(0.13, 0.17, 0.16)
	for side in [-1.0, 1.0]:
		var x: float = side * 5.35
		p.bar(Vector3(x, 0, 0), Vector3(x, 6.6, 0), 0.34, iron, Kit.RUST, 0.35)
		p.bar(Vector3(x, 6.6, 0), Vector3(x, 6.6, BAY), 0.36, iron, Kit.RUST, 0.35)
		p.bar(Vector3(x, 0.15, 0), Vector3(x, 6.6, BAY * 0.5), 0.22, iron, Kit.RUST, 0.35)
		p.bar(Vector3(x, 6.6, BAY * 0.5), Vector3(x, 0.15, BAY), 0.22, iron, Kit.RUST, 0.35)
		p.bar(Vector3(x, 0.02, 0), Vector3(x, 0.02, BAY), 0.42, iron, Kit.RUST, 0.35)
		for y in [0.55, 1.05]:
			p.bar(Vector3(x - side * 0.22, y, 0), Vector3(x - side * 0.22, y, BAY), 0.07, steel * 0.8, Kit.PAINT, 0.5)
		for i in 4:
			p.bar(Vector3(x - side * 0.22, 0, i * 3.0), Vector3(x - side * 0.22, 1.05, i * 3.0), 0.05, steel * 0.7, Kit.PAINT, 0.5)
	p.bar(Vector3(-5.35, 6.6, 0), Vector3(5.35, 6.6, 0), 0.30, iron, Kit.RUST, 0.35)
	p.bar(Vector3(-5.35, 6.6, 0), Vector3(5.35, 6.6, BAY), 0.13, iron, Kit.RUST, 0.35)
	p.bar(Vector3(5.35, 6.6, 0), Vector3(-5.35, 6.6, BAY), 0.13, iron, Kit.RUST, 0.35)
	var bays: Array = []
	var s0: float = BRIDGE[0]
	while s0 < BRIDGE[1] - 1.0:
		bays.append(Transform3D(Basis(), at(s0)))
		s0 += BAY
	_many(p, bays, "Bridge")
	_outskirts(r)
	_city(r)
	_cars(r)
	_dome(road)


## After the bridge: walls close in, nobody has cleared anything away.
func _outskirts(r: RandomNumberGenerator) -> void:
	var st: Node3D = main.street
	var k := Kit.new()
	for side in [-1.0, 1.0]:
		var s: float = BRIDGE[1] + 14.0
		while s < 1080.0:
			var l := r.randf_range(14.0, 26.0)
			var h := r.randf_range(6.0, 15.0)
			var f := Kit.Frame.new(Vector3(side * r.randf_range(9.2, 10.4), 0, ROAD + (s if side > 0.0 else s + l)), Vector3(-side, 0, 0))
			var c: Color = [Color(0.36, 0.25, 0.20), Color(0.30, 0.30, 0.31), Color(0.33, 0.29, 0.25)][r.randi() % 3]
			var sf: int = [Kit.BRICK, Kit.CONCRETE, Kit.STUCCO][r.randi() % 3]
			k.box(f, 0, l, 0, h, -12.0, 0, c, sf, 0.2, false)
			k.box(f, -0.1, l + 0.1, h, h + 0.35, -0.3, 0.2, c * 0.8, Kit.STONE, 0.2)
			var n := int(l / 4.2)
			for i in n:
				var q := (i + 0.5) * l / n
				for y in range(1, int(h / 3.4)):
					k.rect(f, q - 0.8, q + 0.8, y * 3.4 + 0.6, y * 3.4 + 2.3, 0.012, Color(0.02, 0.022, 0.026), Kit.GLASS, 0.8)
					k.box(f, q - 0.9, q + 0.9, y * 3.4 + 0.48, y * 3.4 + 0.6, 0, 0.1, c * 0.7, Kit.STONE, 0.2)
				if r.randf() < 0.6:
					k.box(f, q - 1.2, q + 1.2, 0, 2.6, 0, 0.05, Color(0.12, 0.13, 0.13) * r.randf_range(0.6, 1.4), Kit.RUST, 0.35)
			s += l + r.randf_range(0.0, 3.0)
	# dead street lamps
	for i in 9:
		var s := BRIDGE[1] + 20.0 + i * 30.0
		var x := 6.4 if i % 2 else -6.4
		k.tube(Vector3(x, 0, ROAD + s), Vector3(x, 7.6, ROAD + s), 0.09, 0.06, 6, Color(0.09, 0.10, 0.10), Kit.PAINT, 0.5)
		k.bar(Vector3(x, 7.6, ROAD + s), Vector3(x * 0.74, 7.9, ROAD + s), 0.08, Color(0.09, 0.10, 0.10), Kit.PAINT, 0.5)
	for q in 26: # rubbish along the walls
		var p := Vector3((1.0 if q % 2 else -1.0) * r.randf_range(6.6, 8.4), 0, ROAD + r.randf_range(BRIDGE[1] + 10.0, 1060.0))
		var f := Kit.Frame.new(p, Vector3(sin(q * 1.7), 0, cos(q * 1.7)))
		var w := r.randf_range(0.2, 0.55)
		k.box(f, -w, w, 0, w * r.randf_range(0.6, 1.8), -w, w, Color(0.22, 0.18, 0.13) * r.randf_range(0.5, 1.2), Kit.PLANKS if q % 3 else Kit.PAINT, 0.3, false, true)
	k.commit(road, "Outskirts", st.mats.city, st.mats.glow, st.mats.cards)


## Harrow Point: nothing but its outline.
func _city(r: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, deep: float) -> void:
		for q in [a, b, c]:
			st.set_color(Color(deep, 0, 0))
			st.add_vertex(q)
	var box := func(x: float, w: float, h: float, z: float, deep: float) -> void:
		tri.call(Vector3(x - w, -30, z), Vector3(x + w, -30, z), Vector3(x + w, h, z), deep)
		tri.call(Vector3(x - w, -30, z), Vector3(x + w, h, z), Vector3(x - w, h, z), deep)
	for row in 3:
		var z := ROAD + CITY - 120.0 + row * 130.0
		var deep: float = [0.0, 0.20, 0.42][row]
		var x := -2400.0
		while x < 2400.0:
			var w := r.randf_range(9.0, 30.0)
			var mid := exp(-pow(x / 340.0, 2.0))
			var h := r.randf_range(14.0, 42.0) + mid * r.randf_range(10.0, 120.0 + row * 62.0)
			box.call(x, w, h, z, deep)
			if h > 70.0 and r.randf() < 0.7: # steps, masts, tanks on the roofs
				box.call(x + w * 0.1, w * 0.6, h + r.randf_range(8.0, 20.0), z, deep)
				if r.randf() < 0.5:
					box.call(x + w * 0.1, 0.8, h + r.randf_range(30.0, 52.0), z, deep)
			x += w * 2.0 + r.randf_range(-6.0, 16.0)
	# the cathedral, on its hill
	var c := Vector3(-215.0, 0, ROAD + CITY - 128.0)
	box.call(c.x, 34.0, 62.0, c.z, 0.0)
	tri.call(c + Vector3(-34, 62, 0), c + Vector3(34, 62, 0), c + Vector3(0, 96, 0), 0.0)
	for s in [-1.0, 1.0]:
		box.call(c.x + s * 40.0, 10.0, 96.0, c.z, 0.0)
		tri.call(c + Vector3(s * 40.0 - 11.5, 96, 0), c + Vector3(s * 40.0 + 11.5, 96, 0), c + Vector3(s * 40.0, 172, 0), 0.0)
		for q in [-9.0, 9.0]:
			tri.call(c + Vector3(s * 40.0 + q - 2, 96, 0), c + Vector3(s * 40.0 + q + 2, 96, 0), c + Vector3(s * 40.0 + q, 113, 0), 0.0)
	# the river, far below: only that it is dark
	for q in [Vector3(-2400, -13, ROAD + BRIDGE[0] - 8.0), Vector3(-2400, -13, ROAD + CITY - 118.0), Vector3(2400, -13, ROAD + CITY - 118.0), Vector3(-2400, -13, ROAD + BRIDGE[0] - 8.0), Vector3(2400, -13, ROAD + CITY - 118.0), Vector3(2400, -13, ROAD + BRIDGE[0] - 8.0)]:
		st.set_color(Color.BLACK)
		st.add_vertex(q)
	_solid(st.commit(), _shader("ride_far"), road)


func _cars(r: RandomNumberGenerator) -> void:
	var st: Node3D = main.street
	for kind in ["sedan70", "pickup70"]:
		var mesh: Mesh = load("res://assets/vehicles/%s.res" % kind)
		var bb := mesh.get_aabb()
		var want: Vector3 = st.WS.SEDAN if kind == "sedan70" else st.WS.PICKUP
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = 5
		var b := Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(want.y / bb.size.x, want.z / bb.size.y, want.x / bb.size.z))
		for i in 5:
			mm.set_instance_color(i, [Color(0.05, 0.06, 0.09), Color(0.16, 0.15, 0.13), Color(0.10, 0.02, 0.018), Color(0.03, 0.05, 0.04), Color(0.12, 0.10, 0.06)][(i * 2 + cars.size()) % 5])
			cars.append({"mm": mm, "i": i, "b": b, "s": 0.0, "lat": 2.0, "v": 0.0, "long": want.x, "wide": want.y, "high": 0.68 if kind == "sedan70" else 0.88})
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = st.mats[kind]
		mi.custom_aabb = AABB(Vector3(-60, -5, ROAD - 100), Vector3(120, 20, 1400))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road.add_child(mi)
	_halo = MultiMesh.new()
	_halo.transform_format = MultiMesh.TRANSFORM_3D
	_halo.use_colors = true
	_halo.use_custom_data = true
	_halo.mesh = QuadMesh.new()
	_halo.instance_count = cars.size() * 2 + 7
	for i in 7: # what burns over there
		var x: float = [-420.0, -160.0, -60.0, 95.0, 180.0, 330.0, 560.0][i]
		_halo.set_instance_transform(i, Transform3D(Basis(), Vector3(x, 14.0 + 8.0 * (i % 3), ROAD + CITY - 135.0)))
		_halo.set_instance_color(i, Color.BLACK)
		_halo.set_instance_custom_data(i, Color(80.0 + 45.0 * (i % 3), 0, 0, 0))
	var hi := MultiMeshInstance3D.new()
	hi.multimesh = _halo
	hi.material_override = main.street.mats.halo
	hi.custom_aabb = AABB(Vector3(-900, -50, ROAD - 100), Vector3(1800, 400, 2200))
	hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road.add_child(hi)
	line_up([], 0.0)


## Who comes the other way: how far along each is now, and how fast they all come.
func line_up(places: Array, pace: float) -> void:
	for i in cars.size():
		cars[i].s = places[i] if i < places.size() else -9999.0
		cars[i].v = pace
	_drive(0.0)


func _drive(delta: float) -> void:
	var haze := exp((ROAD + CITY - 135.0 - main.cam.global_position.z) * 0.0075) # (halo.gdshader takes that much away)
	for i in 7:
		_halo.set_instance_color(i, Color(1.0 * haze, 0.36 * haze, 0.09 * haze, 0.75 + 0.2 * sin(u * 0.11 + i * 2.0)))
	for i in cars.size():
		var c: Dictionary = cars[i]
		if c.s > -9000.0:
			c.s -= c.v * delta
		var a := yaw_at(c.s) if c.s > -9000.0 else 0.0
		var o := at(c.s, c.lat) if c.s > -9000.0 else Vector3(0, -500, ROAD)
		c.mm.set_instance_transform(c.i, Transform3D(Basis(Vector3.UP, a) * c.b, o))
		for j in 2:
			var n := 7 + i * 2 + j
			var l := o + Basis(Vector3.UP, a) * Vector3((j * 2 - 1) * (c.wide * 0.5 - 0.27), c.high, -c.long * 0.5 - 0.12)
			_halo.set_instance_transform(n, Transform3D(Basis(), l))
			var near: float = main.cam.global_position.distance_to(l)
			_halo.set_instance_color(n, Color(1.0, 0.86, 0.62) * (1.5 * exp(near * 0.0045) if l.z > main.cam.global_position.z - 1.0 else 0.0))
			_halo.set_instance_custom_data(n, Color(2.4 + near * 0.012, 0, 0, 0))


# ---------------------------------------------------------------- riding
## Starts him at `s` metres along, at `pace` m/s.
func set_off(s: float, pace: float) -> void:
	u = s
	v = pace
	_smooth_lean = clampf(-turn(s) * v * v / 9.81, -0.5, 0.5)
	bike.speed = pace
	bike.down = 0.0
	bike.planted = 0.0
	bike.kick = 0.0
	bike.hang = 1.0
	bike.close = 1.0
	bike.hand_off = 0.0
	_place()


func _place() -> void:
	bike.global_position = at(u, LANE)
	bike.yaw = yaw_at(u)
	# (a turn to the left, +, is leant into on the left)
	bike.lean = -_smooth_lean
	bike.steer = turn(u) * 1.45 * 1.2


## On along the road. `more`: m/s gained in a second.
func roll(delta: float, more := 0.0) -> void:
	v += more * delta
	u += v * delta * cos(yaw_at(u))
	_smooth_lean = lerpf(_smooth_lean, clampf(-turn(u + v * 0.25) * v * v / 9.81, -0.55, 0.55), 1.0 - exp(-delta * 5.0))
	bike.speed = v
	bike.shake = 0.5
	gas = 0.6 + clampf(more * 0.12, -0.3, 0.4)
	_place()
	bike.go(delta)
	_drive(delta)
	var b := bike.global_position
	var n := bike.global_basis.z
	_road_mat.set_shader_parameter("under", [Vector4(b.x, 0, b.z, 0.7), Vector4(b.x + n.x * 0.7, 0, b.z + n.z * 0.7, 0.7), Vector4(b.x - n.x * 0.7, 0, b.z - n.z * 0.7, 0.7), Vector4.ZERO])


## A place beside him that goes with him: metres to his left, up, and ahead.
func by(left: float, up: float, ahead: float) -> Vector3:
	var a := bike.yaw
	return bike.global_position + Vector3(left * cos(a) + ahead * sin(a), up, -left * sin(a) + ahead * cos(a))


## Merrow Street: `t` seconds after he has come round the corner, he is here and that fast.
func come_in(t: float, delta: float) -> void:
	var f := clampf(t / COMES_T, 0.0, 1.0)
	var way := COMES * (1.0 - (1.0 - f) * (1.0 - f))
	v = 2.0 * COMES / COMES_T * (1.0 - f)
	var place := func(d: float) -> Vector3:
		var z: float = PARK.z - COMES + d
		return Vector3(lerpf(-1.95, PARK.x, smoothstep(PARK.z - 13.5, PARK.z + 0.6, z)), 0, z)
	var p: Vector3 = place.call(way)
	var q: Vector3 = place.call(way + 0.2)
	var was := bike.yaw
	bike.global_position = p
	bike.yaw = lerpf(atan2(q.x - p.x, q.z - p.z), PARK_YAW, smoothstep(0.86, 1.0, f))
	bike.steer = clampf((bike.yaw - was) / maxf(v * delta, 0.004) * 1.4, -0.35, 0.35) if delta > 0.0 else 0.0
	bike.lean = lerpf(clampf((bike.yaw - was) / maxf(delta, 0.001) * v / 9.81, -0.3, 0.3), 0.03, smoothstep(0.7, 1.0, f)) if delta > 0.0 else 0.0
	bike.planted = smoothstep(0.80, 0.96, f)
	bike.hang = 1.0 - 0.8 * smoothstep(0.3, 1.0, f)
	bike.speed = v
	bike.shake = 0.5 + 0.5 * f
	gas = 0.45 * (1.0 - f)
	bike.go(delta)


# ---------------------------------------------------------------- its sound
func hear(_delta: float) -> void:
	var s: Node = main.sound
	var fast := clampf(v / 22.0, 0.0, 1.2) if where != "lair" else 0.0
	if not running:
		for n in ["bike_idle", "bike_run", "bike_wind"]:
			s.loop(n, 0.0)
	else:
		s.loop("bike_idle", maxf(1.0 - fast * 1.8, 0.0) * 0.9, 1.0 + gas * 0.4)
		s.loop("bike_run", minf(fast * 1.6, 1.0) * (0.55 + 0.45 * gas), 0.62 + 0.42 * fast + 0.10 * gas)
		s.loop("bike_wind", fast * fast * 0.9, 0.8 + 0.3 * fast)
	s.loop("lair_clocks", 0.8 if where == "lair" and not running else 0.0)


func quiet() -> void:
	running = false
	for n in ["bike_idle", "bike_run", "bike_wind", "lair_clocks"]:
		main.sound.loop(n, 0.0)


## Over: the street is there again, in its own light, and none of this.
func close() -> void:
	quiet()
	go_to("")
	queue_free()


## Out of the hidden door and into the lane: `d` metres on from the dark of the ramp.
func come_out(d: float, delta: float, pace: float) -> void:
	const R := 4.65
	var o := YARD + Vector3(-6.6, 0, 9.3)
	var straight := 6.0
	var arc := R * PI * 0.5
	v = pace
	var a := clampf((d - straight) / arc, 0.0, 1.0) * PI * 0.5
	var p := o + Vector3(minf(d - straight, 0.0), 0, 0) + Vector3(sin(a) * R, 0, R - cos(a) * R) + Vector3(0, 0, maxf(d - straight - arc, 0.0))
	bike.global_position = p
	bike.yaw = PI * 0.5 - a
	var bent := smoothstep(0.0, 1.6, d - straight + 0.8) * (1.0 - smoothstep(0.0, 1.8, d - straight - arc + 0.9))
	bike.lean = -0.42 * bent
	bike.steer = -0.24 * bent
	bike.speed = pace
	bike.shake = 0.8
	gas = 0.8
	bike.go(delta)
