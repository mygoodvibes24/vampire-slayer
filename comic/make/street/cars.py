"""The cars of Merrow Street, the bus and Dominic's motorcycle. +Z is their front, +X their left. Paint is left to the game (kit.PAINT)."""
import numpy as np
from kit import *

INK = (0.03, 0.03, 0.035)
RUBBER, STEEL, SEAT = (0.09, 0.09, 0.10), (0.52, 0.52, 0.55), (0.14, 0.09, 0.08)
P0 = (0.4, 0.4, 0.4)


def loft(m, rows, kind=PAINT, col=P0, line_u=True, line_v=True, flip=False):
    """rows: lists of points; a face between every two rows and every two points."""
    for a, b in zip(rows, rows[1:]):
        for k in range(len(a) - 1):
            q = [a[k], a[k + 1], b[k + 1], b[k]]
            m.face(q[::-1] if flip else q, kind, col, lines=(int(line_u), int(line_v)))


def wheel(m, x, y, z, r, front, wide=0.2):
    s = np.sign(x)
    kind = WHEEL_F if front else WHEEL_R
    n = 12
    out = np.array([s, 0, 0.0])
    ang = [2 * np.pi * k / n for k in range(n)]
    p = lambda a, r_, x_: np.array([x_, y + np.sin(a) * r_, z + np.cos(a) * r_])
    for k in range(n):
        a, b = ang[k], ang[k] + 2 * np.pi / n
        q = [p(a, r, x - s * wide), p(b, r, x - s * wide), p(b, r, x), p(a, r, x)]
        m.face(q if s < 0 else q[::-1], kind, RUBBER, lines=False)
    for r0, r1, x0, x1, c in ((r, r * 0.66, x, x, RUBBER), (r * 0.66, r * 0.60, x, x - s * 0.04, STEEL), (r * 0.60, r * 0.24, x - s * 0.04, x - s * 0.02, (0.30, 0.30, 0.33)), (r * 0.24, 0.001, x + s * 0.01, x + s * 0.012, STEEL)):
        for k in range(n):
            a, b = ang[k], ang[k] + 2 * np.pi / n
            c_ = c if not (r0 == r * 0.60 and k % 2) else (0.12, 0.12, 0.13)  # (spokes: one sees it turn)
            q = [p(a, r0, x0), p(b, r0, x0), p(b, r1, x1), p(a, r1, x1)]
            q = q if s < 0 else q[::-1]
            m.face(q if r1 > 0.01 else [q[0], q[1], q[2]] if s < 0 else [q[1], q[2], q[3]], kind, c_, lines=False)


def arch(m, x, y, z, r, low=0.27):
    a0 = np.arcsin((low - y) / r)
    p = [np.array([x, y + np.sin(a) * r, z + np.cos(a) * r]) for a in np.linspace(a0, np.pi - a0, 11)]
    for a, b in zip(p[1:], p[2:]):
        m.face([p[0], a, b] if x < 0 else [p[0], b, a], BLACK, INK, lines=False)


def car(kind):
    m = Mesh()
    # along its length: z, belt height, half width at the belt, half width at the widest, height of that
    if kind == "coupe":
        L, W, r, ax = 2.45, 0.93, 0.335, (1.50, -1.38)
        st = [(-2.45, 0.80, 0.82, 0.86, 0.62), (-2.30, 0.88, 0.86, 0.91, 0.62), (-1.6, 0.94, 0.88, 0.93, 0.62), (-1.05, 0.96, 0.87, 0.93, 0.60), (0.0, 0.90, 0.87, 0.92, 0.60), (0.75, 0.90, 0.87, 0.92, 0.60), (1.6, 0.88, 0.87, 0.93, 0.62), (2.30, 0.82, 0.84, 0.91, 0.62), (2.45, 0.74, 0.80, 0.86, 0.60)]
        roof = [(0.78, 0.90, 0.80), (0.10, 1.36, 0.64), (-0.75, 1.38, 0.64), (-1.75, 0.95, 0.78)]
        posts = [0.10, -0.36]
    elif kind == "wagon":  # (a long one, such as undertakers have)
        L, W, r, ax = 2.70, 0.95, 0.35, (1.72, -1.52)
        st = [(-2.70, 0.90, 0.84, 0.88, 0.66), (-2.58, 0.98, 0.88, 0.93, 0.66), (-1.6, 1.00, 0.89, 0.95, 0.66), (0.0, 0.97, 0.89, 0.94, 0.64), (0.95, 0.96, 0.89, 0.94, 0.64), (1.8, 0.95, 0.88, 0.95, 0.66), (2.52, 0.90, 0.84, 0.92, 0.66), (2.70, 0.80, 0.80, 0.86, 0.62)]
        roof = [(0.98, 0.96, 0.82), (0.42, 1.46, 0.68), (-2.20, 1.50, 0.70), (-2.62, 1.00, 0.84)]
        posts = [0.42, -0.45, -1.40]
    else:  # a delivery van
        L, W, r, ax = 2.60, 1.00, 0.36, (1.62, -1.45)
        st = [(-2.60, 1.10, 0.96, 0.98, 0.7), (-2.52, 1.14, 0.98, 1.00, 0.7), (0.9, 1.14, 0.97, 1.00, 0.7), (1.75, 1.10, 0.92, 0.98, 0.7), (2.45, 0.98, 0.84, 0.93, 0.68), (2.60, 0.86, 0.80, 0.88, 0.64)]
        roof = [(1.62, 1.12, 0.88), (1.05, 1.92, 0.84), (0.85, 2.10, 0.84), (-2.50, 2.12, 0.86), (-2.58, 1.12, 0.96)]
        posts = [1.05, 0.30]
    sill = 0.26
    top_in = 0.10
    # the sides: sill, widest, belt, and the rounded shoulder on to the flat top
    for s in (1, -1):
        rows = [[np.array([s * (w1 - 0.05), sill, z]) for z, b, w0, w1, h in st], [np.array([s * w1, h, z]) for z, b, w0, w1, h in st],
            [np.array([s * w0, b - 0.03, z]) for z, b, w0, w1, h in st], [np.array([s * (w0 - top_in), b, z]) for z, b, w0, w1, h in st]]
        for j, (a, b) in enumerate(zip(rows, rows[1:])):
            for k in range(len(a) - 1):
                q = [a[k], a[k + 1], b[k + 1], b[k]]
                n = np.linalg.norm
                m.face(q if s < 0 else [q[1], q[0], q[3], q[2]], PAINT, P0, lines=(0, 1 if j != 1 else 1))
        for z in posts if kind != "van" else posts[1:]:  # the doors' edges
            w1 = np.interp(z, [q[0] for q in st], [q[3] for q in st])
            w0 = np.interp(z, [q[0] for q in st], [q[2] for q in st])
            b = np.interp(z, [q[0] for q in st], [q[1] for q in st])
            for y0, y1, x0, x1 in ((sill + 0.08, 0.61, w1 - 0.045, w1), (0.61, b - 0.03, w1, w0)):
                q = [np.array([s * (x0 + 0.004), y0, z - 0.008]), np.array([s * (x0 + 0.004), y0, z + 0.008]), np.array([s * (x1 + 0.004), y1, z + 0.008]), np.array([s * (x1 + 0.004), y1, z - 0.008])]
                m.face(q[::-1] if s > 0 else q, BLACK, INK, lines=False)
        # a chrome line, a handle, a mirror
        z0, z1 = st[1][0], st[-2][0]
        xs = lambda z: np.interp(z, [q[0] for q in st], [q[3] for q in st])
        m.bar((s * (W + 0.004), 0.60, (z0 + z1) / 2 - (z1 - z0) / 2 + 0.1), (s * (W + 0.004), 0.60, (z0 + z1) / 2), 0.025, CHROME, STEEL)
        m.bar((s * (W + 0.004), 0.60, (z0 + z1) / 2), (s * (W + 0.0), 0.60, z1 - 0.15), 0.025, CHROME, STEEL)
        hz = posts[1] + 0.13
        m.bar((s * (W - 0.01), 0.76, hz), (s * (W - 0.01), 0.76, hz + 0.16), 0.03, CHROME, STEEL)
        mz = roof[0][0] - 0.12
        m.box(Frame((s * (W + 0.04), st[3][1] + 0.05, mz), (1, 0, 0), (0, 0, 1)), -0.07, 0.07, 0, 0.11, -0.05, 0.05, CHROME, STEEL, skip="")
        # wheels in black arches
        for i, z in enumerate(ax):
            arch(m, s * (W + 0.006), r, z, r + 0.075)
            wheel(m, s * (W + 0.016), r, z, r, i == 0)
    # its flat top: boot and bonnet
    loft(m, [[np.array([-(w0 - top_in), b, z]) for z, b, w0, w1, h in st], [np.array([(w0 - top_in), b, z]) for z, b, w0, w1, h in st]], flip=False, line_u=False)
    if kind != "van":  # a crease down the bonnet, and the lid
        for x in (-0.42, 0.42):
            m.face([np.array([x - 0.007, 0.0, 0]) + q for q in ((0, st[-3][1] + 0.012, roof[0][0] + 0.12), (0.014, st[-3][1] + 0.012, roof[0][0] + 0.12), (0.014, st[-2][1] + 0.012, st[-2][0] - 0.1), (0, st[-2][1] + 0.012, st[-2][0] - 0.1))][::-1], BLACK, INK, lines=False)
    # under it
    m.face([(-W + 0.05, sill, L), (W - 0.05, sill, L), (W - 0.05, sill, -L), (-W + 0.05, sill, -L)][::-1], BLACK, INK, lines=False)
    # its house: roof points [z, y, half width], from the bottom of the windscreen over the roof to the bottom of the rear window
    base = lambda z: float(np.interp(z, [q[0] for q in st], [q[1] for q in st]))
    n = len(roof)
    for k in range(n - 1):
        (z0, y0, x0), (z1, y1, x1) = roof[k], roof[k + 1]
        glass = k == 0 or (k == n - 2 and kind != "van")
        q = [np.array([-x0, y0, z0]), np.array([x0, y0, z0]), np.array([x1, y1, z1]), np.array([-x1, y1, z1])]
        m.face(q, PAINT, P0)
        if glass or (kind == "van" and k == n - 2):
            c = sum(q) / 4
            nrm = np.cross(q[1] - q[0], q[3] - q[0])
            nrm /= np.linalg.norm(nrm)
            f = (0.88, 0.84) if glass else (0.0, 0.0)
            if glass:
                m.face([c + (p - c) * f[0] + nrm * 0.006 for p in q], GLASS, (0.10, 0.10, 0.12))
            else:  # the van's two rear doors
                for s in (1, -1):
                    m.face([np.array([s * 0.44 + dx, y, -2.60]) for dx, y in ((-0.30, 1.35), (0.30, 1.35), (0.28, 1.85), (-0.28, 1.85))][::-1], GLASS, (0.10, 0.10, 0.12))
    side_top = roof[1:-1]
    for s in (1, -1):
        pts = [np.array([s * x, y, z]) for z, y, x in roof]
        bz = [q[0] for q in roof]
        low = [np.array([s * roof[0][2], base(roof[0][0]), roof[0][0]]), np.array([s * roof[-1][2], base(roof[-1][0]), roof[-1][0]])]
        # one flat side: windscreen foot, roof front, (van: brow), roof rear, rear foot
        poly = pts
        for k in range(1, len(poly) - 1):
            t = [poly[0], poly[k], poly[k + 1]]
            m.face(t if s < 0 else t[::-1], PAINT, P0, (1, 1), lines=False)
        # the windows in it, between the posts
        def edge(z):  # height of the roof line and how far out it is there
            return np.interp(-z, [-q for q in bz], [q[1] for q in roof]), np.interp(-z, [-q for q in bz], [q[2] for q in roof])
        cuts = {"coupe": [(0.70, -0.30), (-0.42, -1.22)], "wagon": [(0.88, -0.38), (-0.52, -1.34), (-1.46, -2.38)], "van": [(1.50, 0.36)]}[kind]
        for z0, z1 in cuts:
            yb = 0.05
            t0, t1 = z0, z1
            pts4 = []
            for z, y in ((z0, None), (z1, None)):
                pts4.append(z)
            lo = max(base(z0), base(z1)) + yb
            top = max(q[1] for q in roof) - 0.09
            # where this height's roof line lies
            zf = lambda y, front: np.interp(y, [roof[0][1], roof[1][1]], [roof[0][0], roof[1][0]]) if front else np.interp(y, [roof[-1][1], roof[-2][1]], [roof[-1][0], roof[-2][0]])
            a = [(min(z0, zf(lo, True) - 0.07), lo), (max(z1, zf(lo, False) + 0.09), lo), (max(z1, zf(top, False) + 0.09), top), (min(z0, zf(top, True) - 0.07), top)]
            x_at = lambda y: np.interp(y, [roof[0][1], roof[1][1]], [roof[0][2], roof[1][2]]) if kind != "van" else np.interp(y, [1.12, 1.92], [0.90, 0.84])
            q = [np.array([s * (x_at(y) + 0.030), y, z]) for z, y in a]
            m.face(q[::-1] if s < 0 else q, GLASS, (0.10, 0.10, 0.12))
    # nose and tail
    zf, zb = st[-1], st[0]
    for sg, (z, b, w0, w1, h) in ((1, zf), (-1, zb)):
        f = Frame((0, 0, z), (sg, 0, 0), (0, 0, sg))
        pts = [(-(w1 - 0.05), sill), (w1 - 0.05, sill), (w1, h), (w0, b - 0.03), (w0 - top_in, b), (-(w0 - top_in), b), (-w0, b - 0.03), (-w1, h)]
        for k in range(1, 7):
            m.face([f.at(*pts[0]), f.at(*pts[k]), f.at(*pts[k + 1])], PAINT, P0, (1, 1), lines=False)
        # bumper
        m.box(f, -W + 0.02, W - 0.02, 0.34, 0.48, -0.10, 0.10, CHROME, STEEL, skip="")
        if sg > 0:
            m.rect(f, -0.50, 0.50, 0.52, b - 0.06, 0.012, SHUTTER, (0.10, 0.10, 0.11))
            for s in (1, -1):
                m.disc(f.at(s * 0.67, (0.52 + b - 0.06) / 2, 0.014), (0, 0, 1), 0.125, 12, CHROME, STEEL)
                m.disc(f.at(s * 0.67, (0.52 + b - 0.06) / 2, 0.020), (0, 0, 1), 0.098, 12, HEAD, (1, 0.93, 0.78))
        else:
            for s in (1, -1):
                m.rect(f, s * 0.60 - 0.18, s * 0.60 + 0.18, 0.54, b - 0.10, 0.012, TAIL, (0.75, 0.05, 0.04))
            m.rect(f, -0.24, 0.24, 0.52, 0.66, 0.012, PLAIN, (0.42, 0.42, 0.40))
    return m


def bus():
    """The number 14: 12 m, standing at its stop with the lights still on."""
    m = Mesh()
    hw, L, top = 1.27, 6.0, 3.05
    pale, dark = (0.46, 0.44, 0.42), (0.36, 0.10, 0.09)
    for s in (1, -1):  # (its own left, right)
        f = Frame((s * hw, 0, 0), (0, 0, -s), (s, 0, 0))
        m.rect(f, -L + 0.05, L - 0.05, 0.32, 0.72, 0, PLAIN, pale)
        m.rect(f, -L + 0.05, L - 0.05, 0.72, 1.25, 0, PLAIN, dark)
        m.rect(f, -L + 0.05, L - 0.05, 1.25, 2.75, 0, PLAIN, pale)
        n = 7
        for k in range(n):
            u = -L + 0.35 + k * (2 * L - 0.7) / n
            m.rect(f, u + 0.06, u + (2 * L - 0.7) / n - 0.06, 1.42, 2.32, 0.006, LIT, (0.55 + 0.3 * (k % 3 == 1), 0.2 + 0.1 * (k % 2), 0.3))
        for z in (3.6, -3.0):
            arch(m, s * (hw + 0.008), 0.48, z, 0.60, 0.33)
            wheel(m, s * (hw + 0.02), 0.48, z, 0.48, z > 0)
        if s < 0:  # (its doors are on its right, at the pavement)
            for u in (-4.55 + 0.0, 0.7):
                pass
            for z in (4.95, -0.4):
                g = f.moved(-s * -1 * 0 + (z if s < 0 else -z), 0)
                m.rect(g, -0.55, 0.55, 0.36, 2.40, 0.012, PLAIN, (0.12, 0.12, 0.13))
                for d in (-0.27, 0.27):
                    m.rect(g, d - 0.21, d + 0.21, 0.55, 2.30, 0.02, SHOP_LIT, (0.5, 0.2, 0.2))
    for sg in (1, -1):
        f = Frame((0, 0, sg * L), (sg, 0, 0), (0, 0, sg))
        m.rect(f, -hw, hw, 0.32, 1.25, 0, PLAIN, dark)
        m.rect(f, -hw, hw, 1.25, 2.75, 0, PLAIN, pale)
        m.rect(f, -hw + 0.12, hw - 0.12, 1.32, 2.28, 0.008, LIT, (0.7, 0.3, 0.5))
        m.box(f, -hw + 0.03, hw - 0.03, 0.34, 0.50, 0, 0.10, CHROME, STEEL)
        m.rect(f, -0.95, 0.95, 2.36, 2.36 + 1.9 / 8 + 0.05, 0.01, SIGN + 11, (0.05, 0.05, 0.06))
        for s in (1, -1):
            m.disc(f.at(s * 0.95, 0.88, 0.014), (0, 0, sg), 0.13, 12, HEAD if sg > 0 else TAIL, (1, 0.93, 0.78) if sg > 0 else (0.75, 0.05, 0.04))
    # roof with a round edge
    ring = [(hw, 2.75), (hw - 0.10, 2.95), (hw - 0.40, top), (-(hw - 0.40), top), (-(hw - 0.10), 2.95), (-hw, 2.75)]
    for (x0, y0), (x1, y1) in zip(ring, ring[1:]):
        m.face([(x0, y0, L), (x0, y0, -L), (x1, y1, -L), (x1, y1, L)], PLAIN, pale)
    for sg in (1, -1):
        for k in range(1, 5):
            t = [np.array([ring[0][0], ring[0][1], sg * L]), np.array([ring[k][0], ring[k][1], sg * L]), np.array([ring[k + 1][0], ring[k + 1][1], sg * L])]
            m.face(t if sg > 0 else t[::-1], PLAIN, pale, (1, 1), lines=False)
    m.face([(-hw, 0.32, L), (-hw, 0.32, -L), (hw, 0.32, -L), (hw, 0.32, L)][::-1], BLACK, INK, lines=False)
    return m


def blob(m, st, n=12, kind=PLAIN, col=P0, power=2.4, twist=None, caps=True):
    """A round body along z: st = [z, y, half its width, half its height]; `power` above 2 makes it boxier."""
    def ring(z, y, w, h):
        a = [2 * np.pi * k / n for k in range(n)]
        r = lambda c: np.sign(c) * abs(c) ** (2 / power)
        return [np.array([r(np.cos(t)) * w, y + r(np.sin(t)) * h, z]) for t in a]
    rows = [ring(*q) for q in st]
    def out(j, k):
        k %= n
        along = rows[min(j + 1, len(rows) - 1)][k] - rows[max(j - 1, 0)][k]
        round_ = rows[j][(k + 1) % n] - rows[j][k - 1]
        q = np.cross(round_, along)
        return q / max(np.linalg.norm(q), 1e-9)
    for j in range(len(rows) - 1):
        for k in range(n):
            o = (k + 1) % n
            m.face([rows[j][k], rows[j][o], rows[j + 1][o], rows[j + 1][k]], kind, col, lines=False, normals=[out(j, k), out(j, o), out(j + 1, o), out(j + 1, k)])
    if caps:
        for q, s in ((rows[0], -1), (rows[-1], 1)):
            mid = sum(q) / n
            for k in range(n):
                t = [mid, q[k], q[(k + 1) % n]]
                m.face(t if s > 0 else [t[0], t[2], t[1]], kind, col, lines=False)


def tube(m, pts, r, n=7, kind=CHROME, col=STEEL):
    """A round pipe through these points."""
    pts = [np.array(q, float) for q in pts]
    rows, outs = [], []
    side = None
    for j, q in enumerate(pts):
        d = pts[min(j + 1, len(pts) - 1)] - pts[max(j - 1, 0)]
        d /= np.linalg.norm(d)
        if side is None:
            side = np.cross(d, [0, 1.0, 0]) if abs(d[1]) < 0.9 else np.cross(d, [1.0, 0, 0])
        side = side - d * (side @ d)
        side /= np.linalg.norm(side)
        up = np.cross(d, side)
        o = [side * np.cos(2 * np.pi * k / n) + up * np.sin(2 * np.pi * k / n) for k in range(n)]
        w = r[j] if isinstance(r, (list, tuple)) else r
        rows.append([q + v * w for v in o])
        outs.append(o)
    for j in range(len(rows) - 1):
        for k in range(n):
            o = (k + 1) % n
            m.face([rows[j][k], rows[j][o], rows[j + 1][o], rows[j + 1][k]], kind, col, lines=False, normals=[outs[j][k], outs[j][o], outs[j + 1][o], outs[j + 1][k]])
    for q, s in ((rows[0], -1), (rows[-1], 1)):
        for k in range(1, n - 1):
            m.face([q[0], q[k], q[k + 1]] if s > 0 else [q[0], q[k + 1], q[k]], BLACK, INK, lines=False)


def bike():
    """Heavy, black, round: fat tyres, a long tank like a drop, a fork of two bright tubes, two cylinders in a V."""
    m = Mesh()
    blk, grey, dark = (0.24, 0.24, 0.28), (0.42, 0.42, 0.45), (0.25, 0.25, 0.28)
    tyre = (0.21, 0.21, 0.23)
    FZ, RZ = 0.80, -0.74
    n = 20
    p = lambda z, r, a, q, x: np.array([x, r + np.sin(a) * q, z + np.cos(a) * q])
    for z, r, w in ((FZ, 0.345, 0.072), (RZ, 0.335, 0.095)):
        # the tyre, round across too
        cut = [(-0.62 * w, r * 0.70), (-w, r * 0.80), (-0.86 * w, r * 0.93), (-0.40 * w, r), (0.40 * w, r), (0.86 * w, r * 0.93), (w, r * 0.80), (0.62 * w, r * 0.70)]
        nor = [(-1, -.2), (-1, 0), (-.8, .6), (-.3, .95), (.3, .95), (.8, .6), (1, 0), (1, -.2)]
        for k in range(n):
            a, b = 2 * np.pi * k / n, 2 * np.pi * (k + 1) / n
            for (x0, q0), (x1, q1), g0, g1 in zip(cut, cut[1:], nor, nor[1:]):
                v = lambda t, g: np.array([g[0], np.sin(t) * g[1], np.cos(t) * g[1]]) / np.hypot(*g)
                m.face([p(z, r, a, q0, x0), p(z, r, b, q0, x0), p(z, r, b, q1, x1), p(z, r, a, q1, x1)], PLAIN, tyre, lines=False, normals=[v(a, g0), v(b, g0), v(b, g1), v(a, g1)])
            for s in (1, -1): # the rim: a bright lip and a dark bed
                for q0, q1, x0, x1, c, kd in ((0.71, 0.64, 0.60, 0.50, STEEL, CHROME), (0.64, 0.58, 0.50, 0.12, dark, PLAIN)):
                    f = [p(z, r, a, r * q0, s * w * x0), p(z, r, b, r * q0, s * w * x0), p(z, r, b, r * q1, s * w * x1), p(z, r, a, r * q1, s * w * x1)]
                    m.face(f[::-1] if s > 0 else f, kd, c, lines=False)
        for k in range(5): # cast spokes
            a = 2 * np.pi * (k + 0.25) / 5
            for s in (0.16, -0.16):
                m.bar(p(z, r, a + s * 1.6, 0.03, 0), p(z, r, a + s, r * 0.63, 0), 0.026, PLAIN, grey, deep=0.03)
        tube(m, [(-w - 0.02, r, z), (w + 0.02, r, z)], 0.050, 10, PLAIN, grey)
        for s in (1, -1): # the disc of the brake
            m.disc((s * (w * 0.62), r, z), (s, 0, 0), 0.115, 14, CHROME, (0.42, 0.42, 0.45))
            m.disc((s * (w * 0.62 + 0.004), r, z), (s, 0, 0), 0.066, 10, BLACK, INK)
    # the fork: lower legs, bright upper tubes, two clamps
    top, foot = np.array([0, 0.98, 0.45]), np.array([0, 0.345, FZ])
    at = lambda t, x: (x, *(foot + (top - foot) * t)[1:])
    for s in (1, -1):
        x = s * 0.115
        tube(m, [at(0.0, x), at(0.05, x), at(0.50, x)], [0.030, 0.037, 0.037], 8, PLAIN, grey)
        tube(m, [at(0.50, x), at(1.0, x)], 0.025, 8, CHROME, (0.62, 0.62, 0.66))
        tube(m, [at(0.49, x), at(0.53, x)], 0.044, 8, BLACK, INK)
        tube(m, [(s * 0.075, 0.345, FZ), (s * 0.145, 0.345, FZ)], 0.036, 8, CHROME, STEEL)
    for t in (0.70, 0.97):
        a = np.array(at(t, 0))
        m.bar(a - [0.15, 0, 0], a + [0.15, 0, 0], 0.075, PLAIN, dark, deep=0.045, ends=True)
    # bars, grips, mirrors
    for s in (1, -1):
        tube(m, [(s * 0.03, 1.01, 0.44), (s * 0.10, 1.05, 0.42), (s * 0.22, 1.10, 0.36), (s * 0.34, 1.09, 0.25)], 0.016, 6, CHROME, STEEL)
        tube(m, [(s * 0.32, 1.092, 0.27), (s * 0.44, 1.07, 0.15)], 0.024, 7, BLACK, INK)
        tube(m, [(s * 0.31, 1.10, 0.30), (s * 0.44, 1.08, 0.215)], 0.008, 4, CHROME, STEEL)
        tube(m, [(s * 0.29, 1.10, 0.30), (s * 0.34, 1.21, 0.31), (s * 0.38, 1.26, 0.29)], 0.008, 4, BLACK, INK)
        m.lathe((s * 0.41, 1.285, 0.30), [[0.0, 0.045], [0.045, 0.035], [0.066, 0.0]], 10, PAINT, blk, up=(0, 0, 1), smooth=True, lines=False)
        m.disc((s * 0.41, 1.285, 0.300), (0, 0, -1), 0.064, 10, GLASS, (0.3, 0.3, 0.3))
    # the lamp, and two clocks behind it
    m.lathe((0, 0.885, 0.52), [[0.0, -0.10], [0.055, -0.085], [0.098, -0.03], [0.112, 0.045]], 14, PAINT, blk, up=(0, 0, 1), smooth=True, lines=False)
    m.lathe((0, 0.885, 0.52), [[0.112, 0.045], [0.112, 0.065], [0.094, 0.070]], 14, CHROME, STEEL, up=(0, 0, 1), lines=False)
    m.disc((0, 0.885, 0.585), (0, 0, 1), 0.098, 14, GLASS, (0.42, 0.42, 0.42))
    for s in (1, -1):
        m.lathe((s * 0.062, 1.045, 0.475), [[0.040, -0.05], [0.050, 0.0]], 10, PAINT, blk, up=(0, 0.86, -0.5), smooth=True, lines=False)
        m.disc(np.array([s * 0.062, 1.045, 0.475]), (0, 0.86, -0.5), 0.050, 10, GLASS, (0.30, 0.30, 0.30))
    # mudguards that follow the wheels
    for z, r, w, a0, a1 in ((FZ, 0.345, 0.095, 0.30, 2.45), (RZ, 0.335, 0.115, 0.95, 3.05)):
        a = np.linspace(a0, a1, 9)
        for t, u in zip(a, a[1:]):
            q = r + 0.035
            pr = [(-w, -0.045), (-0.75 * w, 0.004), (0, 0.022), (0.75 * w, 0.004), (w, -0.045)]
            nr = [(-1, .1), (-.7, .7), (0, 1), (.7, .7), (1, .1)]
            for (x0, d0), (x1, d1), g0, g1 in zip(pr, pr[1:], nr, nr[1:]):
                v = lambda t_, g: np.array([g[0], np.sin(t_) * g[1], np.cos(t_) * g[1]]) / np.hypot(*g)
                f = [p(z, r, t, q + d0, x0), p(z, r, u, q + d0, x0), p(z, r, u, q + d1, x1), p(z, r, t, q + d1, x1)]
                nn = [v(t, g0), v(u, g0), v(u, g1), v(t, g1)]
                m.face(f, PAINT, blk, lines=False, normals=nn)
                m.face(f[::-1], BLACK, INK, lines=False)
    # tank: a drop, broad and high in front; the seat dips behind it and rises
    blob(m, [[0.42, 0.865, 0.030, 0.030], [0.385, 0.868, 0.095, 0.075], [0.30, 0.872, 0.150, 0.115], [0.17, 0.866, 0.172, 0.128], [0.03, 0.848, 0.160, 0.117], [-0.09, 0.822, 0.125, 0.092], [-0.18, 0.800, 0.080, 0.060], [-0.21, 0.795, 0.030, 0.030]], 16, PAINT, blk, 2.2)
    m.lathe((0, 0.985, 0.17), [[0.040, 0.0], [0.040, 0.018], [0.0, 0.022]], 10, CHROME, STEEL, lines=False)
    blob(m, [[-0.13, 0.785, 0.075, 0.030], [-0.22, 0.765, 0.125, 0.045], [-0.38, 0.755, 0.150, 0.050], [-0.52, 0.785, 0.140, 0.055], [-0.62, 0.830, 0.115, 0.050], [-0.80, 0.835, 0.095, 0.040], [-0.88, 0.835, 0.045, 0.025]], 12, PLAIN, (0.27, 0.17, 0.14), 2.8)
    # frame
    for s in (1, -1):
        tube(m, [(s * 0.03, 0.80, 0.44), (s * 0.085, 0.45, 0.36), (s * 0.115, 0.21, 0.22), (s * 0.125, 0.19, -0.20), (s * 0.120, 0.335, -0.42)], 0.020, 6, PLAIN, dark)
        tube(m, [(s * 0.120, 0.335, -0.36), (s * 0.125, 0.335, RZ)], 0.026, 6, PLAIN, dark)
        tube(m, [(s * 0.115, 0.70, -0.52), (s * 0.130, 0.355, -0.70)], 0.018, 6, CHROME, STEEL)
        tube(m, [(s * 0.115, 0.64, -0.55), (s * 0.128, 0.42, -0.665)], 0.036, 8, PLAIN, dark)
        tube(m, [(s * 0.05, 0.72, -0.10), (s * 0.115, 0.70, -0.52), (s * 0.095, 0.80, -0.82)], 0.018, 6, PLAIN, dark)
        m.bar((s * 0.13, 0.24, -0.02), (s * 0.27, 0.24, -0.02), 0.028, BLACK, INK, ends=True)
    # engine: the case with its round covers, two cylinders in a V with fins
    blob(m, [[0.24, 0.33, 0.06, 0.07], [0.19, 0.33, 0.115, 0.115], [0.02, 0.33, 0.125, 0.125], [-0.20, 0.35, 0.120, 0.120], [-0.32, 0.36, 0.075, 0.08]], 12, PLAIN, dark, 3.0)
    for s in (1, -1):
        m.lathe((s * 0.118, 0.33, 0.06), [[0.105, 0.0], [0.098, 0.026], [0.045, 0.038], [0.0, 0.038]], 14, CHROME, (0.44, 0.44, 0.47), up=(s, 0, 0), smooth=True, lines=False)
        m.lathe((s * 0.112, 0.36, -0.19), [[0.075, 0.0], [0.068, 0.024], [0.0, 0.030]], 12, PLAIN, grey, up=(s, 0, 0), smooth=True, lines=False)
    for a in (0.42, -0.42):
        up = np.array([0, np.cos(a), np.sin(a)])
        foot_ = np.array([0, 0.42, 0.0])
        prof = [[0.070, 0.0]]
        for k in range(6):
            h = 0.045 + k * 0.034
            prof += [[0.072, h], [0.102, h + 0.004], [0.102, h + 0.014], [0.072, h + 0.018]]
        prof += [[0.088, 0.262], [0.080, 0.315], [0.040, 0.330], [0.0, 0.330]]
        m.lathe(foot_, prof, 12, PLAIN, grey, up=up, lines=False)
    m.lathe((0.075, 0.625, 0.0), [[0.078, 0.0], [0.078, 0.055], [0.050, 0.070], [0.0, 0.070]], 14, CHROME, STEEL, up=(1, 0, 0), smooth=True, lines=False) # air cleaner
    # exhausts: out of the front cylinder in a bow, back low on the right; the second above it
    tube(m, [(-0.06, 0.64, 0.17), (-0.12, 0.60, 0.29), (-0.155, 0.42, 0.33), (-0.165, 0.25, 0.22), (-0.170, 0.215, 0.02), (-0.172, 0.215, -0.25), (-0.175, 0.235, -0.40), (-0.180, 0.275, -1.02)], [0.024, 0.026, 0.026, 0.026, 0.026, 0.028, 0.046, 0.050], 9)
    tube(m, [(-0.07, 0.64, -0.13), (-0.150, 0.58, -0.19), (-0.178, 0.42, -0.22), (-0.182, 0.345, -0.36), (-0.186, 0.350, -0.46), (-0.190, 0.390, -1.00)], [0.024, 0.026, 0.026, 0.027, 0.044, 0.048], 9)
    # rear lamp, number plate (blank), side stand
    m.lathe((0, 0.755, -1.02), [[0.040, 0.0], [0.040, 0.035]], 10, PAINT, blk, up=(0, 0, -1), lines=False)
    m.disc((0, 0.755, -1.057), (0, 0, -1), 0.040, 10, TAIL, (0.5, 0.05, 0.04))
    m.bar((0, 0.70, -0.98), (0, 0.755, -1.02), 0.03, PAINT, blk)
    m.face([(0.08, 0.62, -1.075), (-0.08, 0.62, -1.075), (-0.08, 0.71, -1.06), (0.08, 0.71, -1.06)], PLAIN, (0.30, 0.29, 0.27))
    m.bar((0.13, 0.22, -0.10), (0.27, 0.01, -0.04), 0.026, PLAIN, dark)
    return m


if __name__ == "__main__":
    import sys
    o = {k: car(k) for k in ("coupe", "wagon", "van")}
    for k, q in o.items():
        print(k, q.tris(), np.array(q.p).min(0).round(2), np.array(q.p).max(0).round(2))
    print("bus", bus().tris(), "bike", bike().tris())
    write_glb(sys.argv[1], o)
