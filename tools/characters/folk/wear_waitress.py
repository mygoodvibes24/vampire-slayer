"""The waitress's clothes: a black dress to the knee, an apron pinned to it, torn tights, the one shoe she has left,
her hair half out of its tie."""
from kit import *

HAIR = "makehuman_system_assets/hair/ponytail01"
SHOE = "shoes01/clothes/toigo_ballet_flats"
RINGS, ROUND = 13, 36


def dress(fig, arm, C):
    m = Maker(fig, arm); J = fig.J; T = C["tris"]
    none = lambda v, n: np.zeros(len(v))
    waist = J["spine-3"][2] + 0.035; hem = J["l-knee"][2] + 0.012; hip = J["l-upper-leg"][2]
    neck = J["neck"]
    t, ad = along_arm(fig.v, J)
    X, Y, Z = fig.v.T
    onarm = (np.abs(X) > 0.125) & (ad < 0.075)

    # ---- the top of the dress: her own shape, a little off the skin and drawn smooth
    line_ = neck[2] - 0.050 + 0.60 * (Y - neck[1])          # where the neckline runs: lower in front
    hole = np.minimum(Z - line_, 0.100 - np.hypot(X, Y - neck[1]))
    d_ = np.minimum.reduce([Z - waist + 0.03, -hole, np.where(onarm, (0.50 - t) * 0.17, 1.0)])
    v, f, uv, old = fig.take([i for i in fig.bodyf if all(Z[j] < neck[2] + 0.03 for j in fig.faces[i])])
    v, f, uv, topW = biggest(*cut(v, f, uv, fig.W[old], d_[old]))
    tv, ad2 = along_arm(v, J); ar = (np.abs(v[:, 0]) > 0.125) & (ad2 < 0.075)
    e = edge_list(f); n = vnormals(v, f); b, _ = border(f)
    off = 0.006 + 0.006 * sstep(0.1, 0.5, tv) * ar + 0.006 * sstep(waist + 0.10, waist, v[:, 2])
    w = np.ones(len(v)); w[b] = 0.25
    v = smooth(v + n * off[:, None], e, 0.5, 10, w * sstep(neck[2] + 0.0, neck[2] - 0.08, v[:, 2]))
    v = fig.skin.clear(v, 0.0045 + 0.004 * ar)
    top = Surface(v, f)
    k = np.zeros(len(v)); k[b] = 0.7
    m.part("bodice", v, f, uv, topW, T["bodice"], k, none, sub=0)

    # ---- the skirt: hung from the widest of her at each height, never narrower lower down, in soft folds
    body = np.unique(np.concatenate([np.array(fig.faces[i]) for i in fig.bodyf]))
    body = body[~onarm[body] & (np.abs(X[body]) < 0.26)]
    zs = np.r_[np.linspace(waist + 0.004, hip, 5), np.linspace(hip, hem, RINGS - 4)[1:]]
    ang = np.linspace(0, 2 * np.pi, ROUND, endpoint=False); D = np.stack([np.sin(ang), -np.cos(ang)], 1)
    last = None; P = []
    for i, z in enumerate(zs):
        q = fig.v[body]; q = q[np.abs(q[:, 2] - z) < 0.022][:, :2]
        c = np.array([0, -0.015]); d = max(0.0, 1 - (z - hem) / (waist - hem))
        r = ((q - c) @ D.T).max(0); r = (np.roll(r, 1) + r * 2 + np.roll(r, -1)) / 4
        r = r + 0.008 + 0.022 * d
        if last is not None:
            r = np.maximum(r, last * (1.0 if z < hip else 0.0)); r = np.minimum(r, last + 0.045)
        last = r
        fold = d ** 1.3 * (0.009 * np.sin(ang * 9 + 0.6) + 0.006 * np.sin(ang * 5 + 2.0 + d) + 0.004 * np.sin(ang * 14))
        sag = 0.012 * np.sin(ang * 3 + 1) * d ** 3 - 0.018 * d ** 4 * np.exp(-((ang - 5.2) / 0.5) ** 2)
        P.append(np.c_[c + D * (r + fold)[:, None], np.full(ROUND, z) + sag])
    P = np.concatenate(P); nr = len(zs)
    F = [(i * ROUND + j, (i + 1) * ROUND + j, (i + 1) * ROUND + (j + 1) % ROUND, i * ROUND + (j + 1) % ROUND) for i in range(nr - 1) for j in range(ROUND)]
    U = np.array([(a, b_) for i in range(nr - 1) for j in range(ROUND) for a, b_ in ((j / ROUND, i / nr), (j / ROUND, (i + 1) / nr), ((j + 1) / ROUND, (i + 1) / nr), ((j + 1) / ROUND, i / nr))])
    at = lambda s: m.names.index(s)

    def hung(p):
        """Weights of what hangs from her hips: the thighs carry it, both of them in the middle."""
        W = np.zeros((len(p), len(m.names)))
        leg = 0.94 * sstep(hip + 0.03, hip - 0.20, p[:, 2]); l = sstep(-0.115, 0.115, p[:, 0])
        up = 0.6 * sstep(waist - 0.08, waist + 0.01, p[:, 2])
        W[:, at("LeftUpLeg")] = leg * l; W[:, at("RightUpLeg")] = leg * (1 - l)
        W[:, at("Spine02")] = up; W[:, at("Hips")] = 1 - leg - up
        return W
    # both sides of the cloth, where the inside can show
    inner = [i for i in range(len(F)) if i // ROUND >= nr - 5]
    Pn = P + vnormals(P, F) * -0.004
    A = np.r_[P, Pn]; F2 = F + [tuple(j + len(P) for j in F[i][::-1]) for i in inner]
    U2 = np.r_[U, np.concatenate([U[i * 4:i * 4 + 4][::-1] + [0, 2] for i in inner])]
    use = np.unique(np.concatenate([np.array(x) for x in F2])); r_ = np.full(len(A), -1); r_[use] = np.arange(len(use))
    A = A[use]; F2 = [tuple(int(r_[j]) for j in x) for x in F2]
    ob = m.part("skirt", A, F2, U2, hung(A), None, None, none, sub=0)
    skirt = Surface(P, F)

    # ---- the apron: one sheet, bib and lap, hanging a little to one side; its band and a bow behind
    both = Surface(np.r_[top.v, P], [tuple(x) for x in f] + [tuple(j + len(top.v) for j in x) for x in F])
    bothW = np.r_[topW, hung(P)]
    zt = waist + 0.185; zb = hem + 0.115; cols = np.linspace(-1, 1, 11)
    zz = np.r_[np.linspace(zt, waist + 0.012, 5), np.linspace(waist - 0.012, zb, 9)]
    P2, U3 = [], []
    for i, z in enumerate(zz):
        dn = np.clip((waist - z) / (waist - zb), 0, 1)
        half = 0.064 + 0.014 * (zt - z) / 0.18 if z > waist else 0.128 + 0.042 * sstep(0, 0.35, dn) - 0.05 * sstep(0.80, 1.0, dn) ** 2
        for c in cols:
            x = half * c + 0.020 * dn; zc = z - 0.030 * dn * c + 0.030 * sstep(0.85, 1, dn) * abs(c) ** 3
            h = both.tree.ray_cast(Vector((x, -0.7, zc)), Vector((0, 1, 0)))[0]
            y = (h.y if h else -0.1) - (0.008 + 0.016 * sstep(0, 0.16, dn) + 0.003 * dn * math.cos(c * 7))
            P2.append((x, y, zc)); U3.append((0.5 + c * half / 0.4, (zc - zb) / 0.6))
    P2 = np.array(P2); nc = len(cols)
    F3 = [(i * nc + j, (i + 1) * nc + j, (i + 1) * nc + j + 1, i * nc + j + 1) for i in range(len(zz) - 1) for j in range(nc - 1)]
    ob = new_mesh("tmp", P2, F3)
    if ob.data.polygons[20].normal.y > 0:
        F3 = [x[::-1] for x in F3]
    bpy.data.objects.remove(ob)
    m.part("apron", P2, F3, np.array([U3[i] for x in F3 for i in x]), np.where((P2[:, 2] < waist)[:, None], hung(P2), np.array([both.interp(p, bothW) for p in P2])))
    # the band round her waist
    P3, F4, U4 = [], [], []
    for j, a in enumerate(ang[::2]):
        d = np.array([math.sin(a), -math.cos(a)]); r = max(((np.r_[top.v[np.abs(top.v[:, 2] - waist) < 0.03][:, :2], P[:ROUND, :2]] - [0, -0.015]) @ d).max(), 0.05) + 0.004
        for z in (waist + 0.021, waist - 0.021):
            P3.append((d[0] * r, -0.015 + d[1] * r, z))
    k_ = len(ang[::2])
    for j in range(k_):
        a, b_ = j * 2, (j + 1) % k_ * 2; F4.append((a, a + 1, b_ + 1, b_)); U4 += [(j / k_ * 2, .06), (j / k_ * 2, 0), ((j + 1) / k_ * 2, 0), ((j + 1) / k_ * 2, .06)]
    yb = max(p[1] for p in P3)

    def ribbon(path, w):
        o = len(P3); path = [np.array(p) for p in path]
        for i, p in enumerate(path):
            d = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]; d /= np.linalg.norm(d)
            s_ = np.cross(d, [0, 1, 0]); s_ /= max(np.linalg.norm(s_), 1e-6)
            ww = w * (0.55 if i == 0 else 1.0)
            P3.extend([p + s_ * ww, p - s_ * ww])
        for i in range(len(path) - 1):
            a = o + i * 2; q = (a, a + 1, a + 3, a + 2); u = [(0, i * .1), (.08, i * .1), (.08, i * .1 + .1), (0, i * .1 + .1)]
            F4.extend([q, q[::-1]]); U4.extend(u + [(x + .5, y) for x, y in u[::-1]])
    z0 = waist
    for sd, dr in ((1, 0.0), (-1, 0.018)):  # two loops, one gone slack, and two tails
        ribbon([(0, yb + .004, z0), (sd * .045, yb + .024, z0 + .022 - dr), (sd * .085, yb + .020, z0 - .002 - dr * 2), (sd * .048, yb + .010, z0 - .024 - dr), (0, yb + .006, z0 - .004)], 0.017)
        ribbon([(0, yb + .006, z0), (sd * .022, yb + .020, z0 - .06), (sd * .034 + .01, yb + .040, z0 - .15), (sd * .045 + .012, yb + .052, z0 - .25 - dr * 3)], 0.016)
    P3 = np.array([np.array(p, float) for p in P3])
    W3 = np.array([both.interp(p, bothW) for p in P3])
    m.part("band", P3, F4, np.array(U4), W3)

    # ---- a flat white collar on the neckline, and cuffs, from the dress itself
    def rim(name, d, gap, target):
        a, g, u, w5 = cut(v + vnormals(v, f) * gap, f, uv, topW, d)
        m.part(name, a, g, u, w5, target, None, none, sub=0)
    nb = b[(np.abs(v[b, 0]) < 0.12) & (v[b, 2] > neck[2] - 0.15) & ~ar[b]]
    dn_ = np.min(np.linalg.norm(v[:, None] - v[nb][None], axis=2), axis=1)
    rim("collar", np.minimum(0.036 - dn_, np.where(v[:, 1] < neck[1] - 0.03, np.abs(v[:, 0]) - 0.003 - 0.35 * dn_, 1)), 0.0045, 300)
    rim("cuff", np.where(ar, (tv - 0.38) * 0.17, -1.0), 0.0040, 260)

    # ---- her
    z1 = neck[2] - 0.135
    sel = [i for i in fig.bodyf if all((B[2] > line_[j] - 0.030 and np.hypot(B[0], B[1] - neck[1]) < 0.150 and not onarm[j]) or B[2] > neck[2] + 0.03 for j, B in ((j, fig.v[j]) for j in fig.faces[i]))]
    m.head(sel, T["head"])
    for S, x in (("Left", 1), ("Right", -1)):
        def limb(lo, hi):
            return fig.take([i for i in fig.bodyf if all(X[j] * x > 0.12 and lo < t[j] < hi and ad[j] < 0.2 for j in fig.faces[i])])
        a, g, u, o = limb(0.36, 2.03); m.part("arm" + S, a, g, u, fig.W[o], T["arm"], None, none, sub=1)
        a, g, u, o = limb(1.88, 99); tip = sstep(0.08, 0.12, np.linalg.norm(a - J["l-hand"] * [x, 1, 1], axis=1))
        m.part("hand" + S, a, g, u, fig.W[o], T["hand"], 0.5 * tip, none, sub=1)
    a, g, u, o = fig.take([i for i in fig.bodyf if all(Z[j] < waist - 0.05 and not onarm[j] and abs(X[j]) < 0.3 for j in fig.faces[i])])
    a = a - vnormals(a, g) * (0.024 * sstep(hem + 0.03, hem + 0.15, a[:, 2]))[:, None]  # thinner under the skirt: a bent knee would come through it
    m.part("legs", a, g, u, fig.W[o], T["leg"] * 2, 0.8 * sstep(0.62, 0.45, a[:, 2]) * sstep(0.0, 0.01, a[:, 2] + 1), none, sub=1)
    s = Garment(fig, SHOE)
    a, g, u, w4 = s.pick(lambda q: q[:, 0] > 0)
    a[:, 2] = np.maximum(a[:, 2], 0)
    m.part("shoes", a, g, u, w4, T["shoes"], None, none, sub=0)
    m.eyes(); m.teeth(fang=0.013, x=0.0125)

    # ---- hair: the tail dragged down and to one side, and locks that have come out of it
    h = Garment(fig, HAIR)
    a, g, u, w4 = h.pick(lambda q: np.ones(len(q), bool))
    eye = J["l-eye"]; tail = sstep(0.055, 0.10, a[:, 1] - eye[1] - 0.10)
    a = a + tail[:, None] * np.array([0.0, -0.012, -0.030]); swing = tail * sstep(eye[2] + 0.04, eye[2] - 0.12, a[:, 2])
    a = a + swing[:, None] * np.array([0.035, 0.0, 0.0])
    W5 = m.solid("Head", len(a))
    a = fig.skin.clear(a, 0.0055)
    m.part("hair", a, g, u, W5, T["hair"], mat="Hair")
    c0 = np.array([0, eye[1] + 0.085, eye[2] + 0.02])
    rng = np.random.default_rng(11)
    P6, F6, U6 = [], [], []
    # where it leaves the head (degrees round from the nose, up), how long, half as wide, drift: many thin, see-through
    # wisps of loose hairs (painted by strands() in export.py), the long ones by the face and out of the tie behind
    locks = [(-24, 62, .25, .020, -.010), (-31, 52, .34, .022, -.004), (-40, 46, .29, .024, .0), (-52, 38, .33, .022, .003), (-64, 28, .25, .024, .004), (-12, 67, .17, .017, -.018),
             (18, 62, .18, .017, .014), (30, 56, .27, .021, .008), (41, 48, .35, .023, .004), (52, 40, .26, .024, .0), (66, 28, .31, .022, .0), (80, 18, .23, .024, .0), (-80, 18, .28, .024, .0),
             (4, 70, .13, .014, .016), (98, 12, .27, .024, .0), (-100, 10, .24, .024, .0), (120, 8, .30, .026, .0), (-122, 6, .27, .026, .0), (140, 4, .22, .024, .006), (-142, 2, .29, .024, -.004),
             (158, 2, .25, .024, .01), (-165, 0, .22, .024, -.01), (178, 6, .30, .026, .004)]
    for k, (az, el, L, wd, drift) in enumerate(locks):
        a_, e_ = math.radians(az), math.radians(el)
        d = np.array([math.sin(a_) * math.cos(e_), -math.cos(a_) * math.cos(e_), math.sin(e_)])
        hit = fig.skin.tree.ray_cast(Vector(c0 + d * 0.3), Vector(-d))[0]
        p = np.array(hit) + d * 0.004; g_ = np.array([d[0], d[1], 0]); g_ /= np.linalg.norm(g_)
        vel = g_ * 0.55 + np.array([drift * 4, 0, 0.06]); o = len(P6); N = 8
        u0, u1 = (k * 5 % 8) / 8 + 0.004, (k * 5 % 8 + 1) / 8 - 0.004
        if rng.random() < 0.5: u0, u1 = u1, u0
        for i in range(N + 1):
            s_ = i / N
            q, nn, _ = fig.skin.near(p); gap = 0.0045 + 0.007 * math.sin(math.pi * min(s_ * 1.3, 1))
            dd = float(np.dot(p - q, nn))
            if dd < gap:
                p = p + nn * (gap - dd)
            side = np.array([-g_[1], g_[0], 0]); turn = 0.7 * math.sin(k * 2.4 + s_ * 2.2) * s_  # it twists as it hangs, so no lock is flat on to him
            side = side * math.cos(turn) + g_ * math.sin(turn); ww = wd * (0.45 + 0.55 * min(s_ * 4, 1))
            P6 += [p - side * ww, p + side * ww]; vv = -0.01 - 0.98 * s_
            U6 += [(u0, vv), (u1, vv)]
            vel = vel * 0.45 + np.array([drift, 0, -0.75]); vel /= np.linalg.norm(vel)
            p = p + (vel + side * 0.10 * math.sin(s_ * 5 + k)) * L / N
        F6 += [(o + i * 2, o + i * 2 + 1, o + i * 2 + 3, o + i * 2 + 2) for i in range(N)]
    P6 = np.array(P6)
    m.part("hairloose", P6, F6, np.array([U6[i] for x in F6 for i in x]), m.solid("Head", len(P6)), mat="Hair")
