extends Node
## How the story begins (docs/STORY.md 1, docs/COMIC.md "The opening"): Dominic's cellar under the clock repair shop,
## where the player takes his sword and his pistol and gets on the motorcycle; the ride into Harrow Point, which the
## player rides; and his coming to Merrow Street, where story.gd goes on with him where he stands.
##
## It is a row of PARTS. A film part shows itself and moves on; in the others the player does something, and if he does
## nothing for long, Dominic does it himself, so the story never waits for ever. SKIP (the button that is Camera
## elsewhere) ends the part one is in; held, all of it. Whatever happens it ends in story.begin(0).
##   lair.gd  the cellar      ride.gd  the road      bike.gd  the motorcycle and his seat on it

const Progress = preload("res://scripts/progress.gd")
const Lair = preload("res://scripts/lair.gd")
const Ride = preload("res://scripts/ride.gd")
const Bike = preload("res://scripts/bike.gd")
const Hud = preload("res://scripts/opening_hud.gd")
const Ear = preload("res://scripts/opening_sound.gd")

const PARTS := ["title", "lair", "take", "leave", "out", "bridge", "over", "her", "city", "come"]
const LINES := {
	1: "My name's Dominic Rourke. I kill vampires.",
	2: "Twelve years back, I was twenty-two. Stayin' down under an old clock repair shop.",
	3: "Had me a sword. A pistol. All the silver I could melt.",
	4: "My big sister Tess led us. The Lamplighters. She'd already gone in ahead of me.",
	5: "Harrow Point been dark two nights. Few old lamps. No police nowhere.",
	6: "Somethin' had come up from under that city. And it was hungry.",
	7: "Everybody with a car was gettin' out. I was goin' in.",
	8: "She was the first one I ever seen. She smiled at me.",
	9: "They was all comin' from one place. A nightclub on Merrow Street. The Lantern.",
	10: "I was only human back then. Remember that.",
	11: "That was the last quiet I ever had.",
}
const WAITS := 25.0 # the title goes by itself then (but a browser is silent till somebody touches it)
const HELPS := 14.0 # seconds the player does nothing in the cellar before Dominic goes on by himself
const HERS := 872.0 # metres along the road where the woman in red stands
const HER_AT := -8.7
const OTHERS := [["m1", 900.6, -7.55], ["w1", 902.2, -7.35], ["m2", 903.7, -7.60], ["m0", 957.0, 7.45]] # who else is out already, at the kerb: three together he rides past in the scene, one on the other side
const FIRST_LOOK := Vector3(-0.86, 0.15, 1.42) # where he stands when it begins, in the cellar
const STEPPED_BACK := Vector3(-1.55, 0, 0.10) # and where the player has him
const PEOPLE_FROM := 700.0 # metres: from here on they stand there

var main: Node
var on := false
var part := ""
var film := false # nothing for the player to do
var on_street := false # he is on Merrow Street already: main.gd runs the street as always
var hud: Hud
var ear: Ear
var lair: Lair
var ride: Ride
var eye := Camera3D.new()
var t := 0.0 # seconds into this part
var idle := 0.0 # seconds the player has done nothing
var skipping: float: # seconds SKIP has been down, -1: not (skip.gd)
	get: return main.skip.down_for
var go_on := [] # where he was the last time (progress.gd where()), or nothing
var _choices: HBoxContainer
var took := {} # what he has taken
var done := {} # (the checks: how each part ended: "through", "skipped")
var _shots: Array = []
var _shot := -1
var _marks := {}
var _doing := "" # "sword" or "pistol": his hand is on its way to it
var _do_t := 0.0
var _by_himself := false
var _black_to := 0.0
var _black_v := 2.0
var _arc: Array = []
var _hurry := 0.0
var _warming := false
var _tail: Array = [] # when it is over: the box and the voice of his last line, till it is said
var _home: Transform3D
var _home_fov := 43.0
var _told_steer := 0.0
var _steered := false
var _sped := false

var close := -1.0 # (hero_anim.gd ride(): the sword and the pistol have his fists)
var hand_off := 0.0


func setup(m: Node) -> void:
	name = "Opening"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	main = m
	eye.near = 0.05
	eye.far = 2500.0
	eye.fov = 43.0
	add_child(eye)


static func seen() -> bool:
	return Settings.seen_opening()


## Does the game open with its title: always, but not in a test. (Whoever has been here before is asked there whether
## he goes on where he was; the first pictures come only the first time, or if he begins from the start.)
static func wanted() -> bool:
	return Settings._keeps()


static func remember() -> void:
	Settings.saves["opening"] = {"seen": true}
	Settings.save()


# ---------------------------------------------------------------- from first to last
func begin(from := "title") -> void:
	stop()
	on = true
	done.clear()
	took.clear()
	main.street.visible = false
	main.story.stop()
	for v in main._men + main._women:
		v.leave()
	main.folk = []
	main.hero.folk = []
	main.bars.folk = []
	for n in [main.hero_hud, main.bars]:
		n.visible = false
	main.gun_hud.hidden_ = true
	main._say("", 0.0)
	main.toast.modulate.a = 0.0
	_steered = false
	_sped = false
	hud = Hud.new()
	main.hud.add_child(hud)
	main.hud.move_child(hud, main.touch.get_index()) # (under the thumb's buttons)
	ear = Ear.new()
	add_child(ear)
	ride = Ride.new()
	add_child(ride)
	ride.heaven = main.street.pan
	ride.build(main.hero, main.bike)
	ride.visible = false
	ride.close_by.connect(func(at): _near_miss(at))
	ride.wrenched.connect(_wrenched)
	ride.scraped.connect(func(at):
		ear.play("bump", -6.0)
		main.effects.spark(at, Vector3.UP, main.bike.ahead()))
	ride.honked.connect(func(at): main.sound.play("horn", at, 6.0))
	ride.stay_clear = [[HERS - 34.0, HERS + 60.0]]
	if PARTS.find(from) <= PARTS.find("leave"):
		_open_lair()
	hud.black = 1.0
	_go(from)


## Every picture of it once, small, before anybody sees it: so that nothing has to be made ready while he rides.
func warm() -> void:
	if not on or DisplayServer.get_name() == "headless": # (nothing is drawn there)
		return
	_warming = true
	ride.visible = true
	ride.start(500.0, -1.65, 15.0)
	ride.tick(0.02)
	ride.going = false
	ride.chase(eye, 0.0)
	eye.current = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_warming = false
	if not on:
		return
	if lair != null and not _shots.is_empty():
		ride.visible = false
		main.bike.park(Lair.AT + Lair.BIKE, Lair.BIKE_YAW)
		_set_shot()


func _open_lair() -> void:
	lair = Lair.new()
	add_child(lair)
	lair.build(main.hero, main.bike)
	main.bike.park(Lair.AT + Lair.BIKE, Lair.BIKE_YAW)
	main.hero.place(Lair.AT + FIRST_LOOK, 0.05)
	main.sound._in = true
	_bare(true)
	lair.tick(0.0)


## Without his weapons, or with them again.
func _bare(yes: bool) -> void:
	main.hero.anim.sheath.sword.visible = not yes
	main.hero.anim.pistol.gun.visible = not yes


func _close_lair() -> void:
	if lair != null:
		lair.light(false)
		lair.queue_free()
		lair = null
		main.sound._in = false
	_bare(false)


func _close_ride() -> void:
	if ride != null:
		ride.light(false)
		ride.behind_him = false
		ride.backdrop()
		ride.queue_free()
		ride = null


## All of it away, as if it had never been.
func stop() -> void:
	for n in _tail:
		n.queue_free()
	_tail = []
	if not on:
		return
	main.sound._in = false
	for n in [main.hero_hud, main.bars]:
		n.visible = true
	main.gun_hud.hidden_ = false
	on = false
	_warming = false
	film = false
	on_street = false
	part = ""
	_close_lair()
	_close_ride()
	for n in [hud, ear]:
		if n != null:
			n.queue_free()
	hud = null
	ear = null
	_choices = null
	main.hero.posed = Callable()
	main.hero.looks_to = null
	main.hero.attack_clear()
	main.bike.hero = null
	main.hero.anim.sheath.ride = 0.0
	_doing = ""
	main.hero.anim.watch = null
	main.hero.anim.pistol._fist.pose(0.0)
	main.hero.anim.sheath.fist.pose(0.0)
	main.hero.model.transform = Transform3D(Basis(Vector3.UP, main.hero.heading).scaled(main.hero.model.scale), Vector3.ZERO)
	main.bike.park(Bike.PARK, Bike.PARK_YAW)
	main.street.visible = true
	main.touch.only = []
	main.touch.words = {}
	main.touch.show_me = ""
	main.touch.use = ""
	main.touch.sticks = true
	main.cam.current = true
	for v in main._men + main._women:
		v.looks_to = null
		v.visible = true
		_lit(v, 0.0)


## The whole of it is over, or was skipped: Merrow Street.
func finish(skipped: bool) -> void:
	done[part] = "skipped" if skipped else "through"
	remember()
	stop()
	main.begin("street")


func _go(p: String) -> void:
	part = p
	t = 0.0
	idle = 0.0
	_marks.clear()
	_shots = []
	_shot = -1
	_by_himself = false
	_hurry = 0.0
	film = true
	main.hero.stick = Vector2.ZERO
	hud.title = false
	hud.asks = false
	if _choices != null:
		_choices.queue_free()
		_choices = null
	hud.ask("")
	hud.burst = ""
	call("_start_" + p)
	_buttons()
	if not _shots.is_empty():
		_set_shot()


func _next() -> void:
	if not done.has(part):
		done[part] = "through"
	var i := PARTS.find(part)
	_go(PARTS[i + 1])


## This part is skipped: on to the next, with everything as it would be then.
func skip() -> void:
	if not on or part == "title":
		return
	done[part] = "skipped"
	ear.hush()
	hud.say("", 0.0)
	if part == "come":
		finish(true)
		return
	if part == "take":
		took = {"sword": true, "pistol": true}
	if part == "out":
		ride.start(Ride.BRIDGE[0] + 4.0, -1.65, 18.0)
	elif part == "over":
		ride.start(HERS - 40.0, -1.65, 18.0)
	elif part == "her":
		ride.start(HERS + 20.0, -1.65, 14.0)
	_next()


# ---------------------------------------------------------------- the buttons
func _buttons() -> void:
	var u: Control = main.touch
	u.words = {}
	u.show_me = ""
	u.use = ""
	if film:
		u.only = ["skip", "pause"]
		u.sticks = false
	elif part == "take":
		u.only = ["skip", "pause"]
		u.sticks = true
	else:
		u.only = ["skip", "pause", "run"]
		u.words = {"run": "FAST"}
		u.sticks = true
	main._layout()


func skip_down() -> void:
	if on:
		main.watch()
		main.skip.press()


func skip_up() -> void:
	if on:
		main.skip.let_go()


## SKIP: tapped, this part; held, all of it.
func skipped(all: bool) -> void:
	if all:
		finish(true)
	elif part == "title":
		_go("lair")
	else:
		skip()


## A key, a mouse button or one of a controller's, as controls.gd has it.
func does(move: String, down: bool) -> void:
	if asks():
		return
	if part == "title" and down and move != "pause":
		_go("lair")
		return
	match move:
		"cam":
			if down:
				skip_down()
			else:
				skip_up()
		"attack", "kick", "jump":
			if down:
				use()


## The title, for whoever has been here before: two ways, and only they lead on.
func asks() -> bool:
	return on and part == "title" and _choices != null


func _choice() -> void:
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 34)
	_choices.set_anchors_preset(Control.PRESET_CENTER)
	_choices.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_choices.grow_vertical = Control.GROW_DIRECTION_BOTH
	_choices.offset_top = 92.0
	_choices.offset_bottom = 92.0
	hud.add_child(_choices)
	for q in [["Go on: %s" % go_on[0], func(): _goes_on()], ["From the start", func(): _go("lair"); main.chosen()]]:
		var b := Button.new()
		b.text = q[0]
		b.custom_minimum_size = Vector2(430, 88)
		b.add_theme_font_size_override("font_size", 32)
		main.dress(b)
		b.pressed.connect(func():
			if t > 0.3 and asks():
				q[1].call())
		_choices.add_child(b)
	first_choice()


## Start on a controller: what is chosen.
func press_chosen() -> void:
	first_choice()
	for b: Button in _choices.get_children():
		if b.has_focus():
			b.pressed.emit()
			return


## With keys or a controller the first one is chosen till another is.
func first_choice() -> void:
	if not Controls.by_touch() and not _choices.get_children().any(func(b): return b.has_focus()):
		(_choices.get_child(0) as Button).grab_focus()


func _goes_on() -> void:
	var n: int = go_on[1]
	stop()
	main.begin("street", n)
	main.chosen()


## The title: any button whatever.
func pressed() -> bool:
	if part != "title" or t < 0.3 or asks():
		return false
	_go("lair")
	return true


## He takes what he stands before.
func use() -> void:
	idle = 0.0
	if part != "take" or _doing != "":
		return
	var w := _within()
	if w == "bike":
		_next()
	elif w != "":
		_begin_taking(w)


# ---------------------------------------------------------------- every frame
func tick(delta: float) -> void:
	if not on or _warming:
		return
	t += delta
	hud.margins = Settings.safe_margins() if Engine.get_process_frames() % 30 == 0 else hud.margins
	hud.phone = Settings.phone_mode
	hud.film = film and part != "title"
	hud.black = move_toward(hud.black, _black_to, delta * _black_v)
	hud.tick(delta)
	if lair != null:
		lair.tick(delta)
	call("_on_" + part, delta)
	if on:
		if film and not _shots.is_empty():
			_film(delta)
		ear.tick(delta)


## At that second of this part, once.
func _at(secs: float, key: String) -> bool:
	if t < secs or _marks.has(key):
		return false
	_marks[key] = true
	return true


func _tell(n: int) -> void:
	hud.say(LINES[n], ear.say(n) + 0.15)


func _black(to: float, secs := 0.4) -> void:
	_black_to = to
	_black_v = 1.0 / maxf(secs, 0.01)
	if secs <= 0.0:
		hud.black = to


## [seconds, eye, looks at, lens, and the same at its end]: places in the space `base` gives, asked anew every frame.
func _film(delta: float) -> void:
	var left := t
	var i := 0
	while i < _shots.size() - 1 and left >= _shots[i][0]:
		left -= _shots[i][0]
		i += 1
	_shot = i
	var q: Array = _shots[i]
	var k := clampf(left / q[0], 0.0, 1.0)
	k = lerpf(k, smoothstep(0.0, 1.0, k), 0.6)
	var b: Transform3D = q[7].call() if q.size() > 7 else Transform3D(Basis(), Lair.AT)
	eye.global_position = b * (q[1] as Vector3).lerp(q[4], k)
	eye.look_at(b * (q[2] as Vector3).lerp(q[5], k))
	eye.fov = lerpf(q[3], q[6], k)
	eye.current = true


func _set_shot() -> void:
	_film(0.0)


func _long() -> float:
	var s := 0.0
	for q in _shots:
		s += q[0]
	return s


# ---------------------------------------------------------------- the title, and the cellar
func _start_title() -> void:
	hud.title = true
	go_on = Progress.where()
	hud.asks = not go_on.is_empty()
	if hud.asks:
		_choice()
	hud.black = 0.42
	_black(0.42)
	_shots = [[30.0, Vector3(0.30, 1.55, -3.35), Vector3(-0.35, 1.05, 2.0), 44.0, Vector3(-0.10, 1.50, -2.6), Vector3(-0.5, 1.1, 2.0), 42.0]]
	ear.want.lair_clocks = 0.8


func _on_title(_delta: float) -> void:
	if t > WAITS and not hud.asks:
		_go("lair")


func _start_lair() -> void:
	_black(0.0, 0.7)
	ear.want.lair_clocks = 1.0
	_shots = [
		# the clocks, then his face over the melting pot
		[1.9, Vector3(-2.05, 1.62, 1.75), Vector3(-2.82, 1.93, 3.0), 30.0, Vector3(-2.15, 1.66, 1.95), Vector3(-2.80, 1.96, 3.0), 27.0],
		[4.0, Vector3(-1.62, 1.44, 2.86), Vector3(-0.90, 1.58, 1.42), 34.0, Vector3(-1.42, 1.50, 2.70), Vector3(-0.88, 1.62, 1.42), 30.0],
		# all of it, as in the first picture
		[6.1, Vector3(0.62, 1.42, -3.30), Vector3(-0.08, 1.05, 2.0), 45.0, Vector3(0.30, 1.40, -2.55), Vector3(-0.25, 1.08, 2.0), 43.0],
		# what lies on the bench
		[5.4, Vector3(-0.30, 1.42, 1.70), Vector3(-0.80, 0.95, 2.62), 36.0, Vector3(-1.95, 1.36, 1.72), Vector3(-2.18, 0.98, 2.68), 34.0],
		# Tess, and where she has gone
		[3.1, Vector3(-0.42, 1.80, 2.35), Vector3(-0.47, 1.80, 3.2), 26.0, Vector3(-0.44, 1.83, 2.45), Vector3(-0.47, 1.86, 3.2), 21.0],
		[3.2, Vector3(-0.90, 1.70, 2.00), Vector3(-1.10, 1.66, 3.2), 34.0, Vector3(-1.32, 1.57, 2.35), Vector3(-1.42, 1.555, 3.2), 25.0],
	]


func _on_lair(_delta: float) -> void:
	main.hero.looks_to = Lair.AT + (Vector3(-2.42, 1.15, 2.8) if t < 6.0 else Vector3(-1.4, 1.5, 3.2))
	if _at(5.9, "holds"): _hold_it()
	if _at(12.0, "laid"): _laid_down()
	if _doing == "holds":
		_do_t += _delta
	if _at(2.1, "a"): _tell(1)
	if _at(6.1, "b"): _tell(2)
	if _at(12.2, "c"): _tell(3)
	if _at(17.6, "d"): _tell(4)
	if _at(17.5, "e"): ear.play("paper")
	if t >= _long():
		_next()


## In the wide picture he has his sword in his hands and looks along it, and at the end of it lays it on the bench.
func _hold_it() -> void:
	var h: Node3D = main.hero
	_doing = "holds"
	_do_t = 0.0
	h.place(_thing("sword"), -0.55)
	h.posed = _pose
	h.anim._fade = 0.0
	var sh: RefCounted = h.anim.sheath
	sh.mode = sh.HAND
	sh.out = sh.OUT
	sh.close = 1.0
	sh.sword.visible = true
	lair.sword.visible = false


func _laid_down() -> void:
	if _doing != "holds":
		return
	_doing = ""
	_stand()
	main.hero.anim._fade = 0.0
	main.hero.anim.sheath.reset()
	_bare(true)
	lair.sword.visible = true
	main.hero.place(Lair.AT + FIRST_LOOK, 0.05)


const LAYS := 4.6 # seconds he looks at it

func _holds(a: RefCounted) -> void:
	var h: Node3D = main.hero
	var k := smoothstep(LAYS, LAYS + 1.1, _do_t)
	var turn := sin(_do_t * 0.9) * 0.10
	var way := Vector3(0.52 + turn * 0.4, -0.80, 0.22 + turn).normalized()
	var flat_ := (Vector3.BACK - way * way.z).normalized()
	var held := Transform3D(Basis(flat_, way.cross(flat_), way), Vector3(-0.38, 1.44, 0.43))
	var bench: Transform3D = h.model.global_transform.affine_inverse() * lair.sword.global_transform
	bench.basis = bench.basis.orthonormalized()
	var at := Transform3D(Basis(held.basis.get_rotation_quaternion().slerp(bench.basis.get_rotation_quaternion(), k)), held.origin.lerp(bench.origin, k) + Vector3.UP * 0.10 * sin(k * PI))
	for b in ["Spine02", "Spine01", "Spine"]:
		a.over(b, Quaternion(Vector3.RIGHT, 0.02 + 0.12 * k))
	a.over("neck", Quaternion(Vector3.RIGHT, 0.10) * Quaternion(Vector3.UP, 0.10 * (1.0 - k)))
	a.arm_to("Right", at * (a.sheath.grip as Transform3D).affine_inverse(), 1.0, Vector3(-0.8, -0.5, -0.3), 0.08)


## Now it is the player's: sword and pistol from the bench, then the motorcycle.
func _start_take() -> void:
	film = false
	_black(0.0, 0.2)
	ear.want.lair_clocks = 0.8
	_laid_down()
	main.hero.looks_to = null
	main.hero.place(Lair.AT + STEPPED_BACK, 0.35) # (while one looked at the map)
	_bare(true)
	main.cam.snap_behind(0.35)
	main.cam.current = true


func _thing(n: String) -> Vector3:
	match n:
		"sword", "holds":
			return Lair.AT + Vector3(-0.50, 0, 1.92)
		"pistol":
			return Lair.AT + Vector3(-2.16, 0, 1.92)
	return main.bike.at(Bike.BESIDE) * Vector3(1, 0, 1)


func _next_thing() -> String:
	var l: Array = ["sword", "pistol"].filter(func(n): return not took.has(n))
	if l.is_empty():
		return "bike"
	var p: Vector3 = main.hero.global_position
	if l.size() == 2 and _reaches("pistol") and p.distance_to(_thing("pistol")) < p.distance_to(_thing("sword")):
		return "pistol"
	return l[0] # (the sword first, unless he stands at the other)


## What he could lay hands on from where he is, or "".
func _within() -> String:
	var n := _next_thing()
	if n == "bike": # (from any side of it)
		return n if ((main.hero.global_position - main.bike.global_position) * Vector3(1, 0, 1)).length() < 1.75 else ""
	return n if _reaches(n) else ""


func _reaches(n: String) -> bool:
	return ((main.hero.global_position - _thing(n)) * Vector3(1, 0, 1)).length() < 0.95


func _on_take(delta: float) -> void:
	var h: Node3D = main.hero
	if _doing != "":
		_taking(delta)
		main.touch.use = ""
		hud.mark = null
		main.cam.update_view(delta)
		return
	var stick: Vector2 = main.told_stick
	if stick.length() > 0.15:
		idle = 0.0
		_by_himself = false
	else:
		idle += delta
		if idle > HELPS:
			_by_himself = true
	var n := _next_thing()
	var near := _within() != ""
	h.cam_yaw = main.cam.yaw
	h.sprint = false
	h.stick = stick.limit_length(0.62)
	if _by_himself:
		if near and (n != "bike" or h.global_position.distance_to(_thing(n)) < 0.5 or idle > HELPS + 12.0):
			idle = HELPS - 0.6
			if n == "bike":
				_next()
			else:
				_begin_taking(n)
			return
		h.stick = _toward(_way_to(n), 0.5)
	var what: String = {"sword": "your sword", "pistol": "your pistol", "bike": "the motorcycle"}[n]
	if near:
		hud.ask(Controls.say("USE: ", "{attack}: ") + ("get on" if n == "bike" else "take " + what))
	else:
		hud.ask("Get on the motorcycle" if n == "bike" else "Take %s from the bench" % what)
	main.touch.use = what if near else ""
	main.touch.show_me = "use" if near else ("stick" if t < 9.0 and idle > 1.5 else "")
	var at: Vector3 = {"sword": lair.sword.global_position + Vector3(0.70, 0.10, 0), "pistol": lair.gun.global_position + Vector3(0, 0.10, 0), "bike": main.bike.global_position + Vector3.UP * 1.25}[n]
	hud.mark = main.cam.unproject_position(at) if not near and not main.cam.is_position_behind(at) else null
	main.cam.update_view(delta)


## Where he walks to for it: round the stool.
func _way_to(n: String) -> Vector3:
	var p: Vector3 = main.hero.global_position - Lair.AT
	return Lair.AT + Vector3(-0.85, 0, 0.75) if n == "bike" and p.x < 0.3 and p.z > 0.95 else _thing(n)


## What the stick must say for him to go there.
func _toward(to: Vector3, much: float) -> Vector2:
	var d: Vector3 = ((to - main.hero.global_position) * Vector3(1, 0, 1)).rotated(Vector3.UP, -main.cam.yaw)
	return Vector2(d.x, -d.z).normalized() * much if d.length() > 0.03 else Vector2.ZERO


func _begin_taking(n: String) -> void:
	_doing = n
	_do_t = -1.2 # (first the last step to it)
	hud.ask("")


## Hand to it, up from the bench, and home: the sword over his shoulder, the pistol into its holster.
func _taking(delta: float) -> void:
	var h: Node3D = main.hero
	var was := _do_t
	_do_t += delta
	var to := _thing(_doing)
	if was < 0.0:
		h.cam_yaw = main.cam.yaw
		h.stick = _toward(to, 0.36)
		if h.global_position.distance_to(to) > 0.14 and _do_t < 0.0:
			return
		_do_t = 0.0
		h.stick = Vector2.ZERO
		h.ground_speed = 0.0
		h.velocity = Vector3.ZERO
		h.posed = _pose
		h.anim.ease_from_here(0.30)
	var sh: RefCounted = h.anim.sheath
	var pi_: RefCounted = h.anim.pistol
	if was < GRABS and _do_t >= GRABS:
		if _doing == "sword":
			lair.sword.visible = false
			sh.sword.visible = true
			sh.mode = sh.HAND
			sh.out = sh.OUT
			main.sound.play("draw", null, -5.0, 0.9)
		else:
			lair.gun.visible = false
			pi_.gun.visible = true
			pi_.mode = pi_.HAND
			main.sound.play("holster")
	if was < GRABS + 0.45 and _do_t >= GRABS + 0.45:
		if _doing == "sword":
			sh.stow()
		else:
			pi_.stow()
	var home: bool = sh.mode == sh.LET_GO if _doing == "sword" else pi_.mode == pi_.LET_GO
	if _do_t > GRABS + 0.5 and home or _do_t > 4.0:
		if _doing == "sword":
			main.sound.play("sheathe", null, -3.0)
		took[_doing] = true
		_doing = ""
		_stand()


## He is his own man again.
func _stand() -> void:
	var h: Node3D = main.hero
	h.posed = Callable()
	h.model.transform = Transform3D(Basis(Vector3.UP, h.heading).scaled(h.model.scale), Vector3.ZERO)
	h.anim.ease_from_here(0.30)


const GRABS := 0.48 # seconds till his hand is on it

func _pose(delta: float) -> void:
	var h: Node3D = main.hero
	if _doing == "":
		return
	var k: float = h.model.scale.y
	var to := _thing(_doing)
	h.global_position = h.global_position.lerp(Vector3(to.x, h.global_position.y, to.z), 1.0 - exp(-delta * 7.0))
	h.heading = lerp_angle(h.heading, 0.0 if _doing != "holds" else -0.55 * (1.0 - smoothstep(LAYS - 0.2, LAYS + 0.8, _do_t)), 1.0 - exp(-delta * 9.0))
	h.model.global_transform = Transform3D(Basis(Vector3.UP, h.heading) * Basis.from_scale(Vector3.ONE * k), h.global_position)
	h.anim.watch = (lair.sword if _doing == "sword" else lair.gun).global_position if _do_t < GRABS + 0.2 else null
	if _doing == "holds":
		h.anim.watch = h.anim.sheath.sword.global_transform * Vector3(0, 0, 0.25)
	h.anim.ride(delta, self, k)


## (hero_anim.gd ride() asks for it: his whole body, in his own skeleton's space)
func lay(a: RefCounted, _k: float) -> void:
	var h: Node3D = main.hero
	a.mix(a.clips.ref_idle, fposmod(t, a.clips.ref_idle.len))
	if _doing == "holds":
		_holds(a)
		return
	var w := smoothstep(0.05, GRABS, _do_t) * (1.0 - smoothstep(GRABS + 0.05, GRABS + 0.55, _do_t))
	if w <= 0.0:
		return
	var right := _doing == "sword"
	var x := 1.0 if right else -1.0
	for b in ["Spine02", "Spine01", "Spine"]:
		a.over(b, Quaternion(Vector3.RIGHT, 0.13 * w) * Quaternion(Vector3.UP, x * 0.07 * w))
	a.over("neck", Quaternion(Vector3.RIGHT, 0.10 * w))
	var thing: Node3D = lair.sword if right else lair.gun
	var grip: Transform3D = a.sheath.grip if right else a.pistol.grip
	var to: Transform3D = h.model.global_transform.affine_inverse() * thing.global_transform * grip.affine_inverse()
	to.basis = to.basis.orthonormalized()
	if _do_t > GRABS: # up with it, toward him
		to.origin += Vector3(0, 0.16, -0.10) * smoothstep(GRABS, GRABS + 0.4, _do_t)
	a.arm_to("Right" if right else "Left", to, w, Vector3(-x * 0.8, -0.5, -0.3), 0.08 * w)


# ---------------------------------------------------------------- onto it, and out
func _start_leave() -> void:
	_black(0.0, 0.2)
	main.touch.use = ""
	hud.mark = null
	took = {"sword": true, "pistol": true}
	_laid_down()
	_doing = ""
	_bare(false)
	lair.sword.visible = false
	lair.gun.visible = false
	_stand()
	main.hero.anim.sheath.reset()
	main.hero.pistol.reset()
	var b: Node3D = main.bike
	b.park(Lair.AT + Lair.BIKE, Lair.BIKE_YAW)
	b.on = 0.0
	b.planted = 1.0
	b.hang = 0.25
	b.kick = 0.0
	b.close = 1.0
	b.watch = null
	b.mount(main.hero)
	main.hero.anim._fade = 0.0
	ear.want.lair_clocks = 0.5
	_shots = [
		[2.3, Vector3(-0.05, 1.36, -2.15), Vector3(1.85, 1.02, -0.25), 47.0, Vector3(0.25, 1.26, -2.45), Vector3(1.98, 0.98, -0.30), 43.0],
		[1.7, Vector3(2.62, 0.62, -3.20), Vector3(2.02, 0.92, -0.3), 40.0, Vector3(2.55, 0.70, -2.90), Vector3(2.02, 0.96, -0.3), 38.0],
		[2.9, Vector3(0.95, 1.50, 2.10), Vector3(2.0, 0.95, -4.0), 52.0, Vector3(1.05, 1.42, 1.60), Vector3(1.98, 0.95, -6.0), 50.0],
	]


func _on_leave(delta: float) -> void:
	var b: Node3D = main.bike
	b.on = smoothstep(0.0, 1.0, clampf((t - 0.15) / 1.55, 0.0, 1.0)) if t < 1.7 else 1.0
	b.kick = clampf((t - 1.85) / 0.45, 0.0, 1.0) if t < 2.3 else 0.0
	b.down = 1.0 - smoothstep(1.95, 2.25, t)
	b.lean = Bike.LEAN_STAND * (1.0 - smoothstep(1.7, 2.1, t))
	b.steer = 0.30 * (1.0 - smoothstep(1.5, 2.2, t))
	b.lit = 1.0 if t > 2.95 else 0.0
	b.shake = 1.0 if t > 2.7 else 0.0
	b.watch = Lair.AT + (Vector3(2.0, 0.9, -1.2) if t < 2.6 else Vector3(1.6, 1.2, -7.0))
	if _at(0.35, "cloth"): main.sound.play("cloth", null, -4.0)
	if _at(2.0, "stand"): ear.play("bike_stand")
	if _at(2.45, "start"): ear.play("bike_start")
	if _at(2.95, "lamp"): ear.play("bike_switch")
	if _at(3.7, "door"): ear.play("lair_door")
	if _at(4.3, "say"): _tell(5)
	lair.open = smoothstep(3.75, 5.3, t)
	if t > 3.2:
		ear.engine(true, clampf(b.speed / 40.0, 0.0, 1.0))
	if t > 4.9:
		b.speed = minf(b.speed + delta * 4.6, 12.0)
		b.planted = 1.0 - smoothstep(5.0, 5.5, t)
		b.hang = lerpf(0.25, 0.6, smoothstep(5.0, 6.5, t))
		b.global_position += b.ahead() * b.speed * delta
		b.global_position.y = lair.ramp(b.global_position.z - Lair.AT.z)
		b.pitch = lair.slope(b.global_position.z - Lair.AT.z)
	b.go(delta)
	if t > _long() - 0.18:
		_black(1.0, 0.16)
	if t >= _long():
		_next()


# ---------------------------------------------------------------- the ride
func _on_the_road(m: float, speed: float) -> void:
	if lair != null:
		_close_lair()
	var b: Node3D = main.bike
	_doing = ""
	ride.visible = true
	ride.light()
	if not ride.going or b.hero == null:
		main.hero.posed = Callable()
		main.hero.anim.sheath.reset()
		main.hero.pistol.reset()
		b.on = 1.0
		b.planted = 0.0
		b.kick = 0.0
		b.down = 0.0
		b.lit = 1.0
		b.shake = 1.0
		b.pitch = 0.0
		b.watch = null
		b.mount(main.hero)
		main.hero.anim._fade = 0.0
	if not ride.going or m > ride.s:
		ride.start(m, -1.65, speed)
		ride.auto = false
	ear.want.lair_clocks = 0.0
	ear.want.ride_music = 1.0
	eye.current = true


func _playing(m := 0.0, speed := 16.0) -> void:
	film = false
	_black(0.0, 0.35)
	_on_the_road(m, speed)
	ride.auto = false
	ride.behind_him = false
	ride.hold = -1.0
	ride._safe = 1.0
	main.bike.watch = null
	ride.eye_shift = ride.x * 0.8
	ride.chase(eye, 0.0)


## So near to one that it carries him along: faster for a moment (ride.gd), and one after the other counts.
func _near_miss(at: Vector3) -> void:
	hud.shout("CLOSE!" if ride.row < 2 else "CLOSE!  X%d" % ride.row, _hand(at))
	main.sound.play("swing_heavy", null, 1.0, minf(0.58 + 0.07 * ride.row, 0.95))


func _wrenched(at: Vector3, _hard: float) -> void:
	hud.shout("LOOK OUT!", _hand(at))
	ear.play("bump")
	main.sound.play("brakes", at, 0.0)
	main.effects.spark(main.bike.at(Vector3(0.45 * -_hand(at), 0.5, 0.2)), Vector3.UP, main.bike.ahead())


## Which side of the picture that is on: -1 left, 1 right.
func _hand(at: Vector3) -> float:
	return -signf((main.bike.global_transform.affine_inverse() * at).x)


func _steers(delta: float) -> void:
	var stick: Vector2 = main.told_stick
	ride.steer = clampf(-stick.x * 1.15, -1.0, 1.0)
	ride.gas = clampf(maxf(stick.y if absf(stick.y) > 0.45 else 0.0, 1.0 if main.told_run else 0.0) if stick.y > -0.45 else stick.y, -1.0, 1.0)
	if absf(stick.x) > 0.3:
		_steered = true
	if ride.gas > 0.5:
		_sped = true
	_rides(delta)
	ride.chase(eye, delta)
	if not _steered:
		hud.ask(Controls.say("Steer with your left thumb", "Steer: {left} {right}") if t < 9.0 else "")
		main.touch.show_me = "stick" if t < 9.0 else ""
		if Controls.last == "pad":
			hud.ask("Steer: left stick" if t < 9.0 else "")
	elif not _sped:
		_told_steer += delta
		hud.ask(Controls.say("Hold FAST", "Hold {sprint}: faster") if _told_steer < 6.0 and _told_steer > 0.8 else "")
		main.touch.show_me = "run" if _told_steer < 6.0 and _told_steer > 0.8 else ""
	else:
		hud.ask("")
		main.touch.show_me = ""


func _rides(delta: float) -> void:
	ride.tick(delta)
	ear.engine(true, clampf(ride.v / Ride.FAST, 0.0, 1.3))
	if ride.s > PEOPLE_FROM and not _people:
		_put_people()
	if _people:
		_look_round()


var _people := false
const FROM_AFAR := 125.0 # metres at which one begins to see them

## They turn to him as he comes by, head first. The three he comes to next are there, no more at once, and none far behind him.
func _look_round() -> void:
	var there := 0
	var looks := false # (and he at them)
	for q in [["w0", HERS, HER_AT]] + OTHERS:
		var v: Node3D = main._who(q[0])
		var away: float = q[1] - ride.s
		v.visible = away > (-30.0 if film and _shot < 3 else -14.0) and away < FROM_AFAR and there < 3
		there += 1 if v.visible else 0
		v.looks_to = main.hero.global_position + Vector3.UP * 1.45
		_lit(v, smoothstep(48.0, 14.0, away)) # (his headlamp finds them)
		if not film and away > 0.0 and away < 30.0 and not looks:
			looks = true
			main.bike.watch = v.global_position + Vector3.UP * 1.6
		if away < 45.0:
			var to: Vector3 = main.hero.global_position - v.global_position
			v.home_yaw = atan2(to.x, to.z)
	if not film and not looks:
		main.bike.watch = null


func _lit(v: Node3D, much: float) -> void:
	v.mat.set_shader_parameter("gain", 1.25 + 0.85 * much)

## The first of them, who stand by the road and look.
func _put_people() -> void:
	_people = true
	main.pack.on = false
	for q in [["w0", HERS, HER_AT]] + OTHERS:
		var v: Node3D = main._who(q[0])
		var at: Transform3D = ride.place(q[1], q[2], PAVEMENT)
		v.home = at.origin
		var to: Vector3 = ride.place(q[1] - 16.0, 0.0).origin - at.origin
		v.home_yaw = atan2(to.x, to.z)
		v.reset()
		v.shape.disabled = true


const PAVEMENT := 0.16

func _start_out() -> void:
	_people = false
	ride.going = false
	_playing(0.0, 15.0)


func _on_out(delta: float) -> void:
	_steers(delta)
	if ride.s > 295.0 and not ear.speaking() and _at(0.0, "six"):
		_tell(6)
	if ride.s >= Ride.BRIDGE[0] + 4.0:
		_next()


func _beside() -> Transform3D: # (of the road, not of him: it does not shiver with him)
	return Transform3D(Basis(Vector3.UP, ride.yaw_at(ride.s)), main.bike.global_position)


func _filmed(m: float, fast: float) -> void:
	_on_the_road(m, fast)
	ride.auto = true
	ride.hold = fast
	hud.ask("")


## The bridge: they all come toward him.
func _start_bridge() -> void:
	_black(0.0, 0.2)
	_filmed(Ride.BRIDGE[0] + 4.0, 17.0)
	ride.behind_him = true
	_shots = [
		[2.7, Vector3(-0.02, 0.50, 2.35), Vector3(0.98, 1.12, 0.0), 50.0, Vector3(-0.10, 0.58, 2.75), Vector3(1.02, 1.20, 0.0), 48.0, _beside],
		[2.5, Vector3(1.05, 1.95, -5.6), Vector3(0.55, 1.35, 6.0), 40.0, Vector3(0.95, 2.35, -6.6), Vector3(0.45, 1.75, 6.0), 42.0, _beside],
	]


func _on_bridge(delta: float) -> void:
	ride.behind_him = t < _shots[0][0]
	_rides(delta)
	if _at(0.45, "seven"): _tell(7)
	if t >= _long():
		_next()


func _start_over() -> void:
	_playing(Ride.BRIDGE[0] + 84.0, 18.0)


func _on_over(delta: float) -> void:
	_steers(delta)
	if ride.s >= HERS - 36.0:
		_next()


## No car beside him, where the camera goes. (Only where one picture gives way to another: nobody sees them go.)
func _make_room() -> void:
	ride.cars = ride.cars.filter(func(c): return c.s < ride.s - 14.0 or c.s > ride.s + 70.0)


## She stands by the road under a lamp, and smiles.
func _start_her() -> void:
	_black(0.0, 0.2)
	_filmed(HERS - 36.0, 15.0)
	_make_room()
	if not _people:
		_put_people()
	var her: Node3D = main._women[0]
	var face := func() -> Transform3D:
		var f: Vector3 = her.model.global_transform * (her.anim.bone_at("Head").origin as Vector3) + Vector3.UP * 0.045
		return Transform3D(Basis(Vector3.UP, ride.yaw_at(HERS)), f)
	_shots = [
		[1.35, Vector3(1.6, 1.50, -3.4), Vector3(-2.75, 1.20, 10.0), 30.0, Vector3(2.2, 1.50, -3.2), Vector3(-4.5, 1.20, 10.0), 29.0, _beside],
		[2.0, Vector3(1.05, -0.04, -1.25), Vector3(-0.02, -0.03, 0.0), 29.0, Vector3(1.05, -0.04, -0.75), Vector3(-0.02, -0.03, 0.0), 27.0, face],
		[1.5, Vector3(-0.85, 1.32, 1.75), Vector3(0.12, 1.25, 0.0), 40.0, Vector3(-0.95, 1.36, 1.95), Vector3(0.12, 1.25, 0.0), 38.0, _beside],
		# and there are more of them: they turn as he goes by
		[2.3, Vector3(2.7, 1.42, 1.5), Vector3(-2.0, 1.22, -0.6), 37.0, Vector3(2.6, 1.42, 1.7), Vector3(-2.0, 1.22, -0.4), 37.0, _beside],
	]


func _on_her(delta: float) -> void:
	ride.hold = 15.0 if t < 1.35 else 8.5 if t < 3.35 else 14.0 if t < 4.6 else 8.5
	_rides(delta)
	if _at(0.35, "eight"): _tell(8)
	if _at(4.84, "room"):
		_make_room()
	if _at(4.95, "nine"): _tell(9)
	var her: Node3D = main._women[0]
	main.bike.watch = her.global_position + Vector3.UP * 1.6 if t < 4.3 else (main._women[1].global_position + Vector3.UP * 1.6 if t > 4.9 and t < 6.4 else null)
	if t >= _long():
		_next()


func _start_city() -> void:
	_playing(HERS + 20.0, 15.0)


func _on_city(delta: float) -> void:
	_steers(delta)
	if not ear.lines.has(9) and _at(0.7, "nine"): _tell(9)
	if ride.s >= Ride.TURN - 42.0:
		_next()


# ---------------------------------------------------------------- Merrow Street
const IN := Vector3(2.4, 0, -116.0) # out of the haze at its near end
const COMES := 11.5 # m/s
const STOPS := 15.0 # metres before he stands he begins to brake
const CORNER := 1.55 # seconds

func _start_come() -> void:
	_black(0.0, 0.2)
	_filmed(Ride.TURN - 25.0, 14.0)
	ride.stay_clear.append([Ride.TURN - 90.0, Ride.TURN + 60.0])
	ride.cars = ride.cars.filter(func(c): return c.s < Ride.TURN - 60.0)
	var from: Transform3D = ride.place(Ride.TURN - 3.0, 4.2)
	_shots = [[CORNER, Vector3(0, 0.75, 0), Vector3(-3.0, 1.0, -16.0), 38.0, Vector3(0, 0.80, 0), Vector3(-5.6, 0.9, -5.0), 46.0, func(): return from]]


func _on_come(delta: float) -> void:
	if _at(0.35, "ten"): _tell(10)
	if not on_street:
		_rides(delta)
		var him: Vector3 = (_shots[0][7].call() as Transform3D).affine_inverse() * main.bike.at(Vector3(0, 0.95, 0))
		_shots[0][2] = him
		_shots[0][5] = him
		if t >= CORNER:
			_into_the_street()
		return
	_along += maxf(main.bike.speed, 0.0) * delta
	_parks(delta)


var _along := 0.0
var _length := 0.0
var _c := 0.0 # seconds on Merrow Street
var _halt := -1.0 # and since he stands

func _into_the_street() -> void:
	on_street = true
	_close_ride()
	for v in main._men + main._women:
		v.leave()
		v.visible = true
		_lit(v, 0.0)
	_people = false
	main.street.visible = true
	_along = 10.0
	_c = 0.0
	_halt = -1.0
	_length = 0.0
	var was := _path(0.0)
	for i in 60:
		var p := _path((i + 1) / 60.0)
		_length += was.distance_to(p)
		was = p
	var b: Node3D = main.bike
	b.speed = COMES
	b.watch = null
	ear.want.ride_music = 0.0
	_shots = [[99.0, Vector3(9.30, 1.25, -79.2), Vector3(0, 0.95, 0), 40.0, Vector3(9.30, 1.25, -79.2), Vector3(0, 0.95, 0), 40.0, func(): return Transform3D()]]
	_parks(0.0)


## Straight down the street and over to the left kerb.
func _path(k: float) -> Vector3:
	var a := IN
	var d: Vector3 = Bike.PARK
	var far := Vector3(sin(Bike.PARK_YAW), 0, cos(Bike.PARK_YAW)) * 9.0
	return a.bezier_interpolate(a + Vector3(0, 0, 14.0), d - far, d, k)


func _parks(delta: float) -> void:
	_c += delta
	var b: Node3D = main.bike
	var left := _length - _along
	b.speed = COMES if left > STOPS else maxf(COMES * sqrt(clampf(left / STOPS, 0.0, 1.0)), 0.0)
	if _halt < 0.0 and left < 0.03:
		_halt = 0.0
	if _halt < 0.0:
		var k := clampf(_along / _length, 0.0, 1.0) # (near enough to even along it)
		var p := _path(k)
		var q := _path(minf(k + 0.01, 1.0)) - _path(maxf(k - 0.01, 0.0))
		b.global_position = p
		var yaw := atan2(q.x, q.z)
		var bend := wrapf(yaw - b.yaw, -PI, PI) / maxf(delta, 0.001) if delta > 0.0 else 0.0
		b.yaw = yaw
		b.lean = lerpf(b.lean, clampf(bend * b.speed / 9.8, -0.4, 0.4), 1.0 - exp(-delta * 6.0)) if delta > 0.0 else 0.0
		b.steer = clampf(bend * 0.2, -0.3, 0.3)
		b.pitch = -0.02 * smoothstep(STOPS, STOPS * 0.6, left)
		b.hang = lerpf(0.5, 0.2, smoothstep(STOPS, 0.0, left))
		b.planted = smoothstep(1.6, 0.25, left)
		ear.engine(true, b.speed / 28.0)
		if left < STOPS * 0.75 and not _marks.has("stop"):
			_marks["stop"] = true
			ear.play("bike_stop")
	else:
		_halt += delta
		var h := _halt
		b.speed = 0.0
		b.pitch = 0.0
		b.global_position = Bike.PARK
		b.yaw = Bike.PARK_YAW
		b.kick = clampf((h - 0.35) / 0.45, 0.0, 1.0) if h < 0.8 else 0.0
		b.down = smoothstep(0.45, 0.75, h)
		b.lean = lerpf(b.lean, Bike.LEAN_STAND * smoothstep(0.6, 0.95, h), 1.0 - exp(-delta * 14.0))
		b.steer = lerpf(b.steer, 0.30 * smoothstep(0.7, 1.2, h), 1.0 - exp(-delta * 8.0))
		b.shake = 1.0 if h < 0.35 else 0.0
		ear.engine(h < 0.35, 0.0)
		if h > 0.35 and not _marks.has("off"):
			_marks["off"] = true
			ear.play("bike_switch")
		if h > 0.5 and not _marks.has("down"):
			_marks["down"] = true
			ear.play("bike_stand")
		b.lit = 1.0 if h < 0.35 else 0.0
		b.on = 1.0 - smoothstep(0.0, 1.0, clampf((h - 0.95) / 1.45, 0.0, 1.0))
	b.go(delta)
	# the camera by the kerb: he comes up to it out of the haze
	var him: Vector3 = b.global_position + Vector3.UP * 0.95
	_shots[0][2] = him
	_shots[0][5] = him
	var d: float = eye.global_position.distance_to(him)
	_shots[0][3] = clampf(rad_to_deg(2.0 * atan(1.38 / maxf(d, 0.1))), 24.0, 41.0)
	_shots[0][6] = _shots[0][3]
	if _halt > 2.5:
		_join()


## From here it is the player's: he stands beside it, and the street goes on with him.
func _join() -> void:
	done[part] = "through"
	remember()
	main.bike.dismount()
	var keep := [hud, ear]
	hud.film = false
	hud.ask("")
	ear.engine(false, 0.0)
	hud = null
	ear = null
	stop()
	main.begin("street", 0, "men", true)
	_tail = keep
	_tail[0].say(LINES[11], _tail[1].say(11) + 0.4)


## The last line, over the first steps.
func after(delta: float) -> void:
	if _tail.is_empty():
		return
	_tail[0].margins = Settings.safe_margins()
	_tail[0].tick(delta)
	_tail[1].tick(delta)
	if not _tail[1].speaking() and _tail[0].told == "":
		for n in _tail:
			n.queue_free()
		_tail = []


func _exit_tree() -> void:
	main = null
