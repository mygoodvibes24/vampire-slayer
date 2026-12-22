extends Node3D
## The guests of The Lantern: many, and cheap (tools/club/crowd.py: 560 triangles each, four draw calls for all of
## them, the dancing done by the shader). They dance, stop, turn their heads to somebody, and their eyes come on. They
## are only looked at: those who fight are the pack's vampires (vampire.gd).

const Plan = preload("res://scripts/club_plan.gd")

var who: Array = [] # {at, yaw, to, kind, phase, dance, dance_to, eye, eye_to, wait, wear, lit}
var _meshes: Array[MultiMesh] = []
var _eyes := MultiMesh.new()
var _where: Array = [] # guest -> [mesh, instance]
var _busy := true
const EYES := {"driver": [Vector3(0.021, 1.608, 0.150), Vector3(-0.035, 1.610, 0.150)], "waitress": [Vector3(0.039, 1.516, 0.122), Vector3(-0.018, 1.510, 0.126)]}


func _init() -> void:
	name = "Crowd"


func build() -> void:
	var lib: MeshLibrary = load("res://assets/club/crowd.res")
	for i in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = lib.get_item_mesh(i)
		var w: String = lib.get_item_name(i).split("_")[0]
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/crowd.gdshader")
		for t in ["albedo", "orm"]:
			for e in [".jpg", ".png"]:
				var p := "res://assets/characters/%s/%s_body_%s%s" % [w, w, t, e]
				if ResourceLoader.exists(p):
					m.set_shader_parameter(t + "_tex", load(p))
		_meshes.append(mm)
		_show(mm, m)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_eyes.transform_format = MultiMesh.TRANSFORM_3D
	_eyes.use_custom_data = true
	_eyes.mesh = q
	var em := ShaderMaterial.new()
	em.shader = load("res://shaders/eyes.gdshader")
	em.render_priority = 2
	_show(_eyes, em)


func _show(mm: MultiMesh, m: ShaderMaterial) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-12, -1, 309), Vector3(24, 9, 23))
	add_child(mi)


## Where they are: [[place, yaw], ...].
func fill(places: Array, dance := 1.0) -> void:
	who.clear()
	_where.clear()
	var n := [0, 0, 0, 0]
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for p in places:
		var k := r.randi() % 4
		who.append({"at": p[0], "yaw": p[1], "to": p[1], "kind": k, "phase": r.randf(), "dance": dance, "dance_to": dance, "eye": 0.0, "eye_to": 0.0, "wait": 0.0, "wear": r.randi() % 4, "lit": 1.0, "tall": r.randf_range(0.95, 1.05)})
		_where.append([k, n[k]])
		n[k] += 1
	for i in 4:
		_meshes[i].instance_count = n[i]
	_eyes.instance_count = who.size() * 2
	_busy = true


func empty() -> void:
	fill([])


## Music's end: they stop, one after another within `secs`, and look at `at`; then their eyes come on.
func turn_to(at: Vector3, secs: float) -> void:
	for g in who:
		var d: Vector3 = at - g.at
		g.to = g.yaw + wrapf(atan2(d.x, d.z) - g.yaw, -PI, PI)
		g.wait = randf() * secs
		g.dance_to = 0.0
	_busy = true


func eyes(on: float, secs := 0.5) -> void:
	for g in who:
		g.eye_to = on
		g.eye_wait = randf() * secs
	_busy = true


## For a picture from `a` to `b`: whoever is in the way of it steps aside (between two shots, so nobody sees them go).
func part(a: Vector3, b: Vector3, wide: float) -> void:
	var l := Vector2(b.x - a.x, b.z - a.z)
	var n := Vector2(-l.y, l.x).normalized()
	for g in who:
		var d := Vector2(g.at.x - a.x, g.at.z - a.z)
		var along := d.dot(l.normalized())
		var side := d.dot(n)
		if along > -0.5 and along < l.length() + 0.3 and absf(side) < wide:
			var by := (wide - absf(side)) * (1.0 if side >= 0.0 else -1.0)
			g.at += Vector3(n.x, 0, n.y) * by
	_busy = true


func dance(yes: float) -> void:
	for g in who:
		g.dance_to = yes
		g.wait = 0.0
	_busy = true


func _process(delta: float) -> void:
	if not _busy or not is_visible_in_tree():
		return
	_busy = false
	for i in who.size():
		var g: Dictionary = who[i]
		g.wait -= delta
		if g.wait <= 0.0:
			if g.dance != g.dance_to:
				g.dance = move_toward(g.dance, g.dance_to, delta * 3.5)
				_busy = true
			if absf(g.to - g.yaw) > 0.002:
				g.yaw = lerpf(g.yaw, g.to, 1.0 - exp(-5.0 * delta))
				_busy = true
		else:
			_busy = true
		g.eye_wait = g.get("eye_wait", 0.0) - delta
		if g.eye != g.eye_to:
			_busy = true
			if g.eye_wait <= 0.0:
				g.eye = move_toward(g.eye, g.eye_to, delta * 4.0)
		var b := Basis(Vector3.UP, g.yaw) * Basis.from_scale(Vector3.ONE * g.tall)
		var x := Transform3D(b, g.at)
		var w: Array = _where[i]
		_meshes[w[0]].set_instance_transform(w[1], x)
		_meshes[w[0]].set_instance_custom_data(w[1], Color(g.phase, g.dance, g.wear, g.lit))
		var e: Array = EYES["driver" if w[0] < 2 else "waitress"]
		var way := (b * Vector3(0, 0, 1)).normalized()
		for k in 2:
			_eyes.set_instance_transform(i * 2 + k, Transform3D(Basis(), x * (e[k] as Vector3)))
			_eyes.set_instance_custom_data(i * 2 + k, Color(way.x, way.y, way.z, g.eye * 1.5 * (1.0 - g.dance)))
