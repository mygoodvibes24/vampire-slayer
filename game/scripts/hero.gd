extends CharacterBody3D
## The hero (stand-in body): turns toward where he is told to go and walks, runs or sprints there, and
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

const WS = preload("res://scripts/world_scale.gd")
const HeroAnim = preload("res://scripts/hero_anim.gd")
const Swings = preload("res://scripts/swings.gd")
const Sheath = preload("res://scripts/sheath.gd")
const Characters = preload("res://scripts/characters.gd")
const Street = preload("res://scripts/street.gd")

const ACCEL := 7.0
const STOP := 11.0
const TURN := 9.0 # how quickly he turns, per second
const STICK_WALK := 0.72 # stick tilt up to here walks, past it he runs
const BUFFER := 0.45 # a tap this early still counts for the next swing
const CHAIN_KEEP := 0.4 # the row of quick swings goes on if the next comes this soon after the last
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
var _queue: Array = [] # [what, seconds it has waited]: "quick", "heavy" or "kick"; two at most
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
	anim.setup(model)
	var mi: MeshInstance3D = model.get_node("Skeleton3D/Mesh")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	for i in mi.mesh.get_surface_count():
		var part := (mi.mesh as ArrayMesh).surface_get_name(i)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/character.gdshader")
		for t in ["albedo", "normal", "orm"]:
			var p := Characters.ALL.hero.textures % [part, t]
			if ResourceLoader.exists(p):
				m.set_shader_parameter(t + "_tex", load(p))
		m.set_shader_parameter("spill_map", spill)
		m.set_shader_parameter("has_orm", 0.0 if part == "jacket" else 1.0)
		m.set_shader_parameter("gloss", {"jacket": 0.62, "body": 0.4, "head": 0.35, "hand": 0.3}[part])
		if part == "jacket":
			m.set_shader_parameter("tint", Color(0.62, 0.60, 0.58))
		mi.set_surface_override_material(i, m)
		mats.append(m)
	var gear := model.get_node("Skeleton3D/Gear")
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/character.gdshader")
	for t in ["albedo", "normal", "orm"]:
		sm.set_shader_parameter(t + "_tex", load("res://assets/characters/sword_%s.jpg" % t))
	sm.set_shader_parameter("spill_map", spill)
	sm.set_shader_parameter("tint", Color(1.25, 1.28, 1.35))
	sm.set_shader_parameter("gloss", 0.75)
	sm.set_shader_parameter("metal", 1.0)
	var steel := sm.duplicate() as ShaderMaterial
	steel.set_shader_parameter("albedo_tex", _spots(Color(0.80, 0.82, 0.86), Color(0.97, 0.98, 1.0)))
	steel.set_shader_parameter("orm_tex", _spots(Color(1, 0.2, 1), Color(1, 0.1, 1)))
	steel.set_shader_parameter("normal_tex", _spots(Color(0.5, 0.5, 1), Color(0.5, 0.5, 1)))
	steel.set_shader_parameter("tint", Color.WHITE)
	# the scabbard: dark leather on the left half of a two-spot picture, steel fittings on the right
	var case := sm.duplicate() as ShaderMaterial
	case.set_shader_parameter("albedo_tex", _spots(Color(0.17, 0.13, 0.11), Color(0.55, 0.54, 0.52)))
	case.set_shader_parameter("orm_tex", _spots(Color(1, 0.45, 0), Color(1, 0.35, 1)))
	case.set_shader_parameter("normal_tex", _spots(Color(0.5, 0.5, 1), Color(0.5, 0.5, 1)))
	case.set_shader_parameter("tint", Color.WHITE)
	case.set_shader_parameter("metal", -1.0)
	for g in [["Sword", sm], ["Scabbard", case], ["Fist", mats[3]], ["OpenHand", mats[3]]]:
		var part: MeshInstance3D = gear.get_node(g[0])
		part.set_surface_override_material(0, g[1])
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(gear.get_node("Sword") as MeshInstance3D).set_surface_override_material(1, steel)
	mats.append_array([sm, steel, case])
	anim.sheath.drew.connect(func(): drew.emit())
	anim.sheath.sheathed.connect(func(): sheathed.emit())
	anim.update(0.0, 0.0)
	model.scale = Vector3.ONE * (WS.HERO_H / posed_height())
	anim.measure_gaits()


func _spots(a: Color, b: Color) -> ImageTexture:
	var im := Image.create(2, 1, false, Image.FORMAT_RGB8)
	im.set_pixel(0, 0, a)
	im.set_pixel(1, 0, b)
	return ImageTexture.create_from_image(im)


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
	_press = 0.0


func attack_up() -> void:
	if _press >= 0.0:
		_ask("quick")
	_press = -1.0


func kick_down() -> void:
	_ask("kick")


## Forgets the buttons and anything waiting (pause, menu, focus lost).
func attack_clear() -> void:
	_press = -1.0
	_queue.clear()


## The same button twice is asked for once; two different ones follow each other.
func _ask(what: String) -> void:
	if not _queue.is_empty() and _queue[-1][0] == what:
		_queue[-1][1] = 0.0
		return
	if _queue.size() > 1:
		_queue.pop_back()
	_queue.append([what, 0.0])


func attacking() -> bool:
	return state == SWING or _press >= 0.0 or not _queue.is_empty()


func _button(delta: float) -> void:
	if _press >= 0.0:
		_press += delta
		if _press >= Swings.HOLD:
			_press = -1.0
			_ask("heavy")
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
	_since += delta
	if state == MOVE and not _queue.is_empty():
		_begin(_choose())
	_watch()
	if state == SWING:
		_swing(delta)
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
		return "heavy"
	var n: String = Swings.QUICK[_row % Swings.QUICK.size()]
	_row += 1
	var back := _behind()
	if back != null:
		target = back
		return "ref_stab_back"
	target = find_target(flowing)
	return n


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
	if not anim.sheath.armed() or (state == SWING and (swing == "ref_stab_back" or swing_t < Swings.ALL[swing].hit[1] + 0.06)):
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
	if tilt > 0.08:
		var target_pace := HeroAnim.SPRINT if sprint else (lerpf(0.7, HeroAnim.WALK, clampf(tilt / 0.5, 0, 1)) if tilt < STICK_WALK else HeroAnim.RUN)
		if _press > 0.12: # winding up a heavy swing slows him to a walk
			target_pace = minf(target_pace, HeroAnim.WALK)
		var yaw := _stick_yaw()
		var off := absf(wrapf(yaw - heading, -PI, PI))
		heading = lerp_angle(heading, yaw, 1.0 - exp(-TURN * delta))
		pace = move_toward(pace, target_pace * (0.35 if off > 1.9 else 1.0), ACCEL * delta)
	else:
		pace = move_toward(pace, 0.0, STOP * delta)
	velocity = Vector3(sin(heading), 0, cos(heading)) * pace
	var from := global_position
	# (moved by the frame's own time, not the physics tick's)
	_slide(velocity * delta)
	var step := global_position - from
	step.y = 0.0
	ground_speed = lerpf(ground_speed, step.length() / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta)) if pace > 0.02 else 0.0
	if model != null:
		model.rotation.y = heading
		anim.update(delta, ground_speed)


## On his back or in his hand: out as soon as the button is held, away when the fight is over.
func _carry(delta: float) -> void:
	calm += delta
	if _press > 0.1:
		calm = 0.0
		anim.sheath.draw()
	elif calm > CALM and anim.sheath.mode == Sheath.HAND:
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
	if not m.has("limb"): # (a kick leaves it where it is)
		_lead = maxf(anim.sheath.lead() - (at - swing_r), 0.0)
		anim.sheath.draw()
	calm = 0.0
	hits.clear()
	_gone = 0.0
	anim.begin(0.12 if m.heavy else 0.09)
	anim.raise = 0.0
	var scl := model.scale.x
	_dir = m.get("dir", 1.0)
	var own := _root_z(n, 0.5 * (m.hit[0] + m.hit[1])) - _root_z(n, m.play[0][1])
	own *= scl * _dir
	_k = 1.0
	if target != null:
		var need: float = _flat(target.global_position - global_position) - m.ideal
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


## Faces the one it is for, or has him square behind.
func _aim() -> void:
	var to := target.global_position - global_position
	_aim_yaw = atan2(to.x, to.z) + (PI if _dir < 0.0 else 0.0) - anim.moves[swing].aim


func _root_z(n: String, time: float) -> float:
	return HeroAnim.at(anim.moves[n].st.root, time).y


func _swing(delta: float) -> void:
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
	if target != null and target.alive() and before >= 0.0:
		var now := _spacing()
		if now < 0.72 and now < before:
			global_position = from
	anim.swing(swing, swing_t, _k, _extra / scl, _gone / scl, _dir, delta)
	_cut(m, was, swing_t)
	ground_speed = 0.0
	if swing_r >= m.chain and not _queue.is_empty() and (_press < 0.0 or _queue[0][0] == "kick"):
		_begin(_choose())
		return
	var walk := stick.length() > 0.3
	if (swing_r >= m.cancel and walk and _queue.is_empty() and _press < 0.0) or swing_r >= m.play[-1][0]:
		var ran := swing == "ref_kick_fly" and sprint
		state = MOVE
		_since = 0.0
		swing = ""
		anim.ease_from_here(0.16 if walk else 0.3)
		pace = (HeroAnim.RUN if ran else HeroAnim.WALK) if walk else 0.0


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
			var c: Array = v.touched_by(e[0], e[1])
			if c.is_empty():
				continue
			hits[v] = true
			var along: Vector3 = (e[1] - last[1]).normalized()
			v.hurt(m.damage, m.heavy, c[0], along, global_position, m.get("shove", 0.0))
			freeze = m.stop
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
	state = MOVE
	swing = ""
	freeze = 0.0
	attack_clear()
	anim._pins.clear()
	anim._fade = 0.0
	anim.raise = 0.0
	anim.sheath.reset()
	anim.ready = 0.0
	calm = 0.0
	if model != null:
		model.rotation.y = yaw
