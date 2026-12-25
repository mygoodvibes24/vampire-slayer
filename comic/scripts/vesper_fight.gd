extends "res://scripts/chapter.gd"
## Under The Lantern (docs/STORY.md): the lift opens on a low vault with one light far off. The candles catch as he goes by them, and
## before an iron gate Vesper waits. She plays with him first; then she puts the lights out and comes at him out of the dark, one
## rush at a time; and when something behind the gate wakes she has no more time to hide.
## cold_fight.gd leads here (`next`), or Pause does. The rooms are cellar.gd. She is not one of a pack: here every step of hers
## comes from this script (vampire.gd `told`); her blows and what he does to her are the same as on the street.
##
## THE RUSH: gone (black, a step in the water) -> her eyes open at one of six places -> she comes, straight at him -> past him, and
## gone. Three things stop it: a blade or a boot as she comes, a bullet once her eyes are open, a dash out of her way.
##
## `next`: what follows once she is beaten: the gate stands open, the light is on, he stands where he stands. Empty, it is the card.

const Cellar = preload("res://scripts/cellar.gd")
const Hunter = preload("res://scripts/hunter.gd")

enum { OFF, DARK, LIFT, WALK, MEET, PLAYS, PUTS_OUT, HUNTS, NO_TIME, LAST, DONE }

const NAMES := ["off", "dark", "lift", "walk", "meet", "plays", "puts out", "hunts", "no time", "last", "done"]
const HAS := 320.0 # what she can take, all in all
const ENDS := {PLAYS: 0.65, HUNTS: 0.25} # of that is left when that part is over
const OPENS_AT := 0.5 # seconds after the black the lift's gate folds up by itself
const CATCH := [[0, 0.6], [1, 1.5], [2, 5.0], [3, 5.9]] # which candles catch when he is so far down (z)
const MEETS := 6.6 # and here she lets him see her
const HER_PLACE := Vector3(-0.25, 0, 10.72) # before the stone block, on which she sits
const HIS_PLACE := Vector3(-0.60, 0, 7.0) # and he, when they speak
const MEET_FOR := 9.0 # seconds
const RISES := 8.05 # she gets up
const DRAWS := 5.0
const MEET_SHOTS := [ # till when, from, to where, lens, how far it moves meanwhile
	[2.5, Vector3(0.42, 1.52, 5.0), Vector3(-0.10, 1.12, 10.7), 40.0, Vector3(-0.05, 0, 0.35)],
	[5.0, Vector3(-0.52, 1.36, 10.02), Vector3(-0.24, 1.33, 11.25), 27.0, Vector3(0.05, 0, 0.03)],
	[6.5, Vector3(-0.02, 1.46, 8.35), Vector3(-0.60, 1.55, 7.0), 34.0, Vector3(-0.03, 0, -0.04)],
	[9.0, Vector3(-0.46, 1.32, 9.90), Vector3(-0.26, 1.36, 11.25), 28.0, Vector3(0.02, 0, 0.02)],
]
const FALLS_AT := Vector3(2.45, 0, 11.55) # where she goes down, before the gate, and he stands over her
const STANDS_AT := Vector3(1.30, 0, 10.46)
const BOLT := 5.1 # seconds: it draws itself,
const SWINGS := [5.45, 7.0] # the gate swings,
const TURNS := 7.0 # she turns her head to the light,
const BURNS := 7.95 # and it takes her
const AMBER := [11.0, 11.7] # far back on the steps, a small warm light
const LAST_FOR := 12.0
const LAST_SHOTS := [
	[2.5, Vector3(2.35, 1.42, 8.15), Vector3(1.75, 1.00, 11.4), 42.0, Vector3(-0.05, 0, 0.12)],
	[5.0, Vector3(1.68, 1.22, 10.62), Vector3(2.44, 1.17, 11.55), 27.0, Vector3(0.03, 0, 0.03)],
	[7.0, Vector3(2.75, 1.45, 9.85), Vector3(1.75, 1.20, 13.0), 42.0, Vector3(0.0, 0, 0.12)],
	[9.3, Vector3(1.25, 1.22, 13.5), Vector3(2.30, 1.08, 11.55), 40.0, Vector3(-0.03, 0, 0.10)],
	[12.0, Vector3(2.10, 1.55, 7.70), Vector3(1.50, 1.20, 13.0), 42.0, Vector3(-0.04, 0, 0.20)],
]
const FROM := Vector3(0.0, 0, 3.2) # where he begins again
const RUNS := 5.4 # metres a second, between the pillars
const COMES := 4.3 # and at him
const BAYS := [Vector3(5.05, 0, 1.9), Vector3(5.05, 0, 6.5), Vector3(5.05, 0, 9.6)] # where she comes back out from behind a pillar (x to both sides)
const LINGERS := 0.62 # seconds after a blow of hers in which she stands before him
const OUT := 1.9 # seconds the candles take to go
const GONE := [1.0, 2.2] # seconds of nothing but steps
const EYES := [1.1, 0.7] # how long her eyes are open before she comes: the first two times, and then
const LONGER := 0.4 # and so much more for whoever has fallen twice
const IN_SIGHT := 0.5 # as long at least have they been in the picture,
const HEARD := 0.65 # or so long before it a hiss came from there
const RUSH := 0.55 # seconds she needs to him, or, from farther off, at this many metres a second:
const FASTEST := 11.5
const NEAR_ENOUGH := 8.0 # metres: from no farther, if she can choose
const ANSWER := 0.42 # seconds before she is there in which a blow must begin
const COMES_LIT := 2.2 # how much more of her edge shows as she comes: a red streak
const SOONER := 0.5 # and half of what she needs longer than RUSH, from far off, is his too
const LOCKS := 0.24 # and from here on she no longer turns after him
const COSTS := 14.0
const EASIER := 0.8 # of what her blows cost, for whoever has fallen twice
const OPEN := {"cut": 1.8, "gun": 1.2, "run": 0.8, "third": 1.3, "third hit": 0.7} # seconds she is open to him then
const AT_ONCE := 0.21 # of all she can take, the most one opening in the dark gives: then she tears herself loose (so two good answers do it)
const LIES := 2.8 # seconds, the longest she is on the ground
const HARDENED := 0.5 # when she has no more time: what harms her while she strikes, against while she is open
const CUT := 14.0 # what a blade does to one who runs into it
const HALF := 0.125 # when she has no more time: of all she can take, the most one opening gives, which is half of what she has left
const KEEPS := 10.0 # and with less than this nothing but an opening ends it, nor the first
const WHIRL := 13.0 # what the third blow costs whoever is not well
const WELL := 60.0
const SHIES := 2 # so often in one rush she shuts her eyes at a blow that comes too soon (from the fourth on once, and once for whoever has fallen, and not at all after a second fall),
const ELSEWHERE := 0.6 # seconds, and opens them in another place
const BESIDE := 0.36 # radians the picture stands beside her, so that he does not hide her
const SHOWN := [0.45, 0.95] # of the rush: from here to there her coat fills with colour
const POOL_OUT := 0.4 # seconds the light under her takes to go out
const TIRES := 5 # so many rushes on end without an answer, and she comes out by herself
const HERSELF := 6.0 # seconds
const AFTER_FALL := "Cut as she comes"

var rooms: Cellar
var her: Node3D
var led = null
var close := -1.0 # (hero_anim.gd ride(): the sword and the pistol have his fists)
var hand_off := 0.0
var way := "" # what she is at now: see _her()
var falls := 0
var tries := 0
var had := HAS # what she had when this part began: so she begins it again
var answers := {"cut": 0, "gun": 0, "run": 0}
var missed := 0 # rushes on end he had no answer to
var rushes := 0
var fell := {} # how often in each part
var seen_for := 0.0 # seconds her eyes have been in the picture this time
var hissed := -1.0 # seconds since the hiss from there, -1: none
var log := [] # of every rush: [how long the eyes were seen, how long before it the hiss, what came of it] (the checks read it)
var came := [] # of every rush, as she set off: [how long her eyes were in the picture, how long before it the hiss] (the checks read it)
var _w := 0.0 # seconds in it
var _for := 0.0 # and how many it takes
var _rim := 1.0 # how much of her edge shows
var _next := "" # her next blow
var _blows := 0 # in a row, when she has no more time
var _turns := 0
var _to := Vector3.ZERO
var _path: Array = []
var _aim := Vector3.ZERO
var _along := Vector3.BACK
var _at := -1 # which of the six places
var _was_at := -1
var _met := false # his blow has begun in time
var _met_by := ""
var _swift := RUSH
var _herself := 0.0
var _warned := -1.0
var _stepped := false
var _box: Node3D
var _rested := false
var _low_told := ""
var _tears := -1.0 # seconds till she tears herself loose
var _lies := 0.0 # seconds she has been on the ground
var _broken := false # he has stopped this blow of hers
var _shied := 0 # how often she has shut her eyes at a blow, this rush
var _openings := 0 # since she has no more time
var _seen := 0 # pictures of it behind the black
var _skin = null # her own colour
var _cloak := 0.0 # how much of her coat shows in the dark
var _flares := -1 # which candles burn up for her fall


func setup(m: Node) -> void:
	super(m)
	name = "VesperFight"
	tunes = {"dread": ["club_dread", -9.0], "fight": ["cold_fight", -9.0]}
	var h: Node3D = main.hero
	h.began.connect(_begins)
	h.struck.connect(_struck)
	h.shot.connect(_shot)
	h.footstep.connect(func(_l):
		if on() and rooms != null:
			rooms.ripple(h.global_position, 0.6))


## The rooms, when they are first needed; they stay.
func build() -> void:
	if rooms != null:
		return
	rooms = Cellar.new()
	main.add_child(rooms)
	rooms.build()
	her = main._one("VesperBelow", "vesper", 0)
	her.pack = main.pack
	her.mind.pack = main.pack
	her.leave()
	_box = main.story.first_aid_box()
	_box.position = Cellar.Plan.BOX
	_box.rotation.y = PI * 0.5
	rooms.add_child(_box)


## And gone again (story.gd begin()).
func away() -> void:
	if rooms == null or on():
		return
	her.queue_free()
	her = null
	_box = null
	rooms.queue_free()
	rooms = null


func _all() -> Array:
	return main._men + main._women + [her]


func begin() -> void:
	part = DARK
	_t = 0.0
	_dark = 0
	hud.black = 1.0
	hud.visible = true
	main.hero.peace = true
	main._layout()
	if rooms != null:
		_open_up()


func _open_up() -> void:
	_dark = -1
	build()
	tries = 0
	falls = 0
	fell.clear()
	told.clear()
	answers = {"cut": 0, "gun": 0, "run": 0}
	log.clear()
	came.clear()
	had = HAS
	rushes = 0
	_said.clear()
	_low_told = ""
	_enter()
	main.story.club.away() # (from down here nobody goes back up but by Pause)
	main.street.rest(true)
	_t = 0.0
	_seen = 0
	led = null
	_rested = false
	_box.visible = true
	rooms.dark_again()
	_load_tunes()
	_want = {"dread": 0.5, "fight": 0.0}
	var h: Node3D = main.hero
	h.place(Cellar.out(Cellar.Plan.LIFT), 0.0)
	h.bandages = h.BANDAGES
	h.peace = true
	main.cam.snap_behind(0.0)
	main._say("", 0.0)
	main._layout()


func _enter() -> void:
	main.go(rooms)
	main.traffic.fight = null
	main.traffic.clear()
	main.traffic.folk = []
	main.bike.visible = false
	main.sound._in = true
	_nobody()
	var h: Node3D = main.hero
	h.collision_mask |= Cellar.RAILS
	rooms.undress()
	rooms.dress(h.mats + [h.anim.pistol.mat], func(): return h.global_position, func(): return 1.0, Color(0.42, 0.55, 0.68), Color(0.36, 0.56, 0.80))
	rooms.dress([her.mat, her.burn_mat], func(): return her.global_position, func(): return _rim, Color(0.95, 0.07, 0.05), Color(0.80, 0.05, 0.05))


func stop() -> void:
	if part == OFF:
		return
	part = OFF
	_dark = -1
	way = ""
	led = null
	_film_off()
	_let_go()
	hud.ask("")
	hud.mark = null
	hud.say("", 0.0)
	hud.visible = false
	hud.black = 0.0
	pointer.on = false
	var h: Node3D = main.hero
	h.peace = false
	h.collision_mask &= ~Cellar.RAILS
	main.story.running = false
	main.pack.in_dark = false
	main.pack.still = 0.0
	_silence()
	main.effects.dim = 1.0
	if rooms == null:
		return
	her.unbroken = false
	her.hardened = 1.0
	her.tails.fly = 0.0
	_acts_off()
	her.mind.had_enough = Callable()
	her.health_max = HAS
	her.leave()
	her.collision_mask = 15
	rooms.undress()
	rooms.dark_again()
	rooms.tick(0.0, h)
	main.bike.visible = true
	main.sound._in = false
	main.go(main.street)


# ---------------------------------------------------------------- her
## She stands at `at` (its own metres), whole or not, and from now on does what this script says.
func _stands(at: Vector3, yaw: float) -> void:
	her.home = Cellar.out(at)
	her.home_yaw = yaw
	her.walks_into = 3 # (walls and pillars, not the edge he must keep)
	her.reset()
	her.health_max = HAS
	her.health = had
	her.holds_at = _least()
	her.told = _her
	her.mind.awake = true
	her.mind.had_enough = _had_enough
	her.stance = "ref_idle_vesper"
	_folk([her])
	main.pack.on = true


## What she must keep in this part.
func _least() -> float:
	return maxf(HAS * ENDS.get(part, 0.0), 1.0)


## And when she has no more time: the first opening is not the last.
func _keeps() -> float:
	return KEEPS if part == NO_TIME and _openings < 2 else _least()


func _does(n: String, secs := 0.0) -> void:
	way = n
	_w = 0.0
	_for = secs
	_warned = -1.0


func _far(p: Vector3) -> float:
	return Vector2(p.x - her.global_position.x, p.z - her.global_position.z).length()


## Every frame she is on her feet and free (vampire.gd): how she goes about what she is at.
func _her(v: Node3D, delta: float) -> void:
	var h: Node3D = main.hero
	match way:
		"come":
			v.take_stance("")
			_run(h.global_position, 0.9, COMES if _far(h.global_position) > 2.4 else 3.0, delta)
		"off", "leave":
			v.take_stance("")
			_run(_to, 0.2, RUNS, delta)
		"rush":
			_rushes(delta)
		"past":
			_goes(_along * (FASTEST if _w < 0.2 else 7.0) * delta)
			v.pose_at = minf(v.pose_at + delta, 0.90)
		"gone", "eyes":
			v.stand_to(h.global_position, 9.0, delta)
		_:
			v.stand_to(h.global_position, 6.0, delta)


## There, round the pillars, stopping `near` it.
func _run(to: Vector3, near: float, speed: float, delta: float) -> void:
	var here: Vector3 = her.global_position
	var d: Vector3 = (to - here) * Vector3(1, 0, 1)
	var dir := _round(here, to)
	if d.length() < near:
		her.stand_to(main.hero.global_position, 9.0, delta)
		return
	var off := absf(wrapf(atan2(dir.x, dir.z) - her.model.rotation.y, -PI, PI))
	her.walk(dir, minf(speed, 1.0 + maxf(d.length() - near, 0.0) * 5.0) * clampf(1.3 - off * 0.7, 0.1, 1.0), delta)


## Which way to go for `to`: straight, or by the corner of the pillar that stands there.
func _round(here: Vector3, to: Vector3) -> Vector3:
	var a := Cellar.within(here)
	var b := Cellar.within(to)
	for c: Vector3 in Cellar.Plan.PILLARS:
		var on := Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		var off := on - Vector2(c.x, c.z)
		if off.length() < 1.15 and Vector2(a.x, a.z).distance_to(on) > 0.05 and Vector2(b.x, b.z).distance_to(on) > 0.05:
			var side := off.normalized() if off.length() > 0.02 else Vector2(b.z - a.z, a.x - b.x).normalized()
			b = Vector3(c.x + side.x * 1.45, 0, c.z + side.y * 1.45)
			break
	var d := (b - a) * Vector3(1, 0, 1)
	return d.normalized() if d.length() > 0.01 else Vector3.BACK


## Moved by this script, along the ground; walls and pillars stop her, and she slides by them.
func _goes(m: Vector3) -> void:
	her.collision_mask = 3
	her._go(m)


func _had_enough() -> void:
	if part == PLAYS and _herself <= 0.0:
		_springs()
		_slips_off()
	elif part == NO_TIME and way != "open":
		_springs()
		_whirls()


## When she has no more time: whatever stops her, the next is the one that nothing stops.
func _whirls() -> void:
	her.unbroken = false
	_blows += 2 - _blows % 3
	_next = ""
	_does("come")


# ---------------------------------------------------------------- near him
const ROW := ["ref_rake", "ref_whirl", "ref_rake_left", "ref_dive", "ref_rake", "ref_embrace"]


func _choose() -> void:
	if part == NO_TIME:
		_next = ["ref_rake", "ref_rake_left", "ref_whirl"][_blows % 3]
	else:
		_next = ROW[_turns % ROW.size()]
		_turns += 1


## She comes, strikes, stands a moment, and is off between the pillars; `herself`: she stays.
func _near(delta: float) -> void:
	var h: Node3D = main.hero
	if h.dead():
		if way != "over" and her.state == her.STAND:
			_does("over")
		return
	var free: bool = her.state == her.STAND
	match way:
		"come":
			if _next == "":
				_choose()
			if not free or h.held_by != null:
				return
			var b: Dictionary = Hunter.BLOWS[_next]
			var d := _far(h.global_position)
			if b.has("near") and (d < b.near or _w > 2.5):
				_next = "ref_rake"
				b = Hunter.BLOWS[_next]
			var to: Vector3 = h.global_position - her.global_position
			var off := absf(wrapf(atan2(to.x, to.z) - her.model.rotation.y, -PI, PI))
			if d > b.from or off > 0.6 or not main.pack.way.clear(her.global_position, h.global_position) and d > 1.4:
				return
			if (not main.pack.seen(her) or part == NO_TIME and _next == "ref_whirl") and _warned < 0.0: # (never out of nowhere)
				_warned = 0.0
				main.pack.warned.emit(her)
				her.unbroken = part == NO_TIME and _next == "ref_whirl" and not h.rage.on() # (no cut stops this one: he goes out of its way, or over it)
			if _warned >= 0.0:
				_warned += delta
				if _warned < 0.55:
					return
			if h.reeling() or _w < 0.25:
				return
			her.collision_mask = 3
			if part == NO_TIME and _next == "ref_whirl":
				b = b.duplicate()
				b.high = 0.5
				b.damage = b.damage if h.health > WELL and falls == 0 else WHIRL
			her.strike(_next, b)
			_next = ""
			_broken = false
			_blows += 1
			_does("strike")
		"strike":
			if free and _w > 0.1:
				her.unbroken = false
				if part == NO_TIME and _blows % 3 == 0:
					_opens("third hit" if her._landed_it else "third")
				elif part == NO_TIME:
					if _broken:
						_whirls()
					_does("come")
				else:
					_does("linger", LINGERS)
		"linger":
			if _w > _for and free:
				if _herself > 0.0:
					_does("come")
				else:
					_slips_off()
		"off":
			if free and (_far(_to) < 0.5 or _w > 2.4):
				if _path.is_empty():
					_does("come")
				else:
					_to = _path.pop_front()
					_does("off")
		"open":
			if part == NO_TIME and her.health <= her.holds_at + 0.01 and her.holds_at > _least() and _tears < 0.0:
				_tears = 0.2
			if _w > _for and free:
				her.holds_at = _keeps()
				_does("come")
		"over":
			pass


## In behind a pillar on the side where she is, and out again at another.
func _slips_off() -> void:
	var p := Cellar.within(her.global_position)
	var side := 1.0 if p.x > 0.0 else -1.0
	var h := Cellar.within(main.hero.global_position)
	if absf(h.x) > 3.0 and signf(h.x) == side: # (he stands there: to the other)
		side = -side
	var l := BAYS.map(func(b): return b * Vector3(side, 1, 1))
	l.sort_custom(func(a, b): return a.distance_to(p) + 2.0 * maxf(2.0 - a.distance_to(h), 0.0) < b.distance_to(p) + 2.0 * maxf(2.0 - b.distance_to(h), 0.0))
	_to = Cellar.out(l[0])
	_path = [Cellar.out(l[1])]
	_next = ""
	_does("off")


# ---------------------------------------------------------------- the dark
func _hunts(delta: float) -> void:
	var h: Node3D = main.hero
	if h.dead():
		if way != "over" and her.state == her.STAND:
			her.slides = false
			her.pose_at = -1.0
			her.stance = ""
			_does("over")
		return
	if h.rage.on(): # (he burns: the candles flare, and she cannot hide)
		if way in ["gone", "eyes", "rush", "past", "leave"]:
			_out_of_it()
		_near(delta)
		if way == "off":
			_does("come")
		_herself = maxf(_herself, 0.4)
		return
	if _herself > 0.0:
		_herself -= delta
		_near(delta)
		if _herself <= 0.0:
			_herself = 0.02
			if her.state == her.STAND and way != "strike":
				_herself = 0.0
				missed = 0
				_only_one()
				_leaves()
		return
	if way in ["gone", "eyes", "rush", "past"]:
		her.mind.slips = 1.0 # (who comes at him so does not step aside from a blow: pack.gd)
	match way:
		"gone":
			if not _stepped and _w > _for * 0.45: # (a foot in the water, from where she is)
				_stepped = true
				main.sound.play("step", her.global_position, 12.0, 0.8)
				rooms.ripple(her.global_position.lerp(h.global_position, 0.3))
			if _w > _for and h.held_by == null and not h.reeling():
				_opens_eyes()
		"eyes":
			_eyes_open(delta)
			_faces_her(delta)
		"rush":
			_faces_her(delta)
			if her.state == her.STAND:
				_there()
			else: # (something else stopped her: that is no answer of his)
				her.slides = false
				her.stance = ""
				her.pose_at = -1.0
				_leaves()
		"past":
			_rim = move_toward(_rim, 0.0, delta * COMES_LIT / 0.36)
			if _w > 0.42 and her.state == her.STAND:
				_vanishes()
		"open":
			_faces_her(delta)
			if her.health <= her.holds_at + 0.01 and her.holds_at > _least() and _tears < 0.0:
				_tears = 0.2
			if _w > _for and her.state == her.STAND:
				_leaves()
		"leave":
			_rim = move_toward(_rim, 0.0, delta * 2.2)
			if (_w > 0.5 and _rim <= 0.0 or _w > 1.2) and her.state == her.STAND:
				_vanishes()


## Out of the dark, for as long as it lasts: he rages, or he had no answer `TIRES` times.
func _out_of_it() -> void:
	her.holds_at = _least()
	var hidden: bool = her.apart
	her.apart = false
	her.slides = false
	her.pose_at = -1.0
	her._shut(0.0)
	_rim = 1.0
	rooms.eyes = Vector4.ZERO
	if hidden and main.pack.way.solid(her.global_position): # (never while he can see it)
		var p := Cellar.within(her.global_position)
		her.global_position = Cellar.out(Vector3(clampf(p.x, -5.1, 5.1), 0, p.z))
	_next = "ref_rake"
	_does("come")


## Into one of the bays, and her edge goes out on the way.
func _leaves() -> void:
	_flares = -1
	_only_one()
	var p := Cellar.within(her.global_position)
	var best := Vector3.ZERO
	var least := INF
	for b in BAYS:
		for s in [1.0, -1.0]:
			var q: Vector3 = b * Vector3(s, 1, 1)
			var far := q.distance_to(p) + 3.0 * maxf(2.6 - q.distance_to(Cellar.within(main.hero.global_position)), 0.0)
			if far < least:
				least = far
				best = q
	_to = Cellar.out(best)
	_does("leave")


## Nothing of her is to be seen any more: she may be anywhere.
func _vanishes() -> void:
	her.holds_at = _least()
	_flares = -1
	her.stance = ""
	her.slides = false
	her.pose_at = -1.0
	her._shut(1.0)
	her.apart = true
	_rim = 0.0
	rooms.eyes = Vector4.ZERO
	if missed >= TIRES:
		_herself = HERSELF
		for i in [nearest_two()[0], nearest_two()[1]]:
			rooms.light(i, true)
		_out_of_it()
		return
	_somewhere()
	_stepped = false
	_shied = 0
	_does("gone", randf_range(GONE[0], GONE[1]))


func nearest_two() -> Array:
	var l := range(4)
	var p: Vector3 = main.hero.global_position
	l.sort_custom(func(a, b): return rooms._off(p, a) < rooms._off(p, b))
	return l.slice(0, 2)


## One of the six places, from which the way to him is free: never the same twice, if there is another.
func _somewhere() -> void:
	var l := _free_places()
	if l.size() > 1:
		l.erase(_was_at)
	var near := l.filter(func(i): return Cellar.out(Cellar.Plan.PLACES[i]).distance_to(main.hero.global_position) < NEAR_ENOUGH)
	if not near.is_empty():
		l = near
	_at = l.pick_random() if not l.is_empty() else -1
	if _at < 0:
		return
	_was_at = _at
	her.global_position = Cellar.out(Cellar.Plan.PLACES[_at])
	var to: Vector3 = main.hero.global_position - her.global_position
	her.model.rotation.y = atan2(to.x, to.z)


func _free_places() -> Array:
	var h: Vector3 = main.hero.global_position
	var far := func(least: float) -> Array: return range(Cellar.Plan.PLACES.size()).filter(func(i):
		var p := Cellar.out(Cellar.Plan.PLACES[i])
		return p.distance_to(h) > least and _free_way(p, h))
	var l: Array = far.call(3.2)
	return l if not l.is_empty() else far.call(2.2) # (there are corners with only a near one)


## Nothing stands between the two, as broad as she is.
func _free_way(a: Vector3, b: Vector3) -> bool:
	var d := ((b - a) * Vector3(1, 0, 1)).normalized()
	var side := d.cross(Vector3.UP) * 0.34
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for s in [-1.0, 0.0, 1.0]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a + side * s + Vector3.UP * 0.9, b + side * s + Vector3.UP * 0.9, 3)).is_empty():
			return false
	return true


func _opens_eyes() -> void:
	if _at < 0 or not _free_way(her.global_position, main.hero.global_position): # (he has walked on: from somewhere else)
		_somewhere()
		if _at < 0 or not _free_way(her.global_position, main.hero.global_position):
			_does("gone", 0.3)
			_stepped = true
			return
	rushes += 1 if _shied == 0 else 0
	her.apart = false
	her.global_position = Cellar.out(Cellar.Plan.PLACES[_at])
	seen_for = 0.0
	hissed = -1.0
	_met = false
	_does("eyes", EYES[0 if rushes <= 2 else 1] + (LONGER if falls >= 2 else 0.0))
	if not _in_picture():
		_hisses()
	main.cam.heed(her, true)
	if _low_told != "" and _once("low"):
		main._say(_low_told, 2.4)


func _hisses() -> void:
	hissed = 0.0
	main.pack.warned.emit(her)


func head() -> Vector3:
	return her.model.global_transform * (her.anim.bone_at("Head").origin as Vector3) + Vector3.UP * 0.06


## Her eyes are in his picture, and nothing stands before them.
func _in_picture() -> bool:
	var cam: Camera3D = main.cam
	var e := head()
	if not main.pack.seen(her) or cam.is_position_behind(e):
		return false
	var at := cam.unproject_position(e)
	var size := cam.get_viewport().get_visible_rect().size
	if at.x < size.x * 0.02 or at.x > size.x * 0.98 or at.y < 0.0 or at.y > size.y:
		return false
	if _behind_him(cam.global_position, e):
		return false
	return main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(main.hero.global_position + Vector3.UP * 1.5, e, 3)).is_empty()


## He himself stands before them, as broad as his shoulders.
func _behind_him(eye: Vector3, e: Vector3) -> bool:
	var h: Vector3 = main.hero.global_position
	var k := Geometry3D.get_closest_points_between_segments(eye, e, h, h + Vector3.UP * 1.85)
	return k[0].distance_to(k[1]) < 0.30


func _eyes_open(delta: float) -> void:
	var h: Node3D = main.hero
	var e := head()
	rooms.eyes = Vector4(e.x, e.y, e.z, smoothstep(0.0, 0.14, _w))
	main.cam.heed(her, true)
	if _in_picture():
		seen_for += delta
	if hissed >= 0.0:
		hissed += delta
	if her.state != her.STAND:
		return
	if h.held_by != null or h.reeling() and _w < 1.5:
		return
	if not _free_way(her.global_position, h.global_position): # (a pillar has come between: the eyes shut, and open elsewhere)
		if _w > 0.4:
			rushes -= 1 if _shied == 0 else 0
			_vanishes()
		return
	if _w < _for:
		return
	if seen_for < IN_SIGHT and _w < _for + 0.8: # (the picture is still coming round to her)
		return
	if seen_for < IN_SIGHT and hissed < HEARD: # (neither seen nor heard: not yet)
		if hissed < 0.0:
			_hisses()
		return
	_comes()


func _comes() -> void:
	var h: Node3D = main.hero
	_aim = h.global_position
	came.append([seen_for, hissed])
	var far := _far(_aim)
	_swift = maxf(RUSH, far / FASTEST)
	_met = false
	_met_by = ""
	her.stance = "ref_rush_vesper"
	her.slides = true
	her.pose_at = 0.0
	her.anim.ease_from_here(0.08)
	main.sound.play("swing", her.global_position + Vector3.UP, 6.0, 0.55)
	main.sound.play("cloth", her.global_position + Vector3.UP, 8.0, 0.8)
	_does("rush")


## The picture goes on round to her till she stands in the middle of it, clear of the thumbs, unless the thumb is at it.
func _faces_her(delta: float) -> void:
	var cam: Camera3D = main.cam
	if cam.since_look < cam.THUMB or main.hero.aiming:
		return
	var d: Vector3 = her.global_position - main.hero.global_position
	var off := wrapf(atan2(-d.x, -d.z) + BESIDE - cam.yaw, -PI, PI)
	if absf(off) < 1.1: # (from farther off heed() has it)
		cam.yaw = wrapf(cam.yaw + off * (1.0 - exp(-4.0 * delta)), -PI, PI)


## Every frame of it: where she is by now. Till LOCKS before she is there she comes round after him.
func _rushes(delta: float) -> void:
	var h: Node3D = main.hero
	if _swift - _w > LOCKS:
		_aim = _aim.lerp(h.global_position, 1.0 - exp(-14.0 * delta))
	var here: Vector3 = her.global_position
	var d := (_aim - here) * Vector3(1, 0, 1)
	var left := maxf(_swift - _w, delta)
	if d.length() > 0.3:
		_along = d.normalized()
	her.model.rotation.y = lerp_angle(her.model.rotation.y, atan2(_along.x, _along.z), 1.0 - exp(-20.0 * delta))
	var e := head()
	rooms.eyes = Vector4(e.x, e.y, e.z, 1.0 - smoothstep(0.1, 0.3, _w)) # (nearer by she has her own)
	her._shut(1.0 - smoothstep(0.1, 0.3, _w))
	her.pose_at = clampf(_w / _swift, 0.0, 1.0) * 0.55
	_rim = move_toward(_rim, COMES_LIT, delta * 6.0)
	var step := minf(maxf(d.length() - 0.85, 0.0) / left, FASTEST * 1.3) * delta
	if step > 0.0:
		_goes(_along * step)


## She is there: his blow, his dash, or neither.
func _there() -> void:
	var h: Node3D = main.hero
	var d := _far(h.global_position)
	rooms.eyes = Vector4.ZERO
	if _w < _swift - 0.03 and d > 1.05:
		return
	if _met and h.state == h.SWING and _w < _swift + 0.20: # (his blade is on its way: she runs into it)
		var m: Dictionary = h.Swings.ALL[h.swing]
		if h.swing_t < m.hit[0] + 0.02:
			return
	if _met:
		_thrown("cut", true)
		return
	var dashes: bool = h.state == h.SWING and h.Swings.ALL[h.swing].has("dash") and h._since_dash < 0.6
	if dashes or d > 1.35:
		_misses()
		return
	her.lashed.emit(her, "claw")
	var found: bool = h.struck_by(COSTS * main.pack.mild, her.global_position, "claw")
	log.append([seen_for, hissed, "found" if found else "by"])
	missed += 1
	if missed % 2 == 0: # (whoever is found twice on end is told, at her next eyes)
		_low_told = AFTER_FALL
		_said.erase("low")
	# (by him, not through him)
	var side := _along.cross(Vector3.UP)
	her.collision_mask = 3
	her._go(side * (0.55 if (h.global_position - her.global_position).dot(side) < 0.0 else -0.55))
	_does("past")


## He strikes while there is nothing there but her eyes: they shut, a hiss, and they open somewhere else.
func _shies() -> void:
	_shied += 1
	her._shut(1.0)
	her.apart = true
	_rim = 0.0
	rooms.eyes = Vector4.ZERO
	main.sound.play("hiss", head(), 3.0, 1.25)
	_somewhere()
	_stepped = true
	_does("gone", ELSEWHERE)


## Whoever begins a blow as she comes has her on it.
func _begins(m: Dictionary) -> void:
	if part == HUNTS and way == "eyes" and _shied < (0 if falls >= 2 else SHIES if falls == 0 and rushes <= 3 else 1) and her.state == her.STAND and not m.has("dash") and not m.has("fire"):
		_shies()
		return
	if part == HUNTS and way in ["eyes", "rush"] and m.has("fire") and _in_picture(): # (he shoots at what he sees, however far round it is)
		main.hero.target = her
		return
	if part != HUNTS or way != "rush" or m.has("dash") or m.has("fire") or _met:
		return
	if _swift - _w > ANSWER + (_swift - RUSH) * SOONER:
		return
	_met = true
	main.hero.target = her


func _struck(who, point: Vector3, _along_: Vector3, m: Dictionary) -> void:
	if not on() or who != her:
		return
	_sparks(point)
	if part == HUNTS and way == "rush":
		_thrown("cut", false)
	elif part == HUNTS and way == "eyes": # (he found her in her corner)
		_thrown("cut", false)
	elif main.hero.rage.on() and her.state == her.ATTACK:
		her.state = her.STAND
		her._t = 0.0
		her.anim.ease_from_here(0.16)
	if part == NO_TIME and way == "strike" and her.state != her.ATTACK:
		_broken = true
	if part == NO_TIME and way != "open" and her.state in [her.KNOCKED, her.STAGGER, her.KNEEL]:
		_broken = true
		_tears = 0.45 if _tears < 0.0 else _tears
	if her.unbroken:
		return
	if m.has("down") or m.has("ends") or m.has("grab"): # (pinned once, and she has torn herself loose: nobody keeps her on the ground)
		_tears = 0.30
	if m.has("shove"):
		rooms.ripple(her.global_position)


## Off the ground and out of his reach in one leap; and then between the pillars, or into the dark.
func _torn(delta: float) -> void:
	if _tears < 0.0:
		return
	_tears -= delta
	if _tears >= 0.0 or main.hero.dead():
		return
	her.held = 0.0
	if part == PLAYS:
		_springs()
		_slips_off()
	elif part == HUNTS and _herself <= 0.0 and not main.hero.rage.on():
		_springs()
		_leaves()
	elif part == NO_TIME or part == HUNTS:
		her.holds_at = _keeps()
		_springs()
		if part == NO_TIME and way != "open":
			_whirls()
		_does("come")


func _shot(_a: Vector3, b: Vector3, who, _zone: String, n: Vector3) -> void:
	if not on() or rooms == null:
		return
	if who != null or n != Vector3.ZERO:
		_sparks(b)
	if who == her and part == HUNTS and way in ["eyes", "rush"]:
		_drops()


## Stopped by his blade or his boot: on her back in the light. `by_us`: it has still to be done to her.
func _thrown(what: String, by_us: bool) -> void:
	var h: Node3D = main.hero
	if by_us:
		var m: Dictionary = h.Swings.ALL.get(h.swing, h.Swings.ALL.ref_cut_down)
		var at: Vector3 = her.global_position + Vector3.UP * 1.2
		her.collision_mask = 3
		h.hits[her] = true
		her.hurt(CUT * h.rage.hard(), false, at, h.model.global_basis.x.normalized(), h.global_position, 0.0, "body", "blade")
		h.freeze = 0.09
		her.freeze = 0.09
		way = "" # (struck() asks what she was at)
		h.struck.emit(her, at, h.model.global_basis.x.normalized(), m)
	_stopped(what)
	var away := (her.global_position - h.global_position) * Vector3(1, 0, 1)
	her._knock(away.normalized() if away.length() > 0.05 else -_along, 3.4)


## Hit out of the dark: she is out in the open with the next step, on her feet, and it burns.
func _drops() -> void:
	_stopped("gun")
	var h: Node3D = main.hero
	var to: Vector3 = (h.global_position - her.global_position) * Vector3(1, 0, 1)
	her._act("ref_leg_left", her.STAGGER, atan2(to.x, to.z), 1.0)
	her._speed = to.normalized() * sqrt(2.0 * her.SLIDE * clampf(to.length() - 1.7, 0.0, 4.6)) # (just so far that she ends before him)
	her.collision_mask = 3


## He is out of her way: she is past him, and her own haste has her.
func _misses() -> void:
	_stopped("run")
	her._act("ref_leg_right", her.STAGGER, atan2(_along.x, _along.z), 1.0)
	her._speed = _along * 6.5
	her.collision_mask = 3
	main.sound.play("cloth", her.global_position + Vector3.UP, 6.0)


func _stopped(what: String) -> void:
	her.holds_at = maxf(_least(), her.health - HAS * AT_ONCE)
	answers[what] += 1
	missed = 0
	log.append([seen_for, hissed, what])
	her.slides = false
	her.pose_at = -1.0
	her.stance = ""
	her._shut(0.0)
	rooms.eyes = Vector4.ZERO
	_rim = 1.0
	_opens(what)
	_flares = rooms.nearest(main.hero.global_position)
	rooms.light(_flares, true)


func _opens(what: String) -> void:
	_does("open", OPEN[what])
	if what.begins_with("third"):
		_openings += 1
		her.holds_at = maxf(_keeps(), her.health - HAS * HALF)
		her._act("ref_leg_left", her.STAGGER, her.model.rotation.y, 1.0)


# ---------------------------------------------------------------- the parts
## `placed`: he was struck down, and begins this one again.
func _begins_part(n: int, placed: bool) -> void:
	part = n
	_t = 0.0
	missed = 0
	_blows = 0
	_tears = -1.0
	_herself = 0.0
	_next = ""
	_rim = 1.0
	_flares = -1
	rooms.eyes = Vector4.ZERO
	var h: Node3D = main.hero
	h.peace = false
	led = null
	hud.ask("")
	main.story.running = true
	rooms.close_ring(true)
	main._press_on(1, main.PRESS[1])
	main.pack.wise = 0.0
	main.pack.firm = 1.0
	main.pack.mild = EASIER if falls >= 2 else 1.0
	main.pack.in_dark = n == HUNTS
	_box.visible = not _rested and n != HUNTS # (white in the dark, it would take the eye off hers)
	if placed:
		h.place(Cellar.out(FROM), 0.0)
		h.bandages = h.BANDAGES
		main.cam.snap_behind(0.0)
		_stands(HER_PLACE, PI)
		main.hero_hud.reset()
		main._say("", 0.0)
	h.calm = 0.0
	h.anim.sheath.draw()
	if n != HUNTS and _low_told != "" and main.toast.text == _low_told: # (that was for the dark)
		main._say("", 0.0)
	_low_told = _low_told if n == HUNTS else ""
	_openings = 0
	her.holds_at = _keeps()
	her.unbroken = false
	her.told = _her
	her.apart = false
	if n != NO_TIME:
		rooms.pale = 0.0
	match n:
		PLAYS:
			rooms.light_all(true, placed)
			_want = {"dread": 0.0, "fight": 1.0}
			_does("come")
		HUNTS:
			_want = {"dread": 0.0, "fight": 0.0}
			_only_one(placed)
			_said.erase("low")
			_vanishes()
		NO_TIME:
			_want = {"dread": 0.0, "fight": 0.0}
			rooms.light_all(true, placed)
			rooms.pale = maxf(rooms.pale, 1.0 if placed else 0.0)
			_does("come")
	_turns = 0


## Only the candles on the stone block burn, and what flares up for a moment.
func _only_one(at_once := false) -> void:
	for i in 5:
		rooms.light(i, i == 4 or i == _flares, at_once)


## She has had enough of playing: a hand goes up, and group after group goes out.
func _puts_out() -> void:
	part = PUTS_OUT
	_box.visible = false
	_t = 0.0
	had = HAS * ENDS[PLAYS]
	her.apart = true
	main.pack.in_dark = true
	_want = {"dread": 0.0, "fight": 0.0}
	main._say("", 0.0)
	_ring_off()
	_does("hush")
	if her.state in [her.ATTACK, her.BITE]:
		if main.hero.held_by == her:
			main.hero.let_off()
		her.state = her.STAND
		her._t = 0.0
		her.anim.ease_from_here(0.2)


func _going_out(_delta: float) -> void:
	if her.state == her.STAND and _once_now("clear"):
		if _far(main.hero.global_position) < 3.0:
			_springs()
	elif her.state == her.KNOCKED and _t > 0.3 and _once_now("clear"):
		her.held = 0.0
		_springs()
	if her.state == her.STAND:
		her.take_stance("ref_hush_vesper")
		main.cam.heed(her, true)
		_faces_her(_delta)
	var l := [0, 1, 2, 3] # (the farthest from her first)
	l.sort_custom(func(a, b): return rooms._off(her.global_position, a) > rooms._off(her.global_position, b))
	for i in 4:
		if _t > 0.55 + 0.27 * i and _once_now("out%d" % i):
			rooms.light(l[i], false)
			main.sound.play("lamp", Cellar.out(Cellar.Plan.CANDLES[l[i]]), -4.0, 1.5)
	if _t > 0.9 and _once_now("look"):
		_speaks("Look at me.", 1.6)
	if _t > OUT - 0.35:
		_rim = move_toward(_rim, 0.0, _delta * 4.0)
	if _t > OUT and her.state == her.STAND:
		_begins_part(HUNTS, false)


## As _once, but afresh each time this part comes.
func _once_now(n: String) -> bool:
	return _once("%s %d %d" % [n, part, tries])


func _speaks(s: String, secs: float) -> void:
	told[s] = told.get(s, 0) + 1
	hud.say(s, secs)


func _no_more_time() -> void:
	had = HAS * ENDS[HUNTS]
	_speaks("Not yet.", 1.6)
	main.sound.play("noise", Cellar.out(Cellar.Plan.GATE), -6.0, 0.6)
	her.apart = false
	her.slides = false
	her.pose_at = -1.0
	her.stance = ""
	her._shut(0.0)
	rooms.eyes = Vector4.ZERO
	_begins_part(NO_TIME, false)


## She can no more. Where the two of them were at that moment is gone with the cut: the picture has them before the gate.
func _beaten() -> void:
	part = LAST
	_t = 0.0
	var h: Node3D = main.hero
	if h.held_by == her:
		h.let_off()
	her.unbroken = false
	her.hardened = 1.0
	rooms.flare = 0.0
	rooms.win = 0.0
	rooms.pale = 1.0
	main.pack.in_dark = false
	main.story.running = false
	_want = {"dread": 0.0, "fight": 0.0}
	main.sound.play("stop", null, -3.0)
	had = 1.0
	_stands(FALLS_AT, atan2(STANDS_AT.x - FALLS_AT.x, STANDS_AT.z - FALLS_AT.z))
	her.apart = true
	her.slides = true
	her.stance = "ref_yield_vesper"
	her.pose_at = 0.0
	main.pack.on = false
	rooms.close_ring(false) # (he stands nearer to the gate than the fight ever went)
	_does("beaten")
	_scene(STANDS_AT, atan2(FALLS_AT.x - STANDS_AT.x, FALLS_AT.z - STANDS_AT.z))
	h.anim.sheath.draw()
	_shot_of(LAST_SHOTS)


func _the_end(delta: float) -> void:
	var h: Node3D = main.hero
	led = Vector2.ZERO
	_shot_of(LAST_SHOTS)
	h.anim.watch = head() if _t < 9.0 else Cellar.out(Vector3(1.6, 1.5, 20.0))
	if _t > 0.40 and _once("knee"):
		main.sound.play("cloth", her.global_position, 6.0, 0.8)
		rooms.ripple(her.global_position)
	her.say = _talks(2.9, 1.0) * 0.8 if _t < TURNS else 0.0
	if _t > 2.8 and _once("late"):
		_speaks("You're late.", 1.9)
	if _t > BOLT and _once("bolt"):
		main.sound.play("switch", Cellar.out(Cellar.Plan.GATE + Vector3.UP), 4.0, 0.75)
	if _t > SWINGS[0] and _once("gate"):
		main.sound.play("doors", Cellar.out(Cellar.Plan.GATE + Vector3.UP), 4.0, 0.7)
	var opens := smoothstep(SWINGS[0], SWINGS[1], _t)
	rooms.open_gate(0.25 * smoothstep(BOLT, BOLT + 0.25, _t) + 0.75 * opens)
	rooms.lean = smoothstep(SWINGS[0] + 0.3, SWINGS[1], _t) * (0.85 + 0.15 * sin(_t * 2.0))
	rooms.dims(1.0 - 0.72 * opens)
	if _t > 5.6 and _once("awake"):
		_speaks("She's awake.", 1.8)
	if _t < BURNS:
		her.pose_at = minf(_t, 2.4)
		if _t > TURNS:
			if her.stance != "ref_taken_vesper":
				her.take_stance("ref_taken_vesper")
			her.pose_at = _t - TURNS
	elif _once("burns"):
		her.pose_at = -1.0
		her.drawn_to = Cellar.out(Vector3(1.5, 1.5, 19.0))
		her._act("ref_taken_vesper", her.DYING, her.model.rotation.y, 0.0)
		her.anim._fade = 0.0
		her._t = BURNS - TURNS
		her._burn_wait = 0.0
		her._burn("burn_from", head() + Vector3(-0.35, -0.05, 0.55))
		main.sound.play("swell", null, 4.0, 0.7)
	if _t > 8.9: # (he lets the point sink, and turns to the gate)
		var to: Vector3 = Cellar.out(Cellar.Plan.GATE) - h.global_position
		h.heading = lerp_angle(h.heading, atan2(to.x, to.z), 1.0 - exp(-3.0 * delta))
	rooms.amber = smoothstep(AMBER[0], AMBER[0] + 0.12, _t) * (1.0 - smoothstep(AMBER[1] - 0.12, AMBER[1], _t))
	if _t > AMBER[0] and _once("beats"):
		main.sound.play("heart", null, 5.0)
	if _t > LAST_FOR:
		_through()


func _through() -> void:
	part = DONE
	led = null
	_silence()
	hud.say("", 0.0)
	main._say("", 0.0)
	rooms.amber = 0.0
	rooms.close_ring(false)
	her.leave()
	_folk([])
	entered.emit()
	if next.is_valid(): # (the gate stands open, the light is on, he stands where he stands)
		_film_off()
		_let_go()
		main.cam.snap_behind(0.0)
		next.call()
	else: # (the card stands before the last picture)
		main.story._end("SHE'S AWAKE")


## Struck down: the part he was in, with her as she was at that moment. No walk, no scene.
func again() -> void:
	tries += 1
	falls += 1
	var n := part if part in [PLAYS, HUNTS, NO_TIME] else HUNTS if part == PUTS_OUT else PLAYS
	fell[n] = fell.get(n, 0) + 1
	had = clampf(her.health, HAS * ENDS.get(n, 0.0) + 1.0, HAS)
	_low_told = AFTER_FALL if n == HUNTS else ""
	hud.say("", 0.0)
	_begins_part(n, true)


# ---------------------------------------------------------------- what others ask of it
func low_lines() -> bool:
	return part >= PLAYS and part <= NO_TIME


func dark() -> bool:
	return part == DARK


func back() -> float:
	return 0.35 if part >= PLAYS and part <= NO_TIME and not main.hero.aiming else 0.0


## How loud the pulse is (main.gd): only when she has no more time.
func beat() -> float:
	return 1.0 if part == NO_TIME and not main.hero.dead() else 0.0


func _sparks(p: Vector3) -> void:
	if on() and rooms != null and part == HUNTS:
		rooms.sparks(p)


# ---------------------------------------------------------------- every frame (story.gd)
func tick(delta: float) -> void:
	_t += delta
	_w += delta
	var h: Node3D = main.hero
	var p := Cellar.within(h.global_position)
	hud.margins = Settings.safe_margins()
	hud.phone = Settings.phone_mode
	hud.tick(delta)
	if _dark >= 0: # (the black stands in the picture before the rooms are made)
		_dark += 1
		if _dark > 2:
			_open_up()
		return
	if part not in [DARK, OFF]:
		hud.black = move_toward(hud.black, 0.0, delta / 0.5)
	_music(delta)
	rooms.flare = move_toward(rooms.flare, 1.0 if h.rage.on() and part in [PLAYS, HUNTS, NO_TIME] else 0.0, delta * 3.0)
	main.pack.firm = 0.0 if h.rage.on() else 1.0
	if part in [PLAYS, HUNTS, NO_TIME]:
		_lies = _lies + delta if her.state == her.KNOCKED else 0.0
		if _lies > LIES and _tears < 0.0: # (a boot on her that never comes down keeps her there no longer than that)
			_tears = 0.05
			_lies = 0.0
		_torn(delta)
		her.hardened = HARDENED if part == NO_TIME and way != "open" else 1.0
		_cages(her)
	_lights_her(delta)
	match part:
		DARK:
			_peep()
			if _t > BLACK:
				part = LIFT
				_t = 0.0
				main._layout()
				_say_in = 1.8
				main.sound.play("bell", null, 0.0)
		LIFT, WALK: _walks(p, delta)
		MEET: _meeting(delta)
		PLAYS:
			main.story._hints([her], delta)
			_near(delta)
			if her.health <= her.holds_at + 0.01 and not h.dead():
				_puts_out()
		PUTS_OUT: _going_out(delta)
		HUNTS:
			_hunts(delta)
			if part == HUNTS and her.health <= _least() + 0.01 and not h.dead():
				if her.state != her.STAND and her.state != her.CLIMB:
					_springs()
				_no_more_time()
		NO_TIME:
			rooms.pale = move_toward(rooms.pale, 1.0, delta / 1.6)
			if h.rage.on():
				her.unbroken = false
			_near(delta)
			if her.health <= _least() + 0.01 and not h.dead():
				_beaten()
		LAST: _the_end(delta)
		DONE: pass


## In the dark: the round pool of light where she lies open to him, for as long as she does; her coat, as she comes; and the
## lamp in the lift behind him goes down, or it would be brighter than her eyes.
func _lights_her(delta: float) -> void:
	var open: bool = part == HUNTS and way == "open"
	var to := clampf((_for - _w) / POOL_OUT, 0.0, 1.0) if open else 0.0
	rooms.win_at = her.global_position if open else rooms.win_at
	rooms.win = move_toward(rooms.win, to, delta / (0.06 if to > rooms.win else POOL_OUT))
	rooms.cage = move_toward(rooms.cage, 0.35 if part == HUNTS else 0.8, delta)
	var comes := smoothstep(SHOWN[0], SHOWN[1], _w / _swift) if part == HUNTS and way == "rush" else 0.0
	_cloak = comes if comes > _cloak else move_toward(_cloak, comes, delta / (0.3 if way == "past" else 0.08))
	her.tails.fly = _cloak if way != "open" else 0.0
	for m: ShaderMaterial in [her.mat, her.burn_mat]:
		m.set_shader_parameter("cloak", _cloak)
		m.set_shader_parameter("sear", rooms.win)
	main.effects.dim = lerpf(1.0, 0.33, rooms.night_of(0))


## Every picture of the cellar once behind the black, before anybody sees it: nothing has to be made ready later.
func _peep() -> void:
	if _seen >= 4:
		return
	_seen += 1
	_t = 0.0
	if _seen < 4:
		var part_of_it := _seen
		rooms.light_all(part_of_it != 2, true)
		rooms.pale = 1.0
		rooms.open_gate(1.0)
		var e := Cellar.out(Vector3(1.0, 1.5, 9.0))
		rooms.eyes = Vector4(e.x, e.y, e.z, 1.0)
		if part_of_it == 1:
			_stands(HER_PLACE, PI)
			her.apart = true
			main.pack.on = false
		her._wear(her.burn_mat if part_of_it == 2 else her.mat)
		_eye.current = true
		_eye.fov = 70.0
		_eye.global_position = Cellar.out(Vector3(0.0, 1.7, 3.0))
		_eye.look_at(Cellar.out(Vector3(0.5, 1.2, 11.0)))
		main.effects.warm(Cellar.out(Vector3(0, 1.0, 8.0)))
	else:
		her.leave()
		_folk([])
		rooms.dark_again()
		main.cam.current = true


## Nobody is ever inside a pillar or a wall, whatever threw her there.
func _cages(v: Node3D) -> void:
	if v.state == v.CLIMB: # (in a leap: where it ends has been looked at)
		return
	var p := _clear_of_all(v.global_position, 0.24) # (as thick as she is)
	if p != v.global_position:
		v.global_position = p


## One leap out of his reach, to where there is room for her.
func _springs() -> void:
	her.spring_off()
	her._drawn[1] = _clear_of_all(her._drawn[1])


func _clear_of_all(p: Vector3, wall := 0.5) -> Vector3:
	var q := Cellar.within(p)
	var was := q
	q.x = clampf(q.x, wall - 7.0, 7.0 - wall)
	q.z = clampf(q.z, wall, 13.0 - wall)
	for c: Vector3 in Cellar.Plan.PILLARS:
		var d := Vector2(q.x - c.x, q.z - c.z)
		var r := 0.62 + 0.24
		if absf(d.x) < r and absf(d.y) < r:
			if absf(d.x) > absf(d.y):
				q.x = c.x + r * (signf(d.x) if d.x != 0.0 else 1.0)
			else:
				q.z = c.z + r * (signf(d.y) if d.y != 0.0 else 1.0)
	return Cellar.out(q) if q != was else p


## Out of the lift and down the vault: a light far off, and one more after another as he goes by.
func _walks(p: Vector3, delta: float) -> void:
	if _t > OPENS_AT and _once("lift"):
		main.sound.play("doors", Cellar.out(Cellar.Plan.LIFT_GATE + Vector3.UP), -6.0, 1.2)
	if part == LIFT:
		rooms.open_lift(clampf((_t - OPENS_AT) / 0.8, 0.0, 1.0))
		if _t > OPENS_AT + 0.8:
			part = WALK
	_errand("Find Tess.", delta)
	for c in CATCH:
		if p.z > c[1] and _once("catch%d" % c[0]):
			rooms.light(c[0], true)
			main.sound.play("lamp", Cellar.out(Cellar.Plan.CANDLES[c[0]]), -10.0, 2.0)
	if not _rested and Vector2(p.x - Cellar.Plan.BOX.x, p.z - 0.7).length() < 0.9:
		_rested = true
		_box.visible = false
		main.hero.bandages = main.hero.BANDAGES
		main.hero.health = minf(main.hero.health + 40.0, main.hero.HEALTH)
		main.sound.play("cloth", Cellar.out(Cellar.Plan.BOX), 4.0)
		_tell("Bandages. %s: put one on" % Controls.say("The cross, top left", "{heal}"), 3.0)
		_say_in = 4.0
	if p.z > MEETS:
		_meets()


# ---------------------------------------------------------------- the scenes
## He stands there, and does nothing but what the scene has him do.
func _scene(at: Vector3, yaw: float) -> void:
	main._say("", 0.0)
	_ring_off()
	pointer.on = false
	main.touch.use = ""
	var h: Node3D = main.hero
	h.attack_clear()
	main.touch.reset()
	_film_on()
	h.place(Cellar.out(at), yaw)
	h.stick = Vector2.ZERO
	h.ground_speed = 0.0
	h.velocity = Vector3.ZERO
	h.posed = _pose
	h.anim.ease_from_here(0.0)


func _pose(delta: float) -> void:
	var h: Node3D = main.hero
	h.model.transform = Transform3D(Basis(Vector3.UP, h.heading).scaled(h.model.scale), Vector3.ZERO)
	h.anim.ride(delta, self, 1.0)


func _let_go() -> void:
	var h: Node3D = main.hero
	h.anim.watch = null
	h.anim.say = 0.0
	if h.posed.is_valid() and h.posed.get_object() == self:
		h.posed = Callable()
		h.model.transform = Transform3D(Basis(Vector3.UP, h.heading).scaled(h.model.scale), Vector3.ZERO)
		h.anim.ease_from_here(0.30)


## His sword: up before him as he asks her, and its point at her throat at the end.
func lay(a: RefCounted, _k: float) -> void:
	a.mix(a.clips.ref_idle, fposmod(_t, a.clips.ref_idle.len))
	if not a.sheath.armed():
		return
	if part == MEET:
		_blade_to(a, smoothstep(DRAWS + 0.40, DRAWS + 0.90, _t), Vector3(-0.20, 1.20, 0.38), Vector3(0.20, 0.95, 0.20))
	elif part == LAST:
		var inv: Transform3D = main.hero.model.global_transform.affine_inverse()
		var throat: Vector3 = inv * (her.model.global_transform * (her.anim.bone_at("neck").origin as Vector3))
		var fist := Vector3(-0.16, 1.22, 0.46)
		var sinks := smoothstep(7.4, 8.6, _t)
		_blade_to(a, 1.0, fist.lerp(Vector3(-0.30, 0.90, 0.20), sinks), (throat + Vector3.DOWN * 0.03 - fist).normalized().slerp(Vector3(-0.10, -0.62, 0.60).normalized(), sinks))


func _blade_to(a: RefCounted, w: float, fist: Vector3, along: Vector3) -> void:
	if w <= 0.0:
		return
	var hand: Basis = a.bone_at("RightHand").basis.orthonormalized()
	var blade: Vector3 = (hand * a.sheath.grip.basis.orthonormalized().z).normalized()
	a.arm_to("Right", Transform3D(Basis(Quaternion(blade, along.normalized())) * hand, fist), w * 0.999, Vector3(-0.8, -0.6, -0.1))


func _shot_of(shots: Array) -> void:
	var i := 0
	while i < shots.size() - 1 and _t >= shots[i][0]:
		i += 1
	var s: Array = shots[i]
	var was: float = shots[i - 1][0] if i > 0 else 0.0
	var k: float = clampf((_t - was) / (s[0] - was), 0.0, 1.0)
	_eye.fov = s[3]
	_eye.global_position = Cellar.out(s[1] + s[4] * k)
	_eye.look_at(Cellar.out(s[2] + s[4] * k * 0.6))


## So near the candles her face is red on their side, and black on the other.
func _by_candle(yes: bool) -> void:
	if _skin == null:
		_skin = her.mat.get_shader_parameter("skin")
	her.mat.set_shader_parameter("skin", Color(0.94, 0.23, 0.19) if yes else _skin)


## Nothing of a scene stays on her.
func _acts_off() -> void:
	if _skin != null:
		_by_candle(false)
	her.say = -1.0
	her.looks_to = null
	her.drawn_to = null
	her._burn("smile", 0.0)
	her.mat.set_shader_parameter("smile", 0.0)


func _smiles(k: float) -> void:
	her.mat.set_shader_parameter("smile", k)


func cutting() -> bool:
	return part == MEET or part == LAST


func skip() -> void:
	if part == MEET:
		_t = MEET_FOR
		_meeting(0.0)
	elif part == LAST: # (all of it has happened)
		for n in ["knee", "late", "bolt", "gate", "awake", "burns", "beats"]:
			_once(n)
		_t = LAST_FOR + 0.01
		_the_end(0.0)


## By the candles before the gate sits Vesper, and has time.
func _meets() -> void:
	main.story.cold.away()
	part = MEET
	_t = 0.0
	rooms.light_all(true)
	_stands(HER_PLACE, atan2(HIS_PLACE.x - HER_PLACE.x, HIS_PLACE.z - HER_PLACE.z))
	her.stance = "ref_sit_vesper"
	her.slides = true
	_does("stand")
	_rim = 1.0
	her.apart = true
	main.pack.on = false
	_want = {"dread": 0.35, "fight": 0.0}
	rooms.close_ring(true)
	_scene(HIS_PLACE, atan2(HER_PLACE.x - HIS_PLACE.x, HER_PLACE.z - HIS_PLACE.z))
	_shot_of(MEET_SHOTS)


func _meeting(_delta: float) -> void:
	var a: RefCounted = main.hero.anim
	led = Vector2.ZERO
	_shot_of(MEET_SHOTS)
	a.watch = head()
	a.say = _talks(DRAWS + 0.45, 0.8)
	her.say = maxf(_talks(2.7, 1.0), maxf(_talks(3.95, 0.8), _talks(7.1, 0.7))) * 0.8
	her.looks_to = main.hero.global_position + Vector3.UP * 1.7
	_by_candle(_t > MEET_SHOTS[0][0])
	_smiles(0.35 * smoothstep(3.8, 4.4, _t) + 0.65 * smoothstep(6.55, 7.0, _t))
	if _t > 2.6 and _once("everyone"):
		_speaks("Everyone runs from us tonight. You come down.", 2.5)
	if _t > DRAWS and _once("draws"):
		a.sheath.draw()
		main.sound.play("draw", null, -3.0, 0.95)
	if _t > DRAWS + 0.4 and _once("where"):
		_speaks("Where is she?", 1.1)
	if _t > 7.0 and _once("which"):
		_speaks("Which one?", 1.8)
	if _t > RISES:
		if her.stance != "ref_getup_vesper":
			her.take_stance("ref_getup_vesper")
			main.sound.play("cloth", her.global_position + Vector3.UP, 0.0, 0.9)
		her.pose_at = _t - RISES
	if _t >= MEET_FOR:
		_acts_off()
		her.slides = false
		her.pose_at = -1.0
		her.stance = "ref_idle_vesper"
		hud.say("", 0.0)
		main.pack.on = true
		_film_off()
		_let_go()
		main.cam.snap_behind(main.hero.heading)
		part = PLAYS # (nothing is `cutting` any more)
		_begins_part(PLAYS, false)
		main._layout()
