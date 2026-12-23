extends "res://scripts/mission.gd"
## The Lantern, chapter 2 of the Prologue (docs/CAMPAIGN.md): the Doorman at the club's door, the coat check, the big
## room full of dancers who turn round, and Vesper, who runs the place. The rooms are club.gd, the dancers crowd.gd.
##
## Behind the staff door: a corridor, the switch board in the kitchen, her office, the cellar and whoever is kept there.
##
## Checkpoints: 1 the Doorman; 2 he is ash, and Dominic is in; 3 the floor; 4 its last lot; 5 the floor is quiet;
## 6 the corridor; 7 it is quiet too; 8 what was in the cold room; 9 the lift runs; 10 the cellar; 11 Vesper; 12 she is ash.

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
var ruth: Node3D
var gown: Node3D # what Isolde is seen in, from afar
var box: Node3D # a bandage tin to be found
var phone: Node3D # on her desk
var receiver: Node3D
var _lift_dead := false # he has tried the lift
var _phase := 0
var _flick := 0.0


func setup(m: Node) -> void:
	name = "Lantern"
	NAME = "lantern"
	TITLE = "The Lantern"
	POINTS = 12
	vesper = m.vampire("Vesper", "waitress", Vector3(3, 0, 20), 0.0, 3, 180.0)
	guard = m.vampire("Guard", "doorman", Vector3(3, 0, 20), 0.0, 1, 120.0, true)
	ruth = m.vampire("Ruth", "waitress", Vector3(3, 0, 20), 0.0, 4, 100.0)
	ruth.mouth = 0.35
	ruth.mat.set_shader_parameter("eye_tint", Vector3(0.10, 0.75, 0.55))
	ruth.mat.set_shader_parameter("eyes", 0.0) # (the living have ordinary eyes)
	for v in [vesper, guard, ruth]:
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
	box = thing([[Vector3(0.20, 0.09, 0.14), Vector3.ZERO, Color(0.80, 0.78, 0.72)], [Vector3(0.10, 0.004, 0.032), Vector3(0, 0.047, 0), Color(0.62, 0.05, 0.04)], [Vector3(0.032, 0.004, 0.10), Vector3(0, 0.047, 0), Color(0.62, 0.05, 0.04)]])
	add_child(box)
	box.visible = false
	phone = thing([[Vector3(0.20, 0.07, 0.19), Vector3(0, 0.035, 0), Color(0.05, 0.05, 0.055)], [Vector3(0.10, 0.012, 0.10), Vector3(0, 0.074, 0.03), Color(0.75, 0.70, 0.58)]], 0.25)
	receiver = thing([[Vector3(0.18, 0.028, 0.030), Vector3(0, 0.022, 0), Color(0.06, 0.06, 0.065)], [Vector3(0.05, 0.034, 0.05), Vector3(0.076, 0, 0), Color(0.06, 0.06, 0.065)], [Vector3(0.05, 0.034, 0.05), Vector3(-0.076, 0, 0), Color(0.06, 0.06, 0.065)]], 0.25)
	phone.add_child(receiver)
	_hung_up()
	add_child(phone)
	phone.position = Vector3(17.25, 0.80, 306.62)
	phone.rotation.y = PI / 2 + 0.25
	phone.visible = false
	gown = _gown()
	add_child(gown)
	gown.visible = false
	vesper.beaten.connect(func(_v):
		if _on() and beat == "vesper":
			_her_last())
	hud.flicked.connect(_flicked)
	hud.mark_stays = true


func _hung_up() -> void:
	receiver.top_level = false
	receiver.transform = Transform3D(Basis(), Vector3(0, 0.098, -0.05))
	main.hero.anim.phone = false


## The receiver to his ear.
func _on_the_phone(_t, _d) -> void:
	var a: RefCounted = main.hero.anim
	a.phone = true
	var along := Vector3(-0.15, 0.93, -0.33).normalized() # from his mouth to his ear
	var out_ := Vector3.RIGHT
	out_ = (out_ - along * out_.dot(along)).normalized()
	receiver.top_level = true
	receiver.global_transform = main.hero.model.global_transform * Transform3D(Basis(along, out_, along.cross(out_)), a.ear() + Vector3(0.004, -0.068, 0.022))


## A long dark dress and a train: a shape against the light and no more.
func _gown() -> Node3D:
	var hold := Node3D.new()
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.004, 0.004, 0.007)
	for q in [[0.16, 0.46, 1.02, 0.51, 0.0], [0.20, 0.14, 0.42, 1.22, 0.0], [0.05, 0.20, 0.10, 1.47, 0.0], [0.30, 0.72, 0.10, 0.05, -0.22]]: # top, bottom, height, where
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = q[0]
		c.bottom_radius = q[1]
		c.height = q[2]
		c.radial_segments = 14
		c.rings = 1
		m.mesh = c
		m.position = Vector3(0, q[3], q[4])
		m.scale.z = 0.72
		hold.add_child(m)
		m.material_override = black
	var head := MeshInstance3D.new()
	var b := SphereMesh.new()
	b.radius = 0.105
	b.height = 0.27
	b.radial_segments = 14
	b.rings = 8
	head.mesh = b
	head.position = Vector3(0, 1.66, 0)
	head.material_override = black
	hold.add_child(head)
	var crown := MeshInstance3D.new() # (her hair, up)
	var t := SphereMesh.new()
	t.radius = 0.095
	t.height = 0.17
	t.radial_segments = 12
	t.rings = 6
	crown.mesh = t
	crown.position = Vector3(0, 1.755, -0.075)
	crown.material_override = black
	hold.add_child(crown)
	for x in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var a := CylinderMesh.new()
		a.top_radius = 0.052
		a.bottom_radius = 0.034
		a.height = 0.66
		a.radial_segments = 8
		a.rings = 1
		arm.mesh = a
		arm.position = Vector3(x * 0.235, 1.11, 0.03)
		arm.rotation.z = x * 0.13
		arm.material_override = black
		hold.add_child(arm)
	for i in hold.get_children():
		i.layers = 2
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return hold


func _kept() -> Dictionary:
	return {"at": at, "anger": anger, "going": true, "kills": kills, "secs": secs}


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
	box.visible = false
	gown.visible = false
	phone.visible = false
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
	box.visible = false
	gown.visible = false
	phone.visible = false
	Street.lamps(NIGHT, 999.0, 1.0, 0.9)
	main.go_inside(n >= 2)
	var d := _door()
	pack.on = true
	match n:
		0:
			var l: Dictionary = main.street.laundry
			START = l.pos + l.normal * 1.7
			START_YAW = atan2(l.normal.x, l.normal.z)
			_doorman_waits()
			flow([0, 1, 2, 3])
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
		6:
			_corridor()
		7:
			_back_rooms(false)
		8:
			_thawed()
		9:
			_back_rooms(true)
		10:
			_cellar()
		11:
			_her_fight()
		12:
			_free()


func _always(delta: float) -> void:
	if not main.hero.dead() and beat != "card":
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
			flow([0, 1, 2, 3] if main.hero.global_position.distance_to(d.pos) > 22.0 else []) # (none by the Doorman)
			if main.hero.global_position.distance_to(doorman.global_position) < 7.0 or doorman.since_hit < 1.0 or not doorman.alive():
				if doorman.since_hit < 1.0 or not doorman.alive():
					_fight_him()
				else:
					_at_the_door(d)
		"doorman":
			flow([])
			_boss_beat(delta)
		"open":
			flow([2, 3])
		"hall":
			_hall_beat(delta)
		"floor":
			_floor_beat(delta)
		"corridor":
			_corridor_beat(delta)
		"thawed":
			_thawed_beat(delta)
		"office":
			hud.dark = move_toward(hud.dark, 0.0, delta * 0.9)
		"cellar":
			_cellar_beat(delta)
		"vesper":
			_vesper_beat(delta)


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
	spots.clear()
	_no_spot()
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
	spots.clear()
	_no_spot()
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
	var c: Node3D = main.club
	var h: Node3D = main.hero
	main.sound.play("bolt")
	film([{"begin": func():
		h.place(Vector3(-10.0, 0, 327.2), -PI / 2)
		c.door("staff", 1.0, 1.0, -1.0), "eye": [Vector3(-7.6, 1.7, 325.6), Vector3(-8.4, 1.7, 326.2)], "at": Vector3(-11.4, 1.35, 327.2), "lens": 40.0, "secs": 2.4, "tick": func(t, _d):
			h.cam_yaw = PI / 2
			h.stick = Vector2(0, 0.45 if t > 0.8 else 0.0)}], func():
		reach(6)
		_corridor()
		h.place(START, START_YAW))


# ---------------------------------------------------------------- 6: the corridor
## Behind the staff door: battery light, everything shut.
func _staff_only() -> void:
	var c: Node3D = main.club
	spots.clear()
	_no_spot()
	for n in c.doors:
		c.door(n, 0.0, 0.0)
	c.energy = 0.0
	c.bright = 0.25
	c.cellar_dark = 0.0
	c.main_light = Vector2(0.06, 0.75)
	c.back_light = Vector2(2.6, 0)
	main.crowd.empty()
	out = []
	for v in main.vampires:
		v.leave()
	pack.on = true
	pack.reset()
	pack.bites = true
	lines.radio = false
	hud.dark = 0.0


func _corridor() -> void:
	_staff_only()
	beat = "corridor"
	_phase = 0
	var c: Node3D = main.club
	START = c.mark("corridor", "corridor_in")
	START_YAW = PI
	main.sound.music("club_dread", 1.0)
	aim("Take the lift down to Ruth", Vector3(-12.85, 2.4, 311.0), ["End of the corridor."])
	talk([["DOMINIC", "Somebody has been dragged along here.", 1.0]], 5.0)


## Two of them, and he is between them.
func _corridor_beat(_delta: float) -> void:
	var h: Node3D = main.hero
	var c: Node3D = main.club
	if _phase == 0 and h.global_position.z < 322.6:
		_phase = 1
		_flick = 0.0
		_t = 0.0
		c.back_light = Vector2(0.4, 0)
		main.sound.play("lamp_out")
		main.sound.play("growl", Vector3(-13.5, 1.5, 317.0), 6.0)
		c.door("kitchen", 1.0, 0.35, -1.0)
		_comes(men[0], Vector3(-15.5, 0, 317.75), 0.1, 34.0)
		pack.most = 1
		pack.gap = 0.9
		pack.quick = 1.0
		main.sound.music("club_fight", 0.3, -1.0)
		aim("Get through them", null, [], 3.0)
	elif _phase == 1 and (_t > 2.0 or h.health < 100.0):
		_phase = 2
		c.door("dressing", 1.0, 0.35, -1.0)
		main.sound.play("hiss", Vector3(-14.0, 1.5, 325.9), 8.0)
		_comes(women[0], Vector3(-15.5, 0, 325.9), 0.1, 34.0)
		c.back_light = Vector2(2.2, 0)
	elif _phase == 2 and not out.any(func(v): return v.alive()):
		_quiet += _delta
		if _quiet > 1.6:
			_quiet = 0.0
			reach(7)
			_back_rooms(false, true)


func _comes(v: Node3D, from: Vector3, after: float, health: float) -> void:
	v.returns = false
	v.health_max = health
	v.home = from
	var to: Vector3 = main.hero.global_position - from
	v.home_yaw = atan2(to.x, to.z)
	v.reset()
	v.mind.rouse(after)
	if not v in out:
		out.append(v)


# ---------------------------------------------------------------- 7 and 9: finding power for the lift
## `runs`: the lift has its power. `here`: he has just fought here, and stays where he is.
func _back_rooms(runs: bool, here := false) -> void:
	var c: Node3D = main.club
	if not here:
		_staff_only()
		START = c.mark("corridor", "lift_down") + Vector3(0, 0, 1.2) if not runs else c.mark("kitchen", "board")
		START_YAW = PI if not runs else PI / 2
		_lift_dead = false
	beat = "rooms"
	c.door("kitchen", 1.0, 0.0 if not here else 0.5, -1.0)
	c.door("dressing", 1.0, 0.0 if not here else 0.5, -1.0)
	c.door("cold", 1.0 if runs else 0.0, 0.0)
	c.back_light = Vector2(2.6, 0) if not runs else Vector2(0.5, 1.0)
	main.sound.music("club_dread", 2.5)
	lines.radio = false
	spots.clear()
	if _saw.has("tin"):
		box.visible = false
	else:
		_tin(Vector3(-17.4, 0.88, 329.72), "tin")
	spot(c.mark("dressing", "vanity") + Vector3(0.8, 1.0, 0.8), "Read", _staff_note, 1.6, false)
	if runs:
		if not _saw.has("tin2"):
			_tin(Vector3(-25.9, 1.0, 319.3), "tin2")
		aim("Take the lift", Vector3(-12.85, 2.4, 311.0), ["It has power now. The lift."])
		spot(Vector3(-12.85, 1.2, 311.0), "Call the lift", _lift_up, 1.8)
		return
	spot(c.mark("kitchen", "board_face"), "Look at the switches", _board, 1.7, false)
	if _lift_dead:
		aim("Find power for the lift", c.mark("kitchen", "board_face") + Vector3.UP * 0.5, ["Kitchens have a switch board."])
	else:
		aim("Take the lift down to Ruth", Vector3(-12.85, 2.4, 311.0), ["End of the corridor."])
	spot(Vector3(-12.85, 1.2, 311.0), "Call the lift", _no_lift, 1.8, false)


func _no_lift() -> void:
	main.sound.play("switch_big", null, -8.0, 1.4)
	_lift_dead = true
	lines.say([["DOMINIC", "Dead. It needs power."]], 2.0)
	aim("Find power for the lift", main.club.mark("kitchen", "board_face") + Vector3.UP * 0.5, ["There's a kitchen halfway back. Kitchens have a switch board."])


## A tin with a bandage in it, to be taken once.
func _tin(at_: Vector3, what: String) -> void:
	box.position = at_
	box.rotation.y = 0.4
	box.visible = true
	spot(at_, "Take the bandage", func():
		_saw[what] = true
		box.visible = false
		main.sound.play("cloth")
		main.hero.bandages = mini(main.hero.bandages + 1, main.hero.BANDAGES)
		main.said("You take a bandage", 2.5), 1.5)


## Who reads this is not alone, for as long as it takes to look round.
func _staff_note() -> void:
	read(["Staff, please", "The battery carries two. The LIFT takes both of them.", "So nobody uses the lift while the FREEZER is on.", "", "And nobody turns the FREEZER off. They are not dead in there. They are only cold.", "", "V."], func():
		if _saw.has("behind"):
			return
		_saw["behind"] = true
		_behind_him())


func _behind_him() -> void:
	var c: Node3D = main.club
	var h: Node3D = main.hero
	var v: Node3D = women[1]
	var light: Vector2 = c.back_light
	h.place(c.mark("dressing", "vanity") + Vector3(0.6, 0, 0), 0.0)
	film([
		{"begin": func():
			v.returns = false
			v.home = Vector3(-18.6, 0, 326.9)
			v.home_yaw = 0.1
			v.reset()
			v.apart = true
			v.shape.disabled = true
			v.told = _at_work
			v.glow = 1.6
			v.model.visible = false
			c.back_light = Vector2(3.4, 0), "eye": [Vector3(-17.2, 1.60, 329.55), Vector3(-17.3, 1.60, 329.45)], "at": Vector3(-18.2, 1.42, 327.8), "lens": 44.0, "secs": 3.4, "tick": func(t, _d):
			c.back_light = Vector2(0.0 if t > 1.1 and t < 1.35 or t > 1.5 and t < 1.6 else 3.4, 0)
			if t > 1.2 and once("she"):
				v.model.visible = true
				main.sound.play("swell", null, -2.0)
			if t > 2.6:
				h.looks_to = v.global_position + Vector3.UP * 1.5},
		{"begin": func():
			v.leave()
			main.sound.play("lamp_out")
			h.place(c.mark("dressing", "vanity") + Vector3(0.6, 0, 0), PI), "eye": [Vector3(-18.6, 1.65, 329.3), Vector3(-18.6, 1.65, 329.2)], "at": Vector3(-16.6, 1.3, 325.0), "lens": 46.0, "secs": 1.4, "tail": 0.5,
			"lines": [["DOMINIC", "...Right.", 0.8]]},
	], func():
		v.leave()
		c.back_light = light, {"DOMINIC": h})


const NAMES_ON := ["LIFT", "FREEZER", "SIGN", "STAGE"]
var _board_t := -1.0


func _board() -> void:
	hud.board = {"names": NAMES_ON, "load": [2, 1, 1, 1], "on": [false, true, false, true], "most": 2, "pick": 0, "said": ""}
	hud.note_in = 0.0
	scene = true
	_no_spot()
	_board_t = -1.0
	main.hero.stick = Vector2.ZERO
	main.sound.play("switch_big", null, -14.0, 1.6)


func _at_board(delta: float) -> void:
	var c: Node3D = main.club
	var f: Vector3 = c.mark("kitchen", "board_face")
	shoot(f + Vector3(-1.9, 0.05, 0.1), f, 40.0)
	if _board_t < 0.0:
		return
	_board_t -= delta
	if _board_t <= 0.0:
		_board_t = -1.0
		if hud.board.on[0]:
			_leave_board()
			_cold_opens()
		else: # it had gone: the two that always run come back
			hud.board.on = [false, true, false, true]
			hud.board.said = "Too much for the battery."
			c.back_light = Vector2(2.6, 0)
			main.sound.play("switch_big")


func _leave_board() -> void:
	hud.board = {}
	scene = false
	main.scene_over()


func key(e: InputEvent) -> bool:
	if hud.board.is_empty() or e.is_echo() or not e.is_pressed():
		return false
	var b: Dictionary = hud.board
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			for i in 5:
				if hud._switch(i).has_point(hud.get_local_mouse_position()):
					_flicked(i if i < 4 else -1)
		return true
	if e.is_action_pressed("left") or e.is_action_pressed("ui_left"):
		b.pick = posmod(b.pick - 1, 4)
	elif e.is_action_pressed("right") or e.is_action_pressed("ui_right"):
		b.pick = posmod(b.pick + 1, 4)
	elif e.is_action_pressed("jump") or e.is_action_pressed("ui_accept") or e is InputEventKey and e.is_action_pressed("use"):
		_flicked(b.pick)
	elif e.is_action_pressed("ui_cancel") or e is InputEventKey and e.keycode == KEY_Q:
		_flicked(-1)
	elif e is InputEventKey and e.keycode >= KEY_1 and e.keycode <= KEY_4:
		b.pick = e.keycode - KEY_1
		_flicked(b.pick)
	return true


func _flicked(i: int) -> void:
	if hud.board.is_empty() or _board_t > 0.0:
		return
	if i < 0:
		_leave_board()
		return
	var b: Dictionary = hud.board
	b.on[i] = not b.on[i]
	b.said = ""
	main.sound.play("switch_big", null, -4.0, 1.0 + 0.06 * i)
	var used := 0
	for k in 4:
		used += b.load[k] if b.on[k] else 0
	if used > b.most:
		b.said = "It goes out."
		b.on = [false, false, false, false]
		main.sound.play("lamp_out")
		main.club.back_light = Vector2.ZERO
		_board_t = 1.1
	elif b.on[0]:
		b.said = "The lift has power. The freezer has none."
		_board_t = 1.5


# ---------------------------------------------------------------- 8: they were only cold
func _cold_opens() -> void:
	var c: Node3D = main.club
	var h: Node3D = main.hero
	h.place(c.mark("kitchen", "board") + Vector3(-0.3, 0, 0), -PI / 2)
	film([
		{"begin": func():
			c.back_light = Vector2(0.55, 0)
			main.sound.music("", 0.3)
			_frozen()
			main.sound.play("bolt", Vector3(-23.4, 1.2, 318.3), 6.0, 0.6), "eye": [Vector3(-18.3, 1.45, 317.5), Vector3(-19.4, 1.45, 317.8)], "at": Vector3(-23.6, 1.25, 318.3), "lens": 36.0, "secs": 3.4, "tick": func(t, _d):
			if t > 0.9 and once("cold door"):
				c.door("cold", 1.0, 1.8, 1.0)
				main.sound.play("door_big", Vector3(-23.4, 1.2, 318.3), 4.0, 1.4)},
		{"begin": func(): main.sound.play("swell", null, -2.0), "eye": [Vector3(-22.6, 1.55, 318.2), Vector3(-23.0, 1.55, 318.2)], "at": Vector3(-25.6, 1.45, 318.3), "lens": 40.0, "secs": 2.4, "tick": func(t, _d):
			for v in out:
				v.glow = clampf((t - 0.7) * 2.0, 0.0, 2.0)},
		{"eye": [Vector3(-17.0, 1.50, 315.9), Vector3(-16.9, 1.50, 315.7)], "at": func(): return cinema.head("DOMINIC"), "lens": 28.0,
			"lines": [["DOMINIC", "\"Only cold.\"", 0.3]]},
	], func():
		reach(8)
		_thawed(), {"DOMINIC": h})


## Three of them, stiff, in the cold room.
func _frozen() -> void:
	out = []
	var n := 0
	for q in [[men[1], Vector3(-24.9, 0, 317.7)], [women[1], Vector3(-25.0, 0, 318.8)], [women[2], Vector3(-25.9, 0, 318.3)]]:
		var v: Node3D = q[0]
		v.returns = false
		v.health_max = 26.0
		v.home = q[1]
		v.home_yaw = PI / 2
		v.reset()
		v.glow = 0.0
		v.told = _at_work
		out.append(v)
		n += 1


## In the dark: their eyes, and the tube over the stove that cannot make up its mind.
func _thawed() -> void:
	var c: Node3D = main.club
	_staff_only()
	beat = "thawed"
	START = c.mark("kitchen", "board") + Vector3(-0.3, 0, 0)
	START_YAW = -PI / 2
	c.door("kitchen", 1.0, 0.0, -1.0)
	c.door("cold", 1.0, 0.0)
	_frozen()
	var i := 0
	for v in out:
		v.told = Callable()
		v.glow = 2.2
		v.mind.rouse(0.2 + 1.3 * i)
		i += 1
	pack.most = 1
	pack.gap = 1.0
	pack.quick = 0.88
	_flick = 0.0
	c.back_light = Vector2(0.30, 0)
	main.sound.music("club_fight", 0.6, -2.0)
	aim("Look for their eyes", null, [], 4.0)


func _thawed_beat(delta: float) -> void:
	var c: Node3D = main.club
	if main.hero.health < 55.0:
		teach("heal", 8.0)
	_flick -= delta
	if _flick < -0.85:
		_flick = randf_range(0.5, 1.5)
		main.sound.play("lamp_out", Vector3(-19, 3, 316), -10.0, 1.6)
	var on := _flick < 0.0 and fposmod(_flick, 0.42) > 0.14
	c.back_light = Vector2(0.30, 0.95 if on else 0.0)
	if out.any(func(v): return v.alive()):
		_quiet = 0.0
		return
	_quiet += delta
	c.back_light = Vector2(0.5, 1.0)
	if _quiet > 1.4:
		_quiet = 0.0
		reach(9)
		_back_rooms(true, true)
		talk([["DOMINIC", "Note to staff. Leave the freezer on."]])


# ---------------------------------------------------------------- the lift, and her office
## In at one pair of doors and out at another; `then` puts him there.
func _ride(from_door: String, from: Vector3, yaw: float, eye: Array, look_: Vector3, then: Callable, rows := []) -> void:
	var c: Node3D = main.club
	var h: Node3D = main.hero
	main.sound.play("lift_bell")
	film([
		{"begin": func():
			h.place(from, yaw)
			c.door(from_door, 1.0, 1.0), "eye": eye, "at": look_, "lens": 42.0, "secs": 2.6, "to_black": true, "tick": func(t, _d):
			h.cam_yaw = yaw + PI
			h.stick = Vector2(0, 0.40 if t > 1.0 and t < 1.7 else 0.0)},
		{"begin": func():
			hud.dark = 1.0
			main.sound.play("lift_run"), "eye": eye[0], "at": look_, "secs": 2.0, "tick": func(_t, _d): hud.dark = 1.0, "lines": rows},
	], func():
		h.stick = Vector2.ZERO
		c.door(from_door, 0.0, 0.0)
		main.sound.play("lift_bell")
		then.call())


func _lift_up() -> void:
	_ride("lift", Vector3(-12.85, 0, 312.3), PI, [Vector3(-12.2, 1.7, 315.3), Vector3(-12.3, 1.7, 314.7)], Vector3(-12.85, 1.3, 311.0), _office, [["DOMINIC", "Down needs a key. Up doesn't. Up, then.", 0.2]])


func _office() -> void:
	beat = "office"
	var c: Node3D = main.club
	var h: Node3D = main.hero
	START = c.mark("office", "office_in")
	START_YAW = -PI / 2
	h.place(START, START_YAW)
	spots.clear()
	box.visible = false
	c.door("lift_office", 1.0, 0.0)
	phone.visible = true
	main.sound.music("club_dread", 1.0, -5.0)
	aim("Find the key to the cellar", c.mark("office", "safe") + Vector3.UP * 1.5, ["Vesper's office. She'd keep it close."])
	spot(c.mark("office", "safe") + Vector3.UP * 1.0, "Take the key", _the_key, 1.9)
	spot(c.mark("office", "desk") + Vector3.UP * 1.0, "Read", _ledger, 1.8, false)
	spot(c.mark("office", "fire") + Vector3.UP * 1.8, "Look at the picture", _picture, 2.0, false)
	hud.dark = 1.0


func _ledger() -> void:
	read(["Vesper's day book", "Tuesday. Power off, as Herself promised. We kept 41 of the guests, and Ruth from the coats.", "Wednesday. She sat up and asked for music.", "Tonight she went out walking by herself, up Merrow Street. She came home smiling. She had met a child, she said, and the child was polite."], func():
		if once("read"):
			lines.say([["DOMINIC", "A child.", 0.5]]))


func _picture() -> void:
	read(["A picture, very old", "Isolde Vane. Harrow Point, 1689.", "", "The paint is cracked everywhere but the eyes."])


## The key; and the telephone, though there has been no power for two nights.
func _the_key() -> void:
	var c: Node3D = main.club
	var h: Node3D = main.hero
	var desk: Vector3 = c.mark("office", "desk")
	var fire: Vector3 = c.mark("office", "fire")
	var there := Vector3(20.8, 0, 304.6)
	main.sound.play("holster")
	main.said("You take the key to the cellar", 3.0)
	var pic := Vector3(19.2, 2.55, 302.05)
	film([
		{"begin": func():
			h.place(c.mark("office", "safe"), PI)
			main.sound.play("ring", desk, 4.0), "eye": [desk + Vector3(0.75, 1.40, 0.75), desk + Vector3(0.35, 1.25, 0.45)], "at": phone.position + Vector3(0, 0.05, 0), "lens": 34.0, "secs": 2.6},
		{"begin": func():
			h.place(there, -PI / 2)
			main.sound.play("ring", desk, 4.0), "eye": [there + Vector3(-1.5, 1.6, 0.4), there + Vector3(-1.35, 1.6, 0.35)], "at": func(): return cinema.head("DOMINIC"), "lens": 30.0, "tick": _on_the_phone,
			"lines": [["DOMINIC", "Yes?", 1.0], ["ISOLDE", "Mr. Rourke. You are in my house, and nobody has offered you anything.", 0.5]]},
		{"eye": [pic + Vector3(0.1, -0.9, 3.0), pic + Vector3(0.02, 0.12, 1.5)], "at": [pic + Vector3(0, -0.1, 0), pic + Vector3(0, 0.28, 0)], "lens": 32.0, "begin": func(): h.place(there + Vector3(2.0, 0, 1.5), -PI / 2),
			"lines": [["DOMINIC", "Who is this?"], ["ISOLDE", "You have been looking at me for a minute now.", 0.4]]},
		{"begin": func(): h.place(there, -PI / 2), "eye": [there + Vector3(-1.15, 1.62, 0.3), there + Vector3(-0.95, 1.62, 0.25)], "at": func(): return cinema.head("DOMINIC"), "lens": 28.0, "tail": 0.8, "tick": _on_the_phone,
			"lines": [["ISOLDE", "Do come down. I so dislike to eat alone."]]},
	], func():
		_hung_up()
		h.place(there, PI / 2)
		START = there
		aim("Take the lift down to Ruth", Vector3(24.4, 2.4, 306.7), ["Down, then."])
		spot(Vector3(24.4, 1.2, 306.7), "Go down", _lift_down, 2.0), {"DOMINIC": h}, {"DOMINIC": there + Vector3(-3, 1.4, 0.4)})


func _lift_down() -> void:
	_ride("lift_office", Vector3(23.2, 0, 306.7), PI / 2, [Vector3(20.6, 1.7, 306.2), Vector3(21.0, 1.7, 306.3)], Vector3(24.5, 1.3, 306.7), func():
		reach(10)
		_cellar()
		main.hero.place(START, START_YAW)
		hud.dark = 1.0)


# ---------------------------------------------------------------- 10: where the guests are kept
func _cellar() -> void:
	_staff_only()
	beat = "cellar"
	main.club.cellar_dark = -0.25
	var c: Node3D = main.club
	START = c.mark("cellar", "cellar_in") + Vector3(0, 0, 0.8)
	START_YAW = 0.0
	c.door("lift_cellar", 1.0, 0.0)
	main.sound.music("club_dread", 1.5, 1.0)
	_ruth_waits()
	aim("Find Ruth", c.mark("cellar", "ruth") + Vector3.UP * 1.6, ["All the way through."])
	spot(c.mark("cellar", "ledger") + Vector3.UP * 0.9 + Vector3(0, 0, -0.9), "Read", _the_list, 1.8, false)
	talk([["DOMINIC", "They're breathing. All of them.", 2.0], ["DOMINIC", "She isn't killing them. She's keeping them."]], 9.0)


func _the_list() -> void:
	read(["Kept for Herself", "Bed 1, sweet. Bed 2, sweet, complains.", "Beds 3 to 7, asleep.", "The coat woman: do not touch. Herself wants a word with her about a little girl."], func():
		if once("listed"):
			lines.say([["DOMINIC", "June.", 0.5]]))


func _ruth_waits() -> void:
	ruth.home = main.club.mark("cellar", "ruth")
	ruth.home_yaw = PI - 0.2
	ruth.returns = false
	ruth.reset()
	ruth.apart = true
	ruth.told = _at_work
	ruth.glow = 0.0
	ruth.take_stance("ref_kneel")
	ruth.pose_at = 1.5


func _cellar_beat(_delta: float) -> void:
	hud.dark = move_toward(hud.dark, 0.0, _delta * 0.9)
	var r: Vector3 = main.club.mark("cellar", "ruth")
	if main.hero.global_position.distance_to(r) < 5.0:
		_found()


## Ruth; and the one who has been standing behind him.
func _found() -> void:
	var c: Node3D = main.club
	var h: Node3D = main.hero
	var r: Vector3 = c.mark("cellar", "ruth")
	var him := r + Vector3(0.5, 0, -1.7)
	var her := Vector3(21.6, 0, 327.6)
	hud.dark = 0.0
	h.place(him, atan2(r.x - him.x, r.z - him.z))
	var his := func() -> Vector3: return cinema.head("DOMINIC")
	var hers := func() -> Vector3: return cinema.head("VESPER")
	beat = "found"
	c.cellar_dark = -0.55
	var comes := func() -> void:
		vesper.home = her + Vector3(0, 0, -2.5)
		vesper.home_yaw = 0.0
		vesper.returns = false
		vesper.reset()
		vesper.apart = true
		vesper.told = func(v, d): v.walk(Vector3(0, 0, 1), 1.0, d) if v.global_position.z < her.z else _at_work(v, d)
	film([
		{"eye": [r + Vector3(3.0, 1.30, -0.3), r + Vector3(2.75, 1.32, -0.35)], "at": r + Vector3(0.2, 1.16, -0.85), "lens": 47.0,
			"lines": [["RUTH", "Please. I only do the coats.", 0.5], ["DOMINIC", "Ruth? June sent me. She's locked in, and she's safe."]]},
		{"begin": func():
			ruth.pose_at = -1.0
			ruth.take_stance(""), "eye": [r + Vector3(0.55, 1.45, -1.35), r + Vector3(0.45, 1.5, -1.2)], "at": func(): return cinema.head("RUTH"), "lens": 28.0,
			"lines": [["RUTH", "She's seven. I told her six o'clock.", 0.4], ["DOMINIC", "And soup. I read your coats."]]},
		{"begin": comes, "eye": [r + Vector3(2.9, 1.35, -0.6), r + Vector3(2.7, 1.38, -0.9)], "at": Vector3(21.3, 1.35, 328.0), "lens": 36.0,
			"lines": [["VESPER", "My door. My floor. My freezer.", 0.6]]},
		{"begin": func():
			h.place(him, atan2(her.x - him.x, her.z - him.z))
			c.cellar_dark = -0.35, "eye": [him + Vector3(-0.35, 1.58, -1.55), him + Vector3(-0.25, 1.58, -1.4)], "at": his, "lens": 27.0,
			"lines": [["DOMINIC", "Send me the bill."]]},
		{"eye": [her + Vector3(0.45, 1.5, 1.35), her + Vector3(0.35, 1.52, 1.2)], "at": hers, "lens": 25.0,
			"lines": [["VESPER", "Three centuries I have kept her glass full. You'll do for a sip."]]},
		{"eye": [him + Vector3(-0.30, 1.60, -1.2), him + Vector3(-0.22, 1.60, -1.05)], "at": his, "lens": 25.0,
			"lines": [["DOMINIC", "Ruth. Don't look."]]},
		{"begin": func():
			main.sound.play("hiss", null, 4.0, 0.8), "eye": [her + Vector3(0.12, 1.50, 1.0), her + Vector3(0.05, 1.52, 0.85)], "at": hers, "lens": 24.0, "secs": 1.3, "tick": func(t, _d):
			vesper.glow = 1.0 + t
			vesper.say = clampf(t * 2.0, 0.0, 1.0)},
	], func():
		reach(11)
		_her_fight(), {"DOMINIC": h, "RUTH": ruth, "VESPER": vesper}, {"DOMINIC": "RUTH", "RUTH": "DOMINIC", "VESPER": "DOMINIC"})


# ---------------------------------------------------------------- 11: Vesper
func _her_fight() -> void:
	_staff_only()
	beat = "vesper"
	main.club.cellar_dark = -0.25
	_phase = 0
	var c: Node3D = main.club
	START = Vector3(21.0, 0, 332.6)
	START_YAW = PI
	main.hero.place(START, START_YAW)
	_ruth_waits()
	ruth.home = Vector3(27.0, 0, 336.6)
	_ruth_hides()
	_comes(vesper, Vector3(21.6, 0, 325.6), 0.3, 170.0)
	vesper.proud = true
	pack.most = 1
	pack.gap = 0.75
	pack.quick = 1.15
	main.sound.music("club_fight", 0.3, 1.0)
	aim("Finish Vesper", null, [], 4.0)


func _ruth_hides() -> void:
	ruth.global_position = Vector3(26.2, 0, 336.9)
	ruth.model.rotation.y = PI
	ruth.shape.disabled = true


## Wounded, she puts the lamps out and calls for help; and once more alone, in the red of the tanks.
func _vesper_beat(delta: float) -> void:
	var c: Node3D = main.club
	if main.hero.health < 55.0:
		teach("heal", 8.0)
	var left: float = vesper.health / vesper.health_max
	if _phase == 0 and left < 0.62 and vesper.state == vesper.STAND:
		_phase = 1
		_t = 0.0
		c.cellar_dark = 0.80
		main.sound.play("lamp_out", null, 2.0)
		main.sound.play("hiss", null, 0.0, 0.7)
		main.effects.puff(vesper.global_position + Vector3.UP, 1.6)
		var p := near_him(6.5, 11.0)
		if p != Vector3.INF:
			vesper.global_position = Vector3(p.x, 0, p.z)
			vesper.mind._path.clear()
		vesper.glow = 2.4
		pack.most = 2
		var q := near_him(7.0, 12.0)
		_comes(women[0], q if q != Vector3.INF else Vector3(21.5, 0, 320.5), 0.6, 26.0)
		women[0].glow = 2.2
		talk([["VESPER", "You see so badly, you people."]], 2.0)
	elif _phase == 1 and _t > 6.0 and left < 0.34:
		_phase = 2
		c.cellar_dark = 0.30
		main.sound.play("switch_big", null, -6.0, 0.7)
		pack.quick = 1.25
		talk([["VESPER", "Enough. Enough!"]], 2.0)


## Beaten: she has something to say before she goes.
func _her_last() -> void:
	var c: Node3D = main.club
	var h: Node3D = main.hero
	for v in out:
		if v != vesper and v.alive():
			v.hurt(500.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
	beat = "her last"
	var at_: Vector3 = pack.way.room_near(vesper.global_position)
	at_.x = 21.5 # (between the pillars, wherever she went down)
	at_.z = 326.6 if at_.z < 327.8 else 331.6 # (nobody talks right under a lamp)
	var him := at_ + Vector3(0, 0, 1.75)
	main.sound.music("club_dread", 1.0, 0.0)
	main.sound.play("growl", null, 0.0, 1.4)
	var hers := func() -> Vector3: return cinema.head("VESPER")
	var his := func() -> Vector3: return cinema.head("DOMINIC")
	film([
		{"begin": func():
			c.cellar_dark = -0.45
			h.place(him, PI)
			vesper.home = at_
			vesper.home_yaw = 0.0
			vesper.reset()
			vesper.apart = true
			vesper.told = _at_work
			vesper.take_stance("ref_kneel")
			vesper.pose_at = 1.5, "eye": [him + Vector3(0.8, 1.75, 1.3), him + Vector3(0.7, 1.7, 1.1)], "at": at_ + Vector3(0, 0.95, 0), "lens": 38.0, "secs": 2.2},
		{"eye": [at_ + Vector3(0.35, 1.05, 1.35), at_ + Vector3(0.28, 1.08, 1.2)], "at": hers, "lens": 28.0,
			"lines": [["VESPER", "She has already been out tonight, you know. She kissed a little girl's hand."]]},
		{"eye": [at_ + Vector3(-0.3, 1.2, 0.2), at_ + Vector3(-0.22, 1.25, 0.35)], "at": his, "lens": 27.0,
			"lines": [["DOMINIC", "...", 0.3]]},
		{"eye": [at_ + Vector3(0.22, 1.08, 1.05), at_ + Vector3(0.16, 1.10, 0.92)], "at": hers, "lens": 25.0,
			"lines": [["VESPER", "And you told them she was clean. How funny.", 0.2]]},
		{"begin": func():
			h.attack_down()
			h.attack_up(), "eye": [at_ + Vector3(2.45, 1.25, 1.5), at_ + Vector3(2.3, 1.2, 1.4)], "at": at_ + Vector3(0, 1.05, 0.75), "lens": 46.0, "secs": 2.6, "tick": func(t, _d):
			if t > 0.5 and once("ends"):
				vesper.apart = false
				vesper.told = Callable()
				vesper.hurt(500.0, true, vesper.chest_at(), Vector3.RIGHT, h.global_position)},
	], func():
		if vesper.alive() or vesper.apart:
			kills += 1
		vesper.leave()
		reach(12)
		_free(), {"DOMINIC": h, "VESPER": vesper}, {"DOMINIC": "VESPER", "VESPER": "DOMINIC"})


# ---------------------------------------------------------------- 12: the coat woman goes home
func _free() -> void:
	_staff_only()
	beat = "free"
	main.club.cellar_dark = -0.35
	var c: Node3D = main.club
	START = Vector3(21.2, 0, 331.0)
	START_YAW = 0.0
	main.hero.place(START, START_YAW)
	c.door("lift_cellar", 1.0, 0.0)
	_ruth_waits()
	ruth.pose_at = -1.0
	ruth.take_stance("")
	main.sound.music("club_dread", 2.0, -3.0)
	aim("Talk to Ruth", ruth.home + Vector3.UP * 1.7, ["She's by the gate."])
	spot(ruth.home + Vector3.UP * 1.2, "Talk to her", _last_film, 2.4)


func _last_film() -> void:
	var c: Node3D = main.club
	var h: Node3D = main.hero
	var r: Vector3 = ruth.home
	var him := r + Vector3(0.9, 0, -1.3)
	var gate: Vector3 = Vector3(21.5, 0, 336.3)
	var she := Vector3(21.5, 0, 349.5)
	beat = "last"
	c.cellar_dark = -0.60
	h.place(him, atan2(r.x - him.x, r.z - him.z))
	film([
		{"eye": [r + Vector3(2.9, 1.5, 0.1), r + Vector3(2.65, 1.52, 0.0)], "at": r + Vector3(0.4, 1.38, -0.65), "lens": 44.0,
			"lines": [["DOMINIC", "The lift's running. Get them up, all of them, and go to Dove Laundry. Knock."]]},
		{"eye": [r + Vector3(0.75, 1.55, -1.05), r + Vector3(0.62, 1.55, -0.9)], "at": func(): return cinema.head("RUTH"), "lens": 28.0,
			"lines": [["RUTH", "June. Did one of them touch her?", 0.4]]},
		{"eye": [r + Vector3(0.62, 1.55, 0.10), r + Vector3(0.66, 1.56, 0.0)], "at": func(): return cinema.head("DOMINIC"), "lens": 27.0,
			"lines": [["DOMINIC", "...", 0.4], ["DOMINIC", "She's clean."]]},
		# and then it gets cold
		{"begin": func():
			ruth.leave()
			main.sound.music("", 1.2)
			main.sound.play("swell", null, 0.0)
			c.cellar_dark = 0.20
			gown.position = she
			gown.rotation.y = PI
			gown.visible = true
			h.place(gate + Vector3(0, 0, -1.6), 0.0), "eye": [gate + Vector3(0.75, 1.75, -3.6), gate + Vector3(0.6, 1.72, -3.1)], "at": Vector3(21.5, 1.35, 345.0), "lens": 32.0, "look": {"DOMINIC": she + Vector3.UP * 1.5}, "secs": 3.0,
			"lines": [["ISOLDE", "Mr. Rourke. You have let in the cold.", 1.4]]},
		{"eye": [gate + Vector3(-0.35, 1.55, 0.75), gate + Vector3(-0.28, 1.56, 0.55)], "at": func(): return cinema.head("DOMINIC"), "lens": 27.0, "look": {"DOMINIC": she + Vector3.UP * 1.5},
			"lines": [["DOMINIC", "Isolde Vane."], ["ISOLDE", "The child said thank you. Do you know how rare that is?"]]},
		{"eye": [Vector3(21.5, 1.45, 340.5), Vector3(21.5, 1.5, 342.5)], "at": she + Vector3(0, 1.35, 0), "lens": 28.0, "tick": func(t, _d): gown.position.z = 349.5 - minf(t, 6.0) * 0.12,
			"lines": [["DOMINIC", "Stay away from her."], ["ISOLDE", "She is mine already. So, I think, are you.", 0.5]]},
		{"begin": func():
			main.sound.play("lamp_out", null, 4.0)
			c.cellar_dark = 1.0
			gown.visible = false, "look": {"DOMINIC": she + Vector3.UP * 1.5}, "eye": gate + Vector3(-0.28, 1.56, 0.55), "at": func(): return cinema.head("DOMINIC"), "lens": 27.0, "secs": 2.0, "tick": func(t, _d): hud.dark = smoothstep(0.7, 1.8, t)},
	], _card, {"DOMINIC": h, "RUTH": ruth}, {"DOMINIC": "RUTH", "RUTH": "DOMINIC"})


func _card() -> void:
	beat = "card"
	scene = true
	_t = 0.0
	hud.dark = 1.0


func _scene(delta: float) -> void:
	if not hud.board.is_empty():
		_at_board(delta)
		return
	hud.card = ["The Lantern", "To be continued.  %d:%02d,  %d turned to ash" % [int(secs) / 60, int(secs) % 60, kills]]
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
