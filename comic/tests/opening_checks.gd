extends SceneTree
## What must hold for the opening, from the cellar to Merrow Street, played in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/opening_checks.gd
const TICK := 1.0 / 60.0
const DRAWS := 150
const TRIANGLES := 250000
const Street = preload("res://scripts/street.gd")
var main: Node
var o # opening.gd
var good := 0
var bad := 0
var settings: Node
var controls: Node
# watched the whole time
var slip := 0.0 # metres his hands and boots are off the grips and pegs while he sits
var blind := 0 # frames of a scene without him, her or what it is about in the picture
var in_wall := 0 # frames a camera is in a wall of the cellar or under the road
var leap_ := 0.0 # the most he moved in one frame while it was the player's
var worst := 9.0 # metres between him and a car at the closest
var hilt := 9.0 # how far the sword's hilt is from his face in the pictures from in front, in widths of his head
var cam_off := 9.0 # metres between the camera and a car's side or roof at the closest, less than 0: it is in it
var took := {} # part -> seconds
var lines := {}
var sounds := {}
var overlaps := 0 # a line begun while another was still told
var _was_said := {}


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	good += 1 if yes else 0
	bad += 0 if yes else 1
	print("  ok    " if yes else "  FAIL  ", what)


func _run() -> void:
	seed(5)
	settings = root.get_node("Settings")
	controls = root.get_node("Controls")
	root.size = Vector2i(1560, 720) # (a phone's)
	main = load("res://scenes/street.tscn").instantiate()
	root.add_child(main)
	for i in 12:
		await process_frame
	o = main.opening
	await _first()
	await _whole()
	await _nothing()
	await _bad_driver()
	await _camera()
	await _near_and_rail()
	await _skips()
	await _stops()
	await _triggers()
	await _buttons()
	await _dies()
	await _goes_on()
	_sizes()
	print("%d ok, %d failed" % [good, bad])
	quit(1 if bad else 0)


## One frame, with all that is watched.
func step() -> void:
	var part: String = o.part
	var voice := 0.0 if o.ear == null else float(o.ear._left)
	var before: int = 0 if o.ear == null else _sum(o.ear.lines)
	var was: Vector3 = main.hero.global_position
	await process_frame
	if not o.on:
		return
	took[o.part] = took.get(o.part, 0.0) + TICK
	if o.ear != null:
		if _sum(o.ear.lines) > before and voice > 0.25 and o.part == part:
			overlaps += 1
		for n in o.ear.lines:
			lines[n] = true
		for n in o.ear.played:
			sounds[n] = true
	var b = main.bike
	if b.hero != null and b.on >= 1.0:
		slip = maxf(slip, b.slip())
	if o.ride != null and o.ride.going:
		if o.ride.seen.worst < -0.02 and worst >= -0.02:
			print("    (into a car at %.0f m)" % o.ride.s)
		worst = minf(worst, o.ride.seen.worst)
		cam_off = minf(cam_off, _off_cars())
	if o.part == part and not o.film and (o.ride == null or not o.ride.visible):
		leap_ = maxf(leap_, was.distance_to(main.hero.global_position))
	if b.hero != null and o.film and (o.on_street or [o.part, o._shot] in [["leave", 1], ["bridge", 0], ["her", 2]]):
		hilt = minf(hilt, _hilt_off_face())
	if o.film and o.t > 0.05 and o.part != "title":
		var cam: Camera3D = root.get_camera_3d()
		if cam != o.eye:
			_blind()
		elif o.part in ["leave", "bridge", "come"] or (o.part == "her" and o._shot != 1):
			if not cam.is_position_in_frustum(b.global_position + Vector3.UP * 1.1):
				_blind()
		elif o.part == "her" and not cam.is_position_in_frustum(main._women[0].global_position + Vector3.UP * 1.6):
			_blind()
		var p: Vector3 = cam.global_position
		if p.y < 0.1:
			in_wall += 1
		if o.lair != null and not o.on_street:
			p -= o.Lair.AT
			if absf(p.x) > 4.2 or p.z < -4.5 or p.z > 3.15 or p.y > 2.9:
				in_wall += 1


func _hilt_off_face() -> float:
	var a = main.hero.anim
	var x: Transform3D = a.skel.global_transform * a.bone_at("Head")
	var c: Camera3D = o.eye
	var k: float = main.hero.model.scale.y
	var face := x.origin + x.basis.y.normalized() * 0.10 * k
	var mid := c.unproject_position(face)
	var half := mid.distance_to(c.unproject_position(face + c.global_basis.x * 0.095 * k)) # (half as wide as his head)
	var least := 9.0
	for p in [Vector3(0, 0.105, 0), Vector3(0, -0.105, 0), Vector3(0, 0, -0.16), Vector3(0, 0, -0.08)]:
		var d: Vector2 = c.unproject_position(a.sheath.sword.global_transform * p) - mid
		least = minf(least, (Vector2(d.x, d.y / 1.4).length() - half) / (2.0 * half)) # (a head is higher than it is wide)
	return least


func _off_cars() -> float:
	var least := 9.0
	for c in o.ride.cars:
		var p: Vector3 = o.ride.place(c.s, c.x).affine_inverse() * o.eye.global_position
		least = minf(least, maxf(maxf(absf(p.x) - c.half.x, absf(p.z) - c.half.y), p.y - (2.15 if c.kind == "van" else 1.45)))
	return least


func _blind() -> void:
	blind += 1
	if blind < 4:
		print("    (nothing to see in ", o.part, " at %.2f s)" % o.t)


func _sum(d: Dictionary) -> int:
	return d.values().reduce(func(a, b): return a + b, 0)


## Plays on till `until` says so, or `most` seconds are gone. `plays`: called every frame.
func on_till(until: Callable, most: float, plays := Callable()) -> bool:
	var t := 0.0
	while t < most:
		if until.call():
			return true
		if plays.is_valid():
			plays.call()
		await step()
		t += TICK
	return until.call()


func fresh(from := "lair") -> void:
	settings.saves.erase("opening")
	main.begin("street")
	await process_frame
	main.begin("lair")
	if from != "lair":
		o._go(from)
	main._layout()


func arrived() -> bool:
	return not o.on and main.stage == "street" and main.story.on


# ---------------------------------------------------------------- when it comes
func _first() -> void:
	ok(not o.on and main.story.on, "a test begins on the street")
	ok(not o.seen(), "nobody has seen it yet")
	o.begin()
	main._layout()
	await step()
	ok(o.part == "title" and not main.touch.visible, "the first time it opens with its name, and no buttons over it")
	for i in 40:
		await step()
	_key(KEY_ESCAPE)
	await process_frame
	ok(paused, "Pause works there already")
	main._pause()
	_key(KEY_G)
	await step()
	ok(o.part == "lair", "any key begins")
	ok(o.lair != null and not main.street.visible, "in the cellar; the street is not drawn")
	var free := []
	for p in [Vector3(-1.55, 1, 0.1), Vector3(1.4, 1, -0.2)]:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = o.Lair.AT + p
		free.append(main.get_world_3d().direct_space_state.intersect_point(q).is_empty())
	ok(not false in free, "where he stands nothing else is")


# ---------------------------------------------------------------- played well, from end to end
func _whole() -> void:
	await fresh()
	settings.phone_mode = true
	controls._phone = true
	controls.last = "touch"
	main._layout()
	took.clear()
	ok(await on_till(func(): return o.part == "take", 40.0), "first a scene: who he is (%.1f s)" % took.get("lair", 0.0))
	ok(lines.has(1) and lines.has(2) and lines.has(3) and lines.has(4), "in it he tells his name, the shop, his weapons and Tess")
	ok(not main.hero.anim.sheath.sword.visible and not main.hero.pistol.gun.visible and o.lair.sword.visible, "his sword and pistol lie on the bench, not on him")
	ok(not o.film and main.cam.current, "then he is the player's, with the camera of the game")
	var asked := {}
	var used := {}
	var play := func() -> void:
		asked[o.hud.task] = true
		if o._doing != "":
			main.touch.stick = Vector2.ZERO
			return
		if o._within() != "":
			if main.touch.use != "":
				used[main.touch.use] = main.touch.buttons().has("use")
			main.touch.stick = Vector2.ZERO
			if o.t > 0.5 and main.touch.use != "":
				main.touch.use_down.emit()
		else:
			main.touch.stick = o._toward(o._way_to(o._next_thing()), 1.0)
	ok(await on_till(func(): return o.part == "leave", 40.0, play), "he walks to them, takes them and gets on (%.1f s)" % took.get("take", 0.0))
	main.touch.stick = Vector2.ZERO
	ok(asked.size() >= 6 and used.size() == 3 and not false in used.values(), "each step is told, and USE is there for each: %s" % [used.keys()])
	ok(main.hero.anim.sheath.sword.visible and main.hero.pistol.gun.visible and not o.lair.sword.visible, "sword and pistol are on him now")
	ok(leap_ < 0.12, "and he never jumped from one place to another (%.3f m in a frame)" % leap_)
	ok(await on_till(func(): return o.part == "out", 12.0), "he gets on, starts it, the door opens and he rides out (%.1f s)" % took.get("leave", 0.0))
	ok(o.lair == null, "the cellar is freed")
	ok(o.ride.visible and not o.film, "the road is the player's")
	# steering
	var x: float = o.ride.x
	main.touch.stick = Vector2(-0.8, 0)
	for i in 30:
		await step()
	ok(o.ride.x > x + 1.0, "the thumb to the left leans him to the left (%.1f m in half a second)" % (o.ride.x - x))
	x = o.ride.x
	main.touch.stick = Vector2(0.8, 0)
	for i in 40:
		await step()
	ok(o.ride.x < x - 1.0, "and to the right to the right")
	main.touch.stick = Vector2.ZERO
	await _secs(1.0)
	var v: float = o.ride.v
	main.touch.run_on = true
	await _secs(1.6)
	ok(o.ride.v > v + 5.0, "FAST held: from %.0f to %.0f m/s" % [v, o.ride.v])
	main.touch.run_on = false
	main.touch.stick = Vector2(0, -1)
	await _secs(2.0)
	ok(o.ride.v < o.Ride.CRUISE - 3.0 and o.ride.v > 8.0, "and back slows him, but he never stands (%.0f m/s)" % o.ride.v)
	main.touch.stick = Vector2.ZERO
	var fine := func(): _rides_well()
	ok(await on_till(func(): return o.part == "bridge", 60.0, fine), "to the bridge")
	ok(await on_till(func(): return o.part == "over", 12.0, fine), "a scene on it, with the cars coming out")
	ok(await on_till(func(): return o.part == "her", 60.0, fine), "and on over it into the city")
	var her: Node3D = main._women[0]
	await _secs(1.8)
	ok(o._shot == 1 and lines.has(8) and her.visible and her.model.visible, "\"She smiled at me\": and one sees her face")
	ok(absf(her.global_position.y - o.ride.place(o.HERS, 0.0).origin.y - 0.16) < 0.06, "she stands on the pavement")
	ok(await on_till(func(): return o.part == "city", 12.0), "then he rides on")
	ok(await on_till(func(): return o.part == "come", 40.0, fine), "down the street into Harrow Point")
	main.touch.stick = Vector2.ZERO
	ok(await on_till(func(): return o.on_street, 8.0), "he turns off")
	ok(o.ride == null and main.street.visible, "onto Merrow Street; the road is freed")
	ok(await on_till(arrived, 14.0), "stops, gets off, and the game goes on")
	var h = main.hero
	var at: Vector3 = main.bike.global_position
	ok(at.distance_to(main.Bike.PARK) < 0.01 and main.bike.hero == null, "his motorcycle stands where it always stands")
	ok(h.global_position.distance_to(main.bike.at(main.Bike.BESIDE)) < 0.4 and main.cam.current and not h.posed.is_valid(), "he stands beside it, and he is the player's")
	ok(o.seen(), "and it is remembered that it was seen")
	ok(main.vampires.size() == 1 and main.vampires[0] == main._women[0] and main.pack.on == false, "the woman in red waits down the street")
	ok(not o._tail.is_empty(), "his last line goes on over the first steps")
	h.stick = Vector2.ZERO
	main.touch.stick = Vector2(0, 1)
	var from: Vector3 = h.global_position
	for i in 90:
		await process_frame
	ok(h.global_position.z > from.z + 1.0, "he walks off down the street (%.1f m)" % (h.global_position.z - from.z))
	main.touch.stick = Vector2.ZERO
	for i in 260:
		await process_frame
	ok(o._tail.is_empty() and o.get_child_count() == 1, "then nothing of the opening is left")
	var whole := 0.0
	for p in took:
		whole += took[p]
	print("    ", took.keys().map(func(p): return "%s %.1f" % [p, took[p]]), " all of it %.0f s" % whole)
	var ride_: float = took.out + took.bridge + took.over + took.her + took.city
	ok(took.lair + took.take + took.leave > 22.0 and took.lair + took.take + took.leave < 60.0 and ride_ > 45.0 and ride_ < 75.0, "the cellar took %.0f s, the ride %.0f s" % [took.lair + took.take + took.leave, ride_])
	ok(lines.size() == 10 and overlaps == 0, "he told every line (the last after it), and none over another (%d)" % overlaps)
	ok(["lair_door", "bike_start", "bike_stop", "bike_stand", "bike_switch", "paper"].all(func(n): return sounds.has(n)), "door, engine, stand and switch were heard")
	ok(hilt > 0.0, "from in front the sword's hilt never touches his face (%.2f of a head's width off it at the nearest)" % hilt)
	ok(slip < 0.03, "his fists and boots never left grips and pegs by more than %.1f cm" % (slip * 100.0))
	ok(blind == 0, "no picture of a scene without what it is about (%d frames)" % blind)
	ok(in_wall == 0, "no camera in a wall or under the road (%d frames)" % in_wall)
	settings.phone_mode = false


## Round the cars, a little fast.
func _rides_well() -> void:
	if o.ride == null or o.film:
		return
	main.touch.stick = Vector2(-o.ride._by_itself(), 0.8)


func _secs(s: float) -> void:
	for i in int(s * 60.0):
		await step()


# ---------------------------------------------------------------- those who do not play
func _nothing() -> void:
	controls.last = "keys"
	await fresh()
	took.clear()
	ok(await on_till(arrived, 200.0), "one who touches nothing at all gets there too: Dominic does it himself")
	var whole := 0.0
	for p in took:
		whole += took[p]
	print("    ", took.keys().map(func(p): return "%s %.1f" % [p, took[p]]), " all of it %.0f s" % whole)
	ok(took.take < 60.0, "in the cellar he waits a while first (%.0f s with all he does there)" % took.take)


## The camera behind him keeps out of the cars, however he rides.
func _camera() -> void:
	for way in ["fast", "from side to side"]:
		for sd in [7, 8]:
			await fresh("out")
			o.ride.rng.seed = sd
			cam_off = 9.0
			settings.phone_mode = true
			var t := 0.0
			var passed := 0
			while o.on and not o.on_street and t < 100.0:
				if o.ride != null and not o.film:
					main.touch.stick = Vector2(sin(t * 1.7) if way != "fast" else -o.ride._by_itself(), 1.0)
				await step()
				t += TICK
				if o.ride != null:
					passed = maxi(passed, o.ride.cars.filter(func(c): return c.s < o.ride.s).size())
			ok(cam_off > 0.2 and passed > 0, "riding %s, the camera is never in a car (%.2f m from one at the closest)" % [way, cam_off])
	settings.phone_mode = false
	main.touch.stick = Vector2.ZERO


## What a hair's breadth gives, and what the rail costs.
func _near_and_rail() -> void:
	await fresh("over")
	var r = o.ride
	settings.phone_mode = true
	r.stay_clear = [[0.0, 9999.0]]
	r.cars.clear()
	main.touch.stick = Vector2.ZERO
	await _secs(1.2)
	var calm: float = r.v
	r._car(r.s + 30.0, r.x + 2.0, -10.0)
	r.stay_clear = []
	r._car(r.s + 30.0, r.x + 2.0, -10.0)
	r.stay_clear = [[0.0, 9999.0]]
	var most := 0.0
	for i in 120:
		await step()
		most = maxf(most, r.v)
	ok(r.seen.near == 1 and most > calm + 6.0, "a hair's breadth carries him along: %.0f m/s, from %.0f" % [most, calm])
	await _secs(2.0)
	ok(absf(r.v - calm) < 1.0, "for a moment only")
	var least := 99.0
	main.touch.stick = Vector2(1.0, 0.0)
	for i in 150:
		await step()
		if o.part == "over":
			least = minf(least, r.v)
	ok(r.seen.scrape > 0 and least < calm - 6.0 and least > 5.0, "the rail slows him to %.0f m/s, and does not stop him" % least)
	main.touch.stick = Vector2.ZERO
	settings.phone_mode = false


func _bad_driver() -> void:
	await fresh("out")
	worst = 9.0
	cam_off = 9.0
	var n := 0
	var hits := 0
	var scrapes := 0
	var least := 99.0
	var t := 0.0
	var drives := func() -> void: # full speed at the nearest car, else at the rail
		main.touch.stick = Vector2.ZERO
		if o.ride == null or o.film:
			return
		var to := 9.0
		var near := 60.0
		for c in o.ride.cars:
			if c.s > o.ride.s and c.s - o.ride.s < near:
				near = c.s - o.ride.s
				to = c.x
		o.ride.steer = clampf((to - o.ride.x) * 0.8, -1.0, 1.0)
		main.told_stick = Vector2(-o.ride.steer, 1.0)
	settings.phone_mode = true
	while o.on and t < 160.0:
		drives.call()
		main.touch.stick = main.told_stick if o.ride != null and not o.film else Vector2.ZERO
		await step()
		t += TICK
		if o.ride != null:
			hits = o.ride.seen.hit
			scrapes = o.ride.seen.scrape
			if not o.film and o.t > 2.0:
				least = minf(least, o.ride.v)
		n += 1
	settings.phone_mode = false
	main.touch.stick = Vector2.ZERO
	ok(arrived(), "one who aims at every car gets there too (%.0f s)" % t)
	ok(hits >= 4, "he had to be wrenched past %d times and met the edge %d times" % [hits, scrapes])
	ok(worst > -0.02, "and never went through one (%.2f m at the closest)" % worst)
	ok(least > 5.0, "nor stood still (%.0f m/s at the slowest)" % least)
	ok(cam_off > 0.2, "nor did the camera go into one (%.2f m)" % cam_off)
	# along the rail the whole way
	await fresh("out")
	settings.phone_mode = true
	t = 0.0
	while o.on and t < 160.0:
		main.touch.stick = Vector2(1.0, 0.0)
		await step()
		t += TICK
		if o.ride != null:
			scrapes = o.ride.seen.scrape
	settings.phone_mode = false
	main.touch.stick = Vector2.ZERO
	ok(arrived() and scrapes >= 5, "one who leans on the rail all the way too (%d times against it)" % scrapes)


# ---------------------------------------------------------------- skipping
func _skips() -> void:
	var all := []
	for p in o.PARTS.slice(1):
		for at in [0.05, 1.1, 2.6]:
			await fresh(p)
			for i in int(at * 60.0):
				await step()
			if o.part != p: # (it was shorter than that)
				continue
			o.skip_down()
			await step()
			o.skip_up()
			await step()
			var next: String = o.PARTS[mini(o.PARTS.find(p) + 1, o.PARTS.size() - 1)]
			if p != "come" and o.part != next or p == "come" and not arrived():
				all.append("%s at %.1f led to %s" % [p, at, o.part])
	ok(all.is_empty(), "SKIP, tapped, ends the part he is in, whenever it is pressed %s" % [all])
	all = []
	for p in o.PARTS.slice(1):
		for at in [0.05, 1.7]:
			await fresh(p)
			for i in int(at * 60.0):
				await step()
			o.skip_down()
			var t := 0.0
			while o.on and t < 1.5:
				await step()
				t += TICK
			o.skip_up()
			await process_frame
			var h = main.hero
			if not arrived() or h.global_position.distance_to(Vector3(10.7, 0.15, -81.0)) > 0.3 or h.posed.is_valid() or not main.cam.current or not main.street.visible or o.lair != null or o.ride != null or not h.anim.sheath.sword.visible or not h.pistol.gun.visible or main.bike.global_position.distance_to(main.Bike.PARK) > 0.01:
				all.append("%s at %.1f" % [p, at])
	ok(all.is_empty(), "held, it goes to Merrow Street from everywhere, and all is as it should be there %s" % [all])
	ok(o.seen(), "and it does not come again")
	# every part skipped one after the other
	await fresh()
	for i in 12:
		if o.on:
			o.skip_down()
			await step()
			o.skip_up()
			await step()
	ok(arrived(), "tapped again and again it leads there as well")
	# while he takes something
	await fresh("take")
	main.hero.place(o._thing("sword"), 0.0)
	await step()
	o.use()
	await _secs(0.9)
	ok(o._doing == "sword", "(his hand is on its way)")
	o.skip_down()
	await step()
	o.skip_up()
	await _secs(1.0)
	ok(o.part == "leave" and main.hero.anim.sheath.mode == 0 and main.bike.hero == main.hero, "skipped with his hand on the sword he sits on the motorcycle with it on his back")


# ---------------------------------------------------------------- Pause, and Controls, anywhere
func _stops() -> void:
	var all := []
	for p in o.PARTS.slice(1):
		await fresh(p)
		await _secs(0.8)
		if o.part != p:
			continue
		var t: float = o.t
		var s: float = o.ride.s
		_key(KEY_ESCAPE)
		for i in 20:
			await process_frame
		var held: bool = paused and absf(o.t - t) < 0.04 and absf(o.ride.s - s) < 1.0
		main._menu_button("Controls").pressed.emit()
		await process_frame
		held = held and main.page.visible
		main.page.shut()
		main._back_to_menu()
		main._pause()
		await step()
		await step()
		if not held or paused or o.part != p or o.t <= t:
			all.append(p)
	ok(all.is_empty(), "Pause and Controls stop every part, and it goes on where it was %s" % [all])
	await fresh("lair")
	o.skip_down()
	await step()
	main._pause()
	await process_frame
	main._pause()
	await _secs(1.5)
	ok(o.part == "lair", "SKIP let go during Pause skips nothing afterwards")
	await fresh("bridge")
	await _secs(0.5)
	main._pause()
	main._menu_button("Merrow Street, from the start").pressed.emit()
	await process_frame
	ok(arrived() and not paused, "Pause leads from anywhere to Merrow Street")
	main._pause()
	main._menu_button("From the lair").pressed.emit()
	await process_frame
	ok(o.on and o.part == "lair" and not paused, "and from the street back to the lair")
	main._pause()
	main._menu_button("Practice dummies").pressed.emit()
	await process_frame
	ok(not o.on and main.stage == "dummies" and main.hero.global_position.x < 50.0 and main.street.visible, "or out of it to anything else")


# ---------------------------------------------------------------- keys, controllers, thumbs
func _buttons() -> void:
	# keys, and his own: SKIP is whatever Camera is
	await fresh("out")
	_key(KEY_A, true)
	await _secs(0.5)
	ok(o.ride.steer > 0.5, "the key for left steers left")
	_key(KEY_A, false)
	_key(KEY_C, true)
	await _secs(0.1)
	_key(KEY_C, false)
	await step()
	ok(o.part == "bridge", "C skips a part")
	_key(KEY_C, true)
	await _secs(0.9)
	_key(KEY_C, false)
	ok(arrived(), "C held skips all")
	await fresh("take")
	main.hero.place(o._thing("pistol"), 0.0)
	await _secs(0.2)
	ok("pistol" in o.hud.task and not "{" in o.hud.task, "with keys it says which: %s" % o.hud.task)
	_key(KEY_J, true)
	await step()
	_key(KEY_J, false)
	if o._doing == "": # (attack is on the mouse there)
		o.does("attack", true)
	ok(o._doing == "pistol", "and that takes it")
	# a controller
	await fresh("out")
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_X
	e.axis_value = 1.0
	Input.parse_input_event(e)
	await _secs(0.5)
	ok(o.ride.steer < -0.5, "the stick of a controller steers")
	e = e.duplicate()
	e.axis_value = 0.0
	Input.parse_input_event(e)
	await _secs(0.1)
	_pad(JOY_BUTTON_Y, true)
	await _secs(0.1)
	_pad(JOY_BUTTON_Y, false)
	await step()
	ok(o.part == "bridge", "and its Camera button skips")
	# a thumb
	settings.phone_mode = true
	controls._phone = true
	controls.last = "touch"
	await fresh("out")
	await step()
	var b: Dictionary = main.touch.buttons()
	ok(b.keys().size() == 3 and b.has("skip") and b.has("pause") and b.run[2] == "FAST", "on a phone: SKIP, Pause and FAST, nothing else")
	_touch(3, b.run[0], true)
	await _secs(0.4)
	ok(o.ride.gas > 0.9, "FAST, held")
	_touch(4, Vector2(200, 500), true)
	_drag(4, Vector2(290, 500))
	await _secs(0.3)
	ok(o.ride.steer < -0.8 and o.ride.gas > 0.9, "and the other thumb steers at the same time")
	_touch(3, b.run[0], false)
	_touch(4, Vector2(290, 500), false)
	_touch(5, b.skip[0], true)
	await step()
	_touch(5, b.skip[0], false)
	await step()
	ok(o.part == "bridge", "SKIP, tapped")
	_touch(5, b.skip[0], true)
	await _secs(0.9)
	_touch(5, b.skip[0], false)
	await process_frame
	ok(arrived() and main.touch.buttons().size() > 6 and main.touch.buttons().has("cam"), "SKIP, held: and on the street all his buttons are back")
	settings.phone_mode = false


## A trigger in, and let go: as a controller sends it, through everything that listens.
func _trigger(x: float, axis := JOY_AXIS_TRIGGER_RIGHT) -> void:
	for d in [0.2, 0.7, 1.0] if x > 0.5 else [0.5, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.axis = axis
		e.axis_value = d
		Input.parse_input_event(e)
		await step()


# ---------------------------------------------------------------- RT, and whatever else he puts on a trigger
func _triggers() -> void:
	settings.phone_mode = false
	controls._phone = false
	for order in [["pistol", "sword"], ["sword", "pistol"]]:
		await fresh("take")
		_pad(JOY_BUTTON_DPAD_LEFT, true) # (from here on he plays with a controller)
		_pad(JOY_BUTTON_DPAD_LEFT, false)
		await step()
		for n in order:
			main.hero.place(o._thing(n), 0.0)
			await _secs(0.2)
			ok(n in o.hud.task and controls.word("a5") in o.hud.task, "with a controller it says %s" % o.hud.task)
			await _trigger(1.0)
			ok(o._doing == n, "and RT takes the %s" % n)
			await _trigger(0.0)
			await _secs(4.0)
			ok(o.took.has(n) and o._doing == "", "(he has it)")
			if not o.took.has(n): # (so that getting on is a check of its own)
				_pad(JOY_BUTTON_X, true)
				_pad(JOY_BUTTON_X, false)
				await _secs(4.0)
		main.hero.place(main.bike.global_position + Vector3(-0.85, 0, 0.0), 0.0)
		await _secs(0.2)
		ok(o._within() == "bike" and controls.word("a5") in o.hud.task, "at the motorcycle it says %s" % o.hud.task)
		await _trigger(1.0)
		ok(o.part == "leave", "and RT gets on")
		await _trigger(0.0)
	await fresh("take")
	await _secs(1.0)
	ok("sword" in o.hud.task, "from the bench, the sword is named first: %s" % o.hud.task)
	# the title: any trigger, and that press does nothing more
	for axis in [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_TRIGGER_LEFT]:
		await fresh("title")
		await _secs(0.5)
		await _trigger(1.0, axis)
		await _trigger(0.0, axis)
		ok(o.part == "lair", "a trigger begins the story")
	# SKIP is wherever he puts Camera, FAST wherever he puts Run
	var list: Dictionary = controls.pad_list("standard")
	controls.put(list, "cam", 0, "a5")
	await fresh("out")
	await _secs(0.3)
	await _trigger(1.0)
	ok(o.part == "out" and o.skipping >= 0.0, "SKIP on a trigger: it is in")
	await _trigger(0.0)
	ok(o.part == "bridge", "let go, a part is skipped")
	await _trigger(1.0)
	await _secs(0.9)
	await _trigger(0.0)
	ok(arrived(), "and held, all")
	controls.reset("standard")
	list = controls.pad_list("standard")
	controls.put(list, "sprint", 0, "a4")
	await fresh("out")
	await _secs(0.3)
	await _trigger(1.0, JOY_AXIS_TRIGGER_LEFT)
	await _secs(0.4)
	ok(o.ride.gas > 0.9, "FAST on a trigger")
	await _trigger(0.0, JOY_AXIS_TRIGGER_LEFT)
	await _secs(1.0)
	ok(o.ride.gas < 0.5, "and let go, no more")
	controls.reset("standard")


# ---------------------------------------------------------------- dying is no way back to it
func _dies() -> void:
	main.begin("street")
	for i in 5:
		await process_frame
	main.hero.health = 1.0
	main.hero.struck_by(50.0, main.hero.global_position + Vector3(0, 0, 1), "claw")
	for i in 120:
		await process_frame
	ok(main.hero.dead(), "(he is dead)")
	_key(KEY_G)
	await process_frame
	await process_frame
	ok(not o.on and main.stage == "street" and main.hero.global_position.z < -80.0, "who dies on Merrow Street begins on Merrow Street")
	ok(o.seen(), "(and it stays seen)")


# ---------------------------------------------------------------- where he was the last time
const Progress = preload("res://scripts/progress.gd")


## The page is opened anew, with that in the browser's store.
func _title_with(text: String, seen := false) -> void:
	Progress.fake = text
	settings.saves.erase("opening")
	if seen:
		settings.saves["opening"] = {"seen": true}
	Progress.on = false
	main.begin("street")
	Progress.on = true
	o.begin("title")
	main._layout()
	await _secs(0.5)


func _ways() -> Array:
	return o._choices.get_children().map(func(b): return b.text) if o.asks() else []


func _goes_on() -> void:
	print("WHERE HE WAS THE LAST TIME")
	var S = main.story
	# every chapter is kept as it begins, and offered the next time
	var all := []
	for n in S.CELLAR + 1:
		Progress.fake = ""
		main.begin("street", n)
		await _secs(0.2)
		var kept: String = Progress.fake
		await _title_with(kept)
		var name_: String = ["Merrow Street", "Merrow Street", "Merrow Street", "Merrow Street", "The doorman", "The club", "The cold room", "Vesper"][n]
		var w := _ways()
		if w != ["Go on: " + name_, "From the start"] or Progress.fake != kept:
			all.append([n, kept, w])
			continue
		o._choices.get_child(0).pressed.emit()
		await _secs(0.3)
		if o.on or S.fight != n or main.stage != "street" or not S.on or o.lair != null or o.ride != null:
			all.append([n, S.fight])
	ok(all.is_empty(), "each chapter, and each fight of the street, is remembered as it begins, and there he goes on %s" % [all])
	# and those one comes to by playing
	Progress.fake = ""
	main.begin("street", 2)
	S._after()
	var third: String = Progress.fake
	S._after()
	var door: String = Progress.fake
	S.into_the_club()
	var club: String = Progress.fake
	S.into_the_cold()
	var cold: String = Progress.fake
	S.into_the_cellar()
	ok([third, door, club, cold, Progress.fake].map(func(t): return Progress.CHAPTERS.find_key(Progress.CHAPTERS[JSON.parse_string(t).at])) == ["street", "doorman", "club", "cold", "vesper"] and int(JSON.parse_string(third).fight) == 3, "so it is as one leads to the next")
	main.begin("dummies")
	main.begin("fight", 1)
	ok("vesper" in Progress.fake, "the single fights change nothing in it")
	# from the start
	await _title_with(Progress.fake)
	await _secs(30.0)
	ok(o.part == "title", "while he is asked it does not go on by itself")
	o._choices.get_child(1).pressed.emit()
	await step()
	ok(o.part == "lair" and "vesper" in Progress.fake, "from the start: the first picture; and till he plays again it stays what it was")
	# nothing there, or nothing one can use
	all = []
	for t in ["", " ", "nonsense", "{", "[]", "7", "null", "{\"v\":1}", "{\"v\":1,\"at\":5}", "{\"v\":1,\"at\":null}", "{\"at\":{\"x\":1}}", "{\"v\":9,\"at\":\"the moon\",\"more\":[1,2]}", "x".repeat(30000)]:
		await _title_with(t)
		if not _ways().is_empty() or o.hud.asks or Progress.fake != t:
			all.append([t.left(30), _ways()])
			continue
		_key(KEY_K)
		await _secs(0.1)
		if o.part != "lair":
			all.append([t.left(30), o.part])
	ok(all.is_empty(), "with nothing kept, something broken, or a chapter this version does not know: any button begins, as the first time %s" % [all])
	await _title_with("", true)
	ok(_ways() == ["Go on: Merrow Street", "From the start"], "who played before this was kept goes on to Merrow Street")
	all = []
	for t in ["{\"at\":\"street\",\"fight\":99}", "{\"at\":\"street\",\"fight\":-3}", "{\"at\":\"street\",\"fight\":\"x\"}", "{\"at\":\"street\",\"fight\":1e300}", "{\"at\":\"street\"}"]:
		await _title_with(t)
		if _ways().is_empty():
			all.append(t)
			continue
		o._choices.get_child(0).pressed.emit()
		await _secs(0.1)
		if o.on or S.fight < 0 or S.fight > 3:
			all.append([t, S.fight])
	ok(all.is_empty(), "a fight there is not is one there is %s" % [all])
	# from a later version: what it knows is used, and what it does not know stays
	await _title_with("{\"v\":3,\"at\":\"club\",\"fight\":0,\"stars\":[1,2]}")
	var w := _ways()
	o._choices.get_child(0).pressed.emit()
	await step()
	S.into_the_cold()
	var d: Dictionary = JSON.parse_string(Progress.fake)
	ok(w[0] == "Go on: The club" and d.at == "cold" and d.v == 3 and d.stars == [1.0, 2.0], "from a later version: he goes on, and what is not understood is kept %s" % Progress.fake)
	# by hand
	all = []
	for way in ["touch", "keys", "keys, the other", "pad", "pad, start", "mouse"]:
		settings.phone_mode = way == "touch"
		controls._phone = settings.phone_mode
		controls.last = {"touch": "touch", "keys": "keys", "keys, the other": "keys", "mouse": "keys", "pad": "pad", "pad, start": "pad"}[way]
		await _title_with("{\"v\":1,\"at\":\"vesper\",\"fight\":0}")
		var b: Button = o._choices.get_child(0)
		if way in ["touch", "mouse"]:
			_touch(0, Vector2(300, 200), true) if way == "touch" else _click(Vector2(300, 200), true)
			await _secs(0.1)
			_touch(0, Vector2(300, 200), false) if way == "touch" else _click(Vector2(300, 200), false)
			await _secs(0.1)
			if not o.asks():
				all.append(way + ": beside it")
			for down in [true, false]:
				_click(b.get_global_rect().get_center(), down, way == "touch")
				if way == "touch":
					_touch(0, b.get_global_rect().get_center(), down)
				await _secs(0.1)
		elif way.begins_with("pad"):
			_pad(JOY_BUTTON_X, true)
			_pad(JOY_BUTTON_X, false)
			await _secs(0.1)
			if not o.asks():
				all.append(way + ": another button")
			for down in [true, false]:
				_pad(JOY_BUTTON_START if way == "pad, start" else JOY_BUTTON_A, down)
				await _secs(0.1)
		else:
			_key(KEY_K)
			await _secs(0.1)
			if way != "keys":
				_key(KEY_RIGHT)
				await _secs(0.1)
			_key(KEY_ENTER)
			await _secs(0.2)
		await _secs(0.2)
		if way == "keys, the other" and o.part != "lair" or way != "keys, the other" and (o.on or S.fight != S.CELLAR) or paused:
			all.append([way, o.part, S.fight, paused])
	ok(all.is_empty(), "with a finger, the mouse, keys and a controller %s" % [all])
	Progress.fake = null
	settings.phone_mode = false
	controls._phone = false


func _click(at: Vector2, down: bool, by_finger := false) -> void:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION if by_finger else 0
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	e.pressed = down
	Input.parse_input_event(e)


# ---------------------------------------------------------------- how much it is
func _sizes() -> void:
	var bytes := 0
	for f in ["res://assets/opening/", "res://assets/opening/audio/"]:
		for n in DirAccess.get_files_at(f):
			if not n.ends_with(".import"):
				bytes += FileAccess.get_file_as_bytes(f + n).size()
	ok(bytes < 5000000, "its files are %.1f MB" % (bytes / 1e6))
	ok(["title", "lair", "take", "leave", "out", "bridge", "over", "her", "city", "come"] == o.PARTS, "(ten parts)")


func _key(k: int, down = null) -> void:
	for d in [true, false] if down == null else [down]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = d
		Input.parse_input_event(e)


func _pad(b: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


func _touch(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * at
	e.pressed = down
	Input.parse_input_event(e)


func _drag(i: int, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * to
	Input.parse_input_event(e)
