extends SceneTree
## Pictures and films of the doorman before The Lantern's door, with Dominic for scale, by the game's own shaders and light:
##   godot --path comic --rendering-driver opengl3 --fixed-fps 60 -s res://tests/doorman_look.gd -- out=/tmp/x size=1280x720 do="0:guard 1:walk 4:reach" at=0.5,2 [film=1 to=8]
## do: guard, reach, walk:x,z ; stroll, stop (Dominic) ; at=x,z,yaw,... where he stands; hero=x,z,yaw (or none); seen=x,y,z where from, on=x,y,z what at, fov=43;
## film=1 to=<s> [every=2 first=<number>] keeps every frame; seen=game is the player's own camera behind Dominic; clip=<a move of Dominic's>,<second> holds him in it; draw=1: his sword is out; flat=1: coat green, lining blue, trousers red; with=1: the eye goes
## along with him; bone=<one of his joints>: it looks at that, `seen` metres from it. Says at the end what is drawn.
const Doorman = preload("res://scripts/doorman.gd")
var o := {"out": "/tmp/doorman", "size": "1280x720", "do": "0:guard", "at": "1.0", "film": "", "to": "5", "every": "1", "man": "11.0,32,-1.5708", "hero": "8.2,33.4,1.9", "seen": "7.4,1.05,33.9", "on": "10.9,1.35,32.1", "fov": "43", "clip": "", "with": "", "bone": "", "first": "0", "draw": "", "wait": "20", "flat": ""}
var main: Node
var he: Node3D


func v3(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.split("=", true, 1)
		o[k[0]] = k[1]
	_run.call_deferred()


func _run() -> void:
	seed(5)
	var s: PackedStringArray = o.size.split("x")
	root.size = Vector2i(int(s[0]), int(s[1]))
	DisplayServer.window_set_size(root.size)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	main.hud.visible = false
	main.traffic.clear()
	main.traffic.process_mode = Node.PROCESS_MODE_DISABLED
	for d in main.dummies:
		d.queue_free()
	main.dummies.clear()
	var h: Node3D = main.hero
	if o.hero == "none":
		h.place(Vector3(0, 0, -60), 0.0)
	else:
		var p: PackedFloat64Array = o.hero.split_floats(",")
		h.place(Vector3(p[0], main.street.ground_y(p[0], p[1]), p[1]), p[2])
		main.cam.snap_behind(p[2])
	he = Doorman.new()
	main.add_child(he)
	var m: PackedFloat64Array = o.man.split_floats(",")
	he.setup(Vector3(m[0], 0, m[1]), m[2])
	he.hero = h if o.hero != "none" else null
	if o.flat != "": # what is coat (green), lining (blue) and trousers (red), to see one come through the other
		var f := ShaderMaterial.new()
		f.shader = Shader.new()
		f.shader.code = "shader_type spatial; render_mode unshaded; uniform sampler2D wear; void fragment() { vec3 w = texture(wear, UV).rgb; ALBEDO = vec3(w.b, w.r, w.g) * 0.7 + 0.1; }"
		f.set_shader_parameter("wear", load("res://assets/doorman/doorman_wear.png"))
		he.mesh.material_override = f
	if o.clip != "":
		var c: PackedStringArray = o.clip.split(",")
		h.posed = func(d): _hold(h, c[0], float(c[1]), d)
	var eye: Camera3D
	if o.seen != "game":
		eye = Camera3D.new()
		eye.fov = float(o.fov)
		root.add_child(eye)
	if o.draw != "":
		h.anim.sheath.draw()
	for i in int(o.wait):
		h.calm = 0.0 if o.draw != "" else h.calm
		await process_frame
	RenderingServer.frame_pre_draw.connect(_dark)
	var todo := Array(o.do.split(" ", false)).map(func(d): return d.split(":"))
	var shots := Array(o.at.split(",", false)).map(func(x): return float(x))
	var last: float = float(o.to) if o.film != "" else shots.max()
	DirAccess.make_dir_recursive_absolute(o.out)
	var t := 0.0
	var n := int(o.first)
	var i := 0
	var most := [0, 0]
	while t <= last + 0.001:
		while not todo.is_empty() and t >= float(todo[0][0]) - 0.001:
			var w: PackedStringArray = todo.pop_front()
			match w[1]:
				"guard": he.guard()
				"reach": he.reach()
				"stroll": Input.action_press("forward", 0.5)
				"stop": Input.action_release("forward")
				"walk":
					var p := w[2].split_floats(",")
					he.walk_to(Vector3(p[0], 0, p[1]))
		h.calm = 0.0 if o.draw != "" else h.calm
		await process_frame
		if eye != null:
			var from := v3(o.seen)
			var on := v3(o.on)
			if o.with != "": # it goes along with him
				var by: Vector3 = (he.global_position - Vector3(m[0], he.global_position.y, m[1]))
				from += by
				on += by
			if o.bone != "":
				on = he.model.global_transform * he.anim.bone_at(o.bone).origin
				from = on + from
			eye.global_position = from
			eye.look_at(on)
			eye.current = true
		most[0] = maxi(most[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		most[1] = maxi(most[1], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		i += 1
		if (o.film != "" and i % int(o.every) == 0) or (o.film == "" and not shots.is_empty() and t >= shots[0] - 0.0001):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [o.out, n], 0.93)
			n += 1
			if o.film == "":
				shots.pop_front()
		t += 1.0 / 60.0
	he.visible = false
	for k in 3:
		await process_frame
	print("in the picture at most: calls ", most[0], " triangles ", most[1], "; without him ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()


## The dark under his boots, as main.gd has it under everybody who is in `folk`.
func _dark() -> void:
	if he == null or not he.visible:
		return
	var h: Vector3 = main.hero.global_position
	var l := [Vector4(h.x, h.y, h.z, 1.0)]
	for s in ["Left", "Right"]:
		var b: Vector3 = he._boot[s].at
		l.append(Vector4(b.x, he.global_position.y, b.z, 0.8))
	main.street.ground.set_shader_parameter("folk", l + [Vector4.ZERO, Vector4.ZERO])


## Dominic held in one moment of a move of his.
func _hold(h: Node3D, clip: String, at: float, delta: float) -> void:
	var a = h.anim
	a.mix(a.clips[clip], at, 1.0, PackedFloat32Array(), true)
	a.fade_in(delta)
	a.sheath.update(delta)
	a.show_pose()
	a.sheath.place(delta)
