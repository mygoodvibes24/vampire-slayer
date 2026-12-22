extends Node3D
## Vampire Slayer: one street at real scale and the hero in it with his sword. Builds everything, then
## runs menu / play / pause and the fighting. Who else is on the street is up to the mode being played
## (practice.gd).

const WS = preload("res://scripts/world_scale.gd")
const Street = preload("res://scripts/street.gd")
const Hero = preload("res://scripts/hero.gd")
const FollowCamera = preload("res://scripts/follow_camera.gd")
const Reflection = preload("res://scripts/reflection.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const Menu = preload("res://scripts/menu.gd")
const Vampire = preload("res://scripts/vampire.gd")
const Effects = preload("res://scripts/effects.gd")
const Sound = preload("res://scripts/sound.gd")
const HealthBars = preload("res://scripts/health_bars.gd")

enum { TITLE, PLAY, PAUSE }

const MODES := {"practice": preload("res://scripts/practice.gd")}
const MOUSE_LOOK := 0.0023
const TOUCH_LOOK := 0.0042
const PAD_LOOK := 2.4
const CLOSE_BY := 2.3 # metres: a vampire this near brings the fight camera in

var state := TITLE
var mode: Node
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
var folk: Array = [] # {node, height, kind, who}
var vampires: Array = []
var effects: Effects
var sound: Sound
var bars: HealthBars
var _toast_t := 0.0
var _locked := false
var _quiet := 0.0 # seconds left of ignoring the mouse: taking hold of it makes it jump
var _title_t := 0.0
var _clicks := 0 # presses while the page holds on to the mouse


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
	mode = MODES.practice.new()
	add_child(mode)
	mode.setup(self)
	hero.folk = vampires
	hero.place(mode.START, mode.START_YAW)
	effects = Effects.new()
	effects.hero = hero
	add_child(effects)
	sound = Sound.new()
	add_child(sound)
	hero.swung.connect(func(move): sound.play("swing_heavy" if move.heavy or move.has("limb") else "swing", null, -4.0 if move.has("limb") else 0.0))
	hero.struck.connect(_struck)
	hero.drew.connect(func(): sound.play("draw"))
	hero.sheathed.connect(func(): sound.play("sheathe"))
	hero.footstep.connect(func(loud): sound.play("step", null, linear_to_db(loud) * 0.5))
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
	# everything a fight shows is drawn once behind the loading picture, so the first hit does not stutter
	_process(0.0)
	effects.warm(cam.global_position - cam.global_basis.z * 3.0)
	for v in vampires:
		v._burn_from(0.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	effects.clear()
	for v in vampires:
		v.reset()
	await get_tree().process_frame
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.vsReady && window.vsReady()", true)


func _actions() -> void:
	var keys := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "sprint": [KEY_SHIFT], "cam": [KEY_C], "pause": [KEY_ESCAPE, KEY_P], "attack": [], "kick": [KEY_F]}
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0],
		"attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0], "look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0]}
	# (Space and gamepad A are kept for jump, LB for the dash, LT for the pistol)
	var pads := {"sprint": [JOY_BUTTON_LEFT_STICK], "kick": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER], "cam": [JOY_BUTTON_Y], "pause": [JOY_BUTTON_START], "attack": [JOY_BUTTON_X]}
	for n in ["left", "right", "forward", "back", "sprint", "cam", "pause", "attack", "kick", "look_left", "look_right", "look_up", "look_down"]:
		InputMap.add_action(n, 0.18 if n != "attack" else 0.4)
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


# ---------------------------------------------------------------- vampires
## Puts a vampire at a post: `who` is his entry in characters.gd, `variant` which of its colours he wears. A
## `tough` one only flinches at a heavy swing.
func vampire(n: String, who: String, at: Vector3, yaw: float, variant: int, health: float, tough := false) -> Vampire:
	var v := Vampire.new()
	add_child(v)
	v.setup(n, who, at, yaw, variant, street.spill_tex, health)
	v.tough = tough
	v.hero = hero
	v.fell.connect(func(w):
		sound.play("hiss", w.global_position + Vector3.UP, 4.0, 0.8)) # (he is ash before he could be heard falling)
	v.landed.connect(func(w):
		sound.play("fall", w.global_position)
		effects.puff(w.global_position + Vector3.UP * 0.1, 1.0))
	v.ashes.connect(func(w):
		effects.burn(w)
		sound.play("burn", w.global_position))
	vampires.append(v)
	folk.append({"node": v.model, "height": v.height, "kind": n, "who": v})
	return v


## The sword landed, or a boot.
func _struck(who: Vampire, point: Vector3, along: Vector3, swing: Dictionary) -> void:
	var back := (hero.global_position - who.global_position) * Vector3(1, 0, 1)
	if swing.has("limb"):
		effects.puff(point, 0.35)
		cam.knock(-back.normalized(), swing.kick)
		sound.play("flesh", point, 4.0, 0.72)
		sound.play("fall", point, 0.0, 1.3)
		sound.play("hiss", point, -2.0, 0.85 if who.tough else 1.05)
		return
	effects.hit(point, along, back.normalized(), swing.heavy)
	cam.knock(along, swing.kick)
	sound.play("flesh", point, 2.0 if swing.heavy else 0.0)
	sound.play("cut", point, 1.0 if swing.heavy else -3.0, 0.85 if swing.heavy else 1.0)
	if who.alive() and (swing.heavy or randf() < 0.35):
		sound.play("hiss", point, 2.0 if swing.heavy else -2.0, 0.85 if who.tough else 1.05)


## The shadows people throw on the wet ground: none for one who is ash.
func _shadows() -> void:
	var l := []
	for v in vampires:
		var p: Vector3 = v.global_position
		var h: float = v.height
		if v.state == Vampire.DYING:
			h *= clampf(1.0 - (v._t - 0.2) / 0.6, 0.0, 1.0)
		elif v.state == Vampire.KNOCKED: # flat on the street he throws hardly any
			h *= clampf(maxf(1.0 - v._t / 0.45, (v._t - 1.3) / 0.8), 0.12, 1.0)
		elif v.state == Vampire.RETURNING:
			h *= clampf(v._t / 1.1, 0.0, 1.0)
		elif not v.alive():
			h = 0.0
		l.append(Vector4(p.x, p.y, p.z, h))
	street.mats.ground.set_shader_parameter("folk", l)


# ---------------------------------------------------------------- screens
func _ui() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	bars = HealthBars.new()
	bars.folk = vampires
	hud.add_child(bars)
	touch = TouchControls.new()
	hud.add_child(touch)
	touch.cam_pressed.connect(_next_cam)
	touch.pause_pressed.connect(_pause)
	touch.attack_down.connect(hero.attack_down)
	touch.attack_up.connect(hero.attack_up)
	touch.kick_down.connect(hero.kick_down)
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
	hero.place(mode.START, mode.START_YAW)
	hero.stick = Vector2.ZERO
	hero.model.visible = true
	hero.visible = true
	_title_t = 0.0
	mode.end()
	menu.open("main", false)
	touch.reset()
	_layout()


func _play() -> void:
	state = PLAY
	menu.visible = false
	mode.begin()
	hero.place(mode.START, mode.START_YAW)
	cam.snap_behind(hero.heading)
	sound.start()
	touch.reset()
	_layout()
	_grab_mouse()
	_say(mode.TITLE if Settings.phone_mode else mode.TITLE + "\nW A S D to walk,  Shift to sprint,  C for camera distance\nClick to swing the sword,  hold to swing heavy,  right click or F to kick", 4.0)


func _pause() -> void:
	if state != PLAY:
		return
	state = PAUSE
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_locked = false
	touch.reset()
	hero.stick = Vector2.ZERO
	hero.attack_clear()
	menu.open("main", true)
	_layout()


func _resume() -> void:
	state = PLAY
	get_tree().paused = false
	menu.visible = false
	touch.reset()
	hero.attack_clear()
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
		hero.attack_clear()


func _unhandled_input(e: InputEvent) -> void:
	if state != PLAY:
		return
	if e.is_action_pressed("pause"):
		_pause()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("cam"):
		_next_cam()
	elif e.is_action_pressed("attack") and not e.is_echo():
		hero.attack_down()
	elif e.is_action_released("attack"):
		hero.attack_up()
	elif e.is_action_pressed("kick") and not e.is_echo():
		hero.kick_down()
	elif not Settings.phone_mode:
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_LEFT:
				# (the click that only takes hold of the mouse is not a swing, unless the page refuses to
				# give it: then every click after it is one)
				if e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					_grab_mouse()
					_clicks += 1
					if _clicks > 1:
						hero.attack_down()
				elif e.pressed:
					_clicks = 0
					hero.attack_down()
				else:
					hero.attack_up()
			elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					_grab_mouse()
				hero.kick_down()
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
			mode.tick(delta)
			var near := false
			for v in vampires:
				near = near or (v.alive() and v.global_position.distance_to(hero.global_position) < CLOSE_BY)
			cam.fight = near or hero.attacking()
			cam.round_to = hero.Swings.ALL[hero.swing].get("round", 0.0) if hero.state == hero.SWING and hero.swing_r < 0.75 else 0.0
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
	_shadows()
	mirror.sync()
	var p := hero.global_position
	# the side street's walls only join the road's mirror when he is near the corner that hides them
	for n in ["CrossLSolid", "CrossRSolid"]:
		street.get_node(n).layers = 1 if absf(p.z + 14.0) < 32.0 else 2
	street.mats.ground.set_shader_parameter("hero", Vector4(p.x, p.y, p.z, WS.HERO_H))
