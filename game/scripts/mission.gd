extends Node
## What every story mission is made of; long_night.gd is the first one. A mission is a mode (see practice.gd) that
## adds: lines on the radio (lines.gd), something to do (`aim()`), checkpoints kept between visits (`reach()`),
## prompts in the words of the device in use (`teach()`), scenes with their own camera (`scene`), and a watch over
## vampires that got lost, so that it can always be finished.
##
## A new mission extends this, gives NAME, TITLE and POINTS, and writes three things:
##   _set_out(at)    puts the street as it is at that checkpoint, and START, START_YAW: a start, a Continue, a new try
##   _beat(delta)    every frame of play
##   _scene(delta)   every frame while `scene` is true: it places main.cam itself
## and is added to MODES in main.gd and to the menu.

const Lines = preload("res://scripts/lines.gd")
const StoryHud = preload("res://scripts/story_hud.gd")
const Street = preload("res://scripts/street.gd")
const Cinema = preload("res://scripts/cinema.gd")

## prompt -> [touch, keys and mouse, pad, the phone's button (touch_controls.gd show_me)]
const HOW := {
	"move": ["Left thumb: push to walk, all the way to run", "W A S D: walk", "Left stick: walk", "stick"],
	"look": ["Right side: drag to look round", "Mouse: look round", "Right stick: look round", "look"],
	"cam": ["CAM: nearer or farther back", "C: camera nearer or farther back", "Y: camera nearer or farther back", "cam"],
	"run": ["Hold RUN: faster", "Hold Shift: faster", "Hold LB: faster", "run"],
	"attack": ["Tap ATTACK: draw and swing", "Left click: draw and swing", "RT or X: draw and swing", "attack"],
	"heavy": ["Hold ATTACK: heavy swing, all round you when they are close", "Hold left click: heavy swing, all round you when they are close", "Hold RT: heavy swing, all round you when they are close", "attack"],
	"dash": ["Tap RUN: dash out of the way", "Tap Shift: dash out of the way", "Tap LB: dash out of the way", "run"],
	"kick": ["KICK: puts one on his back", "Right click or F: kick one on to his back", "B: kick one on to his back", "kick"],
	"gun": ["GUN: shoot the one hanging back", "G: shoot the one hanging back", "LT: shoot the one hanging back", "gun"],
	"use": ["USE: the hand button on the right", "E: use, read, open", "D-pad right: use, read, open", "use"],
	"rage": ["RAGE is full. It keeps till you press it", "Q: his rage is full. It keeps till you press it", "Right stick in: his rage is full. It keeps till you press it", "rage"],
	"heal": ["Round button, top left: bandage", "H: bandage", "D-pad up: bandage", "heal"],
}
const REMIND := 24.0 # seconds without getting any nearer
const LOST := 11.0 # seconds one who hunts him has not come nearer: he is fetched

var NAME := "mission" # under which his checkpoints are kept
var TITLE := ""
var START := Vector3.ZERO
var START_YAW := 0.0
var POINTS := 1

var main: Node
var pack: Node
var lines := Lines.new()
var hud := StoryHud.new()
var hunting := false # he can be hurt here (main.gd shows his health)
var scene := false
var at := 0 # the last checkpoint reached
var again := false # this is another try at it: what was said is not said again
var out: Array = [] # those he has to do with now
var bandages := 2
var anger := 0.0 # what was in him at the checkpoint (rage.gd)
var brings := 0.0 # and what he comes with from the chapter before
var _did := {}
static var _heard_him := false # Tess has: she speaks of his temper once
const FLOW := [3, 2] # cars at a time on the street (the second: in Phone Mode)
var _flows := false # they have begun to drive
var _t := 0.0 # seconds in this beat
var straight := false # it goes on from the chapter before, without a word of what was
var _taught := {}
var _hint := ""
var _hint_t := 0.0
var _hint_most := 0.0
var _hint_next: Array = []
var _moved := 0.0
var _looked := 0.0
var _view := 0
var _near := INF # the nearest he has been to what he has to do
var _idle := 0.0
var _nudges: Array = []
var _nudged := 0
var _wrong := 0.0
var cinema := Cinema.new()
var spots: Array = [] # what he can put his hand to: {at, far, word, do (Callable), last (it goes once used)}
var _spot = null # the one in reach
var _reading := Callable() # after the paper he reads
var _saw := {} # scenes already shown since he came: a retry does not show them again
var _far := {} # vampire -> how he gets on (_fetch())


## Once, when the street is built and the vampires are there (practice.gd makes them).
func setup(m: Node) -> void:
	main = m
	cinema.main = m
	cinema.lines = lines
	pack = m.modes.practice.pack
	add_child(lines)
	hud.lines = lines
	hud.hero = m.hero
	hud.visible = false
	hud.skipped.connect(func(): skip())
	var h: Node = m.hero
	h.swung.connect(func(move): _knows("kick" if move.has("limb") else ("" if move.has("fire") else ("heavy" if move.heavy else "attack"))))
	h.shot.connect(func(_a, _b, _c, _d, _e):
		_knows("gun")
		if _on():
			_heard())
	h.dashed.connect(func(): _knows("dash"))
	h.bound.connect(func(): _knows("heal"))
	h.rage.broke.connect(func():
		_knows("rage")
		if _on() and not scene and not main.inside and not _heard_him: # (the first time the radio hears it, between other words)
			lines.say([["TESS", "Dom? I know that sound. Breathe, like we practised.", 1.0]], 10.0, func(): _heard_him = true))
	for v in m.vampires:
		v.winding.connect(func(w, how):
			if _on():
				_blow(w, how))


func _on() -> bool:
	return main.mode == self and hunting


# ---------------------------------------------------------------- what a mission writes itself
func _set_out(_at: int) -> void:
	pass


func _beat(_delta: float) -> void:
	pass


func _scene(_delta: float) -> void:
	pass


## Every frame of a scene too.
func _always(_delta: float) -> void:
	pass


## A shot was fired.
func _heard() -> void:
	pass


## One of them begins a blow.
func _blow(_who: Node, _how: String) -> void:
	pass


# ---------------------------------------------------------------- what main.gd asks of a mode
## From the last checkpoint, or `anew`.
func begin(anew := false) -> void:
	if anew:
		Settings.saves.erase(NAME)
		Settings.save()
		_taught.clear()
	at = clampi(Settings.kept(NAME), 0, POINTS)
	again = false
	bandages = 2
	var had = Settings.saves.get(NAME)
	anger = clampf(float(had.get("anger", 0.0)), 0.0, 1.0) if had is Dictionary else brings
	brings = 0.0
	_view = main.cam.view
	hud.visible = true
	hunting = true
	_ready_at(at)


func retry() -> void:
	again = true
	_ready_at(at)
	main.hero.place(START, START_YAW)
	main.hero.bandages = maxi(bandages, 2)


func _ready_at(n: int) -> void:
	lines.sound = main.sound
	lines.hush()
	hud.clear()
	scene = false
	main.hero.revive()
	main.hero.rage.anger = anger
	main.hero.bandages = maxi(bandages, 2)
	main.traffic.clear() # (none, till a beat calls for them: flow())
	_flows = false
	pack.on = false
	pack.reset()
	pack.most = 1
	pack.gap = 1.1
	pack.quick = 1.0
	pack.bites = true
	out = []
	for v in main.vampires:
		v.leave()
	cinema.drop()
	spots.clear()
	_no_spot()
	_reading = Callable()
	_did.clear()
	_far.clear()
	_hint = ""
	_hint_next.clear()
	_t = 0.0
	_moved = 0.0
	_looked = 0.0
	_nudges = []
	_set_out(n)


func changed() -> void:
	pass


## Back to the menu.
func end() -> void:
	main.hero.rage.anger = 0.0
	hunting = false
	scene = false
	cinema.drop()
	spots.clear()
	_no_spot()
	pack.on = false
	pack.bites = true
	lines.hush()
	hud.clear()
	hud.visible = false
	main.touch.show_me = ""


## A key or a pad's button while a scene is on; true: it has been dealt with.
func key(_e: InputEvent) -> bool:
	return false


func skip() -> void:
	if not hud.note.is_empty():
		if hud.note_in > 0.9:
			_put_down()
	elif cinema.on:
		cinema.skip()


# ---------------------------------------------------------------- scenes and papers
## Shows a scene (cinema.gd). `after` sets everything the way it has to be then, and play goes on; it may start
## another one.
func film(list: Array, after: Callable, cast := {}, facing := {}) -> void:
	hud.prompt_in = 0.0
	_hint = ""
	main.touch.show_me = ""
	lines.hush()
	main.hero.stick = Vector2.ZERO
	main.hero.sprint = false
	main.hero.attack_clear()
	_no_spot()
	scene = true
	cinema.play(list, func():
		scene = false
		hud.dark = 0.0
		hud.caption_in = 0.0
		main.hero.stick = Vector2.ZERO
		after.call()
		if not scene and main.mode == self and main.state == main.PLAY:
			main.cam.snap_behind(main.hero.heading)
			main.scene_over(), cast, facing)


## A paper: he reads it, everything else waits.
func read(rows: Array, after := Callable()) -> void:
	hud.note = rows
	hud.note_in = 0.0
	_reading = after
	scene = true
	_no_spot()
	main.hero.stick = Vector2.ZERO
	main.sound.play("paper")


func _put_down() -> void:
	hud.note = []
	hud.note_in = 0.0
	scene = false
	main.sound.play("paper", null, -4.0, 0.9)
	var f := _reading
	_reading = Callable()
	if f.is_valid():
		f.call()
	if not scene:
		main.scene_over()


# ---------------------------------------------------------------- what he can use
func spot(at_: Vector3, word: String, do: Callable, far := 1.5, last := true) -> Dictionary:
	var s := {"at": at_, "far": far, "word": word, "do": do, "last": last}
	spots.append(s)
	return s


func _no_spot() -> void:
	_spot = null
	hud.use = ""
	main.touch.use = ""


func _near_spot() -> void:
	var h: Node3D = main.hero
	var best = null
	if not fighting() and h.state == h.MOVE and not h.leap.air:
		var least := INF
		for s in spots:
			var to: Vector3 = (s.at - h.global_position) * Vector3(1, 0, 1)
			var d := to.length()
			var off := absf(wrapf(atan2(to.x, to.z) - h.heading, -PI, PI))
			if d < s.far and (off < 1.5 or d < 0.7) and d < least:
				least = d
				best = s
	if best != _spot:
		_spot = best
		hud.use = best.word if best != null else ""
		main.touch.use = hud.use
		if best != null:
			teach("use", 8.0)
	hud.use_at = best.at if best != null else Vector3.ZERO


## USE was pressed.
func use() -> void:
	if _spot == null or scene:
		return
	var s: Dictionary = _spot
	if s.last:
		spots.erase(s)
	_knows("use")
	_no_spot()
	s.do.call()


func tick(delta: float) -> void:
	pack.cam = main.cam
	if main.hero.dead():
		lines.hush()
		hud.prompt = ""
		main.touch.show_me = ""
		pack.tick(delta)
		return
	_t += delta
	lines.tick(delta)
	hud.scene = scene
	_always(delta)
	if scene:
		if not hud.note.is_empty():
			pass
		elif cinema.on:
			cinema.tick(delta)
		else:
			_scene(delta)
		return
	pack.tick(delta)
	_beat(delta)
	_near_spot()
	_prompts(delta)
	_remind(delta)
	_fetch(delta)


# ---------------------------------------------------------------- pieces
## True the first time it is asked with this word since the last checkpoint.
## Cars on Merrow Street, in these lanes (traffic.gd LANES: 0 and 1 drive north, 2 and 3 south); none: they thin out
## and it is empty soon after. To be called every frame of play. The first time they are there at once.
func flow(lanes: Array) -> void:
	var t: Node3D = main.traffic
	if lanes.is_empty():
		_flows = true
		t.ebb()
	elif _flows:
		t.drive(FLOW[1 if Settings.phone_mode else 0], lanes)
	else:
		_flows = true
		for i in 2:
			main.street.gate(i, true)
		t.ways = [pack.way]
		t.fill(FLOW[1 if Settings.phone_mode else 0], main.hero.global_position, lanes)


func once(what: String) -> bool:
	if _did.has(what):
		return false
	_did[what] = true
	return true


## A checkpoint: kept between visits, and where the next try begins.
func reach(n: int) -> void:
	at = n
	again = false
	_did.clear()
	_t = 0.0
	bandages = main.hero.bandages
	anger = main.hero.rage.anger
	Settings.saves[NAME] = _kept()
	Settings.save()


func _kept() -> Dictionary:
	return {"at": at, "anger": anger}


## Something to hold: boxes of [size, middle, colour], in the people's light.
func thing(parts: Array, rough := 0.6) -> Node3D:
	var hold := Node3D.new()
	for p in parts:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[0]
		m.mesh = b
		m.position = p[1]
		m.layers = 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/character.gdshader")
		s.set_shader_parameter("spill_map", main.street.spill_tex)
		for q in [["albedo_tex", p[2]], ["orm_tex", Color(1.0, rough, 0.0)], ["normal_tex", Color(0.5, 0.5, 1.0)]]:
			s.set_shader_parameter(q[0], main.hero.pistol._spots([q[1]]))
		for q in [["metal", -1.0], ["gloss", 0.3], ["rim", 0.5]]:
			s.set_shader_parameter(q[0], q[1])
		m.material_override = s
		hold.add_child(m)
	return hold


## What there is to do, and where; `nudges`: what is said to him when he does not get on with it.
func aim(what: String, where = null, nudges := [], show := 6.0) -> void:
	hud.goal = what
	hud.goal_at = where
	hud.goal_t = show
	hud.cam = main.cam
	_near = INF
	_idle = 0.0
	_nudges = nudges
	_nudged = 0


## How a thing is done, till he has done it or `secs` are over; `now`: in place of the one being shown.
func teach(what: String, secs := 9.0, now := false) -> void:
	if _taught.has(what) or _hint == what or what in _hint_next:
		return
	if _hint == "" or now:
		_hint = what
		_hint_t = 0.0
		_hint_most = secs
	else:
		_hint_next.append(what)


func _knows(what: String) -> void:
	if what != "" and _on() and not scene:
		_taught[what] = true


func _prompts(delta: float) -> void:
	var h: Node = main.hero
	_moved += delta if h.ground_speed > 0.8 else 0.0
	_looked += delta if main.cam.since_look < 0.05 else 0.0
	if _moved > 0.7:
		_taught["move"] = true
	if _looked > 0.5:
		_taught["look"] = true
	if main.cam.view != _view:
		_view = main.cam.view
		_taught["cam"] = true
	if h.sprint and h.ground_speed > 4.0:
		_taught["run"] = true
	if _hint != "":
		_hint_t += delta
		if (_taught.has(_hint) and _hint_t > 1.0) or _hint_t > _hint_most:
			_taught[_hint] = true
			_hint = ""
			while not _hint_next.is_empty() and _hint == "":
				var n: String = _hint_next.pop_front()
				if not _taught.has(n):
					_hint = n
					_hint_t = 0.0
					_hint_most = 9.0
	if _hint != "":
		hud.prompt = HOW[_hint][["touch", "keys", "pad"].find(hud.device)]
	hud.prompt_in = move_toward(hud.prompt_in, 1.0 if _hint != "" else 0.0, delta * 5.0)
	main.touch.show_me = HOW[_hint][3] if _hint != "" else ""


func fighting() -> bool:
	return pack.on and out.any(func(v): return v.alive() and v.mind.awake)


## He has not got any nearer for a while, or is walking away from it: said again, once in a while.
func _remind(delta: float) -> void:
	_wrong -= delta
	if hud.goal == "" or hud.goal_at == null or fighting() or lines.busy():
		_idle = 0.0 if fighting() else _idle
		return
	var d: float = ((hud.goal_at as Vector3) - main.hero.global_position).length()
	if d < _near - 2.5:
		_near = d
		_idle = 0.0
		return
	_idle += delta
	var away := d > _near + 15.0 and _wrong <= 0.0
	if _idle < REMIND and not away:
		return
	_idle = 0.0
	_wrong = 30.0
	if not Settings.reminders:
		return
	hud.goal_t = 6.0
	if not _nudges.is_empty():
		lines.say([["TESS", _nudges[_nudged % _nudges.size()]]], 4.0)
		_nudged += 1


## One who hunts him and has not come any nearer for a while stands somewhere he cannot get out of: he is put
## somewhere nearer, where nobody is looking.
func _fetch(delta: float) -> void:
	for v in out:
		if not v.alive() or not v.mind.awake or v.told.is_valid() or not pack.on:
			_far.erase(v)
			continue
		var d: float = v.global_position.distance_to(main.hero.global_position)
		var f: Array = _far.get(v, [d, 0.0, v.global_position, 0.0]) # the nearest, for how long; the place, for how long
		f[1] += delta
		f[3] += delta
		if d < 6.0 or d < f[0] - 1.0:
			f[0] = d
			f[1] = 0.0
		if d < 6.0 or f[2].distance_to(v.global_position) > 0.8:
			f[2] = v.global_position
			f[3] = 0.0
		if d > f[0] + 4.0: # (it is the hero who runs)
			f[0] = d
		if (f[1] > LOST or f[3] > LOST * 0.5) and v.state == v.STAND:
			var p := near_him(9.0, 17.0)
			if p != Vector3.INF:
				v._set_up(false)
				v.global_position = Vector3(p.x, Street.ground_y(p.x, p.z), p.z)
				v.mind._path.clear()
				f = [p.distance_to(main.hero.global_position), 0.0, p, 0.0]
		_far[v] = f


## A free place that far from him, out of the picture if there is one, or INF.
func near_him(least: float, most: float) -> Vector3:
	var h: Vector3 = main.hero.global_position
	var best := Vector3.INF
	var top := -INF
	for i in 48:
		var a := randf() * TAU
		var p: Vector3 = h + Vector3(sin(a), 0, cos(a)) * randf_range(least, most)
		if h.z > 200.0:
			if pack.way.solid(p) or main.club.room_of(p) != main.club.room_of(h):
				continue
		elif absf(p.x) > 12.4 and absf(p.z - Street.CROSS_Z) > 12.4 or absf(p.x) > 25.5 or p.z < Street.PLAY_MIN + 1.5 or p.z > Street.PLAY_MAX - 1.5 or pack.way.solid(p):
			continue
		var score := randf() - (2.0 if main.modes.practice._in_sight(p) else 0.0)
		if score > top:
			top = score
			best = p
	return best


## The picture looks near enough at a place, and nothing stands before it.
func sees(p: Vector3, far: float, wide := 0.80) -> bool:
	if main.hero.global_position.distance_to(p) > far:
		return false
	var to: Vector3 = p - main.cam.global_position
	return (-main.cam.global_basis.z).dot(to.normalized()) > wide


## The camera of a scene.
func shoot(from: Vector3, to: Vector3, lens: float) -> void:
	main.cam.global_transform = Transform3D(Basis(), from).looking_at(to, Vector3.UP)
	main.cam.fov = lens
