extends SceneTree
## Pictures of the story as it is played (story_player.gd plays), one every so many seconds, for judging scenes by eye.
##   xvfb-run ... godot --path game --rendering-driver opengl3 --fixed-fps 30 -s res://tests/reel.gd -- --out=DIR --mode=lantern --at=0 --from=0 --to=60 --every=1.5 [--skip=1 --straight=1 --w=640 --h=360 --hud=1 --beat=NAME]
## --rage=1: he presses RAGE when it is full and one is near.  --had=0.5: so much of it is in him when the beat begins.
## --skip: the first scene is left out. --beat: the clock starts when the mission's beat is NAME. Prints the draws and triangles.

const Player = preload("res://tests/story_player.gd")

var a := {"out": "", "mode": "lantern", "at": "0", "from": "0", "to": "30", "every": "1.5", "w": "640", "h": "360", "skip": "0", "straight": "0", "seed": "1", "beat": "", "phone": "1", "god": "0", "all": "0", "curious": "0", "rage": "0", "had": "0", "fps": "20"}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=")
		a[p[0]] = p[1]
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(int(a.w), int(a.h)))
	var st = root.get_node("Settings")
	st.phone_mode = a.phone == "1"
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 8:
		await process_frame
	st.apply_graphics()
	seed(int(a.seed))
	st.saves = {a.mode: {"at": int(a.at)}}
	m.modes[a.mode].straight = a.straight == "1"
	m._start(a.mode, int(a.at) == 0)
	if a.skip == "1":
		await process_frame
		m.mode.skip()
	var p := Player.new(m)
	p.curious = a.curious == "1"
	var dt := 1.0 / float(a.fps)
	var t := 0.0
	var next := float(a.from)
	var n := 0
	var worst := [0, 0]
	var begun: bool = a.beat == ""
	var guard := 0.0
	while t <= float(a.to) and guard < 400.0:
		p.act(dt)
		if a.rage == "1" and begun and m.hero.rage.ready() and m.hero.rage.foes(5.0).size() > (0 if m.mode.fighting() else 9):
			m.hero.rage_down()
		if a.god == "1":
			m.hero.health = 100.0
		RenderingServer.render_loop_enabled = a.all == "1" and begun and t >= float(a.from) or (begun and t + 0.11 >= next) # (only what is kept is drawn)
		await process_frame
		guard += dt
		if not begun:
			begun = m.mode.beat == a.beat
			if begun:
				m.hero.rage.anger = maxf(m.hero.rage.anger, float(a.had))
			continue
		t += dt
		var d := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var tr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if d > worst[0] and RenderingServer.render_loop_enabled:
			print("draws %d, triangles %d at %.1f s, beat %s" % [d, tr, t, m.mode.beat])
			worst[0] = d
		worst[1] = maxi(worst[1], tr)
		if t >= next:
			next += float(a.every)
			root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [a.out, n], 0.9)
			n += 1
	print("worst: %d draws, %d triangles" % worst)
	quit()
