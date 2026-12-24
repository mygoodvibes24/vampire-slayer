extends SceneTree
## Films the shots of the trailer in the real game, each one a small scene of its own: who stands where, which buttons
## are pressed when, and where the camera is, once for the wide picture and once for the upright one.
##   xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --path comic --rendering-driver opengl3 --fixed-fps 240 -s res://tests/trailer.gd -- shot=combo out=/tmp/x [tall=1] [size=1920x1080] [every=1] [a=0.5 b=2.0: only these seconds of it]
## Writes 0000.jpg ... at 60 a second and sounds.json: what was heard, when, how loud and how high.
## The game runs in steps of 1/240 s, so that a slow moment is truly drawn slow.
## Places are [to his right, up, ahead] of where he begins. `cam` and `tall`: [second, eye, looks at, lens], eased from one to the next.

const SHOTS := preload("res://tests/trailer_shots.gd").ALL
const Swings = preload("res://scripts/swings.gd")

## In the game whoever stands between the camera and Dominic is seen through. In a film they stand there on purpose.
class Unveil extends Node:
	var film: SceneTree
	func _process(_d: float) -> void:
		if film.eye == null:
			return
		for v in film.main.vampires:
			if v._veil > 0.0 or v.mesh.material_override == v.burn_mat:
				v._veil = 0.0
				v._burn("veil", 0.0)
				if v.alive():
					v._wear(v.mat)
		if film.shot.has("soft"): # how dark what lies on the wet road under them is
			var g = film.main.street.ground
			var l = g.get_shader_parameter("folk")
			for i in l.size():
				l[i].w *= film.shot.soft
			g.set_shader_parameter("folk", l)


var o := {"shot": "combo", "out": "/tmp/trailer", "tall": "", "size": "", "every": "1", "a": "0", "b": "99"}
var main: Node
var eye: Camera3D
var heard := []
var game_t := 0.0
var out_t := 0.0
var shot: Dictionary
var frame0 := Transform3D()
var base := Vector3.ZERO
var bot = null
var ups := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.split("=", true, 1)
		o[k[0]] = k[1]
	_run.call_deferred()


func _run() -> void:
	shot = SHOTS[o.shot]
	seed(int(shot.get("seed", 5)))
	var tall: bool = o.tall != ""
	if o.size == "":
		o.size = "1080x1920" if tall else "1920x1080"
	var s: PackedStringArray = o.size.split("x")
	root.size = Vector2i(int(s[0]), int(s[1]))
	DisplayServer.window_set_size(root.size)
	var play: bool = shot.has("play")
	root.get_node("Settings").phone_mode = false
	main = load("res://scenes/fight.tscn").instantiate()
	root.add_child(main)
	await process_frame
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.render_loop_enabled = false
	for i in 4:
		await process_frame
	var ears: Node = load("res://tests/trailer_ears.gd").new()
	ears.film = self
	main.add_child(ears)
	main.sound = ears
	main._ladies()
	main.begin("fight", 0, "mixed")
	main.stage = "street" # (nobody comes by himself)
	var h: Node3D = main.hero
	var at: Array = shot.get("from", [0.0, -30.0, 0.0])
	h.place(Vector3(at[0], 0, at[1]), at[2])
	h.bandages = 2
	h.health = shot.get("health", 100.0)
	if shot.get("armed", true):
		h.anim.sheath.mode = h.Sheath.HAND
		h.anim.ready = 1.0
	frame0 = Transform3D(Basis(Vector3(-cos(at[2]), 0, sin(at[2])), Vector3.UP, Vector3(sin(at[2]), 0, cos(at[2]))), h.global_position)
	_folk(shot.who_tall if tall and shot.has("who_tall") else shot.get("who", []))
	main.cam.snap_behind(h.heading)
	main.cam.yaw += shot.get("look", 0.0)
	main.hero_hud.reset()
	main.hud.visible = play
	main.fps.visible = false
	main.story.running = true # (for bot.gd: there is somebody to fight)
	main._say("", 0.0)
	main.toast.modulate.a = 0.0
	if play:
		root.get_node("Settings").phone_mode = shot.play == "thumb"
		main._layout()
		h.rage.anger = shot.get("anger", 0.3)
	if shot.has("cars"):
		main.traffic.rng.seed = int(shot.cars)
		main.traffic.drive(7, h.global_position)
	else:
		main.traffic.clear()
	if not play:
		eye = Camera3D.new()
		eye.near = 0.05
		eye.far = 900.0
		root.add_child(eye)
		eye.current = true
		main.shades.cam = eye
	else:
		eye = null
	if shot.has("bot"):
		bot = load("res://tests/bot.gd").new(main)
		bot.rows = shot.bot
	if o.get("only", "") == "hud": # (the bars by themselves on black, to lay over an upright cut-out of the same seconds)
		root.disable_3d = true
		RenderingServer.set_default_clear_color(Color.BLACK)
	if shot.has("soft"): # (the picture of whoever stands on the wet road, which ends in a hard edge close by: here it runs out)
		var wet := Shader.new()
		var hard := "(1.0 - edge(0.23 + 0.05 * hand.g - 0.10 * step(1.45, high), off)) * step(high, 1.78)"
		var was: String = main.street.ground.shader.code
		assert(hard in was)
		wet.code = was.replace(hard, "0.40 * smoothstep(0.42, 0.06, off + 0.10 * (hand.g - 0.5)) * smoothstep(1.7, 0.5, high)")
		main.street.ground.shader = wet
	base = h.global_position
	var last := Unveil.new() # (after everybody else)
	last.film = self
	last.process_priority = 1000
	root.add_child(last)
	DirAccess.make_dir_recursive_absolute(o.out)
	var todo: Array = shot.get("do", []).duplicate(true)
	var t := -float(shot.get("pre", 0.0))
	var secs: float = minf(shot.secs, float(o.b))
	var every := int(o.every)
	var n := 0
	var frame := 0
	var owe := 0.0
	var lead := 0
	out_t = -99.0
	# warm: his clothes hang, everything is drawn once
	for i in 60:
		_do(todo, t, true)
		await process_frame
	h.calm = 0.0
	while t < secs - 0.0001:
		var rolling := t >= -0.0001
		var speed := _speed(maxf(t, 0.0)) if rolling else 1.0
		owe += 4.0 * speed
		var steps := int(owe)
		owe -= steps
		var take := rolling and frame % every == 0 and t >= float(o.a) - 0.0001
		for i in maxi(steps, 1) if take else steps:
			var still: bool = steps == 0
			main.process_mode = Node.PROCESS_MODE_DISABLED if still else Node.PROCESS_MODE_ALWAYS
			var sub := t + (i / maxf(steps, 1.0)) / 60.0
			out_t = sub
			if not still:
				_do(todo, sub, false)
				if bot != null:
					bot.tick(1.0 / 240.0)
				game_t += 1.0 / 240.0
			RenderingServer.render_loop_enabled = take and i == maxi(steps, 1) - 1
			_look(maxf(sub, 0.0), tall)
			await process_frame
		if take:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [o.out, n], 0.94)
			n += 1
		if rolling:
			frame += 1
		t += 1.0 / 60.0
	var f := FileAccess.open(o.out + "/sounds.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(heard))
	f.close()
	print(o.shot, " ", n, " pictures")
	quit()


## How fast time goes: [[second of the film, speed], ...], eased.
func _speed(t: float) -> float:
	var r: Array = shot.get("pace", [[0.0, 1.0]])
	for i in range(1, r.size()):
		if t < r[i][0]:
			return lerpf(r[i - 1][1], r[i][1], smoothstep(r[i - 1][0], r[i][0], t))
	return r[-1][1] if t >= r[0][0] else r[0][1]


func _place(p: Array) -> Vector3:
	return frame0 * Vector3(p[0], p[1], p[2])


## Who is there: {k: "m0", at: [right, ahead], yaw (0: he looks the way Dominic does, PI: at him), hp, on (hunts), walk: speed}
func _folk(who: Array) -> void:
	var lot := []
	for v in main._men + main._women:
		v.leave()
	for w in who:
		var v = main._who(w.k)
		var p := _place([w.at[0], 0.0, w.at[1]])
		v.home = Vector3(p.x, main.street.ground_y(p.x, p.z), p.z)
		v.home_yaw = main.hero.heading + w.get("yaw", PI)
		v.reset()
		if w.has("hp"):
			v.health = w.hp
			v.second = 0.0
		if w.has("walk"):
			var pace: float = w.walk
			var to: float = v.home_yaw
			v.told = func(me, d): me.walk(Vector3(sin(to), 0, cos(to)), pace, d)
		if w.has("eyes"):
			v.looks_to = _place(w.eyes)
		if w.has("glow"):
			v.glow = w.glow
		lot.append(v)
	main.vampires = lot
	main.pack.folk = lot
	main.folk = lot
	main.hero.folk = lot
	main.bars.folk = lot
	main.traffic.folk = lot
	if not lot.is_empty():
		main._press_on(lot.size(), main.STREET[mini(lot.size(), 4)])
	main.pack.on = shot.get("hunt", false)
	if main.pack.on:
		for v in lot:
			v.mind.awake = true


## What happens: [second of the film, what, more]
func _do(todo: Array, t: float, before: bool) -> void:
	var h = main.hero
	for u in ups.duplicate():
		if game_t >= u[0]:
			ups.erase(u)
			h.call(u[1])
	while not todo.is_empty() and (t >= todo[0][0] - 0.0001 if not before else todo[0][0] <= -90.0):
		var d: Array = todo.pop_front()
		match d[1]:
			"attack", "kick", "gun":
				h.call(d[1] + "_down")
				if d[1] != "kick":
					ups.append([game_t + 0.03, d[1] + "_up"])
			"heavy":
				h.attack_down()
				ups.append([game_t + 0.5, "attack_up"])
			"aim":
				h.gun_down()
			"fire":
				h.gun_up()
			"jump":
				h.jump_down()
			"dash":
				h.run_down()
				ups.append([game_t + 0.05, "run_up"])
			"walk": # (a share of the stick, straight ahead by the game's camera)
				for k in ["forward", "sprint"]:
					Input.action_release(k)
				if d[2] > 0.0:
					Input.action_press("forward", minf(d[2], 1.0))
				if d[2] > 1.0:
					Input.action_press("sprint")
			"rage":
				h.rage._break()
			"raging": # he is in it already
				h.rage.state = h.rage.RAGE
				h.rage.t = 1.0
				h.rage.left = 13.0
				h.rage.look = 1.0
			"stow":
				h.calm = 99.0
			"kneel":
				var v = main.vampires[d[2]]
				v._act("ref_kneel", v.KNEEL, v.model.rotation.y, 0.8)
			"strike": # [t, "strike", who, which blow]
				var v = main.vampires[d[2]]
				v.told = Callable()
				v.mind.awake = true
				v.strike(d[3], v.Hunter.BLOWS[d[3]])
			"walks": # [t, "walks", who, metres a second]
				var v = main.vampires[d[2]]
				var pace: float = d[3]
				v.told = func(me, dt): me.walk((h.global_position - me.global_position) * Vector3(1, 0, 1), pace, dt) if me.global_position.distance_to(h.global_position) > 1.7 else me._face(dt)
			"hunt":
				main.pack.on = true
				for v in main.vampires:
					v.told = Callable()
					v.mind.awake = true
			"mouth":
				main.vampires[d[2]].say = d[3]
			"glow":
				main.vampires[d[2]].glow = d[3]
			"hp":
				main.vampires[d[2]].health = d[3]


func _look(t: float, tall: bool) -> void:
	if eye == null:
		return
	eye.current = true
	var k: Array = shot.tall if tall and shot.has("tall") else shot.cam
	var a: Array = k[0]
	var b: Array = k[0]
	var f := 0.0
	for i in range(1, k.size()):
		if t >= k[i - 1][0]:
			a = k[i - 1]
			b = k[i]
			f = smoothstep(0.0, 1.0, clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)) if shot.get("ease", true) else clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var on: Node3D = main.hero
	if shot.has("on"):
		on = main.vampires[shot.on]
	var began: Vector3 = main.hero.global_position if t <= 0.0 and not shot.has("on") else base
	if t <= 0.0:
		base = on.global_position if shot.get("rebase", false) or not shot.has("on") else base
	var gone := Vector3.ZERO
	if shot.get("follow", 0.0) > 0.0:
		gone = (on.global_position - (on.home if shot.has("on") else frame0.origin)) * Vector3(1, 0, 1) * shot.follow
	var e := _place([lerpf(a[1][0], b[1][0], f), lerpf(a[1][1], b[1][1], f), lerpf(a[1][2], b[1][2], f)]) + gone
	var l := _place([lerpf(a[2][0], b[2][0], f), lerpf(a[2][1], b[2][1], f), lerpf(a[2][2], b[2][2], f)]) + gone
	# a hand holds it: hardly to be seen
	var w := t * 1.7 + 3.0
	var much: float = shot.get("hand", 0.012)
	e += Vector3(sin(w * 1.3) + 0.5 * sin(w * 2.9), sin(w * 1.7 + 1.0), sin(w * 1.1 + 2.0)) * much
	for x in heard: # (it feels a blow, a little)
		if x[1] in ["flesh", "roar", "shot", "fall"] and t - x[0] >= 0.0 and t - x[0] < 0.25:
			e.y += 0.022 * sin((t - x[0]) * 70.0) * (1.0 - (t - x[0]) / 0.25)
	eye.global_position = e
	eye.look_at(l, Vector3.UP.rotated(Vector3.BACK, shot.get("roll", 0.0)))
	eye.fov = lerpf(a[3], b[3], f)
