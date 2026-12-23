extends Control
## Seen only while the pistol is out: the rounds in it, as ten small marks, and while he aims a small sight in the
## middle, which opens with each shot and closes again.

const PIP := Vector2(7, 19)
const GAP := 6.0

var hero: Node3D
var margins := Vector4.ZERO
var phone := false
var on_someone := false # the sight lies on a vampire
var _in := 0.0
var hidden_ := false # (in a filmed scene)
var _sight := 0.0


func _init() -> void:
	name = "GunHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if hero == null:
		return
	_in = move_toward(_in, 1.0 if hero.pistol.out() else 0.0, delta * 6.0)
	_sight = move_toward(_sight, 1.0 if hero.aiming else 0.0, delta * 8.0)
	visible = (_in > 0.0 or _sight > 0.0) and not hidden_
	if visible:
		queue_redraw()


func _draw() -> void:
	var bone := Color(0.93, 0.91, 0.86)
	var n: int = hero.pistol.rounds
	var most: int = hero.pistol.ROUNDS
	var wide := most * PIP.x + (most - 1) * GAP
	# out of the thumbs' way: under the top buttons on a phone, bottom right on a big screen
	var at := Vector2(size.x - margins.z - 36.0 - wide, 150.0 + margins.y) if phone else Vector2(size.x - 48.0 - wide, size.y - 70.0)
	draw_rect(Rect2(at - Vector2(12, 9), Vector2(wide + 24, PIP.y + 18)), Color(0, 0, 0, 0.34 * _in))
	for i in most:
		var p := at + Vector2(i * (PIP.x + GAP), 0)
		if i < n:
			draw_rect(Rect2(p + Vector2(0, 6), PIP - Vector2(0, 6)), Color(0.80, 0.62, 0.34, 0.95 * _in))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, 6), p + Vector2(PIP.x * 0.5, -1), p + Vector2(PIP.x, 6)]), Color(bone, 0.95 * _in))
		else:
			draw_rect(Rect2(p + Vector2(0.5, 4), PIP - Vector2(1, 4)), Color(bone, 0.22 * _in), false, 1.0)
	if _sight > 0.0:
		var c := size * 0.5
		var open: float = 9.0 + 16.0 * clampf(1.0 - hero._since_shot * 5.0, 0.0, 1.0) + 14.0 * (1.0 - _sight)
		var col := Color(1.0, 0.36, 0.26, 0.95 * _sight) if on_someone else Color(bone, 0.85 * _sight)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * open, c + d * (open + 9.0), Color(0, 0, 0, 0.5 * _sight), 4.0)
			draw_line(c + d * open, c + d * (open + 9.0), col, 2.0)
		draw_circle(c, 2.0, col)
