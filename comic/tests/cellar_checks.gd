extends SceneTree
## What must hold in the cellar under The Lantern, played in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/cellar_checks.gd
const Bot = preload("res://tests/cellar_bot.gd")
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
var out := 0 # pictures somebody was in a wall, in a pillar, or he off the ground of the fight
var out_at := ""
var sunk := 0.0
var most := [0, 0, "", ""]
var pictures := 0
var unheard := [] # blows by her when she was not in the picture and not heard before
var early := [] # and in the first second of the dark
var jumps := [] # when she was somewhere else from one picture to the next, and could be seen
var several := 0 # pictures with more than one of them
var rushes := [] # as `came`: every rush of all of it
var hidden := 0 # how often he was behind a pillar that did not open to the camera
var _heard := -9.0
var _struck := false
var _dark_for := 0.0
var _last := Vector3.INF
var _try := 0
var _counted := 0
var _clock := 0.0


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	good += 1 if yes else 0
	bad += 0 if yes else 1
	print("  ok    " if yes else "  FAIL  ", what)


func _run() -> void:
	seed(7)
	root.size = Vector2i(1560, 720)
	main = load("res://scenes/street.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	main.opening.stop()
	root.get_node("Settings").phone_mode = true
	main._layout()
	h = main.hero
	c = main.story.vesper
	main.pack.warned.connect(func(_v): _heard = _clock)
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a.trim_prefix("only=") if a.begins_with("only=") else only
	for part in [_way_down, _she_plays, _the_rush, _too_soon, _the_pool, _no_answer, _rages, _no_more_time, _the_scenes, _the_whirl, _struck_down, _by_the_walls, _what_goes, _nothing_hangs, _by_hand, _to_and_fro, _players, _in_one_breath]:
		if only == "" or part.get_method() in only.split(","):
			await part.call()
	print("ALL THE TIME")
	ok(out == 0, "nobody was ever in a wall or a pillar, nor he off the ground of the fight (%d of %d pictures%s)" % [out, pictures, out_at])
	ok(sunk < 0.02, "nobody sank into the floor (%.3f m)" % sunk)
	var blind := rushes.filter(func(r): return r[0] < 0.49 and r[1] < 0.6)
	ok(rushes.size() > 20 and blind.is_empty(), "before every rush her eyes were in the picture for 0.5 s, or a hiss came 0.6 s before (%d of %d not: %s)" % [blind.size(), rushes.size(), blind])
	var seen: int = rushes.filter(func(r): return r[0] >= 0.49).size()
	ok(seen > rushes.size() * 0.9, "and nearly always they were in the picture (%d of %d)" % [seen, rushes.size()])
	ok(early.is_empty(), "no blow in the first second of the dark %s" % [early])
	ok(unheard.is_empty(), "and none from outside the picture without a hiss %s" % [unheard])
	ok(jumps.is_empty(), "she was never somewhere else from one picture to the next while she could be seen %s" % [jumps])
	ok(several == 0, "she was always alone (%d pictures)" % several)
	ok(hidden == 0, "a pillar between the camera and him always opens (%d pictures)" % hidden)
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
		_last = Vector3.INF
		return
	pictures += 1
	var her = c.her
	for v in [h] + ([her] if her.model.visible and not her.apart else []):
		var p: Vector3 = c.Cellar.within(v.global_position)
		sunk = maxf(sunk, -p.y)
		# (the walls stand at x 7 and z 13, and either of the two is 0.24 m thick from the middle: nearer than that is in the wall)
		var wrong: bool = absf(p.x) > 6.765 or p.z > 12.765 or p.z < 0.15 and absf(p.x) > 1.0 or p.z < -2.6
		for q: Vector3 in c.Cellar.Plan.PILLARS:
			wrong = wrong or absf(p.x - q.x) < 0.62 and absf(p.z - q.z) < 0.62
		if v == h and c.rooms.ringed:
			wrong = wrong or not c.Cellar.Plan.AREA.grow(0.03).has_point(Vector2(p.x, p.z))
		if wrong:
			out += 1
			out_at = "; last %s at %s in %s %s" % [v.name, p, c.NAMES[c.part], c.way]
	several += 1 if main.vampires.any(func(v): return v != her and v.model.visible) else 0
	_dark_for = _dark_for + TICK if c.part == c.HUNTS else 0.0
	var strikes: bool = her.state == her.ATTACK or c.part == c.HUNTS and c.way == "past"
	if strikes and not _struck:
		if _dark_for > 0.0 and _dark_for < 1.0:
			early.append(snappedf(_dark_for, 0.01))
		if her.state == her.ATTACK and not main.pack.seen(her) and (_clock - _heard < 0.5 or _clock - _heard > 4.0):
			unheard.append([c.NAMES[c.part], snappedf(_clock - _heard, 0.01)])
	_struck = strikes
	var there: Vector3 = her.global_position if her.model.visible and not her.apart and c._rim > 0.05 else Vector3.INF
	if c.tries != _try: # (a new try is a cut: both stand where it begins)
		_try = c.tries
		_last = Vector3.INF
	if there != Vector3.INF and _last != Vector3.INF and there.distance_to(_last) > 0.6:
		jumps.append([c.NAMES[c.part], c.way, snappedf(there.distance_to(_last), 0.01)])
	_last = there
	if c.came.size() < _counted:
		_counted = 0
	while _counted < c.came.size():
		rushes.append(c.came[_counted])
		_counted += 1
	if pictures % 20 == 0:
		_cost()
	# (a pillar before him: PILLAR k opens as rooms.away[k] goes to 1)
	var eye: Vector3 = c.Cellar.within(root.get_camera_3d().global_position)
	var me: Vector3 = c.Cellar.within(h.global_position)
	for i in 4:
		var q: Vector3 = c.Cellar.Plan.PILLARS[i]
		var r := Rect2(q.x - 0.40, q.z - 0.40, 0.8, 0.8)
		var through := false
		for k in 20:
			var on := eye.lerp(me, k / 19.0)
			through = through or r.has_point(Vector2(on.x, on.z))
		_behind[i] = _behind.get(i, 0.0) + TICK if through else 0.0
		if _behind[i] > 0.35 and c.rooms.away[i] < 0.5 and root.get_camera_3d() == main.cam:
			hidden += 1


var _behind := {}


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
	return c.Cellar.out(Vector3(x, 0, z))


func here() -> Vector3:
	return c.Cellar.within(h.global_position)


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


## He stands in the lift, as from Pause.
func again() -> void:
	go(Vector3.ZERO)
	h.unarm() if h.has_method("unarm") else null
	main.begin("street", main.story.CELLAR)
	await till(func(): return c.part == c.WALK, 6.0)


## Such a part begins, as after a fall; he stands at x, z.
func part_(n: int, x := 0.0, z := 3.2, yaw := 0.0) -> void:
	await again()
	c.rooms.open_lift(1.0)
	c.had = c.HAS * {c.PLAYS: 1.0, c.HUNTS: 0.65, c.NO_TIME: 0.25}[n]
	c._stands(c.HER_PLACE, PI)
	c._begins_part(n, true)
	h.place(at(x, z), yaw)
	main.cam.snap_behind(yaw)
	c.hud.black = 0.0
	await step()


## Till she comes, and `left` seconds before she is there.
func rush(left: float) -> bool:
	return await till(func():
		h.health = maxf(h.health, 60.0)
		return c.way == "rush" and c._swift - c._w <= left, 14.0)


# ---------------------------------------------------------------- the checks
func _way_down() -> void:
	print("OUT OF THE LIFT")
	main.begin("street", main.story.CELLAR)
	ok(c.dark(), "it begins in the black")
	await till(func(): return c.part == c.LIFT, 6.0)
	ok(c.rooms.visible and not main.street.visible and h.peace, "then he stands in the lift")
	var opened := await till(func(): return c.part == c.WALK, 3.0)
	ok(opened, "its gate opens by itself")
	ok(c.rooms.candles[4] > 0.9 and c.rooms.candles.slice(0, 4).max() < 0.1, "one light is burning, far off %s" % [c.rooms.candles])
	var said := 0
	var was := ""
	for i in 60 * 30:
		await step()
		said += 1 if words() != was and words() == "Find Tess." else 0
		was = words()
	ok(said >= 2 and c.part == c.WALK, "whoever hides in the lift is told again and again what he wants here (%d times in 30 s)" % said)
	h.bandages = 0
	var bot = Bot.new(main)
	bot.heals = true
	var lit := []
	var met := await till(func():
		for i in 4:
			if c.rooms.candles[i] > 0.5 and not i in lit:
				lit.append(i)
		return c.part == c.MEET, 20.0, bot)
	ok(h.bandages == h.BANDAGES, "a box beside the lift fills up his bandages")
	ok(met and lit.size() == 4 and lit.slice(0, 2).max() < 2, "the candles catch one after another as he goes by %s" % [lit])
	ok(c.her.model.visible and c.rooms.ringed, "and there she is")
	go(Vector3.ZERO)
	var on := await till(func(): return c.part == c.PLAYS, 10.0)
	ok(on and not h.peace and c.low_lines(), "and it begins")


func _she_plays() -> void:
	print("SHE PLAYS WITH HIM")
	await part_(c.PLAYS, 0.0, 6.4)
	h.health = 100.0
	var ways := {}
	var from := []
	for i in 60 * 25:
		var w: String = c.way
		await step()
		h.health = maxf(h.health, 50.0)
		if h.held_by != null and i % 8 == 0:
			h.kick_down()
		ways[c.way] = true
		if w == "off" and c.way == "come":
			from.append(snappedf(c.Cellar.within(c.her.global_position).x, 0.1))
	ok(c.part == c.PLAYS and ways.has("strike") and ways.has("linger") and ways.has("off"), "she comes, strikes, stands a moment, and is off between the pillars %s" % [ways.keys()])
	ok(from.size() >= 3 and from.all(func(x): return absf(x) > 2.5), "and comes back from the side %s" % [from])
	await part_(c.PLAYS, 0.0, 6.4)
	await till(func(): return c.way == "linger", 12.0)
	main.hero.target = c.her
	h.attack_down()
	h.attack_up()
	await wait(0.34)
	h.attack_down()
	h.attack_up()
	var gone := await till(func(): return c.way == "off", 1.2)
	ok(gone, "after his second quick blow in a row she slips away")
	await part_(c.PLAYS, 0.0, 6.4)
	c.her.health = c.her.holds_at
	await step()
	ok(c.part == c.PUTS_OUT, "at %d of 100 it is over" % roundi(c.ENDS[c.PLAYS] * 100))
	var hers: float = c.her.health
	var free := false
	go(Vector3.RIGHT)
	var x := here().x
	await till(func(): return c.part == c.HUNTS, 5.0)
	free = here().x - x > 1.0
	go(Vector3.ZERO)
	ok(free, "he can walk while the lights go out")
	ok(c.rooms.candles.slice(0, 4).max() < 0.2 and c.rooms.candles[4] > 0.9, "one group after another; one stays %s" % [c.rooms.candles])
	ok(c.told.has("Look at me.") and c.her.health == hers, "\"Look at me.\"")


func _the_rush() -> void:
	print("THE RUSH")
	await part_(c.HUNTS)
	ok(c.way == "gone" and c.her.apart and c._rim == 0.0, "nothing of her is to be seen")
	await till(func(): return c.way == "eyes", 5.0)
	var t := 0.0
	while c.way == "eyes":
		await step()
		t += TICK
	ok(absf(t - c.EYES[0]) < 0.15 and c.way == "rush", "her eyes are open for %.2f s the first time" % t)
	var hp: float = h.health
	t = 0.0
	while c.way == "rush":
		await step()
		t += TICK
	ok(t > 0.5 and t < 1.1 and c.way == "past" and absf(hp - h.health - c.COSTS) < 0.1, "then she comes, %.2f s, and it costs him %.0f" % [t, hp - h.health])
	var places := []
	for i in 14:
		await till(func():
			h.health = 100.0
			c.missed = 0
			return c.way == "eyes", 6.0)
		places.append(c._at)
		await till(func(): return c.way != "eyes", 4.0)
	var twice := range(1, places.size()).filter(func(i): return places[i] == places[i - 1])
	ok(twice.is_empty() and places.reduce(func(a, p): return a if p in a else a + [p], []).size() >= 2, "never twice from the same place %s" % [places])
	for what in ["cut", "kick", "gun", "gun as she comes", "run", "run left"]:
		await part_(c.HUNTS)
		if what == "gun":
			await till(func(): return c.way == "eyes" and c._w > 0.45, 8.0)
		else:
			await rush({"cut": 0.30, "kick": 0.34, "gun as she comes": 0.42, "run": 0.24, "run left": 0.24}[what])
		h.health = 100.0
		var had: float = c.her.health
		match what:
			"cut":
				h.attack_down()
				h.attack_up()
			"kick": h.kick_down()
			"gun", "gun as she comes":
				h.gun_down()
				await step()
				h.gun_up()
			_:
				Input.action_press("left" if "left" in what else "right")
				await step()
				h.run_down()
				await step()
				h.run_up()
				Input.action_release("left" if "left" in what else "right")
		var open := await till(func(): return c.way == "open", 1.2)
		var kind: String = {"cut": "cut", "kick": "cut", "gun": "gun", "gun as she comes": "gun", "run": "run", "run left": "run"}[what]
		ok(open and c.answers[kind] == 1 and h.health == 100.0, "%s stops it, and costs him nothing" % what)
		ok(kind == "run" or c.her.health < had, "%s: it costs her %.0f" % [what, had - c.her.health])
		t = 0.0
		while c.way == "open" and t < 4.0:
			await step()
			t += TICK
		ok(t > c.OPEN[kind] - 0.1 and t < 4.0, "%s: she is open for %.1f s" % [what, t])
	await part_(c.HUNTS)
	await till(func(): return c.way == "eyes" and c._w > 0.5, 8.0)
	h.attack_down()
	h.attack_up()
	await till(func(): return c.way == "past" or c.way == "open", 4.0)
	ok(c.way == "past", "a blow while only her eyes are there comes too soon")


## A blow into the air, and what he is told.
func _too_soon() -> void:
	print("TOO SOON")
	for what in ["cut", "kick"]:
		await part_(c.HUNTS)
		var places := []
		var back := []
		for i in 2:
			await till(func():
				if c.way == "eyes" and not c._at in places.slice(-1):
					places.append(c._at)
				return c.way == "eyes" and c._w > 0.45, 8.0)
			var hp: float = h.health
			var p: Vector3 = h.global_position
			if what == "cut":
				h.attack_down()
				h.attack_up()
			else:
				h.kick_down()
			await till(func(): return c.way != "eyes", 0.3)
			var shut: bool = c.way == "gone" and c.her.apart and c.rooms.eyes.w == 0.0 and h.health == hp
			var t := 0.0
			while c.way == "gone" and t < 3.0:
				await step()
				t += TICK
			back.append([shut, snappedf(t, 0.01)])
		places.append(c._at)
		ok(back.all(func(b): return b[0] and b[1] > 0.5 and b[1] < 0.75), "a %s at nothing but her eyes: they shut at once, and it costs him nothing; they are back after 0.6 s %s" % [what, back])
		ok(places.size() >= 3 and range(1, places.size()).all(func(i): return places[i] != places[i - 1]), "each time in another place %s" % [places])
		await till(func(): return c.way == "eyes" and c._w > 0.45, 4.0)
		h.attack_down()
		h.attack_up()
		var comes := await till(func(): return c.way == "rush", 2.0)
		ok(comes and c.rushes == 1, "the third time she comes all the same, and it is still one rush")
	await part_(c.HUNTS)
	await till(func(): return c.way == "eyes" and c._w > 0.5, 8.0)
	h.gun_down()
	await step()
	h.gun_up()
	await till(func(): return c.way == "open", 1.5)
	ok(c.answers.gun == 1, "the gun is right at open eyes")
	for who in ["stands there", "walks at her eyes"]:
		await part_(c.HUNTS)
		var said_at := -1
		var told := await till(func():
			h.health = 100.0
			go((c.her.global_position - h.global_position) * Vector3(1, 0, 1) if who != "stands there" and c.way in ["eyes", "rush"] else Vector3.ZERO)
			if words() == c.AFTER_FALL:
				said_at = c.missed
			return words() == c.AFTER_FALL, 20.0)
		go(Vector3.ZERO)
		ok(told and c.missed == 2, "whoever %s is told after the second hit on end: \"%s\"" % [who, words()])
	var secs := []
	for i in 6:
		await part_(c.HUNTS, [0.0, 1.5, -2.0, 0.0, 4.6, -1.0][i], [6.4, 3.0, 7.0, 9.5, 2.0, 5.0][i])
		h.attack_down()
		var t := 0.0
		while c.part == c.HUNTS and t < 90.0:
			h.health = maxf(h.health, 50.0)
			if int(t * 60.0) % 18 == 0:
				h.attack_up()
				h.attack_down()
			await step()
			t += TICK
		h.attack_up()
		secs.append(snappedf(t, 0.1))
	var mean: float = secs.reduce(func(a, b): return a + b, 0.0) / secs.size()
	ok(mean > 20.0, "whoever hammers ATTACK needs %.0f s for it %s (it was 16)" % [mean, secs])
	var none := []
	var A: Rect2 = c.Cellar.Plan.AREA
	await part_(c.HUNTS)
	for i in 30:
		for k in 25:
			var p := Vector3(lerpf(A.position.x, A.end.x, i / 29.0), 0, lerpf(A.position.y, A.end.y, k / 24.0))
			if c.Cellar.Plan.PILLARS.any(func(q): return absf(p.x - q.x) < 0.87 and absf(p.z - q.z) < 0.87):
				continue
			h.global_position = c.Cellar.out(p)
			if c._free_places().is_empty():
				none.append(p)
	h.place(at(0.0, 3.2), 0.0)
	ok(none.is_empty(), "wherever he stands there is a place from which she can come at him %s" % [none])


## What he sees when he wins, and as she comes.
func _the_pool() -> void:
	print("THE LIGHT OF A WIN, AND HER COAT")
	for what in ["cut", "gun", "run"]:
		await part_(c.HUNTS, 0.0, 6.0)
		await rush({"cut": 0.30, "gun": 0.42, "run": 0.24}[what])
		await _answer(what)
		await till(func(): return c.way == "open", 1.2)
		await wait(0.25)
		var her_: Vector3 = c.her.global_position
		var lit := [c.rooms.win, c.rooms.win_at.distance_to(her_), c.rooms.night_of(1), [at(0.0, 3.5), at(4.4, 6.5), at(-4.4, 6.5)].map(func(p): return c.rooms.light_at(p)).min()]
		ok(lit[0] > 0.95 and lit[1] < 0.12 and lit[2] < 0.1 and lit[3] < 0.35, "%s, in the middle of the room: a pool of light under her, she in full colour, the rest black %s" % [what, lit])
		var with_him := await till(func(): return h.global_position.distance_to(c.her.global_position) > 1.7 or c.rooms.night_of(0) < 0.15, 0.6)
		ok(with_him, "%s: and he, near her" % what)
		await till(func(): return c.way != "open" or c._w > c._for - 0.04, 4.0)
		ok(c.rooms.win < 0.2, "%s: it goes out as her time runs out (%.2f)" % [what, c.rooms.win])
	await part_(c.HUNTS, 0.0, 6.0)
	await till(func(): return c.way == "rush" and c._w > c._swift * 0.42, 8.0)
	var half: float = c._cloak
	await rush(0.04)
	ok(half < 0.1 and c._cloak > 0.9 and c.her.tails.fly > 0.9, "her coat fills with colour on the second half of her way, and flies (%.2f, %.2f)" % [half, c._cloak])
	await till(func(): return c.way == "gone", 3.0)
	ok(c._cloak == 0.0, "and is black again when she is gone")
	var dark := [0, 0]
	for i in 12:
		await part_(c.HUNTS, [0.0, 1.8, -1.8, 0.0, 5.2, -5.2][i % 6], [6.0, 3.0, 9.6, 9.6, 6.3, 2.0][i % 6], i * 1.1)
		await till(func(): return c.way == "eyes", 8.0)
		while c.way in ["eyes", "rush"]:
			if c.way == "rush" or c._w > 0.6:
				dark[0] += 1
				dark[1] += 1 if c._behind_him(main.cam.global_position, c.head()) else 0
			h.health = 100.0
			await step()
	ok(dark[1] < dark[0] * 0.08, "he does not stand before her eyes, nor before her as she comes (%.0f of 100 pictures)" % (100.0 * dark[1] / dark[0]))


func _answer(what: String) -> void:
	match what:
		"cut":
			h.attack_down()
			h.attack_up()
		"gun":
			h.gun_down()
			await step()
			h.gun_up()
		"run":
			Input.action_press("right")
			await step()
			h.run_down()
			await step()
			h.run_up()
			Input.action_release("right")
		"jump": h.jump_down()


func _no_answer() -> void:
	print("WITHOUT AN ANSWER")
	await part_(c.HUNTS)
	var n := [0]
	var out_ := await till(func():
		h.health = 100.0
		return c._herself > 0.0, 40.0)
	ok(out_ and c.came.size() == c.TIRES, "after %d rushes without one she comes out by herself" % c.came.size())
	var t := 0.0
	while c._herself > 0.0 and t < 14.0:
		h.health = 100.0
		if h.held_by != null and n[0] % 8 == 0:
			h.kick_down()
		n[0] += 1
		await step()
		t += TICK
	ok(t > c.HERSELF - 0.2 and t < c.HERSELF + 4.0, "for %.1f s" % t)
	ok(await till(func(): return c.way == "gone", 4.0), "and is gone again")


func _rages() -> void:
	print("HE RAGES")
	await part_(c.HUNTS)
	await till(func(): return c.way == "gone" and c._w > 0.3, 8.0)
	h.rage.anger = 1.0
	var burst: bool = h.rage.let_out()
	var out_ := await till(func(): return h.rage.on() and not c.her.apart and c._rim > 0.9, 3.0)
	ok(burst and out_, "RAGE works though she is hidden, and she cannot hide")
	await wait(0.6)
	ok(c.rooms.flare > 0.9, "the candles flare")
	await till(func(): return not h.rage.on(), 20.0, _bot("quick", 0))
	ok(not h.rage.on(), "and it passes")
	go(Vector3.ZERO)


func _no_more_time() -> void:
	print("SHE HAS NO MORE TIME")
	await part_(c.HUNTS)
	await till(func(): return c.way == "eyes", 8.0)
	c._low_told = c.AFTER_FALL
	main._say(c.AFTER_FALL, 2.4)
	c.her.health = c._least()
	await step()
	ok(words() != c.AFTER_FALL and c._low_told == "", "what was said for the dark is gone with it (\"%s\")" % words())
	ok(c.part == c.NO_TIME and c.told.has("Not yet.") and not c.her.apart, "\"Not yet.\"")
	await wait(2.0)
	ok(c.rooms.pale > 0.9 and c.rooms.candles.min() > 0.8, "a pale light behind the gate, and every candle burns")
	var row := []
	var was: String = c.way
	for i in 60 * 14:
		h.health = 100.0
		await step()
		if c.way != was and c.way in ["strike", "open"]:
			row.append(c.way)
		was = c.way
	var s := " ".join(row)
	ok("open strike strike strike open" in s and not c.her.apart, "three blows without a pause, and then she is open: %s" % s)
	c.her.health = 1.0
	await step()
	ok(c.part == c.LAST and not main.story.ended, "she can no more, and it is not a kill")
	await till(func(): return c._t > c.BURNS - 0.1, 9.0)
	ok(c.her.state == c.her.STAND and c.her.health > 0.0, "he does not kill her: it is the light that takes her (%.0f)" % c.her.health)
	ok(await till(func(): return main.story.ended, 8.0) and c.rooms.gate_open > 0.9, "the gate is open, and the card comes (%.1f)" % c.rooms.gate_open)
	ok("Vesper again" in main.story._once_more.text, "it offers \"%s\"" % main.story._once_more.text)


## Both scenes as they are, and skipped, with whatever he has in his hands.
func _the_scenes() -> void:
	print("THE SCENES")
	var C = root.get_node("Controls")
	await again()
	c._meets()
	await step()
	var he: Vector3 = h.global_position
	ok(c.cutting() and c.hud.film and c._eye.current and main.touch.visible and main.touch.buttons().keys().all(func(n): return n in ["skip", "pause"]) and not main.touch.sticks and not main.hero_hud.visible, "she sits there: bars, SKIP and Pause, and no other button")
	h.stick = Vector2(0, 1)
	var t := 0.0
	var smiled := 0.0
	var close := 9.0
	while c.part == c.MEET and t < 12.0:
		await step()
		t += TICK
		smiled = maxf(smiled, c.her.mat.get_shader_parameter("smile"))
		if t < 8.5:
			close = minf(close, h.global_position.distance_to(he))
			he = h.global_position
	h.stick = Vector2.ZERO
	ok(absf(t - 9.0) < 0.1 and c.part == c.PLAYS and close == 0.0, "nine seconds, and they fight (%.1f s)" % t)
	ok(["Everyone runs from us tonight. You come down.", "Where is she?", "Which one?"].all(func(w): return c.told.get(w, 0) == 1), "each word once")
	ok(smiled > 0.9 and c.her.mat.get_shader_parameter("smile") == 0.0 and c.her.stance != "ref_sit_vesper" and c.her.say < 0.0 and not c.hud.film and main.cam.current and h.posed.is_null() and h.anim.sheath.armed(), "she smiles at him, gets up, and nothing of the scene is left on either")
	await part_(c.NO_TIME, -3.4, 2.2)
	c._beaten()
	await step()
	var o := {"lit": [], "open": 0.0, "gate": -1.0, "low": 1.0, "lean": 0.0, "burns": -1.0, "to": 0.0}
	var hearts: int = main.sound.played.get("heart", 0)
	var clean := true
	while c.part == c.LAST and c._t < 14.0:
		await step()
		if c.rooms.amber > 0.5:
			o.lit.append(c._t)
		if o.gate < 0.0 and c.rooms.gate_open > 0.99:
			o.gate = c._t
		if o.burns < 0.0 and c.her.state == c.her.BURNING:
			o.burns = c._t
			o.to = c.Cellar.within(c.her.drawn_to).z
		o.low = c.rooms.candles.max()
		o.lean = maxf(o.lean, c.rooms.lean)
		clean = clean and h.global_position.distance_to(at(c.STANDS_AT.x, c.STANDS_AT.z)) < 0.05
	ok(o.gate > 5.0 and o.gate < 7.1 and o.burns > o.gate and o.burns < 8.5 and o.to > 15.0, "the gate opens by itself, then the light takes her, and her ash is drawn into the passage %s" % [[o.gate, o.burns, o.to]])
	ok(o.lit.size() > 0 and o.lit[0] > 10.99 and absf(o.lit[-1] - o.lit[0] - 0.6) < 0.1, "far back a small light, once, for %.2f s" % (o.lit[-1] - o.lit[0] + 0.12))
	ok(o.low < 0.4 and o.lean > 0.8 and main.sound.played.get("heart", 0) >= hearts, "the candles bend to the gate, and burn low (%.2f)" % o.low)
	ok(clean and main.story.ended and not c.her.model.visible and c.told["You're late."] >= 1 and c.told["She's awake."] >= 1, "he stands where he stood, she is gone, and there is the card")
	for way in ["key", "pad", "touch"]:
		await again()
		C.fake = {0: ["Xbox Wireless Controller", true]} if way == "pad" else {}
		C.reset("standard" if way == "pad" else "keys")
		c._meets()
		await wait(0.2)
		await _any(way)
		var stays: bool = c.part == c.MEET
		await wait(0.4)
		await _any(way)
		await step()
		ok(stays and c.part == c.PLAYS and not c.cutting(), "%s: the meeting can be skipped, though not at once" % way)
		c._beaten()
		await wait(0.6)
		await _any(way)
		await step()
		ok(main.story.ended and c.rooms.gate_open == 1.0 and c.rooms.pale == 1.0 and c.rooms.amber == 0.0 and not c.her.model.visible, "%s: and the end; the gate stands open all the same" % way)
	C.fake = {}
	C.reset("keys")
	C.last = "touch"
	# and what is to follow
	for skipped in [false, true]:
		await part_(c.NO_TIME, 2.0, 5.0)
		var came := [0]
		c.next = func(): came[0] += 1
		c._beaten()
		var black := 0.0
		while c.part == c.LAST:
			await step()
			black = maxf(black, c.hud.black)
			if skipped and c._t > 0.6:
				c.skip()
		await wait(0.5)
		ok(came[0] == 1 and not main.story.ended and c.rooms.gate_open == 1.0 and c.rooms._shut_gate.disabled and c.rooms.pale == 1.0 and black == 0.0 and not c.hud.film and main.cam.current and h.global_position.distance_to(at(c.STANDS_AT.x, c.STANDS_AT.z)) < 0.1 and h.posed.is_null(), "what follows takes over once%s: the gate open, the light on, he where he stood, no black" % (", skipped too" if skipped else ""))
		if not skipped:
			go(Vector3(0, 0, 1))
			var in_ := await till(func(): return c.Cellar.within(h.global_position).z > 14.0, 5.0)
			go(Vector3.ZERO)
			ok(in_, "and he can walk through it")
		c.next = Callable()


## SKIP, with that.
func _any(way: String) -> void:
	if way == "touch":
		var at: Vector2 = main.touch.buttons().skip[0] if main.touch.buttons().has("skip") else Vector2.ZERO
		for down in [true, false]:
			var e := InputEventScreenTouch.new()
			e.position = root.get_final_transform() * at
			e.pressed = down
			Input.parse_input_event(e)
			await step()
	else:
		await tap("b3" if way == "pad" else "k67")


## Her third blow when she has no more time.
func _the_whirl() -> void:
	print("THE THIRD BLOW")
	for what in ["nothing", "cut", "run", "jump"]:
		await part_(c.NO_TIME, 0.0, 6.4)
		c._blows = 2
		c._next = ""
		h.health = 100.0
		var heard := _clock
		await till(func(): return c.her.unbroken, 9.0)
		heard = _heard
		await till(func(): return c.way == "strike" and c._w > (0.40 if what == "jump" else 0.25), 3.0)
		var gap := _clock - heard
		if what == "cut": # (so that it lands before hers does)
			main.hero.target = c.her
			c.her.hurt(14.0, false, c.her.global_position + Vector3.UP * 1.2, Vector3.RIGHT, h.global_position)
			await step()
			ok(c.her.state == c.her.ATTACK and c.her.health == c.HAS * 0.25 - 14.0 * c.HARDENED, "no cut stops it, and it does her half the harm (%.0f)" % c.her.health)
		elif what != "nothing":
			await _answer(what)
		await till(func(): return c.way == "open", 3.0)
		var missed_: bool = what in ["run", "jump"]
		ok(gap > 0.5 and c._for == (1.3 if missed_ else 0.7) and h.health == (100.0 if missed_ else 84.0), "%s: she hisses %.1f s before; he loses %.0f, and she is open for %.1f s" % [what, gap, 100.0 - h.health, c._for])
	await part_(c.NO_TIME, 0.0, 6.4)
	c._blows = 2
	c._next = ""
	h.health = 50.0
	await till(func(): return c.way == "open", 9.0)
	ok(h.health == 50.0 - c.WHIRL, "whoever is not well loses %.0f by it" % (50.0 - h.health))
	var gone := []
	for i in 2:
		await till(func():
			h.health = 100.0
			return c.way == "open", 20.0)
		var had: float = c.her.health
		for k in 12:
			if c.way == "open" and c.her.health > 0.0:
				c.her.hurt(30.0, false, c.her.global_position + Vector3.UP * 1.2, Vector3.RIGHT, h.global_position)
		gone.append(roundi(had - c.her.health))
		if i == 0:
			ok(c.part == c.NO_TIME and gone[0] <= 40, "one opening costs her %d, and does not end it" % gone[0])
			var loose := await till(func(): return c.way == "come", 1.0)
			ok(loose, "then she tears herself loose")
	await step()
	await step()
	ok(c.part == c.LAST, "the second can (%s)" % [gone])
	await part_(c.NO_TIME, 0.0, 6.4)
	h.rage.anger = 1.0
	h.rage.let_out()
	await till(func(): return h.rage.on(), 3.0)
	await wait(0.1)
	await till(func(): return c.way == "come" and c.her.state == c.her.STAND, 5.0)
	c._blows = 2
	c._next = ""
	await till(func(): return c.way == "strike", 9.0)
	main.hero.target = c.her
	c.her.hurt(5.0, false, c.her.global_position + Vector3.UP * 1.2, Vector3.RIGHT, h.global_position)
	await step()
	ok(c.her.state != c.her.ATTACK, "his rage stops it")
	await till(func(): return not h.rage.on(), 20.0)


func _struck_down() -> void:
	print("STRUCK DOWN")
	for n in [c.PLAYS, c.HUNTS, c.NO_TIME]:
		await part_(n)
		await wait(1.0)
		c.her.health = c._least() + 17.0
		for k in 2:
			h.health = 1.0
			var down := await till(func(): return h.dead(), 25.0)
			await till(func(): return main._lost > main.DEAD_FOR + 0.1, 5.0)
			await key()
			await wait(0.2)
			ok(down and c.part == n and not h.dead() and h.health == 100.0 and c.her.health > c._least() + 0.5 and c.her.health <= c._least() + 17.1 and h.bandages == h.BANDAGES, "%s, time %d: back in that part, she as she was (%.0f)" % [c.NAMES[n], k + 1, c.her.health])
			if n == c.HUNTS:
				var said := await till(func(): return words() == c.AFTER_FALL, 6.0)
				ok(said, "and at her eyes: \"%s\"" % c.AFTER_FALL)
		ok(main.pack.mild == c.EASIER, "after the second her blows cost less")


## At every edge of the ground, his face to the wall or the pillar: neither his hands nor the pistol go into the stone.
func _by_the_walls() -> void:
	print("BY THE WALLS")
	var deepest := 9.0
	var where := ""
	for spot in [[-5.8, 3.0, -PI * 0.5], [-5.8, 6.2, -PI * 0.5], [5.8, 9.0, PI * 0.5], [5.8, 1.2, PI * 0.5], [4.0, 0.9, PI], [-3.0, 0.9, PI], [-3.4, 10.3, 0.0], [0.2, 10.3, 0.0], [1.9, 10.3, 0.0], [-1.9, 4.5, -PI * 0.5], [1.9, 8.5, PI * 0.5], [3.4, 6.5, PI]]:
		await part_(c.HUNTS)
		c.her.leave()
		main.vampires = []
		h.folk = []
		for what in ["gun", "attack", "kick"]:
			h.place(at(spot[0], spot[1]), spot[2])
			main.cam.snap_behind(spot[2])
			go(Vector3(sin(spot[2]), 0, cos(spot[2])))
			await wait(0.5)
			match what:
				"gun": h.gun_down()
				"attack": h.attack_down()
				"kick": h.kick_down()
			for i in 42:
				await step()
				c._t = minf(c._t, 1.0)
				var l := [h.model.global_transform * h.anim.bone_at("RightHand").origin, h.model.global_transform * h.anim.bone_at("LeftHand").origin]
				if what == "gun" and i > 12:
					l.append(h.pistol.muzzle())
				for q in l:
					var p: Vector3 = c.Cellar.within(q)
					var free := minf(minf(7.0 - absf(p.x), 13.0 - p.z), p.z if absf(p.x) > 1.1 else 9.0)
					for k: Vector3 in c.Cellar.Plan.PILLARS:
						free = minf(free, maxf(absf(p.x - k.x), absf(p.z - k.z)) - c.Cellar.Plan.PILLAR * 0.5)
					if free < deepest:
						deepest = free
						where = "%s at %s" % [what, [spot[0], spot[1]]]
			h.gun_up()
			h.attack_up()
	go(Vector3.ZERO)
	ok(deepest > 0.0, "the nearest his hands and the pistol come to the stone is %.2f m (%s)" % [deepest, where])


## What is not needed below is let go, and is there again wherever he goes next.
func _what_goes() -> void:
	print("WHAT IS LET GO")
	main.begin("street", main.story.CLUB)
	await till(func(): return main.story.club.part == main.story.club.LOOK or main.story.club.part >= 2, 4.0)
	main.begin("street", main.story.COLD)
	await till(func(): return main.story.cold.part >= 2, 4.0)
	var shapes := func() -> int: return main.street.get_node("Houses").find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh != null).size()
	var all: int = shapes.call()
	await again()
	ok(all > 5 and shapes.call() == 0 and main.story.club.rooms == null and main.story.club.guests.is_empty(), "down here the street's %d shapes and the club are gone from the memory" % all)
	ok(main.story.cold.rooms != null, "the cold room is not, till he has left the lift")
	c._meets()
	await step()
	ok(main.story.cold.rooms == null and main.story.cold.her == null, "then it is")
	main.begin("street", main.story.CLUB)
	var club := await till(func(): return main.story.club.part >= 2, 4.0)
	ok(club and main.story.club.rooms.visible and main.story.club.guests.size() == 4 and shapes.call() == all, "from Pause to the club: it is all there again")
	main.begin("street", main.story.COLD)
	ok(await till(func(): return main.story.cold.part >= 2, 4.0) and main.story.cold.rooms.visible and main.story.cold.her != null, "to the cold room too")
	await again()
	main.begin("street")
	await step()
	ok(main.street.visible and shapes.call() == all and main.street._houses.all(func(m): return m.mesh != null) and main.street.post.mesh != null, "and the street")


func _nothing_hangs() -> void:
	print("NOTHING HANGS")
	await again()
	h.place(at(0.0, 6.3), 0.0)
	await press("k4194309", true)
	await press("k4194309", false)
	for how in ["stands still", "runs all the time", "stands in a bay", "stands in a corner", "Pause in the dark", "falls as she comes"]:
		await part_(c.HUNTS)
		if how == "stands in a bay":
			h.place(at(5.4, 6.5), PI * 0.5)
		elif how == "stands in a corner":
			h.place(at(-5.7, 1.0), 0.0)
		var ways := {}
		var n0: int = c.came.size()
		var t := 0.0
		while t < 20.0:
			if how == "runs all the time":
				go(Vector3(sin(t * 0.9), 0, cos(t * 0.9)))
				Input.action_press("sprint") if InputMap.has_action("sprint") else null
			if how == "Pause in the dark" and int(t * 60.0) % 97 == 0:
				main._pause()
				for i in 5:
					await process_frame
				main._pause()
			if how == "falls as she comes" and c.way == "rush" and n0 == 0:
				n0 = 1
				h.health = 0.5
			elif how != "falls as she comes" or n0 == 0:
				h.health = 100.0
			if main._lost > main.DEAD_FOR + 0.1:
				await key()
			if h.held_by != null and int(t * 60.0) % 8 == 0:
				h.kick_down()
			ways[c.way] = true
			await step()
			t += TICK
		go(Vector3.ZERO)
		if InputMap.has_action("sprint"):
			Input.action_release("sprint")
		ok(c.came.size() >= 3, "he %s: she comes at him %d times in 20 s" % [how, c.came.size()])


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
		h.place(at(0.0, 0.8), 0.0)
		main.cam.snap_behind(0.0)
		await press(ahead, true)
		var near := await till(func(): return c.part == c.MEET, 8.0)
		await press(ahead, false)
		ok(near, "%s: he walks down to her" % way)
		for what in ["attack", "gun", "sprint"]:
			await part_(c.HUNTS)
			await rush({"attack": 0.30, "gun": 0.45, "sprint": 0.26}[what])
			if what == "sprint":
				await press("s1" if pad else list.back[0], true)
				h.stick = Vector2(1, 0)
			await tap(list[what][0])
			var kind: String = {"attack": "cut", "gun": "gun", "sprint": "run"}[what]
			var open := await till(func(): return c.way == "open", 1.0)
			if what == "sprint":
				await press("s1" if pad else list.back[0], false)
			ok(open and c.answers[kind] == 1, "%s: %s answers the rush" % [way, what])
		await tap(list.pause[0])
		var stood := paused
		await tap(list.pause[0])
		ok(stood and not paused, "%s: Pause pauses in the dark" % way)
		C.reset("standard" if pad else "keys")
	C.fake = {}
	C.pad = -1
	S.phone_mode = true
	main._layout()
	C.last = "touch"
	await step()


## From Pause to the street, the doorman, the club, the cold room and Vesper, in every order, three times.
func _to_and_fro() -> void:
	print("TO AND FRO")
	var all: Array = main._menu.find_children("*", "Button", true, false)
	ok(all.any(func(b): return b.text == "Vesper"), "Pause leads there")
	var wrong := []
	var club = main.story.club
	var cold = main.story.cold
	for i in 3:
		for to in ["Vesper", "Merrow Street, from the start", "Vesper", "The cold room", "Vesper", "The club", "Vesper", "The doorman", "The cold room", "Vesper", "Practice dummies", "Vesper", "Fight a group", "Vesper"]:
			main._pause()
			main._menu_button(to).pressed.emit()
			for k in 5:
				await step()
			await till(func(): return not main.story.dark(), 5.0) # (it is made anew, behind the black)
			var mine: bool = to == "Vesper"
			var inside: bool = to in ["Vesper", "The club", "The cold room"]
			var place = c.rooms if mine else cold.rooms if to == "The cold room" else club.rooms if inside else main.street
			var bad_ := []
			for q in [["paused", paused], ["on", c.on() != mine or cold.on() != (to == "The cold room") or club.on() != (to == "The club")], ["place", main.place != place or main.pack.way != main.place.way], ["shown", main.street.visible == inside or main.bike.visible == inside or (c.rooms != null and c.rooms.visible) != mine], ["sound", main.sound._in != inside], ["peace", h.peace != inside], ["ring", (h.collision_mask & 32 != 0) != (inside or main.story.door.part == main.story.door.FIGHT)], ["her", c.her != null and c.her.model.visible], ["cam", not main.cam.current and not main.story.cutting() and not main.story.dark()], ["health", main._men[0].health_max != (34.0 * cold.LASTS if to == "The cold room" else 34.0)]]:
				if q[1]:
					bad_.append(q[0])
			if not bad_.is_empty():
				wrong.append([to, bad_])
			if mine and i == 1: # (and from the middle of the dark)
				await part_(c.HUNTS)
				await till(func(): return c.way == "rush", 8.0)
			await wait(0.4 if i < 2 else 0.05)
	ok(wrong.is_empty(), "three rounds: every time all of it is right %s" % [wrong])
	main.begin("street")
	await step()
	ok(c._loud.values().max() == 0.0 and not c.hud.visible and not c.pointer.visible and main.traffic.many > 0 and not main.pack.in_dark, "and nothing of it goes along to the street")


## Three kinds of players, and whoever knows one answer only (eight runs of each: tests/cellar_runs.gd).
func _players() -> void:
	print("PLAYERS")
	for who in ["slow", "quick", "attack", "cut", "gun", "run", "none"]:
		seed(100)
		main.begin("street", main.story.CELLAR)
		var bot = _bot(who, 0)
		var falls := 0
		var t := 0.0
		while t < 240.0 and falls < 4 and not main.story.ended:
			await step(bot)
			t += TICK
			if main._lost > main.DEAD_FOR + 0.1:
				falls += 1
				await key()
				bot = _bot(who, 0)
		go(Vector3.ZERO)
		ok(main.story.ended and falls < 4, "%s: at the gate after %.0f s, struck down %d times" % [who, t, falls])


func _bot(who: String, n: int):
	var b = Bot.new(main)
	b._n = n
	b.heals = who in ["slow", "quick", "cut", "gun", "run", "none"]
	match who:
		"slow":
			b.hand = 1.6
			b.wits = 0.32
			b.blur = 0.12
			b.sleeps = 0.2
			b.learns = 1
			b.dashes = 0.5
		"attack":
			b.rows = ["attack attack attack"]
			b.answer = "tap"
			b.dashes = 0.0
		"cut", "gun", "run": b.answer = who
		"none": b.answer = ""
		"still": b.lazy = true
	return b


## From the cold room's kitchen to the gate, by his buttons alone.
func _in_one_breath() -> void:
	print("IN ONE BREATH, FROM THE KITCHEN TO THE GATE")
	main.begin("street", main.story.COLD)
	var bot = StreetBot.new(main)
	bot.heals = true
	var parts := []
	var falls := 0
	var t := 0.0
	while t < 60.0 * 12.0 and not main.story.ended:
		bot.tick(TICK)
		await step()
		t += TICK
		var now: String = "cold" if main.story.fight == main.story.COLD else c.NAMES[c.part]
		if parts.is_empty() or parts[-1] != now:
			parts.append(now)
		if main._lost > main.DEAD_FOR + 0.1:
			falls += 1
			await key()
			bot = StreetBot.new(main)
			bot.heals = true
	go(Vector3.ZERO)
	parts.erase(c.NAMES[c.DONE])
	ok(main.story.ended and c.part == c.DONE, "the cold room, down in the lift, and to the gate: %.0f s" % t)
	ok(parts == ["cold"] + [c.DARK, c.LIFT, c.WALK, c.MEET, c.PLAYS, c.PUTS_OUT, c.HUNTS, c.NO_TIME, c.LAST].map(func(p): return c.NAMES[p]), "each part once and in its order: %s" % " ".join(parts))
	ok(falls < 6, "struck down %d times" % falls)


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
