extends Control
## Points at The Lantern while the way to its door is free and one does not see its red lantern: a small one, drawn in
## ink, at the left or right edge of the picture, clear of the thumbs, with an arrow the way to turn.

const INK := Color(0.02, 0.012, 0.016)
const RED := Color(0.92, 0.13, 0.10)
const FIRE := Color(1.0, 0.72, 0.22)
const LANTERN := Vector3(11.55, 4.6, 32.0) # street.py lantern()
const EDGE := 96.0
const HIGH := 0.29 # of the picture's height: under CAM and Pause, over RAGE

var main: Node
var on := false # there is somewhere to go
var sign := "lantern" # or "door", "cross", "": only the arrow
var place := LANTERN # what must be in the picture: the lantern, or the open doors
var side := 0.0 # -1 left, 1 right, 0: it is in the picture
var _k := 0.0
var _t := 0.0


func _init() -> void:
	name = "DoorPointer"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_t += delta
	var to := _side() if on and not main.story.ended else 0.0
	if to != 0.0 and (_k <= 0.0 or side == 0.0):
		side = to
	_k = move_toward(_k, 1.0 if to != 0.0 and to == side else 0.0, delta * 5.0)
	if _k <= 0.0:
		side = to
	visible = _k > 0.0 and not main.story.ended
	if visible:
		queue_redraw()


## Which way to turn for it. A little play at the edges, or it would flicker there.
func _side() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam != main.cam:
		return 0.0
	var by: Vector3 = cam.global_transform.affine_inverse() * place
	if not cam.is_position_behind(place):
		var at := cam.unproject_position(place)
		var room := 20.0 if side == 0.0 else 90.0
		if at.x > room and at.x < size.x - room:
			return 0.0
	return 1.0 if by.x > 0.0 else -1.0


func _draw() -> void:
	var m: Vector4 = main.touch.margins
	var x := EDGE + m.x if side < 0.0 else size.x - EDGE - m.z
	var at := Vector2(x + side * 7.0 * sin(_t * 5.0), size.y * HIGH + m.y)
	var a := func(c: Color) -> Color: return Color(c, c.a * _k)
	draw_circle(at, 45.0, a.call(Color(INK, 0.80)))
	# the arrow, outside it
	var tip := at + Vector2(side * 78.0, 0)
	for q in [[9.0, INK], [0.0, RED]]:
		var g: float = q[0]
		draw_colored_polygon(PackedVector2Array([tip + Vector2(side * g * 1.3, 0), at + Vector2(side * (50.0 - g * 0.6), -23.0 - g), at + Vector2(side * (50.0 - g * 0.6), 23.0 + g)]), a.call(q[1]))
	if sign == "door":
		draw_polyline(PackedVector2Array([at + Vector2(-17, 27), at + Vector2(-17, -27), at + Vector2(17, -27), at + Vector2(17, 27), at + Vector2(-17, 27)]), a.call(RED), 5.0, true)
		draw_circle(at + Vector2(8, 2), 4.0, a.call(FIRE))
		return
	if sign == "cross":
		draw_rect(Rect2(at - Vector2(24, 8), Vector2(48, 16)), a.call(RED))
		draw_rect(Rect2(at - Vector2(8, 24), Vector2(16, 48)), a.call(RED))
		return
	if sign == "":
		draw_polyline(PackedVector2Array([at + Vector2(-side * 16, -20), at + Vector2(side * 14, 0), at + Vector2(-side * 16, 20)]), a.call(RED), 9.0, true)
		return
	# the lantern
	var p := PackedVector2Array([Vector2(-19, -12), Vector2(19, -12), Vector2(13, 28), Vector2(-13, 28), Vector2(-19, -12)])
	for i in p.size():
		p[i] += at
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4), at + Vector2(8, 13), at + Vector2(0, 24), at + Vector2(-8, 13)]), a.call(FIRE))
	draw_polyline(p, a.call(RED), 5.0, true)
	draw_polyline(PackedVector2Array([at + Vector2(-23, -12), at + Vector2(0, -30), at + Vector2(23, -12)]), a.call(RED), 5.0, true)
