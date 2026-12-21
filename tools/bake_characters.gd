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
	var parts := [["body", sk.get_node("Body"), 14000], ["jacket", sk.get_node("Coat"), 11000], ["head", sk.get_node("HeadMesh"), 12000]]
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
	var a := thin(rigid(hr, sk, sk.find_bone("RightHand")), 2500)
	var b := thin(rigid(hl, sk, sk.find_bone("LeftHand")), 2500)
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
		free_right_arm(an, nsk, {"idle": 0.0, "walk": an.length / 6.0, "run": an.length / 2.0, "sprint": an.length / 2.0}[c])
		lib.add_animation(c, an)
	ap.add_animation_library("", lib)
	r.add_child(ap)
	save_scene(r, "hero")


func pose_from(an: Animation, sk: Skeleton3D, t: float) -> void:
	t = fposmod(t, an.length)
	for i in an.get_track_count():
		var b := sk.find_bone(String(an.track_get_path(i).get_concatenated_subnames()))
		if b >= 0 and an.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(b, an.rotation_track_interpolate(i, t))


## The old clips hold a sword in the right hand. Here the right arm becomes the left arm's mirror image,
## `shift` seconds (half a step cycle) later: an empty arm that swings opposite the other one.
func free_right_arm(an: Animation, sk: Skeleton3D, shift: float) -> void:
	var names := ["Shoulder", "Arm", "ForeArm", "Hand"]
	var chest := sk.find_bone("Spine")
	var mir := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
	var steps := int(round(an.length * 30.0))
	var keys := [[], [], [], []]
	var left := [[], [], [], []]
	var crest := sk.get_bone_global_rest(chest).basis.orthonormalized()
	for f in steps + 1:
		var t := an.length * f / steps
		pose_from(an, sk, t + shift)
		tuck_arm(sk, chest, crest)
		var fi := facing(sk, chest, crest).inverse()
		var turns := []
		for n in names:
			var l := sk.find_bone("Left" + n)
			turns.append(fi * sk.get_bone_global_pose(l).basis.orthonormalized() * sk.get_bone_global_rest(l).basis.orthonormalized().inverse())
		pose_from(an, sk, t)
		tuck_arm(sk, chest, crest)
		for i in 4:
			left[i].append(sk.get_bone_pose_rotation(sk.find_bone("Left" + names[i])))
		var parent := sk.get_bone_global_pose(chest).basis.orthonormalized()
		var turn := facing(sk, chest, crest)
		for i in 4:
			var r := sk.find_bone("Right" + names[i])
			var g: Basis = (turn * (mir * turns[i] * mir) * sk.get_bone_global_rest(r).basis.orthonormalized()).orthonormalized()
			keys[i].append((parent.inverse() * g).get_rotation_quaternion())
			parent = g
	for i in 4:
		for side in [["Right", keys], ["Left", left]]:
			var tr := an.find_track(NodePath("Skeleton3D:" + side[0] + names[i]), Animation.TYPE_ROTATION_3D)
			for k in range(an.track_get_key_count(tr) - 1, -1, -1):
				an.track_remove_key(tr, k)
			for f in steps + 1:
				an.rotation_track_insert_key(tr, an.length * f / steps, side[1][i][f])


## Which way the chest faces, upright (its turn from rest without the lean).
func facing(sk: Skeleton3D, chest: int, crest: Basis) -> Basis:
	var f := (sk.get_bone_global_pose(chest).basis.orthonormalized() * crest.inverse()) * Vector3.BACK
	return Basis(Vector3.UP, atan2(f.x, f.z))


## The clips carry the arms wide, as a swordsman does. Brings the left arm in to hang by his side,
## keeping its swing forward and back: the outward part of each bone's direction is cut down.
func tuck_arm(sk: Skeleton3D, chest: int, crest: Basis) -> void:
	var turn := facing(sk, chest, crest)
	for q in [["LeftArm", "LeftForeArm", 0.22, 0.05], ["LeftForeArm", "LeftHand", 0.15, 0.02]]:
		var b := sk.find_bone(q[0])
		var c := sk.find_bone(q[1])
		var g := sk.get_bone_global_pose(b).basis.orthonormalized()
		var pg := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.orthonormalized()
		var dir := turn.inverse() * (g * sk.get_bone_rest(c).origin.normalized())
		var to := turn * Vector3(dir.x * q[2] + q[3], dir.y, dir.z).normalized()
		sk.set_bone_pose_rotation(b, Quaternion((pg.inverse() * Basis(Quaternion(turn * dir, to)) * g).orthonormalized()))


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
				var g := nsk.get_bone_global_pose(b).basis.orthonormalized()
				var pg := nsk.get_bone_global_pose(nsk.get_bone_parent(b)).basis.orthonormalized()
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
