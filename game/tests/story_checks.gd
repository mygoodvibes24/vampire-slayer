extends SceneTree
## The Long Night without a screen: played from start to end by a scripted player, died in and tried again at every
## checkpoint, left and continued, and everything we could think of that might get it stuck.
##   godot --headless --fixed-fps 2000 --path game -s res://tests/story_checks.gd [-- --only=NAME[,NAME] --rate=60]
## Exits 1 if anything is off.

const Player = preload("res://tests/story_player.gd")
const Street = preload("res://scripts/street.gd")

var bad := 0
var m: Node
var h: Node
var n: Node # the mission
var s: Node # Settings
var p: RefCounted
var dt := 1.0 / 60.0
var clock := 0.0
var films := 0.0 # how much of it was watched, not played


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, got: float, lo: float, hi: float, unit := "") -> void:
	var ok := got >= lo - 0.0005 and got <= hi + 0.0005
	if not ok:
		bad += 1
	print("%s  %-74s %8.2f %s   (wanted %.2f to %.2f)" % ["ok  " if ok else "FAIL", what, got, unit, lo, hi])


func yes(what: String, got: bool) -> void:
	if not got:
		bad += 1
	print("%s  %s" % ["ok  " if got else "FAIL", what])


func _run() -> void:
	s = root.get_node("Settings")
	s.passive = true # (Practice's own option: a mission hunts all the same)
	s.phone_mode = true
	s.saves = {}
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 8:
		await process_frame
	h = m.hero
	n = m.modes.long_night
	m.set_process(false)
	h.set_process(false)
	m.traffic.set_process(false)
	for v in m.vampires:
		v.set_process(false)
	var only := []
	var rates := [60, 30]
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--only="):
			only = q.trim_prefix("--only=").split(",")
		elif q.begins_with("--rate="):
			rates = [int(q.trim_prefix("--rate="))]
	for rate in rates:
		dt = 1.0 / rate
		print("\n-- at %d frames a second" % rate)
		for t in ["_whole", "_dies", "_saved", "_words", "_past", "_early", "_wrong", "_roof", "_hiding", "_pauses", "_leaves", "_keys", "_practice"]:
			if only.is_empty() or t.trim_prefix("_") in only:
				print(" ", t.trim_prefix("_"))
				await call(t)
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d CHECKS FAILED" % bad))
	quit(1 if bad > 0 else 0)


## One frame of the whole game after another.
func step(secs: float, player := true, stop := Callable()) -> void:
	for i in int(round(secs / dt)):
		await physics_frame
		if player:
			p.act(dt)
		m._process(dt)
		if not paused:
			m.traffic._process(dt)
			h._process(dt)
			for v in m.vampires:
				v._process(dt)
			n.hud._process(dt)
		clock += dt
		films += dt if n.scene else 0.0
		if stop.is_valid() and stop.call():
			return


## June's door has been opened and the story has gone on into The Lantern (club_checks.gd has the rest).
func over() -> bool:
	return m.state == m.PLAY and m.mode == m.modes.lantern


## The story from checkpoint `at` (0: from the beginning), its opening skipped.
func from(at: int, seed_ := 1) -> void:
	seed(seed_)
	s.saves = {"long_night": {"at": at}} if at > 0 else {}
	m._title()
	m._start("long_night", at == 0)
	p = Player.new(m)
	clock = 0.0
	n.lines.said.clear()
	if n.scene and at < 3:
		await step(0.3)
		n.skip()


func to_end(secs: float) -> void:
	await step(secs, true, func(): return over() or h.dead())


# ----------------------------------------------------------------
func _whole() -> void:
	var won := 0
	var times: Array = []
	var struck := 0
	var watched: Array = []
	for i in 6:
		seed(20 + i)
		s.saves = {}
		m._title()
		m._start("long_night", true)
		p = Player.new(m)
		p.pace = 0.5 if i % 2 == 0 else 1.0
		p.skill = 0.6
		clock = 0.0
		films = 0.0
		n.lines.said.clear()
		var marks := []
		var deaths := 0
		var was := 0
		while clock < 700.0 and not over():
			await step(20.0, true, func(): return over() or m.state == m.OVER or n.at != was)
			if n.at != was:
				was = n.at
				marks.append("%d at %.0f s (health %.0f)" % [n.at, clock, h.health])
			if m.state == m.OVER:
				deaths += 1
				m._retry()
		won += 1 if over() and s.saves.get("long_night", {}).get("done", false) else 0
		struck += deaths
		times.append(clock)
		watched.append(films)
		print("      player %d (%s): %.0f s, %.0f of them scenes, died %d times, checkpoints %s, %d lines" % [i, "walks" if i % 2 == 0 else "runs", clock, films, deaths, ", ".join(marks), n.lines.said.size()])
		if i == 0:
			var last := ""
			for l in n.lines.said:
				last += "\n          %s: %s" % l
			print("      what was said:", last)
	check("played from start to end", won, 6, 6, "of 6")
	check("  scenes watched, at the most", watched.max(), 60, 160, "s") # (150 before Dominic spoke his lines of the ride)
	check("  the quickest took", times.min(), 90, 420, "s")
	check("  the slowest took", times.max(), 150, 480, "s")
	check("  deaths in all six", struck, 0, 4)


func _dies() -> void:
	for at in [0, 1, 2]:
		await from(at)
		p.goal = h.global_position
		await step(2.0)
		h.struck_by(300.0, h.global_position + Vector3(1, 0, 0), "claw")
		var t := clock
		n.lines.say([["TESS", "This is never heard to its end."]])
		await step(6.0, true, func(): return m.state == m.OVER)
		check("dead at checkpoint %d: the page comes after" % at, clock - t, 1.5, 4.0, "s")
		yes("  nobody goes on talking", n.lines.who == "" and not n.lines.busy())
		m._retry()
		yes("  and he is up again at once, there, whole", m.state == m.PLAY and not h.dead() and h.health == h.HEALTH and h.global_position.distance_to(n.START) < 0.6 and n.at == at)
		yes("  with a bandage or two", h.bandages >= 2)
		p.goal = null
		var heard: int = n.lines.said.size()
		if at == 0:
			yes("  the opening is not shown again", not n.scene)
		await step(1.0)
		yes("  what was said is not said again", n.lines.said.size() == heard)
		await step(420.0, true, func(): return n.at > at or h.dead() or over())
		while h.dead() and clock < 900.0:
			await step(5.0, true, func(): return m.state == m.OVER)
			m._retry()
			await step(420.0, true, func(): return n.at > at or h.dead())
		check("  and the next checkpoint is reached", n.at, at + 1, at + 1)
	# he dies at the very moment the last of them falls
	await from(2)
	await step(200.0, true, func(): return n.beat == "fight")
	for v in n.knock:
		v.hurt(500.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
	h.struck_by(300.0, h.global_position + Vector3(1, 0, 0), "claw")
	await step(8.0, true, func(): return m.state == m.OVER)
	yes("he dies as the last of them does: still dead, and to be tried again", m.state == m.OVER and n.at == 2)
	m._retry()
	yes("  and they are back", n.knock.all(func(v): return v.alive()))


func _saved() -> void:
	await from(0)
	p.pace = 1.0
	await step(200.0, true, func(): return n.at == 1)
	check("past Canal: kept", s.saves.long_night.at, 1, 1)
	m._title()
	m.menu.show_page("main")
	var words := []
	for b in m.menu.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion():
			words.append(b.text)
	yes("the menu offers to continue, and the chapters", "Continue story" in words and "Chapters" in words and "Practice" in words)
	m._start("long_night", false)
	yes("continued: there, without the opening", n.at == 1 and not n.scene and h.global_position.distance_to(n.BY_BUS) < 0.6)
	m._title()
	m._start("long_night", true)
	yes("a new one: from the beginning, with the opening", n.at == 0 and n.scene and not s.saves.has("long_night"))
	m._title()
	# a browser that keeps nothing: it stays for this visit
	s.saves = {"long_night": {"at": 99}}
	m._start("long_night", false)
	check("a checkpoint nobody knows is the last one there is", n.at, 3, 3)
	m._title()
	s.saves = {"long_night": "nonsense"}
	m.menu.show_page("main")
	m._start("long_night", false)
	check("and nonsense in the store is a new game", n.at, 0, 0)
	m._title()


func _words() -> void:
	# every line: long enough to read, small enough for the smallest phone
	await from(0)
	var least := 99.0
	var rows := 0
	var worst := ""
	var said := {}
	var spoken := {} # words -> the name of their voice
	for r in load("res://scripts/ride_film.gd").TELLS:
		spoken[r[1]] = r[0]
	for at in 4:
		await from(at, 5)
		if at == 0:
			m._title()
			m._start("long_night", true)
			n.lines.said.clear()
		await step(400.0, true, func(): return n.at > at or over() or m.state == m.OVER)
		for l in n.lines.said:
			said[l[1]] = l[0]
	m._start("long_night", true)
	n.skip()
	for q in [Vector2(1280, 720), Vector2(1558, 720), Vector2(1280, 591)]:
		n.hud.size = q
		n.hud.phone = true
		for k in 3:
			s.subtitle_size = k
			for t in said:
				n.lines.who = said[t]
				n.lines.text = t
				var r: int = n.hud.subtitle_rows().size()
				if r > rows:
					rows = r
					worst = t
				if k == 0:
					least = minf(least, n.lines.lasts(t, spoken.get(t, "")) / (t.split(" ").size() / 3.2 + 0.5)) # (one with a voice stays as long as the voice)
	s.subtitle_size = 0
	n.hud.size = Vector2(1280, 720)
	print("      %d different lines; most rows: %s" % [said.size(), worst])
	check("lines heard", said.size(), 25, 80)
	check("the shortest time against what it takes to read (3.2 words a second)", least, 1.0, 9.0)
	check("most rows on the smallest phone at the largest size", rows, 1, 4)
	n.hud.phone = true
	n.scene = false
	n.hud.scene = false
	var a: Rect2 = n.hud.room()
	m.touch.size = Vector2(1280, 720)
	var over := false
	for b in m.touch.buttons().values():
		var c: Vector2 = b[0]
		over = over or c.distance_to(c.clamp(Vector2(a.position.x, a.end.y - 190.0), a.end)) < b[1]
	yes("the words are under no button and clear of the stick", not over and a.position.x > 180.0 + 92.0)
	n.lines.hush()
	m._title()


## Runs past the bus, the driver and those at the door without looking at them.
func _past() -> void:
	await from(1)
	p.peace = true
	p.goal = Vector3(4.0, 0, 70.0)
	await step(60.0, true, func(): return h.global_position.z > 62.0 or h.dead())
	yes("past the driver he wakes and comes after him", n.driver.mind.awake or h.dead())
	p.peace = false
	p.goal = null
	for i in 4:
		await to_end(300.0)
		if over():
			break
		await step(5.0, true, func(): return m.state == m.OVER)
		m._retry()
	yes("  and the story goes on to its end", over())


## Kills them before their time: the driver at his work from behind, those at the door with the pistol from afar.
func _early() -> void:
	await from(1)
	n.driver.hurt(500.0, true, n.driver.chest_at(), Vector3.RIGHT, h.global_position)
	await step(8.0, true, func(): return n.at == 2)
	check("the driver dies before he has said a word: on we go", n.at, 2, 2)
	for v in n.knock:
		v.hurt(500.0, true, v.chest_at(), Vector3.RIGHT, h.global_position, 0.0, "head", "shot")
	await step(10.0, true, func(): return n.at == 3)
	check("those at the door too, from afar", n.at, 3, 3)
	await step(120.0, true, func(): return over())
	yes("  and the door still opens, and the story goes on", over())
	# the one with the pole dies on his way to it, and with it in his hand
	for when in ["go", "done"]:
		await from(2)
		await step(200.0, true, func(): return n.beat == "fight")
		p.peace = true
		p.goal = h.global_position
		await step(20.0, true, func(): return n._errand == when and (when == "go" or n.knock[2].state == n.knock[2].STAND))
		await step(0.5)
		n.knock[2].hurt(500.0, true, n.knock[2].chest_at(), Vector3.RIGHT, h.global_position)
		await step(1.0)
		yes("the one with the pole dies (%s): it lies on the street" % when, n.pipe.is_inside_tree() and n.pipe.visible and n.pipe.global_position.y < 0.6 and n.knock[2].armed == null)
		for v in n.knock:
			if v.alive():
				v.hurt(500.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
		await step(8.0, true, func(): return n.at == 3)
		check("  and it goes on", n.at, 3, 3)


## Back the way he came, and standing still.
func _wrong() -> void:
	await from(0)
	p.goal = Vector3(-0.6, 0, -40.0)
	await step(60.0, true, func(): return h.global_position.z > -42.0)
	p.goal = Vector3(-0.6, 0, -95.0)
	n.lines.said.clear()
	await step(60.0, true, func(): return h.global_position.z < -93.0)
	yes("back into the dark: Tess says something", n.lines.said.any(func(l): return l[0] == "TESS"))
	n.lines.said.clear()
	await step(60.0)
	check("standing there for a minute: reminded", n.lines.said.size(), 1, 4, "times")
	s.reminders = false
	n.lines.said.clear()
	await step(60.0)
	check("  and with reminders off", n.lines.said.size(), 0, 0, "times")
	s.reminders = true
	p.goal = null
	await step(200.0, true, func(): return n.at == 1)
	check("  and it goes on from there", n.at, 1, 1)
	# back again in the middle of the fight
	await from(2)
	await step(200.0, true, func(): return n.beat == "fight")
	p.peace = true
	p.goal = Vector3(-1.0, 0, -60.0)
	await step(90.0, true, func(): return h.global_position.z < -55.0 or h.dead())
	p.peace = false
	p.goal = null
	for i in 5:
		await to_end(300.0)
		if over():
			break
		await step(5.0, true, func(): return m.state == m.OVER)
		m._retry()
	yes("led a hundred metres away from the door they are dealt with all the same", over())


## On the bus.
func _roof() -> void:
	await from(1)
	var top: float = m.street.top_y(-7.9, 15.0)
	check("the bus's roof", top, 2.5, 3.6, "m")
	h.place(Vector3(-7.9, top, 15.0), 0.0)
	h.global_position.y = top
	p.still = true
	await step(12.0)
	print("      he stands at %.2f m, the driver %s" % [h.global_position.y, "is awake" if n.driver.mind.awake else "calls his stops"])
	yes("he stands on the bus and the driver notices", n._seen_t >= 0.0)
	await step(40.0, true, func(): return h.dead())
	p.still = false
	for i in 5:
		await step(200.0, true, func(): return n.at >= 2 or h.dead())
		if n.at >= 2:
			break
		await step(5.0, true, func(): return m.state == m.OVER)
		m._retry()
	check("  and it goes on", n.at, 2, 2)


## One of them stands where he cannot get out of.
func _hiding() -> void:
	await from(2)
	await step(200.0, true, func(): return n.beat == "fight")
	p.peace = true
	p.goal = Vector3(-1.0, 0, 45.0)
	var v: Node = n.knock[1]
	v.told = Callable()
	v.mind.awake = true
	for i in int(20.0 / dt):
		if v.state == v.STAND and v._t > 0.5 and h.global_position.distance_to(v.global_position) > 20.0:
			break
		v.global_position = Vector3(20.0, 0.0, 88.0) # inside a house
		h.health = 100.0
		await step(dt * 1.01)
	for i in int(18.0 / dt):
		h.health = 100.0
		await step(dt * 1.01)
		if n._far.has(v) and v.global_position.distance_to(h.global_position) < 18.0:
			break
	check("one lost inside a house is fetched", v.global_position.distance_to(h.global_position), 0.5, 19.0, "m away")


func _pauses() -> void:
	seed(3)
	s.saves = {}
	m._title()
	m._start("long_night", true)
	p = Player.new(m)
	await step(6.0)
	var t: float = n.cinema.t
	var at: int = n.cinema.i
	m._pause()
	await step(5.0)
	yes("paused in the opening: it waits", n.cinema.t == t and n.cinema.i == at and paused)
	m._resume()
	await step(1.0)
	yes("  and goes on", n.scene and (n.cinema.i > at or n.cinema.t > t))
	n.skip()
	n.lines.cut([["TESS", "One line, and in its middle somebody rings at the door."]])
	await step(0.8)
	var left: float = n.lines.left
	m._pause()
	await step(5.0)
	yes("paused in the middle of a line: it is still there", n.lines.left == left and n.lines.who == "TESS")
	m._resume()
	await step(0.5)
	yes("  and is read to its end", n.lines.who == "TESS" and n.lines.left < left)


## Main menu at any moment, and in again.
func _leaves() -> void:
	for at in 4:
		for secs in [0.1, 4.0, 11.0]:
			await from(at)
			await step(secs)
			if m.state == m.PLAY:
				m._pause()
				m._title()
			await step(0.5, false)
	yes("left for the menu twelve times: no scene, no line, no prompt is left", m.state == m.TITLE and not n.scene and not n.hud.visible and not n.lines.busy() and m.touch.show_me == "")
	yes("  Dominic is to be seen", h.model.visible)
	yes("  and the street is as it was", not n.things.visible and m.street.laundry.leaf[0].transform.is_equal_approx(Transform3D()))
	# while he has the pole in his hand
	await from(2)
	await step(200.0, true, func(): return n.beat == "fight")
	p.peace = true
	p.goal = h.global_position
	await step(20.0, true, func(): return n.knock[2].armed != null)
	yes("the third one has the pole", n.knock[2].armed != null)
	m._title()
	await step(0.5, false)
	await from(2)
	await step(0.5)
	yes("  left for the menu and in again: it is by the wall, and all that lies about is there", n.knock[2].armed == null and is_instance_valid(n.things) and n.things.visible and n.pipe.get_parent() == n.things and n.pipe.global_position.distance_to(n.PIPE) < 0.4)
	# the death page's own way out
	await from(2)
	h.struck_by(300.0, h.global_position + Vector3(1, 0, 0), "claw")
	await step(6.0, false, func(): return m.state == m.OVER)
	for b in m.menu.find_children("*", "Button", true, false):
		if b.text == "Main menu" and not b.is_queued_for_deletion():
			b.pressed.emit()
	await process_frame
	yes("dead, then Main menu", m.state == m.TITLE and not h.dead() and m.menu.page == "main")


## The menu with keys and with a pad, Phone Mode on: no button is chosen until one of them is used.
func _keys() -> void:
	for pad in [false, true]:
		s.saves = {"long_night": {"at": 1}}
		m._title()
		root.gui_release_focus()
		await process_frame
		await _press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN, pad)
		var f = root.gui_get_focus_owner()
		yes("%s: down chooses the first" % ("pad" if pad else "keys"), f != null and f.text == "Continue story")
		root.gui_release_focus()
		await _press(KEY_ENTER, JOY_BUTTON_A, pad)
		yes("  Enter or A goes on with the story", m.state == m.PLAY and m.mode == n and n.at == 1)
	m._title()


func _press(key: Key, button: JoyButton, pad: bool) -> void:
	for down in [true, false]:
		var e: InputEvent
		if pad:
			e = InputEventJoypadButton.new()
			e.button_index = button
		else:
			e = InputEventKey.new()
			e.keycode = key
			e.physical_keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		for i in 3:
			await process_frame


func _practice() -> void:
	s.saves = {}
	s.passive = true
	m._title()
	m._start("practice")
	await step(0.5, false)
	yes("Practice in peace: all six at their posts, none of the missions' own among them, nobody hunts", m.vampires.all(func(v): return not v.alive() and not v.model.visible if not m.mode._posts.has(v) else v.alive() and not v.told.is_valid() and v.stance == "" and v.armed == null and v.global_position.distance_to(v.home) < 0.5) and not m.mode.pack.on)
	check("  and they are", m.mode._posts.size(), 6, 6)
	m._title()
	s.passive = false
	m._start("practice")
	await step(1.0, false)
	yes("Practice: its first two, bites and all", m.mode.out.size() == 2 and m.mode.pack.on and m.mode.pack.bites and not m.mode.out.any(func(v): return v.told.is_valid()))
	s.passive = true
	m._title()
