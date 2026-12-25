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
const STAY := 1.5 # a wall brings it no nearer than this: from there on the wall is not drawn (street.gd open_up())
const PAST := 0.60 # metres beside him that the one he cuts at must show, measured where he stands
const THUMBS := 1.5 # on a phone the buttons lie from here on, to the right: this times is the edge
const HEED_IN := 0.74 # of the way from the middle to the edge: so far in it brings somebody who was out of the picture
const HEED_EDGE := 0.96
const PUSH := 65.0 # radians a second, each second: the most it hurries when it goes round by itself
const SINK := 0.6 # of the way his head goes down in a deep cut the camera goes down with it
const AWAY := 1.9 # and metres back for each metre of that: the whole of the lunge is to be seen
const THUMB := 0.45 # seconds after the last look that the picture still belongs to the thumb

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
var _round_v := 0.0
var at_who: Node3D # the one before him in this fight: it goes round just so far that he does not stand in front of them
var near_folk: Array = [] # who else is in this fight and near
var _heed: Node3D # somebody out of the picture strikes, or is struck: it comes round to him
var _heed_way := 1.0
var _heed_t := 0.0
var _heed_rest := 0.0
var _yaw_v := 0.0
var _follow_v := 0.0 # and how fast it goes round behind him as he walks
var _drift := 0.0
var inside := false # it stands in a house
var past_to := 0.0 # 0..1: a Doorman is at arm's length, so it looks past Dominic from a little further out to the side
var _past := 0.0
var shy: Node3D # somebody as big as a door: the lens keeps out of him
const SHY := 0.92 # metres from the middle of him
var dip_to := 0.0 # radians it looks further down, at something on the ground
var _dip := 0.0
var back_to := 0.0 # metres it stands farther off, for two who are both to be seen
var _back := 0.0
var _knock := Vector3.ZERO # pitch, yaw, roll from the last hit, and how fast it moves
var _knock_v := Vector3.ZERO
var yaw := 0.0
var pitch := REST_PITCH
var dist := WS.CAM_NORMAL
var arm := WS.CAM_NORMAL # after walls
var side_now := 0.0
var narrow := 1.0 # the picture ends so much sooner on that side for a moment: he rages, and the nearest one is to be seen (pack.gd)
var _low := 0.0 # metres his head is down in a cut, eased
var _low_v := 0.0
const UNDER := 0.13 # metres lower it stays through a whole row of blows, so that it has less to bob
var _under := 0.0
var _under_v := 0.0
var _blows := 9.0 # seconds since the last one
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
	at_who = null
	_heed = null
	_heed_rest = 0.0
	_yaw_v = 0.0
	_follow_v = 0.0
	gun = false
	gun_in = 0.0
	round_to = 0.0
	past_to = 0.0
	_past = 0.0
	_round = 0.0
	_round_v = 0.0
	dip_to = 0.0
	_dip = 0.0
	back_to = 0.0
	_back = 0.0
	_low = 0.0
	_low_v = 0.0
	_under = 0.0
	_under_v = 0.0
	_blows = 9.0
	_knock = Vector3.ZERO
	_knock_v = Vector3.ZERO
	update_view(0.0)


func update_view(delta: float) -> void:
	since_look += delta
	var speed: float = hero.ground_speed
	var follows := false
	if not gun and delta > 0.0 and since_look > FOLLOW_WAIT and speed > 0.4 and _heed == null:
		# drift round behind him; hold still when he walks at the camera
		var off := wrapf(hero.heading + PI - yaw, -PI, PI)
		if absf(off) < 2.4:
			follows = true
			_drift = minf(_drift + delta * 3.0, 1.0) # (it sets off softly)
			var ease_in := clampf((since_look - FOLLOW_WAIT) / 1.2, 0.0, 1.0) * _drift
			var by := off * (1.0 - exp(-delta * 1.5 * ease_in * clampf(speed / 2.0, 0.5, 1.2)))
			yaw = wrapf(yaw + by, -PI, PI)
			_follow_v = by / delta
			pitch = lerpf(pitch, REST_PITCH, 1.0 - exp(-delta * 0.8 * ease_in))
	if not follows and delta > 0.0:
		_drift = 0.0
		if not gun: # (what it was turning with runs out softly, or into the turn to one who strikes)
			_yaw_v = clampf(_yaw_v + _follow_v, -5.0, 5.0)
		_follow_v = 0.0
	_come_round(delta)
	var most := FAR_FIGHT if VIEWS[view][1] > WS.CAM_NORMAL + 0.01 else 1.0
	aim = lerpf(aim, most if fight else 0.0, 1.0 - exp(-delta * (3.6 if fight else 1.7)))
	var want: float = lerpf(VIEWS[view][1], WS.CAM_CLOSE, aim)
	gun_in = move_toward(gun_in, 1.0 if gun else 0.0, delta * (5.5 if gun else 3.2))
	want -= 0.16 * fury
	_sinks(delta)
	want += _low * AWAY
	_back = lerpf(_back, back_to, 1.0 - exp(-delta * 5.0))
	want += _back
	want = lerpf(want, GUN_DIST, smoothstep(0.0, 1.0, gun_in))
	dist = lerpf(dist, want, 1.0 - exp(-delta * (7.0 + 9.0 * gun_in)))
	var h := frame_height(dist)
	pivot = pivot.lerp(hero.global_position, 1.0 - exp(-delta * 16.0)) if delta > 0.0 else hero.global_position
	pivot.y = _height(delta)
	var to := round_to
	if to == 0.0 and not gun:
		to = _see_past()
	var w := 5.0
	if round_to != 0.0:
		w = 7.0 if past_to > 0.0 else 18.0
	elif to != 0.0:
		w = 16.0 if hero.attacking() else 8.0
	var part := delta
	while part > 0.0: # (it sets off and stops softly)
		var h3 := minf(part, 0.01)
		part -= h3
		_round_v = clampf(_round_v + clampf((to - _round) * w * w - _round_v * 2.0 * w, -PUSH, PUSH) * h3, -4.0, 4.0)
		_round += _round_v * h3
	_past = lerpf(_past, past_to, 1.0 - exp(-delta * 3.0))
	_dip = lerpf(_dip, dip_to, 1.0 - exp(-delta * (7.0 if dip_to != 0.0 else 2.6)))
	var b := Basis.from_euler(Vector3(maxf(pitch + _dip, minf(pitch, -0.75)), yaw + _round, 0))
	var centre := pivot + Vector3.UP * (aim_height(dist - _low * AWAY) + _dip * 1.9 - _low * SINK - _under)
	var side := lerpf(lerpf(SIDE, AIM_SIDE, aim), GUN_SIDE, smoothstep(0.0, 1.0, gun_in)) * h + 0.05 * h * _past * (1.0 - gun_in)
	# out to the shoulder, then back; a wall stops either part, but never so near that he would fill the picture
	side_now = side * maxf(_free(centre, b.x * side), 0.6)
	var shoulder := centre + b.x * side_now
	var free := maxf(_free(shoulder, b.z * dist) * dist, minf(STAY, dist))
	arm = lerpf(arm, free, 1.0 - exp(-delta * (14.0 if free < arm else 5.0))) if delta > 0.0 else free
	if shy != null: # (soft, but never to the wall itself)
		arm = minf(arm, free + RADIUS - 0.10)
	var p := shoulder + b.z * arm
	if shy != null and is_instance_valid(shy) and p.y < 2.75:
		var off := (p - shy.global_position) * Vector3(1, 0, 1)
		if off.length() < SHY:
			var out := off.normalized() if off.length() > 0.05 else b.x
			p += out * _free(p, out * (SHY - off.length())) * (SHY - off.length())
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
	inside = _in_wall(p)


## What it is seen round by becomes the way it looks: it does not swing back.
func stays_round() -> void:
	yaw = wrapf(yaw + _round, -PI, PI)
	_round = 0.0
	round_to = 0.0


# ---------------------------------------------------------------- whom one must see
## Where somebody at `at` would show with the camera `turn` further round: [metres beside Dominic, measured where he
## stands; how far from the middle, 1 is the edge; metres behind him].
func _shows(at: Vector3, turn: float) -> Array:
	var f := at - pivot
	var right := Vector3(cos(yaw + turn), 0, -sin(yaw + turn))
	var out := Vector3(sin(yaw + turn), 0, cos(yaw + turn))
	var beyond := -f.dot(out)
	var over := f.dot(right)
	var a := maxf(dist, 0.5)
	var side := lerpf(SIDE, AIM_SIDE, aim) * frame_height(dist)
	var deep := a + beyond
	if deep < 0.25:
		return [9.0, 9.0 * signf(over + 0.001), beyond]
	var size := get_viewport().get_visible_rect().size
	return [(over * a + side * beyond) / deep, (over - side) / deep / (tan(deg_to_rad(WS.LENS) * 0.5) * size.x / maxf(size.y, 1.0)), beyond]


## How far round it must go, one way or the other, that he does not stand before the one he fights.
func _see_past() -> float:
	if at_who == null or not is_instance_valid(at_who):
		return 0.0
	var best := 0.0
	var least := INF
	var big := at_who == shy # (he takes room: to the right of Dominic, where there is most)
	for i in range(-22, 23):
		var t := i * 0.05
		var s := _shows(at_who.global_position, t)
		var bad := maxf((0.85 if big else PAST) - absf(s[0]), 0.0) * 6.0 if s[2] > -0.3 else 0.0
		if big and s[0] < 0.0:
			bad += 1.0
		bad += maxf(absf(s[1]) - ((0.36 if Settings.phone_mode else 0.55) if big else 0.8), 0.0) * 5.0
		var cost := bad + absf(t) * 0.5 + absf(t - _round) * 0.8
		if cost < least:
			least = cost
			best = t
	return best


## In the picture, or within a hand of it.
func shows(v: Node3D, within := HEED_EDGE) -> bool:
	return _edge(_shows(v.global_position, _round)[1]) < within


## How far from the middle, as if the picture on a phone ended where the buttons begin.
func _edge(x: float) -> float:
	return x * (THUMBS * narrow if Settings.phone_mode else 1.0) if x > 0.0 else -x


## Somebody strikes, or is struck. If that is out of the picture it comes round to it, unless the thumb is at it, and not
## to and fro: `soon` says that this one cannot wait.
func heed(v: Node3D, soon: bool, within := HEED_EDGE) -> void:
	if gun or since_look < THUMB or (_heed != null and not soon) or (_heed_rest > 0.0 and not soon) or v == _heed or shows(v, within):
		return
	var least := INF
	for i in range(-31, 32):
		var t := i * 0.1
		if _edge(_shows(v.global_position, t + _round)[1]) > HEED_IN:
			continue
		var cost := absf(t)
		for o in near_folk:
			if o != v and shows(o) and absf(_shows(o.global_position, t + _round)[1]) > 1.0:
				cost += 0.7
		if _heed_rest > 0.0 and signf(t) != _heed_way: # (not straight back again)
			cost += 0.6
		if cost < least:
			least = cost
			_heed_way = signf(t)
	if least < INF:
		_heed = v
		_heed_t = 0.0


## No more of that for `v`: he walks, and the picture is his.
func let_be(v: Node3D) -> void:
	if _heed == v:
		_heed = null
		_yaw_v = 0.0


func _come_round(delta: float) -> void:
	_heed_rest -= delta
	if delta <= 0.0:
		return
	var off := 0.0
	if _heed != null:
		_heed_t += delta
		if since_look < THUMB or gun or _heed_t > 0.9 or not is_instance_valid(_heed) or not _heed.visible:
			_heed = null
			_heed_rest = 0.6
		else:
			for i in 63:
				off = i * 0.05 * _heed_way
				if _edge(_shows(_heed.global_position, off + _round)[1]) <= HEED_IN:
					break
			if absf(off) < 0.06 and absf(_yaw_v) < 0.5:
				_heed = null
				_heed_rest = 1.0
	if since_look < THUMB:
		_yaw_v = 0.0
		return
	var w := 11.0
	var left := delta
	while left > 0.0:
		var h := minf(left, 0.01)
		left -= h
		_yaw_v = clampf(_yaw_v + clampf((off if _heed != null else 0.0) * w * w - _yaw_v * 2.0 * w, -PUSH, PUSH) * h, -5.0, 5.0)
		yaw += _yaw_v * h
		off -= _yaw_v * h
	yaw = wrapf(yaw, -PI, PI)


## A deep lunge would take him out of the foot of the picture: it goes down with him, softly, and back a little.
func _sinks(delta: float) -> void:
	var to: float = hero.low() * (1.0 - gun_in)
	_blows = 0.0 if hero.state == hero.SWING and hero.anim.cuts(hero.swing) else _blows + delta
	var under := UNDER * (1.0 - gun_in) if _blows < 1.0 else 0.0
	var left := delta
	while left > 0.0:
		var h := minf(left, 0.01)
		left -= h
		var slow := 7.0 if under > _under else 3.0
		_under_v += ((under - _under) * slow * slow - _under_v * 2.0 * slow) * h
		_under += _under_v * h
		var pace := 9.0 if to > _low else 4.0 # (down with him gently; up again only when the row of blows is over)
		_low_v += ((to - _low) * pace * pace - _low_v * 2.0 * pace) * h
		_low += _low_v * h


func _in_wall(p: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	_q.transform = Transform3D(Basis(), p)
	_q.motion = Vector3.ZERO
	return not space.intersect_shape(_q, 1).is_empty()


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
