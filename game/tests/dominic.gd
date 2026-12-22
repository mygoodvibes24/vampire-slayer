extends SceneTree
## Dominic's new body in the real street, before he is swapped in: the over-the-shoulder shot at the approved
## Normal camera, one beside a door, one close to his face, and his measurements.
##   xvfb-run -a -s "-screen 0 1700x1000x24" godot --path game --rendering-driver opengl3 -s res://tests/dominic.gd -- --out=DIR [--only=street,door,face,front]

const DIR := "res://assets/characters/dominic/"
const WS = preload("res://scripts/world_scale.gd")

var out := "/tmp"
var only: PackedStringArray = []
var size := Vector2i(1280, 720)
var body: Node3D
var turned: Node3D # the old body, which knows which way he faces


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
	_run.call_deferred()


## Body, head and hair in the game's own shader.
static func dress(model: Node3D, spill: Texture2D) -> Array:
	var made := []
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
		for i in mi.mesh.get_surface_count():
			var n := mi.mesh.surface_get_material(i).resource_name if mi.mesh.surface_get_material(i) else ""
			var m := ShaderMaterial.new()
			m.shader = load(DIR + "hair.gdshader") if n == "Hair" else load("res://shaders/character.gdshader")
			m.set_shader_parameter("spill_map", spill)
			var set := "res://assets/characters/sword_%s.jpg" if n.begins_with("Sword") else DIR + "dominic_" + n.to_lower() + "_%s." + ("png" if n == "Hair" else "jpg")
			for t in ["albedo", "normal", "orm"]:
				if ResourceLoader.exists(set % t):
					m.set_shader_parameter(t + "_tex", load(set % t))
			match n:
				"Body":
					m.set_shader_parameter("metal", -1.0)
					m.set_shader_parameter("gloss", 0.36)
					m.set_shader_parameter("rim", 0.40)
				"Head":
					m.set_shader_parameter("gloss", 0.40)
					m.set_shader_parameter("rim", 0.45)
				"Hair":
					m.set_shader_parameter("has_orm", 0.0)
					m.set_shader_parameter("gloss", 0.08)
					m.set_shader_parameter("rim", 0.35)
				_:
					m.set_shader_parameter("metal", 1.0)
					m.set_shader_parameter("gloss", 0.75)
					m.set_shader_parameter("tint", Color(1.25, 1.28, 1.35))
			mi.set_surface_override_material(i, m)
			made.append(m)
	return made


## Turns a bone, as he stands at rest, about an axis of the world; its children go with it.
static func turn(sk: Skeleton3D, bone: String, axis: Vector3, deg: float) -> void:
	var b := sk.find_bone(bone)
	var g := sk.get_bone_global_rest(b).basis.get_rotation_quaternion()
	var world := Quaternion(axis.normalized(), deg_to_rad(deg))
	sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * (g.inverse() * world * g))


## He stands easy: arms down, elbows a little bent, fingers half closed.
static func stand(sk: Skeleton3D) -> void:
	sk.reset_bone_poses()
	for s in [["Left", 1.0], ["Right", -1.0]]:
		var n: String = s[0]
		var k: float = s[1]
		turn(sk, n + "Shoulder", Vector3.BACK, -5 * k)
		turn(sk, n + "Arm", Vector3.BACK, -25 * k)
		turn(sk, n + "Arm", Vector3.RIGHT, 6)
		turn(sk, n + "ForeArm", Vector3.RIGHT, 24)
		turn(sk, n + "ForeArm", Vector3.BACK, -8 * k)
		turn(sk, n + "Hand", Vector3.BACK, -8 * k)
		turn(sk, n + "UpLeg", Vector3.BACK, -3.5 * k)
		turn(sk, n + "Foot", Vector3.BACK, 3.5 * k)
		for f in ["Index", "Middle", "Ring", "Pinky"]:
			for j in 3:
				curl(sk, n, f, j + 1, [14, 20, 14][j] + (4 if f == "Pinky" else 0))
		curl(sk, n, "Thumb", 3, 14)


## Closes a finger joint about the line across the knuckles; a thumb about its own hinge.
static func curl(sk: Skeleton3D, side: String, finger: String, joint: int, deg: float) -> void:
	var at := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(side + "Hand" + n)).origin
	var axis: Vector3 = (at.call("Index1") - at.call("Pinky1")) * (-1.0 if side == "Left" else 1.0)
	if finger == "Thumb":
		var last := sk.get_bone_global_rest(sk.find_bone(side + "HandThumb3")).basis.y
		axis = ((at.call("Thumb3") - at.call("Thumb2")) as Vector3).cross(last)
	turn(sk, side + "Hand" + finger + str(joint), axis, deg)


func _run() -> void:
	DisplayServer.window_set_size(size)
	await process_frame
	var st = root.get_node("Settings")
	st.phone_mode = false
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	st.apply_graphics()
	body = load(DIR + "dominic.glb").instantiate()
	m.hero.add_child(body)
	var spill: Texture2D = (m.hero.mats[0] as ShaderMaterial).get_shader_parameter("spill_map")
	dress(body, spill)
	m.hero.model.visible = false
	turned = m.hero.model
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	stand(sk)
	var tris := 0
	var surfaces := 0
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			surfaces += 1
			tris += mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
		print("box ", mi.name, " ", mi.mesh.get_aabb())
	print("triangles ", tris, " draw calls ", surfaces, " bones ", sk.get_bone_count())
	var f1: Node3D = m.folk[0].node
	var shots := {
		"street": [Vector3(-1.1, 0, 42), 0.0, 0.0, 1],
		"door": [Vector3(11.9, 0, f1.global_position.z + 2.2), -PI / 2 + 0.55, 0.0, 1],
		"back": [Vector3(0.5, 0, 34), PI, 0.0, 1],
		"walk": [Vector3(-11.2, 0, 40), 0.0, 0.0, 1],
	}
	for n in shots:
		if only.size() > 0 and not n in only:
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
		await _snap(n)
		if n == "street":
			await _measure(m)
	var free := Camera3D.new()
	root.add_child(free)
	# name: [where he stands, camera from him, at him, lens]
	var near := {
		"face": [Vector3(-9.5, 0, 38), Vector3(0.30, 1.72, 0.95), Vector3(0.0, 1.68, 0.06), 24.0],
		"front": [Vector3(-9.5, 0, 38), Vector3(0.9, 1.25, 3.6), Vector3(0, 0.95, 0), 34.0],
		"behind": [Vector3(-1.1, 0, 42), Vector3(-0.7, 1.55, -1.7), Vector3(0, 1.35, 0), 40.0],
	}
	for n in near:
		if only.size() > 0 and not n in only:
			continue
		var s: Array = near[n]
		m.hero.place(s[0], 0.0)
		m.hero.set_process(false)
		m.set_process(false)
		for c in root.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		var b := Basis(Vector3.UP, m.hero.model.global_rotation.y)
		free.fov = s[3]
		free.look_at_from_position(m.hero.global_position + b * (s[1] as Vector3), m.hero.global_position + b * (s[2] as Vector3))
		free.make_current()
		await _snap(n)
	quit()


func _snap(n: String) -> void:
	for i in 14:
		body.rotation.y = turned.rotation.y if turned else 0.0
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print(n, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))


## His share of the frame's width: painted one flat colour for a moment, then counted.
func _measure(_m: Node) -> void:
	var flat := StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.disable_fog = true
	flat.albedo_color = Color(1, 0, 1)
	var all := body.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in all:
		mi.material_override = flat
	await process_frame
	await RenderingServer.frame_post_draw
	var a := root.get_texture().get_image()
	for mi: MeshInstance3D in all:
		mi.material_override = null
	var r := Rect2i()
	for x in a.get_width():
		for y in range(0, a.get_height(), 2):
			var c := a.get_pixel(x, y)
			if c.r > 0.5 and c.b > 0.5 and c.g < 0.25:
				r = Rect2i(x, y, 1, 1) if r.size.x == 0 else r.expand(Vector2i(x, y))
	print("share of the width %.3f, above his hair %.3f, centre %.3f" % [float(r.size.x) / a.get_width(), float(r.position.y) / a.get_height(), (r.position.x + r.size.x * 0.5) / a.get_width()])
