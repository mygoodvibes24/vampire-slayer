extends SceneTree
## What must hold behind the staff door of The Lantern, played in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/cold_checks.gd
const Bot = preload("res://tests/cold_bot.gd")
const StreetBot = preload("res://tests/bot.gd")
const TICK := 1.0 / 60.0
const DRAWS := 150
const TRIANGLES := 250000
var main: Node
var h
var c
var good := 0
var bad := 0
# watched the whole time
var out := 0 # pictures somebody was outside the rooms, or off the ground of the fight
var out_at := ""
var sunk := 0.0
var behind := 0 # pictures looked at for that: the camera in a wall or a thing, and every tenth
var unseen := 0 # pictures something of the rooms was drawn between the camera and him
var unseen_at := ""
var _which := ""
var _z := 0.0
var cut := 0 # of them, how many the shader had to open (cold.gdshader `him`)
var pictures := 0
var most := [0, 0, "", ""]
var most_alive := 0
# and in the dark
var early := 0 # blows begun in its first second
var together := 0 # pictures with two blows at once
var unheard := [] # blows by one who was not in the picture and not heard 0.6 s before
var dark_blows := 0
var _was_out := -1.0
var darks := 0 # how often the lamps went
var faced := 0 # and one of them was in the picture then
var unfaced := ""
var taught := 0 # pictures of the dark with words or a ring round a button
var crept := 0.0 # metres anybody went in its first second
var _stood_at := {}
var _heard := {} # who -> when he last hissed
var _strikes := {}
var _clock := 0.0
var _ball := PhysicsShapeQueryParameters3D.new()


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	good += 1 if yes else 0
	bad += 0 if yes else 1
	print("  ok    " if yes else "  FAIL  ", what)


func _run() -> void:
	seed(7)
	root.size = Vector2i(1560, 720)
	var s := SphereShape3D.new()
	s.radius = 0.09
	_ball.shape = s
	_ball.collision_mask = 1
	main = load("res://scenes/street.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	main.opening.stop()
	root.get_node("Settings").phone_mode = true
	main._layout()
	h = main.hero
	c = main.story.cold
	c.next = Callable() # (here it ends with the card; what follows: cellar_checks.gd)
	main.pack.warned.connect(func(v): _heard[v] = _clock)
	await _kitchen()
	await _switch()
	await _sleepers()
	await _they_wake()
	await _one_stab()
	await _fight()
	await _lamps_out()
	await _struck_down()
	await _the_lift()
	await _by_hand()
	await _to_and_fro()
	await _players()
	await _in_one_breath()
	print("ALL THE TIME")
	ok(out == 0, "nobody was ever outside it, nor off the ground of the fight (%d pictures%s)" % [out, out_at])
	ok(sunk < 0.02, "nobody sank into the floor (%.3f m)" % sunk)
	ok(unseen == 0, "nothing of the rooms is ever drawn before him (%d of %d pictures%s)" % [unseen, behind, unseen_at])
	ok(cut < behind * 0.03, "and seldom has something to be cut away for that (%d of them)" % cut)
	ok(most_alive <= 3, "never more than three at him (%d)" % most_alive)
	ok(dark_blows > 0 and early == 0, "in the dark nobody strikes in the first second (%d blows in it all told)" % dark_blows)
	ok(crept < 0.25, "nor goes a step (%.2f m)" % crept)
	ok(darks > 15 and faced == darks, "whenever the lamps go one of them is in the picture (%d of %d%s)" % [faced, darks, unfaced])
	ok(taught == 0, "and nothing is taught while it is dark (%d pictures)" % taught)
	ok(together == 0, "nor two at once (%d pictures)" % together)
	ok(unheard.is_empty(), "and whoever strikes there is in the picture, or was heard 0.6 s before %s" % [unheard])
	ok(most[0] <= DRAWS, "at the most %d draw calls (%s; at most %d)" % [most[0], most[2], DRAWS])
	ok(most[1] <= TRIANGLES, "and %d triangles (%s; at most %d)" % [most[1], most[3], TRIANGLES])
	print("\n%d ok, %d failed" % [good, bad])
	quit(1 if bad > 0 else 0)


func step(bot = null) -> void:
	if bot != null:
		bot.play(TICK)
	await process_frame
	watch()


func watch() -> void:
	_clock += TICK
	if not c.on() or c.part == c.DONE or c.rooms == null or c._dark >= 0 or c.part == c.DARK:
		return
	pictures += 1
	# (whom he has by the throat stands at the end of his arm, a hand's breadth over the edge and still clear of every wall)
	for v in [h] + main.vampires.filter(func(q): return q.alive() and q.model.visible and not q.asleep and q.walks_into != 0):
		var p: Vector3 = c.Cold.within(v.global_position)
		sunk = maxf(sunk, -p.y)
		if v != h and v.state == v.CLIMB:
			continue
		var a: Rect2 = c.Cold.Plan.AREA.grow(0.15 if v != h and v.in_grip() else 0.02) if c.rooms.ringed else Rect2(-5.0, -11.3, 10.0, 22.6)
		var narrow: bool = p.z > -0.3 and p.z < 0.0 and absf(p.x - 1.2) > 0.8 or p.z > 9.0 and absf(p.x - 1.2) > 1.1 or p.z < -0.3 and absf(p.x) > 4.0
		if not a.has_point(Vector2(p.x, p.z)) or narrow:
			out += 1
			out_at = "; last %s at %s in %s" % [v.name, p, c.NAMES[c.part]]
	var live: Array = main.vampires.filter(func(v): return v.alive())
	if c.part == c.FIGHT:
		most_alive = maxi(most_alive, live.size())
	if c.out >= 0.0 and _was_out < 0.0: # the lamps have just gone
		darks += 1
		faced += 1 if main.vampires.any(func(v): return v.alive() and main.cam.shows(v)) and c._turning < c.OUT_TURN else 0
		if faced < darks and unfaced == "":
			unfaced = "; first after %.1f s of turning: %s" % [c._turning, live.map(func(v): return [v.name, v.state, main.cam.shows(v), c._faces_him(v), c.Cold.within(v.global_position).snapped(Vector3.ONE * 0.1), v == main.cam._heed, v == c._shown])]
		_stood_at.clear()
		for v in live:
			_stood_at[v] = v.global_position
	_was_out = c.out
	if c.out > 0.1:
		taught += 1 if words() != "" or main.touch.show_me != "" else 0
		if c.out < 0.9:
			for v in live:
				if v.state != v.STAND: # (whom he strikes there is driven back)
					_stood_at.erase(v)
				if _stood_at.has(v):
					crept = maxf(crept, _stood_at[v].distance_to(v.global_position))
	if c.out >= 0.0:
		var at_it: Array = live.filter(func(v): return v.state in [v.ATTACK, v.BITE])
		together += 1 if at_it.size() > 1 else 0
		for v in at_it:
			if v.state == v.ATTACK and not _strikes.get(v, false):
				dark_blows += 1
				early += 1 if c.out < 0.98 else 0
				if not main.pack.seen(v) and _clock - _heard.get(v, -9.0) < 0.58 or not main.pack.seen(v) and _clock - _heard.get(v, -9.0) > 4.0:
					unheard.append([v.name, snappedf(_clock - _heard.get(v, -9.0), 0.01)])
	for v in main.vampires:
		_strikes[v] = v.state == v.ATTACK
	if pictures % 20 == 0:
		_cost()
	var eye: Vector3 = root.get_camera_3d().global_position
	_ball.transform = Transform3D(Basis(), eye)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	# (close to a wall it stands behind it and looks through: every face of the rooms is seen from inside only. What counts is
	# what is drawn: is any face that is turned to it before his head or his chest?)
	var hit := false
	if pictures % 10 == 0 or space.intersect_shape(_ball, 3).size() > 0:
		behind += 1
		for up in [1.6, 1.2]:
			hit = hit or _faces_between(eye, h.global_position + Vector3.UP * up)
	var him = c.rooms.mat.get_shader_parameter("him")
	if hit and him != null and him.distance_to(here()) < 0.3 and _z < 9.1:
		cut += 1
	elif hit:
		unseen += 1
		unseen_at = "; last %s, camera at %s, he at %s in %s" % [_which, c.Cold.within(eye), c.Cold.within(h.global_position), c.NAMES[c.part]]


## Is any face of the rooms that is turned to `a` between `a` and `b`? (The gate is a lattice: one sees him through it.)
var _faces := {}
func _faces_between(a: Vector3, b: Vector3) -> bool:
	for mi: MeshInstance3D in [c.rooms.kitchen, c.rooms.room, c.rooms.lift, c.rooms.door]:
		if not mi.is_visible_in_tree():
			continue
		if not _faces.has(mi.mesh):
			_faces[mi.mesh] = mi.mesh.get_faces()
		var f: PackedVector3Array = _faces[mi.mesh]
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var p := inv * a
		var q := inv * b
		var x0 := minf(p.x, q.x)
		var x1 := maxf(p.x, q.x)
		var z0 := minf(p.z, q.z)
		var z1 := maxf(p.z, q.z)
		for i in range(0, f.size(), 3):
			var u := f[i]
			var v := f[i + 1]
			var w := f[i + 2]
			if u.x < x0 and v.x < x0 and w.x < x0 or u.x > x1 and v.x > x1 and w.x > x1 or u.z < z0 and v.z < z0 and w.z < z0 or u.z > z1 and v.z > z1 and w.z > z1:
				continue
			var n := (w - u).cross(v - u) # (Godot's faces turn clockwise)
			if n.dot(p - u) <= 0.0 or n.dot(q - u) >= 0.0:
				continue
			var on = Geometry3D.segment_intersects_triangle(p, q, u, v, w)
			if on != null and not (mi == c.rooms.room and on.x > c.Cold.ROW and on.distance_to(p) < c.rooms.opened()): # (cold.gd opened())
				_z = on.z + mi.position.z
				_which = "%s %s" % [mi.name, u]
				return true
	return false


func till(what: Callable, most_: float, bot = null) -> bool:
	var t := 0.0
	while t < most_:
		if what.call():
			return true
		await step(bot)
		t += TICK
	return what.call()


func wait(secs: float, bot = null) -> void:
	await till(func(): return false, secs, bot)


func at(x: float, z: float) -> Vector3:
	return c.Cold.out(Vector3(x, 0, z))


func here() -> Vector3:
	return c.Cold.within(h.global_position)


## The stick, toward `way` in the world.
func go(way: Vector3) -> void:
	var s := Vector2.ZERO
	if way.length() > 0.01:
		var yaw := wrapf(atan2(way.x, way.z) - main.cam.yaw - PI, -PI, PI)
		s = Vector2(-sin(yaw), cos(yaw))
	for a in [["right", s.x], ["left", -s.x], ["forward", s.y], ["back", -s.y]]:
		if a[1] > 0.05:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])


func key() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_K
		e.physical_keycode = KEY_K
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await step()


func press(what: String, down: bool) -> void:
	var n := int(what.substr(1))
	var e: InputEvent
	match what[0]:
		"k":
			e = InputEventKey.new()
			e.physical_keycode = n
			e.keycode = n
			e.pressed = down
		"m":
			e = InputEventMouseButton.new()
			e.button_index = n
			e.position = Vector2(400, 300)
			e.pressed = down
		"b":
			e = InputEventJoypadButton.new()
			e.button_index = n
			e.pressed = down
		"a":
			e = InputEventJoypadMotion.new()
			e.axis = n
			e.axis_value = 1.0 if down else 0.0
		"s":
			e = InputEventJoypadMotion.new()
			e.axis = JOY_AXIS_LEFT_Y
			e.axis_value = -1.0 if down else 0.0
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await step()


func tap(what: String) -> void:
	await press(what, true)
	await wait(0.05)
	await press(what, false)


func words() -> String:
	return main.toast.text if main.toast_busy() else ""


## He begins behind the staff door, as from Pause.
func again() -> void:
	go(Vector3.ZERO)
	main.begin("street", main.story.COLD)
	await till(func(): return c.part == c.KITCHEN and c.hud.black <= 0.0, 5.0)


## And is among the sleepers, the switch thrown.
func among(x := 0.6, z := 1.2) -> void:
	await again()
	c.rooms.pull(1.0)
	c.rooms.power()
	c.rooms.open_door(1.0)
	c._hums = c.LIGHTS.size()
	c.part = c.OPENS
	c._t = 9.0
	h.place(at(c.Cold.Plan.DOOR.x, 0.1), 0.0)
	await till(func(): return c.part == c.AMONG, 4.0)
	h.place(at(x, z), 0.0)
	main.cam.snap_behind(0.0)
	await step()


func asleep() -> Array:
	return main.vampires.filter(func(v): return v.asleep and v.alive())


func alive() -> Array:
	return main.vampires.filter(func(v): return v.alive())


# ---------------------------------------------------------------- the checks
func _kitchen() -> void:
	print("THE KITCHEN")
	main.begin("street", main.story.COLD)
	ok(c.part == c.DARK and c.hud.black == 1.0 and not main.touch.visible, "it is black before the rooms are made")
	await till(func(): return c.part == c.KITCHEN, 5.0)
	ok(main.place == c.rooms and not main.street.visible and not main.bike.visible and here().distance_to(c.Cold.START) < 0.1, "then he stands in the kitchen, the staff door behind him")
	ok(c.rooms.tubes == Vector3.ZERO and c.rooms.lit == Vector3.ZERO and c.rooms.cage == 0.0 and c.rooms.open == 0.0, "no lamp burns, and the way on is shut")
	await till(func(): return words() != "", 4.0)
	ok(words() == "The lift is gone. Find the power" and c.pointer.on, "\"%s\"" % words())
	# (at first the arrow was to come within 22 s of the black. Since the red lamp on the box shows the switch by itself it comes only to
	# who stands about for STANDS: so two things are asked, none at 2 s and one 20 s later)
	await wait(2.0)
	ok(c.hud.mark == null, "no arrow over the switch yet: its little red lamp shows it")
	await wait(20.0)
	ok(c.told.get("The lift is gone. Find the power", 0) >= 3 and c.part == c.KITCHEN, "said again and again while he does nothing (%d times)" % c.told.get("The lift is gone. Find the power", 0))
	ok(c.hud.mark != null and c.pointer.side == 0.0, "who stands about gets an arrow over it")
	main.cam.snap_behind(PI)
	await wait(0.5)
	ok(c.pointer.side != 0.0 and c.hud.mark == null, "and one at the edge points to it when it is not")
	main.cam.snap_behind(0.0)
	h.attack_down()
	await wait(0.1)
	h.attack_up()
	h.kick_down()
	h.gun_down()
	h.jump_down()
	await wait(0.8)
	h.gun_up()
	ok(h.state == h.MOVE and h.anim.sheath.mode == h.Sheath.HAND and c.part == c.KITCHEN, "ATTACK draws his sword and that is all it does here")
	# every way through it, both sides of the island
	for x in [2.4, -2.4]:
		h.place(at(x, -8.6), 0.0)
		main.cam.snap_behind(0.0)
		for z in [-6.0, -3.0, -1.9]:
			await till(func():
				go(at(x, z) - h.global_position)
				return Vector2(here().x - x, here().z - z).length() < 0.3, 6.0)
		ok(absf(here().z + 1.9) < 0.4, "one gets by the island at x %.1f" % x)
	go(Vector3.ZERO)
	go(at(-3.6, -5.0) - h.global_position)
	await wait(3.0)
	go(Vector3.ZERO)
	ok(here().x > -3.2, "the tables stand fast (%.2f)" % here().x)


func _switch() -> void:
	print("THE SWITCH")
	ok(main.touch.use == "", "no USE from afar")
	h.place(at(0.6, -1.6), -0.3)
	main.cam.snap_behind(0.0)
	await wait(0.2)
	ok(main.touch.use != "" and main.touch.show_me == "use" and "switch" in c.hud.task and main.touch.buttons().has("use"), "before it: \"%s\", and a button for the thumb with a ring round it" % c.hud.task)
	main.touch.use_down.emit()
	await step()
	ok(c.part == c.PULL, "USE throws it")
	h.attack_down()
	h.attack_up()
	var near := 9.0
	var order := []
	var t := 0.0
	var opened := -1.0
	while t < 8.0 and c.part in [c.PULL, c.OPENS] and not (c.rooms.open >= 1.0 and order.size() == 7):
		await step()
		t += TICK
		if c.part == c.PULL and c._t > c.PULLS[0] and c._t < c.PULLS[1]:
			var hand: Vector3 = h.model.global_transform * (h.anim.bone_at("RightHand").origin as Vector3)
			near = minf(near, hand.distance_to(c.rooms.handle()))
		var l := [c.rooms.tubes.x, c.rooms.tubes.y, c.rooms.tubes.z, c.rooms.lit.x, c.rooms.lit.y, c.rooms.lit.z, c.rooms.cage]
		for i in 7:
			if l[i] > 0.0 and not i in order:
				order.append(i)
		if c.rooms.open > 0.0 and opened < 0.0:
			opened = c._t
	ok(near < 0.16, "his hand is on it as it goes down (%.2f m from the wrist)" % near)
	ok(order == range(7), "the lamps come on one after another, from behind him to the lift %s" % [order])
	ok(c.rooms.open >= 1.0 and opened < 2.0 and main.sound.played.get("switch", 0) >= 0, "and the cold room's door slides open (%.1f s after)" % opened)
	ok(not h.posed.is_valid() and h.hands.is_valid(), "he is his own man again")
	await wait(1.4)
	ok(words() == "The lift. Through the cold room", "\"%s\"" % words())
	var bot = Bot.new(main)
	var looked := await till(func(): return c.part == c.LOOK, 15.0, bot)
	go(Vector3.ZERO)
	ok(looked and c._eye.current and main.touch.visible and main.touch.buttons().keys().all(func(n): return n in ["skip", "pause"]) and not main.touch.sticks, "on the threshold one sees them all, with SKIP and Pause and no other button")
	ok(c.rooms.lit == Vector3.ONE, "and every lamp burns")
	var seen := 0
	for i in 5:
		var p: Vector3 = c.Cold.out(c.Cold.Plan.COFFINS[i] + Vector3.UP)
		var q: Vector2 = c._eye.unproject_position(p)
		seen += 1 if q.x > 40 and q.x < root.size.x - 40 and not c._eye.is_position_behind(p) else 0
	ok(seen == 5, "five coffins in the picture (%d)" % seen)
	var hq: Vector2 = c._eye.unproject_position(h.global_position + Vector3.UP * 1.5)
	ok(hq.x > 60 and hq.x < c._eye.unproject_position(c.Cold.out(c.Cold.Plan.COFFINS[1] + Vector3.UP)).x, "Dominic left of those who sleep")
	var lasted: float = 0.0
	while c.part == c.LOOK and lasted < 4.0:
		await step()
		lasted += TICK
	ok(absf(lasted - c.LOOKS) < 0.15 and c.part == c.AMONG and main.cam.current and main.touch.visible, "for %.1f s, then he has him back" % lasted)


func _sleepers() -> void:
	print("THOSE WHO SLEEP")
	await wait(0.4)
	ok(words() == "The lift. Behind them. Quietly", "\"%s\"" % words())
	var l: Array = asleep()
	ok(l.size() == 3 and l.filter(func(v): return v.kin == "woman").size() == 2, "three of them, one man and two women")
	ok(l.all(func(v): return v._lids == 1.0 and v.state == v.STAND and not v.mind.awake), "their eyes shut")
	# not a breath: every bone but the head and what hangs on it stays where it is
	h.place(at(-3.5, 1.2), 0.0)
	await wait(1.5)
	var bones := ["Hips", "Spine", "Spine02", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Head"]
	var was := l.map(func(v): return bones.map(func(b): return v.anim.bone_at(b).origin))
	var moved := 0.0
	for i in 150:
		await step()
		for k in l.size():
			for j in bones.size():
				moved = maxf(moved, (was[k][j] as Vector3).distance_to(l[k].anim.bone_at(bones[j]).origin))
	ok(moved < 0.002, "they stand quite still: no breath, no sway (%.1f mm)" % (moved * 1000.0))
	var stand := l.all(func(v): return absf(v.global_position.y - 0.16) < 0.001 and c.Cold.within(v.global_position).x > 4.2)
	ok(stand, "each in his box")
	var v: Node3D = main._who("w1")
	h.place(v.home + Vector3(-1.9, 0, -1.6), 0.0) # (never past the middle, where they wake: that is 3.6 m now, it was 4.45)
	await wait(2.5)
	var a: float = v._look.x
	h.place(v.home + Vector3(-1.9, 0, 0.8), 0.0)
	await wait(0.15)
	var quick: float = absf(v._look.x - a)
	await wait(2.5)
	ok(absf(v._look.x - a) > 0.6 and quick < 0.25 and v._lids == 1.0, "her head comes round after him, slowly, and her eyes stay shut (%.0f degrees)" % rad_to_deg(absf(v._look.x - a)))
	ok(h.stroll and not h.peace, "he walks here, and can strike")


func _they_wake() -> void:
	print("THEY WAKE")
	await among()
	# he goes through them, and touches none
	var t := 0.0
	var eyes := -1.0
	var others := true
	var saw := 0.0
	var all_open := 0.0
	var turned := true
	while t < 14.0 and c.part == c.AMONG:
		go(at(1.2, 8.0) - h.global_position)
		await step()
		t += TICK
		if eyes < 0.0 and c.her._lids < 1.0:
			eyes = here().z
		if c.her._lids <= 0.0 and c.part == c.AMONG:
			all_open += TICK
			saw += TICK if main.cam.shows(c.her) else 0.0
		if c._wakes > 0.3 and c.part == c.AMONG:
			turned = turned and h.velocity.normalized().dot((at(1.2, 8.0) - h.global_position).normalized()) > 0.8
		if c._wakes >= 0.0 and c.part == c.AMONG:
			others = others and main._who("m0")._lids == 1.0 and main._who("w1")._lids == 1.0
	go(Vector3.ZERO)
	ok(eyes > c.MIDDLE - 0.05 and eyes < c.MIDDLE + 0.3, "past the middle the second woman's eyes open (%.1f m)" % eyes)
	ok(others and c.part == c.FIGHT, "the others' not yet; then they wake")
	ok(saw > 0.3 and saw > all_open * 0.85, "open they are seen: the picture has come round to her before anybody stirs (%.2f s of %.2f)" % [saw, all_open])
	ok(turned, "while it turns he goes on the way he went")
	# (the words "They wake" are gone: the critic's review 16, the growl and the picture say it)
	ok(c.rooms.ringed and words() == "", "and he cannot leave; nothing is written over it")
	# a thumb that steers the picture keeps it
	await among(0.6, 3.3)
	await wait(0.2)
	var yaw_: float = main.cam.yaw
	t = 0.0
	while t < 4.0 and c.part == c.AMONG:
		main.cam.since_look = 0.0
		go(at(0.6, 8.0) - h.global_position)
		await step()
		t += TICK
	go(Vector3.ZERO)
	ok(absf(wrapf(main.cam.yaw - yaw_, -PI, PI)) < 0.05 and c.part == c.FIGHT and t < 2.2, "a thumb on the picture keeps it where it is, and they wake all the same (%.1f s)" % t)
	await among()
	while c.part == c.AMONG:
		go(at(1.2, 8.0) - h.global_position)
		await step()
	go(Vector3.ZERO)
	var from: Vector3 = h.global_position
	var up := []
	t = 0.0
	h.safe_t = 99.0
	while t < 6.0 and up.size() < 3:
		await step()
		t += TICK
		for v in main.vampires:
			if not v.asleep and not up.any(func(q): return q[0] == v):
				up.append([v, t])
	var far := up.map(func(q): return q[0].home.distance_to(from))
	ok(up.size() == 3 and far[0] > far[1] and far[1] > far[2], "one after another, the nearest last %s" % [far.map(func(q): return snappedf(q, 0.1))])
	ok(absf(up[1][1] - up[0][1] - 1.2) < 0.05 and absf(up[2][1] - up[1][1] - 1.2) < 0.05, "1.2 s apart")
	await wait(2.2)
	ok(main.vampires.all(func(v): return not v.alive() or v._lids == 0.0 and v.walks_into == 47 and v.global_position.y < 0.01 and c.Cold.within(v.global_position).x < 3.75), "out of their boxes, on the floor, with open eyes")
	ok(c.rooms.open == 0.0, "the door is shut behind him")
	# he does nothing at all
	await among()
	t = 0.0
	while t < 30.0 and c.part == c.AMONG:
		await step()
		t += TICK
	ok(c.part == c.FIGHT and t > 14.0 and t < 17.5, "who does nothing has %.0f s before they wake by themselves" % t)
	ok(c.told.get("The lift. Behind them. Quietly", 0) >= 2, "and is told again where to go")
	# he goes back into the kitchen
	await among()
	h.place(at(1.2, -2.0), PI)
	await wait(20.0)
	ok(c.part == c.AMONG and asleep().size() == 3 and h.peace, "while he is back in the kitchen they sleep on, and he can do nothing to them from there")
	h.gun_down()
	await wait(0.05)
	h.gun_up()
	await wait(0.5)
	ok(c.part == c.AMONG, "no shot through the door either")
	# (beside the door, his back to the wall and along it: the lens stands behind it)
	for q in [[-0.4, 0.5, 0.0], [-0.4, 0.5, 0.7], [-2.5, 0.4, 0.3], [2.6, 0.45, -0.4], [2.6, 0.45, -1.2], [-0.4, 0.5, 1.3], [-0.6, 8.6, PI], [3.0, 8.6, 2.6]]:
		h.place(at(q[0], q[1]), q[2])
		main.cam.snap_behind(q[2])
		c._t = 0.0
		c._wakes = -1.0
		c.part = c.AMONG
		await wait(0.4)
	await among()
	h.place(at(1.2, 1.0), 0.0)
	var yes := await till(func(): return c.part == c.FIGHT, 20.0)
	ok(yes and c.Cold.Plan.AREA.has_point(Vector2(here().x, here().z)), "back among them it goes on")
	# a shot
	await among(2.0, 4.0)
	h.heading = PI * 0.5
	h.model.rotation.y = PI * 0.5
	main.cam.snap_behind(PI * 0.5)
	h.gun_down()
	await wait(0.05)
	h.gun_up()
	yes = await till(func(): return c.part == c.FIGHT, 2.5)
	ok(yes and alive().size() == 3, "a shot wakes them at once, all three")
	# somebody stands right before a box
	await among(3.55, 2.72)
	c._wakes = 0.0
	h.safe_t = 99.0
	await till(func(): return c.part == c.FIGHT, 2.0)
	await wait(7.0)
	# (before the coffins and not `way.solid()`: the path-finder keeps a body's width off every box, so it calls the floor half a metre
	# in front of a coffin shut as well, and there one of them may well stand. What is asked: on the floor, out of the box, walking)
	ok(c._rises.is_empty() and alive().all(func(v): return v.walks_into == 47 and v.global_position.y < 0.01 and c.Cold.within(v.global_position).x < 3.88), "and nobody stays in his box because he stands before it")


func _one_stab() -> void:
	print("ONE STAB")
	for n in ["w1", "m0", "w5"]:
		await among()
		var v: Node3D = c._who(n)
		h.place(v.home * Vector3(1, 0, 1) + Vector3(-1.9, 0, 0.2), PI * 0.5)
		main.cam.snap_behind(PI * 0.5)
		await step()
		h.attack_down()
		await wait(0.06)
		h.attack_up()
		await step()
		var how: String = h.swing
		var stood := 0.0
		var t := 0.0
		while t < 3.0 and v.state != v.GONE:
			await step()
			t += TICK
			stood = maxf(stood, (v.global_position - v.home).length()) if v.state == v.BURNING and v._t < 0.8 else stood
		ok(how == "ref_door_stab" and not v.alive() and c.stabbed.has(n), "%s: ATTACK beside the box runs %s through" % [n, "her" if v.kin == "woman" else "him"])
		ok(stood < 0.35, "%s burns in it (%.2f m from where %s slept)" % ["she" if v.kin == "woman" else "he", stood, "she" if v.kin == "woman" else "he"])
		var yes := await till(func(): return c.part == c.FIGHT, 2.0)
		ok(yes and alive().size() == 2 and c._t < 3.0, "the other two wake")
	h.safe_t = 0.0
	h.health = 1.0
	await wait(1.5)
	h.safe_t = 0.0
	h.struck_by(50.0, main.vampires[0].global_position, "claw")
	await till(func(): return main._lost > main.DEAD_FOR + 0.1, 6.0)
	await key()
	ok(c.part == c.FIGHT and not h.dead() and alive().size() == 2 and not c.her in main.vampires, "struck down: two of them, whom he has stabbed stays dead")
	main.begin("street", main.story.COLD)
	await till(func(): return c.part == c.KITCHEN, 5.0)
	ok(asleep().size() == 3, "begun from Pause there are three again")


func _fight() -> void:
	print("THE FIGHT")
	await among()
	var bot = Bot.new(main)
	await till(func(): return c.part == c.FIGHT, 12.0, bot)
	ok(main.pack.most == 2 and main.pack.gap == 0.65 and main.pack.wise == 1.0 and main.pack.mild == 1.0, "as hard as the first one in the club, and they see through him")
	ok(c.low_lines() and main.touch.visible, "what is said stands at the foot of the picture")
	var won := await till(func(): return c.part == c.WAY, 90.0, bot)
	ok(won and c.had_dark, "won; the lamps went out once in it")
	ok(main.touch.show_me == "", "no button is pointed out any more")
	ok(not c.rooms.ringed and c.rooms.night < 1.0 and c.out < 0.0, "the ring is open, the lamps burn")
	ok(alive().is_empty() and main._men[0].health_max >= 34.0, "nobody else comes")
	await wait(4.0)
	ok(main.vampires.all(func(v): return not v.alive()) and c.part == c.WAY, "no fourth")


## Into the fight, the two who are left before him, and the lamps about to go.
func to_the_dark() -> void:
	c._fight(true)
	h.safe_t = 99.0
	await till(func(): return c._rises.is_empty(), 8.0)
	main.vampires[0].leave()
	c._all_out = maxf(c._all_out, c.OUT_FIRST)
	await till(func(): return c.out >= 0.0, 6.0)


func _lamps_out() -> void:
	print("THE LAMPS GO OUT")
	await again()
	c._fight(true)
	h.safe_t = 99.0
	await wait(3.0)
	ok(c.out < 0.0 and c.rooms.night == 0.0, "not while all three have only just woken")
	var busy := 0
	var t := c._t as float
	while c.out < 0.0 and t < 25.0:
		await step()
		t += TICK
	busy = alive().filter(func(v): return v.state in [v.ATTACK, v.BITE]).size()
	# (was: 15 to 18 s into the fight. They can take 1.5 times as much instead of 4 now, so it is over sooner, and the critic's
	# review 16 ties the lamps to the fight: 10 s after the last has stepped out, or when the first of them dies)
	ok(c._all_out > 9.9 and c._all_out < 13.0 and busy == 0, "with all three left %.0f s after the last stepped out (%.0f s into it), and never into a blow that is on its way" % [c._all_out, t])
	await to_the_dark()
	await step()
	ok(c.out >= 0.0 and c.out < 0.1 and c.rooms.night == 1.0, "when the first of them is dead it goes dark sooner")
	ok(h.mats[0].get_shader_parameter("night") == 1.0 and main.vampires[1].mat.get_shader_parameter("night") == 1.0 and main.touch.visible and main.touch.modulate.a == 1.0, "he and they are black, the buttons are not")
	ok(main.pack.most == 1 and main.pack.queue and main.pack.still > 0.9, "one at a time from now on, and none in the first second")
	await wait(0.4)
	c._sparks(h.global_position + Vector3.UP)
	await step()
	ok(c.rooms.flash > 0.8 and h.mats[0].get_shader_parameter("night") < 0.4, "a blow that lands lights it for a moment")
	await wait(0.4)
	ok(c.rooms.flash < 0.05, "and no longer")
	# Pause in the dark
	var was: float = c.out
	main._pause()
	for i in 40:
		await process_frame
	ok(paused and absf(c.out - was) < 0.05, "Pause holds it")
	main._pause()
	h.safe_t = 99.0
	t = c.out
	while c.out >= 0.0 and t < 8.0:
		await step()
		t += TICK
	await step()
	ok(absf(t - c.OUT_FOR) < 0.2 and c.rooms.night < 1.0, "it lasts %.1f s" % t)
	await wait(0.5)
	ok(c.rooms.night == 0.0 and main.pack.most == 2 and not main.pack.in_dark and h.mats[0].get_shader_parameter("night") == 0.0, "then all of it is as before")
	await wait(12.0)
	ok(c.out < 0.0 and c.had_dark, "and it does not come twice")
	# what they do in it, watched by watch(): the same dark over and over, he stands or turns away
	for i in 14:
		await to_the_dark()
		main.cam.snap_behind(randf() * TAU)
		await till(func():
			h.safe_t = 0.0
			h.health = 100.0
			return c.out < 0.0, 6.0)
	# struck down in it
	await to_the_dark()
	await wait(1.0)
	h.safe_t = 0.0
	h.health = 1.0
	h.struck_by(50.0, main.vampires[1].global_position, "claw")
	await wait(0.6)
	ok(h.dead() and c.rooms.night == 0.0 and c.out < 0.0, "struck down in the dark: the lamps come back")
	await till(func(): return main._lost > main.DEAD_FOR + 0.1, 6.0)
	await key()
	ok(c.part == c.FIGHT and not c.had_dark and c.rooms.night == 0.0 and alive().size() == 3, "and it begins in the light again")
	# the last of them dies in it
	await to_the_dark()
	for v in alive():
		v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
	await wait(0.6)
	ok(c.rooms.night == 0.0, "nobody left: the lamps come back at once")
	# from Pause away in the middle of it
	await to_the_dark()
	main.begin("street")
	await wait(0.3)
	ok(h.mats[0].get_shader_parameter("night") in [null, 0.0] and not main.pack.in_dark and main.pack.still == 0.0 and main._men[0].health_max == 34.0, "gone from it in the dark, nothing of it comes along to the street")


func _struck_down() -> void:
	print("STRUCK DOWN")
	await again()
	c._fight(true)
	for n in 3:
		await wait(1.0)
		h.safe_t = 0.0
		h.health = 1.0
		h.struck_by(50.0, main.vampires[0].global_position, "claw")
		await till(func(): return main._lost > main.DEAD_FOR + 0.1, 6.0)
		await key()
		h.safe_t = 9.0
		root.get_node("Controls").last = "touch"
		ok(c.part == c.FIGHT and not h.dead() and h.health == h.HEALTH and h.bandages == h.BANDAGES and alive().size() == 3 and here().distance_to(c.FROM) < 0.6 and c.rooms.open == 0.0 and c.rooms.lit == Vector3.ONE, "any button, and the fight begins again: no switch, no walk")
		var said := ""
		for i in 160:
			await step()
			said = words() if "They know that cut" in words() else said
		ok((main.pack.wise == 0.0) == (n >= 1) and (main.pack.mild == 0.8) == (n >= 1) and (said != "") == (n == 1), "%d times: %s" % [n + 1, "they are easier on him" + (", and what to do is said" if n == 1 else "") if n >= 1 else "the same once more"])
	var was: float = c._t
	main._pause()
	for i in 30:
		await process_frame
	ok(paused and absf(c._t - was) < 0.05 and not main.touch.visible, "Pause holds it")
	main._pause()


func _the_lift() -> void:
	print("THE LIFT")
	await again()
	c._fight(true)
	c._nobody()
	await till(func(): return c.part == c.WAY, 4.0)
	await wait(0.3)
	ok(words() == "The lift" and c.pointer.on and c._box.visible, "\"%s\"; the bandages are there" % words())
	await wait(12.0)
	ok(c.told.get("The lift", 0) >= 2 and c.rooms.gate_open == 0.0, "said again while he stands; its gate is shut")
	h.place(at(1.2, 5.0), 0.0)
	await wait(0.5)
	ok(c.rooms.gate_open == 0.0, "from afar")
	h.place(at(-0.5, 7.4), 0.0)
	h.health = 30.0
	h.bandages = 0
	await wait(0.2)
	ok(h.health == 70.0 and h.bandages == h.BANDAGES and not c._box.visible, "the bandages: 40 health, and all of them again")
	h.place(at(1.2, 7.4), 0.0)
	main.cam.snap_behind(0.0)
	await wait(1.0)
	ok(c.rooms.gate_open == 1.0, "near it the gate opens")
	var got := []
	var hear := func(): got.append(1)
	c.entered.connect(hear)
	var bot = Bot.new(main)
	var yes := await till(func(): return c.part == c.LIFT, 6.0, bot)
	go(Vector3.ZERO)
	ok(yes and main.touch.visible and main.touch.buttons().keys().all(func(n): return n in ["skip", "pause"]) and not main.touch.sticks, "he steps in, and there are only SKIP and Pause")
	await _the_ride()
	yes = main.story.ended
	# (was: black at its end. Now the last picture stands behind the card: the gate, and one candle)
	ok(yes and got.size() == 1 and c.rooms.candle.visible and c._eye.current and c.part == c.DONE, "and it takes him down")
	var on_card: Array = main.story._card.find_children("*", "Label", true, false).map(func(l): return l.text) + main.story._card.find_children("*", "Button", true, false).map(func(b): return b.text)
	ok("BELOW THE CLUB" in on_card and "The cold room again" in on_card and "Play it again" in on_card, "\"%s\"" % " ".join(on_card.filter(func(w): return w != "")))
	await wait(1.4)
	main.story._card.find_children("*", "Button", true, false).filter(func(b): return b.text == "The cold room again")[0].pressed.emit()
	await step()
	ok(c.part == c.DARK and not main.story.ended, "or the cold room once more")
	await till(func(): return c.part == c.KITCHEN, 4.0)
	got.clear()
	c.next = func(): got.append(2)
	c._through()
	ok(got == [1, 2] and not main.story.ended, "whoever builds what lies below puts it there instead of the card (`next`)")
	c.next = Callable()
	c.entered.disconnect(hear)


## Its scene, picture by picture.
func _the_ride() -> void:
	var said := []
	var t := 0.0
	var stood: Vector3 = h.global_position
	var moved := 0.0
	var seen_ := true
	var radio := [99.0, 0.0]
	var up := -1.0
	var was := 0.0
	var smooth := true
	var held := 9.0
	var lens := []
	while c.part == c.LIFT and t < 25.0:
		await step()
		t += TICK
		if c.part != c.LIFT:
			break
		var now: String = c.hud.told if c.hud._told_t > 0.0 else ""
		if now != "" and not now in said:
			said.append(now)
		moved = maxf(moved, h.global_position.distance_to(stood))
		var head: Vector3 = h.model.global_transform * (h.anim.bone_at("Head").origin as Vector3) + Vector3.UP * 0.05
		var q: Vector2 = c._eye.unproject_position(head)
		seen_ = seen_ and not c._eye.is_position_behind(head) and Rect2(Vector2.ZERO, root.size).has_point(q)
		if c.rooms.radio.visible:
			radio = [minf(radio[0], c._t), maxf(radio[1], c._t)]
			if c._t > 4.0 and c._t < 13.5:
				held = minf(held, 0.45 - c.rooms.radio.global_position.distance_to(head))
		if up < 0.0 and c.rooms.gone > 2.5:
			up = c._t
		smooth = smooth and c.rooms.gone >= was and c.rooms.gone - was < 0.03
		was = c.rooms.gone
		if lens.is_empty() or lens[-1] != c._eye.fov:
			lens.append(c._eye.fov)
	ok(said == ["Dom? If that's you, turn round.", "Tess. Where are you?", "Don't come down.", "I mean it, Dom.", "I'm already on my way."], "Tess on the radio: %s" % " / ".join(said))
	ok(absf(t - c.RIDE) < 0.1, "it lasts %.1f s" % t)
	ok(lens.size() >= 5 and seen_, "six pictures, his face or the back of his head in each")
	ok(moved < 0.02, "he stands still in it (%.3f m)" % moved)
	ok(up > 2.0 and up < 3.4 and smooth and c.rooms.gone > 15.0, "the cold room goes up out of the picture (%.1f s), %.0f metres in all" % [up, c.rooms.gone])
	ok(radio[0] < 3.2 and radio[1] > 13.0 and held > 0.0, "the radio is in his hand, near his mouth, as long as she talks")
	ok(h.anim.sheath.mode == h.Sheath.HAND, "his sword is drawn at its end")


## From the staff door to the fight with nothing but keys, or a controller, as they come and with other buttons chosen.
func _by_hand() -> void:
	print("WITH KEYS, WITH A CONTROLLER, AND WITH BUTTONS OF ONE'S OWN")
	var C = root.get_node("Controls")
	var S = root.get_node("Settings")
	S.phone_mode = false
	main._layout()
	for way in ["keyboard and mouse", "own keys", "controller", "own buttons"]:
		var pad: bool = "controller" in way or "buttons" in way
		var own: bool = "own" in way
		C.fake = {0: ["Xbox Wireless Controller", true]} if pad else {}
		C.reset("standard" if pad else "keys")
		var list: Dictionary = C.pad_list("standard") if pad else C.keys
		if own:
			for q in ([["attack", "b0"], ["kick", "a4"], ["jump", "b3"], ["gun", "b9"], ["sprint", "a5"], ["pause", "b8"]] if pad else [["forward", "k73"], ["attack", "k74"], ["kick", "k75"], ["jump", "k76"], ["gun", "k85"], ["sprint", "k79"], ["pause", "k77"]]):
				C.put(list, q[0], 0, q[1])
			C._apply()
		var ahead: String = "stick" if pad else list.forward[0]
		await again()
		h.place(at(0.3, -4.0), 0.0) # (straight ahead of him)
		h.place(at(-0.1, -3.2), 0.0)
		main.cam.snap_behind(0.0)
		await press(ahead, true)
		var near := await till(func(): return c._by_it(), 6.0)
		await press(ahead, false)
		await step()
		ok(near and C.word(list.attack[0], 0 if pad else -1) in c.hud.task, "%s: \"%s\"" % [way, c.hud.task])
		var which: String = {"keyboard and mouse": "attack", "own keys": "kick", "controller": "attack", "own buttons": "jump"}[way]
		await tap(list[which][0])
		var on := await till(func(): return c.part == c.OPENS and c.rooms.open >= 1.0, 6.0)
		ok(on, "%s: %s throws the switch" % [way, which])
		await wait(1.2)
		h.place(at(1.2, -1.6), 0.0)
		main.cam.snap_behind(0.0)
		await press(ahead, true)
		var looked := await till(func(): return c.part == c.LOOK, 8.0)
		await press(ahead, false)
		await wait(0.6)
		await tap(list.cam[0])
		ok(looked and c.part == c.AMONG and h.state == h.MOVE and asleep().size() == 3, "%s: SKIP ends the picture of them, and strikes nobody" % way)
		h.place(c._who("w1").home * Vector3(1, 0, 1) + Vector3(-1.8, 0, 0), PI * 0.5)
		main.cam.snap_behind(PI * 0.5)
		await wait(0.1)
		await tap(list.attack[0])
		await wait(0.8)
		ok(c.stabbed.has("w1"), "%s: attack is the stab" % way)
		# the lift: SKIP does not end its scene in the first moments, then it does
		c._way_on()
		h.place(at(1.2, 7.6), 0.0)
		main.cam.snap_behind(0.0)
		await wait(0.9)
		await press(ahead, true)
		var inside := await till(func(): return c.part == c.LIFT, 5.0)
		await press(ahead, false)
		await tap(list.cam[0])
		var early_: bool = c.part == c.LIFT and c._t < 0.4
		await wait(0.5)
		await tap(list.cam[0])
		ok(inside and early_ and main.story.ended, "%s: he walks into the lift, and SKIP ends its scene, but not at once" % way)
		await again()
		ok(c.rooms.gone == 0.0 and c.rooms.room.position.y == 0.0 and not c.rooms.radio.visible and not c.rooms.shaft.visible and not h.posed.is_valid(), "%s: begun again all of it is where it was" % way)
		await tap(list.pause[0])
		var stood := paused
		await tap(list.pause[0])
		ok(stood and not paused, "%s: Pause pauses" % way)
		C.reset("standard" if pad else "keys")
	C.fake = {}
	C.pad = -1
	S.phone_mode = true
	main._layout()
	C.last = "touch"
	await step()


## From Pause to the street, the doorman, the club and the cold room, in every order, three times.
func _to_and_fro() -> void:
	print("TO AND FRO")
	var all: Array = main._menu.find_children("*", "Button", true, false)
	ok(all.any(func(b): return b.text == "The cold room"), "Pause leads there")
	main._pause()
	var shown := func(): return all.filter(func(b): return b.is_visible_in_tree()).map(func(b): return b.text)
	var first: Array = shown.call()
	main._menu_button("Single fights").pressed.emit()
	var then: Array = shown.call()
	ok(paused and "Single fights" in first and not "Fight a group" in first and "Fight a group" in then and "Practice dummies" in then and "Go on" in then, "the single fights stand behind one button %s" % [then])
	main._menu_button("Back").pressed.emit()
	ok(paused and shown.call() == first, "and back")
	main._menu_button("Single fights").pressed.emit()
	main._pause()
	main._pause()
	ok(shown.call() == first, "Pause opens with the parts of the story")
	main._pause()
	var wrong := []
	var club = main.story.club
	for i in 3:
		for to in ["The cold room", "Merrow Street, from the start", "The cold room", "The club", "The cold room", "The doorman", "The club", "The doorman", "The cold room", "Practice dummies", "The cold room", "Fight a group", "The club", "The cold room"]:
			main._pause()
			main._menu_button(to).pressed.emit()
			for k in 4:
				await step()
			var cold: bool = to == "The cold room"
			var hall: bool = to == "The club"
			var inside: bool = cold or hall
			var place = c.rooms if cold else club.rooms if hall else main.street
			var bad_ := []
			for q in [["paused", paused], ["on", c.on() != cold or club.on() != hall], ["place", main.place != place or main.pack.way != main.place.way], ["shown", main.street.visible == inside or main.bike.visible == inside or (c.rooms != null and c.rooms.visible) != cold or club.rooms != null and club.rooms.visible != hall], ["sound", main.sound._in != inside], ["peace", h.peace != inside], ["hands", h.hands.is_valid() != cold], ["ring", (h.collision_mask & 32 != 0) != (inside or main.story.door.part == main.story.door.FIGHT)], ["cam", not main.cam.current and not main.story.cutting() and not main.story.dark()], ["health", main._men[0].health_max != (34.0 * c.LASTS if cold else 34.0)], ["asleep", main._men[0].asleep != cold]]:
				if q[1]:
					bad_.append(q[0])
			if not bad_.is_empty():
				wrong.append([to, bad_])
			await wait(0.4 if i < 2 else 0.05)
	ok(wrong.is_empty(), "three rounds: every time all of it is right %s" % [wrong])
	main.begin("street")
	await step()
	ok(c._loud.values().max() == 0.0 and not c.hud.visible and not c.pointer.visible and main.traffic.many > 0, "and nothing of it goes along to the street")


## Three kinds of players, with a sleeper stabbed first and with none: each is in the lift within three tries (four runs of
## each: tests/cold_runs.gd).
func _players() -> void:
	print("THREE PLAYERS")
	for who in ["slow", "quick", "attack"]:
		for stab in ["", "m0"]:
			seed(100)
			main.begin("street", main.story.COLD)
			var make := func():
				var b = Bot.new(main)
				b.stabs = stab
				b.heals = who != "attack"
				b.hand = 1.6 if who == "slow" else 1.0
				if who == "attack":
					b.rows = ["attack attack attack"]
				return b
			var bot = make.call()
			var falls := 0
			var t := 0.0
			while t < 240.0 and falls < 4 and not main.story.ended:
				await step(bot)
				t += TICK
				if main._lost > main.DEAD_FOR + 0.1:
					falls += 1
					await key()
					bot = make.call()
			go(Vector3.ZERO)
			ok(main.story.ended and falls < 3, "%s, %s: in the lift after %.0f s, struck down %d times" % [{"slow": "a slow thumb", "quick": "a quick one", "attack": "ATTACK and nothing else"}[who], "one stabbed" if stab != "" else "none touched", t, falls])


## From where the last fight of the street begins to the lift, by his buttons alone: nobody is put anywhere, nothing is
## skipped, and who falls presses a button and tries again.
func _in_one_breath() -> void:
	print("IN ONE BREATH, FROM THE LAST FIGHT OF THE STREET TO THE LIFT")
	var last: int = main.story.FIGHTS.size() - 1
	main.begin("street", last)
	var bot = StreetBot.new(main)
	bot.heals = true
	var parts := []
	var fell := {}
	var t := 0.0
	while t < 60.0 * 18.0 and not main.story.ended:
		bot.tick(TICK)
		await step()
		t += TICK
		var n: int = main.story.fight
		var now: String = "street" if n == last else "doorman" if n < main.story.CLUB else "club" if n == main.story.CLUB else c.NAMES[c.part]
		if parts.is_empty() or parts[-1] != now:
			parts.append(now)
		if main._lost > main.DEAD_FOR + 0.1:
			fell[now] = fell.get(now, 0) + 1
			await key()
			bot = StreetBot.new(main)
			bot.heals = true
	go(Vector3.ZERO)
	parts.erase(c.NAMES[c.DONE])
	ok(main.story.ended and c.part == c.DONE, "the last four, the doorman, the club, the cold room, and down: %.0f s" % t)
	ok(parts == ["street", "doorman", "club"] + [c.DARK, c.KITCHEN, c.PULL, c.OPENS, c.LOOK, c.AMONG, c.FIGHT, c.WAY, c.LIFT].map(func(p): return c.NAMES[p]), "each part once and in its order: %s" % " ".join(parts))
	ok(fell.values().all(func(n): return n < 3), "and none of it took him more than three tries (struck down: %s)" % str(fell))


func _cost() -> void:
	var draws := 0
	var tris := 0
	for mi: Node in main.find_children("*", "GeometryInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var mesh: Mesh = mi.mesh if mi is MeshInstance3D else (mi.multimesh.mesh if mi is MultiMeshInstance3D and mi.multimesh != null else null)
		if mesh == null:
			continue
		var n: int = 1 if mi is MeshInstance3D else (maxi(mi.multimesh.visible_instance_count, 0) if mi.multimesh.visible_instance_count >= 0 else mi.multimesh.instance_count)
		if n == 0:
			continue
		var twice: int = 2 if mi.material_override != null and mi.material_override.next_pass != null else 1 # (the ink line)
		for s in mesh.get_surface_count():
			draws += twice
			if mesh is ArrayMesh:
				var k: int = mesh.surface_get_array_index_len(s)
				tris += (k if k > 0 else mesh.surface_get_array_len(s)) / 3 * n * twice
			else:
				tris += 2 * n * twice
	if draws > most[0]:
		most[0] = draws
		most[2] = c.NAMES[c.part]
	if tris > most[1]:
		most[1] = tris
		most[3] = c.NAMES[c.part]
