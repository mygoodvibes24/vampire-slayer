extends SceneTree
## What must hold for him in the comic game, played in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/checks.gd
const CLIPS := ["walk", "run", "sprint", "walk_sword", "run_sword", "sprint_sword", "ref_idle", "ref_stance", "ref_aim", "ref_crouch", "ref_jump", "ref_leap_left", "ref_leap_right", "ref_land", "ref_land_hard", "ref_bind",
	"ref_hurt_front", "ref_hurt_back", "ref_hurt_left", "ref_hurt_right", "ref_thrown", "ref_held", "ref_break", "ref_dead", "ref_rage", "ref_rage_end"]
## buttons -> the kinds of blow that must follow each other without a stop between them
const CHAINS := ["sword sword kick", "sword kick gun", "kick sword gun", "gun sword kick", "sword kick", "kick gun", "sword gun", "kick kick sword", "sword sword sword", "sword gun sword gun", "sword sword kick gun", "kick gun sword sword kick gun", "heavy kick gun", "gun kick sword"]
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
