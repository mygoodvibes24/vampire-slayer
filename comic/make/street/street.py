"""Merrow Street: street.py ASSETS PLAN.gd  (run with Blender's python). Its size and its places are those of
scripts/world_scale.gd and of the present game's street; the houses, signs and things are all made here.
X across, Z along; Dominic walks from -Z toward +Z, so +X is on his left. Writes
  street.glb   the houses in pieces of about 30 m, and what is far off
  cars.glb     the three kinds that drive
  light.png    where the lamps reach, for both walls and the ground (bake.py)
  PLAN.gd      what is solid, where the lamps and the steam are"""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import cars as C
import bake

OUT, PLAN = sys.argv[1], sys.argv[2]
rng = np.random.default_rng(41)
ROAD, WALL, CURB = 9.0, 13.0, 0.15
CROSS = (-65.0, -47.0)  # Canal Street goes across here
NEAR, FAR_END = -122.0, 70.0
GF, UF = 4.5, 3.5
solid = []  # [what it is on: 1 walls and all that stops the camera, 2 the rest; x, y, z, sx, sy, sz, yaw]
lamps, reds, steam, glows = [], [], [], []
chunks = {}

SOOT = (0.05, 0.05, 0.06)
IRONC = (0.10, 0.10, 0.115)
BRICKS = [(0.42, 0.25, 0.24), (0.36, 0.20, 0.20), (0.45, 0.33, 0.30), (0.32, 0.27, 0.28), (0.40, 0.22, 0.19)]
STONES = [(0.42, 0.40, 0.41), (0.36, 0.36, 0.40), (0.46, 0.42, 0.40)]
PAINTS = [(0.30, 0.34, 0.40), (0.34, 0.20, 0.20), (0.26, 0.30, 0.31), (0.38, 0.33, 0.30), (0.22, 0.24, 0.30)]


loose = False  # what stands about goes into pieces of its own: it gives way to the camera (stands.gdshader)


def piece(z):
    k = ("p%d" if loose else "s%d") % int(np.floor((z - NEAR) / 32.0))
    return chunks.setdefault(k, Mesh())


def hard(x, y, z, sx, sy, sz, yaw=0.0, on=2):
    solid.append([on, *[round(float(q), 3) for q in (x, y, z, sx, sy, sz, yaw)]])


def sign(m, f, u0, u1, v0, v1, w, row, col):
    m.rect(f, u0, u1, v0, v1, w, SIGN + row, col)


def blade(m, f, v0, v1, w0, w1, row, col, deep=0.16):
    """A tall sign that stands out from the wall, read from both sides."""
    m.box(f, -deep / 2, deep / 2, v0, v1, w0, w1, IRON, IRONC, skip="lr")
    tall, wide = v1 - v0, w1 - w0
    for s in (1, -1):
        a, b = (w0, w1) if s < 0 else (w1, w0)
        q = [f.at(s * deep / 2, v0, a), f.at(s * deep / 2, v0, b), f.at(s * deep / 2, v1, b), f.at(s * deep / 2, v1, a)]
        m.face(q, SIGN + row, col, (tall, wide), [(tall, 0), (tall, wide), (0, wide), (0, 0)])
    m.bar(f.at(0, v1 - 0.3, 0), f.at(0, v1 - 0.3, w0), 0.06)
    m.bar(f.at(0, v0 + 0.3, 0), f.at(0, v0 + 0.3, w0), 0.06)


# ---------------------------------------------------------------- windows and walls
def window(m, f, u, v, wide, tall, trim, lit, style, w=0.0):
    u0, u1, v0, v1, d = u - wide / 2, u + wide / 2, v, v + tall, 0.20
    dark = tuple(c * 0.55 for c in trim)
    q = f.at
    m.face([q(u0, v0, w - d), q(u0, v0, w), q(u0, v1, w), q(u0, v1, w - d)][::-1], PLAIN, dark, (tall, d))
    m.face([q(u1, v0, w - d), q(u1, v0, w), q(u1, v1, w), q(u1, v1, w - d)], PLAIN, dark, (tall, d))
    m.face([q(u0, v1, w), q(u1, v1, w), q(u1, v1, w - d), q(u0, v1, w - d)][::-1], BLACK, SOOT)
    m.rect(f, u0, u1, v0, v1, w - d, LIT if lit else GLASS, (0.35 + 0.6 * rng.random() if lit else 0.3, rng.random(), rng.random()))
    m.box(f, u0 - 0.10, u1 + 0.10, v0 - 0.14, v0, w - d, w + 0.12, PLAIN, trim)
    if style == "hood":
        m.box(f, u0 - 0.16, u1 + 0.16, v1 + 0.10, v1 + 0.26, w, w + 0.18, PLAIN, trim)
        m.rect(f, u0 - 0.08, u1 + 0.08, v1, v1 + 0.10, w + 0.01, PLAIN, trim)
    elif style == "peak":
        m.rect(f, u0 - 0.10, u1 + 0.10, v1, v1 + 0.16, w + 0.02, PLAIN, trim)
        a, b, c = (u0 - 0.18, v1 + 0.16), (u1 + 0.18, v1 + 0.16), (u, v1 + 0.48)
        m.face([q(*a, w + 0.12), q(*b, w + 0.12), q(*c, w + 0.12)], PLAIN, trim, lines=(1, 0))
        m.face([q(*a, w), q(*a, w + 0.12), q(*c, w + 0.12), q(*c, w)], PLAIN, trim)
        m.face([q(*b, w + 0.12), q(*b, w), q(*c, w), q(*c, w + 0.12)], PLAIN, trim)
        m.face([q(*a, w), q(*b, w), q(*b, w + 0.12), q(*a, w + 0.12)], BLACK, SOOT, lines=False)
    else:
        m.box(f, u0 - 0.12, u1 + 0.12, v1, v1 + 0.22, w, w + 0.05, PLAIN, trim)


def wall_with(m, f, wide, v0, v1, holes, kind, col, w=0.0):
    """A wall from v0 to v1 with one row of holes [middle, half width, bottom, top]."""
    if not holes:
        m.rect(f, 0, wide, v0, v1, w, kind, col, lines=False)
        return
    b, t = holes[0][2], holes[0][3]
    m.rect(f, 0, wide, v0, b, w, kind, col, lines=False)
    m.rect(f, 0, wide, t, v1, w, kind, col, lines=False)
    at = 0.0
    for u, h, _, _ in holes:
        m.rect(f, at, u - h, b, t, w, kind, col, lines=False)
        at = u + h
    m.rect(f, at, wide, b, t, w, kind, col, lines=False)


def cornice(m, f, wide, v, col, big=1.0):
    m.box(f, 0.0, wide, v - 0.55 * big, v - 0.35 * big, 0, 0.12, PLAIN, col)
    m.box(f, -0.05, wide + 0.05, v - 0.12, v + 0.10, 0, 0.55 * big, PLAIN, col)
    m.box(f, 0.0, wide, v - 0.24, v - 0.12, 0, 0.36 * big, PLAIN, tuple(c * 0.8 for c in col))
    n = max(int(wide / 0.95), 2)
    for k in range(n):
        u = (k + 0.5) * wide / n
        m.box(f, u - 0.09, u + 0.09, v - 0.62 * big, v - 0.24, 0, 0.30 * big, PLAIN, col, skip="kt")


def escape(m, f, u, floors, first):
    """An iron fire escape across two windows."""
    L, D = 4.4, 1.10
    u0, u1 = u - L / 2, u + L / 2
    for k in range(floors):
        v = first + k * UF
        m.box(f, u0, u1, v - 0.07, v, 0, D, IRON, IRONC, skip="k", top=GRATE)
        for h in (0.52, 1.0):
            m.bar(f.at(u0, v + h, D), f.at(u1, v + h, D), 0.05)
            for a in (u0, u1):
                m.bar(f.at(a, v + h, 0), f.at(a, v + h, D), 0.05)
        n = 24
        for j in range(n + 1):
            a = u0 + (u1 - u0) * j / n
            m.flat_bar(f.at(a, v, D), f.at(a, v + 1.0, D), f.u * (0.028 if j % 6 else 0.06))
        for a in (u0, u1):
            for j in range(1, 6):
                m.flat_bar(f.at(a, v, D * j / 6), f.at(a, v + 1.0, D * j / 6), f.w * 0.028)
            m.bar(f.at(a, v - 0.05, D - 0.05), f.at(a, v - 0.95, 0.02), 0.05)
        if k < floors - 1:  # the steps to the next
            s = 1 if k % 2 else -1
            a, b = f.at(u + s * 1.35, v, D * 0.62), f.at(u - s * 0.95, v + UF - 0.06, D * 0.62)
            for w in (-0.26, 0.26):
                m.bar(a + f.w * w, b + f.w * w, 0.04, deep=0.14)
            for j in range(1, 11):
                p = a + (b - a) * j / 11
                m.bar(p - f.w * 0.26, p + f.w * 0.26, 0.17, deep=0.03)
        else:
            m.bar(f.at(u1 - 0.5, v, 0.3), f.at(u1 - 0.5, v + 4.4, 0.12), 0.04)
            m.bar(f.at(u1 - 0.9, v, 0.3), f.at(u1 - 0.9, v + 4.4, 0.12), 0.04)
    # the ladder that hangs over the pavement
    v = first
    for a in (u0 + 0.35, u0 + 0.75):
        m.bar(f.at(a, v - 1.5, D - 0.12), f.at(a, v + 0.6, D - 0.12), 0.04)
    for j in range(5):
        m.bar(f.at(u0 + 0.35, v - 1.4 + j * 0.34, D - 0.12), f.at(u0 + 0.75, v - 1.4 + j * 0.34, D - 0.12), 0.03)


def awning(m, f, u0, u1, v, col, deep=1.25, drop=0.85):
    q = f.at
    m.face([q(u0, v - drop, deep), q(u1, v - drop, deep), q(u1, v, 0.05), q(u0, v, 0.05)], AWNING, col)
    m.face([q(u0, v, 0.05), q(u1, v, 0.05), q(u1, v - drop, deep), q(u0, v - drop, deep)], BLACK, SOOT)
    m.rect(f, u0, u1, v - drop - 0.22, v - drop, deep, AWNING, col)
    m.face([q(u1, v - drop - 0.22, deep), q(u0, v - drop - 0.22, deep), q(u0, v - drop, deep), q(u1, v - drop, deep)], BLACK, SOOT)
    m.face([q(u0, v - drop, 0.05), q(u0, v - drop, deep), q(u0, v, 0.05)], AWNING, col)
    m.face([q(u1, v - drop, deep), q(u1, v - drop, 0.05), q(u1, v, 0.05)], AWNING, col)


def door(m, f, u, v, col, wide=0.95, tall=2.13, light=True, lit=False, w=0.0):
    a = u - wide / 2
    m.rect(f, a, a + wide, v, v + tall, w, WOOD, col)
    if light:
        m.rect(f, a + 0.15, a + wide - 0.15, v + 0.95, v + tall - 0.17, w + 0.015, LIT if lit else GLASS, (0.6, rng.random(), rng.random()))
        m.rect(f, a + 0.15, a + wide - 0.15, v + 0.18, v + 0.80, w + 0.012, WOOD, col)
    m.bar(f.at(a + wide - 0.09, v + 0.98, w + 0.05), f.at(a + wide - 0.09, v + 1.22, w + 0.05), 0.035, CHROME, (0.6, 0.5, 0.35))


# ---------------------------------------------------------------- ground floors
def shop(m, f, wide, name, col, lit=0, shade=None, board=None, flip=False):
    """Piers, a door set back between two windows, the name over it."""
    pier, dp = 0.55, 0.32
    trim = tuple(min(c * 1.15, 1) for c in col)
    top, y0 = 2.95, 0.0
    inner0, inner1 = pier, wide - pier
    mid = wide * (0.5 if wide > 8.5 else (0.24 if not flip else 0.76))
    d0, d1 = mid - 0.85, mid + 0.85
    for a, b in ((0, pier), (wide - pier, wide)):
        m.box(f, a, b, y0, 0.45, -dp, 0.10, STONE, trim, skip="kb")
        m.box(f, a + 0.05, b - 0.05, 0.45, 3.0, -dp, 0.05, PLAIN, col, skip="kb")
        m.rect(f, a + 0.14, b - 0.14, 0.62, 2.80, 0.062, PLAIN, tuple(c * 0.8 for c in col))
    # what is behind: the black inside and the glass
    for a, b in ((inner0, d0), (d1, inner1)):
        if b - a < 0.5:
            m.rect(f, a, b, y0, top, -dp, PLAIN, col)
            continue
        m.box(f, a, b, y0, 0.62, -dp - 0.1, -0.06, PLAIN, col, skip="kb")
        n = max(1, int((b - a) / 1.3))
        for k in range(n):
            u0 = a + 0.10 + k * (b - a - 0.20) / n
            m.rect(f, u0, u0 + (b - a - 0.20) / n - 0.12, 0.42 if False else 0.12, 0.54, -0.05, PLAIN, tuple(c * 0.75 for c in col))
        m.rect(f, a, b, 0.62, top, -dp + 0.1, SHOP_LIT if lit else SHOP, (0.8 * lit if lit else 0.3, rng.random(), rng.random()))
        for k in range(1, n):
            u = a + k * (b - a) / n
            m.box(f, u - 0.035, u + 0.035, 0.62, top, -dp + 0.1, -0.10, PLAIN, trim, skip="kbt")
        m.box(f, a, b, 2.34, 2.42, -dp + 0.1, -0.10, PLAIN, trim, skip="klr")
        if lit:
            reds.append([*f.at((a + b) / 2, 1.8, 0.5), 0.75 * lit])
    m.box(f, d0, d0 + 0.10, y0, top, -1.1, -0.05, PLAIN, trim, skip="kbt")
    m.box(f, d1 - 0.10, d1, y0, top, -1.1, -0.05, PLAIN, trim, skip="kbt")
    m.face([f.at(d0, y0 + 0.012, -0.05), f.at(d1, y0 + 0.012, -0.05), f.at(d1, y0 + 0.012, -1.1), f.at(d0, y0 + 0.012, -1.1)], PLAIN, (0.2, 0.2, 0.22), lines=False)
    m.rect(f, d0, d1, y0, top, -1.1, PLAIN, tuple(c * 0.45 for c in col))
    door(m, f, mid, y0 + 0.02, tuple(c * 0.9 for c in col), w=-1.08, lit=lit > 0.5)
    m.face([f.at(d0, top, -1.1), f.at(d1, top, -1.1), f.at(d1, top, 0), f.at(d0, top, 0)], BLACK, SOOT, lines=False)
    # the board with the name
    b = board or tuple(c * 0.85 for c in col)
    m.box(f, 0, wide, top, 3.90, 0, 0.14, PLAIN, trim, skip="k")
    m.rect(f, 0.25, wide - 0.25, top + 0.12, 3.78, 0.155, PLAIN, b)
    if name is not None:
        w = min(wide - 0.8, 5.2)
        u0 = wide / 2 - w / 2
        sign(m, f, u0, u0 + w, top + 0.45 - w / 16, top + 0.45 + w / 16, 0.165, name, b)
    m.box(f, -0.03, wide + 0.03, 3.90, 4.06, 0, 0.42, PLAIN, trim)
    m.rect(f, 0, wide, 4.06, GF, 0, PLAIN, tuple(c * 0.8 for c in col), lines=False)
    if shade:
        awning(m, f, 0.3, wide - 0.3, 3.0, shade)


def house_door(m, f, wide, kind, col, trim, lit):
    """People live here: a stoop, a door under a hood, windows with bars."""
    mid = wide * 0.3
    holes = [(u, 0.55, 1.35, 3.1) for u in np.arange(mid + 2.1, wide - 0.9, 1.9)]
    wall_with(m, f, wide, 0.0, GF, [(mid, 0.62, 0.55, 3.1)] + holes, kind, col)
    # (the wall's hole for the door goes from 0.55; its foot)
    for h in holes:
        window(m, f, h[0], h[2], 1.1, 1.75, trim, rng.random() < lit, "hood")
        for k in range(1, 7):
            m.flat_bar(f.at(h[0] - 0.55 + k * 1.1 / 7, 1.35, 0.05), f.at(h[0] - 0.55 + k * 1.1 / 7, 3.1, 0.05), f.u * 0.025)
    q = f.at
    m.rect(f, mid - 0.62, mid + 0.62, 0.45, 3.1, -0.35, PLAIN, tuple(c * 0.6 for c in trim))
    m.box(f, mid - 0.62, mid + 0.62, 0.40, 3.1, -0.35, 0.0, PLAIN, tuple(c * 0.5 for c in trim), skip="kflrtb")
    m.face([q(mid - 0.62, 0.45, 0), q(mid - 0.62, 0.45, -0.35), q(mid - 0.62, 3.1, -0.35), q(mid - 0.62, 3.1, 0)], PLAIN, trim)
    m.face([q(mid + 0.62, 0.45, -0.35), q(mid + 0.62, 0.45, 0), q(mid + 0.62, 3.1, 0), q(mid + 0.62, 3.1, -0.35)], PLAIN, trim)
    door(m, f, mid, 0.48, (0.30, 0.13, 0.12), w=-0.33, lit=rng.random() < 0.5)
    m.rect(f, mid - 0.45, mid + 0.45, 2.70, 3.02, -0.33, LIT, (0.5, 0.2, 0.2))
    for s in (-1, 1):
        m.box(f, mid + s * 0.78 - 0.13, mid + s * 0.78 + 0.13, 0.48, 3.15, 0, 0.16, PLAIN, trim, skip="kb")
    m.box(f, mid - 1.05, mid + 1.05, 3.15, 3.42, 0, 0.50, PLAIN, trim)
    for k, h in enumerate((0.48, 0.32, 0.16)):
        m.box(f, mid - 0.95, mid + 0.95, 0, h, 0, 0.45 + 0.30 * k, STONE, STONES[0], skip="kb")
    m.box(f, 0, wide, GF - 0.25, GF - 0.05, 0, 0.16, PLAIN, trim)


def shutters(m, f, wide, col, trim, name):
    """Closed for good."""
    m.rect(f, 0, wide, 3.2, GF, 0, BRICK, col, lines=False)
    n = 2 if wide > 8 else 1
    pier = 0.7
    each = (wide - pier * (n + 1)) / n
    for k in range(n + 1):
        u = k * (each + pier)
        m.rect(f, u, u + pier, 0, 3.2, 0, BRICK, col, lines=False)
    for k in range(n):
        u = pier + k * (each + pier)
        m.box(f, u - 0.02, u + each + 0.02, 2.85, 3.22, -0.1, 0.16, IRON, (0.20, 0.20, 0.23))
        m.rect(f, u, u + each, 0.0, 2.85, -0.12, SHUTTER, (0.33, 0.34, 0.38))
        for s in (u, u + each):
            m.box(f, s - 0.05, s + 0.05, 0, 2.85, -0.12, 0.04, IRON, (0.20, 0.20, 0.23), skip="kbt")
    if name is not None:
        w = min(wide - 1.2, 5.0)
        m.rect(f, wide / 2 - w / 2 - 0.1, wide / 2 + w / 2 + 0.1, 3.45, 3.45 + w / 8 + 0.1, 0.05, PLAIN, trim)
        sign(m, f, wide / 2 - w / 2, wide / 2 + w / 2, 3.5, 3.5 + w / 8, 0.06, name, tuple(c * 0.8 for c in trim))
    m.box(f, 0, wide, GF - 0.22, GF - 0.02, 0, 0.20, PLAIN, trim)


# ---------------------------------------------------------------- a whole house
def house(side, z0, wide, floors, kind="brick", col=0, trim=0, ground=("shop", None), lit=0.16, style="hood", fire=None, top="cornice", sides=(False, False), depth=11.0, m=None, detail=True):
    """side: +1 his left. z0: where it begins on the way to +Z."""
    m = m or piece(z0 + wide / 2)
    f = Frame((WALL, CURB, z0), (0, 0, 1), (-1, 0, 0)) if side > 0 else Frame((-WALL, CURB, z0 + wide), (0, 0, -1), (1, 0, 0))
    k_ = {"brick": BRICK, "stone": STONE, "plain": PLAIN}[kind]
    col = (BRICKS if kind == "brick" else STONES if kind == "stone" else PAINTS)[col]
    trim = STONES[trim] if isinstance(trim, int) else trim
    high = GF + UF * (floors - 1) + (0.7 if top != "gable" else 0.0)
    g, *more = ground
    opt = more[1] if len(more) > 1 else {}
    if g == "shop": shop(m, f, wide, more[0], opt.pop("col", trim), **opt)
    elif g == "home": house_door(m, f, wide, k_, col, trim, lit * 2)
    elif g == "shut": shutters(m, f, wide, col, opt.get("col", trim), more[0])
    elif g == "plain": m.rect(f, 0, wide, 0, GF, 0, k_, col, lines=False)
    n = max(2, int(round(wide / 2.35)))
    ww = 1.05 if style != "wide" else 1.5
    for fl in range(1, floors):
        v = GF + UF * (fl - 1)
        holes = [((j + 0.5) * wide / n, ww / 2, v + 0.75, v + 0.75 + 1.95) for j in range(n)]
        wall_with(m, f, wide, v, v + UF, holes, k_, col)
        for h in holes:
            if detail:
                window(m, f, h[0], h[2], ww, 1.95, trim, rng.random() < lit, "flat" if style == "wide" else (style if fl < floors - 1 else "flat"))
            else:
                m.rect(f, h[0] - h[1], h[0] + h[1], h[2], h[3], -0.1, LIT if rng.random() < lit else GLASS, (0.6, rng.random(), rng.random()))
    vt = GF + UF * (floors - 1)
    m.rect(f, 0, wide, vt, high, 0, k_, col, lines=False)
    if top == "cornice": cornice(m, f, wide, high, trim)
    elif top == "parapet":
        m.box(f, -0.02, wide + 0.02, high, high + 0.18, -0.3, 0.12, PLAIN, trim, skip="")
        m.box(f, 0, wide, high - 0.75, high - 0.62, 0, 0.10, PLAIN, trim)
    elif top == "steps":  # a gable in steps
        for j, (a, h) in enumerate(((0.0, 0.5), (0.18, 1.1), (0.34, 1.7))):
            m.box(f, wide * a, wide * (1 - a), high - 0.1, high + h, -0.35, 0.02 + 0.01 * j, k_, col, skip="b")
            m.box(f, wide * a - 0.06, wide * (1 - a) + 0.06, high + h, high + h + 0.14, -0.40, 0.10, PLAIN, trim, skip="b")
    # quoins at both edges, so that one house ends where the next begins
    for a, b in ((0, 0.22), (wide - 0.22, wide)):
        m.box(f, a, b, GF, high - 0.3, 0, 0.06, STONE, trim, skip="kbt")
    if fire is not None:
        escape(m, f, wide * fire, min(floors - 1, 4), GF + 0.62)
    # roof, back and the walls between houses that show above the lower ones
    m.box(f, 0, wide, high - 0.4 if False else 0, high, -depth, -0.36, BRICK, tuple(c * 0.7 for c in col), skip="fb" + ("" if sides[0] else "") + "k", top=BLACK, lines=False)
    for a in rng.choice([0.2, 0.4, 0.65, 0.8], 2, replace=False):
        h = rng.uniform(1.2, 2.2)
        m.box(f, wide * a - 0.4, wide * a + 0.4, high, high + h, -3.4, -2.5, BRICK, tuple(c * 0.8 for c in col), skip="b")
        m.box(f, wide * a - 0.48, wide * a + 0.48, high + h, high + h + 0.15, -3.5, -2.4, PLAIN, trim, skip="b")
        for s in (-0.2, 0.2):
            m.lathe(f.at(wide * a + s, high + h + 0.15, -2.95), [[0.11, 0], [0.09, 0.45]], 6, PLAIN, (0.35, 0.2, 0.17))
    return f, high


def tank(m, x, y, z):
    """A water tank on its legs, against the sky."""
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        m.bar((x + a * 0.8, y, z + b * 0.8), (x + a * 0.7, y + 2.2, z + b * 0.7), 0.12)
    m.lathe((x, y + 2.2, z), [[0, 0], [1.25, 0.0], [1.2, 2.3], [0.0, 3.1]], 10, WOOD, (0.22, 0.15, 0.13))


# ---------------------------------------------------------------- The Lantern
def lantern():
    """z 24 to 40 on his left: a stone front with a deep arch, two black doors, and the red lantern over them."""
    z0, wide, high = 24.0, 16.0, 15.5
    m = chunks.setdefault("club", Mesh())
    f = Frame((WALL, CURB, z0), (0, 0, 1), (-1, 0, 0))
    st, pale = (0.44, 0.40, 0.39), (0.52, 0.48, 0.46)
    red = (0.95, 0.10, 0.07)
    mid, R, spring, D = wide / 2, 2.35, 3.2, 1.5
    q = f.at
    # the wall with the arch cut out of it
    N = 12
    arc = [(mid + R * np.cos(a), spring + R * np.sin(a)) for a in np.linspace(0, np.pi, N + 1)]
    lo, hi = mid - R, mid + R
    m.rect(f, 0, lo, 0, 7.0, 0, STONE, st, lines=False)
    m.rect(f, hi, wide, 0, 7.0, 0, STONE, st, lines=False)
    for (a0, b0), (a1, b1) in zip(arc, arc[1:]):
        m.face([q(a1, b1), q(a0, b0), q(a0, 7.0), q(a1, 7.0)], STONE, st, lines=False)
        m.face([q(a1, b1, 0), q(a1, b1, -D), q(a0, b0, -D), q(a0, b0, 0)], STONE, tuple(c * 0.8 for c in st), (D, R * np.pi / N))
        # two rings of stones round it
        for r0, r1, w in ((1.0, 1.10, 0.16), (1.10, 1.22, 0.08)):
            p = lambda a, b, r: q(mid + (a - mid) * r, spring + (b - spring) * r, w)
            m.face([p(a1, b1, r0), p(a0, b0, r0), p(a0, b0, r1), p(a1, b1, r1)], PLAIN, pale)
            m.face([p(a1, b1, r0) - f.w * w, p(a0, b0, r0) - f.w * w, p(a0, b0, r0), p(a1, b1, r0)], PLAIN, pale, lines=False)
            m.face([p(a1, b1, r1), p(a0, b0, r1), p(a0, b0, r1) - f.w * w, p(a1, b1, r1) - f.w * w], PLAIN, pale, lines=False)
        m.face([q(a1, spring, -D), q(a0, spring, -D), q(a0, b0, -D), q(a1, b1, -D)], SHOP_LIT, (1.0, 0.3, 0.4), lines=(1, 0))
    m.face([q(lo, 0, 0), q(lo, 0, -D), q(lo, spring, -D), q(lo, spring, 0)], STONE, st)
    m.face([q(hi, 0, -D), q(hi, 0, 0), q(hi, spring, 0), q(hi, spring, -D)], STONE, st)
    m.face([q(lo, 0.012, 0.6), q(hi, 0.012, 0.6), q(hi, 0.012, -D), q(lo, 0.012, -D)], PLAIN, (0.45, 0.06, 0.06), lines=True)
    # inside: doors between two red windows, a beam over them
    gap, top = 1.06, 2.60  # (behind the doors it goes on: a red-lit passage, seen once they are open: scripts/door_fight.gd)
    for a, b, c0, c1 in ((lo, mid - gap, 0, spring), (mid + gap, hi, 0, spring), (mid - gap, mid + gap, top, spring)):
        m.rect(f, a, b, c0, c1, -D, PLAIN, (0.14, 0.12, 0.13), lines=False)
    B = D + 4.2
    m.face([q(mid - gap, 0.014, -D), q(mid + gap, 0.014, -D), q(mid + gap, 0.014, -B), q(mid - gap, 0.014, -B)], PLAIN, (0.60, 0.07, 0.07), lines=False)
    m.face([q(mid - gap, 0, -D), q(mid - gap, 0, -B), q(mid - gap, top, -B), q(mid - gap, top, -D)], GLOW, (0.34, 0.035, 0.04), lines=False)
    m.face([q(mid + gap, 0, -B), q(mid + gap, 0, -D), q(mid + gap, top, -D), q(mid + gap, top, -B)], GLOW, (0.30, 0.03, 0.035), lines=False)
    m.face([q(mid - gap, top, -B), q(mid + gap, top, -B), q(mid + gap, top, -D), q(mid - gap, top, -D)], GLOW, (0.16, 0.02, 0.025), lines=False)
    m.rect(f, mid - gap, mid + gap, 0, top, -B, GLOW, (0.92, 0.12, 0.08), lines=False)
    m.rect(f, mid - 0.62, mid + 0.62, 0, 2.15, -B + 0.02, GLOW, (1.0, 0.42, 0.24), lines=False)
    for w in (-D - 1.2, -D - 2.6):  # (its ribs)
        for a, b in ((mid - gap, mid - gap + 0.12), (mid + gap - 0.12, mid + gap)):
            m.box(f, a, b, 0, top, w - 0.12, w, BLACK, (0, 0, 0), skip="tb", lines=False)
        m.box(f, mid - gap, mid + gap, top - 0.16, top, w - 0.12, w, BLACK, (0, 0, 0), skip="t", lines=False)
    m.box(f, lo, hi, spring - 0.45, spring - 0.05, -D, -D + 0.25, PLAIN, pale)
    for s in (-1, 1):
        leaf(s)
        a = mid + s * 1.72
        m.rect(f, a - 0.52, a + 0.52, 0.35, 2.55, -D + 0.05, SHOP_LIT, (1.0, 0.5, 0.2 + 0.3 * s))
        m.box(f, mid + s * 1.12 - 0.07, mid + s * 1.12 + 0.07, 0, 2.7, -D, -D + 0.16, PLAIN, pale, skip="kbt")
    # columns
    for u in (lo - 0.95, lo - 0.32, hi + 0.32, hi + 0.95):
        m.box(f, u - 0.34, u + 0.34, 0, 0.55, 0, 0.62, STONE, pale, skip="kb")
        m.lathe(q(u, 0.55, 0.30), [[0.30, 0], [0.30, 0.10], [0.235, 0.18], [0.20, 2.35], [0.26, 2.42], [0.22, 2.50], [0.33, 2.85]], 10, STONE, st, smooth=False)
        m.box(f, u - 0.36, u + 0.36, 3.40, 3.62, 0, 0.66, PLAIN, pale, skip="k")
        m.box(f, u - 0.27, u + 0.27, 3.62, 6.25, 0, 0.34, STONE, st, skip="kb")
    m.box(f, 0, wide, 6.25, 6.45, 0, 0.42, PLAIN, pale)
    # its name in red tubes
    m.rect(f, mid - 4.5, mid + 4.5, 6.55, 7.85, 0.30, PLAIN, (0.15, 0.13, 0.14))
    m.box(f, mid - 4.5, mid + 4.5, 6.55, 7.85, 0, 0.30, IRON, IRONC, skip="kf")
    sign(m, f, mid - 4.4, mid + 4.4, 6.65, 7.75, 0.31, 4, (0.10, 0.09, 0.10))
    m.box(f, 0, wide, 7.95, 8.25, 0, 0.60, PLAIN, pale)
    m.rect(f, 0, wide, 7.0, 7.95, 0, STONE, st, lines=False)
    # the floor above, tall red windows
    us = [1.7, 4.25, 6.8, 9.2, 11.75, 14.3]
    wall_with(m, f, wide, 8.25, 13.2, [(u, 0.72, 9.0, 12.2) for u in us], STONE, st)
    for u in us:
        window(m, f, u, 9.0, 1.44, 3.2, pale, u not in (1.7, 11.75), "peak")
    for u in (0.45, 2.97, 5.52, 8.0, 10.47, 13.02, 15.55):
        m.box(f, u - 0.24, u + 0.24, 8.25, 13.0, 0, 0.22, STONE, pale, skip="kb")
    m.rect(f, 0, wide, 13.2, high, 0, STONE, st, lines=False)
    cornice(m, f, wide, high - 0.9, pale, 1.5)
    m.box(f, 0, wide, high - 0.9, high, -0.4, 0.05, STONE, st, skip="")
    m.box(f, 0, wide, 0, high, -12, -1.7, BRICK, BRICKS[3], skip="fb", top=BLACK, lines=False)
    # ground floor windows
    for u in (2.0, 14.0):
        m.box(f, u - 1.25, u + 1.25, 0.95, 1.12, 0, 0.16, PLAIN, pale)
        m.rect(f, u - 1.15, u + 1.15, 1.12, 3.75, 0.02, LIT, (0.55, 0.7, 0.4))
        for s in (-1, 1):
            m.box(f, u + s * 1.2 - 0.09, u + s * 1.2 + 0.09, 1.1, 3.8, 0, 0.12, PLAIN, pale, skip="kb")
        m.box(f, u - 1.4, u + 1.4, 3.8, 4.05, 0, 0.26, PLAIN, pale)
        for k in range(1, 9):
            m.flat_bar(q(u - 1.15 + k * 2.3 / 9, 1.12, 0.10), q(u - 1.15 + k * 2.3 / 9, 3.75, 0.10), f.u * 0.03)
    m.box(f, 0, lo - 1.32, 0, 0.7, 0, 0.12, STONE, pale, skip="kb")
    m.box(f, hi + 1.32, wide, 0, 0.7, 0, 0.12, STONE, pale, skip="kb")
    # the lantern on its bracket, out over the pavement
    c = np.array([mid, 3.55, 1.45])
    m.bar(q(mid, 6.1, 0.1), q(mid, 6.1, 1.55), 0.11)
    m.bar(q(mid, 5.3, 0.1), q(mid, 6.05, 1.2), 0.07)
    m.bar(q(mid, 6.1, 1.45), q(mid, 5.55, 1.45), 0.06)
    lo_, up = 0.44, 0.62
    corners = lambda r, v: [q(c[0] + a * r, v, c[2] + b * r) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    A, B, T = corners(lo_, 3.55), corners(up, 4.85), corners(up + 0.13, 4.85)
    top = q(mid, 5.36, 1.45)
    for k in range(4):
        n = (k + 1) % 4
        m.face([B[k], B[n], A[n], A[k]], GLOW, (0.30, 0.025, 0.03), lines=False)  # (its panes from within only: before them burns the flame)
        m.bar(A[k], B[k], 0.075, GLOW, red)
        m.bar(A[k], A[n], 0.075, GLOW, red)
        m.bar(T[k], T[n], 0.085, GLOW, red)
        m.bar(T[k], top, 0.075, GLOW, red)
        m.face([T[k], T[n], top], IRON, IRONC, lines=False)
    for a in (0, np.pi / 2):  # its flame: two crossed leaves
        g = Frame(q(mid, 3.6, 1.45), (np.cos(a) * f.u + np.sin(a) * f.w), np.cos(a) * f.w - np.sin(a) * f.u)
        for r, h, cc, w in ((0.36, 1.14, (1.0, 0.42, 0.10), 0.0), (0.22, 0.74, (1.0, 0.88, 0.50), 0.008)):
            for s in (1, -1):
                pts = [(0, 0), (r, h * 0.3), (r * 0.5, h * 0.62), (r * 0.15, h), (-r * 0.55, h * 0.55), (-r, h * 0.25)]
                for k in range(1, 5):
                    t = [g.at(*pts[0], s * w), g.at(*pts[k], s * w), g.at(*pts[k + 1], s * w)]
                    m.face(t if s > 0 else t[::-1], GLOW, cc, lines=False)
    reds.append([*q(mid, 4.2, 2.1), 2.6])
    reds.append([*q(mid, 1.9, -0.6), 1.5])
    reds.append([*q(mid, 7.2, 1.6), 0.9])
    glows.append([*q(mid, 4.25, 1.5), 3.6, 1.0, 0.10, 0.05])
    # a second sign, to be read from far down the street
    g = f.moved(0.6, 0)
    blade(m, g, 8.6, 13.0, 0.45, 1.35, 9, (0.12, 0.05, 0.05))
    glows.append([*g.at(0, 10.8, 0.9), 4.4, 0.9, 0.08, 0.05])
    # ropes on brass posts
    posts = [(mid - 2.5, 1.35), (mid - 2.5, 2.75), (mid + 2.5, 1.35), (mid + 2.5, 2.75)]
    for u, w in posts:
        his = (u, w) == posts[3]  # (this one the doorman tears out: a piece of its own, from its foot)
        (chunks.setdefault("post", Mesh()) if his else m).lathe((0, 0, 0) if his else q(u, 0, w), [[0.17, 0], [0.17, 0.03], [0.03, 0.07], [0.03, 0.95], [0.055, 0.99], [0.0, 1.07]], 8, CHROME, (0.62, 0.47, 0.26))
        p = q(u, 0, w)
        hard(p[0], 0.7, p[2], 0.2, 1.1, 0.2)
    for a, b in ((0, 1), (2, 3)):
        p0, p1 = q(posts[a][0], 0.93, posts[a][1]), q(posts[b][0], 0.93, posts[b][1])
        last = p0
        for k in range(1, 9):
            t = k / 8
            p = p0 + (p1 - p0) * t - f.v * 0.30 * 4 * t * (1 - t)
            (chunks.setdefault("rope", Mesh()) if a == 2 else m).bar(last, p, 0.055, PLAIN, (0.50, 0.06, 0.06))
            last = p


def leaf(s):
    """One of its two doors, from its hinge (scripts/street.gd hangs it): black boards both sides, a brass handle."""
    m = chunks.setdefault("leaf%d" % (0 if s < 0 else 1), Mesh())
    f = Frame((0, 0, 0), (0, 0, 1), (-1, 0, 0))
    a, b = sorted((0.0, -s * 1.03))
    for g, u0, u1 in ((f, a, b), (Frame((0, 0, 0), (0, 0, -1), (1, 0, 0)), -b, -a)):
        m.rect(g, u0, u1, 0.02, 2.57, 0.03, WOOD, (0.13, 0.12, 0.14))
        for v0, v1 in ((0.22, 1.05), (1.25, 2.40)):
            m.rect(g, u0 + 0.14, u1 - 0.14, v0, v1, 0.042, WOOD, (0.17, 0.15, 0.17))
    for u in (a, b):
        o = 1 if u == b else -1
        m.face([f.at(u, 0.02, 0.03 * o), f.at(u, 0.02, -0.03 * o), f.at(u, 2.57, -0.03 * o), f.at(u, 2.57, 0.03 * o)], PLAIN, (0.10, 0.09, 0.10), lines=False)
    u = -s * 0.90
    m.bar(f.at(u, 0.95, 0.11), f.at(u, 1.55, 0.11), 0.055, CHROME, (0.75, 0.58, 0.32))
    for v in (1.0, 1.5):
        m.bar(f.at(u, v, 0.03), f.at(u, v, 0.11), 0.035, CHROME, (0.75, 0.58, 0.32))


# ---------------------------------------------------------------- what stands about
loose = True
def lamp(s, z):
    m = piece(z)
    x = s * 9.6
    m.lathe((x, CURB, z), [[0.19, 0], [0.19, 0.12], [0.13, 0.20], [0.13, 0.85], [0.085, 0.95], [0.06, 8.4]], 8, IRON, (0.16, 0.16, 0.18))
    a = np.array([x, 8.4, z])
    for b in ((x - s * 0.25, 8.85, z), (x - s * 0.8, 9.08, z), (x - s * 1.6, 9.12, z)):
        m.bar(a, b, 0.085, IRON, (0.16, 0.16, 0.18))
        a = np.array(b)
    f = Frame((x - s * 1.6, 9.0, z), (0, 0, 1), (-s, 0, 0))
    m.box(f, -0.14, 0.14, 0.0, 0.16, -0.25, 0.45, IRON, (0.20, 0.20, 0.22), skip="b", taper=0.03)
    m.box(f, -0.11, 0.11, -0.05, 0.0, -0.18, 0.38, GLOW, (1.0, 0.86, 0.66), skip="t")
    lamps.append([round(x - s * 1.7, 2), 8.9, float(z)])
    hard(x, 1.6, z, 0.30, 3.2, 0.30)


def hydrant(x, z):
    m = piece(z)
    c = (0.42, 0.11, 0.10)
    m.lathe((x, CURB, z), [[0.17, 0], [0.17, 0.05], [0.12, 0.06], [0.12, 0.42], [0.15, 0.43], [0.15, 0.48], [0.13, 0.50], [0.10, 0.62], [0.035, 0.66], [0.035, 0.72], [0, 0.73]], 9, PLAIN, c)
    for d, r in (((1, 0, 0), 0.05), ((-1, 0, 0), 0.05), ((0, 0, -1), 0.075)):
        m.lathe((x, CURB + 0.33, z), [[r, 0.10], [r, 0.17], [r * 1.25, 0.17], [r * 1.25, 0.21], [0, 0.23]], 7, PLAIN, c, up=d)
    hard(x, 0.5, z, 0.36, 0.8, 0.36)


def bin_(x, z, m=None):
    m = m or piece(z)
    m.lathe((x, CURB, z), [[0.24, 0], [0.27, 0.82], [0.30, 0.84], [0.30, 0.90]], 12, SHUTTER, (0.27, 0.28, 0.31))
    m.lathe((x, CURB + 0.88, z), [[0.31, 0], [0.27, 0.10], [0.0, 0.17]], 12, PLAIN, (0.24, 0.25, 0.28))
    hard(x, 0.6, z, 0.56, 1.0, 0.56)


def bags(x, z, m=None):
    m = m or piece(z)
    for dx, dz, r in ((0, 0, 0.34), (0.45, 0.25, 0.28), (0.1, 0.55, 0.26)):
        m.lathe((x + dx, CURB, z + dz), [[r * 0.75, 0], [r, r * 0.5], [r * 0.8, r * 1.1], [r * 0.18, r * 1.5], [r * 0.3, r * 1.75]], 7, PLAIN, (0.13, 0.13, 0.15), smooth=True)


def mailbox(x, z, s):
    m = piece(z)
    f = Frame((x, CURB, z), (0, 0, 1), (-s, 0, 0))
    c = (0.17, 0.21, 0.30)
    m.box(f, -0.25, 0.25, 0.12, 0.95, -0.24, 0.24, PLAIN, c, skip="b")
    pts = [(0.24 * np.cos(a), 0.95 + 0.24 * np.sin(a)) for a in np.linspace(0, np.pi, 7)]
    for (w0, v0), (w1, v1) in zip(pts, pts[1:]):
        m.face([f.at(-0.25, v0, w0), f.at(0.25, v0, w0), f.at(0.25, v1, w1), f.at(-0.25, v1, w1)], PLAIN, c, lines=False)
    for u in (0.25, -0.25):
        for (w0, v0), (w1, v1) in zip(pts, pts[1:]):
            t = [f.at(u, 0.95, 0), f.at(u, v0, w0), f.at(u, v1, w1)]
            m.face(t if u < 0 else t[::-1], PLAIN, c, lines=False)
    for a in (-0.2, 0.2):
        for b in (-0.19, 0.19):
            m.box(f, a - 0.03, a + 0.03, 0, 0.12, b - 0.03, b + 0.03, IRON, IRONC, skip="bt")
    m.rect(f, -0.17, 0.17, 0.80, 0.86, 0.245, BLACK, SOOT, lines=False)
    hard(x, 0.7, z, 0.5, 1.2, 0.5)


def notice(x, z, face=-1):
    """The square on its corner, on a pole: narrow road."""
    m = piece(z)
    m.lathe((x, CURB, z), [[0.035, 0], [0.035, 3.35]], 6, IRON, (0.24, 0.24, 0.26))
    for s, k, c in ((face, PLAIN, (0.33, 0.31, 0.29)), (-face, IRON, (0.22, 0.22, 0.25))):
        f = Frame((x, 3.02, z + s * 0.045), (s, 0, 0), (0, 0, s))
        r = 0.38
        m.face([f.at(0, -r), f.at(r, 0), f.at(0, r), f.at(-r, 0)], k, c)
        f = Frame((x, 2.50, z + s * 0.045), (s, 0, 0), (0, 0, s))
        m.rect(f, -0.18, 0.18, -0.11, 0.11, 0, k, c)
    hard(x, 1.3, z, 0.12, 2.4, 0.12)


def phone(x, z, s):
    """A telephone box; the light in it still works."""
    m = piece(z)
    f = Frame((x, CURB, z), (0, 0, 1), (-s, 0, 0))
    c = (0.42, 0.10, 0.09)
    for a in (-0.45, 0.45):
        for b in (-0.45, 0.45):
            m.box(f, a - 0.05, a + 0.05, 0, 2.3, b - 0.05, b + 0.05, PLAIN, c, skip="bt")
    m.box(f, -0.52, 0.52, 2.25, 2.55, -0.52, 0.52, PLAIN, c, skip="")
    m.box(f, -0.44, 0.44, 2.55, 2.66, -0.44, 0.44, PLAIN, c, skip="b", taper=0.12)
    for k in range(4):
        g = f.turned(k * np.pi / 2)
        m.rect(g, -0.40, 0.40, 0.0, 0.5, 0.44, PLAIN, c)
        if k:
            m.rect(g, -0.40, 0.40, 0.5, 2.25, 0.44, LIT, (0.75, 0.9, 0.1 * k))
    m.box(f, -0.18, 0.18, 1.05, 1.75, -0.42, -0.25, IRON, IRONC, skip="k")
    hard(x, 1.3, z, 1.05, 2.4, 1.05, on=1)
    reds.append([x - s * 0.7, 1.7, z, 0.5])


def bench(x, z, s):
    m = piece(z)
    f = Frame((x, CURB, z), (0, 0, 1), (-s, 0, 0))
    for k in range(3):
        m.box(f, -0.9, 0.9, 0.42, 0.46, -0.20 + k * 0.16, -0.07 + k * 0.16, WOOD, (0.33, 0.20, 0.15), skip="")
    for k in range(2):
        m.box(f, -0.9, 0.9, 0.58 + k * 0.17, 0.71 + k * 0.17, -0.28, -0.24, WOOD, (0.33, 0.20, 0.15), skip="")
    for u in (-0.75, 0.75):
        m.box(f, u - 0.04, u + 0.04, 0, 0.42, -0.24, 0.24, IRON, IRONC, skip="b")
        m.box(f, u - 0.04, u + 0.04, 0.42, 0.90, -0.31, -0.28, IRON, IRONC, skip="b")
    hard(x, 0.5, z, 0.6, 0.9, 1.85)


def shelter(z, s):
    """Where the 14 stops."""
    m = piece(z)
    f = Frame((s * 9.95, CURB, z), (0, 0, 1) if s > 0 else (0, 0, -1), (-s, 0, 0))
    for u in (-1.9, 1.9):
        for w in (-0.55, 0.45):
            m.box(f, u - 0.04, u + 0.04, 0, 2.35, w - 0.04, w + 0.04, IRON, IRONC, skip="bt")
    m.box(f, -2.1, 2.1, 2.35, 2.47, -0.75, 0.65, PLAIN, (0.24, 0.25, 0.29), skip="")
    sign(m, f, -1.5, 1.5, 2.5, 2.5 + 3 / 8, 0.0, 11, (0.10, 0.11, 0.14))
    m.box(f, -1.55, 1.55, 2.47, 2.90, -0.05, -0.01, IRON, IRONC, skip="f")
    for k in range(3):
        for a in (1, -1):
            g = f.moved(-1.9 + 3.8 * (k + 0.5) / 3, 0, -0.55)
            g = g if a > 0 else g.turned(np.pi)
            m.rect(g, -0.60, 0.60, 0.35, 2.2, 0.01, GLASS, (0.3, k * 0.3, 0.5))
    p = f.at(0, 0, -0.55)
    hard(p[0], 1.3, p[2], 0.14, 2.4, 3.9)
    for u in (-1.9, 1.9):
        p = f.at(u, 0, 0.45)
        hard(p[0], 1.3, p[2], 0.14, 2.4, 0.14)


def sawhorse(m, at, along, out, wide=1.9):
    f = Frame(at, along, out)
    for v in (0.55, 0.88):
        m.box(f, -wide / 2, wide / 2, v, v + 0.20, -0.02, 0.02, STRIPES, (0.55, 0.10, 0.08), skip="")
    for u in (-wide / 2 + 0.2, wide / 2 - 0.2):
        for s in (-1, 1):
            m.bar(f.at(u, 0, s * 0.32), f.at(u, 1.05, 0), 0.055, WOOD, (0.33, 0.26, 0.22))
    m.lathe(f.at(-wide / 2 + 0.2, 1.08, 0), [[0.06, 0], [0.07, 0.12], [0.0, 0.17]], 7, GLOW, (1.0, 0.42, 0.10))


def alley(side, z0, wide=2.8):
    """A black slit between two houses, shut with an iron gate; a lamp over somebody's back door far in."""
    m = piece(z0)
    f = Frame((WALL, CURB, z0), (0, 0, 1), (-1, 0, 0)) if side > 0 else Frame((-WALL, CURB, z0 + wide), (0, 0, -1), (1, 0, 0))
    q = f.at
    D = 11.0
    m.face([q(0, 0.0, 0), q(wide, 0.0, 0), q(wide, 0.0, -D), q(0, 0.0, -D)], PLAIN, (0.16, 0.16, 0.18), lines=False)
    m.rect(f, 0, wide, 0, 14, -D, BRICK, BRICKS[1], lines=False)
    door(m, f, wide / 2, 0.02, (0.25, 0.13, 0.12), w=-D + 0.05, light=False)
    m.box(f, wide / 2 - 0.12, wide / 2 + 0.12, 2.5, 2.7, -D, -D + 0.25, GLOW, (1.0, 0.25, 0.12))
    reds.append([*q(wide / 2, 2.4, -D + 0.8), 0.8])
    bin_(*q(0.5, 0, -2.6)[[0, 2]], m)
    bags(*q(1.5, 0, -3.4)[[0, 2]], m)
    for k in range(int(wide / 0.16) + 1):
        m.flat_bar(q(k * 0.16, 0.05, -0.3), q(k * 0.16, 2.35, -0.3), f.u * 0.03)
    for v in (0.25, 1.95):
        m.bar(q(0, v, -0.3), q(wide, v, -0.3), 0.05)
    # washing-lines of wire over it, and a pipe
    m.bar(q(0.12, 0, -0.9), q(0.12, 13, -0.9), 0.12, IRON, (0.2, 0.2, 0.22))


def wire(z0, z1, h0, h1, sag=1.0, x0=-WALL, x1=WALL):
    m = piece((z0 + z1) / 2)
    a, b = np.array([x0, h0, z0]), np.array([x1, h1, z1])
    last = a
    for k in range(1, 11):
        t = k / 10
        p = a + (b - a) * t - np.array([0, sag * 4 * t * (1 - t), 0])
        m.flat_bar(last, p, (0, 0.035, 0), col=(0.02, 0.02, 0.02))
        last = p


def signal(x, z, s):
    """Traffic lights on an arm over Canal Street; they are stuck at red."""
    m = piece(z)
    m.lathe((x, CURB, z), [[0.14, 0], [0.10, 0.3], [0.08, 6.0]], 8, IRON, (0.17, 0.17, 0.19))
    m.bar((x, 5.9, z), (x - s * 4.8, 6.1, z), 0.10, IRON, (0.17, 0.17, 0.19))
    face = -1 if z < -56 else 1
    for d in (2.3, 4.7):
        f = Frame((x - s * d, 5.0, z), (face, 0, 0), (0, 0, face))
        m.box(f, -0.17, 0.17, 0.0, 0.98, -0.12, 0.12, IRON, (0.18, 0.17, 0.15), skip="")
        for k, on in ((0, 0), (1, 0), (2, 1)):
            p = f.at(0, 0.19 + k * 0.30, 0.125)
            m.disc(p, (0, 0, face), 0.105, 9, GLOW if on else BLACK, (1.0, 0.12, 0.06) if on else SOOT)
            if on:
                glows.append([p[0], p[1], p[2] + face * 0.05, 1.1, 1.0, 0.10, 0.05])
        m.bar((x - s * d, 5.98, z), (x - s * d, 6.1, z), 0.05)
    hard(x, 1.6, z, 0.24, 3.2, 0.24)


# ================================================================ the street, house by house
# Both rows from behind him on to the end. His left:
S, H, X = "shop", "home", "shut"
lit_ = lambda c, **k: dict(col=c, **k)
L_ROW = [
    (12.0, 4, "brick", 1, 0, (X, None, lit_((0.3, 0.3, 0.33)))), (11.0, 5, "brick", 4, 1, (S, 14, lit_((0.26, 0.24, 0.26)))),
    # from here on he can walk
    (10.0, 4, "brick", 0, 1, (S, 3, lit_((0.30, 0.34, 0.40))), dict(fire=0.5, style="flat")),
    (8.0, 3, "plain", 3, 0, (S, 5, lit_((0.36, 0.20, 0.19), lit=1.0)), dict(top="parapet")),
    (16.0, 5, "brick", 2, 2, (S, 1, lit_((0.24, 0.28, 0.32))), dict(fire=0.3, style="peak")),
]
R_ROW = [
    (13.0, 5, "stone", 1, 2, (H,)), (9.0, 3, "brick", 0, 0, (X, 14, lit_((0.28, 0.26, 0.26)))),
    (11.5, 4, "brick", 3, 0, (S, 6, lit_((0.34, 0.21, 0.20), lit=1.0, shade=(0.42, 0.12, 0.11))), dict(fire=0.62)),
    (8.5, 3, "brick", 4, 1, (S, 10, lit_((0.24, 0.27, 0.30))), dict(style="flat", top="steps")),
    (15.0, 5, "stone", 0, 2, (S, 7, lit_((0.28, 0.25, 0.27))), dict(style="peak")),
]
# and past Canal Street
L_FAR = [
    (12.0, 4, "brick", 4, 0, (H,), dict(style="peak")), "alley",
    (9.2, 3, "plain", 0, 1, (S, 12, lit_((0.38, 0.33, 0.29), lit=0.9)), dict(top="parapet")),
    (13.0, 5, "brick", 3, 0, (S, 15, lit_((0.27, 0.30, 0.34))), dict(fire=0.55)),
    (10.0, 4, "stone", 2, 2, (X, None, lit_((0.3, 0.3, 0.33))), dict(style="flat")),
    (11.0, 5, "brick", 1, 1, (S, 0, lit_((0.30, 0.33, 0.38), lit=0.8)), dict(style="hood")),
    (13.0, 4, "brick", 0, 0, (S, 13, lit_((0.33, 0.20, 0.19))), dict(fire=0.4, style="flat")),
    "lantern", (12.0, 5, "brick", 2, 1, (S, 14, lit_((0.26, 0.26, 0.29)))), (18.0, 4, "brick", 1, 0, (H,)),
]
R_FAR = [
    (10.0, 5, "stone", 1, 0, (S, 2, lit_((0.26, 0.31, 0.33), lit=0.7)), dict(style="flat")),
    (12.5, 4, "brick", 1, 2, (H,), dict(fire=0.68)),
    (9.5, 3, "brick", 2, 1, (X, 14, lit_((0.33, 0.24, 0.22))), dict(top="steps", style="hood")), "alley",
    (12.2, 5, "brick", 0, 0, (S, 5, lit_((0.25, 0.28, 0.34))), dict(style="peak")),
    (10.0, 4, "brick", 3, 0, (S, 10, lit_((0.34, 0.20, 0.19), lit=0.6, shade=(0.23, 0.25, 0.30))), dict(fire=0.5)),
    (14.0, 6, "stone", 2, 2, (H,), dict(style="peak")),
    (11.0, 4, "brick", 4, 1, (S, 6, lit_((0.29, 0.31, 0.35)))), (13.0, 3, "brick", 1, 0, (X, None, lit_((0.3, 0.3, 0.33))), dict(top="parapet")), (22.0, 5, "brick", 3, 0, (H,)),
]
where = {}
for side, near, far in ((1, L_ROW, L_FAR), (-1, R_ROW, R_FAR)):
    for row, z in ((near, NEAR), (far, CROSS[1])):
        for k, h in enumerate(row):
            if h == "alley":
                alley(side, z)
                z += 2.8
                continue
            if h == "lantern":
                where["lantern"] = z
                z = 40.0
                lantern()
                continue
            wide, floors, kind, col, trim, ground = h[:6]
            opt = dict(h[6]) if len(h) > 6 else {}
            f, high = house(side, z, wide, floors, kind, col, trim, ground, **opt)
            if k == 1 and side < 0 and row is far:
                blade(piece(z), f.moved(0.7, 0), 6.2, 11.6, 0.3, 1.0, 8, (0.12, 0.13, 0.17))
            if rng.random() < 0.45:
                p = f.at(wide * 0.6, high, -6)
                tank(piece(z), *p)
            z += wide
        print("side", side, "row ends", z)

# Canal Street: the houses' long sides, and it goes off into the haze
for s in (1, -1):
    for z, out, first in ((CROSS[0], 1, False), (CROSS[1], -1, True)):
        at = WALL
        for k, (wide, fl, col) in enumerate(((11.0, 4, 2), (14.0, 5, 0), (16.0, 4, 3), (26.0, 5, 1))):
            # looking at it from Canal Street
            u = np.array([out * 1.0, 0, 0])
            x0 = s * at if (out * s) > 0 else s * (at + wide)
            f = Frame((x0, CURB, z), u, (0, 0, out))
            m = piece(z)
            high = GF + UF * (fl - 1) + 0.7
            n = max(2, int(wide / 2.6))
            m.rect(f, 0, wide, 0, GF, 0, BRICK, BRICKS[col], lines=False)
            m.box(f, 0, wide, GF - 0.3, GF - 0.1, 0, 0.14, PLAIN, STONES[1])
            if k == 0:
                for j in range(3):
                    m.rect(f, 1.2 + j * 3.2, 3.2 + j * 3.2, 0.9, 3.2, 0.02, SHOP if j else SHUTTER, (0.3, 0.4, 0.2))
                    m.box(f, 1.1 + j * 3.2, 3.3 + j * 3.2, 3.2, 3.42, 0, 0.14, PLAIN, STONES[1])
            for e in range(1, fl):
                v = GF + UF * (e - 1)
                holes = [((j + 0.5) * wide / n, 0.52, v + 0.75, v + 2.7) for j in range(n)]
                wall_with(m, f, wide, v, v + UF, holes, BRICK, BRICKS[col])
                for h in holes:
                    if k == 0:
                        window(m, f, h[0], h[2], 1.04, 1.95, STONES[1], rng.random() < 0.15, "hood")
                    else:
                        m.rect(f, h[0] - h[1], h[0] + h[1], h[2], h[3], -0.1, LIT if rng.random() < 0.18 else GLASS, (0.6, rng.random(), rng.random()))
            m.rect(f, 0, wide, GF + UF * (fl - 1), high, 0, BRICK, BRICKS[col], lines=False)
            cornice(m, f, wide, high, STONES[1], 0.9)
            m.box(f, 0, wide, 0, high, -9, -0.2, BRICK, BRICKS[col], skip="fbk" + ("lr" if k == 0 else ""), top=BLACK, lines=False)
            at += wide
    m = piece(-56.0)
    for k, z in enumerate((-63.2, -60.6, -58.2, -55.6, -53.1, -50.4, -48.0)):
        y = 0 if abs(z + 56) < 8.8 else 0
        sawhorse(m, (s * (16.6 + 0.5 * (k % 2)), y, z), (0, 0, 1), (-s, 0, 0), 2.1)

# ---------------------------------------------------------------- what stands about
for s, first in ((-1, -98.0), (1, -84.0)):
    for k in range(7):
        z = first + 28 * k
        if CROSS[0] - 1 < z < CROSS[1] + 1 or z > 66:
            continue
        lamp(s, z)
lamp(1, -106.0)
for x, z in ((9.7, -77.2), (-9.7, -44.0), (9.7, -9.5), (-9.7, 33.0)):
    hydrant(x, z)
for x, z in ((12.4, -70.2), (-9.8, -80.0), (-9.8, -30.5), (9.8, -2.6), (9.8, 17.5), (-9.8, 26.0)):
    bin_(x, z)
for x, z in ((-12.3, -88.3), (12.3, -31.0), (-12.3, -3.6)):
    bags(x, z)
mailbox(-9.8, -74.5, -1)
mailbox(9.8, 6.0, 1)
notice(9.65, -73.4)
notice(-9.65, -68.5, 1)
notice(-9.65, -37.0)
notice(9.65, 20.5)
phone(-10.9, -92.6, -1)
phone(11.9, 1.5, 1)
bench(10.3, 12.2, 1)
bench(10.3, -23.2, 1) # (the bandages lie on it: scripts/story.gd)
bench(-10.4, -70.9, -1)
shelter(22.8, -1)
signal(-10.0, -66.2, -1)
signal(10.0, -45.8, 1)
for z0, z1, h0, h1 in ((-78, -75, 9.6, 8.8), (-74, -76, 11.2, 10.4), (-33, -36, 9.2, 10.4), (-6, -2, 10.3, 9.4), (16, 13, 9.2, 10.8), (-100, -97, 9.0, 10.5), (-34.5, -33, 11.6, 11.2)):
    wire(z0, z1, h0, h1)

# parked cars, the bus, his motorcycle
kinds = {k: C.car(k) for k in ("coupe", "wagon", "van")}
SIZE = {"coupe": (1.92, 1.42, 4.95), "wagon": (1.96, 1.50, 5.45), "van": (2.06, 2.12, 5.25)}
PARKED = [("coupe", -7.75, -76.2, 0.0, (0.40, 0.38, 0.31)), ("van", 7.75, -97.5, np.pi, (0.30, 0.13, 0.12)), ("wagon", -7.8, -100.0, 0.03, (0.15, 0.15, 0.17)), ("wagon", 7.75, -39.5, np.pi, (0.17, 0.17, 0.19)),
    ("coupe", -7.75, -27.5, 0.02, (0.36, 0.12, 0.11)), ("coupe", 7.8, -14.2, np.pi - 0.02, (0.24, 0.29, 0.36)), ("van", -7.7, -9.0, 0.0, (0.38, 0.37, 0.36)), ("coupe", -7.8, 38.5, -0.03, (0.42, 0.36, 0.26))]
for k, x, z, a, c in PARKED:
    o = Mesh()
    o.add(kinds[k], a, (x, 0, z), c)
    o.c = [(*q[:3], (CHROME if round(q[3] * 255) == HEAD else q[3] * 255 if round(q[3] * 255) != TAIL else PLAIN) / 255.0) for q in o.c]
    piece(z).add(o)
    sx, sy, sz = SIZE[k]
    hard(x, sy / 2, z, sx, sy, sz, a, on=1)
    hard(x, 1.05, z, sx, 2.1, sz, a)
BUS = (-7.55, 14.0)
piece(14.0).add(C.bus(), 0.0, (BUS[0], 0, BUS[1]))
hard(BUS[0], 1.55, BUS[1], 2.6, 3.1, 12.1, 0.0, on=1)
for z in (9.0, 13.0, 17.0):
    reds.append([BUS[0] + 1.9, 1.9, z, 0.45])
BIKE = (7.75, -84.6, 0.34)  # (= scripts/bike.gd PARK: the game puts it there itself, for he comes on it; here it is only solid)
hard(BIKE[0], 0.55, BIKE[1], 0.75, 1.1, 2.0, BIKE[2])
steam += [[-1.9, 0.0, -78.5], [5.9, 0.0, -43.5], [-5.6, 0.0, -18.0], [2.2, 0.0, 6.5], [11.5, 0.15, 21.8]]

# the ends of what he may walk: trestles across the pavements and beside the lanes, the lanes open for the cars
for z, s in ((-101.5, 1), (46.5, -1)):
    m = piece(z)
    for x in (-12.0, -9.9, -7.6, 0.0, 7.6, 9.9, 12.0) if s > 0 else (-12.0, -9.9, -7.6, 0.0, 7.6, 9.9, 12.0):
        sawhorse(m, (x, CURB if abs(x) > 9 else 0, z), (1, 0, 0), (0, 0, s), 1.9)

loose = False
# ---------------------------------------------------------------- what is far off
far = chunks.setdefault("far", Mesh())
DARK = (0.16, 0.11, 0.12)
# plain houses on, before and behind, into the haze
for side in (1, -1):
    for z, stop in ((-122.0, -196.0), (70.0, 124.0)):
        while (z > stop) if stop < 0 else (z < stop):
            wide = rng.uniform(11, 16)
            z0 = z - wide if stop < 0 else z
            house(side, z0, wide, int(rng.integers(3, 6)), "brick", int(rng.integers(0, 5)), 0, ("plain",), lit=0.2, style="flat", m=far, detail=False)
            z = z0 if stop < 0 else z + wide
# towers behind the roofs
for x, z, w, d, h in ((60, 210, 18, 16, 66), (84, 190, 22, 18, 48), (-58, 215, 16, 16, 58), (-76, 200, 14, 18, 80), (-96, 180, 24, 20, 52), (110, 150, 24, 20, 70), (-120, 90, 26, 26, 74), (70, 20, 20, 20, 52), (-74, -10, 22, 22, 60), (64, -150, 22, 20, 64), (-60, -190, 24, 20, 58), (24, -230, 26, 16, 44), (-18, -236, 20, 16, 62), (90, -110, 20, 22, 56), (-90, -120, 26, 24, 48)):
    f = Frame((x - w / 2, 0, z - d / 2), (1, 0, 0), (0, 0, -1)).moved(w, 0)
    far.box(Frame((x, 0, z), (1, 0, 0), (0, 0, 1)), -w / 2, w / 2, 0, h, -d / 2, d / 2, FAR, DARK, skip="b", top=BLACK, lines=False)
    far.box(Frame((x, 0, z), (1, 0, 0), (0, 0, 1)), -w / 4, w / 4, h, h + 5, -d / 4, d / 4, FAR, DARK, skip="b", top=BLACK, lines=False)


def cathedral(m, z):
    """Black against the moon. It faces him: a tower with a spire on his left, one with four points on his right."""
    f = Frame((0, 0, z), (-1, 0, 0), (0, 0, -1))  # u: to his right
    st = (0.30, 0.22, 0.23)

    def pointed(u, v0, wide, tall, w, col=(0.9, 0.3, 0.4), kind=LIT, steps=4):
        r = wide / 2
        m.rect(f, u - r, u + r, v0, v0 + tall, w, kind, col, lines=False)
        pts = [(r * np.cos(a) if False else r * (1 - t ** 1.6), tall + wide * 0.95 * t) for t, a in [(k / steps, 0) for k in range(steps + 1)]]
        for (a, b), (c, d) in zip(pts, pts[1:]):
            m.face([f.at(u - a, v0 + b, w), f.at(u + a, v0 + b, w), f.at(u + c, v0 + d, w), f.at(u - c, v0 + d, w)], kind, col, lines=False)

    def pinnacle(u, v, w, r, h):
        p = f.at(u, v, w)
        m.box(f.moved(u, v, w), -r, r, 0, h * 0.35, -r, r, FAR, st, skip="b", lines=False)
        m.lathe(p + np.array([0, h * 0.35, 0]), [[r * 1.3, 0], [0, h * 0.65]], 4, BLACK, st, lines=False)

    def cross(u, v, w, h):
        m.box(f.moved(u, v, w), -0.11 * h, 0.11 * h, 0, h, -0.2, 0.2, BLACK, st, skip="", lines=False)
        m.box(f.moved(u, v, w), -0.36 * h, 0.36 * h, h * 0.55, h * 0.74, -0.2, 0.2, BLACK, st, skip="", lines=False)

    # the nave behind and its gable in front
    m.box(f, -13, 13, 0, 26, -60, 0, STONE, st, skip="b", lines=False)
    for s in (1, -1):
        m.face([f.at(s * 13.6, 26, 0.3), f.at(0, 40, 0.3), f.at(0, 40, -60), f.at(s * 13.6, 26, -60)][::s], BLACK, st, lines=False)
    m.face([f.at(-13, 26, 0.02), f.at(13, 26, 0.02), f.at(0, 39.4, 0.02)], STONE, st, lines=False)
    cross(0, 40, 0, 4.5)
    pointed(0, 0.8, 7.0, 7.0, 0.5, (0.35, 0.2, 0.2))
    pointed(0, 0.8, 8.6, 7.6, 0.3, st, PLAIN)
    pointed(0, 0.8, 10.4, 8.0, 0.15, (0.12, 0.09, 0.1), PLAIN)
    for u in (-9.6, 9.6):
        pointed(u, 0.8, 3.4, 4.6, 0.3, (0.3, 0.2, 0.2))
    m.disc(f.at(0, 23.5, 0.3), f.w, 5.0, 18, PLAIN, st)
    m.disc(f.at(0, 23.5, 0.45), f.w, 4.3, 18, LIT, (0.9, 0.3, 0.4))
    for k in range(6):
        a = np.pi * k / 6
        d = f.u * np.cos(a) + f.v * np.sin(a)
        m.bar(f.at(0, 23.5, 0.55) - d * 4.4, f.at(0, 23.5, 0.55) + d * 4.4, 0.35, BLACK, st)
    for u in (-13, -6.6, 6.6, 13):
        m.box(f, u - 0.9, u + 0.9, 0, 24, 0, 1.6, STONE, st, skip="kb", lines=False)
        pinnacle(u, 24, 0.8, 0.9, 7)
    # towers
    for u, high, half in ((-19.5, 47, 6.4), (19.5, 45, 6.4)):
        g = f.moved(u, 0, -6)
        m.box(g, -half, half, 0, high, -half, half, STONE, st, skip="b", top=BLACK, lines=False)
        for a in (-half, half):
            for b in (-half, half):
                m.box(g, a - 1.0, a + 1.0, 0, high + 1, b - 1.0, b + 1.0, STONE, st, skip="b", lines=False)
                pinnacle(u + a, high + 1, -6 + b, 1.0, 9 if u > 0 else 6)
        for v in (16, 31):
            m.box(g, -half - 0.4, half + 0.4, v, v + 0.8, -half - 0.4, half + 0.4, PLAIN, st, skip="", lines=False)
        for a in (-2.4, 2.4):
            pointed(u + a, 33.5, 2.6, 7.5, -6 + half + 0.1, (0.10, 0.08, 0.09), PLAIN)
            pointed(u + a, 19, 2.2, 6.0, -6 + half + 0.1, (0.7, 0.4, 0.3))
        if u < 0:
            m.lathe(f.at(u, high, -6), [[half * 1.12, 0], [half * 0.62, 12], [0, 44]], 8, BLACK, st, lines=False)
            for a in range(4):
                b = np.pi / 4 + a * np.pi / 2
                pinnacle(u + np.cos(b) * half * 0.95, high + 3, -6 + np.sin(b) * half * 0.95, 0.8, 8)
            cross(u, high + 43, -6, 5)
        else:
            for k in range(6):
                a = -half + (k + 0.5) * 2 * half / 6
                m.box(g, a - 0.6, a + 0.6, high, high + 1.8, half - 0.6, half, STONE, st, skip="b", lines=False)
    # its lower side houses
    for s in (-1, 1):
        m.box(f, *sorted((s * 26, s * 62)), 0, 17, -40, -14, STONE, st, skip="b", top=BLACK, lines=False)
        m.face([f.at(s * 26, 17, -14), f.at(s * 62, 17, -14), f.at(s * 62, 27, -27), f.at(s * 26, 27, -27)][::s], BLACK, st, lines=False)
        for k in range(5):
            u = s * (30 + 7 * k)
            pointed(u, 5, 2.4, 6.0, -13.8, (0.5, 0.3, 0.3))
            m.box(f, u + 2.8, u + 4.0, 0, 15, -14, -12.6, STONE, st, skip="b", lines=False)
            pinnacle(u + 3.4, 15, -13.3, 0.6, 6)
    m.lathe(f.at(-44, 27, -27), [[1.8, 0], [1.6, 5], [0, 17]], 6, BLACK, st, lines=False)


cathedral(chunks.setdefault("cathedral", Mesh()), 205.0)

# ---------------------------------------------------------------- what stops him
WALLS = [(1, -126.0, CROSS[0]), (-1, -126.0, CROSS[0]), (1, CROSS[1], 72.0), (-1, CROSS[1], 72.0)]
DOOR = (32.0 - 2.35, 32.0 + 2.35)  # The Lantern's arch: shut by a wall of its own, which goes when its doors burst (scripts/street.gd open_doors())
for s, a, b in WALLS[:2] + [(1, CROSS[1], DOOR[0]), (1, DOOR[1], 72.0)] + WALLS[3:]:
    hard(s * (WALL + 3), 10, (a + b) / 2, 6, 40, b - a, on=1)
hard(WALL + 3, 10, sum(DOOR) / 2, 6, 40, DOOR[1] - DOOR[0], on=1)
for s in (1, -1):  # (and behind it the passage)
    hard(WALL + 4.35, 5, 32.0 + s * 1.75, 3.3, 10, 1.34, on=1)
hard(WALL + 6.2, 5, 32.0, 1.0, 10, 2.3, on=1)
for s in (1, -1):
    hard(s * 17.6, 10, sum(CROSS) / 2, 2.0, 40, CROSS[1] - CROSS[0], on=2)
    hard(s * 34.0, 10, sum(CROSS) / 2, 2.0, 40, CROSS[1] - CROSS[0], on=1)
    for z, o in ((CROSS[0], -1), (CROSS[1], 1)):
        hard(s * (WALL + 10), 10, z + o * 1.0, 20, 40, 2, on=1)
hard(0, 10, -102.6, 30, 40, 2)
hard(0, 10, 47.6, 30, 40, 2)

os.makedirs(OUT, exist_ok=True)
total = 0
for k, m in sorted(chunks.items()):
    print(k, m.tris())
    total += m.tris()
print("street", total, "triangles; lantern begins", where)
write_glb(OUT + "/street.glb", chunks)
write_glb(OUT + "/cars.glb", {k: m for k, m in kinds.items()})
light = bake.light(chunks, lamps, reds, OUT + "/light.png")
r = lambda q: [round(float(a), 3) for a in q]
with open(PLAN, "w") as fo:
    fo.write("extends RefCounted\n## Written by make/street/street.py: what in Merrow Street is solid, and where its lights are. Do not change it by hand.\n\n")
    fo.write("## [on: 1 stops the camera too, 2 only people and bullets; middle x y z; size x y z; turn]\nconst SOLID := [\n" + "".join("\t%s,\n" % s for s in solid) + "]\n")
    for n, v in (("LAMPS", lamps), ("GLOWS", glows), ("STEAM", steam)):
        fo.write("const %s := [\n" % n + "".join("\t%s,\n" % r(q) for q in v) + "]\n")
