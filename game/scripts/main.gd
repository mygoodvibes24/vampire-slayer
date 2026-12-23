extends Node3D
## Vampire Slayer: one street at real scale and the hero in it with his sword. Builds everything, then
## runs menu / play / pause and the fighting. Who else is on the street is up to the mode being played
## (practice.gd).

const WS = preload("res://scripts/world_scale.gd")
const Street = preload("res://scripts/street.gd")
const Club = preload("res://scripts/club.gd")
const Crowd = preload("res://scripts/crowd.gd")
const Eyes = preload("res://scripts/eyes.gd")
const Hero = preload("res://scripts/hero.gd")
const FollowCamera = preload("res://scripts/follow_camera.gd")
const Reflection = preload("res://scripts/reflection.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const Menu = preload("res://scripts/menu.gd")
const Vampire = preload("res://scripts/vampire.gd")
const Effects = preload("res://scripts/effects.gd")
const Sound = preload("res://scripts/sound.gd")
const Traffic = preload("res://scripts/traffic.gd")
const HealthBars = preload("res://scripts/health_bars.gd")
const HeroHud = preload("res://scripts/hero_hud.gd")
const Rage = preload("res://scripts/rage.gd")
const GunHud = preload("res://scripts/gun_hud.gd")

enum { TITLE, PLAY, PAUSE, OVER }

const MODES := {"practice": preload("res://scripts/practice.gd"), "long_night": preload("res://scripts/long_night.gd"), "lantern": preload("res://scripts/lantern.gd")}
const STORY := ["long_night", "lantern"] # its chapters, in order
const HINT := ["RAGE is full. It keeps till you press it", "Q: his rage is full. It keeps till you press it", "Right stick in: his rage is full. It keeps till you press it"]
const MOUSE_LOOK := 0.0023
const TOUCH_LOOK := 0.0042
const PAD_LOOK := 2.4
const HUNT_CLOSE := 4.2 # one who comes for him is seen past his shoulder from here on, not hidden by his back
const DRAIN := [0.72, 0.48] # how far colour goes out of the world while he rages: burning, human (rage.gd)
const INDOORS := 0.80 # in The Lantern, for either: all its light is red
const DARK_EDGE := [1.0, 0.75] # and how dark its edges get
const SHOWS := [1.0, 0.45, 0.0] # Options, "Rage picture": full, soft, off
const CLOSE_BY := 2.3 # metres: a vampire this near brings the fight camera in

var state := TITLE
var modes := {} # name -> the one of each (MODES); practice first: it makes the vampires they all share
var mode: Node # the one being played
var street: Street
var club: Club # inside The Lantern; built the first time he goes there
var crowd: Crowd
var inside := false
var _street_way: RefCounted
var hero: Hero
var _papers: Array = [] # the houses' cards (street.gd)
var traffic: Traffic # the cars that drive; a mode says how many (practice.gd begin())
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
var gun_hud: GunHud
var hero_hud: HeroHud
var _heart := 0.0
var _fury := -1.0 # what the shaders were last told
var _gore := -1.0
var _burns := -1.0
var _roar_t := -1.0 # seconds to his roar
var _dead_t := -1.0 # seconds since he died
var _hid := 0.0 # seconds the picture still stays round to the side for somebody his back was hiding
var _aimed := false
var _on_him: Node # the vampire the sight lies on, or nearly
var _swing_to := Vector3.ZERO # what is left of the turn to a target as the gun comes up: yaw, pitch, seconds
var _aim_moved := 0.0 # seconds since the finger last moved the sight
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
	traffic = Traffic.new() # (before him: a car he stands on moves first)
	add_child(traffic)
	add_child(hero)
	hero.setup(street.spill_tex)
	hero.leap.street = street
	traffic.setup(street, hero, vampires)
	_papers = street.find_children("Block*Cards", "MeshInstance3D", true, false)
	for n in MODES:
		modes[n] = MODES[n].new()
		add_child(modes[n])
	mode = modes.practice
	mode.setup(self)
	hero.folk = vampires
	hero.place(mode.START, mode.START_YAW)
	var eyes := Eyes.new()
	eyes.list = vampires
	eyes.him = hero
	add_child(eyes)
	effects = Effects.new()
	effects.hero = hero
	add_child(effects)
	sound = Sound.new()
	add_child(sound)
	sound.traffic = traffic
	traffic.honked.connect(func(at, long): sound.play("horn_long" if long else "horn", at, _under_talk()))
	traffic.braked.connect(func(at, hard): sound.play("brakes", at, lerpf(-5.0, 0.0, hard) + _under_talk()))
	traffic.hit.connect(func(who, at, speed):
		sound.play("bump", at, lerpf(-4.0, 2.0, clampf(speed / 10.0, 0.0, 1.0)))
		effects.puff(at, 0.4)
		if who != hero:
			sound.play("hiss", at, 2.0))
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
	hero.landed.connect(_landed)
	hero.hurt.connect(_hurt)
	hero.grabbed.connect(func(who):
		sound.play("hiss", who.global_position + Vector3.UP * 1.6, 5.0, 0.9)
		sound.play("cloth"))
	hero.freed.connect(func(who): sound.play("flesh", who.global_position + Vector3.UP, 2.0, 0.8))
	hero.bound.connect(func(): sound.play("cloth", null, 2.0, 0.85))
	hero.died.connect(func():
		_dead_t = 0.0
		sound.play("fall", hero.global_position, 2.0, 0.8))
	mode.pack.woke.connect(func(v): sound.play("growl" if v.tough else "hiss", v.global_position + Vector3.UP * 1.6, 5.0, 1.0 if v.tough else 1.12))
	mode.pack.warned.connect(func(v):
		sound.play("growl" if v.tough else "hiss", v.global_position + Vector3.UP * 1.6, 7.0, 1.25)
		hero_hud.warn(v))
	hero.rage.hush = func(): return state != PLAY and state != PAUSE or _scene()
	hero.rage.full.connect(func(): # (one beat of his heart, and the button is alive)
		if state != PLAY or _scene():
			return
		sound.play("heart", null, 5.0)
		if not Settings.rage_seen: # (till he has used it once)
			if mode == modes.practice:
				_say(HINT[["touch", "keys", "pad"].find(_device())], 5.0)
			else:
				mode.teach("rage", 9.0, true))
	hero.not_yet.connect(func():
		sound.play("heart", null, -3.0, 0.62)
		touch.refused = 0.3)
	hero.rage.broke.connect(func():
		sound.play("breath", null, 2.0)
		if toast.text in HINT:
			_toast_t = 0.0
		Settings.rage_seen = true
		Settings.save()
		_roar_t = Rage.ROAR - 0.07)
	hero.rage.over.connect(func():
		sound.play("breath_out")
		if state == PLAY and not _scene():
			hero.spent())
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
	var keys := {"heal": [KEY_H], "rage": [KEY_Q], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "use": [KEY_E], "sprint": [KEY_SHIFT], "cam": [KEY_C], "pause": [KEY_ESCAPE, KEY_P], "attack": [], "kick": [KEY_F], "gun": [KEY_G], "reload": [KEY_R], "jump": [KEY_SPACE]}
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0],
		"attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "gun": [JOY_AXIS_TRIGGER_LEFT, 1.0], "look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0], "look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0]}
	var pads := {"sprint": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_LEFT_STICK], "jump": [JOY_BUTTON_A], "kick": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER], "cam": [JOY_BUTTON_Y], "pause": [JOY_BUTTON_START], "attack": [JOY_BUTTON_X], "reload": [JOY_BUTTON_DPAD_DOWN], "heal": [JOY_BUTTON_DPAD_UP], "use": [JOY_BUTTON_DPAD_RIGHT], "rage": [JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_DPAD_LEFT]}
	for n in ["left", "right", "forward", "back", "sprint", "cam", "pause", "attack", "kick", "gun", "reload", "heal", "rage", "use", "jump", "look_left", "look_right", "look_up", "look_down"]:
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
	# the engine's own menu actions know no pad button to press with, or to go back
	for q in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = q[1]
		e.device = -1
		if not InputMap.action_has_event(q[0], e):
			InputMap.action_add_event(q[0], e)


func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.022)
	var w := WorldEnvironment.new()
	w.environment = env
	add_child(w)


# ---------------------------------------------------------------- The Lantern, inside
## The rooms and the guests, made once. It takes a moment: a mission calls it while the picture is dark.
func build_club() -> void:
	if club != null:
		return
	club = Club.new()
	add_child(club)
	club.build(street.spill_tex)
	crowd = Crowd.new()
	club.add_child(crowd)
	crowd.build()


## From the street into the club, or back: only one of the two is there.
func go_inside(yes: bool) -> void:
	if yes:
		build_club()
	if inside == yes:
		return
	inside = yes
	var pack: Node = modes.practice.pack
	if _street_way == null:
		_street_way = pack.way
	pack.way = club.way if yes else _street_way
	club.visible = yes
	club.set_solid(yes)
	street.visible = not yes
	traffic.visible = not yes
	if yes:
		traffic.clear()
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED if yes else SubViewport.UPDATE_ALWAYS
	sound.indoors(yes)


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
	v.winding.connect(func(w, how):
		sound.play("growl" if w.tough else "hiss", w.global_position + Vector3.UP * 1.6, {"claw": 1.0, "bite": 6.0}.get(how, 3.0), {"claw": 1.3, "bite": 0.95, "shove": 1.2}.get(how, 1.0)))
	v.lashed.connect(func(w, how): sound.play("swing_heavy" if w.tough or how == "bite" else "swing", w.global_position + Vector3.UP * 1.3, 4.0, 0.7 if w.tough else 0.9))
	v.stomped.connect(func(w): sound.play("fall", w.global_position, -9.0, 0.7))
	vampires.append(v)
	folk.append({"node": v.model, "height": v.height, "kind": n, "who": v})
	return v


## He is struck.
func _hurt(damage: float, from: Vector3, how: String) -> void:
	var to := (from - hero.global_position) * Vector3(1, 0, 1)
	var at: Vector3 = hero.global_position + Vector3.UP * (1.5 if how == "bite" else 1.25) + to.normalized() * 0.15
	hero_hud.hit(from, damage)
	if how != "shove":
		effects.hit(at, to.normalized().cross(Vector3.UP), to.normalized(), damage > 20.0)
	cam.knock(-to.normalized(), clampf(damage / 16.0, 0.3, 1.5))
	sound.play("flesh", null, 0.0 if how == "bite" else 4.0, {"fist": 0.6, "shove": 0.7}.get(how, 0.95))
	if damage > 13.0:
		sound.play("fall", null, 0.0, 1.1)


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
	effects.bleed(point, along, 1.0 if swing.heavy else 0.45, not who.alive())
	cam.knock(along, swing.kick)
	sound.play("flesh", point, 2.0 if swing.heavy else 0.0)
	sound.play("cut", point, 1.0 if swing.heavy else -3.0, 0.85 if swing.heavy else 1.0)
	if who.alive() and (swing.heavy or randf() < 0.35):
		sound.play("hiss", point, 2.0 if swing.heavy else -2.0, 0.85 if who.tough else 1.05)


## Horns and brakes keep below what somebody is saying.
func _under_talk() -> float:
	return -7.0 if mode != modes.practice and mode.lines.busy() else 0.0


## His boots are down again: on the street or on somebody's roof.
func _landed(hard: float) -> void:
	var up: bool = hero.leap.on_top()
	sound.play("step", null, lerpf(1.0, 6.0, hard), lerpf(0.85, 0.65, hard))
	if up or hard > 0.3:
		sound.play("fall", hero.global_position, lerpf(-8.0, 2.0, hard), 1.5 if up else 0.9)
	if hard > 0.3 and not up:
		effects.puff(hero.global_position + Vector3.UP * 0.08, 0.6)
	cam.knock(Vector3.DOWN, 0.25 + 0.7 * hard)


## The pistol went off: flash and smoke at the muzzle, a case out of its side, and whatever the round met.
func _shot(from: Vector3, to: Vector3, who: Node, zone: String, normal: Vector3) -> void:
	var g: Transform3D = hero.pistol.gun.global_transform
	var d := (to - from).normalized()
	effects.shot(from, d, to, g * hero.pistol.PORT, -g.basis.x.normalized())
	effects.throw(hero.pistol.case_mesh, hero.pistol.mat, Transform3D(g.basis, g * hero.pistol.PORT), (g.basis.x * -1.0 + Vector3.UP * 1.5 + g.basis.z * -0.3).normalized() * randf_range(1.7, 2.4), 1.6)
	sound.play("shot")
	mode.pack.noise(from, mode.pack.SHOT_HEARD)
	cam.knock(Vector3.UP * 0.9 + g.basis.x * randf_range(-0.3, 0.3), 0.75)
	if who != null:
		effects.hit(to, d * 0.7, -d, false)
		effects.sizzle(to, who)
		effects.bleed(to, d, 0.3, not who.alive())
		sound.play("flesh", to, 2.0, 1.1)
		sound.play("silver", to)
		sound.play("hiss", to, 3.0 if zone == "head" else 0.0, 0.85 if who.tough else 1.05)
	elif normal != Vector3.ZERO:
		effects.spark(to, normal, d)
		sound.play("ricochet", to, 0.0, randf_range(0.85, 1.15))


var _dark_under: Array = []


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
	_dark_under = l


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
	touch.gun_down.connect(hero.gun_down)
	touch.gun_up.connect(hero.gun_up)
	touch.jump_down.connect(hero.jump_down)
	touch.run_down.connect(hero.run_down)
	touch.run_up.connect(hero.run_up)
	gun_hud = GunHud.new()
	gun_hud.hero = hero
	hud.add_child(gun_hud)
	hud.move_child(gun_hud, 0)
	hero_hud = HeroHud.new()
	hero_hud.hero = hero
	hero_hud.cam = cam
	hud.add_child(hero_hud)
	hud.move_child(hero_hud, 0)
	touch.heal_down.connect(hero.heal_down)
	touch.rage_down.connect(hero.rage_down)
	touch.use_down.connect(_use)
	touch.tapped.connect(func(): hero._tapped())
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
	menu.play.connect(func(): _start("practice"))
	menu.story.connect(_story)
	menu.chapter.connect(func(n): _start(STORY[n], true))
	menu.resume.connect(_resume)
	menu.to_title.connect(_title, CONNECT_DEFERRED) # (the button that says so is on the page it takes away)
	menu.again.connect(_retry)
	for n in modes: # (after the hero, the sound and the picture are there)
		if n != "practice":
			modes[n].setup(self)
			hud.add_child(modes[n].hud)
			hud.move_child(modes[n].hud, touch.get_index() + 1)


func _apply() -> void:
	mirror.lines = 200 if Settings.phone_mode else 400
	for n in ["Gear/Pistol", "Gear/Pistol/Slide", "Gear/Scabbard", "HolsterOn/Holster", "PouchOn/Pouch"]: # (a few dots there)
		hero.anim.skel.get_node(n).layers = 2 if Settings.phone_mode else 1
	fps.visible = Settings.show_fps
	_layout()


func _layout() -> void:
	touch.margins = Settings.safe_margins()
	gun_hud.margins = touch.margins
	gun_hud.phone = Settings.phone_mode
	hero_hud.margins = touch.margins
	hero_hud.phone = Settings.phone_mode
	hero_hud.visible = (state == PLAY or state == OVER) and mode.hunting and not _scene()
	for m in modes.values():
		if m != modes.practice:
			m.hud.margins = touch.margins
			m.hud.phone = Settings.phone_mode
			m.hud.device = _device()
			m.hud.visible = m == mode and state == PLAY
	touch.bandages = hero.bandages if mode.hunting else -1
	fps.position = Vector2(20 + touch.margins.x, 130 + touch.margins.y)
	touch.visible = state == PLAY and Settings.phone_mode and not _scene()
	gun_hud.hidden_ = _scene()
	touch.queue_redraw()


## The mode shows something with a camera of its own: nobody plays now.
func _scene() -> bool:
	return state == PLAY and mode != modes.practice and mode.scene


## And has just ended it.
func scene_over() -> void:
	touch.reset()
	hero.attack_clear()
	_quiet = maxf(_quiet, 0.2)
	_layout()


## Whose words a prompt uses.
func _device() -> String:
	return "pad" if hero_hud.pad else ("touch" if Settings.phone_mode else "keys")


func _use() -> void:
	if state == PLAY and mode != modes.practice:
		mode.use()


## The story from where he left it, or from its beginning.
func _story(anew: bool) -> void:
	var n := "" if anew else Settings.chapter()
	if n == "":
		_start(STORY[0], true)
	else:
		_start(n)


## One chapter is over: straight on into the next.
func next_chapter(n: String) -> void:
	var brings: float = hero.rage.anger # (what is in him goes with him)
	mode.end()
	mode = modes[n]
	mode.brings = brings
	mode.straight = true
	_play(true)


## From the menu: a mode by its name. `anew`: a mission from its beginning, not from the last checkpoint.
func _start(n: String, anew := false) -> void:
	mode.end()
	go_inside(false)
	mode = modes[n]
	_play(anew)


func _title() -> void:
	state = TITLE
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mode.end()
	effects.clear()
	go_inside(false)
	mode = modes.practice
	hero.place(mode.START, mode.START_YAW)
	hero.stick = Vector2.ZERO
	hero.model.visible = true
	hero.visible = true
	_title_t = 0.0
	mode.end()
	traffic.clear()
	traffic.fill(3, Vector3(-3.6, 0, 47.6), [0, 1, 2]) # (not the lane that goes by an arm's length from this camera)
	_dead_t = -1.0
	menu.open("main", false)
	touch.reset()
	_layout()


func _play(anew := false) -> void:
	state = PLAY
	hero.rage.human = mode != modes.practice # (the story so far is of when he was one)
	menu.visible = false
	if mode == modes.practice:
		mode.begin()
	else:
		mode.begin(anew)
	hero.place(mode.START, mode.START_YAW)
	hero_hud.reset()
	_dead_t = -1.0
	cam.snap_behind(hero.heading)
	sound.start()
	touch.reset()
	_layout()
	_grab_mouse()
	if mode != modes.practice: # (a mission says what there is to know when it is needed)
		return
	_say(mode.TITLE if Settings.phone_mode else mode.TITLE + "\nW A S D to walk,  hold Shift to run,  tap it to dash,  Space to jump,  C for camera distance\nClick to swing the sword,  hold to swing heavy,  right click or F to kick\nG or middle click to shoot,  hold to aim,  R to reload,  H for a bandage", 4.0)


## He is dead and has been looked at: again, or the menu.
func _over() -> void:
	state = OVER
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_locked = false
	touch.reset()
	menu.open("dead", false)
	_layout()


## The same group again, where he met it.
func _retry() -> void:
	state = PLAY
	_dead_t = -1.0
	menu.visible = false
	mode.retry()
	hero.stick = Vector2.ZERO
	hero_hud.reset()
	effects.clear()
	cam.snap_behind(hero.heading)
	touch.reset()
	_layout()
	_grab_mouse()


func _pause() -> void:
	if state != PLAY or hero.dead():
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
	mode.changed()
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


func said(s: String, secs: float) -> void:
	_say(s, secs)


func _say(s: String, secs: float) -> void:
	toast.text = s
	_toast_t = secs


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and touch != null:
		touch.reset()
		hero.attack_clear()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventKey or e is InputEventMouseButton:
		if hero_hud.pad != (e is InputEventJoypadButton):
			hero_hud.pad = e is InputEventJoypadButton
			_layout()
	if state != PLAY:
		return
	if e.is_action_pressed("pause"):
		_pause()
		get_viewport().set_input_as_handled()
	elif _scene():
		if mode.key(e):
			get_viewport().set_input_as_handled()
		elif (e.is_action_pressed("jump") or e.is_action_pressed("ui_accept")) and not e.is_echo():
			mode.skip()
			get_viewport().set_input_as_handled()
	elif e.is_action_pressed("cam"):
		_next_cam()
	elif e.is_action_pressed("attack") and not e.is_echo():
		hero.attack_down()
	elif e.is_action_released("attack"):
		hero.attack_up()
	elif e.is_action_pressed("kick") and not e.is_echo():
		if hero.aiming and e is InputEventJoypadButton and e.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			hero.attack_down() # (LT held, RB fires)
		else:
			hero.kick_down()
	elif e.is_action_pressed("gun") and not e.is_echo():
		hero.gun_down()
	elif e.is_action_released("gun"):
		hero.gun_up()
	elif e.is_action_pressed("jump") and not e.is_echo():
		hero.jump_down()
	elif e.is_action_pressed("sprint") and not e.is_echo():
		hero.run_down()
	elif e.is_action_released("sprint"):
		hero.run_up()
	elif e.is_action_pressed("heal") and not e.is_echo():
		hero.heal_down()
	elif e.is_action_pressed("rage") and not e.is_echo():
		hero.rage_down()
	elif e.is_action_pressed("use") and not e.is_echo():
		_use()
	elif e.is_action_pressed("reload") and not e.is_echo():
		hero.reload_down()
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
			elif e.button_index == MOUSE_BUTTON_MIDDLE:
				if e.pressed:
					if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
						_grab_mouse()
					hero.gun_down()
				else:
					hero.gun_up()
		elif e is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask != 0):
			if _quiet <= 0.0:
				_look((e.relative as Vector2).limit_length(160.0) * MOUSE_LOOK) # (a page that refuses the pointer lock still turns by dragging)


## What the middle of the picture lies on while he aims, and the help a thumb needs: as the gun comes up the
## picture turns to the nearest one ahead; near a vampire the sight moves slower, and once let be it settles on him.
## With a mouse he aims by himself.
func _aim(delta: float) -> void:
	cam.gun = hero.aiming
	if not hero.aiming:
		_aimed = false
		hero.aim_at = null
		_on_him = null
		gun_hud.on_someone = false
		return
	var from := cam.global_position
	var ahead := -cam.global_basis.z
	var thumbs: bool = Settings.phone_mode or not Input.get_connected_joypads().is_empty()
	if not _aimed:
		_aimed = true
		_aim_moved = 9.0
		var first: Node3D = hero.gun_target()
		if first != null and thumbs:
			var to: Vector3 = first.chest_at() + Vector3.UP * 0.12 - from
			var turn := wrapf(atan2(-to.x, -to.z) - cam.yaw, -PI, PI)
			if absf(turn) < 0.8:
				_swing_to = Vector3(turn, atan2(to.y, Vector2(to.x, to.z).length()) - cam.pitch, 0.22)
	_aim_moved += delta
	if _swing_to.z > 0.0:
		var s := minf(delta, _swing_to.z) / 0.22
		cam.look(Vector2(-_swing_to.x, -_swing_to.y) * s)
		_swing_to.z -= delta
	var end := from + ahead * 90.0
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, 3))
	if not wall.is_empty():
		end = wall.position
	_on_him = null
	gun_hud.on_someone = false
	var near := 0.09 # radians off the middle that still count as nearly
	var pull := Vector2.ZERO
	for v in vampires:
		if not v.alive():
			continue
		var s: Array = v.shot_by(from, end)
		if not s.is_empty() and from.distance_to(s[0]) > cam.arm * 0.7:
			end = s[0]
			gun_hud.on_someone = true
		var c: Vector3 = v.chest_at()
		var head: Vector3 = v.model.global_transform * (v.anim.bone_at("Head") as Transform3D).origin + Vector3.UP * 0.08
		var l := cam.global_transform.affine_inverse() * Geometry3D.get_closest_points_between_segments(from, from + ahead * 60.0, c + Vector3.DOWN * 0.25, head)[1]
		var off := Vector2(atan2(l.x, -l.z), atan2(l.y, Vector2(l.x, l.z).length()))
		if l.z < -cam.arm and off.length() < near:
			near = off.length()
			_on_him = v
			pull = off
	if thumbs and _on_him != null and _swing_to.z <= 0.0:
		var much := (1.0 - exp(-delta * (4.5 if _aim_moved > 0.12 else 1.2)))
		cam.look(Vector2(pull.x, -pull.y) * much)
	hero.aim_at = end


## He is ahead, and Dominic's own back would hide him.
func _behind_him(v: Node3D) -> bool:
	var to := Basis(Vector3.UP, -cam.yaw) * (v.global_position - hero.global_position)
	return to.z < -0.3 and to.x > -0.9 and to.x < 0.55


func _look(d: Vector2) -> void:
	if hero.aiming:
		if d.length() > 0.0005:
			_aim_moved = 0.0
			_swing_to.z = 0.0
		d *= 0.75 if Settings.phone_mode else 0.65
		if _on_him != null and Settings.phone_mode:
			d *= 0.6
	d *= Settings.look_speed
	if Settings.invert_y:
		d.y = -d.y
	cam.look(d)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_rage(delta)
	_toast_t -= delta
	_quiet -= delta
	toast.modulate.a = move_toward(toast.modulate.a, 1.0 if _toast_t > 0.0 and state == PLAY else 0.0, delta * 3.0)
	if Settings.show_fps:
		fps.text = "%d fps" % Engine.get_frames_per_second()
	if touch.bandages >= 0 and (touch.bandages != hero.bandages or touch.hurt != (hero.health < hero.HEALTH)):
		touch.bandages = hero.bandages
		touch.hurt = hero.health < hero.HEALTH
		touch.queue_redraw()
	if state == PLAY and mode.hunting and hero.health < 30.0 and not hero.dead() and not hero.rage.on():
		_heart -= delta
		if _heart <= 0.0:
			_heart = 0.95
			sound.play("heart")
	if _dead_t >= 0.0:
		_dead_t += delta
		hero_hud.night = clampf((_dead_t - 1.7) / 1.0, 0.0, 1.0) * 0.72
		if _dead_t > 2.6 and state == PLAY:
			_over()
	match state:
		OVER:
			mode.tick(delta)
			cam.dip_to = -0.30
			cam.update_view(delta)
		PLAY when _scene():
			if touch.visible or hero_hud.visible:
				touch.reset()
				hero.attack_clear()
				_layout()
			hero.sprint = false
			mode.tick(delta)
			if not _scene() and state == PLAY:
				_layout()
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
			var big := 0.0 # a Doorman at arm's length: seen past his side, or the two of them are one dark lump
			for v in vampires:
				var far: float = v.global_position.distance_to(hero.global_position)
				near = near or (v.alive() and far < CLOSE_BY)
				if mode.hunting and v.alive() and v.mind.awake and far < HUNT_CLOSE and _behind_him(v):
					_hid = 0.7
				near = near or (mode.hunting and v.alive() and v.mind.turn > 0.0 and far < HUNT_CLOSE)
				if v.tough and v.alive() and far < CLOSE_BY and (v.global_position - hero.global_position).dot(cam.global_basis.z) < 0.2:
					big = 1.0
			_hid -= delta
			cam.fight = near or hero.attacking()
			var now: Dictionary = hero.Swings.ALL[hero.swing] if hero.state == hero.SWING and hero.swing_r < (1.35 if hero.Swings.ALL[hero.swing].has("grab") else 0.75) else {}
			var round := maxf(0.36 * big, 0.25 if _hid > 0.0 else 0.0)
			if hero.rage.breaking(): # (a little of his face)
				round = 0.7
			if hero.held_by != null: # (her face at his throat, not the back of his head)
				round = 0.62
			elif _hid > 0.0 and big < 1.0:
				big = 0.7
			cam.round_to = now.get("round", round)
			cam.past_to = big if not hero.aiming else 0.0
			cam.dip_to = -0.30 if hero.dead() else now.get("dip", 0.0) # (down to where he lies)
			cam.update_view(delta)
			_aim(delta)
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
	var p := hero.global_position
	if inside:
		_inside(delta)
		return
	mirror.sync()
	# the side street's walls only join the road's mirror when he is near the corner that hides them
	for n in ["CrossLSolid", "CrossRSolid", "CrossLGlow", "CrossRGlow", "CrossLCards", "CrossRCards"]:
		street.get_node(n).layers = 1 if absf(p.z + 14.0) < 32.0 else 2
	# and on a phone the posters and window papers of the houses only when they are near: farther off they are a dot there
	for n in _papers:
		var box: AABB = n.get_aabb()
		n.layers = 2 if Settings.phone_mode and maxf(box.position.z - p.z, p.z - box.end.z) > 6.0 else 1
	# (his shadow falls on what he stands on: up on a car there is none on the street)
	var up: float = hero.leap.ground - Street.ground_y(p.x, p.z)
	RenderingServer.global_shader_parameter_set("on_top", Vector4(p.x, hero.leap.ground, p.z, clampf(1.0 - (p.y - hero.leap.ground) / 1.6, 0.0, 1.0) if up > 0.4 else 0.0))
	street.mats.ground.set_shader_parameter("hero", Vector4(p.x, p.y if hero.leap.on_top() else Street.ground_y(p.x, p.z), p.z, WS.HERO_H * (clampf(1.0 - _dead_t, 0.12, 1.0) if _dead_t >= 0.0 else 1.0)))


## His rage (rage.gd) to be seen and heard: colour goes out of the world, its edges darken, the city and the music fall
## back behind his heart, the camera comes a hand's breadth nearer; round his roar time is slow. What it is told here
## it is told every frame, so whatever stops the rage, all of it goes back by itself.
func _rage(delta: float) -> void:
	var r: Rage = hero.rage
	var i := 1 if r.human else 0
	var shows: float = SHOWS[Settings.rage_look]
	var look: float = r.look if state == PLAY or state == PAUSE else 0.0
	r.always = Settings.rage_ready and mode == modes.practice
	Engine.time_scale = r.slow() if state == PLAY and not get_tree().paused else 1.0
	var fury: float = snappedf(smoothstep(0.0, 1.0, look) * (INDOORS if inside else DRAIN[i]) * shows, 0.004)
	if inside and fury > 0.0:
		fury += 1.0 # (street_light.gdshaderinc show_blood())
	if fury != _fury:
		_fury = fury
		RenderingServer.global_shader_parameter_set("fury", fury)
	touch.rage = clampf(r.left / r.LASTS[i], 0.0, 1.0) if r.on() else (1.0 if r.breaking() else r.anger)
	touch.raging = r.on() or r.breaking()
	hero_hud.rage = look * r.pulse() * DARK_EDGE[i] * shows
	var gore := snappedf(r.gore, 0.01)
	var burns := 0.0 if r.human else snappedf(smoothstep(0.25, 1.0, look), 0.02)
	if gore != _gore or burns != _burns:
		_gore = gore
		_burns = burns
		hero.stained(gore, burns)
	cam.fury = look * (1.0 if r.state in [Rage.BREAK, Rage.RAGE] else 0.4)
	sound.muffle(smoothstep(0.1, 1.0, look))
	if _roar_t >= 0.0:
		_roar_t -= delta
		if _roar_t < 0.0 and r.breaking():
			sound.play("roar", null, -2.0 if r.human else 0.0, 1.08 if r.human else 0.94)
			cam.knock(Vector3.UP, 0.9)
	if state == PLAY and not _scene() and not hero.dead() and r.on():
		_heart -= delta
		if _heart <= 0.0:
			_heart = 0.62
			sound.play("heart", null, 1.0, 1.1)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## The club's own lamps and doors, and the dark under everybody's feet.
func _inside(delta: float) -> void:
	var p := hero.global_position
	var l := [Vector4(p.x, p.y, p.z, 0.55 if hero.model.visible else 0.0)]
	for i in vampires.size():
		var f: Vector4 = _dark_under[i]
		if f.w > 0.3 and vampires[i].model.visible:
			l.append(Vector4(f.x, f.y, f.z, 0.55 * minf(f.w / 1.7, 1.3)))
	club.update(delta if not get_tree().paused else 0.0, p, cam.global_position, l)
	RenderingServer.global_shader_parameter_set("on_top", Vector4.ZERO)
