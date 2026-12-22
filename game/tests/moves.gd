extends SceneTree
## Strips of what the vampires do, in the game's street: godot ... -s res://tests/moves.gd -- --out=DIR
var out := "/tmp"
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.get_node("Settings").phone_mode = false
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 6:
		await process_frame
	m.traffic.held = true # (nobody drives, six stand in the road; for the rest see traffic_checks.gd)
	m._play()
	for v in m.vampires:
		v.global_position = Vector3(0, 0, -300)
		v.set_physics_process(false)
		v.set_process(false)
		v.visible = false
	m.hero.visible = false
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	m.set_process(false)
	var free := Camera3D.new()
	root.add_child(free)
	free.make_current()
	var at := Vector3(-1.1, 0, 42.0)
	var OWN = load("res://scripts/vampire.gd").OWN
	for who in ["driver", "waitress", "doorman", "busman"]:
		var v = m.vampire("M" + who, who, at, 0.7, 0, 100.0)
		v.set_physics_process(false)
		v.set_process(false)
		v.hero = free
		var clips := [["idle", 1.0, 0.0], [OWN[v.kin].wake[0], 1.0, 0.0], [OWN[v.kin].prowl, 1.0, 1.1], [OWN[v.kin].run, 1.0, 3.4]]
		if who == "doorman":
			clips.pop_back()
			clips += [["ref_door_swing", 0.75, 0.0], ["ref_door_shove", 1.0, 0.0], ["ref_die_headless", 1.0, 0.0]]
		elif who == "busman":
			clips = [["ref_call", 1.0, 0.0], ["ref_pipe", 0.8, 0.0], ["ref_pick_up", 1.0, 0.0]]
		else:
			clips += [["ref_claw", 0.72, 0.0], ["ref_pounce", 0.75, 0.0], ["ref_knocked", 0.5, 0.0], ["ref_grab_down", 0.6, 0.0], ["ref_die_headless", 1.0, 0.0]]
		var rows := Image.create(1600, 300 * clips.size(), false, Image.FORMAT_RGB8)
		var d: float = 4.3 * v.height / 1.8
		for r in clips.size():
			var cl: Dictionary = v.anim.clips[clips[r][0]]
			if clips[r][0] == "ref_die_headless":
				v._cut_head(Vector3(0.3, 0, 0.9))
			for k in 8:
				var t: float = cl.len * clips[r][1] * (k + 0.2) / 8.0
				v.global_position = at
				for i in 5: # (the coat needs a moment)
					var t2: float = maxf(t - (4 - i) * 0.03, 0.0)
					v.anim.mix(v.anim.clips.idle, 0.0)
					v.anim.mix(cl, t2, 1.0, PackedFloat32Array(), true)
					v._gape = 1.0 if r > 1 and k > 1 and clips[r][2] == 0.0 or (r == 1 and k > 3) else 0.0
					for f in v._snarl:
						v.anim.skel.set_bone_pose_position(f[0], f[1] + f[2] * v._gape)
					v.anim.q[v.jaw] = v.anim.rest_q[v.jaw] * Quaternion(v.anim.skel.get_bone_global_rest(v.jaw).basis.inverse() * Vector3.RIGHT, v._gape * 0.23)
					for h in v._hands:
						h.pose(-0.2 if r == 0 or clips[r][2] == 1.1 else 0.34, 0.0, -0.7)
					v.anim.show_pose()
					v.tails.update(0.033, Vector3(0, 0, clips[r][2]))
				var mid: Vector3 = v.global_position + Vector3(0, v.height * 0.5, 0)
				free.fov = 32.0
				free.look_at_from_position(mid + Vector3(0, 0.25, d), mid)
				await process_frame
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				var h2 := im.get_height()
				var w2 := int(h2 * 200.0 / 300.0)
				var p := im.get_region(Rect2i((im.get_width() - w2) / 2, 0, w2, h2))
				p.resize(200, 300, Image.INTERPOLATE_LANCZOS)
				rows.blit_rect(p, Rect2i(0, 0, 200, 300), Vector2i(200 * k, 300 * r))
		rows.save_jpg(out.path_join("s_" + who + ".jpg"), 0.9)
		v.visible = false
		v.global_position = Vector3(0, 0, -300)
	quit()
