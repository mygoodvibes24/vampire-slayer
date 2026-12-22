"""The Doorman's clothes: a dinner suit made for a smaller man, split at the shoulders and down the back, the shirt
showing through the splits, the bow tie undone."""
from kit import *

SUIT = "suits01/clothes/toigo_suit_with_dinner_jacket"


def splits(p, J):
    """How far inside a split a place is, in metres (more than 0: the cloth is gone). Shoulder seams and the back's."""
    x, y, z = p.T; ax = np.abs(x); S = J["l-shoulder"]; N = J["neck"]
    d = np.full(len(p), -1.0)
    # over each shoulder, front to back, where the sleeve is set in; the left one worse
    for sd, wide in ((1, 0.030), (-1, 0.021)):
        u = (x * sd - S[0] + 0.045) + 0.15 * (z - S[2] - 0.06) * (z > S[2])
        run = np.arctan2(z - S[2] + 0.01, y - S[1])                       # 0 behind, pi before
        k = np.exp(-((run - 1.25) / 0.75) ** 2)
        d = np.maximum(d, np.where((x * sd > 0.15) & (z > S[2] - 0.05), wide * k + 0.006 * np.sin(run * 17 + sd) * k - np.abs(u) - 0.004, -1))
    # down the middle of his back, widest between the shoulder blades
    top, low = N[2] - 0.085, J["spine-3"][2] + 0.05
    t = np.clip((top - z) / (top - low), 0, 1)
    w = 0.044 * np.sin(np.pi * t ** 0.7) + 0.004 * np.sin(z * 90)
    return np.maximum(d, np.where((y > 0.02) & (z < top) & (z > low), w - np.abs(x - 0.008) - 0.003, -1))


def dress(fig, arm, C):
    m = Maker(fig, arm); J = fig.J; T = C["tris"]
    none = lambda v, n: np.zeros(len(v))
    s = Garment(fig, SUIT)
    comp = components(len(s.v), s.f); size = {r: int((comp == r).sum()) for r in np.unique(comp)}
    fc = np.array([comp[x[0]] for x in s.f]); cen = np.array([np.mean(u, 0) for u in s.uv])

    def piece(k):
        return s.pick(lambda q: fc == k)
    big = sorted(size, key=size.get)[::-1]
    jacket, trousers = big[0], big[1]
    rest = {k: s.v[comp == k] for k in big[2:]}
    band = next(k for k, q in rest.items() if size[k] == 535); front = next(k for k, q in rest.items() if size[k] == 222)

    v, f, uv, W = piece(jacket)
    full = Surface(v, f); fullW = W
    # finer along the splits, so that they run true
    d = splits(v, J)
    v2, f2, uv2, W2 = cut(v, f, uv, W, -d)
    b, _ = border(f2); k = np.zeros(len(v2)); k[b] = 0.55
    near = splits(v2, J); n = vnormals(v2, f2)
    v2 = v2 + n * (0.010 * sstep(-0.030, 0.0, near))[:, None]                      # torn edges stand off
    m.part("jacket", v2, f2, uv2, W2, T["jacket"], np.maximum(k, 0.5 * sstep(-0.03, 0.0, near)), none, sub=0)
    # what shows through: the shirt under it
    a, g, u, w = cut(v, f, uv, W, d + 0.030)
    m.part("under", a - vnormals(a, g) * 0.009, g, u, w, 420, None, none, sub=0)
    v3, f3, uv3, W3 = piece(trousers)
    b, _ = border(f3); k = np.zeros(len(v3)); k[b] = 0.4
    m.part("trousers", v3, f3, uv3, W3, T["trousers"], k, none, sub=0)
    a, g, u, w = piece(front); shirtS = Surface(a, g); shirtW = w
    m.part("shirt", a, g, u, w, 300, None, none, sub=0)
    a, g, u, w = piece(band)
    a = a + vnormals(a, g) * 0.001
    m.part("collar", a, g, u, w, 420, None, none, sub=0)

    # the bow tie, undone: two ends hanging from under the collar
    P, F, U = [], [], []
    hit = lambda x, z: next((h.y for h in (shirtS.tree.ray_cast(Vector((x, -0.9, z)), Vector((0, 1, 0)))[0], full.tree.ray_cast(Vector((x, -0.9, z)), Vector((0, 1, 0)))[0], fig.skin.tree.ray_cast(Vector((x, -0.9, z)), Vector((0, 1, 0)))[0]) if h), -0.2)
    z0 = J["neck"][2] - 0.085
    for sd, L, turn in ((1, 0.235, 0.028), (-1, 0.165, 0.012)):
        o = len(P); n_ = 9
        for i in range(n_ + 1):
            t = i / n_; z = z0 - L * t; x = sd * (0.050 - 0.012 * math.sin(t * 3)) + turn * t * sd
            w_ = 0.011 + 0.017 * sstep(0.45, 0.72, t) - 0.008 * sstep(0.72, 0.86, t) + 0.012 * sstep(0.86, 1.0, t)
            y = min(hit(x - w_, z), hit(x + w_, z), hit(x, z)) - 0.007
            for e_ in (-1, 0, 1):
                P.append((x + e_ * w_, y - 0.003 * (e_ == 0), z + 0.004 * e_ * sd)); U.append((sd * 0.2 + 0.5 + e_ * w_ * 3, t))
        for i in range(n_):
            for j in range(2):
                a_ = o + i * 3 + j; F.append((a_, a_ + 3, a_ + 4, a_ + 1))
    P = np.array(P); ob = new_mesh("tmp", P, F)
    F = [x if p.normal.y < 0 else x[::-1] for x, p in zip(F, ob.data.polygons)]; bpy.data.objects.remove(ob)
    m.part("bow", P, F, np.array([U[i] for x in F for i in x]), np.array([full.interp(p, fullW) for p in P]))

    h = Garment(fig, C["shoes"])
    comp = components(len(h.v), h.f); size = {r: (comp == r).sum() for r in np.unique(comp)}
    a, g, u, w = h.pick(lambda q: np.array([size[comp[x[0]]] > 300 for x in h.f]))
    a[:, 2] = np.maximum(a[:, 2], 0)
    m.part("shoes", a, g, u, w, T["shoes"], None, none, sub=0)

    # ---- him
    X, Y, Z = fig.v.T; t, ad = along_arm(fig.v, J); N = J["neck"]
    sel = [i for i in fig.bodyf if all(Z[j] > N[2] - 0.13 and (Z[j] > N[2] + 0.02 or (np.hypot(X[j], Y[j] - N[1]) < 0.215 and abs(X[j]) < 0.185)) for j in fig.faces[i])]
    m.head(sel, T["head"])
    for S, x in (("Left", 1), ("Right", -1)):
        a, g, u, old = fig.take([i for i in fig.bodyf if all(X[j] * x > 0.33 and t[j] > 1.80 and ad[j] < 0.3 and Z[j] > 0.9 for j in fig.faces[i])])
        tip = sstep(0.12, 0.20, np.linalg.norm(a - J["l-hand"] * [x, 1, 1], axis=1))
        m.part("hand" + S, a, g, u, fig.W[old], T["hand"], 0.5 * tip, none, sub=1)
        # a finger of shirt cuff between sleeve and hand
        a, g, u, old = fig.take([i for i in fig.bodyf if all(X[j] * x > 0.33 and 1.62 < t[j] < 2.02 and Z[j] > 0.9 for j in fig.faces[i])])
        a, g, u, w = cut(a, g, u, fig.W[old], np.minimum(along_arm(a, J)[0] - 1.66, 1.965 - along_arm(a, J)[0]))
        a = a + vnormals(a, g) * 0.007
        m.part("cuff" + S, a, g, u, w, 110, None, none, sub=0)
    m.eyes(); m.teeth(fang=0.021, wide=0.0062, x=0.0175)
