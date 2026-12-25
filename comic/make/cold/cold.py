"""Behind the staff door of The Lantern: the kitchen, the cold room where three of them sleep, and the lift down
(docs/COMIC.md), after the picture of the cold room.  cold.py OUT_DIR PLAN.gd
Metres. He walks along +Z, his left is +X; z = 0 is the cold room's side of the wall between it and the kitchen.
Writes cold.glb and scripts/cold_plan.gd: what is solid, and where things stand."""
import sys, os
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "street"))
from kit import *

OUT, PLAN = sys.argv[1], sys.argv[2]
TILE, STEEL, HOLLOW, TUBE, ICE, EXIT, GAP, CAGE, SHADE, BULB, CHINA, PLASTER, RUBBER, NOTE, REDLAMP, LINER, SHAFT, FLAME = range(40, 58)
STEEL_, DULL, PALE, DARK, INK = (0.36, 0.40, 0.45), (0.22, 0.25, 0.29), (0.60, 0.65, 0.68), (0.13, 0.15, 0.18), (0.03, 0.035, 0.045)
WHITE, SNOW, COPPER = (0.74, 0.76, 0.76), (0.86, 0.92, 0.96), (0.42, 0.26, 0.18)
rng = np.random.default_rng(7)

WALL = 0.3
KIT = (4.0, -11.3, -WALL, 3.2)  # half its width, from, to, how high
ROOM = (5.0, 0.0, 9.0, 3.4)
DOOR = (1.2, 1.6, 2.3)  # the cold room's: its middle, how wide, how high
LIFT = (1.2, 2.2, 9.0 + WALL, 11.5, 2.5)  # its middle, how wide, from, to, how high
BACK = (1.7, 1.1, 2.2)  # the staff door he came by
SWITCH = (-0.35, 1.35)  # x and height, on the wall beside the cold room's door
TABLE = (0.75, 0.90, -10.9, -1.5)  # those along the walls: how deep, how high, from, to
ISLAND = (0.5, 0.90, -6.7, -3.7)  # half its width, ...
COFFINS = [(1.10, 2.25), (2.72, 2.25), (4.34, 2.25), (5.96, 2.25), (7.66, 2.60)]  # z, how tall
FOOT = 0.16  # the step they stand on
DEEP = 0.62
LAMPS = [(1.9, 2.72, 1.6), (1.9, 2.72, 4.3), (1.9, 2.72, 7.0)]
STRIPS = [-9.2, -5.2, -1.5]  # the kitchen's tubes
BOX = (-0.55, 0.98, 8.80)  # the bandages, on their shelf beside the lift
AREA = (-4.6, 0.35, 8.3, 8.3)  # x, z, wide, deep: the ground of the fight
solid = []  # [layer, x, y, z, wide, high, deep]: 1 walls (they stop the camera), 2 things, 32 only people


def block(layer, x0, x1, y0, y1, z0, z1):
    solid.append([layer, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, abs(x1 - x0), y1 - y0, abs(z1 - z0)])


def thing(x0, x1, y1, z0, z1):
    """something as high as y1 that nobody gets up on"""
    block(2, x0, x1, 0, y1, z0, z1)
    block(32, x0, x1, 0, 5.0, z0, z1)


def wall(m, a, b, y0, y1, kind=TILE, col=PALE, lines=False):
    """An upright face from a to b (x, z), a at the left of whoever looks at it."""
    m.face([(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])], kind, col, lines=lines)


def flat(m, x0, x1, z0, z1, y, up=True, kind=PLAIN, col=DARK, lines=False):
    q = [(x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0)]
    m.face(q if up else q[::-1], kind, col, lines=lines)


def box(m, x0, x1, y0, y1, z0, z1, kind=STEEL, col=STEEL_, skip="b", top=None, lines=True):
    """skip: f front (towards +z), k back, l, r (as one looks at its front), t, b"""
    m.box(Frame((0, 0, 0), (1, 0, 0), (0, 0, 1)), x0, x1, y0, y1, z0, z1, kind, col, skip=skip, top=top, lines=lines)


def holed(m, x0, x1, z, y1, hole, look, **k):
    """a wall across, seen by who looks along `look` (1: towards +z), with a doorway in it: [middle, wide, high]"""
    a, b = hole[0] - hole[1] / 2, hole[0] + hole[1] / 2
    for u0, u1, v0, v1 in ((x0, a, 0, y1), (b, x1, 0, y1), (a, b, hole[2], y1)):
        p, q = ((u1, z), (u0, z)) if look > 0 else ((u0, z), (u1, z))
        wall(m, p, q, v0, v1, **k)


# ================================================================ the kitchen
kit = Mesh()
X, Z0, Z1, H = KIT
wall(kit, (X, Z0), (X, Z1), 0, H)
wall(kit, (-X, Z1), (-X, Z0), 0, H)
holed(kit, -X, X, Z0, H, BACK, -1)
holed(kit, -X, X, Z1, H, DOOR, 1)
flat(kit, -X, X, Z0, Z1, H, False, PLASTER, DARK)
# the staff door, shut behind him, and the green lamp over it
f = Frame((BACK[0], 0, Z0), (1, 0, 0), (0, 0, 1))
kit.box(f, -BACK[1] / 2, BACK[1] / 2, 0, BACK[2], -0.05, 0.0, PLAIN, DULL)
kit.box(f, -0.22, 0.22, 1.40, 1.78, 0.0, 0.02, HOLLOW, INK)
kit.box(f, -0.50, 0.50, 0.98, 1.04, 0.0, 0.07, STEEL, STEEL_)
for u0, u1, v0, v1 in ((-.67, -.55, 0, 2.32), (.55, .67, 0, 2.32), (-.67, .67, 2.2, 2.32)):
    kit.box(f, u0, u1, v0, v1, 0, 0.05, STEEL, DULL)
kit.box(f, -0.30, 0.30, 2.42, 2.62, 0, 0.09, EXIT, (0.10, 0.85, 0.42), lines=False)


def table(m, x0, x1, z0, z1, high, legs=True):
    box(m, x0, x1, high - 0.05, high, z0, z1, STEEL, STEEL_, skip="")
    box(m, x0 + 0.05, x1 - 0.05, 0.22, 0.25, z0 + 0.05, z1 - 0.05, STEEL, DULL, skip="b")
    n = max(2, int(round((z1 - z0) / 1.55)) + 1)
    for k in range(n):
        for x in (x0 + 0.06, x1 - 0.06):
            z = z0 + 0.06 + (z1 - z0 - 0.12) * k / (n - 1)
            m.bar((x, 0, z), (x, high - 0.05, z), 0.045, STEEL, STEEL_)


def pot(m, x, y, z, r, h, col=STEEL_, lid=False):
    m.lathe((x, y, z), [[0.0, 0.002], [r * 0.96, 0.0], [r, 0.02], [r, h], [r * 0.93, h], [r * 0.90, h * 0.55], [0, h * 0.55]] if not lid else
            [[r * 0.96, 0.0], [r, 0.02], [r, h], [r * 1.04, h + 0.01], [r * 0.6, h + 0.05], [0.03, h + 0.06], [0.03, h + 0.10], [0, h + 0.10]], 12, STEEL, col, kinds=None if lid else [STEEL] * 4 + [HOLLOW] * 2, smooth=True)
    for s in (-1, 1):
        m.bar((x + s * r, y + h * 0.72, z - 0.05), (x + s * (r + 0.05), y + h * 0.72, z), 0.018, STEEL, col)
        m.bar((x + s * (r + 0.05), y + h * 0.72, z), (x + s * r, y + h * 0.72, z + 0.05), 0.018, STEEL, col)


def plates(m, x, y, z, n, r=0.135):
    rings = [[r * 0.55, 0.0]]
    for k in range(n):
        rings += [[r, 0.018 + 0.026 * k], [r * 0.985, 0.028 + 0.026 * k]]
    m.lathe((x, y, z), rings + [[r * 0.6, 0.026 * n], [0, 0.026 * n]], 12, CHINA, WHITE, lines=True, smooth=True)


def tray(m, x, y, z, w, d, h=0.16):
    f = Frame((x, y, z), (1, 0, 0), (0, 0, 1))
    m.box(f, -w / 2, w / 2, 0, h, -d / 2, d / 2, STEEL, DULL, skip="b", top=HOLLOW)
    m.box(f, -w / 2 - .02, w / 2 + .02, h - .015, h, -d / 2 - .02, -d / 2 + .02, STEEL, STEEL_, skip="b")
    m.box(f, -w / 2 - .02, w / 2 + .02, h - .015, h, d / 2 - .02, d / 2 + .02, STEEL, STEEL_, skip="b")


D, TH, T0, T1 = TABLE
for s in (-1, 1):
    x0, x1 = sorted((s * X, s * (X - D)))
    table(kit, x0, x1, T0, T1, TH)
    thing(x0, x1, TH, T0, T1)
    for y in (1.55, 1.98):  # shelves
        a, b = sorted((s * X, s * (X - 0.34)))
        box(kit, a, b, y, y + 0.03, T0 + 0.3, T1 - 1.9, STEEL, STEEL_, skip="")
        z = T0 + 0.55
        while z < T1 - 2.2:
            what = rng.integers(4)
            if what == 0:
                pot(kit, s * (X - 0.18), y + 0.03, z, 0.13, rng.uniform(.15, .26))
            elif what == 1:
                plates(kit, s * (X - 0.18), y + 0.03, z, int(rng.integers(3, 9)))
            elif what == 2:
                tray(kit, s * (X - 0.18), y + 0.03, z, 0.26, 0.36)
            z += rng.uniform(0.38, 0.62)
    z = T0 + 0.5
    while z < T1 - 0.4:  # and on the tables
        what = rng.integers(5)
        x = s * (X - 0.36)
        if what == 0:
            pot(kit, x, TH, z, rng.uniform(.17, .23), rng.uniform(.22, .36), lid=rng.random() < .5)
        elif what == 1:
            plates(kit, x, TH, z, int(rng.integers(6, 14)))
        elif what in (2, 3):
            tray(kit, x, TH, z, 0.46, 0.34)
        z += rng.uniform(0.55, 0.95)
# a rail with ladles and pans along the right wall, over the tables' far end
for s, z0, z1 in ((-1, -3.2, -1.7), (1, -3.2, -1.7)):
    x = s * (X - 0.07)
    kit.bar((x, 1.95, z0), (x, 1.95, z1), 0.025, STEEL, STEEL_)
    for k in range(5):
        z, long = z0 + 0.15 + k * 0.3, rng.uniform(.30, .46)
        kit.bar((x - s * .02, 1.95, z), (x - s * .02, 1.95 - long, z), 0.018, STEEL, STEEL_)
        kit.lathe((x - s * .03, 1.95 - long - .05, z), [[0, -.04], [.05, -.03], [.065, .02], [.055, .02], [0, -.01]], 8, STEEL, STEEL_, smooth=True)
# the island, its hood, what hangs from it
w, _, a, b = ISLAND
box(kit, -w, w, 0.10, TH, a, b, STEEL, DULL, skip="b")
box(kit, -w - .03, w + .03, TH - .04, TH + .01, a - .03, b + .03, STEEL, STEEL_, skip="")
box(kit, -w + .06, w - .06, 0.0, 0.10, a + .06, b - .06, PLAIN, INK, skip="bt")
thing(-w, w, TH, a, b)
for s in (-1, 1):
    for k in range(4):  # its doors
        z0 = a + 0.04 + k * (b - a - .04) / 4
        z1 = z0 + (b - a) / 4 - .05
        g = Frame((s * w, 0, z0 if s < 0 else z1), (0, 0, 1 if s < 0 else -1), (s, 0, 0))
        kit.box(g, 0, z1 - z0, 0.16, 0.80, 0, 0.018, STEEL, STEEL_)
        kit.bar(g.at(0.12, 0.70, 0.05), g.at(z1 - z0 - .12, 0.70, 0.05), 0.02, STEEL, PALE)
for k in range(4):  # rings of the range, two pots on them
    for x in (-.24, .24):
        kit.disc((x, TH + .016, a + 0.45 + k * .52), (0, 1, 0), 0.17, 12, HOLLOW, INK)
pot(kit, -.24, TH + .02, a + .45, .19, .30, COPPER, True)
pot(kit, .24, TH + .02, a + .97, .16, .20)
pot(kit, -.22, TH + .02, a + 2.01, .21, .36)
plates(kit, .20, TH + .01, b - .35, 11)
tray(kit, -.18, TH + .01, b - .38, .44, .32)
hood = [(-.62, 2.12), (.62, 2.12)]
kit.face([(.62, 2.12, a - .1), (-.62, 2.12, a - .1), (-.25, H, a + .7), (.25, H, a + .7)], STEEL, STEEL_)
kit.face([(-.62, 2.12, b + .1), (.62, 2.12, b + .1), (.25, H, b - .7), (-.25, H, b - .7)], STEEL, STEEL_)
kit.face([(-.62, 2.12, a - .1), (-.62, 2.12, b + .1), (-.25, H, b - .7), (-.25, H, a + .7)], STEEL, STEEL_)
kit.face([(.62, 2.12, b + .1), (.62, 2.12, a - .1), (.25, H, a + .7), (.25, H, b - .7)], STEEL, STEEL_)
flat(kit, -.62, .62, a - .1, b + .1, 2.12, False, HOLLOW, INK)
for x in (-.46, .46):
    kit.bar((x, 2.06, a), (x, 2.06, b), .022, STEEL, STEEL_)
    for k in range(5):
        z, r = a + .35 + k * .57 + rng.uniform(-.1, .1), rng.uniform(.09, .15)
        kit.bar((x, 2.06, z), (x, 2.00, z), .016, STEEL, DULL)
        kit.bar((x, 2.00, z), (x, 1.90, z), .022, STEEL, DULL)
        kit.lathe((x, 1.88 - r, z - .02), [[0, 0], [r * .9, 0], [r, .05]], 12, STEEL, COPPER if k % 3 == 1 else DULL, up=(0, 0, 1), smooth=True)
        kit.lathe((x, 1.88 - r, z - .02), [[r, .05], [r * .85, .012], [0, .012]], 12, HOLLOW, INK, up=(0, 0, 1), smooth=True)
for z in STRIPS:  # tubes under the ceiling
    if z == STRIPS[1]:
        for s in (-1, 1):
            box(kit, s * 1.9 - .09, s * 1.9 + .09, H - .10, H - .02, z - .75, z + .75, TUBE, (1, 1, 1), skip="t", lines=False)
    else:
        box(kit, -.75, .75, H - .10, H - .02, z - .09, z + .09, TUBE, (1, 1, 1), skip="t", lines=False)
# the round of the cold room's door on this side: a steel wall with bolts, and the rail it slides on
g = Frame((0, 0, Z1), (-1, 0, 0), (0, 0, -1))  # (as one looks at it from the kitchen)
da, db = DOOR[0] - DOOR[1] / 2, DOOR[0] + DOOR[1] / 2
for u0, u1, v0, v1 in ((-da, -da + .14, 0, DOOR[2] + .14), (-db - .14, -db, 0, DOOR[2] + .14), (-db, -da, DOOR[2], DOOR[2] + .14)):
    kit.box(g, u0, u1, v0, v1, 0, .06, STEEL, STEEL_, skip="k")
kit.box(g, -db - DOOR[1] - .05, -da + .1, DOOR[2] + .17, DOOR[2] + .25, 0, .09, STEEL, DULL, skip="k")
for k in range(6):
    for u in (-da + .07, -db - .07):
        kit.box(g, u - .018, u + .018, .25 + .38 * k - .018, .25 + .38 * k + .018, .06, .075, STEEL, PALE, skip="kb")
# the switch: its box, and a sign over it
kit.box(g, -SWITCH[0] - .16, -SWITCH[0] + .16, SWITCH[1] - .24, SWITCH[1] + .24, 0, .10, STEEL, (0.42, 0.34, 0.14), skip="k")
kit.box(g, -SWITCH[0] - .11, -SWITCH[0] + .11, SWITCH[1] - .19, SWITCH[1] + .19, .10, .115, PLAIN, INK, skip="k")
kit.lathe((SWITCH[0] + .12, SWITCH[1] + .24, Z1 - .06), [[.045, 0], [.045, .03], [.034, .06], [0, .075]], 10, REDLAMP, (1, .1, .06), smooth=True)  # the little lamp that burns when all others are out
kit.bar((SWITCH[0], SWITCH[1] + .24, Z1 - .05), (SWITCH[0], H, Z1 - .05), .05, STEEL, DULL)

block(1, X, X + 1, 0, H, Z0 - 1, Z1)
block(1, -X - 1, -X, 0, H, Z0 - 1, Z1)
block(1, -X, X, 0, H, Z0 - 1, Z0)
block(1, -X, X, H, H + 1, Z0, Z1)
for x0, x1, y0, y1 in ((-ROOM[0], da, 0, ROOM[3]), (db, ROOM[0], 0, ROOM[3]), (da, db, DOOR[2], ROOM[3])):
    block(1, x0, x1, y0, y1, Z1, 0)

# ================================================================ the cold room
room = Mesh()
X, Z0, Z1, H = ROOM
wall(room, (X, 0), (X, Z1), 0, H)
wall(room, (-X, Z1), (-X, 0), 0, H)
holed(room, -X, X, 0, H, DOOR, -1)
holed(room, -X, X, Z1, H, (LIFT[0], LIFT[1], LIFT[4]), 1)
flat(room, -X, X, 0, Z1, H, False, PLASTER, DARK)
for z in (0.02, 3.0, 5.6, 8.98):
    box(room, -X, X, H - .16, H, z - .07, z + .07, STEEL, DULL, skip="t")
room.bar((-X + .16, H - .32, 0), (-X + .16, H - .32, Z1), .11, STEEL, DULL)
room.bar((-X + .16, 0, 6.8), (-X + .16, H - .32, 6.8), .09, STEEL, DULL)
# the doorway through the wall, its steel frame, and ice on it
for x, y0 in ((da, 0), (db, 0)):
    q = [(x, 0, -WALL), (x, 0, 0), (x, DOOR[2], 0), (x, DOOR[2], -WALL)]
    room.face(q if x == db else q[::-1], STEEL, STEEL_)
flat(room, da, db, -WALL, 0, DOOR[2], False, STEEL, STEEL_)
g = Frame((0, 0, 0), (1, 0, 0), (0, 0, 1))
for u0, u1, v0, v1 in ((da - .16, da, 0, DOOR[2] + .16), (db, db + .16, 0, DOOR[2] + .16), (da, db, DOOR[2], DOOR[2] + .16)):
    room.box(g, u0, u1, v0, v1, 0, .07, STEEL, STEEL_, skip="k")


def icicles(m, p0, p1, out, n, long=.16):
    """what hangs from an edge, seen from its front"""
    p0, p1, out = np.array(p0, float), np.array(p1, float), np.array(out, float)
    along = p1 - p0
    side = along / np.linalg.norm(along)
    m.face([p0 + out * .035 + (0, -.03, 0), p1 + out * .035 + (0, -.03, 0), p1 + out * .02 + (0, .045, 0), p0 + out * .02 + (0, .045, 0)], ICE, SNOW, lines=False)
    m.face([p0 + out * .02 + (0, .045, 0), p1 + out * .02 + (0, .045, 0), p1 - out * .10 + (0, .03, 0), p0 - out * .10 + (0, .03, 0)], ICE, SNOW, lines=False)
    for k in range(n):
        c = p0 + along * (k + rng.uniform(.2, .8)) / n + out * .03
        w_, l_ = rng.uniform(.018, .035), long * rng.uniform(.35, 1.2)
        m.face([c - side * w_, c + (0, -l_, 0), c + side * w_], ICE, SNOW, lines=False)


icicles(room, (da - .1, DOOR[2] + .16, .07), (db + .1, DOOR[2] + .16, .07), (0, 0, 1), 11)

# the coffins: steel, six-sided, open, each on its step, leaning back a little on the left wall
LEAN = np.tan(np.radians(4.0))
place = []
for i, (z, tall) in enumerate(COFFINS):
    big = tall / 2.25
    out = [(-.33, 0), (.33, 0), (.56 * (1 + (big - 1) * .5), .70 * tall), (.33 * big, tall), (-.33 * big, tall), (-.56 * (1 + (big - 1) * .5), .70 * tall)]
    foot = X - .16 - LEAN * tall - DEEP  # its front at the floor; at its head it touches the wall
    P = lambda q, w: (foot + DEEP - w + LEAN * q[1], FOOT + q[1], z + q[0])  # w: out of the wall, from its back
    c = np.mean(out, 0)
    inn = [tuple(np.array(q) + (np.array(c) - q) / np.linalg.norm(np.array(c) - q) * .075) for q in out]
    n = len(out)
    for k in range(n):
        p, q, r, t = out[k], out[(k + 1) % n], inn[k], inn[(k + 1) % n]
        if k:
            room.face([P(p, DEEP), P(p, 0), P(q, 0), P(q, DEEP)], STEEL, DULL)  # outside
        room.face([P(r, .06), P(r, DEEP), P(t, DEEP), P(t, .06)], LINER, STEEL_)  # inside
        room.face([P(p, DEEP), P(q, DEEP), P(t, DEEP), P(r, DEEP)], STEEL, PALE)  # its rim
        for h in (.25, .75):  # rivets
            m_ = np.array(p) * (1 - h) + np.array(q) * h
            m_ = m_ + (np.array(c) - m_) / np.linalg.norm(np.array(c) - m_) * .037
            a_ = .011
            room.face([P(m_ + (-a_, -a_), DEEP + .004), P(m_ + (a_, -a_), DEEP + .004), P(m_ + (a_, a_), DEEP + .004), P(m_ + (-a_, a_), DEEP + .004)], PLAIN, INK, lines=False)
    for a_, b_, c_, d_ in ((0, 1, 2, 5), (5, 2, 3, 4)):
        room.face([P(inn[a_], .06), P(inn[b_], .06), P(inn[c_], .06), P(inn[d_], .06)], LINER, STEEL_, lines=False)
    for s in (-1, 1):  # a handle on each side, half way up and lower
        for v in (.62, 1.30):
            u = s * (.33 + (.23 * v / (.70 * tall)) + .035)
            room.bar(P((u, v), DEEP - .22), P((u, v + .26), DEEP - .22), .03, STEEL, PALE)
            for e in (0, .26):
                room.bar(P((u - s * .05, v + e), DEEP - .22), P((u, v + e), DEEP - .22), .025, STEEL, PALE)
    front = foot - .10
    box(room, front, X - .02, 0, FOOT, z - .48 * big, z + .48 * big, STEEL, DULL, skip="b", top=STEEL)
    e = foot + LEAN * tall
    icicles(room, (foot - .0 + LEAN * tall, FOOT + tall, z - .33 * big), (foot + LEAN * tall, FOOT + tall, z + .33 * big), (-1, 0, 0), 11, .34)
    for s in (-1, 1):  # and down its shoulders
        a_, b_ = P((s * .33 * big, tall), DEEP), P((s * .46 * big, tall * .87), DEEP)
        icicles(room, *((a_, b_) if s > 0 else (b_, a_)), (-1, 0, 0), 4, .20)
    for k in range(3):  # what fell from it
        u, d_ = rng.uniform(-.5, .5), rng.uniform(.03, .16)
        r = rng.uniform(.05, .13)
        room.disc((front - d_, .006, z + u), (0, 1, 0), r, 7, ICE, SNOW)
    place.append((foot + .30, z))
    block(2, foot - .06, X, 0, FOOT + tall, z - .56 * big, z + .56 * big)
    block(32, foot - .06, X, 0, 5.0, z - .56 * big, z + .56 * big)
# the shelf with the bandages, and the lift's call plate
box(room, BOX[0] - .24, BOX[0] + .24, BOX[1] - .13, BOX[1] - .10, Z1 - .34, Z1, STEEL, STEEL_, skip="f")
box(room, LIFT[0] - LIFT[1] / 2 - .42, LIFT[0] - LIFT[1] / 2 - .26, 1.10, 1.40, Z1 - .04, Z1, STEEL, STEEL_, skip="f")
la, lb = LIFT[0] - LIFT[1] / 2, LIFT[0] + LIFT[1] / 2
for u0, u1, v0, v1 in ((la - .14, la, 0, LIFT[4] + .14), (lb, lb + .14, 0, LIFT[4] + .14), (la, lb, LIFT[4], LIFT[4] + .14)):
    box(room, u0, u1, v0, v1, Z1 - .08, Z1, STEEL, STEEL_, skip="f")
for x in (la, lb):  # through the wall to it
    q = [(x, 0, Z1), (x, 0, Z1 + WALL), (x, LIFT[4], Z1 + WALL), (x, LIFT[4], Z1)]
    room.face(q if x == lb else q[::-1], STEEL, DULL)
flat(room, la, lb, Z1, Z1 + WALL, LIFT[4], False, STEEL, DULL)

block(1, X, X + 1, 0, H, 0, Z1)
block(1, -X - 1, -X, 0, H, 0, Z1)
block(1, -X, X, H, H + 1, -WALL, Z1)
block(1, -X, la, 0, H, Z1, Z1 + WALL)
block(1, lb, X, 0, H, Z1, Z1 + WALL)
block(1, la, lb, LIFT[4], H, Z1, Z1 + WALL)
block(1, la - 1, la, 0, H, Z1, LIFT[3] + 1)
block(1, lb, lb + 1, 0, H, Z1, LIFT[3] + 1)
block(1, la, lb, 0, H, LIFT[3], LIFT[3] + 1)

# ================================================================ the lift: its cage, from inside and from the room
lift = Mesh()
z0, z1, H = LIFT[2], LIFT[3], LIFT[4]
wall(lift, (lb, z0), (lb, z1), 0, 1.05, STEEL, DULL)
wall(lift, (la, z1), (la, z0), 0, 1.05, STEEL, DULL)
wall(lift, (lb, z1), (la, z1), 0, H, STEEL, DULL)
wall(lift, (lb, z0), (lb, z1), 1.05, H, CAGE, STEEL_)
wall(lift, (la, z1), (la, z0), 1.05, H, CAGE, STEEL_)
flat(lift, la, lb, z0, z1, H, False, PLASTER, DARK)
for x in (la + .03, lb - .03):
    lift.bar((x, 1.05, z0), (x, 1.05, z1), .06, STEEL, STEEL_)
box(lift, LIFT[0] - .35, LIFT[0] + .35, H - .07, H, (z0 + z1) / 2 - .10, (z0 + z1) / 2 + .10, TUBE, (1, 1, 1), skip="t", lines=False)
box(lift, la + .02, la + .10, 1.12, 1.52, z0 + .30, z0 + .46, STEEL, STEEL_, skip="l")

# ================================================================ what moves
door = Mesh()  # in its own space: its foot in the middle, the kitchen's side towards -z
f = Frame((0, 0, 0), (-1, 0, 0), (0, 0, -1))
door.box(f, -DOOR[1] / 2 - .05, DOOR[1] / 2 + .05, .02, DOOR[2] + .05, 0, .09, STEEL, STEEL_, skip="")
for v0, v1 in ((.14, .92), (1.02, 2.12)):
    door.box(f, -DOOR[1] / 2 + .10, DOOR[1] / 2 - .10, v0, v1, .09, .105, STEEL, DULL)
door.box(f, -.62, -.52, .85, 1.45, .09, .16, STEEL, PALE)
door.box(f, -DOOR[1] / 2 - .05, DOOR[1] / 2 + .05, .0, .02, .02, .07, GAP, (0.35, 0.72, 1.0), lines=False)
icicles(door, (DOOR[1] / 2 - .1, .92, -.11), (-DOOR[1] / 2 + .1, .92, -.11), (0, 0, -1), 7, .10)
gate = Mesh()  # one half of the lift's gate, from its own post at x 0 to the middle: it folds up to there
W = LIFT[1] / 2
for k in range(7):
    x = W * k / 6
    gate.bar((x, .03, 0), (x, H - .03, 0), .028, STEEL, STEEL_, lines=False)
for k in range(6):
    x0, x1 = W * k / 6, W * (k + 1) / 6
    for v in range(5):
        y0, y1 = .05 + v * (H - .1) / 5, .05 + (v + 1) * (H - .1) / 5
        gate.flat_bar((x0, y0, 0), (x1, y1, 0), (.018, -.004, 0), STEEL, DULL)
        gate.flat_bar((x1, y0, .006), (x0, y1, .006), (.018, .004, 0), STEEL, DULL)
gate.box(Frame((W, 0, 0), (1, 0, 0), (0, 0, 1)), -.05, 0, .9, 1.3, -.03, .03, STEEL, PALE, skip="")
lever = Mesh()  # the switch's handle, round its own pin
f = Frame((0, 0, 0), (-1, 0, 0), (0, 0, -1))
lever.box(f, -.022, .022, 0, .20, .0, .04, STEEL, PALE, skip="")
lever.box(f, -.075, .075, .18, .225, -.005, .05, PLAIN, (0.55, 0.05, 0.05), skip="")
lamp = Mesh()  # a lamp on its cord: its rim at y 0
lamp.lathe((0, 0, 0), [[.30, 0], [.27, .06], [.14, .14], [.06, .18], [.045, .26], [0, .27]], 14, SHADE, DARK, smooth=True)
lamp.disc((0, .035, 0), (0, -1, 0), .268, 14, BULB, (1, 1, 1))
lamp.bar((0, .26, 0), (0, ROOM[3] - LAMPS[0][1], 0), .018, PLAIN, INK)
floor = Mesh()
flat(floor, -KIT[0], KIT[0], KIT[1], -WALL, 0.0)
flat(floor, da, db, -WALL, 0, 0.0)
flat(floor, -ROOM[0], ROOM[0], 0, ROOM[2], 0.0)
below = Mesh()  # the lift's own floor, which goes down with him
flat(below, la, lb, ROOM[2], LIFT[3], 0.0)
# round the lift, seen through its wires as it goes down: the shaft (cold.gdshader lets it run past)
shaft = Mesh()
sa, sb, s0, s1 = la - .32, lb + .32, ROOM[2] + .01, LIFT[3] + .3
wall(shaft, (sb, s0), (sb, s1), -.4, LIFT[4] + .4, SHAFT, (0.40, 0.42, 0.44))
wall(shaft, (sa, s1), (sa, s0), -.4, LIFT[4] + .4, SHAFT, (0.40, 0.42, 0.44))
shaft.face([(sa, -.4, s0), (sb, -.4, s0), (sb, LIFT[4] + .4, s0), (sa, LIFT[4] + .4, s0)], SHAFT, (0.44, 0.46, 0.48))
radio = Mesh()  # his radio, in the left hand's space: its foot in the palm, its front towards +z
f = Frame((0, 0, 0), (1, 0, 0), (0, 0, 1))
radio.box(f, -.029, .029, -.06, .085, -.016, .016, STEEL, (0.52, 0.55, 0.58), skip="")
radio.box(f, -.022, .022, .015, .070, .018, .021, PLAIN, (0.03, 0.03, 0.035), skip="k")
for v in (.028, .042, .056):
    radio.box(f, -.018, .018, v - .003, v + .003, .021, .023, PLAIN, (0.24, 0.26, 0.28), skip="k", lines=False)
radio.bar((-.020, .085, 0), (-.020, .165, 0), .009, PLAIN, (0.03, 0.03, 0.035))
radio.box(f, .016, .023, .070, .077, .018, .022, REDLAMP, (1, .1, .06), skip="", lines=False)
candle = Mesh()
candle.lathe((0, 0, 0), [[.035, 0], [.032, .16], [0, .165]], 8, FLAME, (0.85, 0.60, 0.34), smooth=True)
candle.lathe((0, .175, 0), [[0, 0], [.022, .035], [.014, .08], [0, .13]], 8, FLAME, (1, 0.93, 0.66), smooth=True)
candle.disc((0, -.002, 0), (0, 1, 0), .42, 12, FLAME, (0.20, 0.085, 0.03))
candle.box(f, -.45, .45, -.10, -.004, -.45, .45, FLAME, (0.055, 0.024, 0.012), skip="t", lines=False)

meshes = {"Kitchen": kit, "Room": room, "Lift": lift, "Door": door, "Gate": gate, "Lever": lever, "Lamp": lamp, "Floor": floor,
          "Below": below, "Shaft": shaft, "Radio": radio, "Candle": candle}
write_glb(os.path.join(OUT, "cold.glb"), meshes)
for n, m in meshes.items():
    print("%-8s %6d triangles" % (n, m.tris()))
v3 = lambda q: "Vector3(%.2f, %.2f, %.2f)" % tuple(q)
with open(PLAN, "w") as f:
    f.write('''extends RefCounted
## Made by make/cold/cold.py: what is solid behind the staff door, and where things stand. Metres; z = 0 is the cold room's side
## of the wall between it and the kitchen, he walks along +Z and his left is +X.

## [layer, x, y, z, wide, high, deep]: 1 walls, which stop the camera too, 2 things, 32 only people
const SOLID := [
%s
]
const DOOR := %s # the middle of the cold room's door, in the kitchen's wall
const DOOR_WIDE := %.2f
const DOOR_HIGH := %.2f
const SWITCH := %s
const BACK := %s # the staff door
const COFFINS := [%s] # where one stands in each
const LAMPS := [%s] # their rims
const LIFT := %s # the middle of its floor
const GATE := %s # the middle of its gate
const GATE_WIDE := %.2f
const BOX := %s # the bandages
const AREA := Rect2(%.2f, %.2f, %.2f, %.2f) # x, z: the ground of the fight
''' % ("\n".join("\t[%d, %s]," % (s[0], ", ".join("%.3f" % q for q in s[1:])) for s in solid),
       v3((DOOR[0], 0, -WALL)), DOOR[1], DOOR[2], v3((SWITCH[0], SWITCH[1], -WALL - .115)), v3((BACK[0], 0, KIT[1])),
       ", ".join(v3((x, FOOT, z)) for x, z in place), ", ".join(v3(l) for l in LAMPS), v3((LIFT[0], 0, (LIFT[2] + LIFT[3]) / 2)),
       v3((LIFT[0], 0, LIFT[2] - .12)), LIFT[1], v3(BOX), *AREA))
