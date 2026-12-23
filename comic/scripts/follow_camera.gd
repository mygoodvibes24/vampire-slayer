extends Camera3D
## Third person only, over the right shoulder, like the fighting and shooting sections we study.
## A 43 degree lens (vertical) some 2.3 m back: he stays a man in a big street.
## Three distances (CAM button). `aim` 0..1 is the fight position (1.9 m, further over the shoulder):
## `fight` asks for it while he swings or a vampire is very close, and it eases in and out. On Far it
## only comes part of the way.

const WS = preload("res://scripts/world_scale.gd")

const VIEWS := [["Close", WS.CAM_CLOSE], ["Normal", WS.CAM_NORMAL], ["Far", WS.CAM_FAR]]
const SIDE := 0.187 # how far he stands left of the middle, in frame heights
const AIM_SIDE := 0.35 # far enough that he does not stand before the one he fights
const PITCH_MIN := -0.62
const PITCH_MAX := 0.62
const REST_PITCH := 0.0
const FOLLOW_WAIT := 1.4 # seconds after the last look before the camera drifts back behind him
const RADIUS := 0.2
const GUN_DIST := 1.42 # metres behind him while he aims; he stays in the picture, on the left
const GUN_SIDE := 0.36
const FAR_FIGHT := 0.4 # share of the way in when the owner is on Far

var hero: Node3D
var view := 1
var aim := 0.0
var fight := false
var fury := 0.0 # 0..1: he rages (rage.gd): a little nearer, and never quite still
var _shiver := 0.0
var gun := false # he aims his pistol: close over the shoulder
var gun_in := 0.0
var round_to := 0.0 # radians he is seen round from the side (to his right is +): so that a leg shows, or what is behind him
var _round := 0.0
var past_to := 0.0 # 0..1: a Doorman is at arm's length, so it looks past Dominic from a little further out to the side
var _past := 0.0
var dip_to := 0.0 # radians it looks further down, at something on the ground
var _dip := 0.0
var _knock := Vector3.ZERO # pitch, yaw, roll from the last hit, and how fast it moves
var _knock_v := Vector3.ZERO
var yaw := 0.0
var pitch := REST_PITCH
var dist := WS.CAM_NORMAL
var arm := WS.CAM_NORMAL # after walls
var side_now := 0.0
var pivot := Vector3.ZERO
var _up := 0.0 # the height it follows him at
var _up_v := 0.0
var since_look := 99.0
var active := false
var _ball := SphereShape3D.new()
var _q := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	name = "Camera"
	fov = WS.LENS
	keep_aspect = Camera3D.KEEP_HEIGHT
	near = 0.08
	far = 900.0
	_ball.radius = RADIUS
	_q.shape = _ball
	_q.collision_mask = 1


## The point the lens centres on, at his depth: puts his hair 30% down the frame at any distance.
static func aim_height(d: float) -> float:
	return WS.HERO_H - (0.5 - WS.HAIR_TOP) * frame_height(d)


static func frame_height(d: float) -> float:
	return 2.0 * d * tan(deg_to_rad(WS.LENS) * 0.5)


func look(rel: Vector2) -> void:
	yaw = wrapf(yaw - rel.x, -PI, PI)
	pitch = clampf(pitch - rel.y, PITCH_MIN, PITCH_MAX)
	if rel.length_squared() > 0.0:
		since_look = 0.0


## The sword landed: a small nudge the way the blade went, settling in a quarter of a second.
func knock(along: Vector3, much: float) -> void:
	if Settings.shake:
		var l := global_basis.inverse() * along
		_knock_v += Vector3(l.y * 0.32, -l.x * 0.28, -l.x * 0.30) * much


func next_view() -> String:
	view = (view + 1) % VIEWS.size()
	return VIEWS[view][0]


func snap_behind(heading: float) -> void:
	yaw = wrapf(heading + PI, -PI, PI)
	pitch = REST_PITCH
	dist = VIEWS[view][1]
	arm = dist
	side_now = SIDE * frame_height(dist)
	pivot = hero.global_position
	_up = pivot.y
	_up_v = 0.0
	since_look = 99.0
	aim = 0.0
	fight = false
	gun = false
	gun_in = 0.0
	round_to = 0.0
	past_to = 0.0
	_past = 0.0
	_round = 0.0
	dip_to = 0.0
	_dip = 0.0
	_knock = Vector3.ZERO
	_knock_v = Vector3.ZERO
	update_view(0.0)


func update_view(delta: float) -> void:
	since_look += delta
	var speed: float = hero.ground_speed
	if not gun and delta > 0.0 and since_look > FOLLOW_WAIT and speed > 0.4:
		# drift round behind him; hold still when he walks at the camera
		var off := wrapf(hero.heading + PI - yaw, -PI, PI)
		if absf(off) < 2.4:
			var ease_in := clampf((since_look - FOLLOW_WAIT) / 1.2, 0.0, 1.0)
			yaw = wrapf(yaw + off * (1.0 - exp(-delta * 1.5 * ease_in * clampf(speed / 2.0, 0.5, 1.2))), -PI, PI)
			pitch = lerpf(pitch, REST_PITCH, 1.0 - exp(-delta * 0.8 * ease_in))
	var most := FAR_FIGHT if VIEWS[view][1] > WS.CAM_NORMAL + 0.01 else 1.0
	aim = lerpf(aim, most if fight else 0.0, 1.0 - exp(-delta * (3.6 if fight else 1.7)))
	var want: float = lerpf(VIEWS[view][1], WS.CAM_CLOSE, aim)
	gun_in = move_toward(gun_in, 1.0 if gun else 0.0, delta * (5.5 if gun else 3.2))
	want -= 0.16 * fury
	want = lerpf(want, GUN_DIST, smoothstep(0.0, 1.0, gun_in))
	dist = lerpf(dist, want, 1.0 - exp(-delta * (7.0 + 9.0 * gun_in)))
	var h := frame_height(dist)
	pivot = pivot.lerp(hero.global_position, 1.0 - exp(-delta * 16.0)) if delta > 0.0 else hero.global_position
	pivot.y = _height(delta)
	_round = lerpf(_round, round_to, 1.0 - exp(-delta * ((3.5 if past_to > 0.0 else 9.0) if round_to != 0.0 else 2.6)))
	_past = lerpf(_past, past_to, 1.0 - exp(-delta * 3.0))
	_dip = lerpf(_dip, dip_to, 1.0 - exp(-delta * (7.0 if dip_to != 0.0 else 2.6)))
	var b := Basis.from_euler(Vector3(maxf(pitch + _dip, minf(pitch, -0.75)), yaw + _round, 0))
	var centre := pivot + Vector3.UP * (aim_height(dist) + _dip * 1.9)
	var side := lerpf(lerpf(SIDE, AIM_SIDE, aim), GUN_SIDE, smoothstep(0.0, 1.0, gun_in)) * h + 0.05 * h * _past * (1.0 - gun_in)
	side *= lerpf(0.15, 1.0, clampf(arm / maxf(dist, 0.1) * 1.15 - 0.15, 0.0, 1.0)) # (with a car at its back it comes close, and in behind him)
	# out to the shoulder, then back; a wall stops either part
	side_now = minf(side, side * _free(centre, b.x * side))
	var shoulder := centre + b.x * side_now
	var free := _free(shoulder, b.z * dist) * dist
	if free < arm:
		arm = free
	else:
		arm = lerpf(arm, free, 1.0 - exp(-delta * 5.0))
	var p := shoulder + b.z * arm
	if p.y < 0.35: # looking up: slide along the street rather than under it
		p.y = 0.35
	var left := delta
	while left > 0.0: # (small steps: the spring is stiff)
		var h2 := minf(left, 0.012)
		left -= h2
		_knock_v += (-_knock * 420.0 - _knock_v * 26.0) * h2
		_knock += _knock_v * h2
	var live := Vector3.ZERO
	if fury > 0.0 and Settings.shake:
		_shiver += delta
		live = Vector3(sin(_shiver * 7.3) + 0.6 * sin(_shiver * 12.1), sin(_shiver * 6.1 + 1.0) + 0.6 * sin(_shiver * 10.7), sin(_shiver * 4.3)) * 0.0021 * fury * (1.0 - 0.7 * gun_in)
	global_transform = Transform3D(b * Basis.from_euler(_knock + live), p)
	hero.visible = arm > 0.6


## A jump, a roof, a drop: it goes up and down with him, later and softer than he does.
func _height(delta: float) -> float:
	var l: RefCounted = hero.leap
	var y: float = hero.global_position.y
	if delta <= 0.0:
		_up = y
		_up_v = 0.0
		return y
	var want := y
	if l.air: # (a quarter of it he does in the picture)
		want = y - clampf(y - l.ground, 0.0, 1.2) * 0.25
	var w := 16.0 if l.air and want > _up else 12.0 # (quicker up, or his head goes out of the picture)
	var left := delta
	while left > 0.0: # a soft, critically damped spring
		var h := minf(left, 0.01)
		left -= h
		_up_v += ((want - _up) * w * w - _up_v * 2.0 * w) * h
		_up += _up_v * h
	if _up < y - 0.8: # (a very slow phone)
		_up = y - 0.8
	if _up > y + 0.28: # (a long drop does not leave him behind at the foot of the picture)
		_up = y + 0.28
		_up_v = minf(_up_v, l.vy if l.air else 0.0)
	return _up


func _free(from: Vector3, motion: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	if space == null or motion.length_squared() < 0.0001:
		return 1.0
	_q.transform = Transform3D(Basis(), from)
	_q.motion = motion
	var r := space.cast_motion(_q)
	return r[0] if r.size() > 0 else 1.0
