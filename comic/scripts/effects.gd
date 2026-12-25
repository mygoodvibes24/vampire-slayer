extends Node3D
## What a move leaves in the air, drawn as in a comic: the white crescent behind the blade, a jagged star where something
## lands, tongues of fire at the muzzle, chips of ink, the spent case. Hard shapes, nothing soft; a handful of draw calls.

signal rang(at: Vector3)

const Street = preload("res://scripts/street.gd")
const TRAIL := 20 # pieces of the crescent
const TRAIL_TIME := 0.085 # seconds of the swing it covers
const PAPER := Color(0.93, 0.94, 0.97)
const RED := Color(0.86, 0.07, 0.05)

var hero: Node3D
var dim := 1.0 # how bright the crescent behind the blade is: less in the dark
var _streak := MeshInstance3D.new()
var _im := ImmediateMesh.new()
var _stars: Array = [] # [node, seconds left, seconds in all, size]
var _line := MeshInstance3D.new() # the round's way
var _line_im := ImmediateMesh.new()
var _line_t := 9.0
var _line_ends := [Vector3.ZERO, Vector3.ZERO]
var _chips: Array[CPUParticles3D] = []
var _next := 0
var _ash: Array = [] # [flakes, sparks] for each of them that burns
var _next_ash := 0
var _things: Array = [] # thrown about: {node, v, w, t, life, rang}


func _init() -> void:
	name = "Effects"
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	for p in [[_streak, _im], [_line, _line_im]]:
		p[0].mesh = p[1]
		p[0].material_override = _mat(false)
		p[0].extra_cull_margin = 20.0
		add_child(p[0])
	for i in 4:
		var s := MeshInstance3D.new()
		s.mesh = _star(i)
		s.material_override = _mat(true)
		s.visible = false
		add_child(s)
		_stars.append([s, 0.0, 0.1, 1.0])
	for i in 4:
		_ash.append([_slips(80, 2.2, Vector2(0.062, 0.040), Color(0.016, 0.010, 0.012), 0.75, 0.7), _slips(16, 1.9, Vector2(0.058, 0.040), Color(0.30, 0.26, 0.25), 0.6, 0.6), _slips(36, 1.2, Vector2(0.045, 0.028), Color(1.0, 0.36, 0.06), 1.3, 1.5)])
	for i in 3:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = 12
		p.lifetime = 0.42
		var m := BoxMesh.new()
		m.size = Vector3(0.012, 0.055, 0.004)
		p.mesh = m
		var c := StandardMaterial3D.new()
		c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		c.albedo_color = Color(0.02, 0.012, 0.014)
		p.material_override = c
		p.particle_flag_align_y = true
		p.gravity = Vector3(0, -8.0, 0)
		p.spread = 48.0
		p.initial_velocity_min = 1.2
		p.initial_velocity_max = 4.6
		p.scale_amount_min = 0.4
		p.scale_amount_max = 1.2
		var k := Curve.new()
		k.add_point(Vector2(0, 1))
		k.add_point(Vector2(1, 0))
		p.scale_amount_curve = k
		add_child(p)
		_chips.append(p)


## Paper-thin slips of one flat colour that drift up and turn: the black ash of a vampire, and the sparks in it.
func _slips(n: int, life: float, size: Vector2, c: Color, up: float, fast: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.0
	p.amount = n
	p.lifetime = life
	p.randomness = 0.4
	p.local_coords = false
	var st := SurfaceTool.new() # a torn scrap: three-cornered
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-0.5, -0.35, 0), Vector3(0.1, 0.65, 0), Vector3(0.6, -0.5, 0)]:
		st.add_vertex(v * Vector3(size.x, size.y, 0))
	p.mesh = st.commit()
	var q := _mat(false)
	q.vertex_color_use_as_albedo = false
	q.albedo_color = c
	q.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER # (none so near the camera that it hides the fight)
	q.distance_fade_min_distance = 1.6
	q.distance_fade_max_distance = 2.6
	p.material_override = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.24, 0.62, 0.24)
	p.gravity = Vector3(0.25, up, 0.10)
	p.set_meta("up", up)
	p.set_meta("ink", c)
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = fast * 0.2
	p.initial_velocity_max = fast
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -340.0
	p.angular_velocity_max = 340.0
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.5
	var k := Curve.new()
	k.add_point(Vector2(0, 0.7))
	k.add_point(Vector2(0.6, 1))
	k.add_point(Vector2(1, 0))
	p.scale_amount_curve = k
	add_child(p)
	return p


## `who` goes up in ash, from now on.
## `to`: something there draws his ash to it.
func burn(who: Node3D, to = null) -> void:
	for p: CPUParticles3D in _ash[_next_ash % _ash.size()]:
		p.gravity = Vector3(0.25, p.get_meta("up"), 0.10) if to == null else ((to as Vector3) - who.middle()).normalized() * 3.4
		p.spread = 75.0 if to == null else 180.0
		p.material_override.albedo_color = p.get_meta("ink") if to == null else (p.get_meta("ink") as Color).lerp(Color(0.62, 0.64, 0.64), 0.55 if p.get_meta("up") < 1.0 else 0.0)
		p.global_position = who.middle()
		p.scale_amount_max = 1.5 if to == null else 2.6
		p.restart()
		p.emitting = true
	_next_ash += 1


## A body meets the street.
func puff(at: Vector3) -> void:
	_spray(at, Vector3.UP)


func _mat(card: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if card:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.no_depth_test = false
	return m


## A jagged star in three inks, one over the other.
func _star(seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 3
	var n := 11
	var out := []
	for i in n * 2:
		out.append(rng.randf_range(0.75, 1.25) if i % 2 == 0 else rng.randf_range(0.36, 0.46))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l in [[1.16, Color(0.01, 0.006, 0.008), 0.0], [1.0, RED, 0.004], [0.62, PAPER, 0.008]]:
		for i in n * 2:
			for q in [-1, i, (i + 1) % (n * 2)]:
				st.set_color(l[1])
				st.add_vertex(Vector3(0, 0, l[2]) if q < 0 else Vector3(sin(TAU * q / (n * 2)), cos(TAU * q / (n * 2)), 0) * out[q] * l[0] + Vector3(0, 0, l[2]))
	return st.commit()


func _show(at: Vector3, size: float, secs: float) -> void:
	var s: Array = _stars[_next % _stars.size()]
	_next += 1
	s[0].global_position = at
	s[0].scale = Vector3.ONE * size
	s[0].visible = true
	s[1] = secs
	s[2] = secs
	s[3] = size


func _spray(at: Vector3, way: Vector3) -> void:
	var p := _chips[_next % _chips.size()]
	p.global_position = at
	p.direction = way.normalized()
	p.restart()
	p.emitting = true


## A blow landed at `point`; `back` is the way to him.
func hit(point: Vector3, along: Vector3, back: Vector3, heavy: bool) -> void:
	_show(point + back * 0.22, 0.26 if heavy else 0.17, 0.10 if heavy else 0.075)
	_spray(point, along + back * 0.4 + Vector3.UP * 0.4)


func shot(from: Vector3, d: Vector3, to: Vector3) -> void:
	_show(from + d * 0.07, 0.14, 0.055)
	_line_t = 0.0
	_line_ends = [from + d * 0.25, to]


func spark(at: Vector3, normal: Vector3, d: Vector3) -> void:
	_show(at + normal * 0.05, 0.09, 0.06)
	_spray(at, d.bounce(normal) + normal * 0.8)


## A small thing thrown through the air to bounce and lie on the street: a spent case, an empty magazine.
func throw(mesh: Mesh, mat_: Material, at: Transform3D, v: Vector3, life: float) -> void:
	var n: MeshInstance3D
	if _things.size() >= 6:
		n = _things.pop_front().node
	else:
		n = MeshInstance3D.new()
		n.layers = 2
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	n.mesh = mesh
	n.material_override = mat_
	n.global_transform = at.orthonormalized()
	n.visible = true
	_things.append({"node": n, "v": v, "w": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(9.0, 20.0), "t": 0.0, "life": life, "rang": false})


func _fly(d: float) -> void:
	for o in _things:
		o.t += d
		var n: MeshInstance3D = o.node
		if not n.visible:
			continue
		if o.t > o.life:
			n.visible = false
			continue
		o.v.y -= 9.8 * d
		n.global_position += o.v * d
		n.global_basis = (Basis((o.w as Vector3).normalized(), minf((o.w as Vector3).length() * d, 1.0)) * n.global_basis).orthonormalized() if (o.w as Vector3).length() > 0.1 else n.global_basis
		var low := Street.ground_y(n.global_position.x, n.global_position.z) + 0.012
		if n.global_position.y < low:
			n.global_position.y = low
			if not o.rang:
				o.rang = true
				rang.emit(n.global_position)
			o.v = Vector3(o.v.x * 0.5, -o.v.y * 0.35 if o.v.y < -0.6 else 0.0, o.v.z * 0.5)
			o.w *= 0.45


## Draws everything once, far too small to see, so nothing stutters the first time.
func warm(at: Vector3) -> void:
	for i in 4:
		_show(at, 0.001, 0.1)
	_spray(at, Vector3.UP)
	for a in _ash:
		for p: CPUParticles3D in a:
			p.global_position = at
			p.scale_amount_max = 0.0
			p.emitting = true
	throw(hero.pistol.case_mesh, hero.pistol.mat, Transform3D(Basis(), at), Vector3.ZERO, 0.2)


func _process(d: float) -> void:
	for s in _stars:
		if s[1] > 0.0:
			s[1] -= d
			s[0].scale = Vector3.ONE * s[3] * lerpf(1.15, 0.8, clampf(s[1] / s[2], 0.0, 1.0))
			s[0].visible = s[1] > 0.0
	_fly(d)
	_line_t += d
	_line_im.clear_surfaces()
	if _line_t < 0.05:
		var cam := get_viewport().get_camera_3d()
		var a: Vector3 = _line_ends[0]
		var b: Vector3 = _line_ends[1]
		var side := (b - a).cross(a - cam.global_position).normalized() * 0.007 if cam != null else Vector3.UP * 0.007
		_line_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for v in [a, b + side, b - side]:
			_line_im.surface_set_color(PAPER)
			_line_im.surface_add_vertex(v)
		_line_im.surface_end()
	_im.clear_surfaces()
	if hero == null or hero.state != hero.SWING:
		return
	var m: Dictionary = hero.Swings.ALL[hero.swing]
	var t: float = hero.swing_t
	if m.has("limb") or m.has("fire") or m.has("grab") or m.has("dash") or t < m.hit[0] - 0.03 or t > m.hit[1] + TRAIL_TIME:
		return
	# a crescent: slim, broadest just behind the blade, a point at either end
	var at := Vector2(maxf(t - TRAIL_TIME, m.hit[0] - 0.05), minf(t, m.hit[1]))
	for l in [[0.0, 0.24, PAPER], [0.016, 0.0, RED]]:
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in TRAIL + 1:
			var f := float(i) / TRAIL
			var e: Array = hero.blade_at(clampf(t - TRAIL_TIME * f, m.hit[0] - 0.05, minf(t, m.hit[1])))
			var g: Vector3 = e[0]
			var tip: Vector3 = e[1]
			var w := sin(PI * clampf(pow((t - TRAIL_TIME * f - at.x) / maxf(at.y - at.x, 0.001), 1.6), 0.0, 1.0)) # (nothing at either end)
			var out := tip + (tip - g).normalized() * float(l[0]) * w
			var ink := Color(l[2].r * dim, l[2].g * dim, l[2].b * dim)
			_im.surface_set_color(ink)
			_im.surface_add_vertex(tip.lerp(g, float(l[1]) * w))
			_im.surface_set_color(ink)
			_im.surface_add_vertex(out)
		_im.surface_end()
