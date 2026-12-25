extends "res://scripts/place.gd"
## Rooms far from the street (club.gd, cold.gd): what is solid in them comes as a list of boxes from the script that made
## them (make/), and round the ground of a fight a ring can close. Their own metres are counted from `spot`.

const RAILS := 32 # the layer of what only people mind: that nobody gets up on the bar, and the ring

var spot := Vector3.ZERO # where they stand in the world
var bounds := Rect2() # x, z: all of them
var ground_of_it := Rect2() # and the ground of the fight
var rails: StaticBody3D
var ring: StaticBody3D
var ringed := false # nobody leaves the ground of the fight


func _solids(list: Array) -> void:
	walls = _body(1)
	props = _body(2)
	rails = _body(RAILS)
	ring = _body(0)
	for s in list:
		_box({1: walls, 2: props, 32: rails}[s[0]], Vector3(s[1], s[2], s[3]), Vector3(s[4], s[5], s[6]))
	var a := ground_of_it
	var c := a.get_center()
	for q in [[a.position.x - 0.5, c.y, 1.0, a.size.y + 2.0], [a.end.x + 0.5, c.y, 1.0, a.size.y + 2.0], [c.x, a.position.y - 0.5, a.size.x + 2.0, 1.0], [c.x, a.end.y + 0.5, a.size.x + 2.0, 1.0]]:
		_box(ring, Vector3(q[0], 4.0, q[1]), Vector3(q[2], 9.0, q[3]))


func _body(layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	add_child(b)
	return b


func _box(to: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	c.position = at
	to.add_child(c)
	return c


func field() -> Rect2:
	return Rect2(bounds.position + Vector2(spot.x, spot.z), bounds.size)


func holds(p: Vector3) -> bool:
	var q := p - spot
	return (ground_of_it.grow(-0.4) if ringed else bounds.grow(-0.6)).has_point(Vector2(q.x, q.z))


func fit(p: Vector3) -> Vector3:
	var a := ground_of_it.grow(-0.4) if ringed else bounds.grow(-0.6)
	return Vector3(clampf(p.x, spot.x + a.position.x, spot.x + a.end.x), p.y, clampf(p.z, spot.z + a.position.y, spot.z + a.end.y))


func solid() -> Array:
	return [walls, props, rails]


## The ring closes round the ground of the fight, for everybody in it, or opens.
func close_ring(yes: bool) -> void:
	if ringed == yes:
		return
	ringed = yes
	ring.collision_layer = RAILS if yes else 0
	ways()
	for c: CollisionShape3D in ring.get_children():
		way.shut(c, yes)
	if not yes: # (what stands in it is shut still)
		for b: StaticBody3D in solid():
			for c: CollisionShape3D in b.get_children():
				if not c.disabled:
					way.shut(c, true)
