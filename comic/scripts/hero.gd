extends CharacterBody3D
## The hero, Dominic: turns toward where he is told to go and walks, runs or sprints there, and
## fights with the silver sword and his boots. Input comes from main.gd: a stick in camera space, the
## attack button going down and up (a tap swings quick, up to three in a row; held, a heavy swing) and the
## kick button going down. What comes of a button is up to `_choose()`: who is near, where, and how fast
## he goes. Any move may follow any other: a press during one waits in `_queue` for its moment.
##
## A move takes him along by the clip's own steps (body_anim.gd), so his boots stay planted; when someone
## is within reach he turns to them and the step in is made shorter or longer to end at the right length.

signal began(move: Dictionary) # a move begins: whoever it is meant for could see it coming
signal swung(move: Dictionary) # blade or boot starts to move
signal struck(who: Node, point: Vector3, along: Vector3, swing: Dictionary) # it cut someone
signal footstep(loud: float)
signal drew # the sword leaves its scabbard
signal sheathed # and goes home
signal shot(from: Vector3, to: Vector3, who: Node, zone: String, normal: Vector3) # who: null when it met a wall or nothing
signal clicked # an empty gun
signal leapt # off the ground
signal landed(hard: float) # and back on it: 0 a hop, 1 off a roof
signal dashed
signal hurt(damage: float, from: Vector3, how: String) # struck: "claw", "fist", "shove" or "bite"
signal grabbed(who: Node) # one has him by the shoulders
signal not_yet # RAGE was pressed, and it is not full
signal freed(who: Node) # and he has torn it off
signal died
signal bound # a bandage is on

const WS = preload("res://scripts/world_scale.gd")
const HeroAnim = preload("res://scripts/hero_anim.gd")
const Swings = preload("res://scripts/swings.gd")
const Sheath = preload("res://scripts/sheath.gd")
const Pistol = preload("res://scripts/pistol.gd")
const Characters = preload("res://scripts/characters.gd")
const Street = preload("res://scripts/street.gd")
const Leap = preload("res://scripts/leap.gd")
const Rage = preload("res://scripts/rage.gd")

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

const KNEE := 0.50 # metres: what is lower than this he steps on or over (leap.gd says how high he stands)
const RUN_TAP := 0.20 # seconds: RUN let go sooner than this is a dash, held it is only running
const DASH_EVERY := 1.05 # from the start of one dash to the next
const DASH := 3.0 # metres

const HEAD := 1.58 # metres: his head's joint, as he stands
const HEALTH := 100.0
const SAFE_AFTER := 1.0 # seconds after a blow that nothing else can touch him
const SAFE_DASH := 0.34 # and from the start of a dash
const TAPS := 5 # presses of anything to tear one of them off him
const BITES := [0.55, 5.0] # every so many seconds it costs him that much
const BITE_MOST := 2.4 # seconds, then it lets go by itself
const BANDAGES := 3 # the most he carries
const BANDAGE := 45.0 # what one gives back
const BIND := 1.25 # seconds it takes to put on

enum { MOVE, SWING, HURT, HELD, DEAD }

var model: Node3D
var anim := HeroAnim.new()
var mats: Array[ShaderMaterial] = []
var _eye_at := []
var _open := false # his mouth, by the rage
var _eye_way := Vector3.BACK
var stick := Vector2.ZERO # x right, y forward, length 0..1
var sprint := false
var cam_yaw := 0.0
var heading := PI # model yaw; the model faces +Z
var pace := 0.0
var ground_speed := 0.0
var _turn_v := 0.0 # radians a second
var _drag := 0.0 # after a hit the blade is still in him: seconds at a slower speed

var steps_out := Callable() # (one of them) -> bool: he saw the shot coming (pack.gd)
var folk: Array = [] # the vampires he can hit (vampire.gd)
var state := MOVE
var swing := "" # the swing now playing
var swing_t := 0.0 # seconds into its clip
var swing_r := 0.0 # seconds since it began (swings.gd says which moment of the clip that is)
var _lead := 0.0 # added to the wind-up while the sword is still coming off his back
var stroll := false # and he only walks: he does not run, leap or dash
var hands := Callable() # -> bool: his hands have something else to do here, and did it (the switch, cold_fight.gd)
var peace := false # among people who do him nothing yet: he strikes and shoots nobody (club_fight.gd)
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

var leap := Leap.new() # his feet off the ground
var carried := Vector3.ZERO # m/s of the car he stands on (traffic.gd)
var _run_t := -1.0 # seconds RUN has been down, -1 when up
var _dash := 0.0 # seconds a press of it still counts
var _dash_way := 0.0 # the yaw it goes
var _since_dash := 9.0
var _fly_was: Array = [] # where boot or blade was a moment ago, in the world: in the air he carries it along
var shape: CollisionShape3D

var health := HEALTH
var bandages := 1
var safe_t := 0.0 # seconds nothing can touch him
var held_by: Node3D # the one that has him
var taps := 0
var _act := "" # the clip of his hurt
var _act_t := 0.0
var _act_was := Vector2.ZERO
var _held_t := 0.0
var off_feet := false # and holds him up by the throat: the doorman (door_keeper.gd)
var _held_shot := false # GUN was pressed meanwhile
var _fall_costs := 0.0 # what it costs him when he comes down
var _bite_t := 0.0
var binding := -1.0 # seconds into putting on a bandage, -1: not
var since_hurt := 99.0
var rage := Rage.new() # his temper: rage.gd
var read := false # they have seen through him (pack.gd): then what strikes back at him counts in full, rage or not


func _init() -> void:
	name = "Hero"
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 11 # walls, props, vampires
	wall_min_slide_angle = 0.0
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.30
	s.height = WS.HERO_H - KNEE
	c.shape = s
	c.position.y = KNEE + s.height * 0.5
	add_child(c)
	shape = c
	leap.h = self
	rage.h = self


func setup(spill: Texture2D) -> void:
	model = Characters.make("hero")
	add_child(model)
	anim.setup(model, spill)
	mats = Characters.dress(model)
	pistol = anim.pistol
	anim.leap = leap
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
	if _tapped() or _busy_hands():
		return
	if aiming and _gun >= 0.0: # GUN is held: this is the trigger
		_pull = mini(_pull + 1, 2)
		return
	_lower() # (let go already: the sword it is)
	if peace: # (nobody to strike here: he draws it, and that says enough)
		anim.sheath.draw()
		calm = 0.0
		return
	_press = 0.0


func attack_up() -> void:
	if _press >= 0.0:
		_ask("quick")
	_press = -1.0


func _busy_hands() -> bool:
	return hands.is_valid() and hands.call()


## RAGE: out with it, if there is enough of it in him.
func rage_down() -> void:
	if not rage.let_out() and not _tapped(): # (held fast, any button helps)
		not_yet.emit()


func kick_down() -> void:
	if _tapped() or _busy_hands() or peace:
		return
	_lower()
	_ask("kick")


## GUN: a tap fires at once at whoever is before him, whatever he is doing; held, he aims, and letting go fires.
func gun_down() -> void:
	if off_feet and state == HELD and pistol.rounds > 0: # (into the one who holds him up)
		_held_shot = true
		return
	if _tapped() or peace:
		return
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


## JUMP.
func jump_down() -> void:
	if _tapped() or _busy_hands():
		return
	_lower()
	if stroll:
		return
	leap.want = Leap.EARLY if leap.air else Leap.LATER


## RUN: he runs from the moment it is down; let go at once, it was a dash.
func run_down() -> void:
	if _tapped():
		return
	_run_t = 0.0


func run_up() -> void:
	if _run_t >= 0.0 and _run_t < RUN_TAP and not stroll:
		_dash = Leap.LATER
	_run_t = -1.0


func reload_down() -> void:
	if _tapped():
		return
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
	_run_t = -1.0
	_dash = 0.0
	leap.want = 0.0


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
	return (state == SWING and not Swings.ALL[swing].has("dash")) or _press >= 0.0 or not _queue.is_empty() or aiming or not _hip.is_empty() or not _after.is_empty()


func _button(delta: float) -> void:
	if _run_t >= 0.0:
		_run_t += delta
	_dash -= delta
	_since_dash += delta
	if _press >= 0.0:
		_press += delta
		if _press >= Swings.HOLD:
			_press = -1.0
			_ask("heavy")
	if _gun >= 0.0:
		_gun += delta
		if _gun > Swings.TAP and not aiming and leap.wind < 0.0 and not leap.air and state != HURT and (state == MOVE or swing_r >= Swings.ALL[swing]["cancel" if Swings.ALL[swing].has("dash") else "chain"]):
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
		if state != SWING or not Swings.ALL[swing].has("air"): # (what he is asked in the air waits till he is down)
			_queue[0][1] += delta
		if _queue[0][1] > BUFFER:
			_queue.pop_front()


# ---------------------------------------------------------------- what is done to him
func dead() -> bool:
	return state == DEAD


## Metres his head is lower than when he stands, in a cut (the camera goes down with him).
func low() -> float:
	if state != SWING or leap.air or not anim.cuts(swing):
		return 0.0
	return clampf(HEAD - anim.bone_at("Head").origin.y * model.scale.x, 0.0, 0.42)


func reeling() -> bool:
	return state == HURT and not _act in ["ref_break", "ref_rage", "ref_rage_end"]


## Nothing touches him now: just struck, in the first half of a dash, or at an end he gives one of them.
func safe() -> bool:
	if safe_t > 0.0 or state == DEAD or state == HELD or rage.breaking():
		return true
	if state != SWING:
		return false
	var m: Dictionary = Swings.ALL[swing]
	return (m.has("dash") and _since_dash < SAFE_DASH) or m.has("grab") or m.has("down") or m.has("ends") or swing == "ref_behead"


## A blow, if it finds him: from which side decides how he takes it.
func struck_by(damage: float, from: Vector3, how: String) -> bool:
	if safe():
		return false
	var to := (from - global_position) * Vector3(1, 0, 1)
	var hard := how != "claw"
	var scratch: bool = rage.shrugs(how) and not read
	if rage.on() and not read:
		damage *= 0.7 if scratch else 0.85
	health -= damage
	since_hurt = 0.0
	rage.hurt(damage)
	safe_t = SAFE_AFTER + (0.6 if hard else 0.0)
	hurt.emit(damage, from, how)
	if health <= 0.0:
		_die()
		return true
	if scratch: # he does not even look at it
		safe_t = 0.55
		return true
	var off := wrapf(atan2(to.x, to.z) - heading, -PI, PI)
	var n := "ref_hurt_front"
	if absf(off) > 2.2:
		n = "ref_hurt_back"
	elif hard:
		n = "ref_thrown"
	elif absf(off) > 0.8:
		n = "ref_hurt_left" if off > 0.0 else "ref_hurt_right"
	var away := -to.normalized()
	var top: bool = leap.on_top()
	_taken(n)
	if n == "ref_thrown":
		heading = heading + off
	if hard and top: # off the car
		leap.launch(away * 3.6, 0.28)
		leap.jumped = false
	return true


## Out of whatever he was doing, into a clip of what happens to him.
func _taken(n: String) -> void:
	attack_clear()
	_hip.clear()
	_after.clear()
	_closer(null)
	anim.throat = null
	pistol.want_up = false
	pistol.end_reload()
	binding = -1.0
	leap.wind = -1.0
	target = null
	state = HURT
	swing = ""
	_since = 0.0
	calm = 0.0
	_act = n
	_act_t = 0.0
	_act_was = HeroAnim.at(anim.hurts[n], 0.0)
	pace = 0.0
	ground_speed = 0.0
	_turn_v = 0.0
	_drag = 0.0
	freeze = 0.0
	anim.raise = 0.0
	anim.begin(0.07)


## One hand has him by the throat and his feet are off the ground.
func lifted(who: Node3D) -> bool:
	if safe():
		return false
	leap.reset()
	anim.flying = false
	velocity = Vector3.ZERO
	_taken("ref_lifted")
	state = HELD
	held_by = who
	off_feet = true
	_held_shot = false
	taps = 0
	_held_t = 0.0
	_closer(who)
	grabbed.emit(who)
	return true


## It hangs him where its hand is. Any button often enough, or a shot, and he is loose.
var _hand_was := Vector3.ZERO


func _hangs(delta: float) -> void:
	_held_t += delta
	var to := held_by.global_position - global_position
	heading = lerp_angle(heading, atan2(to.x, to.z), 1.0 - exp(-14.0 * delta))
	model.rotation.y = heading
	var hand: Vector3 = held_by.palm()
	var went := hand - _hand_was if _held_t > 0.4 else Vector3.ZERO # (it goes on while he follows it)
	_hand_was = hand
	hand += went.limit_length(0.25)
	var neck: Vector3 = anim.bone_at("neck").origin * model.scale.x
	var at := hand - Vector3.UP * (neck.y - 0.02) - Vector3(neck.x, 0, neck.z).rotated(Vector3.UP, heading)
	at -= to.normalized() * Vector3(1, 0, 1) * 0.09
	at.x = clampf(at.x, held_by.fence.position.x, held_by.fence.end.x)
	at.z = clampf(at.z, held_by.fence.position.y, held_by.fence.end.y)
	at.y = maxf(at.y, Street.ground_y(at.x, at.z))
	global_position = global_position.lerp(at, 1.0 - exp(-(9.0 + 60.0 * minf(_held_t * 3.0, 1.0) + 240.0 * clampf(_held_t - 0.9, 0.0, 0.5)) * delta))
	global_position.y = maxf(global_position.y, Street.ground_y(global_position.x, global_position.z)) # (over the kerb)
	anim.throat = held_by.wrist() if not _held_shot else null
	if _held_shot:
		pistol.draw()
		pistol.style = "close"
		pistol.point = held_by.chest_at()
		pistol.want_up = true
	anim.act("ref_lifted", fposmod(_held_t, anim.clips["ref_lifted"].len), delta)
	if _held_shot and pistol.ready() or _held_t > 0.35 and taps >= TAPS:
		var who := held_by
		if _held_shot:
			shoot(1.0)
		_off(who, "ref_break")
		safe_t = SAFE_AFTER + 0.4
		freed.emit(who)


## Out of its hand, and down on to his feet.
func _off(who: Node3D, n: String) -> void:
	held_by = null
	off_feet = false
	_taken(n)
	var away := ((global_position - who.global_position) * Vector3(1, 0, 1)).normalized()
	leap.launch(away * 1.7, 0.03)
	leap.jumped = false
	who.off_him(5.2)


func let_fall() -> void:
	if state == HELD and off_feet:
		var who := held_by
		_off(who, "ref_hurt_front")
		safe_t = SAFE_AFTER
		freed.emit(who)


## It throws him, that way.
func flung(way: Vector3, costs: float) -> void:
	var who := held_by
	held_by = null
	off_feet = false
	_taken("ref_flung")
	heading = atan2(-way.x, -way.z)
	_closer(who) # (out past the arm that threw him)
	safe_t = 3.0
	_fall_costs = costs
	leap.launch(way * 6.4, 0.42)
	leap.jumped = false


## And he lands, on his back.
func _comes_down() -> void:
	_closer(null)
	safe_t = 2.0
	health -= _fall_costs
	since_hurt = 0.0
	rage.hurt(_fall_costs)
	hurt.emit(_fall_costs, global_position + Vector3(sin(heading), 0, cos(heading)), "thrown")
	_fall_costs = 0.0
	if health <= 0.0: # (and there he stays)
		health = 0.0
		state = DEAD
		_act = "ref_flung_dead"
		_act_was = HeroAnim.at(anim.hurts[_act], _act_t)
		died.emit()


## One of them leaps on him and has him.
func seized(who: Node3D) -> bool:
	if safe() or leap.air:
		return false
	_taken("ref_held")
	state = HELD
	held_by = who
	taps = 0
	_held_t = 0.0
	_bite_t = 0.0
	_closer(who)
	_bitten(8.0)
	if state == HELD:
		grabbed.emit(who)
	return true


func _bitten(damage: float) -> void:
	health -= damage
	since_hurt = 0.0
	rage.hurt(damage * 1.5)
	hurt.emit(damage, held_by.global_position, "bite")
	if health <= 0.0:
		_die()


## A press of anything while one has him; true: it went for that.
func _tapped() -> bool:
	if state != HELD:
		return state == DEAD
	taps += 1
	return true


func _held(delta: float) -> void:
	_held_t += delta
	_bite_t += delta
	var to := held_by.global_position - global_position
	heading = lerp_angle(heading, atan2(to.x, to.z), 1.0 - exp(-14.0 * delta))
	model.rotation.y = heading
	anim.act("ref_held", fposmod(_held_t, 0.72), delta)
	if taps >= TAPS and _held_t > 0.35:
		var who := held_by
		_taken("ref_break")
		held_by = null
		safe_t = SAFE_AFTER + 0.4
		who.off_him(5.2)
		freed.emit(who)
	elif _bite_t >= BITES[0]:
		_bite_t -= BITES[0]
		_bitten(BITES[1])
		if state == HELD and _held_t >= BITE_MOST:
			let_off()


## It lets go of him, or something else made it.
func let_off() -> void:
	var who := held_by
	held_by = null
	_taken("ref_hurt_front")
	safe_t = SAFE_AFTER + 0.4
	if is_instance_valid(who):
		who.off_him(0.0)
		freed.emit(who)


func _die() -> void:
	health = 0.0
	var who := held_by
	held_by = null
	_taken("ref_dead")
	state = DEAD
	if is_instance_valid(who):
		who.off_him(0.0)
	died.emit()


## Reeling, thrown, or on his way down for good.
func _hurting(delta: float) -> void:
	if _act == "ref_rage" and _act_t < Rage.ROAR and _act_t + delta >= Rage.ROAR:
		_roars()
	_act_t += delta
	if leap.air:
		if _act != "ref_dead":
			_act_t = minf(_act_t, 0.46 if _act == "ref_flung" else 0.30)
		if leap.fly(delta, null):
			landed.emit(leap.hard)
			if _act == "ref_flung":
				_act_t = 0.50
				_comes_down()
	var len: float = anim.clips[_act].len
	var now := HeroAnim.at(anim.hurts[_act], _act_t)
	var step := now - _act_was
	_act_was = now
	if not leap.air:
		_slide((Vector3(step.x, 0, step.y) * model.scale.x).rotated(Vector3.UP, heading), true)
	model.rotation.y = heading
	anim.act(_act, minf(_act_t, len - 0.001), delta)
	ground_speed = 0.0
	if state == DEAD or leap.air:
		return
	# (up again as soon as he wants something: nobody is held still by being hurt)
	var enough: float = {"ref_thrown": 0.80, "ref_flung": 1.34, "ref_break": 0.36, "ref_rage": Rage.FREE, "ref_rage_end": 0.05}.get(_act, 0.34)
	if _act_t >= len or (_act_t > enough and (stick.length() > 0.3 or not _queue.is_empty())):
		state = MOVE
		_act = ""
		anim.ease_from_here(0.26)


## It breaks out of him: he drops his shoulders, and roars. Those nearest are driven back a step.
func rages() -> void:
	var near: Array = rage.foes(9.0)
	var best: Node3D = null
	for v in near:
		if best == null or _flat(v.global_position - global_position) < _flat(best.global_position - global_position):
			best = v
	if state == HELD and is_instance_valid(held_by): # (off him)
		var who := held_by
		held_by = null
		off_feet = false
		who.off_him(5.2)
		freed.emit(who)
	_taken("ref_rage")
	if best != null: # (to his face)
		heading = atan2(best.global_position.x - global_position.x, best.global_position.z - global_position.z)


## The roar itself (_hurting()).
func _roars() -> void:
	for v in rage.foes(9.0):
		v.shaken(global_position)


## It has left him: if he has a moment to himself he stands, and sees his hand.
func spent() -> void:
	if state == MOVE and not leap.air and stick.length() < 0.1 and _queue.is_empty() and _press < 0.0 and not _someone(5.0) and not aiming and binding < 0.0:
		_taken("ref_rage_end")


## Their blood on him, 0..1, and how his face burns (main.gd).
func stained(_gore: float, _burns: float) -> void:
	pass # (nothing of theirs on him yet: the vampires are a later task)


## His eyes for eyes.gd, as the vampires' (vampire.gd): only in the rage, and not while he was human.
func eyes_burn() -> float:
	return rage.eyes()


func eyes_at() -> Array:
	var sk := anim.skel
	var h := sk.global_transform * sk.get_bone_global_pose(anim.joint("Head"))
	if _eye_at.is_empty():
		var r := sk.get_bone_global_rest(anim.joint("Head")).affine_inverse()
		for n in ["LeftEye", "RightEye"]:
			_eye_at.append(r * (sk.get_bone_global_rest(sk.find_bone(n)).origin + Vector3(0, 0, 0.012)))
		_eye_way = r.basis * Vector3.BACK
	var way := (h.basis * _eye_way).normalized()
	return [[h * _eye_at[0], way], [h * _eye_at[1], way]]


## BANDAGE: one of those he carries goes round his arm. He can walk meanwhile; anything else he does, or that is done
## to him, stops it, and the bandage is not lost.
func heal_down() -> void:
	if _tapped() or state != MOVE or leap.air or bandages <= 0 or health >= HEALTH or binding >= 0.0:
		return
	attack_clear()
	_hip.clear()
	pistol.end_reload()
	pistol.stow()
	binding = 0.0


func _bind(delta: float) -> void:
	if binding < 0.0:
		return
	if state != MOVE or leap.air or _press >= 0.0 or not _queue.is_empty() or aiming or _gun >= 0.0 or not _hip.is_empty():
		binding = -1.0
		return
	binding += delta
	if binding >= BIND:
		binding = -1.0
		bandages -= 1
		health = minf(health + BANDAGE, HEALTH)
		bound.emit()


var posed := Callable() # in a scene: whoever puts his whole body where it is (seconds since the last frame)
var looks_to = null # in a scene (cinema.gd): the place he looks at


## Whole again, for a new try.
func revive() -> void:
	looks_to = null
	anim.say = 0.0
	anim.gape = 0.0
	anim.phone = false
	health = HEALTH
	since_hurt = 99.0
	safe_t = 0.0
	held_by = null
	off_feet = false
	_fall_costs = 0.0
	taps = 0
	binding = -1.0
	_act = ""
	state = MOVE
	rage.reset()
	anim.hunch = 0.0
	_closer(null)


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	rage.tick(delta)
	if posed.is_valid(): # (a scene has him: on the motorcycle, bike.gd)
		posed.call(delta)
		return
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
	since_hurt += delta
	safe_t = maxf(safe_t - delta, 0.0)
	if state == HELD or state == DEAD:
		leap.tick(delta)
		anim.watch = null
		if state == HELD and off_feet:
			_hangs(delta)
		elif state == HELD:
			_held(delta)
		else:
			_hurting(delta)
		return
	_bind(delta)
	if rage.breaking():
		anim.gape = 2.3 * smoothstep(0.34, 0.44, _act_t) * (1.0 - smoothstep(0.80, 1.0, _act_t))
		_open = true
	elif _open: # (his mouth stays open for the breath)
		anim.gape = 0.45 if rage.on() else 0.0
		_open = rage.on()
	anim.hunch = move_toward(anim.hunch, 1.0 if rage.on() else 0.0, delta * 1.8)
	anim.binding = binding >= 0.0
	_leave_ground(delta)
	if state == MOVE and not _queue.is_empty() and (_hip.is_empty() or _hip.done) and _air_ready():
		var n := _choose()
		if n != "":
			_begin(n)
	_gunwork(delta)
	_watch()
	if state == SWING:
		_swing(delta)
	elif state == HURT:
		_hurting(delta)
	elif leap.air:
		_fly(delta)
	elif not _after.is_empty():
		_run_up(delta)
	else:
		_move(delta)
	_steps()


# ---------------------------------------------------------------- jump and dash
## May a jump or a dash break into what he is doing now: once a blow has landed, or all but at once.
func _loose() -> bool:
	if state == MOVE:
		return true
	if state == HURT:
		return _act_t > (0.62 if _act == "ref_thrown" else 1.16 if _act == "ref_flung" else 0.20) and not leap.air
	var m: Dictionary = Swings.ALL[swing]
	if m.has("dash"):
		return swing_t > 0.14
	if m.has("grab"):
		return swing_r > m.chain
	return swing_t > (m.fire + 0.05 if m.has("fire") else m.hit[1] + 0.02) or swing_r < 0.05


## In the air one attack a jump, and none in the last moment before his feet are down.
func _air_ready() -> bool:
	if leap.wind >= 0.0:
		return false
	return not leap.air or _queue[0][0] == "shot" or (not leap.used and leap.t > 0.03 and leap.to_land() > 0.10)


func _leave_ground(delta: float) -> void:
	leap.tick(delta)
	if leap.wind >= 0.0:
		leap.wind -= delta
		if leap.wind < 0.0:
			_take_off()
	elif leap.ready() and _loose():
		var way := velocity if state == MOVE else Vector3.ZERO
		if state == HURT:
			state = MOVE
			anim.ease_from_here(0.14)
		if state == SWING:
			if Swings.ALL[swing].has("dash"):
				way = Vector3(sin(_dash_way), 0, cos(_dash_way)) * 4.6
				pace = 4.6 if stick.length() > 0.3 and absf(wrapf(_dash_way - heading, -PI, PI)) < 0.8 else 0.0
			_stop_swing(0.20)
		leap.flat = way
		_after.clear()
		leap.crouch(way.length())
		anim.crouch(leap.wind, pace > 1.5)
	elif _dash > 0.0 and _since_dash > DASH_EVERY and not leap.air and _loose() and not (state == SWING and Swings.ALL[swing].has("dash")):
		_begin_dash()


func _take_off() -> void:
	var way: Vector3 = leap.flat
	if stick.length() > 0.3:
		var yaw := _stick_yaw()
		way = Vector3(sin(yaw), 0, cos(yaw)) * maxf(way.length(), 2.5)
	leap.left_first = anim.left_next()
	leap.launch(way, Leap.HIGH_RUN if way.length() > 3.0 else Leap.HIGH)
	anim.take_off(way.length(), leap.left_first)
	calm = minf(calm, STILL)
	leapt.emit()


## His flight, with whatever his arms are at.
func _fly(delta: float) -> void:
	anim.raise = move_toward(anim.raise, 0.0, delta * 5.0)
	_carry(delta)
	var to = null
	if stick.length() > 0.2:
		var yaw := _stick_yaw()
		to = Vector3(sin(yaw), 0, cos(yaw)) * clampf(leap.flat.length(), 2.6 * minf(stick.length() * 1.4, 1.0), HeroAnim.SPRINT)
		if not aiming and _hip.is_empty():
			_turn(yaw, delta * 0.6)
	if not _hip.is_empty() and pistol.point != null and stick.length() <= 0.2:
		_turn(atan2(pistol.point.x - global_position.x, pistol.point.z - global_position.z), delta)
	var down: bool = leap.fly(delta, to)
	velocity = leap.flat
	pace = leap.flat.length()
	ground_speed = pace
	model.rotation.y = heading
	if down:
		_land()
		anim.update(delta, ground_speed)
	else:
		anim.fly(delta, leap, pace)


## His feet are down: he runs on, or his knees take it.
func _land() -> void:
	var on := stick.length() > 0.3
	var speed: float = leap.flat.length()
	pace = minf(speed, HeroAnim.SPRINT if sprint else HeroAnim.RUN) * (1.0 - 0.6 * leap.hard) if on else 0.0
	if on and absf(wrapf(_stick_yaw() - heading, -PI, PI)) > 1.2:
		pace *= 0.3
	ground_speed = pace
	anim.land(leap.hard, pace, leap.left_first)
	landed.emit(leap.hard)


## Three metres, quick, where the stick says; without it, back. He keeps his front to what he faces and goes
## forward, back or sideways to it, whichever is nearest.
func _begin_dash() -> void:
	_dash = 0.0
	_since_dash = 0.0
	_dash_way = _stick_yaw() if stick.length() > 0.3 else heading + PI
	var quarter := roundi(wrapf(_dash_way - heading, -PI, PI) / (PI * 0.5))
	var n: String = {0: "ref_dash_ahead", 1: "ref_dash_left", -1: "ref_dash_right"}.get(quarter, "ref_dash_back")
	target = null
	var shot := _hip.duplicate()
	_begin(n)
	_hip = shot
	_aim_yaw = wrapf(_dash_way - quarter * PI * 0.5, -PI, PI)
	_k = _clear_way(Vector3(sin(_dash_way), 0, cos(_dash_way)), DASH + 0.15) / (DASH + 0.15)
	dashed.emit()


## Metres he can go before something solid is square in his way.
func _clear_way(way: Vector3, most: float) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := SphereShape3D.new()
	b.radius = 0.24
	q.shape = b
	q.collision_mask = 3 | (collision_mask & 32) # (32: the end of the ground of a fight, door_fight.gd)
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * (KNEE + 0.30))
	q.motion = way * most
	var space := get_world_3d().direct_space_state
	var f: float = space.cast_motion(q)[0]
	if f >= 1.0:
		return most
	var ray := PhysicsRayQueryParameters3D.create(q.transform.origin, q.transform.origin + way * (most + 0.5), 3)
	var hit := space.intersect_ray(ray)
	if not hit.is_empty() and absf((hit.normal as Vector3).dot(way)) < 0.5: # (along it, not into it)
		return most
	return maxf(f * most - 0.04, most * 0.12)


## On a car with one of them below: down on him.
func _below() -> Node3D:
	if not leap.on_top():
		return null
	var best: Node3D = null
	var least := 4.0
	var face := _stick_yaw() if stick.length() > 0.3 else heading
	for v in folk:
		var to: Vector3 = v.global_position - global_position
		var off := absf(wrapf(atan2(to.x, to.z) - face, -PI, PI))
		if v.alive() and to.y < -0.5 and _flat(to) < 4.0 and off < 1.7 and _flat(to) + off < least:
			least = _flat(to) + off
			best = v
	return best


## The attacks in the air: the falling cut and the flying kick. He steers for the one it is meant for.
func _choose_air(what: String) -> String:
	leap.used = true
	_row = 0
	_kicks = 0
	target = null
	var least := 9.0
	var face := _stick_yaw() if stick.length() > 0.3 else heading
	for v in folk:
		var to: Vector3 = v.global_position - global_position
		var off := absf(wrapf(atan2(to.x, to.z) - face, -PI, PI))
		if v.alive() and _flat(to) < 4.2 and off < Swings.CONE and _flat(to) + off < least and not (what == "kick" and v.lying()):
			least = _flat(to) + off
			target = v
	return "ref_jump_kick" if what == "kick" else "ref_fall_cut"


## A move in the air: he flies on, so as to come down at the right distance from the one it is for.
func _fly_move(m: Dictionary, delta: float) -> void:
	var want = leap.flat
	if target != null and target.alive():
		var to := (target.global_position - global_position) * Vector3(1, 0, 1)
		var left := maxf(leap.to_land(), 0.08)
		want = to.normalized() * clampf((to.length() - (0.62 if leap.down_on else float(m.ideal))) / left, -1.0, 6.5)
		leap.flat = leap.flat.move_toward(want, 60.0 * delta)
	var down: bool = leap.fly(delta, want)
	if m.has("limb") and not hits.is_empty(): # what he hits stops him
		leap.flat *= exp(-9.0 * delta)
	if down:
		landed.emit(leap.hard)
		if swing_t < m.land: # sooner than he thought
			anim.ease_from_here(0.24)
			swing_r += m.land - swing_t
			swing_t = m.land


## What blade or boot passes through while he flies: he carries it along, whatever the clip does.
func _cut_air(m: Dictionary) -> void:
	if swing_t < m.hit[0] or swing_t > m.hit[1] + 0.02:
		_fly_was = []
		return
	var now := blade_at(clampf(swing_t, m.hit[0], m.hit[1]))
	if not _fly_was.is_empty():
		for i in range(1, 7):
			_touch(m, _fly_was[0].lerp(now[0], i / 6.0), _fly_was[1].lerp(now[1], i / 6.0), now[1] - _fly_was[1])
	else:
		_touch(m, now[0], now[1], Vector3(sin(heading), -0.3, cos(heading)))
	_fly_was = now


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
	if leap.air:
		return _choose_air(what)
	var under := _below()
	if under != null: # off the car and on to him
		if state == SWING:
			_stop_swing(0.1)
		var to: Vector3 = (under.global_position - global_position) * Vector3(1, 0, 1)
		leap.launch(to.normalized() * clampf(to.length() * 1.6, 1.0, 5.0), 0.45)
		leap.down_on = true
		leapt.emit()
		return _choose_air(what)
	if what != "kick" and (flowing and Swings.ALL[swing].has("dash") or (state == MOVE and _since_dash < 0.75)):
		_row = 0
		_kicks = 0
		target = find_target(false, Swings.LUNGE, 0.8)
		return "ref_lunge"
	if what != "kick": # someone at his mercy comes first
		var bed := _sleeper()
		if bed != null:
			_row = 0
			_kicks = 0
			target = bed
			return "ref_door_stab"
		var low := _at_mercy(Swings.RUN_UP)
		if low != null:
			_row = 0
			_kicks = 0
			if low.get("ends") or _flat(low.global_position - global_position) > (Swings.NECK if low.kneeling() else Swings.PIN):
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
		if not flowing: # (in a run of blows the next cut is the next one, not the first again)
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
	if rage.on() and what == "quick" and find_target(flowing) == null and _behind() == null: # nobody in reach: at the next one, wherever he stands
		target = find_target(false, Swings.FURY_LUNGE, 1.2)
		if target != null:
			_row = 0
			return "ref_lunge"
	if what == "heavy":
		_row = 1 # (it ends low at his left: a cut straight after it comes up from there)
		if _crowd(Swings.CROWD) >= 2:
			return "ref_spin"
		target = find_target(flowing)
		return "ref_heavy"
	var row: Array = Swings.FURY if rage.on() else Swings.QUICK
	if flowing and (Swings.ALL[swing].has("limb") or Swings.ALL[swing].has("fire")) and _row % 2 == 1:
		_row += 1 # (out of a kick or a shot the sword hangs at his right: the next cut comes from there)
	var n: String = row[_row % row.size()]
	_row += 1
	var back := _behind()
	if back != null:
		target = back
		return "ref_stab_back"
	target = find_target(flowing)
	if n == "ref_cut_down" and not flowing and pace > Swings.RUN_CUT:
		return "ref_cut_run"
	return n


## Where he would hold `v` by the throat: flat against a wall close behind him (`wall`; false if there is none), or
## on the road a little farther on.
func _grab_at(v: Node3D, wall: bool) -> bool:
	if absf(v.global_position.y - global_position.y) > 0.4:
		return false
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
	var last: bool = v.get("ends") == true
	var to: Vector3 = (v.front() if last else v.global_position) - global_position
	var yaw := atan2(to.x, to.z)
	_after.t += delta
	if last and v.kneeling() and (_flat(to) < 0.42 or _after.t > 1.1): # (the picture changes here: he is where he has to be)
		_after.clear()
		target = v
		place(v.front(), v.yaw + PI)
		model.rotation.y = heading
		_begin("ref_door_stab")
		return
	if not (v.kneeling() or v.lying()) or _after.t > 1.3 or aiming or not _queue.is_empty() or (stick.length() > 0.3 and absf(wrapf(_stick_yaw() - yaw, -PI, PI)) > 1.2):
		_after.clear()
		_move(delta)
		return
	if _flat(to) < (Swings.NECK if v.kneeling() else Swings.PIN) * 0.85 and not last:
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


## One who sleeps upright before him (cold_fight.gd).
func _sleeper() -> Node3D:
	var best: Node3D = null
	var most := Swings.BED
	for v in folk:
		if v.get("asleep") != true or v.stirs or not v.alive():
			continue
		var to: Vector3 = v.global_position - global_position
		if _flat(to) < most and absf(wrapf(atan2(to.x, to.z) - heading, -PI, PI)) < 1.9:
			best = v
			most = _flat(to)
	return best


## One on his knees or on the ground right before him, with nobody on his feet nearer.
func _at_mercy(reach := 0.0) -> Node3D:
	var up := find_target(false)
	var most := _flat(up.global_position - global_position) + 0.1 if up != null else 9.0
	var best: Node3D = null
	for v in folk:
		if not (v.kneeling() or v.lying()):
			continue
		var to: Vector3 = v.global_position - global_position
		if absf(to.y) > 0.4: # (he is up on something)
			continue
		var d := _flat(to)
		if d < minf(most, maxf(reach, Swings.NECK if v.kneeling() else Swings.PIN)) and absf(wrapf(atan2(to.x, to.z) - heading, -PI, PI)) < 1.9:
			best = v
			most = d
	return best


## A press of GUN: which shot, and at whom. "" is the quick one over whatever his legs are doing.
func _choose_shot(flowing: bool) -> String:
	var was := swing if flowing else ""
	var loose: bool = leap.air or leap.on_top() or (flowing and Swings.ALL[was].has("dash")) # his legs are busy: the arm alone
	if not flowing:
		_row = 0
	_kicks = 0
	if pistol.rounds <= 0:
		if pistol.reload < 0.0:
			clicked.emit()
			pistol.draw()
		return ""
	pistol.end_reload()
	target = null
	if loose:
		target = gun_target()
		_hip = {"who": target, "t": 0.0, "done": false, "yaw": _stick_yaw() if stick.length() > 0.3 else heading}
		return ""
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
	if stick.length() < 0.3: # (standing it is a move like the others, so that a cut or a kick runs on out of it)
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


## (a car he stands on does not hide who is beside it)
func _sees(v: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.45, v.chest_at(), 3)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## The pistol's part of a frame outside the moves: up when he aims or a quick shot is due, its trigger, the reload,
## and away when the fight is over.
func _gunwork(delta: float) -> void:
	if state == HURT or binding >= 0.0:
		pistol.want_up = false
		return
	if state == SWING and not Swings.ALL[swing].has("dash"):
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
		if v.alive() and not v.get("harmless") and v.global_position.distance_to(global_position) < near:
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
		if not s.is_empty() and not (steps_out.is_valid() and steps_out.call(v)):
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
	anim.watch = looks_to
	if looks_to != null:
		return
	if aiming or not _hip.is_empty():
		anim.watch = pistol.point
		return
	if state == HURT or binding >= 0.0 or state == SWING and Swings.ALL[swing].has("dash"):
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
		if stroll:
			target_pace = minf(target_pace, HeroAnim.WALK * 1.08)
		if binding >= 0.0:
			target_pace = minf(target_pace, HeroAnim.WALK * 1.2)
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
	if leap.wind >= 0.0: # (his knees are bent for it: he goes on as he was)
		pace = maxf(pace, leap.flat.length()) if pace > 0.5 else 0.0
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
			if v.alive() and not v.get("harmless") and v.global_position.distance_to(global_position) < NEAR:
				return
		anim.sheath.stow()


## Moves by `m` and stands on what is there; `keep`: not over an edge.
func _slide(m: Vector3, keep := false) -> void:
	var was := global_position
	glide(m)
	if not leap.settle(was, keep, velocity):
		anim.take_off(0.0, anim.left_next())


## Moves by `m`, sliding along whatever is in the way. His height is not its business.
func glide(m: Vector3) -> void:
	var y := global_position.y
	if m.length_squared() < 1e-10:
		return
	for i in 3:
		var hit := move_and_collide(m)
		global_position.y = y
		if hit == null:
			break
		var n := hit.get_normal()
		n.y = 0.0
		m = hit.get_remainder().slide(n.normalized() if n.length_squared() > 0.0001 else -m.normalized())
		m.y = 0.0
		pace = minf(pace, maxf(ground_speed + 0.4, 0.3))
		if m.length_squared() < 1e-8:
			break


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
			var to: Vector3 = v.global_position - global_position
			if not v.standing() or absf(to.y) > 0.7:
				continue
			var d := _flat(to)
			if d < best_d and absf(wrapf(atan2(to.x, to.z) - look[0], -PI, PI)) < look[1]:
				best = v
				best_d = d
		if best != null:
			return best
	return null


func _begin(n: String) -> void:
	var m: Dictionary = Swings.ALL[n]
	var kicked: bool = state == SWING and swing != "" and Swings.ALL[swing].has("limb")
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
	elif not m.has("limb") and not m.has("dash"): # (a kick leaves it where it is)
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
	began.emit(m)
	_fly_was = []
	_gone = 0.0
	var ease := 0.22 if m.has("fire") else 0.17 if m.has("limb") and _kicks > 1 else 0.20 if m.has("air") else 0.16 if m.heavy or kicked else 0.12
	anim.begin(ease * (1.35 if rage.on() else 1.0)) # (his rage makes the moves faster: from one to the next he has as long)
	anim.raise = 0.0
	var scl := model.scale.x
	_dir = m.get("dir", 1.0)
	var own := _root_z(n, 0.5 * (m.hit[0] + m.hit[1])) - _root_z(n, m.play[0][1])
	own *= scl * _dir
	_k = 1.0
	if m.has("dash") or m.has("air"):
		_aim_yaw = heading
		_extra = 0.0
		if target != null:
			_aim()
	elif target != null:
		var need: float = _flat((_held_at if m.has("grab") else _under_boot() if m.has("boot") else target.global_position) - global_position) - m.ideal + (0.24 if n == "ref_door_stab" and target.get("asleep") == true else 0.0)
		_aim()
		_extra = clampf(need - own, m.get("less", 0.0), m.extra + (Swings.FURY_EXTRA if rage.on() and m.has("rush") else 0.0))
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
	_lead = 0.0 if m.has("dash") else maxf(_lead, maxf(turn, hop))
	_real = 0.0
	pace = 0.0
	_turn_v = 0.0
	anim.push = Vector2.ZERO
	anim.lead = 0.0


## Faces the one it is for, or has him square behind.
## The belly of the one on the ground, where the boot goes.
func _under_boot() -> Vector3:
	return target.global_position.lerp(target.chest_at() * Vector3(1, 0, 1) + Vector3.UP * target.global_position.y, 0.6)


func _aim() -> void:
	if Swings.ALL[swing].has("grab"):
		_aim_yaw = _held_yaw
		return
	if Swings.ALL[swing].has("boot"):
		var on := _under_boot() - global_position
		_aim_yaw = atan2(on.x, on.z) + Swings.ALL[swing].boot
		return
	var to := target.global_position - global_position
	_aim_yaw = atan2(to.x, to.z) + (PI if _dir < 0.0 else 0.0) - anim.moves[swing].aim
	if swing in ["ref_shot_side", "ref_shot_spin"]: # no more of a turn than his arm needs
		var off := wrapf(_aim_yaw - heading, -PI, PI)
		_aim_yaw = heading + (0.0 if swing == "ref_shot_side" and off < 1.9 and off > -1.15 else off - clampf(off, -1.0, 1.7))


## How much of a lunge's way is behind him: off at full speed, planted at the end.
func _rush(f: float) -> float:
	f = clampf(f, 0.0, 1.0)
	return 1.0 - (1.0 - f) * (1.0 - f)


func _root_z(n: String, time: float) -> float:
	return HeroAnim.at(anim.moves[n].st.root, time).y


const SPIN := 15.0 # radians a second: the most he comes round in a blow


func _swing(delta: float) -> void:
	if _near_one != null and (_near_one != target or not Swings.ALL[swing].has("grab")):
		_closer(null)
	var m: Dictionary = Swings.ALL[swing]
	if not leap.air and not m.has("grab"):
		delta *= rage.fast()
	var was := swing_t
	var at := Swings.strike(m)
	swing_r += delta * (at / (at + _lead) if swing_r < at else 1.0)
	var from_t: float = m.play[0][1]
	var end_t: float = m.play[-1][1]
	swing_t = Swings.clip_at(m, swing_r)
	if m.has("air") and leap.air: # held at its height until his feet are nearly there
		var most := maxf(m.hang, m.land - leap.to_land())
		if swing_t > most:
			swing_r -= swing_t - maxf(most, was)
			swing_t = maxf(most, was)
	_real += delta
	calm = 0.0
	if was < m.hit[0] - 0.02 and swing_t >= m.hit[0] - 0.02:
		swung.emit(m)
	# turn to them until the blade comes round
	if target != null and target.alive() and swing_t < m.hit[0]:
		_aim()
	var gets_going := clampf(_real / 0.05, 0.2, 1.0) # (he does not whip round from one picture to the next)
	if swing_t < m.hit[1]:
		heading = wrapf(heading + clampf(wrapf(_aim_yaw - heading, -PI, PI) * (1.0 - exp(-24.0 * gets_going * delta)), -SPIN * delta, SPIN * delta), -PI, PI)
	elif m.has("dash") and swing_t < 0.25:
		heading = lerp_angle(heading, _aim_yaw, 1.0 - exp(-22.0 * gets_going * delta))
	model.rotation.y = heading
	# the ground this moment of the swing covers
	var scl := model.scale.x
	var land: float = lerpf(m.hit[0], m.hit[1], 0.4)
	var gone := _extra * (_rush(swing_t / (land + 0.03)) if m.has("rush") else smoothstep(0.0, HeroAnim.hop_time(_extra), _real) if m.has("over") else smoothstep(from_t, land + 0.03, swing_t))
	var a := HeroAnim.at(anim.moves[swing].st.root, was)
	var b := HeroAnim.at(anim.moves[swing].st.root, swing_t)
	var local := Vector3((b.x - a.x) * scl * (_k if m.has("dash") else 1.0), 0, (b.y - a.y) * scl * _k + (gone - _gone) * _dir)
	_gone = gone
	var from := global_position
	var before := _spacing()
	var move := local.rotated(Vector3.UP, heading)
	if m.has("over"): # his body comes over the foot he stands on
		move += anim.stray * (1.0 - exp(-22.0 * delta))
	if m.has("dash"):
		velocity = move / maxf(delta, 0.001)
	if leap.air and m.has("air"):
		_fly_move(m, delta)
	else:
		_slide(move, not m.has("dash"))
		if leap.air and not m.has("air"): # over the edge of something
			_stop_swing(0.16)
			leap.flat = leap.flat.limit_length(5.5)
			anim.fly(delta, leap, leap.flat.length())
			return
	# never shoulder past the one he is cutting
	if target != null and target.alive() and before >= 0.0 and not m.has("grab") and not m.has("air"):
		var now := _spacing()
		if now < 0.72 and now < before:
			global_position = from
	anim.swing(swing, swing_t, _k, _extra / scl, _gone / scl, _dir, delta)
	if m.has("fire"):
		_shot_move(m, was)
	elif m.has("grab"):
		_hold(m, was)
	elif m.has("air"):
		_cut_air(m)
	elif not m.has("dash"):
		_cut(m, was, swing_t)
	ground_speed = 0.0
	if leap.air:
		return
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
		var ran := (swing == "ref_kick_fly" and sprint) or m.has("dash")
		state = MOVE
		_since = 0.0
		swing = ""
		pistol.want_up = false
		anim.ease_from_here(0.24 if walk else 0.4)
		pace = (HeroAnim.RUN if ran else HeroAnim.WALK) if walk else 0.0
		if m.has("dash") and walk: # on in the way he was going
			pace *= maxf(cos(wrapf(_stick_yaw() - heading, -PI, PI)), 0.25)
			ground_speed = pace


## The gun in a move: on its target from the start, off at its moment, down again soon after.
func _shot_move(m: Dictionary, was: float) -> void:
	pistol.style = "close" if swing in ["ref_shot_close", "ref_shot_pin"] else "hip"
	if target != null and (target.alive() or was < m.fire):
		if pistol.point == null or not pack_dodges(target):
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


## (the shot goes to where that one was)
func pack_dodges(v: Node3D) -> bool:
	return v.get("mind") != null and v.state == v.DODGE and v.mind.sly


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
		var it = _near_one.body if _near_one.get("body") != null else _near_one
		remove_collision_exception_with(it)
		it.remove_collision_exception_with(self)
	_near_one = v
	if v != null:
		var it = v.body if v.get("body") != null else v
		add_collision_exception_with(it)
		it.add_collision_exception_with(self)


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
		_touch(m, e[0], e[1], e[1] - last[1])
		last = e


## Whoever a blade (or shin) from a to b is in, going `way`.
func _touch(m: Dictionary, a: Vector3, b: Vector3, way: Vector3) -> void:
	for v in folk:
		if hits.has(v) or not v.alive():
			continue
		var c: Array = v.touched_by(a, b, m.has("down") or (m.has("air") and v == target))
		if c.is_empty():
			continue
		hits[v] = true
		var along: Vector3 = way.normalized()
		var hard: float = m.damage * rage.hard(v.tough)
		if not read: # (blood that he hardly draws gives him nothing)
			rage.fed(hard)
		v.hurt(hard, m.heavy, c[0], along, global_position, m.get("shove", 0.0) * rage.shove(), c[1], "head off" if swing == "ref_behead" else ("kick" if m.has("limb") else "blade"))
		freeze = m.stop
		_drag = m.get("drag", 0.07)
		v.freeze = m.stop
		struck.emit(v, c[0], along, m)


# ---------------------------------------------------------------- footsteps, for the sound
func _steps() -> void:
	if model == null or leap.air:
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
	leap.reset()
	velocity = Vector3.ZERO
	_since_dash = 9.0
	anim.flying = false
	heading = yaw
	pace = 0.0
	ground_speed = 0.0
	_turn_v = 0.0
	_drag = 0.0
	revive()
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
