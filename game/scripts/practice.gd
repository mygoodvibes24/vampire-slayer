extends Node
## Practice: the open street. Two fledglings and the Doorman stand at their posts, and
## three more together on the road just ahead of the start; they come back some seconds after each
## death; there is nothing to win. main.gd owns the street, the hero, the screens and the fighting; a
## mode owns who is out there and what happens to them. A story mission is another script with these
## same few parts (setup, begin, tick, end, START, START_YAW, TITLE), added to main.gd's MODES.

const WS = preload("res://scripts/world_scale.gd")

const TITLE := "Merrow Street, Harrow Point"
const START := Vector3(-1.1, 0, 42.0)
const START_YAW := PI
const FLEDGLING_HEALTH := 34.0 # the three quick swings in a row, or four single ones
const DOORMAN_HEALTH := 150.0

var main: Node


## Once, when the street is built: puts them at their posts.
func setup(m: Node) -> void:
	name = "Practice"
	main = m
	var a := _door(Vector3(13, 0, 31))
	main.vampire("Fledgling1", WS.FLEDGLING_H[0], a.pos + a.normal * 0.95 + a.right * 0.95, atan2(a.normal.x, a.normal.z) + 0.5, 1.0, Color(0.92, 0.9, 0.95), FLEDGLING_HEALTH)
	var b := _door(Vector3(-13, 0, 28))
	main.vampire("Fledgling2", WS.FLEDGLING_H[1], Vector3(-9.85, 0, b.pos.z + 0.6), 0.55, 1.0, Color(0.72, 0.66, 0.6), FLEDGLING_HEALTH)
	var c: Dictionary = main.street.club_door
	main.vampire("Doorman", WS.DOORMAN_H, c.pos + c.normal * 0.75 - c.right * 1.55, atan2(c.normal.x, c.normal.z) + 0.25, 1.2, Color(0.5, 0.46, 0.46), DOORMAN_HEALTH, true)
	# a few together, to try the moves for a crowd
	for g in [["Fledgling3", 1, Vector3(-1.9, 0, 32.6), 0.25, Color(0.62, 0.60, 0.68)], ["Fledgling4", 0, Vector3(-0.3, 0, 31.4), -0.1, Color(0.95, 0.88, 0.84)], ["Fledgling5", 1, Vector3(1.2, 0, 32.8), -0.4, Color(0.70, 0.72, 0.64)]]:
		main.vampire(g[0], WS.FLEDGLING_H[g[1]], g[2], g[3], 1.0, g[4], FLEDGLING_HEALTH)


## The nearest house door to a place.
func _door(p: Vector3) -> Dictionary:
	var best := {}
	for d in main.street.fac.doors:
		if d.kind == "house" and (best.is_empty() or (d.pos as Vector3).distance_to(p) < (best.pos as Vector3).distance_to(p)):
			best = d
	return best


## A new game: everyone back in place and whole.
func begin() -> void:
	for v in main.vampires:
		v.returns = true
		v.reset()


## Every frame of play.
func tick(_delta: float) -> void:
	pass


## Back to the title.
func end() -> void:
	begin()
