extends SceneTree
## What must hold for the doorman's fight, played in the real scene by players of every sort:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/doorfight_checks.gd
const Bot = preload("res://tests/door_bot.gd")
const StreetBot = preload("res://tests/bot.gd")
const TICK := 1.0 / 60.0
const DRAWS := 150
const TRIANGLES := 245000
const WARNS := {"GRAB": 0.90, "BACK": 0.60, "SWEEP": 0.75, "STAMP": 0.75} # seconds, at the least
const STANDS_OPEN := {"GRAB": 1.15, "BACK": 0.7, "SWEEP": 0.85, "STAMP": 0.7}
var main: Node
var h
var d
var good := 0
var bad := 0
var now := 0.0
# watched the whole time
var out := 0 # frames Dominic was off the ground of the fight
var his_out := 0
var sunk := 0.0
var slid := 0.0 # metres a boot of the doorman's that stood has moved
var slips := 0
var calm := 0.0 # the same, while he strikes no blow
var in_him := 0 # frames the camera was in him
var in_wall := 0
var walls := ""
var close := INF # metres from one's middle to the other's
var hidden := 0 # frames he was out of the picture in his warning, no thumb on it
var warned := 0
var gone := 0.0 # the farthest his head went from one picture to the next
var gone_at := ""
var hand_off := 0.0 # metres the throat was from the hand that has it
var feet_low := INF
var most := [0, 0, ""] # draw calls and triangles
var _boots := {}
var _head := Vector3.ZERO
var _count := 0
var _tries := 0
var _shot := 0 # (what the scene has done: the picture changes with it)
var _ball := PhysicsShapeQueryParameters3D.new()
# of one blow after another
var began := {}
var warns := {}
var opens := {}
var _open := 0.0
var _open_of := ""
var tale := {}
var old_hints := 0 # pictures of a warning in which something else was still written there
var on_head := 0 # and of the fight in which it was written over his head
var written := 0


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
	main.story.door.next = Callable() # (this one ends at the doorman's door, with the card; how it goes on inside is club_checks.gd)
	for i in 20:
		await process_frame
	h = main.hero
	d = main.story.door
	h.hurt.connect(func(x, _f, _w): tale["hurt"] = tale.get("hurt", 0.0) + x)
	h.freed.connect(func(_w): tale["freed"] = tale.get("freed", 0) + 1)
	await _title()
	await _what_goes()
	await _comes()
	await _scene()
	await _one_tap()
	await _way_there()
	await _caught()
	await _blows()
	await _rules()
	await _players()
	await _retry()
	await _whole()
	await _unbroken()
	await _rest()
	ok(out == 0, "nobody left the ground of the fight (%d pictures)" % out)
	ok(his_out == 0, "nor did he, but for the step before his own door (%d)" % his_out)
	ok(sunk < 0.03, "nobody sank into the street (%.3f m)" % sunk)
	ok(slid < 0.05 and slips <= 12, "no boot of his slid while it stood (%.3f m in a picture at the worst; more than 2 cm in %d of %d pictures)" % [slid, slips, _count])
	ok(close > 0.50, "the two never stood in one another (%.2f m from middle to middle)" % close)
	ok(gone < 0.26, "his head never leapt, not in a lunge either (%.3f m in a picture, %s)" % [gone, gone_at])
	ok(calm < 0.10, "nor while he stands or walks (%.3f m)" % calm)
	ok(in_him == 0, "the camera was never in him (%d pictures)" % in_him)
	ok(in_wall == 0, "nor in a wall (%d%s)" % [in_wall, walls])
	ok(warned > 500 and hidden < warned * 0.02, "and while he warned he was in the picture: all but %d of %d pictures" % [hidden, warned])
	ok(written > 300 and on_head == 0, "nothing was ever written over his head (%d of %d pictures)" % [on_head, written])
	ok(old_hints == 0, "nor did an old hint stand there while a new blow was coming (%d)" % old_hints)
	ok(most[0] <= DRAWS, "at the most %d draw calls (%s; at most %d)" % [most[0], most[2], DRAWS])
	ok(most[1] <= TRIANGLES, "and %d triangles (at most %d)" % [most[1], TRIANGLES])
	print("\n%d ok, %d failed" % [good, bad])
	quit(1 if bad > 0 else 0)


func step(bot = null) -> void:
	if bot != null:
		bot.tick(TICK)
	await process_frame
	now += TICK
	watch()


func watch() -> void:
	_count += 1
	var cut: bool = d.part == d.SCENE and d._said.size() != _shot or d.tries != _tries
	_shot = d._said.size()
	_tries = d.tries
	if cut:
		_head = Vector3.ZERO
		_boots.clear()
	if d.him == null or d.part == d.OFF:
		return
	var v = d.him
	var p: Vector3 = h.global_position
	if OS.has_environment("SAY") and main.street.ground_y(p.x, p.z) - p.y > 0.03:
		print("    sunk %s st %d act %s held %s air %s" % [p, h.state, h._act, h.held_by != null, h.leap.air])
	sunk = maxf(sunk, main.street.ground_y(p.x, p.z) - p.y)
	if _count % 20 == 0:
		_cost()
	if d.part == d.FIGHT:
		var a: Rect2 = d.AREA.grow(0.02)
		out += 0 if a.has_point(Vector2(p.x, p.z)) else 1
		if OS.has_environment("SAY") and v.global_position.x > 8.95 and not v.ends and absf(v.global_position.z - 32.0) > 3.4 and _count % 5 == 0:
			print("    houses %s %s %.2f" % [v.global_position, v.names[v.state], v._t])
		if OS.has_environment("SAY") and not a.has_point(Vector2(p.x, p.z)):
			print("    out %s st %d act %s held %s air %s" % [p, h.state, h._act, h.held_by != null, h.leap.air])
		if p.distance_to(v.global_position) < 20.0 and not v.ends:
			his_out += 0 if a.grow_side(SIDE_RIGHT, 1.2).has_point(Vector2(v.global_position.x, v.global_position.z)) else 1
		if h.held_by == null and h._near_one == null and not h.leap.air:
			close = minf(close, Vector2(p.x - v.global_position.x, p.z - v.global_position.z).length())
		var c: Vector3 = main.cam.global_position
		if main.cam.current and Vector2(c.x - v.global_position.x, c.z - v.global_position.z).length() < 0.62 and c.y < 2.4:
			in_him += 1
		_ball.transform = Transform3D(Basis(), c)
		if main.cam.current and main.get_world_3d().direct_space_state.intersect_shape(_ball, 1).size() > 0:
			in_wall += 1
			if OS.has_environment("SAY"):
				print("    wall cam %s hero %s inside %s him %s %s %.2f" % [c, p, main.cam.inside, v.global_position, v.names[v.state], v._t])
			walls = "; last with Dominic at %s" % p
		if main.toast_busy() and main.cam.current:
			written += 1
			var face: Vector3 = v.face_at()
			if not main.cam.is_position_behind(face):
				var r: float = main.cam.unproject_position(face + main.cam.global_basis.x * 0.2).distance_to(main.cam.unproject_position(face))
				on_head += 1 if main.toast.get_global_rect().grow(r).has_point(main.cam.unproject_position(face)) else 0
			if v.striking() and v._t > 0.1 and not d._on in ["", "rule", "end", {v.GRAB: "grab", v.BACK: "back", v.SWEEP: "sweep", v.STAMP: "stamp"}.get(v.state, "")]:
				old_hints += 1
		if v.striking():
			warned += 1
			hidden += 0 if main.cam.since_look < 1.0 or main.cam.is_position_in_frustum(v.chest_at()) else 1
	if v.visible and v.state != v.FALL:
		for s in v._boot:
			var b: Dictionary = v._boot[s]
			var at: Vector3 = v.model.global_transform * v.anim.bone_at(s + "ToeBase").origin
			if b.on and _boots.has(s) and _boots[s][1] and not b.mends:
				slips += 1 if ((at - _boots[s][0]) * Vector3(1, 0, 1)).length() > 0.02 else 0
				if OS.has_environment("SAY") and ((at - _boots[s][0]) * Vector3(1, 0, 1)).length() > 0.02:
					print("    slid %.3f %s %s at %.2f, boot %s, was %s, ball %s, hips %.2f" % [((at - _boots[s][0]) * Vector3(1, 0, 1)).length(), s, v.names[v.state], v._t, b.at.snapped(Vector3.ONE * 0.01), _boots[s][2].snapped(Vector3.ONE * 0.01), at.snapped(Vector3.ONE * 0.01), ((v.model.global_transform * v.anim.bone_at("Hips").origin - b.at) * Vector3(1, 0, 1)).length()])
				slid = maxf(slid, ((at - _boots[s][0]) * Vector3(1, 0, 1)).length())
			_boots[s] = [at, b.on and not b.mends, b.at]
	else:
		_boots.clear()
	var head: Vector3 = v.model.global_transform * v.anim.bone_at("Head").origin
	if OS.has_environment("SAY") and v.visible and _head != Vector3.ZERO and head.distance_to(_head) > 0.13:
		print("    leap %.2f %s at %.2f, part %d" % [head.distance_to(_head), v.names[v.state], v._t, d.part])
	if v.visible and _head != Vector3.ZERO and v.state in [v.GUARD, v.WALK]:
		calm = maxf(calm, head.distance_to(_head))
		if OS.has_environment("SAY") and head.distance_to(_head) > 0.1:
			print("    calm %.2f %s t %.2f at %s" % [head.distance_to(_head), v.names[v.state], v._t, v.global_position])
	if v.visible and _head != Vector3.ZERO and head.distance_to(_head) > gone:
		gone = head.distance_to(_head)
		gone_at = "%s at %.2f" % [v.names[v.state], v._t]
	_head = head if v.visible else Vector3.ZERO
	if h.held_by == v and v._t > 0.5 and v._t < 1.5:
		hand_off = maxf(hand_off, (h.model.global_transform * h.anim.bone_at("neck").origin).distance_to(v.palm()))
		feet_low = minf(feet_low, minf((h.model.global_transform * h.anim.bone_at("LeftToeBase").origin).y, (h.model.global_transform * h.anim.bone_at("RightToeBase").origin).y) - main.street.ground_y(p.x, p.z))
	if v.state == v.GUARD and _open_of != "" and _open == 0.0:
		_open_of = ""
	if v.open_now() and _open_of != "" and v.state != v.KNEE:
		_open += TICK
	elif _open_of != "" and _open > 0.0:
		opens[_open_of] = minf(opens.get(_open_of, 9.0), _open)
		_open_of = ""
		_open = 0.0


## The fight from Pause, and past the scene; `him`: what the doorman does from then on is ours to say.
func fight(ours := false) -> void:
	main.begin("street", main.story.FIGHTS.size())
	_hear()
	for i in 30:
		await step()
	main.story.skip()
	_head = Vector3.ZERO
	_boots.clear()
	await step()
	tale = {}
	if ours:
		d.him._rest = 1e9
		d.him.fights = true


var _heard: Node = null


func _hear() -> void:
	if _heard == d.him:
		return
	_heard = d.him
	var names := {d.him.GRAB: "GRAB", d.him.BACK: "BACK", d.him.SWEEP: "SWEEP", d.him.STAMP: "STAMP"}
	d.him.warned.connect(func(w): began[names[w]] = now)
	d.him.lashed.connect(func(w): warns[names[w]] = minf(warns.get(names[w], 9.0), now - began.get(names[w], 0.0)))
	d.him.missed.connect(func(w):
		_open_of = names[w]
		_open = 0.0
		tale["missed"] = tale.get("missed", 0) + 1)
	d.him.caught.connect(func(): tale["caught"] = tale.get("caught", 0) + 1)
	d.him.threw.connect(func(): tale["threw"] = tale.get("threw", 0) + 1)
	d.him.refused.connect(func(_p, _a): tale["refused"] = tale.get("refused", 0) + 1)
	d.him.bitten.connect(func(_p, m): tale["bitten"] = tale.get("bitten", 0.0) + m)


## He stands before him, `far` metres off, somewhere in the road.
func before(far: float, turned := 0.0) -> void:
	d.him.place(Vector3(3.0, 0, 32.0), -PI * 0.5)
	d.him._rest = 1e9
	h.place(Vector3(3.0 - far, 0, 32.0), PI * 0.5 + turned)
	h.state = h.MOVE
	h.health = h.HEALTH
	h.safe_t = 0.0
	h.attack_clear()
	_stick(Vector2.ZERO)
	main.cam.snap_behind(PI * 0.5)
	_head = Vector3.ZERO
	_boots.clear()
	_open_of = ""
	_open = 0.0
	tale = {}


func _stick(s: Vector2) -> void:
	for a in [["right", s.x], ["left", -s.x], ["forward", s.y], ["back", -s.y]]:
		if a[1] > 0.05:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])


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


func dash(way: Vector2) -> void:
	_stick(way)
	h._since_dash = 9.0
	await step()
	h.run_down()
	await step()
	h.run_up()
	await wait(0.10)
	_stick(Vector2.ZERO)


func heavy() -> void:
	h.attack_down()
	await wait(0.40)
	h.attack_up()


func light() -> void:
	h.attack_down()
	await step()
	h.attack_up()


# ---------------------------------------------------------------- the checks
func _title() -> void:
	print("THE TITLE")
	main.opening.begin("title")
	for i in 30:
		await step()
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_START
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	for i in 3:
		await step()
	ok(not paused and main.opening.part != "title", "Start on a controller begins the story there")
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	main.opening.stop()
	paused = false


## Room for his pictures: whoever is not in it has none meanwhile, and the rooms behind his door are not there.
func _what_goes() -> void:
	print("WHAT GOES FOR HIM")
	var S = main.story
	var drawn := func(): return main._women.all(func(v): return [v.mat, v.burn_mat].all(func(m): return ["tex", "face_tex", "wear"].all(func(k): return m.get_shader_parameter(k) != null)))
	var none := func(): return main._women.all(func(v): return not v.model.visible and [v.mat, v.burn_mat].all(func(m): return ["tex", "face_tex", "wear"].all(func(k): return m.get_shader_parameter(k) == null)))
	var bad_ := []
	for n in [S.CLUB, S.FIGHTS.size(), 0, S.COLD, S.FIGHTS.size(), S.CELLAR, S.FIGHTS.size(), 3, S.FIGHTS.size(), S.CLUB]:
		main.begin("street", n)
		await till(func(): return not S.dark(), 5.0)
		await wait(0.2)
		if n == S.FIGHTS.size():
			if not none.call() or S.club.rooms != null or S.cold.rooms != null or S.vesper.rooms != null or not d._pair.all(func(v): return v.kin == "man" and v.mat.get_shader_parameter("tex") != null):
				bad_.append(["the doorman", none.call()])
		elif not drawn.call():
			bad_.append(n)
	ok(bad_.is_empty(), "at the doorman's the women's pictures and the rooms are gone, and wherever one goes from there all of it is there again %s" % [bad_])
	main.begin("street", S.FIGHTS.size())
	main._pause()
	main._menu_button("The woman in red").pressed.emit()
	await step()
	ok(drawn.call() and main.vampires[0].model.visible, "from him to the single fights too")


func _comes() -> void:
	print("AFTER THE LAST OF THE FOUR")
	main.begin("street", main.story.FIGHTS.size() - 1)
	ok(d.him == null, "till then he is not even made")
	for i in 5:
		await step()
	h.place(Vector3(8.0, 0, 31.0), PI * 0.5)
	h.health = 30.0
	for v in main.vampires:
		v.mind.awake = true
	await step()
	for v in main.vampires:
		v.second = 0.0
		v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
	h.safe_t = 99.0
	var yes: bool = await till(func(): return d.part == d.SCENE, 12.0)
	ok(yes and main.story.cutting(), "the street is won, and at the door the scene begins")
	ok(h.health == h.HEALTH and h.bandages == h.BANDAGES, "he has got his breath back, and his bandages")


func _scene() -> void:
	print("NOT ON THE LIST")
	_hear()
	var settings := root.get_node("Settings")
	var drawn: Array = d._pair.duplicate()
	var from: Array = drawn.map(func(v): return v.global_position.distance_to(main.street.DOOR))
	await wait(2.3)
	ok(drawn.size() == 2 and range(2).all(func(i): return drawn[i].global_position.distance_to(main.street.DOOR) > from[i] + 0.8), "two more of them hiss and draw back")
	await wait(1.6)
	ok(d.him.visible and d.him.global_position.x < 14.4 and d._leaf > 0.8 and d._pair.is_empty(), "the doors open, and he comes out")
	await till(func(): return d.hud.told != "", 4.0)
	ok(d.hud.told == d.LINE and settings.subtitles, "\"%s\"" % d.hud.told)
	ok(d._want[0] > 0.5 and d._want[1] < 0.1, "the club's music thumps through the wall")
	await till(func(): return d.part == d.FIGHT, 5.0)
	ok(d.part == d.FIGHT and main.cam.current and d.him.fights, "and then it is the two of them")
	ok(main.folk == [d.him] and d.meter.visible, "with three marks at the top")
	await wait(0.2)
	main.begin("street", main.story.FIGHTS.size())
	_hear()
	await wait(0.6)
	main.story.skip()
	await step()
	ok(d.part == d.FIGHT, "it can be skipped")


## In the scene, on a phone: a tap on Pause pauses and a second goes on with the scene; one on SKIP ends it, and that is all.
func _one_tap() -> void:
	var settings := root.get_node("Settings")
	var was: bool = settings.phone_mode
	settings.phone_mode = true
	main.begin("street", main.story.FIGHTS.size())
	_hear()
	await wait(0.7)
	ok(d.part == d.SCENE and main.touch.visible and main.touch.buttons().keys().all(func(n): return n in ["skip", "pause"]) and not main.touch.sticks, "once more the scene, on a phone: SKIP and Pause, and nothing else")
	await _finger("pause")
	var t: float = d._t
	for i in 20:
		await process_frame
	ok(paused and d.part == d.SCENE and d._t == t, "a tap on Pause pauses the scene")
	main._pause()
	await wait(0.2)
	ok(not paused and d.part == d.SCENE and d._t > t and main.touch.visible, "and it goes on where it was")
	var view: int = main.cam.view
	await _finger("skip")
	ok(d.part == d.FIGHT and not paused and main.cam.view == view, "one tap on SKIP: the scene is over, and the game goes on")
	paused = false
	settings.phone_mode = was


## A finger on that button, and off it again.
func _finger(n: String) -> void:
	var at: Vector2 = root.get_final_transform() * (main.touch.buttons()[n][0] as Vector2)
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = at
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		for i in 3:
			await process_frame


## The street is his, and he does not go in: he is told again, and shown where.
func _way_there() -> void:
	main.begin("street", main.story.FIGHTS.size() - 1)
	await step()
	h.place(Vector3(2.0, 0, 8.0), 0.0)
	h.safe_t = 99.0
	for v in main.vampires:
		v.mind.awake = true
	await step()
	for v in main.vampires:
		v.second = 0.0
		v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
	await till(func(): return d.part == d.WAIT, 6.0)
	var told := 0
	var was := false
	var at := []
	for i in 60 * 29:
		var busy: bool = main.toast_busy() and main.toast.text == "The door. Go into The Lantern"
		if busy and not was:
			told += 1
			at.append(snappedf(i / 60.0, 0.1))
		was = busy
		await step()
	ok(told == 4 and d.part == d.WAIT, "while he does not go he is told again and again where the door is (%s s)" % str(at))
	h.stick = Vector2.ZERO
	main.cam.snap_behind(0.0)
	h.place(Vector3(2.0, 0, 8.0), 0.0)
	main.cam.snap_behind(0.0)
	await wait(0.6)
	ok(not d.pointer.visible and main.cam.is_position_in_frustum(d.pointer.LANTERN), "its red lantern is in the picture: nothing points at it")
	var sides := []
	for yaw in [-1.6, 2.6]:
		h.place(Vector3(2.0, 0, 8.0), yaw)
		main.cam.snap_behind(yaw)
		await wait(0.6)
		var x: float = (main.cam.global_transform.affine_inverse() * d.pointer.LANTERN).x
		sides.append(d.pointer.visible and d.pointer.side == signf(x) and not main.cam.is_position_in_frustum(d.pointer.LANTERN))
	ok(sides == [true, true], "and when it is not, a small one at the edge points the way to turn")


func _caught() -> void:
	print("HIS HAND")
	await fight(true)
	before(2.1)
	d.him.strike(d.him.GRAB)
	var yes: bool = await till(func(): return h.held_by == d.him, 2.0)
	ok(yes and h.off_feet, "one who stands there is caught, and lifted off his feet")
	await till(func(): return d.him._t > 0.9, 2.0)
	ok(d.him.wrist().distance_to(h.model.global_transform * h.anim.bone_at("LeftHand").origin) < 0.30, "his left hand is on that wrist (%.2f m)" % d.him.wrist().distance_to(h.model.global_transform * h.anim.bone_at("LeftHand").origin))
	var z: Vector3 = h.global_position
	var health: float = h.health
	yes = await till(func(): return h.held_by == null and h.leap.air, 2.0)
	var top := 0.0
	while h.leap.air:
		await step()
		top = maxf(top, h.global_position.y)
	ok(yes and h._act == "ref_flung" and top > 0.6, "he throws him: through the air, %.1f m up" % top)
	ok(h.health < health and h.health > health - 40.0, "and it costs him when he lands: %.0f" % (health - h.health))
	await till(func(): return h.state == h.MOVE, 3.0)
	ok(h.state == h.MOVE and z.distance_to(h.global_position) > 2.8, "he rolls and is up again, %.1f m from there" % z.distance_to(h.global_position))
	ok(hand_off < 0.22, "his throat was in that hand all the while (%.2f m)" % hand_off)
	ok(feet_low > 0.12, "and his boots clear of the street (%.2f m)" % feet_low)
	before(2.1)
	d.him.strike(d.him.GRAB)
	await till(func(): return h.held_by == d.him, 2.0)
	for i in 8:
		await wait(0.08)
		await light()
	ok(h.held_by == null and tale.get("freed", 0) == 1 and d.him.state == d.him.LOOSE and h.health == h.HEALTH, "ATTACK again and again: he is loose, unhurt")
	ok(d.him.open_now(), "and the doorman stands open")
	before(2.1)
	h.pistol.rounds = h.pistol.ROUNDS
	d.him.strike(d.him.GRAB)
	await till(func(): return h.held_by == d.him, 2.0)
	await wait(0.2)
	h.gun_down()
	await step()
	h.gun_up()
	await wait(0.9)
	ok(h.held_by == null and h.pistol.rounds == h.pistol.ROUNDS - 1 and h.health == h.HEALTH, "or one shot, and he is loose")
	before(2.1)
	h.health = 10.0
	d.him.strike(d.him.GRAB)
	await till(func(): return h.dead(), 5.0)
	await wait(1.0)
	ok(h.dead() and h._act == "ref_flung_dead" and h.anim.bone_at("Head").origin.y < 0.45, "thrown with nothing left in him he stays where he falls")


func _blows() -> void:
	print("WHAT ONE DOES ABOUT IT")
	await fight(true)
	var v = d.him
	before(2.0)
	v.strike(v.GRAB)
	await wait(0.80)
	await dash(Vector2(1, 0))
	await wait(0.4)
	await wait(1.5)
	ok(h.held_by == null and tale.get("missed", 0) == 1 and h.health == h.HEALTH, "a dash aside, and his hand closes on nothing")
	before(1.9)
	v.strike(v.BACK)
	await wait(1.2)
	ok(h.health < h.HEALTH and h._act == "ref_thrown", "the back of his hand finds one who stands there: %.0f" % (h.HEALTH - h.health))
	before(1.9)
	v.strike(v.BACK)
	await wait(0.45)
	await dash(Vector2(0.5, 1))
	await wait(1.5)
	ok(h.health == h.HEALTH, "in under it, and it goes over him")
	before(1.0)
	v.strike(v.STAMP)
	await wait(1.1)
	ok(h.health < h.HEALTH, "his boot, for one who stays at his feet: %.0f" % (h.HEALTH - h.health))
	before(1.0)
	v.strike(v.STAMP)
	await wait(0.62)
	await dash(Vector2(0, -1))
	await wait(1.4)
	ok(h.health == h.HEALTH, "away from it, and nothing happens")
	before(1.0)
	v.strike(v.STAMP)
	await wait(0.60)
	h.jump_down()
	await wait(0.6)
	ok(h.health == h.HEALTH, "or up, and nothing happens")
	v.post = true
	before(2.1)
	v.strike(v.SWEEP)
	await wait(1.4)
	ok(h.health < h.HEALTH, "the post sweeps him off his feet: %.0f" % (h.HEALTH - h.health))
	before(2.1)
	v.strike(v.SWEEP)
	await wait(0.66)
	h.jump_down()
	await wait(1.9)
	ok(h.health == h.HEALTH, "and he jumps over it")
	await _taught()
	var said := []
	for n in WARNS:
		said.append("%s %.2f" % [n, warns.get(n, 0.0)])
		ok(warns.get(n, 0.0) >= WARNS[n] and warns[n] < WARNS[n] + 0.3, "%s warns for %.2f s" % [n, warns.get(n, 0.0)])
		ok(opens.get(n, 0.0) >= STANDS_OPEN[n], "and past it he stands open for %.2f s" % opens.get(n, 0.0))


## Each blow is told whenever it comes, till he has once got out of its way; and then no more.
func _taught() -> void:
	await fight(true)
	var v = d.him
	for q in [[v.GRAB, "grab", 2.1, 0.80, Vector2(1, 0)], [v.BACK, "back", 1.9, 0.45, Vector2(0.5, 1)], [v.STAMP, "stamp", 1.0, 0.62, Vector2(0, -1)], [v.SWEEP, "sweep", 2.1, 0.66, null]]:
		v.post = q[0] == v.SWEEP
		var seen := []
		for i in 4:
			before(q[2])
			await wait(0.2)
			v.strike(q[0])
			await wait(0.15)
			seen.append(d._on == q[1] and main.toast_busy())
			await wait(q[3] - 0.15)
			if i == 2 and q[4] != null:
				await dash(q[4])
			elif i == 2:
				h.jump_down()
			await till(func(): return h.state == h.MOVE and h.held_by == null and not v.striking() and not h.leap.air, 7.0)
			await wait(1.6)
		ok(seen == [true, true, true, false], "\"%s\": told every time he does it, till one has got out of its way (%s)" % [d.HINTS[q[1]][0], seen])


func _rules() -> void:
	print("WHAT IT DOES TO HIM")
	await fight(true)
	var v = d.him
	before(1.7)
	for i in 5:
		await light()
		await wait(0.45)
	ok(tale.get("refused", 0) >= 4 and v.meter == 0.0 and v.state == v.GUARD, "light cuts: nothing (%d times), and he does not so much as move his feet" % tale.get("refused", 0))
	ok(d.told.has("light"), "which he is told")
	before(1.8)
	await heavy()
	await wait(0.8)
	ok(v.meter == 0.0 and tale.get("refused", 0) >= 1, "a heavy cut at one on his guard: nothing either")
	before(1.8)
	await heavy()
	await wait(0.8)
	ok(d.told.has("early"), "and after the second he is told that, too")
	var got := {}
	for how in ["light", "kick", "heavy", "shot"]:
		v.meter = 0.0
		before(1.8)
		v._begin(v.GRAB, 1.22, 0.0)
		v._hit = true
		match how:
			"light": await light()
			"kick": h.kick_down()
			"heavy": await heavy()
			"shot":
				h.gun_down()
				await step()
				h.gun_up()
		await wait(1.0)
		got[how] = v.meter
	ok(got.light == 0.0, "nor does a light one while he stands open")
	ok(got.heavy > got.kick and got.kick > 0.1 and got.heavy > 0.3, "but a kick does then (%.2f), and a heavy cut more (%.2f)" % [got.kick, got.heavy])
	ok(got.shot < 0.05, "a shot hardly anything (%.3f)" % got.shot)
	v.meter = 0.95
	before(1.8)
	v._begin(v.GRAB, 1.22, 0.0)
	await heavy()
	await till(func(): return v.state == v.KNEE, 1.5)
	var t := 0.0
	var down := false
	while v.state == v.KNEE and t < 9.0:
		down = down or v.down()
		await step()
		t += TICK if v.down() else 0.0
	ok(down and v.knees == 1 and t > 2.2 and t < 3.4, "full, and he is down on one knee: %.1f s" % t)
	ok(v.standing() and v.state == v.GUARD, "and up again")
	v.meter = 0.0
	before(1.8)
	h.rage.anger = 1.0
	h.rage_down()
	await wait(0.5)
	await till(func(): return h.state == h.MOVE and h.rage.on(), 4.0)
	h.global_position = Vector3(v.global_position.x - 1.8, 0, v.global_position.z)
	await heavy()
	await wait(0.6)
	ok(v.knees == 2 and v.state == v.KNEE, "in his rage one heavy cut does it, guard or not (rage %s, down %d times)" % [h.rage.on(), v.knees])
	await till(func(): return v.state == v.GUARD, 6.0)
	tale = {}
	h.global_position = v.global_position + Vector3(sin(v.yaw), 0, cos(v.yaw)) * 2.1
	v._rest = 1e9
	v.strike(v.GRAB)
	await till(func(): return h.held_by == v, 2.0)
	await till(func(): return h.held_by == null, 2.0)
	ok(tale.get("freed", 0) == 1 and tale.get("threw", 0) == 0 and h.rage.on(), "and in it nobody throws him")
	h.rage.reset()


## Each of them plays; back comes what became of it.
func play(how: String, most_: float, tries := 1) -> Dictionary:
	await fight()
	if how == "rage":
		h.rage.anger = 1.0
	var bot = Bot.new(main, how)
	var t := 0.0
	var died := 0
	while t < most_ and d.part == d.FIGHT:
		await step(bot)
		t += TICK
		if h.dead() and main._lost > main.DEAD_FOR:
			died += 1
			if died >= tries:
				break
			main._lost = -1.0
			main.story.again()
			_head = Vector3.ZERO
			_boots.clear()
	_stick(Vector2.ZERO)
	for k in bot._up: # (his fingers are off the buttons)
		h.call(k)
	var r := {"won": d.part == d.FINISH, "t": t, "died": died, "left": h.health, "knees": d.him.knees if d.him != null else 3}
	main._lost = -1.0
	return r


func _players() -> void:
	print("PLAYERS")
	for q in [["good", 4], ["ordinary", 10]]:
		var won := 0
		var first := 0
		var time := 0.0
		var said := []
		for i in q[1]:
			seed(100 + i)
			var r := await play(q[0], 260.0, 2)
			won += 1 if r.won else 0
			first += 1 if r.won and r.died == 0 else 0
			time += r.t
			said.append("%s%.0f" % ["" if r.won else "lost ", r.t])
		time /= q[1]
		if q[0] == "good":
			ok(first == q[1] and time > 40.0 and time < 90.0, "a good one wins every time, in %.0f s (%s)" % [time, ", ".join(said)])
		else:
			ok(first >= q[1] * 0.5 and won >= q[1] * 0.8, "an ordinary one %d of %d times at the first try, %d at the second at the latest, in %.0f s (%s)" % [first, q[1], won, time, ", ".join(said)])
	var r := await play("light", 200.0)
	ok(not r.won and r.died == 1 and r.knees == 0, "only light cuts: he loses, after %.0f s, and never had him down" % r.t)
	r = await play("gun", 60.0)
	ok(not r.won and r.knees <= 1, "only the gun: %d times down in a minute" % r.knees)
	r = await play("run", 40.0)
	ok(not r.won and d.him.global_position.distance_to(h.global_position) < 12.0, "only running away: nothing is won, and nobody stuck (health %.0f)" % r.left)
	r = await play("stand", 120.0)
	ok(r.died == 1, "standing still: struck down after %.0f s, not at once" % r.t)
	r = await play("rage", 200.0, 2)
	ok(r.won and r.t < 90.0, "full of rage: won in %.0f s" % r.t)


func _retry() -> void:
	print("STRUCK DOWN")
	await fight()
	d.him.knees = 1
	d.him.meter = 0.6
	h.health = 1.0
	h.safe_t = 0.0
	h.struck_by(50.0, d.him.global_position, "fist")
	await till(func(): return main._lost > main.DEAD_FOR + 0.1, 6.0)
	var e := InputEventKey.new()
	e.keycode = KEY_K
	e.physical_keycode = KEY_K
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await step()
	await step()
	ok(not h.dead() and h.health == h.HEALTH and d.part == d.FIGHT and main.story.fight == main.story.FIGHTS.size(), "any button, and it begins again at the door")
	ok(d.him.knees == 0 and d.him.meter < 0.01 and not d.him.post and h.bandages == h.BANDAGES, "from the first mark, with all his bandages")
	ok(h.global_position.distance_to(main.street.DOOR) < 9.0, "%.1f m before it" % h.global_position.distance_to(main.street.DOOR))
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _whole() -> void:
	print("THREE TIMES DOWN, AND THE END OF HIM")
	await fight()
	var bot = Bot.new(main, "good")
	var v = d.him
	var post_at := 0.0
	var knees := []
	v.knelt.connect(func(n): knees.append([n, v.post]))
	while d.part == d.FIGHT and v.knees < 3 and now < 1e6:
		await step(bot)
		if v.post and post_at == 0.0:
			post_at = v.progress()
			ok(not main.street.rope.visible and post_at >= 1.5, "when half of him is gone he pulls up a brass post (%.1f of 3)" % post_at)
			await wait(0.35)
			var hand: Vector3 = v.model.global_transform * v.anim.bone_at("RightHand").origin
			ok(main.street.post.global_transform.affine_inverse().translated(Vector3.ZERO) != Transform3D() and hand.distance_to(main.street.post.global_transform * Vector3(0, 0.84, 0)) < 0.30, "and has it in his hand")
	ok(knees.size() == 3 and v.ends, "three times down")
	await till(func(): return v.kneeling(), 9.0)
	ok(v.kneeling() and Vector2(v.global_position.x - v.LAST.x, v.global_position.z - v.LAST.z).length() < 0.6, "the third time before his own door")
	await wait(6.0)
	ok(v.kneeling() and d.told.has("end"), "and there he stays, and one is told what to do")
	h.place(Vector3(9.8, 0, 33.4), PI)
	await light()
	await till(func(): return d.part == d.FINISH, 4.0)
	ok(d.part == d.FINISH and h.swing == "ref_door_stab", "ATTACK: the end he gives him")
	var near := INF
	for i in 60:
		var tip: Array = h.blade_now()
		var in_ := Geometry3D.get_closest_points_between_segments(tip[0], tip[1], v.chest_at(), v.throat())
		near = minf(near, in_[0].distance_to(in_[1]))
		await step()
	ok(near < 0.25, "the blade goes in (%.2f m from the middle of him)" % near)
	var whole := [0, 0]
	while not d._said.has("wide") and d.part == d.FINISH:
		if d._said.get("eye") == "b":
			whole[1] += 1
			whole[0] += 1 if _in_picture(h.model.global_transform * h.anim.bone_at("Head").origin + Vector3.UP * 0.22) else 0
		await step()
	ok(whole[1] > 60 and whole[0] == whole[1], "while he reels back Dominic is whole in the picture (%d of %d)" % whole)
	ok(d._leaf_to == 1.0 and v.global_position.x > 12.0, "he falls back through his doors, and they burst open")
	await wait(0.5)
	ok(d._leaf > 0.8 and d._want[1] == 1.0 and d._want[0] == 0.0, "the music is full")
	await till(func(): return v.lies(), 4.0)
	await wait(0.3)
	var glow: float = v.burn_mat.get_shader_parameter("burn")
	ok(v.mesh.material_override == v.burn_mat and glow > 0.12 and glow < 0.4, "a third of a second after he has landed he glows (%.2f)" % glow)
	await wait(0.35)
	var eye: Camera3D = d._eye
	var skull: Vector3 = v.model.global_transform * v.anim.bone_at("Head").origin
	var claw: Vector3 = v.model.global_transform * v.anim.bone_at("RightHand").origin
	var hips: Vector3 = v.model.global_transform * v.anim.bone_at("Hips").origin
	ok(skull.y < 0.75 and claw.distance_to(eye.global_position) < skull.distance_to(eye.global_position) and skull.distance_to(eye.global_position) < hips.distance_to(eye.global_position) - 0.5, "he lies on his back, claw and head towards one, his boots in the street")
	ok(_in_picture(skull) and _in_picture(claw) and _in_picture(h.global_position + Vector3.UP * 1.8), "all of it in the picture, and Dominic beyond")
	await till(func(): return d.part == d.DOORWAY, 9.0)
	ok(d.part == d.DOORWAY and not v.visible and main.cam.current and main.folk.is_empty(), "he burns to ash on the threshold")
	var in_time := 0.0
	d.entered.connect(func(): tale["entered"] = true)
	var astray := 0
	while d.part == d.DOORWAY and in_time < 15.0:
		await step(bot)
		astray += 1 if d.pointer.visible and not main.cam.is_position_behind(d.OPEN_DOORS) and main.cam.is_position_in_frustum(d.OPEN_DOORS) and d.pointer._k > 0.5 else 0
		in_time += TICK
	_stick(Vector2.ZERO)
	ok(tale.get("entered", false) and main.story.ended and main.story._card.visible, "and Dominic walks in after him: %.1f s" % in_time)
	var words: Array = main.story._card.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok("TO BE CONTINUED:" in words and "THE LANTERN" in words, "\"%s\"" % " ".join(words.filter(func(w): return w != "")))
	await wait(1.4)
	ok(astray == 0 and not d.pointer.visible, "nothing pointed at the open doors while they were before him, nor stands on the card")
	var again: Button = main.story._card.find_children("*", "Button", true, false).filter(func(b): return b.text == "The doorman again")[0]
	again.pressed.emit()
	await step()
	ok(d.part == d.SCENE and not main.story.ended and not main.story._card.visible, "or once more from the door")
	var got := []
	d.next = func(): got.append(1)
	d.part = d.DOORWAY
	h.place(Vector3(15.2, 0, 32.0), PI * 0.5)
	await step()
	ok(got.size() == 1 and not main.story.ended, "whoever builds the club puts it there instead of the card (`next`)")
	d.next = Callable()


## From where the last fight of the street begins to Dominic walking in through the burst doors, by his buttons alone:
## nobody is put anywhere, nothing is skipped, and who falls presses a button and tries again.
func _unbroken() -> void:
	print("IN ONE BREATH, FROM THE LAST FIGHT OF THE STREET")
	var last: int = main.story.FIGHTS.size() - 1
	main.begin("street", last)
	h.safe_t = 0.0
	var bot = StreetBot.new(main)
	bot.heals = true
	var parts := []
	var fell := 0
	var t := 0.0
	tale.erase("entered")
	while t < 60 * 15 and not main.story.ended:
		_hear()
		if parts.is_empty() or parts[-1][0] != d.part:
			parts.append([d.part, snappedf(t, 0.1)])
		if main._lost > main.DEAD_FOR + 0.1:
			fell += 1
			for down in [true, false]:
				var e := InputEventKey.new()
				e.keycode = KEY_K
				e.physical_keycode = KEY_K
				e.pressed = down
				Input.parse_input_event(e)
				Input.flush_buffered_events()
				await step()
			bot = StreetBot.new(main)
			bot.heals = true
		await step(bot)
		t += TICK
	_stick(Vector2.ZERO)
	var order := parts.map(func(q): return q[0])
	ok(main.story.ended and main.story._card.visible and tale.get("entered", false), "he wins it, goes to the door, sees the doorman come out, brings him down three times, ends him and walks in: %.0f s" % t)
	ok(order == [d.OFF, d.WAIT, d.SCENE, d.FIGHT, d.FINISH, d.DOORWAY, d.DONE] or order == [d.OFF, d.WAIT, d.SCENE, d.FIGHT, d.FINISH, d.DOORWAY], "each part once and in its order (%s; struck down %d times)" % [str(parts), fell])


func _in_picture(p: Vector3) -> bool:
	var eye: Camera3D = d._eye
	if not eye.current or eye.is_position_behind(p):
		return false
	var at: Vector2 = eye.unproject_position(p) / main.hud.get_viewport().get_visible_rect().size
	return at.x > 0.06 and at.x < 0.94 and at.y > 0.10 and at.y < 0.90 # (inside the panel's frame)


func _rest() -> void:
	print("BEFORE AND AFTER")
	main.begin("street")
	await step()
	ok(d.him == null and d.part == d.OFF and main.street.rope.visible and h.collision_mask & 32 == 0, "from the start of the street he is gone, and all of his")
	ok(main.street.leaves[0].rotation.y == 0.0 and not main.street.shut.disabled, "and the doors are shut")
	var words: Array = main._menu.find_children("*", "Button", true, false).map(func(b): return b.text)
	ok("The doorman" in words and "From the lair" in words, "Pause has a way to him")
	var lines := 0
	for k in d.HINTS:
		lines += 1 if not "{" in Controls_().fill(d.HINTS[k][1]) else 0
	ok(lines == d.HINTS.size(), "what he is told names the player's own keys")


func Controls_() -> Node:
	return root.get_node("Controls")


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
		for s in mesh.get_surface_count():
			draws += 1
			if mesh is ArrayMesh:
				var k: int = mesh.surface_get_array_index_len(s)
				tris += (k if k > 0 else mesh.surface_get_array_len(s)) / 3 * n
			else:
				tris += 2 * n
	if draws > most[0]:
		most[0] = draws
		most[2] = "part %d" % d.part
	most[1] = maxi(most[1], tris)
