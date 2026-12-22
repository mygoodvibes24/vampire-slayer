extends SceneTree
## Light bodies for the driving cars when they are some way off (scripts/traffic.gd): the parked cars' models without
## their wheels, brought down to about a thousand triangles by Godot's own simplifier, their paint left as it is.
##   godot --headless --path game -s "$PWD/tools/make_far_cars.gd"

const WANT := 1200 # triangles, or the next below


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var Traffic: GDScript = load("res://scripts/traffic.gd") # (not before the settings are there)
	for k in Traffic.MODELS:
		var o: Dictionary = Traffic.MODELS[k]
		var a: Array = (load("res://assets/vehicles/%s.res" % o.file) as Mesh).surface_get_arrays(0)
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
		b[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]
		b[Mesh.ARRAY_INDEX] = Traffic.no_wheels(o, a)
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, b)
		im.generate_lods(60, 25, []) # (without its texture's seams, which would keep half of it)
		var best := PackedInt32Array()
		for i in im.get_surface_lod_count(0):
			var ix := im.get_surface_lod_indices(0, i)
			if ix.size() <= WANT * 3 and ix.size() > best.size():
				best = ix
		var small := PackedInt32Array()
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var t := PackedFloat32Array()
		var uv := PackedVector2Array()
		var points: PackedVector3Array = im.get_surface_arrays(0)[Mesh.ARRAY_VERTEX] # (it has added some of its own at the end)
		var first := {}
		for i in a[Mesh.ARRAY_VERTEX].size():
			if not first.has(points[i]):
				first[points[i]] = i
		var src: PackedInt32Array = b[Mesh.ARRAY_INDEX]
		var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var an: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var au: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for f in range(0, best.size(), 3):
			var q := [0, 1, 2].map(func(j): return best[f + j] if best[f + j] < av.size() else first[points[best[f + j]]])
			# the paint of the old triangle that lies nearest, carried on over all of this one (its corners belong to
			# different pieces of the texture, which would be smeared across it)
			var mid: Vector3 = (av[q[0]] + av[q[1]] + av[q[2]]) / 3.0
			var face: Vector3 = (an[q[0]] + an[q[1]] + an[q[2]]).normalized()
			var least := INF
			var from := 0
			for i in range(0, src.size(), 3):
				var c: Vector3 = (av[src[i]] + av[src[i + 1]] + av[src[i + 2]]) / 3.0
				var big: float = (av[src[i + 1]] - av[src[i]]).cross(av[src[i + 2]] - av[src[i]]).length()
				var d: float = c.distance_to(mid) + (1.0 - (an[src[i]] + an[src[i + 1]] + an[src[i + 2]]).normalized().dot(face)) * 0.35 - minf(sqrt(big) * 0.35, 0.06) + (0.3 if big < 0.0006 else 0.0)
				if d < least:
					least = d
					from = i
			var p0: Vector3 = av[src[from]]
			var e1: Vector3 = av[src[from + 1]] - p0
			var e2: Vector3 = av[src[from + 2]] - p0
			var u0: Vector2 = au[src[from]]
			var g11 := e1.dot(e1)
			var g12 := e1.dot(e2)
			var g22 := e2.dot(e2)
			var det := maxf(g11 * g22 - g12 * g12, 1e-12)
			var mid_uv: Vector2 = (u0 + au[src[from + 1]] + au[src[from + 2]]) / 3.0
			for i in q:
				var w: Vector3 = av[i] - p0
				var s := (g22 * w.dot(e1) - g12 * w.dot(e2)) / det
				var r := (g11 * w.dot(e2) - g12 * w.dot(e1)) / det
				var u: Vector2 = u0 + (au[src[from + 1]] - u0) * s + (au[src[from + 2]] - u0) * r
				small.append(v.size())
				v.append(av[i])
				n.append(an[i])
				uv.append(mid_uv + (u - mid_uv).limit_length(0.12))
				t.append_array(a[Mesh.ARRAY_TANGENT].slice(src[from] * 4, src[from] * 4 + 4))
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = n
		out[Mesh.ARRAY_TANGENT] = t
		out[Mesh.ARRAY_TEX_UV] = uv
		out[Mesh.ARRAY_INDEX] = small
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		ResourceSaver.save(m, "res://assets/vehicles/%s_far.res" % o.file, ResourceSaver.FLAG_COMPRESS)
		print(k, ": ", small.size() / 3, " triangles, ", v.size(), " points")
	quit()
