extends Node3D
## What a hit throws off, from a few small pools made once: dark blood, the silver's sparks, the
## embers, ash and hanging smoke a vampire goes up in, the dust of a fall, and the faint streak the blade leaves in the wet air. All cheap: at most a few
## draw calls, and only while they last.

signal rang(at: Vector3) # a spent case on the street

const HeroAnim = preload("res://scripts/hero_anim.gd")
const Street = preload("res://scripts/street.gd")
const TRAIL := 9 # pieces of the blade's streak
const STAINS := 96 # at a time
const STAIN_STAYS := 75.0 # seconds
const TRAIL_TIME := 0.075 # seconds of the swing it covers

var hero: Node3D
var blood: Array[CPUParticles3D] = []
var mist: Array[CPUParticles3D] = []
var sparks: Array[CPUParticles3D] = []
var ash: Array[CPUParticles3D] = []
var embers: Array[CPUParticles3D] = []
var smoke: Array[CPUParticles3D] = []
var dust: Array[CPUParticles3D] = []
var _next_dust := 0
var _fires: Array = [] # [pool, who, seconds]
var streak := MeshInstance3D.new()
var _im := ImmediateMesh.new()
var _next := 0
var _next_fire := 0
var _flash_t := 9.0
var _flash_at := Vector3.ZERO
var _blaze := MeshInstance3D.new() # the flash itself: a few crossed cards of fire
var _blaze_mat: StandardMaterial3D
var _line := MeshInstance3D.new() # the round's way through the wet air
var _line_im := ImmediateMesh.new()
var _line_ends := [Vector3.ZERO, Vector3.ZERO]
var gunsmoke: Array[CPUParticles3D] = []
var grit: Array[CPUParticles3D] = []
var _next_smoke := 0
var _next_grit := 0
var stains := MultiMeshInstance3D.new() # blood on the ground
var _stain_mat := ShaderMaterial.new()
var _stain_n := 0
var _now := 100.0
var _things: Array = [] # thrown about: {node, v, w, t, life, rang}
var _burns: Array = [] # silver at work: [pool, who, place in his chest's space, seconds]


func _init() -> void:
	name = "Effects"
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	var soft := _dot()
	for i in 3:
		var b := _pool(blood, 34, 0.62)
		b.mesh = _drop()
		b.material_override = _mat(Color(0.20, 0.006, 0.008), null, false)
		b.particle_flag_align_y = true
		b.gravity = Vector3(0, -9.0, 0)
		b.spread = 34.0
		b.initial_velocity_min = 1.0
		b.initial_velocity_max = 4.4
		b.scale_amount_min = 0.5
		b.scale_amount_max = 1.5
		b.scale_amount_curve = _curve([[0, 1], [0.7, 0.9], [1, 0]])
		var m := _pool(mist, 5, 0.38)
		m.mesh = _card(0.16)
		m.material_override = _mat(Color(0.16, 0.006, 0.008, 0.55), soft, false)
		m.gravity = Vector3(0, -1.2, 0)
		m.spread = 35.0
		m.initial_velocity_min = 0.3
		m.initial_velocity_max = 1.5
		m.scale_amount_min = 0.7
		m.scale_amount_max = 1.7
		m.scale_amount_curve = _curve([[0, 0.4], [0.3, 1], [1, 1.5]])
		m.color_ramp = _fade_ramp()
		var s := _pool(sparks, 9, 0.42)
		s.mesh = _card(0.022)
		s.material_override = _mat(Color(1.0, 0.62, 0.30), soft, true)
		s.gravity = Vector3(0, -5.0, 0)
		s.spread = 50.0
		s.initial_velocity_min = 1.0
		s.initial_velocity_max = 3.6
		s.scale_amount_min = 0.6
		s.scale_amount_max = 1.5
		s.scale_amount_curve = _curve([[0, 1], [1, 0]])
	for i in 3: # a body meets the street, or a boot a body: dust and wet
		var u := _pool(dust, 14, 0.95)
		u.mesh = _card(0.34)
		u.material_override = _mat(Color(0.30, 0.28, 0.26, 0.30), soft, false)
		u.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		u.gravity = Vector3(0, 0.25, 0)
		u.spread = 180.0
		u.flatness = 0.75
		u.direction = Vector3.RIGHT
		u.damping_min = 1.6
		u.damping_max = 3.0
		u.scale_amount_min = 0.6
		u.scale_amount_max = 1.5
		u.scale_amount_curve = _curve([[0, 0.35], [0.4, 1.0], [1, 1.4]])
		u.color_ramp = _smoke_ramp()
	for i in 3:
		var a := _pool(ash, 46, 2.5)
		a.explosiveness = 0.0
		a.mesh = _card(0.042)
		a.material_override = _mat(Color(0.46, 0.43, 0.41, 0.95), soft, false)
		a.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		a.gravity = Vector3(0.12, 0.55, 0.05)
		a.spread = 60.0
		a.direction = Vector3.UP
		a.initial_velocity_min = 0.05
		a.initial_velocity_max = 0.5
		a.damping_min = 0.3
		a.damping_max = 0.6
		a.scale_amount_min = 0.4
		a.scale_amount_max = 1.7
		a.color_ramp = _fade_ramp()
		var e := _pool(embers, 34, 1.3)
		e.explosiveness = 0.0
		e.mesh = _card(0.02)
		e.material_override = _mat(Color(1.0, 0.34, 0.08), soft, true)
		e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		e.gravity = Vector3(0.15, 0.9, 0.05)
		e.spread = 70.0
		e.direction = Vector3.UP
		e.initial_velocity_min = 0.2
		e.initial_velocity_max = 1.3
		e.scale_amount_min = 0.5
		e.scale_amount_max = 1.5
		e.scale_amount_curve = _curve([[0, 1], [0.6, 0.9], [1, 0]])
		var k := _pool(smoke, 12, 3.6)
		k.explosiveness = 0.35
		k.mesh = _card(0.62)
		k.material_override = _mat(Color(0.42, 0.395, 0.38, 0.62), soft, false)
		k.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		k.gravity = Vector3(0.05, 0.10, 0.02) # (it hangs)
		k.spread = 80.0
		k.direction = Vector3.UP
		k.initial_velocity_min = 0.05
		k.initial_velocity_max = 0.35
		k.damping_min = 0.1
		k.damping_max = 0.3
		k.scale_amount_min = 0.7
		k.scale_amount_max = 1.5
		k.scale_amount_curve = _curve([[0, 0.35], [0.35, 1.0], [1, 1.4]])
		k.color_ramp = _smoke_ramp()
	for i in 3: # from the muzzle, and from the wounds silver makes
		var k := _pool(gunsmoke, 7, 1.1)
		k.explosiveness = 0.6
		k.mesh = _card(0.20)
		k.material_override = _mat(Color(0.46, 0.44, 0.42, 0.34), soft, false)
		k.gravity = Vector3(0.05, 0.35, 0)
		k.spread = 14.0
		k.initial_velocity_min = 0.3
		k.initial_velocity_max = 2.6
		k.damping_min = 3.0
		k.damping_max = 5.0
		k.scale_amount_min = 0.5
		k.scale_amount_max = 1.4
		k.scale_amount_curve = _curve([[0, 0.25], [0.3, 0.9], [1, 1.5]])
		k.color_ramp = _smoke_ramp()
	for i in 2: # stone, glass, metal
		var g := _pool(grit, 16, 0.5)
		g.mesh = _drop()
		g.material_override = _mat(Color(1.0, 0.72, 0.38), null, true)
		g.particle_flag_align_y = true
		g.gravity = Vector3(0, -9.0, 0)
		g.spread = 42.0
		g.initial_velocity_min = 1.5
		g.initial_velocity_max = 6.5
		g.scale_amount_min = 0.4
		g.scale_amount_max = 1.1
		g.scale_amount_curve = _curve([[0, 1], [1, 0]])
	var flat := QuadMesh.new()
	flat.orientation = PlaneMesh.FACE_Y
	flat.size = Vector2(1, 1)
	_stain_mat.shader = load("res://shaders/stain.gdshader")
	_stain_mat.render_priority = -1
	flat.material = _stain_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = flat
	mm.instance_count = STAINS
	mm.visible_instance_count = 0
	stains.multimesh = mm
	stains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stains.layers = 2
	stains.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 700))
	add_child(stains)
	_blaze.mesh = _star()
	_blaze_mat = _mat(Color(1.0, 0.74, 0.40), null, true)
	_blaze_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blaze.material_override = _blaze_mat
	_line.mesh = _line_im
	_line.material_override = _blaze_mat
	for n in [_blaze, _line]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2
		n.visible = false
		n.extra_cull_margin = 2.0
		add_child(n)
	streak.mesh = _im
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak.layers = 2
	streak.material_override = _mat(Color.WHITE, null, true)
	(streak.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(streak)


func _pool(list: Array[CPUParticles3D], n: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = life
	p.randomness = 0.35
	p.local_coords = false
	p.layers = 2 # not in the road's mirror
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	add_child(p)
	list.append(p)
	return p


func _mat(c: Color, tex: Texture2D, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.disable_fog = true
	if tex != null:
		m.albedo_texture = tex
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
	if tex != null or add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


## The flash: a white-hot heart and tongues of fire ahead (+Z) and to the sides, fading to nothing at their tips.
func _star() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hot := Color(1, 1, 1, 0.95)
	var out := Color(0.9, 0.35, 0.08, 0.0)
	for k in 4:
		var side := Vector3(cos(PI * k / 4.0), sin(PI * k / 4.0), 0)
		for l in [[Vector3(0, 0, 0.34), side * 0.032], [side * 0.13 + Vector3(0, 0, 0.09), side.cross(Vector3.BACK) * 0.020 + Vector3(0, 0, 0.012)], [side * -0.13 + Vector3(0, 0, 0.09), side.cross(Vector3.BACK) * 0.020 + Vector3(0, 0, 0.012)]]:
			for s in [1.0, -1.0]:
				st.set_color(hot)
				st.add_vertex(Vector3(0, 0, -0.01))
				st.set_color(Color(1, 0.75, 0.4, 0.6))
				st.add_vertex((l[0] as Vector3) * 0.3 + (l[1] as Vector3) * s)
				st.set_color(out)
				st.add_vertex(l[0])
	return st.commit()


## A thin drop of blood, eight faces, long along Y.
func _drop() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := [Vector3(0.006, 0, 0), Vector3(0, 0, 0.006), Vector3(-0.006, 0, 0), Vector3(0, 0, -0.006)]
	for i in 4:
		for v in [Vector3(0, 0.035, 0), ring[(i + 1) % 4], ring[i], Vector3(0, -0.022, 0), ring[i], ring[(i + 1) % 4]]:
			st.set_color(Color.WHITE)
			st.add_vertex(v)
	return st.commit()


func _card(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	return q


func _dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0, 0.45, 1])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t


func _curve(pts: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 1.5
	for p in pts:
		c.add_point(Vector2(p[0], p[1]))
	return c


func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0, 0.5, 1])
	return g


func _smoke_ramp() -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0, 0.18, 0.55, 1])
	return g


## A cut landed: blood goes the way of the blade and a little back at him; silver spits sparks.
func hit(point: Vector3, along: Vector3, back: Vector3, heavy: bool) -> void:
	var i := _next
	_next = (_next + 1) % blood.size()
	var dir := (along + back * 0.5 + Vector3.UP * 0.25).normalized()
	for l in [blood, mist, sparks]:
		var p: CPUParticles3D = l[i]
		p.global_position = point
		p.direction = dir if l != sparks else (back + Vector3.UP * 0.6).normalized()
		p.speed_scale = 1.0
		p.restart()
		p.emitting = true
	blood[i].initial_velocity_max = 5.6 if heavy else 4.4


## What bleeds there falls on the ground: a few splashes the way the blow went, a pool where he goes down.
func bleed(point: Vector3, along: Vector3, much: float, pool := false) -> void:
	var way := along * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.05 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
	var low := Street.ground_y(point.x, point.z)
	if pool:
		_stain(Vector3(point.x, low, point.z), way, randf_range(0.95, 1.3), 1.0)
	for i in 2 + int(much * 2.2):
		var far := randf_range(0.05, 0.35 + 0.75 * much) * (1.0 if randf() < 0.8 else -0.6)
		var at := point + way * far + way.cross(Vector3.UP) * randf_range(-0.30, 0.30)
		_stain(Vector3(at.x, low, at.z), way, randf_range(0.20, 0.42) * (0.8 + 0.5 * much), 1.0 + 1.3 * absf(far))
	for i in 1 + int(much * 2.6): # (and what the blade throws off lands well beyond him, where the camera sees it)
		var at := point + way.rotated(Vector3.UP, randf_range(-0.45, 0.45)) * randf_range(1.1, 3.0)
		_stain(Vector3(at.x, low, at.z), way, randf_range(0.16, 0.34), randf_range(1.4, 2.2))


func _stain(at: Vector3, way: Vector3, size: float, long: float) -> void:
	var y := Street.ground_y(at.x, at.z)
	for d in [Vector3(size, 0, 0), Vector3(-size, 0, 0), Vector3(0, 0, size), Vector3(0, 0, -size)]: # (not over a kerb)
		if absf(Street.ground_y(at.x + d.x * 0.5, at.z + d.z * 0.5) - y) > 0.012:
			return
	if y == 0.0 and at.z > 313.8 and at.z < 324.2 and absf(at.x) < 5.2: # (the panes they dance on)
		y = 0.024
	var i := _stain_n % STAINS
	_stain_n += 1
	stains.multimesh.visible_instance_count = mini(_stain_n, STAINS)
	var b := Basis(way.cross(Vector3.UP) * size, Vector3.UP, way * size * minf(long, 2.2))
	stains.multimesh.set_instance_transform(i, Transform3D(b, Vector3(at.x, y + 0.006 + 0.00025 * i, at.z)))
	stains.multimesh.set_instance_custom_data(i, Color(_now, STAIN_STAYS * randf_range(0.8, 1.1), randf(), randf_range(0.8, 1.0)))


## The pistol goes off: fire at the muzzle lights the street for a moment, smoke hangs after it.
func shot(from: Vector3, d: Vector3, to: Vector3, port: Vector3, side: Vector3) -> void:
	_flash_t = 0.0
	_flash_at = from + d * 0.18
	_blaze.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.BACK, randf() * TAU), from)
	_blaze.scale = Vector3.ONE * randf_range(0.85, 1.15)
	_blaze.visible = true
	_line_ends = [from + d * 0.3, to]
	_smoke_from(from, d, 2.6)
	_smoke_from(port, side + Vector3.UP, 1.0)


func _smoke_from(at: Vector3, d: Vector3, fast: float) -> void:
	var k := gunsmoke[_next_smoke]
	_next_smoke = (_next_smoke + 1) % gunsmoke.size()
	k.global_position = at
	k.direction = d
	k.initial_velocity_max = fast
	k.restart()
	k.emitting = true


## The round met something hard.
func spark(at: Vector3, normal: Vector3, d: Vector3) -> void:
	var g := grit[_next_grit]
	_next_grit = (_next_grit + 1) % grit.size()
	g.global_position = at + normal * 0.02
	g.direction = (d.bounce(normal) + normal * 0.8).normalized()
	g.restart()
	g.emitting = true
	puff(at + normal * 0.05, 0.22)


## Silver in him: it goes on glowing and smoking where it went in, wherever he moves.
func sizzle(at: Vector3, who: Node3D) -> void:
	var i := _next_fire
	_next_fire = (_next_fire + 1) % embers.size()
	_burns = _burns.filter(func(b): return b[0] != i)
	_burns.append([i, who, (who._chest() as Transform3D).affine_inverse() * at, 0.0])
	embers[i].emission_box_extents = Vector3.ONE * 0.05
	embers[i].global_position = at
	embers[i].restart()
	embers[i].emitting = true
	_smoke_from(at, Vector3.UP, 0.5)


## A small thing thrown through the air to bounce and lie on the street: a spent case, an empty magazine.
func throw(mesh: Mesh, mat: Material, at: Transform3D, v: Vector3, life: float) -> void:
	var n: MeshInstance3D
	if _things.size() >= 6:
		n = _things.pop_front().node
	else:
		n = MeshInstance3D.new()
		n.layers = 2
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	n.mesh = mesh
	n.material_override = mat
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


## A puff where a boot lands (small) or a body falls (`wide` metres across).
func puff(at: Vector3, wide: float) -> void:
	var p := dust[_next_dust]
	_next_dust = (_next_dust + 1) % dust.size()
	p.global_position = at
	p.emission_box_extents = Vector3(wide * 0.5, 0.04, wide * 0.5)
	p.initial_velocity_min = 0.3 * wide
	p.initial_velocity_max = 1.8 * wide
	p.restart()
	p.emitting = true


## He goes up from the wound outwards: the fire's place grows from there over his whole body.
func burn(who: Node3D) -> void:
	var i := _next_fire
	_next_fire = (_next_fire + 1) % ash.size()
	_fires = _fires.filter(func(f): return f[0] != i)
	_fires.append([i, who, 0.0])
	_feed(_fires[-1])
	for p in [ash[i], embers[i], smoke[i]]:
		p.restart()
		p.emitting = true


func _feed(f: Array) -> void:
	var c: Transform3D = f[1].wound_at()
	var grown := smoothstep(0.0, 0.7, f[2])
	var middle: Vector3 = c.origin.lerp(f[1].middle(), grown)
	for l in [ash, embers, smoke]:
		var p: CPUParticles3D = l[f[0]]
		p.global_position = middle
		p.emission_box_extents = Vector3.ONE * lerpf(0.08, 0.34, grown) if l != smoke else Vector3.ONE * lerpf(0.05, 0.22, grown)


## Draws everything once, far too small to see, so nothing stutters the first time (the load screen
## is still up).
func warm(at: Vector3) -> void:
	hit(at, Vector3.UP, Vector3.UP, false)
	_stain(at, Vector3.BACK, 0.01, 1.0)
	puff(at, 0.1)
	shot(at, Vector3.UP, at + Vector3.UP * 0.02, at, Vector3.UP)
	_blaze.scale = Vector3.ONE * 0.01
	spark(at, Vector3.UP, Vector3.DOWN)
	throw(hero.pistol.case_mesh, hero.pistol.mat, Transform3D(Basis(), at), Vector3.ZERO, 0.2)
	for p in [ash[0], embers[0], smoke[0]]:
		p.global_position = at
		p.restart()
		p.emitting = true
	_draw_streak([[at, at + Vector3(0, 0.01, 0)], [at + Vector3(0.01, 0, 0), at + Vector3(0.01, 0.01, 0)]])


func clear() -> void:
	_flash_t = 9.0
	_stain_n = 0
	stains.multimesh.visible_instance_count = 0
	for o in _things:
		o.node.visible = false
	for l in [blood, mist, sparks, ash, embers, smoke, dust, gunsmoke, grit]:
		for p in l:
			p.restart()
			p.emitting = false
	_im.clear_surfaces()


func _process(d: float) -> void:
	_now += d
	_stain_mat.set_shader_parameter("now", _now)
	_flash_t += d
	var glow := exp(-_flash_t * 34.0) * 5.5 if _flash_t < 0.16 else 0.0
	RenderingServer.global_shader_parameter_set("flash", Vector4(_flash_at.x, _flash_at.y, _flash_at.z, glow))
	_blaze.visible = _flash_t < 0.045
	_line.visible = _flash_t < 0.05
	_line_im.clear_surfaces()
	if _line.visible:
		var a := 1.0 - _flash_t / 0.05
		var cam := get_viewport().get_camera_3d()
		var along: Vector3 = (_line_ends[1] - _line_ends[0]).normalized()
		var side := along.cross((_line_ends[0] as Vector3) - (cam.global_position if cam != null else Vector3.UP * 9.0)).normalized() * 0.006
		_line_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for e in [[_line_ends[0], 0.0], [(_line_ends[0] as Vector3).lerp(_line_ends[1], 0.4), 0.30 * a], [_line_ends[1], 0.45 * a]]:
			for s in [1.0, -1.0]:
				_line_im.surface_set_color(Color(1, 1, 1, e[1]))
				_line_im.surface_add_vertex(e[0] + side * s)
		_line_im.surface_end()
	_fly(d)
	for b in _burns:
		b[3] += d
		if b[1].alive():
			embers[b[0]].global_position = b[1]._chest() * b[2]
	_burns = _burns.filter(func(b): return b[3] < 0.9)
	for f in _fires:
		f[2] += d
		_feed(f)
	_fires = _fires.filter(func(f): return f[2] < 2.6 and f[1].state == f[1].BURNING)
	_im.clear_surfaces()
	if hero == null or hero.state != hero.SWING:
		return
	var m: Dictionary = hero.Swings.ALL[hero.swing]
	var t: float = hero.swing_t
	if m.has("limb") or m.has("fire") or m.has("grab") or m.has("dash") or t < m.hit[0] or t > m.hit[1] + TRAIL_TIME:
		return
	var rows := []
	for i in TRAIL + 1:
		var e: Array = hero.blade_at(clampf(t - TRAIL_TIME * i / TRAIL, m.hit[0], minf(t, m.hit[1])))
		rows.append([(e[0] as Vector3).lerp(e[1], 0.42), e[1]])
	_draw_streak(rows)


func _draw_streak(rows: Array) -> void:
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in rows.size():
		var a := 1.0 - float(i) / maxf(rows.size() - 1, 1)
		a *= a
		_im.surface_set_color(Color(0.0, 0.0, 0.0, 0.0))
		_im.surface_add_vertex(rows[i][0])
		_im.surface_set_color(Color(0.62, 0.66, 0.74, 0.34 * a))
		_im.surface_add_vertex(rows[i][1])
	_im.surface_end()
