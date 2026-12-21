extends SceneTree
## Bakes the task-1 stand-in characters out of the earlier game (Daywalker, same owner) into small,
## clean scenes: one skinned mesh each, only the clips we play, no scripts, textures at phone size.
##
##   godot --headless --path <daywalker copy>/game -s <abs path>/bake_characters.gd -- --out=<abs dir>
##
## Hero: Sol's body, head and hands with the trench coat cut off at the hip into a jacket (its skirt
## bones are gone; the hem follows hips and thighs), no sword. Vampires: the idle clip with the arms
## re-posed to hang (the old clip held an invisible sword).

const SOL := "res://assets/characters/sol/sol_modular.scn"
const HEM := 0.80 # m above the ground (rest pose): where the coat is cut into a jacket
const BONES := 24 # the humanoid bones; the rest of Sol's skeleton is coat skirt
const HERO_CLIPS := ["idle", "walk", "run", "sprint"]

var out := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	bake_hero()
	bake_enemy("res://assets/characters/vampire/vampire_anim.scn", "vampire", 11000)
	quit()


# ------------------------------------------------------------------ mesh helpers
## Fewer triangles through the engine's own LOD generator: the first level at or under `target`.
func thin(arr: Array, target: int) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	var best: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in im.get_surface_lod_count(0):
		var ix := im.get_surface_lod_indices(0, i)
		if best.size() / 3 > target and ix.size() / 3 > target * 0.45:
			best = ix
	arr = im.get_surface_arrays(0) # making the levels adds vertices
	arr[Mesh.ARRAY_INDEX] = best
	return compact(arr)


## Drops unused vertices.
func compact(arr: Array) -> Array:
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var map := PackedInt32Array()
	map.resize(n)
	map.fill(-1)
	var used := PackedInt32Array()
	var nix := PackedInt32Array()
	for i in ix:
		if map[i] < 0:
			map[i] = used.size()
			used.append(i)
		nix.append(map[i])
	var res := []
	res.resize(Mesh.ARRAY_MAX)
	for s in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if arr[s] == null:
			continue
		var src = arr[s]
		var per: int = src.size() / n
		var dst = src.duplicate()
		dst.resize(used.size() * per)
		for i in used.size():
			for k in per:
				dst[i * per + k] = src[used[i] * per + k]
		res[s] = dst
	res[Mesh.ARRAY_INDEX] = nix
	return res


## Cuts everything below y = `y0` off (straight hem: crossing triangles are clipped), leaving the
## sleeves (|x| beyond `sleeve`) alone. Returns unindexed-then-indexed arrays.
func clip_below(arr: Array, y0: float, sleeve: float) -> Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nix := PackedInt32Array()
	var cache := {}
	for t in range(0, ix.size(), 3):
		var tri := [ix[t], ix[t + 1], ix[t + 2]]
		var keep := 0
		var on_sleeve := true
		for i in tri:
			if v[i].y >= y0:
				keep += 1
			if absf(v[i].x) < sleeve:
				on_sleeve = false
		if on_sleeve or keep == 3:
			nix.append_array(tri)
		elif keep > 0:
			var poly := []
			for k in 3:
				var a: int = tri[k]
				var b: int = tri[(k + 1) % 3]
				var ina := v[a].y >= y0
				if ina:
					poly.append(a)
				if ina != (v[b].y >= y0):
					var key := Vector2i(mini(a, b), maxi(a, b))
					if not cache.has(key):
						cache[key] = _split(arr, a, b, (y0 - v[a].y) / (v[b].y - v[a].y))
						v = arr[Mesh.ARRAY_VERTEX]
					poly.append(cache[key])
			for k in range(1, poly.size() - 1):
				nix.append_array([poly[0], poly[k], poly[k + 1]])
	arr[Mesh.ARRAY_INDEX] = nix
	return arr


func _split(arr: Array, a: int, b: int, f: float) -> int:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var t: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
	var u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var id := v.size()
	v.append(v[a].lerp(v[b], f))
	n.append(n[a].lerp(n[b], f).normalized())
	u.append(u[a].lerp(u[b], f))
	var src := a if f < 0.5 else b
	for k in 4:
		t.append(t[src * 4 + k])
		bo.append(bo[src * 4 + k])
		w.append(w[src * 4 + k])
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TANGENT] = t
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = w
	return id


## Rewrites the per-vertex bone slots (which index the mesh's skin) to skeleton bone ids, folds the
## coat skirt bones into hips + the near thigh, and applies the bind poses so one identity-ordered
## skin serves every surface.
func rebind(arr: Array, mi: MeshInstance3D, sk: Skeleton3D) -> Array:
	var skin := mi.skin
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var hips := sk.find_bone("Hips")
	var lu := sk.find_bone("LeftUpLeg")
	var ru := sk.find_bone("RightUpLeg")
	var slot := PackedInt32Array()
	for i in skin.get_bind_count():
		var nm := skin.get_bind_name(i)
		slot.append(sk.find_bone(nm) if nm != &"" else skin.get_bind_bone(i))
	for i in v.size():
		var acc := {}
		for k in 4:
			var ww := w[i * 4 + k]
			if ww <= 0.0:
				continue
			var b := slot[bo[i * 4 + k]]
			if b >= BONES:
				var leg := 0.55 * smoothstep(1.02, 0.80, v[i].y)
				var side := smoothstep(-0.07, 0.07, v[i].x)
				acc[hips] = acc.get(hips, 0.0) + ww * (1.0 - leg)
				acc[lu] = acc.get(lu, 0.0) + ww * leg * side
				acc[ru] = acc.get(ru, 0.0) + ww * leg * (1.0 - side)
			else:
				acc[b] = acc.get(b, 0.0) + ww
		var keys := acc.keys()
		keys.sort_custom(func(x, y): return acc[x] > acc[y])
		var sum := 0.0
		for k in 4:
			sum += acc[keys[k]] if k < keys.size() else 0.0
		for k in 4:
			bo[i * 4 + k] = keys[k] if k < keys.size() else 0
			w[i * 4 + k] = acc[keys[k]] / sum if k < keys.size() else 0.0
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = w
	return arr


## A rigid part (a hand on a BoneAttachment3D) baked into skeleton space, all weight on `bone`.
func rigid(mi: MeshInstance3D, sk: Skeleton3D, bone: int) -> Array:
	var arr := mi.mesh.surface_get_arrays(0)
	var xf := Transform3D()
	var n: Node = mi
	while n != sk:
		if n is BoneAttachment3D:
			xf = sk.get_bone_global_rest(bone) * xf
		else:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var t: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
	var bo := PackedInt32Array()
	var w := PackedFloat32Array()
	for i in v.size():
		v[i] = xf * v[i]
		nn[i] = (xf.basis * nn[i]).normalized()
		var tg := (xf.basis * Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])).normalized()
		t[i * 4] = tg.x
		t[i * 4 + 1] = tg.y
		t[i * 4 + 2] = tg.z
		bo.append_array([bone, 0, 0, 0])
		w.append_array([1.0, 0.0, 0.0, 0.0])
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TANGENT] = t
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = w
	return arr


func clean_skeleton(sk: Skeleton3D, count: int) -> Skeleton3D:
	var s := Skeleton3D.new()
	s.name = "Skeleton3D"
	for i in count:
		s.add_bone(sk.get_bone_name(i))
	for i in count:
		s.set_bone_parent(i, sk.get_bone_parent(i))
		s.set_bone_rest(i, sk.get_bone_rest(i))
	s.reset_bone_poses()
	return s


## The bind poses of `mi`'s skin (or the inverse rests), one per skeleton bone in order.
func make_skin(sk: Skeleton3D, count: int, mi: MeshInstance3D) -> Skin:
	var inv := []
	for i in count:
		inv.append(sk.get_bone_global_rest(i).affine_inverse())
	if mi != null and mi.skin != null:
		for i in mi.skin.get_bind_count():
			var nm := mi.skin.get_bind_name(i)
			var b := sk.find_bone(nm) if nm != &"" else mi.skin.get_bind_bone(i)
			if b >= 0 and b < count:
				inv[b] = mi.skin.get_bind_pose(i)
	var s := Skin.new()
	for i in count:
		s.add_bind(i, inv[i])
	return s


func save_tex(m: Material, name: String, size: int) -> void:
	var sm := m as BaseMaterial3D
	var orm = sm.get("orm_texture") if m is ORMMaterial3D else sm.roughness_texture
	for p in [["albedo", sm.albedo_texture, size], ["normal", sm.normal_texture, size], ["orm", orm, size / 2]]:
		if p[1] == null:
			print("no ", p[0], " for ", name)
			continue
		var im: Image = (p[1] as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGB8)
		var s: int = p[2]
		im.resize(s, s * im.get_height() / im.get_width(), Image.INTERPOLATE_LANCZOS)
		im.save_jpg(out.path_join("%s_%s.jpg" % [name, p[0]]), 0.9)
	print(name, " rough ", sm.roughness, " metal ", sm.metallic, " albedo ", sm.albedo_color)


func save_scene(root_node: Node3D, name: String) -> void:
	for n in root_node.find_children("*", "", true, false):
		n.owner = root_node
	var ps := PackedScene.new()
	ps.pack(root_node)
	print(name, " saved ", ResourceSaver.save(ps, out.path_join(name + ".scn"), ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES))


# ------------------------------------------------------------------ hero
func bake_hero() -> void:
	var s: Node3D = load(SOL).instantiate()
	var sk: Skeleton3D = s.get_node("Skeleton3D")
	var nsk := clean_skeleton(sk, BONES)
	var mesh := ArrayMesh.new()
	var parts := [["body", sk.get_node("Body"), 8000], ["jacket", sk.get_node("Coat"), 11000], ["head", sk.get_node("HeadMesh"), 12000]]
	for p in parts:
		var mi: MeshInstance3D = p[1]
		var arr := mi.mesh.surface_get_arrays(0)
		if p[0] == "jacket":
			arr = clip_below(arr, HEM, 0.36)
		arr = rebind(arr, mi, sk)
		arr = thin(arr, p[2])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_name(mesh.get_surface_count() - 1, p[0])
		save_tex(mi.mesh.surface_get_material(0), "hero_" + p[0], 1024)
		print(p[0], " tris ", (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	var hr: MeshInstance3D = sk.get_node("HandR/HandMeshOpen")
	var hl: MeshInstance3D = sk.get_node("HandL/HandMesh")
	save_tex(hr.mesh.surface_get_material(0), "hero_hand", 512)
	var a := thin(rigid(hr, sk, sk.find_bone("RightHand")), 1300)
	var b := thin(rigid(hl, sk, sk.find_bone("LeftHand")), 1300)
	var off := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var bix: PackedInt32Array = b[Mesh.ARRAY_INDEX]
	for i in bix.size():
		bix[i] += off
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		a[slot].append_array(b[slot])
	a[Mesh.ARRAY_INDEX].append_array(bix)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.surface_set_name(3, "hand")
	var r := Node3D.new()
	r.name = "Hero"
	r.add_child(nsk)
	var m := MeshInstance3D.new()
	m.name = "Mesh"
	m.mesh = mesh
	m.skin = make_skin(sk, BONES, sk.get_node("Body"))
	nsk.add_child(m)
	m.skeleton = NodePath("..")
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	var src: AnimationPlayer = s.get_node("AnimationPlayer")
	for c in HERO_CLIPS:
		var an: Animation = src.get_animation(c).duplicate(true)
		empty_arms(an, nsk, {"idle": [0.0, 0.2, 0.0, 0.0], "walk": [0.36, 0.16, 0.26, -0.02], "run": [0.62, 1.15, 0.35, -0.12], "sprint": [0.85, 1.35, 0.3, -0.1]}[c])
		lib.add_animation(c, an)
	ap.add_animation_library("", lib)
	r.add_child(ap)
	save_scene(r, "hero")


## A bone's pose in skeleton space from the local poses. (Skeleton3D.get_bone_global_pose() keeps handing
## back the first answer while the skeleton is outside the tree.)
func fk(sk: Skeleton3D, b: int) -> Transform3D:
	var t := sk.get_bone_pose(b)
	b = sk.get_bone_parent(b)
	while b >= 0:
		t = sk.get_bone_pose(b) * t
		b = sk.get_bone_parent(b)
	return t


func pose_from(an: Animation, sk: Skeleton3D, t: float) -> void:
	t = fposmod(t, an.length)
	for i in an.get_track_count():
		var b := sk.find_bone(String(an.track_get_path(i).get_concatenated_subnames()))
		if b >= 0 and an.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(b, an.rotation_track_interpolate(i, t))


## The old clips carry a sword and hold the arms wide. Here both arms are posed afresh: they hang by his
## sides and each swings with the opposite thigh. `a` = [swing (radians each way), elbow bend, extra
## bend at the front of the swing, middle of the swing].
func empty_arms(an: Animation, sk: Skeleton3D, a: Array) -> void:
	var steps := int(round(an.length * 30.0))
	var thigh := {"Left": [], "Right": []}
	for f in steps + 1:
		pose_from(an, sk, minf(an.length * f / steps, an.length - 0.0001))
		for side in thigh:
			var d := fk(sk, sk.find_bone(side + "Leg")).origin - fk(sk, sk.find_bone(side + "UpLeg")).origin
			thigh[side].append(atan2(d.z, -d.y))
	var lo := {}
	var hi := {}
	for side in thigh:
		lo[side] = thigh[side].min()
		hi[side] = thigh[side].max()
	var keys := {}
	for f in steps + 1:
		pose_from(an, sk, minf(an.length * f / steps, an.length - 0.0001))
		for side in ["Left", "Right"]:
			var sg := 1.0 if side == "Left" else -1.0
			var o := "Right" if side == "Left" else "Left"
			var k := 0.0 # -1 back .. 1 front, smoothed over a few frames
			for j in range(-3, 4):
				k += (thigh[o][posmod(f + j, steps)] - lo[o]) / maxf(hi[o] - lo[o], 0.01) * 2.0 - 1.0
			k /= 7.0
			var sw: float = a[3] + a[0] * k
			var bend: float = sw + a[1] + a[2] * (k * 0.5 + 0.5)
			var up := Vector3(0.27 * sg, -cos(sw), sin(sw)).normalized()
			var fore := Vector3((0.07 - 0.16 * sin(maxf(bend, 0.0))) * sg, -cos(bend), sin(bend)).normalized()
			var sh := sk.find_bone(side + "Shoulder")
			sk.set_bone_pose_rotation(sh, sk.get_bone_rest(sh).basis.get_rotation_quaternion())
			var parent := fk(sk, sh).basis.orthonormalized()
			var turn := Basis()
			for q in [["Arm", "ForeArm", up], ["ForeArm", "Hand", fore], ["Hand", "", fore]]:
				var b := sk.find_bone(side + q[0])
				var rest := sk.get_bone_global_rest(b).basis.orthonormalized()
				if q[1] != "":
					var dir: Vector3 = (sk.get_bone_global_rest(sk.find_bone(side + q[1])).origin - sk.get_bone_global_rest(b).origin).normalized()
					turn = Basis(Quaternion(dir, q[2]))
				var g := (turn * rest).orthonormalized()
				keys.get_or_add(side + q[0], []).append((parent.inverse() * g).get_rotation_quaternion())
				parent = g
			keys.get_or_add(side + "Shoulder", []).append(sk.get_bone_pose_rotation(sh))
	for n in keys:
		var tr := an.find_track(NodePath("Skeleton3D:" + n), Animation.TYPE_ROTATION_3D)
		for k in range(an.track_get_key_count(tr) - 1, -1, -1):
			an.track_remove_key(tr, k)
		for f in steps + 1:
			an.rotation_track_insert_key(tr, an.length * f / steps, keys[n][f])


# ------------------------------------------------------------------ the vampires
const UP := Vector3(0.16, -1.0, 0.05)
const FORE := Vector3(0.06, -1.0, 0.2)
const HAND := Vector3(0.02, -1.0, 0.28)


func bake_enemy(path: String, name: String, tris: int) -> void:
	var s: Node3D = load(path).instantiate()
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = sk.find_children("*", "MeshInstance3D", true, false)[0]
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	var arr := thin(rebind(mi.mesh.surface_get_arrays(0), mi, sk), tris)
	print(name, " tris ", (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_name(0, "body")
	save_tex(mi.mesh.surface_get_material(0), name, 1024)
	var n := sk.get_bone_count()
	var nsk := clean_skeleton(sk, n)
	# the idle, re-posed: legs and trunk from the clip, arms aimed to hang
	var idle := ap.get_animation("idle")
	var o := Animation.new()
	o.length = idle.length
	o.loop_mode = Animation.LOOP_LINEAR
	var rt := []
	for i in n:
		var t := o.add_track(Animation.TYPE_ROTATION_3D)
		o.track_set_path(t, NodePath("Skeleton3D:" + sk.get_bone_name(i)))
		rt.append(t)
	var pt := o.add_track(Animation.TYPE_POSITION_3D)
	o.track_set_path(pt, NodePath("Skeleton3D:Hips"))
	var steps := 24
	for f in steps + 1:
		var time := idle.length * f / steps
		nsk.reset_bone_poses()
		for t in idle.get_track_count():
			var b := nsk.find_bone(String(idle.track_get_path(t).get_concatenated_subnames()))
			if b < 0:
				continue
			var tt := fposmod(time, idle.length)
			if idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				nsk.set_bone_pose_rotation(b, idle.rotation_track_interpolate(t, tt))
			elif idle.track_get_type(t) == Animation.TYPE_POSITION_3D and nsk.get_bone_name(b) == "Hips":
				nsk.set_bone_pose_position(b, idle.position_track_interpolate(t, tt))
		var breath := sin(TAU * f / steps) * 0.02
		for side in ["Left", "Right"]:
			var sg := 1.0 if side == "Left" else -1.0
			for p in [["Arm", "ForeArm", UP], ["ForeArm", "Hand", FORE], ["Hand", "", HAND]]:
				var b := nsk.find_bone(side + p[0])
				var axis: Vector3 = nsk.get_bone_rest(nsk.find_bone(side + p[1])).origin.normalized() if p[1] != "" else nsk.get_bone_rest(b).origin.normalized()
				var g := fk(nsk, b).basis.orthonormalized()
				var pg := fk(nsk, nsk.get_bone_parent(b)).basis.orthonormalized()
				var to := (Vector3(p[2].x * sg, p[2].y, p[2].z + breath)).normalized()
				nsk.set_bone_pose_rotation(b, Quaternion((pg.inverse() * Basis(Quaternion(g * axis, to)) * g).orthonormalized()))
		for i in n:
			o.rotation_track_insert_key(rt[i], time, nsk.get_bone_pose_rotation(i))
		o.position_track_insert_key(pt, time, nsk.get_bone_pose_position(nsk.find_bone("Hips")))
	nsk.reset_bone_poses()
	var r := Node3D.new()
	r.name = "Vampire"
	r.add_child(nsk)
	var m := MeshInstance3D.new()
	m.name = "Mesh"
	m.mesh = mesh
	m.skin = make_skin(sk, n, mi)
	nsk.add_child(m)
	m.skeleton = NodePath("..")
	var nap := AnimationPlayer.new()
	nap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", o)
	nap.add_animation_library("", lib)
	r.add_child(nap)
	save_scene(r, name)
