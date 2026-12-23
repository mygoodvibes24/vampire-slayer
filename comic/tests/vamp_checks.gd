extends SceneTree
## What must hold for the vampires in the comic game, played in the real fight scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/vamp_checks.gd
const Bot = preload("res://tests/bot.gd")
const SHARED := ["death", "ref_claw", "ref_claw_left", "ref_pounce", "ref_bite", "ref_dodge", "ref_dodge_right", "ref_reel_back", "ref_reel_left", "ref_reel_right", "ref_knocked", "ref_kneel", "ref_grab_down", "ref_grab_up",
	"ref_idle_man", "ref_wake_man", "ref_run_man", "ref_prowl_man"]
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
	for v in main.vampires:
		v.ashes.connect(func(_w): ashes += 1)
	await _body()
	await _feet()
	await _he_hits()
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
	main._again(0)
	main._lost = -1.0
	h.place(at, 0.0)
	h.rage.anger = 0.0
	main.cam.snap_behind(0.0)
	var v = main.vampires[0]
	v.home = at + Vector3(0, 0, far)
	v.home.y = main.street.ground_y(v.home.x, v.home.z)
	v.home_yaw = PI
	v.reset()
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
	var gone := SHARED.filter(func(n): return not have.has(n))
	ok(gone.is_empty(), "every clip of his exists (%d)%s" % [SHARED.size(), "" if gone.is_empty() else ", missing: " + ", ".join(gone)])
	var res: PackedScene = load("res://assets/vampire/man.glb")
	var m := res.instantiate()
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var t: int = mi.mesh.surface_get_array_index_len(0) / 3
		ok(t > 9000 and t <= 15000, "%s: %d triangles" % [mi.name, t])
		if mi.name == "Mesh":
			var b: AABB = mi.mesh.get_aabb()
			ok(absf(b.size.y - 1.78) < 0.02, "he is %.3f m tall as built (1.78)" % b.size.y)
	m.free()
	var tall: Array = main.vampires.map(func(x): return snappedf(x.model.scale.x, 0.01))
	var coats := {}
	for x in main.vampires:
		coats[str(x.mat.get_shader_parameter("coat"))] = true
	ok(coats.size() == 4, "four of them, %d different coats, %s times his height" % [coats.size(), str(tall)])


## How fast the part of a shoe that touches the street slides over it.
func _feet() -> void:
	print("FEET")
	for g in [["prowling", 1.1], ["running", 3.3]]:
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
		ok(on > 20 and s < maxf(g[1] * 0.18, 0.25), "%s at %.1f m/s: his shoes slide %.2f m/s on the street (%d touches)" % [g[0], g[1], s, on])
		ok(low > -0.04, "%s: no shoe deeper than %.0f mm in the street" % [g[0], maxf(-low, 0.0) * 1000.0])


func _he_hits() -> void:
	print("HE HURTS DOMINIC")
	for n in ["ref_claw", "ref_claw_left"]:
		var v = await _one(1.2)
		var before: float = h.health
		v.strike(n, v.Hunter.BLOWS[n])
		await wait(1.2)
		ok(is_equal_approx(before - h.health, 16.0), "%s takes %.0f of his %.0f" % [n, before - h.health, before])
	var v = await _one(3.0)
	var before: float = h.health
	v.strike("ref_pounce", v.Hunter.BLOWS.ref_pounce)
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
	ok(held and before - h.health > 8.0, "his leap takes hold and the bite costs %.0f" % (before - h.health))
	ok(off < 0.24, "his fangs are %.2f m from the middle of Dominic's neck as he bites" % off)
	for i in 40:
		h.kick_down()
		await wait(0.1)
		if h.held_by == null:
			break
	ok(h.held_by == null and not h.dead(), "pressing again and again tears him off")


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
			"behead": ok(seen and neck < 0.16 and not v.alive() and v._head != null, "on his knees: the blade passes %.2f m from the middle of his neck and the head comes off" % neck)
			"pin": ok(seen and chest < 0.20 and not v.alive(), "on his back: the sword goes in %.2f m from the middle of his chest" % chest)
			_: ok(seen and hand < 0.16 and chest < 0.20 and not v.alive(), "by the throat, %s: hand %.2f m from it, sword %.2f m from the middle of his chest" % ["against a wall" if how == "wall" else "down on the road", hand, chest])


func _deaths() -> void:
	print("HE DIES")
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
		ok(ashes == 1 and v.state == v.GONE and not v.model.visible, "%s alone kills him in %.1f s, and he is ash" % [w[0], t])
	var v = await _one(1.15)
	var before: float = v.health
	v.slip(true)
	await wait(0.1)
	var at: Vector3 = v.chest_at()
	ok(v.touched_by(at + Vector3(-1, 0, 0), at + Vector3(1, 0, 0)).is_empty() and v.health == before, "while he dodges a blade does not find him")
	await wait(0.8)
	ok(not v.touched_by(v.chest_at() + Vector3(-1, 0, 0), v.chest_at() + Vector3(1, 0, 0)).is_empty(), "and afterwards it does")


func _play() -> void:
	print("THE FIGHT")
	# he only stands there: they come one at a time, and kill him in the end; a press begins it again
	h.revive()
	main.begin("fight", 2)
	var bot := Bot.new(main)
	bot.lazy = true
	var most := 0
	var who := {}
	var near := 9.0
	var ringed := 0
	var frames := 0
	var t := 0.0
	var first := -1.0
	var was := {}
	var blows := 0
	while t < 60.0 and not h.dead():
		bot.tick(1.0 / 60.0)
		await process_frame
		t += 1.0 / 60.0
		var now := 0
		for v in main.vampires:
			var hits: bool = v.state in [v.ATTACK, v.BITE]
			if hits:
				now += 1
				if not was.get(v, false):
					blows += 1
					who[v] = true
					first = t if first < 0.0 else first
			was[v] = hits
		most = maxi(most, now)
		if t > 5.0:
			frames += 1
			for i in 4:
				for j in range(i + 1, 4):
					near = minf(near, main.vampires[i].global_position.distance_to(main.vampires[j].global_position))
			ringed += 1 if main.vampires.filter(func(v): return v.global_position.distance_to(h.global_position) < 4.5).size() >= 3 else 0
	ok(h.dead(), "four of them kill a man who only stands there, in %.0f s; the first blow after %.1f s" % [t, first])
	ok(most == 1 and who.size() >= 2, "never more than %d strikes at a time; %d blows by %d of them" % [most, blows, who.size()])
	ok(near > 0.45, "no two stand in each other (nearest %.2f m)" % near)
	ok(ringed > frames * 0.6, "the others keep round him (%d%% of the time three within 4.5 m)" % (100 * ringed / maxi(frames, 1)))
	await wait(1.4)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_SPACE
	e.keycode = KEY_SPACE
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.2)
	ok(not h.dead() and h.health == h.HEALTH and main.vampires.filter(func(v): return v.alive()).size() == 4, "any press after his death: whole again, and all four with him")
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	# and played: one, then three, then four
	for n in 3:
		var won := 0
		var said := ""
		for s in 3:
			seed(20 + s)
			h.revive()
			main.begin("fight", n)
			ashes = 0
			bot = Bot.new(main)
			bot.heals = true
			t = 0.0
			while t < 75.0 and not h.dead() and main.vampires.any(func(v): return v.alive()):
				bot.tick(1.0 / 60.0)
				await process_frame
				t += 1.0 / 60.0
			var yes: bool = not h.dead() and t < 75.0
			won += 1 if yes else 0
			said += "%s%s in %.0f s, %.0f left" % ["; " if s else "", "won" if yes else "lost", t, maxf(h.health, 0.0)]
		ok(won >= (1 if n == 2 else 2), "%d against him, played three times: %s" % [main.WAVES[n], said])
	main.begin("dummies")
	await wait(0.5)
	ok(main.dummies.all(func(d): return d.visible) and main.vampires.all(func(v): return not v.model.visible), "Pause leads to the practice dummies too, and they are alone there")
