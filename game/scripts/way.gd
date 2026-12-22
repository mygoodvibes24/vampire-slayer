extends RefCounted
## Where a body can walk: the street as a grid of 0.4 m cells, closed wherever something solid stands. It is read
## once from the street's own collision shapes, so a new car or a new bin needs nothing here.

const CELL := 0.4
const BODY := 0.36 # metres a body needs round its middle
const STEP_OVER := 0.3 # what is lower than this is not in the way
const DUCK := 1.7 # nor what hangs higher

var grid := AStarGrid2D.new()
var _from := Vector2.ZERO
var _by := {} # who stands in the street for now (traffic.gd) -> the cells he closed
var _closed := {} # cell -> how many of them close it


func build(street: Node3D) -> void:
	var many := _lay(Vector2(-street.PLAY_X, street.PLAY_MIN), Vector2(street.PLAY_X, street.PLAY_MAX))
	# the houses on the four corners
	var side: float = street.WS.STREET_HALF - BODY
	for z in many.y:
		var pz := _from.y + (z + 0.5) * CELL
		if absf(pz - street.CROSS_Z) > side:
			for x in many.x:
				if absf(_from.x + (x + 0.5) * CELL) > side:
					grid.set_point_solid(Vector2i(x, z))
	for b in [street.body, street.props]:
		for c in b.get_children():
			if c is CollisionShape3D:
				_close(c)


## The same for any other place: a field from corner to corner, and what stands in it.
func build_in(from: Vector2, to: Vector2, bodies: Array) -> void:
	_lay(from, to)
	for b in bodies:
		for c in b.get_children():
			if c is CollisionShape3D:
				_close(c)


## Closes what `shape` covers, or opens it again (a door).
func shut(shape: CollisionShape3D, yes: bool) -> void:
	_close(shape, yes)


func _lay(from: Vector2, to: Vector2) -> Vector2i:
	_from = from
	var many := Vector2i(int(ceil((to.x - from.x) / CELL)), int(ceil((to.y - from.y) / CELL)))
	grid.region = Rect2i(Vector2i.ZERO, many)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = _from + Vector2(CELL, CELL) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	return many


## Closes what a shape covers, a body's width wider.
func _close(c: CollisionShape3D, yes := true) -> void:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	if c.shape is BoxShape3D:
		hi = c.shape.size * 0.5
		lo = -hi
	elif c.shape is ConvexPolygonShape3D:
		for p in c.shape.points:
			lo = lo.min(p)
			hi = hi.max(p)
	elif c.shape is CylinderShape3D or c.shape is CapsuleShape3D:
		hi = Vector3(c.shape.radius, c.shape.height * 0.5, c.shape.radius)
		lo = -hi
	else:
		return
	if c.position.y + hi.y < STEP_OVER or c.position.y + lo.y > DUCK:
		return
	var x := c.transform
	var inv := x.affine_inverse()
	var reach := Vector2(maxf(absf(lo.x), absf(hi.x)), maxf(absf(lo.z), absf(hi.z))).length() + BODY
	var a := cell(x.origin - Vector3(reach, 0, reach))
	var b := cell(x.origin + Vector3(reach, 0, reach))
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			var p := inv * Vector3(_from.x + (i + 0.5) * CELL, x.origin.y, _from.y + (j + 0.5) * CELL)
			var off := Vector2(maxf(maxf(lo.x - p.x, p.x - hi.x), 0.0), maxf(maxf(lo.z - p.z, p.z - hi.z), 0.0))
			if off.length() < BODY:
				grid.set_point_solid(Vector2i(i, j), yes)


## A car that has come to a stand closes its place, and opens it again when it drives on. `half`: its half width and
## half length.
func stand(who: Object, at: Transform3D, half: Vector2) -> void:
	go(who)
	var mine: Array[Vector2i] = []
	var reach := half.length() + BODY
	var inv := at.affine_inverse()
	var a := cell(at.origin - Vector3(reach, 0, reach))
	var b := cell(at.origin + Vector3(reach, 0, reach))
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			var c := Vector2i(i, j)
			var p := inv * spot(c)
			if Vector2(maxf(absf(p.x) - half.x, 0.0), maxf(absf(p.z) - half.y, 0.0)).length() >= BODY:
				continue
			if _closed.has(c):
				_closed[c] += 1
			elif grid.is_point_solid(c):
				continue
			else:
				_closed[c] = 1
				grid.set_point_solid(c)
			mine.append(c)
	_by[who] = mine


func go(who: Object) -> void:
	for c in _by.get(who, []):
		_closed[c] -= 1
		if _closed[c] <= 0:
			_closed.erase(c)
			grid.set_point_solid(c, false)
	_by.erase(who)


func cell(p: Vector3) -> Vector2i:
	var most := grid.region.size
	return Vector2i(clampi(int((p.x - _from.x) / CELL), 0, most.x - 1), clampi(int((p.z - _from.y) / CELL), 0, most.y - 1))


func spot(c: Vector2i) -> Vector3:
	return Vector3(_from.x + (c.x + 0.5) * CELL, 0, _from.y + (c.y + 0.5) * CELL)


func solid(p: Vector3) -> bool:
	return grid.is_point_solid(cell(p))


## The nearest place to `p` where a body fits.
func room_near(p: Vector3) -> Vector3:
	var c := cell(p)
	if not grid.is_point_solid(c):
		return p
	var best := p
	for r in range(1, 14):
		var least := INF
		for i in range(-r, r + 1):
			for j in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var q := c + Vector2i(i, j)
				if not grid.is_in_boundsv(q) or grid.is_point_solid(q):
					continue
				var s := spot(q)
				var d := Vector2(s.x - p.x, s.z - p.z).length()
				if d < least:
					least = d
					best = s
		if least < INF:
			return best
	return p


## Whether one can walk straight from a to b.
func clear(a: Vector3, b: Vector3) -> bool:
	var d := (b - a) * Vector3(1, 0, 1)
	var n := maxi(1, ceili(d.length() / (CELL * 0.6)))
	for i in range(0, n + 1):
		if solid(a + d * (float(i) / n)):
			return false
	return true


## The corners of the way from a to b, b last.
func path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var from := room_near(a)
	var to := room_near(b)
	var last := from
	var ids := grid.get_id_path(cell(from), cell(to), true)
	# (only the points where it has to turn)
	for i in range(1, ids.size()):
		var p := spot(ids[i])
		if not clear(last, p):
			last = spot(ids[i - 1])
			out.append(last)
	out.append(to if not ids.is_empty() and ids[-1] == cell(to) else (spot(ids[-1]) if not ids.is_empty() else to))
	return out
