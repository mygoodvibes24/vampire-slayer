"""Stage 5: the pictures. Every texel knows the place on the fine model it belongs to; colour, wear, seams, pores and
stitches are painted there by rule, so a change in look.py repaints him. Writes <OUT>/tex/*.png and game.blend.
usage: texture.py [size=1024] [over=2]"""
import json, sys, time
from common import *
from cut import Surface, edge_list
import look
from hair import *
from PIL import Image, ImageDraw, ImageFilter

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
SIZE = int(ARGS[0]) if ARGS else 1024
OVER = int(ARGS[1]) if len(ARGS) > 1 else 2
N = SIZE * OVER
TEX = os.path.join(OUT, "tex"); os.makedirs(TEX, exist_ok=True)
load("parts.blend")
sc = bpy.context.scene
J = {k: np.array(x) for k, x in json.loads(sc["joints"]).items()}
RNG = np.random.default_rng(7)

# ------------------------------------------------------------------ noise
_T = RNG.random(65536).astype(np.float32)


def vnoise(p, size, seed=0):
    """Smooth value noise, -1..1."""
    q = np.asarray(p, np.float64) / size + 1000.0 + seed * 17.31
    i = np.floor(q).astype(np.int64); f = (q - i).astype(np.float32); f = f * f * (3 - 2 * f)
    h = lambda a, b, c: _T[((i[:, 0] + a) * 73856093 ^ (i[:, 1] + b) * 19349663 ^ (i[:, 2] + c) * 83492791 ^ seed * 7919) & 65535]
    x, y, z = f[:, 0], f[:, 1], f[:, 2]
    m = lambda a, b, t: a + (b - a) * t
    return m(m(m(h(0, 0, 0), h(1, 0, 0), x), m(h(0, 1, 0), h(1, 1, 0), x), y), m(m(h(0, 0, 1), h(1, 0, 1), x), m(h(0, 1, 1), h(1, 1, 1), x), y), z) * 2 - 1


def fbm(p, size, seed=0, oct=3):
    s, a = 0, 1.0
    for k in range(oct):
        s = s + vnoise(p, size / 2 ** k, seed + k) * a
        a *= 0.55
    return s / 1.7


def cells(p, size, seed=0):
    """Distance to the border of the nearest cell, in cells: cracks and pores."""
    q = np.asarray(p, np.float64) / size + 500.0
    i = np.floor(q).astype(np.int64)
    d1 = np.full(len(q), 9.0); d2 = np.full(len(q), 9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                j = i + [a, b, c]
                k = (j[:, 0] * 73856093 ^ j[:, 1] * 19349663 ^ j[:, 2] * 83492791 ^ seed * 7919)
                o = np.stack([_T[k & 65535], _T[(k * 31 + 7) & 65535], _T[(k * 57 + 13) & 65535]], 1)
                d = np.linalg.norm(j + o - q, axis=1)
                new = d < d1
                d2 = np.where(new, d1, np.minimum(d2, d)); d1 = np.where(new, d, d1)
    return d2 - d1


def mix(a, b, t):
    a, b, t = np.asarray(a), np.asarray(b), np.asarray(t)
    if t.ndim == 1 and (a.ndim == 2 or b.ndim == 2 or a.shape == (3,) or b.shape == (3,)):
        t = t[:, None]
    return np.asarray(a) + (np.asarray(b) - np.asarray(a)) * t


def line(d, w):
    """1 on a line, 0 a width away."""
    return np.exp(-(np.asarray(d) / w) ** 2)


def seg_d(p2, a, b):
    a, b = np.array(a, float), np.array(b, float)
    t = np.clip(((p2 - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p2 - (a + t[:, None] * (b - a)), axis=1), t


# ------------------------------------------------------------------ one sheet per material
DENS = {"jacket": 1.0, "collar": 1.15, "shirt": 0.72, "trousers": 0.70, "boot": 0.86, "sole": 0.45, "strap": 0.95, "buckle": 0.9, "scabbard": 0.80, "hilt": 0.9,
        "head": 1.0, "hand": 0.66, "eyes": 3.4, "teeth": 0.55, "tongue": 0.35}
SHARED = {"bootR": "bootL", "soleR": "soleL"}
P = {o.name[2:]: o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("P_")}
H = {o.name[2:]: o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("H_")}
import bmesh
for o in P.values():
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(o.data); bm.free()
    if "mh" not in o.data.uv_layers:
        o.data.uv_layers.new(name="mh")
        a = np.empty(len(o.data.loops) * 2, np.float32); o.data.uv_layers["UVMap"].data.foreach_get("uv", a); o.data.uv_layers["mh"].data.foreach_set("uv", a)
    o.data.uv_layers.active = o.data.uv_layers["UVMap"]; o.data.uv_layers["UVMap"].active_render = True


def uvs(o, layer="UVMap"):
    a = np.empty(len(o.data.loops) * 2, np.float32); o.data.uv_layers[layer].data.foreach_get("uv", a)
    return a.reshape(-1, 2).astype(float)


def pack(names, margin):
    V, F, U, off, spans = [], [], [], 0, {}
    for n in names:
        o = P[n]
        v, f, u = coords(o.data), np.array(polys(o.data)), uvs(o)
        nf = len(f)
        use = np.ones(nf, bool)
        if n == "eyes":
            use = v[f[:, 0]][:, 0] > 0  # both eyes share one picture
        area3 = 0.5 * np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
        t = u.reshape(-1, 3, 2)
        area2 = 0.5 * np.abs((t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 1] - t[:, 0, 1]) - (t[:, 1, 1] - t[:, 0, 1]) * (t[:, 2, 0] - t[:, 0, 0]))
        dens = next(x for k, x in DENS.items() if n.startswith(k))
        # islands, each to its own density
        lab = islands(t, f)
        for l in np.unique(lab):
            m = lab == l
            k = dens * math.sqrt(area3[m].sum() / max(area2[m].sum(), 1e-12))
            if n == "jacket":
                a = np.empty(nf, np.float32); o.data.attributes["facing"].data.foreach_get("value", a)
                if a[m].mean() > 0.5:
                    k *= 0.30
            if n == "head":  # the mouth's bag and the eye sockets are hardly seen
                c = v[f[m]].mean((0, 1))
                if area3[m].sum() < 0.02 and not (abs(c[0]) > 0.06):
                    k *= 0.35
            t[m] = t[m] * k + 10 * l
        spans[n] = (len(F), use)
        U += list(t[use])
        F += [tuple(int(i) + off for i in q) for q in f[use]]
        V += list(v); off += len(v)
    U = np.array(U).reshape(-1, 2)
    ob = new_mesh("pack", V, F, U)
    only(ob)
    sc.tool_settings.use_uv_select_sync = False
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=margin, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    r = uvs(ob).reshape(-1, 3, 2)
    bpy.data.objects.remove(ob)
    for n in names:
        s, use = spans[n]
        k = int(use.sum())
        q = r[s:s + k]
        if n == "eyes":
            u0 = uvs(P[n]).reshape(-1, 2)  # one disc, moved and turned as a whole: the other eye goes the same way
            A = np.c_[u0, np.ones(len(u0))]
            q = A @ np.linalg.lstsq(A[np.repeat(use, 3)], q.reshape(-1, 2), rcond=None)[0]
        P[n].data.uv_layers["UVMap"].data.foreach_set("uv", q.astype(np.float32).ravel())
    k = spans[names[0]][1].sum()
    f = np.array(polys(P[names[0]].data))[spans[names[0]][1]]; v = coords(P[names[0]].data)
    a3 = 0.5 * np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
    print("packed", names[0], "fill %.2f" % tri_area2(r).sum(), "mm a texel %.2f" % (1000 / (SIZE * math.sqrt(tri_area2(r[:k]).sum() / a3.sum()))))


def tri_area2(t):
    return 0.5 * np.abs((t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 1] - t[:, 0, 1]) - (t[:, 1, 1] - t[:, 0, 1]) * (t[:, 2, 0] - t[:, 0, 0]))


def islands(t, f):
    """Faces joined where they share an edge both on the body and in the picture."""
    par = np.arange(len(f))
    def root(i):
        while par[i] != i:
            par[i] = par[par[i]]; i = par[i]
        return i
    seen = {}
    for i in range(len(f)):
        for a in range(3):
            b = (a + 1) % 3
            ka = (int(f[i, a]), *np.round(t[i, a], 5)); kb = (int(f[i, b]), *np.round(t[i, b], 5))
            k = (min(ka, kb), max(ka, kb))
            if k in seen:
                par[root(i)] = root(seen[k])
            else:
                seen[k] = i
    return np.array([root(i) for i in range(len(f))])


# ------------------------------------------------------------------ texel -> place
class Sheet:
    def __init__(s, n):
        s.n = n
        s.on = np.zeros((n, n), bool)
        s.P = np.zeros((n, n, 3), np.float32); s.Nl = np.zeros((n, n, 3), np.float32); s.T = np.zeros((n, n, 3), np.float32); s.B = np.zeros((n, n, 3), np.float32)
        s.uv = np.zeros((n, n, 2), np.float32)
        s.part = np.full((n, n), -1, np.int16)
        s.chart = np.full((n, n), -1, np.int32)
        s.face = np.zeros((n, n), np.int32); s.slope = []  # each triangle's way along its first picture's u and v

    def add(s, o, pid):
        me = o.data
        me.calc_tangents(uvmap="UVMap")
        L = len(me.loops)
        def g(k, w):
            a = np.empty(L * w, np.float32); me.loops.foreach_get(k, a); return a.reshape(-1, 3, w).astype(float)
        T, Nn, sg = g("tangent", 3), g("normal", 3), g("bitangent_sign", 1)
        v = coords(me); f = np.array(polys(me)); u = uvs(o).reshape(-1, 3, 2) * s.n
        m = uvs(o, "mh").reshape(-1, 3, 2)
        lab = islands(u / s.n, f)
        first = sum(map(len, s.slope))
        e1, e2, m1, m2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]], m[:, 1] - m[:, 0], m[:, 2] - m[:, 0]
        det = m1[:, 0] * m2[:, 1] - m2[:, 0] * m1[:, 1]; det = np.where(np.abs(det) < 1e-12, 1e-12, det)[:, None]
        s.slope.append(np.stack([(e1 * m2[:, 1:] - e2 * m1[:, 1:]) / det, (e2 * m1[:, :1] - e1 * m2[:, :1]) / det], 1))
        for i in range(len(f)):
            t = u[i]
            x0, y0 = np.floor(t.min(0) - 1.0).astype(int); x1, y1 = np.ceil(t.max(0) + 1.0).astype(int)
            x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, s.n - 1), min(y1, s.n - 1)
            if x1 < x0 or y1 < y0:
                continue
            X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
            q = np.stack([X + 0.5, Y + 0.5], -1)
            d = (t[1, 0] - t[0, 0]) * (t[2, 1] - t[0, 1]) - (t[2, 0] - t[0, 0]) * (t[1, 1] - t[0, 1])
            if abs(d) < 1e-9:
                continue
            b = ((q[..., 0] - t[0, 0]) * (t[2, 1] - t[0, 1]) - (t[2, 0] - t[0, 0]) * (q[..., 1] - t[0, 1])) / d
            c = ((t[1, 0] - t[0, 0]) * (q[..., 1] - t[0, 1]) - (q[..., 0] - t[0, 0]) * (t[1, 1] - t[0, 1])) / d
            a = 1 - b - c
            ins = (a >= -1e-4) & (b >= -1e-4) & (c >= -1e-4)
            if not ins.any():
                continue
            yy, xx = Y[ins], X[ins]
            w = np.stack([a[ins], b[ins], c[ins]], 1)
            s.on[yy, xx] = True
            s.P[yy, xx] = w @ v[f[i]]
            nn = w @ Nn[i]; nn /= np.linalg.norm(nn, axis=1)[:, None]
            tt = w @ T[i]
            s.Nl[yy, xx] = nn; s.T[yy, xx] = tt
            s.B[yy, xx] = np.cross(nn, tt) * sg[i, 0, 0]
            s.uv[yy, xx] = w @ m[i]
            s.part[yy, xx] = pid
            s.chart[yy, xx] = pid * 100000 + lab[i]
            s.face[yy, xx] = first + i


def fine(o, p):
    """The nearest place on the fine mesh: position, smooth normal, how hollow (+) or ridged (-) it is there."""
    me = o.data
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    v = coords(me); f = np.array(polys(me)); n = normals(me)
    e = edges_of(me)
    curv = np.einsum("ij,ij->i", smooth(v, e, 1.0, 3) - v, n)
    broad = np.einsum("ij,ij->i", smooth(v, e, 1.0, 22) - v, n)
    tree = BVHTree.FromPolygons(v.tolist(), f.tolist())
    q = np.empty((len(p), 3)); fi = np.empty(len(p), int)
    near = tree.find_nearest
    for i, x in enumerate(p.tolist()):
        r = near(x)
        q[i] = r[0]; fi[i] = r[2]
    t = v[f[fi]]
    d0, d1, d2 = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0], q - t[:, 0]
    a, b, c = (d0 * d0).sum(1), (d0 * d1).sum(1), (d1 * d1).sum(1)
    d, g = (d2 * d0).sum(1), (d2 * d1).sum(1)
    den = np.maximum(a * c - b * b, 1e-18)
    w1 = (c * d - b * g) / den; w2 = (a * g - b * d) / den
    w = np.stack([1 - w1 - w2, w1, w2], 1)
    nn = (n[f[fi]] * w[:, :, None]).sum(1); nn /= np.linalg.norm(nn, axis=1)[:, None]
    return q, nn, (curv[f[fi]] * w).sum(1), (broad[f[fi]] * w).sum(1)


exec(open(os.path.join(HERE, "paint.py")).read())  # paint(part, q, n, curv, broad, uv, extra) -> height, colour, rough, metal


def bake(names, tag, margin):
    t0 = time.time()
    pack([n for n in names if n not in SHARED], margin)
    for a, b in SHARED.items():
        if a in names:
            src = uvs(P[b]).reshape(-1, 3, 2)
            # the mirror image has its corners in the opposite order
            fa, fb = polys(P[a].data), polys(P[b].data)
            out = []
            for x, y, u in zip(fa, fb, src):
                out += [u[y.index(i)] for i in x]
            P[a].data.uv_layers["UVMap"].data.foreach_set("uv", np.array(out, np.float32).ravel())
    s = Sheet(N)
    ids = {}
    for i, n in enumerate(names):
        if n in SHARED:
            continue
        ids[n] = i
        s.add(P[n], i)
    print(tag, "raster", round(time.time() - t0, 1), "covered %.2f" % s.on.mean())
    hgt = np.zeros((N, N), np.float32); col = np.zeros((N, N, 3), np.float32); rough = np.ones((N, N), np.float32) * 0.6; met = np.zeros((N, N), np.float32)
    nor = np.zeros((N, N, 3), np.float32)
    ao0 = np.ones((N, N), np.float32)
    for n, i in ids.items():
        m = s.part == i
        p = s.P[m].astype(float)
        if n in H:
            q, nn, cu, br = fine(H[n], p)
        else:
            q, nn, cu, br = p, s.Nl[m].astype(float), np.zeros(len(p)), np.zeros(len(p))
        PLACE[n] = p
        PLACE["slope"] = np.concatenate(s.slope)[s.face[m]]
        h, c, r, k, a = paint(n, q, nn, cu, br, s.uv[m].astype(float), s.Nl[m].astype(float))
        hgt[m] = h; col[m] = c; rough[m] = r; met[m] = k; nor[m] = nn; ao0[m] = a
        print("  ", n, round(time.time() - t0, 1), "s", m.sum())
    # relief into the normal: slope of the height along the surface
    def diff(a, ax):
        r = np.zeros_like(a)
        f_ = np.roll(a, -1, ax); b_ = np.roll(a, 1, ax)
        ok1 = np.roll(s.chart, -1, ax) == s.chart; ok2 = np.roll(s.chart, 1, ax) == s.chart
        if a.ndim == 3:
            ok1, ok2 = ok1[..., None], ok2[..., None]
        return np.where(ok1 & ok2, (f_ - b_) / 2, np.where(ok1, f_ - a, np.where(ok2, a - b_, 0)))
    Pu, Pv, hu, hv_ = diff(s.P, 1), diff(s.P, 0), diff(hgt, 1), diff(hgt, 0)
    E, F_, G = (Pu * Pu).sum(-1), (Pu * Pv).sum(-1), (Pv * Pv).sum(-1)
    D = np.maximum(E * G - F_ * F_, 1e-16)
    gr = ((hu * G - hv_ * F_) / D)[..., None] * Pu + ((hv_ * E - hu * F_) / D)[..., None] * Pv
    L_ = np.linalg.norm(gr, axis=-1, keepdims=True)
    gr = gr / np.maximum(1, L_ / 1.2)
    nn = nor - gr
    nn /= np.maximum(np.linalg.norm(nn, axis=-1, keepdims=True), 1e-6)
    tn = np.stack([(nn * s.T).sum(-1), (nn * s.B).sum(-1), np.maximum((nn * s.Nl).sum(-1), 0.15)], -1)
    tn /= np.maximum(np.linalg.norm(tn, axis=-1, keepdims=True), 1e-6)
    tn[~s.on] = (0, 0, 1)
    ao = occlusion(s) * ao0
    print(tag, "shade", round(time.time() - t0, 1))
    fill = Fill(s.on)
    col, tn, rough, met, ao = (fill(x) for x in (col, tn, rough, met, ao))
    def down(a):
        return a.reshape(SIZE, OVER, SIZE, OVER, *a.shape[2:]).mean((1, 3))
    col, tn, rough, met, ao = map(down, (col, tn, rough, met, ao))
    tn /= np.linalg.norm(tn, axis=-1, keepdims=True)
    srgb = np.where(col <= 0.0031308, col * 12.92, 1.055 * np.clip(col, 0, None) ** (1 / 2.4) - 0.055)
    wr = lambda a, nm: Image.fromarray((np.clip(a[::-1], 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(TEX, nm))
    wr(srgb, f"{tag}_albedo.png"); wr(tn * 0.5 + 0.5, f"{tag}_normal.png"); wr(np.stack([ao, rough, met], -1), f"{tag}_orm.png")
    print(tag, "done", round(time.time() - t0, 1), "s")


class Fill:
    """Spreads each island's edge outwards, so shrunken copies do not pick up the background."""
    def __init__(s, on):
        from scipy.ndimage import distance_transform_edt
        s.ix = distance_transform_edt(~on, return_distances=False, return_indices=True)

    def __call__(s, a):
        return a[s.ix[0], s.ix[1]]


def occlusion(s):
    """How much sky each place sees, among all his clothes; worked out coarsely, then smoothed."""
    from scipy.ndimage import gaussian_filter, zoom
    st = max(1, N // 512)
    V, F_ = [], []
    for n, o in P.items():
        if n.startswith(("hair", "beard", "lashes", "buckle")):
            continue
        F_ += [tuple(i + len(V) for i in f) for f in polys(o.data)]; V += coords(o.data).tolist()
    tree = BVHTree.FromPolygons(V, F_)
    on = s.on[::st, ::st]; p = s.P[::st, ::st][on].astype(float); n = s.Nl[::st, ::st][on].astype(float)
    K = 20
    d = RNG.normal(size=(K, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
    r = np.empty(len(p)); cast = tree.ray_cast
    for i in range(len(p)):
        dd = d + n[i] * 1.02
        o = p[i] + n[i] * 0.0035
        hit = 0.0
        for x in dd:
            h = cast(o, x, 0.16)
            if h[3] is not None:
                hit += 1.0 - h[3] / 0.16
        r[i] = 1 - hit / K
    a = np.ones(on.shape); a[on] = r
    w = gaussian_filter(on.astype(float), 1.2); a = gaussian_filter(np.where(on, a, 0), 1.2) / np.maximum(w, 1e-3)
    a = np.where(w > 1e-3, a, 1)
    a = np.repeat(np.repeat(a, st, 0), st, 1)[:N, :N]
    a = gaussian_filter(a, st * 0.7)
    return np.clip(a, 0.12, 1).astype(np.float32) ** 1.25


def hair_picture(n=512):
    """Alpha only: three densities of coils, and lashes. Quarter 0 dense, 1 middle, 2 sparse, 3 lashes."""
    k = 4; m = n * k // 2
    out = Image.new("L", (n, n), 0)
    for q, (cnt, size, wid) in enumerate(((9000, 0.75, 2.6), (4600, 0.72, 1.9), (2500, 0.70, 1.7))):
        im = Image.new("L", (m, m), 0); dr = ImageDraw.Draw(im)
        for _ in range(cnt):
            x, y = RNG.random(2) * m; a = RNG.random() * 6.28; r = (3.5 + RNG.random() * 5.5) * size * k / 2.0
            t = RNG.random() * 3 + 2.4
            for ox in (-m, 0, m):
                if not -30 < x + ox < m + 30:
                    continue
                pts = [(x + ox + math.cos(a + j * t / 7) * r * (1 - j * 0.06), y + math.sin(a + j * t / 7) * r * (1 - j * 0.06)) for j in range(8)]
                dr.line(pts, fill=255, width=int(wid * k / 2 + RNG.random() * 1.5))
        im = im.resize((n // 2, n // 2), Image.LANCZOS)
        out.paste(im, ((q % 2) * n // 2, n - n // 2 - (q // 2) * n // 2))
    im = Image.new("L", (m, m), 0); dr = ImageDraw.Draw(im)
    for v0, cnt, ln in ((0.52, 95, 0.20), (0.04, 60, 0.13)):  # upper lid, lower lid; v up
        for _ in range(cnt):
            x = 0.03 + RNG.random() * 0.94; l = ln * (0.7 + 0.5 * RNG.random()) * (0.65 + 0.35 * math.sin(x * math.pi))
            lean = (x - 0.45) * 0.10 + (RNG.random() - 0.5) * 0.03
            pts = [((x + lean * t * t) * m, m - (v0 + l * t) * m) for t in np.linspace(0, 1, 6)]
            for a, b, w in zip(pts, pts[1:], (6, 6, 5, 4, 3)):
                dr.line([a, b], fill=255, width=w)
        dr.rectangle([0, m - (v0 + 0.025) * m, m, m - (v0 - 0.01) * m], fill=200)
    out.paste(im.resize((n // 2, n // 2), Image.LANCZOS), (n // 2, 0))
    a = np.asarray(out).astype(float)
    out = Image.fromarray(np.clip(a * 1.25, 0, 255).astype(np.uint8))
    c = np.array(look.HAIR["color"]); c = 1.055 * c ** (1 / 2.4) - 0.055
    g = 0.85 + 0.3 * RNG.random((n, n))[..., None]
    rgb = Image.fromarray((np.clip(c * g, 0, 1) * 255).astype(np.uint8))
    rgb.putalpha(out)
    rgb.save(os.path.join(TEX, "hair_albedo.png"))


if __name__ == "__main__":
    BODY = ["jacket", "collar", "shirt", "trousers", "bootL", "bootR", "soleL", "soleR", "strap", "buckle", "scabbard", "hilt"]
    HEAD = ["head", "handLeft", "handRight", "eyes", "teethU", "teethL", "tongue"]
    which = os.environ.get("SHEETS", "body,head,hair")
    if "body" in which:
        bake(BODY, "body", 0.0022)
    if "head" in which:
        bake(HEAD, "head", 0.0022)
    hair_picture()
    for o in H.values():
        bpy.data.objects.remove(o)
    save("game_%s.blend" % which.replace(",", "_"))
