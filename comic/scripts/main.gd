extends Node3D
## The comic game so far: Merrow Street from end to end (scenes/street.tscn, story.gd: the game starts here), and for
## practice single fights on it (scenes/fight.tscn: one, then three, then four, over and over) or three dummies
## (scenes/main.tscn). It starts by itself; Pause offers the others. Buttons, keys, pad and cameras are those of the present game (game/scripts/main.gd).

const Hero = preload("res://scripts/hero.gd")
const Street = preload("res://scripts/street.gd")
const Place = preload("res://scripts/place.gd")
const Dummy = preload("res://scripts/dummy.gd")
const FollowCamera = preload("res://scripts/follow_camera.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const GunHud = preload("res://scripts/gun_hud.gd")
const Effects = preload("res://scripts/effects.gd")
const Sound = preload("res://scripts/sound.gd")
const Rage = preload("res://scripts/rage.gd")
const Characters = preload("res://scripts/characters.gd")
const Vampire = preload("res://scripts/vampire.gd")
const Pack = preload("res://scripts/pack.gd")
const HealthBars = preload("res://scripts/health_bars.gd")
const HeroHud = preload("res://scripts/hero_hud.gd")
const Traffic = preload("res://scripts/traffic.gd")
const Story = preload("res://scripts/story.gd")
const ControlsPage = preload("res://scripts/controls_page.gd")
const Bike = preload("res://scripts/bike.gd")
const Opening = preload("res://scripts/opening.gd")
const Progress = preload("res://scripts/progress.gd")
const Skip = preload("res://scripts/skip.gd")
const MOUSE_LOOK := 0.0023
const TOUCH_LOOK := 0.0042
const PAD_LOOK := 2.4
const START := Vector3(0, 0, -6)
const DUMMIES := [Vector3(0.5, 0, 0.8), Vector3(-1.9, 0, 2.6), Vector3(2.6, 0, 3.2)]
const WAVES := [1, 3, 4] # how many come at a time
const HP := 34.0 # what each of them can take, as in the present game
## Who comes, lot after lot: [which man or woman (their place in `_men`, `_women`), ...]. The first of the women is the
## woman in red, and she comes alone.
const LOTS := {
	"woman": [["w0"]],
	"mixed": [["m1", "w1", "w2", "m2"], ["w3", "m0", "m3", "w4"]],
}
const STREET := {1: [1, 1.0, 1.0], 2: [1, 0.7, 1.04], 3: [2, 0.65, 1.06], 4: [2, 0.55, 1.08]} # PRESS for the fights of story.gd
## How hard they press him, by how many there are: how many come in on him at a time, seconds between two turns, how
## quick their blows are. Of the men only one strikes at once, the next waits at arm's length (pack.gd queue). Still only ever one bite, and a blow nobody can see coming is heard first (hunter.gd).
const PRESS := {1: [1, 1.0, 1.0], 3: [2, 0.40, 1.10], 4: [2, 0.25, 1.15], "mixed": [2, 0.55, 1.08]}
const NEXT := 3.4 # seconds from the last one's death to the next ones
const DEAD_FOR := 1.1 # seconds he lies there before a press of anything begins again
const CLOSE_BY := 2.3 # metres: this near one of them the fight camera comes in

@export_enum("dummies", "fight", "street") var stage := "dummies"
var wave := 0
var vampires: Array = [] # those of this fight
var crew := "men" # or "woman", "mixed" (LOTS), "street" (story.gd)
var _men: Array = []
var _women: Array = []
var pack: Pack
var folk: Array = [] # whom he can hit now
var bars: HealthBars
var hero_hud: HeroHud
var hero: Hero
var street: Street
var place: Place # where he is now: the street, or the rooms of the club (place.gd)
var dummies: Array = []
var cam: FollowCamera
var touch: TouchControls
var thumb := Vector2.ZERO # what the stick says, whoever leads him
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
var _won := -1.0 # seconds since the last of them fell
var _lost := -1.0 # and since he did
var _lonely := 0.0 # seconds that none of them has been in the picture
var shades := preload("res://scripts/shades.gd").new() # the red shadows of his body in the rage
var _menu: Control
var _columns: Array = []
var page: ControlsPage # what does what, from Pause
var _heart := 0.0
var _beats := 0
var traffic: Traffic
var story: Story
var opening: Opening
var _rest := false
var skip := Skip.new() # how a scene is skipped
var told_stick := Vector2.ZERO # what the player asks, whoever listens (the opening does)
var told_run := false
var bike: Bike # his motorcycle, by the kerb where he begins


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	street = Street.new()
	add_child(street)
	street.build()
	place = street
	bike = Bike.new()
	add_child(bike)
	bike.setup()
	bike.park(Bike.PARK, Bike.PARK_YAW)
	hero = Hero.new()
	hero.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hero)
	hero.setup(null)
	hero.leap.place = street
	for p in DUMMIES:
		var d := Dummy.new()
		d.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(d)
		d.global_position = p
		d.rotation.y = randf_range(-0.5, 0.5)
		dummies.append(d)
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
	shades.setup(hero, cam)
	add_child(shades)
	cam.current = true
	hud = CanvasLayer.new()
	add_child(hud)
	bars = HealthBars.new()
	hud.add_child(bars)
	hero_hud = HeroHud.new()
	hero_hud.hero = hero
	hero_hud.cam = cam
	hud.add_child(hero_hud)
	gun_hud = GunHud.new()
	gun_hud.hero = hero
	hud.add_child(gun_hud)
	touch = TouchControls.new()
	hud.add_child(touch)
	touch.cam_pressed.connect(_next_cam)
	touch.pause_pressed.connect(_pause)
	for n in ["attack_down", "attack_up", "kick_down", "gun_down", "gun_up", "jump_down", "run_down", "run_up", "rage_down", "heal_down"]:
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
	toast.autowrap_mode = TextServer.AUTOWRAP_OFF
	var slip := StyleBoxFlat.new() # (a dark strip: the wall behind it is loud)
	slip.bg_color = Color(0.02, 0.012, 0.016, 0.74)
	slip.skew = Vector2(0.10, 0.0)
	slip.set_content_margin_all(7.0)
	slip.content_margin_left = 22.0
	slip.content_margin_right = 22.0
	toast.add_theme_stylebox_override("normal", slip)
	toast.visible = false
	hud.add_child(toast)
	_pause_menu()
	page = ControlsPage.new()
	page.main = self
	hud.add_child(page)
	page.closed.connect(_back_to_menu)
	fps = Label.new()
	fps.position = Vector2(20, 130)
	hud.add_child(fps)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(street, hero)
	traffic.honked.connect(func(at): sound.play("horn", at))
	traffic.braked.connect(func(at, hard): sound.play("brakes", at, lerpf(-6.0, 0.0, hard)))
	story = Story.new()
	add_child(story)
	story.setup(self)
	opening = Opening.new()
	add_child(opening)
	opening.setup(self)
	hud.add_child(skip)
	skip.done.connect(func(all): opening.skipped(all) if opening.on else story.skip())
	touch.skip_down.connect(skip.press)
	touch.skip_up.connect(skip.let_go)
	touch.tapped.connect(_other)
	touch.use_down.connect(opening.use)
	touch.use_down.connect(story.use)
	Settings.changed.connect(_layout)
	Input.joy_connection_changed.connect(func(_dev, there): if not there: hero.attack_clear()) # (nothing stays pressed)
	get_viewport().size_changed.connect(_layout)
	_layout()
	if stage != "dummies":
		_vampires()
		vampires = _men
	if stage == "street":
		_ladies()
	begin(stage)
	Progress.on = true
	if stage != "street":
		_say("ATTACK, KICK and GUN run on into each other" if Controls.by_touch() else Controls.fill("{attack}: sword (hold: heavy)    {kick+}: kick    {gun}: gun    {jump}: jump    {sprint}: run, tap to dash    {cam}: camera"), 5.0)
	effects.warm(cam.global_position - cam.global_basis.z * 3.0)
	var warm := vampires.duplicate()
	for v in warm: # (their fire is drawn once too)
		v._burn_from(0.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	for v in warm:
		if v.alive():
			v._wear(v.mat)
	if stage == "street" and Opening.wanted():
		opening.begin()
		_layout()
		await opening.warm()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.vsReady && window.vsReady()", true)


# ---------------------------------------------------------------- the fight
## Four men, made once, each in his own clothes, and the women when they are first asked for; pack.gd says whose turn it is.
func _vampires() -> void:
	if pack != null:
		return
	for i in WAVES.max():
		_men.append(_one("Man%d" % i, "man", i))
	pack = Pack.new()
	add_child(pack)
	pack.cam = cam
	pack.setup(place, hero, _men)
	for v in _men:
		v.pack = pack
		v.mind.pack = pack
	pack.learnt.connect(story._learnt)
	pack.woke.connect(func(v): sound.play("growl", v.global_position + Vector3.UP * 1.6, 1.0, 1.15 if v.kin == "man" else 1.45))
	pack.warned.connect(func(v):
		sound.play("hiss", v.global_position + Vector3.UP * 1.6, 5.0, 0.9)
		hero_hud.warn(v))


## None of the women is about (at the doorman, who is big in every sense), or they may be again.
func ladies_rest(yes: bool) -> void:
	if yes == _rest or yes and _women.any(func(v): return v.alive() or v.model.visible):
		return
	_rest = yes
	Characters.rest(_women, yes)


func _ladies() -> void:
	ladies_rest(false)
	while _women.size() < Characters.ALL.woman.wear.size():
		var v := _one("Woman%d" % _women.size(), "woman", _women.size())
		v.pack = pack
		v.mind.pack = pack
		_women.append(v)


func _one(n: String, who: String, look: int) -> Vampire:
	var v := Vampire.new()
	add_child(v)
	var wear: Dictionary = Characters.wear_of(who, look)
	v.setup(n, who, Vector3(0, 0, 8), PI, look, wear.get("health", Characters.ALL[who].get("health", HP)))
	v.hero = hero
	v.returns = false
	v.twice = wear.get("twice", 0.0)
	v.second = v.twice
	v.wary = wear.get("wary", 0.0)
	var high := 1.0 if who == "man" else 1.22 # (her voice)
	v.fell.connect(func(w): sound.play("hiss", w.global_position + Vector3.UP, 4.0, 0.8 * high))
	v.landed.connect(func(w):
		sound.play("fall", w.global_position)
		effects.puff(w.global_position + Vector3.UP * 0.08))
	v.ashes.connect(func(w):
		effects.burn(w, w.drawn_to)
		sound.play("burn", w.global_position))
	v.winding.connect(func(w, how): sound.play("hiss", w.global_position + Vector3.UP * 1.6, 6.0 if how == "bite" else 1.0, (0.95 if how == "bite" else 1.3) * high))
	v.lashed.connect(func(w, how): sound.play("swing_heavy" if how != "claw" else "swing", w.global_position + Vector3.UP * 1.3, 4.0, 0.9 * high))
	v.guarded.connect(func(w, at):
		sound.play("ricochet", at, -5.0, 1.35)
		effects.spark(at, (hero.global_position - w.global_position).normalized(), Vector3.UP))
	v.tore.connect(func(w):
		sound.play("hiss", w.global_position + Vector3.UP * 1.5, 8.0, 0.8 * high)
		sound.play("cloth", w.global_position + Vector3.UP, 4.0, 0.7)
		effects.puff(w.global_position + Vector3.UP * 0.1)
		_say("She is not done", 2.2))
	v.slipped.connect(func(w): sound.play("cloth", w.global_position + Vector3.UP, 5.0, 1.2))
	return v


## Which scene is on, for skip.gd; and as one of the story's begins or ends, the buttons that are there.
func watch() -> void:
	var now := "the opening" if opening.on else story.scene()
	var kind: int = skip.BOTH if opening.on else skip.HOLD if now != "" and story.skips() == "hold" else skip.TAP
	skip.quiet = opening.on and opening.part == "title"
	var was: String = skip.scene
	if not skip.watch(now, kind):
		return
	hud.move_child(skip, touch.get_index() - (1 if skip.get_index() < touch.get_index() else 0)) # (over the pictures' bars, under the thumb's buttons)
	if opening.on:
		return
	if now != "":
		touch.film(true)
		hero.attack_clear()
	elif was != "" and was != "the opening":
		touch.film(false)
	_layout()


func _no_scene() -> void:
	if skip.scene != "" and not opening.on:
		touch.film(false)
	skip.watch("")


## A tap beside the buttons.
func _other() -> void:
	if not opening.on or opening.film:
		skip.other()


## From the start: "street" (the story, from its first fight or another), "dummies", or "fight" with the first, second
## or third lot of vampires: the men, "woman" or "mixed".
## (`here`: from where he stands. "lair": from the very first picture, opening.gd)
func begin(what: String, first := 0, who := "men", here := false) -> void:
	_no_scene()
	opening.stop()
	if what != "street" or first != story.FIGHTS.size():
		ladies_rest(false)
	if what == "lair":
		begin("street")
		opening.begin("lair")
		_layout()
		opening.warm()
		return
	stage = what
	var hunt := what != "dummies"
	_lost = -1.0
	_won = -1.0
	story.stop()
	if pack != null:
		pack.wise = 0.0
		pack.mild = 1.0
	if what == "street":
		who = "street"
	if hunt:
		_vampires()
		crew = who
		if who != "men":
			_ladies()
		for v in _men + _women:
			v.leave()
		vampires = _men if who == "men" else [_women[0]] if who == "woman" else _men + _women.slice(1)
		pack.folk = vampires
	folk = vampires if hunt else dummies
	hero.folk = folk
	bars.folk = vampires
	for d in dummies:
		d.visible = not hunt
		d.collision_layer = 0 if hunt else 8
	for v in vampires:
		v.leave()
	if pack != null:
		pack.on = hunt
	hero_hud.visible = hunt
	if what == "street":
		story.begin(first, here)
	elif hunt:
		_again(first)
	else:
		hero.place(START, 0.0)
		cam.snap_behind(hero.heading)
	_layout()


## That lot once more, he whole and at his place.
func _again(n: int) -> void:
	hero.place(START, 0.0)
	hero.bandages = 2
	hero_hud.reset()
	cam.snap_behind(hero.heading)
	_lost = -1.0
	_come(n, 8.5)


## The next lot walks in ahead of him, `far` metres off, side by side.
func _come(n: int, far: float) -> void:
	wave = n
	var lot := _lot(n)
	var many := lot.size()
	_press_on(many, PRESS.get(crew, PRESS.get(many, PRESS[1])))
	var d := Vector3(sin(hero.heading), 0, cos(hero.heading))
	if absf(hero.global_position.z + d.z * far) > 34.0 or absf(hero.global_position.x + d.x * far) > 9.0: # (out of the street: down it, whichever way is longer)
		d = Vector3(0, 0, -signf(hero.global_position.z))
	for v in vampires:
		if not v in lot:
			v.leave()
	for i in many:
		var v = lot[i]
		var beside := 1.5 if many == 1 else (i - (many - 1) * 0.5) * 2.3 # (one alone: not hidden behind Dominic's back)
		var at: Vector3 = hero.global_position + d * (far + 1.1 * absf(i - (many - 1) * 0.5)) + d.cross(Vector3.UP) * beside
		at = place.fit(at)
		v.home = Vector3(at.x, Street.ground_y(at.x, at.z), at.z)
		v.home_yaw = atan2(-d.x, -d.z)
		v.reset()
	hero_hud.reset()


## Into another place: he and the pack know no other from then on, and what he leaves is away. (Who is to stand where in it
## is the business of whoever leads there.)
func go(to: Place) -> void:
	if to == place:
		return
	if to != street:
		ladies_rest(false)
	var was := place
	place = to
	hero.leap.place = to
	if pack != null:
		pack.go(to)
	was.leave()
	to.enter()


## How `many` go about it.
func _press_on(many: int, press: Array) -> void:
	_won = -1.0
	pack.reset()
	pack.most = press[0]
	pack.gap = press[1]
	pack.quick = press[2]
	pack.queue = crew == "men"
	pack.firm = 1.0 if many == 1 else 1.7
	pack.close = 1.0 if many == 1 else 0.86


func _who(k: String) -> Vampire:
	return (_men if k[0] == "m" else _women)[int(k.substr(1))]


## The next ones of the street, each at his own place, looking down it the way Dominic comes (story.gd).
func _line_up(who: Array, places: Array) -> void:
	var lot := who.map(_who)
	for v in vampires:
		if not v in lot:
			v.leave()
	vampires = lot
	pack.folk = lot
	folk = lot
	hero.folk = lot
	bars.folk = lot
	traffic.folk = lot
	_press_on(lot.size(), STREET[lot.size()])
	pack.on = true
	for i in lot.size():
		var at: Vector3 = pack.way.room_near(places[i])
		var to: Vector3 = Vector3(0, 0, at.z - 13.0) - at
		lot[i].home = Vector3(at.x, Street.ground_y(at.x, at.z), at.z)
		lot[i].home_yaw = atan2(to.x, to.z)
		lot[i].reset()
	hero_hud.reset()


## Those of the n-th lot, side by side as they come.
func _lot(n: int) -> Array:
	if crew == "men":
		return _men.slice(0, WAVES[n])
	return LOTS[crew][n].map(_who)


func _fight(delta: float) -> void:
	pack.tick(delta)
	if hero.dead():
		_lost = maxf(_lost, 0.0) + delta
		hero_hud.night = clampf((_lost - 0.9) / 0.8, 0.0, 1.0) * 0.62
		if _lost > DEAD_FOR:
			_say("They have him.   %s: again" % ("Tap" if Controls.by_touch() else "Any button"), 1.0)
	elif stage == "street":
		pass
	elif not vampires.any(func(v): return v.alive()):
		_won = maxf(_won, 0.0) + delta
		if _won > NEXT:
			var n: int = (wave + 1) % (WAVES.size() if crew == "men" else LOTS[crew].size())
			hero.health = hero.HEALTH
			hero.bandages = 2
			_come(n, 11.0)
			_say("She is back" if crew == "woman" else "%s of them" % ["One", "Two", "Three", "Four"][_lot(n).size() - 1], 1.8)


## On the title he has chosen: the game has the mouse and the thumbs again.
func chosen() -> void:
	touch.reset()
	_grab_mouse()
	_layout()


## The title goes away at any button; a scene does not (skip.gd); and when he lies dead, any button and the same fight begins anew.
func _input(e: InputEvent) -> void:
	if opening.on and e.is_pressed():
		sound.start()
	if opening.asks() and not get_tree().paused and e is InputEventJoypadButton and e.pressed and Controls.is_pause(e):
		opening.press_chosen()
		get_viewport().set_input_as_handled()
		return
	# (only on the title: Controls.press() uses a trigger's press up, and later it is to take his sword)
	if opening.on and opening.part == "title" and not opening.asks() and not get_tree().paused and (Controls.press(e) or e is InputEventJoypadButton and e.pressed and Controls.is_pause(e)): # (a pad's Start is any button there)
		if opening.pressed():
			touch.reset()
			_grab_mouse()
			_layout()
			get_viewport().set_input_as_handled()
			return
		if e is InputEventJoypadButton: # (too soon: but it does not open Pause either)
			get_viewport().set_input_as_handled()
			return
	if story.cutting() and not get_tree().paused and Settings.phone_mode and e is InputEventMouseButton and e.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled() # (a finger comes twice, as a mouse and then as itself: only itself counts)
		return
	if _lost < DEAD_FOR or get_tree().paused:
		return
	if Controls.press(e):
		touch.reset()
		_say("", 0.0)
		if stage == "street":
			_lost = -1.0
			story.again()
		else:
			_again(wave)
		get_viewport().set_input_as_handled()


## One dark sheet: on the left the way back and what can be set, on the right the other fights.
func _pause_menu() -> void:
	_menu = ColorRect.new()
	_menu.color = Color(0.02, 0.012, 0.018, 0.62)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.visible = false
	hud.add_child(_menu)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(mid)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", _box(Color(0.055, 0.045, 0.058), Color(0.62, 0.09, 0.09), 3, 26))
	mid.add_child(sheet)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 16)
	sheet.add_child(all)
	var title := Label.new()
	title.text = "Paused"
	title.add_theme_font_size_override("font_size", 34)
	all.add_child(title)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 34)
	all.add_child(two)
	var cols := [VBoxContainer.new(), VBoxContainer.new(), VBoxContainer.new()] # (the third in the second's place: the single fights)
	for c: VBoxContainer in cols:
		c.add_theme_constant_override("separation", 12)
		two.add_child(c)
	for k in [[0, "Go on", "", 0], [0, "Merrow Street, from the start", "street", 0], [0, "Controls", "controls", 0], [1, "From the lair", "lair", 0], [1, "The doorman", "street", 4], [1, "The club", "street", Story.CLUB], [1, "The cold room", "street", Story.COLD], [1, "Vesper", "street", Story.CELLAR], [1, "Single fights", "more", 0], [2, "Fight one vampire", "fight", 0], [2, "Fight a group", "fight", 1], [2, "The woman in red", "fight", 0, "woman"], [2, "Two men, two women", "fight", 0, "mixed"], [2, "Practice dummies", "dummies", 0], [2, "Back", "less", 0]]:
		var b := Button.new()
		b.text = k[1]
		b.custom_minimum_size = Vector2(410, 62)
		b.add_theme_font_size_override("font_size", 26)
		dress(b)
		b.pressed.connect(func():
			if k[2] == "controls":
				_menu.visible = false
				page.open()
				return
			if k[2] in ["more", "less"]:
				_single_fights(k[2] == "more")
				if not Controls.by_touch():
					_menu_button("Fight one vampire" if k[2] == "more" else "Single fights").grab_focus()
				return
			_pause()
			if k[2] != "":
				begin(k[2], k[3], k[4] if k.size() > 4 else "men"))
		cols[k[0]].add_child(b)
	_columns = cols
	_single_fights(false)
	_slider(cols[0], "Sound volume", 0.0, 1.0, Settings.sound_volume, func(v: float):
		Settings.street_volume = v * 0.875
		Settings.music_volume = v
		Settings.set_option("sound_volume", v))
	_slider(cols[0], "Look speed", 0.4, 2.2, Settings.look_speed, func(v: float): Settings.set_option("look_speed", v))


## On the right the parts of the story, or the single fights.
func _single_fights(yes: bool) -> void:
	_columns[1].visible = not yes
	_columns[2].visible = yes


func dress(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _box(Color(0.13, 0.11, 0.135), Color(0.30, 0.27, 0.31), 2, 8))
	b.add_theme_stylebox_override("hover", _box(Color(0.25, 0.07, 0.08), Color(0.75, 0.14, 0.13), 2, 8))
	b.add_theme_stylebox_override("pressed", _box(Color(0.45, 0.07, 0.07), Color(0.9, 0.3, 0.25), 2, 8))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color(0.88, 0.84, 0.80), 2, 8))


## From the page of the controls, to the button that led there.
func _back_to_menu() -> void:
	if get_tree().paused:
		_menu.visible = true
		if not Controls.by_touch():
			_menu_button("Controls").grab_focus()


func _menu_button(t: String) -> Button:
	return _menu.find_children("*", "Button", true, false).filter(func(b): return b.text == t)[0]


func _box(fill: Color, edge: Color, wide: int, room: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(wide)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(room)
	return s


func _slider(to: Control, what: String, least: float, most: float, is_: float, then: Callable) -> void:
	var name_ := Label.new()
	name_.add_theme_font_size_override("font_size", 24)
	to.add_child(name_)
	var s := HSlider.new()
	s.name = what.replace(" ", "")
	s.min_value = least
	s.max_value = most
	s.step = 0.05
	s.value = is_
	s.custom_minimum_size = Vector2(410, 50)
	var bar := _box(Color(0.28, 0.25, 0.29), Color(0, 0, 0, 0), 0, 5)
	s.add_theme_stylebox_override("slider", bar)
	s.add_theme_stylebox_override("grabber_area", _box(Color(0.70, 0.11, 0.10), Color(0, 0, 0, 0), 0, 5))
	s.add_theme_stylebox_override("grabber_area_highlight", _box(Color(0.80, 0.16, 0.14), Color(0, 0, 0, 0), 0, 5))
	var knob := GradientTexture2D.new() # (as big as a thumb)
	knob.width = 42
	knob.height = 42
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1.0, 0.5)
	knob.gradient = Gradient.new()
	knob.gradient.offsets = PackedFloat32Array([0.0, 0.88, 0.96])
	knob.gradient.colors = PackedColorArray([Color(0.90, 0.86, 0.82), Color(0.90, 0.86, 0.82), Color(0.90, 0.86, 0.82, 0.0)])
	for n in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(n, knob)
	to.add_child(s)
	var say := func(v: float): name_.text = "%s: %d %%" % [what, roundi(v * 100.0)]
	say.call(is_)
	s.value_changed.connect(func(v: float):
		say.call(v)
		then.call(v))


## He is struck.
func _hurt(damage: float, from: Vector3, how: String) -> void:
	var to := (from - hero.global_position) * Vector3(1, 0, 1)
	hero_hud.hit(from, damage)
	effects.hit(hero.global_position + Vector3.UP * (1.5 if how == "bite" else 1.25) + to.normalized() * (-0.12 if how == "bite" else 0.15), to.normalized().cross(Vector3.UP), to.normalized(), damage > 14.0)
	cam.knock(-to.normalized(), clampf(damage / 16.0, 0.3, 1.5))
	sound.play("flesh", null, 0.0 if how == "bite" else 4.0, 0.95)
	if damage > 13.0:
		sound.play("fall", null, 0.0, 1.1)


# ---------------------------------------------------------------- what is heard and seen of it
func _heard() -> void:
	hero.hurt.connect(_hurt)
	hero.grabbed.connect(func(who): if who in vampires: sound.play("hiss", who.global_position + Vector3.UP * 1.5, 6.0, 0.8))
	hero.freed.connect(func(who): sound.play("flesh", who.global_position + Vector3.UP, 2.0, 0.8))
	hero.bound.connect(func(): sound.play("cloth", null, 2.0, 0.85))
	hero.died.connect(func(): sound.play("fall", null, 4.0, 0.8))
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
	hero.rage.broke.connect(func():
		sound.play("breath", null, 2.0)
		sound.play("roar", null, -2.0)
		_heart = 0.9)
	hero.rage.over.connect(func():
		sound.play("breath_out")
		hero.spent())
	hero.not_yet.connect(func():
		sound.play("heart", null, -3.0, 0.62)
		touch.refused = 0.3)


func _struck(who, point: Vector3, along: Vector3, swing: Dictionary) -> void:
	if who in folk:
		cam.heed(who, true)
	var back: Vector3 = ((hero.global_position - who.global_position) * Vector3(1, 0, 1)).normalized()
	if who.get("shrugged"): # (the doorman: it did nothing, door_fight.gd shows it)
		cam.knock(-along, swing.kick * 0.8)
		return
	effects.hit(point, along, back, swing.heavy or swing.has("limb"))
	cam.knock(-back if swing.has("limb") else along, swing.kick)
	hero.rage.spill(point, swing.damage)
	sound.play("flesh", point, 2.0 if swing.heavy else 0.0, 0.72 if swing.has("limb") else 1.0)
	if not swing.has("limb"):
		sound.play("cut", point, 1.0 if swing.heavy else -3.0)
	if who in vampires and who.alive() and (swing.heavy or swing.has("limb") or randf() < 0.35):
		sound.play("hiss", point, 2.0 if swing.heavy else -2.0, 1.05)


func _shot(from: Vector3, to: Vector3, who: Node, _zone: String, normal: Vector3) -> void:
	var g: Transform3D = hero.pistol.gun.global_transform
	var d := (to - from).normalized()
	effects.shot(from, d, to)
	effects.throw(hero.pistol.case_mesh, hero.pistol.mat, Transform3D(g.basis, g * hero.pistol.PORT), (g.basis.x * -1.0 + Vector3.UP * 1.5 + g.basis.z * -0.3).normalized() * randf_range(1.7, 2.4), 1.6)
	sound.play("shot")
	if pack != null:
		pack.noise(from, pack.SHOT_HEARD)
	cam.knock(Vector3.UP * 0.9 + g.basis.x * randf_range(-0.3, 0.3), 0.75)
	if who != null and who.get("shrugged"):
		pass
	elif who != null:
		if who in folk:
			cam.heed(who, true)
		effects.hit(to, d * 0.7, -d, false)
		sound.play("flesh", to, 2.0, 1.1)
		if who in vampires:
			sound.play("silver", to)
			sound.play("hiss", to, 3.0 if _zone == "head" else 0.0, 1.05)
	elif normal != Vector3.ZERO:
		effects.spark(to, normal, d)
		sound.play("ricochet", to, 0.0, randf_range(0.85, 1.15))


func _layout() -> void:
	var m: Vector4 = Settings.safe_margins()
	touch.margins = m
	touch.visible = Settings.phone_mode and not get_tree().paused and not story.ended and not story.dark() and opening.part != "title"
	_put_toast()
	hero_hud.margins = m
	hero_hud.phone = Settings.phone_mode
	touch.queue_redraw()
	gun_hud.margins = m
	gun_hud.phone = Settings.phone_mode
	fps.visible = Settings.show_fps


func _say(s: String, secs: float) -> void:
	toast.text = s
	_toast_t = secs
	toast.visible = s != ""
	_put_toast()


## Where the line stands: at the top, clear of what he has left; against the doorman (he is tall, his head is there)
## at the bottom, between the stick and the buttons, in two lines if it must.
func _put_toast() -> void:
	var low: bool = story != null and story.low_lines()
	var font := toast.get_theme_font("font")
	var room := (820.0 if Settings.phone_mode else 1000.0) if low else hud.get_viewport().get_visible_rect().size.x - 380.0
	var big := 30
	if not low and font.get_string_size(toast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > room:
		big = 24
	toast.add_theme_font_size_override("font_size", big)
	var wide := font.get_string_size(toast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + 46.0
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if low and wide > room else TextServer.AUTOWRAP_OFF
	toast.custom_minimum_size.x = 0.0 if wide <= room or not low else minf(wide * 0.5 + 90.0, room)
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM if low else Control.PRESET_CENTER_TOP)
	toast.grow_vertical = Control.GROW_DIRECTION_BEGIN if low else Control.GROW_DIRECTION_END
	var aside := -82.0 if low and Settings.phone_mode else 0.0 # (the middle between the thumbs)
	toast.offset_left = aside
	toast.offset_right = aside
	if low:
		toast.offset_top = -30.0 - touch.margins.w
		toast.offset_bottom = toast.offset_top
	else:
		toast.offset_top = 34.0 if stage == "dummies" else 100.0
		toast.offset_bottom = toast.offset_top
	toast.reset_size()


func toast_busy() -> bool:
	return _toast_t > 0.0 and toast.text != ""


func _next_cam() -> void:
	_say("Camera: %s" % cam.next_view(), 1.6)


## Pause stops everything, and Pause again goes on; or something else is chosen.
func _pause() -> void:
	var on := not get_tree().paused
	get_tree().paused = on
	skip.forget()
	touch.reset()
	hero.stick = Vector2.ZERO
	hero.attack_clear()
	_locked = false
	_menu.visible = on
	_single_fights(false)
	page.shut()
	if on:
		hud.move_child(_menu, -1)
		if not Controls.by_touch():
			_menu_button("Go on").grab_focus()
	_layout()
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_say("", 0.0)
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
	var does: Array = Controls.read(e)
	if does.any(func(q): return q[0] == "pause" and q[1]):
		_pause()
		return
	if get_tree().paused:
		if e is InputEventMouseButton and e.pressed:
			_pause()
		elif _menu.visible and get_viewport().gui_get_focus_owner() == null and ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"].any(func(a): return e.is_action_pressed(a)):
			_menu_button("Go on").grab_focus() # (it was opened with a thumb)
		return
	if story.ended:
		return
	if story.cutting():
		watch()
		if does.any(func(q): return q[0] == "cam" and q[1]):
			skip.press()
		elif does.any(func(q): return q[0] == "cam"):
			skip.let_go()
		elif does.any(func(q): return q[1]) or Controls.press(e):
			skip.other()
		return
	if e.is_echo():
		return
	if opening.asks():
		if get_viewport().gui_get_focus_owner() == null and ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"].any(func(a): return e.is_action_pressed(a)):
			opening.first_choice()
		return
	if not Settings.phone_mode and e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_grab_mouse()
	for q in does:
		if opening.on:
			opening.does(q[0], q[1])
			if q[1] and q[0] != "cam":
				_other()
		else:
			_does(q[0], q[1], q[2])
	if e is InputEventMouseMotion and not Settings.phone_mode and _quiet <= 0.0 and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask != 0):
		_look((e.relative as Vector2).limit_length(160.0) * MOUSE_LOOK)


## A move begins, or its button is let go. `place`: which of the move's buttons it was (controls.gd).
func _does(move: String, down: bool, place: int) -> void:
	match [move, down]:
		["cam", true]:
			_next_cam()
		["attack", true]:
			hero.attack_down()
		["attack", false]:
			hero.attack_up()
		["kick", true]:
			if hero.aiming and Controls.last == "pad" and place == 1:
				hero.attack_down() # (LT held, RB fires)
			else:
				hero.kick_down()
		["gun", true]:
			hero.gun_down()
		["gun", false]:
			hero.gun_up()
		["jump", true]:
			hero.jump_down()
		["sprint", true]:
			hero.run_down()
		["sprint", false]:
			hero.run_up()
		["rage", true]:
			hero.rage_down()
		["heal", true]:
			hero.heal_down()
		["reload", true]:
			hero.reload_down()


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
	for v in folk:
		var s: Array = v.shot_by(from, end)
		if not s.is_empty() and from.distance_to(s[0]) > cam.arm * 0.7:
			end = s[0]
			gun_hud.on_someone = true
	hero.aim_at = end


## Whom the camera must show: the one he cuts at, or who is about to strike him, or else the nearest; and it comes round
## for whoever is out of the picture and matters.
func _whom(delta: float) -> void:
	if stage == "dummies":
		cam.near_folk = []
		cam.at_who = hero.target if hero.attacking() else null
		_lonely = 0.0
		return
	var close: Array = folk.filter(func(v): return v.alive() and not v.apart and v.global_position.distance_to(hero.global_position) < 4.5 and (v.mind.awake or v == hero.target))
	cam.near_folk = close
	var was: Node3D = cam.at_who
	var best: Node3D = null
	var least := 3.6
	for v in close:
		var d: float = v.global_position.distance_to(hero.global_position)
		if v == hero.target and hero.attacking():
			d -= 3.0
		elif v.state in [v.ATTACK, v.BITE]:
			d -= 1.2
		if v == was:
			d -= 0.5
		if d < least:
			least = d
			best = v
	cam.at_who = best
	for v in close:
		if v.state in [v.ATTACK, v.BITE] and not v == hero.held_by:
			cam.heed(v, true)
	_lonely = 0.0 if not hunting_near() or folk.any(func(v): return v.alive() and v.mind.awake and cam.shows(v)) else _lonely + delta
	if _lonely > 0.5: # (they are all behind him)
		var l: Array = folk.filter(func(v): return v.alive() and v.mind.awake)
		l.sort_custom(func(a, b): return a.global_position.distance_squared_to(hero.global_position) < b.global_position.distance_squared_to(hero.global_position))
		cam.heed(l[0], false)


func hunting_near() -> bool:
	return folk.any(func(v): return v.alive() and v.mind.awake and v.global_position.distance_to(hero.global_position) < 22.0)


func _process(delta: float) -> void:
	place.tick(delta, hero)
	traffic.clear_for(hero.global_position + Vector3.UP * 1.05)
	delta = minf(delta, 0.05)
	_toast_t -= delta
	_quiet -= delta
	toast.modulate.a = move_toward(toast.modulate.a, 1.0 if _toast_t > 0.0 else 0.0, delta * 3.0)
	if Settings.show_fps:
		fps.text = "%d fps" % Engine.get_frames_per_second()
	if get_tree().paused:
		return
	skip.tick(get_process_delta_time() / maxf(Engine.time_scale, 0.05))
	if opening.on:
		_open(delta)
		watch()
		return
	opening.after(delta)
	if stage != "dummies":
		_fight(delta)
		story.tick(delta)
		watch()
		touch.bandages = hero.bandages
		touch.hurt = hero.health < hero.HEALTH
	else:
		touch.bandages = -1
	var r: Rage = hero.rage
	var fury := snappedf(r.look, 0.01)
	if fury != _fury:
		_fury = fury
		RenderingServer.global_shader_parameter_set("fury", fury)
	touch.rage = clampf(r.left / r.LASTS[1 if r.human else 0], 0.0, 1.0) if r.on() else (1.0 if r.breaking() else r.anger)
	touch.raging = r.on() or r.breaking()
	Engine.time_scale = r.slow()
	sound.muffle(smoothstep(0.1, 1.0, r.look))
	var hunt := 0 if stage == "dummies" or hero.dead() or story.ended or story.cutting() else pack.hunting().size()
	sound.beat = story.vesper.beat() if story.vesper.on() else 0.0 if hunt == 0 or story.club.on() or story.cold.on() else 0.75 if hunt == 1 else 1.0
	if r.on() and not hero.dead(): # his heart, and every fifth beat his breath
		_heart -= delta
		if _heart <= 0.0:
			_heart = 0.62
			_beats += 1
			sound.play("heart", null, 1.0, 1.1)
			if _beats % 5 == 0:
				sound.play("breath", null, -3.0, 0.95)
	var s: Vector2 = Controls.walk()
	if Settings.phone_mode:
		if touch.stick.length() > s.length():
			s = touch.stick
		var l := touch.take_look() * TOUCH_LOOK
		if l != Vector2.ZERO:
			_look(l)
	var turn: Vector2 = Controls.look()
	if turn != Vector2.ZERO:
		_look(turn * turn.length() * PAD_LOOK * delta)
	thumb = s
	if story.ended or story.cutting():
		s = Vector2.ZERO
	elif story.cold.led != null: # (he steps up to the switch by himself)
		s = story.cold.led
	elif story.vesper.led != null:
		s = story.vesper.led
	hero.stick = s
	hero.sprint = (Controls.runs() or touch.run_on) and s.length() > 0.1
	hero.cam_yaw = cam.yaw
	var near := false
	for v in folk:
		near = near or v.alive() and v.global_position.distance_to(hero.global_position) < CLOSE_BY
	cam.fight = near or hero.attacking()
	_whom(delta)
	var now: Dictionary = hero.Swings.ALL[hero.swing] if hero.state == hero.SWING and hero.swing_r < 0.75 else {}
	cam.round_to = 0.7 if r.breaking() else now.get("round", story.door.round_())
	cam.dip_to = -0.30 if hero.dead() else now.get("dip", story.door.dip()) # (down to where he lies)
	cam.back_to = [story.door.back(), story.club.back(), story.cold.back(), story.vesper.back()].max()
	cam.fury = r.look
	cam.update_view(delta)
	shades.tick(delta, folk)
	place.open_up(cam.inside)
	_aim()
	if traffic.many > 0:
		var near_ones := traffic.out().map(func(c): return [Vector3(c.x, 0.5, c.z), c.v])
		near_ones.sort_custom(func(a, b): return a[0].distance_squared_to(hero.global_position) < b[0].distance_squared_to(hero.global_position))
		sound.roll(near_ones)
	else:
		sound.roll([])
	_free_mouse()
	_under_them()


## The opening has the stage: it is told what the player does, and has its own cameras.
func _open(delta: float) -> void:
	told_stick = Controls.walk()
	told_run = Controls.runs()
	if Settings.phone_mode:
		if touch.stick.length() > told_stick.length():
			told_stick = touch.stick
		told_run = told_run or touch.run_on
		var l := touch.take_look() * TOUCH_LOOK
		if l != Vector2.ZERO:
			_look(l)
	var turn: Vector2 = Controls.look()
	if turn != Vector2.ZERO:
		_look(turn * turn.length() * PAD_LOOK * delta)
	sound.beat = 0.0
	sound.roll([])
	opening.tick(delta)
	_free_mouse()
	_under_them()


func _free_mouse() -> void:
	if not Settings.phone_mode and not story.ended: # (the browser's own Esc frees the mouse without a key event: that is Pause)
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_locked = true
		elif _locked:
			_pause()


## The dark under everybody's feet.
func _under_them() -> void:
	var p := hero.global_position
	var l := [Vector4(p.x, Street.ground_y(p.x, p.z), p.z, clampf(1.0 - (p.y - Street.ground_y(p.x, p.z)) * 0.8, 0.25, 1.0))]
	for v in folk.filter(func(o): return o.visible and (not o in vampires or o.model.visible)):
		var q: Vector3 = v.global_position
		l.append(Vector4(q.x, q.y, q.z, 0.7 if v.alive() and not v.lying() else 0.0))
	l.resize(5)
	for i in 5:
		l[i] = l[i] if l[i] != null else Vector4.ZERO
	place.ground.set_shader_parameter("folk", l)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
