extends "res://tests/hunt_checks.gd"
## His rage (rage.gd), without a screen, at 60 and at 30 frames a second: it builds from blood and ebbs, breaks out when it
## may and only then, is as strong as it should be and no stronger, ends, and nothing of it is left after a death, a new try,
## the menu or a scene; time always goes at its own speed again.
##   godot --headless --fixed-fps 2000 --path game -s res://tests/rage_checks.gd [-- --only=NAME[,NAME] --rate=60]
##   ... -- --compare=24     the scripted players of hunt_checks.gd with and without it, so many fights each

const Rage = preload("res://scripts/rage.gd")
const Swings = preload("res://scripts/swings.gd")

var r: Rage
var broke: Array = [] # when
var ended: Array = []


func _run() -> void:
	root.get_node("Settings").passive = false
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 8:
		await process_frame
	m.traffic.held = true
	h = m.hero
	r = h.rage
	pack = m.mode.pack
	h.hurt.connect(func(d, _f, how): blows.append([clock, d, how]))
	r.broke.connect(func(): broke.append(clock))
	r.over.connect(func(): ended.append(clock))
	var only := []
	var rates := [60, 30]
	var many := 0
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--only="):
			only = q.trim_prefix("--only=").split(",")
		elif q.begins_with("--rate="):
			rates = [int(q.trim_prefix("--rate="))]
		elif q.begins_with("--compare="):
			many = int(q.trim_prefix("--compare="))
	if many > 0:
		dt = 1.0 / rates[0]
		await _compare(many)
		quit()
		return
	for rate in rates:
		dt = 1.0 / rate
		print("\n-- at %d frames a second" % rate)
		for n in ["_builds", "_waits", "_course", "_weapons", "_bounds", "_scratches", "_held_fast", "_fears", "_resets", "_slows", "_human", "_stains"]:
			if only.is_empty() or n.trim_prefix("_") in only:
				print(" ", n.trim_prefix("_"))
				await call(n)
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d CHECKS FAILED" % bad))
	quit(1 if bad > 0 else 0)


## Him and these, as in hunt_checks; `still`: they stand there and do nothing.
func _there(who: Array, health := 200.0) -> Array:
	var got: Array = await stage(OPEN, PI, who)
	broke.clear()
	ended.clear()
	for v in got:
		v.health_max = health
		v.health = health
	return got


func _calm(got: Array) -> void: # (nobody strikes: only his part is looked at)
	pack.most = 0
	for v in got:
		v.mind.cool = 999.0


func _cut(v: Node3D, damage: float) -> void:
	v.hurt(damage, false, v.chest_at(), Vector3.RIGHT, h.global_position)


func _builds() -> void:
	var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.6), 0.0, true], ["waitress", OPEN + Vector3(0, 0, -30), 0.0, true]])
	_calm(got)
	_cut(got[0], 10.0)
	var small: float = r.anger
	check("a cut fills some of it", small, 0.04, 0.15)
	_cut(got[0], 30.0)
	check("  and a big one more", (r.anger - small) / small, 2.5, 3.5, "times as much")
	var was: float = r.anger
	_cut(got[1], 30.0)
	check("  one far down the street nothing", r.anger - was, 0.0, 0.0)
	check("  their blood is on him", r.gore, 0.05, 1.0)
	for v in got:
		v.leave()
	await step(12.0)
	check("left alone it ebbs", was - r.anger, 0.05, 0.25)
	got = await _there([["driver", OPEN + Vector3(0, 0, -1.6), 0.0, true]])
	got[0].health = 12.0
	_cut(got[0], 40.0)
	check("the last of him counts for more, and only what he had left", r.anger, Rage.PER_KILL + 0.05, Rage.PER_KILL + 0.13)


func _waits() -> void:
	# the first single fight: the bus driver's health
	var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.6), 0.0, true]], 44.0)
	r.human = true
	for i in 5:
		_cut(got[0], 10.0)
		await step(0.6)
	check("one alone does not bring it out", broke.size(), 0, 0)
	check("  nor fill it", r.anger, 0.2, 0.9)
	# full, but the last of them has one breath left
	got = await _there([["driver", OPEN + Vector3(0, 0, -2.0), 0.0, true]], 9.0)
	_calm(got)
	r.anger = 1.0
	await step(4.0)
	check("not for one who is all but dead", broke.size(), 0, 0)
	# nobody there
	got[0].leave()
	r.anger = 1.0
	await step(4.0)
	check("not without anybody", broke.size(), 0, 0)
	# a scene
	got = await _there([["driver", OPEN + Vector3(0, 0, -2.0), 0.0, true]])
	_calm(got)
	var real: Callable = r.hush
	r.hush = func(): return true
	r.anger = 1.0
	await step(4.0)
	check("not in a scene", broke.size(), 0, 0)
	_cut(got[0], 30.0)
	check("  where blood does nothing either", r.anger, 1.0, 1.0)
	r.hush = real
	await step(2.2)
	check("  but once it is over", broke.size(), 1, 1)
	r.hush = func(): return true
	await step(0.1)
	check("and a scene ends it", r.state, Rage.CALM, Rage.CALM)
	r.hush = real
	# in the air
	got = await _there([["driver", OPEN + Vector3(0, 0, -2.0), 0.0, true]])
	_calm(got)
	r.anger = 1.0
	await step(1.1)
	h.jump_down()
	var high := 0
	for i in int(0.5 / dt):
		await step(dt)
		high += 1 if r.breaking() and h.leap.air else 0
	check("not while his feet are off the ground", high, 0, 0)


func _course() -> void:
	var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.8), 0.0, true], ["waitress", OPEN + Vector3(1.6, 0, -2.6), 0.0, true]], 400.0)
	_calm(got)
	var from: Vector3 = got[0].global_position
	r.anger = 1.0
	await step(0.2)
	check("full, it gives a warning", r.state, Rage.COMING, Rage.COMING)
	await step(3.0, Callable(), func(): return r.breaking())
	check("  of about a second", clock, 1.2, 1.7, "s")
	check("then it breaks out, and nothing touches him", 1.0 if h.safe() else 0.0, 1, 1)
	await step(3.0, Callable(), func(): return r.on())
	var at := clock
	check("the nearest is driven back a step", got[0].global_position.distance_to(from), 0.35, 1.8, "m")
	check("he may move again soon", at - broke[0], 0.6, 1.1, "s")
	check("he is faster", r.fast(), 1.15, 1.35)
	await step(20.0, Callable(), func(): return not r.on())
	check("it lasts", clock - at, 8.5, 9.6, "s")
	check("then it is used up", r.anger, 0, 0)
	await step(4.0)
	check("and gone from the picture", r.look, 0, 0)
	check("  he is as he was", r.fast(), 1, 1)
	check("  his mouth is shut", h.anim.gape, 0, 0)
	_cut(got[0], 40.0)
	check("tired, blood does half as much", r.anger, 40.0 * Rage.PER_DAMAGE * 0.49, 40.0 * Rage.PER_DAMAGE * 0.51)
	# the ones he kills keep it going, but not for ever
	got = await _there([["driver", OPEN + Vector3(0, 0, -1.8), 0.0, true], ["waitress", OPEN + Vector3(1.6, 0, -2.6), 0.0, true], ["driver", OPEN + Vector3(-1.6, 0, -2.6), 0.0, true], ["waitress", OPEN + Vector3(-2.6, 0, -1.6), 0.0, true], ["waitress", OPEN + Vector3(2.6, 0, -1.6), 0.0, true]])
	_calm(got)
	r.anger = 1.0
	await step(4.0, Callable(), func(): return r.on())
	var left: float = r.left
	for i in 4:
		_cut(got[i], 999.0)
	check("those he kills keep it going", r.left - left, 3.0, Rage.MORE + 0.001, "s")


## Every weapon he has works in it.
func _weapons() -> void:
	for w in ["quick", "heavy", "kick", "gun", "jump", "lunge", "finish"]:
		var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.5), 0.0, true]], 900.0)
		var v: Node3D = got[0]
		_calm(got)
		r.state = Rage.RAGE
		r.left = 9.0
		if w == "gun":
			h.pistol.rounds = 5
		if w == "lunge": # (one who is out of an ordinary cut's reach)
			v.global_position = OPEN + Vector3(0, 0, -4.7)
		await step(0.1)
		if w == "finish":
			v._act("ref_kneel", Vampire.KNEEL, v.model.rotation.y, 1.0)
			await step(0.4)
		var was: float = v.health
		match w:
			"quick", "lunge", "finish":
				h.attack_down()
				h.attack_up()
			"heavy": h.attack_down()
			"kick": h.kick_down()
			"gun":
				h.gun_down()
				h.gun_up()
			"jump": h.jump_down()
		await step(0.36)
		if w == "heavy":
			h.attack_up()
		if w == "jump":
			h.attack_down()
			h.attack_up()
		await step(1.0)
		check("%s finds him" % w, was - maxf(v.health, 0.0), 5.0, 900.0, "health")
	# the row
	var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.5), 0.0, true]], 900.0)
	_calm(got)
	r.state = Rage.RAGE
	r.left = 9.0
	var seen := {}
	await step(1.3, func():
		if h._queue.is_empty():
			h.attack_down()
			h.attack_up()
		seen[h.swing] = true)
	check("three moves of its own", Swings.FURY.filter(func(n): return seen.has(n)).size(), 3, 3)


func _bounds() -> void:
	var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.5), 0.0, true]], 5000.0)
	_calm(got)
	h.health = 40.0
	r.anger = 1.0
	await step(4.0, Callable(), func(): return r.on())
	var most := 0.0
	var was: float = got[0].health
	var from := was
	var began := clock
	var tap := func():
		if h._queue.is_empty():
			h.attack_down()
			h.attack_up()
	while r.on():
		await step(dt, tap)
		most = maxf(most, was - got[0].health)
		was = got[0].health
	check("one blow at the most", most, 15.0, 45.0, "health")
	check("all he can do in one rage, cutting without a pause", (from - was) / (clock - began), 20.0, 65.0, "a second")
	check("what it gives back in all", h.health - 40.0, 15.0, Rage.BACK_MOST[0], "health")
	check("  and he is never more than whole", h.health, 0.0, h.HEALTH)
	h.health = 99.5
	r.state = Rage.RAGE
	r.left = 5.0
	r.gave = 0.0
	r.fed(60.0)
	check("  not even by a hair", h.health, 100.0, 100.0)
	check("a Doorman feels less of it", r.hard(true), 1.1, 1.2)
	# and does not lose his head
	got = await _there([["doorman", OPEN + Vector3(0, 0, -1.6), 0.0, true]], 160.0)
	_calm(got)
	r.state = Rage.RAGE
	r.left = 9.0
	_cut(got[0], 100.0)
	check("  and keeps his head", 1.0 if got[0].alive() else 0.0, 1, 1)
	var heads := 0
	for i in 30:
		got = await _there([["driver", OPEN + Vector3(0, 0, -1.5), 0.0, true]], 10.0)
		r.state = Rage.RAGE
		r.left = 9.0
		_cut(got[0], 20.0)
		heads += 1 if got[0]._head != null else 0
	check("others lose theirs to it, of thirty", heads, 9, 27)


func _scratches() -> void:
	var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.5), 0.0, true]])
	r.state = Rage.RAGE
	r.left = 9.0
	h.struck_by(16.0, got[0].global_position, "claw")
	check("a claw costs him something", h.HEALTH - h.health, 9.0, 13.0, "health")
	check("  and does not stop him", h.state, Hero.MOVE, Hero.MOVE)
	h.safe_t = 0.0
	h.struck_by(22.0, got[0].global_position, "pipe")
	check("a pipe does", h.state, Hero.HURT, Hero.HURT)
	h.safe_t = 0.0
	h.health = 5.0
	h.struck_by(16.0, got[0].global_position, "claw")
	check("and he can die in it", h.state, Hero.DEAD, Hero.DEAD)
	await step(0.2)
	check("  which ends it", r.state, Rage.CALM, Rage.CALM)


func _held_fast() -> void:
	var got: Array = await _there([["waitress", OPEN + Vector3(0, 0, -0.9), 0.0, true]])
	_calm(got)
	r.anger = 1.0
	h.seized(got[0])
	await step(1.5)
	check("while one has him it does not break out", broke.size(), 0, 0)
	for i in 5:
		h._tapped()
	await step(1.0)
	check("tearing loose, it does", broke.size(), 1, 1)


func _fears() -> void:
	var kept := 0
	var bold := 0
	seed(3)
	for i in 8:
		var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -2.4), 0.0, true], ["waitress", OPEN + Vector3(1.8, 0, -2.4), 0.0, true], ["driver", OPEN + Vector3(-1.8, 0, -2.4), 0.0, true]])
		pack.most = 2
		r.anger = 1.0
		await step(4.0, Callable(), func(): return r.on())
		var n: int = got.filter(func(v): return v.mind.fear > 0.0).size()
		kept += n
		bold += 1 if n < 3 else 0
		if i == 0:
			await step(6.0)
			check("they still strike at him", blows.size(), 1, 9)
	check("some hang back from it, of 24", kept, 6, 18)
	check("but never all of them", bold, 8, 8)


func _resets() -> void:
	for how in ["dies", "tries again", "goes to the menu", "starts the story"]:
		var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.8), 0.0, true]])
		_calm(got)
		r.anger = 1.0
		await step(4.0, Callable(), func(): return r.breaking())
		m._process(dt)
		match how:
			"dies":
				h.health = 1.0
				h._die()
				await step(1.5)
			"tries again": m._retry()
			"goes to the menu": m._title()
			"starts the story": m._start("long_night", true)
		await step(0.05)
		for i in 60:
			m._process(dt)
		check("he %s: it is gone" % how, r.state + r.anger, 0, 0)
		check("  from the picture", r.look + maxf(m._fury, 0.0) + m.hero_hud.rage, 0, 0)
		check("  time goes on as always", Engine.time_scale, 1, 1)
		if how != "dies":
			check("  and he is clean", r.gore, 0, 0)
	m._title()


func _slows() -> void:
	var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.8), 0.0, true]])
	_calm(got)
	r.anger = 1.0
	var least := 1.0
	var slow := 0.0
	for i in int(4.0 / dt):
		await step(dt)
		m._process(dt)
		least = minf(least, Engine.time_scale)
		slow += dt / Engine.time_scale - dt
		if r.on():
			break
	m._process(dt)
	check("time is slow round the roar", least, 0.3, 0.6)
	check("  for a moment", slow, 0.3, 1.2, "s longer")
	check("  and then as ever", Engine.time_scale, 1, 1)
	r.state = Rage.BREAK
	r.t = 0.3
	m._process(dt)
	m._pause()
	m._process(dt)
	check("the menu does not wait for it", Engine.time_scale, 1, 1)
	m._resume()
	await step(3.0)
	m._process(dt)
	check("  and after it it goes on", Engine.time_scale, 1, 1)


func _human() -> void:
	m._start("long_night", true)
	check("in the story he is human", 1.0 if r.human else 0.0, 1, 1)
	r.look = 1.0
	r.state = Rage.RAGE
	check("  his eyes do not burn", r.eyes(), 0, 0)
	m._rage(dt)
	check("  nor his veins", m._burns, 0, 0)
	check("  and he is a little less strong", r.hard(), 1.1, 1.0 + Rage.HARD[0] - 0.05)
	m._title()
	m._start("practice")
	check("in Practice he is what he is now", 1.0 if r.human else 0.0, 0, 0)
	# the three at the laundry, with what they have there
	var out := 0
	var most := 0
	skill = 0.8
	for i in 8:
		seed(100 + i)
		var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -5), 0.0, true], ["waitress", OPEN + Vector3(1.6, 0, -5.4), 0.0, true], ["driver", OPEN + Vector3(-1.6, 0, -6), 0.0, true]], 38.0)
		got[2].health = 44.0
		r.human = true
		await step(60.0, _simple, func(): return h.dead() or got.all(func(v): return not v.alive()))
		out += 1 if broke.size() > 0 else 0
		most = maxi(most, broke.size())
	check("three foes bring it out nearly every time", out, 6, 8, "of 8")
	check("  and never twice", most, 1, 1)
	skill = 1.0
	m._title()


func _stains() -> void:
	var got: Array = await _there([["driver", OPEN + Vector3(0, 0, -1.8), 0.0, true]], 5000.0)
	var e: Node = m.effects
	for i in 200:
		e.bleed(got[0].chest_at(), Vector3.RIGHT, 1.0, i % 5 == 0)
	check("blood on the ground is one thing to draw", e.stains.multimesh.visible_instance_count, 1, e.STAINS)
	e.clear()
	check("  and can be wiped away", e.stains.multimesh.visible_instance_count, 0, 0)


## The same players, the same fights, with and without it.
func _compare(many: int) -> void:
	var real: Callable = r.hush
	for who in [["simple", 0, 1.0, true], ["simple", 1, 1.0, true], ["simple", 2, 0.6, true], ["simple", 3, 0.6, true], ["simple", 4, 0.6, true], ["simple", 5, 0.6, true], ["masher", 1, 0.0, true], ["careless", 0, 0.0, false], ["careless", 1, 0.0, false]]:
		for has in [false, true]:
			r.hush = real if has else func(): return true
			skill = who[2]
			careful = who[3]
			var won := 0
			var left := 0.0
			var secs := 0.0
			var hits := 0
			var raged := 0
			for s in many:
				broke.clear()
				var got: Array = await _play_group(who[1], _simple, 240.0, 500 + s)
				won += 1 if got[0] else 0
				left += got[2] / many
				secs += got[1] / many
				hits += got[3]
				raged += broke.size()
			print("%-9s group %d  %s   won %2d of %d, health left %3.0f, %3.0f s, struck %.1f times, raged %.2f times" % [who[0], who[1] + 1, "WITH   " if has else "without", won, many, left, secs, float(hits) / many, float(raged) / many])
	r.hush = real
