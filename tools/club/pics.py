"""The Lantern's signs, posters and papers, drawn here into one picture (game/assets/club/club_pics.png)."""
import math, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

SIZE = 1024
#  name -> x, y, w, h in the picture
AT = {"white": (2, 2, 28, 28), "lantern": (0, 40, 640, 120), "coats": (640, 40, 256, 80), "exit": (896, 40, 128, 64), "staff": (640, 120, 256, 60),
      "logo": (0, 160, 320, 320), "poster0": (320, 180, 160, 240), "poster1": (480, 180, 160, 240), "poster2": (640, 180, 160, 240), "poster3": (800, 180, 160, 240),
      "book": (320, 420, 256, 170), "cellar": (576, 420, 224, 60), "lift": (800, 420, 128, 60), "bars": (576, 490, 256, 100), "label": (840, 490, 96, 96),
      "isolde": (0, 480, 300, 420), "board0": (320, 600, 160, 60), "board1": (480, 600, 160, 60), "board2": (640, 600, 160, 60), "board3": (800, 600, 160, 60),
      "note": (320, 670, 180, 230), "badge": (510, 670, 180, 120), "photo": (510, 800, 130, 100), "window": (700, 670, 320, 240), "meter": (0, 910, 300, 110), "gate": (320, 910, 240, 110), "list": (580, 920, 100, 100), "logo_wide": (0, 40, 640, 120)}
F = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/fonts/CormorantGaramond-Bold.ttf")
D = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(p, px):
    return ImageFont.truetype(p if os.path.exists(p) else F, px)


def make(path):
    im = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))
    d = ImageDraw.Draw(im)

    def box(n, col):
        x, y, w, h = AT[n]
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=col)
        return x, y, w, h

    def text(n, s, f, px, col, dy=0.0, dx=0.0):
        x, y, w, h = AT[n]
        fo = font(f, px)
        b = d.textbbox((0, 0), s, font=fo)
        d.text((x + w / 2 - (b[0] + b[2]) / 2 + dx * w, y + h / 2 - (b[1] + b[3]) / 2 + dy * h), s, font=fo, fill=col)

    def neon(n, draw, col, wide=9):
        """Glass tube: a soft glow, the colour, a hot middle."""
        x, y, w, h = AT[n]
        m = Image.new("L", (w * 2, h * 2), 0)
        draw(ImageDraw.Draw(m))
        m = np.asarray(m.resize((w, h), Image.LANCZOS), float) / 255
        soft = lambda r: np.asarray(Image.fromarray((m * 255).astype("u1")).filter(ImageFilter.GaussianBlur(r)), float) / 255
        c = np.array(col, float)
        g = soft(wide)[..., None] * c * .8 + soft(wide / 3)[..., None] * c * .7 + m[..., None] * (c * .35 + 175)
        im.paste(Image.fromarray(np.clip(g, 0, 255).astype("u1")), (x, y))

    box("white", (255, 255, 255))

    def lantern(q):
        fo = font(F, 190)
        b = q.textbbox((0, 0), "The Lantern", font=fo)
        q.text((640 - (b[0] + b[2]) / 2, 120 - (b[1] + b[3]) / 2), "The Lantern", font=fo, fill=0, stroke_width=5, stroke_fill=255)
        q.text((640 - (b[0] + b[2]) / 2, 120 - (b[1] + b[3]) / 2), "The Lantern", font=fo, fill=0)
    neon("lantern", lantern, (255, 60, 30))

    def logo(q):
        o = dict(outline=255, width=9)
        q.ellipse([24, 24, 616, 616], **o)
        q.polygon([(210, 220), (430, 220), (460, 470), (180, 470)], outline=255, width=9)
        q.arc([230, 90, 410, 270], 180, 360, fill=255, width=9)
        q.line([(170, 220), (470, 220)], fill=255, width=9)
        q.line([(165, 500), (475, 500)], fill=255, width=9)
        q.line([(320, 230), (320, 262)], fill=255, width=7)
        q.polygon([(320, 270), (372, 372), (352, 432), (288, 432), (268, 372)], outline=255, width=9)
        q.polygon([(320, 345), (340, 395), (320, 425), (300, 395)], fill=255)
    neon("logo", logo, (255, 40, 60), 8)

    def coats(q):
        q.text((256, 80), "COATS", font=font(D, 92), anchor="mm", fill=255)
    neon("coats", coats, (255, 150, 60), 6)
    box("exit", (6, 60, 34)); text("exit", "EXIT", D, 38, (150, 255, 190))
    box("staff", (120, 14, 12)); text("staff", "STAFF ONLY", D, 32, (240, 225, 200))
    box("cellar", (18, 16, 15)); text("cellar", "CELLAR", D, 34, (230, 205, 150))
    box("lift", (18, 16, 15)); text("lift", "LIFT", D, 34, (230, 205, 150))
    for i, s in enumerate(["LIFT", "FREEZER", "SIGN", "STAGE"]):
        box("board%d" % i, (200, 190, 160)); text("board%d" % i, s, D, 28, (20, 18, 16))
    rng = np.random.default_rng(5)
    # posters
    P = [((150, 12, 20), "NIGHT\nPEOPLE", "every night till dawn"), ((18, 14, 40), "VESPER\n& THE\nDEAD AIR", "live, Friday"), ((20, 60, 58), "SLOW\nPULSE", "bring nobody"), ((180, 120, 40), "LADIES\nFREE", "before midnight")]
    for i, (c, s, t) in enumerate(P):
        x, y, w, h = box("poster%d" % i, c)
        if i == 0:
            d.ellipse([x + 30, y + 90, x + 130, y + 190], fill=(235, 200, 150))
        if i == 1:
            for k in range(9):
                d.line([(x, y + 230 - k * 9), (x + w, y + 150 - k * 4)], fill=(200, 40, 90), width=2)
        if i == 2:
            pts = [(x + k, y + 170 + 45 * math.sin(k * .16) * math.exp(-((k - 80) / 40) ** 2)) for k in range(w)]
            d.line(pts, fill=(240, 240, 220), width=3)
        d.multiline_text((x + 14, y + 14), s, font=font(D, 25), fill=(245, 235, 215) if i != 3 else (30, 14, 10), spacing=2)
        d.text((x + 14, y + h - 26), t, font=font(F, 18), fill=(245, 235, 215) if i != 3 else (30, 14, 10))
    # the guest book, open
    x, y, w, h = box("book", (218, 204, 172))
    d.rectangle([x + 126, y, x + 130, y + h], fill=(120, 100, 76))
    for p in range(2):
        for r in range(10):
            yy = y + 16 + r * 15
            if p == 1 and r > 4:
                break
            px = x + 12 + p * 128
            pts, u = [], 0
            L = rng.uniform(55, 100)
            while u < L:
                pts.append((px + u, yy + rng.uniform(-3.5, 3.5)))
                u += rng.uniform(2, 5)
            d.line(pts, fill=(44, 26, 30), width=1)
    x, y, w, h = box("list", (214, 204, 178))
    for r in range(11):
        d.line([(x + 10, y + 10 + r * 8), (x + 10 + rng.uniform(40, 80), y + 10 + r * 8)], fill=(50, 40, 40), width=2)
    # the LED wall's bars
    x, y, w, h = AT["bars"]
    for i in range(32):
        for j in range(12):
            d.rectangle([x + i * 8 + 1, y + j * 8 + 3, x + i * 8 + 6, y + j * 8 + 8], fill=(255, 255, 255))
    x, y, w, h = box("label", (225, 215, 190))
    for r in range(5):
        d.line([(x + 12, y + 20 + r * 14), (x + 80, y + 20 + r * 14)], fill=(40, 30, 30), width=3)
    # Isolde Vane, in oils: a tall pale woman in black before a red dusk; no face that one could swear to
    x, y, w, h = AT["isolde"]
    q = Image.new("RGB", (w, h))
    a = np.zeros((h, w, 3))
    Y, X = np.mgrid[0:h, 0:w]
    a += (np.array([70, 14, 10])[None, None] * np.exp(-(((X - 150) / 130) ** 2 + ((Y - 170) / 170) ** 2))[..., None] + np.array([14, 8, 7]))
    q = Image.fromarray(np.clip(a, 0, 255).astype("u1")); e = ImageDraw.Draw(q)
    e.polygon([(150, 118), (98, 175), (84, 300), (52, 420), (250, 420), (216, 300), (202, 175)], fill=(9, 6, 8))
    e.ellipse([118, 48, 182, 142], fill=(10, 6, 8)); e.polygon([(120, 100), (108, 230), (138, 170)], fill=(10, 6, 8)); e.polygon([(180, 100), (194, 230), (162, 170)], fill=(10, 6, 8))
    e.ellipse([130, 66, 170, 124], fill=(196, 180, 164)); e.polygon([(140, 118), (160, 118), (164, 168), (150, 196), (136, 168)], fill=(178, 160, 146))
    e.ellipse([137, 88, 147, 94], fill=(30, 8, 8)); e.ellipse([153, 88, 163, 94], fill=(30, 8, 8)); e.line([(143, 109), (157, 109)], fill=(110, 14, 18), width=3)
    e.ellipse([140, 292, 162, 312], fill=(180, 164, 150))
    q = q.filter(ImageFilter.GaussianBlur(1.6))
    n = np.asarray(q, float) * (1 + .10 * np.random.default_rng(2).standard_normal((h, w, 1)) * (np.sin(X * .9 + Y * .3) > 0)[..., None])
    im.paste(Image.fromarray(np.clip(n, 0, 255).astype("u1")), (x, y))
    x, y, w, h = box("note", (222, 212, 184))
    for r in range(13):
        d.line([(x + 16, y + 22 + r * 15), (x + 16 + rng.uniform(80, 148), y + 22 + r * 15)], fill=(40, 34, 60), width=2)
    x, y, w, h = box("badge", (232, 226, 210))
    d.rectangle([x, y, x + w, y + 26], fill=(140, 20, 18)); d.text((x + 10, y + 3), "The Lantern", font=font(F, 20), fill=(250, 235, 210))
    d.text((x + 10, y + 40), "RUTH", font=font(D, 40), fill=(20, 16, 16)); d.text((x + 10, y + 90), "Coat check", font=font(F, 22), fill=(60, 40, 40))
    x, y, w, h = box("photo", (240, 236, 226))
    d.rectangle([x + 7, y + 7, x + 122, y + 78], fill=(120, 140, 130)); d.ellipse([x + 46, y + 18, x + 84, y + 60], fill=(96, 58, 40)); d.rectangle([x + 36, y + 56, x + 94, y + 78], fill=(190, 60, 60)); d.ellipse([x + 38, y + 10, x + 92, y + 40], fill=(22, 15, 13))
    x, y, w, h = AT["window"]
    a = np.zeros((h, w, 3)); Y, X = np.mgrid[0:h, 0:w]
    for (cx, cy, r, c) in [(80, 90, 60, (220, 30, 60)), (170, 70, 70, (150, 30, 200)), (260, 100, 60, (230, 40, 40)), (160, 200, 120, (120, 14, 40))]:
        a += np.array(c) * np.exp(-(((X - cx) / r) ** 2 + ((Y - cy) / r) ** 2))[..., None] * .8
    for k in range(46):
        cx, cy = rng.uniform(0, w), rng.uniform(150, 235); hh = 26 + (cy - 150) * .35
        a[(np.abs(X - cx) < 5 + (cy - 150) * .05) & (Y > cy - hh * .6) & (Y < cy + hh)] *= .25
        a[((X - cx) ** 2 + (Y - cy + hh * .7) ** 2) < (4 + (cy - 150) * .04) ** 2] *= .25
    im.paste(Image.fromarray(np.clip(a, 0, 255).astype("u1")).filter(ImageFilter.GaussianBlur(1.5)), (x, y))
    x, y, w, h = box("meter", (222, 214, 190))
    for k in range(5):
        t = math.pi * (1 - k / 4 * .8 - .1); c = (x + w / 2, y + 104)
        d.line([(c[0] + 82 * math.cos(t), c[1] - 82 * math.sin(t)), (c[0] + 96 * math.cos(t), c[1] - 96 * math.sin(t))], fill=(180, 20, 16) if k == 4 else (30, 26, 24), width=5)
    x, y, w, h = box("gate", (26, 25, 25)); text("gate", "HARROW POINT\nCATHEDRAL MAIN", D, 22, (190, 170, 120))
    im.save(path)


if __name__ == "__main__":
    os.makedirs(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/club"), exist_ok=True)
    make(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/club/club_pics.png"))
