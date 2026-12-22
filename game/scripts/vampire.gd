extends CharacterBody3D
## A vampire who stands at his post and can be fought: he watches the hero when he is near, gives way where and
## how he was struck (`hurt()` says which part, from where and with what), is kicked off his feet and gets up
## again, sinks to his knees with silver in his head, falls when he has had enough, burns to ash and is back at
## his post some seconds later. He does not chase or attack yet.

signal fell(who: Node)
signal ashes(who: Node)
signal landed(who: Node) # on his back, after a kick

const Characters = preload("res://scripts/characters.gd")
const BodyAnim = preload("res://scripts/body_anim.gd")
const Street = preload("res://scripts/street.gd")
const Hands = preload("res://scripts/hands.gd")

enum { STAND, STAGGER, DYING, BURNING, GONE, RETURNING, KNOCKED, KNEEL, HELD }

const BACK_AFTER := 10.0 # seconds from his fall to his return
const BURN := 1.5
const BURN_AFTER := 0.14 # seconds into his fall: he goes up as his knees give, and never reaches the ground whole
## clip -> [from, to (seconds of the clip), speed]
const PLAY := {
	"ref_reel_back": [0.0, 1.05, 1.1], "ref_reel_left": [0.0, 1.0, 1.1], "ref_reel_right": [0.0, 1.0, 1.1],
	"ref_leg_left": [0.0, 1.20, 1.0], "ref_leg_right": [0.0, 1.20, 1.0], "ref_kneel": [0.0, 3.0, 1.0],
	"death": [1.18, 2.45, 1.15], "ref_die_back": [0.0, 1.30, 1.0], "ref_die_knees": [0.0, 1.50, 1.0], "ref_die_headless": [0.0, 1.50, 1.0],
	"ref_knocked": [0.0, 1.20, 1.0], "ref_grab_down": [0.0, 2.0, 1.0], "ref_grab_up": [0.0, 2.0, 1.0],
}
const KNEELS := [0.30, 2.05] # from when to when of that clip he is on his knees
const FLINCH := 0.55 # seconds a light cut shows in him
const DOWN_AT := 0.48 # the kicked-back clip (ref_knocked): his back meets the street
const UP_AT := 2.05 # and he is on his feet, near enough
const SLIDE := 15.0 # m/s lost each second on the wet street
const LENGTH := 1.15 # metres of him behind his hips, lying: no wall may be nearer than that
const WATCH := 7.0 # metres: he turns to a hero this near
const FAR := 44.0 # metres: in Phone Mode he is not drawn beyond this, lost in the mist
const NEAR := [15.0, 8.0] # metres from the camera (PC, Phone Mode): beyond it the copy with a quarter of the triangles
const REACH := 0.05 # metres past his skin that still count
const TRUNK := [["Spine02", 0.35], ["Spine01", 0.35], ["Spine", 0.4], ["neck", 0.35], ["Head", 0.3]]

var kind := ""
var who := "" # his entry in characters.gd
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
var hair_mat: ShaderMaterial
var jaw := -1
var _limbs := [] # where he can be hit, in his own space, for the pose he is in
var _gape := 0.0 # his mouth, wider than it hangs
var mesh: MeshInstance3D
var far_mesh: MeshInstance3D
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


func setup(n: String, w: String, at: Vector3, yaw: float, variant: int, spill: Texture2D, hp: float) -> void:
	name = n + "Body"
	kind = n
	who = w
	var c: Dictionary = Characters.ALL[who]
	height = c.height
	bulk = c.bulk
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
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28 * bulk
	cap.height = height
	shape.shape = cap
	shape.position.y = height * 0.5
	add_child(shape)
	model = Characters.make(who)
	model.name = n
	add_child(model)
	mesh = model.get_node("Skeleton3D/Mesh")
	far_mesh = model.get_node_or_null("Skeleton3D/MeshFar")
	var wear: Dictionary = c.wear[variant % (c.wear as Array).size()]
	mat = _stuff("character_wound", "body", spill, wear)
	burn_mat = _stuff("character_burn", "body", spill, wear)
	for m: MeshInstance3D in [mesh, far_mesh]:
		if m == null:
			continue
		if m.mesh.get_surface_count() > 1:
			if hair_mat == null:
				hair_mat = _stuff("hair_burn", "hair", spill, wear)
				hair_mat.set_shader_parameter("has_orm", 0.0)
				hair_mat.set_shader_parameter("gloss", 0.12)
				hair_mat.set_shader_parameter("tint", wear.get("hair", Color.WHITE))
			m.set_surface_override_material(1, hair_mat)
		m.extra_cull_margin = 1.0
		m.layers = 2 # they stand on the sidewalk: left out of the road's mirror
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wear(mat)
	model.rotation.y = yaw
	for s in ["Left", "Right"]:
		var h := Hands.new()
		if h.setup(model.get_node("Skeleton3D"), s):
			h.pose(c.get("claws", 0.1))
	anim.setup_clips(model, [c.idle, "death", "ref_reel_back", "ref_reel_left", "ref_reel_right", "ref_leg_left", "ref_leg_right", "ref_kneel", "ref_die_back", "ref_die_knees", "ref_die_headless", "ref_knocked", "ref_grab_down", "ref_grab_up"])
	for p in PLAY:
		if p.begins_with("ref_"):
			_roots[p] = (anim.clips[p].a as Animation).get_meta("root")
	_upper.resize(anim.skel.get_bone_count())
	for j in [["Spine02", 0.6], ["Spine01", 0.8], ["Spine", 1.0], ["neck", 1.0], ["Head", 1.0], ["LeftShoulder", 1.0], ["LeftArm", 0.9], ["LeftForeArm", 0.8], ["LeftHand", 0.8], ["RightShoulder", 1.0], ["RightArm", 0.9], ["RightForeArm", 0.8], ["RightHand", 0.8]]:
		_upper[anim.joint(j[0])] = j[1]
	anim.clips.idle = anim.clips[c.idle]
	jaw = anim.skel.find_bone("Jaw")
	_idle_t = randf() * 3.0
	_pose(0.0)


func _stuff(shader: String, part: String, spill: Texture2D, wear: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("spill_map", spill)
	for t in ["albedo", "normal", "orm"]:
		for e in [".jpg", ".png"]:
			var p: String = (Characters.ALL[who].textures as String) % [part, t] + e
			if ResourceLoader.exists(p):
				m.set_shader_parameter(t + "_tex", load(p))
	for k in ["skin", "cloth1", "cloth2"]:
		if wear.has(k):
			m.set_shader_parameter(k + "_tint", wear[k])
	return m


func _wear(m: ShaderMaterial) -> void:
	mesh.set_surface_override_material(0, m)
	if far_mesh != null:
		far_mesh.set_surface_override_material(0, m)


## How burnt away and how see-through he is, for all he is made of.
func _burn(k: String, v: Variant) -> void:
	burn_mat.set_shader_parameter(k, v)
	if hair_mat != null:
		hair_mat.set_shader_parameter(k, v)


func alive() -> bool:
	return state == STAND or state == STAGGER or state == KNOCKED or state == KNEEL or state == HELD


## On his feet: worth turning to.
func standing() -> bool:
	return state == STAND or state == STAGGER or state == KNEEL or (state == KNOCKED and _t > UP_AT)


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


## What a gun is laid on.
func chest_at() -> Vector3:
	return model.global_transform * (anim.bone_at("Spine01").origin as Vector3).lerp(anim.bone_at("Spine").origin, 0.45)


## Whether a blade from a to b touches his body: [the point on his skin, the zone (characters.gd "hit")], or empty.
func touched_by(a: Vector3, b: Vector3, down := false) -> Array:
	if not _in_reach(a, b, down):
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
	if not _in_reach(a, b, true):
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
	if how == "head off" and (tough or not kneeling()):
		how = "blade"
	if how == "head off":
		damage = health
	if how == "held":
		_flinch_t = 9.0
	health -= damage
	since_hit = 0.0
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
	elif heavy or how == "shot":
		_reel(away, along, zone)
	else:
		_flinch = _way_of(along)
		_flinch_t = 0.0
		_much = 0.85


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
	_flinch_t = 9.0
	_was = _root(_from())
	anim.ease_from_here(0.12)
	_yaw_to = lerp_angle(model.rotation.y, yaw, share)


func _from() -> float:
	return PLAY[_clip][0]


func _clip_t() -> float:
	return clampf(PLAY[_clip][0] + _t * PLAY[_clip][2], PLAY[_clip][0], PLAY[_clip][1])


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
	_head.layers = 2
	_head.extra_cull_margin = 0.5
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head_mats.clear()
	for k in _head.mesh.get_surface_count():
		var m: ShaderMaterial = (burn_mat if k == 0 or hair_mat == null else hair_mat).duplicate()
		m.set_shader_parameter("veil", 0.0)
		_head.set_surface_override_material(k, m)
		_head_mats.append(m)
	get_parent().add_child(_head)
	_head.global_transform = model.global_transform * anim.bone_at("Head")
	_head_v = along * Vector3(1, 0, 1) * 1.5 + Vector3.UP * 2.3
	_head_w = Vector3.UP.cross(along) * 5.0 + Vector3.UP * 3.0
	anim.skel.set_bone_pose_scale(i, Vector3.ONE * 0.001)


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
		var tan: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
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
					st.set_normal(inv.basis * a[Mesh.ARRAY_NORMAL][i])
					if not tan.is_empty():
						var x := inv.basis * Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])
						st.set_tangent(Plane(x.x, x.y, x.z, tan[i * 4 + 3]))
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
			if _clip_t() >= PLAY[_clip][1]:
				state = STAND
				_t = 0.0
				anim.ease_from_here(0.45)
		STAND:
			_face(delta)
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
	var far := FAR if get_node("/root/Settings").phone_mode else 0.0 # (by path: the checks load this file early)
	var near: float = NEAR[1 if far > 0.0 else 0]
	if far_mesh != null and mesh.visibility_range_end != near:
		mesh.visibility_range_end = near
		mesh.visibility_range_end_margin = 0.6
		far_mesh.visibility_range_begin = near
		far_mesh.visibility_range_begin_margin = 0.6
		far_mesh.visibility_range_end = far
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
		_burn("veil", _veil)
	if alive():
		var m := burn_mat if _veil > 0.0 else mat
		if mesh.get_surface_override_material(0) != m:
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
	if hero != null and (state == STAND or state == STAGGER or (state == KNEEL and _t > 1.2)) and hero.global_position.distance_to(global_position) < WATCH:
		var to := hero.global_position + Vector3.UP * 1.65 - global_position - Vector3.UP * height * 0.92
		want.x = clampf(wrapf(atan2(to.x, to.z) - model.rotation.y, -PI, PI), -1.1, 1.1)
		want.y = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.4) + Characters.ALL[who].get("hang", 0.0)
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
	global_position.y = Street.ground_y(global_position.x, global_position.z)


func _burn_from(v: float) -> void:
	_burn("burn", v)
	_wear(burn_mat)


func _return() -> void:
	health = health_max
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
	_no_head()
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
	_burn("burn", 0.0)
	_wear(mat)
	_pose(0.0)
	_show_wounds(0.0)


# ---------------------------------------------------------------- his body
func _pose(delta: float) -> void:
	_limbs.clear()
	var c: Dictionary = anim.clips.idle
	anim.mix(c, fposmod(_idle_at(), c.len))
	match state:
		STAGGER, KNEEL, HELD:
			anim.mix(anim.clips[_clip], _clip_t(), 1.0, PackedFloat32Array(), true)
		KNOCKED:
			anim.mix(anim.clips.ref_knocked, _t, 1.0, PackedFloat32Array(), true)
		STAND:
			if _shuffle > 0.0: # one boot, then the other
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
	if jaw >= 0:
		var wide := 1.0 if state in [STAGGER, KNEEL, HELD, DYING, BURNING] or (state == KNOCKED and _t < 0.9) or since_hit < 0.45 else 0.0
		_gape = move_toward(_gape, wide, delta * (9.0 if wide > _gape else 2.5))
		anim.q[jaw] = anim.rest_q[jaw] * Quaternion(anim.skel.get_bone_global_rest(jaw).basis.inverse() * Vector3.RIGHT, _gape * 0.22)
	anim.fade_in(delta)
	anim.show_pose()


## Where he is in his stance. A twitchy one goes through it in snatches: still, then all at once.
func _idle_at() -> float:
	var beat: float = Characters.ALL[who].get("twitch", 0.0)
	if beat <= 0.0:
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
