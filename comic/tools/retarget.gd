extends SceneTree
## Carries clips from one body to another with other bones and other proportions, and writes them as the new
## body's own (`clips` in game/scripts/characters.gd):
##
##   godot --headless --path comic -s "$PWD/comic/tools/retarget.gd" -- --from=res://old.scn --to=hero --clips=idle,walk
##
## Both skeletons need the joints of body_anim.gd. What is carried: the turn of hips, spine, neck and head from
## the way they stand at rest; which way each arm and leg bone points and where its elbow or knee hinges (so
## a different rest pose does not matter); the ankles' places on the ground, by the length of the legs; the
## hands' turn, and in the right hand the sword's own line when both bodies have a `grip`.
##
## The old body of the hero is gone; his clips live on in dominic/clips.res, which can be the source too:
## --from=res://assets/characters/dominic/dominic.glb --from-clips=res://assets/characters/dominic/clips.res

const BodyAnim = preload("res://scripts/body_anim.gd")
const Characters = preload("res://scripts/characters.gd")
const RATE := 30.0
const NARROW := 0.85
const LIFT := {"run": 0.055, "sprint": 0.04, "heavy": 0.05} # metres: long legs, bent as the short ones were, would have him crouch
const UPRIGHT := {"run": 10.0, "sprint": 5.0} # degrees his back is straightened: his head stays up
const BACK := {"Spine02": 0.35, "Spine01": 0.7, "Spine": 1.0, "LeftShoulder": 1.0, "RightShoulder": 1.0, "neck": 0.7, "Head": 0.4}
var _upright := 0.0
var Wrist = load((get_script() as Script).resource_path.get_base_dir().path_join("wrist.gd"))
var wrist # how the new right arm holds the sword where the old one had it
var _rows := []
var _ways := []
var _i := 0
var worst := Vector2.ZERO
const LONGER_WALK := 1.38 # the walk is a slow stroll with short steps: its thighs swing this much wider

var arg := {"from": "", "from-clips": "", "to": "hero", "clips": "", "grip": ""}


## One skeleton and what is known of it.
class Body:
	var a := BodyAnim.new()
	var sk: Skeleton3D
	var grip := Transform3D()
	var hinge := {} # limb bone -> its hinge in the bone's own space

	func rest(j: String) -> Transform3D:
		return sk.get_bone_global_rest(a.joint(j)).orthonormalized()

	func length(names: Array) -> float:
		return rest(names[0]).origin.distance_to(rest(names[1]).origin) + rest(names[1]).origin.distance_to(rest(names[2]).origin)

	## A hand by the sword it would hold: the left one is the right one's mirror image.
	func hold(s: String) -> Basis:
		var k := rest("RightHand").basis * grip.basis.orthonormalized()
		if s == "Left":
			var m := Basis.from_scale(Vector3(-1, 1, 1))
			k = m * k * m
			return rest("LeftHand").basis.inverse() * k
		return grip.basis.orthonormalized()


const LIMBS := {"LeftArm": ["LeftArm", "LeftForeArm", "LeftHand"], "RightArm": ["RightArm", "RightForeArm", "RightHand"],
	"LeftUpLeg": ["LeftUpLeg", "LeftLeg", "LeftFoot"], "RightUpLeg": ["RightUpLeg", "RightLeg", "RightFoot"]}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=")
		arg[p[0]] = p[1]
	var list: PackedStringArray = arg.clips.split(",")
	var src := Body.new()
	var m: Node3D = load(arg.from).instantiate()
	src.sk = m.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = null
	if arg["from-clips"] == "":
		ap = m.find_children("*", "AnimationPlayer", true, false)[0]
	else:
		ap = AnimationPlayer.new()
		ap.add_animation_library("", load(arg["from-clips"]))
	_open(src, ap, list)
	var c: Dictionary = Characters.ALL[arg.to]
	var dst := Body.new()
	dst.sk = Characters.make(arg.to).get_node("Skeleton3D")
	_open(dst, null, [])
	dst.grip = c.get("grip", Transform3D())
	src.grip = str_to_var(arg.grip) if arg.grip != "" else dst.grip
	for l in LIMBS:
		src.hinge[l] = _hinge(src, LIMBS[l], list)
		dst.hinge[l] = _hinge(dst, LIMBS[l], [])
	if c.has("grip"):
		wrist = Wrist.new()
		wrist.setup(dst.a, dst.rest, dst.grip)
	var lib := AnimationLibrary.new()
	for n in list:
		lib.add_animation(n, _carry(src, dst, n))
	print("saved ", c.clips, " ", ResourceSaver.save(lib, c.clips, ResourceSaver.FLAG_COMPRESS))
	quit()


func _open(b: Body, ap: AnimationPlayer, list: PackedStringArray) -> void:
	b.a.skel = b.sk
	for i in b.sk.get_bone_count():
		b.a.q.append(b.sk.get_bone_rest(i).basis.get_rotation_quaternion())
		b.a.rest.append(b.sk.get_bone_rest(i).origin)
	b.a.hips = b.a.rest[0]
	for n in list:
		if n == "walk" and arg["from-clips"] == "": # (his own clips have it already)
			_stretch(ap.get_animation(n), LONGER_WALK)
		var a := ap.get_animation(n)
		var only := {} # the joints it has, when it is but a layer over another ("run_sword" over "run")
		if n.ends_with("_sword") and a.find_track(NodePath("Skeleton3D:Hips"), Animation.TYPE_POSITION_3D) < 0:
			var full: Animation = ap.get_animation(n.trim_suffix("_sword")).duplicate(true)
			for i in a.get_track_count():
				only[String(a.track_get_path(i).get_concatenated_subnames())] = true
				var old := full.find_track(a.track_get_path(i), a.track_get_type(i))
				if old >= 0:
					full.remove_track(old)
				a.copy_track(i, full)
			print(n, " is a layer: ", only.keys(), " ", a.length, " of ", full.length)
			a = full
		b.a.clips[n] = b.a.tracks(a)
		b.a.clips[n].only = only


## The axis a limb bends about, in its upper bone's space: from every bent moment of the clips, or from the
## rest pose when that is bent.
func _hinge(b: Body, l: Array, list: Array) -> Vector3:
	var sum := Vector3.ZERO
	var leg := String(l[1]).ends_with("Leg")
	var see := func(p0: Vector3, p1: Vector3, p2: Vector3, g: Basis) -> Vector3:
		return g.inverse() * (p1 - p0).normalized().cross((p2 - p1).normalized())
	for n in list:
		var c: Dictionary = b.a.clips[n]
		var t := 0.0
		while t < c.len:
			var h: Vector3 = see.call(b.a.clip_bone(c, t, l[0]).origin, b.a.clip_bone(c, t, l[1]).origin, b.a.clip_bone(c, t, l[2]).origin, b.a.clip_bone(c, t, l[0]).basis)
			sum += h * h.length() # (nearly straight says little)
			t += 0.1
	if list.is_empty():
		sum = see.call(b.rest(l[0]).origin, b.rest(l[1]).origin, b.rest(l[2]).origin, b.rest(l[0]).basis)
	if sum.length() < (0.12 if list.is_empty() else 0.5): # straight all the time: knees bend back, elbows forward
		sum = b.rest(l[0]).basis.inverse() * (Vector3.RIGHT if leg else Vector3.LEFT)
	return sum.normalized()


static func frame(main: Vector3, side: Vector3) -> Basis:
	var y := main.normalized()
	var x := (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _yaw(b: Body, s: String) -> float:
	var d := b.rest(s + "ToeBase").origin - b.rest(s + "Foot").origin
	return atan2(d.x, d.z)


func _put(b: Body, j: String, g: Basis) -> void:
	var i := b.a.joint(j)
	var up := b.a.chain(j)
	var parent := Basis()
	for k in up.size() - 1:
		parent = parent * Basis(b.a.q[up[k]])
	b.a.q[i] = (parent.inverse() * g).orthonormalized().get_rotation_quaternion()


func _carry(src: Body, dst: Body, n: String) -> Animation:
	var c: Dictionary = src.a.clips[n]
	var loop: bool = (c.a as Animation).loop_mode != Animation.LOOP_NONE
	var an := Animation.new()
	an.length = c.len
	an.loop_mode = (c.a as Animation).loop_mode
	var joints: Array = BodyAnim.JOINTS
	for i in joints.size():
		an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(i, NodePath("Skeleton3D:" + joints[i]))
	var pt := an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(pt, NodePath("Skeleton3D:Hips"))
	var leg := dst.length(LIMBS.LeftUpLeg) / src.length(LIMBS.LeftUpLeg)
	var count := maxi(1, ceili(c.len * RATE))
	_upright = deg_to_rad(UPRIGHT.get(n.trim_suffix("_sword"), 0.0))
	var lift: float = LIFT.get(n.trim_suffix("_sword"), 0.0)
	var drops := PackedFloat32Array() # a stride the new legs cannot span: he goes that much lower, easing in and out of it
	drops.resize(count + 1)
	drops.fill(-lift)
	var armed: bool = wrist != null and (n.ends_with("_sword") or n == "heavy")
	_rows.clear()
	_ways.clear()
	for pass_ in 2:
		var short := PackedFloat32Array()
		var last := {}
		for i in count + 1:
			var t: float = c.len * i / count
			_i = i
			short.append(_moment(src, dst, c, 0.0 if loop and i == count else minf(t, c.len - 0.0001), leg, drops[i]))
			if pass_ == 0:
				continue
			for b in joints.size():
				var q: Quaternion = dst.a.q[dst.a.joint(joints[b])].normalized()
				if last.has(b) and q.dot(last[b]) < 0.0:
					q = -q
				an.rotation_track_insert_key(b, t, q)
				last[b] = q
			an.position_track_insert_key(pt, t, dst.a.hips)
		if pass_ == 0:
			for i in count + 1:
				var sum := 0.0
				var w := 0.0
				for k in range(-4, 5):
					var most := 0.0
					for o in range(-3, 4):
						var at := i + k + o
						most = maxf(most, short[posmod(at, count) if loop else clampi(at, 0, count)])
					var g := exp(-k * k / 5.0)
					sum += most * g
					w += g
				drops[i] = minf(sum / w, lift + 0.06) - lift
			if armed:
				_ways = wrist.path(_rows.slice(0, count), true) if loop else wrist.path(_rows)
				if loop:
					_ways.append(_ways[0])
	if not (c.only as Dictionary).is_empty():
		for i in range(an.get_track_count() - 1, -1, -1):
			if not c.only.has(String(an.track_get_path(i).get_concatenated_subnames())) or an.track_get_type(i) == Animation.TYPE_POSITION_3D:
				an.remove_track(i)
	print("%-14s %.2f s, legs %.3f of the old, %.3f to %.3f lower, forearm rolls %.0f wrist bends %.0f" % [n, c.len, leg, Array(drops).min(), Array(drops).max(), worst.x, worst.y])
	worst = Vector2.ZERO
	if n == "stagger": # it travels by its steps, and flatter feet would hide them: they are kept as the old body took them
		src.a.centre = Vector2(src.a.hips.x, src.a.hips.z)
		var steps := src.a.steps(c)
		for k in ["root", "left", "right"]:
			var way := PackedVector2Array()
			for v: Vector2 in steps[k]:
				way.append(v * leg)
			an.set_meta(k, way)
		for k in ["left_on", "right_on"]:
			an.set_meta(k, steps[k])
	return an


## Poses the new body as the old one stands at `t`; returns how much too short a leg was.
func _moment(src: Body, dst: Body, c: Dictionary, t: float, leg: float, drop: float) -> float:
	var g := {}
	for j in BodyAnim.JOINTS:
		g[j] = src.a.clip_bone(c, t, j)
	dst.a.hips = dst.rest("Hips").origin + ((g.Hips as Transform3D).origin - src.rest("Hips").origin) * leg - Vector3.UP * drop
	for j in ["Hips", "Spine02", "Spine01", "Spine", "neck", "Head", "LeftShoulder", "RightShoulder"]:
		_put(dst, j, Basis(Vector3.RIGHT, -_upright * BACK.get(j, 0.0)) * (g[j] as Transform3D).basis.orthonormalized() * src.rest(j).basis.inverse() * dst.rest(j).basis)
	var short := 0.0
	for l in LIMBS:
		var n: Array = LIMBS[l]
		var s := "Left" if String(l).begins_with("Left") else "Right"
		var p0: Vector3 = g[n[0]].origin
		var p1: Vector3 = g[n[1]].origin
		var p2: Vector3 = g[n[2]].origin
		var up: Basis = g[n[0]].basis.orthonormalized()
		var low: Basis = g[n[1]].basis.orthonormalized()
		var h: Vector3 = up * src.hinge[l]
		_put(dst, n[0], frame(p1 - p0, h) * _own(dst, n, 0).inverse() * dst.rest(n[0]).basis)
		# the lower bone keeps its own roll about the hinge
		var hl: Vector3 = low * (src.rest(n[1]).basis.inverse() * (src.rest(n[0]).basis * src.hinge[l]))
		_put(dst, n[1], frame(p2 - p1, hl) * _own(dst, n, 1).inverse() * dst.rest(n[1]).basis)
		if l == "RightArm":
			var b: Vector3 = (g.RightHand as Transform3D).basis.orthonormalized() * src.grip.basis.z.normalized()
			var s0 := dst.a.bone_at(n[0]).origin
			var h0 := dst.a.bone_at(n[2]).origin
			_rows.append({"s": s0, "h": h0, "pole": dst.a.bone_at(n[1]).origin - (s0 + h0) * 0.5, "b": b})
			if not _ways.is_empty():
				var w: Array = _ways[_i]
				var x: Array = wrist.arm(s0, h0, w[0])
				var d: Vector3 = h0 - x[0] * dst.rest(n[1]).origin.distance_to(dst.rest(n[2]).origin) - s0
				_put(dst, n[0], frame(d, d.cross(x[0])) * _own(dst, n, 0).inverse() * dst.rest(n[0]).basis)
				var hand: Basis = wrist.held(b, w[1])
				var st: Vector2 = wrist.strain(x[0], x[1], hand)
				worst = Vector2(maxf(worst.x, absf(st.x)), maxf(worst.y, st.y))
				_put(dst, n[1], Basis(x[0], deg_to_rad(st.x) * 0.6) * (x[1] as Basis))
				_put(dst, n[2], hand)
				continue
		if String(l).ends_with("Arm"):
			_put(dst, n[2], (g[n[2]] as Transform3D).basis.orthonormalized() * src.hold(s) * dst.hold(s).inverse())
			continue
		var turn := Basis(Vector3.UP, _yaw(src, s) - _yaw(dst, s))
		var foot: Basis = (g[n[2]] as Transform3D).basis.orthonormalized() * src.rest(n[2]).basis.inverse() * turn
		var toe: Basis = (g[s + "ToeBase"] as Transform3D).basis.orthonormalized() * src.rest(s + "ToeBase").basis.inverse() * turn
		var ankle: Vector3 = dst.a.bone_at(n[0]).origin + (p2 - p0) * leg
		ankle.x = dst.a.hips.x + (p2.x - (g.Hips as Transform3D).origin.x) * NARROW # (longer legs, not a wider stand)
		ankle.y = dst.rest(n[2]).origin.y + (p2.y - src.rest(n[2]).origin.y) * leg
		# ball and heel stay out of the street
		var at := dst.rest(n[2]).origin
		var ball := foot * (dst.rest(s + "ToeBase").origin - at)
		var heel := foot * Vector3(0, -at.y, -0.06)
		ankle.y += maxf(maxf(dst.rest(s + "ToeBase").origin.y - ankle.y - ball.y, -ankle.y - heel.y), 0.0)
		var d := ankle - dst.a.bone_at(n[0]).origin
		var most := dst.length(n) * 0.995
		if d.length() > most and ankle.y < at.y + 0.12:
			short = maxf(short, -d.y - sqrt(maxf(most * most - d.x * d.x - d.z * d.z, 0.0)))
		dst.a.ankle_to(s, ankle, (foot * dst.rest(n[2]).basis).get_rotation_quaternion())
		_put(dst, s + "ToeBase", toe * dst.rest(s + "ToeBase").basis)
	return short


func _own(b: Body, n: Array, i: int) -> Basis:
	return frame(b.rest(n[i + 1]).origin - b.rest(n[i]).origin, b.rest(n[0]).basis * b.hinge[n[0]])


## Widens the thighs' swing about its middle by `k`.
static func _stretch(a: Animation, k: float) -> void:
	for bone in ["LeftUpLeg", "RightUpLeg"]:
		var i := a.find_track(NodePath("Skeleton3D:" + bone), Animation.TYPE_ROTATION_3D)
		if i < 0:
			continue
		var n := a.track_get_key_count(i)
		var mid: Quaternion = a.track_get_key_value(i, 0)
		var sum := Vector4.ZERO
		for j in n:
			var q0: Quaternion = a.track_get_key_value(i, j)
			if q0.dot(mid) < 0.0:
				q0 = -q0
			sum += Vector4(q0.x, q0.y, q0.z, q0.w)
		sum = sum.normalized()
		mid = Quaternion(sum.x, sum.y, sum.z, sum.w)
		for j in n:
			var d: Quaternion = mid.inverse() * (a.track_get_key_value(i, j) as Quaternion)
			if d.w < 0.0:
				d = -d
			var ang := d.get_angle()
			if ang > 0.0001:
				d = Quaternion(d.get_axis(), ang * k)
			a.track_set_key_value(i, j, (mid * d).normalized())
