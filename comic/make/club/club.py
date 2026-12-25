"""The rooms of The Lantern: the hall behind its doors and the club itself (docs/COMIC.md), after the picture of the dance
floor. club.py OUT_DIR PLAN.gd
Metres. He walks along +Z, his left is +X, as on Merrow Street; z = 0 is the curtain. The hall lies before it, the room
behind: 24 wide, 26 long, the dance floor in its middle.
Writes club.glb and scripts/club_plan.gd: what is solid, and where people stand."""
import sys, os
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "street"))
from kit import *

OUT, PLAN = sys.argv[1], sys.argv[2]
CARPET, PANEL, DRAPE, BOTTLE, TILE, BRASS, BULB, MIRROR, PAGE = 24, 25, 26, 27, 28, 29, 30, 31, 32
DARK, WOOD_, WINE, INK = (0.17, 0.13, 0.14), (0.24, 0.13, 0.11), (0.46, 0.07, 0.09), (0.03, 0.025, 0.03)
STONE_, GOLD, COAT = (0.20, 0.17, 0.18), (0.62, 0.44, 0.20), (0.10, 0.09, 0.11)
rng = np.random.default_rng(12)

HALL_W, HALL_Z, HALL_H = 2.0, -14.3, 3.2  # half its width, where its doors stand, how high
WALL = 0.3  # between hall and room
ROOM_W, ROOM_Z, ROOM_H = 12.0, 26.0, 7.5
GATE_W, GATE_H = 1.2, 2.7  # half the curtain's width
FLOOR = (6.0, 6.0, 18.0)  # the dance floor: half its width, from, to
BAL, BAL_D, BAL_T = 3.8, 2.5, 0.3  # the balcony: its floor, how deep, how thick
STAGE = (4.5, 22.0, 1.2)  # half its width, its front, how high
BAR = (9.7, 10.4, 4.0, 16.0, 1.1)  # its front and back, from, to, how high
STAFF = (-6.6, 1.1, 2.2)  # the staff door: its middle, how wide, how high
TABLES = [(6.2, 5.8), (-6.2, 5.8), (6.2, 18.2), (-6.2, 18.2)]  # in the corners of the fight: a body can hit one
COATS = (-10.6, -6.6)  # from, to
DESK = (-5.2, -3.6)
COLUMNS = [(s * 9.6, z) for s in (-1, 1) for z in (2.0, 23.2)]
solid = []  # [layer, x, y, z, wide, high, deep]: 1 walls (they stop the camera), 2 things, 32 only people


def block(layer, x0, x1, y0, y1, z0, z1):
    solid.append([layer, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, abs(x1 - x0), y1 - y0, abs(z1 - z0)])


def wall(m, a, b, y0, y1, kind=PANEL, col=DARK, lines=False):
    """An upright face from a to b (x, z), a at the left of whoever looks at it."""
    m.face([(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])], kind, col, lines=lines)


def flat(m, x0, x1, z0, z1, y, up=True, kind=PLAIN, col=DARK, lines=False):
    q = [(x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0)]
    m.face(q if up else q[::-1], kind, col, lines=lines)


def box(m, x0, x1, y0, y1, z0, z1, kind=PLAIN, col=DARK, skip="b", top=None, lines=True):
    """skip: f front (towards +z), k back, l, r (as one looks at its front), t, b"""
    m.box(Frame((0, 0, 0), (1, 0, 0), (0, 0, 1)), x0, x1, y0, y1, z0, z1, kind, col, skip=skip, top=top, lines=lines)


# ================================================================ the hall
hall = Mesh()
E = -WALL
flat(hall, -HALL_W, HALL_W, HALL_Z, E, 0.0, True, CARPET, WINE)
flat(hall, -HALL_W, HALL_W, HALL_Z, E, HALL_H, False, PLAIN, tuple(np.array(DARK) * 0.6))
wall(hall, (HALL_W, HALL_Z), (HALL_W, E), 0, HALL_H)
wall(hall, (-HALL_W, E), (-HALL_W, HALL_Z), 0, HALL_H)
wall(hall, (-HALL_W, HALL_Z), (HALL_W, HALL_Z), 0, HALL_H)
wall(hall, (HALL_W, E), (GATE_W, E), 0, HALL_H)
wall(hall, (-GATE_W, E), (-HALL_W, E), 0, HALL_H)
wall(hall, (GATE_W, E), (-GATE_W, E), GATE_H, HALL_H)
for s in (-1, 1):  # the way through the wall
    q = [(s * GATE_W, 0, E), (s * GATE_W, 0, 0), (s * GATE_W, GATE_H, 0), (s * GATE_W, GATE_H, E)]
    hall.face(q if s < 0 else q[::-1], PLAIN, WOOD_)
flat(hall, -GATE_W, GATE_W, E, 0, GATE_H, False, PLAIN, WOOD_)
flat(hall, -GATE_W, GATE_W, E, 0, 0.0, True, CARPET, WINE)
f = Frame((0, 0, HALL_Z), (1, 0, 0), (0, 0, 1))  # the doors he came in by, shut behind him
for u0, u1 in ((-1.03, -0.01), (0.01, 1.03)):
    hall.box(f, u0, u1, 0, 2.6, 0, 0.05, WOOD, WOOD_)
    hall.box(f, u0 + 0.14, u1 - 0.14, 0.25, 1.05, 0.05, 0.08, WOOD, WOOD_)
    hall.box(f, u0 + 0.14, u1 - 0.14, 1.25, 2.4, 0.05, 0.08, WOOD, WOOD_)
hall.box(f, -1.2, -1.03, 0, 2.75, 0, 0.10, PLAIN, WOOD_)
hall.box(f, 1.03, 1.2, 0, 2.75, 0, 0.10, PLAIN, WOOD_)
hall.box(f, -1.2, 1.2, 2.6, 2.75, 0, 0.10, PLAIN, WOOD_)
for s in (-1, 1):  # wainscot, rail and skirting
    w = Frame((s * HALL_W, 0, HALL_Z if s > 0 else E), (0, 0, s), (-s, 0, 0))
    long = E - HALL_Z
    hall.box(w, 0, long, 0, 0.16, 0, 0.03, PLAIN, WOOD_, skip="kblr")
    hall.box(w, 0, long, 1.05, 1.13, 0, 0.05, PLAIN, WOOD_, skip="klr")
    n = 10
    for k in range(n):
        u = long * k / n
        hall.box(w, u + 0.16, u + long / n - 0.16, 0.28, 0.93, 0, 0.02, PLAIN, WOOD_)
for x, z in ((HALL_W, -12.3), (-HALL_W, -8.6), (HALL_W, -3.6)):  # three lamps
    s = np.sign(x)
    w = Frame((x, 1.95, z), (0, 0, s), (-s, 0, 0))
    hall.box(w, -0.05, 0.05, -0.16, 0.10, 0, 0.05, BRASS, GOLD)
    hall.lathe(w.at(0, 0.0, 0.14), [[0.05, 0.0], [0.10, 0.16], [0.075, 0.24]], 8, BULB, (1.0, 0.55, 0.30), lines=False)
hall.bar((HALL_W - 0.24, 1.78, COATS[0]), (HALL_W - 0.24, 1.78, COATS[1]), 0.035, BRASS, GOLD)
for k in range(12):  # twelve coats on their hooks
    z = COATS[0] + 0.2 + (COATS[1] - COATS[0] - 0.4) * k / 11
    x = HALL_W - 0.24
    c = tuple(np.array(COAT) * rng.uniform(0.7, 1.7) * np.array([1.2, 1.0, 1.0]))
    a, h = rng.uniform(-0.25, 0.25), rng.uniform(0.62, 0.85)
    w = Frame((x, h, z), (np.cos(a), 0, np.sin(a)), (-np.sin(a), 0, np.cos(a)))
    top = 1.70 - h
    hall.face([w.at(-.24, 0, .07), w.at(.24, 0, .07), w.at(.19, top - .16, .05), w.at(-.19, top - .16, .05)], DRAPE, c)
    hall.face([w.at(.24, 0, -.07), w.at(-.24, 0, -.07), w.at(-.19, top - .16, -.05), w.at(.19, top - .16, -.05)], DRAPE, c)
    hall.face([w.at(-.24, 0, -.07), w.at(-.24, 0, .07), w.at(-.19, top - .16, .05), w.at(-.19, top - .16, -.05)], DRAPE, c)
    for o in (1, -1):
        q = [w.at(-.19, top - .16, .05 * o), w.at(.19, top - .16, .05 * o), w.at(.05, top, 0), w.at(-.05, top, 0)]
        hall.face(q if o > 0 else [q[1], q[0], q[3], q[2]], DRAPE, c)
box(hall, -HALL_W, -HALL_W + 0.58, 0, 1.0, DESK[0], DESK[1], WOOD, WOOD_)
box(hall, -HALL_W, -HALL_W + 0.64, 1.0, 1.05, DESK[0] - 0.05, DESK[1] + 0.05, WOOD, WOOD_)
mid = (DESK[0] + DESK[1]) / 2
for s in (-1, 1):  # the guest book, open
    flat(hall, -HALL_W + 0.10, -HALL_W + 0.50, *sorted((mid, mid + s * 0.29)), 1.085, True, PAGE, (0.86, 0.80, 0.68))
box(hall, -HALL_W + 0.08, -HALL_W + 0.52, 1.05, 1.08, mid - 0.31, mid + 0.31, PLAIN, INK)

block(1, HALL_W, HALL_W + 3, 0, HALL_H, HALL_Z - 1, 0)
block(1, -HALL_W - 3, -HALL_W, 0, HALL_H, HALL_Z - 1, 0)
block(1, -HALL_W, HALL_W, 0, HALL_H, HALL_Z - 3, HALL_Z)
block(1, -HALL_W, HALL_W, HALL_H, HALL_H + 1, HALL_Z, E)
block(1, GATE_W, ROOM_W, 0, ROOM_H, E, 0)
block(1, -ROOM_W, -GATE_W, 0, ROOM_H, E, 0)
block(1, -GATE_W, GATE_W, GATE_H, ROOM_H, E, 0)
block(2, HALL_W - 0.5, HALL_W, 0, 1.8, *COATS)
block(2, -HALL_W, -HALL_W + 0.6, 0, 1.05, *DESK)
block(32, -HALL_W, -HALL_W + 0.6, 0, 5.0, *DESK)

# ================================================================ the room
room = Mesh()
X, Z = ROOM_W, ROOM_Z
flat(room, -X, X, 0, FLOOR[1], 0.0, True, CARPET, STONE_)
flat(room, -X, X, FLOOR[2], Z, 0.0, True, CARPET, STONE_)
flat(room, FLOOR[0], X, FLOOR[1], FLOOR[2], 0.0, True, CARPET, STONE_)
flat(room, -X, -FLOOR[0], FLOOR[1], FLOOR[2], 0.0, True, CARPET, STONE_)
flat(room, -X, X, 0, Z, ROOM_H, False, PLAIN, tuple(np.array(DARK) * 0.5))
wall(room, (X, 0), (X, Z), 0, ROOM_H)
wall(room, (-X, Z), (-X, 0), 0, ROOM_H)
wall(room, (-X, 0), (-GATE_W, 0), 0, ROOM_H)
wall(room, (GATE_W, 0), (X, 0), 0, ROOM_H)
wall(room, (-GATE_W, 0), (GATE_W, 0), GATE_H, ROOM_H)
wall(room, (X, Z), (STAFF[0] + STAFF[1] / 2, Z), 0, ROOM_H)
wall(room, (STAFF[0] - STAFF[1] / 2, Z), (-X, Z), 0, ROOM_H)
wall(room, (STAFF[0] + STAFF[1] / 2, Z), (STAFF[0] - STAFF[1] / 2, Z), STAFF[2], ROOM_H)
# the balcony: left, right, and the left half of the far wall
inner = X - BAL_D
over = Z - BAL_D  # where the far one's edge is
under = BAL - BAL_T
for s in (-1, 1):
    end = over if s > 0 else Z
    flat(room, *sorted((s * inner, s * X)), 0, Z, under, False, PLAIN, STONE_)
    flat(room, *sorted((s * inner, s * X)), 0, Z, BAL, True, PLAIN, STONE_)
    a, b = (s * inner, 0), (s * inner, end)
    wall(room, *((a, b) if s > 0 else (b, a)), under - 0.12, BAL + 0.10, PLAIN, WOOD_, True)
flat(room, STAGE[0] + 0.6, inner, over, Z, under, False, PLAIN, STONE_)
flat(room, STAGE[0] + 0.6, inner, over, Z, BAL, True, PLAIN, STONE_)
wall(room, (inner, over), (STAGE[0] + 0.6, over), under - 0.12, BAL + 0.10, PLAIN, WOOD_, True)
wall(room, (STAGE[0] + 0.6, over), (STAGE[0] + 0.6, Z), under - 0.12, BAL + 0.10, PLAIN, WOOD_, True)


def rail(a, b):
    a, b = np.array(a, float), np.array(b, float)
    n = max(1, int(round(np.linalg.norm(b - a) / 0.42)))
    y = np.array([0, 1.0, 0])
    room.bar(a + y * 1.0, b + y * 1.0, 0.07, BRASS, GOLD)
    room.bar(a + y * 0.16, b + y * 0.16, 0.035, BRASS, GOLD)
    side = np.cross((b - a) / np.linalg.norm(b - a), y) * 0
    for k in range(n + 1):
        p = a + (b - a) * k / n
        room.bar(p + y * 0.1, p + y * 1.0, 0.028 if k % 4 else 0.05, BRASS, GOLD)


rail((inner + 0.05, BAL, 0), (inner + 0.05, BAL, over))
rail((-inner - 0.05, BAL, 0), (-inner - 0.05, BAL, Z))
rail((STAGE[0] + 0.65, BAL, over + 0.05), (inner, BAL, over + 0.05))
for x, z in COLUMNS:
    box(room, x - 0.17, x + 0.17, 0, under, z - 0.17, z + 0.17, PLAIN, WOOD_, skip="bt")
    box(room, x - 0.24, x + 0.24, 0, 0.5, z - 0.24, z + 0.24, PLAIN, WOOD_)
    box(room, x - 0.24, x + 0.24, under - 0.3, under, z - 0.24, z + 0.24, PLAIN, WOOD_)
    block(2, x - 0.24, x + 0.24, 0, under, z - 0.24, z + 0.24)
# the bar along the left wall, under the balcony
x0, x1, z0, z1, h = BAR
box(room, x0 + 0.06, x1, 0, h - 0.06, z0, z1, PLAIN, WOOD_)
box(room, x0, x1 + 0.05, h - 0.06, h, z0 - 0.05, z1 + 0.05, PLAIN, GOLD)
w = Frame((x0 + 0.06, 0, z0), (0, 0, 1), (-1, 0, 0))
for k in range(10):
    room.box(w, 1.2 * k + 0.12, 1.2 * k + 1.08, 0.16, h - 0.2, 0, 0.02, PLAIN, WOOD_)
for y in (1.15, 1.62, 2.09):
    box(room, X - 0.32, X, y - 0.03, y, z0 + 0.3, z1 - 0.3, WOOD, WOOD_, skip="")
    z = z0 + 0.45
    while z < z1 - 0.45:
        r, t = rng.uniform(0.032, 0.05), rng.uniform(0.20, 0.32)
        c = [(0.30, 0.10, 0.08), (0.12, 0.22, 0.16), (0.42, 0.24, 0.10), (0.20, 0.10, 0.14)][rng.integers(4)]
        if rng.uniform() < 0.86:
            box(room, X - 0.18 - r, X - 0.18 + r, y, y + t * 0.68, z - r, z + r, BOTTLE, c, skip="br", lines=False)
            box(room, X - 0.18 - r * .4, X - 0.18 + r * .4, y + t * 0.68, y + t, z - r * .4, z + r * .4, BOTTLE, c, skip="br", lines=False)
        z += rng.uniform(0.13, 0.21)
block(1, x0, x1, 0, h, z0, z1)
block(32, x0, X, 0, 5.0, z0, z1)
# the stage
sx, sz, sh = STAGE
box(room, -sx, sx, 0, sh, sz, Z, WOOD, WOOD_, skip="bf")
for k in range(9):
    f = Frame((0, 0, sz), (-1, 0, 0), (0, 0, -1))
    room.box(f, -sx + k + 0.08, -sx + k + 0.92, 0.14, sh - 0.14, 0, 0.02, PLAIN, WOOD_)
folds = 26
for k in range(folds):  # its curtain, behind her
    a, b = -sx + 2 * sx * k / folds, -sx + 2 * sx * (k + 1) / folds
    m_ = (a + b) / 2
    wall(room, (b, Z - 0.35), (m_, Z - 0.60), sh, 6.6, DRAPE, WINE)
    wall(room, (m_, Z - 0.60), (a, Z - 0.35), sh, 6.6, DRAPE, tuple(np.array(WINE) * 0.8))
for s in (-1, 1):  # the drapes at its sides, and one across the top
    for k in range(5):
        a, b = sx + 0.5 - k * 0.24, sx + 0.5 - (k + 1) * 0.24
        z_ = sz + 0.35 + 0.16 * (k % 2)
        q = [(s * a, z_), (s * b, sz + 0.35 + 0.16 * ((k + 1) % 2))]
        wall(room, *(q if s > 0 else q[::-1]), 0.0, 6.6, DRAPE, tuple(np.array(WINE) * (1.0 - 0.2 * (k % 2))))
for k in range(16):
    a, b = sx + 0.5 - 10.0 * k / 16, sx + 0.5 - 10.0 * (k + 1) / 16
    low = lambda x: 5.75 + 0.5 * abs(np.cos(np.pi * (x + sx + 0.5) / 10.0 * 4))
    room.face([(b, low(b), sz + 0.3), (a, low(a), sz + 0.3), (a, 7.0, sz + 0.3), (b, 7.0, sz + 0.3)], DRAPE, WINE, lines=False)
block(1, -sx, sx, 0, sh, sz, Z)
block(32, -sx - 0.7, sx + 0.7, 0, 6.0, sz, Z)
for s in (-1, 1):  # two speakers beside it
    c = s * (sx + 0.15)
    box(room, c - 0.36, c + 0.36, 0.0, 1.5, sz - 0.55, sz - 0.02, PLAIN, INK)
    for y, r in ((0.45, 0.26), (1.08, 0.20)):
        room.disc((c, y, sz - 0.56), (0, 0, -1), r, 14, PLAIN, (0.12, 0.11, 0.12))
        room.disc((c, y, sz - 0.565), (0, 0, -1), r * 0.45, 10, PLAIN, INK)
    block(2, c - 0.36, c + 0.36, 0, 1.5, sz - 0.55, sz)
    block(32, c - 0.36, c + 0.36, 0, 5.0, sz - 0.55, sz)
# what hangs under the roof
for z in (3.0, 8.0, 16.0, 21.0):
    for y in (6.55, 6.95):
        room.bar((-X, y, z), (X, y, z), 0.07, IRON, INK)
    for k in range(20):
        a, b = -X + 1.2 * k, -X + 1.2 * (k + 1)
        room.bar((a, 6.55 if k % 2 else 6.95, z), (b, 6.95 if k % 2 else 6.55, z), 0.04, IRON, INK)
block(1, X, X + 1, 0, ROOM_H, 0, Z)
block(1, -X - 1, -X, 0, ROOM_H, 0, Z)
block(1, -X, X, 0, ROOM_H, Z, Z + 1)
for s in (-1, 1):
    block(1, *sorted((s * inner, s * X)), under - 0.12, BAL + 0.1, 0, Z)
# the staff door's frame, and the lamp over it
f = Frame((STAFF[0], 0, Z), (-1, 0, 0), (0, 0, -1))
for u0, u1, v0, v1 in ((-.68, -.55, 0, 2.33), (.55, .68, 0, 2.33), (-.68, .68, 2.2, 2.33)):
    room.box(f, u0, u1, v0, v1, -0.1, 0.06, PLAIN, WOOD_)

# ================================================================ what moves, or is there more than once
floor = Mesh()
flat(floor, -FLOOR[0], FLOOR[0], FLOOR[1], FLOOR[2], 0.0, True, TILE, (0.5, 0.5, 0.5))
gate = Mesh()  # one half of the curtain at the hall's end; x runs from its outer edge
for k in range(8):
    a, b = GATE_W * k / 8, GATE_W * (k + 1) / 8
    za, zb = -0.07 * (k % 2), -0.07 * ((k + 1) % 2)
    for back in (False, True):
        q = [(a, 0.02, za), (b, 0.02, zb), (b, GATE_H, zb), (a, GATE_H, za)]
        gate.face(q[::-1] if back else q, DRAPE, WINE if k % 2 else tuple(np.array(WINE) * 0.8), lines=False)
staff = Mesh()  # its hinge at x = 0
f = Frame((0, 0, 0), (-1, 0, 0), (0, 0, -1))
staff.box(f, 0, 1.1, 0.02, 2.2, -0.05, 0, IRON, (0.22, 0.20, 0.21), skip="")
staff.box(f, 0.93, 1.03, 0.98, 1.12, 0, 0.05, BRASS, GOLD)
lamp = Mesh()
lamp.box(Frame((STAFF[0], 2.42, Z), (-1, 0, 0), (0, 0, -1)), -0.17, 0.17, 0, 0.17, 0, 0.12, BULB, (1.0, 0.2, 0.15), lines=False)
ball = Mesh()
n = 16
ball.lathe((0, 0, 0), [[0.7 * np.sin(np.pi * k / 10), -0.7 * np.cos(np.pi * k / 10)] for k in range(11)], n, MIRROR, (0.6, 0.6, 0.62))
ball.bar((0, 0.68, 0), (0, 2.0, 0), 0.03, IRON, INK)
bits = [Mesh() for _ in range(3)]  # what is left of a table: two halves of its top, and its leg
for k in range(2):
    a = [np.pi * j / 6 + np.pi * k for j in range(7)]
    rim = [(0.40 * np.cos(t), 0, 0.40 * np.sin(t)) for t in a]
    for j in range(6):
        p, q = rim[j], rim[j + 1]
        up = lambda v: (v[0], 0.035, v[2])
        bits[k].face([(0, 0.035, 0), up(q), up(p)], PLAIN, WOOD_, lines=False)
        bits[k].face([(0, 0, 0), p, q], PLAIN, WOOD_, lines=False)
        bits[k].face([p, up(p), up(q), q], PLAIN, GOLD, lines=False)
    bits[k].face([rim[0], (0, 0, 0), (0, 0.035, 0), up(rim[0])], PLAIN, GOLD, lines=False)
    bits[k].face([(0, 0, 0), rim[6], up(rim[6]), (0, 0.035, 0)], PLAIN, GOLD, lines=False)
bits[2].lathe((0, 0, 0), [[0.24, 0], [0.24, 0.03], [0.035, 0.06], [0.035, 0.60], [0, 0.62]], 10, PLAIN, WOOD_)
table = Mesh()
table.lathe((0, 0, 0), [[0.24, 0], [0.24, 0.03], [0.035, 0.06], [0.035, 0.72], [0.40, 0.73], [0.40, 0.765], [0, 0.765]], 12, PLAIN, WOOD_)

write_glb(os.path.join(OUT, "club.glb"), {"Hall": hall, "Room": room, "Floor": floor, "Gate": gate, "Staff": staff, "Lamp": lamp, "Ball": ball, "Table": table, "Bit0": bits[0], "Bit1": bits[1], "Bit2": bits[2]})
with open(PLAN, "w") as f:
    f.write('extends RefCounted\n## Made by make/club/club.py: what is solid in The Lantern, and its measures. Metres, from the middle of the curtain.\n\n')
    f.write("## [layer, x, y, z, wide, high, deep]: 1 walls, which stop the camera too, 2 things, 32 only people\nconst SOLID := [\n")
    for q in solid:
        f.write("\t[%s],\n" % ", ".join([str(q[0])] + ["%.3f" % v for v in q[1:]]))
    f.write("]\nconst TABLES := [%s]\n" % ", ".join("[%.2f, %.2f]" % t for t in TABLES))
    f.write("const GATE := %.2f # half the curtain's width\nconst STAFF := Vector3(%.2f, 0, %.2f)\nconst BOOK := Vector3(%.2f, 1.08, %.2f)\n" % (GATE_W, STAFF[0], Z, -HALL_W + 0.3, mid))
print({k: v.tris() for k, v in {"Hall": hall, "Room": room, "Floor": floor, "Gate": gate, "Staff": staff, "Lamp": lamp, "Ball": ball, "Table": table}.items()}, "in all", sum(v.tris() for v in (hall, room, floor, gate, gate, staff, lamp, ball)) + 4 * table.tris())
