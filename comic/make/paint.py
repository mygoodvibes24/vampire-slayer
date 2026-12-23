"""Stage 3. The picture cleaned: what lamp shine and grey patches were painted into the jacket and trousers comes out,
so that only the game's ink light lights him. Face and hands are left as they are.  usage: paint.py <work folder> <out.jpg>"""
import bpy, sys, os, numpy as np
from PIL import Image
from scipy import ndimage as nd
W, OUT = sys.argv[1:3]
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'cut.blend'))
me = bpy.data.objects['Full'].data; S = 2048
get = lambda c, a, n, t: (lambda x: (c.foreach_get(a, x), x)[1])(np.empty(len(c) * n, t)).reshape(-1, n)
co = get(me.vertices, 'co', 3, np.float32); no = get(me.vertices, 'normal', 3, np.float32)
tri = get(me.loops, 'vertex_index', 1, np.int32).reshape(-1, 3); uv = get(me.uv_layers[0].data, 'uv', 2, np.float32).reshape(-1, 3, 2)
part = get(me.attributes['part'].data, 'value', 1, np.int32)[:, 0]
P = np.zeros((S, S, 3), np.float32); Nn = P.copy(); L = np.full((S, S), -1, np.int8)
rng = np.random.default_rng(1)
for k in range(24):  # where on him every spot of the picture lies
    a, b = rng.random((2, len(tri), 1)).astype(np.float32); f = a + b > 1; a = np.where(f, 1 - a, a); b = np.where(f, 1 - b, b); c = 1 - a - b
    p = uv[:, 0] * a + uv[:, 1] * b + uv[:, 2] * c; i = np.clip((p[:, 0] * S).astype(int), 0, S - 1); j = np.clip(((1 - p[:, 1]) * S).astype(int), 0, S - 1)
    P[j, i] = co[tri[:, 0]] * a + co[tri[:, 1]] * b + co[tri[:, 2]] * c; Nn[j, i] = no[tri[:, 0]] * a + no[tri[:, 1]] * b + no[tri[:, 2]] * c; L[j, i] = part
print('covered', (L >= 0).mean())
d, ix = nd.distance_transform_edt(L < 0, return_indices=True)
P = P[tuple(ix)]; Nn = Nn[tuple(ix)]; L = L[tuple(ix)]; L[d > 12] = -1
A = np.asarray(Image.open(os.path.join(W, 'src.png')).convert('RGB')).astype(np.float32)
x, y, z = P[..., 0], P[..., 1], P[..., 2]; ax = np.abs(x)
lum = A @ [.3, .59, .11]; warm = A[..., 0] - A[..., 2]
hand = (ax > np.interp(z, [.83, 1.02], [.36, .44])) & (z < 1.03)
skin = (warm > 22) & (lum > 30)
leather = nd.binary_dilation(skin & (z < 1.53) & ~hand, iterations=3)  # straps, belt, holster
arm = ax > np.interp(z, [.8, .95, 1.1, 1.2, 1.33, 1.45], [.29, .27, .235, .215, .20, .22])
shirt = (L == 0) & (ax < .085) & (y < -.05) & (z < 1.5) & ~arm
coat = (L == 0) & (z < 1.60) & ~hand & ~leather & ~shirt & ~((z > 1.47) & (ax < .075) & (y < -.01)) & ~((z > 1.545) & (ax < .08) & (y < .05)) & (warm < 25)
legs = (L == 1) & (z > .24) & ~leather
B = A.copy()
grain = nd.gaussian_filter(rng.standard_normal((S, S)), 1.2) * 3.5
# 1 the grey patches: big pale areas on his flanks, under the arms and on the trousers' sides
flank = coat & ~arm & (ax > .125) & (z > .94) & (z < 1.36)
pale = flank & (nd.uniform_filter(lum, 9) > 58)
pale |= flank & (nd.uniform_filter(lum, 21) > 64)
pale = nd.binary_dilation(nd.binary_opening(pale, iterations=2), iterations=9) & flank
ink = np.array([27, 28, 31], np.float32)
fill = ink + np.clip((lum - 90) * .05, -6, 5)[..., None] + grain[..., None]
w = nd.gaussian_filter(pale.astype(np.float32), 2.5)[..., None]; w = np.where(flank[..., None], w, 0)
B = B * (1 - w) + fill * w
hip = legs & (ax > .10) & (z > .60)
blue = hip & (nd.uniform_filter(lum, 11) > 66)
blue = nd.binary_dilation(nd.binary_opening(blue, iterations=2), iterations=10) & hip
base = np.median(A[legs & (lum > 35) & (lum < 70)], 0); print('trousers', base, 'patches', pale.sum(), blue.sum())
w = nd.gaussian_filter(blue.astype(np.float32), 4)[..., None]
B = B * (1 - w) + (base + np.clip((lum - 75) * .12, -8, 5)[..., None] + grain[..., None]) * w
# 2 the shine on the leather stays as a drawn accent, not as a lamp
l2 = B @ [.3, .59, .11]
def press(lim, soft): return np.where(l2 > lim, (lim + soft * (1 - np.exp(-np.maximum(l2 - lim, 0) / soft))) / np.maximum(l2, 1), 1.0)
metal = coat & (lum > 105) & (nd.uniform_filter(lum, 25) < 60) & (y < -.05) & ~arm  # zips and buttons keep theirs
k = np.where(coat & ~nd.binary_dilation(metal, iterations=3), press(46, 34), 1.0); k = np.where(legs, press(62, 20), k)
B = B * nd.gaussian_filter(k, 1.0)[..., None]
cool = coat | legs  # blue light painted in: back to the cloth's own grey
g = B @ [.3, .59, .11]; tint = np.where(coat[..., None], [.98, 1.0, 1.06], [.95, 1.0, 1.12])
B = np.where(cool[..., None], B * .45 + g[..., None] * tint * .55, B)
for (u, v), c in (((.908, 1 - .167), (9, 9, 10)), ((.5117, .5664), (31, 32, 35))):  # slim.py's plain spots
    B[int((1 - v) * S) - 14:int((1 - v) * S) + 14, int(u * S) - 14:int(u * S) + 14] = c
Image.fromarray(np.clip(B, 0, 255).astype(np.uint8)).save(OUT, quality=93, subsampling=0)
Image.fromarray(np.clip(B, 0, 255).astype(np.uint8)).save(os.path.join(W, 'clean.png'))
dbg = np.stack([coat * 90 + pale * 160, legs * 90 + blue * 160, leather * 200], -1).astype(np.uint8); Image.fromarray(dbg).resize((900, 900)).save(os.path.join(W, 'dbg.png'))
