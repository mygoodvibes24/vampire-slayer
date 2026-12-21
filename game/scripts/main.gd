extends Node3D
## Vampire Slayer, task 1: one street at real scale, the hero walking in it, three vampires standing
## still beside real doors and cars. Builds everything, then runs menu / play / pause.

const WS = preload("res://scripts/world_scale.gd")
const Street = preload("res://scripts/street.gd")
const Hero = preload("res://scripts/hero.gd")
const FollowCamera = preload("res://scripts/follow_camera.gd")
const Reflection = preload("res://scripts/reflection.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const Menu = preload("res://scripts/menu.gd")

enum { TITLE, PLAY, PAUSE }

const START := Vector3(-1.1, 0, 42.0)
const MOUSE_LOOK := 0.0023
const TOUCH_LOOK := 0.0042
const PAD_LOOK := 2.4

var state := TITLE
var street: Street
var hero: Hero
var cam: FollowCamera
var mirror: Reflection
var touch: TouchControls
var menu: Menu
var hud: CanvasLayer
var toast: Label
var fps: Label
var env: Environment
var folk: Array = [] # {node, height, kind}
var _toast_t := 0.0
var _locked := false
var _quiet := 0.0 # seconds left of ignoring the mouse: taking hold of it makes it jump
var _title_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_actions()
	_environment()
	street = Street.new()
	add_child(street)
	street.build()
	hero = Hero.new()
	hero.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hero)
	hero.setup(street.spill_tex)
	hero.place(START, PI)
	_people()
	cam = FollowCamera.new()
	cam.hero = hero
	add_child(cam)
	cam.current = true
	mirror = Reflection.new()
	mirror.source = cam
	add_child(mirror)
	street.mats.ground.set_shader_parameter("reflection", mirror.get_texture())
	_ui()
	Settings.changed.connect(_apply)
	get_viewport().size_changed.connect(_layout)
	_apply()
	_title()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.vsReady && window.vsReady()", true)


func _actions() -> void:
	var keys := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "sprint": [KEY_SHIFT], "cam": [KEY_C], "pause": [KEY_ESCAPE, KEY_P]}
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0],
		"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0], "look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0]}
	var pads := {"sprint": [JOY_BUTTON_A, JOY_BUTTON_LEFT_STICK], "cam": [JOY_BUTTON_Y], "pause": [JOY_BUTTON_START]}
	for n in ["left", "right", "forward", "back", "sprint", "cam", "pause", "look_left", "look_right", "look_up", "look_down"]:
		InputMap.add_action(n, 0.18)
		for k in keys.get(n, []):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(n, e)
		for b in pads.get(n, []):
			var e := InputEventJoypadButton.new()
			e.button_index = b
			InputMap.action_add_event(n, e)
		if axes.has(n):
			var e := InputEventJoypadMotion.new()
			e.axis = axes[n][0]
			e.axis_value = axes[n][1]
			InputMap.action_add_event(n, e)


func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.022)
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)


# ---------------------------------------------------------------- the three who stand and wait
func _people() -> void:
	var ds: Array = street.fac.doors
	var near := func(p: Vector3, kind: String) -> Dictionary:
		var best := {}
		for d in ds:
			if d.kind == kind and (best.is_empty() or (d.pos as Vector3).distance_to(p) < (best.pos as Vector3).distance_to(p)):
				best = d
		return best
	var a: Dictionary = near.call(Vector3(13, 0, 31), "house")
	_vampire("Fledgling1", WS.FLEDGLING_H[0], a.pos + a.normal * 0.95 + a.right * 0.95, atan2(a.normal.x, a.normal.z) + 0.5, 1.0, Color(0.92, 0.9, 0.95))
	var b: Dictionary = near.call(Vector3(-13, 0, 28), "house")
	_vampire("Fledgling2", WS.FLEDGLING_H[1], Vector3(-9.85, 0, b.pos.z + 0.6), 0.55, 1.0, Color(0.72, 0.66, 0.6))
	var c: Dictionary = street.club_door
	_vampire("Doorman", WS.DOORMAN_H, c.pos + c.normal * 0.75 - c.right * 1.55, atan2(c.normal.x, c.normal.z) + 0.25, 1.2, Color(0.5, 0.46, 0.46))
	var v := []
	for f in folk:
		var p: Vector3 = f.node.global_position
		v.append(Vector4(p.x, p.y, p.z, f.height))
	street.mats.ground.set_shader_parameter("folk", v)


## A still vampire, `h` metres tall; `bulk` thickens trunk and limbs (the Doorman).
func _vampire(n: String, h: float, at: Vector3, yaw: float, bulk: float, tint: Color) -> void:
	var m: Node3D = load("res://assets/characters/vampire.scn").instantiate()
	m.name = n
	m.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(m)
	var mi: MeshInstance3D = m.get_node("Skeleton3D/Mesh")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/character.gdshader")
	for t in ["albedo", "normal", "orm"]:
		mat.set_shader_parameter(t + "_tex", load("res://assets/characters/vampire_%s.jpg" % t))
	mat.set_shader_parameter("spill_map", street.spill_tex)
	mat.set_shader_parameter("tint", tint)
	mi.material_override = mat
	mi.extra_cull_margin = 1.0
	mi.layers = 2 # they stand on the sidewalk: left out of the road's mirror
	var tall := mi.mesh.get_aabb().size.y
	var s := h / tall
	m.scale = Vector3(s * bulk, s, s * bulk)
	m.position = Vector3(at.x, Street.ground_y(at.x, at.z) + 0.026 * h, at.z) # his idle stands a little deep
	m.rotation.y = yaw
	var ap: AnimationPlayer = m.get_node("AnimationPlayer")
	ap.play("idle", -1, 0.8)
	ap.seek(randf() * 3.0, true)
	folk.append({"node": m, "height": h, "kind": n})
	street._wall_box(m.position + Vector3.UP * h * 0.5, Vector3(0.6 * bulk, h, 0.5 * bulk)) # solid to the camera too


# ---------------------------------------------------------------- screens
func _ui() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	touch = TouchControls.new()
	hud.add_child(touch)
	touch.cam_pressed.connect(_next_cam)
	touch.pause_pressed.connect(_pause)
	toast = Label.new()
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = 40
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 30)
	toast.add_theme_color_override("font_color", Menu.BONE)
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	toast.add_theme_constant_override("outline_size", 8)
	toast.modulate.a = 0.0
	hud.add_child(toast)
	fps = Label.new()
	fps.position = Vector2(20, 14)
	fps.add_theme_font_size_override("font_size", 20)
	hud.add_child(fps)
	menu = Menu.new()
	hud.add_child(menu)
	menu.play.connect(_play)
	menu.resume.connect(_resume)
	menu.to_title.connect(_title)


func _apply() -> void:
	mirror.lines = 200 if Settings.phone_mode else 400
	fps.visible = Settings.show_fps
	_layout()


func _layout() -> void:
	touch.margins = Settings.safe_margins()
	fps.position = Vector2(20 + touch.margins.x, 14 + touch.margins.y)
	touch.visible = state == PLAY and Settings.phone_mode
	touch.queue_redraw()


func _title() -> void:
	state = TITLE
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hero.place(START, PI)
	hero.stick = Vector2.ZERO
	hero.model.visible = true
	hero.visible = true
	_title_t = 0.0
	menu.open("main", false)
	touch.reset()
	_layout()


func _play() -> void:
	state = PLAY
	menu.visible = false
	hero.place(START, PI)
	cam.snap_behind(hero.heading)
	touch.reset()
	_layout()
	_grab_mouse()
	_say("Merrow Street, Harrow Point" if Settings.phone_mode else "Merrow Street, Harrow Point\nW A S D to walk,  Shift to sprint,  C for camera distance", 4.0)


func _pause() -> void:
	if state != PLAY:
		return
	state = PAUSE
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_locked = false
	touch.reset()
	hero.stick = Vector2.ZERO
	menu.open("main", true)
	_layout()


func _resume() -> void:
	state = PLAY
	get_tree().paused = false
	menu.visible = false
	touch.reset()
	_layout()
	_grab_mouse()


func _grab_mouse() -> void:
	_locked = false
	_quiet = 0.35
	if not Settings.phone_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _next_cam() -> void:
	if state == PLAY:
		var n := cam.next_view()
		_say("Camera: %s" % n, 1.6)


func _say(s: String, secs: float) -> void:
	toast.text = s
	_toast_t = secs


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and touch != null:
		touch.reset()


func _unhandled_input(e: InputEvent) -> void:
	if state != PLAY:
		return
	if e.is_action_pressed("pause"):
		_pause()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("cam"):
		_next_cam()
	elif not Settings.phone_mode:
		if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_grab_mouse()
		elif e is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask != 0):
			if _quiet <= 0.0:
				_look((e.relative as Vector2).limit_length(160.0) * MOUSE_LOOK) # (a page that refuses the pointer lock still turns by dragging)


func _look(d: Vector2) -> void:
	d *= Settings.look_speed
	if Settings.invert_y:
		d.y = -d.y
	cam.look(d)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_toast_t -= delta
	_quiet -= delta
	toast.modulate.a = move_toward(toast.modulate.a, 1.0 if _toast_t > 0.0 and state == PLAY else 0.0, delta * 3.0)
	if Settings.show_fps:
		fps.text = "%d fps" % Engine.get_frames_per_second()
	match state:
		PLAY:
			var s := Input.get_vector("left", "right", "back", "forward")
			if Settings.phone_mode:
				var ts := touch.stick
				if ts.length() > s.length():
					s = ts
				var l := touch.take_look() * TOUCH_LOOK
				if l != Vector2.ZERO:
					_look(l)
			var r := Input.get_vector("look_left", "look_right", "look_up", "look_down")
			if r != Vector2.ZERO:
				_look(r * r.length() * PAD_LOOK * delta)
			hero.stick = s
			hero.sprint = (Input.is_action_pressed("sprint") or touch.run_on) and s.length() > 0.1
			hero.cam_yaw = cam.yaw
			cam.update_view(delta)
			# the browser's own Esc frees the mouse without a key event: treat it as pause
			if not Settings.phone_mode:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					if not _locked:
						_quiet = maxf(_quiet, 0.2)
					_locked = true
				elif _locked:
					_pause()
		TITLE:
			_title_t += delta
			var sway := sin(_title_t * 0.11)
			cam.fov = WS.LENS
			cam.global_position = Vector3(-3.6 + sway * 0.5, 0.75 + 0.1 * sin(_title_t * 0.17), 47.6)
			cam.rotation = Vector3(0.13, 0.0 + sway * 0.02, 0)
			hero.visible = true
	mirror.sync()
	var p := hero.global_position
	# the side street's walls only join the road's mirror when he is near the corner that hides them
	for n in ["CrossLSolid", "CrossRSolid"]:
		street.get_node(n).layers = 1 if absf(p.z + 14.0) < 32.0 else 2
	street.mats.ground.set_shader_parameter("hero", Vector4(p.x, p.y, p.z, WS.HERO_H))
