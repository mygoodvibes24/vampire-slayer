"""The driver's clothes: shirt, trousers, shoes, a tie pulled loose, what is left of his hair."""
from kit import *

SUIT = "makehuman_system_assets/clothes/male_casualsuit01"
HAIR = "makehuman_system_assets/hair/short04"


def dress(fig, arm, C):
    m = Maker(fig, arm); J = fig.J
    none = lambda v, n: np.zeros(len(v))
    s = Garment(fig, SUIT)
    c = np.array([np.mean(u, 0) for u in s.uv])
    legs = (c[:, 0] > 0.355) & (c[:, 0] < 0.712)
    pick = iter([~legs, legs])
    v, f, uv, W = s.pick(lambda q: next(pick)); shirt = Surface(v, f); sv = v
    b, _ = border(f); k = np.zeros(len(v)); k[b] = 0.4
    m.part("shirt", v, f, uv, W, C["tris"]["shirt"], np.maximum(k, 0.5 * (v[:, 2] > J["neck"][2] - 0.07)), none, sub=0)
    v, f, uv, W2 = s.pick(lambda q: next(pick))
    b, _ = border(f); k = np.zeros(len(v)); k[b] = 0.4
    m.part("trousers", v, f, uv, W2, C["tris"]["trousers"], k, none, sub=0)
    g = Garment(fig, C["shoes"])
    top = np.array([g.v[list(x)].mean(0)[2] for x in g.f]) < 9
    comp = components(len(g.v), g.f); size = {r: (comp == r).sum() for r in np.unique(comp)}
    v, f, uv, W3 = g.pick(lambda q: np.array([size[comp[x[0]]] > 300 for x in g.f]))
    v[:, 2] = np.maximum(v[:, 2], 0.0)
    m.part("shoes", v, f, uv, W3, C["tris"]["shoes"], None, none, sub=0)

    # ---- the tie: its knot dragged down, the blade hanging over the belly
    front = lambda x, z: shirt.tree.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))[0]
    zk = J["neck"][2] - 0.115; x0 = 0.012
    rows = [(0.0, 0.017, 0.016), (0.016, 0.021, 0.018), (0.034, 0.015, 0.014), (0.046, 0.020, 0.010), (0.10, 0.027, 0.007), (0.16, 0.032, 0.007), (0.22, 0.036, 0.007), (0.28, 0.040, 0.007), (0.330, 0.043, 0.008), (0.372, 0.004, 0.009)]
    P, F, U = [], [], []
    for i, (d, w, off) in enumerate(rows):
        z = zk - d; cx = x0 + 0.035 * sstep(0.03, 0.33, d) + 0.004 * math.sin(d * 22)
        for t in (-1, -0.5, 0, 0.5, 1):
            x = cx + w * t
            h = front(x, z)
            y = (h.y if h else -0.2) - off * (1 - 0.45 * abs(t) ** 2)
            P.append((x, y, z + 0.004 * t * (d > 0.05)))
            U.append((0.5 + 0.5 * t, d / 0.38))
    n = 5
    for i in range(len(rows) - 1):
        for j in range(n - 1):
            a = i * n + j; F.append((a, a + n, a + n + 1, a + 1))
    # round the neck: two bands from the knot up under the collar
    for sd in (-1, 1):
        o = len(P)
        for i, t in enumerate(np.linspace(0, 1, 5)):
            x = x0 * (1 - t) + sd * (0.010 + 0.047 * t); z = zk + 0.004 + 0.098 * t
            h = fig.skin.tree.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))[0]; g = front(x0, zk)
            y = min((h.y if h else -0.08) - 0.007, g.y - 0.008 + 0.05 * t)
            for w in (-0.009, 0.009):
                P.append((x + sd * w * 0.75, y, z - w * 0.8)); U.append((0.5 + w * 20, 0.9 + 0.1 * t))
        for i in range(4):
            a = o + i * 2; F.append((a, a + 2, a + 3, a + 1))
    P = np.array(P); uvc = np.array([U[i] for x in F for i in x])
    ob = new_mesh("tmp", P, F)
    F = [x if p.normal.y < 0 else x[::-1] for x, p in zip(F, ob.data.polygons)]
    uvc = np.array([U[i] for x in F for i in x]); bpy.data.objects.remove(ob)
    Wt = np.array([shirt.interp(p, W) for p in P])
    m.part("tie", P, F, uvc, Wt)

    # ---- skin that shows: head and neck, hands
    z0 = J["neck"][2] - 0.17
    sel = [i for i in fig.bodyf if all((B[2] > z0 + (B[1] + 0.10) * 0.35 and abs(B[0]) < 0.105 and np.hypot(B[0], B[1] + 0.04) < 0.135 + 0.06 * (B[2] < J["neck"][2] - 0.08)) or B[2] > J["neck"][2] + 0.075 for B in fig.v[list(fig.faces[i])])]
    m.head(sel, C["tris"]["head"])
    for S, x in (("Left", 1), ("Right", -1)):
        t, _ = along_arm(fig.v, J)
        v, f, uv, old = fig.take([i for i in fig.bodyf if all(fig.v[j, 0] * x > 0.33 and t[j] > 1.80 for j in fig.faces[i])])
        tip = sstep(0.09, 0.13, np.linalg.norm(v - J["l-hand"] * [x, 1, 1], axis=1))
        m.part("hand" + S, v, f, uv, fig.W[old], C["tris"]["hand"], 0.5 * tip, none, sub=1)
    m.eyes()
    m.teeth()

    # ---- hair: a ring round a bald crown, and a few long strands combed over that have come loose
    h = Garment(fig, HAIR)
    e = J["l-eye"][2]
    ang = lambda q: np.degrees(np.abs(np.arctan2(q[:, 0], -(q[:, 1] + 0.035))))
    line_ = lambda q: np.interp(ang(q), [0, 55, 70, 90, 130, 180], [-1, -1, 0.030, 0.052, 0.062, 0.066]) + e - q[:, 2]
    v, f, uv, W = h.pick(lambda q: (line_(q) > 0) & (q[:, 2] > e - 0.075))
    c0 = np.array([0, -0.035, e])
    v = c0 + (v - c0) * [1.02, 1.0, 1.0]
    m.part("hair", v, f, uv, m.solid("Head", len(v)), C["tris"]["hair"], mat="Hair")
    hd = bpy.data.objects["P_head"].data; head = Surface(coords(hd), polys(hd))
    P, F, U = [], [], []
    rng = np.random.default_rng(5)
    for k, y in enumerate((-0.108, -0.101, -0.094, -0.078, -0.055, -0.049, -0.020, 0.004, 0.012)):
        o = len(P)
        for i, t in enumerate(np.linspace(0, 1, 11)):
            a = math.radians(-72 + (118 + 5 * (k % 3) * 3) * t)
            up = Vector((math.sin(a), 0, math.cos(a)))
            wy = y + 0.018 * t * t * (1 if k % 2 else -1) + 0.006 * math.sin(t * 5 + k)
            h_ = head.tree.ray_cast(Vector((0, wy, e + 0.02)) + up * 0.3, -up)
            p = np.array(h_[0]) + np.array(up) * (0.0018 + (0.014 * t ** 5 if k in (1, 4) else 0.0))
            w = 0.0030 * (1 - 0.7 * t)
            P += [p + [0, -w, 0], p + [0, w, 0]]; U += [(0.40 + 0.012 * k, 0.80 - 0.15 * t), (0.408 + 0.012 * k, 0.80 - 0.15 * t)]
        for i in range(10):
            a = o + i * 2; F.append((a, a + 1, a + 3, a + 2))
    m.part("hairtop", np.array(P), F, np.array([U[i] for x in F for i in x]), m.solid("Head", len(P)), mat="Hair")
