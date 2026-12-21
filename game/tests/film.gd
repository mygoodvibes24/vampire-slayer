extends SceneTree
## A strip of frames of a fight, for judging movement by eye.
##   xvfb-run -a -s "-screen 0 1700x1000x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 -s res://tests/film.gd -- --out=FILE.png --do=chain --cam=game --from=0 --to=1.2 --every=0.05
## do: chain (three taps), tap (one), heavy, sheathe (one tap, then waits), idle, walk, run, sprint;
## walkaway (a tap, then walks on while he sheathes); add +empty for nobody in reach, +doorman to hit him.
## cam: game, side, back, front, over.

var a := {"out": "/tmp/film.png", "do": "chain", "cam": "game", "from": "0", "to": "1.2", "every": "0.05", "cols": "6", "w": "400", "h": "225", "zoom": "1", "view": "1"}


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
	if not "empty" in what:
		if not "post" in what: # out in the open, facing up the street
			v.home = Vector3(0, m.street.ground_y(0, 34), 34)
			v.home_yaw = 0.0
			v.reset()
		var yaw: float = v.home_yaw
		spot = v.home + Vector3(sin(yaw), 0, cos(yaw)) * 1.7
		turn = yaw + PI
	h.place(spot, turn)
	m.cam.view = int(a.view)
	m.cam.snap_behind(h.heading)
	var eye := Camera3D.new()
	eye.fov = 30
	root.add_child(eye)
	if a.cam != "game":
		eye.make_current()
		m.mirror.source = eye
	var taps := {"chain": [0.0, 0.3, 0.62], "tap": [0.0], "sheathe": [0.0], "walkaway": [0.0], "two": [0.0, 0.3]}
	var shots: Array[Image] = []
	var next := float(a.from)
	var t := -0.25
	var last := -1.0
	while t < float(a.to) + 0.02:
		for k in taps.get(what[0], []):
			if last < k and t >= k:
				h.attack_down()
				h.attack_up()
		if what[0] == "heavy" and last < 0.0 and t >= 0.0:
			h.attack_down()
		if what[0] in ["walk", "run", "sprint"] or (what[0] == "walkaway" and t > 0.9):
			m.touch.stick = Vector2(0, 0.5 if what[0] in ["walk", "walkaway"] else 1.0)
			m.touch.run_on = what[0] == "sprint"
		last = t
		var take := t >= next
		RenderingServer.render_loop_enabled = take
		var p: Vector3 = h.global_position + Vector3.UP * 0.95
		var b := Basis(Vector3.UP, h.heading if a.cam != "world" else 0.0)
		var from: Vector3 = {"side": Vector3(-4.4, 0.1, 0), "back": Vector3(0, 0.3, -4.4), "front": Vector3(0, 0.1, 4.4), "over": Vector3(0.3, 4.0, -2.0), "left": Vector3(4.4, 0.1, 0)}.get(a.cam, Vector3(0, 0, 4))
		if a.cam in ["side", "back", "front", "left", "over"]:
			b = Basis(Vector3.UP, turn)
		eye.global_position = p + b * from / float(a.zoom)
		eye.look_at(p + (Vector3.UP * 0.4 if float(a.zoom) > 1.5 else Vector3.ZERO))
		await process_frame
		if take:
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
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
