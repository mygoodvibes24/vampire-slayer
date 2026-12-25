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
const ARRIVES := Vector3(0, 0, 4.4) # where he stands in that picture, and goes on from
const NEAR := 0.8 # metres from the middle of the floor: now they have him
const AGAIN := 9.0 # seconds, and he is told again where to go
const FROM := Vector3(0, 0, 11.4) # where a fight on the floor begins, facing the stage
const WON := 1.4 # seconds after the last of them
const BREATHER := 5.0 # seconds without anybody, at the least
const BOX := Vector3(10.02, 1.1, 4.5) # the bandages, on the near end of the bar
const REACHES := 1.7 # metres from it
## A fight here. `who`; where each comes from, seen from him: [degrees to the left of where the camera looks, metres, how].
##   "steps"  out of the crowd: there from the beginning
##   "behind" the same, but later: `after` seconds, or once he has struck, with a hiss, and the camera comes round to him
##   "table"  over the table that is nearest to that side
## `more`: then one more from the stage whenever no more than two are left, one after the other. `press`: main.gd PRESS.
const WAVES := [
	{"who": ["m0", "w1", "m2"], "from": [[30.0, 5.6, "steps"], [-15.0, 5.8, "steps"], [118.0, 5.4, "behind"]], "after": 3.0, "more": ["m4"], "press": [2, 0.65, 1.06], "say": "They step out of the crowd"},
	{"who": ["m1", "w2", "m3", "w3"], "from": [[42.0, 0.0, "table"], [-42.0, 0.0, "table"], [125.0, 5.6, "behind"], [-128.0, 5.6, "behind"]], "after": 4.0, "more": ["w4", "m5", "w5", "w6"], "press": [2, 0.55, 1.08], "say": "Over the tables"},
]
const BOOK := "Last names only. All crossed out."

var main: Node
var rooms: Club
var part := OFF
var wave := 0
var tries := 0
var falls := [0, 0] # how often he was struck down in each fight
var _told_kick := false
var next := Callable()
var hud: Hud
var pointer: Pointer
var told := {} # what he was told, and how often (the checks read it)
var _t := 0.0
var _say_in := 0.0
var _eye: Camera3D
var _won := -1.0
var _late: Array = [] # those still to come: [who, degrees, metres, seconds]
var _more: Array = [] # and those who come when the others grow few
var guests := {} # four who are only here
var _more_at := 0.0
var _hit := false # he has struck somebody
var _rested := false # he has the bandages
var _box: Node3D
var _curtain := 0.0
var _staff := 0.0
var _seen := 0 # pictures of the room behind the black
var _beat := 0 # of the crossing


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
	main.hero.struck.connect(func(_w, _a, _b, _c): _hit = true)
	main.hero.shot.connect(func(_a, _b, w, _d, _e): _hit = _hit or w != null)


func on() -> bool:
	return part != OFF


## The rooms, when they are first needed; they stay.
func build() -> void:
	if rooms != null:
		return
	rooms = Club.new()
	main.add_child(rooms)
	rooms.build()
	rooms.broke.connect(_broke)
	for n in ["m4", "m5", "w5", "w6"]:
		var man: bool = n[0] == "m"
		var v: Node3D = main._one(("Man" if man else "Woman") + n[1], "man" if man else "woman", int(n[1]))
		v.pack = main.pack
		v.mind.pack = main.pack
		v.leave()
		guests[n] = v
	_box = main.story.first_aid_box()
	_box.position = BOX
	_box.visible = false
	rooms.add_child(_box)


func _who(n: String) -> Node3D:
	return guests[n] if guests.has(n) else main._who(n)


func _all() -> Array:
	return main._men + main._women + guests.values()


## He comes in from the street: in the hall, the doors shut behind him.
func begin() -> void:
	build()
	tries = 0
	falls = [0, 0]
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
	rooms.mend()
	rooms.crowd.reset()
	rooms.dim_to = 1.0
	_rested = false
	_box.visible = false
	hud.black = 1.0
	hud.visible = true
	main.hero.place(Club.out(Club.DOORS), 0.0)
	main.hero.bandages = main.hero.BANDAGES
	main.hero.peace = true
	main.hero.stroll = false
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
	rooms.light(_inks())
	for v in _all():
		v.walks_into = 15 | Club.RAILS
		v.collision_mask = v.walks_into


func _inks() -> Array:
	var l: Array = main.hero.mats + [main.hero.anim.pistol.mat]
	for v in _all():
		l += [v.mat, v.burn_mat]
	return l


func _nobody() -> void:
	for v in _all():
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
	_late = []
	_more = []
	main.hero.peace = false
	main.hero.stroll = false
	main.story.running = false
	main.hero.collision_mask &= ~Club.RAILS
	for v in _all():
		v.leave()
		v.walks_into = 15
		v.collision_mask = 15
	main.bike.visible = true
	main.sound._in = false
	rooms.light(_inks(), false)
	main.go(main.street)


## Struck down: the wave he was in, on the floor.
func again() -> void:
	tries += 1
	falls[wave] += 1
	rooms.mend()
	_wave(wave, true)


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
	rooms.close_up = true
	_eye.current = true
	_eye.fov = 40.0
	main._layout()


func _end_look() -> void:
	if rooms != null:
		rooms.close_up = false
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
	main.hero.stroll = true
	_beat = 0
	pointer.sign = ""
	_say_in = 0.3
	pointer.place = Club.out(Club.MIDDLE + Vector3.UP * 1.2)
	main.cam.snap_behind(0.0)


## Three things happen on his way: those beside him stop and turn; then all of them; then they close it behind him.
func _they_see(p: Vector3) -> void:
	if _beat == 0 and p.z > ARRIVES.z + 0.7:
		_beat = 1
		rooms.crowd.stop_near(p, 4.6)
	elif _beat == 1 and p.z > ARRIVES.z + 2.7:
		_beat = 2
		rooms.crowd.stop_near(p, 99.0)
		main.sound.play("crowd", Club.out(p + Vector3(0, 1.6, 3)), -4.0)
	elif _beat == 2 and p.z > ARRIVES.z + 5.2:
		_beat = 3
		rooms.crowd.close_behind(p)


func cutting() -> bool:
	return part == LOOK


func skip() -> void:
	if part == LOOK and _t > 0.4:
		_t = LOOKS


# ---------------------------------------------------------------- the fight
## The `n`-th fight begins. `placed`: he is put where it begins (lost, or from the scene); else it finds him where he is.
func _wave(n: int, placed := false) -> void:
	part = FIGHT
	wave = n
	_t = 0.0
	_won = -1.0
	_hit = false
	_more_at = 0.0
	var w: Dictionary = WAVES[n]
	var h: Node3D = main.hero
	h.peace = false
	h.stroll = false
	var in_here := Club.within(h.global_position)
	if placed or not Club.AREA.grow(-0.6).has_point(Vector2(in_here.x, in_here.z)):
		h.place(Club.out(FROM), 0.0)
		h.bandages = h.BANDAGES
		main.cam.snap_behind(0.0)
	h.calm = 0.0 # (or he puts it straight back)
	h.anim.sheath.draw()
	_box.visible = false
	main.story.running = true
	rooms.show_hall(false)
	rooms.close_ring(true)
	rooms.crowd.draw_back(not placed, Club.within(h.global_position))
	_curtain = 0.0 # (it falls shut behind him)
	rooms.dim_to = 0.65
	for v in main.vampires:
		v.leave()
	_folk([])
	_late = []
	_more = w.get("more", []).duplicate()
	main._press_on(w.who.size(), w.press)
	# (the same fight whichever way one came to it, from the doorman or from Pause, and for the first two tries; whoever
	# has fallen twice in it is not seen through any more, and is told what to do)
	var easy: bool = falls[n] >= 2
	main.pack.wise = 0.0 if easy else 1.0
	main.pack.mild = 0.8 if easy else 1.0
	main.pack.on = true
	for i in w.who.size():
		var f: Array = w.from[i]
		if f[2] == "behind":
			_late.append([w.who[i], f[0], f[1], w.after + 0.9 * _late.size()])
		else:
			_comes(w.who[i], f, 0.35 + 0.35 * i)
	main.hero_hud.reset()
	main._say(w.say, 2.4)
	_ring_off()
	if easy:
		_told_kick = falls[n] == 2


## No button is pointed out any more.
func _ring_off() -> void:
	main.touch.show_me = ""


func _folk(lot: Array) -> void:
	main.vampires = lot
	for o in [main, main.pack, main.hero, main.bars]:
		o.folk = lot


## The way the camera looks, turned `deg` to the left.
func _way(deg: float) -> Vector3:
	return (-main.cam.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, deg_to_rad(deg))


## One of them is there, his face to him, and wakes in `soon` seconds.
func _comes(n: String, f: Array, soon: float) -> void:
	var v: Node3D = _who(n)
	var h: Vector3 = main.hero.global_position
	var at: Vector3 = rooms.fit(h + _way(f[0]) * f[1])
	var over := Vector3.INF
	if f[2] == "table":
		var best := -2.0
		for i in rooms.whole.size():
			var t := (rooms.table_at(i) - h) * Vector3(1, 0, 1)
			var free: bool = not main.vampires.any(func(o): return o.global_position.distance_to(rooms.table_at(i)) < 3.0)
			if free and t.normalized().dot(_way(f[0])) > best:
				best = t.normalized().dot(_way(f[0]))
				var out := (rooms.table_at(i) - Club.out(Club.MIDDLE)) * Vector3(1, 0, 1)
				at = rooms.table_at(i) + out.normalized() * 1.25
				over = rooms.table_at(i) - out.normalized() * 1.9
	elif f[2] == "stage":
		at = Club.out(Vector3(clampf(Club.within(h).x, -3.0, 3.0), 0, Club.AREA.end.y - 0.5))
	at = main.pack.way.room_near(at) if over == Vector3.INF else at
	at.y = 0.0
	v.home = at
	v.home_yaw = atan2(h.x - at.x, h.z - at.z)
	v.reset()
	_folk(main.vampires + [v])
	if over != Vector3.INF:
		v.vault(over)
	v.mind.rouse(soon)


## Those who have waited in the crowd behind him.
func _late_ones() -> void:
	if _late.is_empty() or main.hero.dead() or (_t < _late[0][3] and not (_hit and _t > 1.2)):
		return
	if main.vampires.filter(func(v): return v.alive()).size() >= 4:
		return
	var l: Array = _late.pop_front()
	_hit = false
	for o in _late: # (never two at once)
		o[3] = maxf(o[3], _t + 1.2)
	_announced(l[0], [l[1], l[2], "behind"])


## He is heard, and the picture comes round to him.
func _announced(n: String, f: Array) -> void:
	_comes(n, f, 0.25)
	var v: Node3D = main.vampires[-1]
	main.sound.play("hiss", v.global_position + Vector3.UP * 1.6, 6.0, 0.95)
	main.cam.heed(v, true)


func _fighting(delta: float) -> void:
	if _told_kick and _t > 1.6: # (once, after his second fall: the one thing he has not tried)
		_told_kick = false
		main.story.again_cut()
	_late_ones()
	var live: Array = main.vampires.filter(func(v): return v.alive())
	main.story._hints(live, delta)
	if main.hero.dead():
		return
	if not _more.is_empty() and _late.is_empty() and live.size() <= 2 and _t > _more_at:
		_more_at = _t + 2.5
		_announced(_more.pop_front(), [0.0, 0.0, "stage"])
		main._say("Another one, from the stage", 2.4)
		return
	if not live.is_empty() or not _late.is_empty() or not _more.is_empty():
		return
	_won = maxf(_won, 0.0) + delta
	if _won > WON:
		main.story.running = false
		main.pack.on = false
		_ring_off()
		if wave + 1 < WAVES.size():
			_breathe()
		else:
			_way_on()


## The camera stands a little farther off while there are more of them.
func back() -> float:
	return 0.5 if part == FIGHT and not main.hero.aiming and main.vampires.filter(func(v): return v.alive()).size() >= 2 else 0.0


func _broke(at: Vector3) -> void:
	for i in 5:
		var a := TAU * i / 5.0 + randf()
		main.effects.throw(rooms.bits[i % 3], rooms.mat, Transform3D(Basis(Vector3(cos(a), 0, sin(a)), a), at), Vector3(cos(a) * 1.6, randf_range(1.5, 3.4), sin(a) * 1.6), 25.0)
	main.effects.spark(at, Vector3.UP, Vector3.DOWN)
	main.sound.play("fall", at, 4.0, 1.5)
	main.sound.play("case", at, 6.0, 0.7)


## Nobody, for a moment; and a box of bandages on the bar.
func _breathe() -> void:
	part = BREATH
	_t = 0.0
	_say_in = 0.0
	_rested = false
	rooms.close_ring(false)
	rooms.dim_to = 0.6
	_box.visible = true
	pointer.sign = "cross"
	pointer.place = Club.out(BOX)


func _breathing(delta: float) -> void:
	var p := Club.within(main.hero.global_position)
	if not _rested:
		if Vector2(p.x - BOX.x, p.z - BOX.z).length() < REACHES:
			_rested = true
			_box.visible = false
			main.hero.bandages = main.hero.BANDAGES
			main.hero.health = minf(main.hero.health + 40.0, main.hero.HEALTH)
			main.sound.play("cloth", Club.out(BOX), 4.0)
			_tell("Bandages. %s: put one on" % Controls.say("The cross, top left", "{heal}"), 3.0)
			_say_in = 3.4
			pointer.sign = ""
			pointer.place = Club.out(Club.MIDDLE + Vector3.UP * 1.2)
		else:
			_errand("Take a breath. There are bandages on the bar", delta)
	elif _t > BREATHER:
		_errand("Back to the floor. They are not done with you", delta)
	# (he need not fetch them: whoever stays on the floor has the next ones on him soon enough)
	if _t > (BREATHER if _rested else BREATHER * 2.6) and Club.AREA.grow(-1.2).has_point(Vector2(p.x, p.z)) and main.hero.binding < 0.0:
		_wave(wave + 1)


## They are done. The lamp over the staff door turns green.
func _way_on() -> void:
	part = WAY
	_t = 0.0
	_say_in = 0.0
	main.pack.on = false
	main.story.running = false
	rooms.close_ring(false)
	rooms.dim_to = 0.6
	rooms.mat.set_shader_parameter("staff_lamp", Vector3(0.20, 1.0, 0.35))
	rooms.show_hall(true)
	pointer.sign = "door"
	pointer.place = Club.out(Club.Plan.STAFF + Vector3(0, 2.0, 0))


# ---------------------------------------------------------------- every frame (story.gd)
func tick(delta: float) -> void:
	_t += delta
	var h: Node3D = main.hero
	var p := Club.within(h.global_position)
	pointer.on = part in [CROSS, WAY] or part == BREATH and (not _rested or _t > BREATHER)
	hud.margins = Settings.safe_margins()
	hud.tick(delta)
	if part not in [DARK, OFF]:
		hud.black = move_toward(hud.black, 0.0, delta / 0.35)
	rooms.inside = part >= LOOK
	rooms.draw_curtain(move_toward(rooms.open, _curtain, delta / 0.9))
	rooms.open_staff(move_toward(rooms.staff_open, _staff, delta / 0.5))
	match part:
		DARK:
			# every picture of the room once behind the black, before anybody sees it: nothing has to be made ready at the curtain
			if _seen < 4:
				_seen += 1
				_t = 0.0
				rooms.peep = _seen < 4
				var all := _all()
				for i in all.size(): # (they too, and their fire)
					if rooms.peep:
						all[i].global_position = Club.out(Vector3(i * 0.7 - 2.8, 0, 6.0))
						all[i].model.visible = true
						all[i]._wear(all[i].burn_mat if _seen == 2 else all[i].mat)
					else:
						all[i].leave()
				if rooms.peep:
					_eye.current = true
					_eye.fov = 70.0
					_eye.global_position = Club.out(Vector3(0.0, 1.9, 0.5))
					_eye.look_at(Club.out(Vector3(0.0, 2.35, 12.0)))
				else:
					_end_look()
			if _t > BLACK:
				part = HALL
				main._layout() # (the buttons)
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
			_eye.global_position = Club.out(Vector3(-0.10, 1.9, 0.0 + 0.2 * _t))
			_eye.look_at(Club.out(Vector3(0.0, 2.35, 12.0)))
			if _t >= LOOKS:
				_cross()
		CROSS:
			_errand("Go on. Across the floor", delta)
			_they_see(p)
			if Vector2(p.x - Club.MIDDLE.x, p.z - Club.MIDDLE.z).length() < NEAR and h.state == h.MOVE and not h.leap.air:
				_wave(0)
		FIGHT:
			_fighting(delta)
		BREATH:
			_breathing(delta)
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
