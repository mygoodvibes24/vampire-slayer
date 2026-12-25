extends SceneTree
## Only SKIP skips (scripts/skip.gd), in every scene of the story, played in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/skip_checks.gd
const TICK := 1.0 / 60.0
const Skip = preload("res://scripts/skip.gd")
var main: Node
var h
var S
var C
var good := 0
var bad := 0
var places := {} # where the fight's buttons are
var scenes := []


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
	S = root.get_node("Settings")
	C = root.get_node("Controls")
	h = main.hero
	thumb()
	var s: Node = main.story
	var d: Node = s.door
	# [name, who has it, which part, how long it lasts, how one comes to it]
	scenes = [
		["her smile on the street", s, -1, s.SMILE, _to_her],
		["the doorman comes out", d, d.SCENE, d.SHOTS[2], func(): main.begin("street", 4)],
		["the doorman's end", d, d.FINISH, 6.6, _to_his_end],
		["the club, first look", s.club, s.club.LOOK, s.club.LOOKS, _to(s.CLUB, func(): s.club._look_in())],
		["Vesper on her stage", s.club, s.club.SCENE, s.club.SHOTS[4], _to(s.CLUB, func(): s.club._scene())],
		["the cold room, first look", s.cold, s.cold.LOOK, s.cold.LOOKS, _to(s.COLD, func(): s.cold._look())],
		["the lift", s.cold, s.cold.LIFT, s.cold.RIDE, _to(s.COLD, func(): s.cold._way_on(); s.cold._go_down())],
		["Vesper by the candles", s.vesper, s.vesper.MEET, s.vesper.MEET_FOR, _to(s.CELLAR, func(): s.vesper._meets())],
		["the gate", s.vesper, s.vesper.LAST, s.vesper.LAST_FOR, _to(s.CELLAR, func(): s.vesper._begins_part(s.vesper.NO_TIME, true); s.vesper._beaten())],
	]
	for part in [_by_thumb, _by_buttons, _pause_in_it, _the_kinds]:
		await part.call()
	print("\n%d ok, %d failed" % [good, bad])
	quit(1 if bad > 0 else 0)


func step() -> void:
	await process_frame


func wait(secs: float) -> void:
	for i in roundi(secs * 60.0):
		await step()


func till(what: Callable, most: float) -> bool:
	var t := 0.0
	while t < most and not what.call():
		await step()
		t += TICK
	return what.call()


func thumb() -> void:
	S.phone_mode = true
	C._phone = true
	C.last = "touch"
	main._layout()


func finger(id: int, p: Vector2, down: bool) -> void:
	for mouse in [true, false]: # (as a browser sends it: a mouse first)
		if mouse and id != 0:
			continue
		var e: InputEvent = InputEventMouseButton.new() if mouse else InputEventScreenTouch.new()
		if mouse:
			e.device = InputEvent.DEVICE_ID_EMULATION
			e.button_index = MOUSE_BUTTON_LEFT
		else:
			e.index = id
		e.position = root.get_final_transform() * p
		e.pressed = down
		Input.parse_input_event(e)
	Input.flush_buffered_events()


func button(what: String, down: bool, echo := false) -> void:
	var n := int(what.substr(1))
	var e: InputEvent
	match what[0]:
		"k":
			e = InputEventKey.new()
			e.physical_keycode = n
			e.keycode = n
			e.pressed = down
			e.echo = echo
		"m":
			e = InputEventMouseButton.new()
			e.button_index = n
			e.pressed = down
		"b":
			e = InputEventJoypadButton.new()
			e.button_index = n
			e.pressed = down
		"a":
			e = InputEventJoypadMotion.new()
			e.axis = n
			e.axis_value = 1.0 if down else 0.0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


# ---------------------------------------------------------------- how one comes to them
func _to(n: int, then: Callable) -> Callable:
	return func():
		main.begin("street", n)
		await till(func(): return not main.story.dark(), 5.0)
		await wait(0.3)
		then.call()


func _to_her() -> void:
	main.begin("street")
	await step()
	h.place(main.vampires[0].global_position * Vector3(1, 0, 1) + Vector3(2.5, 0, -main.story.SMILES + 1.0), 0.0)


func _to_his_end() -> void:
	var d: Node = main.story.door
	main.begin("street", 4)
	await step()
	d.skip()
	await step()
	d.him._rest = 1e9
	h.safe_t = 99.0
	d.him.knees = 2
	d.him._goes_down()
	await till(func(): return d.him.at_mercy() if d.him.has_method("at_mercy") else d.him.kneeling() and d.him._t > 0.7, 4.0)
	h.place(d.him.front(), d.him.yaw + PI)
	h._begin("ref_door_stab")


func on(q: Array) -> bool:
	return main.story._cut >= 0.0 if q[2] < 0 else q[1].part == q[2]


## Into it; what is down is down since before.
func into(q: Array, before := Callable()) -> void:
	if before.is_valid():
		main.begin("street", 1)
		await step()
		before.call()
	await q[4].call()
	await till(func(): return on(q), 3.0)


## (what follows may be black for a moment)
func settle() -> void:
	await till(func(): return not main.story.dark(), 5.0)
	for i in 4:
		await step()


## How it all stands.
func state() -> Dictionary:
	var s: Node = main.story
	return {"fight": s.fight, "parts": [s.door.part, s.club.part, s.cold.part, s.vesper.part], "wave": s.club.wave, "x": snappedf(h.global_position.x, 0.5), "z": snappedf(h.global_position.z, 0.5), "health": h.health, "bandages": h.bandages, "swings": h.state == h.SWING, "sword": h.anim.sheath.mode != h.anim.sheath.BACK, "posed": h.posed.is_null(), "cam": main.cam.current, "hud": main.hero_hud.visible, "ended": s.ended, "scene": s.scene(), "buttons": main.touch.buttons().keys().filter(func(n): return n != "use"), "stick": main.touch.sticks, "alive": main.folk.filter(func(v): return v.alive()).size(), "doorman": s.door.him != null and s.door.him.visible, "gate": s.vesper.rooms != null and s.vesper.rooms.gate_open == 1.0, "peace": h.peace}


# ---------------------------------------------------------------- the checks
func _by_thumb() -> void:
	print("WITH A THUMB")
	main.begin("street", 1)
	await step()
	for n in ["attack", "kick", "run", "cam"]:
		places[n] = main.touch.buttons()[n][0]
	var skip: Vector2 = places.cam
	for q in scenes:
		var after := {}
		var long := {}
		var other := []
		for way in ["left alone", "tapped", "held"]:
			await into(q, (func(): finger(3, places.attack, true)) if way == "held" else Callable())
			if way == "left alone":
				await step()
				var b: Dictionary = main.touch.buttons()
				ok(main.touch.visible and b.keys().size() == 2 and b.has("skip") and b.has("pause") and b.skip[0] == skip and not main.touch.sticks and main.touch.get_index() == main.skip.get_index() + 1 and main.hud.get_children().slice(main.touch.get_index() + 1).all(func(n): return not n.visible or n == main.toast or n == main.fps), "%s: SKIP where CAM is, Pause beside it, and nothing else" % q[0])
			var t := 0.0
			var lit := 0.0
			var n := 0
			while on(q) and t < q[3] + 3.0:
				if way == "tapped":
					var k := n % 20 # (three times a second)
					if k % 6 == 0 and k < 18:
						finger(0 if k == 0 else 1, places[["attack", "kick", "run"][k / 6]], true)
					elif k % 6 == 3 and k < 18:
						finger(0 if k < 6 else 1, places[["attack", "kick", "run"][k / 6]], false)
				n += 1
				await step()
				t += TICK
				lit = maxf(lit, main.skip.lit)
			long[way] = t
			for id in [0, 1]:
				finger(id, Vector2.ZERO, false)
			await settle()
			after[way] = state()
			if way == "held":
				await wait(0.3)
				finger(3, places.attack, false)
				await wait(0.1)
				ok(h.state != h.SWING or h.swing != "heavy", "%s: and ATTACK let go afterwards cuts nobody" % q[0])
			if way == "tapped":
				other.append(lit)
		ok(absf(long["left alone"] - q[3]) < 0.4 and absf(long.tapped - long["left alone"]) < 0.1 and absf(long.held - long["left alone"]) < 0.1, "%s: %.1f s, and as long with ATTACK, KICK and RUN tapped (%.1f), and with ATTACK held from before (%.1f)" % [q[0], long["left alone"], long.tapped, long.held])
		ok(other[0] > 0.9, "%s: only SKIP lights up" % q[0])
		# and now SKIP: not at once, not with a finger that was there before, and then with one tap
		await into(q, func(): finger(4, skip, true))
		await wait(0.2)
		finger(4, skip, false)
		finger(5, skip, true)
		await wait(0.1)
		finger(5, skip, false)
		await step()
		var stays: bool = on(q)
		await wait(0.4)
		stays = stays and on(q)
		var view: int = main.cam.view
		finger(0, skip, true)
		await step()
		await step()
		var over: bool = not on(q)
		finger(0, skip, false)
		await settle()
		after.skipped = state()
		ok(stays and over and not paused and main.cam.view == view, "%s: not in its first half second, then one tap on SKIP ends it" % q[0])
		var differs: Array = after.skipped.keys().filter(func(k): return after.skipped[k] != after["left alone"][k])
		ok(differs.is_empty(), "%s: and all is as if he had watched it %s" % [q[0], differs.map(func(k): return [k, after["left alone"][k], after.skipped[k]])])


func _by_buttons() -> void:
	print("WITH KEYS AND A CONTROLLER")
	S.phone_mode = false
	for way in ["keys", "own keys", "controller", "own buttons"]:
		var pad: bool = way in ["controller", "own buttons"]
		C.fake = {0: ["Xbox Wireless Controller", true]} if pad else {}
		C._phone = false
		C.reset("standard" if pad else "keys")
		C.last = "pad" if pad else "keys"
		var list: Dictionary = C.pad_list("standard") if pad else C.keys
		if way == "own keys":
			C.put(list, "cam", 0, "k%d" % KEY_M)
		elif way == "own buttons":
			C.put(list, "cam", 0, "a5")
			C.put(list, "attack", 0, "b3")
		var cam: String = list.cam[0]
		var all := {}
		for q in scenes:
			await into(q, func(): button(cam, true))
			var t := 0.0
			var n := 0
			var hint := ""
			while on(q) and t < minf(q[3] - 0.2, 2.2):
				if n % 10 == 0: # (what is held goes on repeating; and everything else is tapped)
					if not pad:
						button(cam, true, true)
					button(list[["attack", "kick", "jump"][n / 10 % 3]][0], true)
				elif n % 10 == 5:
					button(list[["attack", "kick", "jump"][n / 10 % 3]][0], false)
				n += 1
				await step()
				t += TICK
				hint = main.skip.hint()
			for m in ["attack", "kick", "jump", "cam"]:
				button(list[m][0], false)
			await step()
			var stays: bool = on(q) and main.skip.lit > 0.5
			button(cam, true)
			await step()
			await step()
			var over: bool = not on(q)
			button(cam, false)
			await step()
			if not (stays and over and C.word(cam, 0 if pad else -1) in hint):
				all[q[0]] = [stays, over, hint]
		ok(all.is_empty(), "%s: only %s, pressed in the scene, ends each of them %s" % [way, C.word(cam, 0 if pad else -1), all])
		C.reset("standard" if pad else "keys")
	C.fake = {}
	thumb()


func _pause_in_it() -> void:
	print("PAUSE IN A SCENE")
	var held := []
	var moved := []
	for q in scenes:
		await into(q)
		await wait(0.5)
		var pause: Vector2 = main.touch.buttons().pause[0]
		finger(0, pause, true)
		await step()
		finger(0, pause, false)
		var was: float = q[1]._cut if q[2] < 0 else q[1]._t
		await wait(1.0)
		if not (paused and on(q) and main._menu.visible and (q[1]._cut if q[2] < 0 else q[1]._t) == was):
			held.append(q[0])
		main._pause()
		await wait(0.3)
		if not (on(q) and not paused and main.touch.visible and main.touch.buttons().has("skip") and (q[1]._cut if q[2] < 0 else q[1]._t) > was):
			held.append(q[0] + ", going on")
		main._pause()
		main._menu_button("Merrow Street, from the start").pressed.emit()
		await wait(0.2)
		if main.story.scene() != "" or not main.touch.buttons().has("attack") or not main.touch.sticks or not main.cam.current or not main.hero_hud.visible or main.skip.visible:
			moved.append(q[0])
	ok(held.is_empty(), "each of them stands still, and goes on where it was %s" % [held])
	ok(moved.is_empty(), "and from each of them Pause leads to the street, with all his buttons %s" % [moved])


## The three kinds, by themselves.
func _the_kinds() -> void:
	print("TAPPED, AND HELD")
	var k := Skip.new()
	root.add_child(k)
	var did := []
	k.done.connect(func(all): did.append(all))
	k.watch("the end", Skip.HOLD)
	var hold := func(secs: float):
		k.press()
		var t := 0.0
		var from := Time.get_ticks_msec()
		while t < secs or (Time.get_ticks_msec() - from) / 1000.0 < secs:
			k.tick(TICK)
			t += TICK
			if t >= secs:
				break
		k.let_go()
	k.tick(0.6)
	hold.call(0.3)
	ok(did.is_empty() and k.lit > 0.0, "what must be held: a tap only shows it")
	hold.call(0.75)
	ok(did == [true], "held for 0.7 s, it is over")
	did.clear()
	k.watch("the opening", Skip.BOTH)
	hold.call(0.2)
	hold.call(0.75)
	ok(did == [false, true], "the opening: tapped, a part; held, all of it %s" % [did])
	did.clear()
	k.watch("a scene")
	k.tick(0.3)
	k.press()
	k.let_go()
	k.tick(0.3)
	k.press()
	k.watch("the next")
	k.let_go()
	k.tick(0.6)
	ok(did == [false], "a scene: one tap one scene, and none too soon")
	k.press()
	k.watch("")
	k.press()
	k.other()
	ok(did == [false, false] and k.lit == 0.0 and not k.visible, "and where there is no scene there is nothing to skip")
	k.free()
	ok(main.story.cold.skips() == "tap" and main.story.skips() == "tap", "(a chapter says of its scene that it must be held, if it must)")
