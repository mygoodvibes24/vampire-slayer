extends RefCounted
## Somebody who plays a mission from what the screen tells him: walks where the mark is, round what stands in the
## way, and fights whoever comes. He holds the phone's stick and buttons (touch_controls.gd), nothing else.
## story_checks.gd uses him, and so do the films.

const Vampire = preload("res://scripts/vampire.gd")

var m: Node
var h: Node
var clock := 0.0
var pace := 1.0 # how far he pushes the stick when he walks
var skill := 0.75 # how often he sees a blow coming and dashes from it
var goal = null # goes there, whatever the mark says
var peace := false # never fights
var still := false # and stands where he is
var cuts := 0.45 # seconds between two taps
var heavies := 0.0 # share of heavy swings
var _next := 0.0
var _tap := 0.0
var _seen := {}
var _hold := 0.0
var _plan: Array = []
var _plan_t := 0.0
var _to = null
var _walked := 0.0
var _was := Vector3.ZERO
var _used := {} # what he has already had in his hands
var _look_t := 0.0
var curious := false # goes to look at everything first
var _tried := false # the board, the wrong way


func _init(main: Node) -> void:
	m = main
	h = main.hero


func near() -> Node:
	var best: Node = null
	for v in m.vampires:
		if v.alive() and v.state != Vampire.KNOCKED and v.mind.awake and not v.told.is_valid() and (best == null or v.mind.away() < best.mind.away()):
			best = v
	return best


func turn_to(p: Vector3, much: float, dt: float) -> float:
	var to: Vector3 = p - h.global_position
	var off := wrapf(atan2(-to.x, -to.z) - m.cam.yaw, -PI, PI)
	m.cam.look(Vector2(-clampf(off * 3.0, -much, much) * dt, 0))
	return off


func push(way: Vector3, much: float) -> void:
	m.touch.stick = Vector2(way.x, -way.z).rotated(-m.cam.yaw).normalized() * much


func act(dt: float) -> void:
	clock += dt
	m.touch.stick = Vector2.ZERO
	if m.state == m.PLAY and m._scene() and not m.mode.hud.note.is_empty(): # (a paper: he reads it)
		_look_t += dt
		if _look_t > 2.0:
			_look_t = 0.0
			m.mode.skip()
		return
	if m.state == m.PLAY and m._scene() and not m.mode.hud.board.is_empty(): # (the switches: first wrong, then right)
		_look_t += dt
		if _look_t > 1.0:
			_look_t = 0.0
			var b: Dictionary = m.mode.hud.board
			if not _tried:
				_tried = true
				m.mode.hud.flicked.emit(0)
			elif not b.on.any(func(on): return on) and b.said == "It goes out.":
				pass
			else:
				m.mode.hud.flicked.emit(b.on.find(true) if b.on.find(true) > 0 else 0)
		return
	if m.state != m.PLAY or m._scene() or h.dead():
		return
	if m.touch.use != "" and not still and goal == null:
		var s: Dictionary = m.mode._spot
		if not _used.has(_name(s)):
			_look_t += dt
			if _look_t > 0.4:
				_look_t = 0.0
				if not s.last:
					_used[_name(s)] = true
				m._use()
			return
	_next -= dt
	if _hold > 0.0:
		_hold -= dt
		if _hold <= 0.0:
			h.attack_up()
	if h.held_by != null:
		_tap += dt
		if _tap > 0.2:
			_tap = 0.0
			h.attack_down()
			h.attack_up()
		return
	var v := near()
	if still:
		return
	if peace or v == null or v.mind.away() > 13.0:
		walk(dt)
		return
	var to: Vector3 = v.global_position - h.global_position
	turn_to(v.global_position, 3.0, dt)
	for o in m.vampires:
		if o.state != Vampire.ATTACK:
			_seen.erase(o)
			continue
		if not _seen.has(o):
			_seen[o] = [clock + randf_range(0.28, 0.45), randf() < skill]
		if _seen[o][1] and clock >= _seen[o][0] and _next <= 0.0 and _hold <= 0.0 and o._clip_t() < o._blow.hit[1]:
			_seen[o][1] = false
			_next = 0.5
			m.touch.stick = Vector2([-1.0, 1.0].pick_random(), -0.5)
			h.stick = m.touch.stick
			h.run_down()
			h.run_up()
			return
	var d: float = v.mind.away()
	if h.health < 45.0 and h.bandages > 0 and d > 5.0:
		h.heal_down()
		return
	if h.binding >= 0.0:
		return
	if d > 1.75:
		push(to, 1.0 if d > 4.0 else 0.6)
	if d < 2.1 and _next <= 0.0 and _hold <= 0.0:
		h.attack_down()
		if randf() < heavies:
			_hold = 0.55
			_next = 1.2
		else:
			h.attack_up()
			_next = cuts * randf_range(0.9, 1.5)


func _name(s: Dictionary) -> String:
	return "%d %s %s" % [m.mode.at, s.word, s.at]


func walk(dt: float) -> void:
	var to = goal if goal != null else m.mode.hud.goal_at
	if curious and goal == null and not peace and m.mode.get("spots") != null:
		for s in m.mode.spots:
			if (not s.last or s.word.begins_with("Take")) and not _used.has(_name(s)):
				to = s.at
				break
	if to == null:
		return
	if to != _to or _plan.is_empty() or clock > _plan_t or _way_off():
		_to = to
		_plan = Array(m.mode.pack.way.path(h.global_position, to))
		_plan_t = clock + 6.0
	while _plan.size() > 1 and ((_plan[0] - h.global_position) * Vector3(1, 0, 1)).length() < 0.45:
		_plan.pop_front()
	var way: Vector3 = (_plan[0] - h.global_position) * Vector3(1, 0, 1)
	if way.length() < 0.35:
		return
	turn_to(h.global_position + way, 1.6, dt)
	push(way, pace)
	_walked = clock
	_was = h.global_position


## He was led off it by a fight.
func _way_off() -> bool:
	return clock - _walked > 0.5 or h.global_position.distance_to(_was) > 1.0
