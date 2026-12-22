"""What the vampires' clothes and hair are built with: coat tails on bones of their own, standing collars, belts, nails,
combed hair as one smooth mass."""
from kit import *

FRONT, BACK = 38.0, 142.0   # where the coat's bones hang, degrees round from the front


def suit(fig, path):
    """A bought suit as loose pieces, largest first: [(size, v, f, uv, W)]"""
    s = Garment(fig, path); c = components(len(s.v), s.f); fc = np.array([c[x[0]] for x in s.f])
    ks = sorted(np.unique(fc), key=lambda k: -(c == k).sum())
    return [(int((c == k).sum()), *s.pick(lambda q: fc == k)) for k in ks]


def ring(S, z, ang, cy, start=0.30):
    """How far the outside of S is from the middle at height z, in each direction (radians, 0 in front, his left first)."""
    r = []
    for a in ang:
        d = Vector((math.sin(a), -math.cos(a), 0)); o = Vector((0, cy, z))
        h = S.tree.ray_cast(o + d * start, -d)[0]
        r.append((h - o).length if h else np.nan)
    r = np.array(r); i = np.arange(len(r)); ok = ~np.isnan(r)
    return np.interp(i, i[ok], r[ok])


def tailored(m, v, W, wide=0.026, high=0.046, neck=0.085, sleeve=0.056, inset=0.0, hold=0.35, limit=0.012):
    """Shoulders cut by a tailor. A garment fitted to a body with its arms out keeps the bulge of the raised arm when the
    arm comes down: rounded, padded shoulders. So the cloth is laid on the hanging arm, given a straight line from the
    collar to the seam and a slim sleeve there, and turned back: wide, high: the seam point from the joint; m at 1.8."""
    J = m.fig.J; H = m.fig.C["height"] / 1.8; v = v.copy(); names = m.names
    for S, s in (("Left", 1), ("Right", -1)):
        B = m.arm.data.bones; h, a, e = (np.array(B[S + n].head_local) for n in ("Shoulder", "Arm", "ForeArm"))
        rot = lambda d: (lambda c, q: np.array([[c, 0, q], [0, 1, 0], [-q, 0, c]]))(math.cos(math.radians(d)), math.sin(math.radians(d)))
        dn = math.degrees(math.atan2(e[2] - a[2], abs(e[0] - a[0]))); R1 = rot(6 * s); t1 = h - R1 @ h; a1 = R1 @ a + t1
        R2 = rot((90 + dn - 8) * s) @ R1; t2 = a1 - R2 @ a; ax = R2 @ (e - a); L = np.linalg.norm(ax); ax /= L
        w1 = W[:, names.index(S + "Shoulder")]; w2 = W[:, [i for i, n in enumerate(names) if n.startswith((S + "Arm", S + "ForeArm", S + "Hand"))]].sum(1)
        M = np.eye(3)[None] * (1 - w1 - w2)[:, None, None] + R1[None] * w1[:, None, None] + R2[None] * w2[:, None, None]; T = w1[:, None] * t1 + w2[:, None] * t2
        p = np.einsum("nij,nj->ni", M, v) + T; x = p[:, 0] * s; on = v[:, 0] * s > 0.02
        # the sleeve: pulled in to its own width round the arm
        d = p - a1; al = d @ ax; r = d - al[:, None] * ax; n = np.linalg.norm(r, axis=1); r0 = (sleeve - 0.010 * np.clip(al / L, 0, 1)) * H - inset
        k = w2 * sstep(-0.09 * H, 0.0, al) * sstep(L * 1.25, L * 0.75, al) * on; n2 = np.where(n > r0, r0 + (n - r0) * hold, n); p = p + r * ((n2 / np.maximum(n, 1e-6) - 1) * k)[:, None]
        # the line of the shoulder, and the sleeve's head falling from its end
        x = p[:, 0] * s; xt, zt = abs(a1[0]) + wide * H, a1[2] + high * H; xs = neck * H; q = (np.abs(x - xs) < 0.02 * H) & on
        zs = p[q, 2].max() if q.any() else zt + 0.06 * H; line_ = np.where(x < xt, zs + (zt - zs) * np.clip((x - xs) / (xt - xs), 0, 1), zt - (np.maximum(x - xt, 0) / (0.020 * H)) ** 2 * 0.030 * H) - inset
        g = 0.005 * H; z = p[:, 2]; low = -g * np.logaddexp(-z / g, -line_ / g); p[:, 2] = np.where(on & (x > xs), z + (low - z) * sstep(xs, xs + 0.03 * H, x), z)
        xo = xt + limit * H - inset; x = p[:, 0] * s; lim = -g * np.logaddexp(-x / g, -xo / g); near = on * sstep(a1[2] - 0.20 * H, a1[2] - 0.08 * H, p[:, 2]) * w2
        p[:, 0] += (lim - x) * near * s
        v = np.where(on[:, None], np.linalg.solve(M, (p - T)[..., None])[..., 0], v)
    return v


class Tails:
    """The coat below the waist: a left and a right panel, open in front and slit behind, outside and lining."""
    def __init__(s, fig, z0, z1, cy, wide):
        s.fig, s.z0, s.z1, s.cy, s.wide = fig, z0, z1, cy, wide
        s.zk = fig.J["l-knee"][2] + 0.03 if z1 < fig.J["l-knee"][2] - 0.1 else (z0 + z1) / 2 - 0.05
        for n, a in (("CoatFL", FRONT), ("CoatBL", BACK), ("CoatBR", -BACK), ("CoatFR", -FRONT)):
            q = math.radians(a); d = np.array([math.sin(q), -math.cos(q) * 0.8, 0]); at = lambda z, r: np.array([0, cy, z]) + d * r
            fig.bone(n + "1", "Hips", at(z0 - 0.02, wide * 0.95), at(s.zk, wide * 1.25)); fig.bone(n + "2", n + "1", at(s.zk, wide * 1.25), at(z1, wide * 1.45))

    def weights(s, names, P, ang, top, topW):
        W = np.zeros((len(P), len(names))); z = P[:, 2]; a = np.degrees(ang)
        hang = sstep(s.z0 + 0.0, s.z0 - 0.20, z); left = np.where(z > s.vent, sstep(-14, 14, np.where(np.abs(a) > 90, np.sign(a) * (180 - np.abs(a)), a)), (a > 0) * 1.0)
        front = sstep(118, 62, np.abs(a)); low = sstep(s.zk + 0.14, s.zk - 0.14, z)
        for n, k in (("FL", front * left), ("FR", front * (1 - left)), ("BL", (1 - front) * left), ("BR", (1 - front) * (1 - left))):
            W[:, names.index("Coat" + n + "1")] = hang * k * (1 - low); W[:, names.index("Coat" + n + "2")] = hang * k * low
        T = np.array([top.interp(p, topW) for p in P])
        return W + T * (1 - hang)[:, None]

    def make(s, m, S, SW, gap, vent=0.35, flare=0.05, folds=0.012, cols=11, rows=9, lap=0.0, seed=0.0, clear=0.020, name="tail", offset=0.0):
        """gap(d, side) -> degrees the front edge is from the middle, d 0 at the waist .. 1 at the hem."""
        fig = s.fig; s.vent = s.z0 - vent * (s.z0 - s.z1)
        body = np.unique(np.concatenate([np.array(fig.faces[i]) for i in fig.bodyf])); V = fig.v[body]; t, ad = along_arm(V, fig.J)
        V = V[(np.abs(V[:, 0]) < 0.36 * fig.C["height"] / 1.8) & ~((ad < 0.085) & (np.abs(V[:, 0]) > 0.2))]
        d = np.linspace(0, 1, rows) ** 0.9; zs = s.z0 + (s.z1 - s.z0) * d
        full = np.radians(np.linspace(-180, 180, 73)); D = np.stack([np.sin(full), -np.cos(full)], 1)
        base = ring(S, s.z0 + 0.004, full, s.cy, 0.36 * fig.C["height"] / 1.8) + offset
        last = base; R = []
        for i, z in enumerate(zs):
            q = V[np.abs(V[:, 2] - z) < 0.03][:, :2] - [0, s.cy]
            r = (q @ D.T).max(0) + clear + 0.012 * d[i] if len(q) else last
            r = np.maximum(r, last + (0.0 if i else 0)); r = np.minimum(r, last + 0.05)
            if i:
                r = np.maximum(r, last + flare * (d[i] - d[i - 1])); r[:-1] = np.stack([np.roll(r[:-1], k) for k in range(-3, 4)]).mean(0); r[-1] = r[0]
            else:
                r = base
            R.append(r); last = r
        out = []
        for sd in (1, -1):
            P, A, U = [], [], []
            for i, z in enumerate(zs):
                g0 = gap(d[i], sd); back = 180 + lap * sstep(0.0, 0.1, d[i] - vent) * (sd > 0) - (0 if sd > 0 else 0)
                c = np.linspace(0, 1, cols); a = np.radians(sd * (g0 + (back - g0) * c))
                r = np.interp(np.abs(a) if sd > 0 else -np.abs(a), full, R[i]) if abs(a).max() <= math.pi + 1e-6 else np.interp((a + math.pi) % (2 * math.pi) - math.pi, full, R[i])
                k = d[i] ** 1.15; w = a * 7 + seed
                fold = folds * k * (np.sin(w) + 0.6 * np.sin(a * 12 + 1.7 + seed + d[i]) + 0.35 * np.sin(a * 19 + seed * 2)) * np.minimum(1, np.minimum(c, 1 - c) * 5 + 0.08)
                r = r + fold + (0.007 if gap(0, 1) < 0 and sd > 0 else 0.0) * sstep(0.22, 0.06, c) + 0.004 * (sd > 0) * (lap > 0) * sstep(0.1, 0.0, 1 - c) * (d[i] > vent)
                sag = 0.012 * np.sin(a * 2.5 + seed) * d[i] ** 3 * np.minimum(1, np.minimum(c, 1 - c) * 5)
                P += list(np.stack([np.sin(a) * r, s.cy - np.cos(a) * r, z + sag], 1)); A += list(np.clip(a, -math.pi, math.pi)); U += [(cc, dd) for cc, dd in zip(c, np.full(cols, d[i]))]
            P, A, U = np.array(P), np.array(A), np.array(U)
            F = [(i * cols + j, (i + 1) * cols + j, (i + 1) * cols + j + 1, i * cols + j + 1) for i in range(rows - 1) for j in range(cols - 1)]
            o = new_mesh("t", P, F); x = len(F) // 2; n = np.array(o.data.polygons[x].normal); c0 = np.array(o.data.polygons[x].center) - [0, s.cy, 0]; bpy.data.objects.remove(o)
            if n @ (c0 * [1, 1, 0]) < 0:
                F = [f[::-1] for f in F]
            nn = vnormals(P, F); cc = U[:, 0]
            edge = np.minimum(np.minimum(cc, 1 - cc) * 10, (1 - U[:, 1]) * 10).clip(0, 1)
            inner = P - nn * (0.0012 + 0.005 * edge)[:, None]
            W = s.weights(m.names, P, A, S, SW); L = "L" if sd > 0 else "R"
            uv = lambda F_: np.array([U[i] for f in F_ for i in f])
            m.part(name + L, P, F, uv(F), W, None, None, None)
            Fi = [f[::-1] for i, f in enumerate(F) if i // (cols - 1) >= 1]
            Pi, Fi2, src = compact(inner, Fi, list(range(len(P))))
            m.part("lining" + L, Pi, Fi2, np.array([U[src[i]] for f in Fi2 for i in f]), W[src], None, None, None)
            out.append((P, F))
        return out


def stand(m, S, SW, neck, height, start=42.0, rx=0.078, ry=0.080, lean=0.022, cols=21, peak=0.35, name="stand", cy=0.0, sink=0.014):
    """A collar that stands up round the neck, open in front: outside and inside."""
    P, U = [], []; rows = 5
    for j in range(cols):
        c = j / (cols - 1); a = math.radians(start + (360 - 2 * start) * c); d = np.array([math.sin(a), -math.cos(a)])
        e = [neck[0] + d[0] * rx, neck[1] + cy + d[1] * ry]
        h = S.tree.ray_cast(Vector((e[0], e[1], neck[2] + 0.12)), Vector((0, 0, -1)))[0]
        zb = (h.z if h else neck[2] - 0.05) - sink; P.append((e, d, zb)); U.append(c)
    zb = np.array([p[2] for p in P]); zb = np.convolve(np.r_[zb[0], zb[0], zb, zb[-1], zb[-1]], np.ones(5) / 5, "valid")
    V, UV = [], []
    for j, (e, d, _) in enumerate(P):
        c = U[j]; end = 1 - min(c, 1 - c) * 2            # 1 at the front ends, 0 behind
        H = height * (1 + peak * end ** 2)
        for i in range(rows):
            t = i / (rows - 1); L = lean * (0.25 * t + 0.75 * t * t) * (1 + 0.8 * end)
            V.append((e[0] + d[0] * L, e[1] + d[1] * L - 0.010 * t * end, zb[j] + (H + sink) * t)); UV.append((c, t))
    V = np.array(V); F = [(j * rows + i, j * rows + i + 1, (j + 1) * rows + i + 1, (j + 1) * rows + i) for j in range(cols - 1) for i in range(rows - 1)]
    n = vnormals(V, F); mid = V[(cols // 2) * rows + 1] - np.array([neck[0], neck[1], neck[2]])
    if n[(cols // 2) * rows + 1] @ (mid * [1, 1, 0]) < 0:
        F = [f[::-1] for f in F]; n = -n
    W = np.array([S.interp(p, SW) for p in V]); UV = np.array(UV); t = UV[:, 1]; e = np.minimum(UV[:, 0], 1 - UV[:, 0])
    m.part(name, V, F, np.array([UV[i] for f in F for i in f]), W)
    I = V - n * (0.0045 * np.minimum(1, np.minimum((1 - t) * 4, e * 14)) + 0.0006)[:, None]; Fi = [f[::-1] for f in F]
    m.part(name + "in", I, Fi, np.array([UV[i] for f in Fi for i in f]), W)


def belt(m, S, SW, z, half, cy, gap=0.004, n=26, name="belt", start=0.30):
    a = np.linspace(0, 2 * np.pi, n, endpoint=False); P = []
    r = np.maximum(ring(S, z + half * 0.6, a, cy, start), ring(S, z - half * 0.6, a, cy, start))
    for h, g in ((-half, 0), (-half * 0.85, gap), (half * 0.85, gap), (half, 0)):
        P += list(np.stack([np.sin(a) * (r + g), cy - np.cos(a) * (r + g), np.full(n, z + h)], 1))
    P = np.array(P); F, U = [], []
    for i in range(3):
        for j in range(n):
            k = (j + 1) % n; F.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j)); U += [(j / n, i / 3), ((j + 1) / n, i / 3), ((j + 1) / n, (i + 1) / 3), (j / n, (i + 1) / 3)]
    m.outward(m.part(name, P, F, np.array(U), np.array([S.interp(p, SW) for p in P])), (0, cy, z))
    return cy - r[0] - gap


def box(m, name, c, s, W):
    """A small plate with bevelled front edges, facing forward."""
    x, y, z = s; P = [(-x, y, -z), (x, y, -z), (x, y, z), (-x, y, z), (-x, -y * .3, -z), (x, -y * .3, -z), (x, -y * .3, z), (-x, -y * .3, z), (-x * .8, -y, -z * .8), (x * .8, -y, -z * .8), (x * .8, -y, z * .8), (-x * .8, -y, z * .8)]
    F = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 9, 8), (5, 6, 10, 9), (6, 7, 11, 10), (7, 4, 8, 11), (8, 9, 10, 11)]
    P = np.array(P) + c
    m.outward(m.part(name, P, F, np.array([(P[i][0] - c[0] + P[i][1] - c[1], P[i][2] - c[2]) for f in F for i in f]), np.tile(W, (len(P), 1))), c)


def buttons(m, at, S, SW, r=0.011, name="button"):
    """Domed buttons at (x, z) on the front of S."""
    P, F, U, W = [], [], [], []
    for x, z in at:
        h = S.tree.ray_cast(Vector((x, -0.9, z)), Vector((0, 1, 0)))
        if h[0] is None:
            continue
        n = np.array(h[1]); n = n if n[1] < 0 else -n; c = np.array(h[0]); u = np.cross(n, [0, 0, 1]); u /= np.linalg.norm(u); w = np.cross(u, n); o = len(P)
        for q, up in ((1.0, 0.0), (0.92, 0.0040), (0.55, 0.0055)):
            for k in range(8):
                b = k / 8 * 2 * math.pi; P.append(c + (u * math.cos(b) + w * math.sin(b)) * r * q + n * (up * r / 0.011 + 0.0005)); U.append((0.5 + q * .5 * math.cos(b), 0.5 + q * .5 * math.sin(b)))
        P.append(c + n * 0.0058 * r / 0.011); U.append((0.5, 0.5))
        for i in range(2):
            for k in range(8):
                F.append((o + i * 8 + k, o + i * 8 + (k + 1) % 8, o + i * 8 + 8 + (k + 1) % 8, o + i * 8 + 8 + k))
        F += [(o + 16 + k, o + 16 + (k + 1) % 8, o + 24) for k in range(8)]
        W += [S.interp(c, SW)] * 25
    P = np.array(P); ob = new_mesh("t", P, F); bad = ob.data.polygons[0].normal.y > 0.2 or ob.data.polygons[-1].normal.y > 0; bpy.data.objects.remove(ob)
    F = [f[::-1] for f in F] if bad else F
    m.part(name, P, F, np.array([U[i] for f in F for i in f]), np.array(W))


def nails(m, L=0.022, wide=0.0062):
    """A long pointed nail on every finger, curving a little to the palm."""
    J = m.fig.J; P, F, U, W = [], [], [], []
    for S, a in (("Left", "l"), ("Right", "r")):
        g = lambda k: J[f"{a}-{k}"]
        back = np.cross(g("finger-2-1") - g("hand"), g("finger-5-1") - g("hand")); back /= np.linalg.norm(back); back = back if back[2] > 0 else -back
        for i in range(1, 6):
            p, q = g(f"finger-{i}-3"), g(f"finger-{i}-4"); d = q - p; n = np.linalg.norm(d); d /= n
            up = back - d * (back @ d); up /= np.linalg.norm(up)
            if i == 1:  # the thumb lies turned
                w1 = g("finger-1-2") - g("finger-1-1"); s = np.cross(d, w1 / np.linalg.norm(w1)); up = up * 0.6 + np.cross(d, up) * (0.8 if a == "r" else -0.8); up /= np.linalg.norm(up)
            sd = np.cross(d, up); o = len(P); w_ = wide * (1.25 if i == 1 else 0.85 if i == 5 else 1.0)
            r = m.fig.v[:13380] - q; al = r @ d; near = (np.linalg.norm(r - al[:, None] * d, axis=1) < 0.016) & (np.abs(al) < 0.022) ; tip = al[near].max(); top = lambda t: max(((r[near] @ up)[np.abs(al[near] - t) < 0.006]).max(initial=0.002), 0.002)
            for t, k, h in ((tip - 0.013, 0.85, top(tip - 0.012) + 0.0004), (tip - 0.004, 1.0, top(tip - 0.006) + 0.0012), (tip + L * 0.45, 0.62, 0.0024)):
                c = q + d * t + up * h; P += [c - sd * w_ * k - up * 0.0022, c + up * 0.0012, c + sd * w_ * k - up * 0.0022, c - up * 0.0028]
            P.append(q + d * (tip + L) - up * 0.0035)
            for j in range(2):
                for k in range(4):
                    F.append((o + j * 4 + k, o + j * 4 + (k + 1) % 4, o + j * 4 + 4 + (k + 1) % 4, o + j * 4 + 4 + k)); U += [(k / 4, j / 3), ((k + 1) / 4, j / 3), ((k + 1) / 4, (j + 1) / 3), (k / 4, (j + 1) / 3)]
            for k in range(4):
                F.append((o + 8 + k, o + 8 + (k + 1) % 4, o + 12)); U += [(k / 4, .67), ((k + 1) / 4, .67), (k / 4 + .1, 1)]
            row = np.zeros(len(m.names)); row[m.names.index(f"{S}Hand{('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')[i - 1]}3")] = 1; W += [row] * 13
    ob = m.part("nails", np.array(P), F, np.array(U), np.array(W)); m.outward(ob)


# ------------------------------------------------------------------------------------------------ hair
def scalp(fig):
    """The head without its ears, to lay hair on."""
    e = fig.J["l-eye"]; v = fig.v[:13380]; hd = v[:, 2] > fig.J["neck"][2] - 0.02
    ear = np.zeros(len(v), bool); H = (fig.v[:13380, 2].max() - e[2]) / 0.12
    w = np.abs(v[:, 0]); y = v[:, 1] - e[1]; z = v[:, 2] - e[2]
    ear = (w > 0.0665 * H) & (y > 0.050 * H) & (y < 0.135 * H) & (z < 0.050 * H) & (z > -0.062 * H)
    fs = [fig.faces[i] for i in fig.bodyf if all(hd[j] for j in fig.faces[i]) and not any(ear[j] for j in fig.faces[i])]
    return Surface(v, fs)


def combed(m, front, thick, nape, sides=70.0, N=23, M=15, wave=0.0014, name="mane", low=0.0, end=0.94):
    """Hair combed straight back as one mass. Every strand runs in a plane through the line between the ears: from the
    hairline over the skull to the nape. front(f) -> degrees up from straight ahead where the hair begins; f: -1 his right .. 1 his left."""
    fig = m.fig; J = fig.J; e = (J["l-eye"] + J["r-eye"]) / 2; H = (fig.v[:13380, 2].max() - e[2]) / 0.12; S = scalp(fig)
    c = np.array([0, e[1] + 0.092 * H, e[2] - 0.004 * H])                                     # between the ears
    ts = np.r_[0, 0.018, 0.05, np.linspace(0.11, 1, M - 3)]; P = np.zeros((N, M, 3)); D = np.zeros((N, M, 3)); ok = np.zeros((N, M), bool); R = np.zeros((N, M))
    for i, f in enumerate(np.linspace(-1, 1, N)):
        ph = math.radians(sides) * f * (0.90 + 0.10 * abs(f))
        a0 = math.radians(front(f)); a1 = math.radians(nape(f))
        for j, t in enumerate(ts):
            a = a0 + (a1 - a0) * t; x = np.array([math.sin(ph), -math.cos(a) * math.cos(ph), math.sin(a) * math.cos(ph)]); D[i, j] = x
            h = S.tree.ray_cast(Vector(c + x * 0.4), Vector(-x))[0]
            if h is not None and (np.array(h) - c) @ x > 0.045 * H:  # (not through the hole of the ear)
                R[i, j] = (np.array(h) - c) @ x; ok[i, j] = True
    from scipy.ndimage import gaussian_filter
    r = np.where(ok, R, np.median(R[ok]))
    for _ in range(300):  # over the ears the skull goes on as round as it is beside them
        r = np.where(ok, R, gaussian_filter(r, 1.0, mode="nearest"))
    r = np.maximum(gaussian_filter(r, 0.6, mode="nearest"), r)
    f = np.linspace(-1, 1, N)[:, None]; t = ts[None, :]
    edge = np.minimum(np.clip(t / 0.16, 0, 1) ** 0.75, sstep(1.0, end, t)) * np.clip((1 - np.abs(f)) / 0.16, 0, 1) ** 0.7
    lock = wave * (np.sin(f * 17 + 1.0) + 0.7 * np.sin(f * 31 + t * 1.5)) * edge
    r = r + (thick(f, t) * H + lock) * edge - 0.0006 * (1 - edge) ** 3 + low
    V = (c + D * r[..., None]).reshape(-1, 3); idx = lambda i, j: i * M + j
    F = [(idx(i, j), idx(i + 1, j), idx(i + 1, j + 1), idx(i, j + 1)) for i in range(N - 1) for j in range(M - 1)]
    n = vnormals(V, F); F = F if n[idx(N // 2, M // 2)] @ (V[idx(N // 2, M // 2)] - c) > 0 else [x[::-1] for x in F]
    U = np.stack(np.broadcast_arrays((f + 1) / 2, t), -1).reshape(-1, 2)
    ob = m.part(name, V, F, np.array([U[k] for x in F for k in x]), m.solid("Head", len(V)))
    return S, c, H


def fall(m, path, wide, thick, W, name, sides=14, cut=0.5, wave=0.05, squash=lambda t: 1.0, dirs=None):
    """A long straight mass of hair: rings (flat ovals) along `path`; wide, thick: functions of 0..1; W(points) weights."""
    p = np.array(path, float); n = len(p); V, U = [], []
    tan = np.gradient(p, axis=0); tan /= np.linalg.norm(tan, axis=1)[:, None]
    for i in range(n):
        t = i / (n - 1); out = np.array((dirs[i] if dirs is not None else (0, 1, 0)), float); out -= tan[i] * (out @ tan[i]); out /= np.linalg.norm(out); sd = np.cross(tan[i], out)
        for k in range(sides):
            a = 2 * math.pi * k / sides; ca, sa = math.cos(a), math.sin(a)
            wv = wave * (1 - 0.9 * t ** 3); q = 1 + wv * math.sin(a * 5 + 1.3) + wv * 0.6 * math.sin(a * 9 + t * 2)
            V.append(p[i] + sd * ca * wide(t) * q + out * np.sign(sa) * abs(sa) ** 0.8 * thick(t) * q); U.append((k / sides, t))
    V = np.array(V); F, UU = [], []
    for i in range(n - 1):
        for k in range(sides):
            b = (k + 1) % sides; F.append((i * sides + k, i * sides + b, (i + 1) * sides + b, (i + 1) * sides + k)); UU += [(k / sides, i / (n - 1)), ((k + 1) / sides, i / (n - 1)), ((k + 1) / sides, (i + 1) / (n - 1)), (k / sides, (i + 1) / (n - 1))]
    o = (n - 1) * sides; F.append(tuple(o + k for k in range(sides))); UU += [(k / sides, 1.0) for k in range(sides)]
    ob = m.part(name, V, F, np.array(UU), W(V)); m.outward(ob)
    return ob


def lay_on(ob, sides, names, dirs, gap=0.004):
    """Hair that would sink into the coat is lifted off it, ring by ring, the way each ring faces."""
    trees = [Surface(coords(o.data), [tuple(q.vertices) for q in o.data.polygons]).tree for o in (bpy.data.objects["P_" + n] for n in names)]
    V = coords(ob.data); n = len(V) // sides; push = np.zeros(n); D = np.array(dirs, float); D /= np.linalg.norm(D, axis=1)[:, None]
    for i in range(n):
        d = Vector(D[i])
        for v in V[i * sides:(i + 1) * sides]:
            for t in trees:
                h = t.ray_cast(Vector(v) + d * 0.20, -d, 0.20 + gap)[0]
                if h is not None:
                    push[i] = max(push[i], (h - Vector(v)).dot(d) + gap)
    push = np.minimum(push, 0.09)
    for _ in range(2):
        push = np.maximum(push, np.convolve(np.r_[push[0], push, push[-1]], [0.3, 0.4, 0.3], "valid"))
    set_coords(ob.data, V + np.repeat(push[:, None] * D, sides, 0))


# ------------------------------------------------------------------------------------------------ him or her
def flesh(m, T, chest=0.13, round_=0.115, hand_from=1.80, fang=0.0185, fx=0.0150, wide=0.0046, nail=0.022, nailw=0.0062, front=None, tuck=0.012, throat=0.085):
    """Head and neck down into the collar, hands, eyes, teeth, nails."""
    fig = m.fig; J = fig.J; N = J["neck"]; X, Y, Z = fig.v.T; t, ad = along_arm(fig.v, J); H = fig.C["height"] / 1.8
    own = fig.W[:, [m.names.index(b) for b in ("Head", "Jaw", "neck", "LipLeft", "LipRight", "BrowLeft", "BrowRight")]].sum(1) > 0.5
    keep = lambda j: Z[j] > N[2] + 0.03 * H or own[j] or (abs(X[j]) < 0.062 * H and Y[j] < N[1] and Z[j] > N[2] - throat * H) or (np.hypot(X[j], Y[j] - N[1]) < round_ * H and Z[j] > N[2] - 0.05 * H) or (front is not None and Y[j] < N[1] and Z[j] > N[2] - chest * H and abs(X[j]) < front(Z[j] - N[2]) * H)
    v0 = fig.v
    if tuck:  # where the skin runs on under the collar it draws in, so that it never comes through
        q = v0 - [0, N[1], 0]; r = np.hypot(q[:, 0], q[:, 1]); d = tuck * H * sstep(N[2] + 0.022 * H, N[2] - 0.005 * H, Z + 0.35 * (Y - N[1])) * (1 - np.clip(1.6 * fig.W[:, [m.names.index(b) for b in ("Head", "Jaw")]].sum(1), 0, 1)) * (Z > N[2] - 0.12 * H)
        fig.v = v0 - np.c_[q[:, 0] / np.maximum(r, 1e-4) * d, q[:, 1] / np.maximum(r, 1e-4) * d, np.zeros(len(r))]
    m.head([i for i in fig.bodyf if all(keep(j) for j in fig.faces[i])], T["head"]); fig.v = v0
    for S, x in (("Left", 1), ("Right", -1)):
        a, g, u, old = fig.take([i for i in fig.bodyf if all(X[j] * x > 0.30 * H and t[j] > hand_from and ad[j] < 0.40 * H for j in fig.faces[i])])
        tip = sstep(0.08 * H, 0.13 * H, np.linalg.norm(a - J["l-hand"] * [x, 1, 1], axis=1))
        m.part("hand" + S, a, g, u, fig.W[old], T["hand"], 0.45 * tip, lambda v, n: np.zeros(len(v)), sub=1)
    m.eyes(E=12); m.teeth(fang=fang, x=fx, wide=wide, low=0.42); row_of_teeth(m, fx); nails(m, nail, nailw)


def row_of_teeth(m, fx):
    """The teeth from the base sit too deep to be seen past the lips: two curved rows in front take their place."""
    fig = m.fig
    for nm, g, bone in (("teethU", "helper-upper-teeth", "Head"), ("teethL", "helper-lower-teeth", "Jaw")):
        bpy.data.objects.remove(bpy.data.objects["P_" + nm]); t = fig.v[fig.grp[g]]; up = nm[-1] == "U"; H = fig.C["height"] / 1.8
        w = fx * (1.25 if up else 1.05); y0 = t[:, 1].min() + (-0.0004 if up else 0.0022); e = t[:, 2].min() if up else t[:, 2].max(); d = 1 if up else -1; k = t[np.abs(np.abs(t[:, 0]) - fx) < 0.003]
        back = max((k[:, 1].min() if len(k) else y0 + 0.004) - t[:, 1].min(), 0.001); P, U = [], []
        for c in np.linspace(-1, 1, 11):
            for r in (0, 0.5, 1):
                P.append((c * w, y0 + back * (c * 1.25) ** 2 + 0.0015 * r, e + d * (0.0095 * r - (0.0028 if up else 0.0004)) * H)); U.append((c * 0.5 + 0.5, r))
        P = np.array(P); F = [(i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3) for i in range(10) for j in range(2)]; n = vnormals(P, F)
        F = F if n[16][1] < 0 else [f[::-1] for f in F]
        m.part(nm, P, F, np.array([U[i] for f in F for i in f]), m.solid(bone, len(P)))


def slim(m, v, k=0.80):
    """Trousers under a long coat are cut close, so that a stride does not push them through it."""
    J = m.fig.J; v = v.copy()
    for s, a in ((1, "l"), (-1, "r")):
        h, n = J[a + "-upper-leg"] * 1.0, J[a + "-knee"] * 1.0; d = n - h; L = np.linalg.norm(d); d /= L; r = v - h; al = r @ d; r = r - al[:, None] * d; on = v[:, 0] * s > 0
        q = (1 - k) * sstep(0.98 * L, 0.72 * L, al) * on * np.clip(sstep(-0.02, 0.03, r[:, 0] * s) + sstep(-0.01, 0.04, r[:, 1]), 0, 1); v = v - r * q[:, None]
    return v


def upper(m, piece, z0, target, arms=0.33, keep=0.5, gap=0.0, cut_=None):
    """The top of a bought jacket, cut off level at the waist. Returns its surface and weights before thinning."""
    v, f, uv, W = piece[1:]
    if gap:
        v = v + vnormals(v, f) * gap
    if cut_ is not None:
        v = tailored(m, v, W, **cut_)
    v, f, uv, W = cut(v, f, uv, W, np.maximum(v[:, 2] - z0, np.abs(v[:, 0]) - arms))
    b, _ = border(f); k = np.zeros(len(v)); k[b] = keep
    m.part("coat", v, f, uv, W, target, k, lambda a, n: np.zeros(len(a)), sub=0)
    return Surface(v, f), W


def shell(m, name, idx, off, target, d=None, sub=0, keep=0.4, soft_=6, W=None):
    """Cloth close to the body: some of its faces, a little off the skin, drawn smooth; d (per base vertex) >= 0 stays."""
    fig = m.fig; v, f, uv, old = fig.take(idx); W = fig.W[old]
    n = vnormals(v, f); o = off[old] if isinstance(off, np.ndarray) else off
    if d is not None:
        v = np.c_[v, np.asarray(o) * np.ones(len(v))]; v, f, uv, W = biggest_all(*cut(v, f, uv, W, d[old])); o = v[:, 3]; v = v[:, :3]; n = vnormals(v, f)
    b, _ = border(f); w = np.ones(len(v)); w[b] = 0
    v = smooth(v + n * np.asarray(o).reshape(-1, 1), edge_list(f), 0.5, soft_, w); v = fig.skin.clear(v, np.asarray(o) * 0.75)
    k = np.zeros(len(v)); k[b] = keep
    m.part(name, v, f, uv, W, target, k, lambda a, n_: np.zeros(len(a)), sub=sub)
    return Surface(v, f), W


def biggest_all(v, f, uv, W):
    return v, f, uv, W


def shoes(m, path, target, rise=9.0):
    g = Garment(m.fig, path); c = components(len(g.v), g.f); size = {r: (c == r).sum() for r in np.unique(c)}
    v, f, uv, W = g.pick(lambda q: np.array([size[c[x[0]]] > 100 for x in g.f]) & (q[:, 2] < rise))
    v[:, 2] = np.maximum(v[:, 2], 0.0)
    m.part("shoes", v, f, uv, W, target, None, lambda a, n: np.zeros(len(a)), sub=0)
