"""The guests of The Lantern (docs/COMIC.md): four figures, some 340 triangles each, cut down from the bodies of the
vampire and the woman. crowd.py OUT.glb   (bpy; reads assets/vampire/man.glb and assets/woman/woman.glb)
They have no bones. Every corner knows what it is and what it hangs on, and shaders/crowd.gdshader makes them dance, stand
and turn their heads:  COLOR rgb = cloth, hair, skin (none: shirt or stockings);  UV = head, arm (left +, right -);
UV2 = forearm, how much it is leg."""
import sys, os
import numpy as np
import bpy
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "street"))
import kit
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = sys.argv[1]
HEAD, BODY = 130, 204  # triangles


def picture(path):
    im = bpy.data.images.load(path)
    a = np.array(im.pixels[:], np.float32).reshape(im.size[1], im.size[0], 4)
    return a


def weights(o, names):
    if not o.vertex_groups or o.data.name.startswith("head"): return np.zeros(len(o.data.vertices))
    g = {v.name: v.index for v in o.vertex_groups}
    ids = [g[n] for n in names if n in g]
    w = np.zeros(len(o.data.vertices))
    for v in o.data.vertices:
        w[v.index] = sum(e.weight for e in v.groups if e.group in ids)
    return np.clip(w, 0, 1)


def turn(p, pivot, axis, angle, w):
    """what weighs `w` on it goes round `pivot`"""
    axis = np.array(axis, float) / np.linalg.norm(axis)
    a = (angle * w)[:, None]
    q = p - pivot
    return pivot + q * np.cos(a) + np.cross(axis, q) * np.sin(a) + axis * (q @ axis)[:, None] * (1 - np.cos(a))


def figure(glb, mesh, wear, dress, pose):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, glb))
    o = bpy.data.objects[mesh]
    arm = bpy.data.objects["Skeleton"]
    joint = {b.name: np.array(b.head_local) for b in arm.data.bones}
    side = lambda s, parts: [n for n in joint if n.startswith(s) and any(q in n for q in parts)]
    is_ = picture(os.path.join(HERE, wear))
    me = o.data
    uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    li = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", li)
    at = np.zeros((len(me.vertices), 2)); at[li] = uv
    h, w = is_.shape[:2]
    px = is_[np.clip((at[:, 1] % 1 * h).astype(int), 0, h - 1), np.clip((at[:, 0] % 1 * w).astype(int), 0, w - 1)]
    co = np.array([v.co[:] for v in me.vertices])
    kinds = np.zeros((len(co), 3))  # cloth, hair, skin
    headw = weights(o, ["Head", "Jaw", "LeftEye", "RightEye", "Hair1", "Hair2", "neck"])
    hands = weights(o, side("Left", ["Hand"]) + side("Right", ["Hand"]))
    kinds[:, 0] = px[:, 0] > .4
    kinds[:, 1] = ((1 - px[:, 3]) > .5) & (headw > .5)
    kinds[:, 2] = ((headw > .5) & (px[:, :3].sum(1) < .5) & (kinds[:, 1] < .5)) | (hands > .5)
    if dress:  # bare arms and neck, stockings, and all the rest is the dress
        arms = weights(o, side("Left", ["Arm"]) + side("Right", ["Arm"]))
        cloth = (kinds[:, 1] < .5) & (kinds[:, 2] < .5) & (co[:, 2] > .50)
        bare = cloth & ((arms > .72) | (co[:, 2] > 1.30) & (co[:, 1] < .06))
        kinds[:, 0] = cloth & ~bare
        kinds[bare, 2] = 1
    # head and body apart, each brought down to its number
    from mathutils import kdtree
    parts = []
    for name, want in (("head", HEAD), ("body", BODY)):
        q = o.copy(); q.data = o.data.copy(); bpy.context.collection.objects.link(q)
        q.modifiers.clear(); q.parent = None
        for x in bpy.context.view_layer.objects: x.select_set(x == q)
        bpy.context.view_layer.objects.active = q
        import bmesh
        bm = bmesh.new(); bm.from_mesh(q.data); bm.verts.ensure_lookup_table()
        inner = lambda f: False
        drop = [f for f in bm.faces if (np.mean([headw[v.index] for v in f.verts]) > .5) != (name == "head")]
        bmesh.ops.delete(bm, geom=drop, context="FACES")
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004)
        # only what one sees: small loose bits (teeth, eyes, buttons) go
        bm.verts.ensure_lookup_table(); seen = set(); lots = []
        for v in bm.verts:
            if v in seen: continue
            st, lot = [v], []
            seen.add(v)
            while st:
                a = st.pop(); lot.append(a)
                for e in a.link_edges:
                    b = e.other_vert(a)
                    if b not in seen: seen.add(b); st.append(b)
            lots.append(lot)
        size = lambda l: np.ptp(np.array([v.co[:] for v in l]), axis=0).max()
        bmesh.ops.delete(bm, geom=[v for l in lots if size(l) < (.10 if name == "head" else .14) for v in l], context="VERTS")
        bm.to_mesh(q.data); bm.free()
        if name == "head":  # felt from all round: rings of ten corners, one skin round all its layers of hair
            from mathutils.bvhtree import BVHTree
            from mathutils import Vector
            bm = bmesh.new(); bm.from_mesh(q.data); tree = BVHTree.FromBMesh(bm); bm.free()
            e = joint["LeftEye"]; top = max(v.co.z for v in q.data.vertices)
            round_ = np.radians([0, 26, 58, 96, 138, 180, 222, 264, 302, 334])
            rings = [(joint["neck"][2] + .005, joint["neck"][1] + .004), (e[2] - .098, e[1] + .062), (e[2] - .070, e[1] + .055), (e[2] - .026, e[1] + .06), (e[2] + .010, e[1] + .07), (e[2] + .062, e[1] + .078), (top - .022, e[1] + .078)]
            vs, fs = [], []
            for z, y in rings:
                for a in round_:
                    d = Vector((np.sin(a), -np.cos(a), 0)); c = Vector((0, y, z))
                    hit = tree.ray_cast(c + d * .4, -d, .39)[0]
                    vs.append(hit if hit is not None else c + d * .055)
            vs.append(Vector((0, e[1] + .078, top)))
            m_ = len(round_)
            for a in range(len(rings) - 1):
                for b in range(m_):
                    l, r_ = a * m_ + b, a * m_ + (b + 1) % m_
                    fs += [(l, r_, r_ + m_), (l, r_ + m_, l + m_)]
            for b in range(m_): fs.append(((len(rings) - 1) * m_ + b, (len(rings) - 1) * m_ + (b + 1) % m_, len(vs) - 1))
            q.data = bpy.data.meshes.new("head"); q.data.from_pydata([v[:] for v in vs], [], fs)
        for a in list(q.data.uv_layers)[::-1]: q.data.uv_layers.remove(a)
        for _ in range(6):
            n = sum(len(p.vertices) - 2 for p in q.data.polygons)
            if n <= want: break
            m = q.modifiers.new("d", "DECIMATE"); m.ratio = want / n; m.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier="d")
        parts.append(q)
    kd = kdtree.KDTree(len(co))
    for i, c in enumerate(co): kd.insert(c, i)
    kd.balance()
    out = kit.Mesh()
    for q in parts:
        q.data.calc_loop_triangles()
        p = np.array([v.co[:] for v in q.data.vertices])
        near = [kd.find(c)[1] for c in p]
        k = kinds[near]
        lo, hi = joint["neck"][2] - .01, joint["Head"][2] + .01
        w_head = np.clip((p[:, 2] - lo) / (hi - lo), 0, 1) if q is parts[0] else np.zeros(len(p))
        w_l, w_r = weights(q, side("Left", ["Arm", "Hand"])), weights(q, side("Right", ["Arm", "Hand"]))
        f_l, f_r = weights(q, side("Left", ["ForeArm", "Hand"])), weights(q, side("Right", ["ForeArm", "Hand"]))
        leg = weights(q, side("Left", ["Leg", "Foot", "Toe"]) + side("Right", ["Leg", "Foot", "Toe"]))
        rest = p.copy()
        for s, wf, wa in (("Left", f_l, w_l), ("Right", f_r, w_r)):
            fore, whole = pose[s]
            sg = 1 if s == "Left" else -1
            for axis, a in fore: p = turn(p, joint[s + "ForeArm"], np.array(axis) * [1, sg, sg], a, wf)
            for axis, a in whole: p = turn(p, joint[s + "Arm"], np.array(axis) * [1, sg, sg], a, wa)
        for s in ("Left", "Right"):  # one leg a little out
            wl = weights(q, side(s, ["Leg", "Foot", "Toe"]))
            sg = 1 if s == "Left" else -1
            p = turn(p, joint[s + "UpLeg"], [0, 1, 0], -sg * pose["legs"], wl)
        tri = np.array([t.vertices[:] for t in q.data.loop_triangles])
        n = np.zeros_like(p); fn = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
        for j in range(3): np.add.at(n, tri[:, j], fn)
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        g = lambda v: np.array([v[0], v[2], -v[1]])
        e = joint["LeftEye"]
        for t in tri:  # (each triangle is one thing altogether, so its edge is a clean one)
            mid = rest[t].mean(0)
            most = np.round(k[t].mean(0))
            if q is parts[0]:
                face = mid[1] < e[1] + (.035 if not dress else .030) and abs(mid[0]) < .066 and e[2] - .16 < mid[2] < e[2] + (.062 if not dress else .055)
                low = mid[2] < e[2] - .075 and not dress
                most = np.array([0, 0, 1.]) if face or low else np.array([0, 1., 0])
                if dress and mid[2] < e[2] - .10 and mid[1] < .03: most = np.array([0, 0, 1.])
            for i in t:
                out.i.append(len(out.p))
                out.p.append(g(p[i])); out.n.append(g(n[i])); out.c.append((*most, 1.0))
                out.t.append((w_head[i], w_l[i] - w_r[i])); out.s.append((max(f_l[i], f_r[i]), leg[i]))
    b = len(out.p)  # his shadow on the floor, away from the stage lights (alpha 0)
    for i in range(8):
        a = -2 * np.pi * i / 8
        out.p.append(np.array([.27 * np.cos(a), .014, -.20 + (.46 if np.sin(a) < 0 else .34) * np.sin(a)])); out.n.append(np.array([0, 1., 0])); out.c.append((0, 0, 0, 0)); out.t.append((0, 0)); out.s.append((0, 0))
    for i in range(1, 7): out.i += [b, b + i, b + i + 1]
    eye = joint["LeftEye"]
    print(mesh, out.tris(), "eyes", eye.round(3), "neck", joint["neck"].round(3), "shoulder", joint["LeftArm"].round(3), "elbow", joint["LeftForeArm"].round(3))
    return out


# (Blender's axes: x his left, y behind him, z up. `fore` about the elbow first, then the whole arm about the shoulder)
X, Y, Z_ = (1, 0, 0), (0, 1, 0), (0, 0, 1)
MAN, WOMAN = ("assets/vampire/man.glb", "assets/vampire/man_wear.png"), ("assets/woman/woman.glb", "assets/woman/woman_wear.png")
all_ = {
    "ManA": figure(MAN[0], "MeshShort", MAN[1], False, {"Left": ([(X, -.5)], [(Y, .35)]), "Right": ([(X, -.7)], [(Y, .40)]), "legs": .06}),
    "ManB": figure(MAN[0], "MeshShort", MAN[1], False, {"Left": ([(X, -1.7)], [(Y, .25), (X, -.35)]), "Right": ([(X, -1.2)], [(Y, .30), (X, .25)]), "legs": .10}),
    "WomanA": figure(WOMAN[0], "Mesh", WOMAN[1], True, {"Left": ([(X, -.6)], [(Y, .28)]), "Right": ([(X, -1.3)], [(Y, -.05), (X, -.3)]), "legs": .03}),
    "WomanB": figure(WOMAN[0], "MeshUp", WOMAN[1], True, {"Left": ([(X, -1.5)], [(Y, -.5), (X, -.6)]), "Right": ([(X, -.4)], [(Y, .10), (X, .15)]), "legs": .07}),
}
kit.write_glb(OUT, all_)
