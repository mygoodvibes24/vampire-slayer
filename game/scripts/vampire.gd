extends CharacterBody3D
## A vampire who stands at his post and can be fought: he watches the hero when he is near, flinches the way
## the blade went, staggers under a heavy swing, is kicked off his feet and gets up again, falls when he
## has had enough, burns to ash and is back at his post some seconds later. He does not chase or attack yet.

signal fell(who: Node)
signal ashes(who: Node)
signal landed(who: Node) # on his back, after a kick

const Characters = preload("res://scripts/characters.gd")
const BodyAnim = preload("res://scripts/body_anim.gd")
const Street = preload("res://scripts/street.gd")

enum { STAND, STAGGER, DYING, BURNING, GONE, RETURNING, KNOCKED }

const BACK_AFTER := 10.0 # seconds from his fall to his return
const BURN := 1.1
const BURN_AFTER := 0.14 # seconds into his fall: he goes up as his knees give, and never reaches the ground whole
const FALL_FROM := 1.18 # the death clip: he sways a second first; start as the knees go
const FALL_TO := 2.45
const STAGGER_CLIP := [0.10, 1.0]
const DOWN_AT := 0.48 # the kicked-back clip (ref_knocked): his back meets the street
const UP_AT := 2.05 # and he is on his feet, near enough
const SLIDE := 15.0 # m/s lost each second on the wet street
const LENGTH := 1.15 # metres of him behind his hips, lying: no wall may be nearer than that
const WATCH := 7.0 # metres: he turns to a hero this near
const FAR := 44.0 # metres: in Phone Mode he is not drawn beyond this, lost in the mist
const TRUNK := [["Spine02", 0.35], ["Spine01", 0.35], ["Spine", 0.4], ["neck", 0.35], ["Head", 0.3]]

var kind := ""
var height := 1.8
var bulk := 1.0
var tough := false # only a heavy swing makes him flinch
var health := 34.0
var health_max := 34.0
var state := STAND
var freeze := 0.0
var since_hit := 99.0
var model: Node3D
var mat: ShaderMaterial
var burn_mat: ShaderMaterial
var mesh: MeshInstance3D
var anim := BodyAnim.new()
var home := Vector3.ZERO
var returns := true # back at his post some seconds after he dies (Practice); a mission clears it
var _last_wound := Vector4.ZERO # where the killing cut went in (chest space): the fire starts there
var home_yaw := 0.0
var hero: Node3D
var shape: CollisionShape3D
var _t := 0.0 # seconds in this state
var _idle_t := 0.0
var _lean := Vector3.ZERO # how far the trunk is knocked over (a turn, world axes) and how fast
var _lean_v := Vector3.ZERO
var _yaw_to := 0.0
var _speed := Vector3.ZERO # thrown back this fast, metres a second
var _look := Vector2.ZERO # how far his head is turned to the hero, and up
var _veil := 0.0
var _shuffle := 0.0 # his feet, while he turns where he stands
var _steps := {}
var _was := Vector2.ZERO
var _wounds: Array = [Vector4.ZERO, Vector4.ZERO] # in the chest bone's space, w = glow
var _wound_dir: Array = [Vector3.UP, Vector3.UP]
var _next_wound := 0
var _dead_t := 0.0


func setup(n: String, h: float, at: Vector3, yaw: float, wide: float, tint: Color, spill: Texture2D, hp: float) -> void:
	name = n + "Body"
	kind = n
	height = h
	bulk = wide
	health = hp
	health_max = hp
	collision_layer = 8
	collision_mask = 15
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	process_mode = Node.PROCESS_MODE_PAUSABLE
	home = Vector3(at.x, Street.ground_y(at.x, at.z), at.z)
	home_yaw = yaw
	position = home
	shape = CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.28 * bulk
	c.height = h
	shape.shape = c
	shape.position.y = h * 0.5
	add_child(shape)
	model = Characters.make("vampire")
	model.name = n
	add_child(model)
	mesh = model.get_node("Skeleton3D/Mesh")
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/character_wound.gdshader")
	burn_mat = ShaderMaterial.new()
	burn_mat.shader = load("res://shaders/character_burn.gdshader")
	for m in [mat, burn_mat]:
		for t in ["albedo", "normal", "orm"]:
			m.set_shader_parameter(t + "_tex", load(Characters.ALL.vampire.textures % t))
		m.set_shader_parameter("spill_map", spill)
		m.set_shader_parameter("tint", tint)
	mesh.material_override = mat
	mesh.extra_cull_margin = 1.0
	mesh.layers = 2 # they stand on the sidewalk: left out of the road's mirror
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := h / mesh.mesh.get_aabb().size.y
	model.scale = Vector3(s * bulk, s, s * bulk)
	model.position.y = 0.026 * h # his idle stands a little deep
	model.rotation.y = yaw
	anim.setup_clips(model, ["idle", "stagger", "death", "ref_knocked"])
	var p: Vector3 = (anim.clips.idle.a as Animation).position_track_interpolate(anim.clips.idle.pos, 0.0)
	anim.centre = Vector2(p.x, p.z)
	_steps = anim.steps(anim.clips.stagger)
	_idle_t = randf() * 3.0
	_pose(0.0)


func alive() -> bool:
	return state == STAND or state == STAGGER or state == KNOCKED


## On his feet: worth turning to.
func standing() -> bool:
	return state == STAND or state == STAGGER or (state == KNOCKED and _t > UP_AT)


## Whether a blade from a to b touches his body: [the point on his skin], or empty.
func touched_by(a: Vector3, b: Vector3) -> Array:
	if state == KNOCKED and _t > DOWN_AT * 0.8 and _t < UP_AT - 0.3: # down there nothing reaches him
		return []
	var foot := global_position + Vector3.UP * 0.35
	var top := global_position + Vector3.UP * (height - 0.12)
	var p := Geometry3D.get_closest_points_between_segments(a, b, foot, top)
	var r := 0.25 * bulk
	var gap := p[0].distance_to(p[1])
	if gap > r + 0.05:
		return []
	# the wound shows on the side he was struck from
	var out := (a - p[1]) * Vector3(1, 0, 1)
	return [p[1] + (out.normalized() if out.length() > 0.01 else Vector3.BACK) * r * 0.75]


## A cut or a kick: `along` is the way it was going, `from` where the one who did it stands, `shove` how
## fast it throws him back.
func hurt(damage: float, heavy: bool, point: Vector3, along: Vector3, from: Vector3, shove := 0.0) -> void:
	if not alive():
		return
	health -= damage
	since_hit = 0.0
	if shove <= 0.0:
		_wound(point, along)
	else:
		_last_wound = Vector4(0, 0, 0, 1) # (a kick leaves no cut; if it kills, the fire starts at the chest)
	var away := (global_position - from) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	if health <= 0.0:
		_fall(along, away)
		_speed = away * shove * 0.5
		return
	if shove > 0.0:
		if tough: # he rocks back and that is all
			_lean_v += Vector3.UP.cross(away) * (3.4 if heavy else 2.4)
		else:
			_knock(away, shove)
		return
	if not tough or heavy:
		var hard := (1.5 if heavy else 1.0) * (0.55 if tough else 1.0)
		var dir := (along * Vector3(1, 0, 1)).limit_length(1.0) * 0.8 + away * 0.55
		_lean_v += Vector3.UP.cross(dir) * 5.2 * hard + Vector3.UP * signf(along.cross(away).y) * -2.0 * hard
	if heavy and not tough and state != KNOCKED:
		_reel(away)


func _reel(away: Vector3) -> void:
	if state != STAGGER or _t > 0.2:
		state = STAGGER
		_t = 0.0
		_was = BodyAnim.at(_steps.root, STAGGER_CLIP[0])
		anim.ease_from_here(0.10)
		# the clip reels to its own left: turn him so that is away from the blow
		_yaw_to = atan2(away.x, away.z) - PI * 0.5
		_yaw_to = lerp_angle(atan2(-away.x, -away.z), _yaw_to, 0.62)


## Off his feet and back, the way he is kicked or a little to its side if there is more room; with a wall
## right behind him he only reels against it.
func _knock(away: Vector3, shove: float) -> void:
	var far := shove * (DOWN_AT + shove / SLIDE * 0.35) + LENGTH # what he would need
	var best := away
	var room := 0.0
	for turn in [0.0, 0.35, -0.35, 0.75, -0.75]:
		var d := away.rotated(Vector3.UP, turn)
		var r := _room(d, far)
		if r > room + 0.3:
			best = d
			room = r
		if room >= far - 0.01:
			break
	if room < LENGTH + 0.45:
		_speed = away * minf(shove, 2.5)
		_reel(away)
		return
	state = KNOCKED
	_t = 0.0
	_speed = best * shove * minf((room - LENGTH) / (far - LENGTH), 1.0)
	_yaw_to = atan2(-best.x, -best.z)
	_was = BodyAnim.at(clip_root(), 0.0)
	anim.ease_from_here(0.06)


## Metres of clear street from him along `d`, `most` at the most.
func _room(d: Vector3, most: float) -> float:
	var space := get_world_3d().direct_space_state
	var side := d.cross(Vector3.UP) * 0.3 * bulk
	var least := most
	for h in [0.35, 1.0]:
		for s in [-1.0, 0.0, 1.0]:
			var from: Vector3 = global_position + Vector3.UP * h + side * s
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * most, 3))
			if not hit.is_empty():
				least = minf(least, from.distance_to(hit.position))
	return least


func clip_root() -> PackedVector2Array:
	return (anim.clips.ref_knocked.a as Animation).get_meta("root")


func _wound(point: Vector3, along: Vector3) -> void:
	var inv := _chest().affine_inverse()
	var l := inv * point
	_wounds[_next_wound] = Vector4(l.x, l.y, l.z, 1.0)
	_wound_dir[_next_wound] = inv.basis * along
	_last_wound = _wounds[_next_wound]
	_next_wound = 1 - _next_wound


func _chest() -> Transform3D:
	return model.global_transform * anim.bone_at("Spine")


## Where the killing cut went in, and the middle of his body, as he now lies.
func wound_at() -> Transform3D:
	return Transform3D(Basis(), _chest() * Vector3(_last_wound.x, _last_wound.y, _last_wound.z))


func middle() -> Vector3:
	return model.global_transform * anim.bone_at("Spine02").origin


func _fall(along: Vector3, away: Vector3) -> void:
	state = DYING
	_t = 0.0
	_dead_t = 0.0
	anim.ease_from_here(0.22)
	shape.set_deferred("disabled", true)
	# he goes down across the blow, to whichever side has room: the fall is along his own facing
	var yaw0 := atan2(away.x, away.z)
	var side := 1.0 if along.cross(away).y < 0.0 else -1.0
	var best := yaw0
	for turn in [0.75 * side, -0.75 * side, 0.1, 1.6 * side, -1.6 * side]:
		best = yaw0 + turn
		var d := Vector3(sin(best), 0, cos(best))
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.UP * 0.5 + d * height * 0.95, 3)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			break
	_yaw_to = best
	fell.emit(self)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	since_hit += delta
	if freeze > 0.0:
		freeze -= delta
		_show_wounds(0.0)
		return
	_t += delta
	_idle_t += delta
	_thrown(delta)
	match state:
		KNOCKED:
			model.rotation.y = lerp_angle(model.rotation.y, _yaw_to, 1.0 - exp(-16.0 * delta))
			if _t >= DOWN_AT and _t - delta < DOWN_AT:
				landed.emit(self)
			var now := BodyAnim.at(clip_root(), _t) # getting up he comes forward over his feet
			_go((Vector3(now.x - _was.x, 0, now.y - _was.y) * model.scale.x).rotated(Vector3.UP, model.rotation.y))
			_was = now
			if _t >= anim.clips.ref_knocked.len:
				state = STAND
				_t = 0.0
				anim.ease_from_here(0.35)
		STAGGER:
			model.rotation.y = lerp_angle(model.rotation.y, _yaw_to, 1.0 - exp(-14.0 * delta))
			var at := _stagger_time()
			var now := BodyAnim.at(_steps.root, at)
			var m := Vector3((now.x - _was.x) * model.scale.x, 0, (now.y - _was.y) * model.scale.z) * 0.8
			_was = now
			_go(m.rotated(Vector3.UP, model.rotation.y))
			if at >= STAGGER_CLIP[1]:
				state = STAND
				_t = 0.0
				anim.ease_from_here(0.4)
		STAND:
			_face(delta)
		DYING:
			_dead_t += delta
			model.rotation.y = lerp_angle(model.rotation.y, _yaw_to, 1.0 - exp(-7.0 * delta))
			if _t > BURN_AFTER:
				state = BURNING
				_t = 0.0
				_burn_from(0.0)
				ashes.emit(self)
		BURNING:
			_dead_t += delta
			burn_mat.set_shader_parameter("burn", clampf(_t / BURN, 0.0, 1.0) * 1.15)
			if _t >= BURN:
				state = GONE
				model.visible = false
		GONE:
			_dead_t += delta
			if returns and _dead_t >= BACK_AFTER and (hero == null or hero.global_position.distance_to(home) > 1.3):
				_return()
		RETURNING:
			burn_mat.set_shader_parameter("burn", (1.0 - clampf(_t / 1.1, 0.0, 1.0)) * 1.15)
			if _t >= 1.1:
				state = STAND
				mesh.material_override = mat
	var far := FAR if get_node("/root/Settings").phone_mode else 0.0 # (by path: the checks load this file early)
	if mesh.visibility_range_end != far:
		mesh.visibility_range_end = far
	if state != GONE:
		_pose(delta)
		_show_wounds(delta)
		var cam := get_viewport().get_camera_3d()
		if cam != null: # the camera backed into him: leave him out rather than show his inside
			var d := cam.global_position - global_position
			model.visible = Vector2(d.x, d.z).length() > 0.42 * bulk or d.y > height + 0.1
			_step_aside(cam.global_position, delta)


## Between the camera and the hero he is seen through.
func _step_aside(from: Vector3, delta: float) -> void:
	var want := 0.0
	if hero != null:
		var line := (hero.global_position - from) * Vector3(1, 0, 1)
		var to := (global_position - from) * Vector3(1, 0, 1)
		var along := to.dot(line.normalized())
		if along < line.length() - 0.25 and along > -0.5 and (to - line.normalized() * along).length() < 0.62 * bulk:
			want = 0.8
	var was := _veil
	_veil = move_toward(_veil, want, delta * 5.0)
	if _veil != was:
		burn_mat.set_shader_parameter("veil", _veil)
	if alive():
		var m := burn_mat if _veil > 0.0 else mat
		if mesh.material_override != m:
			burn_mat.set_shader_parameter("burn", 0.0)
			mesh.material_override = m


## The kick's push, spent in the air slowly and on the street fast.
func _thrown(delta: float) -> void:
	if _speed == Vector3.ZERO:
		return
	var before := global_position
	_go(_speed * delta)
	var made := (global_position - before) * Vector3(1, 0, 1)
	if made.length() < _speed.length() * delta * 0.3: # something stopped him
		_speed = Vector3.ZERO
	var loss := 0.6 if state == KNOCKED and _t < DOWN_AT else SLIDE
	_speed = _speed.move_toward(Vector3.ZERO, loss * delta)


## Standing, he turns to the hero when he is near: the head first, the body when that is not enough, with
## small steps. Otherwise back to facing his post's way.
func _face(delta: float) -> void:
	var want := home_yaw
	var slack := 0.0
	if hero != null and hero.global_position.distance_to(global_position) < WATCH:
		var to := hero.global_position - global_position
		want = atan2(to.x, to.z)
		slack = 0.6
	elif since_hit < 1.5:
		return
	var off := wrapf(want - model.rotation.y, -PI, PI)
	if _shuffle <= 0.0 and absf(off) > maxf(slack, 0.02):
		_shuffle = 1.0
	if _shuffle > 0.0:
		model.rotation.y += clampf(off, -2.6 * delta, 2.6 * delta)
		if absf(off) < 0.05:
			_shuffle = 0.0


## His head turns to the hero, on top of whatever the rest of him does.
func _eyes(delta: float) -> void:
	var want := Vector2.ZERO
	if hero != null and (state == STAND or state == STAGGER) and hero.global_position.distance_to(global_position) < WATCH:
		var to := hero.global_position + Vector3.UP * 1.65 - global_position - Vector3.UP * height * 0.92
		want.x = clampf(wrapf(atan2(to.x, to.z) - model.rotation.y, -PI, PI), -1.1, 1.1)
		want.y = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.4)
	_look = _look.lerp(want, 1.0 - exp(-5.0 * delta))
	if _look.length() < 0.005:
		return
	for b in [["neck", 0.4], ["Head", 0.6]]:
		var i := anim.joint(b[0])
		var g := anim.bone_at(b[0]).basis.get_rotation_quaternion()
		var parent := g * anim.q[i].inverse()
		var yaw: float = _look.x * b[1]
		anim.q[i] = (parent.inverse() * Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, -_look.y * b[1]) * g).normalized()


func _stagger_time() -> float:
	return minf(STAGGER_CLIP[0] + _t * 1.05, STAGGER_CLIP[1])


func _go(m: Vector3) -> void:
	var hit := move_and_collide(m)
	if hit != null:
		var n := hit.get_normal() * Vector3(1, 0, 1)
		if n.length() > 0.01:
			move_and_collide(hit.get_remainder().slide(n.normalized()) * Vector3(1, 0, 1))
	global_position.y = Street.ground_y(global_position.x, global_position.z)


func _burn_from(v: float) -> void:
	burn_mat.set_shader_parameter("burn", v)
	mesh.material_override = burn_mat


func _return() -> void:
	health = health_max
	since_hit = 99.0
	_lean = Vector3.ZERO
	_lean_v = Vector3.ZERO
	_wounds = [Vector4.ZERO, Vector4.ZERO]
	_speed = Vector3.ZERO
	_look = Vector2.ZERO
	_shuffle = 0.0
	global_position = home
	model.rotation.y = home_yaw
	model.visible = true
	shape.disabled = false
	state = RETURNING
	_t = 0.0
	_burn_from(1.15)


## Straight back to his post, whole (a new game).
func reset() -> void:
	_return()
	state = STAND
	freeze = 0.0
	anim._fade = 0.0
	mesh.material_override = mat
	_pose(0.0)
	_show_wounds(0.0)


# ---------------------------------------------------------------- his body
func _pose(delta: float) -> void:
	var c: Dictionary = anim.clips.idle
	anim.mix(c, fposmod(_idle_t * 0.8, c.len))
	match state:
		STAGGER:
			anim.mix(anim.clips.stagger, _stagger_time(), 1.0, PackedFloat32Array(), true)
			var r := BodyAnim.at(_steps.root, _stagger_time())
			for s in ["Left", "Right"]:
				var p := BodyAnim.at(_steps[s.to_lower()], _stagger_time())
				anim.leg_to(s, p - r, smoothstep(0.0, 0.12, _t))
		KNOCKED:
			anim.mix(anim.clips.ref_knocked, _t, 1.0, PackedFloat32Array(), true)
		STAND:
			if _shuffle > 0.0: # one boot, then the other
				var beat := fposmod(_idle_t * 2.4, 1.0)
				var s := "Left" if beat < 0.5 else "Right"
				var p := anim.bone_at(s + "Foot").origin
				anim.leg_to(s, Vector2(p.x, p.z), 1.0, sin(PI * fposmod(beat * 2.0, 1.0)) * 0.05)
		DYING, BURNING:
			var at := FALL_FROM + _dead_t * 1.15
			anim.mix(anim.clips.death, minf(at, FALL_TO))
	# the blow travels up his trunk and springs back
	_lean_v += (-_lean * 95.0 - _lean_v * 11.0) * delta
	_lean += _lean_v * delta
	if _lean.length() > 0.004:
		var turn := _lean.limit_length(0.75).rotated(Vector3.UP, -model.rotation.y)
		for b in TRUNK:
			var i := anim.joint(b[0])
			var g := anim.bone_at(b[0]).basis.get_rotation_quaternion()
			var axis := turn.normalized()
			var parent := g * anim.q[i].inverse()
			anim.q[i] = (parent.inverse() * Quaternion(axis, turn.length() * b[1]) * g).normalized()
	_eyes(delta)
	anim.fade_in(delta)
	anim.show_pose()


func _show_wounds(delta: float) -> void:
	if state == BURNING or state == RETURNING:
		burn_mat.set_shader_parameter("burn_from", _chest() * Vector3(_last_wound.x, _last_wound.y, _last_wound.z))
	var any := false
	for i in 2:
		var w: Vector4 = _wounds[i]
		if w.w > 0.0 and delta > 0.0:
			w.w = maxf(w.w - delta * 0.95, 0.0)
			_wounds[i] = w
			any = true
		if w.w > 0.0 or any:
			var x := _chest()
			var p := x * Vector3(w.x, w.y, w.z)
			mat.set_shader_parameter("wound%d" % i, Vector4(p.x, p.y, p.z, w.w))
			mat.set_shader_parameter("wound_dir%d" % i, (x.basis * _wound_dir[i]).normalized())
			burn_mat.set_shader_parameter("wound%d" % i, Vector4(p.x, p.y, p.z, w.w))
			burn_mat.set_shader_parameter("wound_dir%d" % i, (x.basis * _wound_dir[i]).normalized())
		elif delta == 0.0:
			mat.set_shader_parameter("wound%d" % i, Vector4.ZERO)
