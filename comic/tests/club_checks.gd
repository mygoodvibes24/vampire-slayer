extends SceneTree
## What must hold inside The Lantern, played in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/club_checks.gd
const Bot = preload("res://tests/club_bot.gd")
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
var hidden := 0 # pictures in the hall, the camera in its wall or not, that something is drawn between it and him
var most_alive := 0
var out := 0 # pictures somebody was outside the rooms, or off the ground of the fight
var out_at := ""
var sunk := 0.0
var behind := 0 # and the same elsewhere: the walls are seen from inside only, so it looks through them
var in_wall := 0 # pictures the camera was in a wall while they fight
var wall_at := ""
var unseen := 0 # pictures something solid stood between the camera and his head, the wall it stands in left out
var unseen_at := ""
var pictures := 0
var most := [0, 0, "", ""]
var _ball := PhysicsShapeQueryParameters3D.new()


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
	for i in 20:
		await process_frame
	main.opening.stop()
	root.get_node("Settings").phone_mode = true
	main._layout()
	h = main.hero
	c = main.story.club
	ok(c.next.is_valid(), "behind the staff door it goes on")
	c.next = Callable() # (here it ends with the card, but for _staff_door(); the way on is played in cold_checks.gd)
	await _in_from_the_street()
	await _hall()
	await _curtain()
	await _across()
	await _with_her()
	await _all_over_it()
	await _from_the_first_second()
	await _fight()
	await _struck_down()
	await _she_leaves()
	await _staff_door()
	await _by_hand()
	await _to_and_fro()
	await _in_one_breath()
	ok(out == 0, "nobody was ever outside it, nor off the ground of a fight (%d pictures%s)" % [out, out_at])
	ok(sunk < 0.02, "nobody sank into the floor (%.3f m)" % sunk)
	ok(in_wall == 0, "in the fight the camera was never in a wall (%d%s)" % [in_wall, wall_at])
	ok(hidden == 0, "in the hall, wherever the camera stands, he is seen: nothing with its face to it is between them (%d)" % hidden)
	ok(most_alive <= 4, "never more than four at him at once (%d)" % most_alive)
	ok(unseen == 0, "and nowhere stood a wall between it and him (%d of %d pictures%s)" % [unseen, pictures, unseen_at])
	ok(most[0] <= DRAWS, "at the most %d draw calls (%s; at most %d)" % [most[0], most[2], DRAWS])
	ok(most[1] <= TRIANGLES, "and %d triangles (%s; at most %d)" % [most[1], most[3], TRIANGLES])
	print("  (outside the fights it stood in a wall, and looked through it, in %d of %d pictures)" % [behind, pictures])
	print("\n%d ok, %d failed" % [good, bad])
	quit(1 if bad > 0 else 0)


func step(bot = null) -> void:
	if bot != null:
		bot.play(TICK)
	await process_frame
	watch()


func watch() -> void:
	if not c.on() or c.part == c.DONE or c.rooms == null:
		return
	pictures += 1
	for v in [h] + main.vampires.filter(func(q): return q.alive() and q.model.visible):
		var p: Vector3 = c.Club.within(v.global_position)
		sunk = maxf(sunk, -p.y)
		var a: Rect2 = c.Club.AREA.grow(0.02) if c.rooms.ringed else Rect2(-11.9, -14.2, 23.8, 40.1)
		var q := Vector2(p.x, p.z)
		if v != h and (v.state == v.CLIMB or main.pack.way.solid(v.global_position)): # (in the middle of his leap over a table)
			continue
		if not a.has_point(q) or p.z < -0.3 and absf(p.x) > 1.9 or p.z > -0.3 and p.z < 0.0 and absf(p.x) > 1.15:
			out += 1
			out_at = "; last %s at %s in %s" % [v.name, p, c.NAMES[c.part]]
	if c.part == c.FIGHT:
		most_alive = maxi(most_alive, main.vampires.filter(func(v): return v.alive()).size())
	if pictures % 20 == 0:
		_cost()
	if not main.cam.current:
		return
	var eye: Vector3 = main.cam.global_position
	_ball.transform = Transform3D(Basis(), eye)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var inside: bool = space.intersect_shape(_ball, 1).size() > 0
	behind += 1 if inside and c.part != c.FIGHT else 0
	if inside and c.part == c.FIGHT:
		in_wall += 1
		wall_at = "; last at %s, he at %s" % [c.Club.within(eye), c.Club.within(h.global_position)]
	if c.part == c.HALL and _faces_between(eye, h.global_position + Vector3.UP * 1.45):
		hidden += 1
	# (a wall is seen from inside only: what the ray enters by its face is before him, what it comes out of is not drawn)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, h.global_position + Vector3.UP * 1.6, 1))
	if not hit.is_empty() and not inside:
		unseen += 1
		unseen_at = "; last at %s, he at %s" % [c.Club.within(eye), c.Club.within(h.global_position)]


## Is any face of the hall that is turned to `a` between `a` and `b`? (They are all one-sided.)
var _hall_faces := PackedVector3Array()
func _faces_between(a: Vector3, b: Vector3) -> bool:
	if _hall_faces.is_empty():
		_hall_faces = c.rooms.hall.mesh.get_faces()
	var inv: Transform3D = c.rooms.hall.global_transform.affine_inverse()
	var p := inv * a
	var q := inv * b
	for i in range(0, _hall_faces.size(), 3):
		var u := _hall_faces[i]
		var v := _hall_faces[i + 1]
		var w := _hall_faces[i + 2]
		var n := (w - u).cross(v - u) # (Godot's faces turn clockwise)
		if n.dot(p - u) <= 0.0 or n.dot(q - u) >= 0.0:
			continue
		if Geometry3D.segment_intersects_triangle(p, q, u, v, w) != null:
			return true
	return false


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
	return c.Club.out(Vector3(x, 0, z))


func here() -> Vector3:
	return c.Club.within(h.global_position)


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


## What of the club's music is to be heard now.
func tune() -> String:
	return " ".join(c._want.keys().filter(func(n): return c._want[n] > 0.2))


func key(which := KEY_K) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = which
		e.physical_keycode = which
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await step()


# ---------------------------------------------------------------- the checks
func _in_from_the_street() -> void:
	print("IN FROM THE STREET")
	ok(c.rooms == null, "till somebody goes in it is not even made")
	var d = main.story.door
	main.begin("street", main.story.FIGHTS.size())
	await step()
	main.story.skip()
	await wait(0.6)
	main.story.skip()
	await step()
	d._way_in()
	h.place(Vector3(15.2, 0, 32.0), PI * 0.5)
	await till(func(): return c.on(), 0.1)
	ok(c.part == c.DARK and c.hud.black == 1.0 and c.hud.is_visible_in_tree() and c.rooms == null, "it is black before the rooms are made")
	var frames := 0
	while c.rooms == null and frames < 30:
		await step()
		frames += 1
	ok(frames >= 2 and frames < 10, "and for a picture or two after that (%d)" % frames)
	ok(c.part == c.DARK and main.story.fight == main.story.CLUB and not main.story.ended, "through the burst doors, and no card: it goes dark")
	ok(d.part == d.OFF and d.him == null, "the doorman and his music are gone")
	ok(main.place == c.rooms and c.rooms.visible and not main.street.visible and not main.bike.visible and main.traffic.out().is_empty() and main.sound._in, "the rooms are there; the street, its cars, its rain are not")
	ok(main.street.air.background_mode == Environment.BG_COLOR, "nor the sky")
	ok(h.leap.place == c.rooms and main.pack.place == c.rooms and main.pack.way == c.rooms.way, "he and the pack know the new place")
	ok(not main.touch.visible, "no buttons over the black")
	var yes := await till(func(): return c.part == c.HALL and c.hud.black <= 0.0, 2.0)
	ok(yes and here().distance_to(c.Club.DOORS) < 0.2 and main.touch.visible, "then he stands in the hall, the buttons under the thumbs")


func _hall() -> void:
	print("THE HALL")
	var z := here().z
	h.attack_down()
	await wait(0.05)
	h.attack_up()
	h.kick_down()
	h.gun_down()
	h.gun_up()
	await wait(0.8)
	ok(h.state == h.MOVE and h.anim.sheath.mode == h.Sheath.HAND and absf(here().z - z) < 0.05 and h.pistol.rounds == h.pistol.ROUNDS, "attack draws his sword, and strikes nobody")
	var said := 0
	var was := false
	for i in 60 * 20:
		var now: bool = main.toast_busy() and "curtain" in main.toast.text
		said += 1 if now and not was else 0
		was = now
		await step()
	ok(said >= 2, "standing there he is told again and again where to go (%d times in 20 s)" % said)
	h.place(at(-0.9, -4.5), 0.0)
	await wait(0.3)
	ok(c.hud.told == c.BOOK, "at the guest book: \"%s\"" % c.hud.told)
	# he runs against everything in it
	for q in [[1, 0, -12.0], [1, 0, -8.6], [-1, 0, -8.0], [-1, 0, -4.4], [0, -1, -10.0]]:
		h.place(at(0, q[2]), 0.0)
		go(Vector3(q[0], 0, q[1]))
		await wait(1.6)
	go(Vector3.ZERO)
	ok(c.part == c.HALL and c.rooms.open < 0.05, "the curtain hangs shut meanwhile")
	ok(tune() == "wall" and main.sound.beat == 0.0, "and the music comes dull through it (%s), nothing of the street's" % tune())


func _curtain() -> void:
	print("THE CURTAIN")
	h.place(at(0, -6), 0.0)
	main.cam.snap_behind(0.0)
	var bot = Bot.new(main)
	var yes := await till(func(): return c.part == c.LOOK, 8.0, bot)
	ok(main.touch.visible and main.touch.buttons().keys().all(func(n): return n in ["skip", "pause"]) and not main.touch.sticks, "SKIP and Pause over that picture, and no other button")
	ok(yes and c.rooms.open > 0.6 and c.cutting() and c._eye.current, "it parts for him, and one sees the whole room")
	var t := 0.0
	while c.part == c.LOOK and t < 4.0:
		await step()
		t += TICK
	ok(main.touch.visible and main.hero_hud.visible and not c.hud.film, "with his buttons back under the thumbs")
	ok(absf(t - c.LOOKS) < 0.15 and c.part == c.CROSS and main.cam.current, "for %.1f s; then he has the reins again" % t)
	go(Vector3.ZERO)


func _across() -> void:
	print("ACROSS THE FLOOR")
	await wait(1.0)
	ok(main.toast_busy() and "floor" in main.toast.text, "\"%s\"" % main.toast.text)
	h.place(at(0, 2.6), PI)
	main.cam.snap_behind(PI)
	await wait(0.6)
	ok(c.pointer.visible, "and the way is pointed out when he looks elsewhere")
	h.place(at(0, 2.6), 0.0)
	main.cam.snap_behind(0.0)
	h.place(at(0, c.ARRIVES.z), 0.0)
	main.cam.snap_behind(0.0)
	var t := 0.0
	var fast := 0.0
	var high := 0.0
	var bot = Bot.new(main)
	h.run_down()
	var crowd = c.rooms.crowd
	var heard := tune()
	var turned := [] # how many have turned to him by the time each thing happens
	var near := INF
	while c.part == c.CROSS and t < 20.0:
		await step(bot)
		if c._beat > turned.size():
			turned.append(crowd.guests.filter(func(g): return g.stares).size())
		for g in crowd.guests:
			near = minf(near, (g.at + g.aside - here()).length())
		t += TICK
		Input.action_press("sprint")
		if int(t * 60.0) % 45 == 0:
			h.jump_down()
			h.run_up()
			h.run_down()
		fast = maxf(fast, h.ground_speed)
		high = maxf(high, here().y)
	Input.action_release("sprint")
	h.run_up()
	ok(c.part == c.SCENE and t > 4.5 and t < 7.0, "to its middle, %.1f s, and there the music stops" % t)
	ok(turned.size() == 3 and turned[0] >= 2 and turned[0] <= 14 and turned[1] == crowd.guests.size(), "first those beside him stop, then all of them, then they close the way (%s)" % str(turned))
	ok(heard == "party", "the music is full on the way (%s)" % heard)
	ok(near > 0.75, "and make way for him (%.2f m)" % near)
	ok(crowd.guests.any(func(g): return g.at.z < here().z - 1.5 and absf(g.at.x) < 0.8), "behind him nobody gets out any more")
	ok(fast < 1.5 and high < 0.02, "whatever he presses he only walks (%.2f m/s)" % fast)
	go(Vector3.ZERO)


func _with_her() -> void:
	print("WITH VESPER")
	var v = c.her
	var crowd = c.rooms.crowd
	ok(v.model.visible and c.Club.within(v.global_position).distance_to(c.HER) < 0.05, "she stands on her stage")
	ok(main.touch.visible and main.touch.buttons().keys().all(func(n): return n in ["skip", "pause"]) and not main.touch.sticks and c.cutting() and c._eye.current and not main.hero_hud.visible, "SKIP and Pause over the pictures, and no other button")
	await key(KEY_C)
	ok(c.part == c.SCENE, "SKIP in its first moment does not end it")
	go(Vector3(0, 0, 1))
	var from := here()
	var said := []
	var raised := 0.0
	var up := false
	var eyes := [0, 0]
	var talked := 0.0
	var shut := 0.0
	var drawn := -1.0
	var silent := "?"
	while c.part == c.SCENE and c._t < 14.0:
		await step()
		if c.hud.told != "" and (said.is_empty() or said[-1] != c.hud.told):
			said.append(c.hud.told)
		var high: float = (v.model.global_transform * v.anim.bone_at("RightHand").origin).y
		if high > (v.model.global_transform * v.anim.bone_at("Head").origin).y and raised == 0.0:
			raised = c._t
		if c._t > c.SHOTS[0] and c._t < c.SHOTS[3]:
			silent = tune() if silent == "?" else silent + tune()
		up = up or raised > 0.0 and high < c.HER.y + 1.1
		if c._t > 2.0 and c._t < 4.9:
			eyes[0] = maxi(eyes[0], crowd.guests.filter(func(g): return g.stare > 0.3).size())
		if c._t > 6.6 and c._t < 7.0:
			eyes[1] = crowd.guests.filter(func(g): return g.stare > 0.9 and g.look < 1.2).size()
		if c.hud.told == c.HERS[0]:
			talked = maxf(talked, v._gape)
		if c.hud.told == c.HIS:
			shut = maxf(shut, v._gape)
		if h.anim.sheath.mode == h.Sheath.HAND and drawn < 0.0:
			drawn = c._t
	go(Vector3.ZERO)
	ok(absf(c.SHOTS[-1] - 10.0) < 0.01 and c.part == c.FIGHT and c.wave == 0, "ten seconds, and it breaks out")
	ok(silent == "" and tune() == "fight", "in silence; then it is the fight's music")
	ok(said == [c.HERS[0], c.HIS, c.HERS[1]], "\"%s\"" % "\" \"".join(said))
	ok(raised > 0.3 and raised < 1.5 and up, "she lifts a hand (%.1f s) and lets it sink" % raised)
	ok(talked > 0.2 and shut < 0.05, "her mouth moves while she talks, and not while he does")
	ok(eyes[0] <= 2 and eyes[1] == crowd.guests.size(), "they look up to her, then all of them at him (%s)" % str(eyes))
	ok(drawn > c.SHOTS[2] and drawn < c.SHOTS[3], "his sword comes out as he speaks (%.1f s)" % drawn)
	ok(from.distance_to(c.FROM) < 0.1 and here().distance_to(c.FROM) < 0.4, "he does not stir from the middle meanwhile")
	ok(main.touch.visible and main.hero_hud.visible and main.cam.current and not c.hud.film, "then he has the reins again")
	# seen once more, and cut short; with Pause in it
	h.anim.sheath.reset()
	c.part = c.CROSS
	c._nobody()
	c._scene()
	await wait(0.6)
	var was: float = c._t
	main._pause()
	for i in 30:
		await process_frame
	ok(paused and absf(c._t - was) < 0.05, "Pause holds the scene")
	main._pause()
	await wait(2.4)
	ok(not paused and c.part == c.SCENE and c._t > was + 2.0 and c.hud.told == c.HERS[0], "and it goes on")
	await key(KEY_C)
	await step()
	ok(c.part == c.FIGHT and c.hud.told == "" and main.touch.visible and main.cam.current and v.stance == "ref_idle_vesper" and v.say < 0.0, "SKIP, and it breaks out")
	ok(crowd.nearest_to(c.Club.AREA) >= 1.95 and crowd.her == null, "and all is as it is after the whole of it")
	await wait(0.3)
	ok(not v in main.vampires and not v in main.pack.folk and v.mat.next_pass == null and not v.alive(), "she only watches: nobody can aim at her")
	c._nobody()


## He runs and jumps against whatever stands round the room, and must stay in it and get away again.
func _all_over_it() -> void:
	print("ALL OVER IT")
	c.part = c.WAY
	c._nobody()
	c.rooms.close_ring(false)
	h.state = h.MOVE
	h.peace = true
	var way = main.pack.way
	var stuck := 0
	var reached := 0
	var places := 0
	for x in range(-11, 12, 2):
		for z in range(1, 26, 3):
			var p: Vector3 = at(x, z)
			if way.solid(p):
				continue
			places += 1
			var path: PackedVector3Array = way.path(at(0, 1.0), p)
			reached += 1 if not path.is_empty() and path[-1].distance_to(p) < 0.6 else 0
	ok(places > 60 and reached == places, "from the curtain one can walk to all of it (%d of %d places)" % [reached, places])
	for a in 24:
		var d := Vector3(sin(a * TAU / 24.0), 0, cos(a * TAU / 24.0))
		h.place(way.room_near(at(d.x * 7.5, 13.0 + d.z * 8.5)), atan2(d.x, d.z))
		main.cam.snap_behind(h.heading)
		go(d)
		await wait(1.2)
		h.jump_down()
		await wait(1.0)
		var was: Vector3 = h.global_position
		go(at(0, 12) - h.global_position)
		await wait(0.9)
		stuck += 1 if h.global_position.distance_to(was) < 0.7 else 0
	go(Vector3.ZERO)
	ok(stuck == 0, "running and jumping at all that stands round the room he never sticks (%d of 24)" % stuck)
	ok(here().y < 0.05, "and nobody gets up on bar, stage or table")


## What is there when it breaks out, and he does nothing.
func _from_the_first_second() -> void:
	print("FROM THE FIRST SECOND")
	for n in 2:
		h.peace = false
		h.state = h.MOVE
		h.anim.sheath.reset()
		h.calm = 99.0 # (he has not fought for long: he would put it away)
		main.touch.show_me = "attack"
		c._wave(n, true)
		ok(main.touch.show_me == "", "no button is pointed out from before it")
		await wait(0.4)
		var eye: Vector3 = c.Club.within(main.cam.global_position)
		var foes: Array = main.vampires.map(func(v): return c.Club.within(v.global_position))
		var between := 0
		for g in c.rooms.crowd.guests:
			for f in foes:
				var on := Geometry2D.get_closest_point_to_segment(Vector2(g.at.x, g.at.z), Vector2(eye.x, eye.z), Vector2(f.x, f.z))
				between += 1 if g.at.y < 1.0 and on.distance_to(Vector2(g.at.x, g.at.z)) < 0.5 and on.distance_to(Vector2(f.x, f.z)) > 0.8 and Vector2(g.at.x - eye.x, g.at.z - eye.z).length() > 2.5 else 0
		ok(between == 0, "no guest between the eye and them (%d)" % between)
		var gone: Vector2 = c.rooms.crowd._mats[0].get_shader_parameter("gone")
		ok(gone.x >= 2.5, "and whoever is within %.1f m of the eye is not drawn" % gone.x)
		h.safe_t = 9.0
		await wait(1.6)
		ok(h.anim.sheath.mode == h.Sheath.HAND, "2 s into the %s fight, no button pressed, the sword is in his hand" % ["first", "second"][n])
		h.safe_t = 0.0


func _fight() -> void:
	print("THE FIRST OF THEM")
	main.pack.wise = 0.0
	main.pack.mild = 0.3
	main.cam.snap_behind(0.0)
	c._wave(0, true)
	ok(c.rooms.ringed and main.vampires.size() == 2 and h.collision_mask & 32 != 0, "two step out, and the ring is shut")
	ok(main.pack.wise == 1.0 and main.pack.mild == 1.0, "it is the same fight whatever was before it")
	var from: Array = main.vampires.map(func(v): return v.global_position.distance_to(h.global_position))
	ok(from.all(func(d): return d >= 4.8 and d <= 6.5), "from 5 to 6 m away (%s)" % str(from.map(func(d): return snappedf(d, 0.1))))
	var wide: float = main.cam.get_viewport().get_visible_rect().size.x
	var shown: Array = main.vampires.map(func(v): return snappedf(main.cam.unproject_position(v.chest_at()).x / wide, 0.01))
	ok(shown.all(func(x): return x > 0.05 and x < 0.72), "both before him, neither under the buttons (%s of the picture's width)" % str(shown))
	await wait(0.3)
	ok(main.toast.global_position.y > main.toast.get_viewport_rect().size.y * 0.6, "what is said in a fight stands at the foot of the picture")
	h.safe_t = 1e9 # (this one is to be won: whether he can lose is asked elsewhere)
	main.sound.on = true
	var hissed: int = main.sound.played.get("hiss", 0)
	for v in main.vampires: # (nobody strikes, he does nothing: then the third comes by the clock)
		v.mind.cool = 9.0
	var came := await till(func(): return main.vampires.size() == 3, 5.0)
	var third = main.vampires[-1]
	ok(came and c._t > 2.9 and main.sound.played.get("hiss", 0) > hissed, "the third comes %.1f s later, and is heard" % c._t)
	ok(not main.cam.shows(third) or main.cam._heed == third, "from behind him")
	var turned := await till(func(): return main.cam.shows(third), 1.6)
	ok(turned, "and the picture comes round to him")
	ok(main.cam.back_to > 0.4, "the camera stands farther off while they are several")
	# seen through, as on the street
	main.story.known.erase("not cut")
	main.story._learnt("cut")
	ok("They know that cut" in main.toast.text and main.toast_busy(), "\"%s\"" % main.toast.text)
	ok(c.rooms.crowd.nearest_to(c.Club.AREA) >= 1.95, "the guests stand back two metres and more (%.2f)" % c.rooms.crowd.nearest_to(c.Club.AREA))
	var bot = Bot.new(main)
	bot.heals = true
	var t := 0.0
	var least := INF
	while c.part == c.FIGHT and t < 120.0:
		await step(bot)
		t += TICK
		least = minf(least, c.rooms.crowd.nearest_to(c.Club.AREA))
	ok(c.rooms.open == 0.0 and c.rooms.crowd.visible, "the curtain has fallen shut behind him")
	ok(least >= 1.95, "and stay there (%.2f)" % least)
	go(Vector3.ZERO)
	ok(main.touch.show_me == "", "no button lit any more")
	ok(c.part == c.BREATH and not c.rooms.ringed, "won in %.0f s; the ring is open" % t)
	print("THE BREATHER")
	await wait(0.3)
	ok("bandages on the bar" in main.toast.text and c._box.visible, "\"%s\"" % main.toast.text)
	h.bandages = 0
	h.health = 30.0
	var had := await till(func(): return c._rested, 12.0, bot)
	ok(had and h.bandages == h.BANDAGES and not c._box.visible, "he fetches them")
	h.place(at(8.4, 3.0), 0.0)
	go(Vector3.ZERO)
	await wait(6.0)
	ok(c.part == c.BREATH and "Back to the floor" in main.toast.text, "nobody comes at him at the bar; \"%s\"" % main.toast.text)
	var on := await till(func(): return c.part == c.FIGHT, 12.0, bot)
	ok(on and c.wave == 1, "back on the floor, the next ones come")
	c._nobody()
	c.wave = 0
	c._breathe()
	h.place(at(0, 12), 0.0)
	go(Vector3.ZERO)
	on = await till(func(): return c.part == c.FIGHT, 20.0)
	ok(on and c.wave == 1 and c._rested == false, "and they come, too, if he leaves the box where it is")
	print("THE SECOND")
	ok(main.vampires.size() == 2 and main.vampires.all(func(v): return v.state == v.CLIMB), "two over the tables")
	h.safe_t = 1e9
	var high := 0.0
	var sat := true
	t = 0.0
	var seen := {}
	while c.part == c.FIGHT and t < 180.0:
		await step(bot)
		t += TICK
		for v in main.vampires:
			if t < 1.4:
				high = maxf(high, v.global_position.y)
			seen[v] = true
			sat = sat and (v.global_position.y < 0.05 or v.state in [v.CLIMB, v.DODGE])
	ok(c._steps >= 0 or not c.her.model.visible, "Vesper has turned to go")
	var she := await till(func(): return not c.her.model.visible, 9.0)
	ok(she and c.rooms.staff_open > 0.0, "and is out by the staff door")
	ok(high > 0.7, "really over them (%.1f m)" % high)
	ok(seen.size() == 8 and sat, "%d of them in all, and everyone on the ground" % seen.size())
	ok(c.part == c.WAY and not c.rooms.ringed, "won in %.0f s; the ring is open" % t)
	h.safe_t = 0.0
	go(Vector3.ZERO)
	print("A TABLE")
	c.rooms.mend()
	c._wave(0, true)
	main.pack.on = false
	var v0 = main.vampires[0]
	var tab: Vector3 = c.rooms.table_at(3)
	h.place(tab + Vector3(2.4, 0, -2.4), 0.0)
	v0.global_position = tab + Vector3(1.2, 0, -1.2)
	v0.hurt(1.0, true, v0.chest_at(), Vector3(-1, 0, 1).normalized(), h.global_position, 6.0, "body", "kick")
	await wait(1.0)
	ok(not c.rooms.whole[3], "one who is kicked into a table breaks it")
	ok(main.pack.way.path(at(0, 12), tab).size() > 0 and not main.pack.way.solid(tab), "and one can walk there then")
	main.story.again()
	ok(c.rooms.whole.all(func(w): return w) and main.pack.way.solid(tab), "begun again, it is whole")
	# at the ring's edge, both ways
	c._wave(0, true)
	c._late = []
	for v in main.vampires:
		v.mind.awake = false
	main.pack.on = false
	for q in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, -1)]:
		h.place(at(q.x * 5.0, 12.0 + q.z * 5.0), atan2(q.x, q.z))
		main.cam.snap_behind(h.heading)
		go(q)
		h.jump_down()
		await wait(1.6)
		h.run_down()
		h.run_up()
		main.cam.look(Vector2(PI, 0)) # (and with the camera out there, looking in)
		await wait(0.6)
	go(Vector3.ZERO)


## What is said and lit in the first moments of a fight.
func _told_to_kick() -> Array:
	root.get_node("Controls").last = "touch"
	var words := ""
	var lit := false
	main.touch.show_me = ""
	for i in 150:
		await step()
		words = main.toast.text if "They know that cut" in main.toast.text and main.toast_busy() else words
		lit = lit or main.touch.show_me == "kick"
	return [words, lit]


func _struck_down() -> void:
	print("STRUCK DOWN")
	c._her_place()
	c.falls = [0, 0]
	for n in 2:
		c._wave(n, true)
		var tried: int = c.tries
		await wait(1.2)
		h.health = 1.0
		h.safe_t = 0.0
		h.struck_by(50.0, main.vampires[0].global_position, "claw")
		await till(func(): return main._lost > main.DEAD_FOR + 0.1, 6.0)
		await key()
		ok(not h.dead() and h.health == h.HEALTH and c.part == c.FIGHT and c.wave == n and c.tries == tried + 1, "any button, and the %s fight begins again" % ["first", "second"][n])
		ok(main.vampires.size() == 2 and main.vampires.all(func(v): return v.alive() and v.health == v.health_max) and main.pack.wise == 1.0 and main.pack.mild == 1.0 and h.bandages == h.BANDAGES and here().distance_to(c.FROM) < 1.0, "on the floor, from its beginning, nothing before it")
		h.safe_t = 9.0
		var told := await _told_to_kick()
		ok(told[0] != "" and told[1], "and after this first fall he is told what to do: \"%s\", and KICK is lit" % told[0])
		# and again, and a third time
		for more in 2:
			await wait(0.3)
			main.touch.show_me = ""
			h.safe_t = 0.0
			h.health = 1.0
			h.struck_by(50.0, main.vampires[0].global_position, "claw")
			await till(func(): return main._lost > main.DEAD_FOR + 0.1, 6.0)
			await key()
			h.safe_t = 9.0
			told = await _told_to_kick()
			ok(c.falls[n] == 2 + more and main.pack.wise == 0.0 and main.pack.mild == 0.8, "fallen %s times in it: they see through nothing any more, and strike less" % ["two", "three"][more])
			ok(told[0] == "" and not told[1], "and what to do is not said over and over")
			h.safe_t = 0.0
	# the heavy cut is explained just as the last of them falls: nothing is lit any more when nobody is there
	for early in [false, true]:
		main.story.known.erase("heavy")
		c._wave(0, true)
		h.safe_t = 99.0
		await wait(1.0)
		main.story._hint_t = 0.0
		main.toast.text = ""
		if early:
			main.story._hint("heavy", "attack")
			await step()
			ok(main.touch.show_me == "attack", "(ATTACK is lit, for the heavy cut)")
		main.story._quick = 9
		c._late = []
		c._more = []
		if not early:
			main.story._hint_t = 0.2 # (it would be said a moment after the last one fell)
		for v in main.vampires:
			v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
		var ring := 0
		while c.part == c.FIGHT:
			await step()
			ring += 1 if main.touch.show_me != "" or "heavy" in main.toast.text and main.toast_busy() else 0
		for i in 120:
			await step()
			ring += 1 if main.touch.show_me != "" else 0
		ok(c.part == c.BREATH and ring <= 1, "between the fights no button is lit (%d pictures)" % ring)
	c._wave(1, true)
	h.safe_t = 0.0
	await wait(0.3)
	# Pause in it, and on
	var was: float = c._t
	main._pause()
	for i in 30:
		await process_frame
	ok(paused and absf(c._t - was) < 0.05 and not main.touch.visible, "Pause holds it")
	main._pause()
	await wait(0.3)
	ok(not paused and c.part == c.FIGHT and c._t > was, "and it goes on")


## A key ("k74"), a mouse button ("m1"), a controller's button ("b2") or trigger ("a5"), or its left stick ("stick"), as
## the machine hands it on.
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


## From the hall to the staff door with nothing but a keyboard and a mouse, or a controller, as they come and with other
## buttons chosen.
func _by_hand() -> void:
	print("WITH KEYS, WITH A CONTROLLER, AND WITH BUTTONS OF ONE'S OWN")
	var C = root.get_node("Controls")
	var S = root.get_node("Settings")
	var did := []
	var leaps := func(): did.append("jump")
	var blows := func(m): did.append("kick" if m.has("limb") else "cut")
	h.leapt.connect(leaps)
	h.swung.connect(blows)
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
		main.begin("street", main.story.CLUB)
		await till(func(): return c.part == c.HALL and c.hud.black <= 0.0, 3.0)
		main.toast.text = ""
		await tap(list.attack[0])
		var drew := await till(func(): return h.anim.sheath.mode == h.Sheath.HAND, 1.5)
		await press(ahead, true)
		await press(list.sprint[0], true)
		var looked := await till(func(): return c.part == c.LOOK, 12.0)
		await press(list.sprint[0], false)
		ok(drew and looked, "%s: attack draws his sword, and he runs down the hall and through the curtain" % way)
		var there := await till(func(): return c.part == c.SCENE, 12.0)
		await press(ahead, false)
		await wait(0.6)
		await tap(list.cam[0])
		ok(there and c.part == c.FIGHT and h.state == h.MOVE, "%s: across the floor; SKIP ends the scene, and strikes nobody" % way)
		h.safe_t = 99.0
		main.pack.on = false
		await wait(0.8)
		did.clear()
		var held := false
		for move in ["attack", "kick", "jump", "gun"]:
			h.safe_t = 99.0
			await press(list[move][0], true)
			await wait(0.35)
			held = held or h.aiming
			await press(list[move][0], false)
			await wait(1.6)
		ok("cut" in did and "kick" in did and "jump" in did and held, "%s: attack, kick, jump and gun do what they say (%s)" % [way, did])
		await tap(list.pause[0])
		var stood := paused
		await tap(list.pause[0])
		ok(stood and not paused, "%s: Pause pauses" % way)
		var says: String = C.say("The cross, top left", "{kick}")
		ok(says == C.word(list.kick[0], 0 if pad else -1), "%s: and it is named as it is: %s" % [way, says])
		c._way_on()
		c._nobody()
		h.place(at(c.Club.Plan.STAFF.x, 21.5), 0.0)
		main.cam.snap_behind(0.0)
		h.anim.sheath.reset()
		await press(ahead, true)
		var out_ := await till(func(): return main.story.ended, 12.0)
		await press(ahead, false)
		ok(out_, "%s: and out by the staff door" % way)
		C.reset("standard" if pad else "keys")
	C.fake = {}
	C.pad = -1
	h.leapt.disconnect(leaps)
	h.swung.disconnect(blows)
	S.phone_mode = true
	main._layout()
	C.last = "touch"
	main.begin("street", main.story.CLUB)
	await step()


## From where the last fight of the street begins to the staff door, by his buttons alone: nobody is put anywhere, nothing
## is skipped, and who falls presses a button and tries again.
func _in_one_breath() -> void:
	print("IN ONE BREATH, FROM THE LAST FIGHT OF THE STREET TO THE STAFF DOOR")
	var last: int = main.story.FIGHTS.size() - 1
	main.begin("street", last)
	var bot = StreetBot.new(main)
	bot.heals = true
	var parts := []
	var fell := {}
	var t := 0.0
	while t < 60.0 * 15.0 and not main.story.ended:
		bot.tick(TICK)
		await step()
		t += TICK
		var now: String = "street" if main.story.fight == last else "doorman" if main.story.fight < main.story.CLUB else c.NAMES[c.part] + (str(c.wave + 1) if c.part == c.FIGHT else "")
		if parts.is_empty() or parts[-1] != now:
			parts.append(now)
		if main._lost > main.DEAD_FOR + 0.1:
			fell[now] = fell.get(now, 0) + 1
			await key()
			bot = StreetBot.new(main)
			bot.heals = true
	go(Vector3.ZERO)
	parts.erase(c.NAMES[c.DONE])
	ok(main.story.ended and c.part == c.DONE, "the last three, the doorman, the hall, Vesper, both fights, and out: %.0f s" % t)
	ok(parts == ["street", "doorman"] + [c.DARK, c.HALL, c.LOOK, c.CROSS, c.SCENE].map(func(p): return c.NAMES[p]) + [c.NAMES[c.FIGHT] + "1", c.NAMES[c.BREATH], c.NAMES[c.FIGHT] + "2", c.NAMES[c.WAY]], "each part once and in its order: %s" % " ".join(parts))
	ok(fell.values().all(func(n): return n < 3), "and none of it took him more than three tries (struck down: %s)" % str(fell))


## Who stands still after the last of them sees her go, whichever way he looks; and a thumb that steers is left alone.
func _she_leaves() -> void:
	print("SHE LEAVES")
	for way in 4:
		c._her_place()
		c._wave(1, true)
		c._late = []
		c._more = []
		h.safe_t = 99.0
		main.cam.snap_behind(way * PI * 0.5)
		await wait(0.1)
		for v in main.vampires:
			v._set_up(false)
			v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
		go(Vector3.ZERO)
		var seen := 0.0
		var t := 0.0
		var went := -1.0
		while t < 9.0 and c.her.model.visible:
			await step()
			t += TICK
			if c._steps >= 0:
				went = t if went < 0.0 else went
				var p: Vector3 = c.her.chest_at()
				var at_: Vector2 = main.cam.unproject_position(p)
				var size: Vector2 = main.cam.get_viewport().get_visible_rect().size
				seen += TICK if not main.cam.is_position_behind(p) and at_.x > 0.0 and at_.x < size.x and at_.y > 0.0 and at_.y < size.y else 0.0
		ok(seen >= 2.0 and went < 1.6, "he stands still and looks %s: she sets off after %.1f s and is in the picture for %.1f s" % [["at her", "to his left", "away", "to his right"][way], went, seen])
	c._her_place()
	c._wave(1, true)
	c._late = []
	c._more = []
	h.safe_t = 99.0
	main.cam.snap_behind(PI)
	await wait(0.1)
	for v in main.vampires:
		v._set_up(false)
		v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
	var turned := 0.0
	var t := 0.0
	while t < 2.5:
		var was: float = main.cam.yaw
		main.cam.look(Vector2(0.002, 0))
		await step()
		turned = maxf(turned, absf(wrapf(main.cam.yaw - was, -PI, PI)))
		t += TICK
	ok(turned < 0.004 and c._steps >= 0, "with his thumb on the picture it is his; she goes all the same")
	h.safe_t = 0.0
	c._nobody()


func _staff_door() -> void:
	print("THE STAFF DOOR")
	c.told.clear()
	c._way_on()
	c._nobody()
	var bot = Bot.new(main)
	await wait(0.3)
	ok("staff door" in main.toast.text and c.told.get("After her. The staff door", 0) == 1, "\"%s\"" % main.toast.text)
	var heard := []
	var hear := func(): heard.append(1)
	c.entered.connect(hear)
	var yes := await till(func(): return main.story.ended, 25.0, bot)
	go(Vector3.ZERO)
	ok(yes and heard.size() == 1, "he goes to it, it opens, and he is through")
	var words: Array = main.story._card.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok("BEHIND THE STAFF DOOR" in words, "\"%s\"" % " ".join(words.filter(func(w): return w != "")))
	await wait(1.4)
	var again: Button = main.story._card.find_children("*", "Button", true, false).filter(func(b): return b.text == "The club again")[0]
	again.pressed.emit()
	await step()
	ok(c.part == c.DARK and not main.story.ended, "or the club once more")
	var got := []
	c.next = func(): got.append(1)
	c._way_on()
	c._staff = 1.0
	c.rooms.open_staff(1.0)
	h.place(at(c.Club.Plan.STAFF.x, 25.5), 0.0)
	await step()
	await step()
	ok(got.size() == 1 and not main.story.ended, "whoever builds the kitchen puts it there instead of the card (`next`)")
	c.next = main.story.into_the_cold
	c._way_on()
	c._through()
	await step()
	ok(main.story.fight == main.story.COLD and not c.on() and main.story.cold.on() and main.story.cold.hud.black == 1.0, "and there it is: black, and the kitchen after it")
	c.next = Callable()


## From Pause to the street, the doorman and the club, in every order, three times.
func _to_and_fro() -> void:
	print("TO AND FRO")
	var words: Array = main._menu.find_children("*", "Button", true, false).map(func(b): return b.text)
	ok("The club" in words, "Pause leads to the club")
	var wrong := []
	for i in 3:
		for to in ["The club", "Merrow Street, from the start", "The club", "The doorman", "Merrow Street, from the start", "The doorman", "The club", "Practice dummies", "The club", "Fight a group"]:
			main._pause()
			main._menu_button(to).pressed.emit()
			await till(func(): return not main.story.dark(), 5.0) # (it is made anew, behind the black)
			await step()
			await step()
			var inside: bool = to == "The club"
			if paused or c.on() != inside or main.street.visible == inside or main.bike.visible == inside or (c.rooms != null and c.rooms.visible) != inside or main.place != (c.rooms if inside else main.street) or main.pack.way != main.place.way or (main.street.air.background_mode == Environment.BG_SKY) == inside or main.sound._in != inside or h.peace != inside or (h.collision_mask & 32 != 0) != (inside or main.story.door.part == main.story.door.FIGHT) or main._men[0].walks_into != (47 if inside else 15) or (h.global_position.x > 200.0) != inside or not main.cam.current and not main.story.cutting():
				wrong.append(to)
			await wait(0.4)
	ok(wrong.is_empty(), "to the street, the doorman, the single fights and back, three rounds: every time all of it is right %s" % [wrong])
	main.begin("street")
	await step()
	ok(tune() == "" and c._loud.values().max() == 0.0, "of its music nothing goes along")
	ok(main.traffic.many > 0 and main.vampires.size() == 1 and not c.hud.visible and not c.pointer.visible, "and on the street its cars drive again")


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
