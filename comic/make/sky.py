"""Where the clouds of the red sky and the spots of its two moons lie, for shaders/sky.gdshader, which paints them.
Red: the clouds, all round; green and blue: the spots of each moon, in the middle of the picture.  usage: sky.py <out.png>"""
import numpy as np, sys
from PIL import Image
W, H = 1024, 512
rng = np.random.default_rng(3); G = rng.random((256, 256))
def ns(x, y):
    i, j = np.floor(x).astype(int), np.floor(y).astype(int); f, g = x - i, y - j; f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g); a = lambda p, q: G[p % 256, q % 256]
    return (a(i, j) * (1 - f) + a(i + 1, j) * f) * (1 - g) + (a(i, j + 1) * (1 - f) + a(i + 1, j + 1) * f) * g
fb = lambda x, y: ns(x, y) * .5 + ns(x * 2.1, y * 2.1) * .3 + ns(x * 4.3, y * 4.3) * .2
hill = lambda v, lo, hi: np.clip((v - lo) / (hi - lo) * .4 + .3, 0, 1)  # .3 .. .7 is its edge, and a good way to both sides
th = (np.arange(H) + .5) / H * np.pi; ph = ((np.arange(W) + .5) / W - .5) * 2 * np.pi; ph, th = np.meshgrid(ph, th)
d = np.stack([np.sin(ph) * np.sin(th), np.cos(th), -np.cos(ph) * np.sin(th)], -1)  # the middle of the picture lies at -Z
y = d[..., 1]; out = [hill(fb(d[..., 0] * 4 + d[..., 2] * 1.7 + 50, y * 8 + d[..., 2] + 50), .50, .535)]
u, v = np.meshgrid(((np.arange(W) + .5) / W - .5) / .25, ((np.arange(H) + .5) / H - .5) / .5)
for m in ((.10, .27, 1.), (-.16, .20, -1.)):
    m = np.array(m) / np.linalg.norm(m); k = 2 * .1295 + .02; out.append(hill(fb(u * k * 14 + 57, (v * k + m[1]) * 14 + 57), .50, .56))
# (few steps make a small file; the shader's cubic reading smooths them)
Image.fromarray((np.round(np.stack(out, -1) * 31) * 255 / 31 + .5).astype(np.uint8)).save(sys.argv[1], optimize=True)
