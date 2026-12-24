"""What hangs on the wall of Dominic's cellar, one picture of 1024 x 512: the map of Harrow Point, the photographs, his
sister's note, the faces of clocks. All drawn here. papers.py OUT.png HANDWRITING.ttf"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
K = 3
FF = "/usr/share/fonts/truetype/"
rng = np.random.default_rng(8)
im = Image.new("RGB", (1024 * K, 512 * K), (20, 14, 16))
d = ImageDraw.Draw(im)
INK, PAPER = (26, 18, 20), (206, 186, 142)
S = lambda *q: [tuple(int(v * K) for v in p) for p in q]
font = lambda f, px: ImageFont.truetype(f, int(px * K))


def tone(c, k):
    return tuple(int(min(255, v * k)) for v in c)


# ---------------------------------------------------------------- the map, 0..620 x 0..440
M = Image.new("RGB", (620 * K, 440 * K), PAPER)
m = ImageDraw.Draw(M)
C = np.array([330, 205.0])
for k in range(60):  # stains
    x, y, r = rng.uniform(0, 620), rng.uniform(0, 440), rng.uniform(10, 60)
    m.ellipse(S((x - r, y - r * 0.7), (x + r, y + r * 0.7)), fill=tone(PAPER, rng.uniform(0.93, 1.05)))
river = [(-10, 330), (90, 345), (190, 322), (300, 352), (420, 338), (520, 372), (640, 350)]
m.line(S(*river), fill=(132, 150, 150), width=34 * K, joint="curve")
m.line(S(*[(x, y - 18) for x, y in river]), fill=INK, width=2 * K, joint="curve")
m.line(S(*[(x, y + 18) for x, y in river]), fill=INK, width=2 * K, joint="curve")
rings = [34, 66, 100, 138, 180]
for i, (a, b) in enumerate(zip(rings, rings[1:])):  # blocks of houses, round the cathedral square
    n = [10, 14, 20, 26][i]
    for k in range(n):
        t0, t1 = 2 * np.pi * (k + 0.10) / n, 2 * np.pi * (k + 0.90) / n
        q = [C + np.array([np.cos(t) * r * 1.35, np.sin(t) * r * 0.78]) for r, ts in ((a + 4, (t0, t1)), (b - 3, (t1, t0))) for t in ts]
        if max(p[1] for p in q) > 312 or min(p[1] for p in q) < 14: continue
        g = rng.random()
        m.polygon(S(*q), fill=(150, 168, 118) if g < 0.10 else tone((188, 150, 104), rng.uniform(0.86, 1.12)), outline=INK, width=int(1.2 * K))
for x in range(20, 610, 46):  # and in rows beyond the river
    for y in (382, 410):
        m.rectangle(S((x + rng.uniform(0, 5), y), (x + 38, y + 21)), fill=tone((188, 150, 104), rng.uniform(0.86, 1.12)), outline=INK, width=K)
for a in np.arange(8) * np.pi / 4 + 0.2:
    e = C + np.array([np.cos(a) * 270, np.sin(a) * 158])
    if e[1] < 330: m.line(S(tuple(C), tuple(e)), fill=PAPER, width=8 * K)
m.line(S((330, 205), (338, 440)), fill=PAPER, width=11 * K)
m.line(S((330, 205), (338, 440)), fill=(170, 40, 34), width=3 * K)
m.ellipse(S((306, 190), (354, 220)), fill=PAPER, outline=INK, width=2 * K)
m.line(S((330, 194), (330, 216)), fill=INK, width=3 * K)
m.line(S((323, 201), (337, 201)), fill=INK, width=3 * K)
red = (176, 26, 22)
for r in (0, 2, 4):
    m.ellipse(S((300 - r, 244 - r * 0.8), (372 + r, 290 + r * 0.6)), outline=red, width=2 * K)
for x, y in ((254, 150), (406, 142), (226, 236), (442, 238), (352, 118), (290, 268), (384, 262)):
    m.line(S((x - 7, y - 7), (x + 7, y + 7)), fill=red, width=3 * K)
    m.line(S((x - 7, y + 7), (x + 7, y - 7)), fill=red, width=3 * K)
m.rectangle(S((18, 16), (196, 76)), fill=tone(PAPER, 1.08), outline=INK, width=2 * K)
m.text(S((107, 36))[0], "HARROW POINT", INK, font(FF + "freefont/FreeSerifBold.ttf", 20), anchor="mm")
m.text(S((107, 58))[0], "and the river wards", INK, font(FF + "freefont/FreeSerifItalic.ttf", 15), anchor="mm")
m.text(S((450, 286))[0], "MERROW ST.", red, font(sys.argv[2], 25), anchor="mm")
for x in (155, 310, 465):  # folds
    m.line(S((x, 0), (x, 440)), fill=tone(PAPER, 0.80), width=2 * K)
m.line(S((0, 220), (620, 220)), fill=tone(PAPER, 0.80), width=2 * K)
im.paste(M, (0, 0))


# ---------------------------------------------------------------- photographs
def curve(pts, shut=True, k=8):
    """A soft line through these points."""
    p = np.array(pts, float)
    n = len(p)
    out = []
    for j in range(n if shut else n - 1):
        a, b, c, e = (p[(j + o) % n] if shut else p[min(max(j + o, 0), n - 1)] for o in (-1, 0, 1, 2))
        for t in np.arange(k) / k:
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3))
    return [tuple(q) for q in out] + ([] if shut else [tuple(p[-1])])


def person(q, x, y, s, hair, skin=(196, 180, 160), coat=(40, 34, 38), long=False, beard=False):
    """Head and shoulders in ink, light from the left. x, y: the chin; s: half a head's height, about."""
    P = lambda *p: S(*[(x + a * s, y + b * s) for a, b in p])
    area = lambda c, *p: q.polygon(P(*curve(p)), fill=c)
    line = lambda c, w, *p: q.line(P(*curve(p, False)), fill=c, width=max(1, int(w * s * K)), joint="curve")
    dark, black = tone(skin, 0.42), (14, 10, 12)
    if long:
        area(black, (-0.66, -0.95), (-0.50, -1.60), (0.0, -1.92), (0.52, -1.60), (0.70, -0.95), (0.74, -0.2), (0.86, 0.45), (0.40, 0.70), (-0.40, 0.70), (-0.84, 0.40), (-0.72, -0.2))
        for k in range(7):
            a = -0.70 + k * 0.23
            line(tone(hair, 1.9), 0.022, (a * 0.7, -1.5), (a * 1.05, -0.6), (a * 1.15 + 0.03, 0.45))
    area(tone(skin, 0.72), (-0.24, -0.35), (0.24, -0.35), (0.27, 0.22), (0.36, 0.52), (-0.36, 0.52), (-0.27, 0.22))
    area(dark, (-0.05, -0.25), (0.25, -0.35), (0.27, 0.22), (0.36, 0.52), (0.06, 0.50))
    q.polygon(P((-1.65, 2.2), (-1.50, 1.05), (-1.05, 0.62), (-0.36, 0.28), (0.0, 1.05), (0.36, 0.28), (1.05, 0.62), (1.50, 1.05), (1.65, 2.2)), fill=coat)
    q.polygon(P((0.0, 1.05), (0.36, 0.28), (1.05, 0.62), (1.50, 1.05), (1.65, 2.2), (0.1, 2.2)), fill=tone(coat, 0.45))
    q.polygon(P((-0.36, 0.28), (-0.62, 0.48), (-0.30, 0.86), (0.0, 1.30), (0.30, 0.86), (0.62, 0.48), (0.36, 0.28), (0.0, 1.05)), fill=tone(coat, 1.5), outline=black, width=max(1, int(0.03 * s * K)))
    face = ((-0.47, -1.05), (-0.40, -1.42), (0.0, -1.58), (0.40, -1.42), (0.47, -1.05), (0.43, -0.62), (0.28, -0.22), (0.10, -0.02), (-0.10, -0.02), (-0.28, -0.22), (-0.43, -0.62))
    area(skin, *face)
    area(dark, (0.12, -1.52), (0.40, -1.42), (0.47, -1.05), (0.43, -0.62), (0.28, -0.22), (0.08, -0.02), (0.14, -0.20), (0.24, -0.45), (0.13, -0.62), (0.16, -0.84), (0.30, -0.98), (0.14, -1.14))
    area(dark, (-0.40, -0.60), (-0.26, -0.42), (-0.20, -0.20), (-0.30, -0.26))
    if beard:
        area((26, 18, 18), (-0.45, -0.66), (-0.28, -0.44), (0.0, -0.40), (0.28, -0.44), (0.45, -0.66), (0.34, -0.18), (0.10, 0.06), (-0.10, 0.06), (-0.34, -0.18))
        line(tone(skin, 0.7), 0.05, (-0.13, -0.31), (0.13, -0.31))
    if long:
        area(black, (-0.52, -0.80), (-0.60, -1.30), (-0.32, -1.76), (0.10, -1.86), (0.50, -1.60), (0.62, -1.10), (0.52, -0.75), (0.46, -1.12), (0.22, -1.40), (-0.12, -1.42), (-0.40, -1.22))
        line(tone(hair, 2.6), 0.035, (-0.50, -1.15), (-0.28, -1.52), (0.06, -1.66))
        line(tone(hair, 2.0), 0.025, (-0.38, -1.30), (-0.16, -1.50), (0.10, -1.55))
    else:
        area(hair, (-0.50, -0.98), (-0.52, -1.45), (-0.20, -1.76), (0.24, -1.76), (0.54, -1.42), (0.50, -0.98), (0.40, -1.28), (0.0, -1.42), (-0.40, -1.28))
    for e in (-0.21, 0.22):
        line(black, 0.075, (e - 0.13 * np.sign(-e), -1.02), (e, -1.075), (e + 0.13 * np.sign(-e), -1.03))
        area((222, 214, 204) if e < 0 else (150, 142, 134), (e - 0.115, -0.885), (e, -0.935), (e + 0.115, -0.885), (e, -0.845))
        area(black, (e - 0.048, -0.89), (e, -0.938), (e + 0.048, -0.89), (e, -0.842))
        line(black, 0.045, (e - 0.13, -0.88), (e, -0.945), (e + 0.13, -0.88))
    line(dark, 0.04, (0.05, -0.86), (0.07, -0.62), (0.10, -0.55), (0.0, -0.50), (-0.08, -0.54))
    if not beard:
        area((112, 44, 42), (-0.16, -0.31), (-0.05, -0.355), (0.0, -0.335), (0.05, -0.355), (0.16, -0.31), (0.0, -0.245))
        line(black, 0.03, (-0.17, -0.31), (0.0, -0.30), (0.18, -0.325))


def photo(x0, y0, w, h, draw):
    d.rectangle(S((x0, y0), (x0 + w, y0 + h)), fill=(212, 202, 180))
    q = Image.new("RGB", (int(w * K), int(h * K)), (120, 108, 96))
    e = ImageDraw.Draw(q)
    draw(e, w, h)
    im.paste(q.crop((9 * K, 9 * K, (w - 9) * K, (h - 9 - 14) * K)), ((x0 + 9) * K, (y0 + 9) * K))


def tess(q, w, h):
    q.rectangle(S((0, 0), (w, h)), fill=(128, 114, 100))
    q.polygon(S((0, 0), (w * 0.6, 0), (w * 0.25, h), (0, h)), fill=(160, 145, 126))
    person(q, w * 0.50, h * 0.60, h * 0.30, (44, 32, 32), (164, 116, 84), (74, 46, 40), long=True)


def order(q, w, h):
    q.rectangle(S((0, 0), (w, h)), fill=(112, 102, 92))
    q.rectangle(S((0, 0), (w, h * 0.30)), fill=(150, 138, 120))
    for k, (x, y, s, c, l, b) in enumerate([(0.17, 0.47, 0.105, 0, False, True), (0.39, 0.42, 0.105, 2, False, False), (0.62, 0.42, 0.105, 1, True, False), (0.84, 0.47, 0.105, 0, False, True), (0.29, 0.68, 0.115, 1, True, False), (0.55, 0.70, 0.115, 0, False, False)]):
        person(q, w * x, h * y, h * s * 1.35, [(24, 18, 20), (60, 40, 30), (150, 144, 136)][c], [(190, 168, 144), (150, 108, 80), (200, 178, 152)][k % 3], long=l, beard=b)


photo(636, 8, 170, 212, tess)
photo(816, 8, 200, 150, order)
d.text(S((721, 210))[0], "Tess", INK, font(sys.argv[2], 15), anchor="mm")
# the note
N = (816, 168, 1016, 300)
d.polygon(S((818, 170), (1014, 166), (1017, 296), (816, 300)), fill=(222, 210, 182))
for k, t in enumerate(("Merrow Street. The club.", "Tonight. Bring the silver.", "Don't be late.", "               Tess")):
    d.text(S((828, 182 + k * 27))[0], t, (34, 26, 60), font(sys.argv[2], 13.5))
# three faces of clocks: 636..1016 x 316..436
for k, (x, hh, mm, col) in enumerate(((694, 7.9, 9, (214, 204, 178)), (826, 7.88, 8, (220, 196, 140)), (956, 7.9, 9, (206, 206, 196)))):
    y, r = 374, 56
    d.ellipse(S((x - r - 4, y - r - 4), (x + r + 4, y + r + 4)), fill=(52, 34, 22))
    d.ellipse(S((x - r, y - r), (x + r, y + r)), fill=col, outline=INK, width=2 * K)
    for j in range(60):
        a = j * np.pi / 30
        u = np.array([np.sin(a), -np.cos(a)])
        r0 = 0.80 if j % 5 == 0 else 0.90
        d.line(S(tuple(np.array([x, y]) + u * r * r0), tuple(np.array([x, y]) + u * r * 0.95)), fill=INK, width=int((3.2 if j % 15 == 0 else 2.2 if j % 5 == 0 else 0.8) * K))
    for a, l, w in ((hh * np.pi / 6, 0.52, 4.6), (mm * np.pi / 30, 0.76, 3.0)):
        u = np.array([np.sin(a), -np.cos(a)])
        d.line(S(tuple(np.array([x, y]) - u * r * 0.12), tuple(np.array([x, y]) + u * r * l)), fill=INK, width=int(w * K))
    d.ellipse(S((x - 4, y - 4), (x + 4, y + 4)), fill=INK)
# the board beside the road into the city (ride.py): 0..620 x 446..508
d.rectangle(S((0, 444), (620, 512)), fill=(150, 142, 128))
d.rectangle(S((5, 449), (615, 507)), outline=INK, width=2 * K)
d.text(S((310, 479))[0], "HARROW POINT  2 MILES", INK, font(FF + "freefont/FreeSerifBold.ttf", 44), anchor="mm")
im = im.resize((1024, 512), Image.LANCZOS)
a = np.asarray(im).astype(float)
a *= rng.normal(1.0, 0.025, a.shape[:2])[..., None]
Image.fromarray(np.clip(a, 0, 255).astype("u1")).save(sys.argv[1])
