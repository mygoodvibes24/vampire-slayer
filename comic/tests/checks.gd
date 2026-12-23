extends SceneTree
## What must hold for him in the comic game, played in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/checks.gd
const CLIPS := ["walk", "run", "sprint", "walk_sword", "run_sword", "sprint_sword", "ref_idle", "ref_stance", "ref_aim", "ref_crouch", "ref_jump", "ref_leap_left", "ref_leap_right", "ref_land", "ref_land_hard", "ref_bind",
	"ref_hurt_front", "ref_hurt_back", "ref_hurt_left", "ref_hurt_right", "ref_thrown", "ref_held", "ref_break", "ref_dead", "ref_rage", "ref_rage_end"]
## buttons -> the kinds of blow that must follow each other without a stop between them
const CHAINS := ["sword sword kick", "sword kick gun", "kick sword gun", "gun sword kick", "sword kick", "kick gun", "sword gun", "kick kick sword", "sword sword sword", "sword gun sword gun", "sword sword kick gun", "kick gun sword sword kick gun", "heavy kick gun", "gun kick sword"]
## the cuts of his sword -> the longest the blade may be under way in one (seconds): a full turn takes longer
const CUTS := {"ref_cut_down": 0.25, "ref_cut_rise": 0.25, "ref_cut_over": 0.25, "ref_cut_long": 0.25, "ref_cut_run": 0.25, "ref_heavy": 0.25, "ref_spin": 0.42, "ref_lunge": 0.25, "ref_stab_back": 0.25,
	"ref_behead": 0.25, "ref_hack": 0.25, "ref_rip": 0.25, "ref_reap": 0.40, "ref_hew": 0.25}
## his body as the blade must keep clear of it: [what, from joint, to joint, metres round the line between them]
const LIMBS := [["trunk", "Hips", "Spine01", 0.135], ["trunk", "Spine01", "neck", 0.135], ["head", "neck", "Head", 0.09], ["left thigh", "LeftUpLeg", "LeftLeg", 0.08], ["right thigh", "RightUpLeg", "RightLeg", 0.08],
	["left shin", "LeftLeg", "LeftFoot", 0.055], ["right shin", "RightLeg", "RightFoot", 0.055], ["left arm", "LeftArm", "LeftForeArm", 0.05], ["left forearm", "LeftForeArm", "LeftHand", 0.045]]
var main: Node
var h
var bad := 0
var good := 0
var worst := {}


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	if yes:
		good += 1
	else:
		bad += 1
	print("  ok    " if yes else "  FAIL  ", what)


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await frame()
	h = main.hero
	print("CLIPS")
	var ap: AnimationPlayer = h.model.get_node("AnimationPlayer")
	var have := {}
	for l in ap.get_animation_library_list():
		for n in ap.get_animation_library(l).get_animation_list():
			have[String(n)] = true
	var gone: Array = (CLIPS + h.Swings.ALL.keys()).filter(func(n): return not have.has(n))
	ok(gone.is_empty(), "every clip exists (%d)%s" % [CLIPS.size() + h.Swings.ALL.size(), "" if gone.is_empty() else ", missing: " + ", ".join(gone)])
	print("BODY")
	ok(absf(h.model.scale.x * 1.83 - 1.83) < 0.04 and absf(_top() - h.global_position.y - 1.83) < 0.015, "he is %.3f m tall as he stands (1.83)" % (_top() - h.global_position.y))
	var mi: MeshInstance3D = h.model.get_node("Skeleton3D/Mesh")
	var tris: int = mi.mesh.surface_get_array_index_len(0) / 3
	ok(tris >= 25000 and tris <= 30000, "%d triangles" % tris)
	ok(h.model.find_children("Sword", "", true, false).size() == 1 and h.model.find_children("Pistol", "", true, false).size() == 1 and h.model.find_children("Scabbard", "", true, false).size() == 1, "one sword, one scabbard, one pistol")
	var paths := []
	for r in ["res://assets/hero"]:
		for f in DirAccess.get_files_at(r):
			paths.append(f)
	ok(paths.filter(func(f): return "body_albedo" in f or "head_albedo" in f or f == "pistol.glb").is_empty(), "nothing of the old model's mesh or pictures is here")
	print("FEET")
	await _stand()
	ok(_lowest() > -0.015 and _lowest() < 0.02, "standing, his soles are %.1f mm off the street" % (_lowest() * 1000.0))
	for g in [["walk", 0.4, false], ["run", 1.0, false], ["sprint", 1.0, true]]:
		await _gait(g[0], g[1], g[2])
	print("MOVES")
	for n in h.Swings.ALL:
		if h.Swings.ALL[n].has("grab") or h.Swings.ALL[n].has("air") or h.Swings.ALL[n].has("down"):
			continue
		await _move(n)
	print("SWINGS")
	var size := root.size
	root.size = Vector2i(844, 390) # (a phone)
	for n in CUTS:
		await _cutting(n, CUTS[n])
		await _lands(n)
	await _flows()
	print("BETWEEN TWO BLOWS")
	await _jerks()
	root.size = size
	print("CHAINS")
	for c in CHAINS:
		for close in [true, false]:
			await _chain(c, close)
	print("SWORD AND PISTOL")
	await _away()
	print("\n%d ok, %d failed" % [good, bad])
	quit(1 if bad > 0 else 0)


func frame() -> void:
	await process_frame


func _top() -> float:
	return h.global_position.y + h.posed_height() * h.model.scale.x


## The lowest point of either boot over the street: from the skinned soles (its points nearest the ground at rest).
var _swing_was := ""
var _soles := {}
func _lowest() -> float:
	var sk: Skeleton3D = h.anim.skel
	if _soles.is_empty():
		var a: Array = (h.model.get_node("Skeleton3D/Mesh") as MeshInstance3D).mesh.surface_get_arrays(0)
		for s in ["Left", "Right"]:
			for b in ["Foot", "ToeBase"]:
				_soles[s + b] = []
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
			if v.y < 0.012:
				var s := "Left" if v.x > 0.0 else "Right"
				_soles[s + ("ToeBase" if v.z > sk.get_bone_global_rest(sk.find_bone(s + "ToeBase")).origin.z else "Foot")].append(sk.get_bone_global_rest(sk.find_bone(s + ("ToeBase" if v.z > sk.get_bone_global_rest(sk.find_bone(s + "ToeBase")).origin.z else "Foot"))).affine_inverse() * v)
	var low := 9.0
	for b in _soles:
		var x := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))
		for v in _soles[b]:
			var p: Vector3 = x * v
			low = minf(low, p.y - main.street.ground_y(p.x, p.z))
	return low


func _stand(at := Vector3(3, 0, -20)) -> void:
	for a in ["forward", "sprint", "attack", "kick", "gun"]:
		Input.action_release(a)
	h.revive()
	h.place(at, 0.0)
	h.anim.sheath.reset()
	main.cam.snap_behind(0.0)
	for i in 40:
		await frame()


func _gait(n: String, push: float, sprint: bool) -> void:
	await _stand(Vector3(3, 0, -34))
	Input.action_press("forward", push)
	if sprint:
		Input.action_press("sprint")
	for i in 60:
		await frame()
	var slid := 0.0
	var on := 0
	var low := 9.0
	var was := {}
	for i in 200:
		await frame()
		low = minf(low, _lowest())
		# (every point of the soles that touches the street now and touched it a frame ago: how far has it gone?)
		var now := {}
		for b in _soles:
			var x: Transform3D = h.anim.skel.global_transform * h.anim.skel.get_bone_global_pose(h.anim.skel.find_bone(b))
			for k in _soles[b].size():
				var p: Vector3 = x * _soles[b][k]
				if p.y - main.street.ground_y(p.x, p.z) < 0.008:
					var key := "%s%d" % [b, k]
					now[key] = p
					if was.has(key):
						slid += Vector2(p.x - was[key].x, p.z - was[key].z).length()
						on += 1
		was = now
	var v: float = slid / maxf(on, 1) * 60.0
	ok(on > 0 and v < maxf(h.ground_speed * 0.15, 0.2), "%s at %.1f m/s: the part of a boot that touches the street slides %.2f m/s (%d touches)" % [n, h.ground_speed, v, on])
	ok(low > -0.03, "%s: no boot deeper than %.0f mm in the street" % [n, maxf(-low, 0.0) * 1000.0])


## Is there one sword, in one place: in his fist or on his back.
func _swords() -> String:
	var s = h.anim.sheath
	var fist: Transform3D = h.model.global_transform * h.anim.bone_at("RightHand") * s.grip
	var d: float = s.sword.global_position.distance_to(fist.origin)
	var back: Vector3 = s.scabbard.global_transform.affine_inverse() * s.sword.global_position
	if not s.sword.visible:
		return "gone"
	if d > 0.03 and not (absf(back.x) < 0.02 and absf(back.y) < 0.02):
		return "in the air (%.2f from his hand)" % d
	return ""


func _guns() -> String:
	var p = h.pistol
	if not p.gun.visible:
		return "gone"
	var fist: Vector3 = (h.model.global_transform * h.anim.bone_at("LeftHand") * p.grip).origin
	var thigh: Vector3 = h.model.global_transform * h.anim.bone_at("LeftUpLeg").origin
	if p.gun.global_position.distance_to(fist) > 0.03 and p.gun.global_position.distance_to(thigh) > 0.34:
		return "in the air"
	return ""


func _move(n: String) -> void:
	await _stand()
	h.anim.sheath.draw()
	for i in 40:
		await frame()
	h.target = null
	h._begin(n)
	var low := 9.0
	var note := ""
	var t := 0
	while h.state == h.SWING and t < 200:
		await frame()
		t += 1
		low = minf(low, _lowest())
		note = _swords() if note == "" else note
	ok(low > -0.045 and note == "" and t < 200, "%s: %.2f s, soles %.0f mm%s" % [n, t / 60.0, low * 1000.0, "" if note == "" else ", sword " + note])


func _at(b: String) -> Vector3:
	return h.anim.skel.global_transform * h.anim.skel.get_bone_global_pose(h.anim.skel.find_bone(b)).origin


## One cut in the air, on the street, as it is seen: how long the blade is under way, whether his feet step and hold,
## whether it keeps clear of him, and whether he stays in a phone's picture.
func _cutting(n: String, most: float) -> void:
	await _stand()
	h.anim.sheath.draw()
	for i in 50:
		await frame()
	h.target = null
	h._begin(n)
	var m: Dictionary = h.Swings.ALL[n]
	var from := {"LeftToeBase": _at("LeftToeBase"), "RightToeBase": _at("RightToeBase")}
	var stepped := {"LeftToeBase": 0.0, "RightToeBase": 0.0}
	var speeds := []
	var times := []
	var tip: Vector3 = h.blade_now()[1]
	var was := {}
	var slid := 0.0
	var touches := 0
	var turns := most > 0.25
	var least := {}
	var near := 9.0
	var what := ""
	var top := 9.0
	var low := -9.0
	var t := 0
	while h.state == h.SWING and t < 200:
		await frame()
		t += 1
		var b: Array = h.blade_now()
		speeds.append((b[1] - tip).length() * 60.0)
		times.append(h.swing_t)
		tip = b[1]
		for f in from:
			if h.swing_t <= m.hit[1]:
				stepped[f] = maxf(stepped[f], Vector2(_at(f).x - from[f].x, _at(f).z - from[f].z).length())
		var now := {}
		for s in _soles:
			var x: Transform3D = h.anim.skel.global_transform * h.anim.skel.get_bone_global_pose(h.anim.skel.find_bone(s))
			for k in _soles[s].size():
				var p: Vector3 = x * _soles[s][k]
				if p.y - main.street.ground_y(p.x, p.z) < 0.008:
					now["%s%d" % [s, k]] = p
					if not turns and was.has("%s%d" % [s, k]):
						slid += Vector2(p.x - was["%s%d" % [s, k]].x, p.z - was["%s%d" % [s, k]].z).length()
						touches += 1
					if turns and was.has("%s%d" % [s, k]):
						var side: String = s.left(4)
						least[side] = minf(least.get(side, 9.0), (p - was["%s%d" % [s, k]]).length())
		if turns: # (he turns on the ball of a boot: the point of it that moves least is what he turns on)
			for side in least:
				slid += least[side]
				touches += 1
			least.clear()
		was = now
		for l in LIMBS:
			var c := Geometry3D.get_closest_points_between_segments(b[0], b[1], _at(l[1]), _at(l[2]))
			var d: float = c[0].distance_to(c[1]) - l[3]
			if d < near:
				near = d
				what = "%s at %.2f" % [l[0], h.swing_t]
		var on: Vector2 = main.cam.unproject_position(_at("Head") + Vector3.UP * 0.1)
		var high: float = main.cam.get_viewport().get_visible_rect().size.y
		top = minf(top, on.y / high)
		low = maxf(low, on.y / high)
	var peak := 0.0 # (of the cut; when he stood, the blade was swung up as fast before it)
	for i in speeds.size():
		if times[i] > m.hit[0] - 0.03 and times[i] < m.hit[1] + 0.03:
			peak = maxf(peak, speeds[i])
	var a := speeds.find(peak)
	var z := a
	while a > 0 and speeds[a - 1] > peak * 0.35:
		a -= 1
	while z < speeds.size() - 1 and speeds[z + 1] > peak * 0.35:
		z += 1
	var cut := (z - a + 1) / 60.0
	var name_ := n.trim_prefix("ref_")
	ok(cut >= 0.08 and cut <= most, "%s: the blade is under way %.2f s (at most %.2f), %.0f m/s at its tip" % [name_, cut, most, peak])
	ok(times[a] <= m.hit[1] and times[z] >= m.hit[0], "%s: and that is when it hurts (%.2f to %.2f; %.2f to %.2f)" % [name_, times[a], times[z], m.hit[0], m.hit[1]])
	ok(maxf(stepped.LeftToeBase, stepped.RightToeBase) > 0.25, "%s: a foot steps by the end of it (left %.2f m, right %.2f m)" % [name_, stepped.LeftToeBase, stepped.RightToeBase])
	var v: float = slid / maxf(touches, 1) * 60.0
	ok(v < 0.2, "%s: %s %.2f m/s" % [name_, "the ball of the boot he turns on slides" if turns else "what of his boots is on the street slides", v])
	ok(near > 0.0, "%s: the blade keeps %.0f mm clear of him (%s)" % [name_, near * 1000.0, what])
	ok(top > 0.0 and low < 0.52, "%s: his head is between %.0f%% and %.0f%% of the way down a phone's picture" % [name_, top * 100.0, low * 100.0])


## And with somebody there: he is hurt when the blade that is seen is in him.
func _lands(n: String) -> void:
	var back: bool = h.Swings.ALL[n].get("dir", 1.0) < 0.0
	await _stand(Vector3(0.5, 0, -0.9))
	h.anim.sheath.draw()
	var who = main.dummies[0]
	for d in main.dummies:
		if d.global_position.distance_to(h.global_position) < who.global_position.distance_to(h.global_position):
			who = d
	var to: Vector3 = (who.global_position - h.global_position) * Vector3(1, 0, 1)
	h.place(who.global_position - to.normalized() * 1.35, atan2(to.x, to.z) + (PI if back else 0.0))
	for i in 50:
		await frame()
	h.target = who
	var had: int = who.taken
	h._begin(n)
	var d := 9.0
	var at := -1.0
	var t := 0
	while h.state == h.SWING and t < 90:
		var b: Array = h.blade_now()
		await frame()
		t += 1
		if who.taken != had:
			at = h.swing_t
			for e in [b, h.blade_now()]: # (it hurts somewhere between these two pictures)
				var c := Geometry3D.get_closest_points_between_segments(e[0], e[1], who.global_position + Vector3.UP * 0.5, who.global_position + Vector3.UP * 1.75)
				d = minf(d, c[0].distance_to(c[1]))
			break
	ok(at >= 0.0 and d < 0.40, "%s: lands at %.2f s, the blade then %.2f m from the middle of him" % [n.trim_prefix("ref_"), at, d])


## ATTACK over and over: the four of them in their order, and the blade does not stop between two cuts.
func _flows() -> void:
	await _stand()
	h.anim.sheath.draw()
	for i in 40:
		await frame()
	var names := []
	var tip: Vector3 = h.blade_now()[1] - h.global_position
	var still := 0.0
	var worst_ := 0.0
	var t := 0
	h.attack_down()
	h.attack_up()
	while names.size() < 5 and t < 240:
		await frame()
		t += 1
		if t % 10 == 0:
			h.attack_down()
			h.attack_up()
		if h.swing != "" and (names.is_empty() or names[-1] != h.swing):
			names.append(h.swing)
		var now: Vector3 = h.blade_now()[1] - h.global_position
		still = still + 1.0 / 60.0 if (now - tip).length() * 60.0 < 1.0 else 0.0
		if names.size() > 1:
			worst_ = maxf(worst_, still)
		tip = now
	ok(names.slice(0, 4) == h.Swings.QUICK, "ATTACK over and over: %s" % ", ".join(names))
	ok(worst_ < 0.09, "and the blade is never still between two cuts for longer than %.2f s" % worst_)


## Every ordered pair of blows, a quick press and a slow one, and again in his rage: no leap from one picture to the next.
## (The limits for hands and boots are those of a fast blow itself, a fist at 30 m/s, the boot of a kick at 27; his rage
## plays every blow that much faster.)
func _jerks() -> void:
	const Jerks := preload("res://tests/jerks.gd")
	var homes: Array = main.dummies.map(func(d): return d.global_position)
	for rage in [false, true]:
		var j = Jerks.new(main)
		var n := 0
		for a in Jerks.BLOWS:
			for b in Jerks.BLOWS:
				for gap in ([18, 27] if rage else [16, 20, 25, 30]):
					await j.pair(a, b, gap, n % 4, rage)
					n += 1
				n += 1
		var say := " in his rage" if rage else ""
		ok(j.began > j.pairs * 0.8, "%d pairs of blows%s, and in %d of them the second one comes" % [j.pairs, say, j.began])
		var fast: float = 1.25 if rage else 1.0
		for p in j.most:
			var limit: float = 0.10 if p == "head" else 0.45 if p.ends_with("boot") else 0.50 * fast
			var turn: float = 0.12 if p == "head" else 0.36 * fast if p.ends_with("boot") else 0.45 * fast
			ok(j.most[p][0] <= limit, "his %s goes %.2f m at most in one picture beyond his own travel%s (%.2f; %s)" % [p, j.most[p][0], say, limit, j.most[p][1]])
			ok(j.turns[p][0] <= turn, "and that is %.2f m at most more or less than in the one before (%.2f; %s)" % [j.turns[p][0], turn, j.turns[p][1]])
	for k in ["forward", "sprint"]:
		Input.action_release(k)
	for i in homes.size():
		main.dummies[i].global_position = homes[i]
	h.rage.reset()
	h.revive()


func _chain(c: String, close: bool) -> void:
	await _stand(Vector3(0.5, 0, -0.9) if close else Vector3(3, 0, -20))
	var want := c.split(" ")
	var done := []
	var i := 0
	var next := 0.0
	var t := 0.0
	var gaps := 0
	var was := ""
	var note := ""
	var hits := 0
	for d in main.dummies:
		hits -= d.taken
	var last_r := -1.0
	var jump := 0.0
	var prev := {}
	var turned := 9
	while t < 9.0:
		if i < want.size() and t >= next: # (a thumb: a press about every third of a second)
			match want[i]:
				"sword":
					h.attack_down()
					h.attack_up()
				"heavy":
					h.attack_down()
				"kick": h.kick_down()
				"gun":
					h.gun_down()
					h.gun_up()
			next = t + (0.55 if want[i] == "heavy" else 0.33)
			if want[i] == "heavy":
				prev["up"] = next - 0.05
			i += 1
		if prev.has("up") and t >= prev.up:
			h.attack_up()
			prev.erase("up")
		await frame()
		t += 1.0 / 60.0
		if h.state == h.SWING and (h.swing != was or h.swing_r < last_r - 0.02):
			var m: Dictionary = h.Swings.ALL[h.swing]
			done.append("gun" if m.has("fire") else "kick" if m.has("limb") else "heavy" if h.swing in ["ref_heavy", "ref_spin"] else "sword")
		if h.state == h.SWING:
			last_r = h.swing_r
			was = h.swing
		elif not done.is_empty() and done.size() < want.size():
			gaps += 1
		if h.state != h.SWING:
			was = ""
			last_r = -1.0
		if note == "":
			note = _swords()
			note = "" if note == "" else "sword " + note
			if note == "" and _guns() != "":
				note = "pistol " + _guns()
		turned = 0 if h.swing != _swing_was else turned + 1
		_swing_was = h.swing
		for b in ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
			var p: Vector3 = h.model.global_transform * h.anim.bone_at(b).origin
			if prev.has(b) and turned == 0: # (in the very frame one move takes over from another: a snap would show there)
				jump = maxf(jump, p.distance_to(prev[b]) - prev.get(b + "v", 0.0)) # (over what it was doing already)
			prev[b + "v"] = p.distance_to(prev.get(b, p))
			prev[b] = p
		if i >= want.size() and h.state == h.MOVE and done.size() >= want.size():
			break
	for d in main.dummies:
		hits += d.taken
	for k in 45:
		await frame()
	var back: bool = h.state == h.MOVE and h.swing == "" and h.ground_speed < 0.05 and _lowest() < 0.03 and _lowest() > -0.03
	ok(done == Array(want) and gaps == 0 and note == "" and back and jump < 0.10 and (not close or hits > 0), "%s%s: %.2f s, %s%s%s, %.2f m a frame at most gained at a changeover%s" % [c.replace(" ", "-"), " on a dummy" if close else "", t, "back in his stance" if back else "NOT back in his stance", "" if gaps == 0 else ", %d frames of standing between" % gaps, "" if note == "" else ", " + note, jump, (", %d hits" % hits if close else "") + ("" if done == Array(want) else ", played " + "-".join(done))])


## Left alone he puts both away.
func _away() -> void:
	await _stand(Vector3(3, 0, -24))
	h.attack_down()
	h.attack_up()
	for i in 30:
		await frame()
	h.gun_down()
	h.gun_up()
	for i in 60:
		await frame()
	ok(not h.anim.sheath.on_back() and h.pistol.out(), "in a fight: sword in his right hand, pistol in his left")
	var note := ""
	for i in 900:
		await frame()
		note = _swords() if note == "" else note
	ok(note == "" and h.anim.sheath.on_back() and not h.pistol.out(), "left alone: sword on his back, pistol in its holster%s" % ("" if note == "" else ", " + note))
