extends "res://scripts/doorman.gd"
## The doorman of The Lantern in his fight: a duel with a wall. Nothing light stops him. He warns slowly and strikes
## fast: a grab (his weight goes back, his left hand opens), a backhand (his shoulder turns away first), a stamp for
## whoever stays at his feet; and with a brass post, once half of him is gone, a sweep over the stones. Whatever misses
## leaves him `open()` for about a second, and only then heavy cuts and kicks get through: they fill `meter`, and full
## it brings him down on one knee. The third time is the end of him. door_fight.gd stages it all and shows it.
##
## For the hero, the camera and the shadows he is one of the `folk`, like vampire.gd; nobody but himself moves him.

signal warned(what: int) # a blow is on its way
signal lashed(what: int) # and here it is
signal missed(what: int) # it went past him: now is the time
signal caught # he has Dominic
signal threw
signal refused(point: Vector3, along: Vector3) # that did nothing to him
signal bitten(point: Vector3, much: float) # and that did
signal knelt(n: int)
signal rose
signal armed_himself
signal stamped(at: Vector3)
signal fell_back # he hits his doors
signal lay_down

enum { GRAB = 3, LIFT, LOOSE, BACK, SWEEP, STAMP, KNEE, PULL, REEL, FALL }
## what others ask of one of the folk: STAND, STAGGER, DODGE, BITE and, while he strikes, ATTACK (vampire.gd)
const STAND := 0
const STAGGER := 91
const DODGE := 92
const BITE := 93
var ATTACK: int:
	get: return state if state in [GRAB, LIFT, BACK, SWEEP, STAMP] else 94

const CLIPS := ["ref_doorman_grab", "ref_doorman_lift", "ref_doorman_loose", "ref_doorman_back", "ref_doorman_sweep", "ref_doorman_stamp", "ref_doorman_knee", "ref_doorman_pull", "ref_doorman_reel", "ref_doorman_fall"]
## clip seconds in which a blow of his can land, and in which he stands open after it
const LANDS := {GRAB: [1.02, 1.20], BACK: [0.68, 0.94], SWEEP: [0.86, 1.18], STAMP: [0.87, 0.90]}
const OPEN := {GRAB: [1.24, 2.46], LOOSE: [0.10, 1.40], BACK: [0.96, 1.72], SWEEP: [1.22, 2.12], STAMP: [0.98, 1.72]}
const AIMS := {GRAB: 0.86, BACK: 0.58, SWEEP: 0.74, STAMP: 0.70, PULL: 0.4} # till then he turns with him
const REACHES := Rect2(-2.1, 24.4, 10.3, 15.2) # x, z: the ground of the fight, an arm within
const STEPS := {GRAB: [0.92, 1.12], BACK: [0.58, 0.78], SWEEP: [0.76, 0.96]} # his foot is off the ground: it goes as far as it has to
const HURTS := {GRAB: 22.0, BACK: 18.0, SWEEP: 15.0, STAMP: 16.0}
const LET_GO := 1.56 # of the lift: Dominic leaves his hand
const REACH_FAR := 2.75 # metres: from here on he grabs
const ROUND_FAR := {BACK: 1.92, SWEEP: 2.15} # and as far as this his arm comes round, and the post
const FEET := 1.35 # and nearer than this one stands at his feet
const RING := 1.55 # metres round his boot that the stamp is felt
const GAP := [0.95, 0.60] # seconds between two of his blows: at first, and with the post
const TIRED := 0.55 # and that much more while Dominic gets up
const WALKS := 1.75 # times as fast as when he only walks
const HASTE := 2.3 # and after one who keeps away from him
const DOWN := 2.5 # seconds on his knee
const LAST := Vector3(11.2, 0, 32.0) # before his doors: there he goes down the third time
const MOST_ON_KNEE := 0.30 # so much of the next meter can be cut out of him there

var fence := Rect2(-4.0, 22.5, 14.1, 19.0) # x, z: and Dominic no farther than this (door_fight.gd sets it)
var ground := Rect2(-2.8, 23.7, 12.8, 16.7) # x, z: he goes no farther from his door than this
var fights := false
var meter := 0.0 # 0..1
var knees := 0
var shrugged := false # the last blow was nothing to him
var post := false # he has it
var ends := false # the third time: he stays down till he is finished
var over := false
var height := 2.30
var bulk := 1.75
var tough := true
var health := 3.0 # knees left, for whoever asks
var health_max := 3.0
var since_hit := 99.0
var freeze := 0.0
var held := 0.0
var apart := false
var told := Callable()
var pack: Node = null
var harmless := false
var mind := Mind.new()
var body: StaticBody3D # what stops the others
var post_at := Vector3(10.25, 0.15, 34.5)
var brass: MeshInstance3D # street.gd's
var step_t := 0.0
var burn_mat: ShaderMaterial
var _rest := 1.0
var _near := 0.0 # seconds he has had somebody at his feet
var _did: Array = []
var _next := -1 # what he is about to do, and how long he has been coming nearer for it
var _nears := 0.0
var _hit := false # this blow has landed
var _told_miss := false
var _more := 0.0 # metres the grab goes farther than its clip
var _gone := 0.0
var _arm_was: Array = []
var _jolt := Vector3.ZERO # how far a blow has bent him (a turn, world axes), and how fast
var _jolt_v := Vector3.ZERO
var _raged := false # this rage has brought him down already
var _tempo := 1.0
var _reeled := 0.0
var _fetch_t := 0.0
var _fetches := false # he is on his way to the post
var _hold_t := 0.0
var _far := {} # how far the hand comes, from where the clip begins
var brisk := 1.0 # how much faster than at ease he walks in a scene
var _brass_k := 0.0 # how far the post has come into his hand
var _brass_from := Transform3D()
var _veil := 0.0 # how much one sees through him
var _done := {} # of FALL: what has been told


class Mind:
	extends RefCounted
	var awake := true
	var sly := false
	var turn := 0.0
	func daunted(_d: float) -> void:
		pass
	func rouse(_s: float) -> void:
		pass


func setup(at: Vector3, facing: float) -> void:
	names = NAMES + CLIPS
	super(at, facing)
	burn_mat = Characters.vamp("doorman", {})[1]
	body = StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	(c.shape as CapsuleShape3D).radius = 0.46
	(c.shape as CapsuleShape3D).height = 2.2
	c.position.y = 1.1
	body.add_child(c)
	add_child(body)
	# where the hand is when the grab closes, ahead of where he stood
	var s := anim.clips[names[GRAB]] as Dictionary
	var r: Vector2 = BodyAnim.at(_clips[GRAB].root, 1.12) - BodyAnim.at(_clips[GRAB].root, 0.0)
	_far = {GRAB: r.y + anim.clip_bone(s, 1.12, "LeftHand").origin.z - anim.centre.y + 0.10}


func place(at: Vector3, facing: float) -> void:
	super(at, facing)
	anim._fade = 0.0
	anim._shown.clear()
	_gone = 0.0
	_more = 0.0
	_jolt = Vector3.ZERO
	_jolt_v = Vector3.ZERO
	freeze = 0.0
	_look = Vector2.ZERO
	_went = Vector3.ZERO
	_pose(0.0)


## Whole, at his place, with nothing in his hand.
func begin(at: Vector3, facing: float) -> void:
	ready_up()
	place(at, facing)


## The same, but from where he stands.
func ready_up() -> void:
	meter = 0.0
	knees = 0
	health = 3.0
	post = false
	ends = false
	over = false
	fights = false
	_brass_k = 0.0
	_fetches = false
	_fetch_t = 0.0
	_raged = false
	_did.clear()
	_next = -1
	_done.clear()
	_near = 0.0
	_rest = 0.9
	since_hit = 99.0
	visible = true
	model.visible = true
	mesh.material_override = mat
	body.process_mode = Node.PROCESS_MODE_INHERIT
	(body.get_child(0) as CollisionShape3D).set_deferred("disabled", false)
	_veil = 0.0
	lit(false)


# ---------------------------------------------------------------- one of the folk
func alive() -> bool:
	return visible and not over


func standing() -> bool:
	return alive() and not ends


func kneeling() -> bool:
	return alive() and ends and state == KNEE and _t > 0.55


func down() -> bool:
	return state == KNEE and _t > 0.12 and _t < DOWN + 0.12


## He lies in his doors.
func lies() -> bool:
	return state == FALL and _t > 3.3


func lying() -> bool:
	return false


func reeling() -> bool:
	return false


func in_grip() -> bool:
	return false


func breaks_off() -> bool:
	return false


func striking() -> bool:
	return LANDS.has(state) and _t < LANDS[state][1]


## His blow went past him, or he is on his knee: now it counts.
func open_now() -> bool:
	return down() or OPEN.has(state) and _t >= OPEN[state][0] and _t <= OPEN[state][1]


func chest_at() -> Vector3:
	return model.global_transform * anim.bone_at("Spine").origin


func face_at() -> Vector3:
	return model.global_transform * anim.bone_at("Head").origin + Vector3.UP * 0.08


func throat() -> Vector3:
	return model.global_transform * anim.bone_at("neck").origin


func middle() -> Vector3:
	return model.global_transform * anim.bone_at("Spine02").origin


## His limbs as they are now: [from, to, how thick, what].
func _limbs() -> Array:
	var x := model.global_transform
	var at := func(n: String) -> Vector3: return x * anim.bone_at(n).origin
	var l := [[at.call("neck"), at.call("Head") + Vector3.UP * 0.12, 0.17, "head"], [at.call("Hips"), at.call("Spine"), 0.40, "body"], [at.call("Spine"), at.call("neck"), 0.36, "body"]]
	for s in ["Left", "Right"]:
		var k: String = (s as String).to_lower()
		l.append([at.call(s + "Arm"), at.call(s + "ForeArm"), 0.16, k + " arm"])
		l.append([at.call(s + "ForeArm"), at.call(s + "Hand"), 0.13, k + " arm"])
		l.append([at.call(s + "UpLeg"), at.call(s + "Leg"), 0.20, k + " leg"])
		l.append([at.call(s + "Leg"), at.call(s + "Foot"), 0.15, k + " leg"])
	return l


func touched_by(a: Vector3, b: Vector3, _down := false) -> Array:
	var best := []
	var least := 0.05
	for l in _limbs():
		var p := Geometry3D.get_closest_points_between_segments(a, b, l[0], l[1])
		var d: float = p[0].distance_to(p[1]) - l[2]
		if d < least and (best.is_empty() or d < least - 0.05 or l[3] == "body"):
			least = d
			best = [p[1] + (p[0] - p[1]).normalized() * minf(l[2], p[0].distance_to(p[1])), l[3]]
	return best


func shot_by(a: Vector3, b: Vector3) -> Array:
	var best := []
	var least := INF
	for l in _limbs():
		var p := Geometry3D.get_closest_points_between_segments(a, b, l[0], l[1])
		if p[0].distance_to(p[1]) < l[2] * (1.25 if l[3] == "head" else 1.0):
			var d := a.distance_to(p[0]) + (0.0 if l[3] == "head" else 0.25)
			if d < least:
				least = d
				best = [p[0], l[3]]
	return best


## What a blow does to him: `meter` only while he stands open, and light cuts nothing at all.
func hurt(damage: float, heavy: bool, point: Vector3, along: Vector3, from: Vector3, _shove := 0.0, _zone := "body", how := "blade") -> void:
	since_hit = 0.0
	if over or ends or state in [REEL, FALL]:
		return
	var much := 0.0
	var is_open := open_now()
	var shot := how == "shot"
	var weighty := heavy or how == "kick"
	if state == KNEE:
		if meter < MOST_ON_KNEE:
			much = minf(0.02 if shot else 0.12 if heavy else 0.06 if weighty else 0.035, MOST_ON_KNEE - meter)
		is_open = true
	elif shot:
		much = 0.03 if is_open else 0.005
	elif weighty and hero.rage.on() and heavy and not _raged and state != LIFT:
		_raged = true
		much = 1.0
	elif weighty and is_open:
		much = 0.15 + (damage * 0.008 if heavy else 0.0)
	shrugged = much <= 0.0 and state != KNEE or shot and not is_open
	bend(along, (1.0 if weighty else 0.45) * (1.0 if is_open else 0.45), from)
	if shrugged:
		refused.emit(point, along)
	else:
		bitten.emit(point, much)
	meter = minf(meter + much, 1.0)
	if meter >= 1.0:
		_goes_down()


## He gives a little under it, from the hips up, and comes back.
func bend(along: Vector3, hard: float, from: Vector3) -> void:
	var way := (along * 0.6 + (global_position - from).normalized()) * Vector3(1, 0.3, 1)
	_jolt_v += Vector3.UP.cross(way.normalized()) * 3.4 * hard + Vector3.UP * along.cross((global_position - from).normalized()).y * 1.6 * hard


func shaken(_from: Vector3) -> void: # (nobody's roar shakes him)
	pass


func off_him(_speed: float) -> void: # Dominic has torn himself out of his hand
	if state == LIFT:
		loosened()


func grabbed(_clip: String, _to: Vector3, _yaw: float, _after: float) -> void:
	pass


func progress() -> float:
	return knees + meter


# ---------------------------------------------------------------- what he does
func _goes_down() -> void:
	knees += 1
	health = 3.0 - knees
	meter = 0.0
	if hero.held_by == self:
		hero.let_fall()
	_fetches = false
	if knees >= 3:
		ends = true
		_begin(REEL if _flat(LAST - global_position) > 0.35 else KNEE, 0.0, 0.26)
	else:
		_begin(KNEE, 0.0, 0.24)
	knelt.emit(knees)


func strike(what: int) -> void:
	_hit = false
	_told_miss = false
	_arm_was = []
	_gone = 0.0
	_more = 0.0
	_did.append(what)
	_next = -1
	_begin(what, 0.0, 0.30)
	warned.emit(what)


## Torn open, or shot in the face.
func loosened() -> void:
	_begin(LOOSE, 0.0, 0.12)
	_rest = 0.5


## The boot takes him off the sword (hero.gd's ref_door_stab): door_fight.gd begins this as the blade goes in.
func finish() -> void:
	over = true
	fights = false
	_done.clear()
	_begin(FALL, 0.02, 0.16)
	(body.get_child(0) as CollisionShape3D).set_deferred("disabled", true)


func _begin(what: int, at: float, ease_in: float) -> void:
	super(what, at, ease_in)
	_hold_t = 0.0
	_reeled = 0.0
	if what == WALK:
		_tempo = 1.0


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _way_to(p: Vector3) -> float:
	return wrapf(atan2(p.x - global_position.x, p.z - global_position.z) - yaw, -PI, PI)


## Where he may stand: his ground, and before the arch between the ropes; round the lamp post.
func clear_place(p: Vector3) -> Vector3:
	p.x = clampf(p.x, ground.position.x, ground.end.x)
	p.z = clampf(p.z, ground.position.y, ground.end.y)
	if p.x > 9.3 and absf(p.z - 32.0) > 1.7:
		if absf(p.z - 32.0) < 3.4:
			p.x = 9.0 if fights and not _fetches else 9.3
		else:
			p.x = minf(p.x, 8.7)
	if fights and state in [GRAB, LIFT]: # (never so near an edge that he would hold him out over it)
		var here := global_position
		p.x = clampf(p.x, minf(REACHES.position.x, here.x), maxf(REACHES.end.x, here.x))
		p.z = clampf(p.z, minf(REACHES.position.y, here.z), maxf(REACHES.end.y, here.z))
	return p


func _think(delta: float) -> void:
	if not fights or hero == null or hero.dead():
		if state == WALK and fights:
			guard()
		return
	_rest -= delta
	var to: Vector3 = hero.global_position - global_position
	var d := _flat(to)
	var off := _way_to(hero.global_position)
	_near = _near + delta if d < FEET else maxf(_near - delta * 2.0, 0.0)
	if hero.state in [hero.HURT, hero.HELD]:
		_rest = maxf(_rest, TIRED)
	if not post and progress() >= 1.5 and not _fetches:
		_fetches = true
	if _fetches:
		_fetch_t += delta
		var at := post_at + Vector3(-0.62, 0, -0.42) # (it stands before his right hand, he looks at the wall)
		if _flat(at - global_position) < 0.55 or _fetch_t > 6.0 and _flat(at - global_position) < 1.0 or _fetch_t > 12.0:
			if state == WALK:
				guard()
			yaw = lerp_angle(yaw, atan2(post_at.x - global_position.x, post_at.z - global_position.z) + 0.50, 1.0 - exp(-6.0 * delta))
			if absf(wrapf(atan2(post_at.x - global_position.x, post_at.z - global_position.z) + 0.50 - yaw, -PI, PI)) < 0.12:
				_fetch_t = 0.0
				_fetches = false
				_begin(PULL, 0.0, 0.30)
		else:
			walk_to(at)
		return
	if _rest <= 0.0 and absf(off) < 0.75 and hero.safe_t < 0.45 and hero.state not in [hero.HURT, hero.HELD]:
		if _near > 1.2 and (_did.is_empty() or _did[-1] != STAMP):
			strike(STAMP)
			return
		if d < REACH_FAR:
			if _next < 0:
				_next = _choose(d)
				_nears = 0.0
			if ROUND_FAR.has(_next) and d > ROUND_FAR[_next]:
				_nears += delta
				if _nears < 1.5:
					walk_to(clear_place(hero.global_position - to.normalized() * 1.2))
					return
				_next = GRAB if _holds(to.normalized()) else SWEEP if post else BACK
			strike(_next)
			return
	if d > 1.85:
		var goal := clear_place(hero.global_position - to.normalized() * 1.5)
		if _flat(goal - global_position) > (0.35 if state == WALK else 0.8):
			walk_to(goal)
		elif state == WALK:
			guard()
	elif state == WALK:
		guard()


## Is there ground under the place where he would hold him up?
func _holds(way: Vector3) -> bool:
	var at := hero.global_position - way * 1.4
	at.x = clampf(at.x, REACHES.position.x, REACHES.end.x)
	at.z = clampf(at.z, REACHES.position.y, REACHES.end.y)
	at += way * 1.85
	return fence.has_point(Vector2(at.x, at.z))


## Two grabs first, so that one learns what they are; then one or the other, never three times the same.
func _choose(d: float) -> int:
	var round_ := SWEEP if post else BACK
	var blows := _did.filter(func(q): return q != STAMP)
	if d < 1.25 and not post: # (too near for his hand to close on him)
		return BACK
	if not _holds(((hero.global_position - global_position) * Vector3(1, 0, 1)).normalized()):
		return round_
	if blows.size() < 2 and not post:
		return GRAB
	if post and not SWEEP in blows:
		return SWEEP
	if blows.size() >= 2 and blows[-1] == blows[-2]:
		return round_ if blows[-1] == GRAB else GRAB
	return round_ if randf() < 0.5 else GRAB


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if delta <= 0.0 or model == null or not visible:
		return
	since_hit += delta
	if not hero.rage.on():
		_raged = false
	if freeze > 0.0:
		freeze -= delta
		return
	step_t += delta
	if state == GUARD or state == WALK:
		_think(delta)
	var was := global_position
	var n: float = anim.clips[names[state]].len
	_turns(delta)
	var c: Dictionary = _clips[state]
	var go := Vector2.ZERO
	var run := 1.0
	if state == WALK:
		_tempo = move_toward(_tempo, (HASTE if _flat(hero.global_position - global_position) > 4.6 else WALKS) if fights else brisk, delta * 1.6)
		run = _tempo
	elif state == REEL:
		run = 1.5
		if _flat(LAST - global_position) < 0.22 or _reeled > 6.0:
			_begin(KNEE, 0.0, 0.22)
			c = _clips[KNEE]
			n = anim.clips[names[KNEE]].len
			run = 1.0
	_t += delta * run
	if state == KNEE and _t >= 1.2 and _t - delta < 2.6:
		_hold_t += delta
		if _t >= 2.6 and ends: # (his breath goes round and round)
			_t -= 1.4
	if _t >= n:
		if state in [GUARD, WALK, REEL]:
			go = BodyAnim.at(c.root, n) - _root
			_t -= n
			_root = BodyAnim.at(c.root, 0.0)
			if state == REEL:
				anim.ease_from_here(0.16)
		elif state == FALL:
			_t = n
		else:
			var was_ := state
			_begin(GUARD, 0.0, 0.5)
			_rest = GAP[1 if post else 0] * randf_range(0.8, 1.2)
			c = _clips[GUARD]
			if was_ == REACH:
				reached.emit()
			elif was_ == KNEE:
				rose.emit()
	var now := BodyAnim.at(c.root, _t)
	go += now - _root
	_root = now
	var m := Vector3(go.x, 0, go.y).rotated(Vector3.UP, yaw)
	if STEPS.has(state) and _more != 0.0: # (the long step is as long as it has to be)
		var g := _more * smoothstep(STEPS[state][0], STEPS[state][1], _t)
		m += Vector3(sin(yaw), 0, cos(yaw)) * (g - _gone)
		_gone = g
	global_position += m
	if state == GUARD:
		var mid: Vector3 = ((_boot.Left.at + _boot.Right.at) - (_wants("Left") + _wants("Right"))) * 0.5 * Vector3(1, 0, 1)
		global_position += mid * (1.0 - exp(-2.5 * delta))
	if state != FALL and state != REEL and fights and not ends:
		var in_ := clear_place(global_position) - global_position
		if state != PULL and not _fetches and _flat(in_) > 0.02:
			global_position += in_ * Vector3(1, 0, 1) * (1.0 - exp(-3.0 * delta))
	global_position.y = lerpf(global_position.y, Street.ground_y(global_position.x, global_position.z), 1.0 - exp(-14.0 * delta))
	model.rotation.y = yaw
	speed = ((global_position - was) * Vector3(1, 0, 1)).length() / delta
	_went = _went.lerp((global_position - was) / delta, 0.25)
	var left := delta
	while left > 0.0:
		var h := minf(left, 0.01)
		left -= h
		_jolt_v += (-_jolt * 260.0 - _jolt_v * 21.0) * h
		_jolt += _jolt_v * h
	_pose(delta)
	_brass(delta)
	_steps_aside(delta)
	_blows(delta)


## He turns with him while he winds up, and on his feet when he only stands.
func _turns(delta: float) -> void:
	if state == WALK and _to != null:
		var way: Vector3 = ((_to as Vector3) - global_position) * Vector3(1, 0, 1)
		if way.length() < 0.3 or not fights and way.length() < 0.5:
			guard()
		else:
			yaw += clampf(wrapf(atan2(way.x, way.z) - yaw, -PI, PI) * 3.0, -TURN * 1.7, TURN * 1.7) * delta
	elif fights and state == GUARD and not _fetches:
		var off := _way_to(hero.global_position)
		if absf(off) > 0.10:
			yaw += clampf(off * 4.0, -1.9, 1.9) * delta
	elif AIMS.has(state) and state != PULL and _t < AIMS[state]:
		yaw += clampf(_way_to(hero.global_position) * 6.0, -1.5, 1.5) * delta
		if state == GRAB:
			_more = clampf(_flat(hero.global_position - global_position) - 0.12 - _far[GRAB], -0.45, 0.42)
		elif state in [BACK, SWEEP]:
			_more = clampf(_flat(hero.global_position - global_position) - (1.55 if state == BACK else 1.75), -0.20, 0.28)
	elif state == REEL:
		_reels(delta)
	elif ends and state in [KNEE, FALL]: # (straight before them)
		yaw += clampf(wrapf(-PI * 0.5 - yaw, -PI, PI) * 4.0, -1.0, 1.0) * delta
		if state == FALL and _t > 0.95:
			global_position.z = move_toward(global_position.z, 32.0, delta * 0.5)
	elif state == LIFT and _t > 0.90 and _t < 1.50:
		yaw += clampf(wrapf(_throw_yaw - yaw, -PI, PI) * 7.0, -2.6, 2.6) * delta


var _throw_yaw := 0.0


## Backwards to his doors, by way of the gap between the ropes; and so that he falls through them.
func _reels(delta: float) -> void:
	_reeled += delta
	var goal := LAST
	if global_position.x < 9.4 and absf(global_position.z - 32.0) > 0.7 :
		goal = Vector3(minf(global_position.x + 0.6, 9.0), 0, 32.0)
	yaw += clampf(_way_to(global_position * 2.0 - goal) * 5.0, -2.6, 2.6) * delta


## Which way there is most room to throw him, out into the road rather than along the houses.
func _room_to_throw() -> float:
	var best := yaw
	var most := -INF
	var lens := Vector3.ZERO
	if get_viewport().get_camera_3d() != null:
		lens = ((get_viewport().get_camera_3d().global_position - global_position) * Vector3(1, 0, 1)).normalized()
	var space := get_world_3d().direct_space_state
	for i in range(-7, 8):
		var a := yaw + i * 0.16
		var way := Vector3(sin(a), 0, cos(a))
		var from := global_position + Vector3.UP * 0.7
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + way * 0.6, from + way * 6.5, 3 | 32))
		var room := 5.9 if hit.is_empty() else from.distance_to(hit.position) - 0.6
		var score := room - absf(i) * 0.08 - way.x * 0.8 - maxf(way.dot(lens), 0.0) * 3.5 # (not into the camera)
		if score > most:
			most = score
			best = a
	return best


## Does it land?
func _blows(_delta: float) -> void:
	if state == LIFT:
		_carries()
		return
	if state == FALL:
		_falls()
		return
	if state == PULL and not post and _t >= 0.94:
		post = true
		armed_himself.emit()
	if not LANDS.has(state):
		return
	var on: Array = LANDS[state]
	if _t >= on[0] - 0.05 and not _done.get(state, false):
		_done[state] = true
		lashed.emit(state)
	if _t < on[0]:
		_done.erase(state)
		_arm_was = []
	elif _t <= on[1] + 0.03 and not _hit:
		_strikes()
	if _t > on[1] + 0.03 and not _hit and not _told_miss:
		_told_miss = true
		missed.emit(state)


## The middle of his palm.
func palm() -> Vector3:
	var h := anim.bone_at("LeftHand")
	var x := model.global_transform
	var fingers := (x * h.origin - x * anim.bone_at("LeftForeArm").origin).normalized()
	return x * h.origin + fingers * 0.10


func wrist() -> Vector3:
	return model.global_transform * anim.bone_at("LeftHand").origin


## Where one stands to finish him.
func front() -> Vector3:
	return global_position + Vector3(sin(yaw), 0, cos(yaw)) * 1.66


func _strikes() -> void:
	var p := hero.global_position
	var low := p.y - Street.ground_y(p.x, p.z)
	match state:
		GRAB:
			var a := palm()
			var q := Geometry3D.get_closest_point_to_segment(a, p + Vector3.UP * 0.8, p + Vector3.UP * 1.6)
			if q.distance_to(a) < 0.46 and hero.lifted(self):
				_hit = true
				_throw_yaw = _room_to_throw()
				_begin(LIFT, 0.0, 0.10)
				caught.emit()
		STAMP:
			var at: Vector3 = model.global_transform * anim.bone_at("RightToeBase").origin
			if not _hit:
				_hit = true
				stamped.emit(at)
				if _flat(p - at) < RING and low < 0.22 and hero.struck_by(HURTS[STAMP], global_position, "shove"):
					pass
				else:
					_told_miss = true
					missed.emit(STAMP)
		_:
			var x := model.global_transform
			var a: Vector3 = x * anim.bone_at("RightForeArm").origin
			var b: Vector3 = x * anim.bone_at("RightHand").origin
			b += (b - a).normalized() * 0.20
			var room := 0.44
			var lo := p + Vector3.UP * 0.3
			var hi := p + Vector3.UP * 1.66
			if state == SWEEP:
				a = b
				b = brass.global_transform * Vector3(0, 0.03, 0)
				lo = p + Vector3.UP * 0.05
				hi = p + Vector3.UP * 0.75
				room = 0.40
			if not _arm_was.is_empty():
				for i in range(1, 7):
					var c0: Vector3 = (_arm_was[0] as Vector3).lerp(a, i / 6.0)
					var c1: Vector3 = (_arm_was[1] as Vector3).lerp(b, i / 6.0)
					var q := Geometry3D.get_closest_points_between_segments(c0, c1, lo, hi)
					if q[0].distance_to(q[1]) < room:
						if state == SWEEP and low > 0.26: # (he is over it)
							break
						if hero.struck_by(HURTS[state], global_position, "fist"):
							_hit = true
						break
			_arm_was = [a, b]


## He has him in his hand.
func _carries() -> void:
	if hero.held_by != self:
		return
	if hero.rage.on() and _t > 0.44: # (nobody throws him then)
		hero.taps = hero.TAPS
		return
	if _t >= LET_GO:
		var way := Vector3(sin(_throw_yaw), 0, cos(_throw_yaw))
		hero.flung(way, HURTS[GRAB])
		threw.emit()


func _falls() -> void:
	if _t > 2.74 and not _done.has("doors"):
		_done["doors"] = true
		fell_back.emit()
	if _t > 3.24 and not _done.has("down"):
		_done["down"] = true
		lay_down.emit()


## In his open doors all the light of the club falls on him.
func lit(yes: bool) -> void:
	for m in [mat, burn_mat]:
		m.set_shader_parameter("gain", 1.0 if yes else 1.25)
		m.set_shader_parameter("red_dir", Vector3(0.7, 0.7, 0.1) if yes else Vector3(-0.95, 0.15, -0.35))


## How far he is burnt, 0..1; gone at the end.
func burn(k: float) -> void:
	if k <= 0.0:
		return
	if mesh.material_override != burn_mat:
		mesh.material_override = burn_mat
		for m in [burn_mat, burn_mat.next_pass]:
			(m as ShaderMaterial).set_shader_parameter("veil", 0.0)
	for m in [burn_mat, burn_mat.next_pass]: # (from the wound outwards: his head and his claw go last)
		(m as ShaderMaterial).set_shader_parameter("burn_from", chest_at())
	for m in [burn_mat, burn_mat.next_pass]:
		(m as ShaderMaterial).set_shader_parameter("burn", k * 1.15)
	if k >= 1.0:
		model.visible = false
		visible = false


# ---------------------------------------------------------------- his body
func _eyes(delta: float) -> void:
	if state in [GUARD, WALK, REACH]:
		super(delta)
	else:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
	if _jolt.length() > 0.002: # (a blow goes through him)
		var inv := model.global_basis.inverse()
		var ax: Vector3 = (inv * _jolt)
		var by := clampf(ax.length(), 0.0, 0.30)
		ax = ax.normalized()
		for b in [["Spine02", 0.30], ["Spine01", 0.35], ["Spine", 0.35], ["Head", -0.5]]:
			anim.over(b[0], Quaternion(ax, by * b[1]))


func _claw() -> Vector2:
	match state:
		GRAB:
			return Vector2(smoothstep(0.16, 0.55, _t) * (1.0 - smoothstep(2.4, 2.9, _t)), smoothstep(1.08, 1.20, _t) * (1.0 - smoothstep(1.7, 2.1, _t)))
		LIFT:
			return Vector2(1.0 - smoothstep(1.9, 2.4, _t), 0.75 * (1.0 - smoothstep(LET_GO - 0.06, LET_GO + 0.02, _t)))
		LOOSE:
			return Vector2(1.0 - smoothstep(1.3, 1.8, _t), 0.0)
		STAMP:
			return Vector2(smoothstep(0.2, 0.5, _t) * (1.0 - smoothstep(1.4, 1.8, _t)), 0.0)
		FALL:
			return Vector2(smoothstep(0.0, 0.2, _t), 0.0)
		KNEE:
			return Vector2(0.6 * (1.0 - smoothstep(3.0, 3.6, _t)), 0.0)
		_:
			return super()


func _pose(delta: float) -> void:
	super(delta)
	var shut: float = 1.0 if post and not state == FALL else smoothstep(0.55, 0.75, _t) if state == PULL else 0.0
	if shut > 0.0: # his right hand round the brass
		for b in _bones:
			if not b[6]:
				var k: Array = b[4]
				model.get_node("Skeleton3D").set_bone_pose_rotation(b[0], (b[1] * Quaternion(b[3], deg_to_rad(k[1] * (1.0 - shut))) * Quaternion(b[2], deg_to_rad(lerpf(k[0], 62.0, shut)))).normalized())


## The post in his fist: by its neck, the foot of it out beyond his thumb. When he falls it drops from him.
func _brass(delta: float) -> void:
	if brass == null or not post:
		return
	if state == FALL and _t > 0.05:
		_drops(delta)
		return
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	var x := sk.global_transform
	var at := func(n: String) -> Vector3: return x * sk.get_bone_global_pose(sk.find_bone(n)).origin
	var hand: Vector3 = at.call("RightHand")
	var mid: Vector3 = at.call("RightHandMiddle1")
	var along := (mid - hand).normalized()
	var over_: Vector3 = ((at.call("RightHandIndex1") - at.call("RightHandPinky1")) as Vector3).normalized()
	var back := along.cross(over_).normalized() # (out of the back of a right hand)
	var way := (over_ * 0.62 + along * 0.78).normalized() # (the foot goes this way)
	var y := -way
	var z := back.slide(y).normalized()
	var to := Transform3D(Basis(y.cross(z), y, z), mid - back * 0.045 - along * 0.01 + way * 0.84)
	if _brass_k <= 0.0:
		_brass_from = brass.global_transform
	_brass_k = minf(_brass_k + delta * 6.0, 1.0)
	brass.global_transform = _brass_from.interpolate_with(to, smoothstep(0.0, 1.0, _brass_k))
	_drop_v = Vector3.ZERO


var _drop_v := Vector3.ZERO


func _drops(delta: float) -> void:
	var b := brass.global_transform
	_drop_v += Vector3.DOWN * 9.8 * delta
	b.origin += _drop_v * delta
	var flat_ := (b.basis.y * Vector3(1, 0, 1)).normalized()
	b.basis = Basis(Quaternion(b.basis.y.normalized(), flat_).slerp(Quaternion.IDENTITY, exp(-9.0 * delta))) * b.basis
	b.origin.y = maxf(b.origin.y, Street.ground_y(b.origin.x, b.origin.z) + 0.10)
	brass.global_transform = b.orthonormalized()


## Between the camera and Dominic he is seen through, as the others are (vampire.gd).
func _steps_aside(delta: float) -> void:
	var lens := get_viewport().get_camera_3d()
	if lens == null or over:
		return
	var want := 0.0
	if fights and lens.get("shy") != null:
		var from := lens.global_position
		var line := (hero.global_position - from) * Vector3(1, 0, 1)
		var to := (global_position - from) * Vector3(1, 0, 1)
		var along := to.dot(line.normalized())
		if along < line.length() - 0.3 and along > -0.6 and (to - line.normalized() * along).length() < 0.80:
			want = 0.42
	var was := _veil
	_veil = move_toward(_veil, want, delta * (8.0 if want > _veil else 5.0))
	if _veil == was and (_veil > 0.0) == (mesh.material_override == burn_mat):
		return
	for m in [burn_mat, burn_mat.next_pass]:
		(m as ShaderMaterial).set_shader_parameter("burn", 0.0)
		(m as ShaderMaterial).set_shader_parameter("veil", _veil)
	mesh.material_override = burn_mat if _veil > 0.0 else mat
