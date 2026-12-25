extends "res://scripts/chapter.gd"
## Behind the staff door of The Lantern (docs/STORY.md): the lift is gone and the power with it. Dominic finds the switch in the
## dark kitchen, the lamps come on one after another, the cold room opens, and there they stand asleep in their coffins of steel.
## He may put his sword into one of them; whatever he does, those who are left wake. In the middle of the fight the lamps go out.
## Then the lift takes him down.
## club_fight.gd leads here (`next`), or Pause does. The rooms are cold.gd, his fight main.gd runs as it does the street's.
##
## `next`: what follows at the foot of the lift. Empty, it is the card.

const Cold = preload("res://scripts/cold.gd")

enum { OFF, DARK, KITCHEN, PULL, OPENS, LOOK, AMONG, FIGHT, WAY, LIFT, DONE }

const NAMES := ["off", "dark", "kitchen", "pull", "opens", "look", "among", "fight", "way", "lift", "done"]
const SLEEPERS := {"w1": 1, "m0": 2, "w5": 3} # who, and in which coffin (cold_plan.gd COFFINS)
const LASTS := 4.0 # times as much as others can they take: they have slept long
const SHE := "w5" # the one in red: her eyes open first
const AT_SWITCH := Vector3(0.02, 0, -0.98) # where he stands to throw it, his face to the wall
const NEAR := 1.25 # metres from there
const PULLS := [0.38, 0.62, 1.15] # seconds: his hand is on it, it is down, he has let go
const LIGHTS := [0.75, 1.05, 1.35, 2.0, 2.25, 2.5, 2.9] # when each lamp comes on: three in the kitchen, three in the cold room, the lift's
const OPENS_AT := 1.75 # and the door
const LOOKS := 1.5 # seconds one sees them all
const ARRIVES := Vector3(0.35, 0, 1.55) # where he stands in that picture, and goes on from
const MIDDLE := 4.45 # so far down the room her eyes open
const LONGEST := 15.0 # seconds among them before they do so by themselves
const WAKES := 0.7 # from there to the first of them
const APART := 1.2 # seconds between two, the nearest last
const FROM := Vector3(-0.7, 0, 4.2) # where the fight begins again, his face to the coffins
const PRESS := [2, 0.65, 1.06] # main.gd PRESS
const OUT_AT := 15.0 # seconds into it the lamps go, or
const OUT_LEFT := 2 # when so many are left, but never before
const OUT_FIRST := 6.0
const OUT_FOR := 4.0
const STILL := 1.0 # seconds of it in which nobody strikes
const WON := 1.4
const REACHES := 1.7 # metres from the bandages
const GOES := 2.4 # seconds from the gate to black

var rooms: Cold
var tries := 0
var falls := 0
var stabbed := {} # whom he has killed asleep: that stays so
var her: Node3D # she is one of the club's guests, so there is one more of her here
var out := -1.0 # seconds the lamps have been out, -1: they burn
var had_dark := false # once in a fight
var _seen := 0
var _box: Node3D
var _rested := false
var _won := -1.0
var _wakes := -1.0 # seconds since her eyes opened
var _rises: Array = [] # [who, when]
var _took := {} # what each can take elsewhere
var _gaze := {} # where each head is turned
var _hums := 0 # lamps that are on
var _told_kick := false
var led = null # what his stick says while he steps up to the switch


func setup(m: Node) -> void:
	super(m)
	name = "ColdFight"
	tunes = {"dread": ["club_dread", -9.0], "fight": ["club_fight", -11.0]}
	main.hero.struck.connect(_struck)
	main.hero.shot.connect(func(_a, b, w, _d, n):
		if part == AMONG:
			_disturbed()
		if w != null or n != Vector3.ZERO:
			_sparks(b))
	main.hero.hurt.connect(func(_d, f, _h): _sparks(main.hero.global_position.lerp(f, 0.3) + Vector3.UP * 1.3))


## The rooms, when they are first needed; they stay.
func build() -> void:
	if rooms != null:
		return
	rooms = Cold.new()
	main.add_child(rooms)
	rooms.build()
	her = main._one("Sleeper", "woman", 5)
	her.pack = main.pack
	her.mind.pack = main.pack
	her.leave()
	_box = main.story.first_aid_box()
	_box.position = Cold.Plan.BOX
	_box.visible = false
	rooms.add_child(_box)


func _who(n: String) -> Node3D:
	return her if n == SHE else main._who(n)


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
	stabbed.clear()
	told.clear()
	_said.clear()
	_enter()
	_t = 0.0
	_seen = 0
	_wakes = -1.0
	_rises = []
	_hums = 0
	out = -1.0
	_rested = false
	_box.visible = false
	led = null
	rooms.close_ring(false)
	rooms.dark_again()
	_load_tunes()
	_want = {"dread": 0.5, "fight": 0.0}
	_put_to_sleep()
	var h: Node3D = main.hero
	h.place(Cold.out(Cold.START), 0.0)
	h.bandages = h.BANDAGES
	h.peace = true
	h.stroll = true
	h.hands = _hands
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
	main.hero.collision_mask |= Cold.RAILS
	rooms.his = main.hero.mats.size() + 1
	rooms.light(_inks())
	for v in _all():
		v.walks_into = 15 | Cold.RAILS
		v.collision_mask = v.walks_into


func _inks() -> Array:
	var l: Array = main.hero.mats + [main.hero.anim.pistol.mat]
	for v in _all():
		l += [v.mat, v.burn_mat]
	return l


func stop() -> void:
	if part == OFF:
		return
	part = OFF
	_dark = -1
	_film_off()
	_let_go()
	hud.ask("")
	hud.mark = null
	hud.say("", 0.0)
	hud.visible = false
	hud.black = 0.0
	pointer.on = false
	_rises = []
	var h: Node3D = main.hero
	h.peace = false
	h.stroll = false
	h.hands = Callable()
	h.collision_mask &= ~Cold.RAILS
	main.touch.use = ""
	main.story.running = false
	main.pack.in_dark = false
	main.pack.still = 0.0
	_silence()
	if rooms == null: # (away again before they were made)
		return
	rooms.night = 0.0
	rooms.flash = 0.0
	rooms.tick(0.0, h)
	for v in _took:
		v.health_max = _took[v]
	_took.clear()
	for v in _all():
		v.leave()
		v.walks_into = 15
		v.collision_mask = 15
	main.bike.visible = true
	main.sound._in = false
	rooms.light(_inks(), false)
	main.go(main.street)


# ---------------------------------------------------------------- the switch
## His hands do something else here than fight: ATTACK, KICK and JUMP, and USE under the thumb. True: they have.
func _hands() -> bool:
	if part == KITCHEN and _by_it():
		_step_up()
		return true
	return part == PULL


func use() -> void:
	_hands()


func _by_it() -> bool:
	var p := Cold.within(main.hero.global_position)
	return Vector2(p.x - AT_SWITCH.x, p.z - AT_SWITCH.z).length() < NEAR


func _step_up() -> void:
	part = PULL
	_t = -1.2 # (first the last step to it)
	hud.ask("")
	hud.mark = null
	main.touch.use = ""
	_ring_off()
	main._say("", 0.0)
	main.hero.attack_clear()


func _pulling(delta: float) -> void:
	var h: Node3D = main.hero
	var to := Cold.out(AT_SWITCH)
	if not h.posed.is_valid():
		var d: Vector3 = (to - h.global_position) * Vector3(1, 0, 1)
		if d.length() > 0.12 and _t < 0.0:
			d = d.rotated(Vector3.UP, -main.cam.yaw)
			led = Vector2(d.x, -d.z).normalized() * 0.4
			return
		led = null
		_t = 0.0
		h.stick = Vector2.ZERO
		h.ground_speed = 0.0
		h.velocity = Vector3.ZERO
		h.posed = _pose
		h.anim.ease_from_here(0.30)
	h.heading = lerp_angle(h.heading, 0.0, 1.0 - exp(-10.0 * delta))
	var k := smoothstep(PULLS[0], PULLS[1], _t)
	rooms.pull(k * k)
	if _t > PULLS[1] - 0.03 and _once("down"):
		main.sound.play("switch", Cold.out(Cold.Plan.SWITCH), 4.0)
		main.cam.knock(Vector3.DOWN, 0.35)
	if _t > PULLS[2]:
		_let_go()
		part = OPENS
		_t = PULLS[2] - PULLS[1] # (from here on it counts from the switch)
		_say_in = 1.0


func _let_go() -> void:
	led = null
	var h: Node3D = main.hero
	if h.posed.is_valid() and h.posed.get_object() == self:
		h.posed = Callable()
		h.model.transform = Transform3D(Basis(Vector3.UP, h.heading).scaled(h.model.scale), Vector3.ZERO)
		h.anim.ease_from_here(0.30)


var close := -1.0 # (hero_anim.gd ride(): the sword and the pistol have his fists)
var hand_off := 0.0


func _pose(delta: float) -> void:
	var h: Node3D = main.hero
	h.model.transform = Transform3D(Basis(Vector3.UP, h.heading).scaled(h.model.scale), Vector3.ZERO)
	h.anim.ride(delta, self, 1.0)


## His right hand goes to the switch and down with it.
func lay(a: RefCounted, _k: float) -> void:
	var h: Node3D = main.hero
	a.mix(a.clips.ref_idle, fposmod(_t, a.clips.ref_idle.len))
	var w := smoothstep(0.0, PULLS[0], _t) * (1.0 - smoothstep(PULLS[1] + 0.08, PULLS[2], _t))
	if w <= 0.0:
		return
	var down := smoothstep(PULLS[0], PULLS[1], _t)
	for b in ["Spine02", "Spine01", "Spine"]:
		a.over(b, Quaternion(Vector3.RIGHT, (0.02 + 0.10 * down) * w) * Quaternion(Vector3.UP, -0.10 * w))
	var at: Vector3 = h.model.global_transform.affine_inverse() * rooms.handle()
	var b: Basis = a.bone_at("RightHand").basis
	b = Basis(Vector3.RIGHT, lerpf(-1.75, -1.05, down)) * b.orthonormalized()
	at -= b.y * 0.09 # (its palm, not its wrist)
	a.arm_to("Right", Transform3D(b, at), w, Vector3(-0.7, -0.6, -0.2), 0.10 * w)


## One lamp after another, from the staff door to the lift; each stutters a moment.
func _lights() -> void:
	while _hums < LIGHTS.size() and _t > LIGHTS[_hums]:
		_hums += 1
		var at: Vector3 = [Vector3(0, 3, -9.2), Vector3(0, 3, -5.2), Vector3(0, 3, -1.5), Vector3(1.9, 2.7, 1.6), Vector3(1.9, 2.7, 4.3), Vector3(1.9, 2.7, 7.0), Vector3(1.2, 2.4, 10.4)][_hums - 1]
		main.sound.play("lamp", Cold.out(at), 2.0, 1.5)
		if _hums == LIGHTS.size():
			main.sound.play("lift", Cold.out(at), -8.0, 0.8)
	var l: Array = LIGHTS.map(func(s: float) -> float:
		var q := _t - s
		return 0.0 if q < 0.0 else 1.0 if q > 0.34 or fposmod(q, 0.13) < 0.07 else 0.25)
	rooms.tubes = Vector3(l[0], l[1], l[2])
	rooms.lit = Vector3(l[3], l[4], l[5])
	rooms.cage = l[6]
	if _t > OPENS_AT and _once("door"):
		main.sound.play("doors", Cold.out(Cold.Plan.DOOR + Vector3.UP), 0.0, 0.8)
	rooms.open_door(clampf((_t - OPENS_AT) / 0.9, 0.0, 1.0))


# ---------------------------------------------------------------- those who sleep
func _put_to_sleep() -> void:
	var lot := []
	_gaze.clear()
	for n in SLEEPERS:
		if stabbed.has(n):
			continue
		var v: Node3D = _who(n)
		v.home = Cold.out(Cold.Plan.COFFINS[SLEEPERS[n]])
		v.home_yaw = -PI * 0.5
		v.walks_into = 0
		if not _took.has(v):
			_took[v] = v.health_max
		v.health_max = _took[v] * LASTS
		v.reset()
		v.perch = Cold.Plan.COFFINS[SLEEPERS[n]].y
		v.asleep = true
		v._shut(1.0)
		v.stance = "ref_asleep_" + v.kin
		v.told = _sleeps
		v.global_position = v.home
		_gaze[v] = _ahead(v)
		v.looks_to = _gaze[v]
		v._look = Vector2.ZERO
		lot.append(v)
	_folk(lot)
	main.pack.on = false


func _ahead(v: Node3D) -> Vector3:
	return v.home + Vector3(-2.0, v.height * 0.92 - 0.1, 0)


## Every frame one sleeps: he stands where he stands, and does not breathe. When Dominic is before him his head comes round
## after him, slowly, the eyes shut.
func _sleeps(v: Node3D, delta: float) -> void:
	var h: Node3D = main.hero
	v.global_position = v.home
	v.model.rotation.y = v.home_yaw
	var to := _ahead(v)
	if part == AMONG and h.global_position.distance_to(v.home) < 3.3:
		to = h.global_position + Vector3.UP * 1.5
	_gaze[v] = (_gaze[v] as Vector3).lerp(to, 1.0 - exp(-1.7 * delta))
	v.looks_to = _gaze[v]


func _asleep() -> Array:
	return main.vampires.filter(func(v): return v.asleep and v.alive())


## A stab, a shot, a boot: now they wake at once.
func _disturbed() -> void:
	if part == AMONG and _wakes < 0.0:
		_wakes = maxf(WAKES - 0.45, 0.0)
		main.sound.play("crowd", Cold.out(Vector3(4.0, 1.6, 4.3)), -2.0)


func _struck(who, point: Vector3, _along: Vector3, _m: Dictionary) -> void:
	if not on():
		return
	_sparks(point)
	if part == AMONG:
		for n in SLEEPERS:
			if _who(n) == who and not who.alive():
				stabbed[n] = true
		_disturbed()


func _among(delta: float, p: Vector3) -> void:
	var inside: bool = p.z > 0.75
	main.hero.peace = not inside # (from the kitchen he does nothing to them)
	if _wakes < 0.0:
		_errand("The lift. Behind them. Quietly", delta)
		if not inside: # (he has gone back: they have time)
			_t = minf(_t, LONGEST - 4.0)
		if inside and (p.z > MIDDLE or _t > LONGEST or main.vampires.any(func(v): return v.health < v.health_max and v.alive())):
			_wakes = 0.0
			main.sound.play("growl", Cold.out(Cold.Plan.COFFINS[SLEEPERS[SHE]] + Vector3.UP * 1.6), 0.0, 1.4)
		return
	_wakes += delta
	if her.asleep and her.alive(): # her eyes, before anything else of her
		her._shut(1.0 - smoothstep(0.0, 0.18, _wakes))
	if _wakes > WAKES and inside and not main.hero.dead():
		_fight(false)


# ---------------------------------------------------------------- the fight
## Those who are left wake, and he must stay. `placed`: he was struck down, and stands where it begins again.
func _fight(placed: bool) -> void:
	part = FIGHT
	_film_off()
	_t = 0.0
	_won = -1.0
	out = -1.0
	had_dark = false
	var h: Node3D = main.hero
	h.peace = false
	h.stroll = false
	h.hands = Callable()
	if placed:
		_put_to_sleep()
		h.place(Cold.out(FROM), PI * 0.5)
		h.bandages = h.BANDAGES
		main.cam.snap_behind(PI * 0.5)
	h.calm = 0.0
	h.anim.sheath.draw()
	_box.visible = false
	hud.ask("")
	hud.mark = null
	_ring_off()
	main.touch.use = ""
	main.story.running = true
	rooms.night = 0.0
	rooms.power()
	rooms.pull(1.0)
	rooms.close_ring(true)
	main.sound.play("doors", Cold.out(Cold.Plan.DOOR + Vector3.UP), -2.0, 1.1)
	_want = {"dread": 0.0, "fight": 1.0}
	main._press_on(maxi(main.vampires.filter(func(v): return v.alive()).size(), 2), PRESS)
	var easy: bool = falls >= 2
	main.pack.wise = 0.0 if easy else 1.0
	main.pack.mild = 0.8 if easy else 1.0
	main.pack.in_dark = false
	main.pack.still = 0.0
	main.pack.on = true
	_told_kick = falls == 2
	var lot := _asleep()
	lot.sort_custom(func(a, b): return a.home.distance_to(h.global_position) > b.home.distance_to(h.global_position))
	_rises = []
	for i in lot.size():
		lot[i].stirs = true
		_rises.append([lot[i], (0.35 + 0.55 * i) if placed else (0.05 + APART * i)])
	main.hero_hud.reset()
	main._say(["", "She wakes", "Both of them wake", "They wake"][mini(lot.size(), 3)] if lot.size() != 1 or lot[0].kin == "woman" else "He wakes", 2.4)


## Out of their boxes, each in his turn. Who is struck in his sleep now does not wait for it.
func _rising() -> void:
	for r in _rises:
		var v: Node3D = r[0]
		if v.asleep and v.alive() and (_t >= r[1] or v.health < v.health_max):
			v.rise()
			main.sound.play("growl", v.global_position + Vector3.UP * 1.6, 1.0, 1.15 if v.kin == "man" else 1.45)
			main.sound.play("pound", v.global_position, 2.0)
			main.cam.heed(v, true)
	for r in _rises.duplicate():
		var v: Node3D = r[0]
		if v.asleep and v.alive():
			continue
		if not v.alive():
			_rises.erase(r)
			continue
		var k: float = v._clip_t() if v.state == v.WAKE else 9.0
		v._shut(1.0 - smoothstep(0.08, 0.20, k))
		v.perch = Cold.Plan.COFFINS[1].y * (1.0 - smoothstep(0.62, 0.90, k))
		if k > 1.5:
			v.perch = 0.0
			if main.pack.way.solid(v.global_position): # (somebody stood in his way: out past him)
				v.squeeze(1.0 / 30.0)
			else:
				v.walks_into = 15 | Cold.RAILS
				v.collision_mask = v.walks_into
				_rises.erase(r)


func _fighting(delta: float) -> void:
	_rising()
	var h: Node3D = main.hero
	if _told_kick and _t > 1.8:
		_told_kick = false
		main.story.again_cut()
	var live: Array = main.vampires.filter(func(v): return v.alive())
	main.story._hints(live, delta)
	_lamps(live, delta)
	if h.dead():
		return
	if not live.is_empty():
		return
	_won = maxf(_won, 0.0) + delta
	if _won > WON:
		_way_on()


## The lamps go out once, in the middle of it, never into a blow that is on its way (none begins any more once it is time); and come back after OUT_FOR, or as soon
## as nobody needs the dark any more.
func _lamps(live: Array, delta: float) -> void:
	var h: Node3D = main.hero
	if out >= 0.0:
		out += delta
		main.pack.still = maxf(STILL - out, 0.0)
		var over: bool = out > OUT_FOR or live.is_empty() or h.dead()
		if over:
			_lamps_on()
		return
	rooms.night = move_toward(rooms.night, 0.0, delta / 0.25)
	if had_dark or h.dead() or live.is_empty() or not _rises.is_empty() or _t < OUT_FIRST:
		return
	if live.size() > OUT_LEFT and _t < OUT_AT:
		return
	main.pack.still = 0.1 # (whoever is at it finishes; nobody begins)
	if h.held_by != null or live.any(func(v): return v.state in [v.ATTACK, v.BITE]):
		return
	had_dark = true
	out = 0.0
	rooms.night = 1.0
	main.sound.play("lamp", Cold.out(Vector3(1.9, 2.7, 4.3)), 8.0)
	main.pack.in_dark = true
	main.pack.still = STILL
	main.pack.most = 1
	main.pack.queue = true
	for v in main.pack.turns:
		v.mind.turn = 0.0
	main.pack.turns.clear()
	_want.fight = 0.45


func _lamps_on() -> void:
	out = -1.0
	main.pack.in_dark = false
	main.pack.still = 0.0
	main.pack.most = PRESS[0]
	main.pack.queue = false
	_want.fight = 1.0
	main.sound.play("switch", Cold.out(Vector3(1.9, 2.7, 4.3)), -4.0, 1.3)


func _sparks(at: Vector3) -> void:
	if on() and rooms != null and rooms.night > 0.5:
		rooms.sparks(at)


## Struck down: the fight again, without the switch and the walk.
func again() -> void:
	tries += 1
	falls += 1
	_fight(true)


func low_lines() -> bool:
	return part == FIGHT


func dark() -> bool:
	return part == DARK or part == LIFT


func cutting() -> bool:
	return part == LOOK


func skip() -> void:
	if part == LOOK and _t > 0.4:
		_t = LOOKS


func back() -> float:
	return 0.5 if part == FIGHT and not main.hero.aiming and main.vampires.filter(func(v): return v.alive()).size() >= 2 else 0.0


# ---------------------------------------------------------------- the picture from the threshold
func _look() -> void:
	part = LOOK
	_t = 0.0
	main.hero.attack_clear()
	rooms.power()
	main.hero.place(Cold.out(ARRIVES), 0.75)
	_film_on()
	_eye.fov = 47.0
	_shot()


func _shot() -> void:
	var k := smoothstep(0.0, 1.0, _t / LOOKS)
	_eye.global_position = Cold.out(Vector3(-2.25, 1.50, 2.60).lerp(Vector3(-2.05, 1.50, 2.66), k))
	_eye.look_at(Cold.out(Vector3(4.4, 1.32, 3.25)))


# ---------------------------------------------------------------- the lift
func _way_on() -> void:
	part = WAY
	_t = 0.0
	_say_in = 0.0
	_want = {"dread": 0.7, "fight": 0.0}
	main.pack.on = false
	main.story.running = false
	if out >= 0.0:
		_lamps_on()
	rooms.close_ring(false)
	_box.visible = true
	_rested = false
	pointer.sign = "door"
	pointer.place = Cold.out(Cold.Plan.GATE + Vector3.UP * 1.5)


func _to_the_lift(delta: float, p: Vector3) -> void:
	rooms.night = move_toward(rooms.night, 0.0, delta / 0.25)
	if not _rested and Vector2(p.x - Cold.Plan.BOX.x, p.z - Cold.Plan.BOX.z).length() < REACHES:
		_rested = true
		_box.visible = false
		main.hero.bandages = main.hero.BANDAGES
		main.hero.health = minf(main.hero.health + 40.0, main.hero.HEALTH)
		main.sound.play("cloth", Cold.out(Cold.Plan.BOX), 4.0)
		_tell("Bandages. %s: put one on" % Controls.say("The cross, top left", "{heal}"), 3.0)
		_say_in = 4.0
	_errand("The lift", delta)
	var near := Vector2(p.x - Cold.Plan.GATE.x, p.z - Cold.Plan.GATE.z).length() < 2.6
	if near and _once("gate"):
		main.sound.play("sheathe", Cold.out(Cold.Plan.GATE), 4.0, 0.6)
	rooms.open_gate(move_toward(rooms.gate_open, 1.0 if near or p.z > 9.2 else 0.0, delta / 0.7))
	if p.z > 9.95 and absf(p.x - Cold.Plan.LIFT.x) < 1.0:
		_go_down()


## In the lift. (Its scene is still to come: seen from the cold room the gate shuts, it sets off, and it is black.)
func _go_down() -> void:
	part = LIFT
	_t = 0.0
	pointer.on = false
	main._say("", 0.0)
	main.hero.attack_clear()
	main.touch.reset()
	_film_on()
	_eye.fov = 43.0
	_eye.global_position = Cold.out(Vector3(Cold.Plan.LIFT.x, 1.55, 7.3))
	_eye.look_at(Cold.out(Vector3(Cold.Plan.LIFT.x, 1.25, 10.4)))
	main.sound.play("lift", null, 0.0)


func _down(delta: float) -> void:
	led = Vector2.ZERO
	rooms.open_gate(move_toward(rooms.gate_open, 0.0, delta / 0.6))
	hud.black = smoothstep(GOES - 1.2, GOES - 0.1, _t)
	if _t >= GOES:
		_through()


func _through() -> void:
	part = DONE
	_film_off()
	led = null
	_silence()
	main._say("", 0.0)
	entered.emit()
	if next.is_valid():
		next.call()
	else:
		main.story._end("BELOW THE CLUB")


# ---------------------------------------------------------------- every frame (story.gd)
func tick(delta: float) -> void:
	_t += delta
	var h: Node3D = main.hero
	var p := Cold.within(h.global_position)
	pointer.on = part in [KITCHEN, OPENS, WAY]
	hud.margins = Settings.safe_margins()
	hud.phone = Settings.phone_mode
	hud.tick(delta)
	if _dark >= 0: # (the black stands in the picture before the rooms are made)
		_dark += 1
		if _dark > 2:
			_open_up()
		return
	if part not in [DARK, OFF, LIFT, DONE]:
		hud.black = move_toward(hud.black, 0.0, delta / 0.5)
	_music(delta)
	match part:
		DARK:
			_peep()
			if _t > BLACK:
				part = KITCHEN
				_t = 0.0
				main._layout()
				_say_in = 1.4
				pointer.sign = ""
				pointer.place = Cold.out(Cold.Plan.SWITCH)
				main.sound.play("lift", Cold.out(Vector3(1.2, 1.0, 10.4)), 6.0, 0.7)
		KITCHEN:
			_errand("The lift is gone. Find the power", delta)
			var near := _by_it()
			if near:
				main._say("", 0.0)
				_say_in = minf(_say_in, 2.0)
			hud.ask(Controls.say("USE: throw the switch", "{attack}: throw the switch") if near else "")
			main.touch.use = "switch" if near else ""
			main.touch.show_me = "use" if near and Controls.by_touch() else ""
			var at := Cold.out(Cold.Plan.SWITCH + Vector3(0, 0.35, 0))
			hud.mark = main.cam.unproject_position(at) if not main.cam.is_position_behind(at) and pointer.side == 0.0 else null # (else the arrow at the edge shows the way)
		PULL:
			_pulling(delta)
		OPENS:
			_lights()
			_errand("The lift. Through the cold room", delta)
			pointer.place = Cold.out(Cold.Plan.DOOR + Vector3.UP * 1.4)
			if p.z > -0.25 and rooms.open >= 1.0 and _hums >= LIGHTS.size():
				_look()
		LOOK:
			_shot()
			if _t >= LOOKS:
				_go_among()
		AMONG:
			_among(delta, p)
		FIGHT:
			rooms.open_door(move_toward(rooms.open, 0.0, delta / 0.5))
			_fighting(delta)
		WAY:
			_to_the_lift(delta, p)
		LIFT:
			_down(delta)


func _go_among() -> void:
	part = AMONG # (first: the buttons come back only when nothing is `cutting`)
	_t = 0.0
	_film_off()
	rooms.power()
	main.hero.stroll = true
	main.hero.peace = false
	main.hero.hands = Callable()
	_say_in = 0.2
	main.cam.snap_behind(0.0)


## Every picture of the rooms once behind the black, before anybody sees it: nothing has to be made ready later.
func _peep() -> void:
	if _seen >= 4:
		return
	_seen += 1
	_t = 0.0
	if _seen < 4:
		rooms.power()
		rooms.night = 0.5 if _seen == 3 else 0.0
		for v in main.vampires:
			v._wear(v.burn_mat if _seen == 2 else v.mat)
		_eye.current = true
		_eye.fov = 70.0
		_eye.global_position = Cold.out(Vector3(-3.0, 1.7, 1.0 if _seen != 1 else -9.0))
		_eye.look_at(Cold.out(Vector3(2.0, 1.2, 5.5 if _seen != 1 else -3.0)))
	else:
		rooms.dark_again()
		_film_off()
