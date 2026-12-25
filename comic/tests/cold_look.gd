extends SceneTree
## Pictures of the kitchen, the cold room and the lift from the player's own camera, or from anywhere:
##   godot --path comic --rendering-driver opengl3 --fixed-fps 60 -s res://tests/cold_look.gd -- out=/tmp/x size=844x390 do="kitchen:1 at:-0.3,-1.6,0 pull:0.5 lit:2 look:0.8 among:1.5,3.5,0.4 fight:1 wait:2 dark:1 way: eye:0,8,4,1,0,4,60"
## `kitchen:s` s seconds into it; `at:x,z,yaw` he stands there; `pull:s` s seconds after his hand goes to the switch; `lit:s` so
## long after it is thrown; `look:s` the picture from the threshold; `among:x,z,yaw`; `fight:s` begun again as after a fall; `wakes:s`
## s seconds after they begin to wake; `dark:s` s seconds after the lamps go; `way:` it is won; `ride:s` s seconds into the lift's scene; `stab:s`; `wait:s`: s seconds more;
## `eye:x,y,z,x,y,z,lens`: from there to there. `touch=1`: a phone.
## `film=n`: n seconds of the bot from the black to the card at most; with --write-movie x.avi before the -- it comes with its sound.
var o := {"film": "", "out": "/tmp/cold", "size": "844x390", "do": "kitchen:1", "touch": "1", "seed": "5"}
var main: Node
var c
var n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.split("=", true, 1)
		o[k[0]] = k[1]
	_run.call_deferred()


func _wait(s: float) -> void:
	for i in int(s * 60.0):
		await process_frame


func _run() -> void:
	seed(int(o.seed))
	var s: PackedStringArray = o.size.split("x")
	if o.film == "": # (a film has the size of its window: --resolution)
		root.size = Vector2i(int(s[0]), int(s[1]))
		DisplayServer.window_set_size(root.size)
	main = load("res://scenes/street.tscn").instantiate()
	root.add_child(main)
	await process_frame
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	root.get_node("Settings").phone_mode = o.touch != "0"
	main._layout()
	c = main.story.cold
	DirAccess.make_dir_recursive_absolute(o.out)
	for i in 20:
		await process_frame
	main.begin("street", main.story.COLD)
	if o.film != "":
		main.sound.on = true # (as after the first touch)
		var bot = load("res://tests/cold_bot.gd").new(main)
		bot.heals = true
		bot.hand = 1.3
		var fps := 1.0 / maxf(root.get_process_delta_time(), 0.001)
		var after := 0.0
		for i in int(float(o.film) * fps):
			bot.play(1.0 / fps)
			await process_frame
			after += 1.0 / fps if main.story.ended else 0.0
			if after > 3.0:
				break
		quit()
		return
	while c.part != c.KITCHEN:
		await process_frame
	var h: Node3D = main.hero
	for d in String(o.do).split(" ", false):
		var k := d.split(":")
		var p: PackedFloat64Array = (k[1] if k.size() > 1 else "").split_floats(",")
		match k[0]:
			"eye":
				c._eye.fov = p[6]
				c._eye.look_at_from_position(c.Cold.out(Vector3(p[0], p[1], p[2])), c.Cold.out(Vector3(p[3], p[4], p[5])))
				c._eye.current = true
				main.hud.visible = false
				await _take(k[0])
				main.hud.visible = true
				main.cam.current = true
				continue
			"kitchen", "wait":
				await _wait(p[0])
			"at":
				h.place(c.Cold.out(Vector3(p[0], 0, p[1])), p[2])
				main.cam.snap_behind(p[2])
				await _wait(0.3)
			"pull":
				if c.part == c.KITCHEN:
					h.place(c.Cold.out(c.AT_SWITCH), 0.0)
					main.cam.snap_behind(0.0)
					await process_frame
					c.use()
				while c._t < p[0]:
					await process_frame
			"lit":
				c.rooms.pull(1.0)
				c.part = c.OPENS
				c._t = 0.0
				await _wait(p[0])
			"look":
				c._let_go()
				c._hums = 9
				c.rooms.open_door(1.0)
				c._look()
				await _wait(p[0])
			"among":
				c._let_go()
				c.rooms.open_door(1.0)
				c._go_among()
				c._wakes = -1.0
				h.place(c.Cold.out(Vector3(p[0], 0, p[1])), p[2])
				main.cam.snap_behind(p[2])
				await _wait(0.8)
			"eyes": # `eyes:x,z,yaw`: from there he walks on, and her eyes have just opened
				c._let_go()
				c.rooms.open_door(1.0)
				c._go_among()
				h.place(c.Cold.out(Vector3(p[0], 0, p[1])), p[2])
				main.cam.snap_behind(c.AWRY)
				while c._open < 0.36 and c.part == c.AMONG:
					Input.action_press("forward")
					await process_frame
				Input.action_release("forward")
			"stab":
				h.attack_down()
				h.attack_up()
				await _wait(p[0])
			"wakes":
				c._wakes = 0.0
				while c.part != c.FIGHT:
					await process_frame
				await _wait(p[0])
			"fight":
				c._fight(true)
				await _wait(p[0])
			"dark":
				for v in main.vampires.slice(2):
					v.leave()
				while c.out < p[0]:
					h.health = 100.0
					await process_frame
			"way":
				for v in main.vampires:
					v.leave()
				while c.part != c.WAY:
					await process_frame
				await _wait(0.5)
			"ride": # `ride:s`: the lift, s seconds into its scene
				if c.part != c.LIFT:
					c._go_down()
				while c._t < p[0] and c.part == c.LIFT:
					await process_frame
		await _take(k[0])
	quit()


func _take(what: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	n += 1
	root.get_texture().get_image().save_png("%s/%02d-%s.png" % [o.out, n, what])
	print("%02d-%s  %s  %d draws, %d triangles" % [n, what, c.NAMES[c.part], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
