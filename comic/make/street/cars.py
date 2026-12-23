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


def bike():
    m = Mesh()
    blk, tank = (0.10, 0.10, 0.115), (0.16, 0.05, 0.05)
    r = 0.32
    n = 14
    for z, wide in ((0.76, 0.055), (-0.72, 0.075)):
        for k in range(n):
            a, b = 2 * np.pi * k / n, 2 * np.pi * (k + 1) / n
            p = lambda t, q, x: np.array([x, r + np.sin(t) * q, z + np.cos(t) * q])
            m.face([p(a, r, -wide), p(b, r, -wide), p(b, r, wide), p(a, r, wide)], BLACK, RUBBER, lines=False)
            m.face([p(a, r * 0.72, wide), p(b, r * 0.72, wide), p(b, r * 0.72, -wide), p(a, r * 0.72, -wide)], BLACK, RUBBER, lines=False)
            for s in (1, -1):
                q = [p(a, r, s * wide), p(b, r, s * wide), p(b, r * 0.72, s * wide), p(a, r * 0.72, s * wide)]
                m.face(q if s > 0 else q[::-1], PLAIN, RUBBER, lines=False)
            if k % 2 == 0:
                m.flat_bar((0, r, z), p(a, r * 0.74, 0), (0, 0.012 * np.cos(a), -0.012 * np.sin(a)), CHROME, STEEL)
        m.lathe((-0.06, r, z), [[0.05, 0], [0.05, 0.12]], 6, CHROME, STEEL, up=(1, 0, 0))
    # forks, bars, lamp
    for s in (1, -1):
        m.bar((s * 0.09, r, 0.76), (s * 0.09, 0.90, 0.47), 0.04, CHROME, STEEL)
        m.bar((s * 0.05, 0.97, 0.42), (s * 0.30, 1.03, 0.34), 0.03, CHROME, STEEL)
        m.bar((s * 0.30, 1.03, 0.34), (s * 0.40, 0.99, 0.20), 0.04, BLACK, INK)
        m.bar((s * 0.10, 0.30, -0.10), (s * 0.10, r, -0.72), 0.035, CHROME, STEEL)
        m.bar((s * 0.14, 0.24, 0.30), (s * 0.16, 0.22, -0.95), 0.075, CHROME, STEEL, ends=True)  # exhaust
        m.bar((s * 0.13, 0.62, -0.42), (s * 0.13, r, -0.70), 0.045, CHROME, STEEL)
        m.bar((s * 0.10, 0.55, 0.20), (s * 0.15, 0.24, 0.30), 0.05, CHROME, STEEL)
    m.lathe((0, 0.86, 0.50), [[0.0, -0.10], [0.085, -0.02], [0.09, 0.05]], 10, CHROME, STEEL, up=(0, 0, 1))
    m.disc((0, 0.86, 0.552), (0, 0, 1), 0.085, 10, GLASS, (0.3, 0.3, 0.3))
    m.bar((0, 0.62, 0.46), (0, 0.90, 0.44), 0.07, IRON, blk)
    m.bar((0, 0.80, 0.40), (0, 0.50, -0.42), 0.05, IRON, blk)
    m.bar((0, 0.62, 0.44), (0, 0.24, 0.26), 0.05, IRON, blk)
    m.bar((0, 0.24, 0.26), (0, 0.24, -0.36), 0.05, IRON, blk)
    # tank, seat, mudguards, engine
    f = Frame((0, 0, 0), (0, 0, -1), (1, 0, 0))
    m.box(f, -0.36, 0.06, 0.70, 0.90, -0.13, 0.13, PLAIN, tank, skip="", taper=0.05)
    m.box(f, 0.06, 0.62, 0.66, 0.76, -0.12, 0.12, PLAIN, blk, skip="", taper=0.03)
    m.box(f, 0.40, 0.95, 0.60, 0.66, -0.09, 0.09, PLAIN, tank, skip="")
    m.box(f, 0.94, 1.02, 0.56, 0.64, -0.05, 0.05, TAIL, (0.5, 0.05, 0.04), skip="")
    m.box(f, -0.98, -0.52, 0.655, 0.685, -0.07, 0.07, PLAIN, tank, skip="")
    m.box(f, -0.22, 0.30, 0.24, 0.46, -0.13, 0.13, SHUTTER, (0.30, 0.30, 0.32), skip="")
    for a in (-0.16, 0.12):
        m.box(f, a, a + 0.15, 0.46, 0.68, -0.09, 0.09, SHUTTER, (0.36, 0.36, 0.38), skip="")
    m.bar((0.16, 0.26, -0.05), (0.30, 0.01, -0.02), 0.03, IRON, blk)
    return m


if __name__ == "__main__":
    import sys
    o = {k: car(k) for k in ("coupe", "wagon", "van")}
    for k, q in o.items():
        print(k, q.tris(), np.array(q.p).min(0).round(2), np.array(q.p).max(0).round(2))
    print("bus", bus().tris(), "bike", bike().tris())
    write_glb(sys.argv[1], o)
