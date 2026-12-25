extends SceneTree
## Pictures of the cellar from the player's own camera, or from anywhere:
##   godot --path comic --rendering-driver opengl3 --fixed-fps 60 -s res://tests/cellar_look.gd -- out=/tmp/x size=844x390 do="walk:1 at:0,5,0 plays:2 eyes:0.4,4 rush:0.3 time:2 eye:0,8,4,1,0,4,60"
## `walk:s` s seconds after the lift has opened; `at:x,z,yaw` he stands there; `plays:s`, `hunts:s`, `time:s` that part s seconds
## after it began as after a fall; `eyes:s,place` her eyes have been open for s seconds, at that one of the six places (-1: any);
## `rush:s` s seconds before she is there; `out:s` the candles going out; `meet:s`, `end:s` so far into that scene; `cut:s` he strikes as she comes, and s seconds more; `gun:s`, `dash:s` likewise;
## `wait:s`; `eye:x,y,z,x,y,z,lens`: from there to there; `top:`: the plan from above. `touch=1`: a phone.
## `film=n`: n seconds of the bot at most; with --write-movie x.avi before the -- it comes with its sound.
var o := {"film": "", "out": "/tmp/cellar", "size": "844x390", "do": "walk:1", "touch": "1", "seed": "5"}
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
	c = main.story.vesper
	DirAccess.make_dir_recursive_absolute(o.out)
	for i in 20:
		await process_frame
	main.begin("street", main.story.CELLAR)
	if o.film != "":
		main.sound.on = true # (as after the first touch)
		var bot = load("res://tests/cellar_bot.gd").new(main)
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
	while c.part != c.WALK:
		await process_frame
	var h: Node3D = main.hero
	for d in String(o.do).split(" ", false):
		var k := d.split(":")
		var p: PackedFloat64Array = (k[1] if k.size() > 1 else "").split_floats(",")
		match k[0]:
			"eye", "top":
				var mine: Vector4 = c.rooms.away
				if k[0] == "eye":
					c._eye.fov = p[6]
					c._eye.look_at_from_position(c.Cellar.out(Vector3(p[0], p[1], p[2])), c.Cellar.out(Vector3(p[3], p[4], p[5])))
				else:
					c._eye.fov = 50.0
					c.rooms.vault.visible = false
					c._eye.look_at_from_position(c.Cellar.out(Vector3(0, 19.0, 6.4)), c.Cellar.out(Vector3(0, 0, 6.4)), Vector3(1, 0, 0))
				c._eye.current = true
				main.hud.visible = false
				await _take(k[0])
				main.hud.visible = true
				main.cam.current = true
				c.rooms.away = mine
				c.rooms.vault.visible = true
				continue
			"walk", "wait":
				await _wait(p[0])
			"at":
				h.place(c.Cellar.out(Vector3(p[0], 0, p[1])), p[2])
				main.cam.snap_behind(p[2])
				await _wait(0.3)
			"lit":
				c.rooms.light_all(p[0] > 0.0, true)
				await _wait(0.2)
			"pale":
				c.rooms.pale = p[0]
				c.rooms.open_gate(p[1])
				await _wait(0.2)
			"set":
				var kv: PackedStringArray = k[1].split(",")
				c.rooms.set(kv[0], float(kv[1]))
				await _wait(0.1)
			"plays", "hunts", "time":
				_there()
				c.had = c.HAS * {"plays": 1.0, "hunts": 0.65, "time": 0.25}[k[0]]
				c._begins_part({"plays": c.PLAYS, "hunts": c.HUNTS, "time": c.NO_TIME}[k[0]], true)
				await _wait(p[0])
			"eyes":
				if p.size() > 1 and p[1] >= 0.0:
					c._was_at = -1
					c._at = int(p[1])
					h.safe_t = 0.0
					var v: Node3D = c.her
					v.global_position = c.Cellar.out(c.Cellar.Plan.PLACES[c._at])
					c._for = 0.0
				while c.way != "eyes":
					h.health = 100.0
					await process_frame
				while c._w < p[0]:
					await process_frame
			"rush":
				while c.way != "rush" or c._swift - c._w > p[0]:
					h.health = 100.0
					await process_frame
			"cut", "gun", "dash":
				match k[0]:
					"cut":
						h.attack_down()
						h.attack_up()
					"gun":
						h.gun_down()
						await process_frame
						h.gun_up()
					"dash":
						Input.action_press("right")
						await process_frame
						h.run_down()
						h.run_up()
						await process_frame
						Input.action_release("right")
				await _wait(p[0])
			"out": # the candles have been going out for so long
				_there()
				c._puts_out()
				await _wait(p[0])
			"end", "meet": # so far into that scene
				if c.part != {"end": c.LAST, "meet": c.MEET}[k[0]]:
					if k[0] == "end":
						_there()
						c._beaten()
					else:
						c._meets()
				while c._t < p[0]:
					await process_frame
		await _take(k[0])
	quit()


func _there() -> void:
	if c.her.told.is_null():
		c._stands(c.HER_PLACE, PI)
	c.rooms.open_lift(1.0)


func _take(what: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	n += 1
	root.get_texture().get_image().save_png("%s/%02d-%s.png" % [o.out, n, what])
	print("%02d-%s  %s %s  %d draws, %d triangles" % [n, what, c.NAMES[c.part], c.way, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
