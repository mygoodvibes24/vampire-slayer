extends SceneTree
## tools/club/pack.py's raw geometry -> game/assets/club/rooms.res (a dictionary of meshes).
##   godot --headless --path game -s ../tools/club/make_scene.gd -- BAKEDIR

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var head: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/rooms.json"))
	var f := FileAccess.open(dir + "/rooms.bin", FileAccess.READ)
	var lib := MeshLibrary.new()
	var v2 := func(n: int) -> PackedVector2Array: 
		var a := f.get_buffer(n * 8).to_float32_array()
		var o := PackedVector2Array()
		for i in n: o.append(Vector2(a[i * 2], a[i * 2 + 1]))
		return o
	var v3 := func(n: int) -> PackedVector3Array: 
		var a := f.get_buffer(n * 12).to_float32_array()
		var o := PackedVector3Array()
		for i in n: o.append(Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2]))
		return o
	var v4 := func(n: int) -> PackedColorArray:
		var a := f.get_buffer(n * 16).to_float32_array()
		var o := PackedColorArray()
		for i in n: o.append(Color(a[i * 4], a[i * 4 + 1], a[i * 4 + 2], a[i * 4 + 3]))
		return o
	var id := 0
	for r in head:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v3.call(r.v)
		a[Mesh.ARRAY_NORMAL] = v3.call(r.v)
		a[Mesh.ARRAY_COLOR] = v4.call(int(r.v))
		a[Mesh.ARRAY_TEX_UV] = v2.call(r.v)
		a[Mesh.ARRAY_TEX_UV2] = v2.call(r.v)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(r.i) * 4).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var g := []
		g.resize(Mesh.ARRAY_MAX)
		g[Mesh.ARRAY_VERTEX] = v3.call(r.gv)
		g[Mesh.ARRAY_COLOR] = v4.call(int(r.gv))
		g[Mesh.ARRAY_TEX_UV] = v2.call(r.gv)
		g[Mesh.ARRAY_TEX_UV2] = v2.call(r.gv)
		g[Mesh.ARRAY_INDEX] = f.get_buffer(int(r.gi) * 4).to_int32_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g)
		lib.create_item(id)
		lib.set_item_name(id, r.name)
		lib.set_item_mesh(id, m)
		id += 1
		print(r.name, " ", r.v, " ", int(r.i) / 3)
	print("save ", ResourceSaver.save(lib, "res://assets/club/rooms.res", ResourceSaver.FLAG_COMPRESS))
	quit()
