extends SceneTree
## Screenshots of the standard views, for judging scale by eye.
##   xvfb-run -a -s "-screen 0 1700x1000x24" godot --path game --rendering-driver opengl3 -s res://tests/shots.gd -- --out=DIR [--only=a,b] [--phone] [--w=1280 --h=720]

var out := "/tmp"
var only: PackedStringArray = []
var size := Vector2i(1280, 720)
var phone := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--w="):
			size.x = int(a.substr(4))
		elif a.begins_with("--h="):
			size.y = int(a.substr(4))
		elif a == "--phone":
			phone = true
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(size)
	await process_frame
	var st = root.get_node("Settings")
	st.phone_mode = phone
	var t0 := Time.get_ticks_msec()
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	print("built in ", Time.get_ticks_msec() - t0, " ms")
	st.apply_graphics()
	var c: Dictionary = m.street.club_door
	var f1: Node3D = m.folk[0].node
	var dm: Node3D = m.folk[2].node
	# name: [hero position, camera yaw, pitch, view, hero heading or null]
	var shots := {
		"menu": null,
		"street": [Vector3(-1.1, 0, 42), 0.0, 0.0, 1],
		"far": [Vector3(-1.1, 0, 42), 0.0, 0.0, 2],
		"close": [Vector3(-1.1, 0, 42), 0.0, 0.0, 0],
		"up": [Vector3(1.0, 0, 30), 0.0, 0.42, 1],
		"back": [Vector3(0.5, 0, 34), PI, 0.0, 1],
		"door": [Vector3(11.9, 0, f1.global_position.z + 2.2), -PI / 2 + 0.55, 0.0, 1],
		"car": [Vector3(6.2, 0, 26.5), 0.12, 0.0, 1],
		"bus": [Vector3(-5.3, 0, 20.5), 0.32, 0.0, 1],
		"doorman": [dm.global_position + Vector3(-1.9, 0, 0.35), -PI / 2 + 0.25, 0.0, 1],
		"fledgling": [Vector3(-8.6, 0, m.folk[1].node.global_position.z + 2.3), 0.5, 0.0, 1],
		"cross": [Vector3(0.5, 0, -4.0), 0.0, 0.1, 1],
		"side": [Vector3(0.5, 0, -14.0), -PI / 2, 0.1, 1],
		"walk": [Vector3(-11.2, 0, 40), 0.0, 0.0, 1],
		"farend": [Vector3(0.0, 0, -88.0), 0.0, 0.1, 1],
	}
	for n in shots:
		if only.size() > 0 and not n in only:
			continue
		if n == "menu":
			m._title()
			await _snap(n, m)
			continue
		var s: Array = shots[n]
		m._play()
		m._toast_t = 0.0
		m.hero.set_process(true)
		m.hero.place(s[0], s[1] + PI)
		m.cam.view = s[3]
		m.cam.snap_behind(m.hero.heading)
		m.cam.pitch = s[2]
		m.cam.since_look = -99.0
		await _snap(n, m)
	quit()


func _snap(n: String, _m: Node) -> void:
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.save_png(out.path_join(n + ".png"))
	print(n, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
