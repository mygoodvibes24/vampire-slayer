extends Node3D
## A place one walks and fights in: Merrow Street (street.gd) is the first, the rooms of The Lantern (club.gd) are the
## next. Whoever moves in it (hero, leap, vampire, hunter, pack, main) asks this and knows no place by name. main.gd
## `go()` leads from one to another.
##
## `ground_y` is static, for it is asked everywhere and all the time: the street answers it for the whole world, and out
## where the other places lie (x 200 to 600) the ground is flat, at 0. A place with stairs says so there.

const Way = preload("res://scripts/way.gd")

var walls: StaticBody3D # what stops people, bullets and the camera (layer 1)
var props: StaticBody3D # and what stops only people and bullets (layer 2)
var way: Way # where a body can walk here: made when it is first asked for
var ground: ShaderMaterial # the floor: its `folk` are the dark under everybody's feet


## The height of what carries one at x, z, not looking higher than `below`; and what hangs over one's head there.
func top_y(_x: float, _z: float, _below := 99.0) -> float:
	return 0.0


func under_y(_x: float, _z: float, _y: float) -> float:
	return 99.0


## All of it one can walk on, x and z.
func field() -> Rect2:
	return Rect2()


## Somebody who leaps or is thrown may come down at `p`: a little inside its edges. And the nearest place to `p` that is.
func holds(p: Vector3) -> bool:
	return field().grow(-1.0).has_point(Vector2(p.x, p.z))


func fit(p: Vector3) -> Vector3:
	var f := field().grow(-1.0)
	return Vector3(clampf(p.x, f.position.x, f.end.x), p.y, clampf(p.z, f.position.y, f.end.y))


func ways() -> Way:
	if way == null:
		way = Way.new()
		way.build_in(field().position, field().end, solid())
	return way


## The bodies that stand in one's way here.
func solid() -> Array:
	return [walls, props]


## `who` is thrown along `d`, `far` metres if nothing stops him: what stands there may give (the club's tables).
func thrown(_who: Node3D, _d: Vector3, _far: float) -> void:
	pass


## The camera stands in a wall: what is between it and him is not drawn.
func open_up(_yes: bool) -> void:
	pass


## Every frame, with him in it.
func tick(_delta: float, _hero: Node3D) -> void:
	pass


## One is in it, or has left: shown and lit, or away.
func enter() -> void:
	visible = true


func leave() -> void:
	visible = false
