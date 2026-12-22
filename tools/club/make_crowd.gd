extends SceneTree
## tools/club/crowd.py's points -> game/assets/club/crowd.res: for each body two dances; VERTEX the first pose,
## CUSTOM0 the second, CUSTOM1 the one they stand in.

func _initialize() -> void:
	var p: String = OS.get_cmdline_user_args()[0]
	var head: Array = JSON.parse_string(FileAccess.get_file_as_string(p + ".json"))
	var f := FileAccess.open(p, FileAccess.READ)
	var lib := MeshLibrary.new()
	var id := 0
	for h in head:
		var n := int(h.v)
		var pose := {}
		for k in ["still", "up_a", "up_b", "low_a", "low_b", "normal"]:
			pose[k] = f.get_buffer(n * 12).to_float32_array()
		var uvf := f.get_buffer(n * 8).to_float32_array()
		var ix := f.get_buffer(int(h.i) * 4).to_int32_array()
		for d in ["up", "low"]:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			var v := PackedVector3Array()
			var nn := PackedVector3Array()
			var uv := PackedVector2Array()
			for i in n:
				v.append(Vector3(pose[d + "_a"][i * 3], pose[d + "_a"][i * 3 + 1], pose[d + "_a"][i * 3 + 2]))
				nn.append(Vector3(pose.normal[i * 3], pose.normal[i * 3 + 1], pose.normal[i * 3 + 2]))
				uv.append(Vector2(uvf[i * 2], uvf[i * 2 + 1]))
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = nn
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_CUSTOM0] = pose[d + "_b"]
			a[Mesh.ARRAY_CUSTOM1] = pose.still
			a[Mesh.ARRAY_INDEX] = ix
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
			lib.create_item(id)
			lib.set_item_name(id, h.who + "_" + d)
			lib.set_item_mesh(id, m)
			id += 1
	print("save ", ResourceSaver.save(lib, "res://assets/club/crowd.res", ResourceSaver.FLAG_COMPRESS))
	quit()
