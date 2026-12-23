extends Node3D
## The cars that drive along Merrow Street, and those left standing in its lanes. They come out of the haze at one
## end, keep to their lane and side of the road, go into the haze at the other and are sent again some seconds later.
##
## A mode says what there is: drive(how many at once, which lanes), stand(cars left in the road), send(one car now),
## clear(). `held` keeps the street as in LEFT, whatever a mode asks for: nobody drives (the checks of everything else).
##
## What they do about people: a driver sees Dominic in his way, brakes, blows his horn, waits a little and goes round
## him by the lane beside; if there is no way round he pushes on at a walk. Stepping out too close he is hit: hurt and
## thrown aside, never killed. A vampire who hunts gets no such care: he is knocked over; one who only stands there is
## gone round, and in front of the Doorman a car stops.
##
## All of them are two MultiMeshes (one for each model), one of glows and one of cards on the road: four draw calls,
## however many cars. Their bodies are on the props' physics layer, which stops him, them and bullets but not the
## camera.

const WS = preload("res://scripts/world_scale.gd")
const Street = preload("res://scripts/street.gd")
const Vehicles = preload("res://scripts/vehicles.gd")

signal honked(at: Vector3, long: bool)
signal braked(at: Vector3, hard: float)
signal hit(who: Node3D, at: Vector3, speed: float) # him or one of them

const LANES := [[4.95, -1.0], [1.65, -1.0], [-1.65, 1.0], [-4.95, 1.0]] # x, which way (z)
const FROM := 146.0 # metres from the middle, in the haze, where they come from; and as far on the other side they go
const HAZE := [100.0, 138.0] # nothing of the haze has him till here, all of him from there on
const SPEED := [7.4, 9.6]
const GENTLE := 3.2 # m/s/s
const HARD := 8.0
const STARTLED := 0.3 # seconds before his foot is on the brake
const PULL := 2.4
const SEES := 24.0 # metres ahead that a driver looks
const WAIT := 2.3 # seconds he waits for somebody in his way before he goes round him
const PUSH := 9.0 # and if he cannot, before he pushes on
const HURTS := 2.6 # m/s: slower than this he only shoves
const DAMAGE := [8.0, 24.0] # to him, at HURTS and at 10 m/s
const SPARES := 5.0 # what he is always left with
const DAMAGE_THEM := 24.0
const MOST := 8
const FULL := [30.0, 7.0] # metres from the camera: farther off a car is the light model (the second: Phone Mode)
const END_WITH_HIM := 80.0 # with him on its roof a car goes no further than this

## The model's own metres (the lenses, the wheels) and what it is scaled to.
const MODELS := {
	"sedan": {"file": "sedan70", "size": WS.SEDAN, "wheels": Vector4(1.622, -1.42, 0.366, 2.7), "r": 0.366, "out": 0.925, "head": Vector4(0.76, 0.605, 0.745, 0.075), "tail": Vector4(0.50, 0.92, 0.70, 0.86), "man": Vector3(0.38, 1.13, -0.05)},
	"pickup": {"file": "pickup70", "size": WS.PICKUP, "wheels": Vector4(1.71, -1.32, 0.37, 2.6), "r": 0.37, "out": 0.95, "head": Vector4(0.70, 0.70, 0.80, 0.105), "tail": Vector4(0.80, 0.90, 0.69, 1.02)},
}
const PAINTS := [Color(0.20, 0.025, 0.02), Color(0.025, 0.04, 0.09), Color(0.16, 0.16, 0.16), Color(0.24, 0.19, 0.12), Color(0.03, 0.03, 0.034), Color(0.03, 0.11, 0.11), Color(0.36, 0.35, 0.32)]
## Six standing in the lanes: only for the checks that want a street where nothing moves (`held`). [pickup?, x, z, way, turn, paint]
const LEFT := [
	[false, 4.95, 24.0, -1.0, 0.0, Color(0.025, 0.025, 0.028)], [false, 1.75, 6.5, -1.0, 0.03, Color(0.16, 0.16, 0.16)],
	[true, 4.8, -37.0, -1.0, -0.02, Color(0.20, 0.025, 0.02)], [false, 1.7, -58.0, -1.0, 0.0, Color(0.025, 0.04, 0.09)],
	[false, -4.9, -41.0, 1.0, 0.0, Color(0.24, 0.19, 0.12)], [true, -1.8, -66.0, 1.0, 0.05, Color(0.36, 0.35, 0.32)],
]


class Car:
	extends RefCounted
	var on := false # out in the street
	var stands := false # left there: it never moves
	var kind := "sedan"
	var paint := Color.WHITE
	var half := Vector2.ZERO # width, length
	var way := 1.0 # +1 toward +z
	var x := 0.0
	var z := 0.0
	var turn := 0.0 # off the straight, to its left
	var lane := 0
	var v := 0.0
	var a := 0.0
	var wants := 8.0
	var spin := 0.0
	var dip := 0.0
	var dip_v := 0.0
	var lamps := 0.0 # brake lights
	var due := 0.0 # seconds till it is sent again
	var once := false # sent by a mission: not again
	var waited := 0.0 # seconds it has stood for somebody
	var horn := 0.0 # seconds till it may be blown again
	var moved := 9.0 # seconds since it last changed lanes
	var still := 0.0
	var saw := 0.0 # seconds he has had Dominic in his way
	var shy := 0.0 # seconds the driver still has his foot off: he has just hit somebody, or has one on the roof
	var closed := false # the way round it is known (way.gd)
	var rides := 0.0 # seconds he has been on it
	var struck := {} # who it has hit -> seconds ago
	var body: StaticBody3D
	var solids := {} # kind -> its shapes
	var top := {} # its entry in street.gd `tops`
	var at := Transform3D.IDENTITY
	var why := "" # what it waits for (the checks read this)

	func yaw() -> float:
		return (0.0 if way > 0.0 else PI) + turn

	func fwd() -> Vector3:
		return Vector3(sin(yaw()), 0, cos(yaw()))


var street: Node3D
var hero: CharacterBody3D
var folk: Array = [] # the vampires
var ways: Array = [] # path-finding grids (way.gd) that have to know where one stands
var held := false: # nobody drives, those in LEFT stand there
	set(yes):
		held = yes
		clear()
var seen := {"sent": 0, "gone": 0, "hits": 0, "knocked": 0, "horns": 0} # (the checks read this)
var cars: Array[Car] = []
var _shown := {} # MultiMesh: the node that shows it
var _many := 0
var _lanes: Array = [0, 1, 2, 3]
var _bodies := {} # kind, and kind + " far" -> MultiMesh
var _box := {} # kind -> the size of its model
var _road := MultiMesh.new()
var _glow := MultiMesh.new()
var _stood := 0.0 # seconds he has been on the road without getting anywhere
var _stood_at := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Traffic"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.randomize()


func setup(s: Node3D, h: CharacterBody3D, f: Array) -> void:
	street = s
	hero = h
	folk = f
	for i in MOST:
		var c := Car.new()
		c.body = StaticBody3D.new()
		c.body.collision_layer = 0
		c.body.collision_mask = 0
		c.body.position.y = -60.0
		add_child(c.body)
		for k in MODELS:
			c.solids[k] = []
			for hull in Vehicles.SOLID[k]:
				var n := CollisionShape3D.new()
				var p := ConvexPolygonShape3D.new()
				var pts := PackedVector3Array()
				for q in hull:
					pts.append(Vector3(q[2], q[1], q[0]))
					pts.append(Vector3(-q[2], q[1], q[0]))
				p.points = pts
				n.shape = p
				n.disabled = true
				c.body.add_child(n)
				c.solids[k].append(n)
		cars.append(c)
	for k in MODELS:
		var paint := _stuff(k)
		_bodies[k] = _mm(_model(k), paint, 1)
		_box[k] = _bodies[k].mesh.get_aabb()
		_bodies[k + " far"] = _mm(_model(k, true), paint, 1)
	var flat := PlaneMesh.new() # (x -0.5 to 0.5, z 0 to 1: car_road.gdshader makes it as long as it has to be)
	flat.size = Vector2.ONE
	flat.center_offset = Vector3(0, 0, 0.5)
	var on_road := ShaderMaterial.new()
	on_road.shader = load("res://shaders/car_road.gdshader")
	on_road.set_shader_parameter("albedo_arr", street.albedo_arr)
	on_road.set_shader_parameter("spill_map", street.spill_tex)
	_road = _mm(flat, on_road, 2)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_glow = _mm(q, street.mats.halo, 1)
	_draw()


func _mm(mesh: Mesh, mat: Material, layer: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = MOST * (4 if mesh is QuadMesh else 1)
	m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-9, 0, -170), Vector3(18, 5, 340))
	add_child(mi)
	_shown[m] = mi
	return m


func _stuff(k: String) -> ShaderMaterial:
	var from: ShaderMaterial = street.mats[MODELS[k].file]
	var m: ShaderMaterial = from.duplicate()
	m.shader = load("res://shaders/car_drives.gdshader")
	for n in ["wheels", "head", "tail"]:
		m.set_shader_parameter(n, MODELS[k][n])
	return m


## A car's triangles but for its wheels.
static func no_wheels(o: Dictionary, a: Array) -> PackedInt32Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var was: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var ix := PackedInt32Array()
	for i in range(0, was.size(), 3):
		var on := false
		for w in 2:
			var far := 0.0
			for j in 3:
				var p := v[was[i + j]]
				far = maxf(far, Vector2(p.z - o.wheels[w], p.y - o.wheels.z).length() if absf(p.x) > 0.5 else 9.0)
			on = on or far < o.r * 1.09
		if not on:
			ix.append_array([was[i], was[i + 1], was[i + 2]])
	return ix


## The parked cars' model with wheels that turn in place of its own (UV2.x: 1 front, 2 rear; the shader turns and
## paints them), and somebody at the wheel of the one with open windows (3).
## `far`: the light one (tools/make_far_cars.gd), with wheels of a few triangles and nobody in it.
func _model(k: String, far := false) -> ArrayMesh:
	var o: Dictionary = MODELS[k]
	var a: Array = (load("res://assets/vehicles/%s%s.res" % [o.file, "_far" if far else ""]) as Mesh).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if far else no_wheels(o, a)
	var part := PackedVector2Array()
	part.resize(v.size())
	var r: float = o.r
	var put := func(p: Vector3, d: Vector3, what: int) -> void:
		v.append(p)
		n.append(d)
		uv.append(Vector2(float(what < 3 and absf(p.x) < o.out - 0.2), 0)) # (1: the side of the wheel nobody polishes)
		t.append_array([0, 0, 1, 1])
		part.append(Vector2(what, 0))
	var ROUND := 8 if far else 12
	var rings: Array = [[o.out - 0.22, 1.0, 0.0], [o.out, 1.0, 0.0], [o.out, 1.0, 1.0], [o.out, 0.0, 1.0]] if far else [[o.out - 0.22, 0.0, -1.0], [o.out - 0.22, 1.0, -1.0], [o.out - 0.22, 1.0, 0.0], [o.out - 0.03, 1.0, 0.0], [o.out - 0.03, 1.0, 0.75], [o.out, 0.90, 1.0], [o.out - 0.01, 0.64, 1.0], [o.out - 0.045, 0.56, 1.0], [o.out - 0.03, 0.22, 1.0], [o.out + 0.005, 0.12, 1.0], [o.out + 0.005, 0.0, 1.0]]
	for w in 2:
		for s in [-1.0, 1.0]:
			# rings from inside the arch out over the tread and in to the hub: [x, radius, how far its normal looks out]
			for q in rings:
				for j in ROUND + 1:
					var d := Vector3(0, cos(TAU * j / ROUND), sin(TAU * j / ROUND))
					put.call(Vector3(s * q[0], o.wheels.z, o.wheels[w]) + d * q[1] * r, (d * (1.0 - absf(q[2])) + Vector3(s * q[2], 0, 0)).normalized(), w + 1)
			var first := v.size() - rings.size() * (ROUND + 1)
			for i in rings.size() - 1:
				for j in ROUND:
					if i != 1 and i != 3:
						var q := first + i * (ROUND + 1) + j
						var l := [q, q + 1, q + ROUND + 1, q + 1, q + ROUND + 2, q + ROUND + 1]
						if s > 0.0:
							l.reverse()
						ix.append_array(l)
	if o.has("man") and not far:
		for ball in [[o.man, Vector3(0.10, 0.145, 0.115)], [o.man + Vector3(0, -0.36, -0.05), Vector3(0.25, 0.25, 0.13)], [o.man + Vector3(0, -0.24, 0.24), Vector3(0.24, 0.05, 0.16)]]:
			var first := v.size()
			for i in 5:
				for j in 7:
					var d := Vector3(sin(PI * i / 4.0) * cos(TAU * j / 6.0), cos(PI * i / 4.0), sin(PI * i / 4.0) * sin(TAU * j / 6.0))
					put.call(ball[0] + d * ball[1], d, 3)
			for i in 4:
				for j in 6:
					var q := first + i * 7 + j
					ix.append_array([q, q + 1, q + 7, q + 1, q + 8, q + 7])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_TANGENT] = t
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = part
	out[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m


# ---------------------------------------------------------------- what a mode asks for
## So many cars at once from now on, in these lanes (LANES). 0: no more come, and those that are out drive on and
## are gone.
func drive(many: int, lanes := [0, 1, 2, 3]) -> void:
	_many = 0 if held else many
	_lanes = lanes


## So many cars under way at once, already spread along the street; none close to `away`.
func fill(many: int, away: Vector3, lanes := [0, 1, 2, 3]) -> void:
	drive(many, lanes)
	for i in _many:
		var c := _free()
		if c == null:
			return
		for tries in 12:
			var l: int = lanes[(i + tries) % lanes.size()]
			var z := _rng.randf_range(-95.0, 95.0)
			if absf(z - away.z) > 26.0 and _room(l, z, 20.0):
				_out(c, l, z)
				c.v = c.wants
				break
	_draw()


func _room(lane: int, z: float, far: float) -> bool:
	return not cars.any(func(o): return o.on and absf(o.x - LANES[lane][0]) < 2.4 and absf(o.z - z) < far)


## One car now, from the haze: `lane` 0 and 1 drive to -z, 2 and 3 to +z.
func send(lane: int, speed := 9.0, kind := "sedan", paint := Color(0.16, 0.16, 0.16)) -> Car:
	var c := _free()
	if c == null or held:
		return null
	c.kind = kind
	_out(c, lane, -FROM * LANES[lane][1])
	c.paint = paint
	c.wants = speed
	c.v = speed
	c.once = true
	return c


## No more come, and those still hidden in the haze stay there. Who is out drives on: the street is empty soon after.
func ebb() -> void:
	_many = 0
	for c in cars:
		if c.on and not c.stands and not c.once and c.z * c.way < -HAZE[1] + 14.0:
			_away(c)


## Cars left standing, see LEFT.
func stand(list: Array) -> void:
	if held and list != LEFT:
		return
	for q in list:
		if cars.any(func(o): return o.on and o.stands and o.x == q[1] and o.z == q[2]):
			continue
		var c := _free()
		if c == null:
			return
		c.kind = "pickup" if q[0] else "sedan"
		_out(c, [0, 1, 2, 3].filter(func(l): return absf(LANES[l][0] - q[1]) < 1.0)[0], q[2])
		c.x = q[1]
		c.turn = q[4]
		c.paint = q[5]
		c.stands = true
		c.wants = 0.0
		c.v = 0.0
		_put(c)
		_close(c, true)
	_draw()


## None at all, at once: for a cut, never in his sight.
func clear() -> void:
	_many = 0
	for c in cars:
		if c.on:
			_away(c)
		c.due = 0.0
	if hero != null:
		hero.carried = Vector3.ZERO
	if held:
		stand(LEFT)
	_draw()


func out() -> Array:
	return cars.filter(func(c): return c.on and not c.stands)


# ---------------------------------------------------------------- on and off the street
func _free() -> Car:
	for c in cars:
		if not c.on:
			return c
	return null


func _out(c: Car, lane: int, z: float) -> void:
	c.on = true
	c.stands = false
	c.once = false
	c.lane = lane
	c.way = LANES[lane][1]
	c.x = LANES[lane][0]
	c.z = z
	c.turn = 0.0
	c.wants = _rng.randf_range(SPEED[0], SPEED[1])
	c.paint = PAINTS[_rng.randi() % PAINTS.size()]
	c.v = c.wants
	c.a = 0.0
	c.dip = 0.0
	c.dip_v = 0.0
	c.lamps = 0.0
	c.waited = 0.0
	c.horn = 0.0
	c.moved = 9.0
	c.still = 0.0
	c.shy = 0.0
	c.saw = 0.0
	c.rides = 0.0
	c.struck.clear()
	var s: Vector3 = MODELS[c.kind].size
	c.half = Vector2(s.y, s.x) * 0.5
	c.top = {"kind": c.kind, "at": Vector3.ZERO, "x": Vector2.RIGHT, "z": Vector2.DOWN, "hw": c.half.x, "hl": c.half.y, "far": c.half.length(), "base": 0.0, "under": 0.0}
	street.tops.append(c.top)
	c.body.collision_layer = 2
	for k in c.solids:
		for n in c.solids[k]:
			n.disabled = k != c.kind
	_put(c)
	seen.sent += 0 if c.stands else 1


func _away(c: Car) -> void:
	_close(c, false)
	c.on = false
	street.tops.erase(c.top)
	c.body.collision_layer = 0
	c.body.position.y = -60.0
	for n in c.solids[c.kind]:
		n.disabled = true


func _put(c: Car) -> void:
	c.at = Transform3D(Basis(Vector3.UP, c.yaw()), Vector3(c.x, 0, c.z))
	c.body.transform = c.at
	c.top.at = c.at.origin
	var f := c.fwd()
	c.top.z = Vector2(f.x, f.z)
	c.top.x = Vector2(f.z, -f.x)


func _close(c: Car, yes: bool) -> void:
	if c.closed == yes:
		return
	c.closed = yes
	for w in ways:
		if yes:
			w.stand(c, c.at, c.half)
		else:
			w.go(c)


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if hero == null or delta <= 0.0:
		return
	if hero.global_position.distance_to(_stood_at) > 2.5:
		_stood_at = hero.global_position
		_stood = 0.0
	_stood += delta
	var on := _under_him()
	hero.carried = Vector3.ZERO
	var going := 0
	for c in cars:
		if c.on and not c.stands:
			going += 1
			_steer(c, delta, c == on)
	var many := _many
	if Settings.phone_mode and many > 2 and folk.filter(func(f): return f.model.visible and f.alive() and f.global_position.distance_to(hero.global_position) < 25.0).size() >= 4:
		many = 2 # (a phone has enough to draw then)
	for c in cars:
		if not c.on and going < many:
			c.due -= delta
			if c.due <= 0.0:
				_try(c)
				going += 1 if c.on else 0
	for c in cars:
		if c.on:
			_people(c, delta, on)
	_draw()


## Sends one from the haze, if there is room behind the last.
func _try(c: Car) -> void:
	var l: int = _lanes[_rng.randi() % _lanes.size()]
	c.due = 0.6
	if not _room(l, -FROM * LANES[l][1], 22.0):
		return
	c.kind = "pickup" if _rng.randf() < 0.34 else "sedan"
	_out(c, l, -FROM * LANES[l][1])
	c.due = _rng.randf_range(0.6, 6.5) # (for the next time)


## The car whose bonnet, roof or bed he stands on.
func _under_him() -> Car:
	var p := hero.global_position
	if hero.leap.air or p.y < 0.4:
		return null
	for c in cars:
		if c.on and not c.stands and Vector2(p.x - c.x, p.z - c.z).length() < 3.0:
			var l := c.at.affine_inverse() * p
			if absf(l.x) < c.half.x and absf(l.z) < c.half.y and absf(p.y - Vehicles.top_of(c.kind, absf(l.x), l.z)) < 0.2:
				return c
	return null


## He must not be touched now: a finisher, or one of them has him by the shoulders.
func _spared() -> bool:
	return hero.state == hero.HELD or (hero.state == hero.SWING and hero.safe_t <= 0.0 and hero.safe())


## How far ahead of the bumper `p` is, if the car would come within `wide` metres of it in the lane it goes to.
func _ahead(c: Car, p: Vector3, wide: float, lane: int) -> float:
	var d := (p.z - c.z) * c.way
	if d < 0.0 or d - c.half.y > SEES + 6.0:
		return INF
	var to: float = LANES[lane][0]
	var x := lerpf(c.x, to, smoothstep(0.0, maxf(absf(to - c.x) * 2.6, 3.0), d - 1.2))
	if absf(p.x - x) > c.half.x + wide:
		return INF
	return maxf(d - c.half.y, 0.0)


## What is in its way in that lane: [metres, room to leave, its speed along the lane, what]
func _way(c: Car, lane: int) -> Array:
	var best := [INF, 0.0, 0.0, ""]
	var put := func(d: float, room: float, speed: float, what: String) -> void:
		if d - room < best[0] - best[1]:
			best[0] = d
			best[1] = room
			best[2] = speed
			best[3] = what
	for o in cars:
		if o != c and o.on:
			var d := _ahead(c, Vector3(o.x, 0, o.z), o.half.x + 0.12, lane)
			if d < INF:
				put.call(d - o.half.y, 2.4 + 0.35 * c.v * (0.0 if o.stands else 1.0), maxf(o.v * c.way * o.way, 0.0), "left" if o.stands else "car")
	var h := hero.global_position
	if h.y < 0.4 or hero.leap.air:
		var v: Vector3 = hero.velocity if hero.state == hero.MOVE and hero.ground_speed > 0.2 else Vector3.ZERO
		var far := maxf((h.z - c.z) * c.way - c.half.y, 0.0)
		var soon := h + v * clampf(far / maxf(c.v, 1.0) * 0.8, 0.0, 0.7)
		if absf(h.x) < WS.ROAD_HALF - 0.1:
			for p in [h, soon]:
				put.call(_ahead(c, p, 0.62, lane), 3.6, 0.0, "him")
	for f in folk:
		if not f.model.visible or not f.alive() or f.global_position.y > 0.6 or absf(f.global_position.x) > WS.ROAD_HALF - 0.3:
			continue
		var d := _ahead(c, f.global_position, 0.30 + 0.28 * f.bulk, lane)
		if d == INF:
			continue
		if f.tough or f.state == f.KNOCKED or f.state == f.HELD or f.state == f.BITE:
			put.call(d, 2.6, 0.0, "big" if f.tough else "down")
		elif not f.mind.awake: # (one who only stands there, or walks by himself)
			put.call(d, 3.0, 0.0, "stands")
		elif c.v < HURTS: # (from a standstill nobody drives at people)
			put.call(d, 1.2, 0.0, "them")
	return best


## The lane beside, if it goes the same way and is free from well behind to well past what is in the way.
func _beside(c: Car, far: float) -> int:
	var l: int = [1, 0, 3, 2][c.lane]
	for o in cars:
		if o != c and o.on and absf(o.x - LANES[l][0]) < 2.2:
			var d: float = (o.z - c.z) * c.way
			if d > (-c.half.y - o.half.y - 0.5 if o.stands else -11.0 - maxf(o.v - c.v, 0.0) * 1.5) and d < far + (12.0 if o.stands else 9.0):
				return -1
	var there := _way(c, l)
	return l if there[0] > far + 5.0 or (there[3] == "car" and there[2] > 4.0) else -1


func _steer(c: Car, delta: float, ridden: bool) -> void:
	c.horn -= delta
	c.moved += delta
	c.shy -= delta
	var w := _way(c, c.lane)
	var gap: float = w[0] - w[1]
	var want := c.wants
	c.why = ""
	# round what is in the way
	if gap < SEES and c.moved > 1.6:
		var go := false
		match w[3]:
			"left", "stands", "big", "down":
				go = gap < 17.0
			"him":
				go = c.waited > WAIT or (_stood > 5.0 and gap > 7.0)
			"them":
				go = c.waited > 1.2
			"car":
				go = c.waited > 3.5 and w[2] < 0.5
		if go:
			var l := _beside(c, w[0])
			if l >= 0:
				c.lane = l
				c.moved = 0.0
				w = _way(c, l)
				gap = w[0] - w[1]
	var off: float = LANES[c.lane][0] - c.x
	if absf(off) > 0.5:
		want = minf(want, 5.5 if c.v > 4.0 else 4.0)
	if c.shy > 0.0:
		want = minf(want, 4.5)
	# with somebody on the roof he stops first, then goes on, not so fast, and never leaves the street with him
	if ridden:
		c.rides += delta
		if c.rides - delta <= 0.0:
			_honk(c, true)
		want = 0.0 if c.rides < 2.6 else minf(want, 6.0)
		if c.z * c.way > END_WITH_HIM - 14.0:
			want = minf(want, sqrt(2.0 * GENTLE * maxf(END_WITH_HIM - c.z * c.way, 0.0)))
	else:
		c.rides = 0.0
	# someone near its side: slower past him
	var h := hero.global_position
	if absf(h.x) < WS.ROAD_HALF and (h.z - c.z) * c.way > -1.0 and (h.z - c.z) * c.way < 12.0 and absf(h.x - c.x) < 3.0:
		want = minf(want, 7.0)
	c.saw = c.saw + delta if w[3] == "him" else 0.0
	var pushing: bool = c.waited > PUSH and w[3] in ["him", "them", "stands", "down"] or (w[3] == "them" and c.waited > 2.5)
	var most := GENTLE
	if w[0] < INF:
		var ok: float = w[2] + sqrt(2.0 * GENTLE * maxf(gap, 0.0))
		if pushing:
			ok = 1.1
		if ok < want:
			want = ok
			c.why = w[3]
			var over: float = maxf(c.v - w[2], 0.0)
			most = clampf(over * over / (2.0 * maxf(w[0] - w[1] * 0.45, 0.25)), GENTLE, 14.0 if w[3] == "him" and _spared() else (HARD if w[3] != "him" or c.saw > STARTLED else GENTLE))
			if w[3] in ["him", "them", "big", "stands"] and w[0] < 15.0 and c.horn <= 0.0 and (most > GENTLE + 0.6 or c.waited > 1.4):
				_honk(c, c.v < 1.0)
	c.waited = c.waited + delta if c.v < 0.35 and c.why != "" and not ridden else maxf(c.waited - delta * (0.0 if pushing else 2.0), 0.0)
	var was := c.v
	c.v = move_toward(c.v, want, (most if want < c.v else PULL * (1.0 - 0.5 * c.v / 12.0)) * delta)
	c.a = (c.v - was) / delta
	if c.a < -5.0 and c.lamps < 0.4:
		braked.emit(c.at.origin + Vector3.UP * 0.4, clampf(-c.a / HARD, 0.0, 1.0))
	c.lamps = move_toward(c.lamps, 1.0 if c.a < -0.7 or c.v < 0.05 else 0.0, delta * 9.0)
	# the wheel: over to its lane and straight again, as far as its speed lets it
	var full := lerpf(0.58, 0.36, clampf((c.v - 3.0) / 4.0, 0.0, 1.0))
	var to := clampf(off * c.way * 0.42, -full, full) if absf(off) > 0.02 else 0.0
	c.turn = move_toward(c.turn, to, delta * (0.25 + minf(c.v, 5.0) * 0.16) if c.v > 0.05 else 0.0)
	var f := c.fwd()
	var from := c.at
	c.x += f.x * c.v * delta
	c.z += f.z * c.v * delta
	_put(c)
	c.spin = wrapf(c.spin + c.v * delta / 0.345, -PI, PI)
	c.dip_v += ((-c.a * 0.0036 - c.dip) * 90.0 - c.dip_v * 11.0) * minf(delta, 0.034)
	c.dip += c.dip_v * minf(delta, 0.034)
	c.still = c.still + delta if c.v < 0.05 else 0.0
	_close(c, c.still > 0.35)
	if ridden: # he goes with it
		var p := hero.global_position
		var to_p := c.at * (from.affine_inverse() * p)
		hero.global_position = Vector3(to_p.x, p.y, to_p.z)
		hero.carried = f * c.v
	for n in folk:
		if n.up and n.alive() and Vector2(n.global_position.x - from.origin.x, n.global_position.z - from.origin.z).length() < 3.0:
			var l := from.affine_inverse() * (n.global_position as Vector3)
			if absf(l.x) < c.half.x and absf(l.z) < c.half.y:
				var to_n := c.at * l
				n.global_position = Vector3(to_n.x, n.global_position.y, to_n.z)
	for k in c.struck.keys():
		c.struck[k] += delta
	if c.z * c.way > FROM:
		_away(c)
		seen.gone += 1
		if c.once:
			c.due = 0.0


func _honk(c: Car, long: bool) -> void:
	if c.horn > 0.0:
		return
	c.horn = _rng.randf_range(2.4, 4.2)
	seen.horns += 1
	honked.emit(c.at * Vector3(0, 0.7, c.half.y), long)


# ---------------------------------------------------------------- whoever it meets
func _people(c: Car, delta: float, on: Car) -> void:
	if c.stands:
		return
	var p := hero.global_position
	if on != c and absf(p.z - c.z) < 4.0 and absf(p.x - c.x) < 3.0:
		var l := c.at.affine_inverse() * p
		var r := 0.31
		if absf(l.x) < c.half.x + r and absf(l.z) < c.half.y + r and p.y < _height(c, l) - 0.30:
			var fast := c.v
			var before := l.z > c.half.y - 1.1 # its nose has him; else he is at its side
			if _spared():
				if before: # (it stands on its nose rather than touch him now)
					c.v = 0.0
			else:
				var side := signf(l.x) if absf(l.x) > 0.12 else signf(-c.x * c.fwd().z) # (to the middle of the road)
				if before and fast > HURTS and not c.struck.has(hero) and not hero.dead() and hero.safe_t <= 0.0:
					c.struck[hero] = 0.0
					c.shy = 2.5
					seen.hits += 1
					_honk(c, true)
					var out_ := c.at.basis * Vector3(side, 0, 0.35).normalized()
					var hurts := minf(lerpf(DAMAGE[0], DAMAGE[1], clampf((fast - HURTS) / (10.0 - HURTS), 0.0, 1.0)), maxf(hero.health - SPARES, 0.0))
					hit.emit(hero, p + Vector3.UP * 0.7, fast)
					hero.struck_by(hurts, p - out_, "car")
				_shove(hero, c, l, side, r, before, delta)
	for f in folk:
		var at: Vector3 = f.global_position
		if not f.model.visible or not f.alive() or f.up or absf(at.z - c.z) > 4.2 or absf(at.x - c.x) > 3.2 or f.state == f.HELD or f.state == f.BITE:
			continue
		var l := c.at.affine_inverse() * at
		var r: float = 0.30 * f.bulk
		if absf(l.x) > c.half.x + r or absf(l.z) > c.half.y + r:
			continue
		var before := l.z > c.half.y - 1.1
		var side := signf(l.x) if absf(l.x) > 0.1 else (1.0 if _rng.randf() < 0.5 else -1.0)
		if before and f.told.is_valid() and not f.mind.awake: # (one a mission leads about: it stops dead rather than touch her)
			c.v = 0.0
		elif before and c.v > HURTS and c.struck.get(f, 9.0) > 1.6 and f.state != f.KNOCKED:
			c.struck[f] = 0.0
			c.shy = 1.2
			seen.knocked += 1
			var fast := c.v
			hit.emit(f, at + Vector3.UP * 0.8, fast)
			var out_ := c.at.basis * Vector3(side * 0.75, 0, 0.65).normalized()
			f.hurt(DAMAGE_THEM * clampf(fast / 8.0, 0.5, 1.2), true, at + Vector3.UP * 0.8, c.fwd(), at - out_, 3.0 + fast * 0.35, "body", "car")
			if f.tough:
				c.v = 0.0
		if f.tough:
			c.v = minf(c.v, 0.6)
		if f.alive():
			_shove(f, c, l, side, r, before, delta)


func _height(c: Car, l: Vector3) -> float:
	return Vehicles.top_of(c.kind, minf(absf(l.x), c.half.x - 0.12), clampf(l.z, -c.half.y + 0.15, c.half.y - 0.15))


## Out of it: before the nose he is carried along and off to one side, at its side he is put beside it.
func _shove(who: Node3D, c: Car, l: Vector3, side: float, r: float, before: bool, delta: float) -> void:
	if before:
		l.z = maxf(l.z, c.half.y + r)
		l.x += side * maxf(2.6, c.v * 0.6) * delta
	elif l.z < -c.half.y + 0.3:
		l.z = -c.half.y - r
	else:
		l.x = side * (c.half.x + r)
	var p := c.at * l
	who.global_position = Vector3(p.x, maxf(who.global_position.y, Street.ground_y(p.x, p.z)), p.z)


# ---------------------------------------------------------------- the picture
func _draw() -> void:
	var n := {}
	for k in _bodies:
		n[k] = 0
	var many := 0
	var near: float = FULL[1 if Settings.phone_mode else 0]
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for c in cars:
		if not c.on or cam != null and (c.at.origin - cam.global_position).dot(-cam.global_basis.z) < -21.0: # (behind it, and its light too)
			continue
		var o: Dictionary = MODELS[c.kind]
		var s: Vector3 = o.size
		var k: String = c.kind if cam == null or c.at.origin.distance_to(cam.global_position) < near else c.kind + " far"
		var m: MultiMesh = _bodies[k]
		var i: int = n[k]
		n[k] = i + 1
		var box: AABB = _box[c.kind]
		var gone := smoothstep(HAZE[0], HAZE[1], absf(c.z))
		var scl := Vector3(s.y / box.size.x, s.z / box.size.y, s.x / box.size.z)
		m.set_instance_transform(i, c.at * Transform3D(Basis.from_scale(scl), Vector3.ZERO))
		m.set_instance_color(i, c.paint)
		m.set_instance_custom_data(i, Color(c.spin, c.dip, c.lamps, gone))
		_road.set_instance_transform(many, Transform3D(c.at.basis, c.at.origin + Vector3.UP * 0.016))
		_road.set_instance_custom_data(many, Color(c.half.x, c.half.y, c.lamps, 1.0 - gone))
		var lit := 1.0 - smoothstep(118.0, 144.0, absf(c.z)) # (his lamps come through the haze before he does)
		for j in 4:
			var front := j < 2
			var lens: Vector3 = Vector3(o.head.x if front else (o.tail.x + o.tail.y) * 0.5, o.head.z if front else (o.tail.z + o.tail.w) * 0.5, box.end.z if front else box.position.z) * scl
			lens = Vector3(lens.x * (1.0 if j % 2 else -1.0), lens.y - c.dip * lens.z, lens.z + (0.12 if front else -0.1))
			var g := many * 4 + j
			_glow.set_instance_transform(g, Transform3D(Basis(), c.at * lens))
			var col := Color(1.0, 0.86, 0.62) * 0.55 if front else Color(1.0, 0.07, 0.03) * (0.42 + 0.7 * c.lamps)
			_glow.set_instance_color(g, Color(col.r * lit, col.g * lit, col.b * lit, 1.0))
			_glow.set_instance_custom_data(g, Color(3.0 if front else 1.9 + 0.7 * c.lamps, 0, 0, 0))
		many += 1
	for k in _bodies:
		_bodies[k].visible_instance_count = n[k]
	_road.visible_instance_count = many
	_glow.visible_instance_count = many * 4
	for mm in _shown:
		_shown[mm].visible = mm.visible_instance_count > 0
