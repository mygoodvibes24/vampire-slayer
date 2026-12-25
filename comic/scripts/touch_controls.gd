extends Control
## Phone controls, drawn here and read straight from the touches (each finger is followed by its index,
## so moving, looking and pressing work together): a floating stick on the left half (tilt a little to
## walk, all the way to run), drag on the right half to look, and ATTACK, KICK, RUN, CAM and Pause buttons.
## A finger that goes down on ATTACK or KICK can also slide to look while it is there. On GUN that is the point of
## it: hold it and slide to aim, let go to fire, the other thumb still walking him about.
##
## RUN held runs; tapped it is a dash (hero.gd tells them apart).
##
## THUMB holds the place of every button, ATTACK in the middle and the rest round it. GUN is by the
## thumb and CAM at the top by Pause: the owner's choice after playing it (Dec 23).

signal cam_pressed
signal skip_down # (in the opening it is where CAM is elsewhere)
signal skip_up
signal pause_pressed
signal attack_down
signal attack_up
signal kick_down
signal gun_down
signal gun_up
signal jump_down
signal run_down
signal run_up
signal heal_down
signal use_down
signal rage_down
signal tapped # a finger went down anywhere but on a button

const STICK_R := 92.0
const DEAD := 0.10
## name -> [from the right edge, from the bottom edge, radius, word on it]
const THUMB := {
	"attack": [196.0, 196.0, 84.0, "ATTACK"],
	"kick": [362.0, 104.0, 68.0, "KICK"],
	"run": [84.0, 76.0, 66.0, "RUN"],
	"jump": [74.0, 322.0, 62.0, "JUMP"],
	"rage": [204.0, 412.0, 56.0, "RAGE"], # (over ATTACK, a thumb's breadth from everything)
	"gun": [334.0, 304.0, 62.0, "GUN"],
}
const USE := [468.0, 330.0, 56.0] # only there while something is in reach; clear of all the others
const SHOWN := ["attack", "kick", "gun", "run", "jump", "rage"]
const RUN_ON := 0.7 # seconds he runs on after RUN is let go, so that the same thumb can get to JUMP or ATTACK
const SLIDE := {"attack": 34.0, "kick": 34.0, "gun": 9.0} # a finger that went down on one looks once it has moved this far

var stick := Vector2.ZERO # x right, y forward
var look_rel := Vector2.ZERO # collected since the last take_look()
var run_on := false # RUN is held, or was a moment ago
var margins := Vector4.ZERO
var bandages := -1 # how many he has, or -1: nobody hurts him here and there is no button
var hurt := false # and one would help
var use := "": # what he could do with his hands here ("Read"), or nothing
	set(v):
		if v != use:
			use = v
			queue_redraw()
var rage := 0.0: # how full he is of it (main.gd, rage.gd); while he rages, how much is left
	set(v):
		if absf(v - rage) > 0.004 or (v == 1.0) != (rage == 1.0):
			rage = v
			queue_redraw()
var raging := false:
	set(v):
		if v != raging:
			raging = v
			queue_redraw()
var only: Array = [] # in a scene: just these buttons (and USE), "skip" among them; empty: all of them
var words := {} # and what is written on them there
var sticks := true
var refused := 0.0 # seconds: it was pressed too soon
var show_me := "": # the button (or "stick", "look") a prompt is about: a ring beats round it
	set(v):
		if v != show_me:
			show_me = v
			queue_redraw()
var _stick_id := -1
var _stick_at := Vector2.ZERO
var _stick_now := Vector2.ZERO
var _look_id := -1
var _look_at := Vector2.ZERO
var _attack_id := -1
var _on := {} # finger on ATTACK, KICK or GUN -> where it went down
var _gun_id := -1
var _run_id := -1
var _run_left := 0.0
var _run_held := 0.0
var _slide := {} # and how far it must slide to look
var _held := {} # touch index -> button name
var _font: Font


func _init() -> void:
	name = "TouchControls"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_make_shapes()


func buttons() -> Dictionary:
	var s := size
	var r := s.x - margins.z
	var b := s.y - margins.w
	var all := {"cam": [Vector2(r - 202, 74 + margins.y), 50.0, "CAM"], "pause": [Vector2(r - 78, 74 + margins.y), 50.0, ""]}
	if bandages >= 0:
		all["heal"] = [Vector2(margins.x + 78, 74 + margins.y), 50.0, ""]
	for n in SHOWN:
		all[n] = [Vector2(r - THUMB[n][0], b - THUMB[n][1]), THUMB[n][2], THUMB[n][3]]
	if use != "":
		all["use"] = [Vector2(r - USE[0], b - USE[1]), USE[2], "USE"]
	if not only.is_empty():
		all["skip"] = [all.cam[0], all.cam[1], "SKIP"]
		for n in all.keys():
			if n != "use" and not n in only:
				all.erase(n)
			elif words.has(n):
				all[n][2] = words[n]
	return all


## A scene is on: SKIP and Pause, and nothing else. The thumb on the stick stays where it is and walks on afterwards;
## what else is down was meant for the fight.
func film(yes: bool) -> void:
	only = ["skip", "pause"] if yes else []
	words = {}
	sticks = not yes
	if yes:
		use = ""
		show_me = ""
		var keep := [_stick_id, _stick_at, _stick_now, stick]
		reset()
		_stick_id = keep[0]
		_stick_at = keep[1]
		_stick_now = keep[2]
		stick = keep[3]
	queue_redraw()


func reset() -> void:
	_stick_id = -1
	_look_id = -1
	_attack_id = -1
	_gun_id = -1
	_run_id = -1
	_run_left = 0.0
	_on.clear()
	_held.clear()
	stick = Vector2.ZERO
	look_rel = Vector2.ZERO
	run_on = false
	queue_redraw()


func _process(delta: float) -> void:
	if show_me != "" or rage >= 1.0 or refused > 0.0:
		refused = maxf(refused - delta, 0.0)
		queue_redraw()
	if _run_id >= 0:
		_run_held += delta
	elif _run_left > 0.0:
		_run_left -= delta
		if _run_left <= 0.0:
			run_on = false
			queue_redraw()


func take_look() -> Vector2:
	var l := look_rel
	look_rel = Vector2.ZERO
	return l


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		var p: Vector2 = e.position
		if e.pressed:
			_down(e.index, p)
		else:
			_up(e.index)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		if e.index == _stick_id:
			_stick_now = e.position
			var d := _stick_now - _stick_at
			if d.length() > STICK_R * 1.25: # the base follows a long push
				_stick_at = _stick_now - d.normalized() * STICK_R * 1.25
				d = _stick_now - _stick_at
			var v := d / STICK_R
			stick = Vector2(v.x, -v.y).limit_length(1.0) if v.length() > DEAD else Vector2.ZERO
		elif e.index == _look_id or (_on.has(e.index) and _look_id < 0 and e.position.distance_to(_on[e.index]) > _slide.get(e.index, 34.0)):
			if e.index != _look_id: # slid off the button: this finger looks from here on
				_look_id = e.index
				_look_at = e.position
			look_rel += e.position - _look_at
			_look_at = e.position
		get_viewport().set_input_as_handled()
		queue_redraw()


func _down(id: int, p: Vector2) -> void:
	var all := buttons()
	var n := ""
	var near := 16.0 # a little beyond the ring still counts; between two rings the nearer one wins
	for k in all:
		var d: float = p.distance_to(all[k][0]) - all[k][1]
		if d < near:
			near = d
			n = k
	if n != "":
		if n != "attack" or _attack_id < 0:
			_held[id] = n
		_slide[id] = SLIDE.get(n, 34.0)
		match n:
			"attack":
				if _attack_id < 0:
					_attack_id = id
					_on[id] = p
					attack_down.emit()
			"kick":
				_on[id] = p
				kick_down.emit()
			"gun":
				if _gun_id < 0:
					_gun_id = id
					_on[id] = p
					gun_down.emit()
			"run":
				if _run_id < 0:
					_run_id = id
					_run_held = 0.0
					_on[id] = p
					run_on = true
					run_down.emit()
			"jump":
				_on[id] = p
				jump_down.emit()
			"rage":
				_on[id] = p
				rage_down.emit()
			"use":
				use_down.emit()
			"heal":
				heal_down.emit()
			"cam":
				cam_pressed.emit()
			"skip":
				skip_down.emit()
			"pause":
				pause_pressed.emit()
		queue_redraw()
		return
	tapped.emit()
	if not sticks:
		return
	if p.x < size.x * 0.45:
		if _stick_id < 0:
			_stick_id = id
			_stick_at = p
			_stick_now = p
	elif _look_id < 0:
		_look_id = id
		_look_at = p
	queue_redraw()


func _up(id: int) -> void:
	if _held.get(id, "") == "skip":
		skip_up.emit()
	_held.erase(id)
	_on.erase(id)
	if id == _attack_id:
		_attack_id = -1
		attack_up.emit()
	if id == _gun_id:
		_gun_id = -1
		gun_up.emit()
	if id == _run_id:
		_run_id = -1
		_run_left = RUN_ON if _run_held > 0.25 else 0.01
		run_up.emit()
	if id == _stick_id:
		_stick_id = -1
		stick = Vector2.ZERO
	if id == _look_id:
		_look_id = -1
	queue_redraw()


const SHAPES := 256 # pixels: a disc, and beside it a ring for every size of button

var _shapes: ImageTexture


## A disc and five rings in one picture (each ring as thin on the screen as on the others).
func _make_shapes() -> void:
	var radii := RINGS
	var im := Image.create(SHAPES * (radii.size() + 1), SHAPES, false, Image.FORMAT_LA8)
	im.fill(Color(1, 1, 1, 0))
	var half := SHAPES * 0.5
	for i in radii.size() + 1:
		var px: float = half / (1.0 if i == 0 else radii[i - 1] + 3.0) # pixels to a unit
		for y in SHAPES:
			for x in SHAPES:
				var d := Vector2(x + 0.5 - half, y + 0.5 - half).length()
				var c: float
				if i == 0:
					c = clampf(half - 2.0 - d, 0.0, 1.0)
				else:
					c = clampf((1.75 - absf(d / px - radii[i - 1])) / maxf(1.0, 1.0 / px), 0.0, 1.0)
				if c > 0.0:
					im.set_pixel(SHAPES * i + x, y, Color(1, 1, 1, c))
	im.generate_mipmaps()
	_shapes = ImageTexture.create_from_image(im)


const RINGS := [50.0, 62.0, 68.0, 84.0, 92.0]


func _disc(at: Vector2, r: float, col: Color) -> void:
	var k := r * SHAPES / (SHAPES - 4.0)
	draw_texture_rect_region(_shapes, Rect2(at - Vector2(k, k), Vector2(k, k) * 2.0), Rect2(0, 0, SHAPES, SHAPES), col)


func _ring(at: Vector2, r: float, col: Color) -> void:
	var i := 0
	for q in RINGS.size():
		if absf(RINGS[q] - r) < absf(RINGS[i] - r):
			i = q
	var k: float = r * (RINGS[i] + 3.0) / RINGS[i]
	draw_texture_rect_region(_shapes, Rect2(at - Vector2(k, k), Vector2(k, k) * 2.0), Rect2(SHAPES * (i + 1), 0, SHAPES, SHAPES), col)


## RAGE: dim, with the blood rising in it; full it is alive, and beats slowly.
func _blood(b: Array) -> void:
	var full := rage >= 1.0 or raging
	var beat := pow(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0042), 3.0) if full else 0.0
	var r: float = b[1]
	var at: Vector2 = b[0]
	if refused > 0.0:
		at.x += sin(refused * 60.0) * 9.0 * refused
	_disc(at, r, Color(0, 0, 0, 0.36))
	if rage > 0.01: # (the lower part of the same disc)
		var k := r * SHAPES / (SHAPES - 4.0)
		var up := clampf(rage, 0.0, 1.0)
		draw_texture_rect_region(_shapes, Rect2(at.x - k, at.y + k - 2.0 * k * up, 2.0 * k, 2.0 * k * up), Rect2(0, SHAPES * (1.0 - up), SHAPES, SHAPES * up), Color(0.62 + 0.28 * beat, 0.03, 0.02, 0.62 + 0.25 * beat) if full else Color(0.42, 0.02, 0.02, 0.50))
	_ring(at, r + 5.0 * beat, Color(1.0, 0.34, 0.24, 0.70 + 0.30 * beat) if full else Color(0.93, 0.91, 0.86, 0.24))


func _draw() -> void:
	var white := Color(0.93, 0.91, 0.86)
	var at := _stick_at
	var knob := _stick_now
	var a := 0.55
	if _stick_id < 0:
		at = Vector2(180 + margins.x, size.y - 170 - margins.w)
		knob = at
		a = 0.26
	if sticks:
		_disc(at, STICK_R, Color(0, 0, 0, a * 0.35))
		_ring(at, STICK_R, Color(white, a * 0.8))
		_disc(at + (knob - at).limit_length(STICK_R), 38, Color(white, a * 0.75))
	var all := buttons()
	for n in all: # (the round shapes first, all from one picture, then the words: a few draw calls for the lot)
		var b: Array = all[n]
		if n == "rage":
			_blood(b)
			continue
		var on: bool = n in _held.values() or (n == "run" and run_on)
		_disc(b[0], b[1], Color(0.45, 0.04, 0.04, 0.75) if on else (Color(0.16, 0.02, 0.02, 0.45) if n == "attack" else Color(0.30, 0.20, 0.06, 0.62) if n == "use" else Color(0, 0, 0, 0.36)))
		_ring(b[0], b[1] + 3.0, Color(0, 0, 0, 0.55)) # (a dark edge: a bright wall may stand behind it)
		_ring(b[0], b[1], Color(white, 0.75 if on else 0.55))
	if show_me != "":
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
		var glow := Color(1.0, 0.80, 0.50, 0.35 + 0.55 * beat)
		if show_me == "stick":
			draw_arc(at, STICK_R + 10.0 + 6.0 * beat, 0, TAU, 48, glow, 5.0, true)
		elif show_me == "look":
			var c := Vector2(size.x * 0.68, size.y * 0.42)
			var to := Vector2(46.0 * sin(Time.get_ticks_msec() * 0.0022), 0)
			draw_arc(c + to, 30.0, 0, TAU, 32, glow, 4.0, true)
			for s in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([c + Vector2(s * 92, -14), c + Vector2(s * 108, 0), c + Vector2(s * 92, 14)]), glow, 4.0, true)
		elif buttons().has(show_me):
			var q: Array = buttons()[show_me]
			draw_arc(q[0], q[1] + 9.0 + 6.0 * beat, 0, TAU, 48, glow, 5.0, true)
	for n in all:
		var b: Array = all[n]
		if n == "heal": # a bandage, bright when he needs one
			var much := 0.95 if hurt and bandages > 0 else 0.35
			draw_rect(Rect2(b[0] + Vector2(-24, -12), Vector2(48, 24)), Color(white, much))
			draw_rect(Rect2(b[0] + Vector2(-4, -9), Vector2(8, 18)), Color(0.62, 0.05, 0.04, much))
			draw_rect(Rect2(b[0] + Vector2(-9, -4), Vector2(18, 8)), Color(0.62, 0.05, 0.04, much))
		elif n == "pause":
			for x in [-10.0, 10.0]:
				draw_rect(Rect2(b[0] + Vector2(x - 4.5, -16), Vector2(9, 32)), Color(white, 0.9))
		else:
			var fs := 23 if n in ["cam", "skip"] else 26
			var w := _font.get_string_size(b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string_outline(_font, b[0] + Vector2(-w * 0.5, fs * 0.36), b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.6 if n != "rage" or rage >= 1.0 or raging else 0.3))
			draw_string(_font, b[0] + Vector2(-w * 0.5, fs * 0.36), b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(white, 0.95 if n != "rage" or rage >= 1.0 or raging else 0.42))
