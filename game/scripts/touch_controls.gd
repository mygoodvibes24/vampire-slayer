extends Control
## Phone controls, drawn here and read straight from the touches (each finger is followed by its index,
## so moving, looking and pressing work together): a floating stick on the left half (tilt a little to
## walk, all the way to run), drag on the right half to look, and Run, CAM and Pause buttons.

signal cam_pressed
signal pause_pressed

const STICK_R := 92.0
const DEAD := 0.10

var stick := Vector2.ZERO # x right, y forward
var look_rel := Vector2.ZERO # collected since the last take_look()
var run_on := false
var margins := Vector4.ZERO
var _stick_id := -1
var _stick_at := Vector2.ZERO
var _stick_now := Vector2.ZERO
var _look_id := -1
var _look_at := Vector2.ZERO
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
	return {
		"run": [Vector2(r - 122, b - 118), 74.0, "RUN"],
		"cam": [Vector2(r - 210, 74 + margins.y), 50.0, "CAM"],
		"pause": [Vector2(r - 78, 74 + margins.y), 50.0, ""],
	}


func reset() -> void:
	_stick_id = -1
	_look_id = -1
	_held.clear()
	stick = Vector2.ZERO
	look_rel = Vector2.ZERO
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
		elif e.index == _look_id:
			look_rel += e.position - _look_at
			_look_at = e.position
		get_viewport().set_input_as_handled()
		queue_redraw()


func _down(id: int, p: Vector2) -> void:
	for n in buttons():
		var b: Array = buttons()[n]
		if p.distance_to(b[0]) < b[1] + 16.0:
			_held[id] = n
			match n:
				"run":
					run_on = not run_on
				"cam":
					cam_pressed.emit()
				"pause":
					pause_pressed.emit()
			queue_redraw()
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
	_held.erase(id)
	if id == _stick_id:
		_stick_id = -1
		stick = Vector2.ZERO
		run_on = false # a new push starts at a walk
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
		draw_circle(b[0], b[1], Color(0.45, 0.04, 0.04, 0.75) if on else Color(0, 0, 0, 0.36))
		draw_arc(b[0], b[1], 0, TAU, 48, Color(white, 0.75 if on else 0.45), 2.5, true)
		if n == "pause":
			for x in [-10.0, 10.0]:
				draw_rect(Rect2(b[0] + Vector2(x - 4.5, -16), Vector2(9, 32)), Color(white, 0.9))
		else:
			var fs := 27 if n == "run" else 23
			var w := _font.get_string_size(b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(_font, b[0] + Vector2(-w * 0.5, fs * 0.36), b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(white, 0.95))
