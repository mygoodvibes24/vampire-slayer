extends "res://tests/bot.gd"
## Plays him inside The Lantern (club_fight.gd): down the hall, through the curtain, across the floor, fights whoever
## comes, and goes out by the staff door. It fights as bot.gd does.

var hand := 1.0 # how quick his thumb is: a beginner's takes 1.6 times as long between two presses, and turns the picture later


func play(delta: float) -> void:
	delta /= hand
	var h = main.hero
	var c = main.story.club
	for k in _up.keys():
		_up[k] -= delta
		if _up[k] <= 0.0:
			_up.erase(k)
			h.call(k)
	if h.dead() or lazy:
		_stick(Vector2.ZERO)
		return
	_t -= delta
	if h.held_by != null:
		if _t <= 0.0:
			_t = 0.14
			h.kick_down()
		return
	if heals and h.health < (45.0 if c.part == c.FIGHT else 90.0) and h.bandages > 0 and h.binding < 0.0 and h.state == h.MOVE:
		h.heal_down()
	match c.part:
		c.HALL: _to(c.Club.out(Vector3(0, 0, 0.5)), delta)
		c.CROSS: _to(c.Club.out(c.Club.MIDDLE), delta)
		c.WAY: _to(c.Club.out(c.Club.Plan.STAFF - Vector3(0, 0, 0.4)), delta)
		c.BREATH: _to(c.Club.out(c.BOX * Vector3(1, 0, 1) - Vector3(1.2, 0, 0)) if not c._rested else c.Club.out(c.Club.MIDDLE), delta)
		c.FIGHT: _fight(h, delta)
		_: _stick(Vector2.ZERO)


## There, round whatever stands in the way.
func _to(to: Vector3, delta: float) -> void:
	_row.clear()
	var h = main.hero
	_walk_t -= delta
	if _walk_t <= 0.0:
		_walk_t = 0.4
		_path = main.pack.way.path(h.global_position, to)
	while _path.size() > 1 and Vector2(_path[0].x - h.global_position.x, _path[0].z - h.global_position.z).length() < 0.5:
		_path.remove_at(0)
	var d: Vector3 = ((_path[0] if not _path.is_empty() else to) - h.global_position) * Vector3(1, 0, 1)
	if h.global_position.distance_to(to) < 1.0:
		d = (to - h.global_position) * Vector3(1, 0, 1)
	var yaw := wrapf(atan2(d.x, d.z) - main.cam.yaw - PI, -PI, PI)
	_stick(Vector2(-sin(yaw), cos(yaw)) if d.length() > 0.1 else Vector2.ZERO)
	main.cam.look(Vector2(clampf(-yaw if absf(yaw) > 0.12 else 0.0, -1.0, 1.0) * delta * 1.6, 0.0))
