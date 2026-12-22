"""Geometry for The Lantern, in Python: quads with a colour, a surface and a gloss, lit pictures, lamps for the bake and
boxes to bump into. The same ideas as game/scripts/mesh_kit.gd. Metres, y up; a is bottom left, b bottom right, c top
right, d top left, seen from the front."""
import math
import numpy as np

BRICK, STONE, STUCCO, CONCRETE, ASPHALT, PLANKS, RUST, PAINT, VELVET, TILE, FLOOR, METAL, LEATHER, PAPER, GLASS, DANCE, CHECK = range(17)
STEADY, POWER, BEAT, FLICKER, FIRE = range(5)  # how a lit thing burns
V = lambda *a: np.array(a, float)
UP = V(0, 1, 0)


def norm(v):
    return v / max(np.linalg.norm(v), 1e-9)


class Frame:
    """A drawing surface: u to the right, v up, d out of it."""
    def __init__(s, o, n):
        s.o, s.n = V(*o), norm(V(*n))
        s.r = norm(np.cross(UP, s.n))

    def at(s, u, v, d=0.0):
        return s.o + s.r * u + UP * v + s.n * d


class Kit:
    def __init__(s, name, x0, x1, z0, z1, h):
        s.name, s.x0, s.x1, s.z0, s.z1, s.h = name, x0, x1, z0, z1, h
        s.solid, s.glows, s.lamps, s.cols, s.marks = [], [], [], [], {}
        s.rng = np.random.default_rng(sum(map(ord, name)))

    # ---- drawing
    def quad(s, a, b, c, d, tint, kind=PAINT, gloss=.3):
        s.solid.append((np.array([a, b, c, d], float), tuple(tint), kind, gloss))

    def rect(s, f, u0, u1, v0, v1, d, tint, kind=PAINT, gloss=.3):
        s.quad(f.at(u0, v0, d), f.at(u1, v0, d), f.at(u1, v1, d), f.at(u0, v1, d), tint, kind, gloss)

    def fbox(s, f, u0, u1, v0, v1, d0, d1, tint, kind=PAINT, gloss=.3, bottom=True, back=False, top=True, sides=True):
        A = f.at
        s.rect(f, u0, u1, v0, v1, d1, tint, kind, gloss)
        if sides:
            s.quad(A(u0, v0, d0), A(u0, v0, d1), A(u0, v1, d1), A(u0, v1, d0), tint, kind, gloss)
            s.quad(A(u1, v0, d1), A(u1, v0, d0), A(u1, v1, d0), A(u1, v1, d1), tint, kind, gloss)
        if top:
            s.quad(A(u0, v1, d1), A(u1, v1, d1), A(u1, v1, d0), A(u0, v1, d0), tint, kind, gloss)
        if bottom:
            s.quad(A(u0, v0, d0), A(u1, v0, d0), A(u1, v0, d1), A(u0, v0, d1), tint, kind, gloss)
        if back:
            s.quad(A(u1, v0, d0), A(u0, v0, d0), A(u0, v1, d0), A(u1, v1, d0), tint, kind, gloss)

    def box(s, x0, x1, y0, y1, z0, z1, tint, kind=PAINT, gloss=.3, bottom=None, yaw=0.0):
        """Free standing, all sides; `yaw` turns it about its middle."""
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        f = Frame(V(cx, 0, cz), V(math.sin(yaw), 0, math.cos(yaw)))
        w, l = (x1 - x0) / 2, (z1 - z0) / 2
        s.fbox(f, -w, w, y0, y1, -l, l, tint, kind, gloss, y0 > .02 if bottom is None else bottom, True)

    def tube(s, a, b, ra, rb=None, n=8, tint=(.1, .1, .1), kind=PAINT, gloss=.4, cap=False, cap0=False):
        a, b = V(*a), V(*b)
        rb = ra if rb is None else rb
        ax = norm(b - a)
        x = norm(np.cross(ax, V(1, 0, 0) if abs(ax[0]) < .8 else UP))
        y = np.cross(x, ax)
        P = [x * math.cos(math.tau * (i + .5) / n) + y * math.sin(math.tau * (i + .5) / n) for i in range(n + 1)]
        for i in range(n):
            s.quad(a + P[i + 1] * ra, a + P[i] * ra, b + P[i] * rb, b + P[i + 1] * rb, tint, kind, gloss)
        for on, c, r, out in ((cap, b, rb, True), (cap0, a, ra, False)):
            if on:
                for i in range(1, n - 1, 2):
                    q = [c + P[k % n] * r for k in (0, i, i + 1, min(i + 2, n - 1))]
                    if not out:
                        q = [q[0], q[3], q[2], q[1]]
                    s.quad(q[0], q[3], q[2], q[1], tint, kind, gloss)

    def lathe(s, c, prof, n, tint, kind=PAINT, gloss=.4):
        """prof: [(radius, height)] from the bottom up."""
        c = V(*c)
        for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
            for i in range(n):
                p = [V(math.cos(math.tau * k / n), 0, math.sin(math.tau * k / n)) for k in (i, i + 1)]
                s.quad(c + p[1] * r0 + UP * y0, c + p[0] * r0 + UP * y0, c + p[0] * r1 + UP * y1, c + p[1] * r1 + UP * y1, tint, kind, gloss)

    def drape(s, f, u0, u1, v0, v1, d, tint, folds=5.0, deep=.09, step=.12, gloss=.3):
        """Hanging velvet."""
        n = max(3, int((u1 - u0) / step))
        P = [(u0 + (u1 - u0) * i / n, d + deep * (.5 + .5 * math.sin(i * folds * .42 + math.sin(i * .9) * .8))) for i in range(n + 1)]
        for (ua, da), (ub, db) in zip(P, P[1:]):
            s.quad(f.at(ua, v0, da), f.at(ub, v0, db), f.at(ub, v1, db * .9 + d * .1), f.at(ua, v1, da * .9 + d * .1), tint, VELVET, gloss)

    # ---- what shines
    def glow(s, a, b, c, d, col, vis, light=0.0, px=None, mode=STEADY, phase=0.0):
        """`vis`: how bright it looks; `light`: what it gives the bake."""
        s.glows.append((np.array([a, b, c, d], float), tuple(col), vis, light, px, mode, phase))

    def lit(s, f, u0, u1, v0, v1, d, col, vis, light=0.0, px=None, mode=STEADY, phase=0.0):
        s.glow(f.at(u0, v0, d), f.at(u1, v0, d), f.at(u1, v1, d), f.at(u0, v1, d), col, vis, light, px, mode, phase)

    def neon(s, a, b, r, col, vis=5.0, light=30.0, mode=STEADY, phase=0.0, n=4):
        a, b = V(*a), V(*b)
        ax = norm(b - a)
        x = norm(np.cross(ax, V(1, 0, 0) if abs(ax[0]) < .8 else UP))
        y = np.cross(x, ax)
        P = [x * math.cos(math.tau * (i + .5) / n) + y * math.sin(math.tau * (i + .5) / n) for i in range(n + 1)]
        for i in range(n):
            s.glow(a + P[i + 1] * r, a + P[i] * r, b + P[i] * r, b + P[i + 1] * r, col, vis, light, None, mode, phase)

    def point(s, p, col, w, r=.08):
        s.lamps.append(("POINT", V(*p), tuple(col), w, r, None, 0))

    def spot(s, p, to, col, w, deg=60, r=.05):
        s.lamps.append(("SPOT", V(*p), tuple(col), w, r, norm(V(*to) - V(*p)), math.radians(deg)))

    # ---- what is in the way (layer 1 also stops the camera, 2 does not)
    def col(s, x0, x1, y0, y1, z0, z1, layer=2, yaw=0.0):
        s.cols.append([(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, yaw, layer])

    def solid_box(s, x0, x1, y0, y1, z0, z1, tint, kind=PAINT, gloss=.3, layer=2, yaw=0.0):
        s.box(x0, x1, y0, y1, z0, z1, tint, kind, gloss, None, yaw)
        s.col(x0, x1, 0, y1, z0, z1, layer, yaw)

    # ---- the room itself
    def wall(s, side):
        return {"n": Frame((s.x0, 0, s.z0), (0, 0, 1)), "s": Frame((s.x1, 0, s.z1), (0, 0, -1)),
                "w": Frame((s.x0, 0, s.z1), (1, 0, 0)), "e": Frame((s.x1, 0, s.z0), (-1, 0, 0))}[side]

    def width(s, side):
        return s.x1 - s.x0 if side in "ns" else s.z1 - s.z0

    def shell(s, bands, holes=(), ceiling=None, floor=None, thick=.4, cell=8.0):
        """`bands`: [(height it ends at, tint, kind, gloss)] from the floor up; `holes`: [(side, u0, u1, top)]."""
        s.holes = list(holes)
        for side in "nswe":
            f, w = s.wall(side), s.width(side)
            mine = sorted((h[1], h[2], h[3]) for h in holes if h[0] == side)
            cuts, x = [], 0.0
            for (a, b, t) in mine:
                cuts += [(x, a, 0.0), (a, b, t)]
                x = b
                tone = (.05, .04, .04)  # the way through, as deep as the wall
                s.quad(f.at(a, 0, -thick), f.at(a, 0, 0), f.at(a, t, 0), f.at(a, t, -thick), tone, PAINT, .4)
                s.quad(f.at(b, 0, 0), f.at(b, 0, -thick), f.at(b, t, -thick), f.at(b, t, 0), tone, PAINT, .4)
                s.quad(f.at(a, t, -thick), f.at(b, t, -thick), f.at(b, t, 0), f.at(a, t, 0), tone, PAINT, .4)
                s.quad(f.at(a, 0, 0), f.at(b, 0, 0), f.at(b, 0, -thick), f.at(a, 0, -thick), tone, CONCRETE, .4)
            cuts.append((x, w, 0.0))
            for (a, b, low) in cuts:
                if b - a < .01:
                    continue
                y = 0.0
                for (top, tint, kind, gloss) in bands:
                    if top > low:
                        n = max(1, int(math.ceil((b - a) / cell)))
                        for i in range(n):
                            s.rect(f, a + (b - a) * i / n, a + (b - a) * (i + 1) / n, max(y, low), top, 0, tint, kind, gloss)
                    y = top
                p0, p1 = f.at(a, 0, -thick), f.at(b, 0, 0)
                lo, hi = np.minimum(p0, p1), np.maximum(p0, p1)
                s.col(lo[0], hi[0], low, s.h + .5, lo[2], hi[2], 1)
        nx, nz = max(1, round((s.x1 - s.x0) / cell)), max(1, round((s.z1 - s.z0) / cell))
        for i in range(nx):
            for j in range(nz):
                a, b = s.x0 + (s.x1 - s.x0) * i / nx, s.x0 + (s.x1 - s.x0) * (i + 1) / nx
                c, d = s.z0 + (s.z1 - s.z0) * j / nz, s.z0 + (s.z1 - s.z0) * (j + 1) / nz
                if floor:
                    s.quad((a, 0, d), (b, 0, d), (b, 0, c), (a, 0, c), *floor)
                if ceiling:
                    s.quad((a, s.h, c), (b, s.h, c), (b, s.h, d), (a, s.h, d), *ceiling)
        s.col(s.x0, s.x1, s.h, s.h + .5, s.z0, s.z1, 1)

    def trim(s, side, v0, v1, d, tint, kind=PAINT, gloss=.4):
        f, w = s.wall(side), s.width(side)
        x = 0.0
        for (sd, a, b, t) in sorted(h for h in s.holes if h[0] == side):
            if t > v0:
                if a - x > .02:
                    s.fbox(f, x, a, v0, v1, 0, d, tint, kind, gloss)
                x = b
        if w - x > .02:
            s.fbox(f, x, w, v0, v1, 0, d, tint, kind, gloss)

    def door_case(s, side, u0, u1, top, tint, kind=PAINT, gloss=.5, w=.12, d=.06):
        f = s.wall(side)
        for a, b in ((u0 - w, u0), (u1, u1 + w)):
            s.fbox(f, a, b, 0, top + w, 0, d, tint, kind, gloss)
        s.fbox(f, u0, u1, top, top + w, 0, d, tint, kind, gloss)
