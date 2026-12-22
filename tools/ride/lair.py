"""Dominic's cellar under a clock repair shop, built with The Lantern's kit (tools/club/kit.py) at z 300, where the bake
wants it; pack.py moves it to z -1000, where the game has it. x -5..5, z 300..311, a ramp up to the yard beyond."""
import math, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../club"))
from kit import *
import papers as pics

PIC = 17  # (a paper from papers.jpg: the colour holds the place in it)
Z = 300.0
WARM, AMB, MOON = (1, .72, .42), (1, .50, .16), (.42, .58, 1)
WOOD, DARK, STEEL, IRON, BRASS, BLACK = (.16, .085, .045), (.065, .036, .024), (.40, .41, .42), (.10, .10, .105), (.62, .42, .16), (.02, .019, .02)
CLOTH = (.13, .13, .11)


def paper(k, f, u, v, w, name, d=.004, tilt=0.0, h=None):
    """A sheet pinned to a wall; `tilt` in radians."""
    x0, y0, x1, y1 = pics.AT[name]
    h = h or w * (y1 - y0) / (x1 - x0)
    c, s = math.cos(tilt), math.sin(tilt)
    at = lambda a, b: f.at(u + a * c - b * s, v + a * s + b * c, d)
    pts = [at(-w / 2, -h / 2), at(w / 2, -h / 2), at(w / 2, h / 2), at(-w / 2, h / 2)]
    sheet(k, pts, name)
    k.tube(at(0, h / 2 - .008), at(0, h / 2 - .008) + f.n * .012, .006, .005, 5, (.5, .02, .015), PAINT, .7, True)


def sheet(k, pts, name):
    k.solid.append((np.array(pts, float), ("pic", name), PIC, .12))


def flat(k, x, y, z, w, name, yaw, h=None):
    """A sheet lying on a table: read by somebody who looks towards `yaw`."""
    x0, y0, x1, y1 = pics.AT[name]
    h = h or w * (y1 - y0) / (x1 - x0)
    fw, r = V(math.sin(yaw), 0, math.cos(yaw)), V(-math.cos(yaw), 0, math.sin(yaw))
    c = V(x, y, z)
    sheet(k, [c - r * w / 2 - fw * h / 2, c + r * w / 2 - fw * h / 2, c + r * w / 2 + fw * h / 2, c - r * w / 2 + fw * h / 2], name)


def clock(k, f, u, v, r, name, tint=WOOD):
    n = 18
    P = [f.at(u + math.sin(math.tau * i / n) * r, v + math.cos(math.tau * i / n) * r, 0) for i in range(n + 1)]
    for a, b in zip(P, P[1:]):
        k.quad(b, a, a + f.n * .07, b + f.n * .07, tint, PLANKS, .5)
        ia, ib = f.at(u, v) + (a - f.at(u, v)) * .86 + f.n * .055, f.at(u, v) + (b - f.at(u, v)) * .86 + f.n * .055
        k.quad(ib, b + f.n * .07, a + f.n * .07, ia, BRASS, METAL, .8)
    x0, y0, x1, y1 = pics.AT[name]
    q = r * .88 * 1.0
    # (an eight-cornered face out of four quads would need its own places in the picture: a square one behind the ring does)
    sheet(k, [f.at(u - q, v - q, .045), f.at(u + q, v - q, .045), f.at(u + q, v + q, .045), f.at(u - q, v + q, .045)], name)


def lantern(k, x, y, z, s=1.0, lit=False, hang=False):
    """A lamplighter's hand lantern in brass."""
    L = lambda pr, n, t, m=METAL, g=.7: k.lathe((x, y, z), [(a * s, b * s) for a, b in pr], n, t, m, g)
    L([(.075, 0), (.085, .012), (.085, .035), (.055, .05)], 8, BRASS)
    L([(.055, .05), (.066, .12), (.055, .20)], 8, (.42, .30, .12) if lit else (.10, .11, .10), GLASS, .85)
    L([(.075, .20), (.080, .212), (.045, .26), (.030, .27), (.030, .30), (.001, .315)], 8, BRASS)
    for i in range(4):
        a = math.tau * i / 4 + .4
        k.tube((x + math.cos(a) * .072 * s, y + .035 * s, z + math.sin(a) * .072 * s), (x + math.cos(a) * .070 * s, y + .21 * s, z + math.sin(a) * .070 * s), .004 * s, None, 4, BRASS, METAL, .7)
    p = [(x - .07 * s, y + .22 * s, z), (x - .055 * s, y + .34 * s, z), (x, y + .39 * s, z), (x + .055 * s, y + .34 * s, z), (x + .07 * s, y + .22 * s, z)]
    for a, b in zip(p, p[1:]):
        k.tube(a, b, .004 * s, None, 4, BRASS, METAL, .7)
    if lit:
        c = V(x, y + .11 * s, z)
        for a in range(4):
            r = V(math.cos(a * math.pi / 2), 0, math.sin(a * math.pi / 2)) * .014 * s
            t = V(-r[2], 0, r[0])
            k.glow(c - t + r * .3, c + t + r * .3, c + UP * .05 * s, c + UP * .05 * s, AMB, 9, 0, None, FIRE, x)
        k.point((x, y + .14 * s, z), AMB, 26, .03)


def tyre(k, x, z, r, y=0.0, lean=0.0):
    n = 20
    for i in range(n):
        a, b = math.tau * i / n, math.tau * (i + 1) / n
        P = lambda t, q, w: V(x + w + lean * (math.sin(t) * q + q), r + math.sin(t) * q + y, z + math.cos(t) * q)
        for (q0, w0), (q1, w1) in zip([(r - .10, .05), (r - .02, .06), (r, .0), (r - .02, -.06), (r - .10, -.05)], [(r - .02, .06), (r, .0), (r - .02, -.06), (r - .10, -.05), (r - .10, .05)]):
            k.quad(P(a, q0, w0), P(b, q0, w0), P(b, q1, w1), P(a, q1, w1), (.03, .03, .03), PAINT, .25)


def heap(k, x, z, r, h, tint, seed=1):
    """The sheet that was over the bike."""
    n, m = 22, 7
    R = np.random.default_rng(seed)
    ph = R.uniform(0, 6, 6)
    def P(i, j):
        a, q = math.tau * i / n, j / m
        rr = r * q * (1 + .20 * math.sin(3 * a + ph[0]) + .10 * math.sin(7 * a + ph[1]) * q)
        y = h * (1 - q ** 1.6) * (.75 + .3 * math.sin(2 * a + ph[2])) + .035 * math.sin(9 * a + ph[3] + q * 3) * math.sin(q * 3.1) + .012
        return V(x + math.cos(a) * rr * 1.35, max(y, .008), z + math.sin(a) * rr)
    for i in range(n):
        for j in range(m):
            k.quad(P(i, j + 1), P(i, j), P(i + 1, j), P(i + 1, j + 1), tint, VELVET, .1)


def blade(k, a, b, w, up, tint=STEEL):
    """A knife or a stake of silver lying or hanging from a to b, its flat towards `up`."""
    a, b, up = V(*a), V(*b), norm(V(*up))
    ax = norm(b - a)
    s = np.cross(up, ax) * w / 2
    L = np.linalg.norm(b - a)
    g = a + ax * L * .32
    k.tube(a, g, .012, .011, 6, DARK, PLANKS, .5, True, True)
    k.quad(g - s * 2, g + s * 2, g + s * 2 + ax * .012, g - s * 2 + ax * .012, BRASS, METAL, .8)
    k.quad(g - s, g + up * .004, b - ax * w * 1.4 + up * .003, b - ax * w * 1.4 - s, (.72, .73, .75), METAL, .92)
    k.quad(g + up * .004, g + s, b - ax * w * 1.4 + s, b - ax * w * 1.4 + up * .003, (.72, .73, .75), METAL, .92)
    k.quad(b - ax * w * 1.4 - s, b - ax * w * 1.4 + s, b, b, (.72, .73, .75), METAL, .92)


def lair():
    k = Kit("lair", -5.0, 5.0, Z, Z + 11.0, 3.05)
    DOOR = (1.75, 4.65, 2.55)  # along the far wall: x 3.25 .. 0.35
    holes = [("s", *DOOR)]
    BR = (.42, .27, .20)
    k.shell([(3.05, BR, BRICK, .16)], holes, ((.12, .085, .06), PLANKS, .15), ((.36, .345, .33), CONCRETE, .50), thick=.5, cell=2.5)
    for s in "nwe":  # damp, a concrete footing
        k.trim(s, 0, .22, .05, (.26, .25, .24), CONCRETE, .3)
    # joists, one steel beam across, pipes
    for i in range(12):
        z = Z + .45 + i * .92
        k.box(-5, 5, 2.83, 3.05, z - .05, z + .05, (.17, .115, .075), PLANKS, .15, True)
    k.box(-5, 5, 2.62, 2.83, Z + 5.4, Z + 5.62, (.13, .055, .035), RUST, .3, True)
    for y, x, r, t in ((2.52, -4.86, .045, (.24, .12, .07)), (2.40, -4.87, .028, (.32, .20, .12)), (2.56, 4.85, .055, (.20, .19, .18))):
        k.tube((x, y, Z), (x, y, Z + 11), r, None, 8, t, RUST, .3)
    k.tube((-4.3, 2.75, Z + .1), (-4.3, 2.75, Z + 10.9), .012, None, 5, BLACK, PAINT, .4)
    # two posts
    for z in (3.2, 8.2):
        k.box(-1.15, -.97, 0, 2.62 if z < 6 else 2.83, Z + z - .09, Z + z + .09, (.20, .13, .085), PLANKS, .2)

    # ---- the bench along the west wall
    w = k.wall("w")  # (u runs from z 311 to 300)
    U = lambda z: 11.0 - z
    for i in range(4):
        k.box(-4.98 + i * .19, -4.80 + i * .19, .84, .90, Z + 2.0, Z + 6.6, tuple(c * (.9 + .12 * (i % 2)) for c in WOOD), PLANKS, .35)
    k.box(-4.24, -4.20, .70, .90, Z + 2.0, Z + 6.6, WOOD, PLANKS, .3)
    for z in (2.1, 4.3, 6.5):
        k.box(-4.32, -4.22, 0, .84, Z + z - .05, Z + z + .05, WOOD, PLANKS, .3)
    k.box(-4.95, -4.3, .22, .26, Z + 2.1, Z + 6.5, DARK, PLANKS, .2)
    for i, (z, wd, h, t) in enumerate(((2.5, .5, .34, (.15, .11, .06)), (3.1, .44, .26, (.10, .12, .09)), (3.75, .6, .30, (.17, .12, .07)), (4.8, .5, .36, (.10, .04, .03)), (5.5, .62, .24, (.16, .13, .08)))):
        k.box(-4.86, -4.42, .26, .26 + h, Z + z - wd / 2, Z + z + wd / 2, t, PLANKS if i % 2 == 0 else PAINT, .3)
    k.solid_box(-5, -4.2, 0, .02, Z + 2.0, Z + 6.6, DARK, PLANKS, .2)
    # the board over it, tools and blades in a row
    k.fbox(w, U(6.5), U(2.1), 1.12, 2.02, 0, .03, (.13, .10, .07), PLANKS, .2)
    zs = np.linspace(2.35, 4.0, 7)
    for i, z in enumerate(zs):
        L = (.46, .40, .52, .44, .36, .50, .42)[i]
        blade(k, (-4.955, 1.90, Z + z), (-4.955, 1.90 - L, Z + z), (.05, .035, .05, .06, .03, .05, .035)[i], (1, 0, 0))
    for i in range(7):  # stakes
        z = 4.32 + i * .075
        k.tube((-4.945, 1.86, Z + z), (-4.945, 1.52, Z + z), .017, .015, 6, (.24, .14, .075), PLANKS, .2, False, True)
        k.tube((-4.945, 1.52, Z + z), (-4.945, 1.42, Z + z), .015, .002, 6, (.10, .05, .03), PLANKS, .2)
    k.box(-4.97, -4.92, 1.66, 1.70, Z + 4.25, Z + 4.85, DARK, LEATHER, .4)
    for i, (z, L) in enumerate(((5.1, .34), (5.25, .28), (5.42, .36), (5.62, .30))):  # hammer, pliers, spanners
        k.tube((-4.95, 1.9, Z + z), (-4.95, 1.9 - L, Z + z), .012, None, 5, (.20, .10, .05) if i % 2 == 0 else STEEL, PLANKS if i % 2 == 0 else METAL, .5)
        k.box(-4.975, -4.93, 1.86, 1.92, Z + z - .055, Z + z + .055, STEEL, METAL, .6)
    k.tube((-4.94, 1.84, Z + 6.05), (-4.94, 1.60, Z + 6.05), .10, .10, 14, (.03, .03, .03), PAINT, .3)
    # on the bench: rounds, their box, a press, a vice, the sword's cloth, a tin of oil, a mug
    top = .902
    k.box(-4.72, -4.28, top, top + .012, Z + 3.35, Z + 4.45, (.20, .17, .12), VELVET, .1)
    r = k.rng
    for i in range(12):
        a, b = divmod(i, 6)
        x, z = -4.40 + a * .045, 3.42 + b * .032
        k.tube((x, top + .012, Z + z), (x, top + .030, Z + z), .0055, None, 7, (.62, .42, .16), METAL, .85)
        k.tube((x, top + .030, Z + z), (x, top + .041, Z + z), .0052, .002, 7, (.80, .81, .84), METAL, .95, True)
    for i in range(7):
        x, z, a = -4.36 + r.uniform(-.05, .05), 3.72 + r.uniform(-.06, .07), r.uniform(0, 3)
        d = V(math.cos(a), 0, math.sin(a))
        p = V(x, top + .018, Z + z)
        k.tube(p, p + d * .018, .0055, None, 7, (.62, .42, .16), METAL, .85, False, True)
        k.tube(p + d * .018, p + d * .029, .0052, .002, 7, (.80, .81, .84), METAL, .95, True)
    bx = Frame((-4.55, top, Z + 3.05), (1, 0, .12))
    k.fbox(bx, -.13, .13, 0, .075, -.06, .06, (.30, .06, .04), PAINT, .3, False, True)
    sheet(k, [bx.at(-.125, .005, .0605), bx.at(.125, .005, .0605), bx.at(.125, .070, .0605), bx.at(-.125, .070, .0605)], "label")
    bx = Frame((-4.62, top, Z + 2.72), (1, 0, -.2))
    k.fbox(bx, -.13, .13, 0, .075, -.06, .06, (.30, .06, .04), PAINT, .3, False, True)
    sheet(k, [bx.at(-.125, .005, .0605), bx.at(.125, .005, .0605), bx.at(.125, .070, .0605), bx.at(-.125, .070, .0605)], "label")
    k.box(-4.75, -4.50, top, top + .03, Z + 5.53, Z + 5.78, IRON, PAINT, .5)  # the press
    k.tube((-4.68, top, Z + 5.65), (-4.68, top + .42, Z + 5.65), .022, None, 8, (.12, .16, .13), PAINT, .6, True)
    k.box(-4.74, -4.52, top + .30, top + .36, Z + 5.60, Z + 5.70, (.12, .16, .13), PAINT, .6)
    k.tube((-4.56, top + .30, Z + 5.65), (-4.56, top + .14, Z + 5.65), .012, None, 7, STEEL, METAL, .9)
    k.tube((-4.66, top + .40, Z + 5.65), (-4.40, top + .55, Z + 5.58), .010, None, 6, STEEL, METAL, .8)
    k.lathe((-4.39, top + .535, Z + 5.58), [(.001, 0), (.022, .012), (.022, .030), (.001, .042)], 8, (.05, .02, .02), PAINT, .7)
    k.box(-4.42, -4.20, top, top + .05, Z + 6.0, Z + 6.2, IRON, PAINT, .5); k.box(-4.34, -4.28, top + .05, top + .16, Z + 5.98, Z + 6.22, IRON, PAINT, .5); k.box(-4.26, -4.20, top + .05, top + .16, Z + 5.98, Z + 6.22, IRON, PAINT, .5)
    k.tube((-4.20, top + .09, Z + 6.1), (-4.02, top + .09, Z + 6.1), .013, None, 7, STEEL, METAL, .8); k.tube((-4.04, top - .01, Z + 6.1), (-4.04, top + .19, Z + 6.1), .007, None, 6, STEEL, METAL, .8)
    k.lathe((-4.80, top, Z + 4.70), [(.04, 0), (.04, .11), (.012, .15), (.008, .21), (.001, .212)], 10, (.16, .05, .03), PAINT, .6)
    k.lathe((-4.36, top, Z + 4.72), [(.038, 0), (.040, .085), (.034, .085), (.032, .02), (.001, .02)], 12, (.46, .44, .38), PAINT, .7)
    k.tube((-4.36, top + .070, Z + 4.76), (-4.36, top + .040, Z + 4.79), .006, None, 5, (.46, .44, .38), PAINT, .7); k.tube((-4.36, top + .040, Z + 4.79), (-4.36, top + .018, Z + 4.757), .006, None, 5, (.46, .44, .38), PAINT, .7)
    # clock works he mends for his rent
    for i in range(6):
        x, z, q = -4.45 + r.uniform(-.12, .16), 2.28 + r.uniform(-.14, .22), r.uniform(.018, .05)
        k.tube((x, top, Z + z), (x, top + .006, Z + z), q, None, 12, BRASS, METAL, .85, True)
    # Tess's note and the photograph, by the lamp: pinned to the board, low
    paper(k, w, U(4.98), 1.33, .20, "note", .034, .05)
    paper(k, w, U(5.30), 1.34, .26, "photo", .036, -.06)

    # ---- the one lamp, on its wire over the bench
    LX, LY, LZ = -4.12, 1.98, Z + 4.35
    k.tube((LX, 3.0, LZ), (LX, LY + .16, LZ), .006, None, 5, BLACK, PAINT, .4)
    k.lathe((LX, LY - .02, LZ), [(.165, 0), (.155, .035), (.07, .12), (.03, .15), (.022, .20), (.001, .205)], 16, (.03, .09, .06), PAINT, .7)
    k.lathe((LX, LY - .02, LZ), [(.022, .15), (.065, .115), (.150, .032), (.163, .001)][::-1], 16, (.60, .58, .50), PAINT, .4)
    k.lathe((LX, LY - .035, LZ), [(.001, 0), (.026, .015), (.030, .04), (.016, .08)], 10, (.9, .8, .6), GLASS, .9)
    for i in range(6):
        a, b = math.tau * i / 6, math.tau * (i + 1) / 6
        c = V(LX, LY - .036, LZ)
        k.glow(c, c + V(math.cos(a), .5, math.sin(a)) * .029, c + V(math.cos((a + b) / 2), .75, math.sin((a + b) / 2)) * .031, c + V(math.cos(b), .5, math.sin(b)) * .029, WARM, 10)
    k.spot((LX, LY - .02, LZ), (LX, 0, LZ), WARM, 210, 150, .035)
    k.point((LX, LY - .06, LZ), WARM, 22, .03)

    # ---- the wall he plans on: the city, and all that he knows
    n = k.wall("n")  # (u runs from x -5 to 5)
    k.fbox(n, 1.15, 4.75, .98, 2.42, 0, .025, (.22, .15, .09), PLANKS, .15)
    paper(k, n, 2.45, 1.72, 1.86, "map", .03, .012)
    paper(k, n, 3.76, 2.02, .40, "plan", .032, -.05)
    paper(k, n, 3.70, 1.40, .30, "paper", .034, .06)
    paper(k, n, 4.28, 1.88, .42, "group", .033, .04)
    paper(k, n, 4.26, 1.38, .20, "photo", .036, -.12)
    pin = lambda u, v: n.at(u, v, .055)
    ring = pin(2.45 + (800 / 1280 - .5) * 1.86, 1.72 + (.5 - 392 / 864) * 1.255)  # the ring on the map
    for a in (pin(3.76, 2.14), pin(3.70, 1.60), pin(4.28, 2.04)):
        k.tube(ring, a, .0022, None, 3, (.55, .02, .015), PAINT, .3)
    k.lathe((-1.55, 2.36, Z + .30), [(.07, 0), (.03, .06), (.001, .08)], 8, BRASS, METAL, .7)
    # a table below it: the wireless, papers, a lit lantern
    k.box(-3.9, -.45, .72, .76, Z + .08, Z + .78, WOOD, PLANKS, .35, True)
    for x in (-3.8, -.55):
        for z in (.16, .70):
            k.box(x - .035, x + .035, 0, .72, Z + z - .035, Z + z + .035, DARK, PLANKS, .3)
    f = Frame((-3.25, .76, Z + .40), (.15, 0, 1))
    k.fbox(f, -.30, .30, 0, .34, -.13, .13, (.14, .075, .04), PLANKS, .5, False, True)
    k.fbox(f, -.26, .02, .05, .29, .13, .135, (.28, .22, .13), VELVET, .1)
    sheet(k, [f.at(.06, .13, .132), f.at(.25, .13, .132), f.at(.25, .30, .132), f.at(.06, .30, .132)], "dial")
    for u in (.09, .22):
        k.tube(f.at(u, .07, .13), f.at(u, .07, .16), .02, .018, 10, BLACK, PAINT, .7, True)
    k.tube(f.at(.27, .34, -.08), f.at(.40, 1.05, -.16), .004, .002, 4, STEEL, METAL, .8)
    lantern(k, -.82, .76, Z + .42, 1.15, True)
    flat(k, -1.55, .765, Z + .42, .30, "paper", math.pi + .3)
    flat(k, -2.30, .764, Z + .46, .42, "plan", math.pi - .15)
    k.tube((-2.05, .772, Z + .58), (-1.90, .772, Z + .52), .004, None, 5, (.5, .06, .03), PAINT, .5)
    k.box(-2.62, -2.15, .43, .47, Z + 1.0, Z + 1.42, WOOD, PLANKS, .3, True, .3)
    for a in range(4):
        x, z = -2.38 + math.cos(a * 1.571 + 1.1) * .22, 1.21 + math.sin(a * 1.571 + 1.1) * .22
        k.tube((x, 0, Z + z), (-2.38 + (x + 2.38) * .8, .44, Z + 1.21 + (z - 1.21) * .8), .015, None, 5, DARK, PLANKS, .3)
    k.quad((-5 + .3, 3.045, Z + .1), (-5 + .3, 3.045, Z + .1), (-5 + .3, 3.045, Z + .1), (-5 + .3, 3.045, Z + .1), BLACK)

    # ---- where he sleeps
    for x in (2.55, 3.45):
        for z in (.18, 2.1):
            k.tube((x + .55, 0, Z + z), (x + .55, .78 if z < 1 else .55, Z + z), .018, None, 7, IRON, METAL, .5)
    k.tube((3.1, .76, Z + .18), (4.0, .76, Z + .18), .018, None, 7, IRON, METAL, .5)
    for i in range(5):
        k.tube((3.25 + i * .15, .36, Z + .18), (3.25 + i * .15, .76, Z + .18), .008, None, 5, IRON, METAL, .5)
    k.box(3.08, 4.02, .32, .48, Z + .20, Z + 2.12, (.34, .31, .26), LEATHER, .1, True)
    k.box(3.18, 3.92, .48, .58, Z + .26, Z + .62, (.40, .38, .33), VELVET, .1)
    def bl(i, j):  # a blanket thrown back
        x, z = 3.02 + i * 1.06 / 12, .95 + j * 1.2 / 9
        return V(x, .495 + .025 * math.sin(i * 1.1 + j * .6) + .03 * math.sin(j * 1.3 + i * .3) * (1 if j < 3 else .4) - (.12 if i in (0, 12) else 0), Z + z)
    for i in range(12):
        for j in range(9):
            k.quad(bl(i, j + 1), bl(i + 1, j + 1), bl(i + 1, j), bl(i, j), (.11, .055, .045), VELVET, .1)
    k.box(2.30, 2.80, 0, .46, Z + .15, Z + .62, (.17, .12, .07), PLANKS, .2)
    for i in range(4):
        k.box(2.38, 2.62, .46 + i * .035, .49 + i * .035, Z + .24, Z + .42, [(.12, .03, .03), (.05, .08, .10), (.20, .16, .10), (.06, .09, .05)][i], PAINT, .3, None, .15 * i)
    k.lathe((2.70, .46, Z + .50), [(.03, 0), (.03, .02), (.012, .025), (.012, .10), (.001, .10)], 8, (.62, .58, .46), PAINT, .4)
    lantern(k, 2.42, .46 + .14, Z + .52, .9, True)
    paper(k, n, 8.55, 1.42, .34, "emblem", .006, .0)

    # ---- the east wall: shelves of clocks, the Lamplighters' things, the stair to the shop
    e = k.wall("e")  # (u runs from z 300 to 311)
    for v in (1.10, 1.55, 2.0):
        k.fbox(e, 3.1, 6.2, v, v + .035, 0, .30, WOOD, PLANKS, .3)
    for u in (3.12, 4.65, 6.16):
        k.fbox(e, u - .02, u + .02, .0, 2.05, 0, .28, DARK, PLANKS, .3)
    k.fbox(e, 3.1, 6.2, .55, .585, 0, .30, WOOD, PLANKS, .3)
    for i, u in enumerate((3.38, 3.80, 4.22)):  # mantel clocks
        f = Frame(e.at(u, 1.585, .15), (-1, 0, .1 * (i - 1)))
        k.fbox(f, -.15, .15, 0, .30, -.07, .07, [(.13, .06, .03), (.05, .035, .03), (.20, .12, .06)][i], PLANKS, .6, False, True)
        for a, b in ((-.17, .02), (.0, .0)):
            pass
        k.fbox(f, -.17, .17, 0, .03, -.09, .09, DARK, PLANKS, .6, False, True)
        sheet(k, [f.at(-.10, .06, .072), f.at(.10, .06, .072), f.at(.10, .26, .072), f.at(-.10, .26, .072)], "clock1" if i % 2 else "clock2")
    for i in range(5):  # their lanterns, in a row
        p = e.at(4.85 + i * .27, 1.585, .15)
        lantern(k, p[0], p[1], p[2], .92 + .06 * (i % 2))
    for i in range(9):
        p = e.at(3.3 + i * .31 + r.uniform(-.03, .03), 1.135, .15)
        h = r.uniform(.12, .34)
        if i % 3 == 2:
            k.lathe(p, [(.05, 0), (.052, h * .7), (.03, h * .8), (.03, h * .9), (.001, h * .92)], 9, [(.10, .13, .10), (.20, .14, .05), (.13, .05, .03)][i % 3], GLASS, .85)
        else:
            k.box(p[0] - .11, p[0] + .11, p[1], p[1] + h, p[2] - .12, p[2] + .12, [(.16, .12, .07), (.09, .10, .09), (.13, .04, .03)][i % 3], PAINT, .25)
    for i in range(6):
        p = e.at(3.4 + i * .48, .585, .15)
        k.box(p[0] - .12, p[0] + .12, p[1], p[1] + r.uniform(.2, .42), p[2] - .19, p[2] + .19, (.17 + .03 * (i % 2), .12, .07), PLANKS, .2)
    for i, (u, v, q, nm) in enumerate(((3.6, 2.42, .19, "clock1"), (4.25, 2.40, .14, "clock2"), (5.05, 2.44, .17, "clock2"))):
        clock(k, e, u, v, q, nm, [(.12, .055, .03), (.05, .03, .025), (.17, .10, .05)][i])
    # a lamplighter's pole on two hooks
    k.tube(e.at(6.55, 2.30, .06), e.at(9.6, 2.30, .06), .013, None, 7, (.20, .12, .06), PLANKS, .5)
    k.tube(e.at(9.6, 2.30, .06), e.at(9.84, 2.30, .06), .020, .012, 8, BRASS, METAL, .8, True)
    k.tube(e.at(9.80, 2.30, .06), e.at(9.84, 2.42, .06), .006, None, 5, BRASS, METAL, .8)
    for u in (7.2, 9.2):
        k.tube(e.at(u, 2.30, .0), e.at(u, 2.275, .09), .008, None, 5, IRON, METAL, .5)
    # the stair, going up along that wall to a hatch
    for i in range(10):
        y, u = .27 * (i + 1), 10.6 - i * .25
        k.fbox(e, u - .14, u + .14, y - .04, y, .06, .82, WOOD, PLANKS, .3, True)
    for d in (.05, .83):
        a, b = e.at(10.85, .0, d), e.at(8.12, 2.95, d)
        k.quad(*( [a + V(0, -.02, 0), a + V(0, .20, 0), b + V(0, .20, 0), b + V(0, -.02, 0)] if d < .1 else [a + V(0, .20, 0), a + V(0, -.02, 0), b + V(0, -.02, 0), b + V(0, .20, 0)][::1]), DARK, PLANKS, .3)
        k.quad(*( [a + V(.03, .20, 0), a + V(.03, -.02, 0), b + V(.03, -.02, 0), b + V(.03, .20, 0)] if d < .1 else [a + V(-.03, -.02, 0), a + V(-.03, .20, 0), b + V(-.03, .20, 0), b + V(-.03, -.02, 0)]), DARK, PLANKS, .3)

    # ---- about the bike: a mat of old oil, tools, a can, tyres, the sheet
    k.box(.95, 2.65, .001, .008, Z + 5.0, Z + 8.1, (.055, .05, .045), VELVET, .5)
    k.box(3.0, 3.42, 0, .24, Z + 6.7, Z + 7.0, (.30, .035, .025), PAINT, .5, None, .4)
    k.tube((3.08, .30, Z + 6.80), (3.34, .30, Z + 6.90), .010, None, 5, STEEL, METAL, .7)
    k.box(3.75, 4.05, 0, .42, Z + 7.6, Z + 7.78, (.10, .13, .08), PAINT, .4, None, -.3)
    tyre(k, 4.70, Z + 7.2 - .4, .33, 0, .22)
    tyre(k, -4.80, Z + 8.0, .33, 0, -.24)
    heap(k, .05, Z + 5.4, .52, .20, (.34, .32, .28))
    # barrels, crates in the corner by the door
    for x, z in ((-4.45, 9.9), (-3.80, 10.35)):
        k.lathe((x, 0, Z + z), [(.29, 0), (.30, .02), (.30, .30), (.31, .31), (.30, .32), (.30, .58), (.31, .59), (.30, .60), (.30, .87), (.31, .89), (.27, .88), (.001, .87)], 16, (.10, .11, .09) if x < -4 else (.22, .10, .05), RUST, .35)
    k.box(-3.3, -2.45, 0, .5, Z + 10.1, Z + 10.8, (.19, .13, .075), PLANKS, .2, None, .08); k.box(-3.15, -2.6, .5, .86, Z + 10.2, Z + 10.7, (.16, .11, .065), PLANKS, .2, None, -.15)
    k.tube((-1.9, 0, Z + 10.75), (-1.75, 1.6, Z + 10.94), .014, None, 6, WOOD, PLANKS, .3)

    # ---- the way out. The far wall's middle is a door that looks like the wall from the yard
    s = k.wall("s")  # (u runs from x 5 to -5)
    for a, b in ((DOOR[0] - .16, DOOR[0]), (DOOR[1], DOOR[1] + .16)):
        k.fbox(s, a, b, 0, DOOR[2] + .16, 0, .10, (.16, .085, .055), RUST, .35)
    k.fbox(s, DOOR[0] - 2.9, DOOR[1] + .3, DOOR[2] + .10, DOOR[2] + .26, 0, .13, (.13, .07, .045), RUST, .35, True)
    G = (.30, .29, .28)
    x0, x1 = 5 - DOOR[1], 5 - DOOR[0]
    z0, z1, rise = Z + 11.5, Z + 21.0, 2.6
    P = [(z0 + (z1 - z0) * i / 4, rise * i / 4) for i in range(5)]
    for (za, ya), (zb, yb) in zip(P, P[1:]):
        k.quad((x0, ya, za), (x0, yb, zb), (x1, yb, zb), (x1, ya, za), G, CONCRETE, .75)
        for x in (x0, x1):
            q = [V(x, ya, za), V(x, yb, zb), V(x, 3.4, zb), V(x, 3.4, za)]
            k.quad(*(q if x == x0 else [q[1], q[0], q[3], q[2]]), BR, BRICK, .3)
    k.quad((x0, 2.55, z0), (x1, 2.55, z0), (x1, 3.4, z0 + 3.4), (x0, 3.4, z0 + 3.4), (.20, .19, .18), CONCRETE, .2)
    k.lamps_yard = [((x0 + x1) / 2, 3.35, z0 + 6.5)]
    k.second = [("POINT", V((x0 + x1) / 2, 3.6, z0 + 6.8), MOON, 130, .5, None, 0),
                ("SPOT", V(1.8, .92, Z + 7.30), (1, .84, .60), 950, .06, norm(V(0, -.10, 1)), math.radians(64)),
                ("POINT", V(1.8, .92, Z + 7.40), (1, .84, .60), 16, .08, None, 0)]
    # the leaf: planks and iron inside, hung from the rail
    n0 = len(k.solid)
    f = Frame(s.at(DOOR[0] - .06, 0.02, -.26), s.n)
    W = DOOR[1] - DOOR[0] + .12
    for i in range(10):
        a, b = W * i / 10, W * (i + 1) / 10
        k.fbox(f, a + .004, b - .004, 0, DOOR[2] + .06, 0, .06, tuple(c * (.85 + .3 * ((i * 7) % 4) / 3) for c in (.13, .08, .05)), PLANKS, .25, False, False)
    for v in (.35, 1.25, 2.15):
        k.fbox(f, .02, W - .02, v, v + .11, .06, .09, (.13, .07, .045), RUST, .4)
        for i in range(10):
            c = f.at(W * (i + .5) / 10, v + .055, .09)
            k.tube(c, c + f.n * .012, .014, .010, 6, STEEL, METAL, .5, True)
    k.fbox(f, W - .42, W - .36, .95, 1.55, .09, .14, STEEL, METAL, .6)
    k.leaf = (n0, len(k.solid))
    return k


ALL = [lair]
