"""The doorman, stage 1: he is sculpted. Head and shoes are the coat vampire's, reshaped (source/doorman/base.npz); coat,
shirt, tie, trousers and hands are new, built as fields of distances and skinned.
usage: sculpt.py <base.npz> <work folder> [cell of the coat, metres]"""
import sys, os, numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage as nd
from skimage.measure import marching_cubes
from body import *
BASE, W = sys.argv[1:3]; CELL = float(sys.argv[3]) if len(sys.argv) > 3 else .004
F = np.float32
from scipy.interpolate import PchipInterpolator
def soft(v, x, y): return PchipInterpolator(x, y)(np.clip(v, x[0], x[-1]))
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))


class Grid:
    def __init__(s, lo, hi, h):
        s.lo = np.array(lo, float); s.h = h; s.n = np.ceil((np.array(hi) - lo) / h).astype(int) + 1
        s.ax = [(s.lo[i] + np.arange(s.n[i]) * h).astype(F) for i in range(3)]; s.d = np.full(s.n, 9, F)

    def box(s, lo, hi):
        a = np.clip(np.floor((np.array(lo) - s.lo) / s.h).astype(int), 0, s.n); b = np.clip(np.ceil((np.array(hi) - s.lo) / s.h).astype(int) + 1, 0, s.n)
        return tuple(slice(i, j) for i, j in zip(a, b))

    def at(s, b=None):
        a = s.ax if b is None else [q[k] for q, k in zip(s.ax, b)]
        return a[0][:, None, None], a[1][None, :, None], a[2][None, None, :]

    def skin(s):
        v, f, n, _ = marching_cubes(s.d, 0.0, spacing=(s.h,) * 3); g = np.stack([nd.map_coordinates(q, (v / s.h).T, order=1) for q in np.gradient(s.d, s.h)], 1)
        return v + s.lo, f, g / (np.linalg.norm(g, axis=1)[:, None] + 1e-9)


def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)


def seg(X, Y, Z, a, b):
    """distance to a line from a to b, and how far along it (0..1)"""
    a = np.array(a, float); d = np.array(b, float) - a; L = d @ d
    t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / L, 0, 1).astype(F)
    return np.sqrt((X - a[0] - t * d[0]) ** 2 + (Y - a[1] - t * d[1]) ** 2 + (Z - a[2] - t * d[2]) ** 2), t


def cone(X, Y, Z, a, b, r0, r1): d, t = seg(X, Y, Z, a, b); return d - (r0 + (r1 - r0) * t)


def chain(g, pts, rad, h, pad=2.2, keep=None):
    """a soft ridge (h > 0) or furrow along points, over what is there"""
    pts = np.array(pts, float); rad = np.broadcast_to(rad, len(pts)); m = rad.max() * pad
    b = g.box(pts.min(0) - m, pts.max(0) + m); X, Y, Z = g.at(b); best = np.zeros(np.broadcast_shapes(X.shape, Y.shape, Z.shape), F)
    n = len(pts) - 1
    for i in range(n):
        d, t = seg(X, Y, Z, pts[i], pts[i + 1]); w = rad[i] + (rad[i + 1] - rad[i]) * t; u = (i + t) / n
        best = np.maximum(best, np.exp(-(d / w) ** 2) * np.minimum(1, 4 * u * (1 - u) * 1.6))
    g.d[b] -= h * best


def poly(X, Z, p):
    """signed distance to a flat outline"""
    p = np.array(p, float); d = np.full(np.broadcast_shapes(X.shape, Z.shape), 9.0); ins = np.zeros(d.shape, bool)
    for i in range(len(p)):
        a, b = p[i], p[i - 1]; e = b - a; wx, wz = X - a[0], Z - a[1]; t = np.clip((wx * e[0] + wz * e[1]) / (e @ e), 0, 1)
        d = np.minimum(d, np.hypot(wx - t * e[0], wz - t * e[1]))
        c = ((a[1] > Z) != (b[1] > Z)); ins ^= c & (X < (b[0] - a[0]) * (Z - a[1]) / (b[1] - a[1] + 1e-12) + a[0])
    return np.where(ins, -d, d).astype(F)


out = []
def put(v, f, n, lab):
    out.append((v.astype(F), f.astype(np.int32), n.astype(F), np.broadcast_to(lab, len(v)).astype(np.int8))); print(f'{len(f):8d} triangles', flush=True)


B = np.load(BASE)


# ================================================================== the head
def head_():
    p = B['head_co'].astype(float); n = B['head_no'].astype(float)
    x, y, z = p.T; ax = np.abs(x)
    el_ = np.hypot((y + .046) / .036, (z - 1.634) / .046); ear = ss(1.22, .98, el_) * (ax > .055)
    # ---- no hair: from the hairline up and back he is a bare skull
    c = np.array([0, -.0625, 1.683]); d = p - c; e = 2.25
    r3 = np.array([.0765, .0955, .0900]); k = (np.abs(d / r3) ** e).sum(1) ** (1 / e)  # 1 on the skull
    front = ss(-.085, -.115, y)
    line = 1.700 * front + (1 - front) * np.interp(y, [-.115, -.085, -.060, -.02, .01], [1.700, 1.690, 1.672, 1.640, 1.610])
    w = ss(-.016, .016, z - line) * (1 - ear); q = c + d / np.maximum(k, .2)[:, None]; p = p + (q - p) * w[:, None]
    # ---- face: broader and shorter in the nose, a heavy jaw, a wide mouth
    x, y, z = p.T; ax = np.abs(x); face = ss(-.075, -.110, y)
    nose = np.exp(-(x / .021) ** 2) * ss(1.576, 1.592, z) * ss(1.655, 1.625, z) * ss(-.140, -.152, y)
    y = y + nose * np.clip(-.148 - y, 0, 1) * .46; z = z + nose * .0035  # the hook is gone
    x = x * (1 + .30 * np.exp(-((z - 1.594) / .012) ** 2 - (x / .026) ** 2) * face)  # broad at the wings
    jaw = ss(1.625, 1.565, z) * ss(1.47, 1.52, z)
    x = x * (1 + .23 * jaw * ss(.002, -.05, y + .02) + .055)
    y = y - .008 * jaw * ss(-.10, -.135, y)  # the chin out
    z = z - .010 * ss(1.560, 1.518, z)
    corner = np.exp(-((np.abs(x) - .034) / .013) ** 2 - ((z - 1.548) / .009) ** 2) * face; z = z - .0035 * corner  # and the mouth down
    cheek = np.exp(-((np.abs(x) - .052) / .013) ** 2 - ((z - 1.585) / .018) ** 2) * ss(-.07, -.10, y); y = y + .0035 * cheek; x = x - np.sign(x) * .0035 * cheek
    bone = np.exp(-((np.abs(x) - .055) / .014) ** 2 - ((z - 1.617) / .010) ** 2) * ss(-.07, -.10, y); x = x + np.sign(x) * .0035 * bone; y = y - .0025 * bone
    brow = np.exp(-((z - 1.652) / .010) ** 2) * ss(-.10, -.13, y) * ss(.062, .045, np.abs(x)); y = y - .0050 * brow; z = z - .0020 * brow
    ears = ss(.066, .074, ax) * ear; x = x - np.sign(x) * .006 * ears
    p = head(np.stack([x, y, z], 1))
    # its normals anew
    f = B['head_f']; fn = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]); vn = np.zeros_like(p)
    for i in range(3): np.add.at(vn, f[:, i], fn)
    vn /= np.linalg.norm(vn, axis=1)[:, None] + 1e-12
    if (vn * n).sum(1).mean() < 0: vn = -vn
    o = B['head_co']; jawline = np.interp(o[:, 1], [-.115, -.09, -.068, -.058, -.02], [1.45, 1.527, 1.553, 1.590, 1.600])
    drop = B['head_bead'] | (o[:, 2] < jawline); p, vn = p[~drop], vn[~drop]  # (his old neck goes)
    g = Grid((-.16, -.24, 1.84), (.16, .19, 2.32), .00165); X, Y, Z = g.at()
    P = np.stack(np.broadcast_arrays(X, Y, Z), -1).reshape(-1, 3); T = cKDTree(p)
    near = T.query(P[::1], 1, distance_upper_bound=.02, workers=4)[0] < .019
    D = np.full(len(P), 9.0); i = np.nonzero(near)[0]; dd, j = T.query(P[i], 6, workers=4); wt = 1 / (dd ** 2 + 4e-7)
    D[i] = ((((P[i][:, None] - p[j]) * vn[j]).sum(2)) * wt).sum(1) / wt.sum(1)
    # inside and outside, farther off
    D = D.reshape(g.n); far = ~near.reshape(g.n); c0, c1, c2 = head((0, -.060, 1.680)), head((0, -.105, 1.560)), head((0, -.05, 1.60))
    core = np.minimum(np.sqrt(((X - c0[0]) / .080) ** 2 + ((Y - c0[1]) / .098) ** 2 + ((Z - c0[2]) / .094) ** 2) - 1, np.minimum(cone(X, Y, Z, c0, c1, .07, .035), cone(X, Y, Z, c0, c2, .07, .06)))
    D[far] = np.where(core[far] < 0, -.02, .02)
    # the skull itself, where hair was
    Yh, Zh = (Y - HEAD_TO[1]) / HEAD_K + HEAD_FROM[1], (Z - HEAD_TO[2]) / HEAD_K + HEAD_FROM[2]; Xh = X / HEAD_K / 1.055
    q = [Xh - c[0], Yh - c[1], Zh - c[2]]; kk = sum(np.abs(a / b) ** e for a, b in zip(q, r3)) ** (1 / e); sk = (np.sqrt(sum(a * a for a in q)) * (1 - 1 / np.maximum(kk, .05)) * HEAD_K).astype(F)
    fr_ = ss(-.085, -.115, Yh); ln = 1.700 * fr_ + (1 - fr_) * np.interp(Yh, [-.115, -.085, -.060, -.02, .01], [1.700, 1.690, 1.672, 1.640, 1.610])
    m = ss(.018, .026, Zh - ln) * ss(1.25, 1.40, np.hypot((Yh + .046) / .036, (Zh - 1.634) / .046)); D = D * (1 - m) + sk * m
    # his temples are smooth
    m = ss(.050, .062, np.abs(X)) * ss(-.045, -.062, Y) * ss(-.165, -.150, Y) * ss(2.138, 2.150, Z) * ss(2.235, 2.215, Z); D = D * (1 - m) + nd.gaussian_filter(D, 9) * m
    # ---- a neck like a bull's
    base = np.array([0, .030, 1.83]); top = np.array([0, -.010, 2.120])
    nk, t = seg(X, Y, Z, base, top); nk = nk - (.108 - .020 * ss(.2, .9, t))
    for s in (1, -1):
        nk = smin(nk, cone(X, Y, Z, (.078 * s, -.004, 2.110), (.034 * s, -.078, 1.90), .016, .022), .014)  # the long muscle from behind the ear
        nk = smin(nk, cone(X, Y, Z, (.034 * s, .026, 2.115), (.075 * s, .070, 1.92), .040, .055), .03)
    nk = smin(nk, cone(X, Y, Z, (0, -.086, 2.045), (0, -.078, 1.93), .016, .015), .018)
    D = np.where((np.broadcast_to(Z, D.shape) < 1.985), .05, D)
    g.d = smin(D, nk, .012).astype(F); g.d = np.maximum(g.d, 1.86 - Z).astype(F)
    # clean of far crumbs
    s = g.d < 0; l, m = nd.label(s); g.d = np.where(s & (l != l[tuple(np.round((np.array([0, .02, 1.98]) - g.lo) / g.h).astype(int))]), .01, g.d).astype(F)
    g.d = nd.gaussian_filter(g.d, .55)
    v, f, n = g.skin(); put(v, f, n, SKIN)


# ================================================================== a hand
def hand_():
    J = joints_local(); g = Grid((-.075, -.135, -.085), (.40, .215, .15), .0018); X, Y, Z = g.at(); d = None
    for n, (k, sp, ln, r) in FINGERS.items():  # the back of the hand, a bone to each knuckle
        a = (.0, k[1] * .62, .0); q = cone(X, Y, Z, a, k, .027, .0235); d = q if d is None else smin(d, q, .020)
    d = smin(d, cone(X, Y, Z, (-.07, 0, 0), (.015, 0, 0), .036, .034), .03)
    d = smin(d, np.sqrt(((X + .02) / 1.2) ** 2 + (Y / 1.25) ** 2 + (Z / .8) ** 2) - .034, .02)
    d = smin(d, cone(X, Y, Z, (.030, .040, .018), (.084, .092, .024), .031, .026), .022)  # the ball of the thumb
    d = smin(d, cone(X, Y, Z, (.030, -.036, .014), (.090, -.044, .013), .024, .020), .018)
    d = smin(d, cone(X, Y, Z, (.118, .040, .010), (.112, -.036, .012), .018, .016), .014)  # under the fingers
    d = d + .005 * np.exp(-((X - .078) / .030) ** 2 - ((Y - .004) / .026) ** 2 - ((Z - .036) / .022) ** 2)  # hollow
    for n, (k, sp, ln, r) in FINGERS.items():
        d = smin(d, cone(X, Y, Z, (.012, k[1] * .45, -.026), (k[0] - .012, k[1], k[2] - .021), .0045, .0062), .009)  # a sinew
        d = smin(d, np.sqrt((X - k[0] + .002) ** 2 + (Y - k[1]) ** 2 + (Z - k[2] + .006) ** 2) - .0225, .010)
    lab_d = [d]; claws = None
    for n in ('Index', 'Middle', 'Ring', 'Pinky', 'Thumb'):
        P = J[n] / HK; r = FINGERS[n][3] if n != 'Thumb' else THUMB_R; q = None
        for i in range(3):
            a, b = P[i], P[i + 1]; r0, r1 = r[i], (r[i + 1] if i < 2 else r[i] * .80)
            c = cone(X, Y, Z, a, b, r0 * (.98 if i else 1), r1 * .93); q = c if q is None else smin(q, c, .005)
            t = unit(b - a); up = np.array([0, 0, -1.0]) if n != 'Thumb' else unit(np.cross(t, [.35, -.2, 1])); up = unit(up - t * (up @ t))
            if i: q = smin(q, np.sqrt((X - a[0] - up[0] * .003) ** 2 + (Y - a[1] - up[1] * .003) ** 2 + (Z - a[2] - up[2] * .003) ** 2) - r0 * 1.045, .009)  # knuckles
            pad = (a + b) / 2 - up * r0 * .30; q = smin(q, cone(X, Y, Z, pad - t * .010, pad + t * .010, r0 * .78, r0 * .76), .010)
        lab_d.append(q); d = smin(d, q, .012) if n != 'Thumb' else smin(d, q, .016)
        # the claw: out of the back of the last bone, bent down over its tip
        a = P[2] + (P[3] - P[2]) * .52 + up * r[2] * .58; pts = [a]; way = unit(t * 1 + up * .10); down = -up
        for i in range(7): pts.append(pts[-1] + way * CLAW * (.86 if n == 'Pinky' else 1) * 1.13 / 7); way = unit(way + down * .20)
        rr = np.interp(np.arange(8) / 7, [0, .25, .6, 1], [.0096, .0102, .0066, .0004]) * (r[2] / .0158) ** .7
        for i in range(7): c = cone(X, Y, Z, pts[i], pts[i + 1], rr[i], rr[i + 1]); claws = c if claws is None else np.minimum(claws, c)
        d = np.where(True, smin(d, cone(X, Y, Z, a - t * .004 , a + t * .012, .0118 * (r[2] / .0158), .0112 * (r[2] / .0158)), .005), d)  # the fold it grows from
    g.d = np.maximum(d, -(X + .072)).astype(F); v, f, n = g.skin()
    o, R = hand_frame()
    k = Grid((-.075, -.135, -.085), (.40, .215, .15), .0018); k.d = claws.astype(F); cv, cf, cn = k.skin()
    for s in (1, -1):
        for v_, f_, n_, l in ((v, f, n, SKIN), (cv, cf, cn, CLAWS)):
            q = v_ * HK @ R + o; m = n_ @ R; q[:, 0] *= s; m[:, 0] *= s; put(q, f_ if s * np.linalg.det(R) > 0 else f_[:, ::-1], m, l)


# ================================================================== the coat, shirt and tie in it
A_ = [np.array(S0[k]) for k in ('sh', 'el', 'wr')]
def torso(X, Y, Z):
    """distance to his trunk with the coat on, by its breadth and depth at every height; and the way round him"""
    z_ = [.36, .62, .85, 1.02, 1.15, 1.30, 1.42, 1.55, 1.68, 1.80, 1.90, 1.97, 2.05]
    a = soft(Z, z_, [.415, .372, .325, .288, .262, .254, .284, .330, .352, .318, .220, .140, .10]).astype(F)
    f = soft(Z, z_, [.320, .300, .276, .256, .246, .246, .258, .264, .248, .205, .150, .110, .08]).astype(F)
    b = soft(Z, z_, [.330, .300, .268, .240, .222, .214, .222, .240, .256, .248, .222, .165, .10]).astype(F)
    c = soft(Z, z_, [.005, .0, .0, -.004, -.006, -.004, .0, .004, .008, .012, .016, .018, .02]).astype(F)
    y = Y - c; b_ = np.where(y < 0, f, b); e = 2.35
    k = ((np.abs(X) / a) ** e + (np.abs(y) / b_) ** e) ** (1 / e); r = np.sqrt(X * X + y * y)
    return r * (1 - 1 / np.maximum(k, .05)), np.arctan2(X, -y)


HEM = .425
EDGE = slit
def coat_():
    g = Grid((-.84, -.42, .395), (.84, .40, 2.13), CELL); X, Y, Z = g.at(); rng = np.random.default_rng(4)
    d, th = torso(X, Y, Z); d = d.astype(F)
    # ---- the skirts fall in long folds, deeper towards the hem
    wob = .30 * np.sin(2.3 * Z + 1.1) + .10 * np.sin(6.1 * Z); amp = .021 * ss(1.18, .50, Z)
    def fold(u): c = np.cos(u); return np.sign(c) * np.abs(c) ** .75
    side = 1 - .62 * np.exp(-(th / .62) ** 2)  # (his front hangs smooth)
    d -= (amp * side * (.62 * fold(9 * th + wob * 2 + .6) + .38 * fold(15 * th - wob * 3 + 2.0))).astype(F)
    # ---- shoulders and sleeves
    arm = {}
    for s in (1, -1):
        sh, el, wr = (a * [s, 1, 1] for a in A_)
        yoke = cone(X, Y, Z, (.06 * s, .022, 1.852), (.300 * s, .022, 1.852), .108, .106)
        d = smin(d, yoke, .055)
        # the shoulder itself: padded, flat on top, and a corner to it
        q = np.sqrt(np.maximum(np.abs(X - .345 * s) - .072, 0) ** 2 + (np.maximum(np.abs(Y - .020) - .062, 0) * .92) ** 2 + np.maximum(np.abs(Z - 1.862 + .05 * np.abs(X - .1 * s)) - .050, 0) ** 2) - .042
        pad = q.astype(F)
        up, t = seg(X, Y, Z, sh, el); up = up - (.142 - .026 * t + .006 * np.sin(t * 3.14))
        end = wr + (wr - el) * .015; lo, t2 = seg(X, Y, Z, el, end); lo = lo - (.106 - .012 * t2 + .006 * np.sin(t2 * 3.14))
        u = unit(end - el); past = (X - end[0]) * u[0] + (Y - end[1]) * u[1] + (Z - end[2]) * u[2]
        cuff = ((X - el[0]) * u[0] + (Y - el[1]) * u[1] + (Z - el[2]) * u[2]) / np.linalg.norm(end - el)
        lo = lo - .007 * ss(.735, .752, cuff)  # a turned-up cuff
        lo = np.maximum(lo, past); lo = np.maximum(lo, -np.maximum(seg(X, Y, Z, el, end + u * .05)[0] - .074, -(past + .05)))  # hollow at its end
        sl = smin(up, lo, .020); sl = smin(sl, pad, .022); d = smin(d, sl, .034); arm[s] = sl
    # ---- worn cloth: broken slanting folds, deepest where a limb bends
    def crumple(a, b, c, w): q = a + 1.4 * np.sin(b) + .8 * np.sin(c); return ((1 - np.abs(np.sin(q)) ** .6) - .32) * ss(-.25, .55, np.sin(w))
    for s in (1, -1):
        sh, el, wr = (a * [s, 1, 1] for a in A_)
        for p, q, m, amp_ in ((sh, el, (.30, .95), .0070), (el, wr, (.0, .72), .0060)):
            u = unit(q - p); e1 = unit(np.array([0, -1, 0]) - u * -u[1]); e2 = np.cross(u, e1) * -s; L = np.linalg.norm(q - p)
            X_, Y_, Z_ = X - p[0], Y - p[1], Z - p[2]; t = (X_ * u[0] + Y_ * u[1] + Z_ * u[2]) / L; an = np.arctan2(X_ * e2[0] + Y_ * e2[1] + Z_ * e2[2], X_ * e1[0] + Y_ * e1[1] + Z_ * e1[2])
            far_ = np.sqrt(np.maximum(X_ ** 2 + Y_ ** 2 + Z_ ** 2 - (t * L) ** 2, 0)); m_ = ss(m[0] - .25, m[0] + .1, t) * ss(m[1] + .12, m[1] - .1, t) * ss(.20, .16, far_)
            d -= (amp_ * m_ * crumple(t * 11 + np.cos(an - .6) * 1.9, an * 2 + t * 3 + s, an * 3 - t * 5, an * 2 + t * 6 + 1.0 + s)).astype(F)
    g.d = d.astype(F); del d
    # ---- the drapery: ridges laid by hand, on the arm by how far down it and how far round (0 = ahead, 90 = outside)
    def on_arm(s, k, t, a, more=0.0):
        p, q = (A_[k] * [s, 1, 1], A_[k + 1] * [s, 1, 1]); u = unit(q - p); e1 = unit(np.array([0, -1, 0]) - u * -u[1]); e2 = np.cross(u, e1) * -s
        r = ((.142 - .026 * t) if k == 0 else (.114 - .012 * t)) + more; a = np.radians(a); return p + (q - p) * t + (e1 * np.cos(a) + e2 * np.sin(a)) * r
    def wave(s, k, a, b, w, h, n=7, bow=0.0):
        chain(g, [on_arm(s, k, a[0] + (b[0] - a[0]) * i + bow * np.sin(np.pi * i), a[1] + (b[1] - a[1]) * i) for i in np.linspace(0, 1, n)], w, h)
    for s in (1, -1):
        j = lambda q: q + rng.normal() * .012
        # from the point of the shoulder down
        for a0, a1, t0, t1, w, h in ((20, 50, .02, .46, .017, .011), (62, 78, .06, .58, .018, .012), (105, 112, .02, .50, .017, .010), (150, 135, .08, .60, .018, .010), (-25, 14, .20, .62, .016, .010)):
            wave(s, 0, (j(t0), a0), (j(t1), a1), w, h)
        # the bend of the elbow: folds thrown round it, pinched in front
        for t0, t1, b, w, h in ((.66, .72, .07, .015, .012), (.78, .80, .05, .014, .014), (.90, .88, .03, .014, .013)):
            wave(s, 0, (j(t0), -85), (j(t1), 120), w, h, 9, b)
        for t0, t1, b, w, h in ((.05, .03, -.02, .014, .013), (.17, .13, -.05, .014, .012), (.30, .24, -.07, .015, .010)):
            wave(s, 1, (j(t0), -80), (j(t1), 125), w, h, 9, b)
        for a0, a1, t0, t1, w, h in ((40, 75, .30, .68, .014, .008), (130, 160, .34, .70, .014, .008), (-60, -20, .42, .70, .013, .008)):
            wave(s, 1, (j(t0), a0), (j(t1), a1), w, h)
        # what the arm pulls out of the chest and the back
        for z0, z1, x0, x1 in ((1.690, 1.600, .285, .165), (1.655, 1.520, .295, .185), (1.612, 1.440, .300, .215)):
            for back in (0, 1):
                q = []
                for i in np.linspace(0, 1, 7):
                    x, z = x0 + (x1 - x0) * i, z0 + (z1 - z0) * i - .02 * np.sin(np.pi * i); q.append((x * s, front_y(g, x * s, z, back), z))
                chain(g, q, .015, .008)
    # drawn together at the button, and falling from it
    q0 = lambda x, z: (x, front_y(g, x, z, 0), z)
    for a, b, w, h in (((.10, 1.40), (.25, 1.50), .016, .007), ((.10, 1.36), (.27, 1.385), .016, .007), ((.10, 1.29), (.27, 1.215), .017, .007), ((.09, 1.24), (.22, 1.07), .018, .007),
                       ((-.10, 1.40), (-.25, 1.49), .016, .007), ((-.10, 1.33), (-.27, 1.31), .016, .007), ((-.10, 1.27), (-.25, 1.14), .017, .007)):
        chain(g, [q0(a[0] + (b[0] - a[0]) * i, a[1] + (b[1] - a[1]) * i - .010 * np.sin(np.pi * i)) for i in np.linspace(0, 1, 7)], w, h)
    q1 = lambda x, z: (x, front_y(g, x, z, 1), z)
    for a, b, w, h in (((.16, 1.70), (.05, 1.45), .02, .007), ((-.15, 1.72), (-.05, 1.50), .02, .007), ((.24, 1.40), (.08, 1.25), .018, .006), ((-.24, 1.42), (-.09, 1.24), .018, .006)):
        chain(g, [q1(a[0] + (b[0] - a[0]) * i, a[1] + (b[1] - a[1]) * i) for i in np.linspace(0, 1, 7)], w, h)
    d = g.d; ahead = ss(.06, .0, Y - .02 + .0 * Z)
    x2, z2 = g.ax[0][:, None], g.ax[2][None, :]
    flat = lambda m: m[:, None, :].astype(F)
    step = lambda s, w=.0022: ss(w, -w, s)
    # ---- how he is buttoned: his left front over his right, a V that shows shirt and tie
    over = step(flat(EDGE(z2) - x2), .003) * ss(1.60, 1.50, Z); d -= .011 * over * ahead
    xe = -.070; V = [(xe, 1.470), (-.052, 1.60), (-.098, 1.80), (-.108, 1.905), (-.112, 2.05), (.112, 2.05), (.110, 1.905), (.094, 1.80), (.040, 1.62)]
    vee = poly(x2, z2, V); d += .030 * flat(step(vee, .004)) * ahead
    # ---- wide lapels to a peak, the collar over them, each a cloth of its own thickness
    R = [(xe - .004, 1.462), (-.150, 1.590), (-.268, 1.762), (-.205, 1.775), (-.186, 1.805), (-.104, 1.880), (-.097, 1.800), (-.052, 1.600)]  # his right (below the other)
    L = [(xe, 1.455), (.110, 1.560), (.272, 1.758), (.208, 1.773), (.188, 1.806), (.106, 1.880), (.093, 1.800), (.040, 1.620)]
    CR = [(-.100, 1.840), (-.193, 1.800), (-.236, 1.838), (-.186, 1.925), (-.12, 1.99), (-.10, 1.99)]
    CL = [(.100, 1.840), (.195, 1.800), (.238, 1.838), (.188, 1.925), (.12, 1.99), (.10, 1.99)]
    lap = np.minimum(poly(x2, z2, R), poly(x2, z2, L)); col = np.minimum(poly(x2, z2, CR), poly(x2, z2, CL))
    d -= .013 * flat(step(lap)) * ahead; d -= .017 * flat(step(col)) * ahead
    # the collar round behind: a band that stands up from the shoulders, and falls over
    c0 = np.array([0, .018, 0]); ry = Y - c0[1]; rad = np.sqrt((X / 1.0) ** 2 + (ry / 1.06) ** 2); high = ss(-.10, .09, ry)
    top = 1.972 + .048 * high - .10 * np.clip(-ry - .02, 0, .2)
    wall = np.interp(Z, [1.80, 1.90, 1.96, 2.06], [.168, .134, .122, .134]).astype(F)
    ring = np.maximum(np.abs(rad - wall) - .0105, np.maximum(Z - top, 1.84 - Z))
    ring = np.maximum(ring, -(ry + .108 + .16 * (Z - 1.90)))  # open in front
    fall = np.maximum(np.abs(rad - (wall + .018 + .30 * np.clip(top - Z, 0, .2))) - .0090, np.maximum(Z - top - .004, 1.86 - .02 * high - Z)); fall = np.maximum(fall, -(ry + .098 + .16 * (Z - 1.90)))
    d = np.where((Z > 1.90) & (rad < .124), np.maximum(d, Z - 1.93), d)  # (nothing stands inside it but his neck)
    d = smin(smin(ring, fall, .012), d, .024)
    # ---- the hollow under the coat, its hem, the slit in front and the one behind
    dd, _ = torso(X, Y, Z); skirt = ss(1.10, 1.02, Z)
    amp2 = dd - (amp * side * (.62 * fold(9 * th + wob * 2 + .6) + .38 * fold(15 * th - wob * 3 + 2.0)))
    hollow = np.maximum(amp2 + .021, Z - 1.07); d = np.maximum(d, -hollow)
    hem = HEM + .016 * np.sin(th * 2 + .5) + .010 * np.cos(5 * th); d = np.where(np.abs(X) < .60, np.maximum(d, hem - Z), d)
    open_ = gap(Z); xs = EDGE(Z) - open_ * .55; d = np.maximum(d, np.where(Y < 0, open_ - np.abs(X - xs), -1)).astype(F)
    vent = np.interp(Z, [.45, .95, .99, 1.0], [.016, .0055, .004, -.02]); d = np.maximum(d, np.where(Y > 0, vent - np.abs(X), -1)).astype(F)
    # ---- shirt collar, tie
    tie = np.minimum(poly(x2, z2, [(-.030, 1.862), (.032, 1.862), (.021, 1.806), (-.019, 1.806)]), poly(x2, z2, [(-.016, 1.806), (.018, 1.806), (.046, 1.60), (.02, 1.45), (-.075, 1.45), (-.050, 1.60)]))
    tie_ = np.where(np.broadcast_to(z2, tie.shape) > 1.806, .019, .011); d -= flat(step(tie) * tie_) * ahead * ss(1.44, 1.50, Z)
    pts = np.minimum(poly(x2, z2, [(-.030, 1.872), (-.088, 1.800), (-.100, 1.86), (-.098, 1.94), (-.06, 1.94)]), poly(x2, z2, [(.032, 1.872), (.088, 1.800), (.100, 1.86), (.098, 1.94), (.06, 1.94)]))
    d -= flat(step(pts) * .013) * ahead
    t0 = np.array([0, .018, 0]); rs = np.sqrt((X * 1.02) ** 2 + ((Y - .012 + .10 * (Z - 1.86)) / 1.02) ** 2)
    band = np.maximum(np.abs(rs - (.118 - .05 * (Z - 1.86))) - .007, np.maximum(Z - (1.962 + .10 * np.clip(Y + .02, -.12, .05)), 1.80 - Z)); front_cut = np.where(Y < 0, .010 + .22 * np.clip(Z - 1.872, 0, 1) - np.abs(X), -1); band = np.maximum(band, front_cut)
    d = np.minimum(d, band).astype(F)
    # ---- the pin of the house, the folded list in his breast pocket
    d -= flat(.009 * step(np.hypot(x2 - PIN[0], z2 - PIN[1]) - PIN_R)) * ahead; d -= flat(.010 * step(poly(x2, z2, LIST)) + .009 * step(poly(x2, z2, WELT))) * ahead
    # ---- pockets, seams
    for s in (1, -1): p = poly(x2, z2, [(.105 * s, 1.090), (.245 * s, 1.150), (.252 * s, 1.108), (.112 * s, 1.048)]); d -= .007 * flat(step(p)) * ahead
    g.d = nd.gaussian_filter(d.astype(F), .45); d = g.d
    # ---- buttons
    knob = np.full(d.shape, 9, F); BT = [(-.040, 1.400), (-.040, 1.275), (-.042, 1.150), (.120, 1.525), (.090, 1.400), (.090, 1.275), (.088, 1.150)]
    for x, z in BT:
        y = front_y(g, x, z, 0); ny = np.array([x * .9, -.32, 0]); ny /= np.linalg.norm(ny); p = np.array([x, y, z])
        b = g.box(p - .04, p + .04); Xb, Yb, Zb = g.at(b); u = (Xb - p[0]) * ny[0] + (Yb - p[1]) * ny[1]; r = np.sqrt((Xb - p[0] - u * ny[0]) ** 2 + (Yb - p[1] - u * ny[1]) ** 2 + (Zb - z) ** 2)
        q = np.maximum(r - .0185, np.abs(u) - .0085); q = np.maximum(q, -np.maximum(r - .0125, .0055 - u)); knob[b] = np.minimum(knob[b], q)
    raw = d.copy(); g.d = np.minimum(d, knob).astype(F)
    v, f, n = g.skin(); lab = np.full(len(v), COAT, np.int8); x, y, z = v.T
    near = lambda m, xx, zz: nd.map_coordinates(m, [(xx - g.lo[0]) / g.h, (zz - g.lo[2]) / g.h], order=1)
    fr = y < .02
    inv = fr & (near(vee, x, z) < .002) & (near(lap, x, z) > .001) & (near(col, x, z) > .001) & (z > 1.44)
    bs = np.sqrt(x ** 2 + (y - .012 + .10 * (z - 1.86)) ** 2); inb = (z > 1.85) & (np.abs(bs - (.118 - .05 * (z - 1.86))) < .0135)
    lab[inv | inb] = SHIRT; lab[fr & (near(tie, x, z) < .003) & inv] = TIE
    lab[nd.map_coordinates(knob, ((v - g.lo) / g.h).T, order=1) < .0015] = BUTTON
    dd = nd.map_coordinates(np.broadcast_to(hollow, d.shape).astype(F), ((v - g.lo) / g.h).T, order=1)
    lab[(z < 1.075) & (dd < .004) & (np.abs(x) < .6)] = INSIDE
    v[:, 2] = lift(v[:, 2]); put(v, f, n, lab)


def front_y(g, x, z, back=0):
    """where the coat's skin is at (x, z), seen from ahead or from behind"""
    i = int(round((x - g.lo[0]) / g.h)); k = int(round((z - g.lo[2]) / g.h)); c = g.d[i, :, k]
    j = np.nonzero(c < 0)[0]
    if not len(j): return front_y(g, x * .95, z, back)  # (beside him: the nearest there is)
    j = j[-1] if back else j[0]; o = min(max(j + (1 if back else -1), 0), len(c) - 1)
    return float(g.ax[1][j] + (g.ax[1][o] - g.ax[1][j]) * (c[j] / (c[j] - c[o] + 1e-9)))


# ================================================================== trousers and shoes
def legs_():
    g = Grid((-.36, -.24, .02), (.36, .26, 1.32), .0045); X, Y, Z = g.at(); d = np.sqrt((X / 1.55) ** 2 + ((Y - .0) / 1.15) ** 2 + ((Z - 1.17) / 1.0) ** 2) - .150
    for s in (1, -1):
        hip, kn, an = (np.array(S[k]) * [s, 1, 1] for k in ('hip', 'knee', 'ank'))
        a, t = seg(X, (Y) * 1.0, Z, hip, kn); a = a - soft(t, [0, .25, .6, 1], [.112, .116, .114, .111])
        foot = np.array([an[0], .022, .060]); b, u = seg(X, Y, Z, kn, foot); b = b - soft(u, [0, .3, .7, .92, 1], [.113, .116, .106, .110, .118])
        q = smin(a, b, .03); d = smin(d, q, .028)
    def crumple(a, b, c, w): q = a + 1.4 * np.sin(b) + .8 * np.sin(c); return ((1 - np.abs(np.sin(q)) ** .6) - .32) * ss(-.25, .55, np.sin(w))
    side = np.sign(X); an = np.arctan2(np.abs(X) - np.interp(Z, [.1, .6, 1.1], [S['ank'][0], S['knee'][0], S['hip'][0]]), -(Y - .0)); cz = ss(.42, .16, Z) * ss(.075, .12, Z)
    d = d - .017 * cz * crumple(Z * 27 + np.cos(an - .8) * 1.6 + side * .7, an * 2 + Z * 9, an * 3 - Z * 14 + side, an * 2 + Z * 16 + side) - .009 * ss(.90, .70, Z) * ss(.42, .55, Z) * crumple(Z * 20 + np.cos(an + .5) * 2.4, an * 2 + side, an * 3 + Z * 6, an + Z * 14 + 2 + side)
    g.d = np.maximum(d, .076 - .16 * (Y - .02) - Z).astype(F)
    rng = np.random.default_rng(7)
    def ring(s, k, t, a0, a1, w, h, bow):
        p, q = ((np.array(S['hip']), np.array(S['knee'])), (np.array(S['knee']), np.array([S['ank'][0], .022, .060])))[k]; r = .112 if k else .118; pts = []
        for i in np.linspace(0, 1, 9): a = np.radians(a0 + (a1 - a0) * i); c = p + (q - p) * (t + bow * np.sin(np.pi * i) + .03 * (i - .5)); pts.append(((c[0] + np.sin(a) * r) * s, c[1] - np.cos(a) * r, c[2]))
        chain(g, pts, w, h)
    for s in (1, -1):
        for t, a0, a1, w, h, b in ((.72, -40, 110, .014, .010, .08), (.86, -110, 40, .014, .011, -.06)): ring(s, 1, t + rng.normal() * .012, a0, a1, w, h, b)
        for t, a0, a1, w, h, b in ((.12, -70, 40, .02, .009, .12), (.22, -60, 50, .018, .007, .10)): ring(s, 0, t, a0, a1, w, h, b)
        # the crease ironed into them
        chain(g, [(S['hip'][0] * s, S['hip'][1] - .140, .98), (S['knee'][0] * s, S['knee'][1] - .118, .70), (S['knee'][0] * s, S['knee'][1] - .110, .50), (S['ank'][0] * s, -.090, .20)], .008, .007)
    g.d = nd.gaussian_filter(g.d, .6); v, f, n = g.skin(); put(v, f, n, TROUSERS)
    # ---- his shoes: larger, broader, heavier in the toe
    p = B['shoe_co'].astype(float); f = B['shoe_f']; q = p.copy(); c = np.array([.158, -.02, 0])
    toe = ss(-.02, -.14, p[:, 1]); q = (p - c) * [1.55, 1.36, 1.30] ; q[:, 0] *= 1 + .06 * toe; q[:, 2] *= 1 + .10 * toe
    q += [S['ank'][0], .004, 0]; q[:, 2] -= q[:, 2].min()
    fn = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]]); vn = np.zeros_like(q)
    for i in range(3): np.add.at(vn, f[:, i], fn)
    vn /= np.linalg.norm(vn, axis=1)[:, None] + 1e-12
    for s in (1, -1): put(q * [s, 1, 1], f if s > 0 else f[:, ::-1], vn * [s, 1, 1], SHOE)


only = os.environ.get('ONLY', 'head hand coat legs').split()
for k in only: print(k, flush=True); globals()[k + '_']()
v = np.concatenate([o[0] for o in out]); n = np.concatenate([o[2] for o in out]); l = np.concatenate([o[3] for o in out]); part = np.concatenate([np.full(len(o[0]), i, np.int8) for i, o in enumerate(out)])
f = []; k = 0
for o in out: f.append(o[1] + k); k += len(o[0])
f = np.concatenate(f)
fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
for i, o in enumerate(out):  # every shell the right way out
    m = part[f[:, 0]] == i
    if (fn[m] * n[f[m, 0]]).sum() < 0: f[m] = f[m][:, ::-1]
np.savez(os.path.join(W, 'high.npz' if len(only) > 3 else 'high_' + '_'.join(only) + '.npz'), co=v, f=f, no=n, lab=l, part=part)
print('points', len(v), 'triangles', len(f), 'from', v.min(0), 'to', v.max(0))
