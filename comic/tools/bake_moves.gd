extends SceneTree
## Turns the hand-posed moves of tools/ref_moves.gd into clips, for every body in
## game/scripts/characters.gd. The moves know nothing of a body: angles from its rest pose, hands and feet
## by shares of its own arms and legs, ground distances by the length of its legs. Run it again after a
## move or a body has changed:
##
##   godot --headless --path comic -s "$PWD/comic/tools/bake_moves.gd" [-- --who=driver,waitress] [--moves=ref_grab]
##
## HOW A MOVE IS WRITTEN. Degrees and seconds; metres are those of a man with 0.80 m legs. He starts at
## 0,0 facing +Z; +X is his LEFT. Angles to the left, and up, are positive. Angles are plain numbers, never
## wrapped: 0 -> 360 is one full turn to the left, and an arm may go from 130 (over the head and back) to
## -40 (down in front).
##
##   "keys": rows [time, {channel: value, ...}]. A row names only what it poses; every channel runs
##   smoothly through its own rows and stands still between two equal ones, so "fast, stop, fast" is two
##   rows close together and then the same value again.
##     hip   [x, y, z]  where the hips are on the ground, y = metres above (+) or below (-) standing
##     pel   [turn, lean forward, lean to his left]  of the pelvis;  chest  the same for the rib cage
##           (a fourth number in both rolls him about his own spine: lying on his side)
##     look  [turn, up]  of the face;  a third number lays the head to his left, a fourth rolls it
##     r, l  [turn, up, reach]  right / left hand seen from its shoulder; the turn counts from the chest's
##           own turn, reach 1 = straight arm
##     re, le [x, y, z]  which way that elbow points (x to his left, z ahead of the chest)
##     rh, lh [bend, roll, aside]  that hand at its wrist, when it holds nothing: bent back (+), rolled palm up (+), to
##           its thumb's side (+)
##     blade [turn, up]  where the sword points, the turn from the chest's
##   "left", "right": what each foot does, in order:
##     ["on", from, to, x, z, turn, turn at the end]   stands there (the ball of the foot), the last one only
##           when it pivots; the heel rises by itself
##     ["air", time, turn, up, reach, [knee x, y, z], point]   ankle seen from the hip joint, on the
##           ground's own axes; where the knee points; toes pulled up (-) or stretched (+)
##     Two "on" rows with nothing between them make a step; "lift" (metres) sets how high.
##   "len" seconds;  "lag" seconds the chest follows the hips, and again the arms the chest
##   "mirror": another move's name, to have it with left and right changed over
##   "bare": true: no sword in the right hand;  "rig": "hero" (the default), "vampire" (all of them) or one of them;  "loop": true for a stance

const BodyAnim = preload("res://scripts/body_anim.gd")
const Characters = preload("res://scripts/characters.gd")
var Wrist = load((get_script() as Script).resource_path.get_base_dir().path_join("wrist.gd"))
const RATE := 60.0
const EASY_WRIST := 40.0 # degrees the sword's wrist bends freely, and never past the second
const WRIST := 58.0
const LEG := 0.80 # the leg the ground distances are written for
const DEF := {"hip": [0, 0, 0], "pel": [0, 0, 0], "chest": [0, 0, 0], "look": [0, 0], "r": [-20, -75, 0.93], "l": [20, -75, 0.93],
	"re": [-0.6, -0.2, -0.8], "le": [0.6, -0.2, -0.8], "blade": [-15, -50], "rh": [0, 0, 0], "lh": [0, 0, 0]}

var a: BodyAnim
var sk: Skeleton3D
var fix := {} # characters.gd rest_fix
var _rest := {}
var has_sword := false
var grip: Transform3D
var unit := 1.0
var wrist # wrist.gd: how the sword arm does it
var _rows := [] # what it is asked, every frame of a move
var _ways := [] # and its answer
var _i := 0
var worst := {}
var _say := []


func _initialize() -> void:
	var data = load((get_script() as Script).resource_path.get_base_dir().path_join("ref_moves.gd"))
	var only := ""
	var names := "all" # --moves=a,b bakes those alone and leaves the body's others as they are ("--moves=" none: they are only thinned)
	for s in OS.get_cmdline_user_args():
		only = s.trim_prefix("--who=") if s.begins_with("--who=") else only
		names = s.trim_prefix("--moves=") if s.begins_with("--moves=") else names
	for who in Characters.ALL:
		if only != "" and not who in only.split(","):
			continue
		var c: Dictionary = Characters.ALL[who]
		var model := Characters.make(who)
		a = BodyAnim.new()
		a.setup_clips(model, ["idle"] if (model.get_node("AnimationPlayer") as AnimationPlayer).has_animation("idle") else [])
		sk = a.skel
		fix = c.get("rest_fix", {})
		_rest.clear()
		has_sword = c.has("grip")
		grip = c.get("grip", Transform3D())
		if has_sword:
			wrist = Wrist.new()
			wrist.setup(a, rest, grip)
		unit = c.get("stride", leg_len("Left") / LEG)
		if a.clips.has("idle"):
			var h: Vector3 = (a.clips.idle.a as Animation).position_track_interpolate(a.clips.idle.pos, 0.0)
			a.centre = Vector2(h.x, h.z)
		print("\n%s: legs %.3f" % [who, leg_len("Left")])
		var lib := AnimationLibrary.new()
		var kept := [0, 0, {}]
		for n in data.MOVES:
			var src: Dictionary = data.MOVES[n]
			if src.has("mirror"):
				src = mirrored(data.MOVES[src.mirror])
			var rig: String = src.get("rig", "hero")
			if rig == c.get("kin", who) or (rig == "vampire" and c.rig == "vampire"):
				var an: Animation = bake(n, src) if names == "all" or n in names.split(",") else (load(c.moves) as AnimationLibrary).get_animation(n).duplicate(true)
				var all := 0
				for i in an.get_track_count():
					all += an.track_get_key_count(i)
				var off := slim(an)
				var left := 0
				for i in an.get_track_count():
					left += an.track_get_key_count(i)
				kept[0] += all
				kept[1] += left
				for k in off:
					kept[2][k] = maxf(kept[2].get(k, 0.0), off[k])
				lib.add_animation(n, an)
		print("keys: %d of %d; at most off by (mm) %s" % [kept[1], kept[0], " ".join(kept[2].keys().map(func(k): return "%s %.1f" % [k, kept[2][k] * 1000.0]))])
		print("saved ", ResourceSaver.save(lib, c.moves, ResourceSaver.FLAG_COMPRESS))
		model.free()
	quit()


## The same move with left and right changed over ("mirror": its name). Not for the sword's.
func mirrored(src: Dictionary) -> Dictionary:
	var m := src.duplicate(true)
	var swap := {"r": "l", "l": "r", "re": "le", "le": "re"}
	m["keys"] = (src["keys"] as Array).map(func(row):
		var o := {}
		for c in row[1]:
			var v: Array = row[1][c].duplicate()
			v[0] = -v[0] # (the turn, or the place across)
			if c in ["pel", "chest", "look"]:
				for i in range(2, v.size()):
					v[i] = -v[i]
			o[swap.get(c, c)] = v
		return [row[0], o])
	for s in [["left", "right"], ["right", "left"]]:
		m[s[0]] = (src[s[1]] as Array).map(func(r):
			var o: Array = r.duplicate(true)
			if o[0] == "on":
				for i in [3] + range(5, o.size()):
					o[i] = -o[i]
			else:
				o[2] = -o[2]
				o[5][0] = -o[5][0]
			return o)
	return m


# ---------------------------------------------------------------- numbers through time
## Smooth through [time, value] rows without ever overshooting one (monotone cubic).
func curve(k: Array, t: float) -> float:
	var n := k.size()
	if t <= k[0][0] or n == 1:
		return k[0][1]
	if t >= k[n - 1][0]:
		return k[n - 1][1]
	var i := 0
	while t >= k[i + 1][0]:
		i += 1
	var h: float = k[i + 1][0] - k[i][0]
	var s: float = (t - k[i][0]) / h
	var m0 := slope(k, i) * h
	var m1 := slope(k, i + 1) * h
	var s2 := s * s
	var s3 := s2 * s
	return (2 * s3 - 3 * s2 + 1) * k[i][1] + (s3 - 2 * s2 + s) * m0 + (3 * s2 - 2 * s3) * k[i + 1][1] + (s3 - s2) * m1


func slope(k: Array, i: int) -> float:
	if i == 0 or i == k.size() - 1:
		return 0.0
	var h0: float = k[i][0] - k[i - 1][0]
	var h1: float = k[i + 1][0] - k[i][0]
	var d0: float = (k[i][1] - k[i - 1][1]) / h0
	var d1: float = (k[i + 1][1] - k[i][1]) / h1
	if d0 * d1 <= 0.0:
		return 0.0
	var w0 := 2.0 * h1 + h0
	var w1 := h1 + 2.0 * h0
	return (w0 + w1) / (w0 / d0 + w1 / d1)


func track(m: Dictionary, ch: String, t: float) -> Array:
	var rows: Array = m._rows.get(ch, [])
	if rows.is_empty():
		return DEF[ch]
	var out := []
	for c in rows[0][1].size():
		out.append(curve(rows.map(func(r): return [r[0], float(r[1][c])]), t))
	return out


# ---------------------------------------------------------------- turns
func turn(v: Array) -> Basis:
	var b := Basis(Vector3.UP, deg_to_rad(v[0])) * Basis(Vector3.RIGHT, deg_to_rad(v[1])) * Basis(Vector3.BACK, deg_to_rad(-v[2] if v.size() > 2 else 0.0))
	return b * Basis(Vector3.UP, deg_to_rad(v[3])) if v.size() > 3 else b


func way(yaw: float, up: float) -> Vector3:
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(up)
	return Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p))


## A joint at rest, in skeleton space.
func rest(joint: String) -> Transform3D:
	if not _rest.has(joint):
		var r := sk.get_bone_global_rest(a.joint(joint)).orthonormalized()
		_rest[joint] = Transform3D(fix.get(joint, Basis()) * r.basis, r.origin)
	return _rest[joint]


func _at_rest(bone: String) -> Vector3:
	return sk.get_bone_global_rest(sk.find_bone(bone)).origin


## Gives a bone its turn in skeleton space.
func put(bone: String, g: Basis) -> void:
	var i := a.joint(bone)
	var parent := Basis()
	var up := a.chain(bone)
	for k in up.size() - 1:
		parent = parent * Basis(a.q[up[k]])
	a.q[i] = (parent.inverse() * g).orthonormalized().get_rotation_quaternion()


## Axes from a main direction and a second one near it.
func frame(main: Vector3, side: Vector3) -> Basis:
	var y := main.normalized()
	var x := (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Two bones from joint `a0` to `to`, the middle joint toward `pole`: the hinge of elbow or knee keeps the
## axis it has at rest, so nothing twists. Returns the two directions.
func limb(names: Array, a0: Vector3, to: Vector3, pole: Vector3) -> Array:
	var r0 := rest(names[0])
	var r1 := rest(names[1])
	var r2 := rest(names[2])
	var l1 := r0.origin.distance_to(r1.origin)
	var l2 := r1.origin.distance_to(r2.origin)
	var d := to - a0
	var ln := clampf(d.length(), absf(l1 - l2) + 0.03, (l1 + l2) * 0.997)
	var dir := d.normalized()
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var c := clampf((l1 * l1 + ln * ln - l2 * l2) / (2.0 * l1 * ln), -1.0, 1.0)
	var mid := a0 + (dir * c + bend * sqrt(1.0 - c * c)) * l1
	var u := (mid - a0).normalized()
	var f := (a0 + dir * ln - mid).normalized()
	var u0 := (r1.origin - r0.origin).normalized()
	var f0 := (r2.origin - r1.origin).normalized()
	var bend0 := u0 - f0 # which way the joint sticks out at rest
	if bend0.length() < 0.12: # a rest pose with straight limbs: knees ahead, elbows behind
		bend0 = Vector3.BACK if String(names[1]).ends_with("Leg") else Vector3.FORWARD
	var hinge0 := u0.cross(bend0).normalized()
	var hinge := dir.cross(bend).normalized()
	put(names[0], frame(u, hinge) * frame(u0, hinge0).inverse() * r0.basis)
	put(names[1], frame(f, hinge) * frame(f0, hinge0).inverse() * r1.basis)
	return [u, f]


## Metres the hips sink at `t`: as far as the standing legs need.
func sinks(m: Dictionary, t: float) -> float:
	t = clampf(t, 0.0, m["len"])
	var hip := track(m, "hip", t)
	var pel := track(m, "pel", t)
	a.hips = Vector3(hip[0] * unit, rest("Hips").origin.y + hip[1] * unit, hip[2] * unit)
	var all := 0.0
	for pass_ in 4:
		put("Hips", turn(pel) * rest("Hips").basis)
		var sink := 0.0
		for s in ["Left", "Right"]:
			var l: Dictionary = foot(m, s, t)
			if l.on:
				var most := leg_len(s) * 0.99
				var d: Vector3 = l.ankle - a.bone_at(s + "UpLeg").origin
				if d.length() > most:
					sink = maxf(sink, -d.y - sqrt(maxf(most * most - d.x * d.x - d.z * d.z, 0.0)))
		if sink < 0.001:
			break
		all += sink
		a.hips.y -= sink
	return all



# ---------------------------------------------------------------- one moment
func solve(m: Dictionary, t: float) -> Dictionary:
	var lag: float = m.get("lag", 0.015)
	var hip := track(m, "hip", t)
	var pel := track(m, "pel", t)
	var chest := track(m, "chest", t - lag)
	var look := track(m, "look", t)
	var sink := 0.0
	for i in range(-6, 7): # (they start on their way down before it is needed, and come up again after: no drop from one picture to the next)
		sink = maxf(sink, sinks(m, t + i / 60.0) * smoothstep(0.0, 1.0, 1.0 - absf(i) / 7.0))
	a.hips = Vector3(hip[0] * unit, rest("Hips").origin.y + hip[1] * unit - sink, hip[2] * unit)
	worst.sink = maxf(worst.get("sink", 0.0), sink)
	put("Hips", turn(pel) * rest("Hips").basis)
	var out := {"root": Vector2(a.hips.x, a.hips.z)}
	var legs := {}
	for s in ["Left", "Right"]:
		legs[s] = foot(m, s, t)
		out[s] = legs[s].ball
	var part := func(f: float) -> Basis:
		return turn(range(mini(pel.size(), chest.size())).map(func(i): return lerpf(pel[i], chest[i], f)))
	put("Spine02", part.call(0.3) * rest("Spine02").basis)
	put("Spine01", part.call(0.65) * rest("Spine01").basis)
	put("Spine", turn(chest) * rest("Spine").basis)
	var c := turn(chest)
	var face := turn([look[0], -look[1]] + look.slice(2))
	put("neck", Basis(c.get_rotation_quaternion().slerp(face.get_rotation_quaternion(), 0.45)) * rest("neck").basis)
	put("Head", face * rest("Head").basis)
	for s in ["Left", "Right"]:
		var l: Dictionary = legs[s]
		limb([s + "UpLeg", s + "Leg", s + "Foot"], a.bone_at(s + "UpLeg").origin, l.ankle, l.pole)
		put(s + "Foot", l.foot)
		# the toes stay flat while the heel comes up
		var flat := (Basis(Vector3.UP, l.yaw) * rest(s + "ToeBase").basis).orthonormalized().get_rotation_quaternion()
		var stiff := ((l.foot as Basis) * rest(s + "Foot").basis.inverse() * rest(s + "ToeBase").basis).orthonormalized().get_rotation_quaternion()
		put(s + "ToeBase", Basis(flat.slerp(stiff, l.get("toe", 0.0))))
	var cy := Basis(Vector3.UP, deg_to_rad(chest[0]))
	for s in ["Left", "Right"]:
		var k: String = (s as String)[0].to_lower()
		var h := track(m, k, t - lag * 2.0)
		var e := track(m, k + "e", t - lag * 2.0)
		# the collarbone goes with a raised arm
		var up: float = clampf((way(h[0], h[1]).y + 0.1) * h[2], 0.0, 1.0)
		if not has_sword: # and lies down with one that hangs (a coat's shoulders stand up otherwise)
			up -= 0.36 * smoothstep(0.75, 1.0, -way(h[0], h[1]).y) * h[2]
		put(s + "Shoulder", c * Basis(Vector3.BACK, (0.42 if s == "Left" else -0.42) * up) * rest(s + "Shoulder").basis)
		var j := a.bone_at(s + "Arm").origin
		var arm := rest(s + "Arm").origin.distance_to(rest(s + "ForeArm").origin) + rest(s + "ForeArm").origin.distance_to(rest(s + "Hand").origin)
		var to: Vector3 = j + cy * way(h[0], h[1]) * arm * h[2]
		var pole: Vector3 = cy * Vector3(e[0], e[1], e[2])
		if s == "Right" and has_sword and not m.get("bare", false):
			var bl := track(m, "blade", t - lag * 2.0)
			var b := cy * way(bl[0], bl[1])
			if _ways.is_empty():
				_rows.append({"s": j, "h": to, "pole": pole, "b": b})
			else:
				pole = _ways[_i][0]
			var d := limb([s + "Arm", s + "ForeArm", s + "Hand"], j, to, pole)
			if not _ways.is_empty():
				_hand(d[1], wrist.held(b, _ways[_i][1]))
		else:
			limb([s + "Arm", s + "ForeArm", s + "Hand"], j, to, pole)
			var hand := a.bone_at(s + "ForeArm").basis * rest(s + "ForeArm").basis.inverse() * rest(s + "Hand").basis
			if not has_sword: # a hand that hangs has its palm to the thigh
				var f := (a.bone_at(s + "Hand").origin - a.bone_at(s + "ForeArm").origin).normalized()
				hand = Basis(f, (-0.42 if s == "Left" else 0.42) * smoothstep(0.55, 0.92, -f.y)) * hand
				var w := track(m, k + "h", t - lag * 2.0)
				if w[0] != 0.0 or w[1] != 0.0 or w[2] != 0.0: # (its own axes, from how it lies at rest: along the fingers, and across to the thumb)
					var was := hand.orthonormalized() * rest(s + "Hand").basis.inverse()
					var along := (_at_rest(s + "HandMiddle1") - rest(s + "Hand").origin).normalized()
					var over := _at_rest(s + "HandIndex1") - _at_rest(s + "HandPinky1")
					over = (over - along * over.dot(along)).normalized()
					var back := over.cross(along) * (1.0 if s == "Left" else -1.0) # out of the back of the hand
					hand = was * Basis(along, deg_to_rad(w[1]) * (1.0 if s == "Left" else -1.0)) * Basis(along.cross(back).normalized(), deg_to_rad(w[0])) * Basis(back, deg_to_rad(w[2]) * (1.0 if s == "Left" else -1.0)) * rest(s + "Hand").basis
			put(s + "Hand", hand)
	return out


## The sword hand, the forearm sharing its turn so the wrist does not wring.
func _hand(f: Vector3, hand: Basis) -> void:
	var fore := a.bone_at("RightForeArm").basis.orthonormalized()
	var st: Vector2 = wrist.strain(f, fore, hand)
	if st.y > EASY_WRIST: # no man's wrist: the blade gives way a little instead
		var want := EASY_WRIST + (WRIST - EASY_WRIST) * (1.0 - exp(-(st.y - EASY_WRIST) / (WRIST - EASY_WRIST)))
		var straight := Basis(f, deg_to_rad(st.x)) * fore * rest("RightForeArm").basis.inverse() * rest("RightHand").basis
		hand = Basis(straight.orthonormalized().get_rotation_quaternion().slerp(hand.orthonormalized().get_rotation_quaternion(), want / st.y))
		st = wrist.strain(f, fore, hand)
	_say.append("%.0f/%.0f" % [st.x, st.y])
	put("RightForeArm", Basis(f, deg_to_rad(st.x) * 0.6) * fore)
	put("RightHand", hand)
	worst.bend = maxf(worst.get("bend", 0.0), st.y)
	worst.twist = maxf(worst.get("twist", 0.0), absf(st.x))


func leg_len(s: String) -> float:
	return rest(s + "UpLeg").origin.distance_to(rest(s + "Leg").origin) + rest(s + "Leg").origin.distance_to(rest(s + "Foot").origin)


## A foot turned by `yaw`, its ball `y` over the ground, its heel up by `heel` (radians): [foot bone, ankle].
func stand(s: String, ball: Vector2, y: float, yaw: float, heel: float) -> Array:
	var r := Basis(Vector3.UP, yaw)
	var sole := rest(s + "ToeBase").origin - rest(s + "Foot").origin
	r = Basis(Vector3.UP.cross((r * sole * Vector3(1, 0, 1)).normalized()), heel) * r
	return [r * rest(s + "Foot").basis, Vector3(ball.x, rest(s + "ToeBase").origin.y + y, ball.y) - r * sole]


## The heel comes up as far as the leg needs it to reach.
func planted(s: String, on: Array, t: float) -> Dictionary:
	var h := a.bone_at(s + "UpLeg").origin
	var yaw := deg_to_rad(lerpf(on[5], on[-1], smoothstep(on[1], on[2], t)))
	var ball := Vector2(on[3], on[4]) * unit
	var most := leg_len(s) * 0.985
	var lo := 0.0
	var hi := 0.96
	var r := stand(s, ball, 0.0, yaw, 0.0)
	if (r[1] as Vector3).distance_to(h) > most:
		for i in 9:
			var mid := (lo + hi) * 0.5
			r = stand(s, ball, 0.0, yaw, mid)
			if (r[1] as Vector3).distance_to(h) > most:
				lo = mid
			else:
				hi = mid
	return {"on": true, "foot": r[0], "ankle": r[1], "pole": knee(s, yaw), "yaw": yaw, "ball": ball}


## The knee over the toes, a little outward.
func knee(s: String, yaw: float) -> Vector3:
	var pelvis := Basis(a.q[0]) * rest("Hips").basis.inverse()
	return (Basis(Vector3.UP, yaw) * Vector3(0.14 if s == "Left" else -0.14, 0, 1)).lerp(pelvis * Vector3.BACK, 0.25)


func foot(m: Dictionary, s: String, t: float) -> Dictionary:
	var from: Array = []
	var to: Array = []
	var by: Array = []
	for r in m[s.to_lower()]:
		if r[0] == "on":
			if t >= r[1] - 0.0001 and t <= r[2] + 0.0001:
				return planted(s, r, t)
			if r[2] < t:
				from = r
				by.clear()
			else:
				to = r
				break
		else:
			by.append(r)
	var h := a.bone_at(s + "UpLeg").origin
	if by.is_empty():
		var f: float = (t - from[2]) / (to[1] - from[2])
		var g := smoothstep(0.0, 1.0, f)
		var p := planted(s, from, from[2])
		var q := planted(s, to, to[1])
		var ball := (p.ball as Vector2).lerp(q.ball, g)
		var yaw := lerpf(p.yaw, q.yaw, g)
		var r := stand(s, ball, sin(PI * f) * float(m.get("lift", 0.07)) * unit, yaw, sin(PI * minf(f * 1.4, 1.0)) * 0.45)
		return {"on": false, "foot": r[0], "ankle": r[1], "pole": knee(s, yaw), "yaw": yaw, "ball": ball, "toe": smoothstep(0.0, 0.5, f)}
	# in the air: [time, way, reach, knee, point, the stand it is]
	var rows := []
	var ll := leg_len(s)
	for r in ([from] if not from.is_empty() else []) + by + ([to] if not to.is_empty() else []):
		if r[0] == "on":
			var p := planted(s, r, r[2] if r == from else r[1])
			rows.append([r[2] if r == from else r[1], (p.ankle - h).normalized(), (p.ankle - h).length() / ll, p.pole, 0.0, p])
		else:
			rows.append([r[1], way(r[2], r[3]), r[4], Vector3(r[5][0], r[5][1], r[5][2]).normalized(), float(r[6]), null])
	var v := func(c: int) -> Vector3:
		return Vector3(curve(rows.map(func(r): return [r[0], r[c].x]), t), curve(rows.map(func(r): return [r[0], r[c].y]), t), curve(rows.map(func(r): return [r[0], r[c].z]), t))
	var dir: Vector3 = (v.call(1) as Vector3).normalized()
	var pole: Vector3 = v.call(3)
	var ln := minf(curve(rows.map(func(r): return [r[0], r[2]]), t), 0.985) * ll
	var ankle := h + dir * ln
	# the foot square to the shin, toes the way the knee bends
	var u0 := rest(s + "UpLeg").origin.distance_to(rest(s + "Leg").origin)
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var c := clampf((u0 * u0 + ln * ln - (ll - u0) * (ll - u0)) / (2.0 * u0 * ln), -1.0, 1.0)
	var shin := (ankle - (h + (dir * c + bend * sqrt(1.0 - c * c)) * u0)).normalized()
	var z := (bend - shin * bend.dot(shin)).normalized()
	var r := (Basis((-shin).cross(z), -shin, z) * Basis(Vector3.RIGHT, deg_to_rad(curve(rows.map(func(r): return [r[0], r[4]]), t)))).get_rotation_quaternion()
	var toe := 1.0
	var toe_yaw := 0.0
	for e in [0, rows.size() - 1]:
		if rows[e][5] != null:
			var o := 1 if e == 0 else rows.size() - 2
			var w := 1.0 - smoothstep(0.0, 1.0, absf(t - rows[e][0]) / absf(rows[o][0] - rows[e][0]))
			if (t < rows[o][0]) == (e == 0):
				r = r.slerp(((rows[e][5].foot as Basis) * rest(s + "Foot").basis.inverse()).orthonormalized().get_rotation_quaternion(), w)
				toe = 1.0 - w
				toe_yaw = rows[e][5].yaw
	var sole := Basis(r) * (rest(s + "ToeBase").origin - rest(s + "Foot").origin)
	ankle.y += maxf(rest(s + "ToeBase").origin.y - ankle.y - sole.y, 0.0) # (never through the street)
	var ball := ankle + sole
	return {"on": false, "foot": Basis(r) * rest(s + "Foot").basis, "ankle": ankle, "pole": pole, "yaw": toe_yaw, "ball": Vector2(ball.x, ball.z), "toe": toe}


# ---------------------------------------------------------------- a whole move
func bake(n: String, src: Dictionary) -> Animation:
	var m := src.duplicate(true)
	m._rows = {}
	for r in m["keys"]:
		for c in r[1]:
			if not DEF.has(c):
				printerr(n, ": no such channel: ", c)
			m._rows.get_or_add(c, []).append([r[0], r[1][c]])
	var an := Animation.new()
	an.length = m["len"]
	if m.get("loop", false):
		an.loop_mode = Animation.LOOP_LINEAR
	var joints: Array = BodyAnim.JOINTS
	for i in joints.size(): # (tracks go by joint, not by bone)
		an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(i, NodePath("Skeleton3D:" + joints[i]))
	var pt := an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(pt, NodePath("Skeleton3D:Hips"))
	worst = {}
	_say.clear()
	var frames := ceili(m["len"] * RATE) + 1
	if has_sword and not m.get("bare", false):
		_rows.clear()
		_ways.clear()
		for i in frames:
			solve(m, minf(i / RATE, m["len"]))
		_ways = wrist.path(_rows, m.get("loop", false))
	var root := PackedVector2Array()
	var balls := {"left": PackedVector2Array(), "right": PackedVector2Array()}
	var last := {}
	var pop := [0.0, "", 0.0]
	for i in frames:
		_i = i
		var t := minf(i / RATE, m["len"])
		var o := solve(m, t)
		root.append(o.root)
		balls.left.append(o.Left + a.centre) # (the feet of a body whose hips stand over its own middle)
		balls.right.append(o.Right + a.centre)
		for b in joints.size():
			var q: Quaternion = a.q[a.joint(joints[b])].normalized()
			if last.has(b):
				if q.dot(last[b]) < 0.0:
					q = -q
				var ang := rad_to_deg(q.angle_to(last[b]))
				if ang > pop[0]:
					pop = [ang, joints[b], t]
			an.rotation_track_insert_key(b, t, q)
			last[b] = q
		an.position_track_insert_key(pt, t, Vector3(a.centre.x, a.hips.y, a.centre.y))
	an.set_meta("root", root)
	for s in balls:
		an.set_meta(s, balls[s])
		an.set_meta(s + "_on", (m[s] as Array).filter(func(r): return r[0] == "on").map(func(r): return Vector2(r[1], r[2])))
	print("%-18s %.2f s  sinks %.3f  wrist bends %.0f twists %.0f  quickest %.0f deg a frame (%s at %.2f)" % [n, m["len"], worst.get("sink", 0.0), worst.get("bend", 0.0), worst.get("twist", 0.0), pop[0], pop[1], pop[2]])
	if "--wrist" in OS.get_cmdline_user_args(): # the forearm's roll / the wrist's bend, every other frame
		print("   ", " ".join(_say))
	return an


# ---------------------------------------------------------------- fewer keys
## Of the sixty keys a second only those are kept that turning straight from one to the next does not replace: within so
## many degrees, less where the whole of a limb hangs on the joint. (They were a tenth of the download.)
const WITHIN := {"Hips": 0.10, "Spine02": 0.12, "Spine01": 0.12, "Spine": 0.12, "neck": 0.30, "Head": 0.30, "LeftShoulder": 0.20, "RightShoulder": 0.20,
	"LeftArm": 0.20, "RightArm": 0.20, "LeftForeArm": 0.25, "RightForeArm": 0.25, "LeftHand": 0.35, "RightHand": 0.25, "LeftUpLeg": 0.12, "RightUpLeg": 0.12,
	"LeftLeg": 0.15, "RightLeg": 0.15, "LeftFoot": 0.25, "RightFoot": 0.25, "LeftToeBase": 0.35, "RightToeBase": 0.35}
const WITHIN_M := 0.0006 # and his hips' place, metres


## Leaves those keys out, and returns how far hands, feet, head and the sword's point are then from where they were.
func slim(an: Animation) -> Dictionary:
	var was := an.duplicate(true) as Animation
	for i in an.get_track_count():
		var turns := an.track_get_type(i) == Animation.TYPE_ROTATION_3D
		var within := WITHIN_M
		if turns:
			within = deg_to_rad(WITHIN[String(an.track_get_path(i).get_concatenated_subnames())])
		var n := an.track_get_key_count(i)
		var keep := {0: true, n - 1: true}
		var todo := [[0, n - 1]]
		while not todo.is_empty():
			var s: Array = todo.pop_back()
			var a0 = an.track_get_key_value(i, s[0])
			var b0 = an.track_get_key_value(i, s[1])
			var t0 := an.track_get_key_time(i, s[0])
			var t1 := an.track_get_key_time(i, s[1])
			var most := within
			var at := -1
			for j in range(s[0] + 1, s[1]):
				var f := (an.track_get_key_time(i, j) - t0) / (t1 - t0)
				var v = an.track_get_key_value(i, j)
				var off: float = (a0 as Quaternion).slerp(b0, f).angle_to(v) if turns else (a0 as Vector3).lerp(b0, f).distance_to(v)
				if off > most:
					most = off
					at = j
			if at > 0:
				keep[at] = true
				todo.append([s[0], at])
				todo.append([at, s[1]])
		for j in range(n - 1, -1, -1):
			if not keep.has(j):
				an.track_remove_key(i, j)
	var worst_ := {}
	var one := a.tracks(was)
	var two := a.tracks(an)
	for f in ceili(an.length * RATE) * 2:
		var t := minf(f / RATE * 0.5, an.length)
		for b in ["LeftFoot", "RightFoot", "LeftHand", "RightHand", "Head"]:
			var p := a.clip_bone(one, t, b)
			var q := a.clip_bone(two, t, b)
			worst_[b] = maxf(worst_.get(b, 0.0), p.origin.distance_to(q.origin))
			if b == "RightHand" and has_sword:
				worst_["sword"] = maxf(worst_.get("sword", 0.0), (p * grip * Vector3(0, 0, 0.9)).distance_to(q * grip * Vector3(0, 0, 0.9)))
	return worst_
