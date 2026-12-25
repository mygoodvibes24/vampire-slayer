extends Node
## Inside The Lantern (docs/STORY.md): Dominic comes in through the hall, the curtain parts, he crosses the dance floor
## under everybody's eyes, and there it breaks out. When the last of them is down the staff door is the way on.
## door_fight.gd leads here (`next`), or Pause does. The rooms are club.gd, his fights main.gd runs as it does the street's.
##
## `next`: what follows behind the staff door. Empty, it is the card.

const Club = preload("res://scripts/club.gd")
const Hud = preload("res://scripts/opening_hud.gd")
const Pointer = preload("res://scripts/door_pointer.gd")

signal entered # he is through the staff door

enum { OFF, DARK, HALL, LOOK, CROSS, FIGHT, BREATH, WAY, DONE }

const NAMES := ["off", "dark", "hall", "look", "cross", "fight", "breath", "way", "done"]
const BLACK := 0.4 # seconds
const PARTS_AT := 3.4 # metres from the curtain: it draws open for him
const THROUGH := 1.3 # and here he is through it
const LOOKS := 1.6 # seconds one sees the whole room
const ARRIVES := Vector3(0, 0, 2.6) # where he stands in that picture, and goes on from
const NEAR := 1.8 # metres from the middle of the floor: now they have him
const AGAIN := 9.0 # seconds, and he is told again where to go
const FROM := Vector3(0, 0, 13.4) # where a fight on the floor begins, facing the stage
const WON := 1.4 # seconds after the last of them
## Who, and where they step out: [x, z] from the middle of the floor.
const WAVES := [
	{"who": ["m0", "m2", "w1"], "at": [[-6.4, 1.2], [6.2, -1.6], [1.0, 6.6]], "say": "They step out of the crowd. Three sides"},
]
const BOOK := "Last names only. All crossed out."

var main: Node
var rooms: Club
var part := OFF
var wave := 0
var tries := 0
var next := Callable()
var hud: Hud
var pointer: Pointer
var told := {} # what he was told, and how often (the checks read it)
var _t := 0.0
var _say_in := 0.0
var _eye: Camera3D
var _won := -1.0
var _curtain := 0.0
var _staff := 0.0


func setup(m: Node) -> void:
	name = "ClubFight"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	main = m
	_eye = Camera3D.new()
	_eye.near = 0.08
	_eye.far = 200.0
	add_child(_eye)
	hud = Hud.new()
	main.hud.add_child(hud)
	main.hud.move_child(hud, main.touch.get_index()) # (under the thumb's buttons)
	hud.visible = false
	pointer = Pointer.new()
	pointer.main = main
	pointer.visible = false
	main.hud.add_child(pointer)


func on() -> bool:
	return part != OFF


## The rooms, when they are first needed; they stay.
func build() -> void:
	if rooms != null:
		return
	rooms = Club.new()
	main.add_child(rooms)
	rooms.build()


## He comes in from the street: in the hall, the doors shut behind him.
func begin() -> void:
	build()
	tries = 0
	wave = 0
	told.clear()
	_enter()
	part = DARK
	_t = 0.0
	_curtain = 0.0
	_staff = 0.0
	rooms.draw_curtain(0.0)
	rooms.open_staff(0.0)
	rooms.close_ring(false)
	hud.black = 1.0
	hud.visible = true
	main.hero.place(Club.out(Club.DOORS), 0.0)
	main.hero.bandages = main.hero.BANDAGES
	main.hero.peace = true
	main.cam.snap_behind(0.0)
	main._say("", 0.0)
	main._layout()


## The street and all that belongs to it is away, and the rooms are there.
func _enter() -> void:
	main.go(rooms)
	main.traffic.fight = null
	main.traffic.clear()
	main.traffic.folk = []
	main.bike.visible = false
	main.sound._in = true
	_nobody()
	main.hero.collision_mask |= Club.RAILS
	for v in main._men + main._women:
		v.walks_into = 15 | Club.RAILS
		v.collision_mask = v.walks_into


func _nobody() -> void:
	for v in main._men + main._women:
		v.leave()
	main.vampires = []
	main.folk = []
	main.hero.folk = []
	main.pack.folk = []
	main.pack.on = false
	main.bars.folk = []


func stop() -> void:
	if part == OFF:
		return
	part = OFF
	_end_look()
	hud.visible = false
	hud.black = 0.0
	pointer.on = false
	main.hero.peace = false
	main.hero.collision_mask &= ~Club.RAILS
	for v in main._men + main._women:
		v.leave()
		v.walks_into = 15
		v.collision_mask = 15
	main.bike.visible = true
	main.sound._in = false
	main.go(main.street)


## Struck down: the wave he was in, on the floor.
func again() -> void:
	tries += 1
	_wave(wave)


# ---------------------------------------------------------------- the way in
func _tell(s: String, secs := 4.0) -> void:
	_say_in = AGAIN
	told[s] = told.get(s, 0) + 1
	main._say(s, secs)


## What he is to do now, over and over till he does it.
func _errand(s: String, delta: float) -> void:
	_say_in -= delta
	if _say_in <= 0.0 and not main.hero.dead():
		_tell(s)


func _look_in() -> void:
	part = LOOK
	_t = 0.0
	_curtain = 1.0
	rooms.draw_curtain(1.0)
	main.hero.attack_clear()
	main.hero.place(Club.out(ARRIVES), 0.0)
	main._say("", 0.0)
	main.toast.modulate.a = 0.0
	for c in [main.hero_hud, main.gun_hud, main.bars]:
		c.visible = false
	hud.say("", 0.0) # (the guest book is behind him)
	hud.film = true
	_eye.current = true
	_eye.fov = 52.0
	main._layout()


func _end_look() -> void:
	hud.film = false
	hud.bars = 0.0
	if _eye.current:
		main.cam.current = true
	for c in [main.hero_hud, main.gun_hud, main.bars]:
		c.visible = true
	main._layout()


func _cross() -> void:
	part = CROSS # (first: the buttons come back only when nothing is `cutting`)
	_end_look()
	_say_in = 0.3
	pointer.place = Club.out(Club.MIDDLE + Vector3.UP * 1.2)
	main.cam.snap_behind(0.0)


func cutting() -> bool:
	return part == LOOK


func skip() -> void:
	if part == LOOK and _t > 0.4:
		_t = LOOKS


# ---------------------------------------------------------------- the fight
func _wave(n: int) -> void:
	part = FIGHT
	wave = n
	_won = -1.0
	var h: Node3D = main.hero
	h.peace = false
	h.place(Club.out(FROM), 0.0)
	h.bandages = h.BANDAGES
	h.anim.sheath.draw()
	rooms.show_hall(false)
	rooms.close_ring(true)
	_line_up(WAVES[n])
	main._press_on(WAVES[n].who.size(), main.STREET[WAVES[n].who.size()])
	main.hero_hud.reset()
	main.cam.snap_behind(0.0)
	main._say(WAVES[n].say, 2.6)
	_say_in = AGAIN


## Those of it at their places, awake, their faces to him.
func _line_up(w: Dictionary) -> void:
	for v in main.vampires:
		v.leave()
	var lot: Array = w.who.map(main._who)
	main.vampires = lot
	for o in [main, main.pack, main.hero, main.bars]:
		o.folk = lot
	main.pack.on = true
	for i in lot.size():
		var v: Node3D = lot[i]
		var at: Vector3 = Club.out(Club.MIDDLE + Vector3(w.at[i][0], 0, w.at[i][1]))
		var to: Vector3 = main.hero.global_position - at
		v.home = at
		v.home_yaw = atan2(to.x, to.z)
		v.reset()
		v.mind.rouse(0.5 + 0.5 * i)


func _fighting(delta: float) -> void:
	if main.hero.dead() or main.vampires.any(func(v): return v.alive()):
		return
	_won = maxf(_won, 0.0) + delta
	if _won > WON:
		_way_on()


## They are done. The lamp over the staff door turns green.
func _way_on() -> void:
	part = WAY
	_t = 0.0
	_say_in = 0.0
	main.pack.on = false
	rooms.close_ring(false)
	rooms.show_hall(true)
	pointer.place = Club.out(Club.Plan.STAFF + Vector3(0, 2.0, 0))


# ---------------------------------------------------------------- every frame (story.gd)
func tick(delta: float) -> void:
	_t += delta
	var h: Node3D = main.hero
	var p := Club.within(h.global_position)
	pointer.on = part in [CROSS, WAY]
	hud.margins = Settings.safe_margins()
	hud.tick(delta)
	if part not in [DARK, OFF]:
		hud.black = move_toward(hud.black, 0.0, delta / 0.35)
	rooms.draw_curtain(move_toward(rooms.open, _curtain, delta / 0.9))
	rooms.open_staff(move_toward(rooms.staff_open, _staff, delta / 0.5))
	match part:
		DARK:
			if _t > BLACK:
				part = HALL
				_say_in = 1.2
		HALL:
			_errand("Go on in. Through the curtain", delta)
			if Vector2(p.x - Club.Plan.BOOK.x, p.z - Club.Plan.BOOK.z).length() < 1.7 and not told.has(BOOK):
				told[BOOK] = 1
				hud.say(BOOK, 3.4)
			_curtain = 1.0 if p.z > -PARTS_AT else 0.0
			if p.z > -THROUGH and rooms.open > 0.6:
				_look_in()
		LOOK:
			_eye.global_position = Club.out(Vector3(-0.10, 1.95, -0.9 + 0.25 * _t))
			_eye.look_at(Club.out(Vector3(0.0, 2.15, 14.0)))
			if _t >= LOOKS:
				_cross()
		CROSS:
			_errand("Go on. Across the floor", delta)
			if Vector2(p.x - Club.MIDDLE.x, p.z - Club.MIDDLE.z).length() < NEAR and h.state == h.MOVE and not h.leap.air:
				_wave(0)
		FIGHT:
			_fighting(delta)
		WAY:
			_errand("After her. The staff door", delta)
			_staff = 1.0 if (p - Club.Plan.STAFF).length() < 3.0 else 0.0
			if absf(p.x - Club.Plan.STAFF.x) < 0.6 and p.z > Club.Plan.STAFF.z - 0.75 and rooms.staff_open > 0.6:
				_through()


func _through() -> void:
	part = DONE
	pointer.on = false
	main._say("", 0.0)
	entered.emit()
	if next.is_valid():
		next.call()
	else:
		main.story._end("BEHIND THE STAFF DOOR")
