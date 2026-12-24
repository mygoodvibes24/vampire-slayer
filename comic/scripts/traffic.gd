extends Node3D
## The cars that drive along Merrow Street. They come out of the haze at one end, keep to their lane, go into the haze
## at the other, and some seconds later the same car comes back the other way.
##
## Nothing here can overlap: before a car moves it measures how much room it has to the next car, to anybody on foot and
## to the edge of a fight (room()), and it never goes further than that. It brakes early enough that this is seldom felt.
##   people   it stops 3 m short of whoever is in its way or steps toward it, blows its horn, and waits
##   a fight  `fight` is the place of one, or null: those on their way there wait well short of it and back away if it
##            comes nearer; those already past the middle drive on out of it
##
## Three kinds, each one MultiMesh, and one of haze round the headlamps: four draw calls, however many cars.
## Their bodies are on the layer that stops the camera (as high as they are) and on the props' (man-high, so that nobody
## lands on one).

const WS = preload("res://scripts/world_scale.gd")
const Street = preload("res://scripts/street.gd")

signal honked(at: Vector3)
signal braked(at: Vector3, hard: float)

const LANES := [[4.95, -1.0], [1.65, -1.0], [-1.65, 1.0], [-4.95, 1.0]] # x, which way (z)
const BACK := [3, 2, 1, 0] # the lane it comes back in
const MIDDLE := -14.0
const FROM := 124.0 # metres from there: in the haze (car.gdshader hides them out there)
const SPEED := [7.0, 9.8]
const GENTLE := 3.4 # m/s/s
const HARD := 9.0
const PULL := 2.3
const KEEP := 3.0 # metres it leaves before people
const NEVER := 0.65 # and nearer than this to them it never comes
const BESIDE := 0.22 # what it leaves between its side and their shoulders, or it does not go by
const ROUND := 0.10 # and so much of the air round it nobody can step into
const FIGHT := 17.0 # metres from the middle of a fight
const AWAY := [2.4, 5.0] # m/s backwards: out of its edge, out of the midst of it
const MOST := 8
## width, height, length; front axle, rear axle, wheel; headlamps: out, height
const KINDS := {
	"coupe": [Vector3(2.02, 1.42, 5.10), Vector3(1.50, -1.38, 0.335), Vector2(0.67, 0.62)],
	"wagon": [Vector3(2.08, 1.50, 5.60), Vector3(1.72, -1.52, 0.35), Vector2(0.67, 0.67)],
	"van": [Vector3(2.16, 2.12, 5.40), Vector3(1.62, -1.45, 0.36), Vector2(0.67, 0.68)],
}
const PAINTS := [Color(0.36, 0.35, 0.29), Color(0.36, 0.09, 0.09), Color(0.17, 0.22, 0.31), Color(0.13, 0.13, 0.15), Color(0.42, 0.40, 0.38), Color(0.36, 0.25, 0.13), Color(0.16, 0.24, 0.22), Color(0.27, 0.17, 0.22)]


class Car:
	extends RefCounted
	var on := false
	var kind := "coupe"
	var paint := 0
	var known := false # it has its kind and paint for good, and comes back
	var lane := 0
	var x := 0.0
	var z := 0.0
	var way := 1.0 # +1 toward +z
	var half := Vector2.ONE # width, length
	var v := 0.0 # m/s the way it faces; less than nothing: backwards
	var a := 0.0
	var wants := 8.0
	var spin := 0.0
	var dip := 0.0
	var dip_v := 0.0
	var lamps := 0.0
	var due := 0.0 # seconds till it comes (again)
	var waited := 0.0
	var still := 0.0
	var horn := 0.0
	var flees := false # a fight has come too near: it wants to go back
	var why := "" # what it waits for
	var closed := false # known to the way-finding while it stands (way.gd)
	var tall: CollisionShape3D


var hero: Node3D
var folk: Array = []
var way: RefCounted # way.gd
var fight = null # Vector3, or null
var reach := FIGHT # and how far from it they stay
var many := 0 # how many drive about
var cars: Array[Car] = []
var seen := {"sent": 0, "back": 0, "horns": 0, "stops": 0} # (the checks read this)
var rng := RandomNumberGenerator.new()
var _bodies := {}
var _paint: Array[ShaderMaterial] = []
var _glow := MultiMesh.new()
var _ground: ShaderMaterial


func _init() -> void:
	name = "Traffic"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	rng.randomize()


func setup(street: Node3D, h: Node3D) -> void:
	hero = h
	_ground = street.ground
	var tall := StaticBody3D.new()
	tall.collision_layer = 2
	tall.collision_mask = 0
	add_child(tall)
	for i in MOST:
		var c := Car.new()
		c.tall = CollisionShape3D.new()
		c.tall.shape = BoxShape3D.new()
		c.tall.disabled = true
		tall.add_child(c.tall)
		cars.append(c)
	var all: Node3D = load("res://assets/street/cars.glb").instantiate()
	for k in KINDS:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/car.gdshader")
		Street.dress(m)
		m.set_shader_parameter("axles", KINDS[k][1])
		m.set_shader_parameter("paints", PackedColorArray(PAINTS))
		_paint.append(m)
		_bodies[k] = _mm((all.find_child(k, true, false) as MeshInstance3D).mesh, m, MOST)
	all.free()
	var g := ShaderMaterial.new()
	g.shader = load("res://shaders/glow.gdshader")
	_glow = _mm(QuadMesh.new(), g, MOST * 2)
	_draw()


func _mm(mesh: Mesh, mat: Material, n: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = not mesh is QuadMesh
	m.use_colors = true # (without them this renderer hands the shader black)
	m.mesh = mesh
	m.instance_count = n
	for i in n:
		m.set_instance_color(i, Color.WHITE)
	m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-9, 0, -170), Vector3(18, 5, 320))
	add_child(mi)
	return m


# ---------------------------------------------------------------- what is asked of it
## So many cars from now on. At once: already spread along the street, none near `away`.
func drive(n: int, away := Vector3.INF) -> void:
	many = mini(n, MOST)
	if away == Vector3.INF:
		return
	for i in many:
		var c := cars[i]
		if c.on:
			continue
		for tries in 14:
			var l := (i + tries) % 4
			var z := MIDDLE + rng.randf_range(-100.0, 100.0)
			if absf(z - away.z) > 30.0 and _free_there(l, z, 17.0):
				_send(c, l, z)
				break


## Where he is: a car between the camera and him is not drawn there.
func clear_for(who: Vector3) -> void:
	for m in _paint:
		m.set_shader_parameter("who", who)


func clear() -> void:
	many = 0
	for c in cars:
		if c.on:
			_gone(c)
		c.due = 0.0
	_draw()


func out() -> Array:
	return cars.filter(func(c): return c.on)


func _free_there(lane: int, z: float, far: float) -> bool:
	return not cars.any(func(o): return o.on and o.lane == lane and absf(o.z - z) < far)


func _send(c: Car, lane: int, z: float) -> void:
	c.on = true
	if not c.known:
		c.known = true
		c.kind = KINDS.keys()[rng.randi() % 3]
		c.paint = rng.randi() % PAINTS.size()
	c.lane = lane
	c.x = LANES[lane][0]
	c.way = LANES[lane][1]
	c.z = z
	c.wants = rng.randf_range(SPEED[0], SPEED[1])
	c.v = c.wants
	c.a = 0.0
	c.dip = 0.0
	c.dip_v = 0.0
	c.waited = 0.0
	c.still = 0.0
	c.flees = false
	c.why = ""
	var s: Vector3 = KINDS[c.kind][0]
	c.half = Vector2(s.x, s.z) * 0.5
	(c.tall.shape as BoxShape3D).size = Vector3(s.x + ROUND * 2.0, 2.1, s.z + ROUND * 2.0)
	c.tall.disabled = false
	_put(c)
	seen.sent += 1


func _gone(c: Car) -> void:
	_close(c, false)
	c.on = false
	c.tall.disabled = true


func _put(c: Car) -> void:
	c.tall.position = Vector3(c.x, 1.05, c.z)


func _close(c: Car, yes: bool) -> void:
	if c.closed != yes and way != null:
		c.closed = yes
		way.shut(c.tall, yes)


# ---------------------------------------------------------------- how much room there is
## Everybody on foot who is there: [place, how wide, where he will soon be]
func _people() -> Array:
	var l := []
	if hero != null:
		var v: Vector3 = hero.velocity if hero.get("velocity") != null else Vector3.ZERO
		l.append([hero.global_position, 0.34, hero.global_position + (v * Vector3(1, 0, 1)).limit_length(5.0) * 0.7])
	for f in folk:
		if f.model.visible and f.alive():
			var p: Vector3 = f.global_position
			l.append([p, 0.34 * f.bulk, p])
	return l


## Metres it may still go the way `ahead` (+1 on, -1 back) before something: [to the bumper of a car or the edge of a
## fight, to somebody on foot, what]. `soon`: count those too who are stepping into its way.
func room(c: Car, ahead: float, who: Array, soon: bool) -> Array:
	var dir := c.way * ahead
	var most := [INF, INF, ""]
	for o in cars:
		if o == c or not o.on or o.lane != c.lane:
			continue
		var d := (o.z - c.z) * dir
		if d > 0.0:
			var free := d - c.half.y - o.half.y
			if free < most[0]:
				most[0] = free
				most[2] = "car"
	for p in who:
		for at: Vector3 in [p[0], p[2]] if soon else [p[0]]:
			if absf(at.x - c.x) > c.half.x + p[1] + BESIDE:
				continue
			var d: float = (at.z - c.z) * dir
			if d > 0.0:
				most[1] = minf(most[1], maxf(d - c.half.y - p[1], 0.0))
	return most


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	step(minf(delta, 0.05))


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	var who := _people()
	var going := 0
	for c in cars:
		if c.on:
			going += 1
			_go(c, delta, who)
	for c in cars:
		c.due -= delta
		if not c.on and going < many and c.due <= 0.0:
			var l: int = BACK[c.lane] if c.known else rng.randi() % 4
			var z: float = MIDDLE - FROM * LANES[l][1]
			if _free_there(l, z, 18.0):
				if c.known:
					seen.back += 1
				_send(c, l, z)
				going += 1
	_draw()


func _go(c: Car, delta: float, who: Array) -> void:
	c.horn -= delta
	var r := room(c, 1.0, who, true)
	var want := c.wants
	var most := GENTLE
	c.why = ""
	# somebody in the way, or another car: as fast as it can still stop
	var people: float = r[1] - KEEP
	if people < 30.0:
		var ok := sqrt(2.0 * GENTLE * maxf(people, 0.0))
		if ok < want:
			want = ok
			c.why = "people"
			most = clampf(c.v * c.v / (2.0 * maxf(r[1] - 1.0, 0.2)), GENTLE, HARD)
	var front: float = r[0] - 1.6 - 0.35 * maxf(c.v, 0.0)
	if front < 30.0:
		var ok := sqrt(2.0 * GENTLE * maxf(front, 0.0))
		if ok < want:
			want = ok
			c.why = "car"
			most = maxf(most, clampf(c.v * c.v / (2.0 * maxf(r[0] - 0.8, 0.2)), GENTLE, HARD))
	# a fight
	var deep := 0.0
	var back: bool = cars.any(func(o): return o.on and o.flees and o.lane == c.lane and (o.z - c.z) * c.way > 0.0) and r[0] < 4.0 # (the one before it does)
	if fight != null:
		var to: float = (fight.z - c.z) * c.way
		if to > 1.0: # (it lies ahead)
			var free := to - reach - c.half.y
			var ok := sqrt(2.0 * GENTLE * maxf(free, 0.0))
			if ok < want:
				want = ok
				c.why = "fight"
				most = maxf(most, clampf(c.v * c.v / (2.0 * maxf(free, 0.5)), GENTLE, HARD))
			back = back or free < -1.5
			deep = clampf(-free / 8.0, 0.0, 1.0)
	c.flees = back
	if back and c.v < 0.05 and to_end(c) > 6.0:
		want = -lerpf(AWAY[0], AWAY[1], deep)
	elif back:
		want = 0.0
	var was := c.v
	c.v = move_toward(c.v, want, (most if want < c.v and c.v > 0.0 else lerpf(PULL, 6.0, deep)) * delta)
	# and never further than there is room, whatever happened
	var step_ := c.v * delta
	var hard := room(c, 1.0 if step_ >= 0.0 else -1.0, who, false)
	var free: float = maxf(minf(hard[0] - 0.7, hard[1] - NEVER), 0.0)
	if absf(step_) > free:
		step_ = free * signf(step_)
		c.v = step_ / delta
	c.z += step_ * c.way
	c.a = (c.v - was) / delta
	if c.a < -5.5 and c.lamps < 0.4 and was > 3.0:
		braked.emit(Vector3(c.x, 0.4, c.z), clampf(-c.a / HARD, 0.0, 1.0))
	c.lamps = move_toward(c.lamps, 1.0 if c.a < -0.7 or absf(c.v) < 0.05 else 0.0, delta * 9.0)
	c.spin = wrapf(c.spin + step_ / 0.34, -PI, PI)
	var h := minf(delta, 0.034)
	c.dip_v += ((-clampf(c.a, -9.0, 9.0) * 0.0032 - c.dip) * 90.0 - c.dip_v * 11.0) * h
	c.dip += c.dip_v * h
	c.still = c.still + delta if absf(c.v) < 0.05 else 0.0
	if c.still > 0.0 and c.still - delta <= 0.0:
		seen.stops += 1
	c.waited = c.waited + delta if c.why == "people" and c.v < 0.3 else 0.0
	if c.why == "people" and c.horn <= 0.0 and (c.waited > 1.2 or most > 6.0):
		c.horn = rng.randf_range(3.0, 6.0)
		seen.horns += 1
		honked.emit(Vector3(c.x, 0.8, c.z + c.way * c.half.y))
	_close(c, c.still > 0.35)
	_put(c)
	if (c.z - MIDDLE) * c.way > FROM:
		_gone(c)
		c.due = rng.randf_range(1.5, 7.0)


func to_end(c: Car) -> float:
	return FROM + (c.z - MIDDLE) * c.way


# ---------------------------------------------------------------- the picture
func _draw() -> void:
	var n := {}
	for k in _bodies:
		n[k] = 0
	var g := 0
	var road := PackedVector4Array()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for c in cars:
		if not c.on:
			continue
		if cam != null and (Vector3(c.x, 0.7, c.z) - cam.global_position).dot(-cam.global_basis.z) < -20.0: # (behind it, and its light too)
			continue
		road.append(Vector4(c.x, c.z, c.way, 1.0))
		var at := Transform3D(Basis(Vector3.UP, 0.0 if c.way > 0.0 else PI), Vector3(c.x, 0, c.z))
		var m: MultiMesh = _bodies[c.kind]
		m.set_instance_transform(n[c.kind], at)
		m.set_instance_custom_data(n[c.kind], Color(c.spin, c.dip, c.lamps, c.paint))
		n[c.kind] += 1
		var lamp: Vector2 = KINDS[c.kind][2]
		if cam != null and (cam.global_position.z - c.z) * c.way < 0.0: # (only seen from before it)
			continue
		var dim := 1.0 - smoothstep(FROM - 22.0, FROM, absf(c.z - MIDDLE))
		for s in [-1.0, 1.0]:
			_glow.set_instance_transform(g, Transform3D(Basis.from_scale(Vector3.ONE * 2.3), at * Vector3(lamp.x * s, lamp.y - c.dip * c.half.y, c.half.y + 0.05)))
			_glow.set_instance_color(g, Color(1.0 * dim, 0.90 * dim, 0.70 * dim))
			g += 1
	for k in _bodies:
		_bodies[k].visible_instance_count = n[k]
	_glow.visible_instance_count = g
	while road.size() < 8:
		road.append(Vector4.ZERO)
	_ground.set_shader_parameter("autos", road)
