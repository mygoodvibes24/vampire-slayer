extends SceneTree
## Pictures of the club from the player's own camera, or from anywhere:
##   godot --path comic --rendering-driver opengl3 --fixed-fps 60 -s res://tests/club_look.gd -- out=/tmp/x size=844x390 do="hall:-13,0,0 cross:4.4,0,0 floor:12,0,0 way:20,-3,3.1"
## Each of `do` is a part of club_fight.gd (or `wave1:s`, `wave2:s`: s seconds more of it, played by the bot; `walk:z`: across the floor as far as z; `look`: the picture from the curtain; `scene:s`: the scene with Vesper, s seconds into it; `wait:s`: s seconds more of whatever goes on) and where he stands: z, x, yaw. `eye:x,y,z,x,y,z,lens`: from there to there. `touch=1`: a phone.
## `film=n`: from the curtain on, n seconds of the bot, a picture each frame.
var o := {"out": "/tmp/club", "size": "844x390", "do": "cross:2,0,0", "touch": "1", "film": "", "seed": "5", "from": "", "every": "1"}
var main: Node
var c
var n := 0
var bot
var n_wave := ""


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
	main = load("res://scenes/street.tscn").instantiate()
	root.add_child(main)
	await process_frame
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	root.get_node("Settings").phone_mode = o.touch != "0"
	main._layout()
	c = main.story.club
	DirAccess.make_dir_recursive_absolute(o.out)
	for i in 20:
		await process_frame
	main.begin("street", main.story.CLUB)
	while c._dark >= 0 or c._seen < 4:
		await process_frame
	if o.film != "":
		await _film()
		quit()
		return
	for d in String(o.do).split(" ", false):
		var k := d.split(":")
		var p: PackedFloat64Array = (k[1] if k.size() > 1 else "").split_floats(",")
		if k[0] == "eye":
			c._eye.fov = p[6]
			c._eye.look_at_from_position(c.Club.out(Vector3(p[0], p[1], p[2])), c.Club.out(Vector3(p[3], p[4], p[5])))
			c._eye.current = true
			main.hud.visible = false
			await _take(k[0])
			main.hud.visible = true
			main.cam.current = true
			continue
		if k[0] == "look":
			c._look_in()
			for i in 40:
				await process_frame
			await _take("look")
			c._cross()
			continue
		if k[0] == "scene": # so many seconds into the scene with Vesper
			if c.part != c.SCENE:
				c._scene()
			while c._t < p[0] and c.part == c.SCENE:
				await process_frame
			await _take("scene")
			continue
		if k[0] == "wait":
			for i in int(p[0] * 60.0):
				await process_frame
			await _take("wait")
			continue
		if k[0].begins_with("wave"): # wave1:seconds, wave2:seconds of the bot
			if n_wave != k[0]:
				n_wave = k[0]
				c.rooms.mend()
				c._wave(int(k[0].right(1)) - 1, true)
				bot = load("res://tests/club_bot.gd").new(main)
				bot.heals = true
			for i in int(p[0] * 60.0):
				bot.play(1.0 / 60.0)
				await process_frame
			await _take(k[0])
			continue
		if k[0] == "walk": # from the curtain on, by the stick alone, to where z is
			if c.part != c.CROSS:
				c._cross()
			while main.hero.global_position.z < p[0] and c.part == c.CROSS:
				Input.action_press("forward")
				await process_frame
			await _take("walk")
			Input.action_release("forward")
			continue
		c.hud.black = 0.0
		c.part = c.get({"hall": "HALL", "cross": "CROSS", "floor": "BREATH", "way": "WAY"}[k[0]])
		main._layout()
		if k[0] != "hall":
			c._curtain = 1.0
			c.rooms.draw_curtain(1.0)
		if k[0] == "cross":
			c._cross()
		if k[0] == "way":
			c._way_on()
		main.hero.place(c.Club.out(Vector3(p[1], 0, p[0])), p[2])
		main.cam.snap_behind(p[2])
		for i in 30:
			await process_frame
		await _take(k[0])
	quit()


func _take(what: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%d-%s.jpg" % [o.out, n, what], 0.93)
	print("%d-%s calls %d tris %d" % [n, what, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	n += 1


func _film() -> void:
	bot = load("res://tests/club_bot.gd").new(main)
	bot.heals = true
	main.sound.on = true # (as after the first touch)
	var most := [0, 0]
	var over := 0
	for i in int(float(o.film) * 60.0):
		over += 1 if main.story.ended else 0
		if over > 200:
			break
		bot.play(1.0 / 60.0)
		await process_frame
		if i % int(o.every) == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [o.out, n], 0.9)
			n += 1
		most[0] = maxi(most[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		most[1] = maxi(most[1], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	print("calls at most %d tris %d; part %s" % [most[0], most[1], c.NAMES[c.part]])
