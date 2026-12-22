extends SceneTree
## The cars, without a screen, at 60 and at 30 frames a second: they come and go, keep apart, brake, blow the horn, go
## round, hurt him a little, knock vampires over, carry him, never stand for ever, and are not there when told so.
##   godot --headless --fixed-fps 2000 --path game -s res://tests/traffic_checks.gd [-- --only=NAME[,NAME] --rate=60]
## Exits 1 if anything is off.

const Street = preload("res://scripts/street.gd")

var bad := 0
var m: Node
var h: Node
var t: Node
var dt := 1.0 / 60.0
var hurts: Array = []
var near := 9.0 # metres between two cars, bumper to bumper or side to side
var inside := 0.0 # the deepest somebody was in a car
var jump := 0.0 # the furthest a car moved in one frame beyond its speed
var stood := 0.0 # the longest one stood still
var _was := {}
var _still := {}


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, got: float, lo: float, hi: float, unit := "") -> void:
	var ok := got >= lo - 0.0005 and got <= hi + 0.0005
	if not ok:
		bad += 1
	print("%s  %-70s %8.3f %s   (wanted %.3f to %.3f)" % ["ok  " if ok else "FAIL", what, got, unit, lo, hi])


func _run() -> void:
	root.get_node("Settings").passive = false
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 8:
		await process_frame
	h = m.hero
	t = m.traffic
	t._rng.seed = 11
	h.hurt.connect(func(d, _f, how): hurts.append([d, how, h.health]))
	var only := []
	var rates := [60, 30]
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--only="):
			only = q.trim_prefix("--only=").split(",")
		elif q.begins_with("--rate="):
			rates = [int(q.trim_prefix("--rate="))]
	for rate in rates:
		dt = 1.0 / rate
		seed(3)
		print("\n-- at %d frames a second" % rate)
		for n in ["_loop", "_brakes", "_hits", "_ends_no_finisher", "_pavement", "_folk", "_rides", "_blocks", "_fights", "_off", "_story", "_told"]:
			if only.is_empty() or n.trim_prefix("_") in only:
				print(" ", n.trim_prefix("_"))
				await call(n)
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d CHECKS FAILED" % bad))
	quit(1 if bad > 0 else 0)


## An empty street with him in it, everything moved by hand.
func stage(at: Vector3, folk := []) -> Array:
	root.get_node("Settings").passive = false
	m._start("practice")
	m.set_process(false)
	for n in [h, t] + m.vampires:
		n.set_process(false)
	t.clear()
	h.place(at, PI)
	h.stick = Vector2.ZERO
	h.sprint = false
	h.cam_yaw = 0.0
	m.mode.out = []
	m.mode.quiet = 9999.0
	var got := []
	var left: Array = m.vampires.duplicate()
	for w in folk:
		for v in left:
			if v.who == w[0]:
				left.erase(v)
				v.home = w[1]
				v.health_max = 150.0 if v.tough else 42.0
				v.returns = false
				v.reset()
				v.mind.awake = w[2]
				got.append(v)
				break
	for v in left:
		v.leave()
	for i in 3:
		await physics_frame
	hurts.clear()
	fresh()
	return got


func fresh() -> void:
	near = 9.0
	inside = 0.0
	jump = 0.0
	stood = 0.0
	_was.clear()
	_still.clear()


## `player` is asked every frame; stops when `stop` says so. Seconds it took.
func step(secs: float, player := Callable(), stop := Callable()) -> float:
	var s := 0.0
	while s < secs:
		if player.is_valid():
			player.call(s)
		t._process(dt)
		h._process(dt)
		if m.mode.has_method("tick"):
			m.mode.tick(dt)
		for v in m.vampires:
			if v.model.visible or v.state != v.GONE:
				v._process(dt)
		m.cam.update_view(dt)
		look()
		s += dt
		if int(s / dt) % 6 == 0:
			await physics_frame
		if stop.is_valid() and stop.call():
			break
	return s


func look() -> void:
	for c in t.cars:
		if not c.on:
			_was.erase(c)
			_still.erase(c)
			continue
		if _was.has(c):
			jump = maxf(jump, Vector2(c.x - _was[c].x, c.z - _was[c].y).length() - c.v * dt)
		_was[c] = Vector2(c.x, c.z)
		if not c.stands:
			_still[c] = _still.get(c, 0.0) + dt if c.v < 0.1 else 0.0
			stood = maxf(stood, _still[c])
		for o in t.cars:
			if o != c and o.on:
				near = minf(near, maxf(absf(o.x - c.x) - c.half.x - o.half.x, absf(o.z - c.z) - c.half.y - o.half.y))
		for p in [h] + m.vampires.filter(func(v): return v.alive() and v.model.visible and not v.up):
			var l: Vector3 = c.at.affine_inverse() * p.global_position
			if p.global_position.y < t._height(c, l) - 0.35:
				inside = maxf(inside, minf(c.half.x - absf(l.x), c.half.y - absf(l.z)))


func car(lane: int, z: float, speed := 8.0, kind := "sedan") -> RefCounted:
	var c = t.send(lane, speed, kind)
	c.z = z
	t._put(c)
	return c


# ----------------------------------------------------------------
func _loop() -> void:
	await stage(Vector3(12.2, 0, 40))
	t.fill(4, h.global_position)
	var out := []
	var kinds := {}
	var lanes := {}
	var pops := [0.0]
	var been := {}
	t.seen.sent = 0
	t.seen.gone = 0
	await step(150.0, func(_s):
		out.append(t.out().size())
		for c in t.cars:
			if c.on:
				kinds[c.kind + str(c.paint)] = true
				lanes[c.lane] = true
				if not been.get(c, false) and _s > 0.5:
					pops[0] = maxf(pops[0], 146.0 - absf(c.z))
			been[c] = c.on)
	check("cars sent in 150 s", t.seen.sent, 12, 40)
	check("cars gone into the haze", t.seen.gone, 12, 40)
	check("at once, the most", out.max(), 3, 4)
	check("at once, on average", out.reduce(func(a, b): return a + b) / float(out.size()), 2.4, 4)
	check("models and colours seen", kinds.size(), 5, 20)
	check("lanes used", lanes.size(), 4, 4)
	check("they begin this far from the end of the haze", pops[0], 0, 0.6, "m")
	check("the nearest two came to each other", near, 0.5, 9, "m")
	check("the furthest any jumped", jump, 0, 0.02, "m")
	check("the longest any stood, with nobody in the road", stood, 0, 1.0, "s")


## In his lane, in time: it stops, blows its horn, waits, and goes round him.
func _brakes() -> void:
	for lane in 4:
		var x: float = t.LANES[lane][0]
		var way: float = t.LANES[lane][1]
		await stage(Vector3(x, 0, 40))
		t.seen.horns = 0
		var c = car(lane, 40 - way * 40.0)
		var secs := [0.0, 9.0]
		var s := await step(30.0, func(_s):
			secs[0] += dt if c.v < 0.1 else 0.0
			secs[1] = minf(secs[1], c.v), func(): return (c.z - 40.0) * way > 5.0)
		check("lane %d: slowest" % lane, secs[1], 0, 0.1, "m/s")
		check("   it stood for him", secs[0], 1.5, 5, "s")
		check("   and was past him after", s, 6, 16, "s")
		check("   horn", t.seen.horns, 1, 4)
		check("   hurt him", hurts.size(), 0, 0)
		check("   the deepest anybody was in a car", inside, 0, 0.02, "m")


func _hits() -> void:
	for q in [[8.0, 9.0], [9.5, 12.0], [6.0, 7.0]]:
		await stage(Vector3(4.95, 0, 40))
		var c = car(1, 40 + 30.0, q[0])
		c.lane = 0
		c.x = 4.95
		h.global_position.x = 7.0
		await step(5.0, func(_s): if c.z - 40.0 < 4.4 and h.global_position.x > 6.9: h.global_position.x = 4.8, func(): return c.z < 38.0 - 9.0)
		check("stepped out 2 m before one at %.1f m/s: times hurt" % q[0], hurts.size(), 1, 1)
		check("   by", hurts[0][0] if hurts.size() else 0.0, 8, 24)
		check("   thrown from its lane to", absf(h.global_position.x - 4.95), 0.9, 3.4, "m")
		check("   the deepest in it", inside, 0, 0.05, "m")
	await stage(Vector3(4.95, 0, 40))
	h.health = 12.0
	var c = car(0, 44.5, 9.5)
	c.v = 9.5
	await step(3.0)
	check("weak already, he is left with", h.health, 5, 12)
	check("   and is not dead", float(h.dead()), 0, 0)
	# running across the whole road again and again, looking at nothing
	await stage(Vector3(9.8, 0, 40))
	t.drive(5)
	var deaths := 0
	var way := [1.0]
	await step(90.0, func(_s):
		h.health = maxf(h.health, 40.0)
		if absf(h.global_position.x) > 9.6 and signf(h.global_position.x) != way[0]:
			way[0] = signf(h.global_position.x)
		h.stick = Vector2(-way[0], 0))
	check("90 s of running across: times hurt", hurts.size(), 0, 12)
	check("   the most at once", hurts.reduce(func(a, b): return maxf(a, b[0]), 0.0), 0, 24)
	check("   the deepest in a car", inside, 0, 0.12, "m")
	check("   the longest one stood", stood, 0, 14, "s")


## While he finishes one of them off, or one has him, he is not touched.
func _ends_no_finisher() -> void:
	for how in ["finisher", "held"]:
		var v: Array = await stage(Vector3(4.95, 0, 40), [["driver", Vector3(4.95, 0, 41.0), true]])
		var c = car(0, 40 + 8.0, 9.0)
		var most := [9.0]
		if how == "held":
			h.seized(v[0])
			v[0]._act("ref_bite", v[0].BITE, 0.0, 1.0)
		else:
			h.anim.sheath.mode = h.Sheath.HAND
			h._begin("ref_behead")
		hurts.clear()
		var hp: float = h.health
		await step(1.3, func(_s): most[0] = minf(most[0], (c.z - h.global_position.z) - c.half.y))
		check("%s: hurt by a car" % how, hurts.filter(func(q): return q[1] == "car").size(), 0, 0)
		check("   it came as near as", most[0], 0.2, 9, "m")


func _pavement() -> void:
	for x in [9.35, -9.35, 11.0]:
		await stage(Vector3(x, 0, 21.0))
		t.drive(5)
		t.seen.horns = 0
		await step(40.0)
		check("on the pavement at %.2f: hurt" % x, hurts.size(), 0, 0)
		check("   braked or hooted at", t.seen.horns, 0, 0)
		check("   he has not moved", absf(h.global_position.x - x), 0, 0.01, "m")


func _folk() -> void:
	for q in [["driver", 8.5, 14, 30], ["waitress", 7.0, 12, 30]]:
		var v: Array = await stage(Vector3(12, 0, 20), [[q[0], Vector3(1.65, 0, 40), true]])
		v[0].told = func(_v, _d): pass
		var c = car(1, 65.0, q[1])
		var hp: float = v[0].health
		var down := [0.0]
		await step(8.0, func(_s): down[0] = maxf(down[0], float(v[0].state == v[0].KNOCKED)))
		check("a %s who hunts, in its way: knocked down" % q[0], down[0], 1, 1)
		check("   costs", hp - v[0].health, q[2], q[3])
		check("   it drives on, metres past", 40.0 - c.z, 4, 60, "m")
		check("   the deepest in it", inside, 0, 0.08, "m")
	var w: Array = await stage(Vector3(12, 0, 20), [["waitress", Vector3(1.65, 0, 40), false]])
	m.mode.pack.on = false
	var c2 = car(1, 80.0)
	await step(12.0, Callable(), func(): return c2.z < 30.0)
	check("one who only stands there is gone round: hurt", 42.0 - w[0].health, 0, 0)
	check("   and passed", c2.z, -200, 30.0)
	var d: Array = await stage(Vector3(12, 0, 60), [["doorman", Vector3(1.65, 0, 40), true]])
	d[0].told = func(_v, _d): pass
	var c3 = car(1, 80.0)
	await step(25.0, Callable(), func(): return c3.z < 30.0)
	check("round the Doorman too: he is moved", Vector2(d[0].global_position.x - 1.65, d[0].global_position.z - 40).length(), 0, 0.3, "m")
	check("   and passed", c3.z, -200, 30.0)
	check("   the deepest anyone was in a car", inside, 0, 0.05, "m")


## Up on one that has stopped: it goes on with him, he stays on it, and it leaves him in the street.
func _rides() -> void:
	for kind in ["sedan", "pickup"]:
		await stage(Vector3(12, 0, 30))
		var c = car(1, 40.0, 8.0, kind)
		c.v = 0.0
		var on := -0.4 if kind == "sedan" else 0.4
		h.global_position = c.at * Vector3(0, 0, on)
		h.global_position.y = m.street.top_y(h.global_position.x, h.global_position.z)
		h.leap.ground = h.global_position.y
		var off := [0.0, 0.0]
		await step(9.0, func(_s):
			var l: Vector3 = c.at.affine_inverse() * h.global_position
			off[0] = maxf(off[0], Vector2(l.x, l.z - on).length())
			off[1] = maxf(off[1], c.v))
		check("on a %s's roof: slips" % kind, off[0], 0, 0.05, "m")
		check("   it drives with him at", off[1], 4, 6.1, "m/s")
		check("   he is up there still", h.global_position.y, 1.2, 1.9, "m")
		h.jump_down()
		await step(0.3)
		check("   a jump from it takes its speed with him", -h.leap.flat.z, 3, 8, "m/s")
		await step(3.0, func(_s): h.stick = Vector2(1, 0))
		check("   and he comes down on the street", h.global_position.y, 0, 0.16, "m")
		check("   the deepest in a car", inside, 0, 0.12, "m")
	await stage(Vector3(12, 0, 30))
	var c = car(2, 60.0, 8.0)
	h.global_position = c.at * Vector3(0, 0, -0.4)
	h.global_position.y = m.street.top_y(h.global_position.x, h.global_position.z)
	await step(14.0)
	check("it stops with him before the end of the street", c.z, 60, 82, "m")
	# landing on one that drives past
	await stage(Vector3(12, 0, 30))
	c = car(1, 46.0, 7.0)
	h.global_position = c.at * Vector3(0, 2.2, 2.6)
	h.leap.fall(Vector3.ZERO)
	h.leap.flat = Vector3.ZERO
	await step(3.0)
	check("dropped on one that drives: he is on it", h.global_position.y, 0.75, 1.5, "m")


## He stands in its way for as long as he likes, wherever he goes: nobody waits for ever.
func _blocks() -> void:
	await stage(Vector3(1.65, 0, 40))
	t.fill(5, h.global_position)
	t.seen.gone = 0
	await step(100.0)
	# (0 is right too: after his first five seconds there they see him early and change lane without stopping)
	check("100 s in the road: the longest a car stood", stood, 0, 14, "s")
	check("   gone by meanwhile", t.seen.gone, 8, 60)
	check("   hurt", hurts.size(), 0, 1)
	check("   the deepest in a car", inside, 0, 0.12, "m")
	check("   the nearest two cars", near, 0.3, 9, "m")
	await stage(Vector3(3.3, 0, 40)) # (between the lanes, and always before the next one)
	t.drive(3, [0, 1])
	t.seen.gone = 0
	await step(110.0, func(_s):
		var first = null
		for c in t.out():
			if c.z > 36.0 and (first == null or c.z < first.z):
				first = c
		h.stick = Vector2(clampf(first.x - h.global_position.x, -1, 1), 0) if first != null and absf(first.x - h.global_position.x) > 0.3 and first.z < 62.0 else Vector2.ZERO)
	check("110 s always stepping before the next: the longest one stood", stood, 1, 20, "s")
	check("   gone by meanwhile", t.seen.gone, 3, 60)
	check("   the deepest in a car", inside, 0, 0.12, "m")


## Whole fights in the road, with cars: everybody is hurt sometimes, nobody is stuck in one.
func _fights() -> void:
	m._start("practice")
	m.set_process(false)
	for n in [h, t] + m.vampires:
		n.set_process(false)
	m.mode.pack.cam = null
	hurts.clear()
	fresh()
	t.seen.knocked = 0
	t.seen.hits = 0
	var turn := [0.0]
	var best := [0]
	await step(200.0, func(s):
		h.health = maxf(h.health, 50.0)
		best[0] = maxi(best[0], m.mode.group)
		var to = null
		for v in m.vampires:
			if v.alive() and v.model.visible and (to == null or v.global_position.distance_to(h.global_position) < to.global_position.distance_to(h.global_position)):
				to = v
		h.stick = Vector2.ZERO
		if h.held_by != null:
			h.kick_down()
		elif to != null:
			var d: Vector3 = to.global_position - h.global_position
			if Vector2(d.x, d.z).length() > 1.6:
				h.stick = Vector2(d.x, -d.z).normalized()
			elif s > turn[0]:
				turn[0] = s + 0.45
				h.attack_down()
				h.attack_up())
	print("      groups beaten %d, hit by cars %d, vampires knocked over %d" % [best[0], t.seen.hits, t.seen.knocked])
	check("200 s of fighting: groups beaten", best[0], 2, 30)
	check("   the most a car cost him", hurts.reduce(func(a, b): return maxf(a, b[0]) if b[1] == "car" else a, 0.0), 0, 24)
	check("   the deepest anybody was in a car", inside, 0, 0.35, "m")
	check("   the longest a car stood", stood, 0, 25, "s")
	check("   the nearest two cars", near, 0.2, 9, "m")


func _off() -> void:
	await stage(Vector3(12, 0, 30))
	t.fill(4, h.global_position)
	check("on: cars", t.out().size(), 3, 4)
	t.drive(0)
	await step(60.0)
	check("drive(0): after a minute", t.out().size(), 0, 0)
	t.fill(4, h.global_position)
	t.clear()
	check("clear(): at once", t.out().size() + t.cars.filter(func(c): return c.body.collision_layer != 0).size(), 0, 0)
	t.held = true
	t.fill(4, h.global_position)
	t.send(1)
	await step(10.0)
	check("held: nobody drives", t.out().size(), 0, 0)
	check("   and the six stand there", t.cars.filter(func(c): return c.on).size(), 6, 6)
	t.held = false
	var solid := 0
	for q in t.LEFT:
		solid += int(m.mode.pack.way.solid(Vector3(q[1], 0, q[2])))
	check("nothing left closed on the way-finder's map", solid, 0, 0)
	t.stand(t.LEFT)
	solid = 0
	for q in t.LEFT:
		solid += int(m.mode.pack.way.solid(Vector3(q[1], 0, q[2])))
	check("cars left standing are on that map", solid, 6, 6)
	var y: float = m.street.top_y(4.95, 24.0)
	check("and can be stood on", y, 1.3, 1.5, "m")
	t.clear()


## One in a hurry gets through between cars that stand in the road, both ways; and past what is parked behind the barrier.
func _story() -> void:
	for q in [[1, 1], [2, 2], [0, 1], [3, 2]]:
		await stage(Vector3(12.2, 0, -50))
		t.stand(t.LEFT)
		fresh()
		var c = t.send(q[0], 13.0)
		var s := await step(45.0, Callable(), func(): return not c.on)
		check("lane %d, fleeing between the cars left there: through in" % q[0], s, 18, 36, "s")
		check("   nearest to one of them", near, 0.2, 9, "m")
		check("   stood", stood, 0, 1.5, "s")
	t.clear()
	# the game's own one, past the motorcycle he came on; then one in the lane right beside it
	m._start("long_night", true)
	m.mode.cinema.drop()
	m.set_process(false)
	t.set_process(false)
	var n: Node = m.mode
	n._ride_over()
	check("the motorcycle stands there, solid", float(n.bike.is_visible_in_tree() and not n._bike_shape.disabled), 1, 1)
	t.clear()
	m.street.gate(0, true)
	n.scene = false
	n.beat = "walk"
	n._flows = true
	n._did["flees"] = true
	n._did["fled"] = true
	h.place(Vector3(11, 0, 0), 0.0)
	var beside := 0
	for i in t.LANES.size():
		if absf(t.LANES[i][0] - n.bike.global_position.x) < absf(t.LANES[beside][0] - n.bike.global_position.x):
			beside = i
	for lane in [1, beside]:
		n._flees = t.send(lane, 13.0)
		n._flees.z = -40.0 if t.LANES[lane][1] < 0 else -114.0
		var by := [9.0]
		for i in int(12.0 / dt):
			t._process(dt)
			n._cars()
			t._many = 0 # (only this one)
			for c in t.out():
				var o: Vector3 = n.bike.global_position
				by[0] = minf(by[0], maxf(absf(c.x - o.x) - 0.95 - 0.45, absf(c.z - o.z) - 2.4 - 1.05))
		check("past the motorcycle he came on, lane %d, the nearest" % lane, by[0], 0.5, absf(t.LANES[lane][0] - n.bike.global_position.x) - 1.4 + 0.3, "m")
		if lane == 1:
			check("   and gone", float(t.out().size()), 0, 0)
		t.clear()
	m._title()
	t.clear()


## The Story as somebody plays it, from the first step on Merrow Street to the door of The Lantern: there are cars, not
## one of them stands about in a lane, and none is there where he has to fight.
func _told() -> void:
	const Player = preload("res://tests/story_player.gd")
	var st: Node = root.get_node("Settings")
	for i in 4:
		seed(40 + i)
		st.passive = true
		st.phone_mode = true # (he plays by the touch stick)
		var pc := i % 2 == 1 # as many cars as a PC has
		st.saves = {}
		t.held = false
		m._title()
		m._start("long_night", true)
		m.set_process(false)
		for n in [h, t] + m.vampires:
			n.set_process(false)
		var p := Player.new(m)
		p.pace = 0.5 if i < 2 else 1.0
		p.skill = 0.6
		var clock := 0.0
		var secs := {}
		var with := {}
		var most := 0
		var dead := 0
		var left := 0
		var fights := 0.0
		var close := 0.0
		var hit_there := 0
		var hit_all := 0
		var was: int = t.seen.hits
		t.seen.gone = 0
		fresh()
		while clock < 900.0 and not m.inside:
			await physics_frame
			if m._scene() and m.mode.cinema.on:
				m.mode.skip()
			p.act(dt)
			m._process(dt)
			if pc and t._many > 0:
				t._many = m.mode.FLOW[0]
			if not paused:
				t._process(dt)
				h._process(dt)
				for v in m.vampires:
					v._process(dt)
			clock += dt
			if m.state == m.OVER:
				dead += 1
				m._retry()
				_was.clear()
			look()
			var beat: String = m.mode.beat
			var fight: bool = beat in ["fight", "doorman"] or beat == "bus" and m.mode._seen_t > 2.6
			if not m._scene():
				secs[beat] = secs.get(beat, 0.0) + dt
				var there: Array = t.out().filter(func(c): return absf(c.z) < 125.0)
				most = maxi(most, there.size())
				if not there.is_empty():
					with[beat] = with.get(beat, 0.0) + dt
				left = maxi(left, t.cars.filter(func(c): return c.on and c.stands).size())
				if fight:
					fights += dt
					if there.any(func(c): return c.at.origin.distance_to(h.global_position) < 9.0) and close == 0.0:
						print("      a car by him in ", beat, " at ", h.global_position)
					close += dt if there.any(func(c): return c.at.origin.distance_to(h.global_position) < 9.0) else 0.0
			if t.seen.hits > was:
				hit_all += t.seen.hits - was
				hit_there += t.seen.hits - was if fight else 0
				was = t.seen.hits
		var told := []
		for b in secs:
			told.append("%s %.0f of %.0f s" % [b, with.get(b, 0.0), secs[b]])
		print("      player %d (%s, %s): %.0f s, died %d times, cars there: %s" % [i, "walks" if i < 2 else "runs", "three cars" if pc else "two", clock, dead, ", ".join(told)])
		check("he gets into The Lantern", float(m.inside), 1, 1)
		check("   cars left standing in a lane, ever", left, 0, 0)
		check("   share of the walk down Merrow Street with cars on it", with.get("walk", 0.0) / maxf(secs.get("walk", 0.0), 0.1), 0.85, 1)
		check("   of the way to The Lantern", with.get("street", 0.0) / maxf(secs.get("street", 0.0), 0.1), 0.6, 1)
		check("   gone by and away", t.seen.gone, 3, 60)
		check("   at once, the most", most, 2, 4)
		check("   the longest any stood", stood, 0, 14, "s")
		check("   nearest two", near, 0.2, 9, "m")
		check("   the deepest anybody was in a car", inside, 0, 0.12, "m")
		check("   he was hit in all", hit_all, 0, 2)
		check("   in a fight", hit_there, 0, 0)
		check("   share of the fights with a car within 9 m", close / maxf(fights, 0.1), 0, 0.12)
	st.phone_mode = false
	st.passive = false
	m._title()
