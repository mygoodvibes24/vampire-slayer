extends "res://tests/club_bot.gd"
## Plays him behind the staff door (cold_fight.gd): through the kitchen to the switch, among the sleepers, the fight, the lift.
## `stabs`: whose coffin he goes to first ("" nobody's: he walks for the lift). tests/cold_runs.gd measures it.

var stabs := ""


func play(delta: float) -> void:
	var c = main.story.cold
	var h = main.hero
	if c.part == c.FIGHT:
		_fights(delta)
		return
	delta /= hand
	for k in _up.keys():
		_up[k] -= delta
		if _up[k] <= 0.0:
			_up.erase(k)
			h.call(k)
	if h.dead() or lazy:
		_stick(Vector2.ZERO)
		return
	_t -= delta
	if heals and h.health < 90.0 and h.bandages > 0 and h.binding < 0.0 and h.state == h.MOVE:
		h.heal_down()
	match c.part:
		c.KITCHEN:
			_to(c.Cold.out(c.AT_SWITCH), delta)
			if c._by_it() and _t <= 0.0:
				_t = 0.5
				_press("attack")
		c.OPENS: _to(c.Cold.out(Vector3(c.Cold.Plan.DOOR.x, 0, 0.4)), delta)
		c.AMONG:
			if stabs != "" and c._wakes < 0.0:
				var v: Node3D = c._who(stabs)
				_to(v.home + Vector3(-1.75, 0, 0), delta)
				if v.home.distance_to(h.global_position) < 2.1 and _t <= 0.0:
					_t = 0.6
					_stick(Vector2.ZERO)
					_press("attack")
			else:
				_to(c.Cold.out(c.Cold.Plan.GATE - Vector3(0, 0, 0.8)), delta)
		c.WAY:
			_to(c.Cold.out(c.Cold.Plan.BOX * Vector3(1, 0, 1) - Vector3(0, 0, 0.9)) if not c._rested else c.Cold.out(c.Cold.Plan.LIFT + Vector3(0, 0, 0.3)), delta)
		_: _stick(Vector2.ZERO)


## As in the club: at whoever is nearest, a press every third of a second or as slow as his thumb is.
func _fights(delta: float) -> void:
	delta /= hand
	var h = main.hero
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
	if heals and h.health < 45.0 and h.bandages > 0 and h.binding < 0.0 and h.state == h.MOVE:
		h.heal_down()
	_fight(h, delta)
