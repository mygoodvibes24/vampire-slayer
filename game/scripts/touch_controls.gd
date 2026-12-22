extends Control
## Phone controls, drawn here and read straight from the touches (each finger is followed by its index,
## so moving, looking and pressing work together): a floating stick on the left half (tilt a little to
## walk, all the way to run), drag on the right half to look, and ATTACK, KICK, RUN, CAM and Pause buttons.
## A finger that goes down on ATTACK or KICK can also slide to look while it is there. On GUN that is the point of
## it: hold it and slide to aim, let go to fire, the other thumb still walking him about.
##
## RUN held runs; tapped it is a dash (hero.gd tells them apart).
##
## THUMB holds the place of every button, ATTACK in the middle and the rest round it.

signal cam_pressed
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
signal tapped # a finger went down anywhere but on a button

const STICK_R := 92.0
const DEAD := 0.10
## name -> [from the right edge, from the bottom edge, radius, word on it]
const THUMB := {
	"attack": [196.0, 196.0, 84.0, "ATTACK"],
	"kick": [362.0, 104.0, 68.0, "KICK"],
	"run": [84.0, 76.0, 66.0, "RUN"],
	"jump": [74.0, 322.0, 62.0, "JUMP"],
	"gun": [334.0, 304.0, 62.0, "GUN"],
}
const SHOWN := ["attack", "kick", "gun", "run", "jump"]
const RUN_ON := 0.7 # seconds he runs on after RUN is let go, so that the same thumb can get to JUMP or ATTACK
const SLIDE := {"attack": 34.0, "kick": 34.0, "gun": 9.0} # a finger that went down on one looks once it has moved this far

var stick := Vector2.ZERO # x right, y forward
var look_rel := Vector2.ZERO # collected since the last take_look()
var run_on := false # RUN is held, or was a moment ago
var margins := Vector4.ZERO
var bandages := -1 # how many he has, or -1: nobody hurts him here and there is no button
var hurt := false # and one would help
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


func buttons() -> Dictionary:
	var s := size
	var r := s.x - margins.z
	var b := s.y - margins.w
	var all := {"cam": [Vector2(r - 210, 74 + margins.y), 50.0, "CAM"], "pause": [Vector2(r - 78, 74 + margins.y), 50.0, ""]}
	if bandages >= 0:
		all["heal"] = [Vector2(margins.x + 78, 74 + margins.y), 50.0, ""]
	for n in SHOWN:
		all[n] = [Vector2(r - THUMB[n][0], b - THUMB[n][1]), THUMB[n][2], THUMB[n][3]]
	return all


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
			"heal":
				heal_down.emit()
			"cam":
				cam_pressed.emit()
			"pause":
				pause_pressed.emit()
		queue_redraw()
		return
	tapped.emit()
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


func _draw() -> void:
	var white := Color(0.93, 0.91, 0.86)
	var at := _stick_at
	var knob := _stick_now
	var a := 0.55
	if _stick_id < 0:
		at = Vector2(180 + margins.x, size.y - 170 - margins.w)
		knob = at
		a = 0.26
	draw_circle(at, STICK_R, Color(0, 0, 0, a * 0.35))
	draw_arc(at, STICK_R, 0, TAU, 48, Color(white, a * 0.8), 2.5, true)
	draw_circle(at + (knob - at).limit_length(STICK_R), 38, Color(white, a * 0.75))
	for n in buttons():
		var b: Array = buttons()[n]
		var on: bool = n in _held.values() or (n == "run" and run_on)
		draw_circle(b[0], b[1], Color(0.45, 0.04, 0.04, 0.75) if on else (Color(0.16, 0.02, 0.02, 0.45) if n == "attack" else Color(0, 0, 0, 0.36)))
		draw_arc(b[0], b[1], 0, TAU, 48, Color(white, 0.75 if on else 0.45), 2.5, true)
		if n == "heal": # a bandage, bright when he needs one
			var much := 0.95 if hurt and bandages > 0 else 0.35
			draw_rect(Rect2(b[0] + Vector2(-24, -12), Vector2(48, 24)), Color(white, much))
			draw_rect(Rect2(b[0] + Vector2(-4, -9), Vector2(8, 18)), Color(0.62, 0.05, 0.04, much))
			draw_rect(Rect2(b[0] + Vector2(-9, -4), Vector2(18, 8)), Color(0.62, 0.05, 0.04, much))
		elif n == "pause":
			for x in [-10.0, 10.0]:
				draw_rect(Rect2(b[0] + Vector2(x - 4.5, -16), Vector2(9, 32)), Color(white, 0.9))
		else:
			var fs := 23 if n == "cam" else 26
			var w := _font.get_string_size(b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(_font, b[0] + Vector2(-w * 0.5, fs * 0.36), b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(white, 0.95))
