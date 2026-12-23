extends Control
## A thin bar over a vampire he has just cut, gone again a moment later.

const SHOW := 2.6 # seconds after the last cut
const SIZE := Vector2(84, 5)

var folk: Array = []
var _shown := {} # vampire -> the bar's length as drawn, easing down to his health


func _init() -> void:
	name = "HealthBars"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var any := false
	for v in folk:
		var share: float = clampf(v.health / v.health_max, 0.0, 1.0)
		if v.since_hit > SHOW:
			_shown[v] = share
		else:
			any = true
			_shown[v] = move_toward(_shown.get(v, 1.0), share, delta * 0.9)
	visible = any
	if any:
		queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for v in folk:
		if v.since_hit > SHOW or not v.model.visible or (v.health <= 0.0 and v.since_hit > 0.7):
			continue
		var at: Vector3 = v.global_position + Vector3.UP * (v.height + 0.16)
		if cam.is_position_behind(at):
			continue
		var a := clampf((SHOW - v.since_hit) / 0.5, 0.0, 1.0)
		var p := cam.unproject_position(at) - SIZE * 0.5
		p.y = maxf(p.y, 26.0)
		draw_rect(Rect2(p - Vector2(2, 2), SIZE + Vector2(4, 4)), Color(0, 0, 0, 0.5 * a))
		draw_rect(Rect2(p, Vector2(SIZE.x * _shown.get(v, 1.0), SIZE.y)), Color(0.86, 0.80, 0.70, 0.55 * a))
		draw_rect(Rect2(p, Vector2(SIZE.x * clampf(v.health / v.health_max, 0.0, 1.0), SIZE.y)), Color(0.66, 0.07, 0.06, 0.95 * a))
