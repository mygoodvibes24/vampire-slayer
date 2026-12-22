"""The silver sword's hilt: a slim straight guard, a wound leather grip, a wheel pommel. Local axes as in the
game: grip at the origin, blade along +Z, edge along +Y. Second place per corner: (along the hilt, round it) in metres."""
import math
import numpy as np


def lathe(V, F, U, rows, n, wide, thick, phase=0.0, power=1.0):
    """Rings along Z: (z, half width along Y, half thickness along X)."""
    o = len(V)
    f = lambda c: math.copysign(abs(c) ** power, c)
    for z, w, t in rows:
        for i in range(n):
            a = 2 * math.pi * i / n + phase
            V.append((f(math.cos(a)) * t * thick, f(math.sin(a)) * w * wide, z))
    for r in range(len(rows) - 1):
        for i in range(n):
            j = (i + 1) % n
            F.append((o + r * n + i, o + r * n + j, o + (r + 1) * n + j, o + (r + 1) * n + i))
            for k, z in ((i, rows[r][0]), (i + 1, rows[r][0]), (i + 1, rows[r + 1][0]), (i, rows[r + 1][0])):
                U.append((z, 0.085 * k / n))
    for r in (0, len(rows) - 1):
        F.append(tuple(o + r * n + i for i in range(n)))
        U.extend((rows[r][0] + 0.004 * math.cos(6.283 * i / n), 0.004 * math.sin(6.283 * i / n)) for i in range(n))


def hilt():
    V, F, U = [], [], []
    lathe(V, F, U, [(-0.073, 0.0125, 0.0100), (-0.060, 0.0135, 0.0108), (-0.020, 0.0155, 0.0122), (0.030, 0.0158, 0.0124), (0.066, 0.0140, 0.0112), (0.073, 0.0150, 0.0120)], 10, 1, 1)
    # pommel: a thick disc with a raised middle, its flat sides facing as the blade's do
    o = len(V)
    prof = [(-0.0130, 0.008), (-0.0115, 0.0125), (-0.0080, 0.0185), (0.0080, 0.0185), (0.0115, 0.0125), (0.0130, 0.008)]
    n = 14
    for x, r in prof:
        for i in range(n):
            a = 2 * math.pi * i / n
            V.append((x, r * math.cos(a), -0.0895 + r * math.sin(a)))
    for k in range(len(prof) - 1):
        for i in range(n):
            j = (i + 1) % n
            F.append((o + k * n + i, o + k * n + j, o + (k + 1) * n + j, o + (k + 1) * n + i))
            for m, h in ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1)):
                U.append((-0.150 + 0.007 * h, 0.135 * m / n))
    for k in (0, len(prof) - 1):
        F.append(tuple(o + k * n + i for i in range(n))); U.extend((-0.11 + 0.008 * math.cos(6.283 * i / n), 0.008 * math.sin(6.283 * i / n)) for i in range(n))
    # collar under the guard, and the guard: a bar that thins and dips towards the blade at its ends
    lathe(V, F, U, [(0.0735, 0.0175, 0.0135), (0.0790, 0.0175, 0.0135)], 10, 1, 1)
    o = len(V)
    rows = [(-0.092, 0.0040, 0.0048), (-0.088, 0.0072, 0.0062), (-0.078, 0.0062, 0.0055), (-0.030, 0.0062, 0.0066), (-0.012, 0.0085, 0.0125), (0.012, 0.0085, 0.0125), (0.030, 0.0062, 0.0066), (0.078, 0.0062, 0.0055), (0.088, 0.0072, 0.0062), (0.092, 0.0040, 0.0048)]
    n = 8
    for y, hz, hx in rows:
        for i in range(n):
            a = 2 * math.pi * (i + 0.5) / n
            V.append((hx * 1.08 * math.cos(a), y, 0.0865 + 0.9 * y * y + hz * 1.08 * math.sin(a)))
    for r in range(len(rows) - 1):
        for i in range(n):
            j = (i + 1) % n
            F.append((o + r * n + i, o + r * n + j, o + (r + 1) * n + j, o + (r + 1) * n + i))
            for k, y in ((i, rows[r][0]), (i + 1, rows[r][0]), (i + 1, rows[r + 1][0]), (i, rows[r + 1][0])):
                U.append((0.20 + y, 0.045 * k / n))
    for r in (0, len(rows) - 1):
        F.append(tuple(o + r * n + i for i in range(n))); U.extend((0.31 + 0.005 * math.cos(6.283 * i / n), 0.005 * math.sin(6.283 * i / n)) for i in range(n))
    return np.array(V), F, U
