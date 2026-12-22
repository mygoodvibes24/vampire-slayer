extends SceneTree
## The hero in the real street, for judging how he looks: the game's own camera in several lights, and close.
##   xvfb-run -a -s "-screen 0 1700x1000x24" godot --path game --rendering-driver opengl3 -s res://tests/portrait.gd -- --out=DIR [--only=street,face,...] [--phone]

var out := "/tmp"
var only: PackedStringArray = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	var st = root.get_node("Settings")
	st.phone_mode = "--phone" in OS.get_cmdline_user_args()
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 4:
		await process_frame
	m.traffic.held = true # (nobody drives, six stand in the road; for the rest see traffic_checks.gd)
	st.apply_graphics()
	# where he stands, which way he faces, camera view
	var shots := {"street": [Vector3(-1.1, 0, 42), PI, 1], "lamp": [Vector3(-7.0, 0, 27), PI, 1], "dark": [Vector3(1.0, 0, 14), PI, 1], "walk": [Vector3(-11.2, 0, 40), PI, 1], "near": [Vector3(-1.1, 0, 42), PI, 0]}
	for n in shots:
		if only.size() > 0 and not n in only:
			continue
		var s: Array = shots[n]
		m._play()
		m._toast_t = 0.0
		m.hero.place(s[0], s[1])
		m.cam.view = s[2]
		m.cam.snap_behind(m.hero.heading)
		await _snap(n)
	var free := Camera3D.new()
	root.add_child(free)
	# where he stands, camera and aim from him, lens
	var near := {
		"face": [Vector3(-9.5, 0, 38), Vector3(0.30, 1.72, 0.95), Vector3(0.0, 1.70, 0.06), 24.0],
		"front": [Vector3(-9.5, 0, 38), Vector3(0.9, 1.25, 3.6), Vector3(0, 0.95, 0), 34.0],
		"behind": [Vector3(-1.1, 0, 42), Vector3(-0.7, 1.55, -1.7), Vector3(0, 1.35, 0), 40.0],
	}
	for n in near:
		if only.size() > 0 and not n in only:
			continue
		var s: Array = near[n]
		m.hero.place(s[0], 0.0 if n != "behind" else PI)
		m.set_process(false)
		for c in root.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		var b := Basis(Vector3.UP, m.hero.heading)
		free.fov = s[3]
		free.look_at_from_position(m.hero.global_position + b * (s[1] as Vector3), m.hero.global_position + b * (s[2] as Vector3))
		free.make_current()
		await _snap(n)
	quit()


func _snap(n: String) -> void:
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print(n, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
