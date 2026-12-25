extends SceneTree
## What must hold for Merrow Street and the story on it, played in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/street_checks.gd
const Bot = preload("res://tests/bot.gd")
const TICK := 1.0 / 60.0
const DRAWS := 150
const TRIANGLES := 250000
var main: Node
var h
var good := 0
var bad := 0
# what is watched the whole time
var least := INF # metres between any two cars
var touch := INF # metres between a car and anybody on foot
var near_fight := INF # metres from a moving car to somebody in a fight
var out := 0 # frames somebody was outside the street
var hunted := 0.0 # seconds this fight has been on
var gone := 0 # frames in a fight he was not to be seen: not drawn, or the camera within 0.9 m of him
var cuts := 0 # blows of the sword that found somebody
var cuts_seen := 0 # and one saw it: the chest neither behind Dominic nor out of the picture
var frames := 0
var log_ := ""


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	good += 1 if yes else 0
	bad += 0 if yes else 1
	print("  ok    " if yes else "  FAIL  ", what)


func _run() -> void:
	seed(21)
	root.size = Vector2i(1560, 720) # (a phone's)
	main = load("res://scenes/street.tscn").instantiate()
	root.add_child(main)
	main.story.door.next = Callable() # (this one ends at the doorman's door, with the card; how it goes on inside is club_checks.gd)
	main.traffic.rng.seed = 21
	for i in 20:
		await process_frame
	h = main.hero
	h.struck.connect(_cut)
	ok(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/street.tscn", "the game opens on the street")
	await _begin()
	await _walk()
	await _lose()
	await _one_button()
	await _cars()
	await _end_to_end_shut()
	ok(least > 0.3 and touch > -0.02, "all this while no two cars came nearer than %.2f m to each other, nor %.2f m to anybody's shoulder" % [least, touch])
	ok(near_fight > 5.0, "and once a fight was three seconds old none drove within %.1f m of the vampires in it" % near_fight)
	ok(gone == 0, "in all those fights he was never lost from sight (%d frames)" % gone)
	ok(cuts >= 25 and cuts_seen >= cuts * 0.8, "one sees whom he cuts: %d of %d times (at least four in five)" % [cuts_seen, cuts])
	await _see()
	await _told()
	await _rages()
	_budget()
	await _menu()
	print("\n%d ok, %d failed" % [good, bad])
	quit(1 if bad > 0 else 0)


func step(bot = null) -> void:
	if bot != null:
		bot.tick(TICK)
	await process_frame
	watch()


func watch() -> void:
	frames += 1
	hunted = hunted + TICK if main.story.running else 0.0
	var cars: Array = main.traffic.out()
	for i in cars.size():
		var a = cars[i]
		for j in range(i + 1, cars.size()):
			var b = cars[j]
			least = minf(least, maxf(absf(a.x - b.x) - a.half.x - b.half.x, absf(a.z - b.z) - a.half.y - b.half.y))
		for p in _folk():
			var d := _off(a, p.global_position) - 0.30
			touch = minf(touch, d)
			if hunted > 3.0 and absf(a.v) > 0.3 and p != h:
				near_fight = minf(near_fight, d)
	for p in _folk():
		var q: Vector3 = p.global_position
		if absf(q.x) > 12.9 or q.z < main.street.FIRST_Z - 0.6 or q.z > main.street.LAST_Z + 0.6 or q.y < -0.4 or q.y > 4.0:
			out += 1
	if main.story.running and main.cam.current and (not h.visible or main.cam.global_position.distance_to(h.global_position + Vector3.UP * 1.5) < 0.9):
		gone += 1


func _cut(who, _at: Vector3, _along: Vector3, m: Dictionary) -> void:
	if who in main.folk and not m.has("limb") and not m.has("grab") and not m.has("down"):
		cuts += 1
		cuts_seen += 1 if _shows(who.chest_at()) else 0


## In the picture, and not behind Dominic's head or trunk.
func _shows(p: Vector3) -> bool:
	var cam: Camera3D = main.cam
	if cam.is_position_behind(p):
		return false
	var x: float = cam.unproject_position(p).x / cam.get_viewport().get_visible_rect().size.x
	if x < 0.0 or x > 1.0:
		return false
	var from := cam.global_position
	if from.distance_to(p) < from.distance_to(h.global_position):
		return true
	var sk: Skeleton3D = h.anim.skel
	var top: Vector3 = sk.global_transform * sk.get_bone_global_pose(h.anim.joint("Head")).origin
	var hip: Vector3 = sk.global_transform * sk.get_bone_global_pose(h.anim.joint("Hips")).origin
	var q := Geometry3D.get_closest_points_between_segments(from, p, top, hip)
	return q[0].distance_to(q[1]) >= 0.20


func _folk() -> Array:
	return [h] + main.folk.filter(func(v): return v.alive() and v.model.visible)


## Metres from a place to the outside of a car.
func _off(c, p: Vector3) -> float:
	return Vector2(maxf(absf(p.x - c.x) - c.half.x, 0.0), maxf(absf(p.z - c.z) - c.half.y, 0.0)).length()


## Any button.
func _any(which := KEY_B) -> void:
	for down in [true, false]:
		var click := InputEventKey.new()
		click.physical_keycode = which
		click.pressed = down
		Input.parse_input_event(click)
		await step()
		await step()


func _begin() -> void:
	print("HE COMES IN")
	var her = main.vampires[0]
	ok(main.stage == "street" and h.global_position.distance_to(main.story.START) < 1.0 and main.vampires.size() == 1, "he stands at the near end, one waits for him")
	ok(her.kin == "woman" and her.health_max >= 80.0 and her.global_position.z > h.global_position.z + 8.0 and her.global_position.z < h.global_position.z + 20.0 and absf(her.global_position.x) < 9.0, "the woman in red stands %.0f m ahead by the road (%.0f health)" % [her.global_position.z - h.global_position.z, her.health_max])
	ok(main.toast.text != "", "he is told where to go: \"%s\"" % main.toast.text)
	var bot = Bot.new(main)
	var t := 0.0
	while not main.story.cutting() and t < 12.0:
		await step(bot)
		t += TICK
	ok(main.story.cutting() and not her.mind.awake, "after %.0f s she turns to him and one sees her smile" % t)
	var from: Vector3 = h.global_position
	for i in 60:
		await step(bot)
	ok(main.story._eye.current and h.global_position.distance_to(from) < 0.8 and h.health == 100.0, "meanwhile nobody moves on nor strikes")
	await _any(KEY_C)
	ok(not main.story.cutting() and main.cam.current, "SKIP goes on")
	for i in 30:
		await step(bot)
	ok(main.story.running and her.mind.awake, "and then she comes")


func _play(until: float, heals := true) -> Dictionary:
	var bot = Bot.new(main)
	bot.heals = heals
	var t := 0.0
	var still := 0.0
	var worst := 0.0
	var was: Vector3 = h.global_position
	var fights := {}
	var died := 0
	var dead := false
	var at_dead := -1
	var right := true
	while t < until and not main.story.ended:
		await step(bot)
		t += TICK
		if main.story.running and not fights.has(main.story.fight):
			fights[main.story.fight] = [main.vampires.size(), main.vampires.filter(func(v): return v.kin == "woman").size()]
		if h.dead() and main._lost > main.DEAD_FOR:
			await _any()
		if h.dead() and not dead:
			died += 1
			at_dead = main.story.fight
		elif dead and not h.dead():
			right = right and main.story.fight == at_dead
		dead = h.dead()
		if not main.story.running and not main.story.cutting() and h.binding < 0.0 and not dead:
			still = still + TICK if h.global_position.distance_to(was) < 0.4 else 0.0
			if still == 0.0:
				was = h.global_position
			worst = maxf(worst, still)
		else:
			still = 0.0
	return {"t": t, "fights": fights, "died": died, "right": right, "still": worst, "ended": main.story.ended}


func _walk() -> void:
	print("DOWN THE STREET")
	var r := await _play(400.0)
	ok(r.ended, "the bot gets from the near end to The Lantern's door in %.0f s, struck down %d times on the way" % [r.t, r.died])
	var many: Array = r.fights.values()
	ok(many.size() >= 3 and range(1, many.size()).all(func(i): return many[i][0] > many[i - 1][0]), "the fights grow: %s" % ", ".join(many.map(func(m): return "%d (%d women)" % m)))
	ok(many.slice(1).all(func(m): return m[1] > 0 and m[1] < m[0]), "men and women in each of them")
	ok(main.story.rested and h.bandages >= 0, "he found the bandages on the bench")
	ok(main.story._card.visible and not main.folk.any(func(v): return v.alive()), "\"To be continued\", and nobody is left behind him")
	ok(r.still < 4.0, "he never hung on anything on his way (at most %.1f s on one spot)" % r.still)
	main.begin("street")
	await step()
	ok(not main.story.ended and main.story.fight == 0 and not main.story._card.visible and h.health == 100.0, "played again: from the beginning")


func _lose() -> void:
	print("EACH FIGHT CAN BE LOST AND WON")
	var said := []
	var again := 0
	var won := 0
	var n: int = main.story.FIGHTS.size()
	for f in n:
		main.begin("street", f)
		main.story.rested = true
		var lazy = Bot.new(main)
		var bot = Bot.new(main)
		var t := 0.0
		while not main.story.running and t < 20.0: # (up to them)
			await step(bot)
			t += TICK
		h.health = 40.0
		lazy.lazy = true
		t = 0.0
		while not h.dead() and t < 60.0:
			await step(lazy)
			t += TICK
		var fell: bool = h.dead()
		var z: float = main.story.FIGHTS[f].from[1]
		t = 0.0
		while h.dead() and t < 12.0:
			await step(lazy)
			t += TICK
			if main._lost > main.DEAD_FOR:
				await _any()
		await step(lazy)
		if fell and main.story.fight == f and h.health == 100.0 and absf(h.global_position.z - z) < 1.5 and main.folk.all(func(v): return v.alive()):
			again += 1
		var best := 0
		for tries in 3:
			t = 0.0
			bot = Bot.new(main)
			bot.heals = true
			while main.story.fight == f and t < 90.0 and not h.dead():
				await step(bot)
				t += TICK
			if main.story.fight > f:
				best = 1
				break
			t = 0.0
			while h.dead() and t < 12.0:
				await step(lazy)
				t += TICK
				if main._lost > main.DEAD_FOR:
					await _any()
		won += best
		said.append("%d in %.0f s" % [f + 1, t])
	ok(again == n, "whoever does nothing falls, and begins again right before that fight (%d of %d)" % [again, n])
	ok(won == n, "the bot wins every one of them: %s" % ", ".join(said))


var turning := 0.0 # how fast the camera went round just before


## The camera: with a car or a wall at its back, and when somebody strikes from out of the picture.
func _see() -> void:
	print("THE CAMERA")
	main.begin("street", 1)
	main.traffic.clear()
	var v = main.vampires[0]
	var near := INF
	for at in [Vector3(12.55, 0.15, 10.0), Vector3(-12.55, 0.15, -20.0), Vector3(12.55, 0.15, -90.0), Vector3(-12.55, 0.15, 30.0)]:
		h.place(at, -PI * 0.5 * signf(at.x))
		main.cam.snap_behind(h.heading)
		for i in 40:
			await step()
			near = minf(near, main.cam.global_position.distance_to(h.global_position + Vector3.UP * 1.5))
	ok(near > 1.2, "his back to a wall: it stays %.1f m from him, and what is between is not drawn" % near)
	var c = main.traffic.cars[0]
	main.traffic._send(c, 3, -20.0)
	c.v = 0.0
	h.place(Vector3(c.x + c.half.x + 0.45, 0, c.z), PI * 0.5)
	main.cam.snap_behind(h.heading)
	near = main.cam.arm
	main.traffic.clear()
	ok(near > 2.0, "his back to a car: it does not push the camera (%.1f m)" % near)
	var slow := 0.0
	var fast := 0.0
	var wild := 0.0
	for side in [0.9, -0.9, 2.2, -2.2, 3.1]:
		v = await _behind(side)
		var t := 0.0
		var was: float = main.cam.yaw
		var v0 := turning # (it may be on its way already)
		while t < 1.5 and not _shows(v.chest_at()):
			await step()
			t += TICK
			var v1 := wrapf(main.cam.yaw - was, -PI, PI) / TICK
			was = main.cam.yaw
			fast = maxf(fast, absf(v1))
			wild = maxf(wild, absf(v1 - v0))
			v0 = v1
		slow = maxf(slow, t)
	ok(slow <= 0.75, "one who strikes from out of the picture is in it %.2f s later at the latest" % slow)
	ok(fast < 5.2 and wild < 1.5, "and it goes round softly (%.1f radians a second at most, %.1f more from one picture to the next)" % [fast, wild])
	var off := 0.0
	v = await _behind(2.2)
	var y: float = main.cam.yaw
	for i in 40: # (the thumb turns it slowly the other way)
		main.cam.look(Vector2(0.01, 0.0))
		y -= 0.01
		await step()
		off = maxf(off, absf(wrapf(main.cam.yaw - y, -PI, PI)))
	ok(off < 0.02, "but never against the thumb (%.3f radians)" % off)
	for o in main.vampires:
		o.reset()


## What he can do besides is told him once, when it matters, in the words of what he plays with.
func _told() -> void:
	print("WHAT HE IS TOLD")
	var s = main.story
	for thumb in [true, false]:
		root.get_node("Settings").phone_mode = thumb
		main.begin("street", 1)
		main.traffic.clear()
		s.known.clear()
		s._hint_t = 0.0
		s._hurts = 0
		s._quick = 0
		h.rage.anger = 0.0
		for i in 330: # (what the street says first)
			await step()
		s.running = true
		var said := []
		for n in ["rage", "dash", "heavy"]:
			match n:
				"rage": h.rage.anger = 1.0
				"dash":
					h.rage.anger = 0.0
					s._hurts = 2
					var v = main.vampires[0]
					v.mind.awake = true
					h.safe_t = 9.0
					v.global_position = h.global_position + Vector3(0, 0, 2.4)
					v.strike("ref_claw", v.mind.BLOWS["ref_claw"])
				"heavy": s._quick = 5
			await step()
			await step()
			said.append(main.toast.text if main.toast_busy() and s.known.has(n) else "nothing")
			main._say("", 0.0)
			await step()
			s._hint_t = 0.0
			for i in 90:
				h.safe_t = 9.0
				await step()
				if main.toast.text == said[-1]:
					said[-1] = "twice"
		ok(said[0].contains("full") and said[1].contains("RUN" if thumb else "Shift") and said[2].contains("Hold") and said[2].contains("ATTACK") == thumb, "%s: %s" % ["with a thumb" if thumb else "with keys", "; ".join(said)])
	h.rage.anger = 0.0
	s.known = {"rage": true, "dash": true, "heavy": true}
	for o in main.vampires:
		o.reset()


## One strikes at him from `side` radians off what the camera looks at.
func _behind(side: float) -> Node3D:
	for o in main.vampires:
		o.reset()
	h.place(Vector3(0, 0, -20), 0.0)
	h.health = 100.0
	main.cam.snap_behind(0.0)
	main.cam.since_look = 9.0 # (long before, not at the blow: the thumb's rest does not end in one picture)
	for i in 30:
		var was: float = main.cam.yaw
		await step()
		turning = wrapf(main.cam.yaw - was, -PI, PI) / TICK
	h.safe_t = 5.0
	var v = main.vampires[0]
	v.global_position = h.global_position + Vector3(sin(side), 0, cos(side)) * 2.6
	v.mind.awake = true
	v.model.rotation.y = side + PI
	v.strike("ref_claw", v.mind.BLOWS["ref_claw"])
	return v


## In the last fight one button alone is not enough; the four of them together are.
func _one_button() -> void:
	print("ONE BUTTON IS NOT ENOUGH")
	var lost := {}
	var seen := {}
	var learnt := func(what): seen[what] = true
	main.pack.learnt.connect(learnt)
	for w in [["ATTACK", ["attack"]], ["GUN", ["gun"]], ["KICK", ["kick"]], ["all of them", ["attack attack kick gun", "attack kick gun", "heavy kick gun"]]]:
		lost[w[0]] = 0
		for sd in 3:
			seed(sd * 7 + 1)
			main.begin("street", main.story.FIGHTS.size() - 1)
			main.story.rested = true
			h.bandages = 2
			var bot = Bot.new(main)
			bot.rows = w[1]
			bot.heals = true
			var t := 0.0
			while t < 80.0 and main.story.fight == main.story.FIGHTS.size() - 1 and not h.dead():
				await step(bot)
				t += TICK
			if h.dead():
				lost[w[0]] += 1
			bot.tick(0.6)
	main.pack.learnt.disconnect(learnt)
	# and his rage is no way round it
	var cost := {}
	for w in [["ATTACK", ["attack attack attack attack"]], ["all", ["attack attack kick gun", "attack kick gun", "heavy kick gun"]]]:
		var sum := [0.0]
		var add := func(d, _b, _c): sum[0] += d
		h.hurt.connect(add)
		for sd in 3:
			seed(sd * 7 + 1)
			main.begin("street", main.story.FIGHTS.size() - 1)
			main.story.rested = true
			h.bandages = 2
			h.rage.reset()
			h.rage.anger = 1.0
			var bot = Bot.new(main)
			bot.rows = w[1]
			bot.heals = true
			var t := 0.0
			while t < 60.0 and main.story.fight == main.story.FIGHTS.size() - 1 and not h.dead():
				if main.story.running and h.rage.ready():
					h.rage_down()
				await step(bot)
				t += TICK
			bot.tick(0.6)
		h.hurt.disconnect(add)
		cost[w[0]] = sum[0] / 3.0
	ok(cost["ATTACK"] > 110.0 and cost["all"] < 75.0, "nor is his rage a way round it: ATTACK alone then costs him %d health, all four together %d" % [cost["ATTACK"], cost["all"]])
	ok(lost["ATTACK"] >= 1 and lost["GUN"] >= 1 and lost["KICK"] >= 1 and lost["ATTACK"] + lost["GUN"] + lost["KICK"] >= 6, "the last fight with one button only is lost: ATTACK %d of 3, GUN %d of 3, KICK %d of 3" % [lost["ATTACK"], lost["GUN"], lost["KICK"]])
	ok(lost["all of them"] == 0, "and with all of them won, 3 of 3")
	ok(seen.has("cut") and seen.has("gun") and seen.has("kick"), "they show that they know it, and he is told so")
	main.begin("street", 1)
	ok(main.pack.wise == 0.0, "in the first two fights nobody minds")


## Somebody on foot, as the cars see him.
class Walker:
	extends Node3D
	var velocity := Vector3.ZERO
	var bulk := 1.0
	var model := self
	func alive() -> bool: return true


## Minutes of cars with people in their way, on a street of their own: only the cars are worked out, so an hour passes in
## seconds.
func _cars() -> void:
	print("THE CARS")
	main.begin("dummies")
	var tr = main.traffic
	var real_hero = tr.hero
	var real_folk: Array = tr.folk
	var he := Walker.new()
	var others: Array = [Walker.new(), Walker.new(), Walker.new()]
	for w in [he] + others:
		root.add_child(w)
	tr.hero = he
	var sent := 0
	var back := 0
	var horns := 0
	var kinds := {}
	var paints := {}
	var cars_least := INF
	var hit := INF
	var in_fight := INF
	var jump := 0.0
	var stuck := 0.0
	for sd in 6:
		seed(sd)
		for c in tr.cars:
			c.known = false
		tr.clear()
		tr.rng.seed = sd
		tr.seen = {"sent": 0, "back": 0, "horns": 0, "stops": 0}
		he.position = Vector3(8.0, 0, -20)
		tr.drive(tr.MOST, he.position)
		tr.folk = others if sd % 2 == 1 else []
		var place := Vector3(0, 0, -20)
		for i in 60 * 180:
			if i % 45 == 0:
				for w in [he] + tr.folk:
					var a := randf() * TAU
					w.velocity = Vector3(sin(a), 0, cos(a)) * [0.0, 0.0, 1.9, 4.2, 6.2].pick_random()
			if i % 1200 == 0:
				place = Vector3(0, 0, randf_range(-90.0, 36.0)) # (they are somewhere else)
			tr.fight = place if sd % 2 == 1 and i % 2400 > 1200 else null
			for w: Node3D in [he] + tr.folk:
				var to: Vector3 = w.position + w.velocity / 60.0
				if absf(to.x) > 9.0:
					w.velocity.x *= -1.0
				if absf(to.z - place.z) > 9.0:
					w.velocity.z = -signf(to.z - place.z) * maxf(absf(w.velocity.z), 5.0)
				to = w.position + w.velocity / 60.0
				# (a car is solid: nobody walks into one, nor steps out right before its bumper)
				if not tr.out().any(func(c): return _off(c, to) < 0.36):
					w.position = to
			var was: Array = tr.cars.map(func(c): return [c.on, c.z])
			tr.step(TICK)
			var cars: Array = tr.out()
			for k in tr.cars.size():
				var c = tr.cars[k]
				if c.on and was[k][0]:
					jump = maxf(jump, absf(c.z - was[k][1]) / TICK)
			for x in cars.size():
				var c = cars[x]
				kinds[c.kind] = true
				paints[c.paint] = true
				for y in range(x + 1, cars.size()):
					var o = cars[y]
					cars_least = minf(cars_least, maxf(absf(c.x - o.x) - c.half.x - o.half.x, absf(c.z - o.z) - c.half.y - o.half.y))
				for w in [he] + tr.folk:
					hit = minf(hit, _off(c, w.position) - 0.30)
				if tr.fight != null and i % 1200 > 900 and absf(c.v) > 0.3:
					in_fight = minf(in_fight, absf(c.z - tr.fight.z))
		sent += tr.seen.sent
		back += tr.seen.back
		horns += tr.seen.horns
		tr.fight = null
		tr.folk = []
		he.position = Vector3(11.5, 0, -90)
		he.velocity = Vector3.ZERO
		for i in 60 * 40:
			tr.step(TICK)
			if i > 60 * 14:
				for c in tr.out():
					stuck = maxf(stuck, c.still)
	ok(sent > 150 and back > 100, "18 minutes, six seeds: a car came down the street %d times, %d times one that had been there before" % [sent, back])
	ok(kinds.size() == 3 and paints.size() >= 5, "%d kinds in %d colours" % [kinds.size(), paints.size()])
	ok(cars_least > 0.3, "no two cars ever touched: never nearer than %.2f m" % cars_least)
	ok(hit > 0.0, "none ever drove into anybody who ran about before them: never nearer than %.2f m" % hit)
	ok(jump < 11.0, "they drive and never jump (%.1f m/s at most)" % jump)
	ok(horns > 20, "they stop for people in the road and blow their horns (%d times)" % horns)
	ok(in_fight > 7.0, "none drives nearer than %.0f m past a fight" % in_fight)
	ok(stuck < 3.0, "and with nobody in their way none of them stands about (%.1f s at most)" % stuck)
	tr.clear()
	tr.hero = real_hero
	tr.folk = real_folk
	for w in [he] + others:
		w.queue_free()


## He runs against everything round the edge of the street and must stay in it, and get away again.
func _end_to_end_shut() -> void:
	print("NO WAY OUT, AND NOWHERE TO HANG")
	main.traffic.clear()
	var before := out
	var hung := []
	var z: float = main.street.FIRST_Z + 3.0
	var side := 1.0
	while z < main.street.LAST_Z - 2.0:
		for w in [Vector3(side, 0, 0.0), Vector3(side, 0, 1.0), Vector3(side, 0, -1.0)]:
			var from: Vector3 = main.pack.way.room_near(Vector3(side * 6.0, 0, z))
			h.place(from, atan2(w.x, w.z))
			main.cam.snap_behind(h.heading)
			Input.action_press("forward")
			Input.action_press("sprint")
			for i in 55:
				await step()
				if i == 30:
					h.jump_down()
			Input.action_release("sprint")
			Input.action_release("forward")
			for i in 10:
				await step()
			# back again
			var there: Vector3 = h.global_position
			main.cam.snap_behind(atan2(-w.x, 0.0))
			Input.action_press("forward")
			for i in 45:
				await step()
			Input.action_release("forward")
			if h.global_position.distance_to(there) < 0.5:
				hung.append(there.snapped(Vector3.ONE * 0.1))
		z += 4.7
		side = -side
	for e in [main.street.FIRST_Z + 4.0, main.street.LAST_Z - 4.0]:
		for x in [-11.0, -8.0, -4.0, 0.0, 4.0, 8.0, 11.0]:
			h.place(main.pack.way.room_near(Vector3(x, 0, e)), 0.0 if e > 0.0 else PI)
			main.cam.snap_behind(h.heading)
			Input.action_press("forward")
			Input.action_press("sprint")
			for i in 70:
				await step()
				if i == 25:
					h.jump_down()
			Input.action_release("sprint")
			Input.action_release("forward")
	ok(out == before, "running and jumping against both sides and both ends he stays in the street (%d frames outside)" % (out - before))
	ok(hung.is_empty(), "and always comes away again %s" % [hung if not hung.is_empty() else ""])


## (what the picture costs is counted from the scene itself: without a screen nothing is drawn)
## The red shadows of his body, and how long it lasts.
func _rages() -> void:
	print("HIS RAGE")
	main.begin("fight", 1)
	_tough(true)
	h.safe_t = 99.0
	var there: Array = main.vampires.filter(func(v): return v.alive())
	h.rage.anger = 1.0
	h.rage.let_out()
	var most := 0
	var before := 0
	var bot = Bot.new(main)
	var lasts := 0.0
	var still := 0.0
	var fast := 0.0
	for i in 60 * 20:
		h.health = h.HEALTH
		for v in main.vampires: # (they do not die of wounds in it: a kill lengthens it, and that is looked at below)
			v.health = v.health_max
		if lasts > 1.0 and lasts < 4.0:
			bot.tick(TICK)
		elif bot != null and lasts >= 4.0:
			bot.tick(0.6)
			bot = null
		await step()
		if h.rage.on():
			lasts += TICK
			var ahead: Vector3 = -main.cam.global_basis.z * Vector3(1, 0, 1)
			for s in main.shades.lot:
				if s.sk.visible:
					var by: Vector3 = s.sk.global_position - h.global_position
					before += 1 if by.dot(ahead) < 0.0 else 0
					fast = maxf(fast, s.much)
			most = maxi(most, main.shades.out)
			if lasts > 11.0:
				still = maxf(still, main.shades.lot.reduce(func(a, s): return maxf(a, s.much if s.sk.visible else 0.0), 0.0))
		elif lasts > 1.0:
			break
	# (one brought to his knees loses his head however much health he has, now and then the bot does just that: then it
	# must last so much longer)
	var fell: int = there.filter(func(v): return not v.alive()).size()
	lasts -= fell * h.rage.PER_FOE
	ok(lasts > 12.5 and lasts < 14.0, "it lasts %.1f s%s" % [lasts, "" if fell == 0 else ", and %.1f s more for each of the %d he beheaded" % [h.rage.PER_FOE, fell]])
	ok(most >= 4 and most <= 5 and fast > 0.9, "%d red shadows of his body at once while he fights" % most)
	ok(before == 0, "none of them ever between him and the camera")
	for i in 40:
		await step()
	ok(main.shades.out == 0, "and none half a second after it is over")
	_tough(false)
	# one he kills in it lengthens it, by as much as it says and no more than it may
	h.rage.reset()
	h.rage.anger = 1.0
	h.rage.let_out()
	for i in 240:
		if h.rage.left > 0.0 and h.rage.state == h.rage.RAGE:
			break
		await step()
	var live: Array = main.vampires.filter(func(q): return q.alive())
	var v: Node3D = live[0]
	v.global_position = h.global_position + Vector3(1.6, 0, 0)
	var left: float = h.rage.left
	v.hurt(v.health * 0.5, false, v.global_position + Vector3.UP * 1.3, Vector3.FORWARD, h.global_position)
	ok(v.alive() and h.rage.on() and h.rage.left == left, "a wound in it does not make it longer")
	for k in 9: # (a tough one falls to his knees first, or tears himself loose)
		if v.alive():
			v.hurt(9999.0, true, v.global_position + Vector3.UP * 1.3, Vector3.FORWARD, h.global_position)
	ok(not v.alive() and absf(h.rage.left - left - h.rage.PER_FOE) < 0.01, "one he kills lengthens it by %.1f s" % (h.rage.left - left))
	for i in 9:
		h.rage.spill(h.global_position + Vector3.UP, 30.0, true)
	ok(absf(h.rage._more - h.rage.MORE) < 0.01, "and however many, by %.1f s at the most" % h.rage._more)
	h.rage.reset()
	h.safe_t = 0.0


## So much life that no blow, not even one that takes a head, is the end of any of them.
func _tough(yes: bool) -> void:
	for v in main.vampires:
		v.mind.awake = true
		v.health_max *= 1000.0 if yes else 0.001
		v.health = v.health_max


func _budget() -> void:
	print("WHAT IT COSTS A PHONE")
	main.begin("street", main.story.FIGHTS.size() - 1)
	for s in main.shades.lot: # (his rage and all its red shadows with it)
		s.sk.visible = true
	var draws := 0
	var tris := 0
	var people := 0
	for mi: Node in main.find_children("*", "GeometryInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var mesh: Mesh = mi.mesh if mi is MeshInstance3D else (mi.multimesh.mesh if mi is MultiMeshInstance3D and mi.multimesh != null else null)
		if mesh == null:
			continue
		var n: int = 1 if mi is MeshInstance3D else (main.traffic.MOST if mi.get_parent() == main.traffic else maxi(mi.multimesh.visible_instance_count, 0) if mi.multimesh.visible_instance_count >= 0 else mi.multimesh.instance_count)
		if n == 0:
			continue
		for s in mesh.get_surface_count():
			draws += 1
			if mesh is ArrayMesh:
				var k: int = mesh.surface_get_array_index_len(s)
				tris += (k if k > 0 else mesh.surface_get_array_len(s)) / 3 * n
			else:
				tris += 2 * n
	main.shades.clear()
	ok(draws <= DRAWS, "the biggest fight with everything in the street before him at once: %d draw calls (at most %d)" % [draws, DRAWS])
	ok(tris <= TRIANGLES, "and %d triangles (at most %d)" % [tris, TRIANGLES])


func Settings_() -> Node: # (a script run with -s does not know the autoloads by name)
	return root.get_node("Settings")


func _menu() -> void:
	print("PAUSE")
	var words: Array = main._menu.find_children("*", "Button", true, false).map(func(b): return b.text)
	ok(words.size() >= 6 and "Merrow Street, from the start" in words, "Pause offers: %s" % ", ".join(words))
	var had := [Settings_().sound_volume, Settings_().look_speed]
	var sliders: Array = main._menu.find_children("*", "HSlider", true, false)
	for s: HSlider in sliders:
		s.value = 0.5
	ok(sliders.size() == 2 and Settings_().sound_volume == 0.5 and Settings_().look_speed == 0.5, "and sets the volume and the look speed")
	Settings_().sound_volume = had[0]
	Settings_().look_speed = had[1]
	print("WHAT IS HEARD")
	main.begin("fight", 1)
	main.sound.on = true
	for v in main.vampires:
		v.mind.awake = true
	h.rage.anger = 1.0
	await step()
	var beat: float = main.sound.beat
	h.rage.let_out()
	main.sound.played.clear()
	h.safe_t = 99.0
	for i in 60 * 6:
		h.health = h.HEALTH
		await step()
	ok(beat == 1.0 and main.sound._pulse.stream.loop, "a pulse under the fight")
	ok(main.sound.played.get("heart", 0) >= 5 and main.sound.played.get("breath", 0) >= 1, "in rage his heart (%d beats in 6 s) and his breath" % main.sound.played.get("heart", 0))
	main.sound.on = false
	h.safe_t = 0.0
	main.begin("fight", 1)
	for i in 20:
		await step()
	ok(main.vampires.filter(func(v): return v.alive()).size() == 3 and main.traffic.out().is_empty() and not main.story.on, "a single fight is still there, without cars")
	main.begin("dummies")
	for i in 20:
		await step()
	ok(main.dummies.size() == 3 and main.dummies[0].visible, "and so are the dummies")
	main.begin("street")
	for i in 20:
		await step()
	ok(main.vampires.size() == 1 and main.traffic.many > 0 and not main.dummies[0].visible, "and back to the street")
