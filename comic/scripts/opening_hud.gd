extends Control
## What is written over the opening, in the lettering of the comic: what Dominic tells (a cream box, as in a printed
## one), what there is to do, a word that bursts out when a car goes by too near, and how to skip. Its black bars say
## that a scene is on and that nothing need be done.

const INK := Color(0.02, 0.012, 0.016)
const CREAM := Color(0.93, 0.88, 0.76)
const PALE := Color(0.95, 0.91, 0.84)
const RED := Color(0.86, 0.13, 0.10)
const SIZES := [31, 37, 44] # Settings.subtitle_size

var font: Font = load("res://assets/opening/bangers.ttf")
var margins := Vector4.ZERO
var phone := false
var bars := 0.0 # 0..1
var film := false
var black := 0.0 # 0..1 the whole picture
var mark = null # where on the screen the thing is that he is to go to, or null
var title := false # before it begins
var told := "" # what he says now
var task := "" # what there is to do
var skip_hint := "" # with keys or a controller; a thumb has a button for it (touch_controls.gd)
var held := 0.0 # 0..1: SKIP is held, for all of it
var burst := ""
var _burst_t := 0.0
var _burst_at := Vector2.ZERO
var _told_t := 0.0
var _task_t := 0.0
var _t := 0.0


func _init() -> void:
	name = "OpeningHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(s: String, secs: float) -> void:
	told = s
	_told_t = secs


func ask(s: String) -> void:
	if s != task:
		task = s
		_task_t = 0.0


## A word that bursts out beside him. `at`: -1 left .. 1 right.
func shout(s: String, at: float) -> void:
	burst = s
	_burst_t = 0.0
	_burst_at = Vector2(0.5 + 0.26 * signf(at), 0.40)


func tick(delta: float) -> void:
	_t += delta
	_told_t -= delta
	_task_t += delta
	_burst_t += delta
	if _told_t <= 0.0:
		told = ""
	if _burst_t > 0.75:
		burst = ""
	bars = move_toward(bars, 1.0 if film else 0.0, delta * 3.5)
	queue_redraw()


func _wrap(s: String, px: int, wide: float) -> Array:
	var l := []
	var line := ""
	for w in s.split(" "):
		var more := w if line == "" else line + " " + w
		if line != "" and font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			l.append(line)
			line = w
		else:
			line = more
	l.append(line)
	return l


func _text(s: String, at: Vector2, px: int, col: Color, rim := 0) -> void: # (at: the middle of its foot)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if rim > 0:
		draw_string_outline(font, at - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, rim, Color(INK, col.a))
	draw_string(font, at - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw() -> void:
	if black > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, black))
	var mid := size.x * 0.5
	if title:
		_text("VAMPIRE SLAYER", Vector2(mid, size.y * 0.46), 104, RED, 18)
		_text("Tap to begin" if Controls.by_touch() else "Press any button", Vector2(mid, size.y * 0.46 + 78), 40, Color(PALE, 0.62 + 0.38 * sin(_t * 3.0)), 10)
		return
	if bars > 0.0: # (a thin pale line along each, as round a printed panel)
		var h := size.y * 0.085 * smoothstep(0.0, 1.0, bars)
		var tilt := size.y * 0.012 * bars
		draw_colored_polygon(PackedVector2Array([Vector2(0, -2), Vector2(size.x, -2), Vector2(size.x, h - tilt), Vector2(0, h + tilt)]), INK)
		draw_colored_polygon(PackedVector2Array([Vector2(0, size.y + 2), Vector2(size.x, size.y + 2), Vector2(size.x, size.y - h - tilt), Vector2(0, size.y - h + tilt)]), INK)
		draw_line(Vector2(0, h + tilt), Vector2(size.x, h - tilt), Color(PALE, bars), 3.0, true)
		draw_line(Vector2(0, size.y - h + tilt), Vector2(size.x, size.y - h - tilt), Color(PALE, bars), 3.0, true)
	if burst != "":
		var k := minf(_burst_t / 0.10, 1.0)
		var px := int(lerpf(30.0, 76.0, k) + 5.0 * sin(_burst_t * 50.0) * (1.0 - _burst_t))
		draw_set_transform(_burst_at * size, -0.16 if _burst_at.x > 0.5 else 0.12, Vector2.ONE)
		_text(burst, Vector2.ZERO, px, Color(1.0, 0.86, 0.34, clampf((0.75 - _burst_t) * 5.0, 0.0, 1.0)), 16 if _burst_t < 0.6 else 0)
		draw_set_transform(Vector2.ZERO)
	if told != "" and Settings.subtitles:
		var px: int = SIZES[clampi(Settings.subtitle_size, 0, 2)]
		var l := _wrap(told, px, minf(size.x * 0.62, 980.0))
		var wide := 0.0
		for q in l:
			wide = maxf(wide, font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var box := Vector2(wide + 44.0, l.size() * px * 1.12 + 26.0)
		var at := Vector2(mid - box.x * 0.5, size.y - margins.w - size.y * 0.10 - box.y)
		var p := PackedVector2Array([at + Vector2(-3, 4), at + Vector2(box.x + 2, -3), at + Vector2(box.x - 2, box.y + 2), at + Vector2(3, box.y - 3)])
		var dark := PackedVector2Array()
		for q in p:
			dark.append(q + Vector2(6, 7))
		draw_colored_polygon(dark, Color(INK, 0.75))
		draw_colored_polygon(p, CREAM)
		p.append(p[0])
		draw_polyline(p, INK, 4.0, true)
		for i in l.size():
			_text(l[i], Vector2(mid, at.y + 13.0 + px * 0.90 + i * px * 1.12), px, INK)
	if mark != null and not film: # an inked arrow over it, that beats
		var m: Vector2 = mark + Vector2(0, -16.0 - 9.0 * absf(sin(_t * 3.6)))
		m = m.clamp(Vector2(60, 150), size - Vector2(60, 60))
		for q in [[Vector2(0, 0), INK, 1.0], [Vector2(0, -5), Color(1.0, 0.78, 0.30), 0.68]]:
			var c: Vector2 = m + q[0]
			var k: float = q[2]
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(-26, -30) * k, c + Vector2(-10, -30) * k, c + Vector2(-10, -58) * k, c + Vector2(10, -58) * k, c + Vector2(10, -30) * k, c + Vector2(26, -30) * k]), q[1])
	if task != "" and not film:
		var a := clampf(_task_t * 3.0, 0.0, 1.0)
		_text(task, Vector2(mid, 76.0 + margins.y + (1.0 - a) * 12.0), 42, Color(1.0, 0.86, 0.42, a), 14)
	if skip_hint != "":
		var w := font.get_string_size(skip_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
		draw_string_outline(font, Vector2(size.x - margins.z - w - 26, 42 + margins.y), skip_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, 8, INK)
		draw_string(font, Vector2(size.x - margins.z - w - 26, 42 + margins.y), skip_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(PALE, 0.80))
	if held > 0.05: # (how long till all of it is skipped)
		var at := Vector2(size.x - margins.z - 226.0, 52.0 + margins.y) if not phone else Vector2(size.x - margins.z - 202.0, 74.0 + margins.y)
		if phone:
			draw_arc(at, 60.0, -PI * 0.5, -PI * 0.5 + TAU * held, 40, Color(1.0, 0.86, 0.42), 8.0, true)
		else:
			draw_rect(Rect2(at, Vector2(200.0 * held, 6.0)), Color(1.0, 0.86, 0.42))
