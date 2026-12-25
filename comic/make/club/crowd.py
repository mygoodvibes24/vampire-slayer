"""The guests of The Lantern (docs/COMIC.md): four figures cut down from the bodies of the vampire and the woman, each twice:
some 340 triangles for afar, some 1,100 for those he passes.  crowd.py OUT.glb   (bpy; reads assets/vampire/man.glb and
assets/woman/woman.glb)
They have no bones. Every corner knows what it is and what it hangs on, and shaders/crowd.gdshader makes them dance, stand
and turn their heads, and paints face, hair and the cut of a dress by where it is on them:  COLOR rgb = cloth, head, hand
(none: shirt, trousers);  UV = head, arm (left +, right -);  UV2 = forearm, how much it is leg."""
import sys, os
import numpy as np
import bpy
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "street"))
import kit
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = sys.argv[1]
FAR = {"head": 130, "body": 204}  # triangles
FAR_HANDS = {"head": 130, "handL": 8, "handR": 8}
FINE = {"head": 420, "body": 540, "handL": 72, "handR": 72}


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


def in_a_dress(joint, fine, skirt):
    """The woman without her coat: body, arms and legs as rings of our own measure, in a dress; her hands and head are hers.
    -> places, triangles, kinds, and what each hangs on: arm left, arm right, forearm left, forearm right, leg"""
    P, T, K, W = [], [], [], []

    def tube(rings, n, kind, hang, shut=False):
        b = len(P)
        for k, (c, u, v) in enumerate(rings):
            for i in range(n):
                a = 2 * np.pi * i / n
                P.append(np.array(c) + np.array(u) * np.sin(a) - np.array(v) * np.cos(a)); K.append(kind); W.append(hang[k])
        for k in range(len(rings) - 1):
            for i in range(n):
                q = b + k * n + i, b + k * n + (i + 1) % n
                T.extend([(q[0], q[1], q[1] + n), (q[0], q[1] + n, q[0] + n)])
        if shut:
            for i in range(1, n - 1): T.append((b, b + i + 1, b + i))
    hem, wide = skirt
    body = [(hem, .010, .172 + wide, .135 + wide), (.68, .012, .174 + wide * .5, .128 + wide * .5), (.80, .014, .172, .120), (.90, .012, .160, .110), (.99, .006, .128, .092), (1.06, .004, .119, .086), (1.14, -.004, .134, .100), (1.205, -.014, .146, .118), (1.262, -.006, .150, .100), (1.318, .008, .158, .080), (1.360, .014, .122, .060), (1.392, .014, .062, .050), (1.425, .012, .047, .047)]
    if not fine: body = [body[i] for i in (0, 2, 5, 7, 9, 10, 12)]
    n = 16 if fine else 8
    b = len(P)
    tube([((0, y, z), (a, 0, 0), (0, d, 0)) for z, y, a, d in body], n, (1, 0, 0), [(0,) * 5] * len(body))
    for i in range(b, len(P)):  # the bosom
        q = P[i]
        if q[1] < 0: q[1] -= .020 * np.exp(-((q[2] - 1.20) / .045) ** 2) * (np.exp(-((abs(q[0]) - .062) / .040) ** 2) - .35 * np.exp(-(q[0] / .02) ** 2))
    for sg, sd in ((1, "Left"), (-1, "Right")):
        s_, e_, w_ = joint[sd + "Arm"], joint[sd + "ForeArm"], joint[sd + "Hand"]
        s_ = s_ + np.array([sg * -.006, 0, -.012])
        way = [(s_ - np.array([sg * .040, 0, -.018]), .046, .55, 0), (s_ + (e_ - s_) * .12, .047, .9, 0), (s_ + (e_ - s_) * .55, .038, 1, 0), (e_, .032, 1, .5), (e_ + (w_ - e_) * .35, .033, 1, 1), (w_, .021, 1, 1)]
        if not fine: way = [way[i] for i in (0, 2, 3, 5)]
        d = (w_ - s_) / np.linalg.norm(w_ - s_)
        u = np.cross([0, 1., 0], d); u /= np.linalg.norm(u); v = np.cross(d, u)
        hang = [(a if sg > 0 else 0, a if sg < 0 else 0, f if sg > 0 else 0, f if sg < 0 else 0, 0) for _, _, a, f in way]
        tube([(c, u * rad, -v * rad) for c, rad, _, _ in way], 6 if fine else 4, (1, 0, 0), hang)
        h_, k_, f_ = joint[sd + "UpLeg"], joint[sd + "Leg"], joint[sd + "Foot"]
        leg = [((k_[0], k_[1] - .002, hem + .10), .066), ((k_[0], k_[1], .49), .050), ((k_[0], k_[1] + .012, .34), .049), ((f_[0], f_[1] - .002, .115), .027)]
        if not fine: leg = [leg[0], leg[2], leg[3]]
        tube([(c, (rad, 0, 0), (0, rad, 0)) for c, rad in leg][::-1], 6 if fine else 4, (0, 0, 0), [(0, 0, 0, 0, 1)] * len(leg))
        x, y = f_[0], f_[1]  # a shoe with a heel
        if fine:
            tube([((x, y - .045, .004), (.030, 0, 0), (0, .088, 0)), ((x, y - .035, .035), (.030, 0, .0), (0, .066, -.030)), ((x, y, .115), (.026, 0, 0), (0, .028, 0))], 6, (0, 0, 0), [(0, 0, 0, 0, 1)] * 3)
    return np.array(P), np.array(T), np.array(K, float), np.array(W, float)


def figure(glb, mesh, wear, dress, pose, fine=False):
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
    kinds[:, 2] = hands > .5
    if dress: kinds[:, 0] = co[:, 2] > .30  # (what of it is bare the shader knows)
    kinds[kinds[:, 2] > 0, 0] = 0
    # head and body apart, each brought down to its number
    from mathutils import kdtree
    parts = []
    of_hand = {"handL": weights(o, side("Left", ["Hand"])), "handR": weights(o, side("Right", ["Hand"]))}
    def part_of(f):
        ids = [v.index for v in f.verts]
        if np.mean(headw[ids]) > .5: return "head"
        if fine or dress:
            for n in of_hand:
                if np.mean(of_hand[n][ids]) > .5: return n
        return "body"
    for name, want in (FINE if fine else FAR_HANDS if dress else FAR).items():
        if dress and name == "body": continue
        q = o.copy(); q.data = o.data.copy(); bpy.context.collection.objects.link(q)
        q.modifiers.clear(); q.parent = None
        for x in bpy.context.view_layer.objects: x.select_set(x == q)
        bpy.context.view_layer.objects.active = q
        import bmesh
        bm = bmesh.new(); bm.from_mesh(q.data); bm.verts.ensure_lookup_table()
        drop = [f for f in bm.faces if part_of(f) != name]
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
        bmesh.ops.delete(bm, geom=[v for l in lots if size(l) < {"head": .10, "body": .14}.get(name, .0) for v in l], context="VERTS")
        bm.to_mesh(q.data); bm.free()
        if name == "head":  # felt from all round: rings of ten corners, one skin round all its layers of hair
            from mathutils.bvhtree import BVHTree
            from mathutils import Vector
            bm = bmesh.new(); bm.from_mesh(q.data); tree = BVHTree.FromBMesh(bm); bm.free()
            e = joint["LeftEye"]; top = max(v.co.z for v in q.data.vertices)
            round_ = np.radians([0, 26, 58, 96, 138, 180, 222, 264, 302, 334])
            if fine: round_ = np.radians([0, 9, 20, 32, 46, 62, 80, 102, 128, 154, 180, 206, 232, 258, 280, 298, 314, 328, 340, 351])
            rings = [(joint["neck"][2] + .005, joint["neck"][1] + .004), (e[2] - .098, e[1] + .062), (e[2] - .070, e[1] + .055), (e[2] - .026, e[1] + .06), (e[2] + .010, e[1] + .07), (e[2] + .062, e[1] + .078), (top - .022, e[1] + .078)]
            if fine: rings = [(joint["neck"][2] + .005, joint["neck"][1] + .004), (e[2] - .112, e[1] + .062), (e[2] - .098, e[1] + .058), (e[2] - .078, e[1] + .055), (e[2] - .060, e[1] + .055), (e[2] - .040, e[1] + .058), (e[2] - .018, e[1] + .062), (e[2] + .002, e[1] + .066), (e[2] + .026, e[1] + .072), (e[2] + .056, e[1] + .078), (e[2] + .092, e[1] + .078), (top - .014, e[1] + .078)]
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
    for q in parts + ([None] if dress else []):
        if q is None: p, tri, k, wo = in_a_dress(joint, fine, dress)
        else:
            q.data.calc_loop_triangles()
            p = np.array([v.co[:] for v in q.data.vertices])
        if q is not None: k = kinds[[kd.find(c)[1] for c in p]]
        lo, hi = joint["neck"][2] - .01, joint["Head"][2] + .01
        w_head = np.clip((p[:, 2] - lo) / (hi - lo), 0, 1) if q is parts[0] else np.zeros(len(p))
        if q is None: w_l, w_r, f_l, f_r, leg = wo.T
        else:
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
            wl = weights(q, side(s, ["Leg", "Foot", "Toe"])) if q is not None else leg * (p[:, 0] * (1 if s == "Left" else -1) > 0)
            sg = 1 if s == "Left" else -1
            p = turn(p, joint[s + "UpLeg"], [0, 1, 0], -sg * pose["legs"], wl)
        if q is not None: tri = np.array([t.vertices[:] for t in q.data.loop_triangles])
        n = np.zeros_like(p); fn = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
        for j in range(3): np.add.at(n, tri[:, j], fn)
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        g = lambda v: np.array([v[0], v[2], -v[1]])
        e = joint["LeftEye"]
        for t in tri:  # (each triangle is one thing altogether, so its edge is a clean one)
            mid = rest[t].mean(0)
            most = np.round(k[t].mean(0))
            if q is parts[0]: most = np.array([0, 1., 0])
            for i in t:
                out.i.append(len(out.p))
                out.p.append(g(p[i])); out.n.append(g(n[i])); out.c.append((*most, 1.0))
                out.t.append((w_head[i], w_l[i] - w_r[i])); out.s.append((max(f_l[i], f_r[i]), leg[i]))
    b = len(out.p)  # his shadow on the floor, away from the stage lights (alpha 0)
    for i in range(8):
        a = -2 * np.pi * i / 8
        out.p.append(np.array([.27 * np.cos(a), .014, -.20 + (.46 if np.sin(a) < 0 else .34) * np.sin(a)])); out.n.append(np.array([0, 1., 0])); out.c.append((0, 0, 0, 0)); out.t.append((0, 0)); out.s.append((0, 0))
    for i in range(1, 7): out.i += [b, b + i, b + i + 1]
    if not fine:
        for sd in ("Left", "Right"):  # where the elbow has come to: the shader bends it there
            q = joint[sd + "ForeArm"][None]; sg = 1 if sd == "Left" else -1
            for axis, a in pose[sd][1]: q = turn(q, joint[sd + "Arm"], np.array(axis) * [1, sg, sg], a, np.ones(1))
            print(mesh, sd, "elbow", np.round([q[0][0], q[0][2], -q[0][1]], 3))
    print(mesh, out.tris(), "eyes", joint["LeftEye"].round(3), "neck", joint["neck"].round(3), "shoulder", joint["LeftArm"].round(3))
    return out


# (Blender's axes: x his left, y behind him, z up. `fore` about the elbow first, then the whole arm about the shoulder)
X, Y, Z_ = (1, 0, 0), (0, 1, 0), (0, 0, 1)
MAN, WOMAN = ("assets/vampire/man.glb", "assets/vampire/man_wear.png"), ("assets/woman/woman.glb", "assets/woman/woman_wear.png")
REST = [(Y, .33)]
all_ = {}
for name, glb, mesh, wear, dress, pose in (
    ("ManA", *MAN[:1], "MeshShort", MAN[1], False, {"Left": ([(X, -.22)], [(Y, .30)]), "Right": ([(X, -.30)], [(Y, .32)]), "legs": .05}),
    ("ManB", *MAN[:1], "MeshShort", MAN[1], False, {"Left": ([(X, -.25)], [(Y, .28)]), "Right": ([(X, -1.133), (Z_, .318), (Y, -2.734)], [(Y, .144)]), "legs": .08}),  # a hand at his lapel
    ("WomanA", *WOMAN[:1], "Mesh", WOMAN[1], (.56, .0), {"Left": ([(X, -.26), (Y, .12)], REST), "Right": ([(X, -.42), (Y, .12)], REST), "legs": .02}),
    ("WomanB", *WOMAN[:1], "MeshUp", WOMAN[1], (.50, .030), {"Left": ([(X, -.45), (Y, .12)], REST), "Right": ([(X, -.22), (Y, .12)], REST), "legs": .04}),
):
    all_[name] = figure(glb, mesh, wear, dress, pose)
    all_[name + "Near"] = figure(glb, mesh, wear, dress, pose, True)
kit.write_glb(OUT, all_)
