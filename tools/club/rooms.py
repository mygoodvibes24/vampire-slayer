"""The rooms of The Lantern. All of it stands at z 300 and beyond, far from the street; every floor is at y 0, also
upstairs and in the cellar (the lift goes between them in the dark). Marks are places the mission asks for by name."""
import math
from kit import *

Z = 300.0
RED, HOT, VIO, BLU, AMB, WARM = (1, .06, .05), (1, .10, .22), (.55, .12, 1), (.12, .30, 1), (1, .50, .16), (1, .70, .40)
COLD, GRN = (.75, .95, 1), (.25, 1, .55)
WOOD, DARK, BLACK, BRASS, STEEL, CREAM = (.10, .045, .025), (.045, .022, .016), (.018, .017, .018), (.62, .42, .16), (.40, .41, .42), (.42, .36, .26)
WINE, VELV = (.14, .012, .016), (.26, .012, .022)


def bottle(k, p, h=.30, col=None, r=.036):
    c = [(.05, .16, .06), (.22, .09, .02), (.30, .05, .03), (.32, .30, .26), (.05, .08, .20), (.28, .18, .04)][int(k.rng.integers(6))] if col is None else col
    p = V(*p)
    k.tube(p, p + UP * h * .62, r, r, 5, c, GLASS, .9)
    k.tube(p + UP * h * .62, p + UP * h, r * .85, r * .34, 5, c, GLASS, .9, True)


def glassware(k, p):
    k.tube(V(*p), V(*p) + UP * .11, .025, .036, 5, (.30, .30, .32), GLASS, .9)


def stool(k, x, z, seat=VELV):
    k.lathe((x, 0, z), [(.17, 0), (.17, .02), (.03, .05), (.025, .66)], 8, BRASS, METAL, .8)
    k.lathe((x, 0, z), [(.16, .66), (.185, .70), (.185, .75), (.001, .78)], 10, seat, LEATHER, .5)
    k.col(x - .16, x + .16, 0, .78, z - .16, z + .16)


def round_table(k, x, z, r=.36, h=1.06, lamp=True):
    k.lathe((x, 0, z), [(.24, 0), (.24, .02), (.035, .06), (.03, h - .04), (r, h - .03), (r, h), (.001, h + .001)], 12, BLACK, PAINT, .8)
    k.lathe((x, 0, z), [(r, h - .035), (r + .012, h - .015), (r, h + .003)], 12, BRASS, METAL, .8)
    if lamp:
        k.lathe((x, h, z), [(.045, 0), (.05, .05), (.03, .10)], 6, (.3, .02, .02), GLASS, .8)
        k.glow(*[V(x, h + .11, z) + V(*q) for q in ((-.03, 0, .03), (.03, 0, .03), (.03, 0, -.03), (-.03, 0, -.03))], AMB, 5, 0, None, FIRE, x)
        k.point((x, h + .22, z), AMB, 5, .05)
    for i in range(2):
        a = k.rng.uniform(0, 6.28)
        glassware(k, (x + math.cos(a) * r * .6, h, z + math.sin(a) * r * .6))
    k.col(x - r * .8, x + r * .8, 0, h, z - r * .8, z + r * .8)


def picture(k, f, u, v, w, h, name, vis=0.0, frame=BRASS, light=0.0):
    k.fbox(f, u - w / 2 - .04, u + w / 2 + .04, v - h / 2 - .04, v + h / 2 + .04, 0, .035, frame, METAL if frame is BRASS else PAINT, .6)
    k.lit(f, u - w / 2, u + w / 2, v - h / 2, v + h / 2, .038, (1, 1, 1), vis, light, name)


def sconce(k, f, u, v, col=AMB, w=9, vis=7):
    k.fbox(f, u - .04, u + .04, v - .16, v + .02, 0, .05, BRASS, METAL, .8)
    k.tube(f.at(u, v, .11), f.at(u, v + .17, .11), .045, .08, 6, (.5, .2, .08), GLASS, .5)
    k.glow(f.at(u - .055, v + .01, .175), f.at(u + .055, v + .01, .175), f.at(u + .07, v + .16, .19), f.at(u - .07, v + .16, .19), col, vis, 0, None, FIRE, u)
    k.point(f.at(u, v + .30, .22), col, w, .06)


def lying(k, x, z, yaw, h=.55, cloth=(.10, .11, .13)):
    """Somebody on a narrow bed, under a sheet: no more than a shape."""
    f = Frame((x, 0, z), (math.sin(yaw), 0, math.cos(yaw)))
    k.fbox(f, -.36, .36, h - .10, h, -.98, .98, (.30, .30, .29), LEATHER, .2, back=True)
    for u in (-.33, .33):
        for d in (-.9, .9):
            k.tube(f.at(u, 0, d), f.at(u, h - .1, d), .015, None, 4, STEEL, METAL, .6)
    n = 14
    pr = lambda t: .05 + .13 * math.exp(-((t - .52) / .20) ** 2) + .07 * math.exp(-((t - .30) / .10) ** 2) + .09 * math.exp(-((t - .97) / .04) ** 2)
    W = lambda t: .17 + .10 * math.exp(-((t - .28) / .12) ** 2)
    P = []
    for i in range(n + 1):
        t = i / n
        d = -.62 + 1.55 * t
        P.append([f.at(u * W(t) * 1.25, h + max(0, pr(t) * (1 - abs(u) ** 2.2)), d) for u in (-1, -.6, 0, .6, 1)])
    for a, b in zip(P, P[1:]):
        for i in range(4):
            k.quad(b[i], b[i + 1], a[i + 1], a[i], (.32, .31, .29), VELVET, .1)
    k.lathe(f.at(0, h + .0, -.76), [(.07, .0), (.095, .07), (.085, .14), (.03, .185), (.001, .19)], 8, (.30, .19, .14), PAINT, .2)
    k.lathe(f.at(0, h + .005, -.80), [(.10, .0), (.108, .07), (.098, .15), (.04, .20), (.001, .205)], 8, (.03, .02, .016), VELVET, .1)
    # the line out of the arm, up to the bag
    k.tube(f.at(.42, 0, -.4), f.at(.42, 1.7, -.4), .012, None, 4, STEEL, METAL, .7)
    k.box(*(lambda c: (c[0] - .08, c[0] + .08, 1.35, 1.66, c[2] - .03, c[2] + .03))(f.at(.42, 0, -.4)), (.30, .008, .008), GLASS, .9, True, yaw)
    k.tube(f.at(.42, 1.35, -.4), f.at(.22, h + .1, .05), .007, None, 4, (.25, .01, .01), PAINT, .6)
    k.col(x - .5, x + .5, 0, 1.0, z - .5, z + .5, 2) if abs(math.sin(yaw)) > .3 and abs(math.cos(yaw)) > .3 else k.col(x - (.45 if abs(math.cos(yaw)) > .7 else 1.0), x + (.45 if abs(math.cos(yaw)) > .7 else 1.0), 0, 1.0, z - (1.0 if abs(math.cos(yaw)) > .7 else .45), z + (1.0 if abs(math.cos(yaw)) > .7 else .45), 2)


# ------------------------------------------------------------------------------------------------ 1: the hall
def hall():
    k = Kit("hall", -4.6, 4.6, Z, Z + 10, 3.9)
    holes = [("n", 3.65, 5.55, 2.13), ("s", 3.65, 5.55, 2.3)]
    k.shell([(1.05, DARK, PLANKS, .5), (3.9, (.20, .022, .024), PAPER, .25)], holes, ((.05, .03, .028), STUCCO, .1), ((.055, .032, .022), FLOOR, .75))
    for s in "nsew":
        k.trim(s, 0, .16, .035, DARK, PAINT, .6)
        k.trim(s, 1.03, 1.10, .045, WOOD, PAINT, .7)
        k.trim(s, 3.62, 3.9, .12, (.12, .07, .035), PAINT, .4)
        k.trim(s, 3.55, 3.60, .05, BRASS, METAL, .7)
        f, w = k.wall(s), k.width(s)
        n = int(w / 1.1)
        for i in range(n): # panels in the wood
            u = (i + .5) * w / n
            if any(h[0] == s and h[1] - .6 < u < h[2] + .6 for h in holes):
                continue
            k.fbox(f, u - .42, u + .42, .26, .94, 0, .02, WOOD, PAINT, .6)
    k.door_case("n", 3.65, 5.55, 2.13, WOOD); k.door_case("s", 3.65, 5.55, 2.3, BRASS, METAL, .8, .10)
    # the carpet
    for (w, y, c) in ((1.15, .006, (.10, .05, .02)), (1.05, .010, (.17, .008, .012))):
        k.box(-w, w, 0, y, Z + .1, Z + 9.9, c, VELVET, .1)
    # the coat check: a counter across the west side, and coats nobody came back for
    k.solid_box(-2.75, -2.15, 0, 1.06, Z + 2.2, Z + 8.0, DARK, PLANKS, .6)
    k.box(-2.82, -2.05, 1.06, 1.11, Z + 2.1, Z + 8.1, BLACK, STONE, .85)
    k.box(-2.12, -2.08, .10, .14, Z + 2.2, Z + 8.0, BRASS, METAL, .9)
    for i in range(6):
        k.box(-2.155, -2.13, .25, .92, Z + 2.35 + i * .95, Z + 3.1 + i * .95, WINE, LEATHER, .4)
    k.solid_box(-4.6, -2.15, 0, 1.06, Z + 2.2, Z + 2.3, DARK, PLANKS, .5); k.solid_box(-4.6, -2.15, 0, 1.06, Z + 7.9, Z + 8.0, DARK, PLANKS, .5)
    k.col(-4.6, -2.1, 0, 2.6, Z + 2.2, Z + 8.0, 2)
    for x in (-3.95, -3.2):
        k.tube((x, 1.95, Z + 2.5), (x, 1.95, Z + 7.7), .02, None, 5, BRASS, METAL, .8)
        for z in (2.6, 5.1, 7.6):
            k.tube((x, 0, Z + z), (x, 1.95, Z + z), .02, None, 5, BRASS, METAL, .8)
        z = 2.75
        while z < 7.5:
            w = k.rng.uniform(.07, .13)
            L = k.rng.uniform(.75, 1.25)
            c = [(.03, .03, .035), (.09, .055, .03), (.12, .11, .10), (.05, .06, .09), (.16, .03, .03), (.07, .065, .05)][int(k.rng.integers(6))]
            f = Frame((x, 0, Z + z), (0, 0, 1))
            k.fbox(f, -.21, .21, 1.90 - L, 1.76, -w / 2, w / 2, c, VELVET, .15, True, True)
            k.quad(f.at(-.21, 1.76, w / 2), f.at(.21, 1.76, w / 2), f.at(.05, 1.90, 0), f.at(-.05, 1.90, 0), c, VELVET, .15)
            k.quad(f.at(.21, 1.76, -w / 2), f.at(-.21, 1.76, -w / 2), f.at(-.05, 1.90, 0), f.at(.05, 1.90, 0), c, VELVET, .15)
            k.quad(f.at(-.21, 1.76, w / 2), f.at(-.21, 1.76, -w / 2), f.at(-.05, 1.90, 0), f.at(-.05, 1.90, 0), c, VELVET, .15)
            z += w + k.rng.uniform(.03, .16 if x < -3.5 else .5)
    f = k.wall("w") # (u runs from z 10 to 0)
    k.lit(f, 3.9, 6.1, 2.55, 3.24, .06, (1, 1, 1), 1.6, 5, "coats")
    k.fbox(Frame((-2.45, 0, Z + 8.0), (1, 0, 0)), 0, 5.8, 2.62, 2.80, 0, .3, DARK, PLANKS, .5)
    for z in (3.4, 5.1, 6.8):
        k.lathe((-2.45, 2.28, Z + z), [(.15, 0), (.11, .10), (.03, .16), (.012, .34)], 10, BRASS, METAL, .8)
        k.glow(*[V(-2.45, 2.285, Z + z) + V(*q) for q in ((-.1, 0, -.1), (.1, 0, -.1), (.1, 0, .1), (-.1, 0, .1))], WARM, 9)
        k.spot((-2.45, 2.26, Z + z), (-2.45, 0, Z + z), WARM, 26, 130)
    k.box(-2.6, -2.3, 1.11, 1.22, Z + 3.0, Z + 3.3, BRASS, METAL, .8) # bell, tray of tickets
    for i in range(5):
        k.box(-2.65 + .06 * i, -2.60 + .06 * i, 1.11, 1.125, Z + 5.4 + .03 * i, Z + 5.5 + .03 * i, (.35, .05, .04), PAINT, .2, None, i * .7)
    # the guest book, on its stand by the way in
    k.solid_box(2.35, 2.75, 0, 1.0, Z + 6.9, Z + 7.3, WOOD, PAINT, .6)
    f = Frame((2.55, 1.02, Z + 7.1), (-1, 0, 0))
    k.quad(f.at(-.33, 0, .24), f.at(.33, 0, .24), f.at(.33, .16, -.22), f.at(-.33, .16, -.22), DARK, PAINT, .6)
    k.glow(f.at(-.27, .035, .20), f.at(.27, .035, .20), f.at(.27, .165, -.17), f.at(-.27, .165, -.17), (1, .95, .85), .26, 0, "book")
    k.tube((2.95, 1.0, Z + 6.8), (2.95, 1.42, Z + 6.8), .012, None, 5, BRASS, METAL, .8); k.tube((2.95, 1.42, Z + 6.8), (2.72, 1.52, Z + 6.95), .012, None, 5, BRASS, METAL, .8)
    k.lathe((2.70, 1.46, Z + 6.97), [(.07, 0), (.03, .07)], 8, (.02, .10, .05), GLASS, .8)
    k.spot((2.70, 1.47, Z + 6.97), (2.5, 1.0, Z + 7.1), WARM, 7, 140)
    k.marks["book"] = (1.75, 0, Z + 7.1)
    # velvet ropes on brass posts
    for s in (-1, 1):
        for z in (1.4, 2.9, 4.4):
            x = s * 1.55
            k.lathe((x, 0, Z + z), [(.15, 0), (.14, .03), (.022, .05), (.022, .90), (.05, .93), (.05, .98), (.001, 1.03)], 8, BRASS, METAL, .9)
            k.col(x - .12, x + .12, 0, 1, Z + z - .12, Z + z + .12)
            if z < 4:
                q = [V(x, .88 - .26 * math.sin(math.pi * t / 5), Z + z + 1.5 * t / 5) for t in range(6)]
                for a, b in zip(q, q[1:]):
                    k.tube(a, b, .026, None, 5, VELV, VELVET, .3)
    # the east side: a settee under a tall glass, a dead palm, posters
    f = k.wall("e")
    k.fbox(f, 1.2, 3.2, 0, .44, 0, .75, VELV, LEATHER, .5); k.fbox(f, 1.2, 3.2, .44, 1.0, 0, .2, VELV, LEATHER, .5)
    for u in (1.2, 3.05):
        k.fbox(f, u, u + .15, 0, .66, 0, .75, WOOD, PAINT, .6)
    k.col(3.8, 4.6, 0, 1.0, Z + 1.2, Z + 3.2)
    k.fbox(f, 1.35, 3.05, 1.35, 2.95, 0, .05, BRASS, METAL, .8); k.rect(f, 1.42, 2.98, 1.42, 2.88, .055, (.8, .8, .82), GLASS, 1)
    for i, (u, n) in enumerate(((4.0, "poster0"), (4.95, "poster1"), (5.9, "poster2"))):
        picture(k, f, u, 1.95, .70, 1.05, n, .16)
    for u in (3.5, 6.5):
        sconce(k, f, u, 1.95)
    for u in (1.2, 8.8):
        sconce(k, k.wall("w"), u, 1.95)
    k.lathe((4.1, 0, Z + 8.9), [(.18, 0), (.24, .42), (.20, .44), (.001, .40)], 9, (.10, .05, .02), METAL, .6)
    for i in range(9):
        a = i * .7
        d = V(math.cos(a), 0, math.sin(a))
        s = np.cross(UP, d) * .05
        p = [V(4.1, .42 + .0, Z + 8.9), V(4.1, 1.15 + .1 * (i % 3), Z + 8.9) + d * .18, V(4.1, 1.0 + .12 * (i % 2), Z + 8.9) + d * .48]
        for a_, b_ in zip(p, p[1:]):
            k.quad(a_ - s, a_ + s, b_ + s, b_ - s, (.09, .07, .02), VELVET, .1); k.quad(a_ + s, a_ - s, b_ - s, b_ + s, (.09, .07, .02), VELVET, .1)
    k.col(3.85, 4.35, 0, .8, Z + 8.65, Z + 9.15)
    # over the doors to the floor: the lantern in glass tube
    f = k.wall("s")
    k.fbox(f, 3.55, 5.65, 2.45, 2.5, 0, .1, BRASS, METAL, .8)
    k.lit(f, 4.05, 5.15, 2.52, 3.52, .06, (1, 1, 1), 1.7, 3.5, "logo")
    k.point((0, 3.0, Z + 9.5), RED, 24, .1)
    k.drape(f, 2.45, 3.45, .02, 3.5, .02, VELV); k.drape(f, 5.75, 6.75, .02, 3.5, .02, VELV)
    k.drape(k.wall("n"), 2.45, 3.45, .02, 3.5, .02, VELV); k.drape(k.wall("n"), 5.75, 6.75, .02, 3.5, .02, VELV)
    # one lamp of cut glass
    c = V(0, 2.95, Z + 4.6)
    k.tube(c + UP * .3, c + UP * .95, .015, None, 5, BRASS, METAL, .8)
    k.lathe(c, [(.02, -.12), (.16, -.02), (.42, .12), (.45, .16), (.10, .22), (.05, .34)], 12, BRASS, METAL, .8)
    for i in range(12):
        a = math.tau * i / 12
        p = c + V(math.cos(a) * .42, .18, math.sin(a) * .42)
        k.tube(p, p + UP * .10, .012, .02, 4, CREAM, PAINT, .3)
        k.neon(p + UP * .10, p + UP * .17, .013, WARM, 9, 0, FIRE, i)
        k.tube(p - UP * .22, p - UP * .02, .004, .018, 4, (.5, .5, .5), GLASS, .9)
    k.point(c - UP * .28, WARM, 60, .16)
    k.point((0, 2.5, Z + .5), (1, .45, .22), 14, .1)
    k.marks.update(start=(0, 0, Z + 2.9), hall_out=(0, 0, Z + 9.2), coats=(-1.55, 0, Z + 5.2))
    return k


# ------------------------------------------------------------------------------------------------ 2: the floor
def floor():
    x0, x1, z0, z1 = -11.0, 11.0, Z + 10.4, Z + 30.4
    k = Kit("floor", x0, x1, z0, z1, 6.6)
    holes = [("n", 10.05, 11.95, 2.3), ("w", 2.7, 3.7, 2.13)] # the hall; staff only (z 27.2 to 26.7..)
    k.shell([(1.2, (.030, .014, .016), PLANKS, .5), (4.2, (.055, .016, .030), STUCCO, .2), (6.6, (.02, .018, .022), BRICK, .1)], holes, ((.012, .011, .014), CONCRETE, .1), ((.050, .030, .024), FLOOR, .85))
    k.door_case("n", 10.05, 11.95, 2.3, BRASS, METAL, .8, .1); k.door_case("w", 2.7, 3.7, 2.13, STEEL, METAL, .4, .08)
    for s in "nsew":
        k.trim(s, 0, .2, .04, BLACK, PAINT, .6); k.trim(s, 1.2, 1.25, .04, BRASS, METAL, .8)
    # where they dance: a metre to the pane, lit from under
    fx, fz = 5.0, (Z + 14.0, Z + 24.0)
    for i in range(10):
        for j in range(10):
            a, b = -fx + i, fz[0] + j
            c = [HOT, VIO, BLU, RED][(i * 3 + j * 5 + i * j) % 4]
            k.glow((a + .03, .02, b + .97), (a + .97, .02, b + .97), (a + .97, .02, b + .03), (a + .03, .02, b + .03), c, 1.0, 1.1, None, 5, ((i * 7 + j * 13) % 16) / 16)
    k.box(-fx - .12, fx + .12, 0, .015, fz[0] - .12, fz[1] + .12, BLACK, METAL, .8)
    for a in (-fx - .12, fx + .06):
        k.box(a, a + .06, 0, .03, fz[0] - .12, fz[1] + .12, BRASS, METAL, .9)
    for a in (fz[0] - .12, fz[1] + .06):
        k.box(-fx, fx, 0, .03, a, a + .06, BRASS, METAL, .9)
    # the bar, along the west
    b0, b1 = Z + 13.0, Z + 23.4
    k.box(-8.75, -8.15, 0, 1.08, b0, b1, (.02, .012, .012), PLANKS, .6)
    k.box(-8.85, -8.0, 1.08, 1.14, b0 - .05, b1 + .05, (.03, .02, .022), STONE, .95)
    k.box(-8.02, -7.97, 1.075, 1.12, b0, b1, BRASS, METAL, .95)
    k.neon((-8.10, 1.02, b0), (-8.10, 1.02, b1), .018, HOT, 6, 42)
    k.tube((-7.98, .2, b0), (-7.98, .2, b1), .025, None, 6, BRASS, METAL, .9)
    f = Frame((-8.15, 0, b1), (1, 0, 0))
    n = 11
    for i in range(n):
        u = (i + .5) * (b1 - b0) / n
        k.fbox(f, u - .40, u + .40, .12, .92, 0, .035, WINE, LEATHER, .55)
    k.col(-11, -8.0, 0, 1.14, b0, b1, 2); k.col(-11, -8.6, 1.14, 2.4, b0, b1, 2)
    w = k.wall("w")
    ub = z1 - b1
    k.rect(w, ub, ub + 10.4, 1.3, 3.5, .06, (.5, .5, .52), GLASS, 1) # the glass behind the bottles
    k.fbox(w, ub - .15, ub + 10.55, 3.5, 3.75, 0, .5, DARK, PLANKS, .5); k.fbox(w, ub - .15, ub + 10.55, 0, 1.0, 0, .5, DARK, PLANKS, .5)
    k.rect(w, ub, ub + 10.4, 1.0, 1.02, .5, BRASS, METAL, .8)
    for sh in (1.0, 1.62, 2.24, 2.86):
        k.fbox(w, ub, ub + 10.4, sh, sh + .03, .02, .40, BLACK, GLASS, .9)
        k.lit(w, ub, ub + 10.4, sh + .005, sh + .028, .405, [HOT, VIO, HOT, VIO][int(sh)], 3.5, 9)
        u = ub + .15
        while u < ub + 10.2:
            p = w.at(u, sh + .03, .24 + k.rng.uniform(-.06, .08))
            bottle(k, p, k.rng.uniform(.26, .40), None, k.rng.uniform(.030, .046))
            u += k.rng.uniform(.10, .26)
    for i in range(5): # posts between
        k.fbox(w, ub + i * 2.6 - .05, ub + i * 2.6 + .05, 1.0, 3.5, 0, .46, WOOD, PAINT, .6)
    k.lit(w, ub + 3.0, ub + 7.4, 3.85, 4.68, .06, (1, 1, 1), 2.0, 9, "lantern")
    for i in range(6):
        z = b0 + .9 + i * 1.72
        stool(k, -7.45 + k.rng.uniform(-.08, .1), z)
        k.lathe((-8.42, 2.45, z), [(.13, 0), (.10, .12), (.02, .18), (.01, .8)], 8, BLACK, PAINT, .6)
        k.glow(*[V(-8.42, 2.455, z) + V(*q) for q in ((-.085, 0, -.085), (.085, 0, -.085), (.085, 0, .085), (-.085, 0, .085))], AMB, 8)
        k.spot((-8.42, 2.44, z), (-8.42, 0, z), AMB, 16, 95)
        for d in range(2):
            glassware(k, (-8.4 + k.rng.uniform(-.2, .25), 1.14, z + k.rng.uniform(-.7, .7)))
    bottle(k, (-8.3, 1.14, b0 + 2.2)); bottle(k, (-8.5, 1.14, b0 + 6.9))
    k.fbox(Frame((-9.0, 0, b1), (1, 0, 0)), -.1, 10.5, 3.2, 3.28, -.3, .9, BLACK, PAINT, .5)
    k.neon((-8.1, 3.18, b0), (-8.1, 3.18, b1), .015, VIO, 4.5, 30)
    # the booths, along the east, under the gallery
    for i in range(5):
        c = z0 + 2.4 + i * 3.15
        for s in (-1, 1):
            k.box(8.35, 10.9, 0, .45, c + s * 1.05 - .28, c + s * 1.05 + .28, VELV, LEATHER, .55)
            k.box(8.35, 10.9, .45, 1.25, c + s * 1.42 - .09, c + s * 1.42 + .09, VELV, LEATHER, .55)
            k.box(8.3, 8.36, 0, 1.3, c + s * 1.42 - .11, c + s * 1.42 + .11, BRASS, METAL, .8)
            k.col(8.3, 11, 0, 1.25, c + s * 1.25 - .42, c + s * 1.25 + .34, 2)
        k.box(10.55, 10.95, 0, 1.25, c - 1.4, c + 1.4, VELV, LEATHER, .55)
        k.box(8.8, 10.5, .70, .745, c - .38, c + .38, BLACK, STONE, .9); k.tube((9.6, 0, c), (9.6, .7, c), .05, None, 6, BRASS, METAL, .8)
        k.col(8.8, 11, 0, .75, c - .7, c + .7, 2)
        k.lathe((9.7, .745, c), [(.05, 0), (.055, .06), (.035, .12)], 6, (.3, .02, .02), GLASS, .8)
        k.glow(*[V(9.7, .88, c) + V(*q) for q in ((-.03, 0, .03), (.03, 0, .03), (.03, 0, -.03), (-.03, 0, -.03))], AMB, 6, 0, None, FIRE, i)
        k.point((9.7, 1.02, c), AMB, 7, .05)
        bottle(k, (10.1, .745, c + .1)); glassware(k, (9.3, .745, c - .15)); glassware(k, (9.9, .745, c + .22))
        picture(k, k.wall("e"), c - z0, 2.0, .6, .9, "poster%d" % (i % 4), .12)
    # the gallery over them and over the way in
    for (a, b, c, d) in ((8.0, 11, z0, z1), (-11, 8.0, z0, z0 + 2.4)):
        k.box(a, b, 3.10, 3.35, c, d, BLACK, CONCRETE, .3, True)
        k.col(a, b, 3.05, 3.4, c, d, 1)
    k.neon((7.98, 3.12, z0 + 2.4), (7.98, 3.12, z1), .022, VIO, 5, 44); k.neon((-11, 3.12, z0 + 2.42), (7.98, 3.12, z0 + 2.42), .022, HOT, 5, 40)
    for (a, b, n) in ((V(8.02, 3.35, z0 + 2.4), V(8.02, 3.35, z1), 16), (V(-11, 3.35, z0 + 2.38), V(8.02, 3.35, z0 + 2.38), 17)):
        for h in (.5, 1.0):
            k.tube(a + UP * h, b + UP * h, .025, None, 5, BRASS, METAL, .9)
        for i in range(n + 1):
            p = a + (b - a) * i / n
            k.tube(p, p + UP * 1.0, .014, None, 4, BRASS, METAL, .8)
    for (x, z) in ((8.05, 14.6), (8.05, 20.9), (8.05, 27.2), (-3.4, 12.75), (3.4, 12.75)):
        k.tube((x, 0, Z + z), (x, 3.1, Z + z), .09, None, 10, BLACK, METAL, .8); k.neon((x - .095, .3, Z + z), (x - .095, 3.0, Z + z), .012, HOT, 4, 6)
        k.col(x - .11, x + .11, 0, 3.1, Z + z - .11, Z + z + .11, 2)
    k.marks["gallery"] = (9.0, 3.35, Z + 21)
    # the stage: the desk, the wall of lights, the stacks
    s0 = Z + 27.2
    k.box(-5.4, 5.4, 0, .9, s0, z1, BLACK, PLANKS, .5); k.col(-5.4, 5.4, 0, .9, s0, z1, 2)
    k.neon((-5.4, .88, s0 - .01), (5.4, .88, s0 - .01), .018, HOT, 6, 40)
    f = Frame((5.4, 0, s0), (0, 0, -1))
    for i in range(12):
        k.fbox(f, .1 + i * .895, .85 + i * .895, .08, .80, 0, .03, (.03, .01, .015), LEATHER, .5)
    k.box(-1.35, 1.35, .9, 1.95, Z + 28.6, Z + 29.3, BLACK, METAL, .6); k.lit(Frame((1.35, 0, Z + 28.6), (0, 0, -1)), .15, 2.55, 1.05, 1.80, .02, (1, 1, 1), 1.0, 2.5, "logo_wide", BEAT)
    for x in (-.8, .8):
        k.lathe((x, 1.95, Z + 28.95), [(.20, 0), (.20, .05), (.001, .06)], 12, STEEL, METAL, .9)
    k.box(-.28, .28, 1.95, 2.03, Z + 28.75, Z + 29.15, (.05, .05, .055), PAINT, .6)
    for i in range(6):
        k.glow(*[V(-.22 + i * .08, 2.035, Z + 28.85) + V(*q) for q in ((0, 0, .02), (.03, 0, .02), (.03, 0, 0), (0, 0, 0))], [RED, GRN, AMB][i % 3], 6, 0, None, BEAT, i / 6)
    f = k.wall("s")
    for i in range(8):
        k.lit(f, 6.2 + i * 1.2, 7.36 + i * 1.2, 2.2, 5.6, .10, [HOT, VIO][i % 2], 1.3, 5.0, "bars", 6, i / 8)
    k.fbox(f, 6.1, 15.9, 5.6, 5.75, 0, .2, BLACK, METAL, .5); k.fbox(f, 6.1, 15.9, 2.05, 2.2, 0, .2, BLACK, METAL, .5)
    for s in (-1, 1):
        for j, h in enumerate((0.0, 1.15, 2.3)):
            x = s * (6.35 + .05 * j)
            k.box(x - .55, x + .55, h, h + 1.12, Z + 28.9, Z + 29.9, (.022, .022, .024), PAINT, .3)
            for q in ((.30, .33), (.78, .20)):
                pass
                c = V(x, h + q[0] + .05, Z + 28.885)
                for t in range(12):
                    a0, a1 = math.tau * t / 12, math.tau * (t + 1) / 12
                    e = lambda a, r, d: c + V(-math.cos(a) * r, math.sin(a) * r, d)
                    k.quad(e(a0, q[1], 0), e(a1, q[1], 0), e(a1, q[1] * .4, .08), e(a0, q[1] * .4, .08), (.05, .05, .055), METAL, .5)
                    k.quad(e(a0, q[1] * .4, .08), e(a1, q[1] * .4, .08), c + V(0, 0, .05), c + V(0, 0, .05), (.03, .03, .032), PAINT, .7)
        k.col(s * 6.4 - .6, s * 6.4 + .6, 0, 3.4, Z + 28.8, z1, 2)
        k.drape(f, 11 + s * 5.0 - .8, 11 + s * 5.0 + .8, .9 if s else 0, 6.2, .22, VELV, 5, .14, .15)
    # the singer's microphone
    k.lathe((-2.6, .9, Z + 27.9), [(.14, 0), (.14, .02), (.014, .04), (.012, 1.32)], 8, STEEL, METAL, .9); k.tube((-2.6, 2.22, Z + 27.9), (-2.6, 2.30, Z + 27.78), .024, .03, 6, (.2, .2, .2), METAL, .8)
    # overhead
    for z in (15.2, 19.0, 22.8):
        for y in (5.55, 5.95):
            for d in (-.2, .2):
                k.tube((-9.5, y, Z + z + d), (7.6, y, Z + z + d), .025, None, 4, (.08, .08, .085), METAL, .6)
        for i in range(17):
            x = -9.5 + i
            k.tube((x, 5.55 if i % 2 else 5.95, Z + z - .2), (x + 1, 5.95 if i % 2 else 5.55, Z + z - .2), .014, None, 4, (.08, .08, .085), METAL, .6)
        for i in range(5):
            x = -7.5 + i * 3.4
            k.box(x - .14, x + .14, 5.12, 5.46, Z + z - .14, Z + z + .14, BLACK, METAL, .6)
            k.glow(*[V(x, 5.11, Z + z) + V(*q) for q in ((-.1, 0, -.1), (.1, 0, -.1), (.1, 0, .1), (-.1, 0, .1))], [HOT, VIO, BLU][(i + int(z)) % 3], 9, 0, None, BEAT, i / 5)
            k.spot((x, 5.1, Z + z), (x * .7, 0, Z + 19 + (z - 19) * .8), [HOT, VIO, BLU][(i + int(z)) % 3], 95, 62)
    k.tube((0, 5.0, Z + 19), (0, 6.6, Z + 19), .01, None, 4, STEEL, METAL, .7)
    k.lathe((0, 4.35, Z + 19), [(.001, -.38), (.19, -.33), (.33, -.19), (.38, 0), (.33, .19), (.19, .33), (.001, .38)], 14, (.75, .76, .8), METAL, 1)
    k.box(-9.6, -9.0, 4.4, 5.0, Z + 24.4, Z + 25.2, (.05, .05, .055), METAL, .5)
    for i in range(9):
        k.tube((-10.6 + i * 2.6, 6.2, z0 + .1), (-10.6 + i * 2.6, 6.2, z1 - .1), .08 if i % 3 else .19, None, 7, (.025, .025, .028), METAL, .3)
    # places to stand with a glass
    for (x, z) in ((-5.95, 13.4), (-6.0, 25.2), (6.5, 13.6), (6.4, 25.0)):
        round_table(k, x, Z + z); stool(k, x + .62, Z + z + .3, (.05, .02, .02)); stool(k, x - .2, Z + z - .62, (.05, .02, .02))
    f = k.wall("n")
    k.lit(f, 10.5, 11.5, 2.5, 2.9, .06, (1, 1, 1), 1.1, 2, "exit")
    f = k.wall("w")
    k.lit(f, 2.55, 3.85, 2.30, 2.60, .06, (1, 1, 1), .8, 3.5, "staff")
    k.point((-10.3, 2.75, Z + 27.2), RED, 9, .06)
    k.marks.update(floor_in=(0, 0, Z + 12.0), staff=(-10.2, 0, Z + 27.2), stage=(0, 0, Z + 26.0), middle=(0, 0, Z + 19.0), sing=(-2.6, .9, Z + 28.4))
    k.second = [("POINT", V(x, 5.0, Z + z), RED, 300, .15, None, 0) for x in (-6, 0, 6) for z in (14.5, 23.5)] + [("POINT", V(-9.0, 2.6, Z + 18), AMB, 60, .1, None, 0), ("POINT", V(0, 3.4, Z + 28.4), RED, 130, .1, None, 0)]
    return k


# ------------------------------------------------------------------------------------------------ 3: behind it
def corridor():
    x0, x1, z0, z1 = -14.3, -11.4, Z + 11.0, Z + 30.0
    k = Kit("corridor", x0, x1, z0, z1, 3.1)
    #  east: from the floor (z 26.7..27.7); west: dressing room (z 25.4..26.4), kitchen (z 17.2..18.3); north: the lift
    holes = [("e", 15.7, 16.7, 2.13), ("w", 3.6, 4.6, 2.13), ("w", 11.7, 12.8, 2.13), ("n", .75, 2.15, 2.13)]
    k.shell([(1.25, (.045, .085, .070), PAINT, .55), (1.32, (.02, .02, .02), PAINT, .4), (3.1, (.30, .27, .20), STUCCO, .15)], holes, ((.16, .15, .13), CONCRETE, .1), ((.10, .095, .085), CONCRETE, .5))
    for h in holes:
        k.door_case(h[0], h[1], h[2], h[3], STEEL, METAL, .4, .07)
    for (x, y, r, c) in ((-14.05, 2.86, .085, (.22, .06, .03)), (-13.80, 2.93, .05, (.30, .30, .29)), (-11.62, 2.90, .06, (.10, .10, .11)), (-13.62, 2.96, .03, (.30, .30, .29))):
        k.tube((x, y, z0), (x, y, z1), r, None, 7, c, METAL, .35)
        for i in range(7):
            k.tube((x, y, z0 + 1.2 + i * 2.8), (x, y, z0 + 1.3 + i * 2.8), r + .018, None, 7, STEEL, METAL, .4)
    for i, z in enumerate((13.0, 18.6, 23.6, 28.6)):
        k.box(-12.95, -12.75, 3.0, 3.08, Z + z - .62, Z + z + .62, (.6, .6, .58), PAINT, .3)
        k.glow(*[V(-12.85, 2.99, Z + z) + V(*q) for q in ((-.035, 0, -.58), (.035, 0, -.58), (.035, 0, .58), (-.035, 0, .58))], COLD, 9, 0, None, 7 if i in (1,) else POWER, i)
        k.second = getattr(k, "second", []) + [("POINT", V(-12.85, 2.8, Z + z), COLD, 34, .15, None, 0)]
    for z in (15.6, 25.2): # red ones, on their own battery
        k.box(-11.52, -11.40, 2.35, 2.52, Z + z - .12, Z + z + .12, BLACK, PAINT, .4)
        k.lit(Frame((-11.52, 0, Z + z + .1), (-1, 0, 0)), 0, .2, 2.38, 2.49, .005, RED, 7, 0)
        k.point((-11.75, 2.42, Z + z), RED, 13, .06)
    # what stands about
    f = Frame((x0, 0, Z + 23.9), (1, 0, 0))
    for i in range(5): # lockers
        k.fbox(f, i * .40, i * .40 + .38, .05, 1.95, 0, .42, (.10, .13, .15), PAINT, .5)
        for v in (1.60, 1.66, 1.72):
            k.fbox(f, i * .40 + .10, i * .40 + .28, v, v + .02, .42, .425, BLACK, PAINT, .2)
        k.fbox(f, i * .40 + .30, i * .40 + .33, .95, 1.10, .42, .45, STEEL, METAL, .6)
    k.col(x0, x0 + .45, 0, 1.95, Z + 21.9, Z + 23.9)
    for (x, z, h, y) in ((-11.75, 20.6, .34, .1), (-11.72, 20.6, .66, -.1), (-11.74, 21.1, .34, 0.05)):
        k.box(x - .24, x + .24, h - .32, h, Z + z - .2, Z + z + .2, (.16, .09, .035), PLANKS, .2, None, y)
        if h > .5 or z > 21:
            for i in range(6):
                bottle(k, (x - .15 + .15 * (i % 3), h - .06, Z + z - .08 + .16 * (i // 3)))
    k.col(-12.0, -11.4, 0, .9, Z + 20.35, Z + 21.35)
    k.lathe((-14.0, 0, Z + 14.6), [(.15, 0), (.18, .30), (.17, .31)], 9, (.35, .24, .02), PAINT, .4); k.tube((-13.95, .1, Z + 14.65), (-14.2, 1.6, Z + 14.5), .014, None, 5, (.25, .17, .08), PAINT, .3)
    k.box(-11.62, -11.42, 0, 1.1, Z + 14.2, Z + 15.0, (.07, .07, .075), METAL, .4); k.col(-11.65, -11.4, 0, 1.1, Z + 14.2, Z + 15.0)
    w = k.wall("w")
    for (u, n, v) in ((8.6, "poster3", 1.85), (9.5, "poster1", 1.80), (14.6, "note", 1.62), (15.0, "list", 1.75), (1.8, "poster2", 1.8)):
        k.lit(w, u - (.30 if "post" in n else .11), u + (.30 if "post" in n else .11), v - (.45 if "post" in n else .15), v + (.45 if "post" in n else .15), .008, (1, 1, 1), .13, 0, n)
    n = k.wall("n")
    k.lit(n, .85, 2.05, 2.30, 2.58, .05, (1, 1, 1), .5, 0, "lift", POWER)
    # drag marks, to the lift
    for s in (-.16, .15):
        for i in range(9):
            a, b = Z + 11.3 + i * 1.5, Z + 12.8 + i * 1.5
            xa, xb = -12.9 + s + .1 * math.sin(i), -12.9 + s + .1 * math.sin(i + 1)
            k.quad((xa - .04, .006, b), (xa + .05, .006, b), (xb + .05, .006, a), (xb - .04, .006, a), (.055, .006, .005), PAINT, .75)
    k.marks.update(corridor_in=(-12.4, 0, Z + 27.2), lift_down=(-12.85, 0, Z + 11.9), dressing_door=(-13.7, 0, Z + 25.9), kitchen_door=(-13.7, 0, Z + 17.75))
    return k


def dressing():
    x0, x1, z0, z1 = -21.6, -14.7, Z + 22.6, Z + 30.0
    k = Kit("dressing", x0, x1, z0, z1, 3.0)
    holes = [("e", 2.8, 3.8, 2.13)] # z 25.4..26.4
    k.shell([(3.0, (.20, .085, .095), PAPER, .15)], holes, ((.20, .17, .15), STUCCO, .1), ((.07, .035, .022), PLANKS, .45))
    k.door_case("e", 2.8, 3.8, 2.13, CREAM, PAINT, .4)
    for s in "nsew":
        k.trim(s, 0, .18, .03, CREAM, PAINT, .4)
    # two walls of glasses with bulbs round them
    for (side, us) in (("s", (1.2, 3.0, 4.8)), ("w", (1.5, 3.4, 5.3))):
        f = k.wall(side)
        a, b = us[0] - .85, us[-1] + .85
        k.fbox(f, a, b, .72, .78, 0, .55, (.30, .26, .22), PAINT, .6); k.fbox(f, a, b, .55, .72, .05, .5, (.24, .20, .17), PAINT, .4)
        for u in (a, b - .05):
            k.fbox(f, u, u + .05, 0, .72, 0, .52, (.24, .20, .17), PAINT, .4)
        p, q = f.at(a, 0, 0), f.at(b, 0, .55)
        k.col(min(p[0], q[0]), max(p[0], q[0]), 0, .8, min(p[2], q[2]), max(p[2], q[2]))
        for u in us:
            k.fbox(f, u - .70, u + .70, 1.0, 2.15, 0, .05, CREAM, PAINT, .5); k.rect(f, u - .56, u + .56, 1.12, 2.03, .055, (.8, .8, .82), GLASS, 1)
            for i in range(14):
                t = i / 13
                e = (-.63, 1.06 + t * 1.0 * 3) if t < .33 else ((-.63 + (t - .33) * 3 * 1.26, 2.09) if t < .67 else (.63, 2.09 - (t - .67) * 3 * 1.0))
                dead = (i * 7 + int(u * 10)) % 9 == 0
                if not dead:
                    for (d0, d1) in ((.06, .115),):
                        k.neon(f.at(u + e[0], e[1], d0), f.at(u + e[0], e[1], d1), .026, WARM, 7, 0, POWER, i)
            k.second = getattr(k, "second", []) + [("POINT", V(*f.at(u, 1.75, .30)), WARM, 24, .22, None, 0)]
            for i in range(6):
                q = f.at(u - .5 + i * .17, .78, .12 + k.rng.uniform(0, .25))
                k.tube(q, q + UP * k.rng.uniform(.05, .16), .02, None, 5, [(.35, .05, .08), (.4, .35, .3), (.05, .05, .06), (.5, .35, .1)][i % 4], PAINT, .7, True)
            c = f.at(u, 0, .95) # a stool
            k.lathe(c, [(.16, 0), (.03, .04), (.03, .44), (.19, .46), (.19, .52), (.001, .53)], 9, VELV, LEATHER, .4); k.col(c[0] - .17, c[0] + .17, 0, .5, c[2] - .17, c[2] + .17)
    # the rail of dresses, north
    for z in (23.0,):
        k.tube((-20.9, 1.85, Z + z), (-16.2, 1.85, Z + z), .02, None, 5, STEEL, METAL, .8)
        for x in (-20.9, -18.5, -16.2):
            k.tube((x, 0, Z + z), (x, 1.85, Z + z), .02, None, 5, STEEL, METAL, .8)
        x = -20.7
        while x < -16.4:
            c = [(.30, .02, .03), (.02, .02, .025), (.35, .27, .10), (.06, .05, .16), (.36, .34, .32), (.20, .02, .12)][int(k.rng.integers(6))]
            f = Frame((x, 0, Z + z), (1, 0, 0))
            L = k.rng.uniform(1.0, 1.5)
            k.fbox(f, -.20, .20, 1.80 - L, 1.66, -.035, .035, c, VELVET, .4, True, True)
            k.quad(f.at(-.20, 1.66, .035), f.at(.20, 1.66, .035), f.at(.03, 1.80, 0), f.at(-.03, 1.80, 0), c, VELVET, .4); k.quad(f.at(.20, 1.66, -.035), f.at(-.20, 1.66, -.035), f.at(-.03, 1.80, 0), f.at(.03, 1.80, 0), c, VELVET, .4)
            x += k.rng.uniform(.09, .30)
        k.col(-21, -16.1, 0, 1.8, Z + z - .25, Z + z + .25)
    # a sofa in the middle, a trunk, shoes
    k.box(-19.2, -17.2, 0, .42, Z + 25.6, Z + 26.4, (.10, .13, .11), LEATHER, .35); k.box(-19.2, -17.2, .42, .85, Z + 25.45, Z + 25.65, (.10, .13, .11), LEATHER, .35)
    for x in (-19.3, -17.25):
        k.box(x, x + .16, 0, .62, Z + 25.5, Z + 26.4, (.10, .13, .11), LEATHER, .35)
    k.col(-19.3, -17.1, 0, .85, Z + 25.45, Z + 26.4)
    k.solid_box(-15.6, -14.9, 0, .55, Z + 23.4, Z + 24.6, (.10, .06, .03), PLANKS, .3)
    for i in range(7):
        x, z = k.rng.uniform(-20.5, -15.5), k.rng.uniform(24.0, 25.2)
        k.box(x - .04, x + .04, 0, .06, Z + z - .12, Z + z + .12, [(.3, .02, .03), BLACK, (.4, .3, .1)][i % 3], PAINT, .7, None, i * 1.3)
    picture(k, k.wall("n"), 5.6, 1.75, .9, 1.35, "poster1", .16)
    # one lamp that burns whatever the board says
    k.lathe((-15.2, .55, Z + 24.0), [(.10, 0), (.05, .05), (.03, .30)], 8, BRASS, METAL, .8); k.lathe((-15.2, .85, Z + 24.0), [(.17, 0), (.10, .22)], 10, (.5, .10, .08), VELVET, .1)
    k.glow(*[V(-15.2, .86, Z + 24.0) + V(*q) for q in ((-.1, 0, -.1), (.1, 0, -.1), (.1, 0, .1), (-.1, 0, .1))], AMB, 5)
    k.point((-15.2, 1.15, Z + 24.0), (1, .35, .18), 18, .1); k.point((-18.2, 2.6, Z + 26.2), RED, 5, .1)
    k.marks.update(vanity=(-18.6, 0, Z + 28.7), dressing_in=(-15.4, 0, Z + 25.9), rail=(-18.4, 0, Z + 23.9))
    return k


def kitchen():
    x0, x1, z0, z1 = -23.4, -14.7, Z + 11.6, Z + 22.2
    k = Kit("kitchen", x0, x1, z0, z1, 3.3)
    holes = [("e", 5.6, 6.7, 2.13), ("w", 3.2, 4.6, 2.2)] # the door (z 17.2..18.3); the cold room (z 17.6..19.0)
    k.shell([(2.0, (.42, .44, .40), TILE, .7), (3.3, (.26, .25, .22), STUCCO, .15)], holes, ((.20, .19, .17), STUCCO, .1), ((.12, .12, .115), CHECK, .7))
    k.door_case("e", 5.6, 6.7, 2.13, STEEL, METAL, .5); k.door_case("w", 3.2, 4.6, 2.2, STEEL, METAL, .7, .16, .12)
    def bench(x, z, w, l, shelf=True):
        k.box(x, x + w, .86, .90, Z + z, Z + z + l, STEEL, METAL, .8)
        for a in (x + .04, x + w - .08):
            for b in (z + .04, z + l - .08):
                k.box(a, a + .04, 0, .86, Z + b, Z + b + .04, STEEL, METAL, .6)
        if shelf:
            k.box(x + .05, x + w - .05, .30, .33, Z + z + .05, Z + z + l - .05, STEEL, METAL, .6)
            for i in range(int(l * 3)):
                k.lathe((x + k.rng.uniform(.2, w - .2), .33, Z + z + .25 + i * .32), [(.10, 0), (.12, .16), (.11, .17)], 8, STEEL if i % 2 else (.10, .10, .10), METAL, .6)
        k.col(x, x + w, 0, .9, Z + z, Z + z + l)
    bench(-20.4, 14.6, 1.0, 2.6); bench(-20.4, 18.6, 1.0, 2.4); bench(-17.6, 19.6, 1.9, .8)
    # the range, along the north, and its hood
    n = k.wall("n")
    k.fbox(n, 1.0, 5.4, 0, .92, 0, .85, (.10, .10, .11), METAL, .6); k.col(x0 + 1.0, x0 + 5.4, 0, .92, z0, z0 + .85)
    for i in range(5):
        c = n.at(1.45 + i * .87, .93, .42)
        k.lathe(c, [(.17, 0), (.17, .03), (.10, .03)], 10, BLACK, PAINT, .3)
        if i in (0, 2, 3):
            k.lathe(c + UP * .03, [(.17, 0), (.18, .24), (.17, .24), (.001, .19)], 10, STEEL, METAL, .7)
        k.fbox(n, 1.15 + i * .87, 1.75 + i * .87, .22, .68, .85, .87, STEEL, METAL, .7)
    k.fbox(n, .8, 5.6, 2.05, 2.25, 0, 1.0, STEEL, METAL, .7)
    k.quad(n.at(.8, 2.25, 1.0), n.at(5.6, 2.25, 1.0), n.at(5.2, 3.3, .5), n.at(1.2, 3.3, .5), STEEL, METAL, .7)
    # pans over the bench
    k.tube((-19.9, 2.05, Z + 14.4), (-19.9, 2.05, Z + 21.2), .02, None, 5, STEEL, METAL, .7)
    for z in (14.6, 17.9, 21.0):
        k.tube((-19.9, 2.05, Z + z), (-19.9, 3.3, Z + z), .012, None, 4, STEEL, METAL, .6)
    for i in range(12):
        z = 14.8 + i * .52
        k.tube((-19.9, 1.72, Z + z), (-19.9, 2.05, Z + z), .010, None, 4, STEEL, METAL, .6)
        k.lathe((-19.9, 1.52, Z + z), [(.001, -.01), (.13, 0), (.16, .10)], 9, [(.35, .16, .07), STEEL, BLACK][i % 3], METAL, .7); k.lathe((-19.9, 1.52, Z + z), [(.155, .10), (.001, .02)], 9, BLACK, PAINT, .3)
    # sinks on the south, crates, a chopping block with a knife left in it
    s = k.wall("s")
    k.fbox(s, 1.0, 5.0, .70, .92, 0, .7, STEEL, METAL, .8); k.fbox(s, 1.1, 4.9, 0, .70, .05, .6, (.12, .12, .125), METAL, .4); k.col(x1 - 5.0, x1 - 1.0, 0, .92, z1 - .7, z1)
    for u in (1.8, 3.4):
        k.fbox(s, u, u + .9, .921, .925, .12, .58, BLACK, PAINT, .7); k.tube(s.at(u + .45, .92, .06), s.at(u + .45, 1.30, .06), .015, None, 5, STEEL, METAL, .9); k.tube(s.at(u + .45, 1.30, .06), s.at(u + .45, 1.24, .30), .013, None, 5, STEEL, METAL, .9)
    k.solid_box(-22.9, -22.2, 0, .85, Z + 20.3, Z + 21.0, (.22, .13, .06), PLANKS, .2)
    k.box(-22.6, -22.57, .82, 1.05, Z + 20.6, Z + 20.68, STEEL, METAL, .9)
    for (x, z, h) in ((-16.0, 12.3, .34), (-16.0, 12.35, .68), (-15.4, 12.4, .34)):
        k.box(x - .28, x + .28, h - .32, h, Z + z - .22, Z + z + .22, (.16, .09, .035), PLANKS, .2)
    k.col(-16.35, -15.1, 0, .7, Z + 11.9, Z + 12.6)
    # the board
    e = k.wall("e")
    k.fbox(e, 2.6, 4.4, 1.05, 2.15, 0, .14, (.11, .13, .12), METAL, .4)
    for i in range(4):
        u = 2.72 + i * .41
        k.lit(e, u, u + .34, 1.98, 2.09, .146, (1, 1, 1), .35, 0, "board%d" % i)
    k.lit(e, 3.02, 3.98, 1.10, 1.45, .146, (1, 1, 1), .3, 0, "meter")
    k.point(e.at(3.5, 2.45, .5), WARM, 16, .08); k.fbox(e, 3.3, 3.7, 2.50, 2.56, 0, .3, BLACK, PAINT, .4); k.lit(Frame(e.at(3.7, 2.495, .1), (0, -1, .0001)), 0, 0, 0, 0, 0, WARM, 0)
    k.marks["board"] = tuple(e.at(3.5, 0, .75)); k.marks["board_face"] = tuple(e.at(3.5, 1.7, .15))
    # lights: tubes on the mains, red on the battery
    for (x, z) in ((-19.9, 13.6), (-19.9, 20.2), (-16.4, 16.4)):
        k.box(x - .1, x + .1, 3.2, 3.28, Z + z - .62, Z + z + .62, (.6, .6, .58), PAINT, .3)
        k.glow(*[V(x, 3.19, Z + z) + V(*q) for q in ((-.05, 0, -.58), (.05, 0, -.58), (.05, 0, .58), (-.05, 0, .58))], COLD, 9, 0, None, POWER, x)
        k.second = getattr(k, "second", []) + [("POINT", V(x, 2.95, Z + z), COLD, 75, .18, None, 0)]
    k.point((-22.9, 2.75, Z + 16.9), (.3, .6, 1), 22, .08); k.lit(k.wall("w"), 3.3, 4.5, 2.45, 2.6, .05, (.3, .6, 1), 5, 0)
    k.point((-15.1, 2.7, Z + 15.2), RED, 14, .08); k.point((-18.0, 2.6, Z + 21.6), RED, 12, .08)
    # the cold room, seen through its door: rails, hooks, long shapes in sheets
    c0, c1 = -27.2, x0 - .4
    f = lambda a, b, n: k.quad(*a, *b) if False else None
    T = (.42, .46, .48)
    for (p, q, r, t) in (((c0, 0, 16.4), (c0, 0, 20.2), (c0, 2.6, 20.2), (c0, 2.6, 16.4)), ((c0, 0, 20.2), (c1, 0, 20.2), (c1, 2.6, 20.2), (c0, 2.6, 20.2)), ((c1, 0, 16.4), (c0, 0, 16.4), (c0, 2.6, 16.4), (c1, 2.6, 16.4)), ((c0, 0, 20.2), (c1, 0, 20.2), (c1, 0, 16.4), (c0, 0, 16.4)), ((c0, 2.6, 16.4), (c1, 2.6, 16.4), (c1, 2.6, 20.2), (c0, 2.6, 20.2))):
        pt = [V(a[0], a[1], Z + a[2]) for a in (p, q, r, t)]
        nrm = np.cross(pt[1] - pt[0], pt[3] - pt[0]); mid = sum(pt) / 4
        if np.dot(nrm, V((c0 + c1) / 2, 1.3, Z + 18.3) - mid) < 0:
            pt = [pt[1], pt[0], pt[3], pt[2]]
        k.quad(*pt, T, TILE, .8)
    for z0_, z1_ in ((16.4, 17.6), (19.0, 20.2)):
        k.quad((c1, 0, Z + z0_), (c1, 0, Z + z1_), (c1, 2.6, Z + z1_), (c1, 2.6, Z + z0_), T, TILE, .8)
    k.col(c0 - .3, c0, 0, 3, Z + 16.4, Z + 20.2, 1); k.col(c0, c1, 0, 3, Z + 20.2, Z + 20.5, 1); k.col(c0, c1, 0, 3, Z + 16.1, Z + 16.4, 1); k.col(c0, c1, 2.6, 3, Z + 16.4, Z + 20.2, 1)
    for i, (x, z) in enumerate(((-26.6, 17.0), (-26.6, 17.9), (-26.6, 18.8), (-26.6, 19.6), (-25.4, 16.9), (-25.4, 19.7))):
        k.tube((x, 2.2, Z + z), (x, 2.6, Z + z), .012, None, 4, STEEL, METAL, .7)
        k.lathe((x, 0, Z + z), [(.05, .28), (.13, .42), (.17, 1.0), (.23, 1.45), (.14, 1.72), (.12, 1.95), (.03, 2.2)], 9, (.45, .43, .40), VELVET, .15)
        k.col(x - .2, x + .2, 0, 2, Z + z - .2, Z + z + .2)
    k.point((-25.6, 2.35, Z + 18.3), (.45, .75, 1), 26, .1); k.glow(*[V(-25.6, 2.58, Z + 18.3) + V(*q) for q in ((-.1, 0, -.4), (.1, 0, -.4), (.1, 0, .4), (-.1, 0, .4))], (.5, .8, 1), 8)
    k.marks.update(cold=(-22.4, 0, Z + 18.3), cold_in=(-25.3, 0, Z + 18.3), kitchen_in=(-15.5, 0, Z + 17.75))
    return k


# ------------------------------------------------------------------------------------------------ 4: her office
def office():
    x0, x1, z0, z1 = 14.0, 24.4, Z + 2.0, Z + 11.4
    k = Kit("office", x0, x1, z0, z1, 3.5)
    holes = [("e", 4.0, 5.4, 2.13)] # the lift, z 6.0..7.4
    k.shell([(1.0, WOOD, PLANKS, .55), (3.5, (.030, .055, .050), PAPER, .25)], holes, ((.10, .06, .04), STUCCO, .1), ((.06, .032, .02), FLOOR, .7))
    k.door_case("e", 4.0, 5.4, 2.13, BRASS, METAL, .8, .1)
    for s in "nsew":
        k.trim(s, 0, .18, .04, DARK, PAINT, .6); k.trim(s, .98, 1.05, .05, DARK, PAINT, .7); k.trim(s, 3.3, 3.5, .1, DARK, PAINT, .5)
    k.box(16.2, 21.8, 0, .012, Z + 4.2, Z + 9.4, (.13, .012, .016), VELVET, .1); k.box(16.45, 21.55, 0, .016, Z + 4.45, Z + 9.15, (.05, .025, .03), VELVET, .1)
    # the long window over the floor
    w = k.wall("w")
    k.fbox(w, 1.6, 7.8, .95, 1.05, 0, .16, BRASS, METAL, .7); k.fbox(w, 1.6, 7.8, 2.85, 2.95, 0, .16, BRASS, METAL, .7)
    k.lit(w, 1.7, 7.7, 1.05, 2.85, .03, (1, 1, 1), 1.0, 5.0, "window")
    for i in range(4):
        k.fbox(w, 1.65 + i * 2.0, 1.72 + i * 2.0, 1.05, 2.85, 0, .12, BRASS, METAL, .7)
    k.drape(w, .7, 1.6, .05, 3.2, .04, VELV); k.drape(w, 7.8, 8.7, .05, 3.2, .04, VELV)
    # the desk before it, a chair, a lamp, a telephone, papers
    k.box(16.6, 17.5, .74, .80, Z + 5.6, Z + 7.8, DARK, PAINT, .8); k.box(16.7, 17.4, .10, .74, Z + 5.7, Z + 6.3, WOOD, PLANKS, .6); k.box(16.7, 17.4, .10, .74, Z + 7.1, Z + 7.7, WOOD, PLANKS, .6); k.col(16.6, 17.5, 0, .8, Z + 5.6, Z + 7.8)
    k.box(15.4, 15.95, .40, .52, Z + 6.4, Z + 7.0, VELV, LEATHER, .5); k.box(15.32, 15.45, .52, 1.35, Z + 6.38, Z + 7.02, VELV, LEATHER, .5); k.lathe((15.65, 0, Z + 6.7), [(.28, 0), (.04, .08), (.04, .40)], 8, BRASS, METAL, .8); k.col(15.35, 15.95, 0, 1.3, Z + 6.4, Z + 7.0)
    k.lathe((17.2, .80, Z + 5.95), [(.10, 0), (.02, .03), (.02, .32)], 8, BRASS, METAL, .8); k.box(17.08, 17.32, 1.10, 1.18, Z + 5.72, Z + 6.18, (.02, .16, .08), GLASS, .8)
    k.glow(*[V(17.2, 1.095, Z + 5.95) + V(*q) for q in ((-.1, 0, -.2), (.1, 0, -.2), (.1, 0, .2), (-.1, 0, .2))], WARM, 7); k.spot((17.2, 1.08, Z + 5.95), (17.2, 0, Z + 5.95), WARM, 22, 150)
    k.glow((16.75, .803, Z + 6.9), (17.02, .803, Z + 6.78), (17.10, .803, Z + 6.98), (16.83, .803, Z + 7.1), (1, .95, .85), .25, 0, "note"); k.box(16.9, 17.15, .80, .87, Z + 7.3, Z + 7.55, BLACK, PAINT, .8)
    k.marks["desk"] = (18.05, 0, Z + 6.7)
    # the Sire, in oils, over the fire
    n = k.wall("n")
    k.fbox(n, 3.6, 6.8, 0, 1.25, 0, .42, (.10, .10, .10), STONE, .7); k.fbox(n, 3.4, 7.0, 1.25, 1.33, 0, .5, (.12, .12, .12), STONE, .8); k.fbox(n, 4.4, 6.0, 0, .85, .42, .43, BLACK, PAINT, .1); k.col(x0 + 3.4, x0 + 7.0, 0, 1.3, z0, z0 + .5)
    for i in range(7):
        u = 4.7 + i * .16
        k.glow(n.at(u, .05, .46), n.at(u + .17, .05, .46), n.at(u + .10, .30 + .12 * (i % 3), .46), n.at(u + .06, .30 + .12 * (i % 3), .46), (1, .35, .06), 7, 0, None, FIRE, i * 1.7)
    k.point(n.at(5.2, .35, .75), (1, .38, .10), 40, .12)
    picture(k, n, 5.2, 2.36, 1.32, 1.85, "isolde", .55, BRASS, 0)
    k.spot(n.at(5.2, 3.35, .7), n.at(5.2, 2.2, 0), WARM, 12, 70)
    for u in (3.0, 7.4):
        sconce(k, n, u, 1.95, AMB, 7)
    # shelves of records and books, a safe standing open, a couch, a trolley of bottles
    s = k.wall("s")
    k.fbox(s, .6, 5.6, 0, 2.7, 0, .06, DARK, PAINT, .4)
    for v in (0, .52, 1.04, 1.56, 2.08, 2.66):
        k.fbox(s, .6, 5.6, v, v + .04, 0, .38, WOOD, PAINT, .6)
        if v < 2.6:
            u = .68
            while u < 5.45:
                b, h = k.rng.uniform(.025, .07), k.rng.uniform(.27, .42)
                if k.rng.random() > .08:
                    k.fbox(s, u, u + b, v + .04, v + .04 + h, .06, .30, [(.16, .03, .02), (.03, .06, .05), (.18, .12, .05), (.04, .04, .07), (.24, .20, .15)][int(k.rng.integers(5))], PAINT, .3, False)
                u += b + .006
    k.col(x1 - 5.6, x1 - .6, 0, 2.7, z1 - .4, z1)
    k.fbox(s, 7.0, 8.0, 0, 1.2, 0, .7, (.06, .07, .065), METAL, .5); k.rect(s, 7.12, 7.88, .15, 1.08, .705, BLACK, PAINT, .1); k.box(16.12, 16.20, .1, 1.12, Z + 9.85, Z + 10.65, (.06, .07, .065), METAL, .6); k.col(x1 - 8.3, x1 - 7.0, 0, 1.2, z1 - 1.4, z1)
    for i in range(4):
        k.fbox(s, 7.18 + i * .16, 7.30 + i * .16, .16, .34, .70, .72, (.30, .24, .08), PAINT, .3)
    k.marks["safe"] = (16.9, 0, Z + 9.75)
    k.box(22.9, 23.8, 0, .43, Z + 8.0, Z + 10.4, (.05, .03, .05), LEATHER, .5); k.box(23.7, 24.0, .43, 1.0, Z + 8.0, Z + 10.4, (.05, .03, .05), LEATHER, .5); k.col(22.9, 24.4, 0, 1, Z + 8.0, Z + 10.4)
    k.box(22.4, 23.0, .74, .77, Z + 3.0, Z + 4.0, BRASS, METAL, .9); k.box(22.4, 23.0, .25, .28, Z + 3.0, Z + 4.0, BRASS, METAL, .9); k.col(22.4, 23.0, 0, .8, Z + 3.0, Z + 4.0)
    for i in range(6):
        bottle(k, (22.55 + .15 * (i % 3), .77, Z + 3.2 + .3 * (i // 3)), .3, (.25, .01, .01) if i % 2 else None)
    for (x, z) in ((22.43, 3.03), (22.97, 3.03), (22.43, 3.97), (22.97, 3.97)):
        k.tube((x, 0, Z + z), (x, .9, Z + z), .012, None, 5, BRASS, METAL, .9)
    k.point((19.2, 2.9, Z + 6.8), (1, .35, .22), 16, .15)
    k.marks.update(office_in=(23.4, 0, Z + 6.7), fire=(19.2, 0, Z + 3.4))
    return k


# ------------------------------------------------------------------------------------------------ 5: below
def cellar():
    x0, x1, z0, z1 = 14.0, 29.0, Z + 18.0, Z + 38.0
    k = Kit("cellar", x0, x1, z0, z1, 4.4)
    holes = [("n", 6.8, 8.2, 2.13), ("s", 5.7, 9.3, 3.2)] # the lift; the gate
    k.shell([(4.4, (.42, .33, .30), BRICK, .35)], holes, ((.20, .16, .15), BRICK, .2), ((.16, .15, .14), STONE, .7))
    k.door_case("n", 6.8, 8.2, 2.13, STEEL, METAL, .5)
    ST = (.26, .25, .23)
    # pillars and arches
    for x in (18.4, 24.6):
        for z in (22.6, 28.0, 33.4):
            k.box(x - .36, x + .36, 0, 2.5, Z + z - .36, Z + z + .36, ST, STONE, .35); k.box(x - .46, x + .46, 0, .28, Z + z - .46, Z + z + .46, ST, STONE, .4); k.box(x - .46, x + .46, 2.5, 2.7, Z + z - .46, Z + z + .46, ST, STONE, .3)
            k.col(x - .42, x + .42, 0, 4.4, Z + z - .42, Z + z + .42, 2)
    n = 10
    for z in (22.6, 28.0, 33.4):
        for (a, b) in ((14.0, 18.4), (18.4, 24.6), (24.6, 29.0)):
            c, r = (a + b) / 2, (b - a) / 2 - .3
            P = [(c - r * math.cos(math.pi * i / n), 2.7 + 1.45 * math.sin(math.pi * i / n)) for i in range(n + 1)]
            for (xa, ya), (xb, yb) in zip(P, P[1:]):
                k.quad((xa, ya, Z + z + .32), (xb, yb, Z + z + .32), (xb, 4.4, Z + z + .32), (xa, 4.4, Z + z + .32), ST, BRICK, .3)
                k.quad((xb, yb, Z + z - .32), (xa, ya, Z + z - .32), (xa, 4.4, Z + z - .32), (xb, 4.4, Z + z - .32), ST, BRICK, .3)
                k.quad((xa, ya, Z + z - .32), (xb, yb, Z + z - .32), (xb, yb, Z + z + .32), (xa, ya, Z + z + .32), ST, STONE, .3)
    # those they keep: two rows of narrow beds
    for i, z in enumerate((20.6, 25.2, 30.6)):
        lying(k, 15.4, Z + z, math.pi / 2); lying(k, 27.6, Z + z, -math.pi / 2)
    lying(k, 15.4, Z + 35.4, math.pi / 2)
    # the tanks, on the east: glass, lit from behind, half full
    for z in (22.9, 27.9, 33.2, 35.4):
        k.lathe((27.9, 0, Z + z), [(.55, 0), (.55, .25), (.48, .28)], 14, STEEL, METAL, .7); k.lathe((27.9, 0, Z + z), [(.48, .28), (.48, 1.75), (.48, 2.35)], 14, (.10, .015, .015), GLASS, 1); k.lathe((27.9, 0, Z + z), [(.55, 2.35), (.55, 2.55), (.12, 2.7), (.08, 4.4)], 14, STEEL, METAL, .7)
        for i in range(14):
            a0, a1 = math.tau * i / 14, math.tau * (i + 1) / 14
            p, q = V(math.cos(a0) * .488, 0, math.sin(a0) * .488) + V(27.9, 0, Z + z), V(math.cos(a1) * .488, 0, math.sin(a1) * .488) + V(27.9, 0, Z + z)
            k.glow(q + UP * .30, p + UP * .30, p + UP * 1.7, q + UP * 1.7, (1, .02, .015), .85, 5.5, None, 8, z)
        k.col(27.3, 28.5, 0, 3, Z + z - .6, Z + z + .6)
        k.tube((27.9, 3.6, Z + z), (28.9, 3.6, Z + z), .05, None, 6, (.30, .16, .08), METAL, .6)
    k.tube((28.7, 3.6, Z + 19), (28.7, 3.6, Z + 37.5), .08, None, 7, (.30, .16, .08), METAL, .6); k.tube((14.3, 3.4, Z + 18.2), (14.3, 3.4, Z + 37.8), .06, None, 7, STEEL, METAL, .4)
    # a clerk's table by the lift, with the list; barrels
    k.box(16.3, 17.7, .74, .79, Z + 18.7, Z + 19.4, WOOD, PLANKS, .4); k.col(16.3, 17.7, 0, .8, Z + 18.7, Z + 19.4)
    for x in (16.4, 17.55):
        for z in (18.8, 19.3):
            k.box(x, x + .06, 0, .74, Z + z - .03, Z + z + .03, WOOD, PLANKS, .3)
    k.glow((16.7, .795, Z + 19.25), (17.1, .795, Z + 19.25), (17.1, .795, Z + 18.95), (16.7, .795, Z + 18.95), (1, .95, .85), .35, 0, "list"); k.lathe((17.4, .79, Z + 19.0), [(.05, 0), (.03, .10)], 6, CREAM, PAINT, .3); k.neon((17.4, .89, Z + 19.0), (17.4, .94, Z + 19.0), .012, AMB, 9, 0, FIRE); k.point((17.4, 1.12, Z + 19.0), AMB, 14, .05)
    k.marks["ledger"] = (17.0, 0, Z + 20.0)
    for (x, z) in ((20.2, 18.9), (15.0, 33.0), (15.0, 23.0), (28.3, 18.8)):
        k.lathe((x, 0, Z + z), [(.27, 0), (.36, .45), (.27, .92), (.001, .90)], 12, (.14, .075, .035), PLANKS, .3)
        for h, r in ((.14, .305), (.76, .315)):
            k.lathe((x, 0, Z + z), [(r, h), (r + .006, h + .06)], 12, (.10, .08, .07), METAL, .5)
        k.col(x - .32, x + .32, 0, .92, Z + z - .32, Z + z + .32)
    # lamps in cages; candles before the gate
    for (x, z) in ((21.5, 20.4), (21.5, 25.3), (21.5, 30.7)):
        k.tube((x, 3.0, Z + z), (x, 4.4, Z + z), .012, None, 4, BLACK, PAINT, .4); k.lathe((x, 2.85, Z + z), [(.20, 0), (.05, .16)], 10, (.05, .07, .06), PAINT, .5)
        k.glow(*[V(x, 2.86, Z + z) + V(*q) for q in ((-.10, 0, -.10), (.10, 0, -.10), (.10, 0, .10), (-.10, 0, .10))], AMB, 9, 0, None, 7 if z > 30 else STEADY); k.spot((x, 2.84, Z + z), (x, 0, Z + z), (1, .62, .32), 150, 140)
    for s in (-1, 1):
        for i in range(9):
            x, z = 21.5 + s * (2.15 + .22 * (i % 4)), 37.6 - .2 * (i // 4) - .1 * (i % 2)
            h = .08 + .05 * ((i * 5) % 4)
            k.tube((x, 0, Z + z), (x, h, Z + z), .028, None, 5, CREAM, PAINT, .4, True); k.neon((x, h, Z + z), (x, h + .05, Z + z), .010, AMB, 9, 0, FIRE, i)
        k.point((21.5 + s * 2.4, .45, Z + 37.2), AMB, 22, .08)
        k.point((27.0, 1.2, Z + 28.5 + s * 5.5), RED, 26, .2)
    # the tunnel under the street, towards the cathedral
    t0, t1, t2 = 19.7, 23.3, 56.0
    R = (.20, .18, .17)
    k.quad((t0, 0, Z + t2), (t1, 0, Z + t2), (t1, 0, Z + 38), (t0, 0, Z + 38), (.10, .095, .09), STONE, .85)
    k.quad((t0, 0, Z + t2), (t0, 0, Z + 38), (t0, 2.2, Z + 38), (t0, 2.2, Z + t2), R, BRICK, .4); k.quad((t1, 0, Z + 38), (t1, 0, Z + t2), (t1, 2.2, Z + t2), (t1, 2.2, Z + 38), R, BRICK, .4)
    P = [((t0 + t1) / 2 - 1.8 * math.cos(math.pi * i / 8), 2.2 + 1.0 * math.sin(math.pi * i / 8)) for i in range(9)]
    for (xa, ya), (xb, yb) in zip(P, P[1:]):
        k.quad((xa, ya, Z + t2), (xa, ya, Z + 38), (xb, yb, Z + 38), (xb, yb, Z + t2), R, BRICK, .4)
    k.quad((t0, 0, Z + t2), (t1, 0, Z + t2), (t1, 3.2, Z + t2), (t0, 3.2, Z + t2), BLACK, PAINT, 0) if False else None
    k.quad((t1, 0, Z + t2), (t0, 0, Z + t2), (t0, 3.2, Z + t2), (t1, 3.2, Z + t2), (.02, .02, .02), PAINT, 0)
    k.point((21.5, 2.3, Z + 54.5), (.55, .70, 1), 120, .3); k.point((21.5, 1.6, Z + 45.0), (.4, .5, .8), 7, .1)
    k.lit(k.wall("s"), 6.6, 8.4, 3.35, 4.1, .06, (1, 1, 1), .35, 0, "gate")
    k.col(t0 - .3, t0, 0, 4, Z + 38, Z + t2, 1); k.col(t1, t1 + .3, 0, 4, Z + 38, Z + t2, 1); k.col(t0, t1, 0, 4, Z + t2, Z + t2 + .3, 1); k.col(t0, t1, 3.2, 3.6, Z + 38, Z + t2, 1)
    k.marks.update(cellar_in=(21.5, 0, Z + 19.2), cellar_mid=(21.5, 0, Z + 27.5), gate=(21.5, 0, Z + 36.6), tunnel=(21.5, 0, Z + 50.5), ruth=(19.6, 0, Z + 35.0))
    return k


ALL = [hall, floor, corridor, dressing, kitchen, office, cellar]
if __name__ == "__main__":
    for r in ALL:
        k = r()
        print(k.name, "quads", len(k.solid), "tris", len(k.solid) * 2, "glow", len(k.glows), "lamps", len(k.lamps), "cols", len(k.cols), {n: tuple(round(float(c), 2) for c in m) for n, m in k.marks.items()})
