extends Control
## What he has left, kept small: a thin line top left and the bandages he carries, faint while he is whole. A red mark
## at the side a blow came from, and one for somebody behind him who is about to strike; the word for tearing himself
## loose; the dark that closes in when he is nearly done, and when he is.

const BONE := Color(0.93, 0.91, 0.86)
const BLOOD := Color(0.72, 0.06, 0.05)
const LOW := 35.0

var hero: Node3D
var cam: Camera3D
var margins := Vector4.ZERO
var phone := false
var rage := 0.0 # how dark the edges are with it (main.gd)
var night := 0.0 # 0..1: he is dead, the picture goes dark
var _shown := 100.0
var _seen := 0.0
var _marks: Array = [] # [where it came from, or who, seconds left, for how long, warning?]
var _flash := 0.0
var _beat := 0.0
var _edge: GradientTexture2D


func _init() -> void:
	name = "HeroHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	_edge = GradientTexture2D.new()
	_edge.gradient = g
	_edge.fill = GradientTexture2D.FILL_RADIAL
	_edge.fill_from = Vector2(0.5, 0.5)
	_edge.fill_to = Vector2(1.08, 0.5)
	_edge.width = 128
	_edge.height = 128


func reset() -> void:
	_marks.clear()
	_flash = 0.0
	night = 0.0
	_shown = hero.health


func hit(from: Vector3, damage: float) -> void:
	_marks.append([from, 0.9, 0.9, false])
	_flash = clampf(_flash + damage / 28.0, 0.0, 1.0)


## `who`, out of his sight, is about to strike.
func warn(who: Node3D) -> void:
	_marks.append([who, 1.3, 1.3, true])


func _process(delta: float) -> void:
	if hero == null or not visible or get_tree().paused:
		return
	_shown = move_toward(_shown, hero.health, delta * (30.0 if hero.health < _shown else 90.0))
	var close: bool = hero.health < hero.HEALTH or hero.binding >= 0.0
	_seen = move_toward(_seen, 1.0 if close else 0.4, delta * 2.0)
	_flash = move_toward(_flash, 0.0, delta * 1.6)
	_beat += delta
	for k in _marks:
		k[1] -= delta
	_marks = _marks.filter(func(k): return k[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	if hero == null:
		return
	var low := clampf((LOW - hero.health) / LOW, 0.0, 1.0)
	var red := maxf(_flash * 0.55, low * (0.42 + 0.14 * sin(_beat * 5.5)))
	if hero.held_by != null:
		red = maxf(red, 0.45)
	if rage > red: # (one picture for whichever is stronger)
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(0.15, 0.0, 0.0, rage * 0.66))
	elif red > 0.01:
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(0.30, 0.0, 0.0, red))
	if night > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.0, 0.0, night))
		return
	_line()
	_sides()
	if hero.held_by != null:
		_loose()


func _line() -> void:
	# (on a phone the round bandage button of touch_controls.gd stands at its left)
	var at := Vector2(margins.x + (150.0 if phone else 44.0), margins.y + (58.0 if phone else 48.0))
	var wide := 230.0
	var a := _seen
	draw_rect(Rect2(at - Vector2(3, 3), Vector2(wide + 6, 14)), Color(0, 0, 0, 0.45 * a))
	draw_rect(Rect2(at - Vector2(4, 4), Vector2(wide + 8, 16)), Color(0, 0, 0, 0.75), false, 2.0)
	draw_rect(Rect2(at, Vector2(wide * _shown / hero.HEALTH, 8)), Color(BLOOD.lightened(0.35), 0.55 * a))
	var col: Color = BONE if hero.health > LOW else BLOOD.lightened(0.12)
	draw_rect(Rect2(at, Vector2(wide * hero.health / hero.HEALTH, 8)), Color(col, 0.92 * a))
	# his temper, a thin line on top of it: it fills with blood, and in the rage it runs out
	var r: RefCounted = hero.rage
	var full: float = r.anger
	if r.on():
		full = clampf(r.left / r.LASTS[1 if r.human else 0], 0.0, 1.0)
	elif r.breaking():
		full = 1.0
	if full > 0.02:
		var hot: float = 1.0 if r.on() or r.breaking() else (0.85 if full >= 1.0 else 0.10 + 0.35 * full)
		var thick := 6.0 if hot > 0.9 else 4.0
		draw_rect(Rect2(at + Vector2(-3, -9 - thick), Vector2(wide + 6, thick + 6)), Color(0, 0, 0, 0.40))
		draw_rect(Rect2(at + Vector2(0, -6 - thick), Vector2(wide * full, thick)), Color(BLOOD.lerp(Color(1.0, 0.16, 0.07), hot), 0.65 + 0.35 * hot))
	if hero.binding >= 0.0:
		draw_rect(Rect2(at + Vector2(0, 13), Vector2(wide * hero.binding / hero.BIND, 4)), Color(0.55, 0.75, 0.55, 0.9))
	for i in hero.BANDAGES:
		var p := at + Vector2(i * 30, 24)
		var there: bool = i < hero.bandages
		draw_rect(Rect2(p, Vector2(22, 12)), Color(BONE, (0.85 if there else 0.16) * maxf(a, 0.55)), there, -1.0 if there else 1.5)
		if there:
			draw_rect(Rect2(p + Vector2(9, 0), Vector2(4, 12)), Color(BLOOD, 0.8 * maxf(a, 0.55)))
	if not Controls.by_touch() and hero.bandages > 0 and hero.health < 60.0 and hero.binding < 0.0:
		_words(Controls.fill("{heal}: bandage"), at + Vector2(100, 37), 19, Color(BONE, 0.85), false)


func _sides() -> void:
	if cam == null:
		return
	var c := size * 0.5
	for k in _marks:
		var from: Vector3 = k[0] if k[0] is Vector3 else (k[0] as Node3D).global_position
		var to: Vector3 = from - hero.global_position
		var ang: float = atan2(to.x, -to.z) + cam.yaw # 0: ahead, clockwise
		var way := Vector2(sin(ang), -cos(ang))
		var a: float = clampf(k[1] / k[2] * 1.6, 0.0, 1.0)
		if k[3]: # a claw's mark near the edge, beating
			var at := c + Vector2(way.x * size.x * 0.27, way.y * size.y * 0.34)
			var big := 1.0 + 0.16 * sin(k[1] * 22.0)
			var side := way.orthogonal()
			for i in [-1, 0, 1]:
				var p: Vector2 = at + side * i * 20.0 * big
				var l: float = (30.0 if i == 0 else 22.0) * big
				draw_line(p - way * l * 0.5, p + way * l, Color(0, 0, 0, 0.5 * a), 10.0)
				draw_line(p - way * l * 0.5, p + way * l, Color(0.95, 0.16, 0.10, a), 6.0)
		else:
			var turn := way.angle()
			draw_arc(c, size.y * 0.24, turn - 0.32, turn + 0.32, 18, Color(BLOOD, 0.75 * a), 9.0, true)


## Tear loose: what to press, and how far he has got.
func _loose() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.70)
	var big := 46.0 + 5.0 * sin(_beat * 24.0)
	var done := clampf(float(hero.taps) / hero.TAPS, 0.0, 1.0)
	draw_circle(c, big, Color(0, 0, 0, 0.6))
	draw_arc(c, big, 0, TAU, 40, Color(BONE, 0.35), 5.0, true)
	if done > 0.0:
		draw_arc(c, big, -PI * 0.5, -PI * 0.5 + TAU * done, 40, Color(0.95, 0.2, 0.12), 8.0, true)
	var press: String = Controls.say("TAP", "{jump}").to_upper()
	var wide := ThemeDB.fallback_font.get_string_size(press, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	_words(press, c + Vector2(0, 9), int(clampf(26.0 * 84.0 / wide, 15.0, 26.0)), BONE, true)
	_words("Tap, tap: tear loose!" if Controls.by_touch() else "Press again and again: tear loose!", c + Vector2(0, big + 40), 27, BONE, true)


func _words(s: String, at: Vector2, px: int, col: Color, middle: bool) -> void:
	var f := ThemeDB.fallback_font
	var p := at - Vector2(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5 if middle else 0.0, 0)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color(0, 0, 0, 0.7 * col.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
