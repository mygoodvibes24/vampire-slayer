extends SceneTree
## Plays a written scene with the real game, for judging movement: a strip of frames, a row of numbered pictures
## for a film, or only a table of what moved in jerks.
##   xvfb-run -a -s "-screen 0 1700x1000x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 -s res://tests/act.gd -- \
##       --do="0:attack 0.3:attack 0.6:gun" --folk="driver:0,1.7" --to=1.5 --every=0.05 --out=FILE.png
## do: moments "seconds:what[,number,number]". what: attack, hold, release, kick, gun (a tap), aim (GUN held), fire
##     (let go), stick,x,y  run,0/1  jump  dash  at,x,z,degrees  top (up on what is there)  look,yaw,pitch (radians, over a quarter second)  view,0-2  reload
## folk: "who:right,ahead[,health]" from where he stands, separated by blanks. The rest of them are sent away.
## cam: game, side, left, back, front, over, or free: --eye=x,y,z --at=x,y,z from where he starts.  --frames=DIR
## saves every frame.  --hunt=1: those of folk hunt him (else they stand there); without folk the real groups come.
## --cars=1: the traffic too; car,lane,z,speed[,pickup]  puts one more there (traffic.gd LANES).
##  --probe=1 also lists the joints that jerk.  --worn=1 starts with the sword on his back.

var a := {"out": "/tmp/act.png", "do": "", "folk": "driver:0,1.7", "cam": "game", "from": "0", "to": "1.2", "every": "0.05", "cols": "8", "w": "400", "h": "225",
	"zoom": "1", "view": "1", "crop": "0.95", "tall": "300", "frames": "", "probe": "0", "worn": "0", "eye": "", "at": "", "z": "36", "x": "0", "phone": "1", "fps": "60", "gun": "10", "hud": "0", "hunt": "0", "yaw": "0", "cars": "0"}
var _was := {}
var _v := {}
var _jerk := {}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1]
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(int(a.w), int(a.h)))
	seed(5)
	var st = root.get_node("Settings")
	st.phone_mode = a.phone == "1"
	st.passive = a.hunt == "0"
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.traffic.held = a.cars == "0"
	for i in 6:
		await process_frame
	st.apply_graphics()
	m._play()
	m._toast_t = 0.0
	m.touch.visible = false
	m.fps.visible = false
	st.show_fps = false
	var h = m.hero
	var spot := Vector3(float(a.x), 0, float(a.z))
	var turned := deg_to_rad(float(a.yaw)) # everybody, to the left
	var rest: Array = m.vampires.duplicate()
	for f in (a.folk if a.folk != "none" else "").split(" ", false):
		var p: PackedStringArray = f.split(":")
		var n := p[1].split(",")
		for v in rest:
			if v.who == p[0]:
				rest.erase(v)
				v.home = spot + Vector3(float(n[0]), 0, -float(n[1])).rotated(Vector3.UP, turned)
				v.home_yaw = turned if float(n[1]) >= 0.0 else turned + PI
				v.returns = false
				v.reset()
				if n.size() > 2:
					v.health = float(n[2])
				break
	if a.hunt == "1" and a.folk != "none":
		m.mode.quiet = 9999.0
		m.mode.out = []
		for v in m.vampires:
			v.mind.awake = not v in rest
			if v in rest:
				v.leave()
		rest = []
	elif a.hunt == "1":
		rest = []
	for v in rest:
		v.home = Vector3(9, 0, -40 - 3 * m.vampires.find(v))
		v.reset()
	h.place(spot, PI + turned)
	if a.worn == "0":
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
	var acts := []
	for e in a.do.split(" ", false):
		var p: PackedStringArray = e.split(":")
		acts.append([float(p[0]), p[1].split(",")])
	var shots: Array[Image] = []
	var t := -0.4
	var next := float(a.from)
	var look := Vector3.ZERO # what is left to turn, seconds
	var n := 0
	var tick := 1.0 / float(a.fps)
	while t < float(a.to) + tick * 0.5:
		while not acts.is_empty() and t >= acts[0][0] - 0.0001:
			var c: PackedStringArray = acts.pop_front()[1]
			match c[0]:
				"attack":
					h.attack_down()
					h.attack_up()
				"hold": h.attack_down()
				"release": h.attack_up()
				"kick": h.kick_down()
				"gun":
					h.gun_down()
					h.gun_up()
				"aim": h.gun_down()
				"fire": h.gun_up()
				"reload": h.reload_down()
				"heal": h.heal_down()
				"press": m.touch._down(7, m.touch.buttons().rage[0]) if m.touch.visible else h.rage_down()
				"touch": m.touch.visible = true
				"anger": h.rage.anger = float(c[1])
				"gore": h.rage.gore = float(c[1])
				"rage": # at once, whatever they have left
					h.rage.left = 99.0 if c.size() > 1 else 9.0
					h.rage.state = h.rage.RAGE
				"human": h.rage.human = true
				"health": h.health = float(c[1])
				"strike": # which, clip
					h.folk.filter(func(f): return f.alive())[int(c[1])].strike(c[2], h.folk[0].Hunter.BLOWS[c[2]])
				"jump": h.jump_down()
				"dash":
					h.run_down()
					h.run_up()
				"at": h.place(Vector3(float(c[1]), 0, float(c[2])), deg_to_rad(180.0 + float(c[3])))
				"top": h.global_position.y = m.street.top_y(h.global_position.x, h.global_position.z)
				"stick":
					var v := Vector2(float(c[1]), float(c[2]))
					m.touch.stick = v
					if a.phone == "0":
						for k in [["left", -v.x], ["right", v.x], ["forward", v.y], ["back", -v.y]]:
							Input.action_press(k[0], maxf(k[1], 0.0)) if k[1] > 0.0 else Input.action_release(k[0])
				"run":
					m.touch._run_id = 99 if c[1] == "1" else -1
					m.touch.run_on = c[1] == "1"
				"look": look = Vector3(float(c[1]), float(c[2]), 0.25)
				"nocars": m.traffic.clear()
				"car":
					var o = m.traffic.send(int(c[1]), float(c[3]), "pickup" if c.size() > 4 else "sedan", m.traffic.PAINTS[int(c[2]) % 7 if int(c[2]) > 0 else 1])
					o.z = float(c[2])
				"view": m.cam.view = int(c[1])
				"kneel": h.folk[int(c[1])]._act("ref_kneel", h.folk[0].KNEEL, h.folk[int(c[1])].model.rotation.y, 1.0)
				"reel": h.folk[int(c[1])].hurt(1.0, true, h.folk[int(c[1])].chest_at(), h.global_basis.z, h.global_position)
				"down": h.folk[int(c[1])]._knock(-h.folk[int(c[1])].global_basis.z, 1.2)
				"sight": # turn the picture onto one of them, as a player would: which, "head" or "chest", seconds
					var v: Node3D = h.folk.filter(func(f): return f.alive() and f.global_position.distance_to(h.global_position) < 40.0)[int(c[1])]
					var on: Vector3 = v.chest_at() if c[2] == "chest" else v.model.global_transform * v.anim.bone_at("Head").origin + Vector3.UP * 0.09
					on -= m.cam.global_position
					look = Vector3(wrapf(atan2(-on.x, -on.z) - m.cam.yaw, -PI, PI), atan2(on.y, Vector2(on.x, on.z).length()) - m.cam.pitch, 0.25)
		if look.z > 0.0:
			var s := minf(tick, look.z)
			m.cam.look(Vector2(-look.x, -look.y) * s / 0.25)
			look.z -= s
		var take: bool = t >= next - 0.0001 and a.out != ""
		var film: bool = a.frames != "" and t >= float(a.from) - 0.0001
		RenderingServer.render_loop_enabled = take or film
		if a.cam != "game":
			var p: Vector3 = h.global_position + Vector3.UP * 0.95
			var b := Basis(Vector3.UP, PI + turned)
			var from: Vector3 = {"side": Vector3(-4.4, 0.1, 0), "left": Vector3(4.4, 0.1, 0), "back": Vector3(0, 0.3, -4.4), "front": Vector3(0, 0.1, 4.4), "over": Vector3(0.3, 4.0, -2.0)}.get(a.cam, Vector3.ZERO)
			if a.cam == "free":
				eye.global_position = spot + _v3(a.eye)
				eye.look_at(spot + _v3(a.at))
			else:
				eye.global_position = p + b * from / float(a.zoom)
				eye.look_at(p)
		await process_frame
		if a.probe == "1" and t > 0.0:
			_probe(h, t, tick)
		if take or film:
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			if film:
				im.save_jpg("%s/%05d.jpg" % [a.frames, n], 0.93)
				n += 1
			if take:
				if float(a.crop) > 0.0:
					var wide := int(im.get_height() * float(a.crop))
					im = im.get_region(Rect2i((im.get_width() - wide) / 2, 0, wide, im.get_height()))
				im.resize(int(a.tall) * im.get_width() / im.get_height(), int(a.tall), Image.INTERPOLATE_LANCZOS)
				shots.append(im)
				print("%.2f  %.2f,%.2f,%.2f %s %s r %.2f clip %.2f pace %.1f  draws %d tris %d" % [t, h.global_position.x, h.global_position.y, h.global_position.z, "air" if h.leap.air else "", h.swing, h.swing_r, h.swing_t, h.ground_speed, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
				next += float(a.every)
		t += tick
	if a.probe == "1":
		var l: Array = _jerk.values()
		l.sort_custom(func(x, y): return x[0] > y[0])
		for x in l.slice(0, 14):
			print("jerk %5.1f m/s in a frame  %s at %.3f  (%s, clip %.3f)" % x)
	if not shots.is_empty():
		var cols := int(a.cols)
		var sheet := Image.create(shots[0].get_width() * cols, shots[0].get_height() * ceili(float(shots.size()) / cols), false, Image.FORMAT_RGB8)
		for i in shots.size():
			sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, shots[i].get_size()), Vector2i(i % cols * shots[i].get_width(), i / cols * shots[i].get_height()))
		if a.out.ends_with(".jpg"):
			sheet.save_jpg(a.out, 0.88)
		else:
			sheet.save_png(a.out)
	quit()


func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


## The sudden changes of speed of every joint, against his middle; the hit-stop is left out.
func _probe(h, t: float, tick: float) -> void:
	if h.freeze > 0.0 or h._drag > 0.0:
		_was.clear()
		_v.clear()
		return
	for j in ["Hips", "Head", "LeftHand", "RightHand", "LeftToeBase", "RightToeBase", "Spine", "LeftForeArm", "RightForeArm", "LeftLeg", "RightLeg"]:
		var p: Vector3 = h.model.global_transform * h.anim.bone_at(j).origin
		if _was.has(j):
			var v: Vector3 = (p - _was[j]) / tick
			if _v.has(j):
				var d: float = v.distance_to(_v[j])
				var key: String = j + "%.1f" % t
				if d > 2.5 and (not _jerk.has(key) or _jerk[key][0] < d):
					_jerk[key] = [d, j, t, h.swing, h.swing_t]
			_v[j] = v
		_was[j] = p
