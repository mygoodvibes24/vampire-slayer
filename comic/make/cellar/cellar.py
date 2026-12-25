"""The cellar under The Lantern (docs/COMIC.md), after the picture of the queen: here Vesper waits for him, and after her the queen
comes.  cellar.py OUT_DIR PLAN.gd
Metres. He walks along +Z, his left is +X; z = 0 is the cellar's side of the wall between it and the lift.
Writes cellar.glb and scripts/cellar_plan.gd: what is solid, and where things stand."""
import sys, os
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "street"))
from kit import *

OUT, PLAN = sys.argv[1], sys.argv[2]
BRICK, DRESSED, STEEL, CAGE, BARS, WAX, FLAME, VOID = range(40, 48)
VAULT = 48  # + the piece it belongs to, 0 to 7: the last chapter lets them fall
PASS, STEP, PILLAR, PLINTH, LAMP, ROOF, PIPE = range(56, 63)
RED, GREY, PALE, DARK, INK = (0.30, 0.25, 0.25), (0.40, 0.41, 0.42), (0.52, 0.53, 0.54), (0.17, 0.16, 0.17), (0.03, 0.03, 0.035)
IRON_, RUST, CREAM = (0.10, 0.105, 0.115), (0.20, 0.15, 0.13), (0.80, 0.72, 0.60)
rng = np.random.default_rng(8)

X, Z1, H = 7.0, 13.0, 3.8  # half its width, how long, how high at the crown of the vault
WALL = 0.3
LIFT = (0.0, 2.2, -2.5, -WALL, 2.5)  # its middle, how wide, from, to, how high
GATE = (1.5, 2.6, 1.9, 3.0)  # its middle, how wide, where its arch begins, its crown
PASSAGE = 20.3  # so far it runs level, then the steps
PX, PZ, PW = 3.4, (4.5, 8.5), 0.9  # the four pillars
CLEAR = 0.9  # metres the middle of a body keeps from walls and pillars: so far reaches the hand with the pistol
BODY = 0.28
SPRING, CROWN = 1.95, 2.8  # of the arches between the pillars
MID = PX - PW / 2  # half the width of the middle
VAULT_AT = 3.1  # there the vault over it begins
BAY = 3.3  # how high the side bays are
LEDGE = (0.5, 1.02, 0.65)  # the piers along the walls that carry the candles: how deep, how high, half their width
CANDLES = [(X - 0.27, LEDGE[1], 3.0), (-X + 0.27, LEDGE[1], 3.0), (X - 0.27, LEDGE[1], 9.0), (-X + 0.27, LEDGE[1], 9.0), (0.62, 0.62, 11.5)]
BLOCK = (0.0, 11.5, 0.95, 0.3, 0.62)  # x, z, half its width, half its depth, how high
AREA = (-5.8, 0.9, 11.6, 9.4)  # x, z, wide, deep: the ground of the fight
PLACES = [(s * 6.15, z) for z in (1.35, 6.2, 11.0) for s in (1, -1)]  # where she stands in the black
BOX = (-1.75, 0.98, 0.20)  # the bandages, on their shelf beside the lift
solid = []  # [layer, x, y, z, wide, high, deep]: 1 walls (they stop the camera), 2 things, 32 only people


def block(layer, x0, x1, y0, y1, z0, z1):
    solid.append([layer, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, abs(x1 - x0), y1 - y0, abs(z1 - z0)])


def thing(x0, x1, y1, z0, z1):
    """something as high as y1 that nobody gets up on"""
    block(2, x0, x1, 0, y1, z0, z1)
    block(32, x0, x1, 0, 5.0, z0, z1)


def to(m, pts, toward, kind, col, lines=False):
    """A face that is seen from `toward`, whichever way round its corners come."""
    p = [np.array(q, float) for q in pts]
    n = np.cross(p[1] - p[0], p[2] - p[0])
    if np.linalg.norm(n) < 1e-9:
        n = np.cross(p[2] - p[0], p[3] - p[0])
    if np.dot(n, np.array(toward, float) - np.mean(p, 0)) < 0:
        p = [p[1], p[0], *p[:1:-1]] if len(p) == 4 else p[::-1]
    m.face(p, kind, col, lines=lines)


def box(m, x0, x1, y0, y1, z0, z1, kind=STEEL, col=GREY, skip="b", top=None, lines=True, taper=0.0):
    m.box(Frame((0, 0, 0), (1, 0, 0), (0, 0, 1)), x0, x1, y0, y1, z0, z1, kind, col, skip=skip, top=top, lines=lines, taper=taper)


def curve(u0, u1, low, high, n):
    """the under side of an arch: n + 1 points from its left foot to its right one"""
    a = np.linspace(np.pi, 0, n + 1)
    return [((u0 + u1) / 2 + (u1 - u0) / 2 * np.cos(t), low + (high - low) * np.sin(t)) for t in a]


def arch(m, at, u, u0, u1, low, high, top, thick, kind=BRICK, col=RED, stones=11, ring=0.26, stone=DRESSED, scol=GREY, sides=(1, -1)):
    """An arched opening in a wall `thick` deep whose middle is at `at` and that runs along `u`: the wall over it up to `top`, the
    arch's own stones on both sides, its under side. Its uprights are not made here."""
    at, u, up = np.array(at, float), np.array(u, float), np.array([0, 1.0, 0])
    w = np.cross(u, up)
    c = curve(u0, u1, low, high, stones)
    P = lambda q, d: at + u * q[0] + up * q[1] + w * d
    mid = ((u0 + u1) / 2, low * .5)
    for k in range(stones):
        a, b = c[k], c[k + 1]
        to(m, [P(a, -thick / 2), P(b, -thick / 2), P(b, thick / 2), P(a, thick / 2)], P(mid, 0), stone, scol)
        out = lambda q: (q[0] + (q[0] - mid[0]) / max(np.hypot(q[0] - mid[0], (q[1] - low) * 1.2 + .25), .01) * ring * .9, min(q[1] + ring * (.35 + .65 * (q[1] - low) / (high - low)), top))
        for s in sides:
            far = P(mid, s * 50.0)
            to(m, [P(a, s * thick / 2), P(b, s * thick / 2), P((b[0], top), s * thick / 2), P((a[0], top), s * thick / 2)], far, kind, col)
            to(m, [P(a, s * (thick / 2 + .03)), P(b, s * (thick / 2 + .03)), P(out(b), s * (thick / 2 + .03)), P(out(a), s * (thick / 2 + .03))], far, stone, scol, lines=True)


# ================================================================ the cellar
room = Mesh()
IN = (0, 1.5, 6.5)
la, lb = LIFT[0] - LIFT[1] / 2, LIFT[0] + LIFT[1] / 2
ga, gb = GATE[0] - GATE[1] / 2, GATE[0] + GATE[1] / 2
for s in (-1, 1):
    to(room, [(s * X, 0, 0), (s * X, 0, Z1), (s * X, H, Z1), (s * X, H, 0)], IN, BRICK, RED)
    to(room, [(s * MID, BAY, 0), (s * X, BAY, 0), (s * X, BAY, Z1), (s * MID, BAY, Z1)], IN, ROOF, DARK)
for x0, x1, y0 in ((-X, la, 0), (lb, X, 0), (la, lb, LIFT[4])):
    to(room, [(x0, y0, 0), (x1, y0, 0), (x1, H, 0), (x0, H, 0)], IN, BRICK, RED)
for x0, x1 in ((-X, ga), (gb, X)):
    to(room, [(x0, 0, Z1), (x1, 0, Z1), (x1, H, Z1), (x0, H, Z1)], IN, BRICK, RED)
# round the gate: grey stone
arch(room, (0, 0, Z1 + WALL / 2), (1, 0, 0), ga, gb, GATE[2], GATE[3], H, WALL, stones=13, ring=.34, sides=(1, -1), scol=PALE)
for x, s in ((ga, -1), (gb, 1)):
    to(room, [(x, 0, Z1), (x, 0, Z1 + WALL), (x, GATE[2], Z1 + WALL), (x, GATE[2], Z1)], (GATE[0], 1, Z1), DRESSED, GREY)
    a, b = sorted((x, x + s * .36))
    y = 0.0
    while y < GATE[2] - .1:  # its uprights, stone on stone
        h = min(.38, GATE[2] - y)
        box(room, a + (.05 if s < 0 and int(y * 10) % 8 < 4 else 0), b - (.05 if s > 0 and int(y * 10) % 8 < 4 else 0), y, y + h, Z1 - .04, Z1, DRESSED, PALE, skip="bf")
        y += h
# the arcades on both sides of the middle, and the arches across the bays and under the vault
for s in (-1, 1):
    x = s * PX
    feet = [0, PZ[0] - PW / 2, PZ[0] + PW / 2, PZ[1] - PW / 2, PZ[1] + PW / 2, Z1]
    for a, b in zip(feet[::2], feet[1::2]):
        arch(room, (x, 0, 0), (0, 0, 1), a, b, SPRING, CROWN, VAULT_AT, PW)
    for z in PZ:  # over the pillars, between two arches
        for d in (-1, 1):
            to(room, [(x + d * PW / 2, SPRING, z - PW / 2), (x + d * PW / 2, SPRING, z + PW / 2), (x + d * PW / 2, VAULT_AT, z + PW / 2), (x + d * PW / 2, VAULT_AT, z - PW / 2)], (x + d * 9, 2, z), BRICK, RED)
        a, b = sorted((s * (PX + PW / 2), s * X))
        arch(room, (0, 0, z), (1, 0, 0), a, b, SPRING, CROWN, BAY, .5)
for z in PZ:
    arch(room, (0, 0, z), (1, 0, 0), -MID, MID, 2.35, 3.52, H, .5, stones=17, ring=.24)
    for s in (-1, 1):
        box(room, s * MID - .16 * (s > 0), s * MID + .16 * (s < 0), 2.2, 2.36, z - .32, z + .32, DRESSED, GREY, skip="")
for z, d in ((0.0, 1), (Z1, -1)):  # what the vault leaves of the end walls is behind it
    pass
# the piers that carry the candles
D, LH, LW = LEDGE
for x, y, z in CANDLES[:4]:
    s = 1 if x > 0 else -1
    a, b = sorted((s * (X - D), s * X))
    box(room, a, b, 0, LH - .12, z - LW + .04, z + LW - .04, BRICK, RED, skip="bt", lines=False)
    a, b = sorted((s * (X - D - .06), s * X))
    box(room, a, b, LH - .12, LH, z - LW, z + LW, DRESSED, PALE, skip="")
    thing(a, b, LH, z - LW, z + LW)
# the stone block before the far wall
bx, bz, bw, bd, bh = BLOCK
box(room, bx - bw, bx + bw, bh - .14, bh, bz - bd - .04, bz + bd, DRESSED, PALE, skip="")
box(room, bx - bw + .06, bx + bw - .06, 0, bh - .14, bz - bd + .02, bz + bd - .04, DRESSED, GREY, skip="b")
thing(bx - bw, bx + bw, bh, bz - bd, bz + bd)
# pipes along the vault, and one across
for x, y, r in ((-MID + .16, VAULT_AT - .20, .075), (-MID + .36, VAULT_AT - .06, .045), (MID - .15, VAULT_AT - .16, .06)):
    room.lathe((x, y, 0), [[r, 0], [r, Z1]], 8, PIPE, IRON_, up=(0, 0, 1), smooth=True, lines=False)
    for z in (1.2, 3.6, 5.9, 7.2, 10.1, 12.2):
        room.lathe((x, y, z), [[0, 0], [r + .022, 0], [r + .022, .07], [0, .07]], 8, PIPE, IRON_, up=(0, 0, 1), smooth=True, lines=False)
# fallen stones, off the ground of the fight
for x, z, w, h, d, t in ((-6.35, 12.45, .30, .42, .10, .4), (-5.75, 12.6, .22, .16, .16, -.3), (6.3, 12.5, .26, .20, .18, .2), (-6.5, .42, .30, .24, .20, .5), (4.6, .35, .20, .14, .14, -.6)):
    f = Frame((x, 0, z), (1, 0, 0), (0, 0, 1)).turned(t)
    room.box(f, -w, w, 0, h, -d, d, DRESSED, GREY, skip="b", taper=.03)
# the shelf with the bandages
box(room, BOX[0] - .24, BOX[0] + .24, BOX[1] - .13, BOX[1] - .10, 0, .34, DRESSED, PALE, skip="k")
for x in (BOX[0] - .16, BOX[0] + .16):
    room.bar((x, BOX[1] - .13, .30), (x, BOX[1] - .36, .01), .03, STEEL, IRON_)

pillars = Mesh()  # by themselves: whichever stands before him is not drawn (cellar.gd fades())
for s in (-1, 1):
    for z in PZ:
        x, q = s * PX, PW / 2
        box(pillars, x - .85, x + .85, 0, .17, z - .85, z + .85, PLINTH, GREY, skip="b")
        box(pillars, x - .62, x + .62, .17, .60, z - .62, z + .62, PLINTH, PALE, skip="b", taper=.05)
        box(pillars, x - q, x + q, .60, SPRING - .16, z - q, z + q, PILLAR, RED, skip="bt", lines=False)
        box(pillars, x - q - .09, x + q + .09, SPRING - .16, SPRING, z - q - .09, z + q + .09, PLINTH, PALE, skip="")
        block(2, x - .62, x + .62, 0, 4.0, z - .62, z + .62)
        c = q + CLEAR - BODY
        block(32, x - c, x + c, 0, 5.0, z - c, z + c)

vault = Mesh()  # over the middle, in eight pieces that hang together and can come down
c = curve(-MID, MID, VAULT_AT, H, 12)
for i in range(4):
    for j in range(2):
        kind = VAULT + i * 2 + j
        z0, z1 = Z1 * i / 4, Z1 * (i + 1) / 4
        seg = c[j * 6:j * 6 + 7]
        t = .34
        for a, b in zip(seg, seg[1:]):
            to(vault, [(*a, z0), (*b, z0), (*b, z1), (*a, z1)], (0, 1, (z0 + z1) / 2), kind, RED)
            to(vault, [(a[0], a[1] + t, z0), (b[0], b[1] + t, z0), (b[0], b[1] + t, z1), (a[0], a[1] + t, z1)], (0, 20, (z0 + z1) / 2), kind, DARK)
            for z, far in ((z0, -90), (z1, 90)):  # where it breaks
                to(vault, [(*a, z), (*b, z), (b[0], b[1] + t, z), (a[0], a[1] + t, z)], (0, 3, far), kind, DARK)
        for q, far in ((seg[0], -90), (seg[-1], 90)):
            to(vault, [(*q, z0), (*q, z1), (q[0], q[1] + t, z1), (q[0], q[1] + t, z0)], (far, 3, (z0 + z1) / 2), kind, DARK)

# ================================================================ behind the gate
passage = Mesh()
za, zb = Z1 + WALL, PASSAGE
c = curve(ga, gb, GATE[2], GATE[3], 12)
cut = [za, 15.6, 17.9, zb]
for a, b in zip(cut, cut[1:]):
    for x in (ga, gb):
        to(passage, [(x, 0, a), (x, 0, b), (x, GATE[2], b), (x, GATE[2], a)], (GATE[0], 1, (a + b) / 2), PASS, GREY)
    for p, q in zip(c, c[1:]):
        to(passage, [(*p, a), (*q, a), (*q, b), (*p, b)], (GATE[0], 1, (a + b) / 2), PASS, GREY)
for z in cut[1:]:  # an arch of dressed stone at each joint, a little narrower
    arch(passage, (0, 0, z), (1, 0, 0), ga + .14, gb - .14, GATE[2] - .1, GATE[3] - .14, GATE[3] + .2, .34, PASS, GREY, 11, .20, sides=(-1, 1))
    for x, s in ((ga, 1), (gb, -1)):
        a, b = sorted((x, x + s * .14))
        box(passage, a, b, 0, GATE[2] - .1, z - .17, z + .17, DRESSED, GREY, skip="bt")
stair = Mesh()  # up out of the passage: ahead first, then to the left
n, rise, tread = 6, .17, .30
for k in range(n):
    z = zb + .2 + k * tread
    box(stair, ga, gb, 0, rise * (k + 1), z, z + tread + .02, STEP, PALE, skip="bflr")
top_y, land = rise * n, zb + .2 + n * tread
to(stair, [(ga, top_y, land), (gb, top_y, land), (gb, top_y, land + 1.7), (ga, top_y, land + 1.7)], (GATE[0], 9, land), STEP, PALE)
for k in range(8):
    x = gb + k * tread
    y = top_y + rise * (k + 1)
    to(stair, [(x, y - rise, land), (x, y - rise, land + 1.7), (x, y, land + 1.7), (x, y, land)], (-9, y, land + .8), STEP, PALE, lines=True)
    to(stair, [(x, y, land), (x + tread, y, land), (x + tread, y, land + 1.7), (x, y, land + 1.7)], (x, 9, land + .8), STEP, PALE)
S_H = top_y + 2.9
to(stair, [(ga, 0, zb), (ga, 0, land + 1.7), (ga, S_H, land + 1.7), (ga, S_H, zb)], (9, 1, land), PASS, GREY)
to(stair, [(gb, 0, zb), (gb, 0, land), (gb, S_H, land), (gb, S_H, zb)], (-9, 1, land), PASS, GREY)
to(stair, [(ga, 0, land + 1.7), (gb + 2.4, 0, land + 1.7), (gb + 2.4, S_H, land + 1.7), (ga, S_H, land + 1.7)], (GATE[0], 1, 0), PASS, GREY)
to(stair, [(ga, S_H, zb), (gb + 2.4, S_H, zb), (gb + 2.4, S_H, land + 1.7), (ga, S_H, land + 1.7)], (GATE[0], 0, land), ROOF, DARK)

gate = Mesh()  # one leaf, hung at his left: in its own space its hinge is x 0, it reaches to -x and hangs in the plane z 0
W = GATE[1] - .06
y_at = lambda x: GATE[2] + (GATE[3] - GATE[2]) * np.sqrt(max(1 - ((-x - GATE[1] / 2) / (GATE[1] / 2)) ** 2, 0)) - .05
xs = np.linspace(-.05, -W, 10)
for i, x in enumerate(xs):
    wide = .07 if i in (0, 9) else .038
    gate.bar((x, .06, 0), (x, max(y_at(x), GATE[2] - .1), 0), wide, BARS, IRON_, lines=False)
for y in (.16, .95, 1.03, 1.80):
    gate.bar((-.02, y, 0), (-W - .02, y, 0), .055, BARS, IRON_, deep=.03, lines=False)
for a, b in zip(np.linspace(-.05, -W, 13), np.linspace(-.05, -W, 13)[1:]):
    gate.bar((a, max(y_at(a), GATE[2] - .1), 0), (b, max(y_at(b), GATE[2] - .1), 0), .06, BARS, IRON_, lines=False)
gate.box(Frame((-W + .16, 0, 0), (1, 0, 0), (0, 0, 1)), -.12, .12, .86, 1.16, -.05, .05, BARS, RUST, skip="")
bolt = Mesh()  # what holds it: a bar into the wall, drawn aside along x
bolt.bar((-.42, 0, 0), (.16, 0, 0), .045, BARS, (0.24, 0.24, 0.26), ends=True)
bolt.bar((.05, 0, 0), (.05, 0, -.10), .03, BARS, (0.24, 0.24, 0.26), ends=True)

# ================================================================ the lift he came by: open and lit; a ladder up its shaft
lift = Mesh()
z0, z1, LH_ = LIFT[2], 0.0, LIFT[4]
to(lift, [(la, 0, z0), (lb, 0, z0), (lb, LH_, z0), (la, LH_, z0)], (0, 1, 0), STEEL, DARK)
for x in (la, lb):
    to(lift, [(x, 0, z0), (x, 0, z1), (x, 1.05, z1), (x, 1.05, z0)], (0, 1, -1), STEEL, DARK)
    to(lift, [(x * 1.12, 0, z0), (x * 1.12, 0, z1), (x * 1.12, LH_, z1), (x * 1.12, LH_, z0)], (0, 1, -1), ROOF, DARK)
    to(lift, [(x, 1.05, z0), (x, 1.05, -WALL), (x, LH_, -WALL), (x, LH_, z0)], (0, 1, -1), CAGE, GREY)
    lift.bar((x * .97, 1.05, z0), (x * .97, 1.05, -WALL), .06, STEEL, GREY)
to(lift, [(la * 1.12, LH_, z0), (lb * 1.12, LH_, z0), (lb * 1.12, LH_, z1), (la * 1.12, LH_, z1)], (0, 0, -1), STEEL, DARK)
box(lift, .45, .85, LH_ - .05, LH_, -1.7, -1.1, LAMP, (1, 1, 1), skip="t", lines=False)
to(lift, [(-.62, LH_ - .004, z0 + .05), (.30, LH_ - .004, z0 + .05), (.30, LH_ - .004, z0 + .85), (-.62, LH_ - .004, z0 + .85)], (0, 0, -1), VOID, INK)  # the hatch over the ladder
for x in (-.36, .04):
    lift.bar((x, 0, z0 + .10), (x, LH_, z0 + .10), .045, STEEL, GREY)
for k in range(9):
    lift.bar((-.36, .22 + .28 * k, z0 + .10), (.04, .22 + .28 * k, z0 + .10), .032, STEEL, PALE)
for u0, u1, v0, v1 in ((la - .16, la, 0, LH_ + .16), (lb, lb + .16, 0, LH_ + .16), (la, lb, LH_, LH_ + .16)):
    box(lift, u0, u1, v0, v1, 0, .07, STEEL, GREY, skip="k")
leaf = Mesh()  # one half of its gate, from its own post at x 0 to the middle: it folds up to there
W2 = LIFT[1] / 2
for k in range(7):
    x = W2 * k / 6
    leaf.bar((x, .03, 0), (x, LH_ - .03, 0), .028, STEEL, GREY, lines=False)
for k in range(6):
    p, q = W2 * k / 6, W2 * (k + 1) / 6
    for v in range(5):
        y0, y1 = .05 + v * (LH_ - .1) / 5, .05 + (v + 1) * (LH_ - .1) / 5
        leaf.flat_bar((p, y0, 0), (q, y1, 0), (.018, -.004, 0), STEEL, GREY)
        leaf.flat_bar((q, y0, .006), (p, y1, .006), (.018, .004, 0), STEEL, GREY)

candle = Mesh()  # three of them in their own wax; which part of it burns the shader knows
for x, z, r, h in ((-.17, .02, .042, .20), (.0, -.03, .052, .36), (.16, .03, .044, .27)):
    candle.lathe((x, 0, z), [[r * 1.7, 0], [r * 1.25, .03], [r, .08], [r, h - .02], [r * .8, h], [0, h - .012]], 8, WAX, CREAM, smooth=True, lines=False)
    candle.lathe((x, h + .015, z), [[0, 0], [.020, .030], [.014, .075], [0, .13]], 6, FLAME, (1, .85, .5), smooth=True, lines=False)
candle.disc((0, .004, 0), (0, 1, 0), .33, 12, WAX, CREAM)

floor = Mesh()
to(floor, [(-X, 0, 0), (X, 0, 0), (X, 0, Z1), (-X, 0, Z1)], (0, 9, 6), 0, DARK)
to(floor, [(la * 1.12, 0, z0), (lb * 1.12, 0, z0), (lb * 1.12, 0, 0), (la * 1.12, 0, 0)], (0, 9, 0), 0, DARK)
to(floor, [(ga, 0, Z1), (gb, 0, Z1), (gb, 0, zb + .3), (ga, 0, zb + .3)], (0, 9, 14), 0, DARK)

for s in (-1, 1):
    block(1, s * X, s * (X + 1), 0, H, 0, Z1)
block(1, -X, X, H, H + 1, LIFT[2], Z1)
for x0, x1, y0, y1 in ((-X, la, 0, H), (lb, X, 0, H), (la, lb, LH_, H)):
    block(1, x0, x1, y0, y1, -WALL, 0)
block(1, la - 1, la, 0, H, z0 - 1, -WALL)
block(1, lb, lb + 1, 0, H, z0 - 1, -WALL)
block(1, la, lb, 0, H, z0 - 1, z0)
for x0, x1, y0, y1 in ((-X, ga, 0, H), (gb, X, 0, H), (ga, gb, GATE[3], H)):
    block(1, x0, x1, y0, y1, Z1, Z1 + WALL)
block(1, ga - 1, ga, 0, H, Z1 + WALL, land + 2)
block(1, gb, gb + 1, 0, H, Z1 + WALL, land)
block(1, ga, gb, 0, 5, land + 1.7, land + 2.7)

meshes = {"Room": room, "Pillars": pillars, "VaultMiddle": vault, "Passage": passage, "Stair": stair, "Gate": gate, "Bolt": bolt, "Lift": lift, "Leaf": leaf,
          "Candle": candle, "Floor": floor}
write_glb(os.path.join(OUT, "cellar.glb"), meshes)
for n, m in meshes.items():
    print("%-12s %6d triangles" % (n, m.tris()))
print("together     %6d" % (sum(m.tris() for m in meshes.values()) + 4 * candle.tris() + leaf.tris()))
v3 = lambda q: "Vector3(%.2f, %.2f, %.2f)" % tuple(q)
with open(PLAN, "w") as f:
    f.write('''extends RefCounted
## Made by make/cellar/cellar.py: what is solid in the cellar under The Lantern, and where things stand. Metres; z = 0 is its side of
## the wall between it and the lift, he walks along +Z and his left is +X.

## [layer, x, y, z, wide, high, deep]: 1 walls, which stop the camera too, 2 things, 32 only people
const SOLID := [
%s
]
const LIFT := %s # the middle of its floor
const LIFT_GATE := %s # the middle of its gate
const LIFT_WIDE := %.2f
const LADDER := %s # its foot, in the lift
const GATE := %s # the middle of the iron gate, on the floor
const HINGE := %s
const GATE_WIDE := %.2f
const PILLARS := [%s]
const PILLAR := %.2f # so wide is each
const CANDLES := [%s] # the foot of each group: two at his left and right by the lift, two farther on, one on the block
const BLOCK := %s # the middle of its top, where one can sit
const PLACES := [%s] # where she stands in the black: left, right, from the lift on
const STAIR := %s # the third step behind the gate
const PASSAGE := Rect2(%.2f, %.2f, %.2f, %.2f) # x, z
const BOX := %s # the bandages
const AREA := Rect2(%.2f, %.2f, %.2f, %.2f) # x, z: the ground of the fight
''' % ("\n".join("\t[%d, %s]," % (s[0], ", ".join("%.3f" % q for q in s[1:])) for s in solid),
       v3((LIFT[0], 0, (LIFT[2] + LIFT[3]) / 2)), v3((LIFT[0], 0, -.12)), LIFT[1], v3((-.16, 0, LIFT[2] + .10)), v3((GATE[0], 0, Z1)), v3((gb - .03, 0, Z1 + .08)), GATE[1],
       ", ".join(v3((s * PX, 0, z)) for z in PZ for s in (1, -1)), PW, ", ".join(v3(q) for q in CANDLES), v3((BLOCK[0], BLOCK[4], BLOCK[1])),
       ", ".join(v3((x, 0, z)) for x, z in PLACES), v3((GATE[0], rise * 3, zb + .2 + 2.5 * tread)), ga, Z1 + WALL, GATE[1], PASSAGE - Z1 - WALL, v3(BOX), *AREA))
