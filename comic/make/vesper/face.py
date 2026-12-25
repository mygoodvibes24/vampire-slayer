"""Vesper's face: that of the woman in red (assets/woman/woman_face.jpg, seen from the front, x -0.080..0.080 m, z 1.450..1.610),
with its brows and its grin painted out and her own drawn in: thin high brows, heavy lids, a shut mouth.
usage: python make/vesper/face.py <out folder>"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
S, K = 1024, 4
src = Image.open(os.path.join(HERE, "assets/woman/woman_face.jpg")).convert("RGB")
A = np.asarray(src).astype(np.float32)
M = 512.0  # the middle of her face


def shape(pts, both=True, blur=0.0):
    """a filled outline, smooth through its points -> how much of it is on every pixel"""
    p = np.array(pts, float); n = len(p); q = []
    for i in range(n):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % n], p[(i + 2) % n]
        for t in np.linspace(0, 1, 10, endpoint=False):
            q.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    im = Image.new("L", (S * K, S * K)); d_ = ImageDraw.Draw(im)
    for s in ((1, -1) if both else (1,)):
        d_.polygon([((M + s * (x - M)) * K, y * K) for x, y in q], fill=255)
    m = np.asarray(im.resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
    return nd.gaussian_filter(m, blur) if blur else m


def on(c, m, much=1.0):
    global A
    A = A + (np.array(c, np.float32) - A) * (m * much)[..., None]


def heal(m):
    """what is under `m` drawn from round it"""
    global A
    hole = nd.binary_dilation(m > .02, iterations=5); B = A.copy()
    ix = nd.distance_transform_edt(hole, return_indices=True)[1]; B[hole] = A[tuple(ix)][hole]
    for s in (24, 12, 6, 3):  # (smooth between its shores)
        for _ in range(12):
            C = np.stack([nd.gaussian_filter(B[..., k], s) for k in range(3)], -1); B[hole] = C[hole]
    w = nd.gaussian_filter(hole.astype(np.float32), 2.0)[..., None]; A = A * (1 - w) + B * w


# painted out: brows, the frown, the grin and its corners
heal(shape([(205, 295), (300, 318), (400, 365), (468, 412), (512, 420), (512, 330), (470, 330), (400, 330), (300, 280), (225, 280)]))
heal(shape([(180, 330), (215, 302), (330, 352), (455, 418), (455, 440), (400, 428), (300, 392), (238, 360)]))
heal(shape([(300, 765), (420, 772), (512, 775), (512, 978), (420, 965), (330, 900), (296, 820)]))
# the paint round her eyes, up to the brow, and the lids: heavier, longer
on((112, 92, 108), shape([(186, 438), (250, 372), (340, 372), (424, 440), (400, 460), (300, 425)], blur=14), .75)
on((58, 40, 54), shape([(176, 430), (236, 396), (320, 398), (408, 462), (330, 440), (250, 432)], blur=7), .9)
on((14, 9, 13), shape([(120, 372), (205, 416), (252, 414), (300, 420), (352, 440), (414, 482), (398, 480), (345, 458), (300, 446), (250, 444), (205, 446), (160, 414)], blur=.8))
on((20, 12, 16), shape([(196, 452), (240, 494), (300, 514), (360, 508), (410, 484), (360, 501), (300, 505), (246, 486)], blur=.8))
# brows: thin, drawn high, cold
on((12, 10, 14), shape([(446, 398), (440, 380), (380, 338), (300, 296), (236, 284), (182, 304), (140, 346), (186, 318), (240, 302), (300, 316), (376, 360)], blur=.8))
# the hollow of the cheeks, the side of the nose, the lid of the socket toward it
on((150, 140, 150), shape([(156, 560), (236, 640), (318, 742), (300, 800), (240, 740), (178, 660)], blur=13), .62)
on((168, 158, 168), shape([(462, 470), (474, 560), (456, 660), (470, 600), (452, 520)], blur=7), .55)
# the mouth, shut
lip = (86, 12, 24)
on(lip, shape([(398, 846), (440, 828), (482, 812), (498, 811), (512, 819), (526, 811), (542, 812), (584, 828), (626, 846), (570, 872), (512, 882), (454, 872)], both=False, blur=.9))
on(tuple(np.array(lip) * .62), shape([(400, 845), (450, 834), (512, 836), (574, 834), (624, 845), (560, 846), (512, 849), (464, 846)], both=False, blur=2.0))
on((58, 7, 16), shape([(420, 852), (466, 850), (512, 853), (558, 850), (604, 852), (560, 880), (512, 893), (464, 880)], both=False, blur=1.2), .9)
on((150, 44, 58), shape([(470, 862), (500, 859), (512, 862), (500, 874), (478, 872)], both=False, blur=3.5), .85)
on((8, 3, 6), shape([(390, 843), (440, 843), (490, 841), (512, 845), (534, 841), (584, 843), (634, 843), (584, 848), (534, 848), (512, 851), (490, 848), (440, 848)], both=False, blur=.7))
on((128, 116, 126), shape([(474, 910), (512, 905), (550, 910), (536, 922), (512, 925), (488, 922)], both=False, blur=6), .8)
on((140, 128, 138), shape([(500, 776), (512, 773), (524, 776), (520, 800), (512, 806), (504, 800)], both=False, blur=5), .55)
on((22, 14, 18), shape([(690, 590), (697, 587), (703, 591), (702, 599), (695, 602), (689, 597)], both=False, blur=.8))  # a mole
os.makedirs(sys.argv[1], exist_ok=True)
Image.fromarray(A.clip(0, 255).astype(np.uint8)).save(os.path.join(sys.argv[1], "vesper_face.jpg"), quality=93)
