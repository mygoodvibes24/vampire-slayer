extends SceneTree
## Plays every move and looks for the body running into itself: the drawn blade through trunk, head, legs or
## left arm; the scabbard through a leg or the street; an arm through the trunk; a wrist or forearm turned
## further than it goes. Prints the worst moment of each move, centimetres of clear space (below 0: inside).
##   godot --headless --fixed-fps 2000 --path game -s res://tests/body_checks.gd
## It judges nothing by itself: look at tests/film.gd at the moments it names.

const Swings = preload("res://scripts/swings.gd")

## [joint, joint, radius]: the parts of him, thin enough to be inside his clothes
const TRUNK := [["Hips", "Spine", 0.105]]
const HEAD := [["neck", "Head", 0.05], ["Head", "Head", 0.09]]
const LEGS := [["LeftUpLeg", "LeftLeg", 0.065], ["RightUpLeg", "RightLeg", 0.065], ["LeftLeg", "LeftFoot", 0.045], ["RightLeg", "RightFoot", 0.045]]
const ARM := [["LeftArm", "LeftForeArm", 0.04], ["LeftForeArm", "LeftHand", 0.03]]

var m: Node
var h: Node
var worst := {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.traffic.held = true # (nobody drives, six stand in the road; for the rest see traffic_checks.gd)
	await process_frame
	m._play()
	m.set_process(false)
	m.hero.set_process(false)
	h = m.hero
	for v in m.vampires:
		v.set_process(false)
		v.home = Vector3(9, 0, -60 - 3 * m.vampires.find(v))
		v.reset()
	print("%-16s %s" % ["", "worst clear space in cm @ clip time; roll of the forearm, bend of the wrist in degrees"])
	for n in ["still", "walk", "run", "sprint"]:
		for armed in [false, true]:
			_start(armed)
			h.stick = Vector2(0, {"still": 0.0, "walk": 0.5, "run": 1.0, "sprint": 1.0}[n])
			h.sprint = n == "sprint"
			for i in 240:
				h.calm = 0.0
				h._process(1.0 / 60.0)
				if i > 60:
					_look(i / 60.0)
			_say(n + (" + sword" if armed else ""))
	h.stick = Vector2.ZERO
	h.sprint = false
	for n in Swings.ALL:
		_start(true)
		h.target = null
		h._begin(n)
		while h.state == h.SWING:
			h._process(1.0 / 60.0)
			_look(h.swing_t)
		_say(n)
	_start(false)
	h.anim.sheath.draw()
	for i in 40:
		h._process(1.0 / 60.0)
		_look(i / 60.0)
	_say("draw")
	h.anim.sheath.stow()
	for i in 130:
		h.calm = 0.0
		h._process(1.0 / 60.0)
		_look(i / 60.0)
	_say("sheathe")
	quit()


func _start(armed: bool) -> void:
	h.place(Vector3(0, 0, 20), PI)
	if armed:
		h.anim.sheath.mode = h.Sheath.HAND
		h.anim.ready = 1.0
	for i in 30:
		h._process(1.0 / 60.0)
	worst.clear()


func _note(what: String, cm: float, t: float) -> void:
	if not worst.has(what) or cm < worst[what][0]:
		worst[what] = [cm, t]


func _gap(a: Vector3, b: Vector3, parts: Array) -> float:
	var least := 9.0
	for p in parts:
		var c: Vector3 = h.anim.bone_at(p[0]).origin
		var d: Vector3 = h.anim.bone_at(p[1]).origin
		if p[0] == "Head":
			c += h.anim.bone_at("Head").basis.y * 0.07
			d = c + Vector3.UP * 0.01
		var q := Geometry3D.get_closest_points_between_segments(a, b, c, d)
		least = minf(least, q[0].distance_to(q[1]) - p[2])
	return least * 100.0


func _look(t: float) -> void:
	var s = h.anim.sheath
	var x: Transform3D = s.sword.transform
	if s.armed() and s.mode != s.PULL and not (s.mode == s.STOW and s.clock > s.OVER_T):
		var a: Vector3 = x * Vector3(0, 0, 0.12)
		var b: Vector3 = x * Vector3(0, 0, 0.87)
		_note("blade-trunk", _gap(a, b, TRUNK), t)
		_note("blade-head", _gap(a, b, HEAD), t)
		_note("blade-legs", _gap(a, b, LEGS), t)
		_note("blade-arm", _gap(a, b, ARM), t)
		_note("blade-street", minf(a.y, b.y) * 100.0, t)
	var c: Transform3D = s.scabbard.transform
	_note("case-legs", _gap(c * Vector3(0, 0, 0.5), c * Vector3(0, 0, 0.9), LEGS) - 1.5, t)
	_note("case-street", (c * Vector3(0, 0, 0.9)).y * 100.0, t)
	for side in ["Left", "Right"]:
		_note(side[0] + "arm-trunk", _gap(h.anim.bone_at(side + "ForeArm").origin, h.anim.bone_at(side + "Hand").origin, TRUNK) - 4.0, t)
	var st: Vector2 = h.anim.strain()
	_note("roll", -absf(st.x), t)
	_note("bend", -st.y, t)


func _say(n: String) -> void:
	var l := "%-16s" % n
	for k in worst:
		var v: float = worst[k][0]
		if k in ["roll", "bend"]:
			l += "  %s %.0f@%.2f" % [k, -v, worst[k][1]]
		elif v < 2.0:
			l += "  %s %.1f@%.2f" % [k, v, worst[k][1]]
	print(l)
	worst.clear()
