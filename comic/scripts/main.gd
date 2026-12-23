extends Node3D
## The comic game so far: Dominic alone on a stand-in street under the red moon, with three practice dummies. It starts
## by itself. Buttons, keys, pad and cameras are those of the present game (game/scripts/main.gd).

const Hero = preload("res://scripts/hero.gd")
const Street = preload("res://scripts/street.gd")
const Dummy = preload("res://scripts/dummy.gd")
const FollowCamera = preload("res://scripts/follow_camera.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const GunHud = preload("res://scripts/gun_hud.gd")
const Effects = preload("res://scripts/effects.gd")
const Sound = preload("res://scripts/sound.gd")
const Rage = preload("res://scripts/rage.gd")
const MOUSE_LOOK := 0.0023
const TOUCH_LOOK := 0.0042
const PAD_LOOK := 2.4
const START := Vector3(0, 0, -6)
const DUMMIES := [Vector3(0.5, 0, 0.8), Vector3(-1.9, 0, 2.6), Vector3(2.6, 0, 3.2)]
const CLOSE_BY := 2.3 # metres: this near one of them the fight camera comes in

var hero: Hero
var street: Street
var dummies: Array = []
var cam: FollowCamera
var touch: TouchControls
var gun_hud: GunHud
var hud: CanvasLayer
var effects: Effects
var sound: Sound
var toast: Label
var fps: Label
var _toast_t := 0.0
var _quiet := 0.0
var _locked := false
var _fury := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_actions()
	street = Street.new()
	add_child(street)
	street.build()
	hero = Hero.new()
	hero.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hero)
	hero.setup(null)
	hero.leap.street = street
	for p in DUMMIES:
		var d := Dummy.new()
		d.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(d)
		d.global_position = p
		d.rotation.y = randf_range(-0.5, 0.5)
		dummies.append(d)
	hero.folk = dummies
	hero.place(START, 0.0)
	effects = Effects.new()
	effects.hero = hero
	add_child(effects)
	sound = Sound.new()
	add_child(sound)
	_heard()
	cam = FollowCamera.new()
	cam.hero = hero
	add_child(cam)
	cam.current = true
	hud = CanvasLayer.new()
	add_child(hud)
	gun_hud = GunHud.new()
	gun_hud.hero = hero
	hud.add_child(gun_hud)
	touch = TouchControls.new()
	hud.add_child(touch)
	touch.cam_pressed.connect(_next_cam)
	touch.pause_pressed.connect(_pause)
	for n in ["attack_down", "attack_up", "kick_down", "gun_down", "gun_up", "jump_down", "run_down", "run_up", "rage_down"]:
		touch.connect(n, Callable(hero, n))
	touch.tapped.connect(func(): sound.start())
	toast = Label.new()
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = 34
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 24)
	toast.add_theme_color_override("font_color", Color(0.93, 0.91, 0.86))
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	toast.add_theme_constant_override("outline_size", 10)
	hud.add_child(toast)
	fps = Label.new()
	fps.position = Vector2(20, 130)
	hud.add_child(fps)
	Settings.changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()
	cam.snap_behind(hero.heading)
	_say("ATTACK, KICK and GUN run on into each other" if Settings.phone_mode else "Click: sword (hold: heavy)    F or right click: kick    G: gun    Space: jump    Shift: run, tap to dash    C: camera", 7.0)
	effects.warm(cam.global_position - cam.global_basis.z * 3.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.vsReady && window.vsReady()", true)


func _heard() -> void:
	hero.swung.connect(func(move): if not move.has("fire"): sound.play("swing_heavy" if move.heavy or move.has("limb") else "swing", null, -4.0 if move.has("limb") else 0.0))
	hero.struck.connect(_struck)
	hero.shot.connect(_shot)
	hero.clicked.connect(func(): sound.play("empty"))
	hero.pistol.drew.connect(func(): sound.play("holster"))
	hero.pistol.holstered.connect(func(): sound.play("holster", null, -3.0, 0.9))
	hero.pistol.loaded.connect(func(): sound.play("load"))
	hero.pistol.racked.connect(func(): sound.play("slide"))
	hero.pistol.dropped.connect(func(at): effects.throw(hero.pistol.mag_mesh, hero.pistol.mat, at, at.basis.y * -1.2, 3.0))
	effects.rang.connect(func(at): sound.play("case", at))
	hero.drew.connect(func(): sound.play("draw"))
	hero.sheathed.connect(func(): sound.play("sheathe"))
	hero.leapt.connect(func(): sound.play("step", null, -3.0, 0.8))
	hero.dashed.connect(func(): sound.play("swing", null, -9.0, 0.6))
	hero.landed.connect(func(hard: float):
		sound.play("step", null, lerpf(1.0, 6.0, hard), lerpf(0.85, 0.65, hard))
		cam.knock(Vector3.DOWN, 0.25 + 0.7 * hard))
	hero.footstep.connect(func(loud): sound.play("step", null, linear_to_db(loud) * 0.5))
	hero.rage.broke.connect(func(): sound.play("roar", null, -2.0))
	hero.rage.over.connect(func():
		sound.play("breath_out")
		hero.spent())
	hero.not_yet.connect(func():
		sound.play("heart", null, -3.0, 0.62)
		touch.refused = 0.3)


func _struck(who, point: Vector3, along: Vector3, swing: Dictionary) -> void:
	var back: Vector3 = ((hero.global_position - who.global_position) * Vector3(1, 0, 1)).normalized()
	effects.hit(point, along, back, swing.heavy or swing.has("limb"))
	cam.knock(-back if swing.has("limb") else along, swing.kick)
	hero.rage.spill(point, swing.damage)
	sound.play("flesh", point, 2.0 if swing.heavy else 0.0, 0.72 if swing.has("limb") else 1.0)
	if not swing.has("limb"):
		sound.play("cut", point, 1.0 if swing.heavy else -3.0)


func _shot(from: Vector3, to: Vector3, who: Node, _zone: String, normal: Vector3) -> void:
	var g: Transform3D = hero.pistol.gun.global_transform
	var d := (to - from).normalized()
	effects.shot(from, d, to)
	effects.throw(hero.pistol.case_mesh, hero.pistol.mat, Transform3D(g.basis, g * hero.pistol.PORT), (g.basis.x * -1.0 + Vector3.UP * 1.5 + g.basis.z * -0.3).normalized() * randf_range(1.7, 2.4), 1.6)
	sound.play("shot")
	cam.knock(Vector3.UP * 0.9 + g.basis.x * randf_range(-0.3, 0.3), 0.75)
	if who != null:
		effects.hit(to, d * 0.7, -d, false)
		sound.play("flesh", to, 2.0, 1.1)
	elif normal != Vector3.ZERO:
		effects.spark(to, normal, d)
		sound.play("ricochet", to, 0.0, randf_range(0.85, 1.15))


func _actions() -> void:
	var keys := {"rage": [KEY_Q], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "sprint": [KEY_SHIFT], "cam": [KEY_C], "pause": [KEY_ESCAPE, KEY_P], "kick": [KEY_F], "gun": [KEY_G], "reload": [KEY_R], "jump": [KEY_SPACE]}
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0],
		"attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "gun": [JOY_AXIS_TRIGGER_LEFT, 1.0], "look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0], "look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0]}
	var pads := {"sprint": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_LEFT_STICK], "jump": [JOY_BUTTON_A], "kick": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER], "cam": [JOY_BUTTON_Y], "pause": [JOY_BUTTON_START], "attack": [JOY_BUTTON_X], "reload": [JOY_BUTTON_DPAD_DOWN], "rage": [JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_DPAD_LEFT]}
	for n in ["left", "right", "forward", "back", "sprint", "cam", "pause", "attack", "kick", "gun", "reload", "rage", "jump", "look_left", "look_right", "look_up", "look_down"]:
		if InputMap.has_action(n):
			continue
		InputMap.add_action(n, 0.18 if not n in ["attack", "gun"] else 0.4)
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


func _layout() -> void:
	var m: Vector4 = Settings.safe_margins()
	touch.margins = m
	touch.visible = Settings.phone_mode
	touch.queue_redraw()
	gun_hud.margins = m
	gun_hud.phone = Settings.phone_mode
	fps.visible = Settings.show_fps


func _say(s: String, secs: float) -> void:
	toast.text = s
	_toast_t = secs


func _next_cam() -> void:
	_say("Camera: %s" % cam.next_view(), 1.6)


## There is no menu yet: Pause stops everything, and Pause again goes on.
func _pause() -> void:
	var on := not get_tree().paused
	get_tree().paused = on
	touch.reset()
	hero.stick = Vector2.ZERO
	hero.attack_clear()
	_locked = false
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_say("Paused", 9999.0)
	else:
		_say("", 0.0)
		_grab_mouse()


func _grab_mouse() -> void:
	_quiet = 0.35
	if not Settings.phone_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and touch != null:
		touch.reset()
		hero.attack_clear()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey or e is InputEventMouseButton:
		sound.start()
	if e.is_action_pressed("pause"):
		_pause()
		return
	if get_tree().paused:
		if e is InputEventMouseButton and e.pressed:
			_pause()
		return
	if e.is_echo():
		return
	if e.is_action_pressed("cam"):
		_next_cam()
	elif e.is_action_pressed("attack"):
		hero.attack_down()
	elif e.is_action_released("attack"):
		hero.attack_up()
	elif e.is_action_pressed("kick"):
		if hero.aiming and e is InputEventJoypadButton and e.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			hero.attack_down() # (LT held, RB fires)
		else:
			hero.kick_down()
	elif e.is_action_pressed("gun"):
		hero.gun_down()
	elif e.is_action_released("gun"):
		hero.gun_up()
	elif e.is_action_pressed("jump"):
		hero.jump_down()
	elif e.is_action_pressed("sprint"):
		hero.run_down()
	elif e.is_action_released("sprint"):
		hero.run_up()
	elif e.is_action_pressed("rage"):
		hero.rage_down()
	elif e.is_action_pressed("reload"):
		hero.reload_down()
	elif not Settings.phone_mode:
		if e is InputEventMouseButton:
			if e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				_grab_mouse()
			if e.button_index == MOUSE_BUTTON_LEFT:
				if e.pressed:
					hero.attack_down()
				else:
					hero.attack_up()
			elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
				hero.kick_down()
			elif e.button_index == MOUSE_BUTTON_MIDDLE:
				if e.pressed:
					hero.gun_down()
				else:
					hero.gun_up()
		elif e is InputEventMouseMotion and _quiet <= 0.0 and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask != 0):
			_look((e.relative as Vector2).limit_length(160.0) * MOUSE_LOOK)


func _look(d: Vector2) -> void:
	if hero.aiming:
		d *= 0.7
	d *= Settings.look_speed
	if Settings.invert_y:
		d.y = -d.y
	cam.look(d)


## Where the middle of the picture lies while he aims.
func _aim() -> void:
	cam.gun = hero.aiming
	gun_hud.on_someone = false
	if not hero.aiming:
		hero.aim_at = null
		return
	var from := cam.global_position
	var end := from - cam.global_basis.z * 90.0
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, 3))
	if not wall.is_empty():
		end = wall.position
	for v in dummies:
		var s: Array = v.shot_by(from, end)
		if not s.is_empty() and from.distance_to(s[0]) > cam.arm * 0.7:
			end = s[0]
			gun_hud.on_someone = true
	hero.aim_at = end


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_toast_t -= delta
	_quiet -= delta
	toast.modulate.a = move_toward(toast.modulate.a, 1.0 if _toast_t > 0.0 else 0.0, delta * 3.0)
	if Settings.show_fps:
		fps.text = "%d fps" % Engine.get_frames_per_second()
	if get_tree().paused:
		return
	var r: Rage = hero.rage
	var fury := snappedf(r.look, 0.01)
	if fury != _fury:
		_fury = fury
		RenderingServer.global_shader_parameter_set("fury", fury)
	touch.rage = clampf(r.left / r.LASTS[1 if r.human else 0], 0.0, 1.0) if r.on() else (1.0 if r.breaking() else r.anger)
	touch.raging = r.on() or r.breaking()
	Engine.time_scale = r.slow()
	var s := Input.get_vector("left", "right", "back", "forward")
	if Settings.phone_mode:
		if touch.stick.length() > s.length():
			s = touch.stick
		var l := touch.take_look() * TOUCH_LOOK
		if l != Vector2.ZERO:
			_look(l)
	var turn := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if turn != Vector2.ZERO:
		_look(turn * turn.length() * PAD_LOOK * delta)
	hero.stick = s
	hero.sprint = (Input.is_action_pressed("sprint") or touch.run_on) and s.length() > 0.1
	hero.cam_yaw = cam.yaw
	var near := false
	for v in dummies:
		near = near or v.global_position.distance_to(hero.global_position) < CLOSE_BY
	cam.fight = near or hero.attacking()
	var now: Dictionary = hero.Swings.ALL[hero.swing] if hero.state == hero.SWING and hero.swing_r < 0.75 else {}
	cam.round_to = 0.7 if r.breaking() else now.get("round", 0.0)
	cam.dip_to = now.get("dip", 0.0)
	cam.fury = r.look
	cam.update_view(delta)
	_aim()
	if not Settings.phone_mode: # (the browser's own Esc frees the mouse without a key event: that is Pause)
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_locked = true
		elif _locked:
			_pause()
	var p := hero.global_position
	var l := [Vector4(p.x, street.ground_y(p.x, p.z), p.z, clampf(1.0 - (p.y - street.ground_y(p.x, p.z)) * 0.8, 0.25, 1.0))]
	for v in dummies:
		l.append(Vector4(v.global_position.x, 0.0, v.global_position.z, 0.7))
	street.ground.set_shader_parameter("folk", l)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
