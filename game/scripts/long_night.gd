extends "res://scripts/mission.gd"
## The Long Night, beats 1 to 3 (docs/CAMPAIGN.md): Merrow Street in the blackout, twelve years ago. Up the street
## with the lamps going out behind him, the dead driver of the number 14, and three at Dove Laundry's door with a
## child behind it. It ends at that door, with a reason to go into the club, and goes straight on in lantern.gd.
##
## The street is walked from its north end (z -92) towards +z: Canal at -14, the bus's front at 18.5, The Lantern at
## 21 on the left, the laundry at 52 on the right.
## Checkpoints: 1 past Canal, before the bus; 2 the driver is ash; 3 so are the three at the door.

const Kit = preload("res://scripts/mesh_kit.gd")
const Vehicles = preload("res://scripts/vehicles.gd")

const FIRST := Vector3(-0.6, 0, -92.0)
const BY_BUS := Vector3(-3.2, 0, -5.0)
const AFTER_BUS := Vector3(-3.6, 0, 24.5)
const DRIVER := Vector3(-7.3, 0, 22.2) # before his own windscreen, in its lights
const PHONE := Vector3(-13.0, 0.15, -53.35)
const PIPE := Vector3(-10.4, 0, 58.2)
const DARK_AT := 18.0 # metres past a pair of lamps, and it goes
const BLACKOUT := 0.9
const NIGHTFALL := -112.0

var driver: Node3D
var runner: Node3D
var watcher: Node3D
var knock: Array = [] # the three at the door; the last is the one who holds back
var things := Node3D.new() # what lies about on this night only
var pipe: MeshInstance3D
var beat := ""
var _dark_to := NIGHTFALL # lamps up to here are out
var _dying_lamp := 999.0 # the pair that is going now
var _lamp_t := 0.0
var _ring_t := 0.0 # till the next ring; below -1: it does not ring (any more)
var _rings := 0
var _call := 0
var _call_t := 0.0
var _seen_t := -1.0 # seconds since the driver noticed him
var _fight_t := -1.0 # since those at the door did
var _pounds := 0
var _errand := ""
var _errand_t := 0.0
var _done_t := 0.0
var _open := 0.0
var heard_her := false # he answered the phone
var _flees: RefCounted # the car that is going by (traffic.gd)
var feeder: Node3D # in the opening: who is at somebody's throat
var victim: Node3D # who is lying there in the opening
var car := Node3D.new()


func setup(m: Node) -> void:
	name = "LongNight"
	NAME = "long_night"
	TITLE = "The Long Night"
	POINTS = 3
	driver = m.vampire("Walter", "busman", DRIVER, PI, 0, 44.0) # the driver of the 14; he is in no other mode
	driver.pack = m.modes.practice.pack
	driver.mind.pack = driver.pack
	super(m)
	var by := {}
	for v in m.vampires:
		by[v.kind] = v
	runner = by.Fledgling2
	watcher = by.Fledgling5
	feeder = by.Fledgling4
	victim = by.Fledgling3
	knock = [by.Fledgling3, by.Fledgling5, by.Fledgling4]
	_lay_out()


## A burst suitcase, a pair of shoes, the marks of somebody dragged round the corner of Canal, and the pole.
func _lay_out() -> void:
	var k := Kit.new()
	var red := Color(0.16, 0.07, 0.035)
	var o := Vector3(0.9, 0.0, -73.0)
	var y: float = Street.ground_y(o.x, o.z)
	var f := Kit.Frame.new(o + Vector3.UP * y, Vector3(-0.8, 0, -0.6).normalized())
	k.box(f, -0.36, 0.36, 0.0, 0.17, -0.24, 0.24, red, Kit.PAINT, 0.35, false, true)
	k.box(f, -0.33, 0.33, 0.165, 0.175, -0.21, 0.21, red * 0.35, Kit.PAINT, 0.1, false, true)
	k.box(f, -0.36, 0.36, 0.05, 0.56, -0.34, -0.27, red * 0.8, Kit.PAINT, 0.35, true, true)
	var n := 0
	for c in [[-0.62, 0.52, 0.62, 0.40, Color(0.30, 0.28, 0.24)], [0.42, 0.70, 0.50, 0.62, Color(0.07, 0.10, 0.15)], [1.05, 0.12, 0.42, 0.50, Color(0.20, 0.13, 0.07)], [-0.12, 1.25, 0.60, 0.36, Color(0.32, 0.30, 0.28)], [0.02, 0.10, 0.66, 0.40, Color(0.17, 0.07, 0.08)], [0.75, 1.75, 0.36, 0.5, Color(0.28, 0.27, 0.25)]]:
		n += 1
		_cloth(k, f.at(c[0], 0.17 if c[1] < 0.11 and c[0] < 0.5 else 0.0, c[1]), n * 1.3, Vector2(c[2], c[3]), c[4], n)
	# one shoe, and four metres on the other: small ones
	for s in [[Vector3(-2.6, 0, -33.2), 0.4], [Vector3(-3.5, 0, -29.6), 2.2]]:
		var g := Kit.Frame.new(s[0] + Vector3.UP * Street.ground_y(s[0].x, s[0].z), Vector3(sin(s[1]), 0, cos(s[1])))
		k.box(g, -0.04, 0.04, 0.0, 0.035, -0.11, 0.11, Color(0.17, 0.04, 0.035), Kit.PAINT, 0.6, false, true)
		k.box(g, -0.038, 0.038, 0.03, 0.075, -0.11, 0.01, Color(0.17, 0.04, 0.035), Kit.PAINT, 0.6, false, true)
	# dragged: two dark lines that start by the second shoe and go round the corner
	var way := [Vector2(-3.7, -29.2), Vector2(-4.3, -26.0), Vector2(-5.6, -22.6), Vector2(-8.4, -19.8), Vector2(-12.4, -18.2), Vector2(-17.0, -17.6), Vector2(-22.0, -17.4)]
	for i in way.size() - 1:
		var a: Vector2 = way[i]
		var b: Vector2 = way[i + 1]
		var side := (b - a).normalized().orthogonal()
		for l in [-0.17, 0.15]:
			var w := 0.055 + 0.02 * sin(i * 2.3 + l)
			var q: Array = []
			for p in [a + side * (l - w), a + side * (l + w), b + side * (l + w), b + side * (l - w)]:
				q.append(Vector3(p.x, Street.ground_y(p.x, p.y) + 0.014, p.y))
			k.quad(q[0], q[1], q[2], q[3], Color(0.20, 0.022, 0.018), Kit.PAINT, 0.8)
	_payphone(k)
	add_child(things)
	k.commit(things, "Left", main.street.mats.city, main.street.mats.glow, main.street.mats.cards)
	# the pole: 1.15 m of scaffold tube, its grip a hand's breadth from one end
	var t := Kit.new()
	t.tube(Vector3(0, 0, -0.14), Vector3(0, 0, 1.01), 0.024, 0.024, 7, Color(0.34, 0.33, 0.31), Kit.PAINT, 0.6, true)
	var hold := Node3D.new()
	t.commit(hold, "Pole", main.street.mats.city, main.street.mats.glow, main.street.mats.cards)
	pipe = hold.get_child(0)
	hold.remove_child(pipe)
	hold.free()
	var stuff := ShaderMaterial.new() # (it moves about: people's material, which goes by where the node is)
	stuff.shader = load("res://shaders/character.gdshader")
	stuff.set_shader_parameter("spill_map", main.street.spill_tex)
	for q in [["albedo_tex", Color(0.46, 0.44, 0.41)], ["orm_tex", Color(1.0, 0.42, 0.75)], ["normal_tex", Color(0.5, 0.5, 1.0)]]:
		stuff.set_shader_parameter(q[0], main.hero.pistol._spots([q[1]]))
	for q in [["metal", -1.0], ["gloss", 0.4], ["rim", 0.8], ["lift", 0.5]]:
		stuff.set_shader_parameter(q[0], q[1])
	pipe.material_override = stuff
	things.add_child(pipe)
	_make_car()
	things.visible = false


func _make_car() -> void:
	var at_ := Vector3(1.2, 0, -105.6)
	var st: Node3D = main.street
	var mesh: Mesh = load("res://assets/vehicles/sedan70.res")
	var bb := mesh.get_aabb()
	var want: Vector3 = st.WS.SEDAN
	var mm := MultiMesh.new() # (the cars' material reads its paint from there)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(want.y / bb.size.x, want.z / bb.size.y, want.x / bb.size.z)), at_))
	mm.set_instance_color(0, Color(0.02, 0.022, 0.03))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = st.mats.sedan70
	car.add_child(mi)
	var k := Kit.new()
	Vehicles.car_lights(k, st.fac, at_, Vector3(0, 0, 1), want, false, "head")
	k.commit(car, "Lights", st.mats.city, st.mats.glow, st.mats.cards)
	things.add_child(car)


## Something to wear, thrown down: a rag of soft folds.
func _cloth(k: RefCounted, at_: Vector3, yaw: float, size: Vector2, tint: Color, n: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var p := func(i: int, j: int) -> Vector3:
		var u := i / 9.0 - 0.5
		var v := j / 9.0 - 0.5
		var edge := maxf(absf(u), absf(v)) * 2.0
		var out := 1.0 + 0.22 * sin(atan2(v, u) * 3.0 + n) + 0.12 * sin(atan2(v, u) * 7.0 + n * 2.0)
		var y := 0.006 + (1.0 - edge * edge) * (0.035 + 0.022 * sin(i * 1.1 + n) * cos(j * 0.9 + n * 3.0))
		return at_ + b * Vector3(u * size.x * out, y, v * size.y * out)
	for i in 9:
		for j in 9:
			k.quad(p.call(i, j), p.call(i, j + 1), p.call(i + 1, j + 1), p.call(i + 1, j), tint, Kit.PAINT, 0.12)


## On the wall by the locksmith's: the old line has its own current, so it can still ring.
func _payphone(k: RefCounted) -> void:
	var f := Kit.Frame.new(PHONE, Vector3(1, 0, 0))
	var steel := Color(0.30, 0.31, 0.32)
	var blue := Color(0.05, 0.09, 0.17)
	k.box(f, -0.33, 0.33, 0.85, 1.95, 0.0, 0.05, blue, Kit.PAINT, 0.4)
	for x in [-0.33, 0.29]:
		k.box(f, x, x + 0.04, 0.95, 1.95, 0.05, 0.34, blue, Kit.PAINT, 0.4)
	k.box(f, -0.33, 0.33, 1.95, 2.02, 0.0, 0.36, blue, Kit.PAINT, 0.4)
	k.box(f, -0.33, 0.33, 0.95, 0.99, 0.05, 0.30, steel, Kit.PAINT, 0.6)
	k.box(f, -0.14, 0.20, 1.12, 1.66, 0.05, 0.19, Color(0.045, 0.045, 0.05), Kit.PAINT, 0.6)
	k.box(f, -0.02, 0.15, 1.28, 1.46, 0.19, 0.205, steel, Kit.PAINT, 0.7)
	k.box(f, -0.01, 0.08, 1.54, 1.58, 0.19, 0.20, steel, Kit.PAINT, 0.7)
	k.tube(f.at(-0.21, 1.24, 0.15), f.at(-0.21, 1.50, 0.15), 0.017, 0.017, 6, Color(0.03, 0.03, 0.033), Kit.PAINT, 0.7)
	for y in [1.22, 1.52]:
		k.box(f, -0.24, -0.18, y - 0.03, y + 0.03, 0.09, 0.18, Color(0.03, 0.03, 0.033), Kit.PAINT, 0.7, true, true)
	k.tube(f.at(-0.21, 1.20, 0.13), f.at(-0.10, 1.04, 0.16), 0.008, 0.008, 5, steel, Kit.PAINT, 0.6)
	k.tube(f.at(-0.10, 1.04, 0.16), f.at(0.02, 1.13, 0.12), 0.008, 0.008, 5, steel, Kit.PAINT, 0.6)
	k.box(f, -0.29, 0.29, 1.76, 1.93, 0.30, 0.345, Color(0.45, 0.43, 0.36), Kit.PAINT, 0.3)


func _pipe_back() -> void:
	for v in main.vampires:
		v.drop()
	if pipe.get_parent() != things:
		pipe.get_parent().remove_child(pipe)
		things.add_child(pipe)
	pipe.transform = Transform3D(Basis(Vector3.UP, 0.35), PIPE + Vector3.UP * (Street.ground_y(PIPE.x, PIPE.z) + 0.03))
	pipe.visible = true


func _door() -> Dictionary:
	return main.street.laundry


func _set_out(n: int) -> void:
	things.visible = true
	_pipe_back()
	_open = 0.0
	main.street.open_laundry(0.0)
	_dying_lamp = 999.0
	_ring_t = -9.0
	_rings = 0
	_call = 0
	_call_t = 0.0
	_seen_t = -1.0
	_fight_t = -1.0
	_pounds = 0
	_errand = ""
	_errand_t = 0.0
	_done_t = 0.0
	_flees = null
	START_YAW = 0.0
	_dark_to = [NIGHTFALL, -27.0, -27.0, 1.0][n]
	pack.on = true
	for i in 2:
		main.street.gate(i, n > 0)
	match n:
		0:
			START = FIRST
			heard_her = false
			_opening()
		1:
			START = BY_BUS
			_to_bus()
		2:
			START = AFTER_BUS
			_to_lantern()
		3:
			var d := _door()
			START = d.pos + d.normal * 1.45
			START_YAW = atan2(-d.normal.x, -d.normal.z)
			_ending()
	_lamps(0.0)


func end() -> void:
	super()
	things.visible = false
	_pipe_back()
	main.hero.model.visible = true
	main.street.open_laundry(0.0)
	Street.lamps()
	START = FIRST
	START_YAW = 0.0


## A talk that is not repeated when he tries again.
func talk(rows: Array, late := 99.0) -> void:
	if not again:
		lines.say(rows, late)


## Everything he passes goes dark behind him.
func _lamps(delta: float) -> void:
	var z: float = main.hero.global_position.z
	var power := 1.0
	if _dying_lamp < 900.0:
		_lamp_t -= delta
		var s := sin(_lamp_t * 31.0) + sin(_lamp_t * 47.3 + 1.0) + sin(_lamp_t * 13.1)
		power = 0.12 if s > 0.75 else (0.55 if s > 0.1 else 1.0)
		if _lamp_t < 0.35:
			power *= 0.35
		if _lamp_t <= 0.0:
			_dark_to = _dying_lamp + 1.0
			_dying_lamp = 999.0
			power = 1.0
	elif not scene and beat != "laundry" and beat != "fight":
		var next: float = 28.0 * ceilf(_dark_to / 28.0)
		if z > next + DARK_AT and next < 14.0:
			_lamp_goes(next, 1.6)
	Street.lamps(_dark_to, _dying_lamp, power, BLACKOUT)


func _lamp_goes(z: float, secs: float) -> void:
	_dying_lamp = z
	_lamp_t = secs
	if secs < 3.0:
		main.sound.play("lamp", Vector3(8.0 if main.hero.global_position.x > 0.0 else -8.0, 5.0, z), 6.0)


# ---------------------------------------------------------------- the opening
## Who he is, what has happened to the city, who else is there, and what he is to do: for somebody who knows nothing.
func _opening() -> void:
	beat = "walk"
	if again:
		_walk()
		return
	var h: Node3D = main.hero
	var me := func() -> Vector3: return h.global_position + Vector3.UP * 1.62
	pack.on = false
	lines.radio = true
	_car(true)
	h.place(GATE, 0.0)
	h.pistol.rounds = 7
	film([
		{"eye": [Vector3(0, 104, -126), Vector3(3, 36, -113)], "at": [Vector3(0, 0, 30), Vector3(0, 5, 14)], "lens": 50.0, "soft": true, "fade_in": 1.6, "secs": 8.5, "caption": ["Harrow Point", "Twelve years ago. The second night without power"],
			"lines": [["TESS", "Two nights without power, Dom. And something has come up from under the city.", 1.2]]},
		{"eye": [Vector3(-4.6, 0.75, -101.6), Vector3(-4.0, 0.95, -101.9)], "at": func(): return Vector3(h.global_position.x * 0.5, 1.22, lerpf(h.global_position.z, -104.6, 0.35)), "lens": 40.0, "tick": _by_car,
			"lines": [["DOMINIC", "Vampires. You can say it.", 0.3], ["TESS", "Vampires. They're feeding in the streets. The Lamplighters sent six of us to stop it."]]},
		{"begin": func(): h.place(GATE, 0.0), "eye": [Vector3(0.9, 1.05, -91.6), Vector3(0.75, 1.15, -90.7)], "at": me, "lens": [30.0, 27.0], "tick": _comes_on,
			"lines": [["TESS", "First real job, little brother. Nervous?"], ["DOMINIC", "I'm twenty-two. I'm never nervous."]]},
		{"begin": func(): _feeding(), "eye": [FEED + Vector3(1.9, 0.55, 2.4), FEED + Vector3(1.55, 0.62, 2.0)], "at": [FEED + Vector3(0, 0.55, 0), FEED + Vector3(-0.05, 0.75, 0)], "lens": 34.0, "secs": 3.6, "tick": _feeds},
		{"begin": func(): _checks_gun(), "eye": [Vector3(-0.15, 1.50, -90.4), Vector3(-0.25, 1.52, -90.55)], "at": Vector3(-0.66, 1.30, -92.0), "lens": 43.0, "tick": _behind_you, "look": {"DOMINIC": func(): return h.global_position + Vector3(-0.1, 1.0, 1.0)},
			"lines": [["TESS", "They all come out of one place. A nightclub. The Lantern."], ["DOMINIC", "The vampires have a nightclub."], ["TESS", "Far end of Merrow Street. Find the way down. Don't dance."]]},
		{"begin": func(): h.pistol.stow(), "eye": [Vector3(-2.5, 0.75, -95.7), Vector3(-2.1, 0.85, -95.0)], "at": [Vector3(0.1, 1.9, -86.0), Vector3(0.0, 1.8, -86.0)], "lens": 42.0,
			"lines": [["DOMINIC", "And where are you?"], ["TESS", "Other side of the city. I'm on the radio. You're not alone."]]},
	], _opened, {"DOMINIC": h})


const GATE := Vector3(-0.6, 0, -96.4)
const FEED := Vector3(3.0, 0, -66.0)


func _opened() -> void:
	runner.leave()
	feeder.leave()
	victim.leave()
	pack.on = true
	main.hero.pistol.reset()
	main.hero.place(FIRST, 0.0)
	_walk()


## The car he came in, stopped at the barrier with its lights on: it stays there.
func _car(yes: bool) -> void:
	car.visible = yes


func _by_car(t: float, _delta: float) -> void:
	var h: Node3D = main.hero
	if t < 0.1 and once("car door"):
		main.sound.play("pound", car.position, 2.0, 0.8)
	h.cam_yaw = PI
	h.global_position = Vector3(-1.35 , 0, -105.2) + Vector3(0, 0, minf(t * 0.42, 2.1))
	h.stick = Vector2(0, 0.28) if t < 5.0 else Vector2.ZERO


func _comes_on(t: float, _delta: float) -> void:
	main.hero.cam_yaw = PI
	main.hero.stick = Vector2(0, 0.42) if t < 3.2 else Vector2.ZERO


func _feeding() -> void:
	main.hero.stick = Vector2.ZERO
	feeder.home = FEED + Vector3(-0.35, 0, -0.35)
	feeder.home_yaw = 0.75
	feeder.returns = false
	feeder.reset()
	feeder.told = _held
	feeder.take_stance("ref_pick_up")
	feeder.pose_at = 0.5
	feeder.glow = 0.5
	victim.home = FEED + Vector3(0.25, 0, 0.30)
	victim.home_yaw = 2.2
	victim.returns = false
	victim.reset()
	victim.told = _held
	victim.take_stance("ref_knocked")
	victim.pose_at = 1.05
	victim.glow = 0.0


func _held(_v: Node3D, _delta: float) -> void:
	pass


func _feeds(t: float, _delta: float) -> void:
	feeder.pose_at = 0.50 + 0.05 * sin(t * 5.0) - 0.12 * smoothstep(1.7, 2.3, t)
	if t > 0.3 and once("fed"):
		main.sound.play("flesh", FEED, 3.0, 0.7)
	if t > 1.8:
		feeder.looks_to = main.cam.global_position
		feeder.glow = 1.6
		if once("fed2"):
			main.sound.play("hiss", FEED, 6.0, 0.9)


func _checks_gun() -> void:
	feeder.leave()
	victim.leave()
	var h: Node3D = main.hero
	h.place(Vector3(-0.72, 0, -92.0), 0.0)
	h.pistol.rounds = 7
	h.reload_down()
	runner.home = Vector3(6.5, 0, -97.6)
	runner.home_yaw = -PI / 2
	runner.returns = false
	runner.reset()
	runner.told = _held


## A woman goes by behind him, and he does not see her.
func _behind_you(t: float, delta: float) -> void:
	var h: Node3D = main.hero
	if t < 5.5:
		h.calm = 0.0 # (he keeps it in his hand)
	if t > 1.3 and h.pistol.mode == h.pistol.HAND and h.pistol.reload < 0.0 and h.pistol.rounds < 10 and once("mag"):
		h.pistol.begin_reload()
	if t > 3.0 and runner.model.visible:
		runner.walk(Vector3(-1, 0, 0), 1.25, delta)
		if runner.global_position.x < -7.0:
			runner.leave()
	if t > 5.0 and once("swell"):
		main.sound.play("swell", null, -6.0)


func _always(delta: float) -> void:
	if scene:
		_lamps(delta)


# ---------------------------------------------------------------- 1: stay on the lights
func _walk() -> void:
	beat = "walk"
	aim("Walk to The Lantern", main.street.club_door.pos + Vector3.UP * 2.4, ["Keep walking, Dom. Stay on the lights.", "You've stopped. Don't stop.", "The Lantern. End of the street, big door."])
	teach("move", 14.0)


func _beat(delta: float) -> void:
	_lamps(delta)
	_cars()
	match beat:
		"walk":
			_walking(delta)
		"bus":
			_bus(delta)
		"lantern", "knock", "fight":
			_laundry(delta)


## Whoever still has a car is leaving the city, along the outer lanes; he walks between them. None where he has to
## fight: they thin out as he comes to the bus and to the laundry, and are back afterwards. Two of them come faster
## than the rest, one on either side of the bus.
func _cars() -> void:
	var h: Vector3 = main.hero.global_position
	var t: Node3D = main.traffic
	match beat:
		"walk":
			flow([0, 3])
		"bus":
			flow([0] if h.z < 2.0 else [])
		"lantern":
			flow([0])
		"knock":
			flow([0] if h.distance_to(_door().pos) > 34.0 else [])
		_:
			flow([])
	if beat == "walk" and h.z > -41.0 and h.z < -28.0 and _did.has("ran") and main.hero.ground_speed < 2.6 and once("flees"):
		_flees = t.send(1, 13.0, "sedan", Color(0.36, 0.35, 0.32)) # (not for one who runs: he would be at the bus with it)
	elif beat == "lantern" and _t > 1.0 and _t < 6.0 and h.z < 32.0 and not sees(Vector3(0, 1, h.z - 70.0), 200.0, 0.1) and once("flees"):
		_flees = t.send(2, 13.0, "pickup", Color(0.03, 0.11, 0.11)) # (from close behind him, so that it is gone before the laundry)
		if _flees != null:
			_flees.z = h.z - 70.0
			t._put(_flees)
	if _flees != null:
		var to_go: float = (h.z - _flees.z) * _flees.way
		if not _flees.on:
			_flees = null
		elif _flees.way < 0.0 and _flees.z < -72.0 and _flees.z > -90.0:
			# (his own car stands behind the barrier in this lane: over into the other, behind whoever is there)
			if _flees.lane == 0 or not t.out().any(func(c): return c != _flees and c.lane == 0 and absf(c.z - _flees.z) < 9.0):
				_flees.lane = 0
			else:
				_flees.v = minf(_flees.v, 4.0)
		elif beat == "walk" and to_go < 75.0 and to_go > 0.0 and not lines.busy() and once("fled"):
			talk([["DOMINIC", "This one's in a hurry."], ["TESS", "Then let him by."]], 3.0)
		elif beat == "lantern" and to_go < 0.0 and to_go > -30.0 and not lines.busy() and once("fled"):
			talk([["DOMINIC", "Somebody got out."], ["TESS", "Nobody's got out yet, Dom."]], 3.0)


func _walking(delta: float) -> void:
	var h: Vector3 = main.hero.global_position
	if h.z > -82.0 and once("case"):
		talk([["DOMINIC", "Somebody packed for a week. They got forty yards."]], 6.0)
	# the first pair of lamps, and who stands under it if he looks back
	if h.z > -69.0 and once("lamp"):
		if h.z < -50.0:
			watcher.home = Vector3(1.4, 0, -86.0)
			watcher.home_yaw = 0.0
			watcher.returns = false
			watcher.reset()
			watcher.told = func(v, d): v.stand_to(main.hero.global_position, 1.0, d)
			_lamp_goes(-84.0, 9.0)
			main.sound.play("lamp", Vector3(8, 5, -84), 8.0)
			talk([["DOMINIC", "Tess? The lamps are going out behind me."], ["TESS", "Then don't go back that way."]], 5.0)
			teach("look", 10.0)
	if watcher.model.visible:
		var seen := sees(watcher.global_position + Vector3.UP * 1.4, 60.0, 0.9)
		if seen:
			if once("watched"):
				main.sound.play("swell", null, -2.0)
				_lamp_t = minf(_lamp_t, 2.7)
		if _lamp_t <= 0.4 or _dying_lamp > 900.0 or h.distance_to(watcher.global_position) < 12.0:
			if h.distance_to(watcher.global_position) < 12.0:
				_lamp_t = minf(_lamp_t, 0.01)
			else:
				_lamp_t = minf(_lamp_t, 0.2)
			watcher.leave()
			main.sound.play("lamp", Vector3(8, 5, -84), 2.0)
			if _did.has("watched"):
				talk([["DOMINIC", "There was somebody there."], ["TESS", "I know. Keep walking."]], 5.0)
	_phone(delta, h)
	if h.z > -47.0 and once("run"):
		teach("run", 8.0)
	if h.z > -46.0 and h.z < -36.0 and absf(h.x) < 9.0 and not lines.busy() and once("car"):
		talk([["DOMINIC", "Everybody with a car is getting out."], ["TESS", "Good. That's one less to worry about. Keep walking."]], 5.0)
	# she runs across Canal before him
	if h.z > -44.0 and (not lines.busy() or h.z > -37.0) and once("runner"):
		if h.z < -30.0:
			runner.home = Vector3(25.0, 0, -14.6)
			runner.home_yaw = -PI / 2
			runner.returns = false
			runner.reset()
			var since := [0.0]
			runner.told = func(v, d):
				since[0] += d
				v.walk(Vector3(-1, 0, (-14.6 - v.global_position.z) * 0.3), 5.2, d)
				if v.global_position.x < -23.5 or since[0] > 13.0:
					v.leave()
			main.sound.play("swell")
	if runner.model.visible and runner.global_position.x < 2.0 and once("ran"):
		talk([["DOMINIC", "A woman just ran across Canal. No coat."], ["TESS", "Was she out of breath?"], ["DOMINIC", "...No."], ["TESS", "Then she isn't a woman any more."]], 9.0)
	if h.z > -33.0 and once("cam"):
		teach("cam", 7.0)
	if h.z > -36.0 and h.z < -24.0 and h.x < 3.0 and not lines.busy() and once("shoes"):
		talk([["DOMINIC", "Shoes. Little ones."], ["TESS", "Dom. Eyes up."]], 3.0)
	if h.z > BY_BUS.z - 1.0:
		runner.leave()
		watcher.leave()
		reach(1)
		_to_bus()


## The payphone rings as he comes by. Nobody has to answer it: walked past, it stops.
func _phone(delta: float, h: Vector3) -> void:
	if h.z > -66.0 and h.z < -44.0 and _ring_t < -1.0 and not lines.busy() and not watcher.model.visible and once("phone"):
		_ring_t = 0.0
		talk([["DOMINIC", "There's a phone ringing.", 1.6], ["TESS", "Old lines carry their own power."]], 5.0)
		aim("Answer it, or walk on", PHONE + Vector3.UP * 2.3, ["Answer it or don't. Just don't stand there."])
	if _ring_t < -1.0:
		return
	_ring_t -= delta
	if _ring_t <= 0.0:
		_ring_t = 3.6
		_rings += 1
		main.sound.play("ring", PHONE + Vector3.UP * 1.5, 4.0)
	if h.distance_to(PHONE) < 1.75:
		_ring_t = -9.0
		main.sound.play("key", null, 4.0)
		main.sound.play("cloth")
		heard_her = true
		lines.cut([["GIRL", "Hello? Is that a person?", 0.5], ["DOMINIC", "It's a person. Who's this?"], ["GIRL", "I'm ringing all the numbers. You're the first one who picked up."],
			["DOMINIC", "Where are you?"], ["GIRL", "At the laundry. They keep asking to come in."], ["DOMINIC", "Don't say yes. Not to anybody. I'm—"], ["DOMINIC", "She's gone. Line's dead.", 0.7], ["TESS", "Which laundry?", 0.3], ["DOMINIC", "She didn't say."]])
		_walk()
	elif h.z > -37.0 or _rings > 14: # (nobody rings for ever)
		_ring_t = -9.0
		talk([["DOMINIC", "It's stopped."]], 3.0)
		_walk()


# ---------------------------------------------------------------- 2: the number 14
const STOPS := ["Canal Street. Mind the step.", "Ferry Road. Change here for the hospital.", "Move along inside, please.", "Hold tight, please."]


func _to_bus() -> void:
	beat = "bus"
	pack.most = 1
	pack.gap = 1.3
	pack.quick = 0.9
	pack.bites = false
	driver.home = DRIVER
	driver.home_yaw = PI
	driver.returns = false
	driver.health_max = 44.0
	driver.reset()
	driver.told = _calls
	driver.take_stance("ref_call")
	out = [driver]
	_call = 0
	_call_t = 1.0
	_seen_t = -1.0
	aim("Walk to The Lantern", main.street.club_door.pos + Vector3.UP * 2.4, ["The Lantern's just past that bus.", "Dom. Whatever it is, go round it or through it."])
	talk([["DOMINIC", "There's a bus. The 14. Its lights are on."], ["TESS", "Nothing's run since Tuesday."]], 8.0)


## He is at work and sees nobody.
func _calls(v: Node3D, _delta: float) -> void:
	v._shuffle = 0.0


func _bus(delta: float) -> void:
	var h: Vector3 = main.hero.global_position
	var d := Vector2(h.x - driver.global_position.x, h.z - driver.global_position.z).length()
	if _seen_t < 0.0:
		_call_t -= delta
		if d < 24.0 and _call_t <= 0.0 and lines.murmur("DRIVER", STOPS[_call % STOPS.size()]):
			_call += 1
			_call_t = lines.left + 1.5
			if _call == 1:
				talk([["DOMINIC", "Somebody's calling the stops.", 0.4], ["TESS", "Who to?"]], 9.0)
				aim("See who is at the bus", DRIVER + Vector3.UP * 2.3, ["Dom. Who's at that bus?"])
		if d < 11.0 and once("who"):
			main.sound.play("swell", null, -3.0)
		# (not before he can be seen at it, from round the front of the bus)
		if d < 3.2 or (d < 6.0 and h.z > 17.6) or (main.hero.leap.on_top() and d < 9.0) or driver.since_hit < 1.0 or not driver.alive() or h.z > DRIVER.z - 1.5: # (or he is past the bus, on the other side of the road)
			_seen_t = 0.0
			driver.told = _turns
			if driver.since_hit < 1.0 or not driver.alive():
				lines.hush()
				_seen_t = 2.4
			else:
				lines.cut([["DRIVER", "Next stop, Can—"]])
				lines.left = 1.3
	else:
		var was := _seen_t
		_seen_t += delta
		if was < 1.2 and _seen_t >= 1.2:
			lines.cut([["DRIVER", "Fare, please."]])
		if _seen_t > 2.6 and once("wakes") and driver.alive():
			driver.told = Callable()
			driver.take_stance("")
			driver.mind.rouse(0.05)
			talk([["TESS", "Sword. Now, Dom."]], 2.0)
			teach("attack", 14.0, true)
		if _seen_t > 9.0 and main.hero.health < 60.0:
			teach("heal", 8.0)
	if not driver.alive():
		_done_t += delta
		if _done_t > 1.7:
			_done_t = 0.0
			hud.clear()
			_hint = ""
			reach(2)
			_to_lantern()


func _turns(v: Node3D, delta: float) -> void:
	if _seen_t > 0.5:
		v.take_stance("")
		v.stand_to(main.hero.global_position, 2.2, delta)


# ---------------------------------------------------------------- 3: the laundry
## First to the club, as he was told. Its door is shut, and then he hears them.
func _to_lantern() -> void:
	beat = "lantern"
	_fight_t = -1.0
	_done_t = 0.0
	pack.most = 1
	pack.gap = 1.1
	pack.quick = 0.95
	pack.bites = false
	var d := _door()
	var spots := [d.pos + d.normal * 0.10 - d.right * 0.12, d.pos + d.normal * 0.62 - d.right * 1.45, d.pos + d.normal * 1.75 + d.right * 0.75]
	for i in 3:
		var v: Node3D = knock[i]
		v.home = spots[i]
		var to: Vector3 = d.pos - d.normal * 0.55 - (spots[i] as Vector3)
		v.home_yaw = atan2(to.x, to.z)
		v.returns = false
		v.health_max = [38.0, 38.0, 44.0][i]
		v.reset()
		v.told = _at_door
		if i == 0:
			v.take_stance("ref_pound")
	out = knock.duplicate()
	if driver.alive():
		out.append(driver)
	aim("Try The Lantern's door", main.street.club_door.pos + Vector3.UP * 2.4, ["The Lantern, Dom. Across the road.", "Orange sign. Across the road."])
	talk([["DOMINIC", "He had a name badge. Walter."], ["TESS", "Don't read them. You read them, you keep them."]], 6.0)


func _to_laundry() -> void:
	beat = "knock"
	_pounds = int(knock[0]._idle_t / 3.0)
	aim("Find out who is knocking", _door().pos + Vector3.UP * 2.3, ["If you're going, go.", "The laundry. Other side, past the bus."], 8.0)
	talk([["DOMINIC", "Something's knocking. Up at the laundry.", 1.4], ["TESS", "I said wait for me."],
		["DOMINIC", "It's the kid. From the phone." if heard_her else "There's a kid in there. I can hear her."], ["TESS", "...Then be quick."]], 12.0)


func _at_door(v: Node3D, _delta: float) -> void:
	v._shuffle = 0.0


func _laundry(delta: float) -> void:
	var h: Vector3 = main.hero.global_position
	var d := _door()
	var far := Vector2(h.x - d.pos.x, h.z - d.pos.z).length()
	if beat == "lantern":
		if h.distance_to(main.street.club_door.pos) < 3.6 and not lines.busy() and once("lantern"):
			hud.goal_t = 0.0
			talk([["DOMINIC", "It's shut. Somebody's leaning on the other side."], ["TESS", "Big?"], ["DOMINIC", "I can't see the light round him."], ["TESS", "Then we do that one together. Wait for me there."]])
		if (_did.has("lantern") and not lines.busy()) or far < 19.0 or _t > 150.0 or knock.any(func(v): return v.since_hit < 1.0 or not v.alive()):
			_to_laundry()
		return
	if beat == "knock":
		var beats := int(knock[0]._idle_t / 3.0)
		if beats > _pounds and knock[0].alive():
			_pounds = beats
			main.sound.play("pound", d.pos + Vector3.UP * 1.4, 6.0)
		if far < 17.0 and not lines.busy() and once("cold"):
			talk([["WOMAN", "It's cold out here, sweetheart. Just say yes."], ["GIRL", "You're not my mum."], ["DOMINIC", "Why don't they break it down?"], ["TESS", "She lives there. She has to say yes."]])
		if far < (8.0 if lines.busy() else 10.0) or knock.any(func(v): return v.since_hit < 1.0 or not v.alive()):
			_they_turn()
		return
	_fight_t += delta
	_holds_back(delta)
	if _fight_t > 4.5:
		teach("heavy", 9.0)
	if _fight_t > 16.0 and main.hero.since_hurt < 1.0:
		teach("dash", 7.0)
	if _fight_t > 26.0:
		teach("kick", 7.0)
	if main.hero.health < 55.0:
		teach("heal", 8.0)
	if out.all(func(v): return not v.alive()):
		_done_t += delta
		if _done_t > 2.0:
			reach(3)
			out = []
			var dd := _door()
			main.hero.place(dd.pos + dd.normal * 1.45, atan2(-dd.normal.x, -dd.normal.z))
			_ending()


func _they_turn() -> void:
	beat = "fight"
	_fight_t = 0.0
	hud.goal_t = 0.0
	lines.cut([["WOMAN", "Oh, look. Somebody warm."]])
	talk([["DOMINIC", "Three of them.", 0.5], ["TESS", "Then don't let them get behind you."]], 6.0)
	for i in 2:
		var v: Node3D = knock[i]
		v.told = Callable()
		v.take_stance("")
		v._squeeze = 0.8
		v.mind.rouse(0.3 + 0.9 * i)
	_errand = "go"
	_errand_t = 0.0
	knock[2].told = _fetches


## He lets the others go first, and goes for the pole that lies by the wall.
func _fetches(v: Node3D, delta: float) -> void:
	var at: Vector3 = PIPE + Vector3(0.45, 0, -0.35)
	var to: Vector3 = (at - v.global_position) * Vector3(1, 0, 1)
	if _errand == "go":
		if to.length() < 0.35 or _errand_t > 9.0:
			_errand = "have"
			if to.length() < 1.6:
				v.pick_up(pipe, v.model.rotation.y)
				main.sound.play("case", v.global_position, 6.0, 0.55)
				if once("pole"):
					teach("gun", 8.0, true)
			return
		var p: PackedVector3Array = pack.way.path(v.global_position, at)
		var way: Vector3 = (p[0] - v.global_position) * Vector3(1, 0, 1)
		if way.length() < 0.25 and p.size() > 1:
			way = (p[1] - v.global_position) * Vector3(1, 0, 1)
		v.walk(way.normalized(), 1.5, delta)
	else:
		_errand = "done"
		v.told = Callable()
		v.mind.rouse(0.9)
		pack.most = 2
		talk([["DOMINIC", "That one's found a pole."]], 2.0)


func _holds_back(delta: float) -> void:
	_errand_t += delta
	var v: Node3D = knock[2]
	if _errand == "go" and (v.since_hit < 0.6 or not v.alive()): # (struck: he forgets the pole)
		_errand = "done"
		v.told = Callable()
		v.mind.rouse(0.1)


func _blow(who: Node, how: String) -> void:
	if how == "pipe" and beat == "fight" and who == knock[2]:
		teach("dash", 6.0, true)


# ---------------------------------------------------------------- the door
## June, from behind it: why he has to go into The Lantern, and what opens it from inside.
func _ending() -> void:
	beat = "end"
	pack.on = false
	flow([0, 1]) # (over there, behind it all)
	var h: Node3D = main.hero
	var d := _door()
	var n: Vector3 = d.normal
	var r: Vector3 = d.right
	var base: Vector3 = d.pos + Vector3.UP * Street.ground_y(d.pos.x + n.x, d.pos.z)
	var crack := base - n * 0.35 - r * 0.12 + Vector3.UP * 1.05 # where she stands
	h.place(d.pos + n * 1.45, atan2(-n.x, -n.z))
	lines.radio = false
	film([
		{"fade_in": 1.2, "eye": [base + n * 4.3 - r * 1.7 + Vector3.UP * 1.45, base + n * 3.6 - r * 1.45 + Vector3.UP * 1.45], "at": base + n * 0.3 + r * 0.25 + Vector3.UP * 1.35, "lens": 36.0,
			"lines": [["GIRL", "Have they gone?", 1.6], ["DOMINIC", "They've gone."], ["GIRL", "Are you one of them?"], ["DOMINIC", "No. What's your name?"]]},
		{"begin": func(): h.model.visible = false, "tick": _opens, "eye": [base + n * 2.9 + r * 0.30 + Vector3.UP * 1.25, base + n * 2.5 + r * 0.30 + Vector3.UP * 1.2], "at": base - n * 0.5 - r * 0.12 + Vector3.UP * 1.05, "lens": 31.0,
			"lines": [["JUNE", "June. I'm seven.", 3.2], ["JUNE", "My mum does the coats at The Lantern. She went on Tuesday. She didn't come home."]]},
		{"begin": func(): h.model.visible = true, "eye": [base + n * 0.25 + r * 0.85 + Vector3.UP * 1.42, base + n * 0.35 + r * 0.80 + Vector3.UP * 1.45], "at": func(): return h.global_position + Vector3.UP * 1.66 - r * 0.05, "lens": 30.0,
			"lines": [["DOMINIC", "What's that on your wrist?"], ["JUNE", "A lady kissed my hand. She was very polite."], ["DOMINIC", "...Two marks.", 0.4]]},
		{"eye": [base + n * 2.2 - r * 0.9 + Vector3.UP * 1.55, base + n * 2.1 - r * 0.85 + Vector3.UP * 1.55], "at": func(): return h.global_position + Vector3.UP * 1.60 + r * 0.1, "lens": 26.0, "begin": func(): lines.radio = true,
			"lines": [["TESS", "Dom. The girl. Is she bitten?", 0.5], ["DOMINIC", "...", 0.3], ["DOMINIC", "She's clean."]]},
		{"begin": func():
			lines.radio = false
			h.model.visible = false
			main.sound.play("paper"), "eye": [base + n * 2.2 + r * 0.30 + Vector3.UP * 1.0, base + n * 1.9 + r * 0.28 + Vector3.UP * 0.95], "at": base - n * 0.4 - r * 0.12 + Vector3.UP * 0.8, "lens": 32.0,
			"lines": [["JUNE", "This is Mum's badge. It opens the staff door. Her name's Ruth."]]},
		{"begin": func(): h.model.visible = true, "eye": [base + n * 0.25 + r * 0.75 + Vector3.UP * 1.45, base + n * 0.32 + r * 0.70 + Vector3.UP * 1.47], "at": func(): return h.global_position + Vector3.UP * 1.67 - r * 0.05, "lens": 27.0, "to_black": true,
			"lines": [["DOMINIC", "Lock it again. Don't say yes to anybody."], ["JUNE", "Will you bring her back?"], ["DOMINIC", "I'll go and get her."]], "tail": 1.0},
	], _over, {"DOMINIC": h}, {"DOMINIC": crack})


func _opens(t: float, _delta: float) -> void:
	if t > 0.7 and once("bolt"):
		main.sound.play("bolt", _door().pos + Vector3.UP, 4.0)
	_open = smoothstep(1.4, 3.4, t) * 0.62
	main.street.open_laundry(_open)


## On to the next chapter, without a stop.
func _over() -> void:
	main.hero.model.visible = true
	Settings.saves[NAME] = {"at": 0, "done": true}
	Settings.save()
	main.next_chapter("lantern")
