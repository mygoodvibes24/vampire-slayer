extends RefCounted
## Plays him, for the checks and the films: goes to the nearest vampire and works through rows of buttons, a press about
## every third of a second, the way a thumb does. `lazy`: he only stands there. In the story he also walks on down the
## street: to the bandages, to the next ones, to the door.
const ROWS := ["attack attack kick gun", "attack kick gun", "kick attack attack", "gun attack kick", "attack attack attack", "heavy kick gun"]
const DoorBot = preload("res://tests/door_bot.gd")
const CLUB := "res://tests/club_bot.gd" # (it is one of these itself)
var main: Node
var _door: DoorBot
const COLD := "res://tests/cold_bot.gd"
const CELLAR := "res://tests/cellar_bot.gd"
var _club = null
var _cold = null
var _cellar = null
var lazy := false
var rows: Array = ROWS
var heals := false
var reach := 2.4 # metres: from here he begins a row of buttons (a man who only shoots does so from far off)
var _row: Array = []
var _n := 0
var _t := 0.0
var _up := {} # button -> seconds till it is let go
var _wait := 0.0
var _path := PackedVector3Array()
var _walk_t := 0.0


func _init(m: Node) -> void:
	main = m


func tick(delta: float) -> void:
	var h = main.hero
	for k in _up.keys():
		_up[k] -= delta
		if _up[k] <= 0.0:
			_up.erase(k)
			h.call(k)
	if h.dead() or lazy:
		_stick(Vector2.ZERO)
		return
	if main.stage == "street" and main.story.fight >= main.story.CELLAR:
		if _cellar == null:
			_cellar = load(CELLAR).new(main)
			_cellar.heals = heals
		_cellar.play(delta)
		return
	if main.stage == "street" and main.story.fight >= main.story.COLD:
		if _cold == null:
			_cold = load(COLD).new(main)
			_cold.heals = heals
		_cold.play(delta)
		return
	if main.stage == "street" and main.story.fight >= main.story.CLUB:
		if _club == null:
			_club = load(CLUB).new(main)
			_club.heals = heals
		_club.play(delta)
		return
	if main.stage == "street" and main.story.fight >= main.story.FIGHTS.size(): # (the doorman wants another way with him)
		if _door == null:
			_door = DoorBot.new(main)
		_door.tick(delta)
		return
	_t -= delta
	if h.held_by != null:
		if _t <= 0.0:
			_t = 0.14
			h.kick_down()
		return
	if heals and h.health < 45.0 and h.bandages > 0 and h.binding < 0.0 and h.state == h.MOVE:
		h.heal_down()
	if main.stage == "street" and not main.story.running:
		_walk(h)
		return
	_fight(h, delta)


## The nearest of them, and a row of buttons.
func _fight(h, delta: float) -> void:
	var best: Node3D = null
	var least := 99.0
	for v in main.folk:
		if v.alive():
			var d: float = v.global_position.distance_to(h.global_position)
			if d < least:
				least = d
				best = v
	if best == null or h.binding >= 0.0:
		_stick(Vector2.ZERO)
		_row.clear()
		return
	var to: Vector3 = best.global_position - h.global_position
	var yaw := wrapf(atan2(to.x, to.z) - main.cam.yaw - PI, -PI, PI)
	var way := Vector2(-sin(yaw), cos(yaw))
	_stick(way * (1.0 if least > 4.0 else 0.6) if least > maxf(1.9, reach - 1.0) and h.state == h.MOVE else (way * 0.4 if h.state == h.MOVE and _row.is_empty() and reach < 3.0 else Vector2.ZERO))
	# (the camera comes round after him, as a thumb would bring it)
	main.cam.look(Vector2(clampf(-yaw if absf(yaw) > 0.45 else 0.0, -1.0, 1.0) * delta * 2.4, 0.0))
	if _row.is_empty() and _t <= 0.0 and least < reach:
		_row = Array(String(rows[_n % rows.size()]).split(" "))
		_n += 1
	if not _row.is_empty() and _t <= 0.0:
		_press(_row.pop_front())
		_t = 0.34 if not _row.is_empty() else 0.75


## On down the street, round whatever stands there.
func _walk(h) -> void:
	_row.clear()
	if heals and h.health < 75.0 and h.bandages > 0 and h.binding < 0.0 and h.state == h.MOVE:
		h.heal_down()
	if h.binding >= 0.0:
		_stick(Vector2.ZERO)
		return
	var s = main.story
	var to: Vector3 = s.Street.DOOR
	var live: Array = main.folk.filter(func(v): return v.alive())
	if s.fight == 2 and not s.rested:
		to = s.REST
	elif not live.is_empty():
		live.sort_custom(func(a, b): return a.global_position.distance_to(h.global_position) < b.global_position.distance_to(h.global_position))
		to = live[0].global_position
	_walk_t -= 1.0 / 60.0
	if _walk_t <= 0.0:
		_walk_t = 0.4
		_path = main.pack.way.path(h.global_position, to)
	while _path.size() > 1 and Vector2(_path[0].x - h.global_position.x, _path[0].z - h.global_position.z).length() < 0.5:
		_path.remove_at(0)
	var d: Vector3 = (_path[0] if not _path.is_empty() else to) - h.global_position
	var yaw := wrapf(atan2(d.x, d.z) - main.cam.yaw - PI, -PI, PI)
	_stick(Vector2(-sin(yaw), cos(yaw)))
	main.cam.look(Vector2(clampf(-yaw if absf(yaw) > 0.12 else 0.0, -1.0, 1.0) / 60.0 * 1.6, 0.0))


func _press(b: String) -> void:
	var h = main.hero
	match b:
		"kick": h.kick_down()
		"rage": h.rage_down()
		"gun":
			h.gun_down()
			_up["gun_up"] = 0.06
		_:
			h.attack_down()
			_up["attack_up"] = 0.5 if b == "heavy" else 0.06


## (the stick as a pad gives it, so that main.gd reads it like any other)
func _stick(s: Vector2) -> void:
	for a in [["right", s.x], ["left", -s.x], ["forward", s.y], ["back", -s.y]]:
		if a[1] > 0.05:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])
