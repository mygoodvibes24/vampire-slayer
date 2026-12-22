"""The dancers: the far bodies cut down to a few hundred triangles, each with two poses to swing between and one to
stand in, laid over the same points.  python crowd.py POSES.json OUT.bin"""
import sys, json
import numpy as np
import bpy, bmesh
from mathutils.bvhtree import BVHTree
from mathutils import Vector
src = json.load(open(sys.argv[1]))
MOST = 560
out, blob = [], []
for who, d in src.items():
    ix = np.array(d["ix"]).reshape(-1, 3)
    uv = np.array(d["uv"]).reshape(-1, 2)
    P = {n: np.array(p).reshape(-1, 3) for n, p in d["poses"].items()}
    # cut down in the standing pose, once, so that every pose keeps the same points
    v0 = P["still"]
    # weld what only the picture's seams part
    key = {}
    weld = np.array([key.setdefault(tuple(np.round(p, 4)), i) for i, p in enumerate(v0)])
    ids = sorted(set(weld)); new = {o: n for n, o in enumerate(ids)}
    tri = np.array([[new[weld[a]] for a in t] for t in ix])
    good = [i for i, t in enumerate(tri) if len(set(t)) == 3]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    m = bpy.data.meshes.new("b")
    m.from_pydata(v0[ids].tolist(), [], tri[good].tolist())
    ul = m.uv_layers.new(name="uv")
    # (faces that Blender keeps are in the same order)
    ul.data.foreach_set("uv", uv[ix[good]].reshape(-1).astype("f4"))
    o = bpy.data.objects.new("b", m); bpy.context.collection.objects.link(o)
    mod = o.modifiers.new("d", "DECIMATE"); mod.ratio = MOST / len(good); mod.use_collapse_triangulate = True; mod.delimit = {"UV"}
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    tree = BVHTree.FromPolygons(v0.tolist(), ix.tolist())
    V, T, seen = [], [], {}
    EU = e.uv_layers[0].data
    for p in e.polygons:
        t = []
        for l in p.loop_indices:
            k = (e.loops[l].vertex_index, round(EU[l].uv[0], 4), round(EU[l].uv[1], 4))
            if k not in seen:
                seen[k] = len(V)
                V.append(k)
            t.append(seen[k])
        T += [t[0], t[2], t[1]] if False else t
    pos = np.array([e.vertices[k[0]].co[:] for k in V])
    allp = {}
    bary = []
    for q in pos:
        c, n, f, dist = tree.find_nearest(Vector(q))
        a, b, cc = (v0[i] for i in ix[f])
        c = np.array(c)
        M = np.stack([b - a, cc - a], 1)
        s, *_ = np.linalg.lstsq(M, c - a, rcond=None)
        bary.append((f, 1 - s.sum(), s[0], s[1]))
    for n, p in P.items():
        allp[n] = np.array([p[ix[f][0]] * w0 + p[ix[f][1]] * w1 + p[ix[f][2]] * w2 for f, w0, w1, w2 in bary])
    T = np.array(T).reshape(-1, 3)
    def normals(p):
        fn = np.cross(p[T[:, 1]] - p[T[:, 0]], p[T[:, 2]] - p[T[:, 0]])
        # shared by all points in the same place
        same = {}
        g = np.array([same.setdefault(k[0], len(same)) for k in V])
        acc = np.zeros((len(same), 3))
        for i in range(3):
            np.add.at(acc, g[T[:, i]], fn)
        r = acc[g]
        return r / np.maximum(np.linalg.norm(r, axis=1), 1e-9)[:, None]
    out.append({"who": who, "v": len(V), "i": T.size, "eyes": d["eyes"]})
    # which way round? outward normals: away from the axis on the whole
    nn = normals(allp["still"])
    sgn = 1 if (nn * (allp["still"] - allp["still"].mean(0)) * [1, .2, 1]).sum() > 0 else -1
    for n in ("still", "up_a", "up_b", "low_a", "low_b"):
        blob.append(allp[n].astype("f4").tobytes())
    blob.append((nn * sgn).astype("f4").tobytes())
    blob.append(np.array([[k[1], k[2]] for k in V], "f4").tobytes())
    blob.append((T if sgn < 0 else T[:, ::-1]).astype("i4").tobytes())
    print(who, len(V), len(T), sgn)
open(sys.argv[2], "wb").write(b"".join(blob))
json.dump(out, open(sys.argv[2] + ".json", "w"))
