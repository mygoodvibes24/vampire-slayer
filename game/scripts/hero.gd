extends CharacterBody3D
## The hero, Dominic: turns toward where he is told to go and walks, runs or sprints there, and
## fights with the silver sword and his boots. Input comes from main.gd: a stick in camera space, the
## attack button going down and up (a tap swings quick, up to three in a row; held, a heavy swing) and the
## kick button going down. What comes of a button is up to `_choose()`: who is near, where, and how fast
## he goes. Any move may follow any other: a press during one waits in `_queue` for its moment.
##
## A move takes him along by the clip's own steps (body_anim.gd), so his boots stay planted; when someone
## is within reach he turns to them and the step in is made shorter or longer to end at the right length.

signal swung(move: Dictionary) # blade or boot starts to move
signal struck(who: Node, point: Vector3, along: Vector3, swing: Dictionary) # it cut someone
signal footstep(loud: float)
signal drew # the sword leaves its scabbard
signal sheathed # and goes home
signal shot(from: Vector3, to: Vector3, who: Node, zone: String, normal: Vector3) # who: null when it met a wall or nothing
signal clicked # an empty gun

const WS = preload("res://scripts/world_scale.gd")
const HeroAnim = preload("res://scripts/hero_anim.gd")
const Swings = preload("res://scripts/swings.gd")
const Sheath = preload("res://scripts/sheath.gd")
const Pistol = preload("res://scripts/pistol.gd")
const Characters = preload("res://scripts/characters.gd")
const Street = preload("res://scripts/street.gd")

const ACCEL := [4.5, 9.0] # m/s/s off the mark (the first step is the slow one), and once he is going
const STOP := [5.5, 2.6] # m/s/s, and that much more for every m/s he is doing
const TURN := 15.0 # how eagerly he turns: the turn itself builds up and dies away
const SPIN_MOST := 9.0 # radians a second
const STICK_WALK := 0.72 # stick tilt up to here walks, past it he runs
const BUFFER := 0.45 # a tap this early still counts for the next swing
const CHAIN_KEEP := 0.4 # the row of quick swings goes on if the next comes this soon after the last
const STILL := 3.2 # and before that he stands dead still this long, gun and sword low, not even reloading
const CALM := 4.0 # seconds without a swing, and nobody near, before he puts the sword away
const NEAR := 3.6 # metres: a vampire this close keeps it in his hand
const SEES := 9.0 # metres: his eyes go to a vampire this near while he is armed

enum { MOVE, SWING }

var model: Node3D
var anim := HeroAnim.new()
var mats: Array[ShaderMaterial] = []
var stick := Vector2.ZERO # x right, y forward, length 0..1
var sprint := false
var cam_yaw := 0.0
var heading := PI # model yaw; the model faces +Z
var pace := 0.0
var ground_speed := 0.0
var _turn_v := 0.0 # radians a second
var _drag := 0.0 # after a hit the blade is still in him: seconds at a slower speed

var folk: Array = [] # the vampires he can hit (vampire.gd)
var state := MOVE
var swing := "" # the swing now playing
var swing_t := 0.0 # seconds into its clip
var swing_r := 0.0 # seconds since it began (swings.gd says which moment of the clip that is)
var _lead := 0.0 # added to the wind-up while the sword is still coming off his back
var calm := 0.0 # seconds since the last of the fighting
var target: Node3D
var freeze := 0.0 # hit-stop: seconds both blade and wound stand still
var hits := {} # who this swing has already cut
var _press := -1.0 # seconds the button has been down, -1 when up
var _queue: Array = [] # [what, seconds it has waited]: "quick", "heavy", "kick" or "shot"; two at most
var _row := 0 # quick swings so far in this row
var _kicks := 0 # and kicks
var _since := 9.0 # seconds since the last swing ended
var _k := 1.0
var _extra := 0.0 # metres
var _gone := 0.0 # of `extra`, metres
var _real := 0.0 # seconds since it began, by the clock on the wall
var _dir := 1.0 # -1: this one goes out behind him
var _aim_yaw := 0.0
var _foot_low := {}

var pistol: Pistol
var aiming := false # GUN is held: over the shoulder, and he goes sideways and back with his eyes on it
var aim_at = null # what the middle of the picture lies on (main.gd), while he aims
var _gun := -1.0 # seconds GUN has been down, -1 when up
var _shot_since := false # this hold has already fired, so letting go does not
var _pull := 0 # shots asked for while aiming
var _stay := 0.0 # seconds the aim stays up after GUN is let go
var _since_shot := 9.0
var _hip := {} # a quick shot on the move or standing: {who, t, done}
var _after := {} # one down that he runs up to, to finish: {who, t}
var _held_at := Vector3.ZERO # where the one he has by the throat ends up
var _held_yaw := 0.0
var _near_one: Node3D = null
var _back := false # he walks backwards


func _init() -> void:
	name = "Hero"
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 11 # walls, props, vampires
	wall_min_slide_angle = 0.0
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.30
	s.height = WS.HERO_H
	c.shape = s
	c.position.y = WS.HERO_H * 0.5
	add_child(c)


func setup(spill: Texture2D) -> void:
	model = Characters.make("hero")
	add_child(model)
	anim.setup(model, spill)
	mats = Characters.dress(model, "hero", spill)
	pistol = anim.pistol
	anim.sheath.drew.connect(func(): drew.emit())
	anim.sheath.sheathed.connect(func(): sheathed.emit())
	anim.update(0.0, 0.0)
	model.scale = Vector3.ONE * (WS.HERO_H / posed_height())
	anim.measure_gaits()


## Feet to hair top in the current pose at model scale 1 (hair top from the rest mesh over the head bone).
func posed_height() -> float:
	var sk := anim.skel
	var head := anim.joint("Head")
	var mi: MeshInstance3D = sk.get_node("Mesh")
	var over := mi.mesh.get_aabb().end.y - sk.get_bone_global_rest(head).origin.y
	var foot := minf(sk.get_bone_global_pose(anim.joint("LeftToeBase")).origin.y, sk.get_bone_global_pose(anim.joint("RightToeBase")).origin.y)
	var rest_foot := sk.get_bone_global_rest(anim.joint("LeftToeBase")).origin.y
	return sk.get_bone_global_pose(head).origin.y + over - (foot - rest_foot)


# ---------------------------------------------------------------- the buttons
func attack_down() -> void:
	if aiming and _gun >= 0.0: # GUN is held: this is the trigger
		_pull = mini(_pull + 1, 2)
		return
	_lower() # (let go already: the sword it is)
	_press = 0.0


func attack_up() -> void:
	if _press >= 0.0:
		_ask("quick")
	_press = -1.0


func kick_down() -> void:
	_lower()
	_ask("kick")


## GUN: a tap fires at once at whoever is before him, whatever he is doing; held, he aims, and letting go fires.
func gun_down() -> void:
	_gun = 0.0
	_shot_since = false


func gun_up() -> void:
	if _gun < 0.0:
		return
	if aiming:
		if not _shot_since:
			_pull = mini(_pull + 1, 2)
		_stay = 0.9
	else:
		_ask("shot")
	_gun = -1.0


func reload_down() -> void:
	if state == MOVE and pistol.reload < 0.0 and pistol.rounds < Pistol.ROUNDS:
		_hip.clear()
		calm = 0.0
		if pistol.mode == Pistol.HAND:
			pistol.begin_reload()
		else:
			pistol.draw()


## The gun comes down (another button, a menu).
func _lower() -> void:
	aiming = false
	_gun = -1.0
	_stay = 0.0
	_pull = 0


## Forgets the buttons and anything waiting (pause, menu, focus lost).
func attack_clear() -> void:
	_press = -1.0
	_queue.clear()
	_lower()


## The same button twice is asked for once; two different ones follow each other.
func _ask(what: String) -> void:
	if what == "shot" and pistol.rounds > 0 and pistol.reload < 0.0: # his hand goes to it at once, whatever the rest of him is doing
		pistol.draw()
	if not _queue.is_empty() and _queue[-1][0] == what and (what != "shot" or _queue.size() > 1):
		_queue[-1][1] = 0.0
		return
	if _queue.size() > 1:
		_queue.pop_back()
	_queue.append([what, 0.0])


func attacking() -> bool:
	return state == SWING or _press >= 0.0 or not _queue.is_empty() or aiming or not _hip.is_empty() or not _after.is_empty()


func _button(delta: float) -> void:
	if _press >= 0.0:
		_press += delta
		if _press >= Swings.HOLD:
			_press = -1.0
			_ask("heavy")
	if _gun >= 0.0:
		_gun += delta
		if _gun > Swings.TAP and not aiming and (state == MOVE or swing_r >= Swings.ALL[swing].chain):
			aiming = true
			_pull = 0
			_hip.clear()
			_queue.clear()
			_press = -1.0
			if state == SWING:
				_stop_swing(0.3)
	elif aiming:
		_stay -= delta
		if _stay <= 0.0 and _pull == 0:
			_lower()
	if not _queue.is_empty():
		_queue[0][1] += delta
		if _queue[0][1] > BUFFER:
			_queue.pop_front()


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_button(delta)
	if freeze > 0.0:
		var held := minf(freeze, delta)
		freeze -= held
		delta -= held
		if delta < 0.0005:
			return
	if _drag > 0.0:
		_drag -= delta
		delta *= 0.45
	_since += delta
	_since_shot += delta
	if state == MOVE and not _queue.is_empty() and (_hip.is_empty() or _hip.done):
		var n := _choose()
		if n != "":
			_begin(n)
	_gunwork(delta)
	_watch()
	if state == SWING:
		_swing(delta)
	elif not _after.is_empty():
		_run_up(delta)
	else:
		_move(delta)
	_steps()


## Which move the next button in the queue means, here and now; `target` is who it is for.
func _choose() -> String:
	var what: String = _queue.pop_front()[0]
	var flowing := state == SWING
	if _since > CHAIN_KEEP and not flowing:
		_row = 0
		_kicks = 0
	target = null
	if what == "shot":
		return _choose_shot(flowing)
	if what != "kick": # someone at his mercy comes first
		var low := _at_mercy(Swings.RUN_UP)
		if low != null:
			_row = 0
			_kicks = 0
			if _flat(low.global_position - global_position) > (Swings.NECK if low.kneeling() else Swings.PIN):
				_after = {"who": low, "t": 0.0}
				if state == SWING:
					_stop_swing(0.2)
				return ""
			target = low
			if low.kneeling():
				if _grab_at(low, true):
					return "ref_grab_wall"
				if what == "heavy":
					_grab_at(low, false)
					return "ref_grab_road"
				return "ref_behead"
			return "ref_stab_pin"
		var reeling := find_target(false, Swings.WALL + 0.4)
		if reeling != null and reeling.reeling() and _grab_at(reeling, true):
			target = reeling
			_row = 0
			_kicks = 0
			return "ref_grab_wall"
	if what == "kick":
		_row = 0
		if state == MOVE and sprint and pace > Swings.SPRINT_KICK:
			_kicks = 0
			target = find_target(false, Swings.ALL.ref_kick_fly.reach, 0.6)
			return "ref_kick_fly"
		if not (flowing and swing in Swings.KICKS):
			_kicks = 0
		var n: String = Swings.KICKS[_kicks % Swings.KICKS.size()]
		_kicks += 1
		target = find_target(true, Swings.ALL[n].reach)
		return n
	_kicks = 0
	if what == "heavy":
		_row = 0
		if _crowd(Swings.CROWD) >= 2:
			return "ref_spin"
		target = find_target(flowing)
		return "ref_heavy"
	var n: String = Swings.QUICK[_row % Swings.QUICK.size()]
	_row += 1
	var back := _behind()
	if back != null:
		target = back
		return "ref_stab_back"
	target = find_target(flowing)
	return n


## Where he would hold `v` by the throat: flat against a wall close behind him (`wall`; false if there is none), or
## on the road a little farther on.
func _grab_at(v: Node3D, wall: bool) -> bool:
	var to: Vector3 = (v.global_position - global_position) * Vector3(1, 0, 1)
	var d := to.normalized()
	if not wall:
		_held_yaw = atan2(d.x, d.z)
		_held_at = v.global_position + d * 0.30
		return true
	var from: Vector3 = v.global_position + Vector3.UP * 1.1
	var q := PhysicsRayQueryParameters3D.create(from, from + d * Swings.WALL, 3)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or absf(hit.normal.y) > 0.3:
		return false
	var n := (hit.normal * Vector3(1, 0, 1) as Vector3).normalized()
	if n.dot(-d) < 0.75:
		return false
	# straight ahead of him, once he is square to the wall
	var at: Vector3 = hit.position + n * 0.24
	var side := n.cross(Vector3.UP)
	at += side * clampf(side.dot(global_position - at), -0.6, 0.6)
	q.from = Vector3(at.x, from.y, at.z) + n * 0.5
	q.to = q.from - n * 1.0
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty(): # (a doorway or a corner)
		return false
	_held_yaw = atan2(-n.x, -n.z)
	_held_at = Vector3(at.x, v.global_position.y, at.z)
	return true


## At a run to one who is down, and the end of it; pulling the stick away, or his getting up, calls it off.
func _run_up(delta: float) -> void:
	var v: Node3D = _after.who
	var to: Vector3 = v.global_position - global_position
	var yaw := atan2(to.x, to.z)
	_after.t += delta
	if not (v.kneeling() or v.lying()) or _after.t > 1.1 or aiming or not _queue.is_empty() or (stick.length() > 0.3 and absf(wrapf(_stick_yaw() - yaw, -PI, PI)) > 1.2):
		_after.clear()
		_move(delta)
		return
	if _flat(to) < (Swings.NECK if v.kneeling() else Swings.PIN) * 0.85:
		_after.clear()
		target = v
		_begin("ref_behead" if v.kneeling() else "ref_stab_pin")
		return
	if v.lying():
		v.held = 0.1
	var was := [stick, sprint]
	var way := Vector3(sin(yaw), 0, cos(yaw)).rotated(Vector3.UP, -cam_yaw)
	stick = Vector2(way.x, -way.z)
	sprint = true
	_move(delta)
	stick = was[0]
	sprint = was[1]


## One on his knees or on the ground right before him, with nobody on his feet nearer.
func _at_mercy(reach := 0.0) -> Node3D:
	var up := find_target(false)
	var most := _flat(up.global_position - global_position) + 0.1 if up != null else 9.0
	var best: Node3D = null
	for v in folk:
		if not (v.kneeling() or v.lying()):
			continue
		var to: Vector3 = v.global_position - global_position
		var d := _flat(to)
		if d < minf(most, maxf(reach, Swings.NECK if v.kneeling() else Swings.PIN)) and absf(wrapf(atan2(to.x, to.z) - heading, -PI, PI)) < 1.9:
			best = v
			most = d
	return best


## A press of GUN: which shot, and at whom. "" is the quick one over whatever his legs are doing.
func _choose_shot(flowing: bool) -> String:
	var was := swing if flowing else ""
	_row = 0
	_kicks = 0
	if pistol.rounds <= 0:
		if pistol.reload < 0.0:
			clicked.emit()
			pistol.draw()
		return ""
	pistol.end_reload()
	target = null
	var cutting: bool = was != "" and not Swings.ALL[was].has("limb") and not Swings.ALL[was].has("fire")
	if was in ["ref_kick", "ref_kick_again", "ref_kick_fly"]:
		for v in hits: # the one he has just kicked, before he lands
			if v.alive():
				target = v
		if target == null:
			target = gun_target()
		return "ref_shot_air"
	if was == "ref_spin":
		target = gun_target(true)
		return "ref_shot_spin"
	var low := _at_mercy()
	if low != null and low.lying():
		target = low
		return "ref_shot_pin"
	if cutting: # the blade in one, the gun on another beside or behind him
		for v in folk:
			var to: Vector3 = v.global_position - global_position
			if v.standing() and not hits.has(v) and _flat(to) < Swings.BESIDE and absf(wrapf(atan2(to.x, to.z) - heading, -PI, PI)) > 0.8:
				if target == null or _flat(to) < _flat(target.global_position - global_position):
					target = v
		if target != null:
			return "ref_shot_side"
	target = gun_target()
	if target != null and _flat(target.global_position - global_position) < Swings.REACH and (flowing or stick.length() < 0.3):
		return "ref_shot_close" if flowing or _since < CHAIN_KEEP else "ref_shot"
	if flowing and stick.length() < 0.3:
		return "ref_shot"
	_hip = {"who": target, "t": 0.0, "done": false, "yaw": _stick_yaw() if stick.length() > 0.3 else (cam_yaw + PI)}
	if state == SWING:
		_stop_swing(0.25)
	return ""


## Who a quick shot goes to: the best mix of near and straight ahead (of the stick, him or the camera) that he can
## see; `any`: all round him.
func gun_target(any := false) -> Node3D:
	var face := _stick_yaw() if stick.length() > 0.3 else heading
	var best: Node3D = null
	var least := 99.0
	for v in folk:
		if not v.alive():
			continue
		var to: Vector3 = v.global_position - global_position
		var d := _flat(to)
		var yaw := atan2(to.x, to.z)
		var off := minf(absf(wrapf(yaw - face, -PI, PI)), absf(wrapf(yaw - cam_yaw - PI, -PI, PI)) + 0.05)
		if d > Swings.GUN_REACH or (off > Swings.GUN_CONE and not any and d > 1.6):
			continue
		var score := d * (1.0 if v.standing() else 1.5) + off * (3.0 if any else 9.0)
		if score < least and _sees(v):
			best = v
			least = score
	return best


func _sees(v: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.45, v.chest_at(), 3)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## The pistol's part of a frame outside the moves: up when he aims or a quick shot is due, its trigger, the reload,
## and away when the fight is over.
func _gunwork(delta: float) -> void:
	if state == SWING:
		return
	pistol.want_up = false
	if aiming:
		calm = 0.0
		pistol.draw()
		if pistol.reload < 0.0 and pistol.rounds > 0:
			pistol.style = "eye"
			pistol.point = aim_at if aim_at != null else global_position + Vector3.UP * 1.5 + Vector3(sin(cam_yaw + PI), 0, cos(cam_yaw + PI)) * 20.0
			pistol.want_up = true
		if _pull > 0:
			if pistol.rounds <= 0:
				_pull = 0
				_shot_since = true
				if pistol.reload < 0.0:
					clicked.emit()
					pistol.begin_reload()
			elif pistol.ready() and _since_shot > Swings.SHOT_EVERY and pistol.strain < 0.10:
				_pull -= 1
				_shot_since = true
				if _gun < 0.0:
					_stay = 0.9
				shoot(1.0)
	elif not _hip.is_empty():
		calm = 0.0
		_hip.t += delta
		pistol.draw()
		pistol.style = "eye" # (up where it can be seen past his shoulder)
		if _hip.who != null and (_hip.who.alive() or _hip.done):
			pistol.point = _hip.who.chest_at()
		elif not _hip.done or pistol.point == null:
			pistol.point = global_position + Vector3.UP * 1.35 + Vector3(sin(_hip.yaw), 0, cos(_hip.yaw)) * 14.0
		pistol.want_up = true
		if not _hip.done and pistol.ready() and _since_shot > Swings.SHOT_EVERY and pistol.strain < 0.12:
			_hip.done = true
			_hip.t = 0.0
			shoot(1.0)
		if (_hip.done and _hip.t > 0.42) or _hip.t > 1.2:
			_hip.clear()
	if pistol.mode != Pistol.HAND or aiming and pistol.rounds > 0 or not _hip.is_empty():
		return
	if pistol.rounds == 0 and _since_shot > 0.45:
		pistol.begin_reload()
	elif pistol.rounds < Pistol.ROUNDS and _since_shot > 1.7 and calm > (1.2 if _someone(NEAR) else STILL) and not _someone(2.8):
		pistol.begin_reload()
	elif calm > STILL + 0.2 and pistol.reload < 0.0 and pistol.rounds == Pistol.ROUNDS and not _someone(NEAR):
		pistol.stow()


func _someone(near: float) -> bool:
	for v in folk:
		if v.alive() and v.global_position.distance_to(global_position) < near:
			return true
	return false


## The gun goes off now, along its barrel to what it is laid on.
func shoot(more: float) -> void:
	if pistol.rounds <= 0:
		clicked.emit()
		return
	var from := pistol.muzzle()
	var d := ((pistol.point as Vector3) - from).normalized()
	if ((pistol.point as Vector3) - from).length() < 0.06:
		d = (pistol.gun.global_transform.basis.z).normalized()
	var shoulder := global_position + Vector3.UP * 1.42
	var space := get_world_3d().direct_space_state
	# (from behind the muzzle, so that a wall or a man it is held against is not missed)
	var start := from - d * minf(0.35, Vector2(from.x - shoulder.x, from.z - shoulder.z).length())
	var end := start + d * 90.0
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, end, 3))
	var normal := Vector3.ZERO
	if not wall.is_empty():
		end = wall.position
		normal = wall.normal
	var who: Node = null
	var zone := ""
	for v in folk:
		if not v.alive():
			continue
		var s: Array = v.shot_by(start, end)
		if not s.is_empty():
			end = s[0]
			zone = s[1]
			who = v
			normal = -d
	pistol.fired()
	_since_shot = 0.0
	calm = 0.0
	if who != null:
		who.hurt(Swings.SHOT[zone] * more, false, end, d, global_position, 0.0, zone, "shot")
	shot.emit(from, end, who, zone, normal)


## Out of a move before its end.
func _stop_swing(secs: float) -> void:
	state = MOVE
	_since = 0.0
	swing = ""
	pistol.want_up = false
	anim.ease_from_here(secs)


func _crowd(near: float) -> int:
	var n := 0
	for v in folk:
		if v.standing() and v.global_position.distance_to(global_position) < near:
			n += 1
	return n


## The nearest vampire, if he is within reach behind him (and he is not being turned to him).
func _behind() -> Node3D:
	var best: Node3D = null
	var best_d: float = Swings.REACH
	for v in folk:
		var d := _flat(v.global_position - global_position)
		if v.standing() and d < best_d:
			best = v
			best_d = d
	if best == null:
		return null
	var way := atan2(best.global_position.x - global_position.x, best.global_position.z - global_position.z)
	if absf(wrapf(way - heading, -PI, PI)) < Swings.BEHIND or (stick.length() > 0.3 and absf(wrapf(way - _stick_yaw(), -PI, PI)) < Swings.CONE):
		return null
	return best


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


## Sword in hand, his eyes go to the next one: whoever is nearest that he can see. Not while he strikes,
## and never to the one he stabs behind him.
func _watch() -> void:
	anim.watch = null
	if aiming or not _hip.is_empty():
		anim.watch = pistol.point
		return
	if state == SWING and Swings.ALL[swing].has("fire"):
		anim.watch = pistol.point if swing_t < Swings.ALL[swing].fire + 0.12 else null
		return
	if not (anim.sheath.armed() or pistol.out()) or (state == SWING and (swing == "ref_stab_back" or swing_t < Swings.ALL[swing].hit[1] + 0.06)):
		return
	var best_d := SEES
	for v in folk:
		var to: Vector3 = v.global_position - global_position
		var d := _flat(to) * (1.0 if v.standing() else 2.0) + absf(wrapf(atan2(to.x, to.z) - heading, -PI, PI)) * 0.5
		if v.alive() and d < best_d and absf(wrapf(atan2(to.x, to.z) - heading, -PI, PI)) < 1.8:
			best_d = d
			anim.watch = v.global_position + Vector3.UP * v.height * 0.9


func _stick_yaw() -> float:
	var dir := Vector3(stick.x, 0, -stick.y).normalized().rotated(Vector3.UP, cam_yaw)
	return atan2(dir.x, dir.z)


func _move(delta: float) -> void:
	var tilt := minf(stick.length(), 1.0)
	var up := clampf((_press - 0.06) / (Swings.HOLD - 0.06), 0.0, 1.0) if _press >= 0.0 else 0.0
	anim.raise = move_toward(anim.raise, up, delta * (4.5 if up > anim.raise else 5.0))
	_carry(delta)
	if aiming or not _hip.is_empty():
		_side_on(delta, tilt)
		return
	anim.backwards = false
	if tilt > 0.08:
		var target_pace := HeroAnim.SPRINT if sprint else (lerpf(0.7, HeroAnim.WALK, clampf(tilt / 0.5, 0, 1)) if tilt < STICK_WALK else HeroAnim.RUN)
		if _press > 0.12: # winding up a heavy swing slows him to a walk
			target_pace = minf(target_pace, HeroAnim.WALK)
		var yaw := _stick_yaw()
		var off := absf(wrapf(yaw - heading, -PI, PI))
		_turn(yaw, delta)
		anim.lead = wrapf(yaw - heading, -PI, PI)
		target_pace *= 0.3 if off > 1.9 else 1.0 # right about: he plants a boot and goes round it
		pace = move_toward(pace, target_pace, (lerpf(ACCEL[0], ACCEL[1], clampf(pace / 1.6, 0.0, 1.0)) if target_pace > pace else 9.0) * delta)
	else:
		_turn(heading, delta)
		anim.lead = 0.0
		pace = move_toward(pace, 0.0, (STOP[0] + pace * STOP[1]) * delta)
	velocity = Vector3(sin(heading), 0, cos(heading)) * pace
	var from := global_position
	# (moved by the frame's own time, not the physics tick's)
	_slide(velocity * delta)
	var step := global_position - from
	step.y = 0.0
	var before := ground_speed
	ground_speed = lerpf(ground_speed, step.length() / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta)) if pace > 0.02 else 0.0
	if delta > 0.0:
		anim.push = Vector2((ground_speed - before) / delta, ground_speed * _turn_v)
	if model != null:
		model.rotation.y = heading
		anim.update(delta, ground_speed)


## With his gun on something: his feet go where he is told, forwards, across or back, and as much of him as can
## stays turned to it. He never turns his back on it: past a quarter turn he walks backwards.
func _side_on(delta: float, tilt: float) -> void:
	var to: Vector3 = ((pistol.point if pistol.point != null else global_position + Vector3(sin(heading), 0, cos(heading))) as Vector3) - global_position
	var face := atan2(to.x, to.z)
	var way := _stick_yaw() if tilt > 0.08 else face
	var rel := wrapf(way - face, -PI, PI)
	var most := HeroAnim.WALK * 1.15
	if tilt > 0.08:
		if _back:
			_back = not (rel > -1.7 and rel < 0.9)
		else:
			_back = rel < -2.0 or rel > 1.25
		if not aiming and not _back and tilt >= STICK_WALK: # a quick shot does not slow a run
			most = HeroAnim.SPRINT if sprint else HeroAnim.RUN
		elif _back:
			most = HeroAnim.WALK
	var legs := wrapf(rel + PI, -PI, PI) if _back else rel
	if tilt <= 0.08:
		legs = -0.45 if aiming else clampf(wrapf(heading - face, -PI, PI), -1.3, 0.5)
	var to_yaw := face + clampf(legs, -1.75, 1.1)
	_turn(to_yaw, delta)
	most *= pow(clampf(cos(wrapf(to_yaw - heading, -PI, PI) * 1.4), 0.25, 1.0), 2.0) # (his feet have to come round first)
	pace = move_toward(pace, most * minf(tilt * 1.4, 1.0) if tilt > 0.08 else 0.0, (7.0 if tilt > 0.08 else 8.0) * delta)
	velocity = Vector3(sin(way), 0, cos(way)) * pace if tilt > 0.08 else velocity.normalized() * pace
	var from := global_position
	_slide(velocity * delta)
	var step := (global_position - from) * Vector3(1, 0, 1)
	ground_speed = lerpf(ground_speed, step.length() / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta)) if pace > 0.02 else 0.0
	anim.push = Vector2.ZERO
	anim.lead = 0.0
	anim.backwards = _back
	model.rotation.y = heading
	anim.update(delta, ground_speed)


## Round to `yaw`: a turn has to get going and has to be stopped again.
func _turn(yaw: float, delta: float) -> void:
	var parts := maxi(1, ceili(delta / 0.009))
	for i in parts:
		var h := delta / parts
		_turn_v += (wrapf(yaw - heading, -PI, PI) * TURN * TURN - _turn_v * TURN * 1.9) * h
		_turn_v = clampf(_turn_v, -SPIN_MOST, SPIN_MOST)
		heading = wrapf(heading + _turn_v * h, -PI, PI)


## On his back or in his hand: out as soon as the button is held, away when the fight is over.
func _carry(delta: float) -> void:
	calm += delta
	if _press > 0.1:
		calm = 0.0
		anim.sheath.draw()
	elif calm > CALM and anim.sheath.mode == Sheath.HAND and pistol.mode == Pistol.HOLSTER:
		for v in folk:
			if v.alive() and v.global_position.distance_to(global_position) < NEAR:
				return
		anim.sheath.stow()


## Moves by `m`, sliding along whatever is in the way.
func _slide(m: Vector3) -> void:
	for i in 3:
		var hit := move_and_collide(m)
		if hit == null:
			break
		var n := hit.get_normal()
		n.y = 0.0
		m = hit.get_remainder().slide(n.normalized() if n.length_squared() > 0.0001 else -m.normalized())
		m.y = 0.0
		pace = minf(pace, maxf(ground_speed + 0.4, 0.3))
		if m.length_squared() < 1e-8:
			break
	global_position.y = Street.ground_y(global_position.x, global_position.z)


# ---------------------------------------------------------------- the sword
## Who a move goes for: the nearest in front of where he is told to go (or faces), else in front of the
## camera; `any`: then also someone beside or behind him.
func find_target(any := false, reach := Swings.REACH, cone := Swings.CONE) -> Node3D:
	var face := _stick_yaw() if stick.length() > 0.3 else heading
	var looks := [[face, cone]]
	if stick.length() <= 0.3:
		looks.append([cam_yaw + PI, minf(Swings.CAM_CONE, cone)])
	if any:
		looks.append([heading, PI + 0.1])
	for look in looks:
		var best: Node3D = null
		var best_d := reach
		for v in folk:
			if not v.standing():
				continue
			var to: Vector3 = v.global_position - global_position
			var d := _flat(to)
			if d < best_d and absf(wrapf(atan2(to.x, to.z) - look[0], -PI, PI)) < look[1]:
				best = v
				best_d = d
		if best != null:
			return best
	return null


func _begin(n: String) -> void:
	var m: Dictionary = Swings.ALL[n]
	state = SWING
	swing = n
	swing_r = 0.0
	if m.has("pre") and anim.raise < 0.75:
		swing_r = -float(m.pre[0]) * (1.0 - anim.raise)
	swing_t = Swings.clip_at(m, swing_r)
	# a sword still on his back: he is already stepping in while his hand goes for it
	var at := Swings.strike(m)
	_lead = 0.0
	if m.has("fire"):
		_lead = maxf(pistol.lead() - (at - swing_r), 0.0)
		pistol.draw()
	elif not m.has("limb"): # (a kick leaves it where it is)
		_lead = maxf(anim.sheath.lead() - (at - swing_r), 0.0)
		anim.sheath.draw()
	calm = 0.0
	aiming = false
	_hip.clear()
	_after.clear()
	pistol.end_reload()
	pistol.want_up = false
	anim.backwards = false
	if m.has("down") and target != null:
		target.held = 1.1
	if m.has("grab"):
		if pistol.out():
			pistol.stow()
			_lead = maxf(_lead, 0.30)
		_closer(target)
		target.grabbed(m.grab, _held_at, _held_yaw + PI, _lead)
	hits.clear()
	_gone = 0.0
	anim.begin(0.15 if m.heavy else 0.12)
	anim.raise = 0.0
	var scl := model.scale.x
	_dir = m.get("dir", 1.0)
	var own := _root_z(n, 0.5 * (m.hit[0] + m.hit[1])) - _root_z(n, m.play[0][1])
	own *= scl * _dir
	_k = 1.0
	if target != null:
		var need: float = _flat((_held_at if m.has("grab") else target.global_position) - global_position) - m.ideal
		_aim()
		_extra = clampf(need - own, m.get("less", 0.0), m.extra)
		if need < own and _extra == 0.0:
			_k = clampf(need / maxf(own, 0.05), 0.1, 1.0)
	elif m.extra <= 0.0 or _dir < 0.0:
		_aim_yaw = heading
		_extra = 0.0
	else:
		_aim_yaw = _stick_yaw() if stick.length() > 0.3 else heading
		_extra = 0.12 + clampf(pace / HeroAnim.RUN, 0.0, 1.0) * 0.3
		_extra = minf(_extra, m.extra)
	# a big turn, or a hop to get there, takes its moment too
	var turn := (absf(wrapf(_aim_yaw - heading, -PI, PI)) - 0.7) * 0.09
	var hop := HeroAnim.hop_time(_extra) + 0.03 - (at - swing_r) if m.has("over") else 0.0
	_lead = maxf(_lead, maxf(turn, hop))
	_real = 0.0
	pace = 0.0
	_turn_v = 0.0
	anim.push = Vector2.ZERO
	anim.lead = 0.0


## Faces the one it is for, or has him square behind.
func _aim() -> void:
	if Swings.ALL[swing].has("grab"):
		_aim_yaw = _held_yaw
		return
	var to := target.global_position - global_position
	_aim_yaw = atan2(to.x, to.z) + (PI if _dir < 0.0 else 0.0) - anim.moves[swing].aim
	if swing in ["ref_shot_side", "ref_shot_spin"]: # no more of a turn than his arm needs
		var off := wrapf(_aim_yaw - heading, -PI, PI)
		_aim_yaw = heading + (0.0 if swing == "ref_shot_side" and off < 1.9 and off > -1.15 else off - clampf(off, -1.0, 1.7))


func _root_z(n: String, time: float) -> float:
	return HeroAnim.at(anim.moves[n].st.root, time).y


func _swing(delta: float) -> void:
	if _near_one != null and (_near_one != target or not Swings.ALL[swing].has("grab")):
		_closer(null)
	var m: Dictionary = Swings.ALL[swing]
	var was := swing_t
	var at := Swings.strike(m)
	swing_r += delta * (at / (at + _lead) if swing_r < at else 1.0)
	var from_t: float = m.play[0][1]
	var end_t: float = m.play[-1][1]
	swing_t = Swings.clip_at(m, swing_r)
	_real += delta
	calm = 0.0
	if was < m.hit[0] - 0.02 and swing_t >= m.hit[0] - 0.02:
		swung.emit(m)
	# turn to them until the blade comes round
	if target != null and target.alive() and swing_t < m.hit[0]:
		_aim()
	if swing_t < m.hit[1]:
		heading = lerp_angle(heading, _aim_yaw, 1.0 - exp(-24.0 * delta))
	model.rotation.y = heading
	# the ground this moment of the swing covers
	var scl := model.scale.x
	var land: float = lerpf(m.hit[0], m.hit[1], 0.4)
	var gone := _extra * (smoothstep(0.0, HeroAnim.hop_time(_extra), _real) if m.has("over") else smoothstep(from_t, land + 0.03, swing_t))
	var a := HeroAnim.at(anim.moves[swing].st.root, was)
	var b := HeroAnim.at(anim.moves[swing].st.root, swing_t)
	var local := Vector3((b.x - a.x) * scl, 0, (b.y - a.y) * scl * _k + (gone - _gone) * _dir)
	_gone = gone
	var from := global_position
	var before := _spacing()
	var move := local.rotated(Vector3.UP, heading)
	if m.has("over"): # his body comes over the foot he stands on
		move += anim.stray * (1.0 - exp(-22.0 * delta))
	_slide(move)
	# never shoulder past the one he is cutting
	if target != null and target.alive() and before >= 0.0 and not m.has("grab"):
		var now := _spacing()
		if now < 0.72 and now < before:
			global_position = from
	anim.swing(swing, swing_t, _k, _extra / scl, _gone / scl, _dir, delta)
	if m.has("fire"):
		_shot_move(m, was)
	elif m.has("grab"):
		_hold(m, was)
	else:
		_cut(m, was, swing_t)
	ground_speed = 0.0
	var next: float = m.chain
	if not _queue.is_empty() and _queue[0][0] == "shot":
		next = m.get("shot", m.chain)
	if swing_r >= next and not _queue.is_empty() and (_press < 0.0 or _queue[0][0] != "quick"):
		var n := _choose()
		if n != "":
			_begin(n)
		if n != "" or state == MOVE:
			return
	var walk := stick.length() > 0.3
	if (swing_r >= m.cancel and walk and _queue.is_empty() and _press < 0.0) or swing_r >= m.play[-1][0]:
		var ran := swing == "ref_kick_fly" and sprint
		state = MOVE
		_since = 0.0
		swing = ""
		pistol.want_up = false
		anim.ease_from_here(0.24 if walk else 0.4)
		pace = (HeroAnim.RUN if ran else HeroAnim.WALK) if walk else 0.0


## The gun in a move: on its target from the start, off at its moment, down again soon after.
func _shot_move(m: Dictionary, was: float) -> void:
	pistol.style = "close" if swing in ["ref_shot_close", "ref_shot_pin"] else "hip"
	if target != null and (target.alive() or was < m.fire):
		pistol.point = target.chest_at()
	elif was < 0.02 or pistol.point == null:
		pistol.point = global_position + Vector3.UP * 1.35 + Vector3(sin(heading), 0, cos(heading)) * 14.0
	pistol.want_up = swing_t < m.fire + 0.24
	if was < m.fire and swing_t >= m.fire:
		if pistol.up < 0.9: # (the arm is not there yet: hold everything until it is)
			swing_r -= swing_t - was
			swing_t = was
			return
		shoot(m.get("more", 1.0))
		freeze = m.stop


## His left hand is on its throat from the moment he reaches it until it is gone; the sword goes in once.
func _hold(m: Dictionary, was: float) -> void:
	var there: bool = is_instance_valid(target) and target.in_grip()
	anim.throat = target.throat() if there and swing_t > 0.08 and swing_t < 1.22 else null
	if was < m.hit[0] and swing_t >= m.hit[0] and there:
		var at: Vector3 = target.chest_at()
		var along := Vector3(sin(heading), 0, cos(heading))
		target.hurt(999.0, true, at - along * 0.10, along, global_position, 0.0, "body", "held")
		freeze = m.stop
		target.freeze = m.stop
		struck.emit(target, at - along * 0.10, along, m)


## Only the one in his grip may be nearer than two bodies stand apart; null once he has let go.
func _closer(v: Node3D) -> void:
	if is_instance_valid(_near_one):
		remove_collision_exception_with(_near_one)
		_near_one.remove_collision_exception_with(self)
	_near_one = v
	if v != null:
		add_collision_exception_with(v)
		v.add_collision_exception_with(self)


func _spacing() -> float:
	if target == null:
		return -1.0
	var d := target.global_position - global_position
	return Vector2(d.x, d.z).length()


## The blade where it is at `time` of the swing, in the world: [guard, tip].
func blade_at(time: float) -> Array:
	var p: Dictionary = anim.moves[swing].path
	var f: float = clampf((time - p.on) * HeroAnim.PATH_RATE, 0.0, p.hi.size() - 1.001)
	var i := int(f)
	var x := model.global_transform
	return [x * (p.lo[i] as Vector3).lerp(p.lo[i + 1], f - i), x * (p.hi[i] as Vector3).lerp(p.hi[i + 1], f - i)]


## And where it is now, as he is seen.
func blade_now() -> Array:
	var x: Transform3D = anim.sheath.sword.global_transform
	return [x * Vector3(0, 0, 0.10), x * Vector3(0, 0, 0.90)]


## Cuts whoever the blade passed through between two moments, once each per swing.
func _cut(m: Dictionary, was: float, now: float) -> void:
	var a: float = maxf(was, m.hit[0])
	var b: float = minf(now, m.hit[1])
	if b <= a:
		return
	var n := maxi(1, ceili((b - a) * HeroAnim.PATH_RATE))
	var last := blade_at(a)
	for i in range(1, n + 1):
		var e := blade_at(lerpf(a, b, float(i) / n))
		for v in folk:
			if hits.has(v) or not v.alive():
				continue
			var c: Array = v.touched_by(e[0], e[1], m.has("down"))
			if c.is_empty():
				continue
			hits[v] = true
			var along: Vector3 = (e[1] - last[1]).normalized()
			v.hurt(m.damage, m.heavy, c[0], along, global_position, m.get("shove", 0.0), c[1], "head off" if swing == "ref_behead" else ("kick" if m.has("limb") else "blade"))
			freeze = m.stop
			_drag = m.get("drag", 0.07)
			v.freeze = m.stop
			struck.emit(v, c[0], along, m)
		last = e


# ---------------------------------------------------------------- footsteps, for the sound
func _steps() -> void:
	if model == null:
		return
	for s in ["LeftFoot", "RightFoot"]:
		var y: float = anim.bone_at(s).origin.y
		var up: float = _foot_low.get(s, 0.0)
		if y > 0.17:
			_foot_low[s] = 1.0
		elif y < 0.125 and up > 0.5:
			_foot_low[s] = 0.0
			footstep.emit(clampf(maxf(ground_speed, 1.6 if state == SWING else 0.0) / HeroAnim.SPRINT, 0.15, 1.0))


func place(p: Vector3, yaw: float) -> void:
	global_position = Vector3(p.x, Street.ground_y(p.x, p.z), p.z)
	heading = yaw
	pace = 0.0
	ground_speed = 0.0
	_turn_v = 0.0
	_drag = 0.0
	state = MOVE
	swing = ""
	freeze = 0.0
	attack_clear()
	anim._pins.clear()
	anim._fade = 0.0
	anim.raise = 0.0
	anim.sheath.reset()
	pistol.reset()
	_hip.clear()
	_after.clear()
	_back = false
	_since_shot = 9.0
	anim.backwards = false
	aim_at = null
	anim.ready = 0.0
	calm = 0.0
	if model != null:
		model.rotation.y = yaw
