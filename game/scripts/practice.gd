extends Node
## Practice: the open street, and the vampires in it. At first it is calm: two fledglings some way up the road who
## have not noticed him, the Doorman at the club's door. They wake and hunt (pack.gd, hunter.gd). When a group is
## ash the street is quiet for a while, then the next one is there, harder than the last, for as long as he lives;
## when he dies the same group is tried again from where he met it. With "they attack" off (Options) nobody
## hunts: they stand at their posts to be practised on, and are back some seconds after each death.
##
## main.gd owns the street, the hero, the screens and the fighting; a mode owns who is out there and what happens to
## them. A story mission is another script with these same few parts (setup, begin, retry, tick, end, START,
## START_YAW, TITLE), added to main.gd's MODES.

const WS = preload("res://scripts/world_scale.gd")
const Pack = preload("res://scripts/pack.gd")

const TITLE := "Merrow Street, Harrow Point"
const START := Vector3(-1.1, 0, 42.0)
const START_YAW := PI
const FLEDGLING_HEALTH := 34.0 # the three quick swings in a row, or four single ones
const DOORMAN_HEALTH := 150.0
const QUIET := 7.0 # seconds between two groups
const LONG := 4.0 # nobody has noticed him for so long: they come looking
const CARS := 4 # driving along the street at a time (traffic.gd)
const CARS_PHONE := 3 # in Phone Mode: each is some 8 500 triangles with its reflection
const BANDAGES := 2 # at the start; one more for every group, hero.gd BANDAGES at most
## Who, how many strike at once, seconds between two blows, how fast they are, health; "near": they do not know of
## him yet and stand together somewhere up the street, else they come out of the dark hunting.
const GROUPS := [
	{"who": ["driver", "waitress"], "near": true, "most": 2, "gap": 0.8, "quick": 0.95, "health": 1.5},
	{"who": ["waitress", "driver", "waitress"], "near": true, "most": 2, "gap": 0.8, "quick": 1.0, "health": 1.5},
	{"who": ["doorman", "driver"], "near": true, "most": 2, "gap": 0.8, "quick": 1.0, "health": 1.3},
	{"who": ["driver", "waitress", "driver", "waitress"], "most": 2, "gap": 0.9, "quick": 1.0, "health": 1.3},
	{"who": ["doorman", "waitress", "driver", "waitress"], "most": 2, "gap": 0.95, "quick": 1.05, "health": 1.35},
	{"who": ["waitress", "driver", "waitress", "driver", "waitress"], "most": 2, "gap": 0.8, "quick": 1.1, "health": 1.4},
	{"who": ["doorman", "waitress", "driver", "waitress", "driver"], "most": 2, "gap": 0.75, "quick": 1.12, "health": 1.5},
]
## Places they come from: between cars, doorways, corners, the side street.
const DARK := [Vector2(10.8, 41), Vector2(-10.8, 44), Vector2(11, 28), Vector2(-11, 24), Vector2(-11, 9), Vector2(10.9, 10), Vector2(-5.2, 20.5), Vector2(4.7, 6),
	Vector2(-11, -3), Vector2(10.9, -3), Vector2(18, -13), Vector2(-16, -14), Vector2(10.5, -29), Vector2(-10.8, -30), Vector2(3, -42), Vector2(-3, -48),
	Vector2(10.9, 54), Vector2(-10.8, 56), Vector2(3.5, 64), Vector2(-3.5, 68), Vector2(10.8, 78), Vector2(-10.8, 80), Vector2(5, -66), Vector2(-5, -74)]

var main: Node
var pack := Pack.new()
var hunting := false
var group := 0
var out: Array = [] # this group
var quiet := 0.0 # seconds till the next one, while there is nobody
var from := START # where he met it
var from_yaw := START_YAW
var _posts := {}
var _calm := 0.0
var _bandages := BANDAGES
var _anger := 0.0 # what was in him when he met this group (rage.gd)


## Once, when the street is built: puts them at their posts.
func setup(m: Node) -> void:
	name = "Practice"
	main = m
	var a := _door(Vector3(13, 0, 31))
	main.vampire("Fledgling1", "driver", a.pos + a.normal * 0.95 + a.right * 0.95, atan2(a.normal.x, a.normal.z) + 0.5, 0, FLEDGLING_HEALTH)
	var b := _door(Vector3(-13, 0, 28))
	main.vampire("Fledgling2", "waitress", Vector3(-9.85, 0, b.pos.z + 0.6), 0.55, 0, FLEDGLING_HEALTH)
	var c: Dictionary = main.street.club_door
	main.vampire("Doorman", "doorman", c.pos + c.normal * 0.75 - c.right * 1.55, atan2(c.normal.x, c.normal.z) + 0.25, 0, DOORMAN_HEALTH, true)
	# a few together, to try the moves for a crowd
	for g in [["Fledgling3", "waitress", 1, Vector3(-1.9, 0, 32.6), 0.25], ["Fledgling4", "driver", 1, Vector3(-0.3, 0, 31.4), -0.1], ["Fledgling5", "waitress", 2, Vector3(1.2, 0, 32.8), -0.4]]:
		main.vampire(g[0], g[1], g[3], g[4], g[2], FLEDGLING_HEALTH)
	add_child(pack)
	pack.setup(main.street, main.hero, main.vampires)
	for v in main.vampires:
		v.pack = pack
		v.mind.pack = pack
		_posts[v] = [v.home, v.home_yaw, v.health_max]


## The nearest house door to a place.
func _door(p: Vector3) -> Dictionary:
	var best := {}
	for d in main.street.fac.doors:
		if d.kind == "house" and (best.is_empty() or (d.pos as Vector3).distance_to(p) < (best.pos as Vector3).distance_to(p)):
			best = d
	return best


## A new game.
func begin(fresh := true) -> void:
	if fresh:
		_cars(START)
	hunting = not Settings.passive
	pack.on = hunting
	pack.reset()
	main.hero.revive()
	main.hero.rage.anger = 0.0
	main.hero.bandages = BANDAGES
	_bandages = BANDAGES
	_anger = 0.0
	from = START
	from_yaw = START_YAW
	quiet = 0.0
	if hunting:
		_send(0)
	else:
		main.said.call_deferred("They will not attack: Options, Practice", 5.0)
		_all_back()


## The street as it always is, with cars going by; none of them near him yet.
func _cars(at: Vector3) -> void:
	for i in 2:
		main.street.gate(i, true)
	main.traffic.ways = [pack.way]
	main.traffic.clear()
	main.traffic.fill(CARS_PHONE if Settings.phone_mode else CARS, at)


## Everyone in place and whole, and back again after each death.
func _all_back() -> void:
	pack.on = false
	out = []
	for v in main.vampires:
		if not _posts.has(v): # (one of a mission's own)
			v.leave()
			continue
		v.home = _posts[v][0]
		v.home_yaw = _posts[v][1]
		v.health_max = _posts[v][2]
		v.returns = true
		v.reset()


## He died: whole again, where he met this group, and the group too.
func retry() -> void:
	_cars(from)
	pack.reset()
	main.hero.revive()
	main.hero.rage.anger = _anger
	main.hero.bandages = maxi(_bandages, 1)
	main.hero.place(from, from_yaw)
	quiet = 0.0
	_send(group)


## The option was changed in the middle of it.
func changed() -> void:
	if hunting == Settings.passive:
		var hero: Node3D = main.hero
		var at := hero.global_position
		begin(false)
		if hunting: # (they are given a fair distance)
			from = pack.way.room_near(at)
			from_yaw = hero.heading
			_send(0)


func _send(n: int) -> void:
	group = n
	_calm = 0.0
	var g: Dictionary = GROUPS[mini(n, GROUPS.size() - 1)]
	var more := maxi(n - GROUPS.size() + 1, 0) # (past the last of them: the same, tougher)
	pack.most = g.most
	pack.gap = maxf(g.gap - 0.05 * more, 0.55)
	pack.quick = minf(g.quick + 0.02 * more, 1.2)
	out = []
	var left: Array = main.vampires.duplicate()
	for who in g.who:
		for v in left:
			if v.who == who:
				left.erase(v)
				out.append(v)
				break
	var taken: Array = []
	for i in out.size():
		var v: Node3D = out[i]
		v.health_max = _posts[v][2] * (g.health + 0.1 * more)
		v.returns = false
		var place: Array
		if n == 0:
			place = [[Vector3(0.4, 0, 27.6), 2.6], [Vector3(-1.6, 0, 25.4), -1.9]][i]
		elif v.tough and n == 2:
			place = [_posts[v][0], _posts[v][1]]
		else:
			place = _dark(taken, g.has("near"))
		taken.append(place[0])
		v.home = place[0]
		v.home_yaw = place[1]
		v.reset()
		if not g.has("near"):
			v.mind.rouse(0.4 + 1.1 * i)
	for v in left:
		v.leave()


## Out of his sight, not too near and not too far from where he is; `near`: beside the ones already there, if any.
func _dark(taken: Array, near: bool) -> Array:
	var hero: Vector3 = main.hero.global_position if quiet <= 0.0 and main.state == main.PLAY else from
	var best := Vector3.ZERO
	var most := -INF
	for d in DARK:
		for off in ([Vector3.ZERO, Vector3(1.5, 0, 0.6), Vector3(-1.4, 0, 0.8), Vector3(0.3, 0, -1.6)] if near else [Vector3.ZERO]):
			var p: Vector3 = pack.way.room_near(Vector3(d.x, 0, d.y) + off)
			if taken.any(func(t): return t.distance_to(p) < 1.3):
				continue
			var far := p.distance_to(hero)
			if far < 13.0:
				continue
			var score := -absf(far - 19.0) * 0.12 + randf() * 0.6
			if near and not taken.is_empty():
				score -= p.distance_to(taken[-1]) * 0.8
			else:
				for t in taken: # (from several sides)
					score -= 1.0 if t.distance_to(p) < 8.0 else 0.0
			score -= 3.0 if _in_sight(p) else 0.0
			if score > most:
				most = score
				best = p
	return [best, atan2(hero.x - best.x, hero.z - best.z) + (randf_range(1.5, 2.6) * (1.0 if randf() < 0.5 else -1.0) if near else 0.0)]


func _in_sight(p: Vector3) -> bool:
	var cam: Camera3D = main.cam
	if cam == null or not cam.is_inside_tree() or not cam.is_position_in_frustum(p + Vector3.UP * 1.4):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p + Vector3.UP * 1.6, 1)
	return cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Every frame of play.
func tick(delta: float) -> void:
	if not hunting:
		return
	pack.cam = main.cam
	pack.tick(delta)
	if main.hero.dead():
		return
	if quiet > 0.0:
		quiet -= delta
		if quiet <= 0.0:
			quiet = 0.0
			from = pack.way.room_near(main.hero.global_position)
			from_yaw = main.hero.heading
			_bandages = main.hero.bandages
			_anger = main.hero.rage.anger
			_send(group + 1)
			main.said(["Someone is out there", "The Doorman wants a word", "They have your scent"][clampi(group - 1, 0, 2)], 3.0)
		return
	if out.all(func(v): return not v.alive()):
		quiet = QUIET
		main.hero.bandages = mini(main.hero.bandages + 1, main.hero.BANDAGES)
		main.said("The street is quiet. You find a bandage", 3.4)
		return
	if out.any(func(v): return v.alive() and v.mind.awake):
		_calm = 0.0
	else:
		_calm += delta
		if _calm > LONG:
			for v in out:
				v.mind.rouse(randf_range(0.0, 0.8))
	# (nobody of this group is forgotten at his post while the rest are dead)
	var alive := out.filter(func(v): return v.alive())
	if alive.size() < out.size() and pack.hunting().is_empty() and _calm > 8.0:
		for v in alive:
			v.mind.rouse(0.5)


## Back to the title.
func end() -> void:
	hunting = false
	main.hero.revive()
	main.hero.rage.anger = 0.0
	_all_back()
