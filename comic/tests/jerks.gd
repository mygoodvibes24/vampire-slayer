extends RefCounted
## Every blow after every other (checks.gd): how far his head, hands and boots go from one picture (1/60 s) to the
## next, beyond his own travel. Nothing about him may leap.
const BLOWS := ["attack", "heavy", "kick", "gun", "aim", "dash", "jump", "run", "stab", "spin"] # run: a cut in his stride; stab, spin: with one behind him, or two about him
const PARTS := {"head": "Head", "left boot": "LeftToeBase", "right boot": "RightToeBase", "left hand": "LeftHand", "right hand": "RightHand"}
const HOLD := {"heavy": 26, "spin": 26, "aim": 26, "run": 14} # pictures the button is down, else 3
var main: Node
var h
var most := {} # part -> [metres in one picture, where]
var turns := {} # part -> [metres more or less than in the picture before, where]
var pairs := 0
var began := 0


func _init(m: Node) -> void:
	main = m
	h = m.hero
	for p in PARTS:
		most[p] = [0.0, ""]
		turns[p] = [0.0, ""]


func _press(b: String, on: bool) -> void:
	match b:
		"kick":
			if on: h.kick_down()
		"gun", "aim":
			if on: h.gun_down()
			else: h.gun_up()
		"dash":
			if on: Input.action_press("sprint")
			else: Input.action_release("sprint")
		"jump":
			if on: h.jump_down()
		"run":
			if on:
				Input.action_press("forward", 1.0)
			else:
				Input.action_release("forward")
				h.attack_down()
				h.attack_up()
		_:
			if on: h.attack_down()
			else: h.attack_up()


func _foes(b: String, away: bool) -> void:
	var d: Array = main.dummies
	if away:
		for i in d.size():
			d[i].global_position = h.global_position + Vector3(6 + i * 2, 0, -5)
	var ahead := Vector3(sin(h.heading), 0, cos(h.heading))
	if b == "stab": # (another one than he may be shooting at: that one stays where he is)
		d[-1].global_position = h.global_position - ahead * 1.2
	elif b == "spin":
		d[-1].global_position = h.global_position + Vector3(1.2, 0, 0.3)
		d[-2].global_position = h.global_position + Vector3(-1.2, 0, 0.3)


func _at(n: String) -> Vector3:
	return h.anim.skel.global_transform * h.anim.skel.get_bone_global_pose(h.anim.skel.find_bone(n)).origin


## `a`, then `b` after `gap` pictures; `row`: which cut of the four is next.
func pair(a: String, b: String, gap: int, row: int, rage: bool) -> void:
	var tree := main.get_tree()
	for k in ["forward", "sprint"]:
		Input.action_release(k)
	h.revive()
	h.place(Vector3(0, 0, -40), 0.0)
	if rage and not h.rage.on():
		h.rage._break()
		for i in 115:
			await tree.process_frame
	h.anim.sheath.draw()
	_foes(a, true)
	for i in 24:
		await tree.process_frame
	h._row = row
	pairs += 1
	var was := {}
	var step := {}
	var stood: Vector3 = h.global_position
	var falls := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] # (his body goes on down a moment after his feet are there)
	var second := false
	for f in gap + 60:
		if f == gap:
			_foes(b, false)
		for z in [[0, a], [gap, b]]:
			if f == z[0]:
				_press(z[1], true)
			if f == z[0] + int(HOLD.get(z[1], 3)):
				_press(z[1], false)
		await tree.process_frame
		second = second or f > gap and (h.state == h.SWING and h.swing_t < 0.2 or h.leap.air or h.leap.wind >= 0.0 or h.aiming)
		var own: Vector3 = h.global_position - stood
		stood = h.global_position
		falls.push_back(own)
		falls.pop_front()
		for p in PARTS:
			var now := _at(PARTS[p])
			if was.has(p):
				var far: Vector3 = now - was[p]
				var left := far.length()
				for o in falls:
					left = minf(left, (far - (o as Vector3)).length())
				var where := "%s, %s%s, %d apart: %s at %.2f" % [a, b, " in a rage" if rage else "", gap, h.swing if h.swing != "" else "on his feet", h.swing_t]
				if left > most[p][0]:
					most[p] = [left, where]
				if step.has(p) and (far - own - (step[p] as Vector3)).length() > turns[p][0]:
					turns[p] = [(far - own - (step[p] as Vector3)).length(), where]
				step[p] = far - own
			was[p] = now
	if second:
		began += 1
