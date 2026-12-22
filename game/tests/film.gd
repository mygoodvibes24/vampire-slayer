extends SceneTree
## A strip of frames of a fight, for judging movement by eye.
##   xvfb-run -a -s "-screen 0 1700x1000x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 -s res://tests/film.gd -- --out=FILE.png --do=chain --cam=game --from=0 --to=1.2 --every=0.05
## do: chain (three taps), tap (one), heavy, kick, kicks (three), fly (sprints in and kicks), mix (cut, kick,
## cut, kick), sheathe (one tap, then waits), idle, walk, run, sprint; walkaway (a tap, then walks on while
## he sheathes). Add +empty for nobody in reach, +doorman to hit him, +behind for one behind him, +crowd for
## four round him, +sides for one ahead and one on either hand.
## cam: game, side, back, front, over. --crop=0.8 keeps the middle of each frame, --tall=300 shrinks it.

var a := {"out": "/tmp/film.png", "do": "chain", "cam": "game", "from": "0", "to": "1.2", "every": "0.05", "cols": "6", "w": "400", "h": "225", "zoom": "1", "view": "1", "crop": "0", "tall": "0"}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=")
		a[p[0]] = p[1]
	_run.call_deferred()


func _run() -> void:
	var size := Vector2i(int(a.w), int(a.h))
	DisplayServer.window_set_size(size)
	var st = root.get_node("Settings")
	st.phone_mode = true
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 6:
		await process_frame
	m.traffic.held = true # (nobody drives, six stand in the road; for the rest see traffic_checks.gd)
	st.apply_graphics()
	m._play()
	m._toast_t = 0.0
	m.touch.visible = false
	m.fps.visible = false
	var what: PackedStringArray = (a.do as String).split("+")
	var v: Node3D = m.vampires[2 if "doorman" in what else 0]
	var h = m.hero
	var spot := Vector3(0, 0, 36)
	var turn := PI
	for o in m.vampires: # nobody else in the picture
		if o != v:
			o.home = Vector3(9, 0, -40 - 3 * m.vampires.find(o))
			o.reset()
	var others: Array = m.vampires.filter(func(o): return o != v and not o.tough)
	if not "empty" in what:
		if not "post" in what: # out in the open, facing up the street
			v.home = Vector3(0, m.street.ground_y(0, 34), 34)
			v.home_yaw = 0.0
			v.reset()
		var yaw: float = v.home_yaw
		spot = v.home + Vector3(sin(yaw), 0, cos(yaw)) * 1.7
		turn = yaw + PI
	var round_him := []
	if "behind" in what:
		v.home = spot + Vector3(0, 0, 1.5).rotated(Vector3.UP, 0.2)
		v.reset()
	elif "crowd" in what:
		round_him = [Vector3(1.45, 0, 0.3), Vector3(-1.4, 0, 0.2), Vector3(0.2, 0, 1.45)]
		v.home = spot + Vector3(0, 0, -1.5)
		v.reset()
	elif "sides" in what:
		round_him = [Vector3(1.6, 0, 0.1), Vector3(-1.5, 0, -0.6)]
	for i in round_him.size():
		others[i].home = spot + round_him[i]
		others[i].reset()
	if what[0] == "fly":
		spot += Vector3(0, 0, 4.6)
	h.place(spot, turn)
	if not "worn" in what:
		h.anim.sheath.mode = h.Sheath.HAND
		h.anim.ready = 1.0
	m.cam.view = int(a.view)
	m.cam.snap_behind(h.heading)
	var eye := Camera3D.new()
	eye.fov = 30
	root.add_child(eye)
	if a.cam != "game":
		eye.make_current()
		m.mirror.source = eye
	var taps := {"chain": [0.0, 0.3, 0.62], "tap": [0.0], "sheathe": [0.0], "walkaway": [0.0], "two": [0.0, 0.3], "mix": [0.0, 0.7]}
	var boots := {"kick": [0.0], "kicks": [0.0, 0.3, 0.7], "fly": [0.0], "mix": [0.3, 1.1]}
	if what[0] == "fly": # already at a sprint when the clock starts
		m.touch.stick = Vector2(0, 1)
		m.touch.run_on = true
		for i in 48:
			await process_frame
	var shots: Array[Image] = []
	var next := float(a.from)
	var t := -0.25 if what[0] != "fly" else -0.02
	var last := -1.0
	while t < float(a.to) + 0.02:
		for k in taps.get(what[0], []):
			if last < k and t >= k:
				h.attack_down()
				h.attack_up()
		for k in boots.get(what[0], []):
			if last < k and t >= k:
				h.kick_down()
		if what[0] == "heavy" and last < 0.0 and t >= 0.0:
			h.attack_down()
		if what[0] in ["walk", "run", "sprint"] or (what[0] == "walkaway" and t > 0.9):
			m.touch.stick = Vector2(0, 0.5 if what[0] in ["walk", "walkaway"] else 1.0)
			m.touch.run_on = what[0] == "sprint"
		elif what[0] == "fly" and t > 0.05:
			m.touch.stick = Vector2.ZERO
			m.touch.run_on = false
		last = t
		var take := t >= next
		RenderingServer.render_loop_enabled = take
		var p: Vector3 = (h.global_position if a.cam != "still" else spot + Vector3(0, 0, -1.2)) + Vector3.UP * 0.95
		var b := Basis(Vector3.UP, h.heading if a.cam != "world" else 0.0)
		var from: Vector3 = {"side": Vector3(-4.4, 0.1, 0), "back": Vector3(0, 0.3, -4.4), "front": Vector3(0, 0.1, 4.4), "over": Vector3(0.3, 4.0, -2.0), "left": Vector3(4.4, 0.1, 0), "still": Vector3(-6.4, 0.2, 0)}.get(a.cam, Vector3(0, 0, 4))
		if (a.cam as String).begins_with("hand"): # close on his sword hand: hand, handback, handfront
			p = h.model.global_transform * h.anim.bone_at("RightHand").origin
			b = Basis(Vector3.UP, h.heading)
			from = {"hand": Vector3(-4.4, 0.6, 0.3), "handback": Vector3(-0.8, 0.8, -4.4), "handfront": Vector3(-1.5, 0.6, 4.4)}[a.cam]
		if a.cam in ["side", "back", "front", "left", "over", "still"]:
			b = Basis(Vector3.UP, turn)
		eye.global_position = p + b * from / float(a.zoom)
		eye.look_at(p + (Vector3.UP * 0.4 if float(a.zoom) > 1.5 and not (a.cam as String).begins_with("hand") else Vector3.ZERO))
		await process_frame
		if take:
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			if float(a.crop) > 0.0: # only the middle, this many times as wide as it is high
				var wide := int(im.get_height() * float(a.crop))
				im = im.get_region(Rect2i((im.get_width() - wide) / 2 + int(float(a.get("shift", "0")) * im.get_width()), 0, wide, im.get_height()))
			if int(a.tall) > 0:
				im.resize(int(a.tall) * im.get_width() / im.get_height(), int(a.tall), Image.INTERPOLATE_LANCZOS)
			shots.append(im)
			print("%.2f %s r %.2f clip %.2f sheath %d w %.2f off %.3f  draws %d tris %d" % [t, h.swing, h.swing_r, h.swing_t, h.anim.sheath.mode, h.anim.sheath.w, h.anim.sheath.off, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			next += float(a.every)
		t += 1.0 / 60.0
	var cols := int(a.cols)
	var sheet := Image.create(shots[0].get_width() * cols, shots[0].get_height() * ceili(float(shots.size()) / cols), false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, shots[i].get_size()), Vector2i(i % cols * shots[i].get_width(), i / cols * shots[i].get_height()))
	if sheet.get_width() > 3000:
		sheet.resize(3000, 3000 * sheet.get_height() / sheet.get_width(), Image.INTERPOLATE_LANCZOS)
	sheet.save_png(a.out)
	quit()
