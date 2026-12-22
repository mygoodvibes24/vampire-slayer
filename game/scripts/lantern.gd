extends "res://scripts/mission.gd"
## The Lantern, chapter 2 of the Prologue (docs/CAMPAIGN.md): the Doorman at the club's door, the coat check, the big
## room full of dancers who turn round, and Vesper, who runs the place. The rooms are club.gd, the dancers crowd.gd.
##
## Checkpoints: 1 the Doorman; 2 he is ash, and Dominic is in; 3 the floor; 4 its last lot; 5 the floor is quiet.

const NIGHT := 1.0 # the lamps up to here are out (long_night.gd left them so)

var doorman: Node3D
var guard: Node3D
var vesper: Node3D
var men: Array = [] # the club's fledglings
var women: Array = []
var beat := ""
var list: Node3D # what the Doorman reads from
var kills := 0
var secs := 0.0
var wave := 0
var _quiet := 0.0
var _boss_t := 0.0
var _hall := 0


func setup(m: Node) -> void:
	name = "Lantern"
	NAME = "lantern"
	TITLE = "The Lantern"
	POINTS = 5
	vesper = m.vampire("Vesper", "waitress", Vector3(3, 0, 20), 0.0, 3, 180.0)
	guard = m.vampire("Guard", "doorman", Vector3(3, 0, 20), 0.0, 1, 120.0, true)
	for v in [vesper, guard]:
		v.pack = m.modes.practice.pack
		v.mind.pack = v.pack
	super(m)
	var by := {}
	for v in m.vampires:
		by[v.kind] = v
		v.fell.connect(func(_w):
			if _on():
				kills += 1)
	doorman = by.Doorman
	men = [by.Fledgling1, by.Fledgling4]
	women = [by.Fledgling2, by.Fledgling3, by.Fledgling5]
	list = thing([[Vector3(0.21, 0.30, 0.012), Vector3.ZERO, Color(0.16, 0.10, 0.06)], [Vector3(0.19, 0.26, 0.004), Vector3(0, -0.01, 0.008), Color(0.80, 0.77, 0.68)], [Vector3(0.09, 0.03, 0.02), Vector3(0, 0.14, 0.01), Color(0.5, 0.45, 0.3)]])
	add_child(list)
	list.visible = false


func _kept() -> Dictionary:
	return {"at": at, "going": true, "kills": kills, "secs": secs}


func begin(anew := false) -> void:
	var s = Settings.saves.get(NAME)
	kills = int(s.get("kills", 0)) if s is Dictionary and not anew else 0
	secs = float(s.get("secs", 0.0)) if s is Dictionary and not anew else 0.0
	_saw.clear()
	super(anew)
	Settings.saves[NAME] = _kept()
	Settings.save()
	straight = false


func end() -> void:
	super()
	_list_back()
	main.hero.model.visible = true
	Street.lamps()
	main.sound.music("", 1.0)


func _list_back() -> void:
	if doorman.armed == list:
		doorman.drop()
	if list.get_parent() != self:
		list.get_parent().remove_child(list)
		add_child(list)
	list.visible = false


func _door() -> Dictionary:
	return main.street.club_door


func _set_out(n: int) -> void:
	_list_back()
	main.hero.model.visible = true
	_quiet = 0.0
	_boss_t = 0.0
	Street.lamps(NIGHT, 999.0, 1.0, 0.9)
	main.go_inside(n >= 2)
	if n < 2:
		main.traffic.ways = [pack.way]
		main.traffic.stand(main.traffic.LEFT) # (as in part 1)
	var d := _door()
	pack.on = true
	match n:
		0:
			var l: Dictionary = main.street.laundry
			START = l.pos + l.normal * 1.7
			START_YAW = atan2(l.normal.x, l.normal.z)
			_doorman_waits()
			if straight or again:
				_to_door()
			else:
				_so_far()
		1:
			START = d.pos + d.normal * 7.5
			START_YAW = atan2(-d.normal.x, -d.normal.z)
			_doorman_waits()
			_boss()
		2:
			START = main.club.mark("hall", "start")
			START_YAW = 0.0
			_in_hall()
		3, 4:
			START = Vector3(0, 0, 316.2)
			START_YAW = 0.0
			_on_floor(n == 4)
		5:
			START = Vector3(-4.0, 0, 325.0)
			START_YAW = -PI / 2
			_floor_done()


func _always(delta: float) -> void:
	if not main.hero.dead():
		secs += delta


# ---------------------------------------------------------------- what has been, for whoever starts here
func _so_far() -> void:
	var l: Dictionary = main.street.laundry
	var d := _door()
	var h: Node3D = main.hero
	var b: Vector3 = l.pos + Vector3.UP * 0.15
	beat = "so far"
	lines.radio = true
	film([
		{"fade_in": 1.4, "eye": [Vector3(-3.5, 10.5, 74.0), Vector3(-2.5, 8.5, 68.0)], "at": [Vector3(2, 1.0, 30), Vector3(3, 1.5, 28)], "lens": 40.0, "secs": 5.0, "caption": ["Harrow Point", "Twelve years ago. Two nights without power"],
			"lines": [["TESS", "Say that again, Dom. There's a girl in the laundry?", 0.8]]},
		{"eye": [b + l.normal * 4.4 - l.right * 1.0 + Vector3.UP * 1.3, b + l.normal * 4.0 - l.right * 0.8 + Vector3.UP * 1.35], "at": func(): return h.global_position + Vector3.UP * 1.55, "lens": 30.0,
			"lines": [["DOMINIC", "June. She's seven. Her mum Ruth does the coats at The Lantern."], ["DOMINIC", "She went in on Tuesday. I've got her badge. It opens the staff door."]]},
		{"eye": [d.pos + d.normal * 9.5 + d.right * 2.6 + Vector3.UP * 0.8, d.pos + d.normal * 8.3 + d.right * 2.2 + Vector3.UP * 0.9], "at": d.pos + Vector3.UP * 2.5, "lens": 36.0,
			"lines": [["TESS", "That's where they're all coming from. A nightclub full of vampires."], ["DOMINIC", "Then I'll need to get past the door."]]},
	], _to_door, {"DOMINIC": h})


# ---------------------------------------------------------------- the Doorman
func _doorman_waits() -> void:
	var d := _door()
	doorman.home = d.pos + d.normal * 1.15
	doorman.home_yaw = atan2(d.normal.x, d.normal.z)
	doorman.returns = false
	doorman.health_max = 160.0
	doorman.reset()
	doorman.told = _at_work
	list.visible = true
	doorman.take(list)
	list.transform = Transform3D(Basis(), Vector3(0.0, 0.13, 0.035))
	list.visible = true
	doorman.hand = _reads()
	out = [doorman]


## The list held before his chest.
func _reads() -> Dictionary:
	var s: Vector3 = doorman.anim.bone_at("RightArm").origin
	return {"side": "Right", "to": Transform3D(_hand_basis(Vector3(0.55, 0.42, 0.72), Vector3(0.0, 0.75, -0.66)), s + Vector3(0.10, -0.30, 0.30)), "elbow": Vector3(-0.5, -0.8, -0.1)}


## A hand by where the fingers go and where the palm looks (his own space, ahead is +z).
static func _hand_basis(fingers: Vector3, palm: Vector3) -> Basis:
	var y := fingers.normalized()
	var z := (palm - y * palm.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func _at_work(v: Node3D, _delta: float) -> void:
	v._shuffle = 0.0


func _to_door() -> void:
	beat = "street"
	lines.radio = true
	main.sound.music("club_wall", 3.0, -9.0)
	aim("Get into The Lantern", _door().pos + Vector3.UP * 2.6, ["The Lantern's across the road, Dom. Past the bus.", "You said you'd go and get her."], 8.0)
	if straight:
		talk([["TESS", "You're going in there? I said find it, not join it.", 1.6], ["DOMINIC", "Her mum's in there."], ["TESS", "...Then get past the Doorman. He's old, and he's big."]])


func talk(rows: Array, late := 99.0) -> void:
	if not again:
		lines.say(rows, late)


func _beat(delta: float) -> void:
	match beat:
		"street":
			var d := _door()
			if main.hero.global_position.distance_to(doorman.global_position) < 7.0 or doorman.since_hit < 1.0 or not doorman.alive():
				if doorman.since_hit < 1.0 or not doorman.alive():
					_fight_him()
				else:
					_at_the_door(d)
		"doorman":
			_boss_beat(delta)
		"open":
			pass
		"hall":
			_hall_beat(delta)
		"floor":
			_floor_beat(delta)


## He is asked his name.
func _at_the_door(d: Dictionary) -> void:
	var h: Node3D = main.hero
	var n: Vector3 = d.normal
	var r: Vector3 = d.right
	var spot_: Vector3 = d.pos + n * 4.3
	spot_.y = 0.0
	h.place(spot_, atan2(-n.x, -n.z))
	h.cam_yaw = atan2(n.x, n.z)
	doorman.hand = _reads()
	lines.radio = false
	var his := func() -> Vector3: return cinema.head("DOORMAN")
	var mine := func() -> Vector3: return cinema.head("DOMINIC")
	var c: Vector3 = d.pos + n * 1.15 # where he stands
	main.sound.music("club_wall", 1.5, -3.0)
	beat = "talk"
	film([
		{"eye": [d.pos + n * 8.2 - r * 3.6 + Vector3.UP * 0.75, d.pos + n * 7.6 - r * 3.2 + Vector3.UP * 0.8], "at": d.pos + n * 1.0 + Vector3.UP * 2.0, "lens": 34.0, "secs": 2.6, "look": {"DOORMAN": c + n * 0.8 + Vector3.UP * 1.0}},
		{"eye": [spot_ + n * 0.95 + r * 0.62 + Vector3.UP * 1.72, spot_ + n * 0.85 + r * 0.58 + Vector3.UP * 1.72], "at": c + Vector3.UP * 1.78, "lens": 34.0, "look": {"DOORMAN": c + n * 0.8 + Vector3.UP * 1.0},
			"lines": [["DOORMAN", "Name.", 0.3], ["DOMINIC", "Dominic Rourke."]]},
		{"begin": func(): main.sound.play("paper", null, -4.0), "eye": [c + n * 1.75 + r * 0.55 + Vector3.UP * 1.75, c + n * 1.6 + r * 0.5 + Vector3.UP * 1.75], "at": c + Vector3.UP * 1.93, "lens": 30.0, "look": {"DOORMAN": c + n * 0.7 + Vector3.UP * 1.1},
			"lines": [["DOORMAN", "Rourke. Rourke...", 0.6], ["DOORMAN", "Not on the list."]]},
		{"eye": [spot_ - n * 1.45 - r * 0.45 + Vector3.UP * 1.52, spot_ - n * 1.35 - r * 0.42 + Vector3.UP * 1.53], "at": mine, "lens": 27.0,
			"lines": [["DOMINIC", "Look again."]]},
		{"begin": func(): doorman.hand = {}, "eye": [c + n * 1.15 + r * 0.2 + Vector3.UP * 1.80, c + n * 0.98 + r * 0.16 + Vector3.UP * 1.84], "at": his, "lens": 27.0,
			"lines": [["DOORMAN", "Guests go in. Food goes in. You smell of silver.", 0.3]]},
		{"eye": [spot_ - n * 1.15 - r * 0.30 + Vector3.UP * 1.54, spot_ - n * 1.0 - r * 0.26 + Vector3.UP * 1.55], "at": mine, "lens": 25.0,
			"lines": [["DOMINIC", "I'm on the other list."]]},
		{"begin": func():
			_list_falls()
			doorman.glow = 2.2
			main.sound.play("growl", null, 4.0, 0.6), "eye": [c + n * 0.92 + r * 0.05 + Vector3.UP * 1.95, c + n * 0.80 + Vector3.UP * 1.98], "at": his, "lens": 24.0, "secs": 1.7, "tick": func(t, _x): doorman.say = clampf(t * 1.6, 0.0, 1.0)},
	], _fight_him, {"DOMINIC": h, "DOORMAN": doorman}, {"DOMINIC": "DOORMAN", "DOORMAN": "DOMINIC"})


func _list_falls() -> void:
	if doorman.armed == list:
		doorman.drop()
		main.sound.play("paper", doorman.global_position, 0.0)


func _fight_him() -> void:
	lines.hush()
	reach(1)
	var d := _door()
	START = d.pos + d.normal * 7.5
	START_YAW = atan2(-d.normal.x, -d.normal.z)
	_boss()


func _boss() -> void:
	beat = "doorman"
	_boss_t = 0.0
	lines.radio = true
	_list_falls()
	doorman.hand = {}
	doorman.glow = -1.0
	doorman.told = Callable()
	doorman.mind.rouse(0.1 if not again else 0.8)
	out = [doorman]
	pack.on = true
	pack.most = 1
	pack.gap = 1.0
	pack.quick = 0.95
	pack.bites = false
	main.sound.music("club_wall", 1.0, 0.0)
	aim("Get past the Doorman", null, [], 5.0)
	teach("heavy", 10.0)


func _boss_beat(delta: float) -> void:
	_boss_t += delta
	if _boss_t > 4.0 and _boss_t < 30.0 and once("tip"):
		talk([["TESS", "He's slow. Hit him hard, then get out of the way."]], 3.0)
	if _boss_t > 13.0:
		teach("dash", 8.0)
	if main.hero.health < 55.0:
		teach("heal", 8.0)
	if doorman.alive() and doorman.health < doorman.health_max * 0.5 and once("half"):
		pack.quick = 1.12
		pack.gap = 0.8
		main.sound.play("growl", doorman.global_position + Vector3.UP * 2.0, 8.0, 0.7)
		talk([["DOORMAN", "You are not coming in."]], 2.0)
	if not doorman.alive():
		_quiet += delta
		if _quiet > 2.2:
			beat = "open"
			_quiet = 0.0
			main.hero.bandages = mini(main.hero.bandages + 1, main.hero.BANDAGES)
			talk([["DOMINIC", "He had one job."], ["TESS", "Dom. Once you're under that roof, the radio may not reach."], ["DOMINIC", "Then I'll tell you about it after."]])
			var d := _door()
			aim("Go inside", d.pos + Vector3.UP * 2.4, ["The door's open, Dom. That's the bad news."])
			spot(d.pos + d.normal * 0.5 + Vector3.UP * 1.3, "Go in", _enter, 2.2)
			main.said("You find a bandage", 3.0)


## Through the door: the street goes, the club comes.
func _enter() -> void:
	var d := _door()
	var h: Node3D = main.hero
	h.place(d.pos + d.normal * 1.5, atan2(-d.normal.x, -d.normal.z))
	film([{"begin": func(): main.sound.play("door_big"), "to_black": true, "secs": 1.5, "eye": [d.pos + d.normal * 4.2 + d.right * 0.6 + Vector3.UP * 1.7, d.pos + d.normal * 3.8 + d.right * 0.5 + Vector3.UP * 1.7], "at": d.pos + Vector3.UP * 1.6, "lens": 38.0}, {"secs": 0.15, "fade_in": 9.0, "eye": d.pos + d.normal * 3.8 + Vector3.UP * 1.7, "at": d.pos}], func():
		main.go_inside(true)
		reach(2)
		START = main.club.mark("hall", "start")
		START_YAW = 0.0
		main.hero.place(START, START_YAW)
		_in_hall()
		hud.dark = 1.0)


# ---------------------------------------------------------------- 2: the coats
func _in_hall() -> void:
	beat = "hall"
	_hall = 0
	var c: Node3D = main.club
	for n in c.doors:
		c.door(n, 0.0, 0.0)
	c.main_light = Vector2(1, 0)
	c.back_light = Vector2(1, 0)
	c.energy = 1.0
	c.bright = 1.0
	c.point_all = null
	main.crowd.empty()
	out = []
	for v in main.vampires:
		v.leave()
	pack.on = true
	lines.radio = false
	main.sound.music("club_wall", 0.8, 3.0)
	aim("Find Ruth", Vector3(0, 2.6, 309.8), ["Two big doors. The music's behind them."])
	spot(c.mark("hall", "book") + Vector3.UP * 1.1, "Read", _book, 1.7, false)
	spot(c.mark("hall", "coats") + Vector3(-0.5, 1.1, 0), "Look", _coats, 1.9, false)
	spot(Vector3(0, 1.3, 309.7), "Open", _open_floor, 1.7)
	talk([["DOMINIC", "Nobody on the coats. Lights are on, though.", 1.2]], 8.0)


func _hall_beat(delta: float) -> void:
	hud.dark = move_toward(hud.dark, 0.0, delta * 0.9)
	if main.hero.global_position.z > 306.8 and _hall == 0 and not lines.busy() and once("book?"):
		talk([["DOMINIC", "There's a guest book."]], 3.0)


func _book() -> void:
	read(["Tonight's guests", "Mr. and Mrs. Alder, table four", "The Sisters of the Dead Air", "Miss I. Vane, downstairs, do not wake", "", "And in fresh ink, in a careful hand:", "\"D. Rourke. When he comes, let him get as far as the floor.  V.\""], func():
		_hall += 1
		if once("booked"):
			lines.say([["DOMINIC", "So I was on the list.", 0.3]]))


func _coats() -> void:
	read(["Coat check", "Forty-one coats in. None out since Tuesday.", "", "Pinned under the lamp:", "\"If my June rings, tell her I finish at six and there's soup. Ruth.\""], func():
		if once("coated"):
			lines.say([["DOMINIC", "Six o'clock. That was two days ago.", 0.3]]))


# ---------------------------------------------------------------- 3: every head turns
## Dancers either side of a way through, from the doors to the stage.
func _dancers() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var l := []
	for i in 7:
		for j in 7:
			var x := -4.6 + 9.2 * i / 6.0 + r.randf_range(-0.28, 0.28)
			var z := 314.5 + 9.4 * j / 6.0 + r.randf_range(-0.35, 0.35)
			if absf(x) < 1.0 or r.randf() < 0.05:
				continue
			l.append([Vector3(x, 0, z), r.randf_range(-0.7, 0.7) + (0.0 if r.randf() < 0.7 else PI)])
	return l


## And where they stand to watch him bleed: up on the gallery, with the rail before them.
func _watchers() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var l := []
	for i in 15:
		l.append([Vector3(8.45 + r.randf_range(0.0, 0.25), 3.35, 313.6 + i * 1.12 + r.randf_range(-0.2, 0.2)), -PI / 2 + r.randf_range(-0.3, 0.3)])
	for i in 15:
		l.append([Vector3(-10.2 + i * 1.18 + r.randf_range(-0.2, 0.2), 3.35, 312.0 - r.randf_range(0.0, 0.25)), r.randf_range(-0.3, 0.3)])
	for i in 6:
		l.append([Vector3(9.8 + r.randf_range(-0.3, 0.4), 3.35, 315.0 + i * 2.4), -PI / 2])
	return l


func _open_floor() -> void:
	reach(3)
	if _saw.has("floor"):
		_on_floor(false)
		return
	_saw["floor"] = true
	beat = "turn"
	var h: Node3D = main.hero
	var c: Node3D = main.club
	var crowd: Node3D = main.crowd
	lines.hush()
	hud.goal_t = 0.0
	crowd.fill(_dancers(), 1.0)
	h.place(Vector3(0, 0, 308.2), 0.0)
	vesper.home = Vector3(-0.3, 0.9, 327.7)
	vesper.home_yaw = PI
	vesper.returns = false
	vesper.reset()
	vesper.apart = true
	vesper.told = _at_work
	vesper.glow = 0.0
	pack.on = false
	START = Vector3(0, 0, 316.2)
	START_YAW = 0.0
	var walk_ := func(to_z: float, much: float) -> void:
		h.cam_yaw = PI
		h.stick = Vector2(0, much) if h.global_position.z < to_z else Vector2.ZERO
	var her := Vector3(0.15, 0, 319.1)
	var him := Vector3(0, 0, 316.2)
	var hers := func() -> Vector3: return cinema.head("VESPER")
	var his := func() -> Vector3: return cinema.head("DOMINIC")
	film([
		# the doors
		{"begin": func():
			main.sound.play("door_big")
			c.door("main", 1.0, 1.1, 1.0)
			main.sound.music("club_party", 0.7, 2.0), "eye": [Vector3(0.55, 1.75, 305.0), Vector3(0.45, 1.75, 307.9)], "at": [Vector3(0, 1.75, 312), Vector3(0, 2.0, 324)], "lens": 40.0, "secs": 4.2, "soft": true, "tick": func(t, _d): walk_.call(312.6, 0.45 if t > 0.9 else 0.0)},
		# from her side: the whole room, and one man in the door
		{"eye": [Vector3(-2.6, 3.3, 328.2), Vector3(-1.6, 2.9, 327.6)], "at": [Vector3(0.4, 1.0, 316.0), Vector3(0.2, 1.3, 314.0)], "lens": 42.0, "secs": 3.4, "tick": func(_t, _d): walk_.call(313.4, 0.4)},
		# in among them
		{"begin": func():
			h.place(Vector3(0, 0, 313.2), 0.0)
			crowd.part(Vector3(1.6, 0, 318.8), Vector3(0, 0, 313.0), 0.95), "eye": [Vector3(1.5, 1.35, 318.6), Vector3(0.9, 1.45, 318.2)], "at": func(): return h.global_position + Vector3.UP * 1.5, "lens": 34.0, "secs": 3.2, "tick": func(_t, _d): walk_.call(him.z, 0.45)},
		# her hand goes up, and the music dies
		{"begin": func(): h.place(him, 0.0), "eye": [Vector3(-0.9, 1.75, 324.9), Vector3(-0.75, 1.85, 325.3)], "at": Vector3(-0.3, 2.15, 327.7), "lens": 34.0, "secs": 3.0, "tick": func(t, _d):
			h.stick = Vector2.ZERO
			if t > 0.7 and vesper.hand.is_empty():
				var s: Vector3 = vesper.anim.bone_at("RightArm").origin
				vesper.hand = {"side": "Right", "to": Transform3D(_hand_basis(Vector3(-0.05, 1.0, 0.05), Vector3(0.0, 0.0, 1.0)), s + Vector3(-0.12, 0.42, 0.12)), "elbow": Vector3(-1.0, 0.1, -0.2)}
			if t > 1.35 and once("cut"):
				main.sound.play("music_stop", null, 2.0)
				main.sound.music("", 0.06)
				c.energy = 0.0
				c.point_all = him},
		# heads
		{"begin": func(): crowd.turn_to(him, 0.7), "eye": [Vector3(1.1, 1.62, 319.6), Vector3(0.8, 1.62, 319.3)], "at": [Vector3(-2.6, 1.35, 317.0), Vector3(-2.7, 1.4, 317.2)], "lens": 33.0, "secs": 2.6},
		# eyes
		{"begin": func():
			crowd.eyes(1.0, 0.9)
			main.sound.play("crowd_hiss", null, 1.0)
			c.main_light = Vector2(0.10, 0.45), "eye": [Vector3(0.75, 1.95, 314.0), Vector3(0.55, 1.90, 314.4)], "at": [Vector3(0, 1.5, 320), Vector3(0, 1.45, 320)], "lens": 44.0, "secs": 3.0},
		{"eye": [Vector3(0.45, 1.62, 317.5), Vector3(0.35, 1.63, 317.25)], "at": his, "lens": 26.0, "secs": 1.6},
		# she comes down to him
		{"begin": func():
			vesper.home = her
			vesper.reset()
			vesper.apart = true
			vesper.home_yaw = PI
			vesper.model.rotation.y = PI
			vesper.told = _at_work
			main.sound.music("club_dread", 1.5, 4.0)
			c.main_light = Vector2(0.25, 0.85), "eye": [him + Vector3(-0.62, 1.70, -1.15), him + Vector3(-0.55, 1.70, -1.0)], "at": her + Vector3(0, 1.48, 0), "lens": 32.0, "tail": 0.5,
			"lines": [["VESPER", "Dominic Rourke. You smell of silver. And washing powder.", 0.8]]},
		{"eye": [Vector3(0.75, 1.60, 317.9), Vector3(0.66, 1.61, 317.75)], "at": his, "lens": 27.0,
			"lines": [["DOMINIC", "I've been doing laundry."]]},
		{"eye": [her + Vector3(-0.55, 1.52, -1.35), her + Vector3(-0.45, 1.53, -1.20)], "at": hers, "lens": 25.0,
			"lines": [["VESPER", "I'm Vesper. This is my club. My doorman had one job."], ["DOMINIC", "I let him go."]]},
		{"begin": func():
			c.point_all = her
			crowd.part(Vector3(3.4, 0, 316.5), Vector3(-0.3, 0, 317.7), 1.9), "eye": [Vector3(3.2, 1.25, 316.4), Vector3(2.7, 1.3, 316.2)], "at": Vector3(0.05, 1.35, 317.7), "lens": 36.0,
			"lines": [["VESPER", "Isolde sleeps under this floor. She made every one of us. Tonight she wakes up."], ["DOMINIC", "And the people you took?"]]},
		{"eye": [her + Vector3(-0.42, 1.52, -0.98), her + Vector3(-0.36, 1.53, -0.86)], "at": hers, "lens": 24.0, "tick": func(t, _d): vesper.glow = minf(0.85 + t * 0.4, 2.0),
			"lines": [["VESPER", "Breakfast.", 0.3]]},
		{"eye": [Vector3(0.62, 1.60, 317.6), Vector3(0.50, 1.62, 317.3)], "at": his, "lens": 24.0,
			"lines": [["DOMINIC", "Then the kitchen's closed."]]},
		{"begin": func(): c.point_all = him, "eye": [him + Vector3(-0.8, 1.95, -1.9), him + Vector3(-0.7, 2.0, -2.1)], "at": her + Vector3(0, 1.3, 1.0), "lens": 42.0, "look": {"VESPER": Vector3(-4, 1.6, 318)}, "tail": 0.2,
			"lines": [["VESPER", "Everybody. Dance with him."]]},
		{"begin": func():
			main.sound.play("crowd_hiss", null, 4.0)
			main.sound.music("club_fight", 0.25, 1.0)
			c.main_light = Vector2.ZERO
			c.bright = 0.0
			h.attack_down()
			h.attack_up(), "eye": [him + Vector3(1.3, 1.1, 2.6), him + Vector3(1.1, 1.15, 2.3)], "at": his, "lens": 34.0, "secs": 1.0},
	], func(): _on_floor(false), {"DOMINIC": h, "VESPER": vesper}, {"DOMINIC": "VESPER", "VESPER": "DOMINIC"})


# ---------------------------------------------------------------- the fight on the floor
const WAVES := [
	{"who": ["man", "woman", "man"], "most": 1, "gap": 0.95, "quick": 0.95, "health": 34.0},
	{"who": ["woman", "man", "woman", "woman"], "most": 2, "gap": 0.95, "quick": 1.0, "health": 38.0},
	{"who": ["guard", "woman", "man"], "most": 2, "gap": 0.9, "quick": 1.0, "health": 42.0},
]
const FROM := [Vector3(6.4, 0, 319.0), Vector3(-6.4, 0, 320.6), Vector3(5.6, 0, 326.3), Vector3(-6.0, 0, 316.6), Vector3(0.6, 0, 326.4)]


## The dancers are up on the gallery, hers in the corner, the doors shut.
func _on_floor(late: bool) -> void:
	beat = "floor"
	var c: Node3D = main.club
	for n in c.doors:
		c.door(n, 0.0, 0.0)
	c.energy = 1.0
	c.main_light = Vector2(0.10, 1.0)
	c.bright = 1.0
	c.spin = 1.6
	c.point_all = null
	main.crowd.fill(_watchers(), 0.0)
	main.crowd.eyes(1.0, 0.1)
	_up_there()
	lines.radio = false
	main.sound.music("club_fight", 0.4)
	main.hero.place(Vector3(0, 0, 316.2), 0.0)
	pack.on = true
	pack.reset()
	hud.dark = 0.0
	_send(2 if late else 0)
	aim("Clear the floor", null, [], 5.0)


## Vesper, over the rail.
func _up_there() -> void:
	vesper.home = Vector3(8.35, 3.35, 321.0)
	vesper.home_yaw = -PI / 2
	vesper.returns = false
	vesper.reset()
	vesper.apart = true
	vesper.told = _at_work
	vesper.shape.disabled = true


func _send(n: int) -> void:
	wave = n
	_quiet = 0.0
	var w: Dictionary = WAVES[n]
	pack.most = w.most
	pack.gap = w.gap
	pack.quick = w.quick
	pack.bites = n > 0
	var m := men.duplicate()
	var f := women.duplicate()
	var places := FROM.duplicate()
	var him: Vector3 = main.hero.global_position
	places.sort_custom(func(a, b): return a.distance_to(him) > b.distance_to(him))
	out = []
	for i in (w.who as Array).size():
		var v: Node3D = guard if w.who[i] == "guard" else (m.pop_front() if w.who[i] == "man" else f.pop_front())
		v.returns = false
		v.health_max = 120.0 if v == guard else float(w.health)
		v.home = pack.way.room_near(places[i])
		v.home_yaw = atan2(him.x - v.home.x, him.z - v.home.z)
		v.reset()
		v.mind.rouse(0.25 + 0.7 * i)
		out.append(v)


func _floor_beat(delta: float) -> void:
	vesper.stand_to(main.hero.global_position, 2.0, delta)
	if main.hero.health < 55.0:
		teach("heal", 8.0)
	if _t > 9.0:
		teach("kick", 7.0)
	if out.any(func(v): return v.alive()):
		_quiet = 0.0
		return
	_quiet += delta
	if _quiet > 1.0 and once("after %d" % wave):
		if wave < 2:
			main.sound.play("crowd_hiss", null, -5.0, 1.1)
			talk([[["VESPER", "Three. He can count to three."], ["VESPER", "Send him somebody his own size."]][wave]], 3.0)
	if _quiet > 3.4:
		if wave == 0:
			_send(1)
		elif wave == 1:
			main.hero.bandages = mini(main.hero.bandages + 1, main.hero.BANDAGES)
			main.said("You find a bandage", 3.0)
			reach(4)
			_send(2)
		else:
			reach(5)
			_floor_done()


# ---------------------------------------------------------------- the floor is quiet
func _floor_done() -> void:
	beat = "quiet"
	var c: Node3D = main.club
	for n in c.doors:
		c.door(n, 0.0, 0.0)
	out = []
	vesper.leave()
	main.crowd.empty()
	c.energy = 0.0
	c.bright = 0.25
	c.spin = 0.4
	c.main_light = Vector2(0.06, 0.75)
	main.sound.music("club_dread", 2.5, 2.0)
	lines.radio = false
	talk([["VESPER", "Ruth? She's downstairs, with the others. Do come.", 0.6], ["DOMINIC", "They've all gone. Forty of them, and not one used the door."]])
	aim("Use Ruth's badge at the staff door", c.mark("floor", "staff") + Vector3.UP * 1.9, ["STAFF ONLY. Left of the stage."])
	spot(Vector3(-10.7, 1.2, 327.2), "Use the badge", _staff_door, 1.6)


func _staff_door() -> void:
	main.club.door("staff", 1.0, 1.2, -1.0)
	main.sound.play("bolt")
	film([{"secs": 2.6, "to_black": true, "eye": [Vector3(-7.6, 1.7, 325.6), Vector3(-8.2, 1.7, 326.0)], "at": Vector3(-11.4, 1.3, 327.2), "lens": 38.0}], _card)


func _card() -> void:
	beat = "card"
	scene = true
	_t = 0.0
	hud.dark = 1.0


func _scene(_delta: float) -> void:
	hud.card = ["The Lantern", "To be continued below.  %d:%02d,  %d turned to ash" % [int(secs) / 60, int(secs) % 60, kills]]
	hud.card_in = clampf(_t / 1.0, 0.0, 1.0)
	if _t > 9.0:
		_over()


func skip() -> void:
	if beat == "card" and scene:
		if _t > 0.8:
			_over()
		return
	super()


func _over() -> void:
	Settings.saves[NAME] = {"at": 0, "done": true, "kills": kills, "secs": secs}
	Settings.save()
	main._title.call_deferred()
