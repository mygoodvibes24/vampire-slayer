extends SceneTree
## Pictures of a script of button presses, played in the real scene at 60 frames a second.
##   godot --path comic --rendering-driver opengl3 --fixed-fps 60 -s res://tests/look.gd -- out=/tmp/x size=1280x720 do="0.2:attack 0.5:kick" at="0.3,0.6" view=game|front|side|back [film=1] [from=x,z] [touch=1]
## scene=street plays the story, wave=n from its n-th fight (bot=1 walks and fights it).
## Buttons: attack kick gun jump rage (tapped), heavy (held 0.5 s), aim (held 0.8 s), dash; walk/run/sprint/stop, left/right/back turn the stick; look=<yaw>;
## scene=fight wave=0|1|2 plays against vampires (crew=woman, or crew=mixed wave=0|1); still=1 leaves them standing; bot=1 (or rows of buttons: attack_kick_gun,...) plays him; man=x,z,yaw puts the first one there, who=man looks at him, who=both at the two of them, look=n is his clothes;
## v_claw v_left v_leap v_bite v_slow v_slip v_wake v_walk v_run v_stop v_front v_side v_back v_shot v_head v_kick v_kill v_die are done by him or to him.
## front_hit back_hit left_hit right_hit thrown dead held bind fury, or the name of a move.
var o := {"out": "/tmp/look", "size": "1280x720", "do": "", "at": "", "view": "game", "film": "", "from": "", "touch": "", "hud": "", "dist": "", "to": "3.0", "yaw": "", "scene": "main", "wave": "0", "still": "", "man": "", "who": "", "crew": "men", "looks": "", "high": "0.95", "fov": "30", "bot": "", "seed": "5", "bot_from": "", "every": "1"}
var main: Node
var eye: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.split("=", true, 1)
		o[k[0]] = k[1]
	_run.call_deferred()


func _run() -> void:
	seed(int(o.seed))
	var s: PackedStringArray = o.size.split("x")
	root.size = Vector2i(int(s[0]), int(s[1]))
	DisplayServer.window_set_size(root.size)
	main = load("res://scenes/%s.tscn" % o.scene).instantiate()
	root.add_child(main)
	await process_frame
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	if o.touch != "":
		root.get_node("Settings").phone_mode = true
		main._layout()
	if o.scene == "fight":
		_vampires()
	if o.scene == "street":
		main.traffic.rng.seed = int(o.seed)
		main.traffic.clear()
		main.begin("street", int(o.wave))
	main.hud.visible = o.hud != "" or o.touch != ""
	var h: Node3D = main.hero
	if o.from != "":
		var p: PackedFloat64Array = o.from.split_floats(",")
		h.place(Vector3(p[0], 0, p[1]), p[2] if p.size() > 2 else 0.0)
		main.cam.snap_behind(h.heading)
	if o.view != "game":
		eye = Camera3D.new()
		eye.fov = float(o.fov)
		root.add_child(eye)
	var todo := []
	for d in String(o.do).split(" ", false):
		var k := d.split(":")
		todo.append([float(k[0]), k[1]])
	var shots := Array(String(o.at).split(",", false)).map(func(x): return float(x))
	var last: float = float(o.to) if o.film != "" else shots.max()
	DirAccess.make_dir_recursive_absolute(o.out)
	for i in 20:
		await process_frame
	var bot = load("res://tests/bot.gd").new(main) if o.bot != "" else null
	if o.bot.contains(","):
		bot.rows = Array(o.bot.replace("_", " ").split(","))
	if o.film != "" or o.hud != "":
		main._say("", 0.0) # (no hints in a film)
		main.toast.modulate.a = 0.0
	var t := 0.0
	var ups := []
	var n := 0
	var i := 0
	var most := [0, 0]
	while t <= last + 0.001:
		for u in ups.duplicate():
			if t >= u[0]:
				ups.erase(u)
				_key(u[1], false)
		while not todo.is_empty() and t >= todo[0][0] - 0.001:
			var w: String = todo.pop_front()[1]
			match w:
				"walk", "run", "sprint", "stop", "left", "right", "back":
					for k in ["forward", "left", "right", "back", "sprint"]:
						if Input.is_action_pressed(k):
							_key(k, false)
							Input.action_release(k)
					if w == "run":
						_key("forward", true)
						_key("sprint", true)
					elif w == "walk":
						_key("forward", true, 0.5)
					elif w != "stop":
						_key(w, true)
				"heavy":
					_key("attack", true)
					ups.append([t + 0.5, "attack"])
				"aim":
					_key("gun", true)
					ups.append([t + 1.0, "gun"])
				"dash":
					_key("sprint", true)
					ups.append([t + 0.08, "sprint"])
				"front_hit", "back_hit", "left_hit", "right_hit", "thrown", "dead": # (somebody strikes him)
					var side: float = {"back_hit": PI, "left_hit": PI * 0.5, "right_hit": -PI * 0.5}.get(w, 0.0) + h.heading
					h.safe_t = 0.0
					h.struck_by(999.0 if w == "dead" else 5.0, h.global_position + Vector3(sin(side), 0, cos(side)), "leap" if w == "thrown" else "claw")
				"held", "bind":
					h._taken("ref_held") if w == "held" else _bind(h)
				"fury":
					h.rage._break()
				_ when w.begins_with("v_"):
					_him(w.substr(2))
				_ when w.begins_with("ref_"): # (a finisher, with nobody there)
					h.target = main.dummies[0] if "grab" in w else null
					h._held_at = h.global_position + Vector3(sin(h.heading), 0, cos(h.heading)) * 0.7
					h._held_yaw = h.heading
					h._begin(w)
				_:
					if w.begins_with("look"):
						main.cam.look(Vector2(-float(w.substr(4)), 0))
					elif w == "stow":
						h.calm = 99.0
					else:
						_key(w, true)
						ups.append([t + 0.06, w])
		if bot != null and (o.bot_from == "" or t > float(o.bot_from)):
			bot.tick(1.0 / 60.0)
		await process_frame
		most[0] = maxi(most[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		most[1] = maxi(most[1], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if eye != null:
			var seen: Node3D = main.vampires[0].model if o.who == "man" else h
			var faces: float = main.vampires[0].model.rotation.y if o.who == "man" else h.heading
			var a: float = {"front": 0.35, "side": 1.45, "back": 2.9}.get(o.view, 0.0) + (float(o.yaw) if o.yaw != "" else faces)
			var c := seen.global_position + Vector3.UP * float(o.high)
			if o.who == "both":
				c = c.lerp(main.vampires[0].model.global_position + Vector3.UP * float(o.high), 0.5)
			var far := float(o.dist) if o.dist != "" else 4.4
			eye.global_position = c + Vector3(sin(a), 0.12, cos(a)) * far
			eye.look_at(c)
			eye.current = true
		i += 1
		var take: bool = (o.film != "" and i % int(o.every) == 0) or (not shots.is_empty() and t >= shots[0] - 0.0001)
		if take:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [o.out, n], 0.93)
			n += 1
			if o.film == "":
				shots.pop_front()
		t += 1.0 / 60.0
	print("calls at most ", most[0], " tris ", most[1])
	quit()


func _vampires() -> void:
	if o.crew != "men":
		main.begin("fight", int(o.wave), o.crew)
	main._again(int(o.wave))
	if o.man != "":
		var p: PackedFloat64Array = o.man.split_floats(",")
		var v = main.vampires[0]
		if o.looks != "":
			v.leave()
			v = main._one("Look9", "man" if o.crew == "men" else "woman", int(o.looks))
			v.pack = main.pack
			v.mind.pack = main.pack
			main.vampires[0] = v
			main._men[0] = v
			if o.crew == "woman":
				main._women[0] = v
		v.home = Vector3(p[0], main.street.ground_y(p[0], p[1]), p[1])
		v.home_yaw = p[2]
		v.reset()
	if o.still != "":
		main.pack.on = false


## The first of them does it, or it is done to him.
func _him(w: String) -> void:
	var v = main.vampires[0]
	var ahead := Vector3(sin(v.model.rotation.y), 0, cos(v.model.rotation.y))
	var at: Vector3 = v.chest_at()
	var from: Vector3 = v.global_position + ahead * 1.2
	v.mind.awake = true
	match w:
		"claw", "left", "bite", "leap", "slow":
			var ways: Dictionary = v.mind.w
			var n: String = {"claw": ways.quick[0], "left": ways.quick[1], "bite": ways.bite, "leap": ways.get("leap", ways.bite), "slow": ways.get("slow", ways.quick[0])}[w]
			v.strike(n, v.Hunter.BLOWS[n])
		"slip": v.slip(true)
		"wake": v._act(v.OWN[v.kin].wake[0], v.WAKE, v.model.rotation.y, 1.0)
		"walk", "run":
			var way := ahead
			v.told = func(me, d): me.walk(way, me.mind.w.prowl if w == "walk" else me.mind.w.run, d)
		"stop": v.told = Callable()
		"front": v.hurt(1.0, true, at, Vector3.DOWN * 0.8, from)
		"side": v.hurt(1.0, true, at, ahead.cross(Vector3.UP), from)
		"back": v.hurt(1.0, true, at, ahead, v.global_position - ahead)
		"shot": v.hurt(8.0, false, at, -ahead, from + ahead * 4.0, 0.0, "body", "shot")
		"head": v.hurt(1.0, false, at + Vector3.UP * 0.4, -ahead, from + ahead * 4.0, 0.0, "head", "shot")
		"kick": v.hurt(6.0, false, at, -ahead, from, 5.2, "body", "kick")
		"kill": v.hurt(99.0, false, at, ahead.cross(Vector3.UP), from)
		"die": v.hurt(99.0, false, at, -ahead, from + ahead * 4.0, 0.0, "body", "shot")


## (real keys, as a player presses them)
func _key(n: String, down: bool, much := 1.0) -> void:
	if much < 1.0: # half a stick has no key
		if down:
			Input.action_press(n, much)
		return
	if n == "attack":
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_X
		b.pressed = down
		Input.parse_input_event(b)
		return
	var e := InputEventKey.new()
	e.physical_keycode = {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "sprint": KEY_SHIFT, "kick": KEY_F, "gun": KEY_G, "jump": KEY_SPACE, "rage": KEY_Q, "reload": KEY_R, "cam": KEY_C}[n]
	e.keycode = e.physical_keycode
	e.pressed = down
	Input.parse_input_event(e)


func _bind(h: Node) -> void:
	h.health = 30.0
	h.bandages = 1
	h.heal_down()
