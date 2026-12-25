extends "res://scripts/place.gd"
## The Lantern, inside (make/club/club.py): the hall behind its doors, the curtain, and the room with the dance floor,
## the bar, the balcony and the stage. It stands far from the street and is a place like it (place.gd); main.gd `go()`
## leads here. What happens in it is club_fight.gd.
## He walks in along +Z, his left is +X. Its own middle, `AT`, is under the curtain between hall and room.

const Crowd = preload("res://scripts/crowd.gd")
const Plan = preload("res://scripts/club_plan.gd")

const AT := Vector3(450, 0, 0)
const DOORS := Vector3(0, 0, -11.7) # (all of these from AT) where he stands when they have shut behind him, a camera's length from them
const CURTAIN := Vector3(0, 0, -0.15)
const MIDDLE := Vector3(0, 0, 12) # of the dance floor
const AREA := Rect2(-7, 5, 14, 14) # x, z: the ground of the fight: the floor, and a metre of the aisle round it
const HER := Vector3(0, 1.2, 23.7) # on the stage
const RAILS := 32 # the layer of what only people mind: that nobody gets up on the bar, and the ring
const FIELD := Rect2(-12, -14.3, 24, 40.3)

## Where a beam hangs, where it falls [x, z on the floor], and its light.
const BEAMS := [[Vector3(-4.6, 6.7, 8.0), Vector2(-1.6, 11.0), Color(0.115, 0.125, 0.30)], [Vector3(4.8, 6.7, 8.0), Vector2(2.6, 12.0), Color(0.110, 0.120, 0.29)], [Vector3(-7.4, 6.7, 16.0), Vector2(-3.6, 13.2), Color(0.25, 0.020, 0.045)], [Vector3(6.6, 6.7, 16.0), Vector2(3.4, 10.0), Color(0.13, 0.115, 0.30)], [Vector3(1.4, 6.9, 21.0), Vector2(0.0, 24.2), Color(0.30, 0.055, 0.075)]]

var mat := ShaderMaterial.new()
var hall: MeshInstance3D
var floor_: MeshInstance3D
var crowd: Crowd
var beams: MultiMeshInstance3D
var beam_mat := ShaderMaterial.new()
var dim := 1.0 # the lights: 1 while they dance
var dim_to := 1.0
var inside := false # he is through the curtain
var peep := false # drawn, though the curtain is shut (club_fight.gd, behind the black)
var close_up := false # the picture at the curtain: whoever stands before the lens stays
var room: MeshInstance3D
var gates: Array[MeshInstance3D] = []
var staff: MeshInstance3D
var lamp: MeshInstance3D
var ball: MeshInstance3D
var tables: MultiMeshInstance3D
var rails: StaticBody3D
var ring: StaticBody3D
var staff_shut: CollisionShape3D
var open := 0.0 # the curtain, 0..1
var staff_open := 0.0
var ringed := false # nobody leaves the ground of the fight
var bits: Array = [] # the pieces of a table
var whole: Array = [] # each of the tables
var _of_table: Array = [] # its two shapes
var _flying := {} # table -> [who is thrown at it, seconds since]
var _t := 0.0

signal broke(at: Vector3) # a table


## `p` as it lies in here, in the world, and the other way round.
static func out(p: Vector3) -> Vector3:
	return AT + p


static func within(p: Vector3) -> Vector3:
	return p - AT


func build() -> void:
	name = "Club"
	position = AT
	var paint: Texture2D = load("res://assets/street/paint.png")
	mat.shader = load("res://shaders/club.gdshader")
	mat.set_shader_parameter("paint", paint)
	ground = ShaderMaterial.new()
	ground.set_shader_parameter("paint", paint)
	ground.shader = load("res://shaders/club_floor.gdshader")
	ground.set_shader_parameter("at", AT)
	var all: Node3D = load("res://assets/club/club.glb").instantiate()
	add_child(all)
	for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall = all.find_child("Hall", true, false)
	room = all.find_child("Room", true, false)
	lamp = all.find_child("Lamp", true, false)
	floor_ = all.find_child("Floor", true, false)
	floor_.material_override = ground
	staff = all.find_child("Staff", true, false)
	staff.position = Plan.STAFF + Vector3(0.55, 0, 0)
	ball = all.find_child("Ball", true, false)
	ball.position = MIDDLE + Vector3.UP * 4.85 # (wholly inside the picture at the curtain)
	ball.scale = Vector3.ONE * 1.25
	var g: MeshInstance3D = all.find_child("Gate", true, false)
	var other := g.duplicate() as MeshInstance3D
	g.get_parent().add_child(other)
	gates = [g, other]
	g.position = CURTAIN - Vector3(Plan.GATE, 0, 0)
	other.position = CURTAIN + Vector3(Plan.GATE, 0, 0)
	other.rotation.y = PI
	for i in 3:
		var b: MeshInstance3D = all.find_child("Bit%d" % i, true, false)
		bits.append(b.mesh)
		b.free()
	var t: MeshInstance3D = all.find_child("Table", true, false)
	tables = MultiMeshInstance3D.new()
	tables.multimesh = MultiMesh.new()
	tables.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	tables.multimesh.mesh = t.mesh
	tables.multimesh.instance_count = Plan.TABLES.size()
	for i in Plan.TABLES.size():
		tables.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(Plan.TABLES[i][0], 0, Plan.TABLES[i][1])))
	tables.material_override = mat
	tables.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tables)
	t.free()
	walls = _body(1)
	props = _body(2)
	rails = _body(RAILS)
	ring = _body(0)
	for s in Plan.SOLID:
		_box({1: walls, 2: props, 32: rails}[s[0]], Vector3(s[1], s[2], s[3]), Vector3(s[4], s[5], s[6]))
	for i in Plan.TABLES.size(): # (a bullet finds them, too; and over each only people stop, that nobody gets up on it)
		var t_: Array = Plan.TABLES[i]
		_of_table.append([_box(props, Vector3(t_[0], 0.38, t_[1]), Vector3(0.62, 0.76, 0.62)), _box(rails, Vector3(t_[0], 2.5, t_[1]), Vector3(0.68, 5.0, 0.68))])
		whole.append(true)
	var a := AREA
	var c := a.get_center()
	for q in [[a.position.x - 0.5, c.y, 1.0, a.size.y + 2.0], [a.end.x + 0.5, c.y, 1.0, a.size.y + 2.0], [c.x, a.position.y - 0.5, a.size.x + 2.0, 1.0], [c.x, a.end.y + 0.5, a.size.x + 2.0, 1.0]]:
		_box(ring, Vector3(q[0], 4.0, q[1]), Vector3(q[2], 9.0, q[3]))
	crowd = Crowd.new()
	add_child(crowd)
	crowd.build(load("res://shaders/crowd.gdshader"), paint)
	_beams()
	draw_curtain(0.0)
	open_staff(0.0)
	visible = false


## Five beams from the trusses, one draw.
func _beams() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		for q in [[a, 0.0], [b, 1.0], [b, 0.0], [a, 0.0], [a, 1.0], [b, 1.0]]:
			var d := Vector3(cos(q[0]), 0, sin(q[0]))
			st.set_normal(d)
			st.add_vertex(d * lerpf(0.09, 1.0, q[1]) - Vector3.UP * q[1])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()
	mm.instance_count = BEAMS.size()
	for i in BEAMS.size():
		mm.set_instance_color(i, BEAMS[i][2])
	beam_mat.shader = load("res://shaders/club_beam.gdshader")
	beams = MultiMeshInstance3D.new()
	beams.multimesh = mm
	beams.material_override = beam_mat
	beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beams.custom_aabb = AABB(Vector3(-12, 0, 0), Vector3(24, 8, 26))
	add_child(beams)


func _body(layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	add_child(b)
	return b


func _box(to: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	c.position = at
	to.add_child(c)
	return c


# ---------------------------------------------------------------- what others ask of a place
func field() -> Rect2:
	return Rect2(FIELD.position + Vector2(AT.x, AT.z), FIELD.size)


func holds(p: Vector3) -> bool:
	var q := within(p)
	return (AREA.grow(-0.4) if ringed else FIELD.grow(-0.6)).has_point(Vector2(q.x, q.z))


func fit(p: Vector3) -> Vector3:
	var a := AREA.grow(-0.4) if ringed else FIELD.grow(-0.6)
	return Vector3(clampf(p.x, AT.x + a.position.x, AT.x + a.end.x), p.y, clampf(p.z, AT.z + a.position.y, AT.z + a.end.y))


func solid() -> Array:
	return [walls, props, rails]


## The ring closes round the ground of the fight, for everybody in it, or opens.
func close_ring(yes: bool) -> void:
	if ringed == yes:
		return
	ringed = yes
	ring.collision_layer = RAILS if yes else 0
	ways()
	for c: CollisionShape3D in ring.get_children():
		way.shut(c, yes)
	if not yes: # (what stands in it is shut still)
		for b: StaticBody3D in solid():
			for c: CollisionShape3D in b.get_children():
				if not c.disabled:
					way.shut(c, true)


# ---------------------------------------------------------------- what moves
func draw_curtain(k: float) -> void:
	open = k
	for i in 2:
		gates[i].scale = Vector3(lerpf(1.0, 0.16, smoothstep(0.0, 1.0, k)), 1, 1)


func open_staff(k: float) -> void:
	staff_open = k
	staff.rotation.y = -1.5 * k


## The hall is not drawn while he is in the room and does not look back at it.
func show_hall(yes: bool) -> void:
	hall.visible = yes


## Nor the room while the curtain hangs before it.
func _show_room() -> void:
	var yes := open > 0.0 or inside or peep
	for n: Node3D in [room, floor_, ball, tables, crowd, beams, staff, lamp]:
		n.visible = yes


## Their edge lights: red from the stage, cold from the side. `false`: as the street has them again.
func light(who: Array, yes := true) -> void:
	for m: ShaderMaterial in who:
		for k in [["red_dir", Vector3(0.30, 0.45, 0.85)], ["blue_dir", Vector3(-0.90, 0.40, -0.10)], ["blue", Color(0.52, 0.46, 0.95)]]:
			m.set_shader_parameter(k[0], k[1] if yes else null)


func tick(delta: float, hero: Node3D) -> void:
	_t += delta
	dim = move_toward(dim, dim_to, delta * 0.8)
	for m in [mat, ground, beam_mat]:
		m.set_shader_parameter("dim", dim)
	_show_room()
	if crowd.visible:
		crowd.tick(delta, within(hero.global_position), dim, close_up)
		for i in BEAMS.size():
			var b: Array = BEAMS[i]
			var to := Vector3(b[1].x, 0, b[1].y)
			if i < 4:
				to += Vector3(sin(_t * 0.37 + i * 1.9) * 2.2, 0, cos(_t * 0.29 + i * 2.3) * 1.8)
			var d: Vector3 = to - b[0]
			var y := -d.normalized()
			var x := y.cross(Vector3.BACK).normalized()
			beams.multimesh.set_instance_transform(i, Transform3D(Basis(x * 1.05, y * d.length(), x.cross(y) * 1.05), b[0]))
	ball.rotation.y = _t * 0.25
	_breaks(delta)


## Somebody is thrown from `p` along `d`: a table in his way gives, and he goes through it (vampire.gd _knock).
func thrown(who: Node3D, d: Vector3, far: float) -> void:
	for i in whole.size():
		if not whole[i]:
			continue
		var to := (table_at(i) - who.global_position) * Vector3(1, 0, 1)
		var along := to.dot(d)
		if along > 0.0 and along < far and (to - d * along).length() < 0.62:
			_solid(i, false)
			_flying[i] = [who, 0.0]


func table_at(i: int) -> Vector3:
	return out(Vector3(Plan.TABLES[i][0], 0, Plan.TABLES[i][1]))


func _solid(i: int, yes: bool) -> void:
	for c: CollisionShape3D in _of_table[i]:
		c.disabled = not yes


func _breaks(delta: float) -> void:
	for i in _flying.keys():
		var f: Array = _flying[i]
		f[1] += delta
		if (f[0].global_position - table_at(i)).length() < 0.95:
			break_table(i)
		elif f[1] > 0.7: # (he did not get so far)
			_solid(i, true)
			_flying.erase(i)


func break_table(i: int) -> void:
	_flying.erase(i)
	if not whole[i]:
		return
	whole[i] = false
	_solid(i, false)
	for c in _of_table[i]:
		ways()
		way.shut(c, false)
	tables.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
	broke.emit(table_at(i) + Vector3.UP * 0.6)


## All four on their legs again.
func mend() -> void:
	_flying.clear()
	for i in whole.size():
		whole[i] = true
		_solid(i, true)
		tables.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(Plan.TABLES[i][0], 0, Plan.TABLES[i][1])))
		if way != null:
			for c in _of_table[i]:
				way.shut(c, true)


func leave() -> void:
	super()
	close_ring(false)
	mend()
	crowd.reset()
	dim = 1.0
	dim_to = 1.0
	close_up = false
	draw_curtain(0.0)
	open_staff(0.0)
	mat.set_shader_parameter("staff_lamp", null)
	show_hall(true)
