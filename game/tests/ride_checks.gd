extends SceneTree
## The opening of The Long Night (ride_film.gd) without a screen: seen to its end, left at every kind of moment by SKIP
## and by the menu, not shown again after a death, and the motorcycle that stands in Merrow Street afterwards.
##   godot --headless --fixed-fps 2000 --path game -s res://tests/ride_checks.gd
## Exits 1 if anything is off.

const Ride = preload("res://scripts/ride.gd")
const RideFilm = preload("res://scripts/ride_film.gd")
const Lines = preload("res://scripts/lines.gd")

var bad := 0
var m: Node
var h: Node
var n: Node # the mission
var s: Node # Settings
var dt := 1.0 / 30.0
var slip := 0.0 # the furthest a hand or a boot was from where it belongs
var under := 0.0 # and the lowest a boot was, or a wheel off the road
var sudden := 0.0 # and the most the motorcycle jumped within a shot, beyond its speed
var _last := [-1, Vector3.ZERO]


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, got: float, lo: float, hi: float, unit := "") -> void:
	var ok := got >= lo - 0.0005 and got <= hi + 0.0005
	if not ok:
		bad += 1
	print("%s  %-74s %8.3f %s   (wanted %.2f to %.2f)" % ["ok  " if ok else "FAIL", what, got, unit, lo, hi])


func yes(what: String, got: bool) -> void:
	if not got:
		bad += 1
	print("%s  %s" % ["ok  " if got else "FAIL", what])


func _run() -> void:
	s = root.get_node("Settings")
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
	for v in m.vampires:
		v.set_process(false)
	var only := []
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--only="):
			only = q.trim_prefix("--only=").split(",")
	for t in ["_all", "_skips", "_menu", "_again", "_parked", "_voices", "_spoken"]:
		if only.is_empty() or t.trim_prefix("_") in only:
			print("\n", t.trim_prefix("_"))
			await call(t)
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d CHECKS FAILED" % bad))
	quit(1 if bad > 0 else 0)


func step(secs: float, stop := Callable()) -> void:
	for i in int(round(secs / dt)):
		await physics_frame
		m._process(dt)
		if not paused:
			h._process(dt)
			for v in m.vampires:
				v._process(dt)
			n.hud._process(dt)
		_look()
		if stop.is_valid() and stop.call():
			return


func _look() -> void:
	var b: Node3D = n.bike
	if not h.posed.is_valid():
		_last = [-1, Vector3.ZERO]
		return
	slip = maxf(slip, b.slip())
	for w in 2:
		var at: Vector3 = b.global_transform * (Vector3(0, 0, 0.75) if w == 0 else Vector3(0, 0, -0.70))
		under = maxf(under, absf(at.y))
	if _last[0] == n.cinema.i:
		sudden = maxf(sudden, b.global_position.distance_to(_last[1]) - b.speed * dt * 1.15)
	_last = [n.cinema.i, b.global_position]


func begin() -> void:
	s.saves = {}
	m._title()
	m._start("long_night", true)
	n.lines.said.clear()


func ready_to_play(what: String) -> void:
	var st: Node = m.street

	var bits := {
		"no scene": not n.scene and not n.cinema.on, "he stands where it begins": h.global_position.distance_to(n.FIRST) < 0.3,
		"he moves by himself": not h.posed.is_valid() and h.global_basis.is_equal_approx(Basis()) and absf(h.model.rotation.x) + absf(h.model.rotation.z) < 0.001 and absf(h.model.position.y) < 0.02,
		"his sword is on his back": h.anim.sheath.mode == h.anim.sheath.BACK, "his pistol is full, in its holster": h.pistol.mode == h.pistol.HOLSTER and h.pistol.rounds == h.Pistol.ROUNDS,
		"the street is there": st.visible and m.traffic.visible, "the way there is gone": n.ride == null and m.find_children("Ride*", "", false, false).all(func(q): return q.is_queued_for_deletion()),
		"he cannot leave the way he came": _shut_in(), "the motorcycle is parked": n.bike.is_visible_in_tree() and n.bike.global_position.is_equal_approx(Ride.PARK) and n.bike.down == 1.0 and n.bike.lit == 0.0,
		"the camera is the game's": is_equal_approx(m.cam.far, 900.0) and is_equal_approx(m.mirror.cam.far, 900.0), "the mirror runs": m.mirror.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"no dark over the picture": n.hud.dark == 0.0 and n.hud.caption_in == 0.0, "nobody of the film is about": not n.watcher.model.visible and not n.runner.model.visible,
		"the wind is out of his jacket": h.mats.all(func(q): return float(q.get_shader_parameter("wind") if q.get_shader_parameter("wind") != null else 0.0) == 0.0), "he is whole": h.health == h.HEALTH, "no music": m.sound.music_now == ""}
	var off: Array = bits.keys().filter(func(q): return not bits[q])
	yes("%s: ready to play%s" % [what, "" if off.is_empty() else ", but not: " + ", ".join(off)], off.is_empty())


## Nothing gets him past the north end, anywhere across the road, on foot or in a jump. (The middle of the barrier is open
## for the cars that leave the city: they start with the first step he can take. The fence behind it is for him.)
func _shut_in() -> bool:
	var space: PhysicsDirectSpaceState3D = h.get_world_3d().direct_space_state
	for x in range(-7, 8):
		for y in [0.6, 2.4]:
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, -97.0), Vector3(x, y, -106.0), h.collision_mask)).is_empty():
				return false
	return true


# ----------------------------------------------------------------
func _all() -> void:
	begin()
	yes("a new story: it begins with the film", n.scene and n.ride != null and not m.street.visible)
	var t := [0.0]
	var play := [0.0]
	var places := {}
	await step(140.0, func():
		t[0] += dt
		if n.ride != null:
			places[n.ride.where] = true
			play[0] = t[0]
		return not n.scene)
	yes("the shop, the cellar, the road, Merrow Street", ["yard", "lair", "road", "street"].all(func(q): return places.has(q)))
	# (six seconds more than when it was only read: he speaks it now)
	check("the cellar and the ride took", play[0], 45, 80, "s")
	check("all of it, before he can play", t[0], 60, 100, "s")
	check("his hands and boots off the motorcycle, at the most", slip, 0.0, 0.02, "m")
	check("a wheel off the road, at the most", under, 0.0, 0.02, "m")
	check("the motorcycle jumped, at the most", sudden, 0.0, 0.12, "m")
	var told: Array = n.lines.said.filter(func(r): return r[0] == "NARRATOR").map(func(r): return r[1])
	yes("every word of it was told, in its order", told == RideFilm.TELLS.map(func(r): return r[1]))
	yes("and Tess came on the radio", n.lines.said.any(func(r): return r[0] == "TESS"))
	ready_to_play("seen to the end")
	await step(1.0)
	var was: Vector3 = h.global_position
	h.cam_yaw = PI
	for i in 60:
		m.touch.stick = Vector2(0, 1)
		await step(dt)
	m.touch.stick = Vector2.ZERO
	check("and he walks", h.global_position.distance_to(was), 1.0, 12.0, "m")


func _skips() -> void:
	for secs in [0.05, 1.5, 7.0, 13.0, 18.5, 22.6, 24.2, 27.5, 30.0, 33.0, 39.5, 47.0, 52.0, 60.0, 65.0, 69.0, 74.0, 79.0, 84.0]:
		begin()
		await step(secs)
		if not n.scene:
			break
		var shot: int = n.cinema.i
		n.skip()
		await step(0.2)
		ready_to_play("skipped after %.1f s, in shot %d" % [secs, shot])


func _menu() -> void:
	for secs in [0.4, 9.0, 24.5, 28.0, 34.0, 50.0, 64.0, 70.0]:
		begin()
		await step(secs)
		m._pause()
		m._title()
		await step(0.3)
		yes("left for the menu after %.1f s: nothing of it is left" % secs, m.state == m.TITLE and n.ride == null and m.street.visible and not h.posed.is_valid() and h.model.visible and absf(h.model.rotation.x) < 0.001 and not n.bike.is_visible_in_tree() and is_equal_approx(m.cam.far, 900.0) and m.sound.music_now == "" and not n.hud.visible)
	var shape: CollisionShape3D = n._bike_shape
	yes("no motorcycle to bump into in Practice", shape.disabled and not m.street.tops.any(func(q): return q.kind == "bike"))


func _again() -> void:
	begin()
	await step(1.0)
	n.skip()
	await step(1.0)
	h.struck_by(300.0, h.global_position + Vector3(1, 0, 0), "claw")
	await step(8.0, func(): return m.state == m.OVER)
	n.lines.said.clear()
	m._retry()
	await step(1.0)
	yes("dead, and tried again: no film, and nothing of it is said", not n.scene and n.ride == null and not n.lines.said.any(func(r): return r[0] == "NARRATOR"))
	yes("  the motorcycle stands there", n.bike.is_visible_in_tree() and not n._bike_shape.disabled)
	s.saves = {"long_night": {"at": 1}}
	m._title()
	m._start("long_night", false)
	await step(0.5)
	yes("continued from further on: no film", not n.scene and n.ride == null)
	yes("  the motorcycle stands there", n.bike.is_visible_in_tree() and not n._bike_shape.disabled)


func _parked() -> void:
	begin()
	await step(0.2)
	n.skip()
	await step(0.3)
	var p: Vector3 = Ride.PARK
	var way: RefCounted = n.pack.way
	yes("where it stands nobody walks", way.solid(p))
	yes("but on both sides of it they do", not way.solid(p + Vector3(1.5, 0, 0)) and not way.solid(p + Vector3(-1.9, 0, 0)))
	check("from the nearest lane's middle", absf(p.x) - 0.45 - 5.0, 0.9, 3.0, "m")
	# he runs at it from every side
	var into := 9.0
	for i in 8:
		var a := TAU * i / 8.0
		h.place(p + Vector3(sin(a), 0, cos(a)) * 2.4, a + PI)
		for q in 40:
			h.cam_yaw = a
			h.stick = Vector2(0, 1)
			await physics_frame
			h._process(dt)
			if h.leap.ground < 0.3: # (not up on it)
				var l: Vector3 = n._bike_shape.global_transform.affine_inverse() * h.global_position
				into = minf(into, maxf(absf(l.x) - 0.31, absf(l.z) - 1.05))
	h.stick = Vector2.ZERO
	check("how near he gets to it", into, 0.10, 0.6, "m")


## A line lasts as long as its voice, if there is one.
func _voices() -> void:
	var ids := {}
	for r in RideFilm.TELLS:
		ids[r[0]] = true
		var secs := Lines.lasts(r[1], r[0])
		var v := Lines.voice_of(r[0])
		check("%s lasts" % r[0], secs, 1.9, 9.0, "s")
		if v != null:
			check("   as long as its voice", secs - v.get_length(), 0.1, 0.5, "s")
	yes("every line has a file name of its own", ids.size() == RideFilm.TELLS.size())
	var f := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path("res://assets/audio/bike_start.ogg"))
	yes("and a line without a file goes by its letters", is_equal_approx(Lines.lasts("Nothing recorded yet.", "no_such_file"), Lines.time_for("Nothing recorded yet.")) and f != null)
	var low := 99.0
	for r in RideFilm.TELLS:
		if Lines.voice_of(r[0]) == null:
			low = minf(low, Lines.lasts(r[1], r[0]) / r[1].split(" ").size())
	check("seconds for a word, at the least", low, 0.28, 99.0, "s")
	# at the largest letters on the narrowest phone
	n.hud.scene = true
	n.hud.phone = true
	var was: int = s.subtitle_size
	s.subtitle_size = 2
	var most := 0
	n.lines.who = "NARRATOR"
	for r in RideFilm.TELLS:
		n.lines.text = r[1]
		most = maxi(most, n.hud.subtitle_rows().size())
	n.lines.hush()
	s.subtitle_size = was
	check("rows of letters, the largest", most, 1, 4)


## With a voice of 7 s to every line the shots wait for it, he stays on the road and the rest is quieter meanwhile.
func _spoken() -> void:
	const SECS := 7.0
	var had := []
	for r in RideFilm.TELLS:
		var w := AudioStreamWAV.new()
		w.mix_rate = 8000
		var b := PackedByteArray()
		b.resize(int(8000 * SECS))
		w.data = b
		w.take_over_path(Lines.VOICES + r[0] + ".ogg") # (as if the file were there)
		had.append(w)
	check("a line with a voice of 7 s lasts", Lines.lasts("Short.", RideFilm.TELLS[0][0]), SECS + 0.1, SECS + 0.5, "s")
	begin()
	slip = 0.0
	under = 0.0
	sudden = 0.0
	var at := {} # line -> how long it was on, and in how many shots
	var t := [0.0, 1.0, 0.0] # how long, the least and the most that was left of the music while he told it
	await step(200.0, func():
		t[0] += dt
		if n.lines.who == "NARRATOR":
			var q: Array = at.get(n.lines.text, [0.0, {}])
			q[0] += dt
			q[1][n.cinema.i] = true
			at[n.lines.text] = q
			if q[0] > 1.0:
				t[2] = maxf(t[2], m.sound.dip)
		return not n.scene)
	print("      all of it, with voices of 7 s: %.0f s" % t[0])
	yes("every line was told", at.size() == RideFilm.TELLS.size())
	yes("  to its end, in its own shot", at.values().all(func(q): return q[0] > SECS and q[1].size() == 1))
	check("his hands and boots off the motorcycle, at the most", slip, 0.0, 0.02, "m")
	check("a wheel off the road, at the most", under, 0.0, 0.02, "m")
	check("the motorcycle jumped, at the most", sudden, 0.0, 0.12, "m")
	check("left of the music and the engine under his voice, at the most", t[2], 0.2, 0.5)
	ready_to_play("seen to the end")
	await step(1.5)
	check("and all of it again after", m.sound.dip, 1.0, 1.0)
	begin()
	await step(3.0)
	n.skip()
	await step(1.5)
	check("skipped in the middle of a line: all of it too", m.sound.dip, 1.0, 1.0)
	had.clear()
