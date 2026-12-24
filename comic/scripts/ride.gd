extends Node3D
## Dominic's road into the city: out of the harbour, over the iron bridge, into Harrow Point, 1160 m, ridden by the
## player. opening.gd builds it, calls tick() and frees it when he is there.
##
## Places on it are told as metres along (`s`) and across (his left is +). The road turns by itself and he goes with
## it; the player leans him across it and gives him more speed or less. Cars come toward him on the left (everybody who
## has one is leaving); on the right some go his way, slowly. Nobody can be hurt here and nothing ends the ride:
##   a car he would run into   the motorcycle wrenches itself past at the last moment: it wobbles, sparks, loses speed
##   the edge                  it scrapes along it, much slower, and comes away again
##   a hair's breadth          carries him along: faster for a moment (RUSH); one soon after the other is counted
## Everything beside the road is one mesh of each kind, drawn many times (make/opening/ride.py), and only where he is.

const Street = preload("res://scripts/street.gd")
const Traffic = preload("res://scripts/traffic.gd")

signal close_by(at: Vector3) # he passed one by a hand
signal wrenched(at: Vector3, hard: float) # he had to throw it aside
signal scraped(at: Vector3)
signal honked(at: Vector3)

const AT := Vector3(1000, 0, 0) # where all this lies, far from Merrow Street
## [metres, degrees to his left]
const BENDS := [[46, 0], [100, 30], [40, 0], [140, -56], [30, 0], [70, 26], [364, 0], [30, 0], [90, 16], [70, 0], [100, -16], [60, 0], [34, -84], [40, 0]]
const BRIDGE := [390.0, 750.0]
const TURN := 1128.0 # where he leaves it for Merrow Street
const HALF := 7.2 # the road's half
const EDGE := 6.35 # how far across he can go
const LANES := [1.65, 4.95, -1.65, -4.95]
const SLOW := 11.0 # m/s
const CRUISE := 18.0
const FAST := 28.0
const ACROSS := 7.4 # m/s sideways at the most
const SEEN := 210.0 # metres ahead that there is anything
const BEHIND := 26.0
const RUSH := 9.0 # m/s more, for a moment after a hair's breadth
const RUSHES := 1.1 # seconds
const RAIL := 9.5 # m/s: no more than this just after he scraped along the edge
const ABOUT_FACE := 2.64 # radians the city and the moon are turned by when he is seen from in front (behind_him)
const HIS := 0.36 # half his width
const NEAR := 1.05 # metres between him and a car's side that still count as a hair's breadth
const WARNED := 0.42 # seconds before he would hit it that he is wrenched aside
## what stands along it: [part, first metre, last, every so many, sides (1 left, -1 right, 0 both), shifted by]
const ALONG := [
	["Pole", 0, 380, 32, 1, 0], ["Rail", 8, 384, 8, 0, 4], ["Tree", 20, 380, 41, -1, 0], ["Tree", 6, 370, 67, 1, 13], ["Home", 30, 350, 83, 1, 10], ["Home", 60, 340, 118, -1, 0],
	["Works", 96, 330, 122, -1, 0], ["Works", 150, 300, 200, 1, 0], ["Lamp", 20, 385, 64, 1, 0], ["Lamp", 52, 385, 64, -1, 0], ["Board", 330, 331, 50, -1, 0],
	["Gate", 390, 391, 50, 0, 0], ["Bay", 396, 749, 12, 0, 0], ["Gate", 750, 751, 50, 0, 0], ["Lamp", 414, 749, 36, 1, 0], ["Lamp", 432, 749, 36, -1, 0],
	["Lamp", 774, 1125, 36, 1, 0], ["Lamp", 756, 1125, 36, -1, 0],
]
const HOUSES := ["H1", "H2", "H4", "H3", "H5", "H2", "H1", "H4", "H5", "H3", "H2"]

var hero: Node3D
var bike: Node3D
var s := 0.0
var x := -1.65
var v := 0.0
var steer := 0.0 # what is asked, -1 right .. 1 left
var gas := 0.0 # -1 slower .. 1 faster
var auto := false # it rides itself: a scene is on
var hold := -1.0 # and this fast, or -1
var going := false
var cars: Array = [] # {s, x, v, kind, paint, spin, dip, brakes, half, passed, lane}
var seen := {"near": 0, "hit": 0, "scrape": 0, "worst": 9.0} # (the checks read this; worst: metres between him and a car at the closest)
var stay_clear: Array = [] # [from, to]: no cars there
var lean := 0.0
var road := ShaderMaterial.new()
var side := ShaderMaterial.new()
var eye_shift := 0.0
var rush := 0.0 # seconds he is still carried along
var row := 0 # so many hair's breadths, each soon after the last
var behind_him := false # a picture of him from in front: the moon and the cathedral are put at his back (they lie ahead of him)
var heaven: ShaderMaterial # the sky (street.gd)
var shake := 0.0
var knock := 0.0 # what he just met still shakes him: 1 .. 0
var length := 0.0
var rng := RandomNumberGenerator.new()
var _pos := PackedVector3Array()
var _yaw := PackedFloat32Array()
var _turn := 0.0 # radians he points off the road
var _dodge := 0.0 # how far across he is thrown, not the player's will
var _dodge_t := 0.0
var _dodged := {} # the car he is wrenched past
var _safe := 0.0
var _scrape := 0.0
var _rail := 0.0 # seconds the edge still holds him back
var _row_t := 0.0
var _turned := false
var _way := 0.0
var _mm := {}
var _put := {} # part -> [[s, transform, side]]
var _from := -999.0
var _body := {}
var _glow: MultiMesh
var _haze: MultiMesh
var _cone: MultiMesh
var _sky: MeshInstance3D
var _sky_mat := ShaderMaterial.new()
var _streak := ShaderMaterial.new()
var _spray := ShaderMaterial.new()
var _spray_at: MultiMeshInstance3D
var _paints: Array = []
var _ground := []
var _next := [60.0, 130.0] # where the next car is put: toward him, his way
var _t := 0.0


func build(h: Node3D, b: Node3D) -> void:
	name = "Ride"
	hero = h
	bike = b
	rng.seed = 7
	_lay_out()
	var all: Node3D = load("res://assets/opening/ride.glb").instantiate()
	side.shader = load("res://shaders/roadside.gdshader")
	road.shader = load("res://shaders/way.gdshader")
	for m in [side, road]:
		_dress(m)
	_road()
	var kinds := {}
	for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		kinds[String(mi.name)] = mi.mesh
	all.free()
	var plan := ALONG.duplicate()
	var k := 0
	for z in range(int(BRIDGE[1]) + 10, 1112, 12):
		plan.append([HOUSES[k % HOUSES.size()], z, z + 1, 50, 1, 0])
		plan.append([HOUSES[(k * 3 + 5) % HOUSES.size()], z, z + 1, 50, -1, 0])
		k += 1
	for p in plan:
		var q: float = p[1] + p[5]
		while q <= p[2]:
			for sd in [1.0, -1.0] if p[4] == 0 else [float(p[4])]:
				_stand(p[0], q, sd)
			q += p[3]
	# across the end of it, where the road turns off to Merrow Street
	for i in range(-3, 4):
		_across("H%d" % (1 + posmod(i * 2, 5)), TURN + 20.0, i * 12.0)
	for n in _put:
		_put[n].sort_custom(func(a, c): return a[0] < c[0])
		_mm[n] = _many(kinds[n], side, _most(n), true)
	_sky = MeshInstance3D.new()
	_sky.mesh = kinds.Skyline
	_sky_mat.shader = load("res://shaders/skyline.gdshader")
	_sky.material_override = _sky_mat
	_sky.custom_aabb = AABB(Vector3(-900, -50, -900), Vector3(1800, 400, 1800))
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sky)
	var from: Node3D = load("res://assets/street/cars.glb").instantiate()
	for n in Traffic.KINDS:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ride_car.gdshader")
		_dress(m)
		m.set_shader_parameter("axles", Traffic.KINDS[n][1])
		m.set_shader_parameter("paints", PackedColorArray(Traffic.PAINTS))
		_paints.append(m)
		_body[n] = _many((from.find_child(n, true, false) as MeshInstance3D).mesh, m, 8, true)
	from.free()
	var g := ShaderMaterial.new()
	g.shader = load("res://shaders/glow.gdshader")
	_glow = _many(QuadMesh.new(), g, 40, false)
	var c := ShaderMaterial.new()
	c.shader = load("res://shaders/beam.gdshader")
	var cone := CylinderMesh.new()
	cone.top_radius = 0.22
	cone.bottom_radius = 3.4
	cone.height = 8.7
	cone.radial_segments = 18
	cone.rings = 0
	cone.cap_top = false
	cone.cap_bottom = false
	_cone = _many(cone, c, 12, false)
	_streak.shader = load("res://shaders/streak.gdshader")
	var drops := _many(QuadMesh.new(), _streak, 90, false)
	for i in 90:
		drops.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf())))
	drops.visible_instance_count = 90
	_spray.shader = load("res://shaders/spray.gdshader")
	_spray.set_shader_parameter("paint", load("res://assets/street/paint.png"))
	var sp := _many(QuadMesh.new(), _spray, 40, true)
	for i in 40:
		sp.set_instance_transform(i, Transform3D())
		sp.set_instance_custom_data(i, Color(1.0 if i % 4 == 0 else -1.0, rng.randf(), rng.randf(), 0))
	sp.visible_instance_count = 40
	_spray_at = get_child(get_child_count() - 1)


func _dress(m: ShaderMaterial) -> void:
	m.set_shader_parameter("paint", load("res://assets/street/paint.png"))
	m.set_shader_parameter("signs", load("res://assets/street/signs.png"))
	m.set_shader_parameter("papers", load("res://assets/opening/papers.jpg"))
	m.set_shader_parameter("parts", Vector2(BRIDGE[0], BRIDGE[1]))


func _many(mesh: Mesh, mat: Material, n: int, own: bool) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true # (without them this renderer hands the shader black)
	m.use_custom_data = own
	m.mesh = mesh
	m.instance_count = n
	for i in n:
		m.set_instance_color(i, Color.WHITE)
	m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-3000, -100, -3000), Vector3(6000, 300, 6000))
	add_child(mi)
	return m


# ---------------------------------------------------------------- where the road goes
func _lay_out() -> void:
	var p := AT
	var a := 0.0
	for b in BENDS:
		for i in int(b[0]):
			_pos.append(p)
			_yaw.append(a)
			var f := (i + 0.5) / float(b[0]) # (into a bend and out of it softly)
			a += deg_to_rad(b[1]) / float(b[0]) * (1.0 - cos(f * TAU))
			p += Vector3(sin(a), 0, cos(a))
	length = _pos.size() - 2.0


func yaw_at(m: float) -> float:
	m = clampf(m, 0.0, length)
	return lerpf(_yaw[int(m)], _yaw[int(m) + 1], m - int(m))


func bend_at(m: float) -> float: # radians to a metre, to his left
	m = clampf(m, 3.0, length - 3.0)
	return (_yaw[int(m) + 3] - _yaw[int(m) - 3]) / 6.0


## A place on it, X to his left, Z along.
func place(m: float, across := 0.0, up := 0.0) -> Transform3D:
	var c := clampf(m, 0.0, length)
	var b := Basis(Vector3.UP, yaw_at(m))
	return Transform3D(b, _pos[int(c)].lerp(_pos[int(c) + 1], c - int(c)) + b * Vector3(across, up, m - c))


func _road() -> void:
	var edges := {"out": [-46.0, -HALF, 0.0, HALF, 46.0], "bridge": [-HALF, 0.0, HALF]}
	var at := -40
	while at < int(length):
		var on_bridge: bool = at >= BRIDGE[0] and at < BRIDGE[1]
		var to := at + 60
		if at < BRIDGE[0]: to = mini(to, int(BRIDGE[0]))
		elif at < BRIDGE[1]: to = mini(to, int(BRIDGE[1]))
		to = mini(to, int(length))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var row: Array = edges.bridge if on_bridge else edges.out
		var wide := row.size()
		var n := 0
		var z := at
		while true:
			for a in row:
				var q := place(z, a, (0.15 if absf(a) > HALF else 0.0) if z > BRIDGE[1] else (-0.4 if absf(a) > HALF else 0.0))
				st.set_uv(Vector2(a, z))
				st.set_normal(q.basis.z)
				st.add_vertex(q.origin)
			n += 1
			if z >= to: break
			z = mini(z + 6, to)
		for i in n - 1:
			for j in wide - 1:
				var b := i * wide + j
				for k in [b, b + wide, b + 1, b + 1, b + wide, b + wide + 1]:
					st.add_index(k)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = road
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_ground.append([mi, float(at), float(to)])
		at = to
	var w := MeshInstance3D.new() # the river
	var pl := PlaneMesh.new()
	pl.size = Vector2(900, 700)
	w.mesh = pl
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("paint", load("res://assets/street/paint.png"))
	w.material_override = m
	w.position = place((BRIDGE[0] + BRIDGE[1]) * 0.5, 0.0, -16.0).origin
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)
	_ground.append([w, BRIDGE[0] - 60.0, BRIDGE[1] + 40.0])


func _stand(n: String, m: float, sd: float) -> void:
	var t := place(m)
	if sd < 0.0:
		t.basis = t.basis * Basis(Vector3.UP, PI)
	if not _put.has(n):
		_put[n] = []
	_put[n].append([m, t, sd])


## Houses across the end, facing back down the road.
func _across(n: String, m: float, off: float) -> void:
	var t := place(TURN - 8.0)
	t.origin += t.basis * Vector3(-off, 0, m - TURN + 8.0 - 11.5)
	t.basis = t.basis * Basis(Vector3.UP, -PI * 0.5)
	if not _put.has(n):
		_put[n] = []
	_put[n].append([m, t, 1.0])


## The most of one kind that are within sight at any time.
func _most(n: String) -> int:
	var l: Array = _put[n]
	var most := 0
	var j := 0
	for i in l.size():
		while l[i][0] - l[j][0] > SEEN + BEHIND + 24.0:
			j += 1
		most = maxi(most, i - j + 1)
	return most


# ---------------------------------------------------------------- the ride
func start(m := 0.0, across := -1.65, speed := 0.0) -> void:
	s = m
	x = across
	v = speed
	_turn = 0.0
	_way = 0.0
	_dodge_t = 0.0
	knock = 0.0
	rush = 0.0
	row = 0
	_rail = 0.0
	cars.clear()
	_next = [m + 55.0, m + 120.0]
	going = true
	_from = -999.0
	_ride(0.0)
	_draw()


## Every so often a car, on both sides, each side with room between them so that there is always a way through.
func _more_cars() -> void:
	var city := s + SEEN > BRIDGE[1]
	while _next[0] < s + SEEN and _next[0] < TURN - 40.0:
		var on_bridge: bool = _next[0] > BRIDGE[0] - 30.0 and _next[0] < BRIDGE[1] + 20.0
		_car(_next[0], LANES[rng.randi() % 2], -rng.randf_range(9.0, 14.0))
		_next[0] += rng.randf_range(16.0, 34.0) if on_bridge else rng.randf_range(38.0, 80.0)
	while _next[1] < s + SEEN and _next[1] < TURN - 60.0:
		_car(_next[1], LANES[2 + rng.randi() % 2], rng.randf_range(7.0, 10.0) if rng.randf() < 0.75 or not city else 0.0)
		_next[1] += rng.randf_range(58.0, 100.0)


func _car(m: float, across: float, speed: float) -> void:
	for c in stay_clear:
		if m > c[0] and m < c[1]:
			return
	var kind: String = Traffic.KINDS.keys()[rng.randi() % 3]
	var size: Vector3 = Traffic.KINDS[kind][0]
	cars.append({"s": m, "x": across, "home": across, "v": speed, "want": speed, "kind": kind, "paint": rng.randi() % Traffic.PAINTS.size(), "spin": 0.0, "half": Vector2(size.x, size.z) * 0.5, "passed": false, "hand": 0.0, "least": 9.0, "horn": false})


func tick(delta: float) -> void:
	_t += delta
	if going:
		_ride(delta)
	_draw()


func _ride(delta: float) -> void:
	_safe -= delta
	_dodge_t -= delta
	knock = move_toward(knock, 0.0, delta / 0.9)
	_scrape = move_toward(_scrape, 0.0, delta * 3.0)
	var want_x := steer
	var want_v := CRUISE + (FAST - CRUISE) * maxf(gas, 0.0) + (CRUISE - SLOW) * minf(gas, 0.0)
	if auto:
		want_x = _by_itself()
		want_v = CRUISE + 3.0
	rush = maxf(rush - delta, 0.0)
	_rail = maxf(_rail - delta, 0.0)
	_row_t += delta
	if rush > 0.0:
		want_v = maxf(want_v, CRUISE) + RUSH
	if _rail > 0.0:
		want_v = minf(want_v, RAIL)
	if hold >= 0.0:
		want_v = hold
	if knock > 0.0:
		want_v = minf(want_v, lerpf(want_v, SLOW, knock))
	v = move_toward(v, want_v, delta * ((26.0 if rush > 0.0 else 7.5) if want_v > v else (13.0 if knock > 0.3 or hold >= 0.0 or _rail > 0.0 else 8.0)))
	s += v * delta
	# across: quick to answer, softer the slower he goes
	var over := clampf(want_x, -1.0, 1.0) * ACROSS * clampf(v / 14.0, 0.0, 1.0)
	if _dodge_t > 0.0:
		over = clampf((_dodge - x) * 12.0, -14.0, 14.0)
	# (a car is kept off before he can get to it, and the road's edge too)
	_way = lerpf(_way, over, 1.0 - exp(-delta * (18.0 if _dodge_t > 0.0 else 6.5)))
	x += _way * delta
	if absf(x) > EDGE:
		x = clampf(x, -EDGE, EDGE)
		if v > 5.0 and signf(_way) == signf(x):
			if _scrape <= 0.0:
				seen.scrape += 1
				scraped.emit(bike.at(Vector3(signf(x) * 0.45, 0.4, 0)))
			_scrape = 1.0
			if not auto:
				_rail = 0.9
				rush = 0.0
				row = 0
			_way = -signf(x) * 1.6
			_dodge = signf(x) * (EDGE - 0.35)
			_dodge_t = 0.22
			knock = maxf(knock, 0.35)
			v *= 1.0 - minf(delta * 9.0, 0.12)
	_others(delta)
	_more_cars()
	# how he leans: into what the player asks and into the road's own bend
	var pull := clampf(v * v * bend_at(s + 4.0) / 9.8, -0.5, 0.5)
	var want_lean := clampf(_way / maxf(v, 8.0) * 1.35 + pull, -0.72, 0.72)
	lean = lerpf(lean, want_lean, 1.0 - exp(-delta * 7.0))
	_turn = lerpf(_turn, atan2(_way, maxf(v, 6.0)) * 0.9, 1.0 - exp(-delta * 9.0))
	var wob := sin(_t * 17.0) * 0.11 * knock * knock
	var p := place(s, x)
	bike.global_position = p.origin
	bike.yaw = yaw_at(s) + _turn + wob * 0.5
	bike.lean = lean + wob
	bike.steer = clampf(bend_at(s) * 1.3 + (want_x if _dodge_t <= 0.0 else signf(_dodge - x)) * 0.05 - wob * 1.6, -0.3, 0.3)
	bike.pitch = lerpf(bike.pitch, clampf((want_v - v) * 0.006, -0.03, 0.045), 1.0 - exp(-delta * 5.0))
	bike.speed = v
	bike.shake = 1.0
	bike.hang = lerpf(bike.hang, clampf(0.35 + (v - SLOW) / (FAST - SLOW) * 0.65, 0.2, 1.0), 1.0 - exp(-delta * 3.0))
	bike.go(delta)


## Which side is free: the one of the two right lanes with more room.
func _by_itself() -> float:
	var best := -1.65
	var most := -1.0
	for l in [-1.65, -4.95]:
		var room := 200.0
		for c in cars:
			if absf(c.x - l) < 1.7 and c.s > s - 5.0:
				room = minf(room, c.s - s)
		if absf(l - x) < 1.0:
			room += 12.0
		if room > most:
			most = room
			best = l
	return clampf((best - x) * 0.45, -0.8, 0.8)


func _others(delta: float) -> void:
	var gone := []
	for c in cars:
		# they keep off each other, and those who go his way do not mind him
		var free := 99.0
		for o in cars:
			if o != c and absf(o.x - c.x) < 1.6 and signf(o.s - c.s) == (1.0 if c.want >= 0.0 else -1.0):
				free = minf(free, absf(o.s - c.s) - c.half.y - o.half.y)
		var want: float = c.want if free > 8.0 else c.want * clampf((free - 2.0) / 6.0, 0.0, 1.0)
		c.brakes = 1.0 if c.want > 0.0 and absf(want) < absf(c.v) - 0.2 or c.want == 0.0 else 0.0
		c.v = move_toward(c.v, want, delta * 6.0)
		c.s += c.v * delta
		c.spin = wrapf(c.spin + absf(c.v) * delta / 0.34, -PI, PI)
		c.x = move_toward(c.x, c.home, delta * 0.5)
		var ds: float = c.s - s
		var dx: float = c.x - x
		var wide: float = c.half.x + HIS
		var long: float = c.half.y + 1.05
		var closing: float = v - c.v
		var gap := maxf(absf(dx) - wide, 0.0)
		if absf(ds) < long:
			c.least = minf(c.least, gap)
			if absf(dx) < wide + 0.04: # (never through it, whatever happened)
				var to := -signf(dx) if dx != 0.0 else -1.0
				x = c.x + to * (wide + 0.04)
				if absf(x) > EDGE: # (no room there: the car gives way)
					x = clampf(x, -EDGE, EDGE)
					c.x = x - to * (wide + 0.04)
			seen.worst = minf(seen.worst, maxf(absf(c.x - x) - wide, absf(ds) - long)) # (as it is drawn)
		elif ds > 0.0 and closing > 0.5 and absf(dx) < wide + 0.12:
			var t := (ds - long) / closing
			if t < 1.6 and not c.horn and c.want < 0.0:
				c.horn = true
				honked.emit(place(c.s, c.x, 0.8).origin)
			if t < WARNED and (_dodge_t <= 0.0 or c != _dodged) and v > 3.0:
				_wrench(c, dx, wide)
			elif t < 0.05: # (there was no room: he brushes past it, slowly)
				v = minf(v, maxf(c.v, 5.5))
		if ds < -long and not c.passed:
			c.passed = true
			if c.least < NEAR and v > 12.0 and not auto and _safe <= 0.0:
				seen.near += 1
				row = row + 1 if _row_t < 5.0 else 1
				_row_t = 0.0
				rush = RUSHES
				close_by.emit(place(c.s, c.x, 1.0).origin)
		if ds < -BEHIND - 8.0 or ds > SEEN + 60.0:
			gone.append(c)
	for c in gone:
		cars.erase(c)


## He would run into it: over to the side that is nearer and free.
func _wrench(c: Dictionary, dx: float, wide: float) -> void:
	var to := -signf(dx) if absf(dx) > 0.05 else (1.0 if x < 0.0 and c.x < -3.0 else -1.0)
	var target: float = c.x + to * (wide + 0.30)
	if absf(target) > EDGE or cars.any(func(o): return o != c and absf(o.x - target) < o.half.x + HIS + 0.1 and absf(o.s - c.s) < 9.0):
		to = -to
		target = c.x + to * (wide + 0.30)
	_dodge = target - to * 0.12
	_dodge = clampf(_dodge, -EDGE, EDGE)
	_dodge_t = WARNED + 0.12
	_dodged = c
	c.x = c.x - to * 0.12
	c.brakes = 1.0
	if auto:
		return
	seen.hit += 1
	knock = 1.0
	rush = 0.0
	row = 0
	_safe = 1.2
	c.passed = true
	wrenched.emit(place(c.s, c.x, 0.7).origin, clampf((v - c.v) / 35.0, 0.3, 1.0))


# ---------------------------------------------------------------- the picture
func _draw() -> void:
	var here := s
	if absf(here - _from) > 6.0:
		_from = here
		for n in _put:
			var m: MultiMesh = _mm[n]
			var k := 0
			for q in _put[n]:
				if q[0] > here - BEHIND and q[0] < here + SEEN and k < m.instance_count:
					m.set_instance_transform(k, q[1])
					m.set_instance_custom_data(k, Color(q[0], q[2], 0, 0))
					k += 1
			m.visible_instance_count = k
		for g in _ground:
			(g[0] as Node3D).visible = g[2] > here - BEHIND - 10.0 and g[1] < here + SEEN + 60.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var n := {}
	for k in _body:
		n[k] = 0
	var g := 0
	var near := []
	for c in cars:
		if n[c.kind] >= 8:
			continue
		var at := place(c.s, c.x)
		if c.want < 0.0:
			at.basis = at.basis * Basis(Vector3.UP, PI)
		var m: MultiMesh = _body[c.kind]
		m.set_instance_transform(n[c.kind], at)
		var there := 1.0 # (less, the nearer it is to whoever looks: car and shadow fade together)
		if cam != null:
			var e: Vector3 = at.affine_inverse() * cam.global_position
			there = smoothstep(0.5, 1.6, maxf(absf(e.x) - c.half.x, absf(e.z) - c.half.y))
		m.set_instance_custom_data(n[c.kind], Color(c.spin, there, c.get("brakes", 0.0), c.paint + clampf(c.s / 2000.0, 0.0, 0.999)))
		n[c.kind] += 1
		near.append([absf(c.s - here), Vector4(c.x, c.s, -1.0 if c.want < 0.0 else 1.0, 1.0 + there)])
		var lamp: Vector2 = Traffic.KINDS[c.kind][2]
		var front: bool = cam == null or (cam.global_position - at.origin).dot(at.basis.z) > 0.0
		if g < 24:
			for e in [-1.0, 1.0]:
				_glow.set_instance_transform(g, Transform3D(Basis.from_scale(Vector3.ONE * (2.3 if front else 1.1)), at * Vector3(lamp.x * e, lamp.y, (c.half.y + 0.05) * (1.0 if front else -1.0))))
				_glow.set_instance_color(g, Color(1.0, 0.86, 0.62) if front else Color(0.9, 0.10, 0.06))
				g += 1
	near.sort_custom(func(a, b): return a[0] < b[0])
	var autos := PackedVector4Array()
	for i in 8:
		autos.append(near[i][1] if i < near.size() else Vector4.ZERO)
	road.set_shader_parameter("autos", autos)
	for k in _body:
		_body[k].visible_instance_count = n[k]
	var q := 0
	for l in _put.Lamp:
		if l[0] > here - 12.0 and l[0] < here + 150.0 and q < 12:
			var at: Vector3 = (l[1] as Transform3D) * Vector3(6.3, 0, 0)
			_glow.set_instance_transform(g, Transform3D(Basis.from_scale(Vector3.ONE * 4.6), at + Vector3.UP * 8.9))
			_glow.set_instance_color(g, Color(0.95, 0.72, 0.52))
			g += 1
			_cone.set_instance_transform(q, Transform3D(Basis(), at + Vector3.UP * 4.5))
			q += 1
	_cone.visible_instance_count = q
	# his own headlamp
	var lamp_at: Vector3 = bike.at(bike.LAMP)
	var faces := 0.0 if cam == null else smoothstep(0.0, 0.7, (cam.global_position - lamp_at).normalized().dot(bike.ahead()))
	if bike.lit > 0.0 and faces > 0.0:
		_glow.set_instance_transform(g, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(0.7, 2.2, faces)), lamp_at))
		_glow.set_instance_color(g, Color(1.0, 0.90, 0.68) * bike.lit * lerpf(0.5, 1.0, faces))
		g += 1
	_glow.visible_instance_count = g
	var ahead: Vector3 = (bike.global_basis * Vector3(0, -0.055, 1)).normalized()
	for m: ShaderMaterial in [road, side] + _paints:
		m.set_shader_parameter("beam", Vector4(lamp_at.x, lamp_at.y, lamp_at.z, bike.lit))
		m.set_shader_parameter("beam_way", ahead)
	var fast := clampf((v - 8.0) / (FAST - 8.0), 0.0, 1.0)
	road.set_shader_parameter("him", Vector4(x, here, bike.lean, fast))
	_streak.set_shader_parameter("gone", here)
	_streak.set_shader_parameter("fast", fast + clampf(rush * 3.0, 0.0, 1.0) * 0.8)
	_streak.set_shader_parameter("ahead", place(here).basis.z)
	_spray_at.global_transform = Transform3D(Basis(Vector3.UP, bike.yaw), bike.global_position)
	_spray.set_shader_parameter("much", clampf(v / 14.0, 0.0, 1.0))
	_spray.set_shader_parameter("speed", v)
	if cam != null: # the city ahead grows as he comes to it
		var k := lerpf(0.92, 1.25, clampf(here / TURN, 0.0, 1.0)) * 6.0
		_sky.global_transform = Transform3D(Basis.from_scale(Vector3(k, k, 6.0)) if not behind_him else Basis(Vector3.UP, ABOUT_FACE) * Basis.from_scale(Vector3(7.8, 7.8, 6.0)), cam.global_position)
	backdrop()


## The moon where `behind_him` has it.
func backdrop() -> void:
	if behind_him == _turned:
		return
	_turned = behind_him
	var m := Street.MOON
	heaven.set_shader_parameter("moon_at", Basis(Vector3.UP, ABOUT_FACE) * Vector3(m.x * 1.3, m.y * 1.3, m.z) if behind_him else m)
	heaven.set_shader_parameter("size", 0.118 if behind_him else 0.088)


## The light on him out here: the moon ahead, the cold river at his other side.
func light(yes := true) -> void:
	for m: ShaderMaterial in hero.mats + [hero.anim.pistol.mat]:
		m.set_shader_parameter("red_dir", Vector3(-0.35, 0.35, 0.85) if yes else null)


var _back := 4.3 # metres it is behind him
const CLEAR := 0.42 # metres between it and a car's side

## It stays on that side of a car on which he went by, and is there before the car is.
func _keep_out(at: float, delta: float) -> void:
	for c in cars:
		if c.s - s > c.half.y + 1.05: # (he is not beside it yet)
			c.hand = 0.0
			continue
		if c.hand == 0.0:
			c.hand = signf(c.x - x) if c.x != x else 1.0
		var ds: float = c.s - at
		var long: float = c.half.y + 0.5
		if ds < -long:
			continue
		var edge: float = c.x - c.hand * (c.half.x + CLEAR)
		var over: float = (eye_shift - edge) * c.hand
		if over > 0.0:
			var left := (ds - long) / maxf(v - c.v, 0.1) # seconds till it is beside it
			eye_shift -= c.hand * over * (1.0 if left <= delta else minf(delta / left * 1.4, 1.0))


## The camera behind him.
func chase(cam: Camera3D, delta: float) -> void:
	var fast := clampf((v - SLOW) / (FAST - SLOW), 0.0, 1.0)
	shake = fast * 0.006 + knock * 0.05
	_back = lerpf(_back, lerpf(4.3, 3.9, fast) + (0.9 if rush > 0.0 else 0.0), 1.0 - exp(-delta * 4.0)) if delta > 0.0 else lerpf(4.3, 3.9, fast)
	var back := _back
	eye_shift = lerpf(eye_shift, x * 0.80, 1.0 - exp(-delta * 5.0)) if delta > 0.0 else x * 0.8
	_keep_out(s - back, delta)
	var p := place(s - back, eye_shift, lerpf(1.62, 1.42, fast))
	var to := place(s + 9.0, lerpf(eye_shift, x, 0.45), 0.95)
	cam.global_position = p.origin + Vector3(sin(_t * 31.0), sin(_t * 37.0 + 1.0), 0) * shake
	cam.look_at(to.origin)
	cam.rotate_object_local(Vector3.BACK, lean * 0.16 + sin(_t * 23.0) * knock * 0.012)
	cam.fov = lerpf(cam.fov, lerpf(50.0, 64.0, fast) + (9.0 if rush > 0.0 else 0.0), 1.0 - exp(-delta * (6.0 if rush > 0.0 else 3.0))) if delta > 0.0 else 50.0
