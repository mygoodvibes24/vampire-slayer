#!/usr/bin/env python3
"""Builds the street's textures into game/assets/textures/.

  python3 tools/make_textures.py <daywalker copy>/game

surfaces_albedo.jpg / surfaces_normal.jpg : seven 512 px tiles in a vertical strip (a 2D texture array)
glow_atlas.png -> .jpg : every lit picture (shop interiors, windows, signs), all drawn here
cards.png              : leaves, railings, chain link (alpha cut-out)
tower_windows.png      : lit window grid for the far towers
All names on the signs are invented for Harrow Point.
"""
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

SRC = sys.argv[1] if len(sys.argv) > 1 else "."
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../game/assets/textures")
os.makedirs(OUT, exist_ok=True)
R = random.Random(9)

# ---------------------------------------------------------------- surface strips
LAYERS = ["library/brick", "library/limestone", "library/stucco", "library/weathered_concrete",
          "library/cracked_asphalt", "library/wood_planks", "library_src/rusted_metal"]
for kind in ("albedo", "normal"):
    strip = Image.new("RGB", (512, 512 * len(LAYERS)))
    for i, l in enumerate(LAYERS):
        im = Image.open(f"{SRC}/assets/textures/{l}_{kind}.jpg").convert("RGB")
        strip.paste(im.resize((512, 512), Image.LANCZOS), (0, 512 * i))
    strip.save(f"{OUT}/surfaces_{kind}.jpg", quality=88)

# ---------------------------------------------------------------- the glow atlas
S = 2048
A = Image.new("RGB", (S, S), (0, 0, 0))
F = "/usr/share/fonts/"
SANS = F + "opentype/inter/Inter-ExtraBold.otf"
SERIF = F + "truetype/liberation/LiberationSerif-Bold.ttf"
SERIFI = F + "truetype/liberation/LiberationSerif-BoldItalic.ttf"
SLAB = F + "truetype/crosextra/Caladea-Bold.ttf"
COND = F + "truetype/dejavu/DejaVuSansCondensed-Bold.ttf"


def font(path, size):
    try:
        return ImageFont.truetype(path, size)
    except OSError:
        return ImageFont.truetype(F + "truetype/dejavu/DejaVuSans-Bold.ttf", size)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def add_light(im, x, y, r, col):
    g = Image.new("RGB", im.size)
    d = ImageDraw.Draw(g)
    for k in range(12, 0, -1):
        f = (1 - k / 12.0) ** 2
        rr = r * k / 12
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=tuple(int(c * f) for c in col))
    return ImageChops.add(im, g.filter(ImageFilter.GaussianBlur(r / 10 + 1)))


def text_fit(d, box, s, path, fill, pad=0.12, stroke=0, sfill=None):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    size = int(h)
    while size > 6:
        f = font(path, size)
        b = d.textbbox((0, 0), s, font=f, stroke_width=stroke)
        if b[2] - b[0] <= w * (1 - pad) and b[3] - b[1] <= h * (1 - pad):
            break
        size -= 2
    d.text((x0 + (w - (b[2] + b[0])) / 2, y0 + (h - (b[3] + b[1])) / 2), s, font=f, fill=fill, stroke_width=stroke, stroke_fill=sfill)


# ---- shop interiors, 512 x 448 each (3.6 x 3.1 m of glass)
def shop(kind, wall, light, name):
    W, H = 512, 448
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=lerp(lerp(wall, light, .35), lerp(wall, (0, 0, 0), .55), t))
    # back room perspective: floor
    d.polygon([(0, H), (W, H), (W * .82, H * .72), (W * .18, H * .72)], fill=lerp(wall, (0, 0, 0), .6))
    d.polygon([(0, 0), (W * .18, H * .14), (W * .18, H * .72), (0, H)], fill=lerp(wall, (0, 0, 0), .45))
    d.polygon([(W, 0), (W * .82, H * .14), (W * .82, H * .72), (W, H)], fill=lerp(wall, (0, 0, 0), .4))
    goods = [(150, 60, 40), (60, 95, 70), (170, 130, 60), (70, 80, 120), (180, 170, 150), (90, 50, 40), (40, 60, 60)]
    if kind == "shelves":
        for r in range(5):
            y = H * (.22 + .1 * r)
            x = W * .19
            while x < W * .8:
                w = R.randint(5, 14)
                h = R.randint(14, 34)
                d.rectangle([x, y + 38 - h, x + w, y + 38], fill=lerp(R.choice(goods), wall, .25))
                x += w + 1
            d.rectangle([W * .18, y + 38, W * .82, y + 42], fill=lerp(wall, (0, 0, 0), .7))
    if kind == "bar":
        for r in range(2):
            for x in range(110, 400, 13):
                h = R.randint(24, 40)
                y = H * (.36 + .15 * r)
                d.rectangle([x, y - h, x + 7, y], fill=lerp(R.choice(goods), light, .3))
                d.rectangle([x + 2, y - h - 9, x + 5, y - h], fill=(30, 20, 15))
            d.rectangle([W * .18, y, W * .82, y + 5], fill=(35, 20, 12))
        d.rectangle([60, H * .66, W - 60, H * .86], fill=(48, 26, 16))
        d.rectangle([50, H * .64, W - 50, H * .67], fill=(110, 66, 38))
        for x in (120, 200, 300, 390):
            d.rectangle([x - 2, H * .8, x + 2, H], fill=(15, 10, 10))
            d.ellipse([x - 20, H * .77, x + 20, H * .81], fill=(70, 20, 16))
    if kind == "diner":
        d.rectangle([70, H * .55, W - 70, H * .78], fill=(120, 26, 22))
        d.rectangle([60, H * .53, W - 60, H * .56], fill=(200, 190, 170))
        for x in range(90, 440, 58):
            d.ellipse([x - 16, H * .70, x + 16, H * .74], fill=(170, 40, 34))
            d.rectangle([x - 3, H * .74, x + 3, H * .92], fill=(90, 90, 90))
        for x in range(120, 400, 90):
            d.rectangle([x, H * .24, x + 70, H * .36], fill=(230, 220, 190))
            for k in range(4):
                d.line([(x + 6, H * .26 + k * 11), (x + 60, H * .26 + k * 11)], fill=(120, 60, 50), width=2)
    if kind == "laundry":
        for r in range(2):
            for x in range(96, 420, 66):
                y = H * (.3 + .24 * r)
                d.rectangle([x, y, x + 60, y + 100], fill=(190, 196, 196), outline=(110, 116, 116), width=2)
                d.ellipse([x + 9, y + 34, x + 51, y + 76], fill=(40, 50, 56), outline=(230, 230, 230), width=3)
    if kind == "dress":
        for x, c in ((130, (96, 26, 28)), (256, (38, 40, 50)), (376, (120, 104, 78))):  # coats on stands
            d.ellipse([x - 11, 128, x + 11, 158], fill=(150, 134, 116))
            d.rectangle([x - 5, 154, x + 5, 176], fill=(110, 98, 86))
            d.polygon([(x - 10, 170), (x + 10, 170), (x + 40, 186), (x + 50, 300), (x + 36, 302), (x + 30, 230), (x + 38, 372),
                       (x - 38, 372), (x - 30, 230), (x - 36, 302), (x - 50, 300), (x - 40, 186)], fill=c)
            d.line([(x, 176), (x - 2, 370)], fill=lerp(c, (0, 0, 0), .5), width=3)
            d.polygon([(x - 12, 172), (x, 232), (x + 12, 172)], fill=lerp(c, (255, 255, 255), .25))
            d.rectangle([x - 2, 372, x + 2, 420], fill=(30, 26, 24))
        for k in range(3):
            d.rectangle([110, 60 + k * 18, 402, 62 + k * 18], fill=(60, 48, 38))
    if kind == "books":
        for r in range(6):
            y = H * (.16 + .1 * r)
            x = W * .1
            while x < W * .9:
                w = R.randint(4, 9)
                h = R.randint(24, 36)
                d.rectangle([x, y + 38 - h, x + w, y + 38], fill=lerp(R.choice(goods), (30, 20, 14), .3))
                x += w
            d.rectangle([W * .08, y + 38, W * .92, y + 42], fill=(40, 24, 14))
    im = im.filter(ImageFilter.GaussianBlur(1.6))
    for x in (W * .28, W * .72) if kind != "bar" else (W * .2, W * .4, W * .6, W * .8):
        im = add_light(im, x, H * .13, 105, light)
        ImageDraw.Draw(im).ellipse([x - 15, H * .1, x + 15, H * .13], fill=(255, 246, 220))
    # someone standing inside, only a shape
    if kind in ("bar", "books", "laundry"):
        sx = R.randint(90, 420)
        sil = Image.new("L", (W, H))
        sd = ImageDraw.Draw(sil)
        sd.ellipse([sx - 15, 168, sx + 15, 206], fill=235)
        sd.rounded_rectangle([sx - 36, 206, sx + 36, 330], 20, fill=235)
        sd.rectangle([sx - 26, 320, sx + 26, 448], fill=235)
        im.paste((14, 10, 9), (0, 0), sil.filter(ImageFilter.GaussianBlur(3)))
    # window dirt toward the bottom, an edge shadow
    v = Image.new("L", (W, H), 255)
    vd = ImageDraw.Draw(v)
    vd.rectangle([0, 0, W, H], outline=60, width=18)
    vd.rectangle([0, H - 60, W, H], fill=130)
    return ImageChops.multiply(im, Image.merge("RGB", [v.filter(ImageFilter.GaussianBlur(24))] * 3))


shops = [("diner", (150, 120, 84), (255, 196, 120), "Pell's Diner"), ("shelves", (120, 130, 120), (214, 236, 220), "Kessler Drugs"),
         ("bar", (84, 40, 28), (255, 120, 56), "The Lantern"), ("laundry", (120, 140, 140), (206, 236, 240), "Dove Laundry"),
         ("books", (110, 76, 46), (255, 190, 110), "Night Owl Books"), ("dress", (120, 104, 92), (255, 214, 170), "Marlowe Tailor"),
         ("shelves", (140, 112, 70), (255, 206, 130), "Tobin Grocery"), ("diner", (90, 90, 110), (255, 150, 150), "Cafe Orpheum")]
for i, s in enumerate(shops):
    A.paste(shop(*s), (512 * (i % 4), 448 * (i // 4)))


# ---- lit windows, 128 x 256 each (y 896)
def window(i):
    W, H = 128, 256
    warm = [(255, 196, 116), (255, 176, 92), (255, 214, 150), (190, 214, 235), (240, 160, 90)][i % 5]
    im = Image.new("RGB", (W, H), lerp(warm, (0, 0, 0), .45))
    im = add_light(im, W * R.uniform(.3, .7), H * .3, 130, lerp(warm, (0, 0, 0), .3))
    d = ImageDraw.Draw(im)
    k = i % 8
    cur = lerp(warm, (90, 30, 20), .5)
    if k in (0, 3, 6):  # curtains
        for x in range(0, 40, 6):
            d.rectangle([x, 0, x + 3, H], fill=cur)
            d.rectangle([W - x - 3, 0, W - x, H], fill=lerp(cur, (0, 0, 0), .2))
    if k in (1, 4):  # blinds part way
        for y in range(0, 170 if k == 1 else 256, 8):
            d.rectangle([0, y, W, y + 4], fill=lerp(warm, (30, 20, 10), .5))
    if k in (2,):  # drawn shade
        d.rectangle([0, 0, W, 150], fill=lerp(warm, (120, 70, 30), .45))
        d.rectangle([0, 146, W, 150], fill=(60, 34, 18))
    if k == 5:  # a plant and shelves
        d.rectangle([0, 190, W, 196], fill=(40, 26, 18))
        for _ in range(26):
            x = R.randint(30, 80)
            d.ellipse([x, R.randint(130, 180), x + 14, R.randint(181, 192)], fill=(30, 40, 22))
    if i in (3, 12):  # someone at the window
        d.ellipse([48, 84, 82, 126], fill=(16, 11, 9))
        d.rounded_rectangle([28, 126, 102, 256], 22, fill=(16, 11, 9))
    if k == 7:
        d.ellipse([70, 120, 110, 150], fill=(255, 240, 200))
        d.rectangle([86, 150, 92, 220], fill=(60, 40, 26))
    return im.filter(ImageFilter.GaussianBlur(1.3))


for i in range(16):
    A.paste(window(i), (128 * i, 896))


# ---- neon text
def neon(size, draw, col, back=(9, 8, 9)):
    line = Image.new("L", size)
    draw(ImageDraw.Draw(line))
    im = Image.new("RGB", size, back)
    for blur, gain in ((14, .8), (5, .9)):
        g = line.filter(ImageFilter.GaussianBlur(blur))
        im = ImageChops.add(im, Image.merge("RGB", [g.point(lambda v, c=c: int(min(255, v * gain * c / 255))) for c in col]))
    core = lerp(col, (255, 255, 255), .55)
    im.paste(core, (0, 0), line.filter(ImageFilter.GaussianBlur(.7)))
    return im


# ---- vertical signs, 128 x 640 (y 1152, x 0..1024)
vert = [("HOTEL", (255, 190, 40)), ("ROOMS", (255, 70, 50)), ("BAR", (255, 60, 90)), ("JAZZ", (90, 170, 255)),
        ("LOANS", (255, 210, 90)), ("ORPHEUM", (255, 90, 40)), ("DRUGS", (90, 235, 150)), ("BILLIARDS", (120, 235, 220))]
for i, (s, c) in enumerate(vert):
    def dr(d, s=s):
        step = 610 / len(s)
        size = int(min(step * .98, 104))
        for k, ch in enumerate(s):
            f = font(SANS, size)
            b = d.textbbox((0, 0), ch, font=f)
            d.text((64 - (b[0] + b[2]) / 2, 15 + step * (k + .5) - (b[1] + b[3]) / 2), ch, font=f, fill=255)
        d.rectangle([5, 5, 122, 634], outline=255, width=3)
    A.paste(neon((128, 640), dr, c), (128 * i, 1152))

# ---- shop boards, 512 x 80 (x 1024.., y 1152, two columns of eight)
boards = [("PELL'S DINER", (255, 90, 60), 1), ("KESSLER DRUGS", (120, 240, 170), 1), ("THE LANTERN", (255, 150, 50), 1), ("DOVE LAUNDRY", (150, 220, 255), 1),
          ("NIGHT OWL BOOKS", (66, 44, 26), 0), ("MARLOWE  TAILOR", (28, 34, 44), 0), ("TOBIN GROCERY", (46, 66, 40), 0), ("CAFE ORPHEUM", (255, 100, 140), 1),
          ("HOTEL MERROW", (70, 22, 20), 0), ("HARROW POINT SAVINGS", (40, 42, 46), 0), ("ASTER FLORIST", (52, 34, 56), 0), ("PAWN  -  WATCHES", (90, 66, 18), 0),
          ("LOCKSMITH", (24, 48, 66), 0), ("CANAL ST. RECORDS", (84, 30, 22), 0), ("OPEN ALL NIGHT", (255, 200, 80), 1), ("SHOE REPAIR", (58, 46, 36), 0)]
for i, (s, c, is_neon) in enumerate(boards):
    x, y = 1024 + 512 * (i // 8), 1152 + 80 * (i % 8)
    if is_neon:
        A.paste(neon((512, 80), lambda d, s=s: text_fit(d, (12, 6, 500, 74), s, SERIFI if i % 2 else SANS, 255), c), (x, y))
    else:
        im = Image.new("RGB", (512, 80), c)
        d = ImageDraw.Draw(im)
        d.rectangle([4, 4, 507, 75], outline=(190, 160, 96), width=2)
        text_fit(d, (20, 8, 492, 72), s, SERIF if i % 2 else SLAB, (232, 212, 168))
        A.paste(im, (x, y))

# ---- bus windows with the light on inside, 1024 x 128 (y 1792)
bw = Image.new("RGB", (1024, 128), (196, 206, 190))
d = ImageDraw.Draw(bw)
for y in range(128):
    d.line([(0, y), (1024, y)], fill=lerp((236, 240, 214), (120, 124, 104), y / 128))
for x in range(20, 1024, 74):
    d.rounded_rectangle([x, 74, x + 46, 140], 8, fill=(58, 74, 96))
    d.rectangle([x + 56, 0, x + 60, 128], fill=(200, 176, 60))
d.line([(0, 22), (1024, 22)], fill=(210, 180, 70), width=4)
for x in (180, 520, 566, 850):  # still aboard
    d.ellipse([x, 34, x + 26, 68], fill=(22, 18, 18))
    d.rounded_rectangle([x - 13, 66, x + 39, 140], 12, fill=(22, 18, 18))
A.paste(bw.filter(ImageFilter.GaussianBlur(1.6)), (0, 1792))
# ---- bus route board 384 x 64, plates etc (y 1920)
im = Image.new("RGB", (384, 64), (8, 8, 6))
text_fit(ImageDraw.Draw(im), (6, 2, 378, 62), "14  CATHEDRAL", COND, (255, 176, 40))
A.paste(im, (0, 1920))
im = Image.new("RGB", (256, 64), (16, 74, 44))
d = ImageDraw.Draw(im)
d.rectangle([2, 2, 253, 61], outline=(220, 230, 220), width=2)
text_fit(d, (10, 6, 246, 58), "MERROW ST", COND, (236, 242, 236))
A.paste(im, (384, 1920))
im = Image.new("RGB", (256, 64), (16, 74, 44))
d = ImageDraw.Draw(im)
d.rectangle([2, 2, 253, 61], outline=(220, 230, 220), width=2)
text_fit(d, (10, 6, 246, 58), "CANAL ST", COND, (236, 242, 236))
A.paste(im, (640, 1920))
im = Image.new("RGB", (256, 64), (226, 196, 40))
text_fit(ImageDraw.Draw(im), (8, 4, 248, 60), "STREET CLOSED", COND, (20, 18, 12))
closed = im
# ---- billboards 512 x 256 (x 1024 / 1536, y 1792)
for x, big, small, c0, c1, ink in ((1024, "LAST LIGHT", "Harrow Point's own lager", (120, 30, 18), (230, 120, 40), (255, 236, 200)),
                                   (1536, "SLEEP WELL", "Hotel Merrow  -  rooms by the night", (14, 32, 58), (60, 110, 140), (230, 240, 240))):
    im = Image.new("RGB", (512, 256))
    d = ImageDraw.Draw(im)
    for y in range(256):
        d.line([(0, y), (512, y)], fill=lerp(c0, c1, y / 256))
    d.ellipse([360, 30, 480, 150], fill=lerp(c1, (255, 240, 200), .7))
    text_fit(d, (20, 60, 430, 170), big, SERIF, ink)
    text_fit(d, (24, 180, 420, 224), small, SERIFI, ink)
    A.paste(im.filter(ImageFilter.GaussianBlur(.6)), (x, 1792))
# ---- flat colours and small faces, 64 px cells (y 1984)
d = ImageDraw.Draw(A)
flat = [(255, 255, 255), (255, 20, 10), (255, 150, 30), (40, 255, 120), (255, 226, 170), (150, 200, 255), (0, 0, 0), (120, 0, 0)]
for i, c in enumerate(flat):
    d.rectangle([64 * i, 1984, 64 * i + 63, 2047], fill=c)
for i, c in enumerate([(255, 24, 12), (255, 150, 20), (40, 255, 130)]):  # signal lenses
    x = 512 + 64 * i
    d.rectangle([x, 1984, x + 63, 2047], fill=(8, 8, 8))
    d.ellipse([x + 5, 1989, x + 58, 2042], fill=c)
    d.ellipse([x + 16, 1998, x + 44, 2028], fill=lerp(c, (255, 255, 255), .5))
d.rectangle([704, 1984, 767, 2047], fill=(10, 6, 4))  # the raised hand
d.rounded_rectangle([724, 2010, 750, 2040], 6, fill=(255, 110, 20))
for k in range(4):
    d.rounded_rectangle([724 + 7 * k, 1992, 729 + 7 * k, 2014], 2, fill=(255, 110, 20))
A.paste(closed, (768, 1984))
A.save(f"{OUT}/glow_atlas.jpg", quality=90)

# ---------------------------------------------------------------- cut-out cards (1024 x 512)
C = Image.new("RGBA", (1024, 512), (30, 34, 24, 0))
d = ImageDraw.Draw(C)
import math
twigs = []
for i in range(22):  # leaves along twigs, so the edge is ragged
    a, r = i * 6.283 / 22 + R.uniform(-.12, .12), R.uniform(120, 236)
    bend = R.uniform(-.5, .5)
    pts = [(256 + math.cos(a + bend * t) * r * t, 256 + math.sin(a + bend * t) * r * t) for t in (0, .25, .5, .75, 1)]
    d.line(pts, fill=(44, 36, 28, 255), width=4)
    for k in range(15):
        t = R.uniform(.22, 1.0)
        x = 256 + math.cos(a + bend * t) * r * t + R.uniform(-13, 13)
        y = 256 + math.sin(a + bend * t) * r * t + R.uniform(-13, 13)
        b, l, w = a + R.uniform(-1.2, 1.2), R.uniform(10, 17), R.uniform(4, 7)
        dx, dy = math.cos(b), math.sin(b)
        g = R.uniform(.5, 1.1)
        c = R.choice([(74, 80, 44), (88, 84, 46), (58, 68, 40), (112, 82, 42)])
        d.polygon([(x - dx * l, y - dy * l), (x - dy * w, y + dx * w), (x + dx * l, y + dy * l), (x + dy * w, y - dx * w)],
                  fill=tuple(min(255, int(v * g)) for v in c) + (255,))
# railing 512 x 256
d.rectangle([512, 0, 1023, 16], fill=(120, 116, 110, 255))
d.rectangle([512, 232, 1023, 246], fill=(110, 106, 100, 255))
for x in range(512, 1024, 40):
    d.rectangle([x, 0, x + 9, 255], fill=(104, 100, 96, 255))
# chain link 512 x 256
L = Image.new("RGBA", (512, 256), (90, 92, 90, 0))
d = ImageDraw.Draw(L)
for k in range(-256, 512, 32):
    d.line([(k, 0), (k + 256, 256)], fill=(128, 130, 130, 255), width=4)
    d.line([(k + 256, 0), (k, 256)], fill=(120, 122, 122, 255), width=4)
C.paste(L, (512, 256))
# keep the chain link off the leaves
leaf = C.crop((0, 0, 512, 512))
clean = Image.new("RGBA", (512, 512), (30, 34, 24, 0))
m = Image.new("L", (512, 512))
ImageDraw.Draw(m).ellipse([6, 14, 506, 498], fill=255)
clean.paste(leaf, (0, 0), ImageChops.multiply(m, leaf.split()[3]))
C.paste(clean, (0, 0))
# bleed colour under the transparent parts so the mip levels keep dark, not white, edges
rgb = Image.new("RGB", C.size, (60, 62, 44))
rgb.paste(C.convert("RGB"), (0, 0), C.split()[3])
C = Image.merge("RGBA", (*rgb.split(), C.split()[3]))
C.save(f"{OUT}/cards.png", optimize=True)

# ---------------------------------------------------------------- far tower windows (32 x 64 windows, 8 px each)
T = Image.new("RGB", (256, 512), (0, 0, 0))
d = ImageDraw.Draw(T)
for j in range(64):
    row = R.random()
    run = 0
    for i in range(32):
        p = .16 if row > .12 else .75  # whole office floors left on
        if run > 0 or R.random() < p:
            run = run - 1 if run > 0 else R.randint(0, 3)
            c = R.choice([(255, 206, 130), (255, 224, 170), (220, 236, 220), (255, 180, 96)])
            f = R.uniform(.35, 1)
            d.rectangle([i * 8 + 1, j * 8 + 2, i * 8 + 6, j * 8 + 6], fill=tuple(int(v * f) for v in c))
T.save(f"{OUT}/tower_windows.png", optimize=True)
print("ok", {f: os.path.getsize(f"{OUT}/{f}") for f in os.listdir(OUT)})
