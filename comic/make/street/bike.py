"""Dominic's motorcycle: heavy, black, round, two cylinders in a V. The same machine is ridden (scripts/bike.gd) and
stands on Merrow Street. +Z is its front, +X its left. bike.py OUT.glb writes it in parts, each round its own hinge
(AT, = scripts/bike.gd); cars.bike() puts them together again where the street's light is worked out."""
import sys
import numpy as np
from kit import *

INK = (0.03, 0.03, 0.035)
STEEL, BRIGHT = (0.52, 0.52, 0.55), (0.62, 0.62, 0.66)
BLK, GREY, DARK = (0.24, 0.24, 0.28), (0.42, 0.42, 0.45), (0.25, 0.25, 0.28)
TYRE, SEAT, RED = (0.21, 0.21, 0.23), (0.27, 0.17, 0.14), (0.50, 0.07, 0.06)
FZ, RZ, FR, RR = 0.80, -0.74, 0.345, 0.335
TOP, FOOT = np.array([0, 0.98, 0.45]), np.array([0, 0.345, 0.80])
AT = {"Body": (0, 0, 0), "Fork": tuple(TOP), "WheelF": (0, FR, FZ), "WheelR": (0, RR, RZ), "Stand": (0.13, 0.22, -0.10)}


def smooth(st, k):
    """More rings between the given ones, on a soft curve through them."""
    st = np.array(st, float)
    out = []
    for j in range(len(st) - 1):
        a, b, c, d = st[max(j - 1, 0)], st[j], st[j + 1], st[min(j + 2, len(st) - 1)]
        for t in np.arange(k) / k:
            q = 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
            q[0] = b[0] + (c[0] - b[0]) * t
            out.append(q)
    return [list(q) for q in out] + [list(st[-1])]


def round_face(m, f, kind, col, normals, **k):
    """A face of a round body, turned so that it is seen from outside."""
    f = [np.array(q, float) for q in f]
    n = np.cross(f[2] - f[0], f[-1] - f[1]) if len(f) == 4 else np.cross(f[1] - f[0], f[2] - f[0])
    if n @ sum(normals) < 0:
        f, normals = f[::-1], normals[::-1]
        if "uv" in k:
            k["uv"] = k["uv"][::-1]
    m.face(f, kind, col, lines=False, normals=normals, **k)
    return f


def parts():
    from cars import blob as blob_, tube
    blob = lambda m, st, *a: blob_(m, sorted(st), *a)
    P = {k: Mesh() for k in AT}
    p = lambda z, r, a, q, x: np.array([x, r + np.sin(a) * q, z + np.cos(a) * q])
    n = 36
    # ------------------------------------------------ wheels
    for name, z, r, w in (("WheelF", FZ, FR, 0.072), ("WheelR", RZ, RR, 0.095)):
        m = P[name]
        cut = [(-0.62 * w, r * 0.70), (-0.90 * w, r * 0.75), (-w, r * 0.83), (-0.90 * w, r * 0.92), (-0.55 * w, r * 0.985), (0, r), (0.55 * w, r * 0.985), (0.90 * w, r * 0.92), (w, r * 0.83), (0.90 * w, r * 0.75), (0.62 * w, r * 0.70)]
        nor = [(-.8, -.6), (-1, -.3), (-1, .1), (-.85, .5), (-.4, .92), (0, 1), (.4, .92), (.85, .5), (1, .1), (1, -.3), (.8, -.6)]
        for k in range(n):
            a, b = 2 * np.pi * k / n, 2 * np.pi * (k + 1) / n
            v = lambda t, g: np.array([g[0], np.sin(t) * g[1], np.cos(t) * g[1]]) / np.hypot(*g)
            for j, ((x0, q0), (x1, q1), g0, g1) in enumerate(zip(cut, cut[1:], nor, nor[1:])):
                round_face(m, [p(z, r, a, q0, x0), p(z, r, b, q0, x0), p(z, r, b, q1, x1), p(z, r, a, q1, x1)], WHEEL_F, TYRE, [v(a, g0), v(b, g0), v(b, g1), v(a, g1)],
                    uv=[(j * 0.1, a * r), (j * 0.1, b * r), (j * 0.1 + 0.1, b * r), (j * 0.1 + 0.1, a * r)])
            for s in (1, -1):  # the rim: a bright lip, a dark bed
                for q0, q1, x0, x1, c, kd in ((0.715, 0.655, 0.62, 0.52, BRIGHT, CHROME), (0.655, 0.60, 0.52, 0.10, DARK, PLAIN)):
                    f = [p(z, r, a, r * q0, s * w * x0), p(z, r, b, r * q0, s * w * x0), p(z, r, b, r * q1, s * w * x1), p(z, r, a, r * q1, s * w * x1)]
                    m.face(f[::-1] if s > 0 else f, kd, c, lines=False)
        for k in range(5):  # cast spokes, in pairs
            a = 2 * np.pi * (k + 0.25) / 5
            for s in (0.16, -0.16):
                m.bar(p(z, r, a + s * 1.6, 0.03, 0), p(z, r, a + s, r * 0.64, 0), 0.024, PLAIN, GREY, deep=0.034)
        tube(m, [(-w - 0.02, r, z), (-w, r, z), (w, r, z), (w + 0.02, r, z)], [0.034, 0.050, 0.050, 0.034], 14, PLAIN, GREY)
        for s in (1, -1):  # the disc of the brake, with its holes
            x = s * w * 0.62
            m.disc((x, r, z), (s, 0, 0), 0.128, 26, CHROME, (0.42, 0.42, 0.45))
            m.disc((x + s * 0.003, r, z), (s, 0, 0), 0.080, 18, BLACK, INK)
            m.disc((x + s * 0.005, r, z), (s, 0, 0), 0.056, 14, PLAIN, GREY)
            for k in range(9):
                a = 2 * np.pi * k / 9
                m.disc(p(z, r, a, 0.104, x + s * 0.002), (s, 0, 0), 0.0075, 5, BLACK, INK)
    # ------------------------------------------------ the fork and all that turns with it
    m = P["Fork"]
    at = lambda t, x: (x, *(FOOT + (TOP - FOOT) * t)[1:])
    for s in (1, -1):
        x = s * 0.115
        tube(m, [at(-0.02, x), at(0.05, x), at(0.30, x), at(0.50, x)], [0.030, 0.038, 0.036, 0.037], 14, PLAIN, GREY)
        tube(m, [at(0.50, x), at(1.0, x)], 0.025, 14, CHROME, BRIGHT)
        tube(m, [at(0.485, x), at(0.535, x)], 0.044, 14, BLACK, INK)
        tube(m, [at(0.995, x), at(1.018, x)], 0.028, 10, CHROME, STEEL)
        tube(m, [(s * 0.075, 0.345, FZ), (s * 0.150, 0.345, FZ)], 0.032, 10, CHROME, STEEL)
        m.box(Frame((s * 0.086, 0.42, FZ - 0.118), (0, 0, 1), (s, 0, 0)), -0.035, 0.035, -0.045, 0.045, -0.02, 0.022, PLAIN, DARK, skip="", lines=False, taper=0.008)  # what grips the disc
        tube(m, [(s * 0.10, 0.45, FZ - 0.11), (s * 0.135, 0.62, 0.66), (s * 0.13, 0.80, 0.56), (s * 0.10, 0.98, 0.45)], 0.006, 5, BLACK, INK)
    for t, h in ((0.70, 0.050), (0.97, 0.045)):
        a = np.array(at(t, 0))
        m.bar(a - [0.142, 0, 0], a + [0.142, 0, 0], 0.052, BLACK, INK, deep=h, ends=True)
    for s in (1, -1):  # bars, grips, levers, switches, cables, mirrors
        tube(m, smooth([(s * 0.02, 1.012, 0.442), (s * 0.10, 1.05, 0.42), (s * 0.22, 1.10, 0.36), (s * 0.34, 1.09, 0.25)], 3), 0.0155, 10, CHROME, STEEL)
        tube(m, [(s * 0.318, 1.0925, 0.272), (s * 0.325, 1.0912, 0.265), (s * 0.435, 1.071, 0.154), (s * 0.450, 1.068, 0.139)], [0.021, 0.0235, 0.0235, 0.020], 12, WOOD, INK)
        tube(m, [(s * 0.292, 1.096, 0.298), (s * 0.316, 1.092, 0.274)], 0.027, 10, BLACK, INK)
        tube(m, smooth([(s * 0.296, 1.100, 0.312), (s * 0.350, 1.094, 0.298), (s * 0.41, 1.082, 0.240), (s * 0.462, 1.074, 0.178)], 2), [0.010, 0.009, 0.008, 0.008, 0.007, 0.007, 0.009], 7, CHROME, BRIGHT)
        tube(m, smooth([(s * 0.292, 1.100, 0.310), (s * 0.24, 1.17, 0.42), (s * 0.13, 1.08, 0.53), (s * 0.05, 0.93, 0.44)], 4), 0.0055, 5, BLACK, INK)
        tube(m, [(s * 0.286, 1.104, 0.300), (s * 0.325, 1.20, 0.315), (s * 0.365, 1.255, 0.300)], 0.0075, 7, BLACK, INK)
        m.lathe((s * 0.41, 1.285, 0.300), [[0.0, 0.046], [0.030, 0.042], [0.055, 0.028], [0.070, 0.008], [0.070, 0.0]], 18, PAINT, BLK, up=(0, 0, 1), smooth=True, lines=False)
        m.disc((s * 0.41, 1.285, 0.300), (0, 0, -1), 0.066, 18, GLASS, (0.3, 0.3, 0.3))
        for r0, r1, a0, a1, c in ((0.038, 0.057, 0.55, 1.75, (0.58, 0.60, 0.70)), (0.012, 0.030, 0.80, 1.35, (0.36, 0.37, 0.44)), (0.046, 0.060, 3.5, 4.4, (0.50, 0.08, 0.07))):  # a dull light on its back, drawn on
            hh = lambda r: float(np.interp(r, [0.0, 0.030, 0.055, 0.070], [0.046, 0.042, 0.028, 0.008])) + 0.0015
            q = lambda r, t: (s * 0.41 + r * np.cos(t), 1.285 + r * np.sin(t), 0.300 + hh(r))
            u = np.linspace(a0, a1, 6)
            w_ = lambda k: (r1 - r0) / 2 * np.sin(np.pi * min(max(k / 5, 0.04), 0.96)) ** 0.7
            for k in range(5):
                mid = (r0 + r1) / 2
                m.face([q(mid - w_(k), u[k]), q(mid + w_(k), u[k]), q(mid + w_(k + 1), u[k + 1]), q(mid - w_(k + 1), u[k + 1])], PLAIN, c, lines=False)
        m.lathe((s * 0.062, 1.045, 0.475), [[0.026, -0.075], [0.042, -0.055], [0.052, -0.02], [0.052, 0.0], [0.046, 0.004]], 18, PAINT, BLK, up=(0, 0.86, -0.5), smooth=True, lines=False)
        m.disc(np.array([s * 0.062, 1.045, 0.475]) + np.array([0, 0.86, -0.5]) * 0.003, (0, 0.86, -0.5), 0.047, 18, MIST, (0.62, 0.60, 0.55))  # a clock's face
        tube(m, [(s * 0.115, 0.885, 0.505), (s * 0.120, 0.93, 0.475)], 0.014, 7, BLACK, INK)
    m.lathe((0, 0.885, 0.52), [[0.0, -0.105], [0.040, -0.098], [0.076, -0.070], [0.100, -0.025], [0.110, 0.020], [0.112, 0.045]], 28, PAINT, BLK, up=(0, 0, 1), smooth=True, lines=False)
    m.lathe((0, 0.885, 0.52), [[0.112, 0.045], [0.117, 0.055], [0.114, 0.068], [0.099, 0.072]], 28, CHROME, STEEL, up=(0, 0, 1), smooth=True, lines=False)
    m.lathe((0, 0.885, 0.52), [[0.100, 0.066], [0.070, 0.078], [0.0, 0.084]], 28, HEAD, (0.42, 0.42, 0.42), up=(0, 0, 1), smooth=True, lines=False)

    def guard(m, z, r, w, a0, a1, k):
        pr = [(-w, -0.050), (-0.93 * w, -0.018), (-0.68 * w, 0.008), (0, 0.022), (0.68 * w, 0.008), (0.93 * w, -0.018), (w, -0.050)]
        nr = [(-1, .05), (-.93, .4), (-.55, .85), (0, 1), (.55, .85), (.93, .4), (1, .05)]
        a = np.linspace(a0, a1, k)
        for t, u in zip(a, a[1:]):
            for (x0, d0), (x1, d1), g0, g1 in zip(pr, pr[1:], nr, nr[1:]):
                v = lambda t_, g: np.array([g[0], np.sin(t_) * g[1], np.cos(t_) * g[1]]) / np.hypot(*g)
                q = r + 0.035
                f = [p(z, r, t, q + d0, x0), p(z, r, u, q + d0, x0), p(z, r, u, q + d1, x1), p(z, r, t, q + d1, x1)]
                f = round_face(m, f, PAINT, BLK, [v(t, g0), v(u, g0), v(u, g1), v(t, g1)])
                m.face(f[::-1], BLACK, INK, lines=False)
    guard(m, FZ, FR, 0.095, 0.30, 2.45, 18)
    for s in (1, -1):
        m.bar((s * 0.098, 0.655, FZ - 0.03), (s * 0.110, 0.560, FZ - 0.115), 0.014, CHROME, STEEL)
    # ------------------------------------------------ the body
    m = P["Body"]
    guard(m, RZ, RR, 0.115, 0.95, 3.05, 18)
    tank = [[0.42, 0.865, 0.030, 0.030], [0.405, 0.867, 0.070, 0.056], [0.375, 0.869, 0.108, 0.085], [0.30, 0.872, 0.150, 0.115], [0.17, 0.866, 0.172, 0.128], [0.03, 0.848, 0.160, 0.117], [-0.09, 0.822, 0.125, 0.092], [-0.18, 0.800, 0.080, 0.060], [-0.21, 0.795, 0.030, 0.030]]
    blob(m, smooth(tank, 2), 28, PAINT, BLK, 2.2)
    for s in (1, -1):  # a thin red line along its side, as in the pictures
        q = smooth(tank[2:8], 4)
        line = []
        for z, y, w, h in q[1:-1]:
            a = 0.12 + 0.55 * np.sin(np.pi * np.clip((z + 0.18) / 0.55, 0, 1)) * 0.7
            e = 2 / 2.2
            line.append(np.array([s * np.cos(a) ** e * w, y - 0.012 + np.sin(a) ** e * h * 0.72, z]))
        for a, b in zip(line, line[1:]):
            up = np.array([s * -0.001, 0.0042, 0])
            o = np.array([s * 0.0045, 0.002, 0])
            f = [a - up + o, b - up + o, b + up + o, a + up + o]
            m.face(f if s < 0 else f[::-1], GLOW, RED, lines=False)
    m.lathe((0, 0.985, 0.17), [[0.044, 0.0], [0.044, 0.014], [0.034, 0.024], [0.0, 0.026]], 18, CHROME, STEEL, smooth=True, lines=False)
    seat = [[-0.13, 0.785, 0.075, 0.030], [-0.17, 0.775, 0.105, 0.040], [-0.24, 0.763, 0.132, 0.047], [-0.38, 0.755, 0.150, 0.050], [-0.50, 0.778, 0.145, 0.054], [-0.555, 0.808, 0.130, 0.050], [-0.62, 0.830, 0.115, 0.050], [-0.80, 0.835, 0.095, 0.040], [-0.88, 0.835, 0.045, 0.025]]
    blob(m, smooth(seat, 2), 20, AWNING, SEAT, 2.8)
    for s in (1, -1):  # frame, dampers, pegs
        tube(m, smooth([(s * 0.03, 0.80, 0.44), (s * 0.085, 0.45, 0.36), (s * 0.115, 0.21, 0.22), (s * 0.125, 0.19, -0.20), (s * 0.120, 0.335, -0.42)], 3), 0.020, 9, PLAIN, DARK)
        tube(m, [(s * 0.120, 0.335, -0.36), (s * 0.128, 0.335, RZ), (s * 0.128, 0.335, RZ - 0.05)], [0.026, 0.026, 0.020], 9, PLAIN, DARK)
        tube(m, [(s * 0.115, 0.70, -0.52), (s * 0.130, 0.355, -0.70)], 0.015, 9, CHROME, BRIGHT)
        a, b = np.array([s * 0.115, 0.685, -0.528]), np.array([s * 0.1285, 0.43, -0.661])
        for k in range(8):  # a spring one can count
            c = a + (b - a) * (k + 0.5) / 8
            d = (b - a) / 8 * 0.30
            tube(m, [c - d, c + d], 0.036, 10, PLAIN, GREY)
        tube(m, [a, b], 0.026, 9, BLACK, INK)
        tube(m, smooth([(s * 0.05, 0.72, -0.10), (s * 0.115, 0.70, -0.52), (s * 0.095, 0.80, -0.82)], 3), 0.018, 9, PLAIN, DARK)
        tube(m, [(s * 0.12, 0.24, -0.02), (s * 0.17, 0.24, -0.02), (s * 0.175, 0.24, -0.02), (s * 0.275, 0.24, -0.02), (s * 0.282, 0.24, -0.02)], [0.012, 0.012, 0.0175, 0.0175, 0.012], 9, WOOD, INK)
        tube(m, [(s * 0.125, 0.25, 0.10), (s * 0.150, 0.255, 0.13), (s * 0.205, 0.255, 0.135)], 0.008, 6, CHROME, STEEL)
        m.disc((s * 0.158, 0.335, RZ), (s, 0, 0), 0.026, 6, CHROME, STEEL)
    tube(m, [(0, 0.835, 0.425), (0, 0.70, 0.47)], 0.030, 10, PLAIN, DARK)
    # the engine: a case with round covers, two cylinders in a V with fins
    case = [[0.24, 0.33, 0.06, 0.07], [0.215, 0.33, 0.098, 0.10], [0.17, 0.33, 0.117, 0.117], [0.02, 0.33, 0.125, 0.125], [-0.20, 0.35, 0.120, 0.120], [-0.30, 0.36, 0.085, 0.09], [-0.32, 0.36, 0.055, 0.06]]
    blob(m, case, 22, PLAIN, DARK, 3.0)
    for s in (1, -1):
        m.lathe((s * 0.118, 0.33, 0.06), [[0.105, 0.0], [0.102, 0.016], [0.090, 0.027], [0.048, 0.036], [0.044, 0.041], [0.0, 0.041]], 26, CHROME, (0.44, 0.44, 0.47), up=(s, 0, 0), smooth=True, lines=False)
        for k in range(6):
            a = 2 * np.pi * k / 6
            m.disc((s * 0.1435, 0.33 + np.sin(a) * 0.094, 0.06 + np.cos(a) * 0.094), (s, 0, 0), 0.0075, 6, BLACK, INK)
        m.lathe((s * 0.112, 0.36, -0.19), [[0.075, 0.0], [0.071, 0.018], [0.058, 0.028], [0.0, 0.032]], 20, PLAIN, GREY, up=(s, 0, 0), smooth=True, lines=False)
    m.box(Frame((0, 0.60, 0.43), (1, 0, 0), (0, 0, 1)), -0.10, 0.10, -0.13, 0.13, -0.022, 0.022, SHUTTER, (0.20, 0.20, 0.22), skip="", lines=False)  # the cooler before it
    for a in (0.42, -0.42):
        up = np.array([0, np.cos(a), np.sin(a)])
        prof = [[0.070, 0.0]]
        for k in range(8):
            h = 0.040 + k * 0.026
            r = 0.104 - 0.004 * (k == 7)
            prof += [[0.072, h], [r, h + 0.003], [r, h + 0.011], [0.072, h + 0.014]]
        prof += [[0.094, 0.258], [0.094, 0.285], [0.078, 0.316], [0.040, 0.330], [0.0, 0.330]]
        kinds = [CHROME if j % 4 == 2 and j < 33 else PLAIN for j in range(len(prof) - 1)]
        m.lathe((0, 0.42, 0), prof, 20, PLAIN, GREY, up=up, lines=False, kinds=kinds)
        for s in (1, -1):  # push rods
            o = np.array([s * 0.108, 0.42, 0.05 * np.sign(a)])
            tube(m, [o + up * 0.0, o + up * 0.27 - [s * 0.03, 0, 0]], 0.0105, 7, CHROME, BRIGHT)
        c = np.array([0, 0.42, 0]) + up * 0.30
        tube(m, smooth([c + [-0.075, 0, 0], c + [-0.13, 0.03, 0], c + [-0.10, 0.09, 0.05 * np.sign(a)], c + [0.0, 0.11, 0]], 2), 0.0055, 5, BLACK, INK)
    m.lathe((0.075, 0.625, 0.0), [[0.080, 0.0], [0.080, 0.045], [0.070, 0.060], [0.046, 0.068], [0.044, 0.074], [0.0, 0.074]], 24, CHROME, STEEL, up=(1, 0, 0), smooth=True, lines=False)  # air cleaner
    # exhausts: out of the front cylinder in a bow, back low on the right; the second above it
    for pts, r in (([(-0.06, 0.64, 0.17), (-0.12, 0.60, 0.29), (-0.155, 0.42, 0.33), (-0.165, 0.25, 0.22), (-0.170, 0.215, 0.02), (-0.172, 0.215, -0.25)], 0.026),
            ([(-0.07, 0.64, -0.13), (-0.150, 0.58, -0.19), (-0.178, 0.42, -0.22), (-0.182, 0.345, -0.36), (-0.186, 0.350, -0.46)], 0.026)):
        tube(m, smooth(pts, 4), r, 12, CHROME, STEEL)
    tube(m, [(-0.172, 0.215, -0.24), (-0.175, 0.235, -0.40), (-0.180, 0.272, -0.98), (-0.180, 0.275, -1.02)], [0.028, 0.046, 0.050, 0.044], 14)
    tube(m, [(-0.186, 0.350, -0.44), (-0.187, 0.356, -0.55), (-0.190, 0.388, -0.97), (-0.190, 0.390, -1.00)], [0.027, 0.044, 0.048, 0.042], 14)
    for a, b in (((-0.176, 0.245, -0.55), (-0.178, 0.255, -0.70)), ((-0.187, 0.366, -0.62), (-0.188, 0.376, -0.76))):  # shields with slots
        tube(m, [a, b], 0.053, 14, SHUTTER, GREY)
    # the chain and its cover on the left
    m.box(Frame((0.150, 0.36, -0.47), (0, 0, 1), (1, 0, 0)), -0.27, 0.27, -0.004, 0.030, -0.018, 0.018, PLAIN, DARK, skip="", lines=False, taper=0.006)
    m.bar((0.150, 0.300, -0.20), (0.150, 0.275, RZ + 0.02), 0.012, SHUTTER, GREY, deep=0.022)
    m.lathe((0.128, 0.335, RZ), [[0.085, 0.0], [0.085, 0.012], [0.0, 0.012]], 22, PLAIN, GREY, up=(1, 0, 0), lines=False)
    # rear lamp, number plate (blank)
    m.lathe((0, 0.755, -1.02), [[0.030, -0.03], [0.042, -0.005], [0.042, 0.035]], 18, PAINT, BLK, up=(0, 0, -1), lines=False)
    m.lathe((0, 0.755, -1.055), [[0.040, 0.0], [0.030, 0.009], [0.0, 0.012]], 18, TAIL, (0.5, 0.05, 0.04), up=(0, 0, -1), lines=False)
    m.bar((0, 0.70, -0.98), (0, 0.755, -1.02), 0.03, PAINT, BLK)
    m.box(Frame((0, 0.62, -1.060), (-1, 0, 0), (0, 0, -1)), -0.08, 0.08, 0.0, 0.09, 0, 0.010, PLAIN, (0.30, 0.29, 0.27), skip="")
    # ------------------------------------------------ the stand
    m = P["Stand"]
    tube(m, [(0.13, 0.22, -0.10), (0.20, 0.115, -0.07), (0.268, 0.014, -0.04)], [0.015, 0.012, 0.012], 8, PLAIN, GREY)
    m.box(Frame((0.272, 0.0, -0.045), (0, 0, 1), (1, 0, 0)), -0.045, 0.035, 0.002, 0.014, -0.022, 0.022, PLAIN, GREY, skip="", lines=False)
    for k, q in P.items():
        q.p = [a - np.array(AT[k], float) for a in q.p]
    return P


def whole():
    m = Mesh()
    for k, q in parts().items():
        m.add(q, None, np.array(AT[k], float))
    return m


if __name__ == "__main__":
    o = parts()
    for k, q in o.items():
        print(k, q.tris())
    print("bike", sum(q.tris() for q in o.values()))
    write_glb(sys.argv[1], o)
