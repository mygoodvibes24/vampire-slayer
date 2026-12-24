extends RefCounted
## Plays Dominic against the doorman (door_fight.gd), for the checks and the films. `how`:
## "good" goes out of the way as the warning ends and cuts heavily into the opening; "ordinary" does the same, later, and
## not every time; "light" only taps ATTACK; "gun" only shoots; "run" only runs away; "stand" does nothing; "rage"
## is good, and full of anger.
var main: Node
var how := "good"
var _t := 0.0
var _what := -1
var _seen := 0.0 # seconds since that blow of his began
var _does := false # he will answer it
var _late := 0.0
var _up := {}
var _side := 1.0
var _cuts := 0
var _stood := Vector3.ZERO
var _idle := 0.0


func _init(m: Node, h := "good") -> void:
	main = m
	how = h


func _press(b: String) -> void:
	var h = main.hero
	match b:
		"dash":
			h.run_down()
			_up["run_up"] = 0.05
		"jump": h.jump_down()
		"kick": h.kick_down()
		"gun":
			h.gun_down()
			_up["gun_up"] = 0.05
		"rage": h.rage_down()
		_:
			h.attack_down()
			_up["attack_up"] = 0.42 if b == "heavy" else 0.05


## The stick as a pad gives it, toward `way` in the world.
func _go(way: Vector3) -> void:
	var s := Vector2.ZERO
	if way.length() > 0.01:
		var yaw := wrapf(atan2(way.x, way.z) - main.cam.yaw - PI, -PI, PI)
		s = Vector2(-sin(yaw), cos(yaw)) * minf(way.length(), 1.0)
	for a in [["right", s.x], ["left", -s.x], ["forward", s.y], ["back", -s.y]]:
		if a[1] > 0.05:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])


func tick(delta: float) -> void:
	var h = main.hero
	var d = main.story.door
	for k in _up.keys():
		_up[k] -= delta
		if _up[k] <= 0.0:
			_up.erase(k)
			h.call(k)
	_t -= delta
	if d.part == d.DOORWAY:
		var to := Vector3(16.0, 0, 32.0) if absf(h.global_position.z - 32.0) < 0.5 or h.global_position.x > 11.0 else Vector3(10.8, 0, 32.0)
		_go((to - h.global_position) * Vector3(1, 0, 1))
		_look(to, delta)
		return
	if d.part == d.WAIT:
		_go((main.story.Street.DOOR - Vector3(3, 0, 0) - h.global_position) * Vector3(1, 0, 1))
		return
	if d.part != d.FIGHT or h.dead() or how == "stand":
		_go(Vector3.ZERO)
		return
	var v = d.him
	var to: Vector3 = (v.global_position - h.global_position) * Vector3(1, 0, 1)
	var far := to.length()
	var ahead := to.normalized()
	var beside := ahead.cross(Vector3.UP)
	_look(v.global_position, delta)
	if h.held_by != null:
		_go(Vector3.ZERO)
		if _t <= 0.0 and how != "light":
			_t = 0.12 if how == "good" else 0.17
			_press("kick" if how != "gun" else "gun")
		elif _t <= 0.0:
			_t = 0.3
			_press("attack")
		return
	if h.global_position.distance_to(_stood) > 0.4:
		_stood = h.global_position
		_idle = 0.0
	_idle += delta
	if _idle > 1.0 and not (v.ends and v.kneeling()) and not v.striking() and h.state == h.MOVE and h._press < 0.0: # (nobody stands on one spot for ever)
		var road: Vector3 = (Vector3(3.0, 0, 32.0) - h.global_position) * Vector3(1, 0, 1)
		_go((beside * (1.0 if beside.dot(road) > 0.0 else -1.0) + road.normalized() * 0.3).normalized()) # (never into the house)
		return
	match how:
		"light":
			_go(ahead * 0.6 if far > 1.5 else Vector3.ZERO)
			if far < 2.2 and _t <= 0.0:
				_t = 0.30
				_press("attack")
			return
		"gun":
			_go(-ahead if far < 4.5 else Vector3.ZERO)
			if _t <= 0.0:
				_t = 0.42
				_press("gun")
			return
		"run":
			_go((-ahead + beside * 0.6) if far < 6.0 else Vector3.ZERO)
			return
	if v.kneeling():
		_go(ahead if far > 3.6 else Vector3.ZERO)
		if _t <= 0.0 and (v.ends or _idle < 1.0):
			_t = 0.8
			_press("attack")
		return
	if v.ends: # (on his way to his door)
		_go(ahead * 0.5 if far > 3.2 else Vector3.ZERO)
		return
	if how == "rage" and h.rage.ready():
		_press("rage")
	if v.striking():
		if _what != v.state:
			_what = v.state
			_seen = 0.0
			_does = randf() < (1.0 if how != "ordinary" else 0.62)
			_late = randf_range(0.02, 0.10) if how != "ordinary" else randf_range(0.0, 0.30)
			_side = 1.0 if randf() < 0.5 else -1.0
		_seen += delta
		var when: float = {v.GRAB: 0.72, v.BACK: 0.44, v.STAMP: 0.42, v.SWEEP: 0.62}[v.state] + _late
		if not _does:
			_go(Vector3.ZERO)
		elif _seen < when:
			_go(Vector3.ZERO)
		elif _seen - delta < when:
			if v.state == v.SWEEP:
				_go(Vector3.ZERO)
				_press("jump")
			else:
				_go(-ahead if v.state == v.STAMP else ahead * 0.5 + beside * _side if v.state == v.BACK else beside * _side + ahead * 0.15)
				_press("dash")
		return
	_what = -1
	if v.open_now() and far < 3.4:
		_go(ahead * 0.7 if far > 1.7 and h.state == h.MOVE and h._press < 0.0 else Vector3.ZERO)
		if _t <= 0.0 and h._press < 0.0 and _idle < 1.0: # (then a step to one side)
			_t = 0.62
			_press("heavy")
		return
	if h.health < 50.0 and h.bandages > 0 and h.binding < 0.0 and far > 2.6 and h.state == h.MOVE:
		h.heal_down()
	if h.binding >= 0.0:
		_go(-ahead * 0.5)
		return
	_go(ahead * 0.7 if far > 2.5 else -ahead * 0.6 if far < 1.8 else Vector3.ZERO)


func _look(at: Vector3, delta: float) -> void:
	var to: Vector3 = at - main.hero.global_position
	var yaw := wrapf(atan2(to.x, to.z) - main.cam.yaw - PI, -PI, PI)
	main.cam.look(Vector2(clampf(-yaw if absf(yaw) > 0.35 else 0.0, -1.0, 1.0) * delta * 2.6, 0.0))
