extends SceneTree
## What must hold for the woman in red and the others of her kind, and for a mixed group, played in the real fight scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/woman_checks.gd
const Bot = preload("res://tests/bot.gd")
const CLIPS := ["death", "ref_reel_back", "ref_reel_left", "ref_reel_right", "ref_knocked", "ref_kneel", "ref_grab_down", "ref_grab_up", "ref_die_headless", "ref_spring"]
const OWN := ["ref_idle_woman", "ref_wake_woman", "ref_run_woman", "ref_prowl_woman", "ref_rake", "ref_rake_left", "ref_whirl", "ref_dive", "ref_embrace", "ref_bite_woman", "ref_slip_woman", "ref_slip_woman_right"]
const PLAIN := 26.0
var main: Node
var h
var good := 0
var bad := 0
var worst := {} # name of a hand -> metres off
var ashes := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	good += 1 if yes else 0
	bad += 0 if yes else 1
	print("  ok    " if yes else "  FAIL  ", what)


func _run() -> void:
	seed(11)
	main = load("res://scenes/fight.tscn").instantiate()
	root.add_child(main)
	await wait(0.3)
	h = main.hero
	ok(main.vampires.size() == 4 and main.vampires.all(func(v): return v.kin == "man") and main.wave == 0, "the scene still opens on one vampire man")
	main._ladies()
	for v in main._men + main._women:
		v.ashes.connect(func(_w): ashes += 1)
	await _body()
	await _feet()
	await _he_hits()
	await _twice()
	await _pairs()
	await _deaths()
	await _play()
	print("\n%d ok, %d failed" % [good, bad])
	quit(1 if bad > 0 else 0)


func wait(s: float) -> void:
	for i in int(s * 60.0):
		await process_frame


## One vampire `far` metres in front of him; hunting or only standing there.
func _one(far: float, hunts := false, at := Vector3(3, 0, -20)) -> Node3D:
	h.revive()
	main.begin("fight", 0, "woman")
	main._lost = -1.0
	h.place(at, 0.0)
	h.rage.anger = 0.0
	main.cam.snap_behind(0.0)
	var v = main.vampires[0]
	v.home = at + Vector3(0, 0, far)
	v.home.y = main.street.ground_y(v.home.x, v.home.z)
	v.home_yaw = PI
	v.reset()
	v.health = PLAIN # (she has more than the others of her kind, and dies twice; what is checked here is the same for all)
	v.second = 0.0
	v.wary = 0.0
	main.pack.reset()
	main.pack.on = hunts
	if hunts:
		v.mind.awake = true
	await wait(0.25)
	return v


func _body() -> void:
	print("BODY")
	var v = await _one(3.0)
	var ap: AnimationPlayer = v.model.find_children("*", "AnimationPlayer", true, false)[0]
	var have := {}
	for l in ap.get_animation_library_list():
		for n in ap.get_animation_library(l).get_animation_list():
			have[String(n)] = true
	var gone := (CLIPS + OWN).filter(func(n): return not have.has(n))
	ok(gone.is_empty(), "every clip of hers exists (%d), %d of them only hers%s" % [CLIPS.size() + OWN.size(), OWN.size(), "" if gone.is_empty() else ", missing: " + ", ".join(gone)])
	var m: Node = (load("res://assets/woman/woman.glb") as PackedScene).instantiate()
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var t: int = mi.mesh.surface_get_array_index_len(0) / 3
		ok(t > 9000 and t <= 15000, "%s: %d triangles" % [mi.name, t])
		if mi.name == "Mesh":
			var b: AABB = mi.mesh.get_aabb()
			ok(absf(b.size.y - 1.68) < 0.02, "she is %.3f m tall as built (1.68)" % b.size.y)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var want := ["CoatFL2", "CoatFR2", "CoatBL2", "CoatBR2", "Hair1", "Hair2", "Jaw", "LeftHandIndex3", "RightHandPinky3"]
	ok(want.all(func(n): return sk.find_bone(n) >= 0), "coat, hair, jaw and claws have bones of their own (%d in all)" % sk.get_bone_count())
	m.free()
	var man = main._men[0]
	var other = main._women[1]
	ok(v.health_max >= man.health_max * 2.0 and v.health_max >= other.health_max * 3.0, "the woman in red bears more than the others (%.0f, a man %.0f, another woman %.0f)" % [v.health_max, man.health_max, other.health_max])
	ok(other.health_max == PLAIN and other.health_max < man.health_max and v.mind.w.run > man.mind.w.run and v.mind.w.turn > man.mind.w.turn, "less health than he (%.0f to %.0f), faster (%.1f to %.1f m/s)" % [other.health_max, man.health_max, v.mind.w.run, man.mind.w.run])
	var looks := {}
	for x in main._women:
		looks["%s %s %s" % [x.mat.get_shader_parameter("coat"), x.mat.get_shader_parameter("hair"), x.mesh.name]] = true
	ok(looks.size() == main._women.size() and looks.size() >= 4, "%d of them, %d different looks" % [main._women.size(), looks.size()])
	var red: Array = main.LOTS.mixed.filter(func(l): return "w0" in l)
	ok(red.is_empty() and main.LOTS.woman == [["w0"]], "nobody in the mixed groups wears her red coat")


## How fast the part of a shoe that touches the street slides over it.
func _feet() -> void:
	print("FEET")
	for g in [["walking", 1.2], ["running", 3.9]]:
		var v = await _one(3.0, false, Vector3(3, 0, -34))
		h.place(Vector3(-9, 0, 30), 0.0)
		v.told = func(me, d): me.walk(Vector3(0, 0, 1), g[1], d)
		await wait(1.2)
		var sk: Skeleton3D = v.model.find_children("*", "Skeleton3D", true, false)[0]
		var arr: Array = (v.mesh.mesh as ArrayMesh).surface_get_arrays(0)
		var soles := []
		for p: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			if p.y < 0.012:
				var side := "Left" if p.x > 0.0 else "Right"
				var toe := sk.find_bone(side + "ToeBase")
				var b := toe if p.z > sk.get_bone_global_rest(toe).origin.z else sk.find_bone(side + "Foot")
				soles.append([b, sk.get_bone_global_rest(b).affine_inverse() * p])
		var was := {}
		var slid := 0.0
		var on := 0
		var low := 9.0
		for i in 150:
			await process_frame
			var now := {}
			for k in soles.size():
				var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(soles[k][0]) * soles[k][1]
				var up: float = p.y - main.street.ground_y(p.x, p.z)
				low = minf(low, up)
				if up < 0.008:
					now[k] = p
					if was.has(k):
						slid += Vector2(p.x - was[k].x, p.z - was[k].z).length()
						on += 1
			was = now
		v.told = Callable()
		var s := slid / maxf(on, 1) * 60.0
		ok(on > 20 and s < maxf(g[1] * 0.18, 0.25), "%s at %.1f m/s: her shoes slide %.2f m/s on the street (%d touches)" % [g[0], g[1], s, on])
		ok(low > -0.04, "%s: no shoe deeper than %.0f mm in the street" % [g[0], maxf(-low, 0.0) * 1000.0])


func _he_hits() -> void:
	print("SHE HURTS DOMINIC")
	for n in [["ref_rake", 1.2, 18.0], ["ref_rake_left", 1.2, 18.0], ["ref_whirl", 1.6, 16.0], ["ref_dive", 3.4, 16.0]]:
		var v = await _one(n[1])
		var before: float = h.health
		v.strike(n[0], v.Hunter.BLOWS[n[0]])
		var high := 0.0
		var hand := 9.0
		for i in 100:
			await process_frame
			high = maxf(high, (v.model.global_transform * v.anim.bone_at("Hips").origin).y - v.global_position.y)
			if h.health == before:
				hand = 9.0
			for s in ["LeftHandMiddle3", "RightHandMiddle3"]:
				var p: Vector3 = v.model.global_transform * v.anim.skel.get_bone_global_pose(v.anim.skel.find_bone(s)).origin
				var q: Vector3 = h.global_position
				hand = minf(hand, Vector2(p.x - q.x, p.z - q.z).length())
		ok(is_equal_approx(before - h.health, n[2]), "%s takes %.0f of his %.0f" % [n[0], before - h.health, before])
		ok(hand < 0.50, "%s: her claws come within %.2f m of the middle of him" % [n[0], hand])
		if n[0] == "ref_dive":
			ok(high > 1.45, "her leap lifts her hips %.2f m above the street" % high)
	var v = await _one(2.2)
	var before: float = h.health
	v.strike("ref_embrace", v.Hunter.BLOWS.ref_embrace)
	var held := false
	var off := 9.0
	for i in 150:
		await process_frame
		if h.held_by == v:
			held = true
			if v._t > 0.5:
				var sk: Skeleton3D = v.anim.skel # (his fangs: 8 cm ahead of the joint of his jaw)
				var mouth: Vector3 = v.model.global_transform * (sk.get_bone_global_pose(v.jaw) * (sk.get_bone_global_rest(v.jaw).basis.inverse() * Vector3(0, -0.02, 0.08)))
				var neck: Vector3 = h.model.global_transform * h.anim.bone_at("neck").origin
				off = minf(off, mouth.distance_to(neck))
	ok(held and before - h.health > 8.0, "her arms take hold and the bite costs %.0f" % (before - h.health))
	ok(off < 0.24, "her fangs are %.2f m from the middle of Dominic's neck as she bites" % off)
	for i in 40:
		h.kick_down()
		await wait(0.1)
		if h.held_by == null:
			break
	ok(h.held_by == null and not h.dead(), "pressing again and again tears her off")


## The woman in red: her first death only wounds her. She tears loose, leaps clear of him, comes back angrier, and dies.
func _twice() -> void:
	print("THE WOMAN IN RED DIES TWICE")
	var torn := []
	var far := INF
	var kept := true
	for how in ["held", "head off", "blade", "kick"]:
		main.begin("fight", 0, "woman")
		var v = main.vampires[0]
		v.mind.awake = true
		v.wary = 0.0
		v.global_position = h.global_position + Vector3(sin(h.heading), 0, cos(h.heading)) * 1.0
		await wait(0.1)
		if how == "held":
			v.grabbed("ref_grab_down", v.global_position, v.model.rotation.y, 0.0)
		elif how == "head off":
			v._act("ref_kneel", v.KNEEL, v.model.rotation.y, 1.0)
			await wait(0.5)
		var had: float = v.second
		h.safe_t = 9.0
		v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position, 5.0 if how == "kick" else 0.0, "body", how)
		if v.alive() and v.angry and v.health == had and v.second == 0.0:
			torn.append(how)
		await wait(0.4)
		v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
		kept = kept and v.alive() # (nothing finds her on that leap)
		await wait(0.9)
		far = minf(far, v.global_position.distance_to(h.global_position))
		v.hurt(999.0, true, v.chest_at(), Vector3.RIGHT, h.global_position)
		kept = kept and not v.alive()
	ok(torn.size() == 4 and far > 2.8, "after %s she tears loose and is %.1f m away or more" % [", ".join(torn), far])
	ok(kept, "nothing finds her on that leap, and the second time it is her death")
	var secs := []
	for sd in 6:
		seed(sd * 7 + 1)
		main.begin("fight", 0, "woman")
		main._lost = -1.0
		var v = main.vampires[0]
		var bot = load("res://tests/bot.gd").new(main)
		bot.rows = ["attack attack kick gun", "attack kick gun", "heavy kick gun"]
		var t := 0.0
		var from := -1.0
		while t < 70.0 and v.alive():
			h.health = maxf(h.health, 40.0)
			bot.tick(1.0 / 60.0)
			t += 1.0 / 60.0
			if from < 0.0 and v.health < v.health_max:
				from = t
			await process_frame
		secs.append(t - from)
		bot.lazy = true
		bot.tick(1.0)
	secs.sort()
	ok(secs[2] > 15.0 and secs[3] < 32.0, "one to one she lasts %s s from the first blood" % ", ".join(secs.map(func(s): return "%.0f" % s)))


## Blade in the neck, hand on the throat, sword in the chest: where each is when it counts.
func _pairs() -> void:
	print("THE TWO OF THEM")
	for how in ["behead", "throat", "wall", "pin"]:
		var v = await _one(1.15, false, Vector3(3, 0, -20))
		h.anim.sheath.draw()
		await wait(0.6)
		if how == "wall":
			h.place(Vector3(10.6 if main.street.ground_y(10.6, -20) < 9.0 else 0.0, 0, -20), PI * 0.5)
		if how == "wall":
			var q := PhysicsRayQueryParameters3D.create(h.global_position + Vector3.UP * 1.1, h.global_position + Vector3(9, 1.1, 0), 3)
			var hit: Dictionary = root.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				ok(false, "no wall found to hold him against")
				continue
			v.global_position = hit.position * Vector3(1, 0, 1) + Vector3(-0.55, h.global_position.y, 0)
			h.place(v.global_position - Vector3(1.15, 0, 0), PI * 0.5)
			main.cam.snap_behind(PI * 0.5)
			await wait(0.1)
		if how == "pin":
			v.hurt(6.0, false, v.chest_at(), Vector3(0, 0, 1), h.global_position, 5.2, "body", "kick")
			await wait(0.75)
			var to: Vector3 = v.global_position - h.global_position
			h.place(v.global_position - to.normalized() * 0.9, atan2(to.x, to.z))
		else:
			v.hurt(1.0, false, v.chest_at() + Vector3.UP * 0.4, Vector3(0, 0, 1), h.global_position + Vector3.UP, 0.0, "head", "shot")
			await wait(0.6)
		h.attack_down()
		if how == "throat":
			await wait(0.5)
		h.attack_up()
		var want: String = {"behead": "ref_behead", "throat": "ref_grab_road", "wall": "ref_grab_wall", "pin": "ref_stab_pin"}[how]
		var seen := false
		var hand := 9.0
		var neck := 9.0
		var chest := 9.0
		for i in 110:
			await process_frame
			if h.swing != want:
				continue
			seen = true
			var b: Array = h.blade_now()
			var c: Vector3 = v.chest_at()
			chest = minf(chest, Geometry3D.get_closest_point_to_segment(c, b[0], b[1]).distance_to(c))
			neck = minf(neck, Geometry3D.get_closest_point_to_segment(v.throat(), b[0], b[1]).distance_to(v.throat()))
			if v.in_grip():
				hand = minf(hand, (h.model.global_transform * h.anim.bone_at("LeftHand").origin).distance_to(v.throat()))
		match how:
			"behead": ok(seen and neck < 0.16 and not v.alive() and v._head != null, "on her knees: the blade passes %.2f m from the middle of her neck and the head comes off" % neck)
			"pin": ok(seen and chest < 0.20 and not v.alive(), "on her back: the sword goes in %.2f m from the middle of her chest" % chest)
			_: ok(seen and hand < 0.16 and chest < 0.20 and not v.alive(), "by the throat, %s: hand %.2f m from it, sword %.2f m from the middle of her chest" % ["against a wall" if how == "wall" else "down on the road", hand, chest])


func _deaths() -> void:
	print("SHE DIES")
	for w in [["sword", 1.15], ["kick", 1.1], ["gun", 2.4]]:
		var v = await _one(w[1])
		var n := 0
		ashes = 0
		var t := 0.0
		while v.alive() and t < 30.0:
			var to: Vector3 = v.global_position - h.global_position
			if to.length() > w[1] + 0.3 and h.state == h.MOVE and v.standing(): # (kicked away: after him)
				h.place(v.global_position - to.normalized() * w[1], atan2(to.x, to.z))
			match w[0]:
				"sword":
					h.attack_down()
					h.attack_up()
				"kick": h.kick_down()
				"gun":
					h.gun_down()
					h.gun_up()
			n += 1
			await wait(0.4)
			t += 0.4
		await wait(2.2)
		ok(ashes == 1 and v.state == v.GONE and not v.model.visible, "%s alone kills her in %.1f s, and she is ash" % [w[0], t])
	var v = await _one(1.15)
	var before: float = v.health
	v.slip(true)
	await wait(0.1)
	var at: Vector3 = v.chest_at()
	ok(v.touched_by(at + Vector3(-1, 0, 0), at + Vector3(1, 0, 0)).is_empty() and v.health == before, "while she dodges a blade does not find her")
	await wait(0.8)
	ok(not v.touched_by(v.chest_at() + Vector3(-1, 0, 0), v.chest_at() + Vector3(1, 0, 0)).is_empty(), "and afterwards it does")


func _play() -> void:
	print("TWO MEN, TWO WOMEN")
	h.revive()
	main.begin("fight", 0, "mixed")
	var here: Array = main.vampires.filter(func(v): return v.alive())
	ok(here.size() == 4 and here.filter(func(v): return v.kin == "woman").size() == 2, "two men and two women come")
	var tris := 0
	for v in here:
		tris += v.mesh.mesh.surface_get_array_index_len(0) / 3
	ok(tris * 2 < 200000, "the four of them: %d triangles, twice over with their ink lines" % tris)
	var bot := Bot.new(main)
	bot.lazy = true
	var most := 0
	var near := 9.0
	var t := 0.0
	var first := -1.0
	var seen := {}
	var frames := 0
	var lens := 0
	while t < 60.0 and not h.dead():
		bot.tick(1.0 / 60.0)
		await process_frame
		t += 1.0 / 60.0
		var hits: Array = here.filter(func(v): return v.state in [v.ATTACK, v.BITE])
		for v in hits:
			seen[v._clip] = true
		first = t if first < 0.0 and not hits.is_empty() else first
		most = maxi(most, hits.size())
		if t > 5.0:
			frames += 1
			for i in 4:
				for j in range(i + 1, 4):
					near = minf(near, here[i].global_position.distance_to(here[j].global_position))
			lens += 1 if _in_the_lens() else 0
	ok(h.dead(), "they kill a man who only stands there, in %.0f s; the first blow after %.1f s" % [t, first])
	ok(most <= 2, "never more than %d strike at a time; seen: %s" % [most, ", ".join(seen.keys())])
	ok(near > 0.40, "no two stand in each other (nearest %.2f m)" % near)
	ok(lens < frames * 0.005, "hardly ever does anybody stand solid right before the camera (%d of %d frames)" % [lens, frames])
	for c in [["woman", 0, 2], ["mixed", 0, 1], ["mixed", 1, 1]]:
		var won := 0
		var said := ""
		lens = 0
		frames = 0
		for s in 3:
			seed(40 + s)
			h.revive()
			main.begin("fight", c[1], c[0])
			bot = Bot.new(main)
			bot.heals = true
			t = 0.0
			while t < 75.0 and not h.dead() and main.vampires.any(func(v): return v.alive()):
				bot.tick(1.0 / 60.0)
				await process_frame
				t += 1.0 / 60.0
				frames += 1
				lens += 1 if _in_the_lens() else 0
			var yes: bool = not h.dead() and t < 75.0
			won += 1 if yes else 0
			said += "%s%s in %.0f s, %.0f left" % ["; " if s else "", "won" if yes else "lost", t, maxf(h.health, 0.0)]
		ok(won >= c[2], "%s, played three times: %s" % ["the woman in red alone" if c[0] == "woman" else "two men, two women", said])
		ok(lens < frames * 0.01, "  and hardly ever somebody solid right before the camera (%d of %d frames)" % [lens, frames])
	for i in 200: # (won: the next lot comes)
		for v in main.vampires:
			if v.alive():
				v.hurt(99.0, false, v.chest_at(), Vector3.RIGHT, h.global_position)
		await process_frame
		if main.wave == 0:
			break
	await wait(4.0)
	ok(main.wave == 0 and main.vampires.filter(func(v): return v.alive()).size() == 4, "after them the next four come")
	main.begin("fight")
	ok(main.vampires.size() == 4 and main._women.all(func(v): return not v.model.visible), "and Pause leads back to the men alone")


## One of them within a metre of the camera, in its picture, and not seen through.
func _in_the_lens() -> bool:
	for v in main.vampires:
		var to: Vector3 = (v.global_position - main.cam.global_position) * Vector3(1, 0, 1)
		if v.alive() and v.model.visible and to.length() < 1.0 and v._veil < 0.5 and to.normalized().dot((-main.cam.global_basis.z * Vector3(1, 0, 1)).normalized()) > 0.5:
			return true
	return false
