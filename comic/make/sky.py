"""The red sky with its two spotted moons, as a picture all round.  usage: sky.py <out.jpg>"""
import numpy as np, sys
from PIL import Image
W, H = 2048, 1024
rng = np.random.default_rng(3); G = rng.random((256, 256))
def ns(x, y):
    i, j = np.floor(x).astype(int), np.floor(y).astype(int); f, g = x - i, y - j; f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g); a = lambda p, q: G[p % 256, q % 256]
    return (a(i, j) * (1 - f) + a(i + 1, j) * f) * (1 - g) + (a(i, j + 1) * (1 - f) + a(i + 1, j + 1) * f) * g
fb = lambda x, y: ns(x, y) * .5 + ns(x * 2.1, y * 2.1) * .3 + ns(x * 4.3, y * 4.3) * .2
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
mix = lambda a, b, t: a * (1 - t[..., None]) + b * t[..., None]
th = (np.arange(H) + .5) / H * np.pi; ph = ((np.arange(W) + .5) / W - .5) * 2 * np.pi; ph, th = np.meshgrid(ph, th)
d = np.stack([np.sin(ph) * np.sin(th), np.cos(th), -np.cos(ph) * np.sin(th)], -1)  # the middle of the picture lies at -Z
y = d[..., 1]; c = mix(np.array([.34, .012, .014]), np.array([.015, .002, .004]), ss(0, .75, y))
cl = fb(d[..., 0] * 4 + d[..., 2] * 1.7 + 50, y * 8 + d[..., 2] + 50); c = c * (1.3 + (0.25 - 1.3) * ss(.50, .535, cl))[..., None]
for m in ((.10, .27, 1.), (-.16, .20, -1.)):
    m = np.array(m) / np.linalg.norm(m); a = np.arccos(np.clip(d @ m, -1, 1)); c = c + np.array([.55, .03, .02]) * np.exp(-a * 6)[..., None]
    r = np.cross(m, [0, 1, 0]); r /= np.linalg.norm(r); sp = ss(.50, .56, fb((d @ r) * 14 + 57, y * 14 + 57)); disc = mix(np.array([.95, .25, .18]), np.array([.62, .06, .05]), sp)
    c = mix(c, disc, 1 - ss(.128, .131, a))
s = np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)
Image.fromarray((np.clip(s, 0, 1) * 255 + .5).astype(np.uint8)).save(sys.argv[1], quality=90)
