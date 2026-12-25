"""Vesper, who keeps The Lantern. The woman's body with her hair up (assets/woman/woman.glb, MeshUp), reshaped: another brow
and jaw, hair swept up into a high knot with a white streak, a tall stiff collar, sharp shoulders, a black dress to the knee
and a coat open to the floor. Her bones are the woman's, untouched, so she knows every move the woman knows; her pictures are
the woman's too, but for the face (face.py).    usage: vesper.py <out.glb>   (bpy)
Vertex colour: rgb as for the others (rig.py); alpha: below a half the hair is white there, and the cloth is bare skin."""
import os, sys
import numpy as np
import bpy, bmesh
import scipy.sparse as sp
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = sys.argv[1]
SPOT = {"coat": (.57910, .31299, .030), "hair": (.16260, .35742, .030), "cloth": (.26270, .70117, .026)}  # (woman/slim.py)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "assets/woman/woman.glb"))
o, rig = bpy.data.objects["MeshUp"], bpy.data.objects["Skeleton"]
bones = [b.name for b in rig.data.bones]; J = {b.name: np.array(b.head_local) for b in rig.data.bones}; col = {n: i for i, n in enumerate(bones)}
me = o.data; me.calc_loop_triangles()


def arr(c, a, n, t=np.float64):
    x = np.empty(len(c) * n, t); c.foreach_get(a, x); return x.reshape(-1, n) if n > 1 else x


co = arr(me.vertices, "co", 3); N = len(co); li = arr(me.loops, "vertex_index", 1, np.int32)
tri = np.array([t.vertices[:] for t in me.loop_triangles])
at = lambda d: (lambda x: (x.__setitem__(li, d), x)[1])(np.zeros((N, d.shape[1])))
uv, uv2 = (at(arr(u.data, "uv", 2)) for u in me.uv_layers)
nor = at(np.array([l.normal[:] for l in me.corner_normals] if hasattr(me.corner_normals[0], "normal") else [l.vector[:] for l in me.corner_normals]))
ca = me.color_attributes[0]; c_ = arr(ca.data, "color", 4); rgb = (at(c_) if ca.domain == "CORNER" else c_)[:, :3]
W = np.zeros((N, len(bones)))
for v in me.vertices:
    for g in v.groups: W[v.index, col[o.vertex_groups[g.group].name]] = g.weight
wear = bpy.data.images.load(os.path.join(HERE, "assets/woman/woman_wear.png")); px = np.array(wear.pixels[:], np.float32).reshape(wear.size[1], wear.size[0], 4)
is_ = px[np.clip((uv[:, 1] % 1 * px.shape[0]).astype(int), 0, px.shape[0] - 1), np.clip((uv[:, 0] % 1 * px.shape[1]).astype(int), 0, px.shape[1] - 1)]

# the same point in several corners: one place
_, one, weld = np.unique(np.round(co, 5), axis=0, return_index=True, return_inverse=True); weld = weld.ravel(); Q = co[one]; T = weld[tri]
E = np.unique(np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1), axis=0); E = E[E[:, 0] != E[:, 1]]
A = sp.coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(len(Q),) * 2).tocsr()
part = sp.csgraph.connected_components(A)[1]; size = lambda k: (part == k).sum()
head_ = part == part[np.argmin(np.linalg.norm(Q - [0, -.12, 1.50], axis=1))]
knot = part == part[np.argmax(np.where(head_, -9, Q[:, 1] + (Q[:, 2] > 1.55) * 9))]
coat = part == part[np.argmin(np.linalg.norm(Q - [0, .12, 1.15], axis=1))]
to1 = lambda d: (lambda x, n: x / n[:, None])(np.stack([np.bincount(weld, d[:, k], len(Q)) for k in range(d.shape[1])], 1), np.bincount(weld, minlength=len(Q)))
I1, W1 = to1(is_), to1(W); front = to1(uv2)[:, 1] < .5  # (Blender turns pictures over: 0 is the face)
hair = head_ & (I1[:, 3] < .5) & ~front
limb = W1[:, [col[n] for n in bones if "Arm" in n or "Hand" in n]].sum(1)


def smooth_n(P):
    n = np.zeros_like(P); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for k in range(3): np.add.at(n, T[:, k], f)
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]


n0 = smooth_n(Q); P = Q.copy(); x, y, z = P.T
# ------------------------------------------------------------------ her face
f = head_ & ~hair
low = ss(1.525, 1.445, z) * ss(.02, -.05, y)
P[:, 0] -= f * x * .115 * low  # a narrow jaw
P[:, 2] -= f * .006 * ss(1.470, 1.435, z) * ss(-.03, -.09, y)  # and a pointed chin
P[:, 0] += f * np.sign(x) * .0045 * np.exp(-((z - 1.512) / .013) ** 2 - ((np.abs(x) - .054) / .016) ** 2)  # high bones under the eyes
P[:, 1] -= f * .0030 * np.exp(-((z - 1.512) / .013) ** 2 - ((np.abs(x) - .050) / .016) ** 2)
P[:, 0] -= f * x * .22 * np.exp(-((z - 1.500) / .020) ** 2) * ss(.022, .010, np.abs(x)) * ss(-.09, -.10, y)  # a thinner nose
deg = np.asarray(A.sum(1)).ravel(); R = sp.diags(1 / np.maximum(deg, 1)) @ A
m = (f * ss(.052, .036, np.abs(x)) * ss(1.497, 1.488, z) * ss(1.440, 1.452, z) * ss(-.055, -.075, y))[:, None]  # the grin is gone: lips that lie on each other
for _ in range(5): P = P * (1 - m) + (R @ P) * m
# ------------------------------------------------------------------ her hair: off the face, off the neck, up
x, y, z = P.T
skull = np.array([0, .012, 1.585])
d = P - skull; r = np.linalg.norm(d / [.0885, .1030, .0990], axis=1); k = np.where(hair & (r > 1), 1 / np.maximum(r, 1e-6), 1)
P = np.where((hair & (y < .03))[:, None], skull + d * (k * (1 - ss(-.02, .03, y)) + ss(-.02, .03, y))[:, None], P)  # nothing stands off in front
x, y, z = P.T
nape = hair * ss(1.500, 1.455, z); axis = np.stack([x * 0, .022 + 0 * y, z], 1); q = P - axis; far = np.linalg.norm(q[:, :2], axis=1)
P = P - q * (nape * np.clip(1 - .052 / np.maximum(far, 1e-6), 0, 1))[:, None]
x, y, z = P.T
P[:, 2] += hair * (.026 * ss(1.590, 1.680, z) * ss(-.080, .010, y))
P[:, 1] += hair * .010 * ss(1.60, 1.68, z)
c0 = Q[knot].mean(0); t = np.radians(-50); b = (P[knot] - c0) * [1.02, 1.45, 1.02]
P[knot] = np.stack([b[:, 0], b[:, 1] * np.cos(t) - b[:, 2] * np.sin(t), b[:, 1] * np.sin(t) + b[:, 2] * np.cos(t)], 1) + [0, .060, 1.712]
# ------------------------------------------------------------------ the coat: sharp shoulders
x, y, z = P.T
for s in (1, -1):
    w = coat * np.exp(-(((x - s * .165) / .040) ** 2 + ((z - 1.350) / .030) ** 2 + ((y - .01) / .060) ** 2))
    P += w[:, None] * np.array([s * .020, 0, .030])
n1 = smooth_n(P); moved = np.linalg.norm(P - Q, axis=1) > 1e-6
nn = nor + ((n1 - n0) * moved[:, None])[weld]; nn /= np.maximum(np.linalg.norm(nn, axis=1), 1e-9)[:, None]
co2 = P[weld]
# ------------------------------------------------------------------ what goes: the old collar, the skirts
cen = Q[T].mean(1); inT = lambda m: m[T].all(1)
flap = inT(~head_ & ~knot) & (cen[:, 2] > 1.352) & (np.abs(cen[:, 0]) < .140) & (I1[T][:, :, 0].mean(1) > .5) & (limb[T].mean(1) < .2) & (np.hypot(cen[:, 0], cen[:, 1] - .018) > .058)
back_piece = inT((part != part[np.argmax(coat)]) & ~head_ & ~knot & (Q[:, 2] > 1.3))
skirt = inT(coat) & (cen[:, 2] < 1.072) & (limb[T].mean(1) < .3)
lock = inT(head_) & ((I1[T][:, :, 3].mean(1) < .6) | (cen[:, 0] > -.062) & (cen[:, 0] < -.018) & (cen[:, 2] < 1.60)) & (uv2[tri][:, :, 1].mean(1) > .5) & (cen[:, 1] < -.050) & (cen[:, 2] < 1.618) & (cen[:, 0] < .0) & (cen[:, 0] > -.079) & (cen[:, 2] > 1.53) | inT(head_ & ~front) & (cen[:, 2] < 1.492) & (cen[:, 1] < .046) & (cen[:, 1] > -.045) & (np.hypot(cen[:, 0], cen[:, 1] - .018) > .050) & (np.abs(cen[:, 0]) > np.interp(cen[:, 1], [-.045, -.01], [.066, .046]))
tri = tri[~(flap | back_piece | skirt | lock)]
print("gone", flap.sum(), back_piece.sum(), skirt.sum(), lock.sum())
# ------------------------------------------------------------------ alpha: the white streak, the bare throat
alpha = np.ones(N); p = Q[weld]
off = np.abs(p[:, 0] - (.030 + .10 * np.clip(p[:, 1] + .07, 0, .2))) - .0085 * (1 - .35 * ss(0, .1, p[:, 1]))
streak = np.clip(.5 + off / .030, 0, 1); alpha = np.where(hair[weld] & (p[:, 2] > 1.56), streak, alpha)
shirt = coat[weld] & (is_[:, 0] < .5) & (p[:, 2] > 1.12) & ((np.abs(p[:, 0]) < .13) | (p[:, 2] > 1.36)) | (p[:, 2] > 1.34) & (p[:, 2] < 1.46) & (np.hypot(p[:, 0], p[:, 1] - .018) < .068) & ~hair[weld]
alpha = np.where(shirt, np.clip(.5 + (1.205 + .30 * np.abs(p[:, 0]) - p[:, 2]) / .05, 0, 1), alpha)

parts = [(co2, nn, uv, uv2, np.c_[rgb, alpha], W, tri)]


# ------------------------------------------------------------------ what is new: sheets of cloth with two sides
def sheet(G, spot, weights, flip=False, thick=.007, inner=True, spot_in=None, ao=(.92, .22), shut=False, dark=None):
    """G rows x columns of places. Outside, inside and the edge between them."""
    a, b = G.shape[:2]; g = G.reshape(-1, 3); idx = np.arange(a * b).reshape(a, b); f = []
    for i in range(a - 1):
        for j in range(b if shut else b - 1):
            j2 = (j + 1) % b; f += [(idx[i, j], idx[i, j2], idx[i + 1, j2]), (idx[i, j], idx[i + 1, j2], idx[i + 1, j])]
    f = np.array(f); f = f[:, ::-1] if flip else f
    n = np.zeros_like(g); fn = np.cross(g[f[:, 1]] - g[f[:, 0]], g[f[:, 2]] - g[f[:, 0]])
    for k in range(3): np.add.at(n, f[:, k], fn)
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    u, v = np.meshgrid(np.linspace(-.85, .85, b), np.linspace(-.85, .85, a)); s = lambda q: np.stack([SPOT[q][0] + u.ravel() * SPOT[q][2], SPOT[q][1] + v.ravel() * SPOT[q][2]], 1)
    ink = lambda q: np.stack([q[:, 2] + (np.abs(q[:, 0]) * .75 - q[:, 1]) * .55, np.ones(len(q))], 1)
    w = weights(g); out = [(g, n, s(spot), ink(g), np.c_[np.tile([.8, 1.0], (len(g), 1)), np.full(len(g), ao[0]) if dark is None else dark.ravel(), np.ones(len(g))], w, f)]
    if inner:
        h = g - n * thick; out.append((h, -n, s(spot_in or spot), ink(h), np.tile([.0, 1.0, ao[1], 1.0], (len(g), 1)), w, f[:, ::-1]))
        rim = list(idx[0]) + list(idx[1:, -1]) + list(idx[-1, ::-1][1:]) + list(idx[::-1, 0][1:-1]) if not shut else None
        for ring in ([rim] if rim else [list(idx[0]), list(idx[-1])]):
            m = len(ring); q = np.r_[g[ring], h[ring]]; F = []
            for i in range(m):
                j = (i + 1) % m; F += [(i, j, j + m), (i, j + m, i + m)]
            F = np.array(F)
            near = lambda i: g[idx[np.clip(i // b, 1, a - 2), np.clip(i % b, 1, b - 2) if not shut else i % b]]
            o_ = np.array([g[i] - near(i) for i in ring]); o_ -= (o_ * n[ring]).sum(1)[:, None] * n[ring]; o_ /= np.maximum(np.linalg.norm(o_, axis=1), 1e-9)[:, None]; o_ = np.r_[o_, o_]
            against = (np.cross(q[F[:, 1]] - q[F[:, 0]], q[F[:, 2]] - q[F[:, 0]]) * o_[F].mean(1)).sum(1) < 0; F[against] = F[against][:, ::-1]
            out.append((q, o_, np.tile(s(spot).mean(0), (2 * m, 1)), ink(q), np.tile([.5, 1.0, .7, 1.0], (2 * m, 1)), np.r_[w[ring], w[ring]], F))
    return out


def hang(kind):
    def w(g):
        x, y, z = g.T; w = np.zeros((len(g), len(bones))); add = lambda n, v: w.__setitem__((slice(None), col[n]), w[:, col[n]] + v)
        if kind == "collar":
            add("Spine", ss(1.60, 1.40, z) * .15 + .85); add("neck", 1 - w.sum(1))
        elif kind == "coat":
            sk = ss(1.045, .90, z); up = 1 - ss(.83, .69, z); fr = ss(.085, -.095, y); lf = np.where(y < 0, (x > 0).astype(float), ss(-.06, .06, x))
            add("Hips", (1 - sk) * .7); add("Spine02", (1 - sk) * .3)
            for sd, a in (("L", lf), ("R", 1 - lf)):
                for f_, b in (("F", fr), ("B", 1 - fr)): add(f"Coat{f_}{sd}1", sk * a * b * up); add(f"Coat{f_}{sd}2", sk * a * b * (1 - up))
        elif kind == "dress":
            t = ss(.93, .74, z) * .92; lf = ss(-.055, .055, x); kn = ss(.52, .44, z) * .5
            add("Hips", (1 - t) * (1 - .6 * ss(1.0, 1.08, z))); add("Spine02", (1 - t) * .6 * ss(1.0, 1.08, z))
            for sd, a in (("Left", lf), ("Right", 1 - lf)): add(sd + "UpLeg", t * a * (1 - kn)); add(sd + "Leg", t * a * kn)
        s_ = np.argsort(-w, 1); w[np.arange(len(w))[:, None], s_[:, 4:]] = 0
        return w / w.sum(1, keepdims=True)
    return w


# the collar: from the lapels round the back of her neck, stiff, flung outward, two points beside her cheeks
C, R_ = 25, 6; G = np.zeros((R_, C, 3)); a = np.radians(np.linspace(-146, 146, C))  # (0 behind her)
for j, t in enumerate(a):
    ab = abs(np.degrees(t)); s, c = np.sin(t), np.cos(t)
    base = np.array([.104 * s, .020 + .086 * c, 1.337 + .022 * ss(20, 80, ab) - .092 * ss(90, 146, ab)]); base[1] -= .012 * ss(110, 146, ab); base[0] *= 1 - .22 * ss(118, 146, ab)
    tall = .170 + .035 * ss(40, 108, ab) if ab < 112 else .205 - .187 * ss(112, 148, ab)
    fling = .052 + .058 * ss(30, 105, ab)
    for i in range(R_):
        h = i / (R_ - 1)
        G[i, j] = base + np.array([s * fling * h ** 1.7 * 1.05, c * fling * h ** 1.7 * .75, tall * h])
parts += sheet(G, "coat", hang("collar"), thick=.006, spot_in="coat", ao=(.95, .55))
b_ = G[0]; Y = np.zeros((3, C, 3)); neck = np.stack([.046 * np.sin(a), .016 + .046 * np.cos(a), np.full(C, 1.405)], 1)
for i, t in enumerate((0, .55, 1)): Y[i] = b_ * (1 - t) + neck * t + [0, 0, .012 * np.sin(np.pi * t)]
Y[2, :, 2] = np.where(np.abs(np.degrees(a)) > 100, Y[0, :, 2] + .01, Y[2, :, 2])
parts += sheet(Y, "cloth", hang("collar"), inner=False, ao=(.35, .2))  # and nothing to be seen down inside it
# the coat from the waist to the floor, open before her, its folds the deeper the lower
zs = [1.090, 1.03, .96, .87, .76, .63, .48, .32, .17, .045]
rx = np.interp(zs, [.045, .48, .76, .96, 1.03, 1.082], [.318, .255, .205, .160, .134, .115]); ry = np.interp(zs, [.045, .48, .76, .96, 1.03, 1.082], [.330, .245, .186, .136, .110, .094])
B = 37; G = np.zeros((len(zs), B, 3)); dark = np.zeros((len(zs), B))
for i, h in enumerate(zs):
    gap = np.radians(np.interp(h, [.045, .48, .80, 1.0, 1.082], [47, 36, 22, 7, 1.5])); th = np.linspace(-np.pi + gap, np.pi - gap, B); d_ = ss(1.0, .10, h)
    wave = .10 * np.cos(np.linspace(0, 1, B) * 2 * np.pi * 6) + .035 * np.cos(np.linspace(0, 1, B) * 2 * np.pi * 13 + 1); fold = 1 + wave * d_
    dark[i] = .92 - .55 * ss(.02, -.10, wave) * ss(1.02, .80, h)  # (deep in a fold it is black)
    G[i] = np.stack([rx[i] * fold * np.sin(th), np.interp(h, [.60, 1.0, 1.09], [.010, -.030, -.041]) + ry[i] * fold * np.cos(th) * np.where(np.cos(th) < 0, np.interp(h, [.5, 1.0], [.80, 1.0]), 1.08), np.full(B, h) + .012 * d_ * np.cos(th)], 1)
parts += sheet(G, "coat", hang("coat"), flip=True, thick=.008, ao=(.95, .30), dark=dark)
# the black dress under it, to the knee
zs = [1.10, 1.02, .93, .84, .74, .62, .52, .455]; D = 18; G = np.zeros((len(zs), D, 3))
for i, h in enumerate(zs):
    a_ = np.interp(h, [.455, .62, .84, .93, 1.02, 1.10], [.150, .150, .158, .144, .112, .100]); b_ = np.interp(h, [.455, .62, .84, .93, 1.02, 1.10], [.098, .102, .112, .104, .088, .084]); th = np.linspace(0, 2 * np.pi, D, endpoint=False)
    G[i] = np.stack([a_ * np.sin(th), np.interp(h, [.80, 1.02], [.004, -.040]) + b_ * np.cos(th), np.full(D, h)], 1)
parts += sheet(G, "cloth", hang("dress"), flip=True, thick=.006, ao=(.8, .2), shut=True)

# ------------------------------------------------------------------ one mesh of it all
at_ = 0; V, NN, U, U2, CC, WW, F = [], [], [], [], [], [], []
for v, n, u, u2, c, w, f in parts:
    use = np.unique(f); to = np.full(len(v), -1); to[use] = np.arange(len(use)) + at_; at_ += len(use)
    for l, d_ in zip((V, NN, U, U2, CC, WW), (v, n, u, u2, c, w)): l.append(d_[use])
    F.append(to[f])
V, NN, U, U2, CC, WW, F = (np.concatenate(l) for l in (V, NN, U, U2, CC, WW, F))
# (each side of the new cloth must look the way its normal does)
m2 = bpy.data.meshes.new("Vesper"); m2.from_pydata(V.tolist(), [], F.tolist())
fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); print("faces against their normal", ((fn * NN[F].mean(1)).sum(1) < 0).sum(), "of", len(F))
lv = arr(m2.loops, "vertex_index", 1, np.int32)
for n_, d_ in (("UVMap", U), ("Ink", U2)): m2.uv_layers.new(name=n_).data.foreach_set("uv", d_[lv].astype(np.float32).ravel())
c = m2.color_attributes.new("Ink", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", CC.astype(np.float32).ravel()); m2.color_attributes.active_color = c
m2.polygons.foreach_set("use_smooth", np.ones(len(m2.polygons), bool)); m2.normals_split_custom_set_from_vertices(NN.tolist())
m2.materials.append(me.materials[0]); q = bpy.data.objects.new("Mesh", m2); bpy.context.scene.collection.objects.link(q)
for i, n_ in enumerate(bones):
    ix = np.nonzero(WW[:, i] > .004)[0]
    if len(ix):
        g = q.vertex_groups.new(name=n_)
        for j in ix: g.add([int(j)], float(WW[j, i]), "REPLACE")
q.modifiers.new("Armature", "ARMATURE").object = rig; q.parent = rig
for n_ in ("Mesh", "MeshUp"):
    for ob in [b for b in bpy.data.objects if b.type == "MESH" and b is not q]: bpy.data.objects.remove(ob)
q.name = "Mesh"
bpy.ops.object.select_all(action="DESELECT")
for ob in (q, rig): ob.select_set(True)
bpy.context.view_layer.objects.active = q
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True, export_image_format="NONE", export_skins=True, export_animations=False, export_influence_nb=4, export_attributes=False, export_vertex_color="ACTIVE", export_tangents=False)
print("Vesper", len(V), "points", len(F), "triangles", round(os.path.getsize(OUT) / 1e6, 2), "MB")
