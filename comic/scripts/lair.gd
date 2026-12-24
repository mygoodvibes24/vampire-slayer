extends Node3D
## Dominic's cellar under the clock repair shop (make/opening/lair.py), far from the street and only there while the
## opening is in it (opening.gd builds it and frees it). Its own light is in shaders/lair.gdshader; here are the parts
## that move, what lies on the bench for him to take, what is solid, and the light that falls on him.

const Street = preload("res://scripts/street.gd")

const AT := Vector3(300, 0, 0)
const LAMP_TOP := Vector3(-1.45, 2.82, 2.05) # where the lamp hangs from
const BIKE := Vector3(2.12, 0, -0.35)
const BIKE_YAW := PI - 0.12 # its nose to the door
const DOOR := Vector3(0.85, 0, -4.6)
const SWORD := Vector3(-0.62, 0.945, 2.52) # its grip, on the bench
const GUN := Vector3(-2.02, 0.945, 2.46)
const BOB := Vector3(0.18, 1.87, 3.055)
## Boxes one cannot walk through: middle x z, half sizes, turned.
const SOLID := [[-1.76, 2.75, 1.90, 0.47], [-1.75, 3.35, 2.6, 0.15], [4.55, -0.7, 0.15, 4.2], [-4.45, -0.7, 0.15, 4.2], [0.0, -4.75, 4.6, 0.15],
	[2.12, 3.35, 1.3, 0.15], [4.1, 3.35, 0.9, 0.15], [-3.7, -0.62, 0.42, 0.40], [-3.45, -3.1, 0.52, 1.02], [3.78, 2.7, 0.52, 0.45], [3.95, -2.6, 0.40, 0.85], [3.35, -1.55, 0.2, 0.2], [0.35, 3.02, 0.12, 0.12], [-0.15, 1.55, 0.2, 0.2]]

var mat := ShaderMaterial.new()
var lamp: MeshInstance3D
var door: MeshInstance3D
var bob: MeshInstance3D
var sword: MeshInstance3D
var gun: MeshInstance3D
var open := 0.0
var on := 1.0
var hero: Node3D
var bike: Node3D
var body: StaticBody3D
var machine: StaticBody3D # his motorcycle is solid too while it stands
var _cone := ShaderMaterial.new()
var _fume := ShaderMaterial.new()
var _t := 0.0


func build(h: Node3D, b: Node3D) -> void:
	name = "Lair"
	hero = h
	bike = b
	position = AT
	mat.shader = load("res://shaders/lair.gdshader")
	mat.set_shader_parameter("paint", load("res://assets/street/paint.png"))
	mat.set_shader_parameter("papers", load("res://assets/opening/papers.jpg"))
	mat.set_shader_parameter("at", AT)
	var all: Node3D = load("res://assets/opening/lair.glb").instantiate()
	add_child(all)
	for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp = all.find_child("Lamp", true, false)
	door = all.find_child("Door", true, false)
	bob = all.find_child("Bob", true, false)
	lamp.position = LAMP_TOP
	door.position = DOOR
	bob.position = BOB
	var c := CylinderMesh.new()
	c.top_radius = 0.24
	c.bottom_radius = 1.95
	c.height = 1.75
	c.radial_segments = 28
	c.rings = 0
	c.cap_top = false
	c.cap_bottom = false
	_cone.shader = load("res://shaders/cone.gdshader")
	var cone := _card(c, _cone)
	cone.position.y = -0.80 - 0.875
	lamp.add_child(cone)
	_fume.shader = load("res://shaders/fume.gdshader")
	_fume.set_shader_parameter("paint", load("res://assets/street/paint.png"))
	var q := QuadMesh.new()
	var f := _card(q, _fume)
	f.position = Vector3(-2.42, 1.14, 2.80)
	f.scale = Vector3(0.55, 0.95, 1.0)
	add_child(f)
	# his sword and his pistol, as he has them
	sword = _copy(hero.anim.sheath.sword)
	sword.position = SWORD
	sword.basis = Basis(Vector3.UP, PI * 0.5 + 0.10) * Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(hero.model.scale)
	gun = _copy(hero.anim.pistol.gun)
	gun.position = GUN
	gun.basis = Basis(Vector3.UP, PI * 0.5 - 0.35) * Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(hero.model.scale)
	body = StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	for s in SOLID:
		_box(body, Vector3(s[0], 1.5, s[1]), Vector3(s[2] * 2.0, 3.0, s[3] * 2.0), 0.0)
	_box(body, Vector3(0, 3.05, -0.7), Vector3(9, 0.2, 8.2), 0.0)
	machine = StaticBody3D.new()
	machine.collision_layer = 2
	add_child(machine)
	_box(machine, BIKE + Vector3.UP * 0.55, Vector3(0.62, 1.1, 2.0), BIKE_YAW)
	light()


func _card(m: Mesh, with: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = with
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The same thing again, by itself.
func _copy(of: Node3D) -> MeshInstance3D:
	var c := of.duplicate(0) as MeshInstance3D
	add_child(c)
	return c


func _box(to: StaticBody3D, at: Vector3, size: Vector3, turn: float) -> void:
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	c.position = at
	c.rotation.y = turn
	to.add_child(c)


## The lamp on him from the side, red on what he turns to the window; `false`: as the street has it again.
func light(yes := true) -> void:
	for m: ShaderMaterial in hero.mats + [hero.anim.pistol.mat]:
		if yes:
			m.set_shader_parameter("red_dir", Vector3(0.75, 0.25, 0.75))
			m.set_shader_parameter("blue_dir", Vector3(-0.85, 0.55, 0.10))
			m.set_shader_parameter("blue", Color(0.96, 0.74, 0.48))
		else:
			for k in ["red_dir", "blue_dir", "blue"]:
				m.set_shader_parameter(k, null)
	for k in [["red_dir", Vector3(0.30, 0.45, 0.85)], ["blue_dir", Vector3(-0.85, 0.50, 0.15)], ["sky", 0.75], ["cold", Color(0.40, 0.31, 0.22)], ["warm", Color(0.92, 0.84, 0.72)]]:
		bike.mat.set_shader_parameter(k[0], k[1] if yes else null)


func tick(delta: float) -> void:
	_t += delta
	lamp.rotation.z = sin(_t * 1.3) * 0.022
	lamp.rotation.x = sin(_t * 1.1 + 1.0) * 0.014
	bob.rotation.z = sin(_t * PI) * 0.30
	door.position.x = DOOR.x - 2.66 * open
	mat.set_shader_parameter("lamp", lamp.transform * Vector3(0, -0.79, 0))
	mat.set_shader_parameter("on", on)
	mat.set_shader_parameter("open", open)
	mat.set_shader_parameter("ember", 0.86 + 0.10 * sin(_t * 7.0) + 0.06 * sin(_t * 17.3))
	var h: Vector3 = hero.global_position - AT
	mat.set_shader_parameter("him", Vector4(h.x, h.y, h.z, 1.0 if hero.posed.is_null() else 0.0))
	var b: Vector3 = bike.global_position - AT
	mat.set_shader_parameter("bike", Vector4(b.x, b.z, sin(bike.yaw), cos(bike.yaw)))
	var cam := get_viewport().get_camera_3d() # (from within, its light is no wall of brown)
	var off := 9.0 if cam == null else ((cam.global_position - lamp.global_position) * Vector3(1, 0, 1)).length()
	_cone.set_shader_parameter("on", on * smoothstep(1.9, 3.0, off))


## How high the way out lies, `z` in here, and how steep: it goes up from the door.
func ramp(z: float) -> float:
	return maxf(-4.6 - z, 0.0) * 0.092


func slope(z: float) -> float:
	return 0.092 * smoothstep(0.8, -0.8, z + 4.6)
