extends SceneTree
## The far copies of the Man and the Woman in dancing poses, as plain points for tools/club/crowd.py.
##   godot --headless --path game -s $PWD/tools/club/crowd_poses.gd -- OUT.json
const Characters = preload("res://scripts/characters.gd")
const BodyAnim = preload("res://scripts/body_anim.gd")
## pose: [lean ahead, lean left, twist, dip, left hand (skeleton space / height), right hand, head turn, head down]
const POSES := {
	"up_a": [0.05, 0.16, 0.45, 0.07, Vector3(0.20, 1.12, 0.16), Vector3(-0.22, 0.70, 0.24), 0.2, 0.15],
	"up_b": [-0.05, -0.16, -0.45, 0.02, Vector3(0.24, 0.72, 0.22), Vector3(-0.16, 1.14, 0.12), -0.2, -0.15],
	"low_a": [0.16, 0.14, -0.5, 0.11, Vector3(0.18, 0.66, 0.30), Vector3(-0.30, 0.55, 0.10), -0.3, 0.3],
	"low_b": [0.02, -0.14, 0.5, 0.03, Vector3(0.30, 0.52, 0.06), Vector3(-0.16, 0.74, 0.28), 0.3, 0.0],
	"still": [0.0, 0.0, 0.0, 0.0, null, null, 0.0, 0.10]}


func _initialize() -> void:
	var out := {}
	for who in ["driver", "waitress"]:
		var c: Dictionary = Characters.ALL[who]
		var model := Characters.make(who)
		root.add_child(model)
		var an := BodyAnim.new()
		an.setup_clips(model, [c.idle])
		var far: MeshInstance3D = model.get_node("Skeleton3D/MeshFar")
		var h: float = c.height / model.scale.x
		var poses := {}
		for p in POSES:
			var a: Array = POSES[p]
			an.mix(an.clips[c.idle], 0.0)
			an.weigh(Vector2(a[0], a[1]), a[2], a[3])
			for s in [["Left", a[4]], ["Right", a[5]]]:
				if s[1] != null:
					an.arm_to(s[0], Transform3D(an.bone_at(s[0] + "Hand").basis, s[1] * h), 1.0, Vector3(1.0 if s[0] == "Left" else -1.0, -0.5, -0.3))
			an.over("Head", Quaternion(Vector3.UP, a[6]) * Quaternion(Vector3.RIGHT, a[7]))
			an.show_pose()
			an.skel.force_update_all_bone_transforms()
			poses[p] = _skin(an.skel, far)
		var arr := far.mesh.surface_get_arrays(0)
		var uv := []
		for q in arr[Mesh.ARRAY_TEX_UV]:
			uv.append_array([q.x, q.y])
		var e := []
		for b in ["LeftEye", "RightEye"]:
			var i := an.skel.find_bone(b)
			var g := an.skel.get_bone_global_pose(i).origin
			e.append([g.x, g.y, g.z + 0.012])
		out[who] = {"poses": poses, "uv": uv, "ix": Array(arr[Mesh.ARRAY_INDEX]), "eyes": e, "height": c.height}
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	quit()


func _skin(sk: Skeleton3D, m: MeshInstance3D) -> Array:
	var a := m.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var t := []
	for k in m.skin.get_bind_count():
		var b := m.skin.get_bind_bone(k)
		if b < 0:
			b = sk.find_bone(m.skin.get_bind_name(k))
		t.append(sk.get_bone_global_pose(b) * m.skin.get_bind_pose(k))
	var out := []
	for i in v.size():
		var p := Vector3.ZERO
		var sum := 0.0
		for k in per:
			var x: float = w[i * per + k]
			if x > 0.0:
				p += (t[bones[i * per + k]] as Transform3D) * v[i] * x
				sum += x
		p /= maxf(sum, 0.001)
		out.append_array([p.x, p.y, p.z])
	return out
