extends Control
## What the doorman's fight writes over the picture, small and in ink: three marks at the top for the three times he
## must go down, the first of them filling as he is hit while he stands open; over his head a red "!" that a blow is
## coming and a yellow star while it counts; a pale clang where a cut did nothing; the ring of his boot on the ground.

const INK := Color(0.02, 0.012, 0.016)
const PALE := Color(0.95, 0.91, 0.84)
const RED := Color(0.86, 0.13, 0.10)
const GOLD := Color(1.0, 0.80, 0.28)
const WIDE := 132.0
const HIGH := 20.0
const GAP := 13.0

var main: Node
var him: Node3D
var _shown := 0.0
var _flash := 0.0 # it bit
var _dull := 0.0 # it did nothing
var _full := 0.0
var _t := 0.0
var _warn := -1.0 # seconds since the warning
var _warn_for := 1.0
var _now := -1.0
var _clangs: Array = [] # [where, age]
var _ring := []


func _init() -> void:
	name = "DoorMeter"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func begin(who: Node3D) -> void:
	him = who
	visible = true
	_shown = 0.0
	quiet()
	_clangs.clear()
	_ring.clear()


func quiet() -> void:
	_warn = -1.0
	_now = -1.0


func warn(what: int) -> void:
	_now = -1.0
	_warn = 0.0
	_warn_for = him.LANDS[what][0]


func now() -> void:
	_warn = -1.0
	_now = 0.0


func refuse(at: Vector3) -> void:
	_dull = 1.0
	_clangs.append([at, 0.0])


func bitten(much: float) -> void:
	_flash = clampf(much * 6.0, 0.35, 1.0)


func knee(_n: int) -> void:
	_full = 1.0
	quiet()


func ring(at: Vector3, far: float) -> void:
	_ring = [at, 0.0, far]


func _process(delta: float) -> void:
	if not visible or him == null or get_tree().paused:
		return
	if not is_instance_valid(him):
		visible = false
		return
	_t += delta
	var to: float = him.meter
	_shown = to if to < _shown else move_toward(_shown, to, delta * 1.6)
	_flash = move_toward(_flash, 0.0, delta * 2.6)
	_dull = move_toward(_dull, 0.0, delta * 4.0)
	_full = move_toward(_full, 0.0, delta * 1.2)
	if _warn >= 0.0:
		_warn += delta
		if _warn > _warn_for + 0.05:
			_warn = -1.0
	if _now >= 0.0:
		_now += delta
	for c in _clangs:
		c[1] += delta
	_clangs = _clangs.filter(func(c): return c[1] < 0.28)
	if not _ring.is_empty():
		_ring[1] += delta
		if _ring[1] > 0.4:
			_ring.clear()
	queue_redraw()


func _draw() -> void:
	if him == null or not is_instance_valid(him):
		return
	_marks()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not _ring.is_empty():
		_round(cam)
	for c in _clangs:
		if not cam.is_position_behind(c[0]):
			_clang(cam.unproject_position(c[0]), c[1] / 0.28)
	if him.over or not main.cam.current:
		return
	var over: Vector3 = him.face_at() + Vector3.UP * 0.42
	if cam.is_position_behind(over):
		return
	var at := cam.unproject_position(over)
	var top: float = 205.0 + main.touch.margins.y # (under the line that is said)
	if at.y < top: # (no room over his head: beside it, not on his face)
		var h: Vector3 = main.hero.global_position + Vector3.UP * 1.6
		at.x += (1.0 if cam.is_position_behind(h) or cam.unproject_position(h).x < at.x else -1.0) * minf((top - at.y) * 1.6, 105.0)
	at = at.clamp(Vector2(90, top), Vector2(size.x - 90, size.y - 90))
	if _warn >= 0.0:
		var k := clampf(_warn / _warn_for, 0.0, 1.0)
		var big := lerpf(26.0, 50.0, k) + 4.0 * sin(_t * 30.0) * k
		_star(at, big * 1.22, INK, 0.2)
		_star(at, big, RED.lerp(Color(1.0, 0.3, 0.15), k), 0.2)
		_mark(at, big * 0.62, PALE)
	elif him.open_now() and not him.ends:
		var big := 38.0 + 5.0 * sin(_t * 16.0)
		_star(at, big * 1.22, INK, _t * 0.7)
		_star(at, big, GOLD, _t * 0.7)
		_star(at, big * 0.42, PALE, -_t * 0.7)


## Three slanted boxes, as for three panels of a page.
func _marks() -> void:
	var m: Vector4 = main.touch.margins
	var all := WIDE * 3.0 + GAP * 2.0
	var from := Vector2(size.x * 0.5 - all * 0.5, 34.0 + m.y)
	from.x += 5.0 * _dull * sin(_t * 70.0)
	for i in 3:
		var at := from + Vector2(i * (WIDE + GAP), 0)
		_box(at, 1.0, INK, 5.0)
		_box(at, 1.0, Color(0.22, 0.17, 0.19).lerp(Color(0.62, 0.60, 0.60), _dull * 0.8), 0.0)
		var k: float = 1.0 if i < him.knees else _shown if i == him.knees else 0.0
		if k > 0.0:
			var c := RED if i < him.knees else GOLD.lerp(RED, 0.35)
			if i == him.knees:
				c = c.lerp(PALE, _flash)
			elif i == him.knees - 1:
				c = c.lerp(PALE, _full)
			_box(at, k, c, 0.0)
		if i < him.knees: # (struck out)
			var a := at + Vector2(WIDE * 0.34, -3)
			var b := at + Vector2(WIDE * 0.66, HIGH + 3)
			draw_line(a, b, INK, 7.0, true)
			draw_line(Vector2(b.x, a.y), Vector2(a.x, b.y), INK, 7.0, true)


func _box(at: Vector2, share: float, c: Color, more: float) -> void:
	var s := 7.0
	var w := WIDE * share
	draw_colored_polygon(PackedVector2Array([at + Vector2(s - more, -more), at + Vector2(w + s + more, -more), at + Vector2(w + more, HIGH + more), at + Vector2(-more, HIGH + more)]), c)


func _star(at: Vector2, big: float, c: Color, turn: float) -> void:
	var p := PackedVector2Array()
	for i in 18:
		var r := big * (1.0 if i % 2 == 0 else 0.62) * (1.0 + 0.10 * sin(i * 2.7))
		p.append(at + Vector2.from_angle(turn + TAU * i / 18.0) * r)
	draw_colored_polygon(p, c)


func _mark(at: Vector2, high: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-0.24, -0.85) * high, at + Vector2(0.24, -0.85) * high, at + Vector2(0.11, 0.25) * high, at + Vector2(-0.11, 0.25) * high]), c)
	draw_circle(at + Vector2(0, 0.62 * high), 0.18 * high, c)


## Short pale strokes flying off, and a broken line across: it rang, and that was all.
func _clang(at: Vector2, k: float) -> void:
	var c := Color(PALE, 1.0 - k * k)
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0 + 0.3)
		var a := at + way * lerpf(10.0, 38.0, k)
		var b := at + way * lerpf(34.0, 58.0, k)
		draw_line(a, b, Color(INK, c.a), 9.0)
		draw_line(a, b, c, 4.0)


func _round(cam: Camera3D) -> void:
	var k: float = _ring[1] / 0.4
	var p := PackedVector2Array()
	for i in 33:
		var q: Vector3 = _ring[0] + Vector3(cos(TAU * i / 32.0), 0, sin(TAU * i / 32.0)) * float(_ring[2]) * lerpf(0.3, 1.0, sqrt(k))
		q.y = main.street.ground_y(q.x, q.z) + 0.02
		if cam.is_position_behind(q):
			return
		p.append(cam.unproject_position(q))
	draw_polyline(p, Color(INK, 1.0 - k), 14.0, true)
	draw_polyline(p, Color(PALE, 1.0 - k), 6.0, true)
