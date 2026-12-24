extends SceneTree
## Checks of the doorman's body and his three moves (his fight is not made yet): godot --headless --path comic --fixed-fps 60 -s res://tests/doorman_checks.gd
const Doorman = preload("res://scripts/doorman.gd")
const Characters = preload("res://scripts/characters.gd")
const Street = preload("res://scripts/street.gd")
const Keeper = preload("res://scripts/door_keeper.gd")
const DT := 1.0 / 60.0
## The moves of his fight, and how many points of his trousers may be through the coat for longer than a tenth of a
## second. Every worst moment of each was looked at from four sides, in ink and with coat, lining and trousers in plain
## colours: up to about 45 it is the edge of a thigh in the slit between two pieces, black on black. In the sweep he
## squats so low that his right thigh fills the slit: more points, and as little to be seen. A leg torn through (the
## stamp, once) was 98 of what were 970 then, for half a second; with his boot in the air it may now be 20.
const MOVES := {"grab": [Keeper.GRAB, 45], "lift": [Keeper.LIFT, 45], "loose": [Keeper.LOOSE, 20], "back": [Keeper.BACK, 45], "sweep": [Keeper.SWEEP, 65], "stamp": [Keeper.STAMP, 20], "knee": [Keeper.KNEE, 20], "pull": [Keeper.PULL, 0], "reel": [Keeper.REEL, 20], "fall": [Keeper.FALL, 25]}
var ok := 0
var bad := 0


func check(what: String, good: bool, more := "") -> void:
	if good:
		ok += 1
	else:
		bad += 1
	print(("ok      " if good else "FAILED  ") + what + ("" if more == "" else "  (" + more + ")"))


func _initialize() -> void:
	_run.call_deferred()


func _ball(he, s: String) -> Vector3:
	return he.model.global_transform * he.anim.bone_at(s + "ToeBase").origin


## Every point of him as he stands now, in the world.
func _skin(he) -> PackedVector3Array:
	var sk: Skeleton3D = he.model.get_node("Skeleton3D")
	var a: Array = he.mesh.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var skin: Skin = he.mesh.skin
	var x := []
	for i in skin.get_bind_count():
		var n: int = sk.find_bone(skin.get_bind_name(i)) if skin.get_bind_name(i) != &"" else skin.get_bind_bone(i)
		x.append(he.model.global_transform * sk.get_bone_global_pose(n) * skin.get_bind_pose(i))
	var out := PackedVector3Array()
	var each := b.size() / v.size()
	for i in v.size():
		var p := Vector3.ZERO
		for k in each:
			if w[i * each + k] > 0.0:
				p += (x[b[i * each + k]] * v[i]) * w[i * each + k]
		out.append(p)
	return out


func _low(p: PackedVector3Array) -> float:
	var y := INF
	for q in p:
		y = minf(y, q.y)
	return y


## The most any edge of the mesh is longer than at rest: [how many times, share of edges beyond twice their length].
func _stretch(he, now: PackedVector3Array) -> Array:
	var a: Array = he.mesh.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var most := 0.0
	var many := 0
	for i in range(0, ix.size(), 3):
		for k in 3:
			var p := ix[i + k]
			var q := ix[i + (k + 1) % 3]
			var l := v[p].distance_to(v[q])
			var more := now[p].distance_to(now[q]) - l
			most = maxf(most, more)
			if more > l and more > 0.01:
				many += 1
	return [most, float(many) / ix.size()]


var _cloth := [] # what of him is coat (corners of its faces), and what is trousers: [point, side]


func _sort_cloth(he) -> void:
	var sk: Skeleton3D = he.model.get_node("Skeleton3D")
	var a: Array = he.mesh.mesh.surface_get_arrays(0)
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var each := b.size() / n
	var leg := PackedFloat32Array()
	var coat := PackedFloat32Array()
	var side := PackedInt32Array()
	leg.resize(n)
	coat.resize(n)
	side.resize(n)
	for i in n:
		for k in each:
			var u := w[i * each + k]
			if u <= 0.0:
				continue
			var c := b[i * each + k]
			var bone: String = he.mesh.skin.get_bind_name(c) if he.mesh.skin.get_bind_name(c) != &"" else sk.get_bone_name(he.mesh.skin.get_bind_bone(c))
			if bone.ends_with("UpLeg") or bone.ends_with("Leg"):
				leg[i] += u
				side[i] = 1 if bone.begins_with("Left") else -1
			elif bone.begins_with("Coat") or bone.begins_with("Spine"):
				coat[i] += u
	var coats := PackedInt32Array()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var on := 0.0
		var not_ := 0.0
		for k in 3:
			on += coat[ix[i + k]]
			not_ += leg[ix[i + k]]
		if on > 0.1 and not_ == 0.0:
			coats.append_array([ix[i], ix[i + 1], ix[i + 2]])
	var legs := []
	for i in n:
		if leg[i] > 0.3:
			legs.append([i, side[i]])
	_cloth = [coats, legs, a[Mesh.ARRAY_VERTEX]]


## Points of his trousers that have come out through the coat, left and right: between the bone in his leg and such a
## point lies the cloth of the coat.
func _through(he, now: PackedVector3Array) -> Array:
	var c: PackedInt32Array = _cloth[0]
	var cells := {} # which faces of the coat are where, in boxes of 8 cm
	for i in range(0, c.size(), 3):
		var lo := (now[c[i]].min(now[c[i + 1]]).min(now[c[i + 2]]) / 0.08).floor()
		var hi := (now[c[i]].max(now[c[i + 1]]).max(now[c[i + 2]]) / 0.08).floor()
		for u in range(int(lo.x), int(hi.x) + 1):
			for v in range(int(lo.y), int(hi.y) + 1):
				for w in range(int(lo.z), int(hi.z) + 1):
					cells.get_or_add(Vector3i(u, v, w), []).append(i)
	var out := [0, 0, Vector3.ZERO]
	for l in _cloth[1]:
		var s := "Left" if l[1] > 0 else "Right"
		var x: Transform3D = he.model.global_transform
		var p := now[l[0]]
		var hip: Vector3 = x * he.anim.bone_at(s + "UpLeg").origin
		var knee: Vector3 = x * he.anim.bone_at(s + "Leg").origin
		var foot: Vector3 = x * he.anim.bone_at(s + "Foot").origin
		var on := Geometry3D.get_closest_point_to_segment(p, hip, knee)
		var on2 := Geometry3D.get_closest_point_to_segment(p, knee, foot)
		if p.distance_to(on2) < p.distance_to(on):
			on = on2
		if _crosses(now, c, cells, on, p):
			out[0 if l[1] > 0 else 1] += 1
			out[2] = _cloth[2][l[0]]
	return out


func _crosses(now: PackedVector3Array, c: PackedInt32Array, cells: Dictionary, a: Vector3, b: Vector3) -> bool:
	var lo := (a.min(b) / 0.08).floor()
	var hi := (a.max(b) / 0.08).floor()
	for u in range(int(lo.x), int(hi.x) + 1):
		for v in range(int(lo.y), int(hi.y) + 1):
			for w in range(int(lo.z), int(hi.z) + 1):
				for i in cells.get(Vector3i(u, v, w), []):
					if Geometry3D.segment_intersects_triangle(a, b, now[c[i]], now[c[i + 1]], now[c[i + 2]]) != null:
						return true
	return false


class Nobody:
	extends Node3D
	class Calm:
		extends RefCounted
		func on() -> bool:
			return false
	var rage := Calm.new()
	var held_by = null
	var state := 0
	func dead() -> bool:
		return false


## The same in the moves of his fight; and in the stamp the coat is open over the leg he lifts.
func _moves(hero: Node3D, was) -> void:
	was.queue_free()
	hero.queue_free()
	var nobody := Nobody.new()
	root.add_child(nobody)
	nobody.global_position = Vector3(-20, 0, 32)
	var he = Keeper.new()
	root.add_child(he)
	he.setup(Vector3(5, 0, 32), -PI / 2)
	he.set_process(false)
	he.hero = nobody
	he.brass = MeshInstance3D.new()
	root.add_child(he.brass)
	_sort_cloth(he)
	for m in MOVES:
		he.place(Vector3(5, 0, 32), -PI / 2)
		for i in 20:
			he._process(DT)
		he._begin(MOVES[m][0], 0.0, 0.15)
		var n := []
		var i := 0
		while he.state == MOVES[m][0] and i < 60 * float(he.anim.clips[he.names[he.state]].len):
			he._process(DT)
			i += 1
			if i % 3 == 0:
				var o := _through(he, _skin(he))
				n.append(o[0] + o[1])
			if MOVES[m][0] == Keeper.STAMP and i == 39:
				var sk: Skeleton3D = he.model.get_node("Skeleton3D")
				var knee: Vector3 = he.anim.bone_at("RightLeg").origin
				var hem := {}
				for c in ["CoatFR2", "CoatFL2"]:
					var b := sk.find_bone(c)
					hem[c] = sk.get_bone_global_pose(b) * Vector3(0, 0.30, 0)
				check("his knee is up and his coat has fallen apart over it", knee.y > 1.1 and hem.CoatFR2.y < knee.y - 0.1 and hem.CoatFL2.y < 0.7, "knee %.2f m, right hem %.2f, left hem %.2f" % [knee.y, hem.CoatFR2.y, hem.CoatFL2.y])
		var lasting := 0
		for k in n.size() - 2:
			lasting = maxi(lasting, mini(n[k], mini(n[k + 1], n[k + 2])))
		check("%s: his coat holds over his trousers" % m, lasting <= MOVES[m][1], "%d points of %d, for a moment %d" % [lasting, _cloth[1].size(), n.max()])


func _run() -> void:
	var hero := Node3D.new()
	root.add_child(hero)
	var he = Doorman.new()
	root.add_child(he)
	he.setup(Vector3(11, 0, 32), -PI / 2)
	he.set_process(false)
	hero.global_position = Vector3(7, 0, 32)
	he.hero = hero
	var sk: Skeleton3D = he.model.get_node("Skeleton3D")
	check("he loads, in ink", he.mesh != null and he.mat != null and he.mat.next_pass != null)
	check("his pictures are there", he.mat.get_shader_parameter("tex") != null and he.mat.get_shader_parameter("face_tex") != null and he.mat.get_shader_parameter("wear") != null)
	var box: AABB = he.mesh.mesh.get_aabb()
	check("he is 2.30 m tall", absf(box.size.y - 2.30) < 0.03, "%.2f" % box.size.y)
	var tris: int = he.mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	check("at most 45 000 triangles", tris <= 45000, str(tris))
	check("one surface: two calls with his line", he.mesh.mesh.get_surface_count() == 1)
	check("no bone too many", sk.get_bone_count() <= 70, str(sk.get_bone_count()))
	var missing := []
	for n in he.anim.JOINTS:
		if he.anim.joint(n) < 0:
			missing.append(n)
	for s in ["Left", "Right"]:
		for f in Doorman.FINGERS:
			for j in 3:
				if sk.find_bone(s + "Hand" + f + str(j + 1)) < 0:
					missing.append(s + f + str(j + 1))
	for c in ["CoatFL1", "CoatFL2", "CoatFR1", "CoatFR2", "CoatBL1", "CoatBL2", "CoatBR1", "CoatBR2"]:
		if sk.find_bone(c) < 0:
			missing.append(c)
	check("he has the bones the others have", missing.is_empty(), str(missing))
	var wide := absf(sk.get_bone_global_rest(sk.find_bone("LeftArm")).origin.x - sk.get_bone_global_rest(sk.find_bone("RightArm")).origin.x)
	var head := 2.30 - sk.get_bone_global_rest(sk.find_bone("Head")).origin.y
	check("a giant, not a man enlarged: his shoulders are three heads wide between the joints", wide / head > 2.8, "%.1f" % (wide / head))

	# ---- on guard
	var was := {"Left": _ball(he, "Left"), "Right": _ball(he, "Right")}
	var slid := 0.0
	var chest := [INF, -INF]
	for i in 460:
		he._process(DT)
		for s in was:
			slid = maxf(slid, (_ball(he, s) - was[s]).length())
		var y: float = he.anim.bone_at("neck").origin.y
		chest = [minf(chest[0], y), maxf(chest[1], y)]
	check("on guard his boots do not move", slid < 0.01, "%.1f mm" % (slid * 1000))
	check("he breathes", chest[1] - chest[0] > 0.01 and chest[1] - chest[0] < 0.08, "%.1f cm" % ((chest[1] - chest[0]) * 100))
	check("he stands on the pavement", absf(_low(_skin(he)) - Street.ground_y(he.global_position.x, he.global_position.z)) < 0.025, "%.3f" % (_low(_skin(he)) - Street.ground_y(he.global_position.x, he.global_position.z)))
	var looks := []
	for z in [28.5, 35.5]:
		hero.global_position = Vector3(7.5, 0, z)
		for i in 150:
			he._process(DT)
		var f: Vector3 = he.model.global_transform.basis * (he.anim.bone_at("Head").basis.get_rotation_quaternion() * sk.get_bone_global_rest(sk.find_bone("Head")).basis.get_rotation_quaternion().inverse() * Vector3.BACK)
		var to: Vector3 = hero.global_position - he.global_position
		looks.append(absf(wrapf(atan2(f.x, f.z) - atan2(to.x, to.z), -PI, PI)))
	check("his head follows the hero to both sides", looks[0] < 0.15 and looks[1] < 0.15, "%.2f %.2f off" % looks)

	# ---- walking
	hero.global_position = Vector3(0, 0, 0)
	he.place(Vector3(11, 0, 24), 0.0)
	he.walk_to(Vector3(11, 0, 34))
	var steps := [0]
	he.stepped.connect(func(_p): steps[0] += 1)
	var last := {}
	var worst := 0.0
	var total := 0.0
	var sinks := 0.0
	var floats := 0.0
	var quick := 0.0
	var pull := [0.0, 0.0]
	var from: Vector3 = he.global_position
	for i in 480:
		he._process(DT)
		quick = maxf(quick, he.speed)
		for s in ["Left", "Right"]:
			var p := _ball(he, s)
			if he._boot[s].on:
				if last.has(s):
					var d: float = ((p - last[s]) * Vector3(1, 0, 1)).length()
					worst = maxf(worst, d)
					total += d
				last[s] = p
			else:
				last.erase(s)
		if i % 6 == 0:
			var now := _skin(he)
			var low := _low(now) - Street.ground_y(he.global_position.x, he.global_position.z)
			sinks = minf(sinks, low)
			floats = maxf(floats, low)
			if i % 24 == 0:
				var q := _stretch(he, now)
				pull = [maxf(pull[0], q[0]), maxf(pull[1], q[1])]
	check("he walks", from.distance_to(he.global_position) > 5.0, "%.1f m in 8 s, at most %.2f m/s, %d steps" % [from.distance_to(he.global_position), quick, steps[0]])
	check("slowly", quick < 1.6)
	check("a boot that stands stays where it stands", worst < 0.004, "at most %.1f mm a frame, %.0f mm in all" % [worst * 1000, total * 1000])
	check("no boot sinks into the ground", sinks > -0.025, "%.1f cm" % (sinks * 100))
	check("and one is always on it", floats < 0.025, "%.1f cm" % (floats * 100))
	check("nothing of him is pulled out of shape", pull[0] < 0.16 and pull[1] < 0.02, "%.0f cm, %.2f%% of the edges" % [pull[0] * 100, pull[1] * 100])
	for i in 400:
		he._process(DT)
	check("he gets there and stands guard", he.state == Doorman.GUARD and he.global_position.distance_to(Vector3(11, he.global_position.y, 34)) < 0.9, "%.2f m off" % he.global_position.distance_to(Vector3(11, he.global_position.y, 34)))
	var apart := maxf(((he._boot.Left.at - he._wants("Left")) * Vector3(1, 0, 1)).length(), ((he._boot.Right.at - he._wants("Right")) * Vector3(1, 0, 1)).length())
	check("with his boots back under him", apart < 0.09, "%.1f cm" % (apart * 100))

	# ---- the reach
	he.place(Vector3(11, 0, 32), -PI / 2)
	for i in 30:
		he._process(DT)
	var done := [false]
	he.reached.connect(func(): done[0] = true)
	he.reach()
	var far := 0.0
	var claws := 0.0
	var broad := 0.0
	worst = 0.0
	last.clear()
	pull = [0.0, 0.0]
	for i in 300:
		he._process(DT)
		var out: Vector3 = he.hand_at() - he.global_position
		far = maxf(far, -out.x)
		claws = maxf(claws, he.open)
		broad = maxf(broad, _ball(he, "Left").distance_to(_ball(he, "Right")))
		for s in ["Left", "Right"]:
			if he._boot[s].on:
				if last.has(s):
					worst = maxf(worst, ((_ball(he, s) - last[s]) * Vector3(1, 0, 1)).length())
				last[s] = _ball(he, s)
			else:
				last.erase(s)
		if i % 24 == 0:
			var q := _stretch(he, _skin(he))
			pull = [maxf(pull[0], q[0]), maxf(pull[1], q[1])]
	check("his hand comes out far ahead of him, claws open", far > 0.7 and claws > 0.95, "%.2f m" % far)
	check("he steps wide", broad > 0.8, "%.2f m" % broad)
	check("no boot slides", worst < 0.004, "%.1f mm a frame" % (worst * 1000))
	check("and nothing is pulled out of shape", pull[0] < 0.16 and pull[1] < 0.02, "%.0f cm, %.2f%% of the edges" % [pull[0] * 100, pull[1] * 100])
	check("then he stands guard again", done[0] and he.state == Doorman.GUARD)

	# ---- his coat over his trousers, through all three moves
	_sort_cloth(he)
	hero.global_position = Vector3(7, 0, 32)
	for m in ["on guard", "walking", "in the reach"]:
		he.place(Vector3(11, 0, 28) if m == "walking" else Vector3(11, 0, 32), 0.0 if m == "walking" else -PI / 2)
		if m == "walking":
			he.walk_to(Vector3(11, 0, 40))
		elif m == "in the reach":
			he.reach()
		var most := [0, 0]
		var where := Vector3.ZERO
		for i in 280:
			he._process(DT)
			if i % 8 == 0:
				var o := _through(he, _skin(he))
				if o[0] + o[1] > most[0] + most[1]:
					where = o[2]
				most = [maxi(most[0], o[0]), maxi(most[1], o[1])]
		check("%s no trousers come through the coat, left" % m, most[0] == 0, "%d points of %d, one lies at %s" % [most[0], _cloth[1].size(), where])
		check("%s no trousers come through the coat, right" % m, most[1] == 0, "%d points" % most[1])
	_moves(hero, he)
	print(ok, " ok, ", bad, " failed")
	quit(1 if bad > 0 else 0)
