extends SceneTree
## tools/ride/pack.py's raw geometry -> game/assets/ride/lair.res: 0 the cellar (and what glows in it), 1 its door.
##   godot --headless --path game -s ../tools/ride/make_scene.gd -- BAKEDIR

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var head: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/lair.json"))
	var f := FileAccess.open(dir + "/lair.bin", FileAccess.READ)
	var get := func(n: int, w: int) -> Variant:
		var a := f.get_buffer(n * w * 4).to_float32_array()
		var o: Variant = [PackedVector2Array(), PackedVector3Array(), PackedColorArray()][w - 2]
		for i in n:
			match w:
				2: o.append(Vector2(a[i * 2], a[i * 2 + 1]))
				3: o.append(Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2]))
				4: o.append(Color(a[i * 4], a[i * 4 + 1], a[i * 4 + 2], a[i * 4 + 3]))
		return o
	var lib := MeshLibrary.new()
	var made: Array = []
	for n in 3:
		var v := int(head[n].v)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = get.call(v, 3)
		if n < 2:
			a[Mesh.ARRAY_NORMAL] = get.call(v, 3)
		a[Mesh.ARRAY_COLOR] = get.call(v, 4)
		a[Mesh.ARRAY_TEX_UV] = get.call(v, 2) # (of what glows: how it burns)
		if n < 2:
			a[Mesh.ARRAY_TEX_UV2] = get.call(v, 2)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(head[n].i) * 4).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		lib.create_item(n)
		lib.set_item_name(n, ["Lair", "Door", "Glow"][n])
		lib.set_item_mesh(n, m)
	print("save ", ResourceSaver.save(lib, "res://assets/ride/lair.res", ResourceSaver.FLAG_COMPRESS))
	quit()
