extends Node3D
## What a hit throws off, from a few small pools made once: dark blood, the silver's sparks, the
## embers, ash and hanging smoke a vampire goes up in, the dust of a fall, and the faint streak the blade leaves in the wet air. All cheap: at most a few
## draw calls, and only while they last.

const HeroAnim = preload("res://scripts/hero_anim.gd")
const TRAIL := 9 # pieces of the blade's streak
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


func _init() -> void:
	name = "Effects"
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	var soft := _dot()
	for i in 3:
		var b := _pool(blood, 22, 0.55)
		b.mesh = _drop()
		b.material_override = _mat(Color(0.20, 0.006, 0.008), null, false)
		b.particle_flag_align_y = true
		b.gravity = Vector3(0, -9.0, 0)
		b.spread = 30.0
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
		var a := _pool(ash, 42, 1.9)
		a.explosiveness = 0.0
		a.mesh = _card(0.035)
		a.material_override = _mat(Color(0.10, 0.092, 0.086, 0.9), soft, false)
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
		var e := _pool(embers, 26, 1.0)
		e.explosiveness = 0.0
		e.mesh = _card(0.02)
		e.material_override = _mat(Color(1.0, 0.42, 0.12), soft, true)
		e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		e.gravity = Vector3(0.15, 0.9, 0.05)
		e.spread = 70.0
		e.direction = Vector3.UP
		e.initial_velocity_min = 0.2
		e.initial_velocity_max = 1.3
		e.scale_amount_min = 0.5
		e.scale_amount_max = 1.5
		e.scale_amount_curve = _curve([[0, 1], [0.6, 0.9], [1, 0]])
		var k := _pool(smoke, 10, 2.6)
		k.explosiveness = 0.35
		k.mesh = _card(0.62)
		k.material_override = _mat(Color(0.075, 0.066, 0.062, 0.6), soft, false)
		k.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		k.gravity = Vector3(0.05, 0.22, 0.02)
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
	puff(at, 0.1)
	for p in [ash[0], embers[0], smoke[0]]:
		p.global_position = at
		p.restart()
		p.emitting = true
	_draw_streak([[at, at + Vector3(0, 0.01, 0)], [at + Vector3(0.01, 0, 0), at + Vector3(0.01, 0.01, 0)]])


func clear() -> void:
	for l in [blood, mist, sparks, ash, embers, smoke, dust]:
		for p in l:
			p.restart()
			p.emitting = false
	_im.clear_surfaces()


func _process(d: float) -> void:
	for f in _fires:
		f[2] += d
		_feed(f)
	_fires = _fires.filter(func(f): return f[2] < 2.6 and f[1].state == f[1].BURNING)
	_im.clear_surfaces()
	if hero == null or hero.state != hero.SWING:
		return
	var m: Dictionary = hero.Swings.ALL[hero.swing]
	var t: float = hero.swing_t
	if m.has("limb") or t < m.hit[0] or t > m.hit[1] + TRAIL_TIME:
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
