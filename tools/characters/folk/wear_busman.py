"""Walter, driver of the number 14: a dark blue uniform overcoat buttoned to the chest with silver, light shirt, black tie, a
peaked cap low over his eyes."""
from tailor import *

SUIT = "suits01/clothes/toigo_male_double-breasted_suit"


def side_bones(fig):
    J = fig.J; global T_
    T_ = Tails(fig, J["spine-3"][2] - 0.03, J["l-knee"][2] + 0.05, 0.0, 0.18)


def cap(m, S, c, H):
    """Crown, band and peak."""
    J = m.fig.J; e = (J["l-eye"] + J["r-eye"]) / 2; n = 24; a = np.linspace(0, 2 * np.pi, n, endpoint=False); d = np.stack([np.sin(a), -np.cos(a)], 1)
    cy = e[1] + 0.088 * H; tilt = lambda y: -0.10 * (y - cy)                       # low in front
    zb = e[2] + 0.050 * H; r = ring(S, zb + 0.006, a, cy, 0.25) + 0.0055; fr = np.maximum(0, np.cos(a))
    rows = [(r - 0.004, 0.000), (r, 0.000), (r + 0.0005, 0.017), (r + 0.001, 0.034), (r + 0.017, 0.056 + 0.014 * fr), (r + 0.020, 0.064 + 0.018 * fr), (r * 0.80, 0.074 + 0.020 * fr), (r * 0.40, 0.076 + 0.014 * fr)]
    P = np.concatenate([np.c_[d * np.asarray(q)[:, None] + [0, cy], np.full(n, zb) + np.asarray(z)] for q, z in rows] + [np.array([[0, cy, zb + 0.080]])]); P[:, 2] -= tilt(P[:, 1]) * -1 * 1.0 * 0 + 0.10 * (cy - P[:, 1])
    F, U = [], []
    for i in range(len(rows) - 1):
        for j in range(n):
            k = (j + 1) % n; F.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j)); U += [(j / n, i / 8), ((j + 1) / n, i / 8), ((j + 1) / n, (i + 1) / 8), (j / n, (i + 1) / 8)]
    o = (len(rows) - 1) * n
    for j in range(n):
        F.append((o + j, o + (j + 1) % n, len(P) - 1)); U += [(j / n, 7 / 8), ((j + 1) / n, 7 / 8), (j / n, 1)]
    m.outward(m.part("cap", P, F, np.array(U), m.solid("Head", len(P))), (0, cy, zb + 0.03))
    # the peak: down over the brows
    q, F, U = [], [], []; w = np.radians(np.linspace(-62, 62, 13))
    for up in (0.0022, -0.0022):
        for t in (0, 0.5, 1.0):
            for b in w:
                rr = np.interp(b % (2 * math.pi), np.r_[a, 2 * math.pi], np.r_[r, r[0]]) + 0.001; L = 0.056 * H * math.cos(b / math.radians(62) * math.pi / 2) ** 0.55
                y = cy - math.cos(b) * rr - L * t; q.append((math.sin(b) * (rr + 0.006 * t), y, zb + 0.004 + up * (1 - 0.6 * t) - 0.10 * (cy - (cy - math.cos(b) * rr)) - L * t * 0.62 - 0.012 * t * math.sin(b) ** 2)); U.append(((b + 1.1) / 2.2, t))
    k = len(w)
    for s in (0, 1):
        for i in range(2):
            for j in range(k - 1):
                x = s * 3 * k + i * k + j; f = (x, x + k, x + k + 1, x + 1); F.append(f if s == 0 else f[::-1])
    for j in range(k - 1):
        x = 2 * k + j; F.append((x, x + 3 * k, x + 3 * k + 1, x + 1))
    ob = m.part("peak", np.array(q), F, np.array([U[i] for f in F for i in f]), m.solid("Head", len(q)))
    if ob.data.polygons[k // 2].normal.z < 0:
        ob.data.flip_normals()
    yf = cy - r[0] - 0.004; zf = zb + 0.044 - 0.10 * (cy - yf)
    box(m, "badge", [0, yf - 0.0095, zf + 0.004], (0.019, 0.005, 0.021), m.solid("Head", 1)[0])


def dress(fig, arm, C):
    m = Maker(fig, arm); J = fig.J; T = C["tris"]; N = J["neck"]; S = suit(fig, SUIT); by = lambda n: next(p for p in S if p[0] == n)
    top, topW = upper(m, by(1694), T_.z0, T["coat"], gap=0.002, cut_={"neck": 0.105})
    out = T_.make(m, top, topW, lambda d, sd: (-6.0 if sd > 0 else 4.0) + 10 * max(0, d - 0.3), vent=0.40, flare=0.075, folds=0.010, rows=7, seed=0.2)
    v, f, uv, W = by(1717)[1:]; v = slim(m, v); m.part("trousers", v, f, uv, W, T["trousers"], None, lambda a, n: np.zeros(len(a)), sub=0)
    v, f, uv, W = by(130)[1:]; v = v + vnormals(v, f) * 0.001; m.part("shirt", v, f, uv, W, None, None, lambda a, n: np.zeros(len(a)), sub=0)
    v, f, uv, W = by(480)[1:]; m.part("tie", v, f, uv, W, T["tie"], None, lambda a, n: np.zeros(len(a)), sub=0)
    z = T_.z0
    buttons(m, [(s * 0.052, z + k) for s in (1, -1) for k in (0.015, 0.105, 0.195)], top, topW, 0.0125)
    shoes(m, C["shoes"], T["shoes"])
    flesh(m, T, fang=0.0185)
    line = lambda f: np.interp(abs(f), [0, 0.10, 0.28, 0.45, 0.62, 0.78, 0.90, 1.0], [36, 37, 40, 39, 32, 20, 8, -4])
    s, c, H = combed(m, line, lambda f, t: 0.0045 * np.ones(np.broadcast_shapes(np.shape(f), np.shape(t))), lambda f: 204 - 14 * abs(f) ** 2, sides=69, N=25, M=13, wave=0.0006)
    cap(m, s, c, H)
