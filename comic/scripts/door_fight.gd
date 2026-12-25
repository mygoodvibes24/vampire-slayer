extends Node
## The doorman's fight at the door of The Lantern, the end of Merrow Street (docs/STORY.md). story.gd hands over when
## the last fight of the street is won, or Pause does. The others hiss and draw back, he comes out; the duel, which
## door_keeper.gd fights; the end he is given, through his own doors; and then Dominic walks in after him.
##
## `next`: what follows inside. Empty, it is the card that ends the street; the club puts itself there.

const Keeper = preload("res://scripts/door_keeper.gd")
const Street = preload("res://scripts/street.gd")
const Hud = preload("res://scripts/opening_hud.gd")
const Meter = preload("res://scripts/door_meter.gd")
const Pointer = preload("res://scripts/door_pointer.gd")

signal entered # Dominic is through the door

enum { OFF, WAIT, SCENE, FIGHT, FINISH, DOORWAY, DONE }

const HOME := Vector3(10.4, 0, 32.0) # where he stands guard
const HOME_YAW := -PI * 0.5
const CAME_TO := Vector3(6.89, 0, 33.14) # (as far as he comes in the scene)
const CAME_YAW := -1.79
const FROM := Vector3(5.6, 0, 31.2) # and Dominic, when it begins
const FROM_YAW := PI * 0.5
const NEAR := 11.5 # metres from the door: they see him come
const OPEN_DOORS := Vector3(14.6, 1.6, 32.0)
const AGAIN := 9.0 # seconds, and he is told again where to go
const BREATH := 2.4 # seconds after the last of the four
const AREA := Rect2(-4.0, 22.5, 14.1, 19.0) # x, z: nobody leaves it while it lasts (and the camera keeps clear of the houses opposite)
const GATE := 2 # the third of those walls, along the houses, goes when the doors are open
const EXTRA := 32 # the layer of those walls: only Dominic minds them
const SHOTS := [2.5, 5.5, 8.6] # when each picture of the scene ends
const LINE := "Not on the list."
const INSIDE := 2.96 # of his fall: the doors have burst, and we see him from within
const FALLS := 0.30 # of the stab: the blade is in
const HINT := 4.2
const REACHED := 4.5 # metres: nearer than that when it goes past him, he has got out of its way
const HINTS := {
	"rule": ["Make him miss, then hit hard", "Make him miss, then hit hard"],
	"grab": ["His hand opens: tap RUN, dash aside", "His hand opens: dash aside ({sprint}, tapped)"],
	"now": ["Now! Hold ATTACK for a heavy cut", "Now! Hold {attack} for a heavy cut"],
	"light": ["Light cuts do nothing. Let him miss, then hold ATTACK, or KICK", "Light cuts do nothing. Let him miss, then hold {attack}, or kick ({kick})"],
	"early": ["He is on his guard. Let him miss first", "He is on his guard. Let him miss first"],
	"gun": ["Silver only stings him. Let him miss, then hit hard", "Silver only stings him. Let him miss, then hit hard"],
	"back": ["His shoulder turns away: dash in under it", "His shoulder turns away: dash in under it ({sprint}, tapped)"],
	"stamp": ["He lifts his boot: away from his feet", "He lifts his boot: away from his feet"],
	"sweep": ["He swings low now: JUMP over the post", "He swings low now: jump over the post ({jump})"],
	"end": ["Finish him: ATTACK", "Finish him: {attack}"],
	"in": ["The door is open. Go in", "The door is open. Go in"],
}

var main: Node
var part := OFF
var him: Keeper
var next := Callable()
var tries := 0
var hud: Hud
var meter: Meter
var told := {} # hints given (the checks read it)
var knows := {} # of his blows: he has got out of the way of it once, and is not told again
var misses := 0
var early := 0 # and hard blows while he was on his guard
var light := 0 # light cuts that did nothing, since anything last did
var _shots := 0
var _t := 0.0
var _hint_t := 0.0
var _on := "" # the hint that stands there
var _was_open := false
var _later := "" # a hint that waits till his blow is over
var _later_button := ""
var _say_in := 0.0
var pointer: Pointer
var _eye: Camera3D
var _walls: StaticBody3D
var _wall: AudioStreamPlayer
var _party: AudioStreamPlayer
var _loud := [0.0, 0.0] # the music through the wall, and with the doors open
var _want := [0.0, 0.0]
var _leaf := 0.0 # how far the doors are open
var _leaf_v := 0.0
var _leaf_to := 0.0
var _stiff := 60.0
var _said := {}
var _pair: Array = [] # the two who draw back
var _burnt := -1.0
var _reel_t := 0.0
var _beside := 99.0 # the way the camera looks while he is held up (99: he is not)
var _push := 0.0
var _after := 0.0


func setup(m: Node) -> void:
	name = "DoorFight"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	main = m
	_eye = Camera3D.new()
	_eye.near = 0.08
	_eye.far = 900.0
	add_child(_eye)
	hud = Hud.new()
	main.hud.add_child(hud)
	main.hud.move_child(hud, main.touch.get_index()) # (under the thumb's buttons)
	hud.visible = false
	pointer = Pointer.new()
	pointer.main = main
	pointer.visible = false
	main.hud.add_child(pointer)
	meter = Meter.new()
	meter.main = main
	main.hud.add_child(meter)
	meter.visible = false
	main.hero.struck.connect(_struck)
	main.hero.shot.connect(_shot)
	main.hero.began.connect(func(q):
		if part == FIGHT and q == main.hero.Swings.ALL.ref_door_stab:
			_last_blow())


func on() -> bool:
	return part != OFF


## He comes in the women's stead: nobody else is about at his door but the two men of the scene, and so there is
## room for his pictures. The women whom he has just killed have burnt out by then.
func _ready_for_him() -> void:
	if him != null:
		return
	for v in main._women:
		v.leave()
	main.ladies_rest(true)
	_make()


## He is made when he is first needed, and gone with stop().
func _make() -> void:
	if him != null:
		return
	him = Keeper.new()
	him.fence = AREA
	him.hero = main.hero
	him.process_mode = Node.PROCESS_MODE_PAUSABLE
	main.add_child(him)
	him.setup(HOME, HOME_YAW)
	him.visible = false
	him.brass = main.street.post
	him.post_at = Street.POST
	him.stepped.connect(func(at): 
		main.sound.play("step", at, 9.0, 0.55)
		if part == FIGHT and at.distance_to(main.hero.global_position) < 4.0:
			main.cam.knock(Vector3.DOWN, 0.22))
	him.warned.connect(_warns)
	him.lashed.connect(func(_w): main.sound.play("swing_heavy", him.middle(), 6.0, 0.72))
	him.missed.connect(_missed)
	him.caught.connect(func():
		_hint_t = 0.0
		main._say("", 0.0)
		meter.quiet()
		main.sound.play("growl", him.face_at(), 4.0, 0.62)
		main.cam.knock(Vector3.UP, 0.9))
	him.threw.connect(func(): main.sound.play("growl", him.face_at(), 6.0, 0.55))
	him.refused.connect(_refused)
	him.bitten.connect(func(_p, much):
		light = 0
		meter.bitten(much))
	him.knelt.connect(_knelt)
	him.rose.connect(func(): main.sound.play("growl", him.face_at(), 3.0, 0.7))
	him.armed_himself.connect(func():
		main.street.stand_post(false)
		main.sound.play("ricochet", Street.POST, 5.0, 0.5)
		main.sound.play("cut", Street.POST, 0.0, 0.6))
	him.stamped.connect(func(at):
		main.effects.puff(at)
		main.sound.play("fall", at, 9.0, 0.55)
		meter.ring(at, him.RING)
		main.cam.knock(Vector3.DOWN, 1.5 if at.distance_to(main.hero.global_position) < 4.0 else 0.6))
	him.fell_back.connect(_doors_burst)
	him.lay_down.connect(func():
		main.sound.play("fall", him.middle(), 8.0, 0.5)
		main.effects.puff(him.middle()))
	_walls = StaticBody3D.new()
	_walls.collision_layer = EXTRA
	_walls.collision_mask = 0
	var a := AREA
	for q in [[a.position.x - 0.5, a.get_center().y, 1.0, a.size.y + 4.0], [3.0, a.position.y - 0.5, 24.0, 1.0], [a.end.x + 0.5, a.get_center().y, 1.0, a.size.y + 4.0], [3.0, a.end.y + 0.5, 24.0, 1.0], [10.9, 29.5, 1.5, 0.2], [10.9, 34.5, 1.5, 0.2]]: # (the last two: behind the ropes nobody gets caught)
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(q[2], 9.0, q[3])
		c.shape = b
		c.position = Vector3(q[0], 4.0, q[1])
		_walls.add_child(c)
	main.add_child(_walls)
	_wall = _tune("club_wall")
	_party = _tune("club_party")


func _tune(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
	s.loop = true
	p.stream = s
	p.bus = "Music"
	p.volume_db = -60.0
	add_child(p)
	return p


## The street is won: from now on they wait for him at the door. `now`: he is put there (Pause, or the card).
func begin(now := false) -> void:
	if now:
		_ready_for_him()
	part = WAIT
	tries = 0
	told.clear()
	knows.clear()
	_say_in = AGAIN # (story.gd has just said it)
	_t = 0.0 if not now else BREATH
	_want = [0.55, 0.0]
	_park()
	if now:
		main.hero.place(FROM, FROM_YAW)
		main.cam.snap_behind(main.hero.heading)
		_scene()


func _park() -> void:
	main.traffic.fight = Vector3(0, 0, 32.0)
	main.traffic.reach = 17.0


func stop() -> void:
	if part == OFF:
		return
	part = OFF
	_end_scene()
	for v in _pair:
		v.leave()
	_pair.clear()
	_leaf = 0.0
	_leaf_v = 0.0
	_leaf_to = 0.0
	main.street.open_doors(0.0)
	main.street.stand_post(true)
	main.street.post.visible = true
	main.hero.collision_mask &= ~EXTRA
	main.hero._closer(null)
	main.cam.past_to = 0.0
	main.cam.shy = null
	meter.visible = false
	pointer.on = false
	main.touch.show_me = ""
	main.traffic.folk = []
	if him in main.folk:
		main.folk = []
		main.hero.folk = []
	for n in [him, _walls, _wall, _party]:
		if n != null:
			n.queue_free()
	him = null
	_walls = null
	_wall = null
	_party = null


## He fell to him: at the door again.
func again() -> void:
	tries += 1
	_start(FROM, FROM_YAW, HOME, HOME_YAW)


# ---------------------------------------------------------------- the scene
func _scene() -> void:
	part = SCENE
	_t = 0.0
	_said.clear()
	var h: Node3D = main.hero
	h.attack_clear()
	h.place(Vector3(5.6, 0, 30.9), FROM_YAW + 0.06)
	h.anim.sheath.draw()
	h.health = h.HEALTH
	h.bandages = h.BANDAGES
	main.traffic.clear()
	_park()
	main.story.running = false
	main._say("", 0.0)
	main.toast.modulate.a = 0.0
	for v in main.vampires:
		v.leave()
	main.vampires = []
	main.folk = []
	h.folk = []
	main.pack.folk = []
	main.bars.folk = []
	_pair = [main._who("m0"), main._who("m2")]
	for i in 2:
		var v: Node3D = _pair[i]
		v.home = Vector3([10.3, 9.9][i], Street.ground_y(10.0, 32.0), [30.3, 34.0][i])
		v.home_yaw = HOME_YAW + [0.1, -0.15][i]
		v.reset()
		v.apart = true
		v.looks_to = h.global_position + Vector3.UP * 1.6
		v.told = _draws_back.bind(i)
	him.visible = false
	_leaf_to = 0.0
	meter.visible = false
	for c in [main.hero_hud, main.gun_hud, main.bars]:
		c.visible = false
	hud.visible = true
	hud.film = true
	hud.bars = 1.0
	_eye.current = true
	_look()
	main._layout()


func _draws_back(v: Node3D, delta: float, i: int) -> void:
	if _t < 0.75 + 0.2 * i:
		v.stand_to(main.hero.global_position, 3.0, delta)
	else:
		v.back_off(Vector3([0.10, 0.18][i], 0, [-1.0, 1.0][i]).normalized(), 1.5, 2.2, delta)


func _once(n: String) -> bool:
	if _said.has(n):
		return false
	_said[n] = true
	return true


func _playing(delta: float) -> void:
	_t += delta
	var h: Node3D = main.hero
	h.calm = 0.0 # (sword in hand)
	if _t > SHOTS[1]: # (and up over his shoulder)
		h._press = 0.2
	if _t > 0.25 and _once("hiss"):
		main.sound.play("crowd", Vector3(10.2, 1.6, 32.0), 6.0)
	if _t > 1.2 and _once("hiss2"):
		main.sound.play("hiss", _pair[1].global_position + Vector3.UP * 1.6, 4.0, 1.2)
	if _t > SHOTS[0] - 0.25 and _once("open"):
		_leaf_to = 1.0
		_stiff = 26.0
		main.sound.play("doors", Street.DOOR + Vector3.UP, -5.0, 0.8)
		_want = [0.35, 0.40]
	if _t > SHOTS[0] and _once("out"):
		for v in _pair:
			v.leave()
		_pair.clear()
		him.begin(Vector3(14.9, 0, 32.0), HOME_YAW)
		him.brisk = 1.7
		him.walk_to(Vector3(10.0, 0, 32.4))
	if _t > SHOTS[1] and _once("near"):
		him.begin(Vector3(7.1, 0, 33.05), HOME_YAW - 0.22)
		h.place(Vector3(7.55, 0, 30.85), FROM_YAW - 0.55)
		him.reach()
		_leaf_to = 0.0
		_leaf = 0.0
		main.street.open_doors(0.0)
		_want = [0.8, 0.0]
		main.sound.play("growl", him.face_at(), 3.0, 0.6)
	if _t > SHOTS[1] + 0.35 and _once("line"):
		hud.say(LINE, 2.4)
	_look()
	hud.tick(delta)
	if _t >= SHOTS[2]:
		h.attack_clear()
		_from_the_scene()


func _from_the_scene() -> void:
	var at := Vector3(4.7, 0, 30.9)
	_start(at, atan2(him.global_position.x - at.x, him.global_position.z - at.z), him.global_position, him.yaw)


## The three pictures: they draw back; he comes out from under the lantern; and then the one on the cover: he fills the
## door, his hand out, and Dominic before him.
func _look() -> void:
	if _t < SHOTS[0]:
		var k := _t / SHOTS[0]
		_shot_at(Vector3(3.4 + 0.5 * k, 1.35, 32.7), Vector3(11.0, 1.55, 32.0), 40.0)
	elif _t < SHOTS[1]:
		var k: float = (_t - SHOTS[0]) / (SHOTS[1] - SHOTS[0])
		_shot_at(Vector3(7.7 - 0.5 * k, 0.45, 33.3), Vector3(13.0 - 1.5 * k, 2.05 + 0.1 * k, 32.0), 40.0)
	else:
		var k: float = (_t - SHOTS[1]) / (SHOTS[2] - SHOTS[1])
		_shot_at(Vector3(4.05 + 0.2 * k, 0.36, 32.15), Vector3(9.05, 1.56, 32.10), 52.0)


func _shot_at(from: Vector3, to: Vector3, lens: float) -> void:
	_eye.fov = lens
	_eye.global_position = from
	_eye.look_at(to)


func _end_scene() -> void:
	hud.visible = false
	hud.film = false
	hud.told = ""
	if _eye.current:
		main.cam.current = true
	for c in [main.hero_hud, main.gun_hud, main.bars]:
		c.visible = true
	main._layout()


func cutting() -> bool:
	return part == SCENE or part == FINISH


func skip() -> void:
	if part == SCENE:
		_t = SHOTS[2]
		for v in _pair:
			v.leave()
		_pair.clear()
		him.visible = true
		him.place(CAME_TO, CAME_YAW)
		_from_the_scene()
	elif part == FINISH: # (all of it has happened: he has fallen through his doors and is burnt)
		if _once("in"):
			him.finish()
		if not _said.has("wide"):
			_doors_burst()
		_once("boot")
		_leaf = 1.0
		_leaf_v = 0.0
		var h: Node3D = main.hero
		if h.state == h.SWING:
			h.place(h.global_position, h.heading)
			h.anim.sheath.draw()
		_way_in()


# ---------------------------------------------------------------- the duel
func _start(at: Vector3, yaw: float, his: Vector3, his_yaw: float) -> void:
	part = FIGHT
	var h: Node3D = main.hero
	_end_scene()
	h.place(at, yaw)
	h.revive()
	h.bandages = h.BANDAGES
	h.anim.sheath.draw()
	h.collision_mask |= EXTRA
	him.brisk = 1.0
	if his == HOME or tries > 0:
		him.begin(his, his_yaw)
	else: # (he goes on from where the scene leaves him)
		him.ready_up()
	him.fights = true
	main.vampires = []
	main.pack.folk = []
	main.pack.on = false
	main.bars.folk = []
	main.folk = [him]
	h.folk = main.folk
	main.traffic.folk = main.folk
	_leaf_to = 0.0
	_leaf = 0.0
	_leaf_v = 0.0
	main.street.open_doors(0.0)
	main.street.stand_post(true)
	main.street.post.visible = true
	(_walls.get_child(GATE) as CollisionShape3D).set_deferred("disabled", false)
	_want = [1.0, 0.0]
	_burnt = -1.0
	misses = 0
	light = 0
	_shots = 0
	_hint_t = 1.2
	_on = ""
	_later = ""
	main.hero_hud.reset()
	main.cam.shy = him
	main.cam.snap_behind(yaw)
	meter.begin(him)
	_park()
	if tries == 0:
		_hint("rule")
	else:
		main._say("", 0.0)


func _hint(n: String, button := "") -> bool:
	if told.has(n) or part == OFF:
		return false
	if part == FIGHT and him.striking() and n in ["light", "early", "gun", "now"]: # (a blow is coming: that comes first)
		_later = n
		_later_button = button
		return false
	_later = ""
	told[n] = true
	_hint_t = HINT + 0.6
	_on = n
	main._say(Controls.say(HINTS[n][0], HINTS[n][1]), HINT)
	main.touch.show_me = button if Controls.by_touch() else ""
	return true


## What stood there is over: the next blow is coming, or he has closed up again.
func _hush() -> void:
	if part != FIGHT or _on == "" or _on == "end":
		return
	_on = ""
	_hint_t = minf(_hint_t, 0.0)
	main.touch.show_me = ""
	main._say("", 0.0)


func _warns(what: int) -> void:
	meter.warn(what)
	_hush()
	match what:
		him.GRAB:
			main.sound.play("growl", him.face_at(), 5.0, 0.72)
			_teach("grab", "run")
		him.BACK:
			main.sound.play("growl", him.face_at(), 1.0, 0.95)
			_teach("back", "run")
		him.SWEEP:
			main.sound.play("ricochet", him.middle(), -1.0, 0.45)
			_teach("sweep", "jump")
		him.STAMP:
			main.sound.play("growl", him.face_at(), 1.0, 0.6)
			_teach("stamp", "run")


## A blow of his is told each time it comes, till he has once got out of its way.
func _teach(n: String, button: String) -> void:
	if not knows.has(n):
		told.erase(n)
		_hint(n, button)


func _missed(what: int) -> void:
	misses += 1
	var far: float = him.global_position.distance_to(main.hero.global_position)
	if far < REACHED: # (one who stood far off has learnt nothing)
		knows[{him.GRAB: "grab", him.BACK: "back", him.SWEEP: "sweep", him.STAMP: "stamp"}[what]] = true
	if what == him.STAMP and far > 5.0:
		return
	meter.now()
	if _hint_t < HINT - 1.0 and _hint_t > 0.4: # (what he was told is over)
		_hint_t = 0.4
		main._say("", 0.0)
	if main.hero.state != main.hero.HURT:
		_hint("now", "attack")


## That was nothing to him, and it is to be seen and heard.
func _refused(point: Vector3, along: Vector3) -> void:
	meter.refuse(point)
	main.sound.play("ricochet", point, 1.0, 0.55)
	var back: Vector3 = ((main.hero.global_position - him.global_position) * Vector3(1, 0, 1)).normalized()
	main.effects.spark(point, back, along)


func _struck(who, _at, _along, m: Dictionary) -> void:
	if part != FIGHT or who != him or him.ends:
		return
	if not m.heavy and not m.has("limb"):
		light += 1
		if light >= 4 and light % 4 == 0:
			told.erase("light")
			_hint("light", "attack")
	elif him.shrugged:
		early += 1
		if early % 3 == 2:
			told.erase("early")
			_hint("early")


func _shot(_from, _to, who, _zone, _n) -> void:
	if part == FIGHT and who == him:
		_shots += 1
		if _shots == 5:
			_hint("gun")


func _knelt(n: int) -> void:
	light = 0
	early = 0
	meter.knee(n)
	main.sound.play("growl", him.face_at(), 7.0, 0.5)
	main.sound.play("fall", him.global_position, 6.0, 0.6)
	main.cam.knock(Vector3.DOWN, 1.2)
	_reel_t = 0.0


func _fighting(delta: float) -> void:
	var h: Node3D = main.hero
	_hint_t -= delta
	if _hint_t <= 0.6:
		_on = "" if _on != "end" else _on
	if _was_open and not him.open_now() and _on not in ["light", "early", "gun"]:
		_hush()
	_was_open = him.open_now()
	if _later != "" and not him.striking() and _hint_t <= 0.0 and not him.kneeling():
		_hint(_later, _later_button)
	if _hint_t <= 0.6 and main.touch.show_me != "":
		main.touch.show_me = ""
	var to: Vector3 = (h.global_position - him.global_position) * Vector3(1, 0, 1)
	main.cam.past_to = smoothstep(4.0, 2.4, to.length())
	if h.dead():
		meter.quiet()
		return
	_keeps_him_in(to.length(), delta)
	# (nobody stands in him)
	if h.held_by == null and not h.leap.air and to.length() < 0.80 and h._near_one == null:
		h._slide((to.normalized() if to.length() > 0.02 else Vector3(-1, 0, 0)) * minf(0.80 - to.length(), 3.0 * delta))
	if him.kneeling():
		_reel_t += delta
		if _reel_t > 0.3 and _reel_t - delta <= 0.3 or _reel_t > 5.0:
			_reel_t = 0.31 if _reel_t > 5.0 else _reel_t
			told.erase("end")
			_hint("end", "attack")
	# pushing at the end of his ground: that is not the way
	if h.state == h.MOVE and h.stick.length() > 0.5 and h.ground_speed < 0.4 and not AREA.grow(-0.9).has_point(Vector2(h.global_position.x, h.global_position.z)):
		_push += delta
		if _push > 0.8 and _hint_t <= 0.0 and not him.striking():
			_push = 0.0
			_hint_t = 4.0
			_on = "push"
			main._say("Not that way. The Lantern's door is behind him", 2.6)
	else:
		_push = 0.0


## How far round the camera stands while he is held up, so that both are seen, and how far down it looks when he lies.
func round_() -> float:
	if not _shown():
		if _beside < 90.0:
			_beside = 99.0
			main.cam.stays_round()
		return 0.0
	var cam: Camera3D = main.cam
	if _beside > 90.0: # (from where he stands to the right of him and a little beyond; or to the left, if that is nearer)
		var a: float = him.yaw + PI + 0.35 # (he does not hold him straight before him)
		var right := wrapf(a - 2.10 - cam.yaw, -PI, PI)
		var left := wrapf(a + 2.10 - cam.yaw, -PI, PI)
		_beside = wrapf(cam.yaw + (right if absf(right) < absf(left) + 1.4 else left), -PI, PI)
	var t := wrapf(_beside - cam.yaw, -PI, PI)
	return t if absf(t) > 0.01 else 0.01


## He is held up, or on his way through the air.
func _shown() -> bool:
	var h: Node3D = main.hero
	return part == FIGHT and (h.held_by != null or h.state == h.HURT and h._act.begins_with("ref_flung"))


func back() -> float:
	if _shown():
		return 0.75
	if part != FIGHT or main.hero.aiming:
		return 0.0
	return 0.30 + 0.45 * smoothstep(2.2, 1.2, him.global_position.distance_to(main.hero.global_position)) # (he is tall)


func dip() -> float:
	return -0.08 if part == FIGHT and main.hero.state == main.hero.HURT and main.hero._act == "ref_flung" else 0.0


## It is only the two of them: while no thumb is on it, the picture comes round after him, softly.
func _keeps_him_in(far: float, delta: float) -> void:
	var cam: Camera3D = main.cam
	if cam.since_look < cam.THUMB or main.hero.aiming or far > 6.0 or main.hero.held_by != null:
		_after = 0.0
		return
	var h: Vector3 = main.hero.global_position
	var off := wrapf(atan2(h.x - him.global_position.x, h.z - him.global_position.z) - cam.yaw, -PI, PI)
	var want := signf(off) * maxf(absf(off) - 0.16, 0.0)
	_after = lerpf(_after, clampf(want * 3.0, -2.6, 2.6), 1.0 - exp(-7.0 * delta))
	cam.yaw = wrapf(cam.yaw + _after * delta, -PI, PI)


# ---------------------------------------------------------------- the end of him
func _last_blow() -> void:
	part = FINISH
	_t = 0.0
	_burnt = -1.0
	_said.clear()
	meter.quiet()
	main.touch.show_me = ""
	main._say("", 0.0)
	main.toast.modulate.a = 0.0
	for c in [main.hero_hud, main.gun_hud]:
		c.visible = false
	meter.visible = false
	hud.visible = true
	hud.film = true
	main._layout()


func _finishing(delta: float) -> void:
	_t += delta
	var h: Node3D = main.hero
	var at: float = h.swing_t if h.swing == "ref_door_stab" else 9.0
	if at >= FALLS and _once("in"):
		him.finish()
		main.sound.play("growl", him.face_at(), 8.0, 0.45)
	if at >= 1.24 and _once("boot"):
		main.sound.play("flesh", him.middle(), 5.0, 0.6)
		main.sound.play("swing_heavy", him.middle(), 2.0, 0.8)
	if at < 1.0:
		if _said.get("eye") != "a":
			_said["eye"] = "a"
			_eye.current = true
		var mid: Vector3 = (h.global_position + him.global_position) * 0.5
		_shot_at(Vector3(mid.x - 1.05, 0.95, mid.z + 2.8 - 0.25 * at), mid + Vector3(0.10, 1.22, 0), 40.0)
	else:
		if _said.get("eye") != "b":
			_said["eye"] = "b"
			_said["from"] = Vector3(6.75, 0.85, 34.05)
			_said["t"] = _t
		var k: float = smoothstep(0.0, 3.0, _t - float(_said["t"])) # (Dominic whole beside him, all the way to the doors)
		_shot_at((_said["from"] as Vector3).lerp(Vector3(7.35, 0.95, 34.0), k), Vector3(11.6, 1.45, 32.3).lerp(Vector3(12.6, 1.45, 32.1), k), 40.0)
	if _said.has("wide") and him._t > INSIDE: # (from inside: he falls towards us and lies on his own threshold, head and claw to us, Dominic beyond)
		if not _said.has("low_t"):
			_said["low_t"] = _t
			him.lit(true)
		var k: float = smoothstep(0.0, 3.5, _t - float(_said["low_t"]))
		_shot_at(Vector3(17.35, 1.22, 31.75).lerp(Vector3(17.15, 1.30, 31.78), k), Vector3(14.6, 0.66, 32.0), 46.0)
	if _said.has("wide") and him.lies():
		_burnt = maxf(_burnt, 0.0) + delta
		if _once("ash"):
			main.effects.burn(him)
			main.sound.play("burn", him.middle(), 3.0, 0.8)
		him.burn(0.15 * smoothstep(0.0, 0.22, _burnt) + 0.85 * clampf((_burnt - 0.75) / 2.2, 0.0, 1.0)) # (it glows at once; then one has time to see him)
		if _burnt > 1.5 and _once("ash2"):
			main.effects.burn(him)
	hud.tick(delta)
	if _burnt > 3.0 or _t > 14.0:
		_way_in()


func _doors_burst() -> void:
	if part != FINISH or _said.has("wide"):
		return
	_said["wide"] = true
	_leaf_to = 1.0
	_leaf_v = 11.0
	_stiff = 70.0
	main.sound.play("doors", Street.DOOR + Vector3.UP, 5.0)
	main.sound.play("fall", Street.DOOR + Vector3.UP, 4.0, 0.6)
	_want = [0.0, 1.0]
	_loud[1] = maxf(_loud[1], 0.5)
	main.effects.puff(Vector3(14.2, 0.4, 31.2))
	main.effects.puff(Vector3(14.2, 0.4, 32.8))


func _way_in() -> void:
	part = DOORWAY
	_t = 0.0
	him.burn(1.0)
	him.visible = false
	him.brass = null
	main.street.post.visible = false
	main.folk = []
	main.hero.folk = main.folk
	main.traffic.folk = main.folk
	main.cam.shy = null
	main.cam.past_to = 0.0
	_leaf_to = 1.0
	(_walls.get_child(GATE) as CollisionShape3D).set_deferred("disabled", true)
	_end_scene()
	var h: Node3D = main.hero
	h.heading = atan2(Street.DOOR.x + 2.0 - h.global_position.x, Street.DOOR.z - h.global_position.z)
	main.cam.snap_behind(h.heading)
	told.erase("in")
	_hint("in")


func _walking_in(delta: float) -> void:
	_t += delta
	var p: Vector3 = main.hero.global_position
	if _t > 9.0:
		_t = 0.0
		told.erase("in")
		_hint("in")
	if p.x > 14.9 and absf(p.z - 32.0) < 2.0:
		part = DONE
		main._say("", 0.0)
		entered.emit()
		if next.is_valid():
			next.call()
		else:
			main.story._end()


# ---------------------------------------------------------------- every frame (story.gd)
func tick(delta: float) -> void:
	pointer.on = part in [WAIT, DOORWAY]
	pointer.place = pointer.LANTERN if part == WAIT else OPEN_DOORS
	_doors(delta)
	_music(delta)
	match part:
		WAIT:
			_t += delta
			var h: Node3D = main.hero
			_say_in -= delta
			if _say_in <= 0.0 and not h.dead():
				_say_in = AGAIN
				main._say("The door. Go into The Lantern", 4.0)
			if him == null and (_t > BREATH or not main._women.any(func(v): return v.model.visible)):
				_ready_for_him()
			if _t > BREATH and not h.dead() and not h.leap.air and h.state == h.MOVE and h.global_position.distance_to(Street.DOOR) < NEAR:
				_scene()
		SCENE:
			_playing(delta)
		FIGHT:
			_fighting(delta)
		FINISH:
			_finishing(delta)
		DOORWAY:
			_walking_in(delta)


func _doors(delta: float) -> void:
	if absf(_leaf - _leaf_to) < 0.001 and absf(_leaf_v) < 0.01:
		return
	var left := delta
	while left > 0.0:
		var h := minf(left, 0.01)
		left -= h
		_leaf_v += ((_leaf_to - _leaf) * _stiff - _leaf_v * 7.0) * h
		_leaf += _leaf_v * h
		if _leaf > 1.10: # (against the wall)
			_leaf = 1.10
			_leaf_v = -absf(_leaf_v) * 0.3
	main.street.open_doors(maxf(_leaf, 0.0))


func _music(delta: float) -> void:
	var quiet := DisplayServer.get_name() == "headless"
	for i in 2:
		_loud[i] = move_toward(_loud[i], _want[i], delta * (1.6 if i == 1 and part == FINISH else 0.7))
	if quiet or not main.sound.on or _wall == null:
		return
	if not _wall.playing:
		_wall.play()
		_party.play() # (both from the first beat: it is one tune, inside and through the wall)
	_wall.volume_db = -5.0 + linear_to_db(maxf(_loud[0], 0.001))
	_party.volume_db = -8.0 + linear_to_db(maxf(_loud[1], 0.001))
