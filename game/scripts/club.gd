extends Node3D
## The Lantern, inside: the rooms made by tools/club (geometry and light worked out beforehand), what one bumps into,
## doors, the lamps over the dance floor, and the ground it all stands on for path-finding. It stands at z 300 and
## beyond, far from the street, every floor at y 0; street.gd, the shaders and way.gd need to know no more than that.
## Built the first time somebody goes there. Only the rooms one can see into are drawn.

const Plan = preload("res://scripts/club_plan.gd")
const Way = preload("res://scripts/way.gd")
const Kit = preload("res://scripts/mesh_kit.gd")
const Pistol = preload("res://scripts/pistol.gd")

const FROM := Vector2(-28, 299)
const TO := Vector2(30, 357)
const BPM := 124.0
## name -> [x, z (its middle), width, way it faces (degrees: 0 along x), height, the two rooms, kind]
const DOORS := {
	"street": [0.0, 299.9, 1.9, 0.0, 2.13, "hall", "", "double"],
	"main": [0.0, 310.2, 1.9, 0.0, 2.3, "hall", "floor", "double"],
	"staff": [-11.2, 327.2, 1.0, 90.0, 2.13, "floor", "corridor", "single"],
	"dressing": [-14.5, 325.9, 1.0, 90.0, 2.13, "corridor", "dressing", "single"],
	"kitchen": [-14.5, 317.75, 1.1, 90.0, 2.13, "corridor", "kitchen", "single"],
	"cold": [-23.5, 318.3, 1.4, 90.0, 2.2, "kitchen", "", "steel"],
	"lift": [-12.85, 310.85, 1.4, 0.0, 2.13, "corridor", "", "lift"],
	"lift_office": [24.55, 306.7, 1.4, 90.0, 2.13, "office", "", "lift"],
	"lift_cellar": [21.5, 317.85, 1.4, 0.0, 2.13, "cellar", "", "lift"],
	"gate": [21.5, 338.0, 3.6, 0.0, 3.2, "cellar", "", "gate"],
}
const BEAMS := [Vector3(-5.6, 5.3, 315.2), Vector3(5.6, 5.3, 315.2), Vector3(-5.6, 5.3, 322.8), Vector3(5.6, 5.3, 322.8)]
const BEAM_COLS := [Color(1.0, 0.10, 0.25), Color(0.45, 0.15, 1.0), Color(0.15, 0.35, 1.0), Color(1.0, 0.20, 0.55)]

var rooms := {} # name -> {mesh, solid (material), box}
var doors := {} # name -> {leaves, shape, at (0 shut .. 1 open), to, rooms}
var body := StaticBody3D.new()
var props := StaticBody3D.new()
var way := Way.new()
var spill: Texture2D
var energy := 1.0 # how hard the music goes, 0 to 1
var beat := 0.0
var main_light := Vector2(1, 0) # the big room's two states (street_light.gdshaderinc)
var back_light := Vector2(1, 0)
var cellar_dark := 0.0
var spin := 1.0 # the lamps over the floor: how fast they swing
var bright := 1.0 # and how bright they are
var point_all = null # they all look at this place (Vector3), or go their own ways
var built := false
var _cones: Array = []
var _ways: Array = [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN]
var _stuffs := {}


func _init() -> void:
	name = "Club"
	visible = false


static func mark(room: String, n: String) -> Vector3:
	return Plan.ROOMS[room].marks[n]


func build(spill_tex: Texture2D) -> void:
	if built:
		return
	built = true
	spill = spill_tex
	body.name = "Walls"
	body.collision_layer = 1
	add_child(body)
	props.name = "Props"
	props.collision_layer = 2
	add_child(props)
	var lib: MeshLibrary = load("res://assets/club/rooms.res")
	for i in lib.get_item_list():
		var n := lib.get_item_name(i)
		var p: Dictionary = Plan.ROOMS[n]
		var mi := MeshInstance3D.new()
		mi.name = n.capitalize()
		mi.mesh = lib.get_item_mesh(i)
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/club.gdshader")
		m.set_shader_parameter("albedo_arr", load("res://assets/textures/surfaces_albedo.jpg"))
		m.set_shader_parameter("normal_arr", load("res://assets/textures/surfaces_normal.jpg"))
		for k in (2 if p.two else 1):
			m.set_shader_parameter("light%d" % k, load("res://assets/club/%s_light%d.jpg" % [n, k]))
			m.set_shader_parameter("env%d" % k, load("res://assets/club/%s_env%d.jpg" % [n, k]))
		m.set_shader_parameter("two", 1.0 if p.two else 0.0)
		m.set_shader_parameter("room", Vector4(p.box[0], p.box[1], p.box[2], p.box[3]))
		m.set_shader_parameter("high", float(p.box[4]))
		var g := ShaderMaterial.new()
		g.shader = load("res://shaders/club_glow.gdshader")
		g.set_shader_parameter("atlas", load("res://assets/club/club_pics.png"))
		mi.set_surface_override_material(0, m)
		mi.set_surface_override_material(1, g)
		add_child(mi)
		rooms[n] = {"mesh": mi, "solid": m, "box": p.box}
		for c in p.cols:
			_block(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]), c[6], int(c[7]))
	way.build_in(FROM, TO, [body, props])
	for n in DOORS:
		_door(n, DOORS[n])
	_make_cones()
	set_solid(false)


func _block(at: Vector3, size: Vector3, yaw: float, layer: int) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at
	c.rotation.y = yaw
	(body if layer == 1 else props).add_child(c)
	return c


## Whether it is there to bump into (it is not while he is out on the street).
func set_solid(yes: bool) -> void:
	body.collision_layer = 1 if yes else 0
	props.collision_layer = 2 if yes else 0


# ---------------------------------------------------------------- doors
## Plain stuff for things that move: lit as people are.
func stuff(col: Color, rough := 0.5, metal := 0.0) -> ShaderMaterial:
	var k := "%s %.2f %.2f" % [col, rough, metal]
	if not _stuffs.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/character.gdshader")
		m.set_shader_parameter("spill_map", spill)
		for q in [["albedo_tex", col], ["orm_tex", Color(1.0, rough, metal)], ["normal_tex", Color(0.5, 0.5, 1.0)]]:
			var im := Image.create(2, 2, false, Image.FORMAT_RGB8)
			im.fill(q[1])
			m.set_shader_parameter(q[0], ImageTexture.create_from_image(im))
		for q in [["metal", -1.0], ["gloss", 1.0 - rough], ["rim", 0.6]]:
			m.set_shader_parameter(q[0], q[1])
		_stuffs[k] = m
	return _stuffs[k]


func _part(to: Node3D, size: Vector3, at: Vector3, mat: ShaderMaterial) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = at
	m.material_override = mat
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)
	return m


func _door(n: String, d: Array) -> void:
	var hold := Node3D.new()
	hold.name = "Door" + n.capitalize().replace(" ", "")
	hold.position = Vector3(d[0], 0, d[1])
	hold.rotation.y = deg_to_rad(d[3])
	add_child(hold)
	var w: float = d[2]
	var h: float = d[4]
	var leaves := []
	var wood := stuff(Color(0.20, 0.045, 0.035), 0.35)
	var brass := stuff(Color(0.75, 0.60, 0.36), 0.25, 0.9)
	var steel := stuff(Color(0.42, 0.43, 0.44), 0.35, 0.7)
	var paint := stuff(Color(0.22, 0.28, 0.26), 0.5)
	for s in ([-1.0, 1.0] if d[7] in ["double", "lift", "gate"] else [-1.0]):
		var leaf := Node3D.new()
		var lw := w * 0.5 if d[7] in ["double", "lift", "gate"] else w
		leaf.position.x = s * w * 0.5
		hold.add_child(leaf)
		var mid := Vector3(-s * lw * 0.5, h * 0.5, 0)
		match d[7]:
			"gate":
				var k := Kit.new()
				var iron := Color(0.12, 0.10, 0.09)
				for i in 9:
					var x: float = -s * lw * (i + 0.5) / 9.0
					k.tube(Vector3(x, 0.05, 0), Vector3(x, h - 0.75 + 0.6 * sin((absf(x)) / lw * PI * 0.5), 0), 0.018, 0.018, 5, iron, Kit.PAINT, 0.5)
				for y in [0.12, 1.1, 2.2]:
					k.tube(Vector3(0, y, 0), Vector3(-s * lw, y, 0), 0.026, 0.026, 5, iron, Kit.PAINT, 0.5)
				var hold2 := Node3D.new()
				k.commit(hold2, "Bars", stuff(Color(0.24, 0.20, 0.18), 0.5, 0.5), null, null)
				var mi: MeshInstance3D = hold2.get_child(0)
				hold2.remove_child(mi)
				hold2.free()
				mi.layers = 2
				leaf.add_child(mi)
			"lift":
				_part(leaf, Vector3(lw - 0.01, h, 0.04), mid, steel)
				for i in 3:
					_part(leaf, Vector3(0.012, h, 0.05), mid + Vector3((i - 1) * lw * 0.28, 0, 0), brass)
			_:
				var skin: ShaderMaterial = {"double": wood, "single": paint, "steel": steel}[d[7]]
				_part(leaf, Vector3(lw - 0.02, h - 0.01, 0.055), mid, skin)
				for y in ([0.55, 1.55] if d[7] != "steel" else [1.1]):
					for f in [-1.0, 1.0]:
						_part(leaf, Vector3(lw - 0.26, 0.72 if d[7] != "steel" else 1.8, 0.012), Vector3(mid.x, y, f * 0.030), skin)
				for f in [-1.0, 1.0]:
					_part(leaf, Vector3(0.03, 0.45 if d[7] != "steel" else 0.12, 0.03), Vector3(-s * (lw - 0.09), 1.05, f * 0.075), brass if d[7] == "double" else steel)
		leaves.append(leaf)
	var turned: bool = absf(d[3]) > 45.0
	var shape := _block(Vector3(d[0], h * 0.5, d[1]), Vector3(0.3, h, w) if turned else Vector3(w, h, 0.3), 0.0, 1)
	doors[n] = {"leaves": leaves, "shape": shape, "at": 0.0, "to": 0.0, "speed": 1.2, "way": 1.0, "kind": d[7], "w": w, "rooms": [d[5], d[6]], "pos": Vector3(d[0], 0, d[1])}
	way.shut(shape, true)


## Swings a door open (1) or shut (0) over `secs`; `towards`: 1 or -1, which side it swings to. 0 seconds: at once.
func door(n: String, to: float, secs := 0.8, towards := 1.0) -> void:
	var d: Dictionary = doors[n]
	var was: float = d.to
	d.to = to
	d.speed = 1.0 / maxf(secs, 0.001)
	if d.at < 0.01:
		d.way = towards
	if secs <= 0.0:
		d.at = to
	if (to > 0.5) != (was > 0.5):
		if d.kind == "lift": # (nothing behind them: they let him in only while a film takes him there)
			d.shape.disabled = to > 0.5 and secs > 0.0
			_swing(d)
			return
		d.shape.disabled = to > 0.5
		way.shut(d.shape, to <= 0.5)
		if to > 0.5: # (what stood round it is still there)
			for c in body.get_children() + props.get_children():
				if c is CollisionShape3D and not c.disabled and c.position.distance_to(d.pos) < 14.0:
					way.shut(c, true)
	_swing(d)


func is_open(n: String) -> bool:
	return doors[n].to > 0.5


func _swing(d: Dictionary) -> void:
	var a: float = d.at
	a = a * a * (3.0 - 2.0 * a)
	for i in d.leaves.size():
		var s := -1.0 if i == 0 else 1.0
		var l: Node3D = d.leaves[i]
		if d.kind == "lift":
			l.position.x = s * d.w * (0.5 + 0.46 * a)
		else:
			l.rotation.y = s * d.way * a * (1.75 if d.kind == "gate" else 1.6)


# ---------------------------------------------------------------- the lamps over the floor
func _make_cones() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		for q in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]:
			var r: float = 0.10 + 1.30 * q[1]
			st.set_uv(Vector2(q[0] / TAU, q[1]))
			st.set_normal(Vector3(cos(q[0]), sin(q[0]), 0))
			st.add_vertex(Vector3(cos(q[0]) * r, sin(q[0]) * r, -7.5 * q[1]))
	var mesh := st.commit()
	for i in 4:
		var c := MeshInstance3D.new()
		c.mesh = mesh
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/club_beam.gdshader")
		m.set_shader_parameter("col", BEAM_COLS[i])
		m.render_priority = 1
		c.material_override = m
		c.position = BEAMS[i]
		c.layers = 2
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
		_cones.append(c)


# ---------------------------------------------------------------- every frame while he is inside
func room_of(p: Vector3) -> String:
	for n in rooms:
		var b: Array = rooms[n].box
		if p.x > b[0] - 0.25 and p.x < b[1] + 0.25 and p.z > b[2] - 0.25 and p.z < b[3] + 0.25:
			return n
	if p.x > 19.0 and p.x < 24.0 and p.z > 337.0:
		return "cellar"
	return "kitchen" if p.x < -23.0 else ""


func update(delta: float, him: Vector3, eye: Vector3, folk: Array) -> void:
	beat += delta * BPM / 60.0 * (1.0 if energy > 0.01 else 0.0)
	for n in doors:
		var d: Dictionary = doors[n]
		if d.at != d.to:
			d.at = move_toward(d.at, d.to, delta * d.speed)
			_swing(d)
	var seen := {room_of(him): true, room_of(eye): true}
	for n in doors:
		var d: Dictionary = doors[n]
		if d.at > 0.02 and d.rooms[1] != "" and (seen.has(d.rooms[0]) or seen.has(d.rooms[1])):
			seen[d.rooms[0]] = true
			seen[d.rooms[1]] = true
	for n in rooms:
		rooms[n].mesh.visible = seen.has(n)
	var big: bool = rooms.floor.mesh.visible
	var t := beat * 0.5
	for i in 4:
		var aim := Vector3(sin(t * 0.55 * spin + i * 1.7) * 5.2, 0.0, 319.0 + cos(t * 0.41 * spin + i * 2.4) * 4.6)
		if point_all != null:
			aim = point_all
		var w: Vector3 = (aim - BEAMS[i]).normalized()
		_ways[i] = (_ways[i] as Vector3).lerp(w, 1.0 - exp(-delta * 3.0)).normalized()
		var b: float = bright * (0.7 + 0.5 * exp(-fposmod(beat + i * 0.5, 2.0) * 1.6) * energy)
		RenderingServer.global_shader_parameter_set("beam%d" % i, Vector4(_ways[i].x, _ways[i].y, _ways[i].z, b))
		_cones[i].visible = big and b > 0.02
		if _cones[i].visible:
			_cones[i].basis = Basis.looking_at(_ways[i], Vector3.RIGHT)
			_cones[i].material_override.set_shader_parameter("power", b)
	RenderingServer.global_shader_parameter_set("club_main", Vector4(main_light.x, main_light.y, energy, fmod(beat, 256.0)))
	RenderingServer.global_shader_parameter_set("club_back", Vector4(back_light.x, back_light.y, cellar_dark, 0))
	var l := []
	for f in folk:
		if l.size() < 8:
			l.append(f)
	while l.size() < 8:
		l.append(Vector4(0, 0, 0, 0))
	for n in rooms:
		if rooms[n].mesh.visible:
			rooms[n].solid.set_shader_parameter("folk", l)
