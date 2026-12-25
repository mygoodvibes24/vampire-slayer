extends "res://tests/cold_bot.gd"
## Plays him in the cellar (vesper_fight.gd): out of the lift, down the vault, and against Vesper. Near her it fights as the others do.
## In the dark it answers a rush with `answer`: "cut", "gun", "run", "any" of them, "tap" (ATTACK now and then, whatever she does),
## or "" not at all. How soon: `wits` seconds after she sets off (or her eyes open, for the gun), more or less by `blur`; and once in a
## while (`sleeps`) not at all. `learns`: so many rushes it stands and wonders first. tests/cellar_runs.gd measures it.

var answer := "any"
var wits := 0.22
var blur := 0.06
var sleeps := 0.0
var learns := 0
var every := 1.3 # "tap": seconds between two
var bites := true # it tears itself loose
var dashes := 0.9 # how often it gets out of the way of the blow nothing stops
var _asleep := false
var _aside := 0.0
var _due := -1.0
var _what := ""
var _of := -1 # the rush it has made up its mind about


func play(delta: float) -> void:
	var c = main.story.vesper
	var h = main.hero
	match c.part:
		c.LIFT, c.WALK:
			_lets_go(delta)
			_to(c.Cellar.out(Vector3(c.Cellar.Plan.BOX.x, 0, 1.4)) if not c._rested and heals else c.Cellar.out(Vector3(0, 0, 8.0)), delta)
		c.PLAYS: _fights(delta)
		c.NO_TIME:
			if not _gets_out_of_it(delta):
				_fights(delta)
		c.HUNTS:
			if h.held_by != null or c.way in ["open", "come", "strike", "linger"]:
				_due = -1.0
				_fights(delta)
			else:
				_lets_go(delta)
				_dark(delta)
		_:
			_lets_go(delta)
			_stick(Vector2.ZERO)


## Her third blow, which nothing stops: she hisses and gathers for it, and he lets be and dashes aside, if he is one to.
func _gets_out_of_it(delta: float) -> bool:
	var c = main.story.vesper
	var h = main.hero
	if not c.her.unbroken:
		_asleep = randf() >= dashes
		_aside = wits + randfn(0.0, blur)
		return false
	_aside -= delta
	if _asleep or h.dead() or h.held_by != null or _aside > 0.0:
		return false
	_lets_go(delta)
	if c.way == "strike" and c._w > 0.15 and h.state == h.MOVE and _aside > -8.0:
		_aside = -9.0
		_sideways()
	return true


func _lets_go(delta: float) -> void:
	for k in _up.keys():
		_up[k] -= delta
		if _up[k] <= 0.0:
			_up.erase(k)
			main.hero.call(k)


func _dark(delta: float) -> void:
	var c = main.story.vesper
	var h = main.hero
	_row.clear()
	_stick(Vector2.ZERO)
	if h.dead() or lazy:
		return
	if heals and h.health < 45.0 and h.bandages > 0 and h.binding < 0.0 and h.state == h.MOVE and c.way in ["gone", "leave"]:
		h.heal_down()
	if answer == "tap":
		_t -= delta
		if _t <= 0.0:
			_t = every * randf_range(0.7, 1.3)
			_press("attack")
		return
	if answer == "" or c.rushes <= learns:
		return
	if _of != c.rushes and c.way == "eyes":
		_of = c.rushes
		_what = answer if answer != "any" else ["cut", "gun", "run", "cut"].pick_random()
		_due = -1.0 if randf() < sleeps else wits + randfn(0.0, blur) + (0.25 if _what == "gun" else 0.0)
	if _due < 0.0 or not (c.way == "rush" or _what == "gun" and c.way == "eyes" and c._in_picture()):
		return
	_due -= delta
	if _due > 0.0:
		return
	_due = -1.0
	match _what:
		"cut": _press("attack")
		"gun": _press("gun")
		"run": _sideways()


func _sideways() -> void:
	_stick(Vector2(1.0 if randf() < 0.5 else -1.0, 0))
	main.hero.stick = Vector2(1, 0)
	main.hero.run_down()
	_up["run_up"] = 0.06
