extends SceneTree
## The vampires hunting, without a screen, at 60 and at 30 frames a second: they wake, come, take turns, strike, are
## stopped and escaped; he is hurt, held, healed, dies and tries again; and whole fights by scripted players.
##   godot --headless --fixed-fps 2000 --path game -s res://tests/hunt_checks.gd [-- --only=NAME[,NAME] --rate=60]
## Exits 1 if anything is off.

const Vampire = preload("res://scripts/vampire.gd")
const Hero = preload("res://scripts/hero.gd")
const Street = preload("res://scripts/street.gd")

var bad := 0
var m: Node
var h: Hero
var pack: Node
var dt := 1.0 / 60.0
var clock := 0.0
var blows: Array = [] # [seconds, damage, how]
var winds: Array = [] # [seconds, who, how, was he seen]
var warns: Array = []
var most_at_once := 0
var closest := 9.0 # two living vampires on their feet
var into := 0.0 # the deepest one stood in something solid
var still := {} # vampire -> [place, seconds he has been there while he should be moving]
var stuck := 0.0 # the longest of those
var trace := false


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, got: float, lo: float, hi: float, unit := "") -> void:
	var ok := got >= lo - 0.0005 and got <= hi + 0.0005
	if not ok:
		bad += 1
	print("%s  %-66s %8.3f %s   (wanted %.3f to %.3f)" % ["ok  " if ok else "FAIL", what, got, unit, lo, hi])


func _run() -> void:
	root.get_node("Settings").passive = false
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 8:
		await process_frame
	m.traffic.held = true # (nobody drives, six stand in the road; for the rest see traffic_checks.gd)
	h = m.hero
	pack = m.mode.pack
	h.hurt.connect(func(d, _f, how): blows.append([clock, d, how]))
	pack.warned.connect(func(v): warns.append([clock, v]))
	for v in m.vampires:
		v.winding.connect(func(w, how): winds.append([clock, w, how, pack.seen(w)]))
	var only := []
	var rates := [60, 30]
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--only="):
			only = q.trim_prefix("--only=").split(",")
		elif q.begins_with("--rate="):
			rates = [int(q.trim_prefix("--rate="))]
		elif q == "--trace":
			trace = true
	for rate in rates:
		dt = 1.0 / rate
		print("\n-- at %d frames a second" % rate)
		for n in ["_wakes", "_ways", "_blows", "_escapes", "_stops", "_bites", "_turns", "_cars", "_heals", "_ends", "_peace", "_players"]:
			if only.is_empty() or n.trim_prefix("_") in only:
				print(" ", n.trim_prefix("_"))
				await call(n)
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d CHECKS FAILED" % bad))
	quit(1 if bad > 0 else 0)


func _hands_on() -> void:
	m.set_process(false)
	h.set_process(false)
	for v in m.vampires:
		v.set_process(false)


## Him somewhere, and these of them where told: [who, place, yaw, awake]. The rest are gone.
func stage(at: Vector3, yaw: float, who: Array) -> Array:
	m._play()
	_hands_on()
	h.place(at, yaw)
	h.stick = Vector2.ZERO
	h.sprint = false
	h.anim.sheath.mode = h.Sheath.HAND
	m.cam.snap_behind(yaw)
	h.cam_yaw = m.cam.yaw
	m.mode.out = []
	m.mode.quiet = 9999.0 # (no groups: only these)
	pack.reset()
	pack.on = true
	pack.most = 1
	pack.gap = 1.0
	pack.quick = 1.0
	pack.bites = true
	var got := []
	var left: Array = m.vampires.duplicate()
	for w in who:
		for v in left:
			if v.who == w[0]:
				left.erase(v)
				v.home = w[1]
				v.home_yaw = w[2]
				v.health_max = 150.0 if v.tough else 34.0
				v.returns = false
				v.reset()
				v.mind.awake = w[3]
				got.append(v)
				break
	for v in left:
		v.leave()
	for i in 3:
		await physics_frame
	_fresh()
	return got


func _fresh() -> void:
	clock = 0.0
	blows.clear()
	winds.clear()
	warns.clear()
	most_at_once = 0
	closest = 9.0
	into = 0.0
	still.clear()
	stuck = 0.0


func step(secs: float, player := Callable(), stop := Callable()) -> void:
	for i in int(round(secs / dt)):
		await physics_frame
		if player.is_valid():
			player.call()
		m.mode.tick(dt)
		h.cam_yaw = m.cam.yaw
		h._process(dt)
		for v in m.vampires:
			v._process(dt)
		m.cam.fight = true
		m.cam.update_view(dt)
		clock += dt
		_watch()
		if stop.is_valid() and stop.call():
			return


func _watch() -> void:
	var busy := 0
	var up: Array = m.vampires.filter(func(v): return v.alive() and v.standing())
	for v in up:
		if v.state == Vampire.ATTACK or v.state == Vampire.BITE:
			busy += 1
		if v.state == Vampire.STAND and v.mind.awake and not v.up:
			if pack.way.solid(v.global_position):
				into = maxf(into, v.global_position.distance_to(pack.way.room_near(v.global_position)))
		# far from him and going nowhere
		if v.mind.awake and v.state == Vampire.STAND and v.mind.away() > 4.2 and not h.dead():
			var s: Array = still.get(v, [v.global_position, 0.0])
			s[1] = s[1] + dt if s[0].distance_to(v.global_position) < 0.4 else 0.0
			if s[1] == 0.0:
				s[0] = v.global_position
			still[v] = s
			stuck = maxf(stuck, s[1])
		else:
			still.erase(v)
	most_at_once = maxi(most_at_once, busy)
	for i in up.size():
		for j in range(i + 1, up.size()):
			if up[i].state == Vampire.STAND and up[j].state == Vampire.STAND and absf(up[i].global_position.y - up[j].global_position.y) < 0.8:
				closest = minf(closest, up[i].global_position.distance_to(up[j].global_position))


const OPEN := Vector3(-1.0, 0, 38.0)


func _wakes() -> void:
	# behind his back at ten metres nobody notices
	var f: Array = await stage(OPEN, PI, [["driver", OPEN + Vector3(0, 0, -10), PI, false]])
	await step(6.0)
	check("ten metres behind his back: he knows nothing, awake", float(f[0].mind.awake), 0, 0)
	check("  and has not moved", f[0].global_position.distance_to(f[0].home), 0, 0.05, "m")
	f = await stage(OPEN, PI, [["waitress", OPEN + Vector3(0, 0, -10), 0.0, false]])
	await step(6.0, Callable(), func(): return f[0].mind.awake)
	check("in front of her: she sees him after", clock, 0.3, 1.6, "s")
	check("  and starts up", float(f[0].state == Vampire.WAKE), 1, 1)
	await step(6.0, Callable(), func(): return f[0].mind.away() < 2.8)
	check("  and is with him after", clock, 1.5, 5.5, "s")
	f = await stage(OPEN, PI, [["driver", OPEN + Vector3(0, 0, -16), PI, false], ["waitress", OPEN + Vector3(0, 0, -32), PI, false]])
	h.pistol.rounds = 10
	h.cam_yaw = m.cam.yaw
	m._shot(h.global_position + Vector3.UP * 1.4, h.global_position + Vector3(0, 1.4, -5), null, "", Vector3.ZERO)
	await step(1.6)
	check("a shot at 16 m wakes him", float(f[0].mind.awake), 1, 1)
	check("  at 32 m not her", float(f[1].mind.awake), 0, 0)
	f = await stage(OPEN, PI, [["driver", OPEN + Vector3(0, 0, -1.3), PI, false]])
	await step(1.2)
	check("right behind him he is felt", float(f[0].mind.awake), 1, 1)


## From everywhere to everywhere: round the cars, the bus, the corners.
func _ways() -> void:
	for r in [[Vector3(-10.9, 0, 12), Vector3(-4.5, 0, 12.5), "driver", "round the bus", 20.0], [Vector3(10.9, 0, 1), Vector3(5.0, 0, 1.5), "waitress", "round the truck", 14.0],
		[Vector3(20, 0, -16), Vector3(-6, 0, 6), "waitress", "from the side street", 20.0], [Vector3(11, 0, 20), Vector3(-10.8, 0, 47), "doorman", "the Doorman, right across", 40.0], [Vector3(-10.5, 0, -48), Vector3(-1, 0, -34), "driver", "between parked cars", 20.0]]:
		var f: Array = await stage(r[1], 0.0, [[r[2], r[0], 0.0, true]])
		await step(r[4], Callable(), func(): return f[0].mind.away() < 3.0)
		check("%s: he is there after" % r[3], clock, 0.5, r[4] - 0.1, "s")
		check("  longest at one spot on the way", stuck, 0, 1.2, "s")
	# all of them at once, the hero walking up and down the street
	seed(3)
	var f2: Array = await stage(Vector3(-1, 0, 30), PI, [["driver", Vector3(10.8, 0, 41), 0, true], ["waitress", Vector3(-10.8, 0, 24), 0, true], ["driver", Vector3(3, 0, 10), 0, true], ["waitress", Vector3(-5, 0, 45), 0, true], ["doorman", Vector3(11, 0, 20), 0, true]])
	pack.most = 0
	await step(45.0, func():
		var z := 26.0 + 18.0 * cos(clock * 0.13)
		var to := Vector3(sin(clock * 0.31) * 3.0 - 1.5, 0, z) - h.global_position
		h.stick = Vector2(to.x, -to.z).rotated(h.cam_yaw).limit_length(0.5) if to.length() > 0.3 else Vector2.ZERO)
	check("five of them after him up and down the street: longest stuck", stuck, 0, 1.6, "s")
	check("  two of them nearest to each other", closest, 0.55, 9, "m")
	check("  deepest inside a car or wall", into, 0, 0.45, "m")
	check("  all still near him", f2.map(func(v): return v.mind.away() if not v.tough else 0.0).max(), 0, 8, "m")
	h.stick = Vector2.ZERO


## Each blow finds one who stands there: when, how much.
func _blows() -> void:
	for r in [["driver", 16.0], ["waitress", 16.0], ["doorman", 30.0]]:
		seed(4)
		await stage(OPEN, PI, [[r[0], OPEN + Vector3(0, 0, -3.4), 0.0, true]])
		pack.bites = false
		await step(12.0, Callable(), func(): return not blows.is_empty())
		check("%s: his first blow lands after" % r[0], clock, 0.8, 7.0, "s")
		if blows.is_empty():
			continue
		check("  it costs", blows[0][1], r[1], r[1], "health")
		check("  and was seen coming for", blows[0][0] - winds[-1][0], 0.55 if r[0] != "doorman" else 0.95, 1.4, "s")
		check("  he is thrown off balance", float(h.state == Hero.HURT), 1, 1)
		var was := h.health
		h.struck_by(12.0, OPEN + Vector3(0, 0, -2), "claw")
		check("  and cannot be hurt again at once", was - h.health, 0, 0)
		h.stick = Vector2(1, 0)
		await step(1.2, Callable(), func(): return h.state == Hero.MOVE)
		check("  on his feet and walking again within", clock - blows[0][0], 0.2, 1.1, "s")
	# which side
	for r in [[Vector3(0, 0, -2), "ref_hurt_front"], [Vector3(0, 0, 2), "ref_hurt_back"], [Vector3(2, 0, 0), "ref_hurt_right"], [Vector3(-2, 0, 0), "ref_hurt_left"]]:
		await stage(OPEN, PI, [])
		h.struck_by(12.0, OPEN + r[0], "claw")
		check("struck from there: %s" % r[1], float(h._act == r[1]), 1, 1)


## A dash, or simply walking off, gets him out of each of them.
func _escapes() -> void:
	for who in ["driver", "waitress", "doorman"]:
		for how in ["dash back", "dash aside", "walk off"]:
			var hits := 0
			var many := 0
			for n in 4:
				seed(n)
				await stage(OPEN, PI, [[who, OPEN + Vector3(0, 0, -2.6), 0.0, true]])
				pack.bites = n % 2 == 1 and who != "doorman"
				await step(12.0, Callable(), func(): return not winds.is_empty())
				if winds.is_empty():
					continue
				many += 1
				# (how long a man takes to see it; who only runs must have been looking)
				await step((0.42 if who != "doorman" else 0.7) if how != "walk off" else (0.22 if who != "doorman" else 0.4))
				h.stick = {"dash back": Vector2.ZERO, "dash aside": Vector2(1, 0), "walk off": Vector2(0.6, -1).normalized()}[how]
				if how != "walk off":
					h.run_down()
					h.run_up()
				else:
					h.sprint = true
				await step(0.9)
				hits += 1 if not blows.is_empty() else 0
			check("%s winds up, he %s: struck" % [who, {"dash back": "dashes back", "dash aside": "dashes aside", "walk off": "runs off"}[how]], hits, 0, 1 if how == "walk off" else 0, "of %d" % many)


## A cut or a kick stops a fledgling's blow; only a heavy one the Doorman's.
func _stops() -> void:
	for r in [["driver", "cut", 1.0], ["waitress", "kick", 1.0], ["doorman", "cut", 0.0], ["doorman", "kick", 0.0], ["doorman", "heavy", 1.0]]:
		seed(2)
		var f: Array = await stage(OPEN, PI, [[r[0], OPEN + Vector3(0, 0, -2.4), 0.0, true]])
		pack.bites = false
		await step(12.0, Callable(), func(): return not winds.is_empty())
		await step(0.25)
		var v: Vampire = f[0]
		var along := Vector3(1, 0, 0)
		match r[1]:
			"cut": v.hurt(8.5, false, v.chest_at(), along, h.global_position)
			"kick": v.hurt(5.0, false, v.chest_at(), Vector3(0, 0, -1), h.global_position, 4.0, "body", "kick")
			"heavy": v.hurt(25.0, true, v.chest_at(), along, h.global_position)
		check("%s: a %s stops his blow" % [r[0], r[1]], float(v.state != Vampire.ATTACK), r[2], r[2])
		await step(1.0)
		if r[2] > 0.0:
			check("  and nothing lands", blows.size(), 0, 0)


func _bitten() -> Array:
	var f: Array = await stage(OPEN, PI, [["waitress", OPEN + Vector3(0, 0, -3.2), 0.0, true]])
	f[0].model.rotation.y = 0.0
	f[0].mind.turn = 5.0
	f[0].strike("ref_pounce", f[0].Hunter.BLOWS.ref_pounce)
	await step(2.0, Callable(), func(): return h.held_by != null)
	return f


func _bites() -> void:
	var f: Array = await _bitten()
	check("she has him by the shoulders", float(h.held_by == f[0]), 1, 1)
	check("  after a leap of", clock, 0.6, 1.1, "s")
	await step(0.5)
	check("  she is at his throat", f[0].mind.away(), 0.3, 0.6, "m")
	for i in Hero.TAPS:
		h.jump_down() if i % 2 == 0 else h.attack_down()
		await step(0.12)
	await step(0.1)
	check("  five taps of anything and he is loose", float(h.held_by == null), 1, 1)
	check("  it cost him", Hero.HEALTH - h.health, 8, 19, "health")
	check("  and she is off her feet", float(f[0].state == Vampire.KNOCKED or f[0]._thrown_v() > 1.0 if f[0].has_method("_thrown_v") else f[0].state == Vampire.KNOCKED), 1, 1)
	await step(1.0)
	check("  the taps swung and jumped nothing afterwards", float(h.leap.air or h.state == Hero.SWING), 0, 0)
	f = await _bitten()
	var t0 := clock
	await step(5.0, Callable(), func(): return h.held_by == null)
	check("who does nothing is let go after", clock - t0, 2.0, 3.2, "s")
	check("  and it cost him", Hero.HEALTH - h.health, 25, 38, "health")
	f = await _bitten()
	h.health = 6.0
	await step(3.0)
	check("held with nothing left he dies", float(h.dead()), 1, 1)
	check("  and she lets him fall", float(f[0].state != Vampire.BITE), 1, 1)


## Many of them, one at a time; two when the group is a hard one; the ones behind him are heard first.
func _turns() -> void:
	for most in [1, 2]:
		seed(5)
		await stage(OPEN, PI, [["driver", OPEN + Vector3(-2, 0, -4), 0, true], ["waitress", OPEN + Vector3(2, 0, -4), 0, true], ["driver", OPEN + Vector3(0, 0, 5), PI, true], ["waitress", OPEN + Vector3(-1, 0, 5), PI, true]])
		pack.most = most
		await step(24.0, func(): h.health = 100.0)
		check("four of them, %d to strike: at the same time" % most, most_at_once, 1, most)
		check("  blows begun in 24 seconds", winds.size(), 6, 24)
		var gap := 99.0
		for i in range(1, winds.size()):
			gap = minf(gap, winds[i][0] - winds[i - 1][0])
		check("  the shortest time between two of them", gap, 0.45, 9, "s")
		var by := {}
		for w in winds:
			by[w[1]] = true
		check("  how many of the four had a turn", by.size(), 3, 4)
		var unseen := 0
		for w in winds:
			if not w[3] and not warns.any(func(x): return x[1] == w[1] and w[0] - x[0] > 0.4 and w[0] - x[0] < 3.0):
				unseen += 1
		check("  blows out of his sight without a warning", unseen, 0, 0)


## Up on a car, a truck or the bus he is not left in peace, and nobody stands about.
func _cars() -> void:
	for r in [["a car's roof", Vector3(1.75, 0, 6.8)], ["a car's bonnet", Vector3(1.7, 0, 4.7)], ["the bus", Vector3(-7.9, 0, 12.5)], ["the truck", Vector3(7.9, 0, 3.0)]]:
		for who in ["driver", "waitress", "doorman"]:
			seed(6)
			var p: Vector3 = r[1]
			var f: Array = await stage(p, 0.0, [[who, p + Vector3(5.0 if p.x < 5.0 else -5.0, 0, 5), 0.0, true]])
			p.y = m.street.top_y(p.x, p.z)
			h.global_position = p
			h.leap.reset()
			await step(20.0, Callable(), func(): return not blows.is_empty())
			check("%s, %s: struck after" % [r[0], who], clock if not blows.is_empty() else 99.0, 0.5, 19.0, "s")
			if blows.is_empty():
				print("      he is at ", f[0].global_position, " state ", f[0].state, " up ", f[0].up, " hero ", h.global_position)
	# off the car he follows him down again
	seed(7)
	var c := Vector3(1.75, 0, 6.8)
	var v: Array = await stage(c, 0.0, [["waitress", Vector3(-3, 0, 10), 0.0, true]])
	c.y = m.street.top_y(c.x, c.z)
	h.global_position = c
	pack.bites = false
	await step(20.0, func(): h.health = 100.0, func(): return v[0].up and v[0].state == Vampire.STAND)
	check("she is up there with him", float(v[0].up), 1, 1)
	h.place(Vector3(-3.0, 0, 16.0), 0.0)
	await step(6.0, func(): h.health = 100.0, func(): return not v[0].up and v[0].mind.away() < 3.0)
	check("  and comes down after him within", clock, 0, 24, "s")
	check("  on the street", absf(v[0].global_position.y - Street.ground_y(v[0].global_position.x, v[0].global_position.z)), 0, 0.02, "m")


func _heals() -> void:
	await stage(OPEN, PI, [])
	h.bandages = 2
	h.heal_down()
	await step(0.3)
	check("whole, he winds on nothing", float(h.binding >= 0.0), 0, 0)
	h.health = 40.0
	h.heal_down()
	await step(1.5)
	check("a bandage gives", h.health - 40.0, Hero.BANDAGE, Hero.BANDAGE, "health")
	check("  and is used up, left", h.bandages, 1, 1)
	h.health = 40.0
	h.heal_down()
	await step(0.6)
	h.struck_by(12.0, OPEN + Vector3(0, 0, -2), "claw")
	await step(1.5)
	check("struck while at it: nothing given", h.health, 28, 28, "health")
	check("  but he keeps the bandage", h.bandages, 1, 1)
	await step(0.5)
	h.heal_down()
	await step(0.3)
	h.attack_down()
	h.attack_up()
	await step(0.2)
	check("a cut comes first: he swings", float(h.state == Hero.SWING and h.binding < 0.0), 1, 1)


## Death, the page that asks, and again from the same place.
func _ends() -> void:
	seed(8)
	m._play()
	_hands_on()
	await step(0.5)
	h.struck_by(500.0, h.global_position + Vector3(0, 0, -1), "claw")
	check("he is dead", float(h.dead()), 1, 1)
	h.attack_down()
	h.stick = Vector2(0, 1)
	var where := h.global_position
	await step(1.0)
	check("  and does nothing more", h.global_position.distance_to(where), 0, 1.6, "m")
	h.stick = Vector2.ZERO
	m.set_process(true)
	for i in 20000: # (their time is a two-thousandth of a second each)
		await process_frame
		if m.state == m.OVER:
			break
	check("  then he is asked", float(m.state == m.OVER and m.menu.visible and m.menu.page == "dead"), 1, 1)
	var first: Button = null
	for b in m.menu.find_children("*", "Button", true, false):
		if b.text == "Try again":
			first = b
	check("  Try again is there", float(first != null), 1, 1)
	check("  deaf to a stray press at first", float(first.disabled), 1, 1)
	await create_timer(0.7).timeout
	check("  and then answers", float(first.disabled), 0, 0)
	first.pressed.emit()
	_hands_on()
	await step(0.3)
	check("again: whole", h.health, 100, 100)
	check("  on his feet where he met them", h.global_position.distance_to(m.mode.from), 0, 0.2, "m")
	check("  and so are they", m.mode.out.filter(func(v): return v.alive()).size(), 2, 2)
	check("  playing", float(m.state == m.PLAY and not m.menu.visible), 1, 1)
	# the groups
	seed(9)
	m._play()
	_hands_on()
	await step(0.3)
	for n in 8:
		check("group %d: of them" % (n + 1), m.mode.out.size(), m.mode.GROUPS[mini(n, 6)].who.size(), 6)
		var near := 99.0
		for v in m.mode.out:
			near = minf(near, v.global_position.distance_to(h.global_position))
			if pack.way.solid(v.global_position) and not v.tough:
				check("  one stands in something", 1, 0, 0)
		check("  the nearest of them starts at", near, 11, 40, "m")
		for v in m.mode.out:
			v.hurt(9999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
		await step(0.5)
		check("  all down: it is quiet for", m.mode.quiet, 5, 8, "s")
		await step(m.mode.quiet + 0.1, func(): h.health = 100.0)
	check("he carries no more bandages than", h.bandages, 0, Hero.BANDAGES)
	m._title()
	await step(0.2)
	check("in the menu nobody hunts", float(pack.on), 0, 0)


## Vampires passive: they stand there, and are back after a death.
func _peace() -> void:
	root.get_node("Settings").passive = true
	m._play()
	_hands_on()
	h.place(m.mode._posts[m.vampires[3]][0] + Vector3(0, 0, 1.6), PI)
	await step(20.0)
	check("in peaceful practice he is struck", blows.filter(func(b): return b[0] > clock - 20.0).size(), 0, 0, "times")
	check("  they stand at their posts", m.vampires.map(func(v): return v.global_position.distance_to(v.home)).max(), 0, 0.1, "m")
	root.get_node("Settings").passive = false


# ---------------------------------------------------------------- players
var _seen_t := {}
var _tap_t := 0.0
var _next := 0.0
var skill := 1.0 # how often he sees a blow coming and dashes from it
var careful := true # keeps cutting; else he swings now and then and never looks


func _nearest() -> Vampire:
	var best: Vampire = null
	for v in m.vampires:
		if v.alive() and v.state != Vampire.KNOCKED and (best == null or v.mind.away() < best.mind.away()):
			best = v
	return best


func _turn_to(p: Vector3, much: float) -> void:
	var to := p - h.global_position
	var off := wrapf(atan2(-to.x, -to.z) - m.cam.yaw, -PI, PI)
	m.cam.look(Vector2(-clampf(off, -much * dt, much * dt), 0))


## Somebody on his first evening: goes to the nearest, taps ATTACK when he is there, often sees a blow coming and
## dashes from it, taps to get loose, winds on a bandage when nobody is near.
func _simple() -> void:
	h.stick = Vector2.ZERO
	h.sprint = false
	_next -= dt
	if h.held_by != null:
		_tap_t += dt
		if _tap_t > 0.24:
			_tap_t = 0.0
			h.attack_down()
			h.attack_up()
		return
	var v := _nearest()
	if v == null:
		if h.health < 60.0:
			h.heal_down()
		return
	_turn_to(v.global_position, 3.0)
	for o in m.vampires:
		if o.state != Vampire.ATTACK:
			_seen_t.erase(o)
			continue
		if not _seen_t.has(o):
			_seen_t[o] = [clock + randf_range(0.28, 0.5), randf() < skill]
		if clock >= _seen_t[o][0] and _seen_t[o][1] and _next <= 0.0 and o._clip_t() < o._blow.hit[1]:
			_seen_t[o][1] = false
			_next = 0.5
			h.stick = Vector2([-1.0, 1.0].pick_random(), -0.5)
			h.run_down()
			h.run_up()
			return
	var d: float = v.mind.away()
	if careful and h.health < 45.0 and h.bandages > 0 and d > 6.0:
		h.heal_down()
		return
	if h.binding >= 0.0:
		return
	if d > 1.75:
		var to := v.global_position - h.global_position
		h.stick = Vector2(to.x, -to.z).rotated(h.cam_yaw).normalized() * (1.0 if d > 4.0 else 0.6)
	if d < 2.1 and _next <= 0.0:
		_next = randf_range(0.4, 0.85) if careful else randf_range(0.8, 1.7)
		h.attack_down()
		h.attack_up()


func _play_group(n: int, who: Callable, secs: float, s: int) -> Array:
	seed(s)
	m._play()
	_hands_on()
	if n > 0:
		m.mode.quiet = 0.0
		m.mode._send(n)
	_fresh()
	_seen_t.clear()
	_next = 0.0
	h.health = 100.0
	await step(secs, who, func(): return h.dead() or m.mode.quiet > 0.0)
	return [m.mode.quiet > 0.0, clock, h.health, blows.size()]


func _players() -> void:
	var idle := []
	for s in 3:
		var r: Array = await _play_group(0, Callable(), 120.0, s)
		idle.append(r[1] if h.dead() else 999.0)
	print("      one who does nothing: dead after ", idle)
	check("one who does nothing is dead after, at the soonest", idle.min(), 18, 100, "s")
	check("  and at the latest", idle.max(), 18, 100, "s")
	skill = 0.6
	var won := 0
	var left := 0.0
	for s in 8:
		var r: Array = await _play_group(0, _simple, 120.0, 10 + s)
		won += 1 if r[0] else 0
		left += r[2] / 8.0
		print("      simple player %d: %s in %.0f s, health %.0f, struck %d times" % [s, "won" if r[0] else ("died" if h.dead() else "NOTHING"), r[1], r[2], r[3]])
	check("a simple player gets through the first group", won, 7, 8, "of 8")
	# one who only ever taps ATTACK: they do not let him
	skill = 0.0
	var hits := 0
	for s in 30:
		var r: Array = await _play_group(1, _simple, 120.0, 60 + s)
		hits += r[3]
		print("      masher %d: %s in %.0f s, health %.0f, struck %d times" % [s, "won" if r[0] else ("died" if h.dead() else "NOTHING"), r[1], r[2], r[3]])
	skill = 1.0
	# (three times a fight, as ever; over thirty of them: 120 fights gave 4.0 each, give or take 2, so that twelve
	# come out below 36 now and then by chance alone)
	check("one who only cuts is struck, in thirty fights with group 2", hits, 90, 495, "times")
	check("  with health left, on the average", left, 25, 100)
	# one who never dashes, never binds himself up and only now and then swings, from the start of the game on
	skill = 0.0
	careful = false
	var lost := 0
	for s in 6:
		await _play_group(0, _simple, 120.0, 50 + s)
		while not h.dead() and m.mode.group < 3 and clock < 300.0:
			await step(60.0, _simple, func(): return h.dead() or m.mode.group > 2)
		lost += 1 if h.dead() else 0
		print("      careless player %d: %s in %.0f s, in group %d, health %.0f, struck %d times" % [s, "died" if h.dead() else "won", clock, m.mode.group + 1, h.health, blows.size()])
	check("a careless player is dead before the end of group 3", lost, 5, 6, "of 6")
	skill = 0.6
	careful = true
	for g in [2, 4]:
		won = 0
		var over := 0
		for s in 4:
			var r: Array = await _play_group(g, _simple, 240.0, 30 + s)
			won += 1 if r[0] else 0
			over += 1 if r[0] or h.dead() else 0
			print("      group %d, player %d: %s in %.0f s, health %.0f, struck %d times" % [g + 1, s, "won" if r[0] else ("died" if h.dead() else "NOTHING"), r[1], r[2], r[3]])
		check("group %d against the same player ends one way or the other" % (g + 1), over, 4, 4, "of 4")
