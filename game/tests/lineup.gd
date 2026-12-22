extends SceneTree
## The new bodies in the real street beside the hero.
var out := "/tmp"
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	_run.call_deferred()

func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1700, 956))
	await process_frame
	root.get_node("Settings").phone_mode = false
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 6:
		await process_frame
	m.traffic.held = true # (nobody drives, six stand in the road; for the rest see traffic_checks.gd)
	root.get_node("Settings").apply_graphics()
	m._play()
	for v in m.vampires:
		v.visible = false
		v.global_position = Vector3(0, 0, -300)
		v.set_process(false)
		v.set_physics_process(false)
	var at := Vector3(-1.1, 0, 42.0)
	m.hero.place(at, 0.0)
	var cast := [["driver", 0, -1.0, 0.0, 0.25], ["waitress", 0, 0.95, 0.0, 0.15], ["doorman", 0, 1.95, -0.6, -0.1], ["busman", 0, -1.95, -0.3, 0.2], ["waitress", 1, -2.85, -0.7, 0.3], ["driver", 1, 2.95, -0.2, -0.25], ["driver", 2, 3.8, -0.9, -0.3], ["waitress", 2, -3.65, -1.1, 0.3]]
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var free := Camera3D.new()
	root.add_child(free)
	var mine := []
	for c in cast:
		var v = m.vampire("L%s%d" % [c[0], c[1]], c[0], at + Vector3(c[2], 0, c[3]), c[4], c[1], 100.0)
		v.set_physics_process(false)
		v.hero = free
		mine.append(v)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	m.set_process(false)
	var shots := {
		"row": [Vector3(0.0, 1.5, 5.4), Vector3(0.0, 1.20, 0), 46.0],
		"three": [Vector3(1.35, 1.65, 3.3), Vector3(1.75, 1.45, 0), 40.0],
		"left": [Vector3(-1.4, 1.5, 3.1), Vector3(-1.75, 1.25, 0), 40.0],
		"far": [Vector3(0.6, 1.7, 15.0), Vector3(0.2, 1.3, 0), 34.0],
	}
	for n in shots:
		var s: Array = shots[n]
		free.fov = s[2]
		free.look_at_from_position(at + s[0], at + s[1])
		free.make_current()
		for i in 12:
			await process_frame
			for v in mine:
				v._gape = 0.0
				v._pose(0.02)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("g_" + n + ".png"))
	for v in mine:
		v._idle_t = 0.0
	for i in 8:
		await process_frame
		for v in mine:
			v._gape = 1.0
			v._pose(0.001)
	free.fov = 40.0
	free.look_at_from_position(at + Vector3(0, 1.6, 3.2), at + Vector3(0, 1.45, 0))
	m.hero.visible = false
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("g_hiss.png"))
	quit()
