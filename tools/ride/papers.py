"""The papers, photographs and clock faces of the lair, drawn here: game/assets/ride/papers.jpg (1024 square).
AT: name -> (u0, v0, u1, v1) in 255ths, because a corner's place is kept in a vertex colour."""
import os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SERIF = os.path.join(HERE, "../../game/assets/fonts/CormorantGaramond-Bold.ttf")
AT = {"map": (2, 2, 162, 110), "note": (168, 2, 218, 62), "photo": (168, 68, 252, 128), "group": (2, 116, 92, 176), "paper": (98, 116, 162, 200),
      "clock1": (168, 134, 208, 174), "clock2": (212, 134, 252, 174), "label": (2, 182, 62, 212), "emblem": (222, 2, 252, 62), "plan": (168, 180, 252, 240), "dial": (46, 216, 82, 252), "sign": (86, 206, 166, 224)}


def px(n):
    return [round(c / 255 * 1024) for c in AT[n]]


def font(s, f=SERIF):
    return ImageFont.truetype(f, s)


def paper(w, h, tone, seed, stain=.12):
    r = np.random.default_rng(seed)
    a = np.ones((h, w, 3)) * np.array(tone)
    for s, k in ((3, .03), (24, stain), (90, stain)):
        g = Image.fromarray((r.random((h // s + 2, w // s + 2)) * 255).astype("u1")).resize((w, h), Image.BICUBIC)
        a *= 1 + (np.asarray(g)[..., None] / 255 - .5) * 2 * k * np.array([.7, .9, 1.2])
    y, x = np.mgrid[0:h, 0:w]
    e = np.minimum(np.minimum(x, w - 1 - x) / w, np.minimum(y, h - 1 - y) / h)
    a *= (.72 + .28 * np.clip(e / .06, 0, 1))[..., None]
    return Image.fromarray(np.clip(a * 255, 0, 255).astype("u1"))


def scrawl(d, x, y, s, size, ink, rnd, f=None):
    """By hand: each letter a little off."""
    ft = font(size)
    for c in s:
        d.text((x + rnd.uniform(-.6, .6), y + rnd.uniform(-1.3, 1.3)), c, font=ft, fill=ink)
        x += ft.getlength(c) * .98
    return x


def make(out):
    im = Image.new("RGB", (1024, 1024), (90, 80, 62))
    rnd = random.Random(4)

    def put(n, p):
        x0, y0, x1, y1 = px(n)
        q = p.resize((x1 - x0 + 6, y1 - y0 + 6), Image.LANCZOS)
        im.paste(q, (x0 - 3, y0 - 3))

    # ---- Harrow Point: river, streets, his marks
    W, H = 1280, 864
    m = paper(W, H, (.80, .74, .58), 3)
    d = ImageDraw.Draw(m)
    river = [(0, 640), (180, 600), (360, 640), (560, 720), (800, 700), (1010, 760), (1280, 720)]
    d.line(river, fill=(120, 140, 138), width=92, joint="curve")
    street = (104, 92, 72)
    for i in range(-3, 22):
        x = i * 74 + rnd.uniform(-8, 8)
        d.line([(x, 0), (x + 90, 580 + rnd.uniform(-20, 40))], fill=street, width=rnd.choice((2, 2, 5)))
    for j in range(9):
        y = 30 + j * 66
        d.line([(0, y + rnd.uniform(-8, 8)), (1280, y - 40 + rnd.uniform(-8, 8))], fill=street, width=rnd.choice((2, 3, 6)))
    for i in range(12):
        x = i * 112 + 20
        d.line([(x, 760 + 20 * math.sin(i)), (x + 40, 864)], fill=street, width=2)
    d.line([(330, 864), (420, 640), (480, 420)], fill=(60, 50, 40), width=9)
    for a in ((520, 180, 640, 300), (900, 330, 1010, 420)):
        d.rectangle(a, fill=(138, 146, 108), outline=street)
    d.text((44, 26), "HARROW POINT", font=font(76), fill=(58, 48, 36))
    d.text((48, 104), "City and Harbour", font=font(38), fill=(84, 72, 54))
    d.text((900, 712), "The Harrow", font=font(40), fill=(70, 88, 90))
    red = (168, 22, 14)
    for (x, y) in [(210, 250), (300, 420), (420, 330), (560, 420), (690, 210), (760, 480), (840, 300), (980, 190), (1100, 420), (1160, 260), (640, 520), (380, 170)]:
        for q in (-1, 1):
            d.line([(x - 15 + rnd.uniform(-3, 3), y - 15 * q), (x + 15, y + 15 * q + rnd.uniform(-3, 3))], fill=red, width=6)
    c = (800, 392)
    for q in range(3):
        d.ellipse((c[0] - 58 - q * 3, c[1] - 48 + q * 2, c[0] + 54 + q * 4, c[1] + 50 - q * 2), outline=red, width=5)
    scrawl(d, 868, 402, "THE LANTERN?", 46, red, rnd)
    d.line([(420, 640), (480, 420), (640, 400), (742, 392)], fill=red, width=6)
    for x in (320, 640, 960):
        d.line([(x, 0), (x, H)], fill=(168, 154, 120), width=3)
    d.line([(0, 432), (W, 432)], fill=(168, 154, 120), width=3)
    put("map", m)

    # ---- Tess's note
    n = paper(400, 480, (.86, .83, .74), 9, .06)
    d = ImageDraw.Draw(n)
    for y in range(92, 470, 44):
        d.line([(0, y), (400, y)], fill=(160, 170, 182), width=1)
    ink = (22, 26, 48)
    y = 44
    for s, z in (("Dom,", 50), ("Merrow Street.", 50), ("The club. Tonight.", 46), ("Bring the silver.", 50), ("Don't be late.", 46), ("        T.", 60)):
        scrawl(d, 34, y, s, z, ink, rnd)
        y += 66
    put("note", n)

    # ---- the two of them, years ago, on a pier; a white rim
    def photo(w, h, seed, draw, rim=16):
        r = np.random.default_rng(seed)
        g = Image.new("L", (w, h), 150)
        draw(ImageDraw.Draw(g), g)
        g = g.filter(ImageFilter.GaussianBlur(2.6))
        a = np.asarray(g).astype(float) / 255 + r.normal(0, .025, (h, w))
        a = a * .78 + .10
        p = np.stack([a * .98, a * .86, a * .66], 2)
        y, x = np.mgrid[0:h, 0:w]
        q = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y)) < rim
        p[q] = (.80, .76, .66)
        return Image.fromarray(np.clip(p * 255, 0, 255).astype("u1"))

    def child(d, x, y, h, girl, tone):
        """Seen from the front: head, coat, legs."""
        k = h / 100
        E = lambda a, b, c, e, t: d.ellipse((x + a * k, y + b * k, x + c * k, y + e * k), fill=t)
        d.polygon([(x - 13 * k, y - 24 * k), (x - 3 * k, y - 24 * k), (x - 4 * k, y + 2 * k), (x - 12 * k, y + 2 * k)], fill=tone - 14)
        d.polygon([(x + 3 * k, y - 24 * k), (x + 13 * k, y - 24 * k), (x + 12 * k, y + 2 * k), (x + 4 * k, y + 2 * k)], fill=tone - 14)
        d.polygon([(x - 13 * k, y - 78 * k), (x + 13 * k, y - 78 * k), (x + (19 if girl else 15) * k, y - 22 * k), (x - (19 if girl else 15) * k, y - 22 * k)], fill=tone)
        for s in (-1, 1):
            d.line([(x + s * 14 * k, y - 75 * k), (x + s * 20 * k, y - 38 * k)], fill=tone - 6, width=max(2, int(7 * k)))
        if girl:
            E(-11.5, -104, 11.5, -76, 30)
        E(-9, -101, 9, -79, 92)
        E(-10, -105, 10, -91, 22)
        for s in (-1, 1):
            E(s * 4 - 1.3, -92, s * 4 + 1.3, -89.5, 30)
        d.arc((x - 4 * k, y - 90 * k, x + 4 * k, y - 83 * k), 20, 160, fill=46, width=max(1, int(1.4 * k)))

    def pier(d, g):
        w, h = g.size
        for y in range(h):
            d.line([(0, y), (w, y)], fill=int(205 - 55 * y / h) if y < h * .52 else int(128 - 30 * (y - h * .5) / h))
        d.polygon([(w * .12, h), (w * .40, h * .52), (w * .60, h * .52), (w * .95, h)], fill=96)
        for i in range(9):
            y = h * (.54 + .46 * (i / 8) ** 1.6)
            d.line([(w * .1, y), (w * .97, y)], fill=74, width=2)
        for x in (.27, .75):
            d.rectangle((w * x, h * .46, w * x + 12, h * .8), fill=50)
        child(d, w * .44, h * .93, h * .78, True, 62)
        child(d, w * .64, h * .94, h * .56, False, 118)
        d.line([(w * .44 + 58, h * .66), (w * .60, h * .72)], fill=66, width=14)  # her arm round him
    ph = photo(660, 470, 5, pier, 22)
    put("photo", ph)

    def group(d, g):
        w, h = g.size
        d.rectangle((0, 0, w, h), fill=86)
        for i in range(0, h, 16):
            for j in range(-1, w // 38 + 1):
                x = j * 38 + (19 if i // 16 % 2 else 0)
                d.rectangle((x, i, x + 35, i + 13), fill=100 + rnd.randint(-10, 10))
        d.rectangle((0, h * .90, w, h), fill=68)
        for i, (x, k, gl) in enumerate(((.12, .74, 0), (.27, .80, 0), (.42, .72, 1), (.57, .80, 0), (.72, .70, 0), (.87, .76, 1))):
            child(d, w * x, h * .95, h * k, gl, 40 + (i * 17) % 44)
            d.ellipse((w * x + 24, h * .60, w * x + 40, h * .68), fill=236)
        d.text((w * .5, h * .06), "", fill=230)
    p = photo(700, 470, 8, group, 20)
    d = ImageDraw.Draw(p)
    scrawl(d, 200, 434, "The Lamplighters", 26, (50, 40, 34), rnd)
    put("group", p)

    # ---- the last paper that came out
    n = paper(520, 680, (.72, .69, .60), 12, .10)
    d = ImageDraw.Draw(n)
    d.text((40, 24), "Harrow Point Courier", font=font(50), fill=(26, 24, 22))
    d.line([(24, 92), (496, 92)], fill=(40, 38, 34), width=3)
    d.text((26, 102), "CITY GOES DARK", font=font(57), fill=(20, 18, 16))
    d.text((26, 170), "Eleven missing in one night", font=font(36), fill=(30, 28, 26))
    d.rectangle((26, 224, 330, 440), fill=(46, 44, 42))
    for i in range(18):
        x = 30 + i * 17
        d.rectangle((x, 300 - (i * 37) % 60, x + 13, 440), fill=(26, 25, 25))
    d.ellipse((230, 240, 262, 272), fill=(150, 146, 134))
    for x0, y0, x1 in ((346, 226, 494), (26, 456, 170), (188, 456, 330), (346, 456, 494)):
        for y in range(y0, 660, 13):
            d.line([(x0, y), (x1 - rnd.choice((0, 0, 0, 30)), y)], fill=(96, 92, 84), width=4)
    put("paper", n)

    # ---- clock faces, both stopped (the power went at nine minutes to two... these need none: they tick)
    for n_, hr, mn, base in (("clock1", 11, 41, (222, 212, 186)), ("clock2", 11, 42, (206, 192, 160))):
        z = 400
        c = paper(z, z, tuple(v / 255 for v in base), 20 + mn, .08)
        d = ImageDraw.Draw(c)
        d.ellipse((6, 6, z - 6, z - 6), outline=(38, 30, 24), width=9)
        R = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
        for i in range(60):
            a = math.tau * i / 60
            r0 = 172 if i % 5 else 164
            d.line([(z / 2 + math.sin(a) * r0, z / 2 - math.cos(a) * r0), (z / 2 + math.sin(a) * 182, z / 2 - math.cos(a) * 182)], fill=(30, 26, 22), width=3 if i % 5 else 6)
        for i, s in enumerate(R):
            a = math.tau * i / 12
            d.text((z / 2 + math.sin(a) * 134, z / 2 - math.cos(a) * 134), s, font=font(48), fill=(26, 22, 20), anchor="mm")
        for a, l, w in ((math.tau * (hr + mn / 60) / 12, 88, 12), (math.tau * mn / 60, 146, 7)):
            d.line([(z / 2 - math.sin(a) * 24, z / 2 + math.cos(a) * 24), (z / 2 + math.sin(a) * l, z / 2 - math.cos(a) * l)], fill=(14, 12, 12), width=w)
        d.ellipse((z / 2 - 13, z / 2 - 13, z / 2 + 13, z / 2 + 13), fill=(90, 66, 26))
        put(n_, c)

    # ---- the rounds' box, a lantern (their sign), a drawing of the club, a radio's dial
    n = paper(480, 240, (.52, .13, .09), 31, .10)
    d = ImageDraw.Draw(n)
    d.rectangle((14, 14, 466, 226), outline=(222, 204, 160), width=5)
    d.text((240, 84), "SILVER", font=font(108), fill=(230, 214, 172), anchor="mm")
    d.text((240, 176), "10 mm  -  24 rounds", font=font(44), fill=(222, 204, 160), anchor="mm")
    put("label", n)
    n = paper(240, 480, (.10, .085, .07), 33, .10)
    d = ImageDraw.Draw(n)
    g = (206, 160, 74)
    d.rectangle((10, 10, 230, 470), outline=g, width=4)
    d.arc((76, 60, 164, 150), 180, 360, fill=g, width=8)
    d.polygon([(66, 120), (174, 120), (190, 156), (50, 156)], outline=g, width=7)
    d.polygon([(62, 168), (178, 168), (166, 300), (74, 300)], outline=g, width=7)
    d.polygon([(120, 184), (146, 236), (134, 284), (106, 284), (94, 236)], fill=(240, 200, 110))
    d.rectangle((56, 306, 184, 326), fill=g)
    for i, s in enumerate(("KEEP", "A LIGHT")):
        d.text((120, 372 + 48 * i), s, font=font(50), fill=g, anchor="mm")
    put("emblem", n)
    n = paper(660, 470, (.70, .72, .70), 35, .08)
    d = ImageDraw.Draw(n)
    ink = (30, 40, 74)
    for a in ((60, 80, 420, 330), (420, 80, 600, 220), (420, 220, 600, 330), (60, 330, 300, 420)):
        d.rectangle(a, outline=ink, width=4)
    for i in range(9):
        d.line([(320 + i * 11, 330), (320 + i * 11, 420)], fill=ink, width=3)
    scrawl(d, 70, 24, "way down??", 44, (168, 22, 14), rnd)
    d.line([(200, 70), (356, 360)], fill=(168, 22, 14), width=5)
    scrawl(d, 120, 180, "floor", 40, ink, rnd)
    scrawl(d, 446, 130, "office", 34, ink, rnd)
    put("plan", n)
    n = paper(300, 300, (.80, .62, .30), 39, .05)
    d = ImageDraw.Draw(n)
    for i in range(41):
        a = math.radians(-130 + i * 6.5)
        r0 = 108 if i % 5 else 96
        d.line([(150 + math.sin(a) * r0, 160 - math.cos(a) * r0), (150 + math.sin(a) * 124, 160 - math.cos(a) * 124)], fill=(40, 26, 14), width=3)
    d.line([(150, 160), (196, 66)], fill=(170, 20, 10), width=5)
    put("dial", n)
    n = paper(1280, 288, (.055, .10, .08), 41, .10)
    d = ImageDraw.Draw(n)
    d.rectangle((14, 14, 1266, 274), outline=(190, 150, 76), width=8)
    d.text((640, 140), "CLOCKS REPAIRED", font=font(134), fill=(214, 176, 98), anchor="mm")
    put("sign", n)
    im.save(out, quality=90, subsampling=0)


if __name__ == "__main__":
    make(os.path.join(HERE, "../../game/assets/ride/papers.jpg"))
