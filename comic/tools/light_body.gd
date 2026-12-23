extends SceneTree
## Dominic's shape in few triangles, for the red shadows in his rage (scripts/shades.gd): his mesh welded and thinned,
## the bare blade on a bone of its own (the last one). Run it again after a change to his mesh:
##   godot --headless --path comic -s res://tools/light_body.gd
const MOST := 2600 # triangles


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hero: Node3D = load("res://assets/hero/dominic.glb").instantiate()
	var mi: MeshInstance3D = hero.find_child("Mesh", true, false)
	var a := mi.mesh.surface_get_arrays(0)
	var many: int = a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size()
	var at := {}
	var to := PackedInt32Array()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	for i in a[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var key := (p * 4000.0).round()
		if not at.has(key):
			at[key] = v.size()
			v.append(p)
			n.append(Vector3.ZERO)
			for k in 4:
				b.append(a[Mesh.ARRAY_BONES][i * many + k])
				w.append(a[Mesh.ARRAY_WEIGHTS][i * many + k])
		to.append(at[key])
		n[at[key]] += a[Mesh.ARRAY_NORMAL][i]
	var ix := PackedInt32Array()
	for k in range(0, a[Mesh.ARRAY_INDEX].size(), 3):
		var t := [to[a[Mesh.ARRAY_INDEX][k]], to[a[Mesh.ARRAY_INDEX][k + 1]], to[a[Mesh.ARRAY_INDEX][k + 2]]]
		if t[0] != t[1] and t[1] != t[2] and t[0] != t[2]:
			ix.append_array(PackedInt32Array(t))
	for i in n.size():
		n[i] = n[i].normalized()
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_BONES] = b
	all[Mesh.ARRAY_WEIGHTS] = w
	all[Mesh.ARRAY_INDEX] = ix
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, all)
	im.generate_lods(60.0, 60.0, [])
	all = im.get_surface_arrays(0) # (it has split some corners)
	v = all[Mesh.ARRAY_VERTEX]
	n = all[Mesh.ARRAY_NORMAL]
	b = all[Mesh.ARRAY_BONES]
	w = all[Mesh.ARRAY_WEIGHTS]
	var best := ix
	for l in im.get_surface_lod_count(0):
		var q := im.get_surface_lod_indices(0, l)
		print("  a step of ", q.size() / 3)
		if absi(q.size() / 3 - MOST) < absi(best.size() / 3 - MOST):
			best = q
	# only the corners still in use, and the blade
	var new := {}
	var o := [PackedVector3Array(), PackedVector3Array(), PackedInt32Array(), PackedFloat32Array(), PackedInt32Array()]
	for i in best:
		if not new.has(i):
			new[i] = o[0].size()
			o[0].append(v[i])
			o[1].append(n[i])
			for k in 4:
				o[2].append(b[i * 4 + k])
				o[3].append(w[i * 4 + k])
		o[4].append(new[i])
	var blade: int = mi.skin.get_bind_count()
	var ring := [Vector3(-0.004, 0.0, 0), Vector3(0.0, 0.020, 0), Vector3(0.004, 0.0, 0), Vector3(0.0, -0.020, 0)]
	var from: int = o[0].size()
	for z in [0.17, -0.10, -0.80, -0.93]:
		for r: Vector3 in ring:
			o[0].append(Vector3(r.x, r.y * (0.6 if z > 0.0 else 1.0 if z > -0.85 else 0.05), z))
			o[1].append(r.normalized())
			o[2].append_array(PackedInt32Array([blade, 0, 0, 0]))
			o[3].append_array(PackedFloat32Array([1, 0, 0, 0]))
	for j in 3:
		for k in 4:
			var p := from + j * 4 + k
			var q := from + j * 4 + (k + 1) % 4
			o[4].append_array(PackedInt32Array([p, p + 4, q, q, p + 4, q + 4]))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = o[0]
	out[Mesh.ARRAY_NORMAL] = o[1]
	out[Mesh.ARRAY_BONES] = o[2]
	out[Mesh.ARRAY_WEIGHTS] = o[3]
	out[Mesh.ARRAY_INDEX] = o[4]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	print("light body: %d triangles, %d corners" % [o[4].size() / 3, o[0].size()])
	ResourceSaver.save(m, "res://assets/hero/shade.res", ResourceSaver.FLAG_COMPRESS)
	hero.free()
	quit()
