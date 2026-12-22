extends SceneTree
## The Lantern without a screen: played from its first word to its last by a scripted player, every scene watched to
## its end and left at any moment, died in at every checkpoint, left and gone on with, and the rooms themselves.
##   godot --headless --fixed-fps 2000 --path game -s res://tests/club_checks.gd [-- --only=NAME[,NAME] --rate=60]
## Exits 1 if anything is off.

const Player = preload("res://tests/story_player.gd")
const Street = preload("res://scripts/street.gd")
const Plan = preload("res://scripts/club_plan.gd")

var bad := 0
var m: Node
var h: Node
var n: Node # the mission
var s: Node # Settings
var p: RefCounted
var dt := 1.0 / 30.0
var clock := 0.0
var seen := {} # rooms he has been in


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
	s.passive = true
	s.phone_mode = true
	s.saves = {}
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 8:
		await process_frame
	h = m.hero
	n = m.modes.lantern
	m.set_process(false)
	h.set_process(false)
	m.traffic.set_process(false)
	for v in m.vampires:
		v.set_process(false)
	var only := []
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--only="):
			only = q.trim_prefix("--only=").split(",")
		elif q.begins_with("--rate="):
			dt = 1.0 / int(q.trim_prefix("--rate="))
	for t in ["_whole", "_looks", "_scenes", "_dies", "_leaves", "_rooms", "_lifts", "_switches", "_on", "_words", "_camera"]:
		if only.is_empty() or t.trim_prefix("_") in only:
			print(" ", t.trim_prefix("_"))
			await call(t)
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d CHECKS FAILED" % bad))
	quit(1 if bad > 0 else 0)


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
			m.mode.hud._process(dt) if m.mode != m.modes.practice else null
		if m.inside:
			seen[m.club.room_of(h.global_position)] = true
		clock += dt
		if stop.is_valid() and stop.call():
			return


func from(at: int, seed_ := 1) -> void:
	seed(seed_)
	s.saves = {"lantern": {"at": at, "going": true}}
	m._title()
	m._start("lantern", at == 0)
	p = Player.new(m)
	clock = 0.0
	n.lines.said.clear()


func over() -> bool:
	return m.state == m.TITLE


## Whatever is on, he, the picture and the others are where they belong.
func sound_() -> String:
	var w := ""
	if n.scene and not n.cinema.on and n.beat != "card" and n.hud.board.is_empty() and n.hud.note.is_empty():
		w += " a scene nobody plays;"
	if not n.scene:
		if n.cinema.on: w += " a film goes on behind play;"
		if not h.model.visible: w += " he is not to be seen;"
		if h.looks_to != null or h.anim.say != 0.0: w += " he is still acting;"
		if n.hud.dark > 0.99 and n.beat != "hall" and not (n.beat == "cellar" and n._t < 1.0): w += " dark (%s, %.1f s);" % [n.beat, n._t]
		if m.inside and n.pack.way.solid(h.global_position) and n.pack.way.room_near(h.global_position).distance_to(h.global_position) > 0.7: w += " he stands in something;"
		if m.inside and m.club.room_of(h.global_position) == "": w += " he is outside the rooms, at %s;" % h.global_position
		for v in n.out:
			if v.alive() and (v.say >= 0.0 or not v.hand.is_empty() and v != n.doorman) and v != n.ruth: w += " %s is still acting;" % v.name
	if m.inside != (h.global_position.z > 200.0): w += " he is not where the club is;"
	if m.inside == m.street.visible: w += " street and club;"
	return w


# ----------------------------------------------------------------
## Start to end, several players; the scenes are watched.
func _whole() -> void:
	var won := 0
	var times: Array = []
	var died := 0
	var been := {} # by any of them: one in two looks at everything
	for i in 5:
		seed(40 + i)
		s.saves = {}
		m._title()
		m._start("lantern", true)
		p = Player.new(m)
		p.skill = 0.55
		p.curious = i % 2 == 1
		p.pace = 0.6 if i % 2 == 0 else 1.0
		clock = 0.0
		seen = {}
		n.lines.said.clear()
		var marks := []
		var was := 0
		var deaths := 0
		var wrong := ""
		while clock < 1500.0 and not over():
			await step(10.0, true, func(): return over() or m.state == m.OVER or n.at != was)
			wrong += sound_() if not over() and not h.dead() else ""
			if n.at != was:
				was = n.at
				marks.append("%d at %.0f s (%.0f)" % [n.at, clock, h.health])
			if m.state == m.OVER:
				deaths += 1
				m._retry()
		won += 1 if over() and s.saves.get("lantern", {}).get("done", false) else 0
		died += deaths
		been.merge(seen)
		times.append(clock)
		print("      player %d: %.0f s, died %d times, %s, rooms %s%s" % [i, clock, deaths, ", ".join(marks), ", ".join(seen.keys()), wrong])
		if not over():
			print("      stuck: beat %s, at %s, goal %s, out %s" % [n.beat, h.global_position, n.hud.goal, n.out.map(func(v): return [v.name, v.alive(), v.global_position])])
		yes("  nothing out of place on the way", wrong == "")
		if i == 0:
			for l in n.lines.said:
				print("          %s: %s" % l)
	check("played from start to end", won, 5, 5, "of 5")
	check("  the quickest took", times.min(), 240, 1200, "s")
	check("  the slowest took", times.max(), 240, 1200, "s")
	check("  deaths in all five", died, 0, 10)
	for r in ROOMS_SEEN:
		yes("  the %s was walked through" % r, been.has(r))


const ROOMS_SEEN := ["hall", "floor", "corridor", "kitchen", "dressing", "office", "cellar"]


## Someone who looks at everything, from the corridor on.
func _looks() -> void:
	await from(7)
	p.curious = true
	seen = {}
	await step(400.0, true, func(): return n.at == 11)
	check("looks at everything behind the staff door and below, and gets on", n.at, 11, 11)
	if n.at < 11:
		print("      he is at %s, spots %s" % [h.global_position, n.spots.map(func(q): return [q.word, q.at])])
	yes("  the dressing room and the cold room too", seen.has("dressing") and n._saw.has("behind") and n._saw.has("tin") and n._saw.has("tin2"))


## Every scene: left at once, at each second of it, and seen to its end; the same comes after it.
func _scenes() -> void:
	for q in FILMS:
		var after := ""
		for when in [0.0, 0.7, 3.0, 8.0, 15.0, 23.0, 31.0, 999.0]:
			await _to_film(q)
			if not n.cinema.on:
				yes("%s begins" % q[0], false)
				break
			var t := 0.0
			while t < when and n.cinema.on and t < 120.0:
				await step(0.2, false)
				t += 0.2
			if when > 900.0:
				check("%s, seen to its end" % q[0], t, q[2], q[3], "s")
			elif n.cinema.on:
				n.skip()
			elif when < 900.0:
				continue
			await step(0.4, false)
			var w := sound_()
			var now := "%s %d %s %s" % [n.beat, n.at, n.hud.goal, "scene" if n.scene else "play"]
			if after == "":
				after = now
				print("      after %s: %s" % [q[0], now])
			if w != "" or now != after:
				yes("%s, left after %.1f s: %s %s" % [q[0], when, now, w], false)
			for v in n.out:
				if v.alive() and v.told.is_valid() and v.told != Callable(n, "_at_work"):
					yes("%s is his own again" % v.name, false)
		yes("%s: whenever it is left, the same comes after it" % q[0], true)


## name, how to get there, how long it lasts
const FILMS := [["what has been", "so far", 12.0, 32.0], ["the Doorman's talk", "door", 18.0, 40.0], ["every head turns", "floor", 40.0, 80.0],
	["the staff door", 5, 1.5, 6.0, "_staff_door"], ["someone behind him", 7, 3.0, 12.0, "_behind_him"], ["the cold room opens", 7, 6.0, 16.0, "_cold_opens"], ["the lift up", 9, 3.0, 10.0, "_lift_up"],
	["the telephone", 9, 15.0, 32.0, "_the_key", "_office"], ["the lift down", 9, 3.0, 10.0, "_lift_down", "_office"], ["Ruth, and Vesper", 10, 20.0, 50.0, "_found"], ["Vesper's last words", 11, 12.0, 32.0, "_her_last"], ["the end", 12, 25.0, 55.0, "_last_film"]]


func _to_film(q: Array) -> void:
	if q.size() > 4:
		await from(q[1])
		await step(0.5, false)
		if q.size() > 5:
			n.call(q[5])
			await step(1.5, false)
		n.call(q[4])
		await step(0.1, false)
		return
	match q[1]:
		"so far":
			await from(0)
		"door":
			await from(0)
			n.skip()
			h.place(m.street.club_door.pos + m.street.club_door.normal * 6.5, 0.0)
			await step(1.0, false, func(): return n.cinema.on)
		"floor":
			await from(2)
			await step(0.5, false)
			n._open_floor()


func _dies() -> void:
	for at in range(0, n.POINTS + 1):
		await from(at)
		await step(0.3, false)
		if n.scene:
			n.skip()
		await step(1.5)
		if n.scene:
			n.skip()
		var was: int = n.at
		h.struck_by(300.0, h.global_position + Vector3(1, 0, 0), "claw")
		await step(6.0, true, func(): return m.state == m.OVER)
		m._retry()
		await step(0.3, false)
		yes("dead at checkpoint %d: up again there, whole, no scene again" % was, m.state == m.PLAY and h.health == h.HEALTH and n.at == was and h.global_position.distance_to(n.START) < 1.2 and not n.scene and sound_() == "")


func _leaves() -> void:
	for at in range(0, n.POINTS + 1):
		for secs in [0.1, 5.0, 14.0]:
			await from(at)
			await step(secs)
			if m.state == m.PLAY:
				m._pause()
				m._title()
			await step(0.4, false)
			if n.scene or n.hud.visible or n.lines.busy() or m.inside or not m.street.visible or m.club != null and m.club.visible or m.touch.use != "" or not h.model.visible or n.cinema.on:
				yes("left at checkpoint %d after %.1f s: something is left over" % [at, secs], false)
	yes("left for the menu again and again: the street is back and nothing of the club is left", over())
	m._start("practice")
	await step(1.0, false)
	yes("  and Practice is as it was", m.street.visible and m.modes.practice.pack.way == m._street_way and m.vampires.all(func(v): return not v.apart))
	m._title()


## Every room can be walked to from every other, and every mark is a place to stand.
func _rooms() -> void:
	await from(2)
	await step(0.5, false)
	var c: Node = m.club
	for d in c.doors:
		if not c.doors[d].kind in ["lift"]:
			c.door(d, 1.0, 0.0)
	for pair in [["hall", "start", "floor", "stage"], ["floor", "floor_in", "corridor", "lift_down"], ["corridor", "corridor_in", "dressing", "vanity"], ["corridor", "corridor_in", "kitchen", "board"], ["kitchen", "board", "kitchen", "cold_in"], ["cellar", "cellar_in", "cellar", "gate"], ["office", "office_in", "office", "desk"]]:
		var a: Vector3 = c.mark(pair[0], pair[1])
		var b: Vector3 = c.mark(pair[2], pair[3])
		var w: PackedVector3Array = c.way.path(a, b)
		yes("a way from %s to %s" % [pair[1], pair[3]], w[-1].distance_to(b) < 1.0)
		h.place(a, 0.0)
		p.goal = b
		p.still = false
		await step(40.0, true, func(): return h.global_position.distance_to(b) < 1.1)
		check("  walked", h.global_position.distance_to(b), 0.0, 1.15, "m short of it")
	p.goal = null
	m._title()


## An open lift is no way out of the building.
func _lifts() -> void:
	for q in [[9, "lift", Vector3(-12.85, 0, 312.0), Vector3(-12.85, 0, 308.0)], [9, "lift_office", Vector3(23.4, 0, 306.7), Vector3(27.5, 0, 306.7)], [10, "lift_cellar", Vector3(21.5, 0, 319.0), Vector3(21.5, 0, 314.0)]]:
		await from(q[0])
		await step(0.3, false)
		m.club.door(q[1], 1.0, 0.0)
		h.place(q[2], atan2(q[3].x - q[2].x, q[3].z - q[2].z))
		m.cam.snap_behind(h.heading)
		await step(0.1, false)
		for i in int(3.0 / dt):
			m.touch.stick = Vector2(0, 1)
			await step(dt * 1.01, false)
		m.touch.stick = Vector2.ZERO
		check("%s: how far he gets into it, to %s" % [q[1], h.global_position], h.global_position.distance_to(q[2]), 0.3, 1.7, "m")
	m._title()


## The switch board under a thumb: too much puts it out, the right two open the cold room, and he can leave it.
func _switches() -> void:
	await from(7)
	await step(0.3, false)
	n._board()
	await step(0.3, false)
	await _thumb(0)
	yes("the lift on top of the rest: it goes out", not n.hud.board.on.has(true))
	await step(1.5, false)
	yes("  and comes back as it was", n.hud.board.on == [false, true, false, true])
	await _thumb(4)
	await step(0.2, false)
	yes("Leave it: he is back in the kitchen", not n.scene and n.at == 7 and sound_() == "")
	n._board()
	await step(0.2, false)
	for i in [1, 3, 0]:
		await _thumb(i)
	await step(2.0, false)
	yes("the freezer and the stage off, the lift on: the cold room opens", n.cinema.on)
	n.skip()
	await step(0.3, false)
	check("  and they come", n.at, 8, 8)
	m._title()


func _thumb(i: int) -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.position = n.hud._switch(i).get_center()
	n.hud._input(e)
	await step(0.2, false)


## Part 1 goes straight on into part 2, and the menu knows where he is.
func _on() -> void:
	seed(3)
	s.saves = {"long_night": {"at": 3}}
	m._title()
	m._start("long_night", false)
	p = Player.new(m)
	await step(120.0, true, func(): return m.mode == n)
	yes("June's door, and on into The Lantern without the menu", m.mode == n and m.state == m.PLAY and not n.scene and n.at == 0)
	await step(0.5, false)
	yes("  what has been is not told to one who was there", sound_() == "" and h.global_position.distance_to(n.START) < 1.0)
	m._title()
	m.menu.show_page("main")
	var words: Array = m.menu.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion()).map(func(b): return b.text)
	yes("  the menu offers to go on, and the chapters", "Continue story" in words and "Chapters" in words)
	m._story(false)
	yes("  and goes on there", m.mode == n)
	m._title()
	m.menu.show_page("chapters")
	for b in m.menu.find_children("*", "Button", true, false):
		if b.text.contains("The Lantern") and not b.is_queued_for_deletion():
			b.pressed.emit()
	yes("the chapter picked from the menu begins with what has been", m.mode == n and n.scene and n.at == 0)
	m._title()


## Every line short enough for the smallest phone, and long enough on it.
func _words() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/lantern.gd") + FileAccess.get_file_as_string("res://scripts/long_night.gd")
	var r := RegEx.create_from_string("\\[\"([A-Z]+)\", \"((?:[^\"\\\\]|\\\\.)*)\"")
	var rows := 0
	var least := 9.0
	var count := 0
	m._start("lantern", true)
	n.hud.size = Vector2(1280, 591)
	n.hud.phone = true
	s.subtitle_size = 2
	for q in r.search_all(src):
		count += 1
		n.lines.who = q.get_string(1)
		n.lines.text = q.get_string(2)
		n.scene = false
		n.hud.scene = false
		rows = maxi(rows, n.hud.subtitle_rows().size())
		least = minf(least, n.lines.time_for(n.lines.text) / (n.lines.text.split(" ").size() / 3.2 + 0.5))
	s.subtitle_size = 0
	n.lines.hush()
	check("lines in both chapters", count, 100, 400)
	check("  most rows, smallest phone, largest letters", rows, 1, 4)
	check("  the shortest time against what it takes to read", least, 1.0, 9.0)
	n.hud.size = Vector2(1280, 720)
	m.touch.size = Vector2(1280, 720)
	m.touch.bandages = 2
	m.touch.use = "Open"
	var b: Dictionary = m.touch.buttons()
	var near := 99.0
	for k in b:
		if k != "use":
			near = minf(near, (b[k][0] as Vector2).distance_to(b.use[0]) - b[k][1] - b.use[1])
	check("USE is clear of the other buttons", near, 4, 900, "px")
	m._title()


## Indoors the picture keeps its distance, and stays inside the walls.
func _camera() -> void:
	await from(2)
	await step(0.5, false)
	var c: Node = m.club
	for d in c.doors:
		if not c.doors[d].kind in ["lift", "gate"] and d != "street": # (that one is shut behind him for good)
			c.door(d, 1.0, 0.0)
	for q in [["hall", "start", "hall_out"], ["floor", "floor_in", "stage"], ["corridor", "corridor_in", "lift_down"], ["kitchen", "kitchen_in", "cold"], ["dressing", "dressing_door", "vanity"], ["office", "office_in", "desk"], ["cellar", "cellar_in", "cellar_mid"]]:
		var a: Vector3 = c.mark("corridor" if q[1] == "dressing_door" else q[0], q[1])
		var b: Vector3 = c.mark(q[0], q[2])
		h.place(a, atan2(b.x - a.x, b.z - a.z))
		m.cam.snap_behind(h.heading)
		p.goal = b
		p.still = false
		p.peace = true
		var arm := 0.0
		var many := 0
		var out := 0
		for i in int(7.0 / dt):
			await step(dt * 1.01)
			arm += m.cam.arm
			many += 1
			var e: Vector3 = m.cam.global_position
			if c.room_of(e) == "" and not Rect2(19, 337, 5, 20).has_point(Vector2(e.x, e.z)):
				out += 1
			if h.global_position.distance_to(b) < 1.0:
				break
		check("%s: the picture stands back, on the average" % q[0], arm / many, 1.5, 4.0, "m")
		check("  frames outside the walls", out, 0, 0)
	m._title()
