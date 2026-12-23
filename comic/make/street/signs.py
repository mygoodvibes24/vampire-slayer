"""The lettering of Merrow Street: 16 rows of 512 x 64, all of them invented names. signs.py OUT.png"""
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
FF = "/usr/share/fonts/truetype/"
SERIF, SANS, BOOK, ITAL = FF + "freefont/FreeSerifBold.ttf", FF + "freefont/FreeSansBold.ttf", FF + "crosextra/Caladea-Bold.ttf", FF + "crosextra/Caladea-BoldItalic.ttf"
ROWS = [("DOVE LAUNDRY", BOOK), ("HALLORAN & DAUGHTERS", SERIF), ("MERROW STREET DRUGS", SANS), ("ROOK & SON  TAILORS", BOOK),
    ("THE LANTERN", SERIF), ("PENNYWICK BOOKS", ITAL), ("NIGHT OWL DINER", SANS), ("CLOCK REPAIRS", SERIF),
    ("v:HOTEL ORLA", SANS), ("v:LANTERN", SERIF), ("LOANS  -  GOLD  -  WATCHES", SANS), ("14  CANAL STREET", SANS),
    ("BARLOW'S BAKERY", ITAL), ("OPEN", SANS), ("TO LET", BOOK), ("HARROW POINT RECORDS", SANS)]


def make(out):
    im = Image.new("L", (512, 1024), 0)
    for i, (t, font) in enumerate(ROWS):
        k = 4
        up = t.startswith("v:")
        t = t.removeprefix("v:")
        cell = Image.new("L", (512 * k, 64 * k), 0)
        d = ImageDraw.Draw(cell)
        if up:  # (letters one under the other, laid on their side)
            step = 512 * k / len(t)
            for j, ch in enumerate(t):
                one = Image.new("L", (64 * k, int(step)), 0)
                f = ImageFont.truetype(font, int(min(58 * k, step * 1.1)))
                ImageDraw.Draw(one).text((32 * k, step / 2), ch, 255, f, anchor="mm")
                cell.paste(one.rotate(90, expand=True), (int(j * step), 0))
        else:
            px = 58 * k
            while d.textlength(t, ImageFont.truetype(font, px)) > 480 * k:
                px -= 2
            d.text((256 * k, 33 * k), t, 255, ImageFont.truetype(font, px), anchor="mm")
        im.paste(cell.resize((512, 64), Image.LANCZOS), (0, i * 64))
    im.save(out)


if __name__ == "__main__":
    make(sys.argv[1])
