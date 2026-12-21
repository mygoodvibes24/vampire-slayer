extends SceneTree
## Bakes the task-1 stand-in characters out of the earlier game (Daywalker, same owner) into small,
## clean scenes: one skinned mesh each, only the clips we play, no scripts, textures at phone size.
##
##   godot --headless --path <daywalker copy>/game -s <abs path>/bake_characters.gd -- --out=<abs dir>
##
## Hero: Sol's body, head and hands with the trench coat cut off at the hip into a jacket (its skirt
## bones are gone; the hem follows hips and thighs). The silver sword, its scabbard, his right hand as a
## fist opened to the sword's grip and the same hand empty are meshes of their own (scripts/sheath.gd
## shows and places them); each gait has a second, right-arm-only clip for walking sword in hand. Vampires: the idle clip with the arms re-posed to hang (the
## old clip held an invisible sword), plus the clips they stagger and fall with.

const SOL := "res://assets/characters/sol/sol_modular.scn"
const HEM := 0.80 # m above the ground (rest pose): where the coat is cut into a jacket
const BONES := 24 # the humanoid bones; the rest of Sol's skeleton is coat skirt
const HERO_CLIPS := ["idle", "walk", "run", "sprint"]
const SWORD := "res://assets/characters/sol/sol_sword_silver.scn"
const SWORD_LENGTH := 1.0 # m, pommel to tip, once he stands at his real height
const SWORD_TRIS := 2600
const BLADE_FROM := 0.086 # m from the fist: the blade leaves the guard
## clip in the earlier game -> its name here
const FIGHT_CLIPS := {"quick_slash": "quick1", "combo3": "quick2", "axe_spin": "quick3", "charged": "heavy"}
## The clips bow and hunch; he fights upright. [share of the trunk's lean taken out, share of the head's
## tilt taken out, how much higher the sword arm swings (radians), seconds: from, full, until, gone]
const POISE := {"quick1": [0.6, 0.8], "quick2": [0.55, 0.7], "quick3": [0.75, 0.8, 0.25, 0.7, 0.85, 1.4, 1.5],
	"heavy": [0.6, 0.8, 0.55, 0.95, 1.12, 1.24, 1.42]}
## how the arms move in each gait: see hang_arms()
const ARMS := {"idle": [0.0, 0.2, 0.0, 0.0], "walk": [0.36, 0.16, 0.26, -0.02], "run": [0.62, 1.15, 0.35, -0.12], "sprint": [0.85, 1.35, 0.3, -0.1]}
const MOUNT_BONE := "Spine01"
const MOUNT_GRIP := Vector2(-0.175, 1.655) # the hilt behind his right shoulder, standing at rest (x, y)
const MOUNT_DIR := Vector3(0.47, -0.88, 0.0) # the blade runs down to his left hip
const MOUNT_GAP := 0.034 # the middle of the scabbard from the jacket's back
const CARRY := Vector3(-0.30, -0.66, 0.72) # where the carried blade points (his right is -X, forward +Z)
const CARRY_STILL := Vector3(-0.34, -0.80, 0.42) # and standing: low at his side
const Grip = preload("res://scripts/sol_hand_grip.gd")

var out := ""
var blade_local := Vector3.ZERO # the blade's direction in the right hand bone's space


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
		if p[0] == "jacket":
			arr = soft_armpits(arr, sk)
		arr = thin(arr, p[2])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_name(mesh.get_surface_count() - 1, p[0])
		save_tex(mi.mesh.surface_get_material(0), "hero_" + p[0], 1024)
		print(p[0], " tris ", (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	# the sword, its grip run through the fist's finger tunnel, and the fist opened to that grip
	var hr: MeshInstance3D = sk.get_node("HandR/HandMesh")
	var socket: Node3D = sk.get_node("HandR/Blade")
	for c in socket.get_children():
		c.free()
	var sword: Node3D = load(SWORD).instantiate()
	socket.add_child(sword)
	sword.transform = (sword.get_node("GripPoint") as Node3D).transform.affine_inverse()
	var fit := Grip.fit_weapon(sword)
	print("grip ", fit)
	hr.mesh = Grip.fist_mesh(hr.mesh, hr.transform.affine_inverse() * socket.transform, float(fit.r))
	blade_local = socket.transform.basis.z.normalized()
	var hl: MeshInstance3D = sk.get_node("HandL/HandMesh")
	save_tex(hr.mesh.surface_get_material(0), "hero_hand", 512)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, thin(rigid(hl, sk, sk.find_bone("LeftHand")), 1300))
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
	var gear := Node3D.new()
	gear.name = "Gear"
	nsk.add_child(gear)
	gear.add_child(loose("Fist", hr, hr.transform))
	gear.add_child(loose("OpenHand", sk.get_node("HandR/HandMeshOpen"), hr.transform))
	var blade := bake_sword(sword)
	gear.add_child(blade)
	var sheath := MeshInstance3D.new()
	sheath.name = "Scabbard"
	sheath.mesh = bake_scabbard(blade.mesh)
	gear.add_child(sheath)
	# where things go: the grip in the hand bone's space, the hilt's home in a spine bone's
	r.set_meta("grip", socket.transform)
	r.set_meta("mount_bone", MOUNT_BONE)
	r.set_meta("mount", sk.get_bone_global_rest(sk.find_bone(MOUNT_BONE)).affine_inverse() * mount_at(mesh))
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	var src: AnimationPlayer = s.get_node("AnimationPlayer")
	for c in FIGHT_CLIPS:
		var f := only_bones(src.get_animation(c), nsk)
		poise(f, nsk, POISE[FIGHT_CLIPS[c]])
		lib.add_animation(FIGHT_CLIPS[c], f)
	for c in HERO_CLIPS:
		var an: Animation = src.get_animation(c).duplicate(true)
		hang_arms(an, nsk, ARMS[c], false)
		lib.add_animation(c, an)
		var arm: Animation = src.get_animation(c).duplicate(true)
		hang_arms(arm, nsk, ARMS[c], true)
		for i in range(arm.get_track_count() - 1, -1, -1):
			var b := String(arm.track_get_path(i).get_concatenated_subnames())
			if not (b.begins_with("Right") and (b.contains("Arm") or b.contains("Hand") or b.contains("Shoulder"))):
				arm.remove_track(i)
		lib.add_animation(c + "_sword", arm)
	ap.add_animation_library("", lib)
	r.add_child(ap)
	save_scene(r, "hero")


## A part of the hand as a mesh of its own, in the hand bone's space.
func loose(name: String, mi: MeshInstance3D, xf: Transform3D) -> MeshInstance3D:
	var arr := mi.mesh.surface_get_arrays(0)
	arr[Mesh.ARRAY_BONES] = null
	arr[Mesh.ARRAY_WEIGHTS] = null
	arr = thin(arr, 1300)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var o := MeshInstance3D.new()
	o.name = name
	o.mesh = m
	o.transform = xf
	return o


## The hilt's home on his back at rest (skeleton space): blade along +Z, its flat against the jacket.
func mount_at(mesh: ArrayMesh) -> Transform3D:
	var back := 0.0
	for p in mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]:
		if p.y > 1.2 and p.y < 1.5 and absf(p.x) < 0.16:
			back = minf(back, p.z)
	print("jacket's back at ", back)
	var z := MOUNT_DIR.normalized()
	var x := Vector3(0, 0, -1)
	return Transform3D(Basis(x, z.cross(x), z), Vector3(MOUNT_GRIP.x, MOUNT_GRIP.y, back - MOUNT_GAP))


## A leather scabbard round the blade: lens-shaped rings that follow its width, a metal throat, two
## bands and a metal tip. UV.x picks leather (0.25) or metal (0.75).
func bake_scabbard(sword: ArrayMesh) -> ArrayMesh:
	var v: PackedVector3Array = sword.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var tip := 0.0
	for p in v:
		tip = maxf(tip, p.z)
	var mouth := BLADE_FROM + 0.022
	var end := tip + 0.02
	# [z, half thickness, half width] along it
	var rings := []
	var last := Vector2.ZERO
	for i in 13:
		var z := lerpf(mouth, tip - 0.03, i / 12.0)
		var h := Vector2(lerpf(0.0125, 0.0105, i / 12.0), lerpf(0.031, 0.023, i / 12.0))
		last = h
		rings.append([z, h.x, h.y])
	rings.append([tip, last.x * 0.85, last.y * 0.62])
	rings.append([end, last.x * 0.5, last.y * 0.2])
	print("scabbard ", rings)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tube(st, rings, 1.0, 0.25)
	var span := func(a: float, b: float) -> Array:
		var l := [at_ring(rings, a)]
		for q in rings:
			if q[0] > a + 0.004 and q[0] < b - 0.004:
				l.append(q)
		l.append(at_ring(rings, b))
		return l
	for s in [[mouth - 0.004, mouth + 0.055, 1.16], [mouth + 0.15, mouth + 0.172, 1.12], [mouth + 0.36, mouth + 0.382, 1.12], [end - 0.15, end, 1.10]]:
		tube(st, span.call(s[0], s[1]), s[2], 0.75)
	st.generate_normals()
	return st.commit()


func at_ring(rings: Array, z: float) -> Array:
	for i in range(1, rings.size()):
		if z <= rings[i][0]:
			var f: float = clampf((z - rings[i - 1][0]) / (rings[i][0] - rings[i - 1][0]), 0.0, 1.0)
			return [z, lerpf(rings[i - 1][1], rings[i][1], f), lerpf(rings[i - 1][2], rings[i][2], f)]
	return [z, rings[-1][1], rings[-1][2]]


func tube(st: SurfaceTool, rings: Array, grow: float, u: float) -> void:
	const SIDES := 10
	var pt := func(r: Array, j: int) -> Vector3:
		var a := TAU * j / SIDES
		return Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.75) * r[1] * grow, sin(a) * r[2] * grow, r[0])
	st.set_uv(Vector2(u, 0.5))
	for i in range(1, rings.size()):
		for j in SIDES:
			for q in [[i - 1, j], [i, j], [i, j + 1], [i - 1, j], [i, j + 1], [i - 1, j + 1]]:
				st.add_vertex(pt.call(rings[q[0]], q[1]))
	for e in [0, rings.size() - 1]: # the ends
		for j in range(1, SIDES - 1):
			for q in ([0, j + 1, j] if e > 0 else [0, j, j + 1]):
				st.add_vertex(pt.call(rings[e], q))


## The sword as one light mesh: the middle of the fist at the origin, blade along +Z, SWORD_LENGTH long.
func bake_sword(sword: Node3D) -> MeshInstance3D:
	var mi: MeshInstance3D = sword.get_node("Mesh")
	save_tex(mi.mesh.surface_get_material(0), "sword", 512)
	var xf := sword.transform * mi.transform
	var box := xf * mi.mesh.get_aabb()
	var k := (SWORD_LENGTH + 0.008 - 0.118) / box.end.z # (the pommel ends 0.118 below the fist)
	print("sword ", box, " scaled by ", k)
	var arr := mi.mesh.surface_get_arrays(0)
	arr[Mesh.ARRAY_BONES] = null
	arr[Mesh.ARRAY_WEIGHTS] = null
	arr = thin(arr, SWORD_TRIS)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var t: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
	for i in v.size():
		var p := xf * v[i]
		p.z = p.z * k if p.z > 0.0 else p.z # the grip in his fist stays as fitted
		v[i] = p
		n[i] = (xf.basis * n[i]).normalized()
		var g := (xf.basis * Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])).normalized()
		t[i * 4] = g.x
		t[i * 4 + 1] = g.y
		t[i * 4 + 2] = g.z
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TANGENT] = t
	# keep hilt and guard; the old blade is a rough bar, so a clean one is ground here instead
	var keep := PackedInt32Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in range(0, idx.size(), 3):
		if maxf(v[idx[i]].z, maxf(v[idx[i + 1]].z, v[idx[i + 2]].z)) < BLADE_FROM + 0.025:
			keep.append_array([idx[i], idx[i + 1], idx[i + 2]])
	arr[Mesh.ARRAY_INDEX] = keep
	arr = compact(arr)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_name(0, "hilt")
	grind_blade().commit(mesh)
	mesh.surface_set_name(1, "blade")
	print("sword tris ", (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " ", mesh.get_aabb())
	var o := MeshInstance3D.new()
	o.name = "Sword"
	o.mesh = mesh
	return o


## A straight double-edged blade: two bevels a side and a shallow fuller, flat facets that each catch the
## light on their own. UV.x: 0.25 the flats, 0.75 the bevels.
func grind_blade() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var tip := SWORD_LENGTH - 0.118
	var rows := []
	for q in [[0.0, 1.0], [0.25, 0.94], [0.5, 0.87], [0.72, 0.80], [0.84, 0.74], [0.91, 0.58], [0.96, 0.34], [1.0, 0.0]]:
		var hw: float = 0.0235 * q[1]
		var th: float = 0.0042 * lerpf(1.0, 0.6, q[0]) * minf(q[1] * 2.0, 1.0)
		var fuller: float = th * (0.42 if q[0] < 0.7 else 0.95)
		rows.append([lerpf(BLADE_FROM, tip, q[0]), hw, th, fuller])
	for i in range(1, rows.size()):
		for side in [1.0, -1.0]:
			var ring := func(r: Array) -> Array:
				return [Vector3(0, r[1], r[0]), Vector3(r[2] * side, r[1] * 0.5, r[0]), Vector3(r[3] * side, 0, r[0]), Vector3(r[2] * side, -r[1] * 0.5, r[0]), Vector3(0, -r[1], r[0])]
			var a: Array = ring.call(rows[i - 1])
			var b: Array = ring.call(rows[i])
			for j in 4:
				var u := 0.75 if j == 0 or j == 3 else 0.25
				var tri := [a[j], b[j], b[j + 1], a[j], b[j + 1], a[j + 1]]
				if side < 0.0:
					tri.reverse()
				for p in tri:
					st.set_uv(Vector2(u, 0.5))
					st.add_vertex(p)
	st.generate_normals()
	st.generate_tangents()
	st.index()
	return st


## A clip with only the tracks of `sk`'s own bones (no coat skirt).
func only_bones(a: Animation, sk: Skeleton3D) -> Animation:
	var o: Animation = a.duplicate(true)
	for i in range(o.get_track_count() - 1, -1, -1):
		var b := sk.find_bone(String(o.track_get_path(i).get_concatenated_subnames()))
		if b < 0 or not (o.track_get_type(i) == Animation.TYPE_ROTATION_3D or (o.track_get_type(i) == Animation.TYPE_POSITION_3D and b == 0)):
			o.remove_track(i)
		else:
			o.track_set_path(i, NodePath("Skeleton3D:" + sk.get_bone_name(b)))
	return o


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


## Straightens his back and levels his chin in a fighting clip, and lifts the sword arm: see POISE.
func poise(an: Animation, sk: Skeleton3D, a: Array) -> void:
	var steps := int(round(an.length * 60.0))
	var keys := {"Spine02": [], "Head": [], "RightArm": []}
	for f in steps + 1:
		var t := an.length * f / steps
		pose_from(an, sk, minf(t, an.length - 0.0001))
		var turn := func(bone: String, by: Quaternion) -> void:
			var b := sk.find_bone(bone)
			var g := fk(sk, b).basis.get_rotation_quaternion()
			var parent := fk(sk, sk.get_bone_parent(b)).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(b, (parent.inverse() * by * g).normalized())
		var trunk := (fk(sk, sk.find_bone("neck")).origin - fk(sk, sk.find_bone("Spine02")).origin).normalized()
		turn.call("Spine02", Quaternion(trunk, trunk.slerp(Vector3.UP, a[0])))
		var h := sk.find_bone("Head")
		var look := (fk(sk, h).basis.orthonormalized() * sk.get_bone_global_rest(h).basis.orthonormalized().inverse() * Vector3.BACK).normalized()
		var level := (look * Vector3(1, 0, 1)).normalized()
		turn.call("Head", Quaternion(look, look.slerp(level, a[1])))
		if a.size() > 2:
			var w: float = a[2] * smoothstep(a[3], a[4], t) * (1.0 - smoothstep(a[5], a[6], t))
			var arm := (fk(sk, sk.find_bone("RightHand")).origin - fk(sk, sk.find_bone("RightArm")).origin).normalized()
			turn.call("RightArm", Quaternion(arm.cross(Vector3.UP).normalized(), w))
		for n in keys:
			keys[n].append(sk.get_bone_pose_rotation(sk.find_bone(n)))
	for n in keys:
		var tr := an.find_track(NodePath("Skeleton3D:" + n), Animation.TYPE_ROTATION_3D)
		for k in range(an.track_get_key_count(tr) - 1, -1, -1):
			an.track_remove_key(tr, k)
		for f in steps + 1:
			an.rotation_track_insert_key(tr, an.length * f / steps, keys[n][f])


## The coat's sleeves were cut loose from its sides under the arms, so a raised arm tore them apart.
## Round each armpit, whatever lies close together in the rest pose is made to move together.
func soft_armpits(arr: Array, sk: Skeleton3D) -> Array:
	const R := 0.055
	const PASSES := 5
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var n := sk.get_bone_count()
	for side in ["Left", "Right"]:
		var c := sk.get_bone_global_rest(sk.find_bone(side + "Arm")).origin
		var elbow := sk.get_bone_global_rest(sk.find_bone(side + "ForeArm")).origin
		c = c.lerp(elbow, 0.25) + Vector3.DOWN * 0.05
		var near := PackedInt32Array()
		var how := PackedFloat32Array()
		var cells := {}
		for i in v.size():
			var d := v[i].distance_to(c)
			if d < 0.27:
				cells.get_or_add(Vector3i((v[i] / R).floor()), []).append(near.size())
				near.append(i)
				how.append(1.0 - smoothstep(0.17, 0.25, d))
		var w: Array = []
		for i in near:
			var row := PackedFloat32Array()
			row.resize(n)
			for k in 4:
				row[bones[i * 4 + k]] += weights[i * 4 + k]
			w.append(row)
		var links: Array = []
		for a in near.size():
			var l := []
			var cell := Vector3i((v[near[a]] / R).floor())
			for x in range(-1, 2):
				for y in range(-1, 2):
					for z in range(-1, 2):
						for b in cells.get(cell + Vector3i(x, y, z), []):
							var d := v[near[a]].distance_to(v[near[b]])
							if d < R:
								l.append([b, 1.0 - d / R])
			links.append(l)
		for pass_ in PASSES:
			var next: Array = []
			for a in near.size():
				var row := PackedFloat32Array()
				row.resize(n)
				var sum := 0.0
				for q in links[a]:
					sum += q[1]
					var o: PackedFloat32Array = w[q[0]]
					for k in n:
						if o[k] > 0.0:
							row[k] += o[k] * q[1]
				for k in n:
					row[k] = lerpf(w[a][k], row[k] / sum, how[a])
				next.append(row)
			w = next
		for a in near.size():
			var top := []
			for k in n:
				if w[a][k] > 0.001:
					top.append([w[a][k], k])
			top.sort_custom(func(x, y): return x[0] > y[0])
			var sum := 0.0
			for k in mini(4, top.size()):
				sum += top[k][0]
			for k in 4:
				bones[near[a] * 4 + k] = top[k][1] if k < top.size() else 0
				weights[near[a] * 4 + k] = top[k][0] / sum if k < top.size() else 0.0
		print("soft armpit ", side, " ", near.size())
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	return arr


## The old clips carry a sword and hold the arms wide. Here both arms are posed afresh: they hang by his
## sides and each swings with the opposite thigh. With the `sword` in it the right one swings less and
## keeps the blade pointing ahead and down, clear of his leg and the street. `a` = [swing (radians each way), elbow bend, extra
## bend at the front of the swing, middle of the swing].
func hang_arms(an: Animation, sk: Skeleton3D, a: Array, sword: bool) -> void:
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
			var armed: bool = sword and side == "Right"
			if armed:
				sw = a[3] * 0.5 + a[0] * 0.38 * k
				bend = sw + minf(a[1], 0.42) + minf(a[2], 0.1) * (k * 0.5 + 0.5)
			var up := Vector3((0.36 if armed else 0.27) * sg, -cos(sw), sin(sw)).normalized()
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
				if armed and q[0] == "Hand":
					var to := ((CARRY if a[0] > 0.0 else CARRY_STILL) + Vector3(0, sw * 0.35, 0)).normalized()
					g = (Basis(Quaternion(g * blade_local, to)) * g).orthonormalized()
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
	lib.add_animation("stagger", only_bones(ap.get_animation("hit"), nsk))
	lib.add_animation("death", only_bones(ap.get_animation("death"), nsk))
	nap.add_animation_library("", lib)
	r.add_child(nap)
	save_scene(r, name)
