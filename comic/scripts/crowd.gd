extends Node3D
## The guests of The Lantern: thirty on the floor and round it, a dozen on the balcony, one behind the bar. They dance;
## when he comes across the floor they stop one after another, turn their heads, and close the way behind him; when it
## breaks out they draw back to the walls and watch. Nobody can hit them and they hit nobody: where he goes they make way.
## Four figures (make/club/crowd.py), each drawn once for all who are like it, and once more, finer, for the few nearest to
## the lens; shaders/crowd.gdshader moves their limbs and paints them. Behind them a dark row that only stands there (ROW).
## Places are from the middle of the curtain, as in club.gd.

const Plan = preload("res://scripts/club_plan.gd")
const FIGURES := ["ManA", "ManB", "WomanA", "WomanB"]
const OF_MAN := {"neck": Vector3(0, 1.465, -0.008), "shoulder": Vector3(0.18, 1.385, -0.01), "eyes": Vector3(0.034, 1.637, 0.095)}
const OF_WOMAN := {"neck": Vector3(0, 1.40, -0.018), "shoulder": Vector3(0.15, 1.332, -0.014), "eyes": Vector3(0.034, 1.537, 0.075)}
const ELBOWS := [[Vector3(0.24, 1.131, -0.01), Vector3(-0.235, 1.13, -0.01)], [Vector3(0.245, 1.132, -0.01), Vector3(-0.278, 1.143, -0.01)], [Vector3(0.189, 1.094, -0.016), Vector3(-0.189, 1.094, -0.016)], [Vector3(0.189, 1.094, -0.016), Vector3(-0.189, 1.094, -0.016)]]
const FINE := 8 # so many of the finer ones, and within so many metres of the lens
const FINE_AT := 5.0
const BEATS := 2.0 # a second (club_party.ogg: 120 a minute)
const CLEAR := 1.05 # metres they keep from him
const TURNS := 2.6 # radians a second
## Where they dance, [figure, x, z]: the way from the curtain to the middle stays open.
const FLOOR := [
	[0, 2.5, 4.4], [3, -2.3, 4.6], [1, 3.6, 4.2], [2, -3.5, 4.0],
	[2, 1.9, 6.9], [1, 3.1, 7.6], [3, 4.6, 6.6], [0, 2.4, 9.3], [2, 4.0, 9.7], [1, 5.5, 8.7],
	[3, -1.8, 7.3], [0, -3.2, 6.7], [2, -4.4, 8.0], [1, -2.2, 9.6], [3, -3.8, 10.1], [0, -5.5, 9.2],
	[3, 2.2, 12.0], [0, 3.7, 12.6], [2, 5.3, 11.6], [1, -2.4, 12.4], [2, -4.2, 12.9], [3, -5.6, 12.0],
	[1, 1.5, 15.1], [2, 3.2, 15.6], [0, -1.4, 15.3], [3, -3.0, 15.9], [0, 5.0, 14.8], [1, -5.1, 15.2],
	[0, 0.95, 18.2], [2, -0.7, 18.7],
]
## Where they stand when it breaks out, two metres and more from the ground of the fight; each goes to one of them.
const EDGE_ := [
	[-10.8, 2.2], [-9.0, 1.4], [-7.6, 2.5], [-6.0, 1.5], [-4.5, 2.6], [-3.0, 1.4], [3.0, 1.5], [4.4, 2.6], [5.9, 1.4], [7.4, 2.5],
	[-9.3, 4.4], [-10.6, 5.6], [-9.2, 7.0], [-10.5, 8.3], [-9.2, 9.6], [-10.7, 10.9], [-9.3, 12.2], [-10.5, 13.5], [-9.2, 14.8], [-10.6, 16.1], [-9.3, 17.5],
	[9.15, 6.9], [9.2, 8.6], [9.1, 10.3], [9.2, 12.0], [9.15, 13.7], [9.6, 17.6], [10.7, 18.9], [9.5, 20.3], [-10.4, 19.4],
]
## A dark row before the stage and along both sides, two and three deep: they never move. [figure, x, z]
const ROW := [
	[0, 1.7, 21.25], [2, 2.35, 21.45], [1, 3.0, 21.2], [0, 3.6, 21.5], [3, 4.25, 21.25], [1, 5.0, 21.6], [0, 5.7, 22.5], [2, 6.4, 21.7], [1, 7.2, 22.7], [0, 8.0, 21.9],
	[3, -1.75, 21.3], [0, -2.4, 21.5], [1, -3.05, 21.2], [2, -3.7, 21.45], [0, -4.35, 21.25],
	[1, -11.4, 6.6], [2, -11.5, 8.0], [0, -11.35, 9.4], [3, -11.5, 10.6], [1, -11.4, 12.0], [0, -11.5, 13.2], [2, -11.4, 14.6], [0, -11.5, 15.9], [1, -11.4, 17.3], [3, -11.5, 18.6], [0, -11.3, 19.9],
	[1, 11.3, 18.0], [0, 11.4, 19.6], [2, 10.6, 20.8], [1, 11.4, 21.6],
]
## Three with their backs to the lens at the curtain, at the edges of that one picture, and nowhere else. [figure, x, z, yaw]
const BACKS := [[2, 1.62, 2.35, 0.30], [0, 1.16, 1.75, 0.16], [3, -1.16, 1.80, -0.26]]
const ABOVE := [[2, 10.0, 6.6], [0, 10.05, 7.6], [1, 10.0, 11.2], [3, 10.05, 12.1], [0, 10.0, 17.4], [2, -10.05, 6.0], [1, -10.0, 7.1], [3, -10.0, 11.9], [0, -10.05, 13.0], [2, -10.0, 18.2], [1, 7.4, 24.0], [3, 8.4, 24.05]]
const BARMAN := [1, 11.0, 9.4]

var guests: Array = []
var beat := 0.0
var her = null # where Vesper stands, while they look at her
var fighting := false # they stand still, and nobody near the lens is drawn at all
var _far: Array = [] # MultiMeshes, one for each figure
var _near: Array = []
var _held: Array = [] # how many of each figure's far ones stand still for ever: the row
var _mats: Array = []
var _t := 0.0


func build(looks: Shader, paint: Texture2D) -> void:
	name = "Crowd"
	var all: Node3D = load("res://assets/club/crowd.glb").instantiate()
	for i in FLOOR.size() + ABOVE.size() + 1:
		var q: Array = (FLOOR + ABOVE + [BARMAN])[i]
		var g := {"k": q[0], "home": Vector3(q[1], 0, q[2]), "seed": fmod(i * 0.61803 + 0.137, 1.0), "size": 0.96 + 0.08 * fmod(i * 0.377, 1.0), "stays": false, "fine": false}
		if i >= FLOOR.size() + ABOVE.size():
			g.stays = true
			g.face = -PI * 0.5
		elif i >= FLOOR.size():
			g.stays = true
			g.home.y = 3.8
			g.face = atan2(-g.home.x, 12.0 - g.home.z)
		else:
			g.face = TAU * fmod(i * 0.381, 1.0)
		guests.append(g)
	for i in FIGURES.size():
		var m := ShaderMaterial.new()
		m.shader = looks
		m.set_shader_parameter("paint", paint)
		var of: Dictionary = OF_WOMAN if i >= 2 else OF_MAN
		for k in of:
			m.set_shader_parameter(k, of[k])
		m.set_shader_parameter("elbow_l", ELBOWS[i][0])
		m.set_shader_parameter("elbow_r", ELBOWS[i][1])
		m.set_shader_parameter("cut", maxf(i - 1.0, 0.0))
		_mats.append(m)
		var row: Array = ROW.filter(func(q): return q[0] == i)
		var many: int = guests.filter(func(g): return g.k == i).size()
		_far.append(_kind(all, FIGURES[i], m, row.size() + many))
		_near.append(_kind(all, FIGURES[i] + "Near", m, FINE + BACKS.size()))
		_held.append(row.size())
		for j in row.size():
			var at := Vector3(row[j][1], 0, row[j][2])
			var yaw := atan2(-at.x * 0.8, 11.0 - at.z) + 0.5 * sin(j * 2.4 + i)
			_place(_far[i], j, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (0.95 + 0.09 * fmod(j * 0.377, 1.0))), at), Color(0, 0, fmod(j * 0.618 + i * 0.21, 1.0), 0), 0.9)
	all.free()
	reset()


func _kind(all: Node3D, n: String, m: ShaderMaterial, many: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = (all.find_child(n, true, false) as MeshInstance3D).mesh
	mm.instance_count = many
	var o := MultiMeshInstance3D.new()
	o.name = n
	o.multimesh = mm
	o.material_override = m
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-12.5, -0.5, -0.5), Vector3(25, 8, 27))
	add_child(o)
	return mm


func _place(mm: MultiMesh, i: int, x: Transform3D, how: Color, painted := 1.0) -> void:
	mm.set_instance_transform(i, x)
	mm.set_instance_custom_data(i, how)
	mm.set_instance_color(i, Color(1, 1, 1, painted))


## All of them dancing, as he finds them.
func reset() -> void:
	fighting = false
	her = null
	for g in guests:
		g.at = g.home
		g.to = g.home
		g.yaw = g.face
		g.look = 0.0
		g.dance = 0.12 if g.stays else 1.0
		g.moves = g.dance
		g.stares = false
		g.stare = 0.0
		g.wait = 0.0
		g.pace = 0.0
		g.aside = Vector3.ZERO
	_put()


# ---------------------------------------------------------------- what they do when he comes
## Who is near `p` stops and turns to him, the nearest first.
func stop_near(p: Vector3, far: float) -> void:
	for g in guests:
		var d: float = (g.at - p).length()
		if d < far and not g.stares:
			g.stares = true
			g.dance = 0.0
			g.wait = d * 0.11


## Vesper has lifted her hand: they stop, and look up to her.
func look_at_her(p: Vector3) -> void:
	her = p
	for g in guests:
		g.stares = false


func still() -> void:
	for g in guests:
		g.dance = 0.0


## And then, all at once, to him, their eyes burning.
func all_at_him() -> void:
	her = null
	for g in guests:
		g.stares = true
		g.wait = 0.30 * g.seed


## They close the way he has come.
func close_behind(p: Vector3) -> void:
	var free := guests.slice(0, FLOOR.size()).filter(func(g): return g.at.z < p.z - 1.0 and absf(g.at.x) < 4.8)
	free.sort_custom(func(a, b): return absf(a.at.x) + absf(a.at.z - p.z + 3.4) < absf(b.at.x) + absf(b.at.z - p.z + 3.4))
	var gaps := [[0.45, -2.7], [-0.55, -3.0], [1.25, -2.5], [-1.4, -2.6], [0.0, -3.9], [0.95, -3.7], [-1.0, -3.9]]
	for i in mini(free.size(), gaps.size()):
		free[i].to = Vector3(gaps[i][0], 0, p.z + gaps[i][1])
		free[i].wait = 0.10 * i


## It breaks out: back to the walls, whoever is nearest to a place there. `half`: one sees them go, but only those who are
## not between the lens (behind `him`) and the fight; else they are there at once.
func draw_back(half := false, him := Vector3.ZERO) -> void:
	var left := EDGE_.duplicate()
	var who := guests.slice(0, FLOOR.size())
	who.sort_custom(func(a, b): return (a.at - Vector3(0, 0, 12)).length_squared() > (b.at - Vector3(0, 0, 12)).length_squared())
	for g in who:
		var best := 0
		var least := INF
		for i in left.size():
			var d := Vector2(left[i][0] - g.at.x, left[i][1] - g.at.z).length_squared()
			if d < least:
				least = d
				best = i
		g.to = Vector3(left[best][0], 0, left[best][1])
		left.remove_at(best)
		g.wait = 0.0
		g.at = g.at.lerp(g.to, 0.45) if half else g.to
		var o: Vector3 = g.at - him
		if half and (o.z < 2.5 and absf(o.x) < 4.5 or absf(o.x) < 2.5):
			g.at = g.to
		g.aside = Vector3.ZERO
	her = null
	for g in guests:
		g.stares = true
		g.dance = 0.0
	fighting = true
	_put()


# ---------------------------------------------------------------- every frame
## `him`: where he is, from the middle of the curtain.
func tick(delta: float, him: Vector3, dim: float, close_up: bool) -> void:
	_t += delta
	beat += delta * BEATS
	for g in guests:
		g.wait -= delta
		var before: Vector3 = g.at
		if not g.stays:
			if g.wait <= 0.0 and g.at != g.to:
				var way: Vector3 = g.to - g.at
				g.pace = move_toward(g.pace, minf(3.4, way.length() * 3.0 + 0.3), delta * 9.0)
				g.at = g.at.move_toward(g.to, g.pace * delta)
			# out of his way
			var off: Vector3 = (g.at + g.aside - him) * Vector3(1, 0, 1)
			var d := off.length()
			var want := Vector3.ZERO
			if d < CLEAR + 0.4:
				var side: Vector3 = (g.at - him) * Vector3(1, 0, 1)
				side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
				want = side * maxf(CLEAR - (g.at - him).length(), 0.0)
			g.aside = g.aside.lerp(want, 1.0 - exp(-delta * 7.0))
		var made: float = ((g.at - before) as Vector3).length() / maxf(delta, 0.0001)
		if g.wait <= 0.0:
			g.moves = move_toward(g.moves, -made / 2.2 if made > 0.4 else g.dance, delta * 5.0)
			g.stare = move_toward(g.stare, 1.0 if g.stares else 0.0, delta * 4.0)
		var to: Vector3 = him - g.at - g.aside
		var there := atan2(to.x, to.z)
		if her != null: # (up to the stage)
			to = her - g.at
			there = atan2(to.x, to.z)
		if (g.stares or her != null) and g.wait <= 0.0:
			var turn := wrapf(there - g.yaw, -PI, PI)
			if made > 1.4 and not absf(wrapf(atan2(g.to.x - g.at.x, g.to.z - g.at.z) - there, -PI, PI)) > 1.9: # (he walks where he goes, unless that is backwards from him)
				turn = wrapf(atan2(g.to.x - g.at.x, g.to.z - g.at.z) - g.yaw, -PI, PI)
			if absf(turn) > 0.55 or made > 0.4:
				g.yaw += clampf(turn, -TURNS * 1.6 * delta, TURNS * 1.6 * delta)
		var want_look := clampf(wrapf(there - g.yaw, -PI, PI), -1.15, 1.15) if (g.stares or her != null) and g.wait <= 0.0 else 0.0
		g.look = lerpf(g.look, want_look, 1.0 - exp(-delta * 8.0))
	_put(close_up)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("gone", Vector2(2.5, 3.3) if fighting else Vector2(1.0, 1.75))
		m.set_shader_parameter("beat", beat)
		m.set_shader_parameter("dim", dim)
		m.set_shader_parameter("close_up", 1.0 if close_up else 0.0)


func _put(backs := false) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := cam.global_position - global_position if cam != null else Vector3(0, 1.7, -9)
	var close: Array = []
	for g in guests:
		var d: float = (g.at + g.aside - eye).length()
		if d < FINE_AT + (0.6 if g.fine else 0.0):
			close.append([d, g])
		g.fine = false
	close.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(close.size(), FINE):
		close[i][1].fine = true
	var far := _held.duplicate()
	var near := [0, 0, 0, 0]
	for g in guests:
		var n: Array = near if g.fine else far
		_place((_near if g.fine else _far)[g.k], n[g.k], Transform3D(Basis(Vector3.UP, g.yaw).scaled(Vector3.ONE * g.size), g.at + g.aside), Color(g.look, g.moves, g.seed, g.stare))
		n[g.k] += 1
	if backs:
		for b in BACKS:
			_place(_near[b[0]], near[b[0]], Transform3D(Basis(Vector3.UP, b[3]).scaled(Vector3.ONE * (1.07 if b[0] < 2 else 1.14)), Vector3(b[1], 0, b[2])), Color(0, 0, 0.62 + 0.07 * b[0], 0), 0.8)
			near[b[0]] += 1
	for i in 4:
		_far[i].visible_instance_count = far[i]
		_near[i].visible_instance_count = near[i]


## The nearest of those on the floor to the ground of the fight, metres outside it (the checks ask).
func nearest_to(a: Rect2) -> float:
	var least := INF
	for g in guests:
		if not g.stays:
			var p: Vector3 = g.at + g.aside
			least = minf(least, Vector2(maxf(maxf(a.position.x - p.x, p.x - a.end.x), 0.0), maxf(maxf(a.position.y - p.z, p.z - a.end.y), 0.0)).length())
	return least
