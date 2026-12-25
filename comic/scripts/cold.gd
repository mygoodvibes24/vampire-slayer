extends "res://scripts/indoors.gd"
## Behind the staff door of The Lantern (make/cold/cold.py): the kitchen, the cold room with five coffins of steel, and the lift
## down. It stands far from the street and is a place like it (place.gd); what happens in it is cold_fight.gd.
## He walks in along +Z, his left is +X; z = 0 is the cold room's side of the wall between it and the kitchen.
## No light here is a real one: how far each lamp is lit, the dark and the sparks of a blow are numbers for the shaders.

const Plan = preload("res://scripts/cold_plan.gd")

const AT := Vector3(550, 0, 0)
const START := Vector3(1.7, 0, -8.7) # (all of these from AT) where he stands when the staff door has shut behind him
const FIELD := Rect2(-5, -11.3, 10, 22.8)
const PULLED := 1.05 # radians the switch's handle stands up, and then down

var mat := ShaderMaterial.new()
var lamp_mat := ShaderMaterial.new()
var cone_mat := ShaderMaterial.new()
var kitchen: MeshInstance3D
var room: MeshInstance3D
var lift: MeshInstance3D
var door: MeshInstance3D
var lever: MeshInstance3D
var gates: Array[MeshInstance3D] = []
var lamps: MultiMeshInstance3D
var cones: MultiMeshInstance3D
var tubes := Vector3.ZERO # how far each is lit, 0..1: the kitchen's, from the staff door on
var lit := Vector3.ZERO # and the cold room's lamps
var cage := 0.0 # and the lift's
var night := 0.0 # 1: all of it is out
var flash := 0.0 # the sparks of a blow
var flash_at := Vector3.ZERO
var open := 0.0 # the cold room's door, 0..1
var gate_open := 0.0
var _shut_door: CollisionShape3D
var _shut_gate: CollisionShape3D
var _inks: Array = []
var his := 0 # how many of them, from the first, are he
var _shown_night := -1.0
const ROW := 3.88 # metres to his left: from here on stand the coffins


## `p` as it lies in here, in the world, and the other way round.
static func out(p: Vector3) -> Vector3:
	return AT + p


static func within(p: Vector3) -> Vector3:
	return p - AT


func build() -> void:
	name = "Cold"
	position = AT
	spot = AT
	bounds = FIELD
	ground_of_it = Plan.AREA
	var paint: Texture2D = load("res://assets/street/paint.png")
	mat.shader = load("res://shaders/cold.gdshader")
	ground = ShaderMaterial.new()
	ground.shader = load("res://shaders/cold_floor.gdshader")
	lamp_mat.shader = load("res://shaders/cold_lamp.gdshader")
	cone_mat.shader = load("res://shaders/cold_cone.gdshader")
	for m in _mats():
		m.set_shader_parameter("at", AT)
		m.set_shader_parameter("paint", paint)
	var all: Node3D = load("res://assets/cold/cold.glb").instantiate()
	add_child(all)
	for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kitchen = all.find_child("Kitchen", true, false)
	room = all.find_child("Room", true, false)
	lift = all.find_child("Lift", true, false)
	door = all.find_child("Door", true, false)
	lever = all.find_child("Lever", true, false)
	lever.position = Plan.SWITCH
	(all.find_child("Floor", true, false) as MeshInstance3D).material_override = ground
	var g: MeshInstance3D = all.find_child("Gate", true, false)
	var other := g.duplicate() as MeshInstance3D
	g.get_parent().add_child(other)
	gates = [g, other]
	g.position = Plan.GATE - Vector3(Plan.GATE_WIDE * 0.5, 0, 0)
	other.position = Plan.GATE + Vector3(Plan.GATE_WIDE * 0.5, 0, 0)
	other.rotation.y = PI
	var l: MeshInstance3D = all.find_child("Lamp", true, false)
	lamps = _three(l.mesh, lamp_mat)
	l.free()
	cones = _three(_cone(), cone_mat)
	_solids(Plan.SOLID)
	_shut_door = _box(walls, Plan.DOOR + Vector3(0, Plan.DOOR_HIGH * 0.5, 0.15), Vector3(Plan.DOOR_WIDE, Plan.DOOR_HIGH, 0.3))
	_shut_gate = _box(rails, Plan.GATE + Vector3(0, 2.0, 0), Vector3(Plan.GATE_WIDE, 4.0, 0.16))
	open_door(0.0)
	open_gate(0.0)
	pull(0.0)
	visible = false


func _mats() -> Array:
	return [mat, ground, lamp_mat, cone_mat]


func _three(mesh: Mesh, m: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = Plan.LAMPS.size()
	for i in Plan.LAMPS.size():
		mm.set_instance_transform(i, Transform3D(Basis(), Plan.LAMPS[i]))
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = m
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	return o


## The light under a lamp, down to the floor.
func _cone() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for i in n:
		for q in [[i, 0.0], [i + 1, 1.0], [i + 1, 0.0], [i, 0.0], [i, 1.0], [i + 1, 1.0]]:
			var d := Vector3(cos(TAU * q[0] / n), 0, sin(TAU * q[0] / n))
			st.set_normal(d)
			st.add_vertex(d * lerpf(0.27, 1.75, q[1]) - Vector3.UP * q[1] * Plan.LAMPS[0].y)
	return st.commit()


# ---------------------------------------------------------------- what moves
## The cold room's door slides aside, to his left.
func open_door(k: float) -> void:
	open = k
	door.position = Plan.DOOR + Vector3(smoothstep(0.0, 1.0, k) * (Plan.DOOR_WIDE + 0.02), 0, 0)
	_block(_shut_door, k < 0.7)


## The two halves of the gate fold up to their posts.
func open_gate(k: float) -> void:
	gate_open = k
	for g in gates:
		g.scale = Vector3(lerpf(1.0, 0.14, smoothstep(0.0, 1.0, k)), 1, 1)
	_block(_shut_gate, k < 0.7)


func _block(c: CollisionShape3D, yes: bool) -> void:
	if c == null or c.disabled != yes:
		return
	c.disabled = not yes
	if way != null:
		way.shut(c, yes)


## The switch's handle: 0 up, 1 down.
func pull(k: float) -> void:
	lever.rotation.x = lerpf(-0.45, -PULLED * 2.0 - 0.45, k)


## Where his hand takes hold of it.
func handle() -> Vector3:
	return lever.global_transform * Vector3(0, 0.20, -0.03)


## Their edge lights: the lamps' cold white on both sides; and who wears them, for the dark.
func light(who: Array, yes := true) -> void:
	_inks = who if yes else []
	for m: ShaderMaterial in who:
		for k in [["red_dir", Vector3(-0.75, 0.55, 0.30)], ["blue_dir", Vector3(0.80, 0.50, -0.20)], ["red", Color(0.50, 0.60, 0.68)], ["blue", Color(0.52, 0.66, 0.78)]]:
			m.set_shader_parameter(k[0], k[1] if yes else null)
		if not yes:
			m.set_shader_parameter("night", null)
	_shown_night = -1.0


## How near the lens the coffins are not drawn, when it has to stand among them because he has his back to one.
func opened() -> float:
	var eye := get_viewport().get_camera_3d() if visible else null
	return 1.75 * smoothstep(ROW - 0.12, ROW + 0.05, within(eye.global_position).x) if eye != null else 0.0


## (in the dark a thin red edge shows them; he keeps his own)
func tick(delta: float, _hero: Node3D) -> void:
	flash = move_toward(flash, 0.0, delta * 4.5)
	kitchen.visible = open > 0.0 or not ringed and _hero.global_position.z < AT.z + 0.1
	cones.visible = night < 1.0 and lit != Vector3.ZERO
	for m in _mats():
		for k in [["tubes", tubes], ["lamps", lit], ["cage", cage], ["night", night], ["flash", flash], ["flash_at", flash_at]]:
			m.set_shader_parameter(k[0], k[1])
	mat.set_shader_parameter("opened", opened())
	# (in a scene the picture is made as it is to be: nothing is cut out of it)
	var eye := get_viewport().get_camera_3d() if visible else null
	mat.set_shader_parameter("him", within(_hero.global_position) if eye != null and eye.name == "Camera" else Vector3(0, -99, 0))
	# (he stands beside the door in the cold room, the lens behind the wall: not the kitchen's side of it)
	if eye != null and _hero.global_position.z > AT.z and within(eye.global_position).z < 0.0 and absf(within(eye.global_position).x - Plan.DOOR.x) > Plan.DOOR_WIDE * 0.5 - 0.1:
		kitchen.visible = false
	var dark := night * (1.0 - 0.8 * smoothstep(0.0, 0.5, flash))
	if dark != _shown_night:
		_shown_night = dark
		for i in _inks.size():
			_inks[i].set_shader_parameter("night", dark)
			if i >= his:
				_inks[i].set_shader_parameter("red", Color(0.50, 0.60, 0.68).lerp(Color(0.80, 0.06, 0.05), night))
				_inks[i].set_shader_parameter("blue", Color(0.52, 0.66, 0.78).lerp(Color(0.55, 0.05, 0.05), night))


## Sparks fly at `p` (in the world): for a moment one sees by them.
func sparks(p: Vector3) -> void:
	flash = 1.0
	flash_at = p


func leave() -> void:
	super()
	close_ring(false)
	dark_again()


## As he finds it: no power, all shut.
func dark_again() -> void:
	tubes = Vector3.ZERO
	lit = Vector3.ZERO
	cage = 0.0
	night = 0.0
	flash = 0.0
	open_door(0.0)
	open_gate(0.0)
	pull(0.0)


## All of it lit, and the way to the lift still shut.
func power(yes := true) -> void:
	var k := 1.0 if yes else 0.0
	tubes = Vector3.ONE * k
	lit = Vector3.ONE * k
	cage = k
	night = 0.0
