extends StaticBody3D
## A practice dummy: a sack on a post with a crossbar, in plain ink. It answers everything hero.gd asks of somebody he
## fights (alive(), touched_by(), hurt() ...), rocks on its foot when it is struck and never falls.

const HIGH := 1.78

var height := HIGH
var tough := true # (it never goes down on its knees)
var freeze := 0.0
var held := 0.0
var bulk := 1.0
var harmless := true # (he puts sword and pistol away beside it)
var told := Callable()
var pack = null
var anim = null
var model: Node3D
var taken := 0 # blows since the start (the checks read it)
var last := ""
var _mat := ShaderMaterial.new()
var _tilt := Vector2.ZERO # radians it leans, about x and z
var _v := Vector2.ZERO
var _white := 0.0


func _init() -> void:
	collision_layer = 8
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	(c.shape as CapsuleShape3D).radius = 0.24
	(c.shape as CapsuleShape3D).height = 1.7
	c.position.y = 0.86
	add_child(c)
	model = Node3D.new()
	add_child(model)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sack := Color.WHITE
	var cloth := Color.BLACK
	_turned(st, [[0.0, 0.0], [0.27, 0.0], [0.27, 0.05], [0.06, 0.10], [0.045, 0.12], [0.045, 0.82]], cloth)
	_turned(st, [[0.0, 0.78], [0.13, 0.80], [0.19, 0.90], [0.205, 1.05]], sack)
	_turned(st, [[0.212, 1.05], [0.216, 1.09], [0.216, 1.13], [0.212, 1.17]], cloth) # its belt
	_turned(st, [[0.205, 1.17], [0.215, 1.30], [0.19, 1.42], [0.09, 1.475], [0.05, 1.49]], sack)
	_turned(st, [[0.055, 1.47], [0.075, 1.50], [0.055, 1.52]], cloth)
	_turned(st, [[0.05, 1.51], [0.10, 1.55], [0.118, 1.635], [0.10, 1.72], [0.05, 1.77], [0.0, HIGH]], sack)
	var bar := CylinderMesh.new()
	bar.top_radius = 0.035
	bar.bottom_radius = 0.035
	bar.height = 0.96
	bar.radial_segments = 10
	bar.rings = 1
	var a := bar.get_mesh_arrays()
	var x := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 1.36, 0))
	for i in a[Mesh.ARRAY_INDEX]:
		st.set_color(cloth)
		st.set_normal(x.basis * a[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(x * (a[Mesh.ARRAY_VERTEX][i] as Vector3))
	var m := MeshInstance3D.new()
	m.name = "Sack"
	m.mesh = st.commit()
	_mat.shader = load("res://shaders/flat.gdshader")
	var line := ShaderMaterial.new()
	line.shader = load("res://shaders/line.gdshader")
	line.set_shader_parameter("body", 1.0)
	line.set_shader_parameter("flat_", 1.0)
	_mat.next_pass = line
	m.material_override = _mat
	m.extra_cull_margin = 0.5
	model.add_child(m)


## A shape turned on a lathe: [radius, height] from the bottom up.
func _turned(st: SurfaceTool, p: Array, c: Color) -> void:
	const N := 18
	for i in p.size() - 1:
		for k in N:
			for q in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = TAU * q[1] / N
				var lo: Array = p[maxi(q[0] - 1, 0)]
				var hi: Array = p[mini(q[0] + 1, p.size() - 1)]
				var n := Vector2(hi[1] - lo[1], lo[0] - hi[0]).normalized()
				st.set_color(c)
				st.set_normal(Vector3(sin(a) * n.x, n.y, cos(a) * n.x))
				st.add_vertex(Vector3(sin(a) * p[q[0]][0], p[q[0]][1], cos(a) * p[q[0]][0]))


func alive() -> bool: return true
func standing() -> bool: return true
func kneeling() -> bool: return false
func lying() -> bool: return false
func reeling() -> bool: return false
func in_grip() -> bool: return false
func off_him(_a = null, _b = null) -> void: pass
func shaken(_a = null, _b = null) -> void: pass
func grabbed(_a = null, _b = null, _c = null, _d = null) -> void: pass


func chest_at() -> Vector3:
	return model.global_transform * Vector3(0, 1.26, 0)


## Is the blade or shin from a to b in it: [the point, the zone], or [].
func touched_by(a: Vector3, b: Vector3, _wide := false) -> Array:
	for z in [["head", 1.62, 1.66, 0.14], ["body", 0.92, 1.38, 0.24]]:
		var p := Geometry3D.get_closest_points_between_segments(a, b, model.global_transform * Vector3(0, z[1], 0), model.global_transform * Vector3(0, z[2], 0))
		if p[0].distance_to(p[1]) < z[3] + 0.06:
			return [p[1] + (p[0] - p[1]).limit_length(z[3]), z[0]]
	return []


func shot_by(a: Vector3, b: Vector3) -> Array:
	var best := []
	for z in [["head", 1.62, 1.66, 0.12], ["body", 0.90, 1.40, 0.20]]:
		var p := Geometry3D.get_closest_points_between_segments(a, b, model.global_transform * Vector3(0, z[1], 0), model.global_transform * Vector3(0, z[2], 0))
		if p[0].distance_to(p[1]) < z[3]:
			var at: Vector3 = p[0] - (b - a).normalized() * z[3] * 0.8
			if best.is_empty() or a.distance_to(at) < best[2]:
				best = [at, z[0], a.distance_to(at)]
	return best


func hurt(damage: float, heavy: bool, _point: Vector3, along: Vector3, from: Vector3, shove := 0.0, _zone := "", how := "") -> void:
	taken += 1
	last = how
	var d := (along * Vector3(1, 0, 1)).normalized() * 0.6 + ((global_position - from) * Vector3(1, 0, 1)).normalized() * 0.6
	_v += Vector2(d.z, -d.x) * (1.1 + damage * 0.05 + shove * 0.35 + (0.8 if heavy else 0.0))
	_v = _v.limit_length(4.5)
	_white = 1.0


func _process(delta: float) -> void:
	delta = minf(delta, 0.033)
	_white = move_toward(_white, 0.0, delta / 0.10)
	_mat.set_shader_parameter("hurt", 0.75 if _white > 0.45 else 0.0)
	if freeze > 0.0:
		freeze -= delta
		return
	_v += (-_tilt * 95.0 - _v * 6.5) * delta
	_tilt = (_tilt + _v * delta).limit_length(0.45)
	model.basis = Basis(Vector3.RIGHT, _tilt.x) * Basis(Vector3.BACK, _tilt.y)
