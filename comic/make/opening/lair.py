"""Dominic's cellar under the clock repair shop (docs/COMIC.md), drawn after the picture his owner chose. lair.py OUT.glb
His bench stands along z = +3.2; seen from the room his left hand is +X. The motorcycle stands at x 2.1 with its nose to
the door in the wall z = -4.6; the arch and the barred red window are beyond the bench wall, at x 1.0 .. 3.4.
The light of the lamp, the window and the melting pot is worked out by shaders/lair.gdshader."""
import sys, os
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "street"))
from kit import *
from cars import tube as tube_
from bike import smooth

PLASTER, PAPER, FLAGS, SILVER, EMBER, BULB, BARS = 24, 25, 26, 27, 28, 29, 30
RED, DARKRED = (0.38, 0.175, 0.135), (0.30, 0.13, 0.11)
WALL, WOOD_, OLD, STONE_ = (0.56, 0.47, 0.35), (0.34, 0.245, 0.175), (0.24, 0.175, 0.13), (0.37, 0.33, 0.29)
IRON_, INK, STEEL = (0.17, 0.16, 0.17), (0.03, 0.025, 0.03), (0.52, 0.50, 0.50)
rng = np.random.default_rng(4)
M = Mesh()
tube = lambda pts, r, n=8, kind=PLAIN, col=IRON_: tube_(M, pts, r, n, kind, col)
BACK = Frame((0, 0, 3.2), (-1, 0, 0), (0, 0, -1))  # the bench wall: u to the right = -X
HIGH = 2.95


def box(at, half, col, kind=PLAIN, turn=0.0, skip="", up=0.0, taper=0.0, lines=True):
    """A box by its middle on the floor (at y), half sizes, turned."""
    c, s = np.cos(turn), np.sin(turn)
    f = Frame(at, (c, 0, -s), (s, 0, c))
    M.box(f, -half[0], half[0], 0, half[1] * 2, -half[2], half[2], kind, col, skip=skip, lines=lines, taper=taper)


def beam(a, b, wide, deep, col=OLD, kind=WOOD):
    M.bar(a, b, wide, kind, col, deep=deep, lines=True, ends=True)


def arch(f, u0, u1, spring, rise, thick, w0, w1, n=15, col=RED):
    """Bricks standing round an opening in the wall `f`, from w0 to w1 out of it, and the soffit inside."""
    mid, r = (u0 + u1) / 2, (u1 - u0) / 2
    p = lambda a, q, w: f.at(mid - np.cos(a) * (r + q), spring + np.sin(a) * (rise + q), w)
    for k in range(n):
        a, b = np.pi * k / n, np.pi * (k + 1) / n
        c = tuple(np.array(col) * rng.uniform(0.80, 1.25))
        M.face([p(b, 0, w1), p(a, 0, w1), p(a, thick, w1), p(b, thick, w1)][::-1], PLAIN, c)
        M.face([p(a, 0, w1), p(b, 0, w1), p(b, 0, w0), p(a, 0, w0)][::-1], PLAIN, tuple(np.array(c) * 0.8))


def wall_with_arch(f, u0, u1, v1, o0, o1, spring, rise, kind, col, w=0.0, n=15):
    """A wall with an arched hole from o0 to o1."""
    if o0 > u0: M.rect(f, u0, o0, 0, v1, w, kind, col, lines=False)
    if o1 < u1: M.rect(f, o1, u1, 0, v1, w, kind, col, lines=False)
    mid, r = (o0 + o1) / 2, (o1 - o0) / 2
    for k in range(n):
        a, b = np.pi * k / n, np.pi * (k + 1) / n
        x0, x1 = mid - np.cos(a) * r, mid - np.cos(b) * r
        y0, y1 = spring + np.sin(a) * rise, spring + np.sin(b) * rise
        M.face([f.at(x0, y0, w), f.at(x1, y1, w), f.at(x1, v1, w), f.at(x0, v1, w)], kind, col, lines=False)


# ================================================================ the room
M.face([(-4.3, 0, 3.2), (4.4, 0, 3.2), (4.4, 0, -4.6), (-4.3, 0, -4.6)], FLAGS, STONE_, lines=False)
M.face([(1.0, 0, 6.6), (3.4, 0, 6.6), (3.4, 0, 3.2), (1.0, 0, 3.2)], FLAGS, STONE_, lines=False)
# the bench wall: plaster over brick; u = -x, so the arch stands at u -3.4 .. -1.0
wall_with_arch(BACK, -4.4, 4.3, HIGH, -3.25, -1.05, 1.15, 1.05, PLASTER, WALL)
arch(BACK, -3.25, -1.05, 1.15, 1.05, 0.30, -0.34, 0.07)
for u0, u1 in ((-3.55, -3.25), (-1.05, -0.75)):  # its piers, brick by brick
    for k in range(8):
        v = k * 0.144
        o = 0.02 * (k % 2)
        c = tuple(np.array(RED) * rng.uniform(0.78, 1.28))
        M.box(BACK, u0 - o * (u0 < -2), u1 + o * (u0 > -2), v, v + 0.144, -0.34, 0.07 + 0.012 * (k % 2), PLAIN, c, skip="kbt")
# the passage beyond it: vault, steps, the end wall with the window
END = Frame((0, 0, 6.5), (-1, 0, 0), (0, 0, -1))
M.rect(END, -3.45, -0.85, 0, HIGH, 0, BRICK, DARKRED, lines=False)
for x, n in ((3.40, -1), (0.90, 1)):
    q = [(x, 0, 3.2), (x, 0, 6.5), (x, HIGH, 6.5), (x, HIGH, 3.2)]
    M.face(q if n < 0 else q[::-1], BRICK, DARKRED, lines=False)
for k in range(10):
    a, b = np.pi * k / 10, np.pi * (k + 1) / 10
    y = lambda t: 1.30 + np.sin(t) * 1.25
    x = lambda t: 2.15 + np.cos(t) * 1.25
    M.face([(x(a), y(a), 3.2), (x(b), y(b), 3.2), (x(b), y(b), 6.5), (x(a), y(a), 6.5)], BRICK, DARKRED, lines=False)
for k in range(3):  # steps up, under the window
    box((2.55 - 0.0, 0.0, 6.25 - 0.36 * (2 - k) - 0.0), (0.84, 0.09 * (k + 1), 0.18), STONE_, STONE, skip="b")
WIN = END.moved(-2.15, 1.42, 0.02)
M.box(WIN, -0.56, 0.56, -0.10, 0.0, 0, 0.09, PLAIN, STONE_)
for k in range(12):  # the pane: red, a flat arch on top
    a, b = -0.5 + k / 12, -0.5 + (k + 1) / 12
    h = lambda u: 0.42 + 0.16 * np.sqrt(max(0.0, 1 - (u / 0.5) ** 2))
    M.face([WIN.at(a, 0, 0), WIN.at(b, 0, 0), WIN.at(b, h(b), 0), WIN.at(a, h(a), 0)], BARS, (0.8, 0.1, 0.1), size=(1, 1), uv=[(a + .5, 0), (b + .5, 0), (b + .5, h(b)), (a + .5, h(a))], lines=False)
for k in range(5):
    u = -0.36 + k * 0.18
    M.bar(WIN.at(u, 0, 0.05), WIN.at(u, 0.55, 0.05), 0.030, PLAIN, INK)
M.bar(WIN.at(-0.5, 0.22, 0.05), WIN.at(0.5, 0.22, 0.05), 0.026, PLAIN, INK)
for k in range(9):  # bricks on end over the window
    u = -0.54 + k * 0.12
    M.box(WIN, u, u + 0.115, 0.44 + 0.15 * np.sqrt(max(0, 1 - ((u + 0.06) / 0.56) ** 2)), 0.80, 0, 0.05, PLAIN, tuple(np.array(DARKRED) * rng.uniform(0.8, 1.3)))
# side walls; the end wall with the door
R = Frame((-4.3, 0, 3.2), (0, 0, -1), (1, 0, 0))
L = Frame((4.4, 0, -4.6), (0, 0, 1), (-1, 0, 0))
M.rect(R, 0, 7.8, 0, HIGH, 0, BRICK, RED, lines=False)
M.rect(L, 0, 7.8, 0, HIGH, 0, BRICK, RED, lines=False)
F = Frame((0, 0, -4.6), (1, 0, 0), (0, 0, 1))
D0, D1, DH = 0.85, 3.45, 2.45  # the door
M.rect(F, -4.3, D0, 0, HIGH, 0, BRICK, RED, lines=False)
M.rect(F, D1, 4.4, 0, HIGH, 0, BRICK, RED, lines=False)
M.rect(F, D0, D1, DH, HIGH, 0, BRICK, RED, lines=False)
M.box(F, D0 - 0.2, D1 + 0.2, DH, DH + 0.24, 0, 0.08, PLAIN, IRON_)
for u in (D0 - 0.13, D1):
    M.box(F, u, u + 0.13, 0, DH, 0, 0.09, PLAIN, IRON_)
# what one sees through it: a ramp between two walls, up into the night
for x, n in ((D0, 1), (D1, -1)):
    q = [(x, 0, -4.6), (x, 0, -16.0), (x, 3.4, -16.0), (x, 3.0, -4.6)]
    M.face(q if n < 0 else q[::-1], BRICK, DARKRED, lines=False)
M.face([(D0, 0, -4.6), (D1, 0, -4.6), (D1, 1.05, -16.0), (D0, 1.05, -16.0)], FLAGS, STONE_, lines=False)
# ceiling: boards over beams
M.face([(-4.3, HIGH, -4.6), (4.4, HIGH, -4.6), (4.4, HIGH, 3.2), (-4.3, HIGH, 3.2)], WOOD, tuple(np.array(OLD) * 0.6), lines=False)
for z in (2.2, 0.35, -1.5, -3.3):
    beam((-4.3, HIGH - 0.13, z), (4.4, HIGH - 0.13, z), 0.24, 0.26)
beam((0.35, HIGH - 0.36, -4.6), (0.35, HIGH - 0.36, 3.2), 0.24, 0.24, WOOD_)
beam((0.35, 0, 3.02), (0.35, HIGH - 0.45, 3.02), 0.22, 0.22, WOOD_)
beam((4.18, 0, 0.8), (4.18, HIGH - 0.2, 0.8), 0.24, 0.24, OLD)
beam((0.35, HIGH - 0.95, 2.95), (1.0, HIGH - 0.42, 2.95), 0.13, 0.13, OLD)
# a brick arch across the room's right side, in the foreground of the picture
RIB = Frame((0, 0, 0.75), (-1, 0, 0), (0, 0, -1))
for k in range(9):
    c = tuple(np.array(RED) * rng.uniform(0.8, 1.3))
    M.box(RIB, 3.78 - 0.02 * (k % 2), 4.32, k * 0.16, k * 0.16 + 0.16, -0.30, 0.0, PLAIN, c, skip="b")
for k in range(9):
    a, b = (np.pi / 2) * k / 9, (np.pi / 2) * (k + 1) / 9
    q = lambda t, o, w: RIB.at(2.28 + np.cos(t) * (1.50 + o), 1.44 + np.sin(t) * (1.38 + o * 0.9), w)
    c = tuple(np.array(RED) * rng.uniform(0.75, 1.3))
    M.face([q(a, 0, 0), q(a, .30, 0), q(b, .30, 0), q(b, 0, 0)], PLAIN, c)
    M.face([q(a, 0, 0), q(b, 0, 0), q(b, 0, -.3), q(a, 0, -.3)], PLAIN, tuple(np.array(c) * 0.8))
    M.face([q(a, .30, -.3), q(a, 0, -.3), q(b, 0, -.3), q(b, .30, -.3)], PLAIN, c)

# ================================================================ the bench
B0, B1, BT = -3.62, 0.10, 0.92  # x from, to; its top
f = Frame(((B0 + B1) / 2, 0, 2.70), (-1, 0, 0), (0, 0, -1))
h = (B1 - B0) / 2
for k in range(4):
    M.box(f, -h, h, BT - 0.075, BT, -0.42 + k * 0.215, -0.42 + (k + 1) * 0.215, WOOD, tuple(np.array(WOOD_) * rng.uniform(0.9, 1.25)), skip="")
M.box(f, -h + 0.06, h - 0.06, BT - 0.26, BT - 0.075, 0.33, 0.38, WOOD, WOOD_, skip="")
for u in (-h + 0.12, 0.1, h - 0.12):
    M.box(f, u - 0.065, u + 0.065, 0, BT - 0.075, 0.26, 0.38, WOOD, WOOD_, skip="b")
    M.box(f, u - 0.065, u + 0.065, 0, BT - 0.075, -0.40, -0.28, WOOD, OLD, skip="b")
M.box(f, -h + 0.12, h - 0.12, 0.16, 0.21, -0.36, 0.30, WOOD, OLD, skip="")  # a shelf below
# silver: a stack of bars, some more behind, and what will be cast
bar = lambda x, y, z, t, k=1.0: box((x, y, z), (0.115 * k, 0.0275 * k, 0.05 * k), STEEL, SILVER, t, skip="b", taper=0.012 * k)
for row, n in enumerate((5, 4, 3, 2)):
    for k in range(n):
        for d in ((0, 0.118) if row < 2 else (0.05,)):
            bar(-1.28 - (k - (n - 1) / 2) * 0.128 , BT + row * 0.056, 2.68 + d, np.pi / 2 + rng.uniform(-0.05, 0.05))
bar(-1.28, BT + 4 * 0.056, 2.73, 0.35, 1.05)
for k in range(3):
    bar(-0.32 - k * 0.02, BT + k * 0.056, 2.86, rng.uniform(-0.2, 0.2))
# the melting pot over its burner
P = (-2.42, BT, 2.80)
M.lathe(P, [[0.105, 0.0], [0.120, 0.02], [0.120, 0.05], [0.100, 0.055]], 16, PLAIN, (0.30, 0.27, 0.26), lines=False, smooth=True)
M.lathe(P, [[0.098, 0.055], [0.130, 0.105], [0.142, 0.17], [0.142, 0.215], [0.156, 0.222], [0.156, 0.245], [0.126, 0.245], [0.120, 0.20]], 20, PLAIN, (0.27, 0.24, 0.23), lines=False, smooth=True)
M.disc((P[0], BT + 0.205, P[2]), (0, 1, 0), 0.122, 18, EMBER, (1.0, 0.45, 0.10))
tube([(P[0] + 0.02, BT + 0.20, P[2]), (P[0] - 0.20, BT + 0.36, P[2] + 0.02)], 0.012, 7, WOOD, WOOD_)
tube([(P[0] + 0.03, BT + 0.20, P[2] + 0.03), (P[0] + 0.20, BT + 0.33, P[2] + 0.06)], 0.010, 7, PLAIN, IRON_)
# moulds with rounds in them, two canisters, a rack of cartridges
M.box(Frame((-2.88, BT, 2.86), (-1, 0, 0), (0, 0, -1)), -0.10, 0.10, 0, 0.055, -0.045, 0.045, PLAIN, IRON_, skip="b")
for k in range(5):
    M.lathe((-2.88 - (k - 2) * 0.036, BT + 0.055, 2.86), [[0.013, 0], [0.013, 0.034], [0.009, 0.05], [0.0, 0.056]], 8, SILVER, STEEL, lines=False, smooth=True)
for x, z, r, h_ in ((-3.12, 2.92, 0.062, 0.25), (-3.28, 2.94, 0.075, 0.33)):
    M.lathe((x, BT, z), [[r, 0], [r, h_], [r * 0.9, h_ + 0.015], [r * 0.35, h_ + 0.02], [r * 0.35, h_ + 0.045], [0, h_ + 0.045]], 16, PLAIN, (0.33, 0.32, 0.29), lines=False, smooth=True)
# stakes, whittled; a file
for x, z, t, l in ((-2.62, 2.50, 1.9, 0.36), (-2.76, 2.55, 1.35, 0.32), (-2.90, 2.46, 1.75, 0.30)):
    d = np.array([np.sin(t), 0, np.cos(t)])
    a = np.array([x, BT + 0.018, z])
    tube_(M, [a - d * l / 2, a + d * l * 0.32, a + d * l / 2], [0.018, 0.017, 0.002], 7, WOOD, (0.60, 0.44, 0.27))
# a photograph and Tess's note lie there too; a lamp-black mug
M.lathe((-0.72, BT, 2.52), [[0.040, 0], [0.043, 0.09], [0.038, 0.09], [0.036, 0.02]], 14, PLAIN, (0.33, 0.30, 0.28), lines=False, smooth=True)
M.disc((-0.72, BT + 0.075, 2.52), (0, 1, 0), 0.037, 12, BLACK, INK)


# ================================================================ the wall over it
def paper(f_, u0, u1, v0, v1, px, tilt=0.0, w=0.012, back=True):
    """A piece of papers.py's picture, px: x0, y0, x1, y1."""
    mid = np.array([(u0 + u1) / 2, (v0 + v1) / 2])
    c, s = np.cos(tilt), np.sin(tilt)
    q = lambda u, v, o: f_.at(mid[0] + (u - mid[0]) * c - (v - mid[1]) * s, mid[1] + (u - mid[0]) * s + (v - mid[1]) * c, o)
    e = 0.006
    if back:
        M.face([q(u0 - e, v0 - e, w - .004), q(u1 + e, v0 - e, w - .004), q(u1 + e, v1 + e, w - .004), q(u0 - e, v1 + e, w - .004)], BLACK, INK, lines=False)
    x0, y0, x1, y1 = np.array(px) / np.array([1024, 512, 1024, 512])
    M.face([q(u0, v0, w), q(u1, v0, w), q(u1, v1, w), q(u0, v1, w)], PAPER, (1, 1, 1), uv=[(x0, y1), (x1, y1), (x1, y0), (x0, y0)], lines=False)
    return q


q = paper(BACK, 0.72, 2.02, 1.18, 2.10, (0, 0, 620, 440), 0.018)
for u, v in ((0.75, 1.22), (1.98, 1.22), (0.75, 2.07), (1.98, 2.07)):
    M.lathe(q(u, v, 0.012), [[0.012, 0], [0.012, 0.010], [0, 0.013]], 8, PLAIN, IRON_, up=(0, 0, -1), lines=False)
paper(BACK, 0.34, 0.60, 1.72, 2.05, (636, 8, 806, 220), -0.05)
paper(BACK, 0.28, 0.62, 1.40, 1.655, (816, 8, 1016, 158), 0.06)
paper(BACK, 0.34, 0.60, 1.13, 1.30, (816, 168, 1016, 298), -0.04)
for u, v in ((0.47, 2.035), (0.45, 1.64), (0.47, 1.29)):
    M.lathe(BACK.at(u, v, 0.012), [[0.010, 0], [0.010, 0.010], [0, 0.013]], 8, PLAIN, (0.5, 0.07, 0.06), up=(0, 0, -1), lines=False)
# a red thread from her to the street he must find
M.bar(BACK.at(0.47, 2.03, 0.024), BACK.at(1.43, 1.555, 0.020), 0.005, GLOW, (0.45, 0.05, 0.04))
# the shelf with clocks
SH = BACK.moved(2.72, 1.80)
M.box(SH, -0.56, 0.58, -0.05, 0, 0, 0.26, WOOD, WOOD_, skip="")
for u in (-0.40, 0.42):
    M.box(SH, u - 0.025, u + 0.025, -0.26, -0.05, 0, 0.03, WOOD, OLD, skip="")
    M.bar(SH.at(u, -0.24, 0.02), SH.at(u, -0.06, 0.22), 0.045, WOOD, OLD)


def face(f_, u, v, w, r, which, tilt=0.0):
    """A clock's face (papers.py), its rim and glass."""
    c = (694, 826, 956)[which]
    n = 20
    mid = f_.at(u, v, w)
    pts = [mid + f_.u * np.cos(2 * np.pi * k / n) * r + f_.v * np.sin(2 * np.pi * k / n) * r for k in range(n)]
    uv = [((c + np.cos(2 * np.pi * k / n) * 57) / 1024, (374 - np.sin(2 * np.pi * k / n) * 57) / 512) for k in range(n)]
    for k in range(1, n - 1):
        M.face([pts[0], pts[k], pts[k + 1]], PAPER, (1, 1, 1), uv=[uv[0], uv[k], uv[k + 1]], lines=False)
    M.lathe(f_.at(u, v, w), [[r * 1.16, -0.02], [r * 1.16, 0.006], [r * 1.05, 0.016], [r * 0.96, 0.002]], n, CHROME, (0.44, 0.33, 0.16), up=f_.w, lines=False, smooth=True)


M.box(SH, -0.50, -0.26, 0, 0.27, 0.05, 0.19, WOOD, WOOD_, skip="b")
M.box(SH, -0.53, -0.23, 0.27, 0.30, 0.03, 0.21, WOOD, OLD, skip="b")
face(SH, -0.38, 0.155, 0.192, 0.080, 1)
M.box(SH, -0.17, 0.23, 0, 0.07, 0.03, 0.22, WOOD, WOOD_, skip="b")
for k in range(10):  # a round-shouldered one
    a, b = np.pi * k / 10, np.pi * (k + 1) / 10
    g = lambda t, w: SH.at(0.03 - np.cos(t) * 0.165, 0.07 + np.sin(t) ** 0.7 * 0.28, w)
    M.face([SH.at(0.03, 0.07, 0.20), g(b, 0.20), g(a, 0.20)][::1], WOOD, WOOD_, lines=False)
    M.face([g(a, 0.20), g(b, 0.20), g(b, 0.05), g(a, 0.05)], WOOD, OLD, lines=False)
face(SH, 0.03, 0.195, 0.203, 0.098, 0)
M.box(SH, 0.27, 0.53, 0, 0.035, 0.05, 0.20, WOOD, OLD, skip="b")
M.lathe(SH.at(0.40, 0.20, 0.05), [[0.150, 0], [0.165, 0.02], [0.165, 0.12], [0.150, 0.135]], 22, WOOD, WOOD_, up=BACK.w, lines=False, smooth=True)
M.disc(SH.at(0.40, 0.20, 0.184), BACK.w, 0.150, 22, WOOD, WOOD_)
face(SH, 0.40, 0.20, 0.187, 0.122, 2)
# the wall clock, with a pendulum (its bob is its own part)
C = BACK.moved(-0.18, 1.62)
M.box(C, -0.17, 0.17, 0, 0.62, 0, 0.13, WOOD, WOOD_, skip="")
M.box(C, -0.21, 0.21, 0.62, 0.66, 0, 0.17, WOOD, OLD, skip="")
M.box(C, -0.21, 0.21, -0.04, 0.0, 0, 0.17, WOOD, OLD, skip="")
for s in (1, -1):
    M.face([C.at(0, 0.66, 0.13), C.at(s * 0.17, 0.66, 0.13), C.at(0, 0.80, 0.13)][::s], WOOD, WOOD_, lines=False)
    M.face([C.at(0, 0.80, 0.13), C.at(s * 0.17, 0.66, 0.13), C.at(s * 0.17, 0.66, 0), C.at(0, 0.80, 0)][::s], WOOD, OLD, lines=False)
face(C, 0, 0.43, 0.133, 0.125, 0)
M.rect(C, -0.11, 0.11, 0.035, 0.265, 0.133, BLACK, INK, lines=False)
# tools on nails
tube_(M, [BACK.at(-0.60, 2.35, 0.05), BACK.at(-0.60, 2.05, 0.05)], 0.008, 6, PLAIN, IRON_)
T = BACK.moved(2.46, 1.62, 0.03)
nail = lambda u, v: M.bar(BACK.at(u, v, 0), BACK.at(u, v, 0.06), 0.012, PLAIN, IRON_)
for u, l, sp in ((2.40, 0.32, 0.055), (2.56, 0.26, 0.03)):  # compasses, tongs
    nail(u, 1.64)
    for s in (1, -1):
        tube_(M, smooth([BACK.at(u, 1.64, 0.03), BACK.at(u + s * sp * 0.7, 1.64 - l * 0.45, 0.03), BACK.at(u + s * sp, 1.64 - l, 0.03)], 2), [0.012, 0.011, 0.010, 0.007, 0.004], 7, CHROME, STEEL)
    M.disc(BACK.at(u, 1.635, 0.046), BACK.w, 0.018, 10, CHROME, STEEL)
nail(2.78, 1.62)
M.bar(BACK.at(2.78, 1.24, 0.035), BACK.at(2.78, 1.62, 0.035), 0.026, WOOD, WOOD_, ends=True)
M.box(BACK, 2.70, 2.86, 1.585, 1.645, 0.01, 0.06, PLAIN, IRON_, skip="")
nail(3.02, 1.64)
for s in (1, -1):  # pliers
    tube_(M, smooth([BACK.at(3.02 + s * 0.02, 1.64, 0.03), BACK.at(3.02 - s * 0.012, 1.55, 0.03), BACK.at(3.02 - s * 0.075, 1.44, 0.03), BACK.at(3.02 - s * 0.055, 1.30, 0.03)], 2), [0.006, 0.011, 0.013, 0.013, 0.014, 0.013, 0.010], 7, PLAIN, (0.45, 0.09, 0.07))
nail(3.22, 1.66)
tube_(M, [BACK.at(3.22, 1.66, 0.03), BACK.at(3.22, 1.28, 0.03)], [0.012, 0.012], 7, CHROME, STEEL)
M.lathe(BACK.at(3.22, 1.26, 0.022), [[0.034, 0], [0.034, 0.018], [0.018, 0.018]], 12, CHROME, STEEL, up=BACK.w, lines=False)
# pipes along the wall and up the corner, a hook on a chain
for y, r in ((2.42, 0.045), (2.28, 0.03)):
    tube([(4.32, y, 3.1), (4.32, y, -4.5)], r, 9, PLAIN, (0.26, 0.24, 0.24))
tube([(4.30, 0, -0.6), (4.30, 2.42, -0.6)], 0.045, 9, PLAIN, (0.26, 0.24, 0.24))
tube([(-0.35, HIGH - 0.26, 2.2), (-0.35, 2.30, 2.2)], 0.007, 5)
tube(smooth([(-0.35, 2.30, 2.2), (-0.35, 2.20, 2.2), (-0.40, 2.12, 2.2), (-0.46, 2.16, 2.2), (-0.45, 2.22, 2.2)], 3), 0.010, 6)

# ================================================================ what stands about
crate = lambda x, z, w, h_, d, t, c=WOOD_: (box((x, 0, z), (w, h_, d), c, WOOD, t, skip="b"))
crate(-0.95, 2.74, 0.21, 0.17, 0.20, 0.10, (0.40, 0.30, 0.21))
crate(-2.35, 2.66, 0.26, 0.19, 0.22, -0.14, (0.36, 0.25, 0.17))
for x, z, t, wide in ((-0.95, 2.74 - 0.205, 0.10, 0.10), (-2.35, 2.66 - 0.225, -0.14, 0.11)):  # their hand holes
    g = Frame((x, 0.22, z), (-1, 0, 0), (0, 0, -1)).turned(-t)
    M.rect(g, -wide / 2, wide / 2, 0, 0.035, 0.012, BLACK, INK, lines=False)
crate(-3.68, -0.62, 0.32, 0.30, 0.28, 0.16)  # full of stakes, in the foreground on the right
M.disc((-3.68, 0.606, -0.62), (0, 1, 0), 0.24, 4, BLACK, INK)
for k in range(9):
    a = np.array([-3.68 + rng.uniform(-0.18, 0.18), 0.45, -0.62 + rng.uniform(-0.15, 0.15)])
    d = np.array([rng.uniform(-0.45, 0.45), 1.0, rng.uniform(-0.4, 0.4)])
    d /= np.linalg.norm(d)
    l = rng.uniform(0.32, 0.55)
    tube_(M, [a, a + d * l * 0.8, a + d * l], [0.022, 0.020, 0.003], 7, WOOD, (0.55, 0.40, 0.25))
crate(3.75, 2.70, 0.40, 0.42, 0.34, 0.1, OLD)
crate(3.80, 2.66, 0.28, 0.20, 0.25, -0.2)
for k in range(1):
    box((3.76, 0.84, 2.70), (0.28, 0.16, 0.24), WOOD_, WOOD, -0.2, skip="b")
for x, z in ((3.95, -2.2), (3.88, -3.0)):  # barrels
    M.lathe((x, 0, z), [[0.25, 0], [0.30, 0.22], [0.315, 0.42], [0.30, 0.62], [0.25, 0.84], [0.235, 0.84], [0.235, 0.80], [0, 0.80]], 16, WOOD, (0.33, 0.23, 0.16), lines=False, smooth=True, kinds=[WOOD] * 7)
    for y, r in ((0.12, 0.284), (0.30, 0.312), (0.56, 0.312), (0.74, 0.282)):
        M.lathe((x, y, z), [[r, 0], [r, 0.035]], 16, PLAIN, IRON_, lines=False, smooth=True)
# a cot with a blanket and his bag, on the right by the door; a stool; a jerrycan
K = Frame((-3.45, 0, -3.1), (1, 0, 0), (0, 0, 1))
M.box(K, -0.42, 0.42, 0.34, 0.46, -0.95, 0.95, AWNING, (0.26, 0.27, 0.30), skip="b")
M.box(K, -0.36, 0.36, 0.46, 0.57, -0.93, -0.55, PLAIN, (0.52, 0.49, 0.45), skip="b", taper=0.03)
for u in (-0.38, 0.38):
    for w in (-0.9, 0.9):
        M.bar(K.at(u, 0, w), K.at(u, 0.36, w), 0.05, WOOD, OLD)
M.lathe((-0.15, 0, 1.55), [[0.17, 0.46], [0.18, 0.48], [0.17, 0.50], [0, 0.50]], 14, WOOD, WOOD_, lines=False)
for k in range(3):
    a = 2.1 * k + 0.4
    tube([(-0.15 + np.cos(a) * 0.19, 0, 1.55 + np.sin(a) * 0.19), (-0.15 + np.cos(a) * 0.10, 0.47, 1.55 + np.sin(a) * 0.10)], 0.017, 7, WOOD, OLD)
box((3.35, 0, -1.55), (0.16, 0.22, 0.09), (0.34, 0.10, 0.08), PLAIN, 0.5, skip="b", taper=0.01)
tube([(3.28, 0.44, -1.51), (3.28, 0.50, -1.51), (3.42, 0.50, -1.59), (3.42, 0.44, -1.59)], 0.012, 6)
# the small lamp by the door
M.box(F, 0.36, 0.48, 2.16, 2.22, 0, 0.26, PLAIN, IRON_, skip="")
M.lathe((0.42, 2.02, -4.36), [[0.085, 0.0], [0.080, 0.06], [0.045, 0.12], [0.02, 0.15]], 16, PLAIN, IRON_, lines=False, smooth=True)
M.lathe((0.42, 1.99, -4.36), [[0.0, -0.02], [0.035, 0.0], [0.045, 0.03], [0.03, 0.07]], 12, BULB, (1.0, 0.86, 0.62), lines=False, smooth=True)
# the shade of the lamp's shop: a sign that came down here
G = Frame((4.38, 1.15, -1.9), (0, 0, 1), (-1, 0, 0))
M.box(G, -0.75, 0.75, 0, 0.50, 0, 0.05, WOOD, OLD, skip="")

# ================================================================ parts that move
lamp = Mesh()  # hangs from its own 0,0,0 (the ceiling), 0.78 m down to the bulb
tube_(lamp, [(0, 0, 0), (0, -0.52, 0)], 0.008, 6, PLAIN, INK)
lamp.lathe((0, -0.80, 0), [[0.265, 0.0], [0.262, 0.018], [0.225, 0.075], [0.150, 0.130], [0.075, 0.165], [0.050, 0.215], [0.040, 0.27], [0.012, 0.29]], 26, PAINT, (0.10, 0.10, 0.10), lines=False, smooth=True)
lamp.lathe((0, -0.80, 0), [[0.060, 0.150], [0.150, 0.118], [0.222, 0.066], [0.255, 0.010], [0.265, 0.0]], 26, BULB, (0.80, 0.66, 0.42), lines=False, smooth=True)
lamp.i = [i for k in range(0, len(lamp.i), 3) for i in lamp.i[k:k + 3]]
lamp.lathe((0, -0.80, 0), [[0.0, -0.022], [0.040, -0.005], [0.052, 0.030], [0.036, 0.075], [0.022, 0.12]], 14, BULB, (1.0, 0.94, 0.74), lines=False, smooth=True)
door = Mesh()  # slides away to the player's right; its 0 is the foot of its edge at D0
d = Frame((0, 0, 0), (1, 0, 0), (0, 0, 1))
for k in range(7):
    w = (D1 - D0 + 0.16) / 7
    door.box(d, -0.08 + k * w, -0.08 + (k + 1) * w - 0.004, 0.02, DH + 0.03, 0.10, 0.15, WOOD, tuple(np.array(OLD) * rng.uniform(0.9, 1.35)), skip="")
for v in (0.35, 1.2, 2.05):
    door.box(d, -0.08, D1 - D0 + 0.08, v, v + 0.12, 0.15, 0.175, PLAIN, IRON_, skip="")
door.box(d, 0.08, 0.13, 1.0, 1.3, 0.175, 0.22, PLAIN, STEEL, skip="")
bob = Mesh()  # hangs from its own 0,0,0
bob.bar((0, 0, 0), (0, -0.16, 0), 0.008, CHROME, (0.44, 0.33, 0.16))
bob.disc((0, -0.175, -0.004), (0, 0, -1), 0.032, 14, CHROME, (0.60, 0.44, 0.20))

parts = {"Room": M, "Lamp": lamp, "Door": door, "Bob": bob}
for k, m in parts.items():
    print(k, m.tris())
write_glb(sys.argv[1], parts)
