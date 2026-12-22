extends SceneTree
## Measures what was really built against scripts/world_scale.gd, and frames the hero as the game does.
##   godot --headless --path game -s res://tests/scale_checks.gd
## (the parked cars are only measured with a real renderer: xvfb-run godot --rendering-driver opengl3 ...)
## Exits 1 if anything is off.

const Characters = preload("res://scripts/characters.gd")
const WS = preload("res://scripts/world_scale.gd")
const HeroAnim = preload("res://scripts/hero_anim.gd")

var bad := 0


func _initialize() -> void:
	_run()


func check(what: String, got: float, lo: float, hi: float, unit := "m") -> void:
	var ok := got >= lo - 0.0005 and got <= hi + 0.0005
	if not ok:
		bad += 1
	print("%s  %-44s %8.3f %s   (wanted %.3f to %.3f)" % ["ok  " if ok else "FAIL", what, got, unit, lo, hi])


func near(what: String, got: float, want: float, tol: float) -> void:
	check(what, got, want - tol, want + tol)


## Every vertex of a skinned mesh in its present pose, in world space.
func skinned(mi: MeshInstance3D) -> PackedVector3Array:
	var sk: Skeleton3D = mi.get_parent()
	var pose: Array[Transform3D] = []
	for i in mi.skin.get_bind_count():
		var bone := mi.skin.get_bind_bone(i) if mi.skin.get_bind_bone(i) >= 0 else sk.find_bone(mi.skin.get_bind_name(i))
		pose.append(sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(i))
	var out := PackedVector3Array()
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		for i in v.size():
			var p := Vector3.ZERO
			for k in 4:
				if w[i * 4 + k] > 0.0:
					p += (pose[b[i * 4 + k]] * v[i]) * w[i * 4 + k]
			out.append(sk.global_transform * p)
	return out


func box(v: PackedVector3Array) -> AABB:
	var b := AABB(v[0], Vector3.ZERO)
	for p in v:
		b = b.expand(p)
	return b


## The hero's place in a 16:9 frame at the present camera: x0, x1, top (shares of the frame).
func frame(m: Node, v: PackedVector3Array) -> Vector3:
	var t: Transform3D = m.cam.global_transform.affine_inverse()
	var h := tan(deg_to_rad(m.cam.fov) * 0.5)
	var x0 := 9.0
	var x1 := -9.0
	var top := -9.0
	for p in v:
		var q := t * p
		var x := q.x / -q.z / (h * 16.0 / 9.0)
		x0 = minf(x0, x)
		x1 = maxf(x1, x)
		top = maxf(top, q.y / -q.z / h)
	return Vector3(x0 * 0.5 + 0.5, x1 * 0.5 + 0.5, 0.5 - top * 0.5)


func ray(from: Vector3, to: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var r := root.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.distance_to(from) if r.has("position") else -1.0


func _run() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	await physics_frame
	var st = m.street
	print("\n-- people")
	m._play()
	m.hero.set_process(false)
	m.set_process(false)
	m.hero.anim.update(0.0, 0.0)
	await process_frame
	var mesh: MeshInstance3D = m.hero.model.get_node("Skeleton3D/Mesh")
	var hero := skinned(mesh)
	near("hero, soles to hair, standing", box(hero).size.y, WS.HERO_H, 0.03)
	near("hero's soles on the ground", box(hero).position.y - m.hero.global_position.y, 0.0, 0.04)
	for f in m.folk:
		var vb := box(skinned(f.node.get_node("Skeleton3D/Mesh")))
		var c: Dictionary = Characters.ALL[f.node.get_parent().who]
		near(f.kind + " (%s), as built" % f.node.get_parent().who, f.node.get_node("Skeleton3D/Mesh").mesh.get_aabb().size.y, f.height, 0.03)
		var stands: float = f.height - c.get("stoop", 0.0) # hunched ones are that much lower on their feet
		check(f.kind + ", standing", vb.size.y, stands - 0.09, stands + 0.03)
		near(f.kind + "'s soles on the ground", vb.position.y - st.ground_y(f.node.global_position.x, f.node.global_position.z), 0.0, 0.03)

	for v in m.vampires.slice(0, 2): # a driver and a waitress, kicked down: they lie on the street, not in it
		var deepest := 0.0
		for t in [0.5, 0.75, 0.95, 1.2, 1.5, 1.8]:
			v.state = v.KNOCKED
			v._t = t
			v._pose(0.0)
			await process_frame
			deepest = minf(deepest, box(skinned(v.mesh)).position.y - st.ground_y(v.global_position.x, v.global_position.z))
		v.reset()
		check("%s kicked down, deepest in the ground" % v.who, deepest, -0.07, 0.03)

	print("\n-- the frame (16:9)")
	m.cam.view = 1
	m.cam.snap_behind(m.hero.heading)
	var pose := [["standing", 0.0, WS.HERO_SHARE_MIN, WS.HERO_SHARE_MAX], ["walking, widest", HeroAnim.WALK, WS.HERO_SHARE_MIN, WS.HERO_SHARE_MAX + 0.02], ["running, widest", HeroAnim.RUN, WS.HERO_SHARE_MIN, WS.HERO_SHARE_MAX + 0.02]]
	for p in pose:
		var widest := 0.0
		var hair := 0.0
		var at := 0.0
		for i in 8:
			m.hero.anim.clock = i / 8.0
			m.hero.anim.update(0.0, p[1])
			await process_frame
			var f := frame(m, skinned(mesh))
			widest = maxf(widest, f.y - f.x)
			hair += f.z / 8.0
			at += (f.x + f.y) / 16.0
			if p[1] == 0.0:
				hair = f.z
				at = (f.x + f.y) * 0.5
				break
		check("hero's share of the width, " + p[0], widest * 100.0, p[2] * 100.0, p[3] * 100.0, "%")
		check("hair top, down the frame", hair * 100.0, 26.0, 36.0, "%")
		if p[1] == 0.0:
			check("he stands left of the middle, at", at * 100.0, 34.0, 44.0, "%")
	m.hero.anim.update(0.0, 0.0)
	near("lens, vertical degrees", m.cam.fov, WS.LENS, 0.01)

	print("\n-- buildings and street")
	var lo := 99.0
	var hi := 0.0
	for d in st.fac.doors:
		lo = minf(lo, d.h)
		hi = maxf(hi, d.h)
	check("doors (%d), lowest" % st.fac.doors.size(), lo, WS.DOOR_H - 0.01, WS.DOOR_H + 0.01)
	check("doors, highest", hi, WS.DOOR_H - 0.01, WS.DOOR_H + 0.01)
	for z in [70.0, 36.0, 12.0, -45.0, -80.0]:
		near("street, wall to wall at z %d" % z, ray(Vector3(0, 6, z), Vector3(40, 6, z)) + ray(Vector3(0, 6, z), Vector3(-40, 6, z)), WS.STREET_W, 0.3)
	check("fewest storeys", st.measured.storeys.min(), WS.STOREYS_MIN, WS.STOREYS_MAX, "")
	check("most storeys", st.measured.storeys.max(), WS.STOREYS_MIN, WS.STOREYS_MAX, "")
	var solid := box((st.get_node("Buildings").mesh as ArrayMesh).get_faces()) if st.has_node("Buildings") else AABB()
	if solid.size.y > 0.0:
		check("highest cornice", solid.end.y, WS.wall_height(WS.STOREYS_MAX) - 4.0, WS.wall_height(WS.STOREYS_MAX) + 4.0)
	check("lowest tower", st.measured.towers.min(), WS.TOWER_MIN, WS.TOWER_MAX)
	check("highest tower", st.measured.towers.max(), WS.TOWER_MIN, WS.TOWER_MAX)
	near("street lamps, head height", st.measured.lamps.max(), WS.LAMP_H, 0.6)
	check("under the signals", st.measured.signals.min(), 5.0, 6.2)
	check("trees, lowest", st.measured.trees.min(), WS.TREE_MIN, WS.TREE_MAX)
	check("trees, highest", st.measured.trees.max(), WS.TREE_MIN, WS.TREE_MAX)
	near("hydrant", st.measured.props.hydrant, WS.HYDRANT_H, 0.03)
	near("mailbox", st.measured.props.mailbox, WS.MAILBOX_H, 0.03)

	print("\n-- vehicles (length, width, height)")
	var drawn := DisplayServer.get_name() != "headless"
	if not drawn:
		print("--    sedan and pickup: skipped, headless keeps no instance sizes")
	for q in [["sedan", WS.SEDAN, "sedan70"], ["pickup", WS.PICKUP, "pickup70"]]:
		for c in st.find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = c.multimesh
			if drawn and mm.mesh != null and mm.mesh.resource_path.contains(q[2]):
				var s: Vector3 = (mm.get_instance_transform(0).basis.get_scale() if mm.instance_count > 0 else Vector3.ONE) * mm.mesh.get_aabb().size
				near(q[0] + " length", maxf(s.x, s.z), q[1].x, 0.06)
				near(q[0] + " width", minf(s.x, s.z), q[1].y, 0.25)
				near(q[0] + " height", s.y, q[1].z, 0.08)
				break
	for q in [["bus", WS.CITY_BUS], ["box_truck", WS.BOX_TRUCK]]: # (what stops him: from ray to ray)
		var c: Vector3 = st.measured.vehicles[q[0]][0]
		var long := 0.0
		var wide := 0.0
		for y in [0.6, 1.2]:
			var at: Vector3 = c + Vector3.UP * y
			long = maxf(long, 40.0 - ray(at + Vector3.BACK * 20.0, at) - ray(at + Vector3.FORWARD * 20.0, at))
			wide = maxf(wide, 6.0 - ray(at + Vector3.RIGHT * 3.0, at) - ray(at + Vector3.LEFT * 3.0, at))
		near(q[0] + " length", long, q[1].x, 0.02)
		near(q[0] + " width", wide, q[1].y, 0.02)
		near(q[0] + " height, up to its roof", 8.0 - ray(c + Vector3.UP * 8.0, c), q[1].z, 0.1)

	print("\n-- walking about")
	if drawn:
		print("--    left to the headless run")
	else:
		await _feet(m)
		await _bounds(m)
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d CHECKS FAILED" % bad))
	quit(1 if bad > 0 else 0)


## No sliding: while a boot is down, its sole should stay put on the street.
func _feet(m: Node) -> void:
	var sk: Skeleton3D = m.hero.anim.skel
	var rest := 9.0
	m.hero.anim.clock = 0.0
	for i in 24: # the ankle's height when the boot is flat, walking
		m.hero.place(Vector3(0, 0, 40), PI)
		m.hero.anim.clock = i / 24.0
		m.hero.anim.update(0.0, HeroAnim.WALK)
		rest = minf(rest, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("LeftFoot")).origin).y)
	for g in [["walk", 0.5, false], ["run", 1.0, false], ["sprint", 1.0, true]]:
		m.hero.place(Vector3(0, 0, 40), PI)
		m.hero.stick = Vector2(0, g[1])
		m.hero.sprint = g[2]
		m.hero.cam_yaw = 0.0
		var last := {}
		var slid := 0.0
		var secs := 0.0
		var spd := 0.0
		for i in 260:
			await physics_frame
			m.hero._process(1.0 / 60.0)
			if i < 70:
				continue
			spd = m.hero.ground_speed
			var down := ""
			var low := 9.0
			for b in ["LeftFoot", "RightFoot"]:
				var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin
				if p.y < low:
					low = p.y
					down = b
			for b in ["LeftFoot", "RightFoot"]:
				var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin
				if last.has(b) and b == down and low < rest + 0.03:
					slid += (Vector2(p.x, p.z) - Vector2(last[b].x, last[b].z)).length()
					secs += 1.0 / 60.0
				last[b] = p
		check("%s at %.2f m/s, planted foot drifts" % [g[0], spd], slid / maxf(secs, 0.01), 0.0, spd * 0.3, "m/s")
		check("  (planted for this share of the time)", secs / (190.0 / 60.0) * 100.0, 15.0, 100.0, "%")
	m.hero.sprint = false


## Sprints him at the edges from all over the street: he must stay on it.
func _bounds(m: Node) -> void:
	var worst := Vector2.ZERO
	var out := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for run in 40:
		m.hero.place(Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-90, 85)), 0)
		m.hero.sprint = true
		m.hero.stick = Vector2(0, 1)
		m.hero.cam_yaw = rng.randf() * TAU
		for i in 200:
			await physics_frame
			m.hero._process(1.0 / 60.0)
			if i % 60 == 59:
				m.hero.cam_yaw += rng.randf_range(-0.8, 0.8)
		var p: Vector3 = m.hero.global_position
		var in_main := absf(p.x) < WS.STREET_HALF + 0.05 and p.z > -100.5 and p.z < 94.5
		var in_cross := absf(p.z + 14.0) < WS.STREET_HALF + 0.05 and absf(p.x) < 27.5
		worst = Vector2(maxf(worst.x, absf(p.x)), maxf(worst.y, absf(p.z)))
		if not (in_main or in_cross):
			out += 1
			print("  got out at ", p)
	check("times he got out of the street in 40 sprints", out, 0, 0, "")
	print("      farthest: x ", snappedf(worst.x, 0.1), "  z ", snappedf(worst.y, 0.1))
