extends Control
## Main menu, pause menu, Options and Controls, over the live street. Works by touch, mouse, keyboard
## and gamepad; every target is at least 74 units high (44 pt on a phone held sideways).

signal play
signal resume
signal to_title
signal again

const BONE := Color(0.93, 0.90, 0.84)
const DIM := Color(0.93, 0.90, 0.84, 0.66)
const RED := Color(0.50, 0.035, 0.035)

var paused := false # pause menu instead of the main menu
var page := "main"
var margins := Vector4.ZERO
var _title_font: Font
var _pad: MarginContainer
var _ink: TextureRect


func _init() -> void:
	name = "Menu"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_title_font = load("res://assets/fonts/CormorantGaramond-Bold.ttf")
	# the left of the street falls into shadow so the words read
	_ink = TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.01, 0.01, 0.012, 0.90), Color(0.01, 0.01, 0.012, 0.62), Color(0.01, 0.01, 0.012, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.34, 0.68])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 128
	gt.height = 4
	_ink.texture = gt
	_ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink.stretch_mode = TextureRect.STRETCH_SCALE
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ink)
	_pad = MarginContainer.new()
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pad)
	theme = _make_theme()


func _box(bg: Color, line := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = line
	s.set_border_width_all(2 if line.a > 0.0 else 0)
	s.set_corner_radius_all(4)
	s.content_margin_left = 24
	s.content_margin_right = 24
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 27
	t.set_stylebox("normal", "Button", _box(Color(0.02, 0.02, 0.024, 0.55), Color(0.93, 0.90, 0.84, 0.16)))
	t.set_stylebox("hover", "Button", _box(Color(0.30, 0.03, 0.03, 0.75), Color(0.93, 0.90, 0.84, 0.35)))
	t.set_stylebox("pressed", "Button", _box(RED, BONE))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), Color(0.93, 0.90, 0.84, 0.85)))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", BONE)
	t.set_color("font_color", "Label", BONE)
	return t


func open(p: String, pause: bool) -> void:
	paused = pause
	visible = true
	show_page(p)


func show_page(p: String) -> void:
	page = p
	margins = Settings.safe_margins()
	_pad.add_theme_constant_override("margin_left", int(64 + margins.x))
	_pad.add_theme_constant_override("margin_right", int(48 + margins.z))
	_pad.add_theme_constant_override("margin_top", int(34 + margins.y))
	_pad.add_theme_constant_override("margin_bottom", int(30 + margins.w))
	for c in _pad.get_children():
		_pad.remove_child(c)
		c.queue_free()
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.add_child(col)
	var first: Control
	match p:
		"main":
			if paused:
				_heading(col, "Paused", 70)
				first = _button(col, "Resume", func(): resume.emit(), true)
			else:
				_heading(col, "VAMPIRE\nSLAYER", 104)
				var sub := Label.new()
				sub.text = "Harrow Point, after the rain"
				sub.add_theme_color_override("font_color", DIM)
				sub.add_theme_font_size_override("font_size", 24)
				col.add_child(sub)
				_gap(col, 6)
				first = _button(col, "Play", func(): play.emit(), true)
			_phone_switch(col)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			col.add_child(row)
			_button(row, "Options", func(): show_page.call_deferred("options"), false, 219)
			_button(row, "Controls", func(): show_page.call_deferred("controls"), false, 219)
			if paused:
				_button(col, "Main menu", func(): to_title.emit())
		"dead":
			_heading(col, "The night\nhas you", 92)
			_gap(col, 10)
			first = _button(col, "Try again", func(): again.emit(), true)
			var other := _button(col, "Main menu", func(): to_title.emit())
			# (whoever was still hitting buttons does not choose by it)
			for b in [first, other]:
				b.disabled = true
			get_tree().create_timer(0.5).timeout.connect(func():
				if is_instance_valid(first) and page == "dead" and visible:
					first.disabled = false
					other.disabled = false
					_focus(first))
			return
		"options":
			_heading(col, "Options", 58)
			var top := HBoxContainer.new()
			top.add_theme_constant_override("separation", 34)
			col.add_child(top)
			first = _phone_switch(top)
			_flag(top, "Vampires attack", "passive", true)
			var note := Label.new()
			note.text = "Phone Mode on: touch controls, light graphics.  Off: keyboard, mouse or gamepad.   Vampires attack off: practise in peace."
			note.add_theme_color_override("font_color", DIM)
			note.add_theme_font_size_override("font_size", 20)
			col.add_child(note)
			var sides := HBoxContainer.new()
			sides.add_theme_constant_override("separation", 34)
			col.add_child(sides)
			var a := VBoxContainer.new()
			var b := VBoxContainer.new()
			for c in [a, b]:
				c.add_theme_constant_override("separation", 12)
				sides.add_child(c)
			_slider(a, "Look speed", "look_speed", 0.3, 2.5)
			_slider(a, "Sounds", "sound_volume", 0.0, 1.0)
			_slider(a, "Rain and city", "street_volume", 0.0, 1.0)
			_flag(b, "Screen shake", "shake")
			_flag(b, "Invert look up and down", "invert_y")
			_flag(b, "Show frame rate", "show_fps")
			_button(col, "Back", func(): show_page.call_deferred("main"))
		"controls":
			_heading(col, "Controls", 58)
			var g := GridContainer.new()
			g.columns = 3
			g.add_theme_constant_override("h_separation", 46)
			g.add_theme_constant_override("v_separation", 0)
			col.add_child(g)
			for r in [["", "Phone", "PC  /  gamepad"],
				["Walk, run", "Push the left stick a little, or all the way", "W A S D  /  left stick"],
				["Sprint", "Hold RUN while moving", "Hold Shift  /  hold LB, or L3"],
				["Dash", "Tap RUN; backwards without the stick", "Tap Shift  /  tap LB"],
				["Jump", "JUMP button, also up on to cars", "Space  /  A"],
				["Out of them", "ATTACK or KICK in the air; ATTACK in a dash", "The same"],
				["Quick swing", "Tap ATTACK, up to three in a row", "Left click  /  RT or X"],
				["Heavy swing", "Hold ATTACK; a full spin when surrounded", "Hold left click  /  hold RT or X"],
				["Kick", "KICK button; while sprinting, a flying kick", "Right click or F  /  B or RB"],
				["Shoot", "Tap GUN; it finds the one ahead", "G or middle click  /  LT"],
				["Aim", "Hold GUN and slide; let go to fire", "Hold it; left click  /  RT fires"],
				["Reload", "By itself when it is empty or quiet", "R  /  D-pad down"],
				["Finish", "ATTACK one on his knees or on the ground", "The same"],
				["By the throat", "Hold ATTACK on one on his knees, or ATTACK one reeling at a wall", "The same"],
				["Bandage", "Round button, top left; it takes a moment", "H  /  D-pad up"],
				["One has you", "Tap anything, fast", "Space or any of these  /  A"],
				["Look, distance", "Drag the right half, CAM button", "Mouse, C  /  right stick, Y"],
				["Pause", "Button, top right", "Esc  /  Start"]]:
				for i in 3:
					var l := Label.new()
					l.text = r[i]
					l.add_theme_font_size_override("font_size", 18)
					l.add_theme_color_override("font_color", BONE if i == 0 or r[0] == "" else DIM)
					g.add_child(l)
			_gap(col, 8)
			first = _button(col, "Back", func(): show_page.call_deferred("main"))
	if first != null and not Settings.phone_mode:
		_focus.call_deferred(first)


func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_visible_in_tree():
		c.grab_focus()


func _gap(to: Node, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	to.add_child(c)


func _heading(to: Node, s: String, px: int) -> void:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", _title_font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_constant_override("line_spacing", -int(px * 0.34))
	l.add_theme_color_override("font_shadow_color", Color(0.45, 0.02, 0.02, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 10)
	to.add_child(l)


func _button(to: Node, s: String, f: Callable, strong := false, w := 450) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(w, 74)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if strong:
		b.add_theme_stylebox_override("normal", _box(RED, Color(0.93, 0.90, 0.84, 0.4)))
		b.add_theme_stylebox_override("hover", _box(RED.lightened(0.12), BONE))
		b.add_theme_font_size_override("font_size", 32)
	b.pressed.connect(f)
	to.add_child(b)
	return b


func _phone_switch(to: Node) -> Button:
	var b := _button(to, "", func(): pass)
	b.name = "PhoneMode"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "PHONE MODE:  " + ("ON" if Settings.phone_mode else "OFF")
	var s := Switch.new()
	b.add_child(s)
	b.pressed.connect(func():
		Settings.set_option("phone_mode", not Settings.phone_mode)
		b.text = "PHONE MODE:  " + ("ON" if Settings.phone_mode else "OFF")
		s.queue_redraw())
	return b


class Switch:
	extends Control

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var on := Settings.phone_mode
		var c := Vector2(size.x - 62, size.y * 0.5)
		var col := Color(0.20, 0.55, 0.30) if on else Color(0.25, 0.25, 0.26)
		draw_circle(c - Vector2(18, 0), 19, col)
		draw_circle(c + Vector2(18, 0), 19, col)
		draw_rect(Rect2(c - Vector2(18, 19), Vector2(36, 38)), col)
		draw_circle(c + Vector2(18 if on else -18, 0), 14, BONE)


## A name, how much, and a bar to drag: the whole row answers a finger; left and right move it on keys.
func _slider(to: Node, s: String, key: String, lo: float, hi: float) -> void:
	var b := Slide.new()
	b.name = key
	b.text_of = s
	b.key = key
	b.lo = lo
	b.hi = hi
	b.custom_minimum_size = Vector2(450, 74)
	to.add_child(b)


class Slide:
	extends Control

	var text_of := ""
	var key := ""
	var lo := 0.0
	var hi := 1.0
	var _drag := false

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _set_share(f: float, keep: bool) -> void:
		var v := snappedf(lerpf(lo, hi, clampf(f, 0.0, 1.0)), 0.05)
		if keep:
			Settings.set_option(key, v)
		else: # while dragging: heard at once, stored when let go
			Settings.set(key, v)
			Settings.changed.emit()
		queue_redraw()

	func _share() -> float:
		return (float(Settings.get(key)) - lo) / (hi - lo)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			_set_share((e.position.x - 24) / (size.x - 48), not e.pressed)
			accept_event()
		elif e is InputEventMouseMotion and _drag:
			_set_share((e.position.x - 24) / (size.x - 48), false)
			accept_event()
		elif e.is_action_pressed("ui_left", true) or e.is_action_pressed("ui_right", true):
			_set_share(_share() + (0.1 if e.is_action("ui_right") else -0.1), true)
			accept_event()

	func _draw() -> void:
		var f := get_theme_default_font()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.024, 0.55))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.93, 0.90, 0.84, 0.85 if has_focus() else 0.16), false, 2.0)
		draw_string(f, Vector2(24, 34), text_of, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, BONE)
		draw_string(f, Vector2(24, 34), "%d%%" % roundi(float(Settings.get(key)) * 100), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 48, 25, DIM)
		var w := size.x - 48
		draw_rect(Rect2(24, 52, w, 6), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(24, 52, w * _share(), 6), RED.lightened(0.15))
		draw_circle(Vector2(24 + w * _share(), 55), 11, BONE)


func _flag(to: Node, s: String, key: String, turned := false) -> void:
	var b := _button(to, "", func(): pass)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.name = key
	b.text = "%s:  %s" % [s, "On" if Settings.get(key) != turned else "Off"]
	b.pressed.connect(func():
		Settings.set_option(key, not Settings.get(key))
		b.text = "%s:  %s" % [s, "On" if Settings.get(key) != turned else "Off"])


func _input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		if page == "dead":
			pass
		elif page != "main":
			show_page("main")
		elif paused:
			resume.emit()
		get_viewport().set_input_as_handled()
