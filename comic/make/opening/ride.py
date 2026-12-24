"""What stands beside Dominic's road into the city, one of each: scripts/ride.gd puts them along it, many times over.
Every piece is made for his left hand: X from the middle of the road (+), Z along it, its own middle at 0.
ride.py OUT.glb   (run with Blender's python: it borrows the houses of make/street/street.py)"""
import sys, os
import numpy as np
ST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "street")
sys.path.insert(0, ST)
out = sys.argv[1]
sys.argv = ["street.py", "", ""]
exec(compile(open(os.path.join(ST, "street.py")).read().split("# ================================================================ the street, house by house")[0], "street.py", "exec"))
from bike import smooth
tube = C.tube
rng = np.random.default_rng(12)
parts = {}
LONG = 12.0


def moved(m, dx, dy, dz):
    m.p = [q + np.array([dx, dy, dz]) for q in m.p]
    return m


# ---------------------------------------------------------------- the city: five house fronts of 12 m
def front(name, *a, **k):
    global WALL
    m = Mesh()
    house(1, -LONG / 2, LONG, *a, m=m, detail=False, depth=8.0, **k)
    parts[name] = moved(m, 11.5 - 13.0, 0, 0)


front("H1", 4, "brick", 1, 0, ("shop", 14, dict(col=(0.26, 0.24, 0.26), lit=0.9)), lit=0.22)
front("H2", 5, "brick", 4, 1, ("shut", None, dict(col=(0.3, 0.3, 0.33))), lit=0.16, top="parapet")
front("H3", 3, "stone", 0, 0, ("shop", 3, dict(col=(0.30, 0.18, 0.18), lit=0.7, shade=(0.36, 0.09, 0.08))), lit=0.25)
front("H4", 5, "brick", 2, 2, ("plain",), lit=0.18, fire=0.5)
front("H5", 4, "brick", 0, 1, ("shop", 6, dict(col=(0.20, 0.22, 0.26), lit=0)), lit=0.3, top="steps")

# ---------------------------------------------------------------- a street lamp, as on Merrow Street; the bridge has the same
m = Mesh()
x, s = 7.9, 1
IR = (0.17, 0.17, 0.19)
m.lathe((x, 0, 0), [[0.19, 0], [0.19, 0.12], [0.13, 0.20], [0.13, 0.85], [0.085, 0.95], [0.06, 8.4]], 8, IRON, IR)
a = np.array([x, 8.4, 0])
for b in ((x - 0.25, 8.85, 0), (x - 0.8, 9.08, 0), (x - 1.6, 9.12, 0)):
    m.bar(a, b, 0.085, IRON, IR)
    a = np.array(b)
f = Frame((x - 1.6, 9.0, 0), (0, 0, 1), (-1, 0, 0))
m.box(f, -0.14, 0.14, 0.0, 0.16, -0.25, 0.45, IRON, (0.20, 0.20, 0.22), skip="b", taper=0.03)
m.box(f, -0.11, 0.11, -0.05, 0.0, -0.18, 0.38, GLOW, (1.0, 0.86, 0.66), skip="t")
parts["Lamp"] = m

# ---------------------------------------------------------------- the bridge: one bay of 12 m, this side of it
m = Mesh()
ST_, DK = (0.215, 0.225, 0.265), (0.15, 0.155, 0.185)
X, H = 7.65, 7.6
def girder(a, b, wide, deep, lace=0, col=ST_):
    """Two flat irons with lacing between them, as on old bridges."""
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    y = np.cross(d, [1.0, 0, 0]); y /= np.linalg.norm(y)
    if not lace:
        m.bar(a, b, deep, PLAIN, col, deep=wide, lines=True, ends=False)
        return
    for s in (1, -1):
        m.bar(a + y * s * wide / 2, b + y * s * wide / 2, deep, PLAIN, col, deep=0.09, lines=True)
    n = lace
    for k in range(n):
        p, q = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
        s = 1 if k % 2 else -1
        m.flat_bar(p + y * s * wide / 2, q - y * s * wide / 2, np.array([0.0, 0, 0]) + d * 0.09, PLAIN, tuple(c * 0.85 for c in col))
        m.flat_bar(p - y * s * wide / 2, q + y * s * wide / 2, d * 0.09, PLAIN, tuple(c * 0.7 for c in col))
girder((X, -0.8, -6), (X, H, -6), 0.42, 0.34)
girder((X, 0.1, -6), (X, H, 0), 0.52, 0.30, 9)
girder((X, H, 0), (X, 0.1, 6), 0.52, 0.30, 9)
girder((X, 0.1, 0), (X, H, 0), 0.26, 0.20, col=DK)
m.bar((X, H + 0.05, -6), (X, H + 0.05, 6), 0.50, PLAIN, ST_, deep=0.55, lines=True)
m.bar((X, -0.25, -6), (X, -0.25, 6), 0.42, PLAIN, DK, deep=0.8, lines=True)
for z in (-6.0, 0.0):  # plates where the irons meet
    for w in (0.19,):
        f = Frame((X - w, H - 0.1 if z == 0 else 0.45, z), (0, 0, 1), (-1, 0, 0))
        m.face([f.at(-0.75, -0.45), f.at(0.75, -0.45), f.at(0.45, 0.55), f.at(-0.45, 0.55)] if z else [f.at(-0.45, -0.65), f.at(0.45, -0.65), f.at(0.85, 0.35), f.at(-0.85, 0.35)], PLAIN, ST_)
        for a, b in ((-0.4, -0.25), (0, -0.25), (0.4, -0.25), (-0.25, 0.1), (0.25, 0.1)):
            m.disc(f.at(a, b, 0.012), (-1, 0, 0), 0.045, 6, BLACK, SOOT)
f = Frame((7.28, 0, 0), (0, 0, 1), (-1, 0, 0))  # the rail beside the road
for v, t in ((0.42, 0.20), (0.92, 0.22)):
    m.box(f, -6, 6, v, v + t, -0.05, 0.05, PLAIN, (0.27, 0.275, 0.31), skip="lr")
for u in (-6, -4, -2, 0, 2, 4):
    m.box(f, u - 0.07, u + 0.07, 0, 1.16, -0.16, -0.05, PLAIN, DK, skip="kb")
m.box(f, -6, 6, -0.5, 0.16, -0.3, 0.06, PLAIN, DK, skip="klrb")
# half of what goes across, over the road (the other side brings its half)
for z in (-6.0, 0.0):
    m.bar((X, H + 0.05, z), (0, H + 0.05, z), 0.24, PLAIN, DK, deep=0.34, lines=True)
m.bar((X, H, -6), (0, H, 0), 0.12, PLAIN, DK)
m.bar((0, H, -6), (X, H, 0), 0.12, PLAIN, DK)
m.bar((X, H - 2.0, -6), (X - 2.2, H, -6), 0.18, PLAIN, ST_, lines=True)
parts["Bay"] = m

# its gate, where it begins and ends: heavy posts, an arch, lattice over the road (this half)
m = Mesh()
girder((X, -2.0, 0), (X, 9.6, 0), 0.95, 0.80, 14, ST_)
m.box(Frame((X, 0, 0), (1, 0, 0), (0, 0, -1)), -0.65, 0.65, -2.0, 1.5, -0.65, 0.65, STONE, STONES[1], skip="b")
for v in (8.0, 10.0):
    m.bar((X + 0.4, v, 0), (0, v, 0), 0.40, PLAIN, ST_, deep=0.36, lines=True)
for k in range(5):
    a, b = X * k / 5, X * (k + 1) / 5
    m.bar((a, 8.0, 0), (b, 10.0, 0), 0.16, PLAIN, DK, lines=True)
    m.bar((a, 10.0, 0), (b, 8.0, 0), 0.16, PLAIN, DK, lines=True)
pts = [(X * np.cos(t) * 0.97, 4.7 + 3.1 * np.sin(t), 0) for t in np.linspace(0, np.pi / 2, 9)]
for a, b in zip(pts, pts[1:]):
    m.bar(a, b, 0.34, PLAIN, ST_, deep=0.42, lines=True)
m.lathe((X, 10.15, 0), [[0.42, 0], [0.42, 0.3], [0.20, 0.5], [0.12, 1.3], [0.0, 1.9]], 8, PLAIN, ST_)
parts["Gate"] = m

# ---------------------------------------------------------------- the road out of the harbour
def shed(name, z, wide, deep, high, col, kind, door_=True, roof="saw", lit=0.0):
    m = Mesh()
    f = Frame((15.0, 0, -wide / 2), (0, 0, 1), (-1, 0, 0))
    m.rect(f, 0, wide, 0, high, 0, kind, col, lines=False)
    n = int(wide / 3.2)
    for k in range(n):
        u = (k + 0.5) * wide / n
        on = rng.random() < lit
        m.rect(f, u - 0.85, u + 0.85, high * 0.52, high * 0.52 + 1.5, 0.02, LIT if on else GLASS, (0.7 if on else 0.3, rng.random(), rng.random()))
        if k == n // 2 and door_:
            m.rect(f, u - 1.4, u + 1.4, 0, high * 0.45, 0.03, SHUTTER, (0.30, 0.31, 0.35))
    m.box(f, -0.1, wide + 0.1, high, high + 0.25, -0.4, 0.15, PLAIN, tuple(c * 0.8 for c in col), skip="")
    for e, s in ((0, -1), (wide, 1)):  # its ends
        g = [f.at(e, 0, 0), f.at(e, 0, -deep), f.at(e, high, -deep), f.at(e, high, 0)]
        m.face(g if s < 0 else g[::-1], kind, tuple(c * 0.8 for c in col), lines=False)
        if roof == "gable":
            t = [f.at(e, high, 0), f.at(e, high, -deep), f.at(e, high + 2.2, -deep / 2)]
            m.face(t if s < 0 else t[::-1], kind, tuple(c * 0.8 for c in col), lines=False)
    if roof == "saw":
        k = 4
        for j in range(k):
            a, b = wide * j / k, wide * (j + 1) / k
            m.face([f.at(a, high + 0.2, 0), f.at(b, high + 0.2, 0), f.at(a, high + 2.0, 0)], PLAIN, tuple(c * 0.7 for c in col), lines=(1, 1))
            m.face([f.at(a, high + 2.0, 0), f.at(b, high + 0.2, 0), f.at(b, high + 0.2, -deep), f.at(a, high + 2.0, -deep)], PLAIN, (0.16, 0.16, 0.18))
            q = [f.at(a, high + 0.2, 0), f.at(a, high + 2.0, 0), f.at(a, high + 2.0, -deep), f.at(a, high + 0.2, -deep)]
            m.face(q, GLASS, (0.3, 0.4, 0.8))
    else:
        m.face([f.at(-0.3, high, 0.4), f.at(wide + 0.3, high, 0.4), f.at(wide + 0.3, high + 2.3, -deep / 2), f.at(-0.3, high + 2.3, -deep / 2)], WOOD, (0.17, 0.15, 0.17))
        m.box(f, wide * 0.3, wide * 0.3 + 0.8, high + 0.6, high + 3.2, -deep * 0.4, -deep * 0.4 + 0.8, BRICK, (0.30, 0.18, 0.17), skip="b")
    parts[name] = m


shed("Works", 0, 26.0, 14.0, 6.0, (0.33, 0.21, 0.20), BRICK, lit=0.2)
shed("Home", 0, 10.0, 8.0, 3.6, (0.30, 0.28, 0.29), WOOD, door_=False, roof="gable", lit=0.45)
m = Mesh()  # a pole with its wires, 32 m to the next
OAK = (0.20, 0.155, 0.135)
m.lathe((9.6, 0, 0), [[0.15, 0], [0.10, 8.6]], 7, WOOD, OAK, lines=False, smooth=True)
for y, w in ((8.1, 1.25), (7.4, 0.95)):
    m.bar((9.6 - w, y, 0), (9.6 + w, y, 0), 0.12, WOOD, OAK)
    for u in (-w + 0.1, -w * 0.4, w * 0.4, w - 0.1):
        m.bar((9.6 + u, y + 0.05, 0), (9.6 + u, y + 0.24, 0), 0.07, PLAIN, (0.33, 0.36, 0.36))
        if abs(u) > w * 0.5:
            last = np.array([9.6 + u, y + 0.2, 0])
            for k in range(1, 9):
                t = k / 8
                q = np.array([9.6 + u, y + 0.2 - 0.95 * 4 * t * (1 - t), 32.0 * t])
                m.flat_bar(last, q, (0, 0.03, 0), col=(0.02, 0.02, 0.02))
                last = q
parts["Pole"] = m
m = Mesh()  # a bare tree, all ink
def limb(a, d, l, r, deep):
    b = a + d * l
    tube(m, [a, a + d * l * 0.5 + rng.normal(0, 0.05, 3) * l, b], [r, r * 0.8, r * 0.6], 6 if deep > 1 else 4, WOOD, (0.115, 0.09, 0.095))
    if deep == 0: return
    for k in range(3 if deep > 1 else 2):
        e = d + rng.normal(0, 0.55, 3) + np.array([0, 0.18, 0])
        limb(a + d * l * rng.uniform(0.6, 1.0), e / np.linalg.norm(e), l * rng.uniform(0.55, 0.78), r * 0.55, deep - 1)
limb(np.array([12.0, -0.1, 0.0]), np.array([0.05, 1.0, 0.08]) / 1.005, 2.6, 0.20, 4)
parts["Tree"] = m
m = Mesh()  # the rail at the road's edge, 8 m of it
f = Frame((7.75, 0, 0), (0, 0, 1), (-1, 0, 0))
G = (0.30, 0.30, 0.33)
for v0, v1, w0, w1 in ((0.46, 0.55, 0, 0.05), (0.55, 0.63, 0.05, 0.0), (0.63, 0.71, 0.0, 0.05), (0.71, 0.80, 0.05, 0.0)):
    m.face([f.at(-4, v0, w0), f.at(4, v0, w0), f.at(4, v1, w1), f.at(-4, v1, w1)], PLAIN, G, lines=(1, 0) if v0 == 0.46 or v1 == 0.80 else False)
for u in (-3, 1):
    m.box(f, u - 0.07, u + 0.07, 0, 0.75, -0.16, -0.02, PLAIN, (0.17, 0.17, 0.19), skip="kb")
parts["Rail"] = m
m = Mesh()  # a board one reads from the road: HARROW POINT
f = Frame((12.5, 0, 0), (-0.94, 0, 0.342), (-0.342, 0, -0.94))
for u in (-3.1, 3.1):
    m.bar(f.at(u, 0, -0.2), f.at(u, 6.2, -0.2), 0.22, WOOD, OAK)
m.box(f, -4.2, 4.2, 3.4, 5.4, -0.12, 0.0, PLAIN, (0.30, 0.27, 0.27), skip="k")
m.box(f, -4.3, 4.3, 3.25, 3.4, -0.2, 0.25, WOOD, OAK, skip="")
m.face([f.at(-4.05, 3.95, 0.02), f.at(4.05, 3.95, 0.02), f.at(4.05, 4.85, 0.02), f.at(-4.05, 4.85, 0.02)], 40, (0.5, 0.45, 0.4), size=(1, 1), uv=[(0.008, 0.99), (0.6, 0.99), (0.6, 0.875), (0.008, 0.875)], lines=False)
parts["Board"] = m

# ---------------------------------------------------------------- far off, before the moon: the city, and its cathedral
# (ride.gd keeps it round whoever looks. Its middle is 100 away; the moon stands 0.262 up and 0.088 wide of its middle)
m = Mesh()
BK = (0.0, 0.0, 0.0)
def flat(pts, z=100.0, kind=FAR, col=BK):
    p = [np.array([q[0], q[1], z]) for q in pts]
    m.face(p[::-1], kind, col, lines=False)
def slab(x0, x1, y1, z, kind=FAR):
    flat([(x0, -6), (x1, -6), (x1, y1), (x0, y1)], z, kind)
x = -150.0
while x < 150.0:  # rows of towers, two deep
    w = rng.uniform(2.5, 6.0)
    near = abs(x + 8.5) < 16
    h = rng.uniform(5, 14) if near else rng.uniform(7, 21)
    slab(x, x + w, h, 104.0)
    if rng.random() < 0.4: slab(x + w * 0.4, x + w * 0.5, h + rng.uniform(1, 3), 104.1, BLACK)
    x += w * rng.uniform(0.8, 1.25)
x = -120.0
while x < 120.0:
    w = rng.uniform(2.0, 4.5)
    slab(x, x + w, rng.uniform(2.5, 7.0), 98.0)
    x += w * 0.97
cx = -8.5
S_ = 1.25
P = lambda q: [(cx + a * S_, b * S_) for a, b in q]
body = lambda q: flat(P(q), 96.0, BLACK)
body([(-9, -5), (9, -5), (9, 7.5), (-9, 7.5)])          # the nave behind
body([(-3.2, 7), (3.2, 7), (0, 13.6)])                  # its gable
for s, tall in ((-1, 0), (1, 1)):                       # the two towers: a spire on one, battlements on the other
    body([(s * 5.1 - 2.3, -5), (s * 5.1 + 2.3, -5), (s * 5.1 + 2.3, 15.0), (s * 5.1 - 2.3, 15.0)])
    for a in (-2.3, 2.3):
        body([(s * 5.1 + a - 0.45, -5), (s * 5.1 + a + 0.45, -5), (s * 5.1 + a + 0.45, 15.5), (s * 5.1 + a - 0.45, 15.5)])
        body([(s * 5.1 + a - 0.45, 15.5), (s * 5.1 + a + 0.45, 15.5), (s * 5.1 + a, 18.6)])
body([(5.1 - 1.9, 15), (5.1 + 1.9, 15), (5.1, 26.5)])
for k in range(5):
    body([(-5.1 - 2.1 + k * 0.92, 15.0), (-5.1 - 2.1 + k * 0.92 + 0.5, 15.0), (-5.1 - 2.1 + k * 0.92 + 0.5, 15.9), (-5.1 - 2.1 + k * 0.92, 15.9)])
for y, w, h in ((13.6, 0.12, 2.2), (26.3, 0.12, 2.0)):  # crosses
    o = 5.1 if y > 20 else 0.0
    body([(o - w, y), (o + w, y), (o + w, y + h), (o - w, y + h)])
    body([(o - 0.65, y + h * 0.55), (o + 0.65, y + h * 0.55), (o + 0.65, y + h * 0.55 + 2 * w), (o - 0.65, y + h * 0.55 + 2 * w)])
body([(-13, -5), (13, -5), (13, 4.0), (-13, 4.0)])
c = np.array([cx, 8.6 * S_, 95.8])  # its rose window, and tall lit ones in the towers
m.disc(c, (0, 0, -1), 1.75 * S_, 20, GLOW, (0.42, 0.06, 0.05))
for k in range(6):
    a = np.pi * k / 6
    d = np.array([np.cos(a), np.sin(a), 0]) * 1.8 * S_
    m.bar(c - d - [0, 0, .1], c + d - [0, 0, .1], 0.16, BLACK, BK)
m.lathe(c - [0, 0, .1], [[0.75, 0], [0.55, 0]], 14, BLACK, BK, up=(0, 0, -1), lines=False)
for s in (-5.1, 5.1):
    for a in (-0.8, 0.8):
        flat(P([(s + a - 0.32, 9.6), (s + a + 0.32, 9.6), (s + a + 0.32, 13.0), (s + a, 13.8), (s + a - 0.32, 13.0)][:4]), 95.8, GLOW, (0.36, 0.05, 0.045))
parts["Skyline"] = m

for k, q in parts.items():
    print(k, q.tris())
write_glb(out, parts)
