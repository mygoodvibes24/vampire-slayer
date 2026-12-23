"""The woman in red, stage 3. Her pictures: the cloth, hair and hands cleaned, dark claws; a map of coat, belt, black
cloth and hair, so that one body can wear many colours; and a closer picture of her face with the eyes drawn anew (white,
iris, pupil, lids).  usage: woman/paint.py <work folder> <out folder>"""
import bpy, sys, os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
W, OUT = sys.argv[1:3]
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'parts.blend')); hv = np.empty(len(bpy.data.objects['Head'].data.vertices) * 3, np.float32); bpy.data.objects['Head'].data.vertices.foreach_get('co', hv); hv = hv.reshape(-1, 3)
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'cut.blend'))
me = bpy.data.objects['Full'].data; S = 2048
get = lambda c, a, n, t: (lambda x: (c.foreach_get(a, x), x)[1])(np.empty(len(c) * n, t)).reshape(-1, n)
co = get(me.vertices, 'co', 3, np.float32)
tri = get(me.loops, 'vertex_index', 1, np.int32).reshape(-1, 3); uv = get(me.uv_layers[0].data, 'uv', 2, np.float32).reshape(-1, 3, 2)
part = get(me.attributes['part'].data, 'value', 1, np.int32)[:, 0]; skin_ = np.load(os.path.join(W, 'skin.npz'))['skin']
sk = np.where((skin_[tri] == 1).sum(1) >= 2, 1, np.where((skin_[tri] == 2).sum(1) >= 2, 2, 0)).astype(np.int8)
P = np.zeros((S, S, 3), np.float32); L = np.full((S, S), -1, np.int8); K = np.zeros((S, S), np.int8)
rng = np.random.default_rng(1)
for k in range(24):  # where on her every spot of the picture lies
    a, b = rng.random((2, len(tri), 1)).astype(np.float32); f = a + b > 1; a = np.where(f, 1 - a, a); b = np.where(f, 1 - b, b); c = 1 - a - b
    p = uv[:, 0] * a + uv[:, 1] * b + uv[:, 2] * c; i = np.clip((p[:, 0] * S).astype(int), 0, S - 1); j = np.clip(((1 - p[:, 1]) * S).astype(int), 0, S - 1)
    P[j, i] = co[tri[:, 0]] * a + co[tri[:, 1]] * b + co[tri[:, 2]] * c; L[j, i] = part; K[j, i] = sk
d, ix = nd.distance_transform_edt(L < 0, return_indices=True)
P = P[tuple(ix)]; L = L[tuple(ix)]; K = K[tuple(ix)]
A = np.asarray(Image.open(os.path.join(W, 'src.png')).convert('RGB')).astype(np.float32)
x, y, z = P[..., 0], P[..., 1], P[..., 2]; ax = np.abs(x)
lum = A @ [.3, .59, .11]; mx = np.maximum(A[..., 1], A[..., 2]); sm = lambda v, s: nd.gaussian_filter(v.astype(np.float32), s)
redness = sm(A[..., 0] - mx, 1.5) / (sm(A[..., 0], 1.5) + 8)
cloth = K == 0
coat = cloth & (L == 0) & (redness > .22)
# (ink strokes and deep folds in the red are coat too, the black under it is a broad thing)
black = nd.binary_opening(cloth & ~coat, iterations=6); black = nd.binary_dilation(black, iterations=5) & cloth & ~coat
coat = cloth & (L == 0) & ~black
belt = coat & (ax < .165) & (((z > 1.078) & (z < 1.122)) | ((x > .030) & (x < .080) & (y < -.095) & (z > .835) & (z < 1.10)))
legs = (L == 1) | (black & (z < 1.0) & (ax < .25)); shirt = black & (z > 1.15) & (ax < .12)
skinpx = (K == 1) & (sm(lum, 2.5) > 118) & (sm(lum, 1) > 95)
hairw = np.where((K == 1) & ((z > 1.44) | (y > .0)), 1 - np.clip((sm(lum, 1.2) - 92) / 45, 0, 1), 0)
face_ = (K == 1) & (y < -.050) & (ax < .062) & (z < 1.600)  # brows, lips and shadows of her face are not hair
hairw = np.where(face_, 0, hairw)
lk = np.load(os.path.join(W, 'lock.npy')); from scipy.spatial import cKDTree; near = np.nonzero(face_ & (z > 1.525)); q = P[near]  # but the lock before it is
a_, b_ = cKDTree(hv[lk]).query(q)[0], cKDTree(hv[~lk]).query(q)[0]; hairw[near] = np.where((a_ < b_) & (a_ < .006), 1, 0)
B = A.copy()
# 1 her hair black without the brown light in it; the coat's shine an accent, not a lamp; no violet in it
m = lum[..., None]; h = hairw[..., None]; B = B * (1 - h) + (B * .25 + m * np.array([.97, .98, 1.06]) * .75) * h
l2 = B @ [.3, .59, .11]; g = np.where(coat & (l2 > 84), (84 + 26 * (1 - np.exp(-np.maximum(l2 - 84, 0) / 26))) / np.maximum(l2, 1), 1.0); B *= sm(g, 1.0)[..., None]
v = coat[..., None] * .75; t = B.copy(); t[..., 2] = np.minimum(B[..., 2], B[..., 1] * 1.12 + 2); B = B * (1 - v) + t * v
# 2 hands: the smears off the fingers, and claws
TIPS = np.array([((.404, -.114, .876), (.410, -.129, .851)), ((.467, -.100, .834), (.475, -.106, .801)), ((.469, -.077, .832), (.476, -.083, .795)), ((.457, -.053, .834), (.456, -.058, .803)), ((.440, -.035, .842), (.439, -.040, .819))])
hd = K == 2; l2 = sm(B @ [.3, .59, .11], 1.2); up = np.clip((132 - l2) / 60, 0, 1) * (hd & (z < .915)); B = B + (up * 78)[..., None] * np.array([1.0, .985, .98])
q = np.stack([ax, y, z], -1); claw = np.zeros((S, S), np.float32)
for a, b in TIPS:
    e = b - a; n = np.linalg.norm(e); w = (q - a) @ (e / n); off = np.linalg.norm(q - a - w[..., None] * (e / n), axis=-1); claw = np.maximum(claw, np.clip((w - n * .36) / .0025, 0, 1) * (off < .013))
claw = sm(claw * hd, .8)[..., None]; B = B * (1 - claw) + (np.array([46, 8, 12]) + (B - 150) * .10) * claw


# 3 the empty squares: collar, coiled hair, black cloth (slim.py SPOT)
def square(u, v, h, f):
    r = int(h * S) + 6; i, j = int(u * S), int((1 - v) * S); a, b = np.meshgrid(np.arange(-r, r) / (h * S), -np.arange(-r, r) / (h * S)); c = f(a, b); B[j - r:j + r, i - r:i + r] = c; return j - r, j + r, i - r, i + r


cm = np.median(B[coat & (lum > 45)], 0); print('coat', cm)
ink = lambda d, w: np.clip(1 - np.abs(d) / w, 0, 1)
sqc = square(.57910, .31299, .030, lambda a, b: cm * (1.02 + .10 * b)[..., None] * (1 - .8 * ink(b - .52, .035)[..., None]))
r2 = np.random.default_rng(4); bands = nd.gaussian_filter1d(r2.random(400), 2.0)
def coil(a, b): s = bands[np.clip(((b * .5 + .5) * 200 + 60 + 6 * np.sin(a * 3)).astype(int), 0, 399)]; return (20 + 44 * np.clip((s - .52) * 6, 0, 1) * (.5 + .5 * np.sin(a * 5 + b * 3)))[..., None] * np.array([.97, .98, 1.06])
sqh = square(.16260, .35742, .030, coil); sqb = square(.26270, .70117, .026, lambda a, b: np.full(a.shape + (3,), 24.0))
B = np.clip(B, 0, 255); Image.fromarray(B.astype(np.uint8)).save(os.path.join(OUT, 'woman.jpg'), quality=91, subsampling=0); Image.fromarray(B.astype(np.uint8)).save(os.path.join(W, 'clean.png'))
M = np.stack([coat & ~belt, belt, legs | shirt | (black & ~hd), hairw], -1).astype(np.float32)
for sq, v in ((sqc, (1, 0, 0, 0)), (sqh, (0, 0, 0, 1)), (sqb, (0, 0, 1, 0))): M[sq[0]:sq[1], sq[2]:sq[3]] = v
lin = ((B / 255 + .055) / 1.055) ** 2.4; print('middles, linear: coat %.4f belt %.4f black %.4f hair %.4f' % tuple(np.median(lin[M[..., k] > .5].mean(1)) for k in range(4)))
M = M.reshape(S // 2, 2, S // 2, 2, 4).mean((1, 3)); M[..., 3] = 1 - M[..., 3]
Image.fromarray((np.round(M * 15) * 17).astype(np.uint8)).save(os.path.join(OUT, 'woman_wear.png'), optimize=True)
Image.fromarray(np.stack([(coat & ~belt) * 200 + belt * 90, belt * 200, (legs | shirt) * 255], -1).astype(np.uint8)).save(os.path.join(W, 'wear.png'))

# 4 her face from straight ahead, eight times as close, the lock that falls before it out of the way
N, X0, Z0, SIZE = 1024, -.080, 1.450, .160
s = bpy.context.scene; o = bpy.data.objects['Full']; mt = o.data.materials[0]; nt = mt.node_tree
import bmesh
from scipy.spatial import cKDTree
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'parts.blend')); o = bpy.data.objects['Head']; lk = np.load(os.path.join(W, 'lock.npy'))
s = bpy.context.scene; mt = o.data.materials[0]; nt = mt.node_tree
for x_ in s.objects: x_.hide_render = x_ != o
bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index < len(lk) and lk[v.index]], context='VERTS'); bm.to_mesh(o.data); bm.free()
im = next(n for n in nt.nodes if n.type == 'TEX_IMAGE'); im.interpolation = 'Cubic'; e = nt.nodes.new('ShaderNodeEmission'); out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
nt.links.new(im.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], out.inputs[0])
s.render.engine = 'CYCLES'; s.cycles.samples = 16; s.cycles.device = 'CPU'; s.view_settings.view_transform = 'Standard'; s.render.resolution_x = s.render.resolution_y = N
c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; c.ortho_scale = SIZE; cam = bpy.data.objects.new('c', c); s.collection.objects.link(cam); s.camera = cam
cam.location = (X0 + SIZE / 2, -3, Z0 + SIZE / 2); cam.rotation_euler = (math.pi / 2, 0, 0); s.render.filepath = os.path.join(W, 'face0.png'); bpy.ops.render.render(write_still=True)
F = np.asarray(Image.open(os.path.join(W, 'face0.png')).convert('RGB')).astype(np.float32)
# (where the lock had touched her brow: the other side's, the other way round)
g = np.zeros((N, N), np.float32); g[268:398, 232:346] = 1; g[384:560, 178:462] = 1; g = nd.gaussian_filter(g, 9)[..., None]; F = F * (1 - g) + F[:, ::-1] * g
f = np.asarray(Image.fromarray(F.astype(np.uint8)).filter(ImageFilter.UnsharpMask(4, 110, 2))).astype(np.float32); yy = np.arange(N)[:, None]
r_ = nd.gaussian_filter(np.clip((f[..., 0] - np.maximum(f[..., 1], f[..., 2]) - 10) / 40, 0, 1) * ((yy > 380) & (yy < 540)), 3)  # the old glow out of the sockets
r_ = np.clip(r_ * 2.2, 0, 1)[..., None]; f = f * (1 - r_) + np.array([20, 10, 12]) * r_
Q = 4; big = Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).resize((N * Q, N * Q), Image.LANCZOS)


def curve(pts, n=16):  # smooth through points
    p = [pts[0]] + list(pts) + [pts[-1]]; out = []
    for i in range(1, len(p) - 2):
        a, b, c_, d_ = (np.array(q, float) for q in p[i - 1:i + 3])
        for t in np.arange(n) / n: out.append(tuple(.5 * (2 * b + (c_ - a) * t + (2 * a - 5 * b + 4 * c_ - d_) * t * t + (3 * b - a - 3 * c_ + d_) * t ** 3)))
    return out + [tuple(pts[-1])]


# (all in the 1024 picture: how far from the middle, how far down)
top = curve([(116, 488), (146, 465), (190, 441), (240, 428), (288, 422), (326, 408)]); bot = curve([(326, 408), (300, 446), (256, 480), (206, 496), (158, 497), (116, 488)])
for sd in (-1, 1):
    px = lambda a, b: ((512 + sd * a) * Q, b * Q); mask = Image.new('L', big.size, 0); ImageDraw.Draw(mask).polygon([px(a, b) for a, b in top + bot[1:]], fill=255)
    eye = Image.new('RGB', big.size, (236, 226, 222)); d_ = ImageDraw.Draw(eye); cx, cy = 219, 457
    rg = np.random.default_rng(5)
    for i in range(8):  # fine veins in from the corners
        a0, b0 = ((118, 488) if i % 2 else (322, 412)); t = rg.uniform(.35, .62); q = [(a0 + (cx - a0) * u * t * 1.6 + rg.normal() * 2.4, b0 + (cy - b0) * u * t * 1.6 + rg.normal() * 5 * u) for u in np.linspace(0, 1, 6)]; d_.line([px(*k) for k in q], fill=(226, 192, 186), width=2)
    def disc(r, col, dx=0, dy=0, rz=None): a, b = px(cx, cy); rz = rz or r; a += dx * Q; b += dy * Q; d_.ellipse((a - r * Q, b - rz * Q, a + r * Q, b + rz * Q), fill=col)
    disc(40, (30, 2, 4)); disc(36, (150, 4, 4)); disc(30, (222, 14, 8)); a, b = px(cx, cy)
    for i in range(46):  # the iris: strands from the pupil out
        t = i / 46 * math.tau + rg.normal() * .05; r1 = rg.uniform(21, 34); d_.line((a + math.cos(t) * 10 * Q, b + math.sin(t) * 10 * Q, a + math.cos(t) * r1 * Q, b + math.sin(t) * r1 * Q), fill=(255, 74, 26) if i % 2 else (150, 0, 2), width=2 * Q)
    disc(16, (255, 120, 50)); disc(12.5, (6, 0, 0), rz=14.5)
    sh = np.asarray(eye.filter(ImageFilter.GaussianBlur(2.0))).astype(np.float32); xx = np.abs(np.arange(N * Q) / Q - 512)[None]; y4 = (np.arange(N * Q) / Q)[:, None]
    lid = np.interp(xx, [q[0] for q in top], [q[1] for q in top]); sh *= (.34 + .66 * np.clip((y4 - lid) / 17, 0, 1))[..., None]; sh *= (.62 + .38 * np.clip(np.minimum(xx - 116, 326 - xx) / 40, 0, 1))[..., None]  # the lid's shadow; round at the corners
    eye = Image.fromarray(sh.astype(np.uint8)); d_ = ImageDraw.Draw(eye); disc(5.5, (255, 232, 215), dx=-12, dy=-12)
    big.paste(eye, (0, 0), mask.filter(ImageFilter.GaussianBlur(1.5))); d_ = ImageDraw.Draw(big)
    for l, wd in ((top, (4, 13, 9)), (bot, (4, 3.4, 4))):  # lids: thick ink over, thin under
        for i in range(len(l) - 1):
            wi = np.interp(i / len(l), [0, .6, 1], wd) * Q; a, b = px(*l[i]); d_.ellipse((a - wi / 2, b - wi / 2, a + wi / 2, b + wi / 2), fill=(5, 2, 3))
    w_ = [px(322, 410), px(352, 392), px(330, 418)]; d_.polygon(w_, fill=(5, 2, 3))
big.resize((N, N), Image.LANCZOS).save(os.path.join(OUT, 'woman_face.jpg'), quality=92, subsampling=0)
