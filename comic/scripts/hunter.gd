extends RefCounted
## One vampire's mind: at his post he knows nothing; he wakes when he sees the hero, hears a shot, is touched or has
## him breathing down his neck; then he hunts. While it is not his turn (pack.gd) he goes round him; when it is, he
## comes in and strikes. vampire.gd has the body: the walking, the blows, the climbing.

const SEES := 17.0 # metres, ahead of him
const SEES_WIDE := 1.15 # radians to either side
const FEELS := 3.4 # behind his back too
const HEARS := 7.0 # and one who runs up to him
## clip -> when it can hurt (seconds of the clip), until when he still turns after him, how far and how wide it
## reaches (metres, radians to either side), what it costs, how high over his own feet it still finds something
const BLOWS := {
	"ref_claw": {"hit": [0.67, 0.80], "track": 0.54, "reach": 1.24, "wide": 0.85, "damage": 16.0, "from": 1.95, "ideal": 0.88, "extra": 0.52, "high": 1.65, "how": "claw"},
	"ref_claw_left": {"hit": [0.67, 0.80], "track": 0.54, "reach": 1.24, "wide": 0.85, "damage": 16.0, "from": 1.95, "ideal": 0.88, "extra": 0.52, "high": 1.65, "how": "claw"},
	"ref_pounce": {"hit": [0.72, 1.02], "track": 0.62, "reach": 0.92, "wide": 1.0, "damage": 8.0, "from": 3.5, "near": 2.0, "high": 0.7, "how": "bite"},
	# hers: one hand and at once the other (`again`: when the second can hurt); out of a turn, which she winds up for; from
	# high above, and that throws him; and her arms round him
	"ref_rake": {"hit": [0.40, 0.50], "again": [0.66, 0.76], "track": 0.58, "reach": 1.18, "wide": 0.9, "damage": 9.0, "from": 1.85, "ideal": 0.76, "extra": 0.65, "high": 1.6, "how": "claw"},
	"ref_rake_left": {"hit": [0.40, 0.50], "again": [0.66, 0.76], "track": 0.58, "reach": 1.18, "wide": 0.9, "damage": 9.0, "from": 1.85, "ideal": 0.76, "extra": 0.65, "high": 1.6, "how": "claw"},
	"ref_whirl": {"hit": [0.79, 0.89], "track": 0.50, "reach": 1.22, "wide": 1.1, "damage": 16.0, "from": 2.3, "ideal": 0.80, "extra": 0.7, "high": 1.6, "how": "claw"},
	"ref_dive": {"hit": [0.86, 1.00], "track": 0.60, "reach": 1.05, "wide": 1.0, "damage": 16.0, "from": 4.2, "near": 2.3, "stop": 0.80, "high": 0.9, "how": "leap"},
	"ref_embrace": {"hit": [0.70, 0.96], "track": 0.62, "reach": 0.90, "wide": 1.0, "damage": 8.0, "from": 2.6, "near": 1.2, "stop": 0.5, "high": 0.7, "how": "bite"},
}
## metres a second, how fast he gets going (m/s/s) and comes round (radians a second), and how near he waits
const WAYS := {
	"man": {"run": 3.3, "prowl": 1.1, "push": 9.0, "turn": 5.5, "ring": 2.7, "pace": 0.88, "quick": ["ref_claw", "ref_claw_left"], "bite": "ref_pounce"},
	"woman": {"run": 3.9, "prowl": 1.2, "push": 15.0, "turn": 9.0, "ring": 2.4, "pace": 0.95, "quick": ["ref_rake", "ref_rake_left"], "slow": "ref_whirl", "leap": "ref_dive", "bite": "ref_embrace"},
}

var v: CharacterBody3D # vampire.gd
var pack: Node
var w: Dictionary
var awake := false
var turn := 0.0 # seconds left of his turn to strike
var waited := 0.0 # seconds since he last had one
var cool := 0.0 # seconds before he can again
var stun := 0.0 # a blow has just stopped him
var side := INF # where round the hero he waits (a yaw)
var drift := 0.3
var sure := 0.0 # 0..1: he has nearly seen him
var _rouse := -1.0
var _look_t := 0.0
var _sees := false
var _path := PackedVector3Array()
var _path_t := 0.0
var _speed := 0.0
var _warn := -1.0
var _heard := false # and has made himself heard for it
var _was := Vector3.ZERO
var _stuck := 0.0
var _running := false
var _next := ""
var cuts := 0 # quick cuts he has had to take in a row
var slips := 0.0 # seconds before he can dodge again
var sly := false # this blow answers one he saw coming
var fear := 0.0 # seconds he keeps away from one who rages
var had_enough := Callable() # what she does after a second quick cut in a row, in place of striking back (vesper_fight.gd)
var _again := false # this is already his second blow of the same turn


func setup(body: CharacterBody3D) -> void:
	v = body
	w = WAYS[v.kin]
	drift = randf_range(0.18, 0.4) * (1.0 if randf() < 0.5 else -1.0)


func reset() -> void:
	awake = false
	turn = 0.0
	waited = 0.0
	cool = 0.0
	stun = 0.0
	side = INF
	sure = 0.0
	_rouse = -1.0
	_path.clear()
	_speed = 0.0
	_warn = -1.0
	_stuck = 0.0
	_next = ""
	cuts = 0
	fear = 0.0
	sly = false
	slips = 0.0


func away() -> float:
	return Vector2(v.hero.global_position.x - v.global_position.x, v.hero.global_position.z - v.global_position.z).length()


## He may be given a turn.
func ready() -> bool:
	return v.state == v.STAND and cool <= 0.0 and stun <= 0.0 and fear <= 0.0 and not v.falling()


func rouse(after: float) -> void:
	if not awake and (_rouse < 0.0 or after < _rouse):
		_rouse = after


## Struck: whatever he was at is over. (vampire.gd hurt() says when it is.)
func broken(secs: float) -> void:
	sly = false
	_again = false
	stun = maxf(stun, secs)
	cool = maxf(cool, secs + 0.1)
	_warn = -1.0
	_next = ""
	if turn > 0.0:
		pack.done(v, true)


## He has seen the other one's rage from `d` metres away. Some hang back for it, longer the nearer it was; one of them at
## least never does.
func daunted(d: float) -> void:
	if v.tough or v.proud or pack.seen_through():
		return
	var brave: bool = pack.hunting().all(func(o): return o == v or o.mind.fear > 0.0)
	if brave or randf() < 0.35:
		return
	fear = maxf(fear, randf_range(1.6, 3.6) * (1.0 if d < 5.0 else 0.6))
	if turn > 0.0:
		pack.done(v, true)


## A quick cut. After the second in a row he has had enough: he strikes back at once, whoever's turn it is.
func cut_again() -> void:
	cuts += 1
	if cuts < 2 or pack.in_dark or v.hero.dead() or v.hero.held_by != null:
		return
	cuts = 0
	fear = 0.0
	if had_enough.is_valid():
		had_enough.call()
		return
	if v.wary > 0.0 and randf() < 0.6: # (she would rather be out of it)
		v.spring_off()
		return
	stun = 0.10
	cool = 0.0
	turn = 1.6
	_next = w.quick[0 if randf() < 0.5 else 1]
	if not v in pack.turns:
		pack.turns.append(v)


## He knew what was coming and is out from under it: now he strikes, whoever's turn it is, and no quick cut stops that.
func answer() -> void:
	cuts = 0
	fear = 0.0
	stun = 0.0
	cool = 0.0
	if pack.in_dark: # (he is out from under it, and that is all)
		return
	turn = 2.6
	sly = true
	_next = w.quick[0 if randf() < 0.5 else 1]
	if not v in pack.turns:
		pack.turns.append(v)


## Every frame he is on his feet and free to do as he likes.
func think(delta: float) -> void:
	if not awake:
		_post(delta)
		return
	waited += delta
	cool -= delta
	slips -= delta
	stun -= delta
	fear = maxf(fear - delta, 0.0)
	var hero: Node3D = v.hero
	var to: Vector3 = (hero.global_position - v.global_position) * Vector3(1, 0, 1)
	var d := to.length()
	if stun > 0.0:
		_speed = move_toward(_speed, 0.0, delta * 12.0)
		v.walk(Vector3(sin(v.model.rotation.y), 0, cos(v.model.rotation.y)), _speed, delta)
		return
	if (pack.in_dark or pack.stares) and pack.still > 0.0: # (the lamps have just gone: only his eyes, and they do not move)
		_speed = 0.0
		v.stand_to(hero.global_position, w.turn * 0.4, delta)
		return
	if hero.dead(): # they come and stand over him
		_go(hero.global_position, 1.3 + 0.35 * v.bulk, true, delta)
		return
	if turn > 0.0:
		turn -= delta
		if _come_in(to, d, delta):
			return
	var up: float = hero.global_position.y - v.global_position.y
	if hero.leap.on_top() and up > 0.6 and turn > 0.0:
		if _up_after(up, d, delta):
			return
	if v.up and turn <= 0.0 and absf(up) < 0.8 and hero.leap.on_top(): # (up there with him: he stays, and does not walk off the edge)
		var back := v.global_position + (-to.normalized() if d < 1.5 else to.normalized()) * 0.35
		var there: float = pack.place.top_y(back.x, back.z, v.global_position.y + 0.4)
		if (d < 1.5 or d > 2.3) and absf(there - v.global_position.y) < 0.25:
			_go(back, 0.1, true, delta)
		else:
			_speed = 0.0
			v.stand_to(hero.global_position, w.turn * 0.6, delta)
	elif v.tough: # he does not go round anyone
		_go(hero.global_position, 1.5 if turn > 0.0 else w.ring, false, delta)
	elif turn > 0.0:
		_go(hero.global_position, 0.9, false, delta)
	else:
		var r: float = w.ring * pack.close + (1.7 if fear > 0.0 else 0.0) + 0.35 * sin(waited * 0.9 + v.get_index())
		var spot := hero.global_position + Vector3(sin(side), 0, cos(side)) * r
		if d < 9.0 and pack.way.solid(spot): # (a car stands there: round the other way)
			side = wrapf(side + 1.1 * delta * signf(drift), -PI, PI)
			spot = pack.way.room_near(spot)
		if fear > 0.0 and d < r - 0.3: # backwards, his eyes on him
			v.back_off(-to.normalized(), 1.5, w.turn, delta)
			_speed = 0.0
			return
		_go(spot, 0.25, d < r + 1.4 and not (Settings.phone_mode and pack.under_thumb(v)), delta)


## At his post, knowing nothing. It takes a moment to be sure of what he sees.
func _post(delta: float) -> void:
	if _rouse >= 0.0:
		_rouse -= delta
		if _rouse < 0.0:
			_wake()
			return
	if v.since_hit < 0.5:
		_wake()
		return
	var hero: Node3D = v.hero
	var to: Vector3 = hero.global_position - v.global_position
	var d := away()
	if hero.dead() or d > SEES:
		sure = move_toward(sure, 0.0, delta)
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.15
		var off := absf(wrapf(atan2(to.x, to.z) - v.model.rotation.y, -PI, PI))
		_sees = off < SEES_WIDE and _open()
		if d < HEARS and hero.ground_speed > 3.0 and _open(): # he comes running
			_sees = true
		if d < FEELS and (off < 2.0 or hero.ground_speed > 1.6 or d < 1.6) and _open():
			_sees = true
			sure += 0.3
	sure = clampf(sure + delta * ((1.0 + 2.2 * (1.0 - d / SEES)) if _sees else -0.5), 0.0, 1.0)
	if sure >= 1.0:
		_wake()


func _open() -> bool:
	var q := PhysicsRayQueryParameters3D.create(v.global_position + Vector3.UP * v.height * 0.9, v.hero.global_position + Vector3.UP * 1.5, 1)
	return v.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _wake() -> void:
	awake = true
	_rouse = -1.0
	cool = randf_range(0.2, 0.8)
	v.wake()


## His turn: near enough and facing him he strikes. True once he has begun, or stands and gathers for it.
func _come_in(to: Vector3, d: float, delta: float) -> bool:
	var hero: Node3D = v.hero
	var up: float = hero.global_position.y - v.global_position.y
	if _next == "":
		_next = w.quick[0 if randf() < 0.5 else 1]
		var free: bool = absf(up) < 0.4 and not v.up
		if pack.may_bite() and randf() < 0.45 and free:
			_next = w.bite
		elif w.has("leap") and d > 2.4 and randf() < 0.5 and free:
			_next = w.leap
		elif w.has("slow") and randf() < 0.35 and free:
			_next = w.slow
	var b: Dictionary = BLOWS[_next]
	if b.has("near") and (d < b.near or absf(up) > 0.5 or (d < b.from and not pack.way.clear(v.global_position, hero.global_position))):
		_next = w.quick[0]
		b = BLOWS[_next]
	if absf(up) > b.high or (up < -0.9):
		return false
	var off := absf(wrapf(atan2(to.x, to.z) - v.model.rotation.y, -PI, PI))
	if d > b.from + (0.35 if _warn >= 0.0 else 0.0) or off > 0.7:
		if off > 0.7 and d < b.from:
			_speed = move_toward(_speed, 0.0, delta * 10.0)
			v.walk(to.normalized(), _speed, delta)
			return true
		return false
	if _warn < 0.0 or (pack.in_dark and not _heard and not pack.seen(v)): # one he cannot see lets himself be heard first
		_warn = 0.0
		_heard = not pack.seen(v)
		if _heard:
			_warn = 0.70 if pack.in_dark else 0.55
			pack.warned.emit(v)
	_warn -= delta
	if _warn > 0.0 or pack.still > 0.0 or (not sly and (pack.since < 0.55 or pack.busy(v))): # (nor two at the same instant)
		_speed = move_toward(_speed, 0.0, delta * 10.0)
		v.walk(to.normalized(), _speed, delta)
		return true
	var n := _next
	_next = ""
	_warn = -1.0
	_speed = 0.0
	waited = 0.0
	turn = 5.0 # (until it is over)
	pack.since = 0.0
	if n == w.bite:
		pack.bitten()
	v.strike(n, b)
	return true


## The blow is over.
func struck(landed: bool) -> void:
	sly = false
	if not v.tough and not landed and not _again and randf() < 0.5 and away() < 2.6 and not v.hero.dead(): # (and the other hand)
		_again = true
		turn = 1.2
		cool = 0.0
		return
	_again = false
	cuts = 0
	cool = (randf_range(0.8, 1.6) if not v.tough else randf_range(0.7, 1.2)) * (0.6 if v.angry else 1.0) + (0.5 if landed else 0.0)
	if randf() < 0.5:
		drift = -drift
	pack.done(v)
	if v.wary > 0.0 and v.health < v.health_max and not v.hero.dead() and away() < 2.6 and randf() < 0.7: # (one who has done nothing to her has nothing to keep her off)
		v.spring_off()


## He stands on a car, higher than an arm can reach: up after him. True while he is about it.
func _up_after(up: float, d: float, delta: float) -> bool:
	var hero: Node3D = v.hero
	if v.up and absf(up) < 0.8:
		return false
	var b: Dictionary = BLOWS[w.quick[0]]
	if up < b.high and d < b.reach + 0.1 and (v.tough or waited < 4.0): # (his legs are within reach)
		return false
	var best := Vector3.INF
	var least := INF
	for i in 14:
		var way: Vector3 = Vector3(sin(TAU * i / 14.0), 0, cos(TAU * i / 14.0)) * (0.85 + 0.25 * v.bulk)
		var p: Vector3 = hero.global_position + way
		p.y = pack.place.top_y(p.x, p.z, hero.global_position.y + 0.5)
		if absf(p.y - hero.global_position.y) > 0.65 or hero.leap.slope(p) != Vector3.ZERO or pack.folk.any(func(o): return o != v and o.alive() and o.global_position.distance_to(p) < 0.7):
			continue
		var from: Vector3 = pack.way.room_near(p)
		var far := Vector2(from.x - v.global_position.x, from.z - v.global_position.z).length() + 1.5 * Vector2(from.x - p.x, from.z - p.z).length()
		if far < least and Vector2(from.x - p.x, from.z - p.z).length() < 2.2:
			least = far
			best = p
	if best == Vector3.INF:
		return false
	var foot: Vector3 = pack.way.room_near(best)
	if Vector2(foot.x - v.global_position.x, foot.z - v.global_position.z).length() < 0.5:
		v.climb(best)
		_speed = 0.0
		turn = 3.2
	else:
		_go(foot, 0.2, false, delta)
	return true


## Goes to `goal`, stopping `near` it: round what is in the way, clear of the others, turning before he runs.
func _go(goal: Vector3, near: float, slow: bool, delta: float) -> void:
	var here := v.global_position
	var to := (goal - here) * Vector3(1, 0, 1)
	var d := to.length()
	var hero: Node3D = v.hero
	var dir := to.normalized() if d > 0.01 else Vector3.ZERO
	if not v.up:
		_path_t -= delta
		if _path_t <= 0.0:
			_path_t = randf_range(0.28, 0.42)
			_path = PackedVector3Array() if pack.way.clear(here, goal) else pack.way.path(here, goal)
		while not _path.is_empty() and Vector2(_path[0].x - here.x, _path[0].z - here.z).length() < 0.45:
			_path.remove_at(0)
		if not _path.is_empty():
			dir = ((_path[0] - here) * Vector3(1, 0, 1)).normalized()
			d = maxf(d, near + 0.6)
	# the others
	var push := Vector3.ZERO
	var close: Array[Vector3] = [] # the way to each one he would soon run into
	for o in pack.folk:
		if o == v or not o.alive() or absf(o.global_position.y - here.y) > 1.2:
			continue
		var off: Vector3 = (here - o.global_position) * Vector3(1, 0, 1)
		var room: float = 0.65 + 0.32 * (v.bulk + o.bulk)
		if off.length() < room and off.length() > 0.001:
			push += off.normalized() * (room - off.length()) / room
			if off.length() < room - 0.18:
				close.append(-off.normalized())
	var most: float = w.prowl if slow else w.run * (1.4 if pack.rushing() else 1.0)
	if v.tough:
		_running = false
	else:
		if slow and d > 2.2: # (he has fallen behind)
			most = w.run
		_running = most > w.prowl + 0.1
	var want := most if d > near else 0.0
	if want > 0.0 and not _running and d < near + 0.5:
		want = maxf(want * (d - near) / 0.5, 0.5)
	if want > 0.0 and _running: # does not run into him
		want = minf(want, 0.8 + maxf(d - near, 0.0) * 3.0)
	if push.length() > 0.05:
		dir = (dir + push * 2.6).normalized() if want > 0.0 else push.normalized()
		want = maxf(want, minf(push.length() * 3.0, w.prowl)) if want <= 0.0 and push.length() > 0.25 else want
	for c in close: # (past him, not on into him)
		if dir.dot(c) > 0.0:
			dir = dir.slide(c) + c.cross(Vector3.UP) * 0.15
	dir = dir.normalized()
	if want <= 0.05:
		_speed = move_toward(_speed, 0.0, w.push * 1.2 * delta)
		_stuck = 0.0
		if _speed > 0.2:
			v.walk(dir if dir != Vector3.ZERO else to, _speed, delta)
		else:
			v.stand_to(hero.global_position, w.turn * 0.6, delta)
		_was = here
		return
	# he comes round first: a man cannot run sideways
	var off2 := absf(wrapf(atan2(dir.x, dir.z) - v.model.rotation.y, -PI, PI))
	want *= clampf(1.25 - off2 * 0.75, 0.12, 1.0)
	_speed = move_toward(_speed, want, (w.push if want > _speed else 14.0) * delta)
	v.walk(dir, _speed, delta)
	# somewhere he cannot get on: another way round, and at last straight out of it
	if (v.global_position - _was).length() > 0.25:
		_was = v.global_position
		_stuck = 0.0
	else:
		_stuck += delta
		if _stuck > 0.9 and fmod(_stuck, 0.5) < delta:
			_path = pack.way.path(here, goal)
			_path_t = 0.8
			drift = -drift
			side = wrapf(side + randf_range(-1.2, 1.2), -PI, PI)
		if _stuck > 1.6 and not v.up:
			v.squeeze(delta)
