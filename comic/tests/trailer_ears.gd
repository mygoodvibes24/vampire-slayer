extends "res://scripts/sound.gd"
## The sounds are only written down: they are mixed under the film afterwards (tests/trailer.gd).

var film: SceneTree
var last := {}
func _ready() -> void: pass
func _process(_d: float) -> void: pass
func muffle(_m: float) -> void: pass
func start() -> void: pass
func roll(_l: Array) -> void: pass
func play(n: String, at = null, louder := 0.0, pitch := 1.0) -> void:
	if film.game_t - last.get(n, -9.0) < 0.045:
		return
	last[n] = film.game_t
	var c: Array = CLIPS[n]
	var side := 0.0
	var far := 0.0
	if at != null and film.eye != null:
		var l: Vector3 = film.eye.global_transform.affine_inverse() * (at as Vector3)
		far = l.length()
		side = l.x / maxf(far, 1.0)
	film.heard.append([snappedf(film.out_t, 0.001), n, (c[0] as Array).pick_random(), c[1] + louder, snappedf(pitch * randf_range(0.96, 1.04), 0.001), snappedf(far, 0.01), snappedf(side, 0.01)])
