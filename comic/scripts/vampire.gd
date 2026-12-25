extends CharacterBody3D
## A vampire's body. He stands at his post, wakes, hunts and strikes (what he wants is hunter.gd's business, whose
## turn it is pack.gd's; without a pack that is on he only watches the hero when he is near). He gives way where and
## how he was struck (`hurt()` says which part, from where and with what), is kicked off his feet and gets up
## again, sinks to his knees with silver in his head, falls when he has had enough, burns to ash and, in peaceful
## practice, is back at his post some seconds later.

signal fell(who: Node)
signal beaten(who: Node) # `proud` ones, when it would have killed them
signal ashes(who: Node)
signal landed(who: Node) # on his back, after a kick
signal winding(who: Node, how: String) # a blow is on its way
signal stomped(who: Node) # a heavy one's boot
signal slipped(who: Node) # he dodges
signal guarded(who: Node, point: Vector3) # he saw it coming and took the worst out of it
signal tore(who: Node) # her first death was none: she is loose, and clear of him
signal lashed(who: Node, how: String) # and here it is

const Characters = preload("res://scripts/characters.gd")
const BodyAnim = preload("res://scripts/body_anim.gd")
const Street = preload("res://scripts/street.gd")
const Hands = preload("res://scripts/hands.gd")
const Hunter = preload("res://scripts/hunter.gd")
const COMMITTED := 0.26 # seconds of a blow, before it can hurt, in which a quick cut no longer stops it
const Tails = preload("res://scripts/tails.gd")

enum { STAND, STAGGER, DYING, BURNING, GONE, RETURNING, KNOCKED, KNEEL, HELD, WAKE, ATTACK, CLIMB, BITE, DODGE }

const BACK_AFTER := 10.0 # seconds from his fall to his return
const BURN := 1.5
const BURN_AFTER := 0.14 # seconds into his fall: he goes up as his knees give, and never reaches the ground whole
## clip -> [from, to (seconds of the clip), speed]; and what only one kind of them does
const OWN := {
	"man": {"wake": ["ref_wake_man", 0.88], "run": "ref_run_man", "prowl": "ref_prowl_man", "climb": "ref_climb", "bite": "ref_bite", "slip": ["ref_dodge", "ref_dodge_right"]},
	"woman": {"wake": ["ref_wake_woman", 0.84], "run": "ref_run_woman", "prowl": "ref_prowl_woman", "climb": "ref_spring", "bite": "ref_bite_woman", "slip": ["ref_slip_woman", "ref_slip_woman_right"]},
}
const PLAY := {
	"ref_reel_back": [0.0, 1.05, 1.1], "ref_reel_left": [0.0, 1.0, 1.1], "ref_reel_right": [0.0, 1.0, 1.1],
	"ref_leg_left": [0.0, 1.20, 1.0], "ref_leg_right": [0.0, 1.20, 1.0], "ref_kneel": [0.0, 3.0, 1.0],
	"death": [1.18, 2.45, 1.15], "ref_die_back": [0.0, 1.30, 1.0], "ref_die_knees": [0.0, 1.50, 1.0], "ref_die_headless": [0.0, 1.50, 1.0],
	"ref_knocked": [0.0, 1.20, 1.0], "ref_grab_down": [0.0, 2.0, 1.0], "ref_grab_up": [0.0, 2.0, 1.0],
	"ref_claw": [0.0, 1.28, 1.0], "ref_claw_left": [0.0, 1.28, 1.0], "ref_pounce": [0.0, 1.90, 1.0], "ref_bite": [0.0, 0.72, 1.0],
	"ref_climb": [0.0, 1.15, 1.0], "ref_spring": [0.0, 0.95, 1.0], "ref_dodge": [0.0, 0.66, 1.0], "ref_dodge_right": [0.0, 0.66, 1.0],
	"ref_rake": [0.0, 1.05, 1.0], "ref_rake_left": [0.0, 1.05, 1.0], "ref_whirl": [0.0, 1.30, 1.0], "ref_dive": [0.0, 1.50, 1.0], "ref_embrace": [0.0, 1.45, 1.0], "ref_bite_woman": [0.0, 0.72, 1.0],
	"ref_slip_woman": [0.0, 0.68, 1.0], "ref_slip_woman_right": [0.0, 0.68, 1.0],
}
const KNEELS := [0.30, 2.05] # from when to when of that clip he is on his knees
const FLINCH := 0.55 # seconds a light cut shows in him
const DOWN_AT := 0.48 # the kicked-back clip (ref_knocked): his back meets the street
const UP_AT := 2.05 # and he is on his feet, near enough
const SLIDE := 15.0 # m/s lost each second on the wet street
const LENGTH := 1.15 # metres of him behind his hips, lying: no wall may be nearer than that
const WATCH := 7.0 # metres: he turns to a hero this near
const SLIPS := 0.42 # seconds of a dodge in which no blade or boot finds him
const REACH := 0.05 # metres past his skin that still count
const CLAW := 0.27 # metres from the middle of him to a hand whose claws are in his jacket
const TRUNK := [["Spine02", 0.35], ["Spine01", 0.35], ["Spine", 0.4], ["neck", 0.35], ["Head", 0.3]]

var kind := ""
var walks_into := 15 # what stops him: walls, props, people (and in the club its ring, club.gd RAILS)
var who := "" # his entry in characters.gd
var kin := "" # whose moves and ways he has: his own, or those of the body he is like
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
var jaw := -1
var hardened := 1.0 # of what a blow does to anybody else, so much it does to her (vesper_fight.gd)
var unbroken := false # nothing done to her stops the blow she is at, or gathers for (vesper_fight.gd)
var tails := Tails.new() # his coat, her hair
var _hands: Array[Hands] = []
var _claws := 0.0 # his fingers: 0 hanging easy .. 1 bent to strike
var _claws_shown := 0.0
var _went := Vector3.ZERO
var _was_at := Vector3.ZERO
var _limbs := [] # where he can be hit, in his own space, for the pose he is in
var _gape := 0.0 # his mouth, wider than it hangs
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
var _clip := "" # what he plays now: staggering, kneeling, dying (PLAY)
var _roots := {} # clip -> the ground it covers (body_anim.gd steps())
var _was := Vector2.ZERO
var held := 0.0 # seconds a boot keeps him on the ground
var _flinch := "" # a light cut: the top half of this clip, over his stance
var _flinch_t := 9.0
var _much := 0.0
var _upper := PackedFloat32Array()
var _bits := {} # joint -> [turn, its speed]: a head or an arm knocked aside, springing back
var _burn_wait := BURN_AFTER
var _head: MeshInstance3D # when it is no longer on him
var _drawn := [Vector3.ZERO, Vector3.ZERO] # held: from where to where he is driven
var _head_v := Vector3.ZERO
var _head_w := Vector3.ZERO
var _head_mats: Array = []
static var _heads := {} # who -> the mesh of his head
var _wounds: Array = [Vector4.ZERO, Vector4.ZERO] # in the chest bone's space, w = glow
var _wound_dir: Array = [Vector3.UP, Vector3.UP]
var _next_wound := 0
var _dead_t := 0.0
var _burn_t0 := 0.0 # how far into his fall the fire took hold

var mind := Hunter.new()
var pack: Node # pack.gd, or null: nobody hunts
var told := Callable() # a mission moves him, (vampire, seconds) every frame he stands: he neither sees nor hunts till it is empty again
var stance := "" # the clip he stands in, in place of his own stance
var twice := 0.0 # what is left in her when she tears loose from her first death; 0: there is but one (characters.gd)
var second := 0.0 # that, while it is still to come
var angry := false # and she has
var wary := 0.0 # how often she slips a blow, over the others (pack.gd)
var _loose := false # on that leap nothing finds her
var asleep := false # upright in a coffin: his eyes are shut, and he does not breathe (cold_fight.gd)
var stirs := false # and is about to wake: too late to end him in it
var _lids := 0.0
var perch := 0.0 # metres he stands over the ground there
var burns_there := false # struck dead in it he goes up where he stands
var up := false # he is on a car, or on his way down from it
## A scene (cinema.gd) has him act: how far his mouth is open (below 0: his own business), what he looks at, a hand
## held somewhere {side, to (his own space), w, elbow}, how his eyes burn (0: those of a living person), and the
## second of his stance he is held at.
var say := -1.0
var mouth := 1.0 # how wide it goes when he talks
var looks_to = null
var drawn_to = null # where his ash is drawn to when he burns, or null: up
var hand := {}
var glow := -1.0
var pose_at := -1.0
var proud := false # does not die of a blow: a scene has the last word (`beaten`)
var holds_at := 0.0 # his health never falls below this, and nobody has his head: a chapter says how he ends (vesper_fight.gd)
var slides := false # somebody else moves him: the ground his stance would cover does not count
var apart := false # out of reach, only to be looked at: nobody aims at him
var _hand_w := 0.0
var _hand_was := {}
var _vy := 0.0
var _arc := 0.0 # metres he goes up in a leap over something
var _squeeze := 0.0 # seconds he still works himself out from against something
var _ends := {} # clip -> its end, for those in OWN
var _rate := 1.0
var _blow := {} # the blow he strikes (hunter.gd BLOWS)
var _landed_it := false
var _struck_twice := false
var _lashed := false
var _k := 1.0
var _extra := 0.0
var _gait := "" # the clip his legs go by, or none
var _gait_speed := 0.0
var _phase := 0.0
var _backs := false # they carry him backwards
var _walked := false
var _bite_way := Vector3.BACK # from the one he has hold of to himself


func setup(n: String, w: String, at: Vector3, yaw: float, variant: int, hp: float) -> void:
	name = n + "Body"
	kind = n
	who = w
	var c: Dictionary = Characters.ALL[who]
	kin = c.get("kin", who)
	var wear: Dictionary = Characters.wear_of(who, variant)
	height = c.height * wear.get("tall", 1.0)
	bulk = c.bulk
	health = hp
	health_max = hp
	collision_layer = 8
	collision_mask = walks_into
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	process_mode = Node.PROCESS_MODE_PAUSABLE
	home = Vector3(at.x, Street.ground_y(at.x, at.z), at.z)
	home_yaw = yaw
	position = home
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28 * bulk
	cap.height = height
	shape.shape = cap
	shape.position.y = height * 0.5
	add_child(shape)
	model = Characters.make(who)
	model.name = n
	model.scale = Vector3.ONE * wear.get("tall", 1.0)
	add_child(model)
	var other: bool = c.has("other") and wear.get(c.other[0], false)
	var short: bool = wear.get("short", false)
	mesh = model.get_node("Skeleton3D/" + (c.other[1] if other else "Mesh"))
	if c.has("other"):
		model.get_node("Skeleton3D/" + ("Mesh" if other else c.other[1])).free()
	var inks := Characters.vamp(who, wear)
	mat = inks[0]
	burn_mat = inks[1]
	mesh.extra_cull_margin = 1.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wear(mat)
	model.rotation.y = yaw
	for s in ["Left", "Right"]:
		var h := Hands.new()
		if h.setup(model.get_node("Skeleton3D"), s):
			h.pose(-0.2, 0.0, -0.7)
			_hands.append(h)
	var ways: Dictionary = Hunter.WAYS[kin]
	var mine: Array = ways.quick + OWN[kin].slip + [ways.bite, OWN[kin].bite, OWN[kin].climb, OWN[kin].wake[0], OWN[kin].prowl]
	if OWN[kin].run != OWN[kin].prowl:
		mine.append(OWN[kin].run)
	for k in ["slow", "leap"]:
		if ways.has(k):
			mine.append(ways[k])
	_ends = {OWN[kin].wake[0]: OWN[kin].wake[1]}
	anim.setup_clips(model, mine + c.get("stances", []) + [c.idle, "death", "ref_reel_back", "ref_reel_left", "ref_reel_right", "ref_leg_left", "ref_leg_right", "ref_kneel", "ref_die_back", "ref_die_knees", "ref_die_headless", "ref_knocked", "ref_grab_down", "ref_grab_up"])
	for p in PLAY:
		if p.begins_with("ref_") and anim.clips.has(p):
			_roots[p] = (anim.clips[p].a as Animation).get_meta("root")
	for p in c.get("stances", []):
		if p.begins_with("ref_rise") or p.begins_with("ref_taken"):
			mine.append(p)
			_ends[p] = anim.clips[p].len
	for p in mine:
		_roots[p] = (anim.clips[p].a as Animation).get_meta("root")
	mind.setup(self)
	_upper.resize(anim.skel.get_bone_count())
	for j in [["Spine02", 0.6], ["Spine01", 0.8], ["Spine", 1.0], ["neck", 1.0], ["Head", 1.0], ["LeftShoulder", 1.0], ["LeftArm", 0.9], ["LeftForeArm", 0.8], ["LeftHand", 0.8], ["RightShoulder", 1.0], ["RightArm", 0.9], ["RightForeArm", 0.8], ["RightHand", 0.8]]:
		_upper[anim.joint(j[0])] = j[1]
	anim.clips.idle = anim.clips[c.idle]
	jaw = anim.skel.find_bone("Jaw")
	if not short: # (a jacket has nothing that hangs)
		tails.setup(anim, mesh)
	_idle_t = randf() * 3.0
	_pose(0.0)


func _wear(m: ShaderMaterial) -> void:
	mesh.material_override = m


## How burnt away and how see-through he is, for all he is made of.
func _burn(k: String, v: Variant) -> void:
	burn_mat.set_shader_parameter(k, v)
	(burn_mat.next_pass as ShaderMaterial).set_shader_parameter(k, v)


func alive() -> bool:
	return not apart and (state == STAND or state == STAGGER or state == KNOCKED or state == KNEEL or state == HELD or state >= WAKE)


## On his feet: worth turning to.
func standing() -> bool:
	return state == STAND or state == STAGGER or state == KNEEL or state >= WAKE or (state == KNOCKED and _t > UP_AT)


func kneeling() -> bool:
	return state == KNEEL and _t > KNEELS[0] and _t < KNEELS[1]


func reeling() -> bool:
	return state == STAGGER and not tough


func in_grip() -> bool:
	return state == HELD or ((state == DYING or state == BURNING) and _clip.begins_with("ref_grab"))


func throat() -> Vector3:
	return model.global_transform * (anim.bone_at("neck").origin as Vector3).lerp(anim.bone_at("Head").origin, 0.4)


## Taken by the throat: he goes to `to`, turned to `yaw`, the way `clip` says; `after` seconds first until the hand
## is there.
func grabbed(clip: String, to: Vector3, yaw: float, after: float) -> void:
	_act(clip, HELD, yaw, 1.0)
	_t = -after
	_drawn = [global_position, to]
	_speed = Vector3.ZERO


## On his back on the street.
func lying() -> bool:
	return state == KNOCKED and _t > DOWN_AT * 0.9 and _t < 1.45


## His own blow is only just begun: he can still let it be.
func breaks_off() -> bool:
	return state == ATTACK and _blow.how != "bite" and _clip_t() < _blow.hit[0] - 0.10


## What a gun is laid on.
func chest_at() -> Vector3:
	return model.global_transform * (anim.bone_at("Spine01").origin as Vector3).lerp(anim.bone_at("Spine").origin, 0.45)


## Whether a blade from a to b touches his body: [the point on his skin, the zone (characters.gd "hit")], or empty.
func touched_by(a: Vector3, b: Vector3, down := false) -> Array:
	if (state == DODGE and _t < SLIPS) or _loose or not _in_reach(a, b, down):
		return []
	var x := model.global_transform
	var best: Array = []
	var least := REACH
	for h in _limbs: # the limbs and trunk he is made of, as he stands now
		var p := Geometry3D.get_closest_points_between_segments(a, b, x * h[1], x * h[2])
		var gap: float = p[0].distance_to(p[1]) - h[3]
		if gap < least:
			least = gap
			# the wound shows on the side he was struck from
			var out := (a - p[1]) * Vector3(1, 0, 1)
			best = [p[1] + (out.normalized() if out.length() > 0.01 else Vector3.BACK) * h[3] * 0.9, h[0]]
	return best


## The first of him a straight shot from a to b goes into: [the point on his skin, the zone, metres from a], or
## empty. For bullets: a blade takes what it cuts deepest, a bullet what is in front.
func shot_by(a: Vector3, b: Vector3) -> Array:
	if (state == DODGE and _t < SLIPS and mind.sly) or _loose or not _in_reach(a, b, true):
		return []
	var x := model.global_transform
	var best: Array = []
	for h in _limbs:
		var p := Geometry3D.get_closest_points_between_segments(a, b, x * h[1], x * h[2])
		var off: float = p[0].distance_to(p[1])
		if off >= h[3]:
			continue
		var far: float = maxf(a.distance_to(p[0]) - sqrt(h[3] * h[3] - off * off), 0.0)
		if best.is_empty() or far < best[2]:
			best = [a + (b - a).normalized() * far, h[0], far]
	return best


## Near enough to a line from a to b to be worth measuring, and not flat on the ground, unless that is what it is for (`down`).
## Works out where his limbs are, once for every pose.
func _in_reach(a: Vector3, b: Vector3, down: bool) -> bool:
	if not down and state == KNOCKED and _t > DOWN_AT * 0.8 and _t < UP_AT - 0.3:
		return false
	var mid := middle()
	if Geometry3D.get_closest_point_to_segment(mid, a, b).distance_squared_to(mid) > height * height * 0.64:
		return false
	if _limbs.is_empty():
		for h in Characters.ALL[who].hit:
			_limbs.append([h[0], anim.bone_at(h[1]).origin, anim.bone_at(h[2]) * Vector3(0, h[4] if h.size() > 4 else 0.0, 0), h[3]])
	return true


## Struck: `along` is the way the blade, boot or bullet was going, `from` where the one who did it stands, `shove`
## how fast it throws him back, `zone` which part of him it met, `how` "blade", "kick", "shot" or "head off".
func hurt(damage: float, heavy: bool, point: Vector3, along: Vector3, from: Vector3, shove := 0.0, zone := "body", how := "blade") -> void:
	if not alive():
		return
	if _loose:
		return
	if asleep: # in his coffin: the sword ends him there and then; anything else only wakes him (cold_fight.gd)
		since_hit = 0.0
		health -= health if how == "blade" and not stirs else minf(damage, health - 1.0)
		if hero != null:
			hero.rage.spill(point, damage)
		_wound(point, along if how != "shot" else Vector3.UP * 0.001)
		if health <= 0.0:
			burns_there = true
			_shut(0.0)
			_fall(along, (global_position - from) * Vector3(1, 0, 1), zone, how)
		return
	if twice > 0.0 and how == "kick": # (she is light, and lasts long: a boot tells more on her)
		damage *= 1.8
	if second > 0.0 and (how == "held" or how == "head off" or damage >= health or (heavy and lying())):
		_tear_loose(point, along, from)
		return
	if how == "head off" and (tough or not kneeling() or holds_at > 0.0):
		how = "blade"
	# he has done just this once too often: it is caught on the claws, or runs off the one who comes at him
	var caught: bool = pack != null and pack.on and pack.caught(self, how, heavy)
	if how == "blade" and not caught and not tough and not proud and holds_at <= 0.0 and health <= damage and hero != null and hero.rage.takes_heads(): # (he rages: rage.gd)
		how = "head off"
		zone = "head"
	if how == "head off":
		damage = health
	if caught:
		damage *= pack.CAUGHT[pack.habit] * (pack.BLIND if hero.rage.on() and how == "blade" else 1.0)
		guarded.emit(self, point)
	damage *= hardened
	if holds_at > 0.0:
		damage = minf(damage, maxf(health - holds_at, 0.0))
	if hero != null:
		var lost := minf(damage, health)
		hero.rage.spill(point, lost * (0.25 if shove > 0.0 else 1.0), damage >= health and not proud, how == "head off")
	if how == "held":
		_flinch_t = 9.0
	health -= damage
	since_hit = 0.0
	if proud and health <= 0.0:
		health = 1.0
		proud = false
		if hero != null and hero.held_by == self:
			hero.let_off()
		beaten.emit.call_deferred(self)
	if state == CLIMB: # half way up: he drops
		_set_up(true)
		collision_mask = walks_into
	if state == BITE and hero != null and hero.held_by == self:
		hero.let_off()
	if pack != null and pack.on:
		if not mind.awake: # (and the others hear it)
			mind.awake = true
			pack.told.call_deferred(self)
		# a quick cut comes too late once his arm is on its way (kick, heavy, bullet or dash, then), and who is only
		# cut and cut again strikes back
		var light := how == "blade" and not heavy and shove <= 0.0 and health > 0.0 and not tough
		var late: bool = unbroken and state in [STAND, ATTACK] or light and state == ATTACK and _blow.how != "bite" and (mind.sly or _clip_t() > _blow.hit[0] - COMMITTED * pack.firm)
		if not late and not caught and (not tough or (heavy and shove <= 0.0)):
			mind.broken(0.9 if tough else 0.36)
			if light:
				mind.cut_again()
			else:
				mind.cuts = 0
			if state >= WAKE:
				state = STAND
				_t = 0.0
				anim.ease_from_here(0.16)
	if shove <= 0.0:
		_wound(point, along if how != "shot" else Vector3.UP * 0.001)
	else:
		_last_wound = Vector4(0, 0, 0, 1) # (a kick leaves no cut; if it kills, the fire starts at the chest)
	var away := (global_position - from) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	_knock_bit(zone, along, (0.45 if tough else 1.0) * (1.4 if heavy or how == "shot" else 0.8))
	if how == "held":
		_lean_v = Vector3.ZERO
	if health <= 0.0:
		_fall(along, away, zone, how)
		_speed = away * (shove * 0.5 if shove > 0.0 else (1.1 if how == "shot" else 0.0))
		return
	if unbroken and state in [STAND, ATTACK]:
		_lean_v += Vector3.UP.cross(away) * 1.6
		return
	if shove > 0.0:
		if tough: # he rocks back and that is all
			_lean_v += Vector3.UP.cross(away) * (3.4 if heavy else 2.4)
		else:
			_knock(away, shove)
		return
	if state == KNOCKED: # in the air or on the ground: it only throws him further
		if how == "shot" and _t < DOWN_AT:
			_speed += away * 1.3
			_lean_v += Vector3.UP.cross(away) * 5.0
		return
	if caught:
		_flinch = _way_of(along)
		_flinch_t = 0.0
		_much = 0.35
		return
	if not tough or heavy or how == "shot":
		var hard := (1.5 if heavy else 1.0) * (0.55 if tough else 1.0) * (0.7 if how == "shot" else 1.0)
		var dir := (along * Vector3(1, 0, 1)).limit_length(1.0) * 0.8 + away * 0.55
		_lean_v += Vector3.UP.cross(dir) * 5.2 * hard + Vector3.UP * signf(along.cross(away).y) * -2.0 * hard
	if tough:
		return
	if state == KNEEL:
		_t = clampf(_t, 0.2, 0.7) # he stays down for it
		return
	if how == "shot" and zone == "head":
		_act("ref_kneel", KNEEL, atan2(-away.x, -away.z), 0.8)
	elif heavy or (how == "shot" and not angry):
		_reel(away, along, zone)
	else:
		_flinch = _way_of(along)
		_flinch_t = 0.0
		_much = 0.85


## Her first death: it only wounds her. She tears herself loose, leaps clear of him with her face to him, and lands with a
## snarl; from there on she comes quicker.
func _tear_loose(point: Vector3, along: Vector3, from: Vector3) -> void:
	if hero != null:
		hero.rage.spill(point, 24.0)
		if hero.held_by == self:
			hero.let_off()
	health = second
	second = 0.0
	angry = true
	since_hit = 0.0
	_wound(point, along)
	mind.awake = true
	mind.broken(0.2)
	var away := (global_position - from) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.05 else Vector3.BACK
	_loose = true
	_leap_clear(away, 5.4)
	tore.emit(self)


## One leap backwards out of his reach.
func _leap_clear(away: Vector3, most_far: float) -> void:
	var best := global_position + away * 0.6
	var most := 0.0
	for far in [most_far, most_far * 0.78, most_far * 0.55]:
		for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			var to: Vector3 = global_position + away.rotated(Vector3.UP, turn) * far
			if pack != null and pack.place.holds(to) and not pack.way.solid(to) and pack.way.clear(global_position, to) and far - absf(turn) * 0.8 > most:
				most = far - absf(turn) * 0.8
				best = to
	best.y = Street.ground_y(best.x, best.z)
	_act("ref_spring", CLIMB, atan2(-away.x, -away.z), 1.0)
	_drawn = [global_position, best]
	_speed = Vector3.ZERO
	collision_mask = 0


## She has struck, and is gone again.
func spring_off() -> void:
	var away := (global_position - hero.global_position) * Vector3(1, 0, 1)
	_leap_clear(away.normalized() if away.length() > 0.05 else Vector3.BACK, 3.4)


## His roar: a step back, all but a heavy one. Then each is as brave as he is (hunter.gd).
func shaken(from: Vector3) -> void:
	if not alive() or state == KNOCKED or state == KNEEL or state == HELD or state == BITE or state == CLIMB or told.is_valid():
		return
	var away := (global_position - from) * Vector3(1, 0, 1)
	var d := away.length()
	away = away.normalized() if d > 0.01 else Vector3.BACK
	if pack != null and pack.on:
		mind.broken(0.9 if tough else 0.7)
		mind.daunted(d)
		if state >= WAKE:
			state = STAND
			_t = 0.0
			anim.ease_from_here(0.16)
	_lean_v += Vector3.UP.cross(away) * (2.0 if tough else 3.0)
	if d < 4.0 and not tough:
		if pack != null and pack.on:
			away = pack.reels(self, away)
		_reel(away)
		_speed = away * lerpf(5.4, 2.2, d / 4.0)


## Which clip shows a blow going `along`: his front torn to his left or right, or thrown back.
func _way_of(along: Vector3) -> String:
	var side := along.dot(Vector3(cos(model.rotation.y), 0, -sin(model.rotation.y))) # to his own left
	if absf(side) < 0.45:
		return "ref_reel_back"
	return "ref_reel_left" if side > 0.0 else "ref_reel_right"


## Begins a clip in place of his stance, turned to `yaw` as far as `share` says.
func _act(n: String, as_: int, yaw: float, share: float) -> void:
	state = as_
	_clip = n
	_t = 0.0
	_rate = 1.0
	_flinch_t = 9.0
	_was = _root(_from())
	anim.ease_from_here(0.12)
	_yaw_to = lerp_angle(model.rotation.y, yaw, share)


func _from() -> float:
	return PLAY[_clip][0] if PLAY.has(_clip) else 0.0


func _to() -> float:
	return PLAY[_clip][1] if PLAY.has(_clip) else _ends[_clip]


func _clip_t() -> float:
	return clampf(_from() + _t * _rate * (PLAY[_clip][2] if PLAY.has(_clip) else 1.0), _from(), _to())


func _root(at: float) -> Vector2:
	return BodyAnim.at(_roots[_clip], at) if _roots.has(_clip) else Vector2.ZERO


## The ground his clip covers since the last frame.
func _walk_clip() -> void:
	var now := _root(_clip_t())
	_go((Vector3(now.x - _was.x, 0, now.y - _was.y) * model.scale.x).rotated(Vector3.UP, model.rotation.y))
	_was = now


## An arm or his head goes with what struck it.
func _knock_bit(zone: String, along: Vector3, hard: float) -> void:
	var j: String = {"head": "Head", "left arm": "LeftArm", "right arm": "RightArm"}.get(zone, "")
	if j == "":
		return
	var b: Array = _bits.get(j, [Vector3.ZERO, Vector3.ZERO])
	var axis := (Vector3.UP if j == "Head" else Vector3.DOWN).cross(along * Vector3(1, 0, 1))
	b[1] += axis * (9.0 if j == "Head" else 13.0) * hard
	_bits[j] = b


func _reel(away: Vector3, along := Vector3.ZERO, zone := "body") -> void:
	if state == STAGGER and _t < 0.2:
		return
	var to_him := atan2(-away.x, -away.z) # turned to the one who did it
	var behind := absf(wrapf(to_him - model.rotation.y, -PI, PI)) > 2.0
	var n := "ref_reel_back"
	if zone.ends_with("leg") or behind:
		n = "ref_leg_right" if zone == "right leg" else "ref_leg_left"
	elif zone == "left arm":
		n = "ref_reel_left"
	elif zone == "right arm":
		n = "ref_reel_right"
	elif along != Vector3.ZERO:
		n = _way_of(along)
	if behind: # struck in the back he pitches on ahead
		_speed = away * 1.6
	_act(n, STAGGER, to_him, 0.0 if behind else 0.7)


## Off his feet and back, the way he is kicked or a little to its side if there is more room; with a wall
## right behind him he only reels against it.
func _knock(away: Vector3, shove: float) -> void:
	var far := shove * (DOWN_AT + shove / SLIDE * 0.35) + LENGTH # what he would need
	var best := away
	var room := 0.0
	if pack != null:
		pack.place.thrown(self, away, far)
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
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * most, 3 | (walks_into & 32)))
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


## How he ends depends on what did it: a blade across him takes him down across it; one from above or a shot low
## down brings him to his knees; a bullet, a boot or a rising cut bows him back off his heels; one already on the
## ground or on his knees burns there; and without a head he sits up a moment longer.
func _fall(along: Vector3, away: Vector3, zone := "body", how := "blade") -> void:
	var was := state
	var was_t := _t
	state = DYING
	_dead_t = 0.0
	_burn_wait = BURN_AFTER
	shape.set_deferred("disabled", true)
	var to_him := atan2(-away.x, -away.z)
	var behind := absf(wrapf(to_him - model.rotation.y, -PI, PI)) > 2.0
	if how == "held": # he burns where he is held
		_was = _root(_clip_t())
	elif burns_there: # and in his coffin where he stands: his eyes open, and that is all
		_act("ref_rise_" + kin, DYING, model.rotation.y, 1.0)
		_rate = 0.16
		_burn_wait = 0.55
	elif how == "head off":
		_act("ref_die_headless", DYING, model.rotation.y, 1.0)
		_burn_wait = 0.34
		_cut_head(along)
	elif was == KNOCKED:
		_clip = "ref_knocked"
		_t = minf(was_t, PLAY.ref_knocked[1])
		_was = _root(_clip_t())
	elif was == KNEEL:
		_act("ref_die_knees", DYING, model.rotation.y, 1.0)
		_t = 0.40
		_was = _root(_clip_t())
	elif how == "blade" and absf(along.y) < 0.55 and zone != "head":
		_act("death", DYING, 0.0, 0.0)
		anim.ease_from_here(0.22)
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
	elif behind or zone.ends_with("leg") or (how == "blade" and along.y < 0.0):
		_act("ref_die_knees", DYING, to_him, 0.0 if behind else 0.7)
	else:
		_act("ref_die_back", DYING, to_him, 0.8)
	fell.emit(self)


## His head goes its own way, and burns there.
func _cut_head(along: Vector3) -> void:
	if not _heads.has(who):
		_heads[who] = _head_mesh()
	var i := anim.joint("Head")
	_head = MeshInstance3D.new()
	_head.mesh = _heads[who]
	_head.extra_cull_margin = 0.5
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head_mats.clear()
	var m: ShaderMaterial = burn_mat.duplicate()
	m.next_pass = burn_mat.next_pass.duplicate()
	_head.material_override = m
	for k: ShaderMaterial in [m, m.next_pass]:
		k.set_shader_parameter("veil", 0.0)
		_head_mats.append(k)
	get_parent().add_child(_head)
	_head.global_transform = model.global_transform * anim.bone_at("Head")
	_head_v = along * Vector3(1, 0, 1) * 1.5 + Vector3.UP * 2.3
	_head_w = Vector3.UP.cross(along) * 5.0 + Vector3.UP * 3.0
	anim.skel.set_bone_pose_scale(i, Vector3.ONE * 0.001)
	anim.skel.set_bone_pose_position(i, anim.skel.get_bone_rest(i).origin * 0.35) # (the neck closes flat, not to a point)


## All of him that hangs on the head bone, in that bone's space.
func _head_mesh() -> ArrayMesh:
	var sk := anim.skel
	var top := anim.joint("Head")
	var on := {}
	for b in sk.get_bone_count():
		var p := b
		while p >= 0 and p != top:
			p = sk.get_bone_parent(p)
		if p == top:
			on[b] = true
	var skin := mesh.skin
	var binds := {}
	for k in skin.get_bind_count():
		var b := skin.get_bind_bone(k)
		if b < 0:
			b = sk.find_bone(skin.get_bind_name(k))
		if on.has(b):
			binds[k] = true
	var inv := sk.get_bone_global_rest(top).affine_inverse()
	var out := ArrayMesh.new()
	for s in mesh.mesh.get_surface_count():
		var a := mesh.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var per := bones.size() / maxi(v.size(), 1)
		var new := {}
		var keep := PackedByteArray()
		keep.resize(v.size())
		for i in v.size():
			var sum := 0.0
			for k in per:
				if binds.has(bones[i * per + k]):
					sum += weights[i * per + k]
			keep[i] = 1 if sum > 0.4 else 0
		for t in range(0, ix.size(), 3):
			if keep[ix[t]] + keep[ix[t + 1]] + keep[ix[t + 2]] < 3:
				continue
			for k in 3:
				var i := ix[t + k]
				if not new.has(i):
					new[i] = new.size()
					st.set_uv(a[Mesh.ARRAY_TEX_UV][i])
					st.set_uv2(a[Mesh.ARRAY_TEX_UV2][i])
					st.set_color(a[Mesh.ARRAY_COLOR][i])
					st.set_normal(inv.basis * a[Mesh.ARRAY_NORMAL][i])
					st.add_vertex(inv * v[i])
				st.add_index(new[i])
		if not new.is_empty():
			st.commit(out)
	return out


func _head_flies(delta: float) -> void:
	if _head == null:
		return
	_head_v.y -= 9.8 * delta
	_head.global_position += _head_v * delta
	var r := 0.11
	var c := _head.global_transform * Vector3(0, 0.09, 0.02)
	var floor_y := Street.ground_y(c.x, c.z) + r
	if c.y < floor_y:
		_head.global_position.y += floor_y - c.y
		_head_v = Vector3(_head_v.x * 0.55, maxf(-_head_v.y * 0.32, 0.0), _head_v.z * 0.55)
		_head_w = Vector3.UP.cross(_head_v) / r
	if _head_w.length() > 0.05:
		var b := Basis(_head_w.normalized(), _head_w.length() * delta)
		_head.global_transform = Transform3D(b * _head.global_transform.basis, c + b * (_head.global_position - c) + Vector3.UP * maxf(floor_y - c.y, 0.0))
	for m in _head_mats:
		m.set_shader_parameter("burn_from", _head.global_transform * Vector3(0, 0.0, 0))
		m.set_shader_parameter("burn", clampf((_dead_t - 0.40) / 0.95, 0.0, 1.0) * 0.62) # (small: the fire is over it sooner)
	if _dead_t > 1.45:
		_no_head()


func _no_head() -> void:
	if _head != null:
		_head.queue_free()
		_head = null
	anim.skel.set_bone_pose_scale(anim.joint("Head"), Vector3.ONE)
	anim.skel.set_bone_pose_position(anim.joint("Head"), anim.skel.get_bone_rest(anim.joint("Head")).origin)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	since_hit += delta
	if freeze > 0.0:
		freeze -= delta
		_show_wounds(0.0)
		return
	_t += delta
	_flinch_t += delta
	_idle_t += delta
	_head_flies(delta)
	if held > 0.0:
		held -= delta
		if state == KNOCKED and _t > 1.15:
			_t = 1.15
	_thrown(delta)
	if up:
		_drop(delta)
	elif _squeeze > 0.0 and alive():
		_squeeze -= delta
		squeeze(delta)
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
		HELD:
			model.rotation.y = lerp_angle(model.rotation.y, _yaw_to, 1.0 - exp(-16.0 * delta))
			var way: Vector3 = _drawn[0].lerp(_drawn[1], smoothstep(0.10, 0.38, _t))
			global_position = Vector3(way.x, global_position.y, way.z)
			if _t > 0.85: # (whoever had him let go)
				state = STAND
				_t = 0.0
				anim.ease_from_here(0.45)
		STAGGER, KNEEL:
			model.rotation.y = lerp_angle(model.rotation.y, _yaw_to, 1.0 - exp(-14.0 * delta))
			_walk_clip()
			if _clip_t() >= _to():
				state = STAND
				_t = 0.0
				anim.ease_from_here(0.45)
		STAND:
			_walked = false
			_backs = false
			if told.is_valid():
				told.call(self, delta)
			elif pack != null and pack.on:
				mind.think(delta)
			else:
				_face(delta)
			if not _walked:
				_gait_speed = 0.0
		WAKE:
			if _t > (1.0 if _clip.begins_with("ref_rise") else 0.14) and hero != null: # (straight out of his box first)
				_round_to(hero.global_position - global_position, 1.8 if tough else 3.6, delta)
			_walk_clip()
			if _clip_t() >= _to():
				state = STAND
				_t = 0.0
				anim.ease_from_here(0.3)
		ATTACK:
			_blow_goes(delta)
		CLIMB:
			_climbs(delta)
		BITE:
			_worries(delta)
		DODGE:
			_round_to(hero.global_position - global_position, 4.0, delta)
			_walk_clip()
			if _clip_t() >= _to():
				state = STAND
				_t = 0.0
				anim.ease_from_here(0.25)
		DYING:
			_dead_t += delta
			if _clip != "ref_knocked":
				model.rotation.y = lerp_angle(model.rotation.y, _yaw_to, 1.0 - exp(-7.0 * delta))
			_walk_clip()
			if _dead_t > _burn_wait:
				var _t0 := _t
				state = BURNING
				_t = 0.0
				_burn_t0 = _t0
				_burn_from(0.0)
				ashes.emit(self)
		BURNING:
			_dead_t += delta
			_t += _burn_t0
			_walk_clip()
			_t -= _burn_t0
			_burn("burn", clampf(_t / BURN, 0.0, 1.0) * 1.15)
			if _t >= BURN:
				state = GONE
				model.visible = false
		GONE:
			_dead_t += delta
			if returns and _dead_t >= BACK_AFTER and (hero == null or hero.global_position.distance_to(home) > 1.3):
				_return()
		RETURNING:
			_burn("burn", (1.0 - clampf(_t / 1.1, 0.0, 1.0)) * 1.15)
			if _t >= 1.1:
				state = STAND
				_burn("burn", 0.0)
				_wear(mat)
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
	if hero != null and not hero.posed.is_valid():
		var line := (hero.global_position - from) * Vector3(1, 0, 1)
		var to := (global_position - from) * Vector3(1, 0, 1)
		var along := to.dot(line.normalized())
		if along < line.length() - 0.25 and along > -0.5 and (to - line.normalized() * along).length() < 0.62 * bulk:
			want = 0.8
		# and right before the lens he is hardly there at all: nobody fills the picture with his back
		var lens := get_viewport().get_camera_3d()
		var ahead := -lens.global_basis.z
		if pack != null and lens == pack.cam and to.normalized().dot((ahead * Vector3(1, 0, 1)).normalized()) > 0.2:
			want = maxf(want, smoothstep(1.45, 0.90, to.length()) * 0.92)
	var was := _veil
	_veil = move_toward(_veil, want, delta * (9.0 if want > _veil else 5.0))
	if _veil != was:
		_burn("veil", _veil)
	if alive():
		var m := burn_mat if _veil > 0.0 else mat
		if mesh.material_override != m:
			_burn("burn", 0.0)
			_wear(m)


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
	var knows: bool = pack != null and pack.on
	var much := 1.0
	if knows and not mind.awake: # only half sure of it
		much = mind.sure * 0.7
	if looks_to != null and state == STAND:
		var there: Vector3 = (looks_to as Vector3) - global_position - Vector3.UP * height * 0.92
		want.x = clampf(wrapf(atan2(there.x, there.z) - model.rotation.y, -PI, PI), -1.1, 1.1)
		want.y = clampf(atan2(there.y, Vector2(there.x, there.z).length()), -0.5, 0.4)
		much = 0.0
	if hero != null and (state == STAND or state == STAGGER or state >= WAKE and state != BITE and _t > 0.1 or (state == KNEEL and _t > 1.2)) and hero.global_position.distance_to(global_position) < (30.0 if knows else WATCH) and much > 0.0:
		var to := hero.global_position + Vector3.UP * 1.65 - global_position - Vector3.UP * height * 0.92
		want.x = clampf(wrapf(atan2(to.x, to.z) - model.rotation.y, -PI, PI), -1.1, 1.1)
		want.y = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.4)
		if _gait_speed > 0.2 or state == ATTACK: # (those clips already look ahead)
			want.y *= 0.4
		want *= much
	_look = _look.lerp(want, 1.0 - exp(-5.0 * delta))
	if _look.length() < 0.005:
		return
	for b in [["neck", 0.4], ["Head", 0.6]]:
		var i := anim.joint(b[0])
		var g := anim.bone_at(b[0]).basis.get_rotation_quaternion()
		var parent := g * anim.q[i].inverse()
		var yaw: float = _look.x * b[1]
		anim.q[i] = (parent.inverse() * Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, -_look.y * b[1]) * g).normalized()


func _go(m: Vector3) -> void:
	var hit := move_and_collide(m)
	if hit != null:
		var n := hit.get_normal() * Vector3(1, 0, 1)
		if n.length() > 0.01:
			move_and_collide(hit.get_remainder().slide(n.normalized()) * Vector3(1, 0, 1))
	if not up:
		global_position.y = Street.ground_y(global_position.x, global_position.z) + perch


# ---------------------------------------------------------------- hunting
## Out of his coffin: his head first, his eyes, then one long step.
func rise() -> void:
	asleep = false
	stirs = false
	told = Callable()
	stance = ""
	looks_to = null
	mind.awake = true
	mind.cool = 0.9
	_act("ref_rise_" + kin, WAKE, model.rotation.y, 1.0)


## Something is there: the head round, and he is awake.
func wake() -> void:
	if state != STAND:
		return
	_act(OWN[kin].wake[0], WAKE, model.rotation.y, 1.0)
	pack.told(self)


func _round_to(d: Vector3, most: float, delta: float) -> float:
	var off := wrapf(atan2(d.x, d.z) - model.rotation.y, -PI, PI)
	model.rotation.y += clampf(off * 9.0, -most, most) * delta
	return off


## On his feet that way, `speed` metres a second: he turns to it, and goes where he faces.
func walk(dir: Vector3, speed: float, delta: float) -> void:
	_walked = true
	_shuffle = 0.0
	if dir.length() > 0.01:
		var off := _round_to(dir, mind.w.turn, delta)
		if speed < 0.2 and absf(off) > 0.1:
			_shuffle = 1.0
	var was := global_position
	_go(Vector3(sin(model.rotation.y), 0, cos(model.rotation.y)) * speed * delta)
	var made := ((global_position - was) * Vector3(1, 0, 1)).length() / maxf(delta, 0.0001)
	_gait_speed = lerpf(_gait_speed, made, 1.0 - exp(-14.0 * delta))


## Backwards that way, his face to where he came from.
func back_off(dir: Vector3, speed: float, turn: float, delta: float) -> void:
	_walked = true
	_backs = true
	_shuffle = 0.0
	_round_to(-dir, turn, delta)
	var was := global_position
	_go(dir * speed * delta)
	var made := ((global_position - was) * Vector3(1, 0, 1)).length() / maxf(delta, 0.0001)
	_gait_speed = lerpf(_gait_speed, minf(made, mind.w.prowl), 1.0 - exp(-14.0 * delta))


## Into another stance ("": his own), softly.
func take_stance(n: String) -> void:
	if n != stance:
		stance = n
		_idle_t = 0.0
		anim.ease_from_here(0.4)


## Where he is, turned to that place.
func stand_to(at: Vector3, turn: float, delta: float) -> void:
	var to := at - global_position
	var off := wrapf(atan2(to.x, to.z) - model.rotation.y, -PI, PI)
	if _shuffle <= 0.0 and absf(off) > 0.45:
		_shuffle = 1.0
	if _shuffle > 0.0:
		model.rotation.y += clampf(off, -turn * delta, turn * delta)
		if absf(off) < 0.06:
			_shuffle = 0.0


## Out from where he cannot stand, through whatever holds him.
func squeeze(delta: float) -> void:
	var to: Vector3 = (pack.way.room_near(global_position) - global_position) * Vector3(1, 0, 1) if pack != null else Vector3.ZERO
	global_position += to.limit_length(1.6 * delta)
	global_position.y = Street.ground_y(global_position.x, global_position.z)


## Strikes: `n` is the clip, `b` what it does (hunter.gd BLOWS). His step is made shorter or longer to end at the
## right distance from where the hero is now.
func strike(n: String, b: Dictionary) -> void:
	var to := (hero.global_position - global_position) * Vector3(1, 0, 1)
	_act(n, ATTACK, atan2(to.x, to.z), 1.0)
	_rate = mind.w.pace * pack.quick * (1.12 if angry else 1.0)
	_blow = b
	_landed_it = false
	_struck_twice = false
	_lashed = false
	_gait_speed = 0.0
	_extra = 0.0
	_k = 1.0
	var own := _root(lerpf(b.hit[0], b.hit[1], 0.5)).y * model.scale.x
	if b.has("near"):
		_k = clampf((to.length() - b.get("stop", 0.5)) / own, 0.6, 1.45)
	else:
		var need: float = to.length() - b.ideal
		_extra = clampf(need - own, 0.0, b.extra)
		_k = clampf(need / maxf(own, 0.05), 0.1, 1.0)
	winding.emit(self, b.how)


func _blow_goes(delta: float) -> void:
	var was := _clip_t() - delta * _rate
	var t := _clip_t()
	var to := (hero.global_position - global_position) * Vector3(1, 0, 1)
	if t < _blow.track and not hero.dead():
		_round_to(to, 2.4 if tough else 5.0, delta)
	var now := _root(t)
	var step := Vector3(now.x - _was.x, 0, (now.y - _was.y) * _k) * model.scale.x
	_was = now
	var from: float = _blow.track - 0.06
	step.z += _extra * (smoothstep(from, _blow.hit[0] + 0.04, t) - smoothstep(from, _blow.hit[0] + 0.04, was))
	if not (to.length() < 0.60 + 0.2 * bulk and step.z > 0.0 and absf(hero.global_position.y - global_position.y) < 1.0): # (not through him)
		_go(step.rotated(Vector3.UP, model.rotation.y))
	if t >= _blow.hit[0] - 0.04 and not _lashed:
		_lashed = true
		lashed.emit(self, _blow.how)
	var second: bool = _blow.has("again") and t >= _blow.again[0]
	if second and was < _blow.again[0]: # (the other hand finds him too, unless he got clear of the first and stays so)
		_struck_twice = _landed_it
		_landed_it = false
		if _struck_twice and hero.reeling():
			hero.safe_t = 0.0
		lashed.emit(self, _blow.how)
	if (t >= _blow.hit[0] and t <= _blow.hit[1] or second and t <= _blow.again[1]) and not _landed_it and _reaches():
		if _blow.how == "bite":
			if hero.seized(self):
				_landed_it = true
				_bite_way = (global_position - hero.global_position) * Vector3(1, 0, 1)
				_bite_way = _bite_way.normalized() if _bite_way.length() > 0.05 else Vector3.BACK
				_act(OWN[kin].bite, BITE, atan2(-_bite_way.x, -_bite_way.z), 1.0)
				return
		else:
			_landed_it = hero.struck_by(_blow.damage * (pack.mild if health < health_max else 1.0) * (pack.answers() if mind.sly and pack.wise > 0.0 else 1.0), global_position, _blow.how)
	if t >= _to():
		state = STAND
		_t = 0.0
		anim.ease_from_here(0.3)
		mind.struck(_landed_it or _struck_twice)


## The hero is where this blow goes.
func _reaches() -> bool:
	var to := hero.global_position - global_position
	var d := Vector2(to.x, to.z).length()
	if d > _blow.reach or to.y > _blow.high or to.y < -1.0:
		return false
	return d < 0.6 or absf(wrapf(atan2(to.x, to.z) - model.rotation.y, -PI, PI)) < _blow.wide


## On the hero, till he is shaken off: hero.gd says when.
func _worries(delta: float) -> void:
	if hero.held_by != self:
		state = STAND
		_t = 0.0
		return
	var once: float = anim.clips[OWN[kin].bite].len
	if _t > once:
		_t -= once
	var at := hero.global_position + _bite_way * (0.23 + 0.06 * bulk)
	global_position = global_position.lerp(Vector3(at.x, hero.global_position.y, at.z), 1.0 - exp(-18.0 * delta))
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-_bite_way.x, -_bite_way.z), 1.0 - exp(-16.0 * delta))


## The hero has torn him off (`shove` metres a second), or he has had what he wanted.
func off_him(shove: float) -> void:
	if state != BITE:
		return
	state = STAND
	_t = 0.0
	anim.ease_from_here(0.2)
	mind.struck(true)
	mind.cool = 2.6
	if shove > 0.0:
		_knock(_bite_way, shove)


## Out from under a blow that is on its way, to his `left` or his right (pack.gd says when).
func slip(left: bool) -> void:
	_act(OWN[kin].slip[0 if left else 1], DODGE, model.rotation.y, 1.0)
	_gait_speed = 0.0
	slipped.emit(self)


## Up on to something, to `at`.
func climb(at: Vector3) -> void:
	_act(OWN[kin].climb, CLIMB, atan2(at.x - global_position.x, at.z - global_position.z), 1.0)
	_rate = (0.8 if tough else 1.0) * clampf(1.7 / maxf(at.y - global_position.y, 0.1), 0.55, 1.0) # (a bus takes longer than a bonnet)
	_drawn = [global_position, at]
	_gait_speed = 0.0
	collision_mask = 0


## Over whatever stands between him and `to`, in one leap (the club: over a table).
func vault(to: Vector3) -> void:
	climb(to)
	_rate = 0.62
	_arc = 1.0


func _climbs(delta: float) -> void:
	model.rotation.y = lerp_angle(model.rotation.y, _yaw_to, 1.0 - exp(-12.0 * delta))
	var t := _clip_t()
	var a: Vector3 = _drawn[0]
	var b: Vector3 = _drawn[1]
	var along := clampf((t - 0.28) / 0.34, 0.0, 1.0)
	var high := along
	if _clip == "ref_climb":
		along = smoothstep(0.42, 0.80, t)
		high = smoothstep(0.22, 0.66, t)
	global_position = Vector3(lerpf(a.x, b.x, along), lerpf(a.y, b.y, high) + sin(PI * along) * (_arc if _arc > 0.0 else 0.4 if _clip == "ref_spring" else 0.0), lerpf(a.z, b.z, along))
	if t >= _to():
		_arc = 0.0
		collision_mask = walks_into
		_set_up(true)
		state = STAND
		_t = 0.0
		anim.ease_from_here(0.25)
		if _loose:
			_loose = false
			_act(OWN[kin].wake[0], WAKE, model.rotation.y, 1.0)


## On top of something his body is measured from the knee up, so that a roof does not stop him (hero.gd KNEE).
func _set_up(yes: bool) -> void:
	up = yes
	_vy = 0.0
	var knee := 0.5 if yes else 0.0
	(shape.shape as CapsuleShape3D).height = height - knee
	shape.position.y = knee + (height - knee) * 0.5


func falling() -> bool:
	return up and _vy < -0.5


## What is under him carries him, or he falls to it.
func _drop(delta: float) -> void:
	if state == CLIMB or pack == null:
		return
	var p := global_position
	var top: float = pack.place.top_y(p.x, p.z, p.y + 0.4)
	if p.y > top + 0.32 or _vy < 0.0:
		_vy -= 19.0 * delta
		p.y = maxf(p.y + _vy * delta, top)
	else:
		p.y = top
	if p.y <= top + 0.001:
		if _vy < -3.0 and state == STAND:
			anim.ease_from_here(0.15)
		_vy = 0.0
		if top <= Street.ground_y(p.x, p.z) + 0.2:
			_set_up(false)
			_squeeze = 0.6
	global_position = p


## Not on this street at all, till reset().
func leave() -> void:
	reset()
	drawn_to = null
	state = GONE
	returns = false
	model.visible = false
	shape.disabled = true
	health = 0.0


func _burn_from(v: float) -> void:
	_burn("burn", v)
	_wear(burn_mat)


func _return() -> void:
	health = health_max
	second = twice
	angry = false
	_loose = false
	since_hit = 99.0
	_lean = Vector3.ZERO
	_lean_v = Vector3.ZERO
	_wounds = [Vector4.ZERO, Vector4.ZERO]
	_speed = Vector3.ZERO
	_look = Vector2.ZERO
	_shuffle = 0.0
	_bits.clear()
	_flinch_t = 9.0
	held = 0.0
	told = Callable()
	stance = ""
	say = -1.0
	looks_to = null
	hand = {}
	_hand_w = 0.0
	glow = -1.0
	pose_at = -1.0
	apart = false
	proud = false
	holds_at = 0.0
	slides = false
	asleep = false
	stirs = false
	burns_there = false
	perch = 0.0
	_shut(0.0)
	_no_head()
	_set_up(false)
	_arc = 0.0
	collision_mask = walks_into
	_gait_speed = 0.0
	_gait = ""
	_squeeze = 0.0
	mind.reset()
	global_position = home
	model.rotation.y = home_yaw
	model.visible = true
	shape.disabled = false
	state = RETURNING
	_t = 0.0
	_burn_from(1.15)


## How far his eyes are shut.
func _shut(k: float) -> void:
	if k == _lids:
		return
	_lids = k
	mat.set_shader_parameter("lids", k)
	burn_mat.set_shader_parameter("lids", k)


## Straight back to his post, whole (a new game).
func reset() -> void:
	_return()
	state = STAND
	freeze = 0.0
	anim._fade = 0.0
	_burn("burn", 0.0)
	_wear(mat)
	_pose(0.0)
	_show_wounds(0.0)


# ---------------------------------------------------------------- his body
func _pose(delta: float) -> void:
	_limbs.clear()
	var c: Dictionary = anim.clips[stance] if stance != "" else anim.clips.idle
	anim.mix(c, fposmod(_idle_at(), c.len), 1.0, PackedFloat32Array(), slides)
	match state:
		STAGGER, KNEEL, HELD, WAKE, ATTACK, CLIMB, BITE, DODGE:
			anim.mix(anim.clips[_clip], _clip_t(), 1.0, PackedFloat32Array(), true)
			if state == ATTACK and _blow.how == "claw":
				_claws_on_him()
		KNOCKED:
			anim.mix(anim.clips.ref_knocked, _t, 1.0, PackedFloat32Array(), true)
		STAND:
			_legs(delta)
			if _shuffle > 0.0 and _gait == "": # one boot, then the other
				var beat := fposmod(_idle_t * 2.4, 1.0)
				var s := "Left" if beat < 0.5 else "Right"
				var p := anim.bone_at(s + "Foot").origin
				anim.leg_to(s, Vector2(p.x, p.z), 1.0, sin(PI * fposmod(beat * 2.0, 1.0)) * 0.05)
		DYING, BURNING:
			var t0 := _t
			_t += _burn_t0 if state == BURNING else 0.0
			anim.mix(anim.clips[_clip], _clip_t(), 1.0, PackedFloat32Array(), _clip != "death")
			_t = t0
	if _flinch_t < FLINCH and state == STAND: # quickly into it, slowly out
		var f := _flinch_t / FLINCH
		anim.mix(anim.clips[_flinch], 0.04 + minf(_flinch_t, 0.2), _much * smoothstep(0.0, 0.12, f) * (1.0 - smoothstep(0.35, 1.0, f)), _upper)
	for j in _bits.keys():
		var b: Array = _bits[j]
		var h := minf(delta, 0.03)
		b[1] += (-b[0] * 120.0 - b[1] * 12.0) * h
		b[0] += b[1] * h
		if b[0].length() < 0.004 and b[1].length() < 0.05:
			_bits.erase(j)
			continue
		var a: Vector3 = (b[0] as Vector3).limit_length(1.1).rotated(Vector3.UP, -model.rotation.y)
		if a.length() > 0.001:
			anim.over(j, Quaternion(a.normalized(), a.length()))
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
	if not hand.is_empty():
		_hand_was = hand
	_hand_w = move_toward(_hand_w, 1.0 if not hand.is_empty() else 0.0, delta * 2.6)
	if _hand_w > 0.0:
		anim.arm_to(_hand_was.side, _hand_was.to, smoothstep(0.0, 1.0, _hand_w) * _hand_was.get("w", 1.0), _hand_was.get("elbow", Vector3(0.3, -0.8, -0.3)))
	if jaw >= 0:
		var wide := 1.0 if state in [STAGGER, KNEEL, HELD, DYING, BURNING, BITE, CLIMB] or (state == WAKE and _clip_t() > OWN[kin].wake[1] * 0.50) or (state == ATTACK and _clip_t() < _blow.hit[1] + 0.2) or (state == KNOCKED and _t < 0.9) or since_hit < 0.45 else 0.0
		if say >= 0.0:
			_gape = move_toward(_gape, say * mouth, delta * 14.0)
		else:
			_gape = move_toward(_gape, wide, delta * (9.0 if wide > _gape else 2.5))
		anim.q[jaw] = anim.rest_q[jaw] * Quaternion(anim.skel.get_bone_global_rest(jaw).basis.inverse() * Vector3.RIGHT, _gape * 0.23)
	var bent := 1.0 if state in [ATTACK, BITE, CLIMB] or (state == WAKE and _clip_t() > OWN[kin].wake[1] * 0.45) or (state == STAND and _gait == OWN[kin].run and not tough) else 0.45 if mind.awake else 0.0
	_claws = move_toward(_claws, bent, delta * 7.0)
	if absf(_claws - _claws_shown) > 0.03 or (_claws != _claws_shown and _claws == bent):
		_claws_shown = _claws
		for h in _hands:
			h.pose(_claws * (Characters.ALL[who].claws + 0.2) - 0.2, 0.0, -0.7)
	anim.fade_in(delta)
	anim.show_pose()
	if delta > 0.0:
		_went = _went.lerp((global_position - _was_at) / delta, 0.4)
	_was_at = global_position
	tails.update(delta, _went.rotated(Vector3.UP, -model.rotation.y))


## The clips are posed for one distance. Here the hand that strikes is led the rest of the way, on to his body.
func _claws_on_him() -> void:
	var out := (global_position - hero.global_position) * Vector3(1, 0, 1)
	if out.length() > 1.6 or out.length() < 0.2:
		return
	out = out.normalized()
	var t := _clip_t()
	var first := "Left" if _clip.ends_with("_left") else "Right"
	var goes := [[first, _blow.hit]]
	if _blow.has("again"):
		goes.append(["Right" if first == "Left" else "Left", _blow.again])
	for g in goes:
		var w := smoothstep(g[1][0] - 0.12, g[1][0] + 0.02, t) * (1.0 - smoothstep(g[1][1], g[1][1] + 0.14, t))
		if w <= 0.0:
			continue
		var x := model.global_transform
		var is_: Transform3D = anim.bone_at(g[0] + "Hand")
		var p: Vector3 = x * is_.origin - hero.global_position
		var side := out.cross(Vector3.UP)
		var to: Vector3 = hero.global_position + out * minf(p.dot(out), CLAW) + side * clampf(p.dot(side), -0.17, 0.17) + Vector3.UP * clampf(p.y, 1.0, 1.5)
		anim.arm_to(g[0], Transform3D(is_.basis, x.affine_inverse() * to), w, Vector3(0.8 if g[0] == "Left" else -0.8, -0.3, 0.0))


## Walking and running: the clip goes on by the ground he has really covered, so that his boots stand.
func _legs(delta: float) -> void:
	var fast: float = mind.w.prowl + (0.25 if _gait == OWN[kin].run else 0.55)
	var n := "" if _gait_speed < 0.12 else (OWN[kin].run as String if _gait_speed > fast or tough else OWN[kin].prowl as String)
	if n != _gait:
		anim.ease_from_here(0.22)
		if n == "" or _gait == "":
			_phase = 0.0
		_gait = n
	if n == "":
		return
	var r: PackedVector2Array = _roots[n]
	var was := _phase
	_phase = fposmod(_phase + _gait_speed * delta * (-1.0 if _backs else 1.0) / ((r[-1].y - r[0].y) * model.scale.x), 1.0)
	if tough and int(was * 2.0) != int(_phase * 2.0):
		stomped.emit(self)
	anim.mix(anim.clips[n], _phase * anim.clips[n].len, 1.0, PackedFloat32Array(), true)


## Where he is in his stance. A twitchy one goes through it in snatches: still, then all at once.
func _idle_at() -> float:
	if pose_at >= 0.0:
		return pose_at
	var beat: float = Characters.ALL[who].get("twitch", 0.0)
	if beat <= 0.0 or stance != "":
		return _idle_t
	var i := floorf(_idle_t / beat)
	return (i + smoothstep(0.0, 0.32, _idle_t / beat - i)) * beat


func _show_wounds(delta: float) -> void:
	if state == BURNING or state == RETURNING:
		_burn("burn_from", _chest() * Vector3(_last_wound.x, _last_wound.y, _last_wound.z))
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
			mat.set_shader_parameter("wound_dir%d" % i, (x.basis * _wound_dir[i]).limit_length(1.0))
			burn_mat.set_shader_parameter("wound%d" % i, Vector4(p.x, p.y, p.z, w.w))
			burn_mat.set_shader_parameter("wound_dir%d" % i, (x.basis * _wound_dir[i]).limit_length(1.0))
		elif delta == 0.0:
			mat.set_shader_parameter("wound%d" % i, Vector4.ZERO)
