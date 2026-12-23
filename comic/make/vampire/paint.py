"""The vampire, stage 3. His pictures: the coat without the pale patches that were painted into it; a map of what is
coat, red cloth, waistcoat and trousers, and hair, so that one body can wear many colours; and a closer picture of his
face with the eyes drawn anew (iris, pupil, lids).  usage: vampire/paint.py <work folder> <out folder>"""
import bpy, sys, os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
W, OUT = sys.argv[1:3]
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'cut.blend'))
me = bpy.data.objects['Full'].data; S = 2048
get = lambda c, a, n, t: (lambda x: (c.foreach_get(a, x), x)[1])(np.empty(len(c) * n, t)).reshape(-1, n)
co = get(me.vertices, 'co', 3, np.float32); no = get(me.vertices, 'normal', 3, np.float32)
tri = get(me.loops, 'vertex_index', 1, np.int32).reshape(-1, 3); uv = get(me.uv_layers[0].data, 'uv', 2, np.float32).reshape(-1, 3, 2)
part = get(me.attributes['part'].data, 'value', 1, np.int32)[:, 0]; skin_ = np.load(os.path.join(W, 'skin.npz'))['skin']
sk = np.where((skin_[tri] == 1).sum(1) >= 2, 1, np.where((skin_[tri] == 2).sum(1) >= 2, 2, 0)).astype(np.int8)
P = np.zeros((S, S, 3), np.float32); L = np.full((S, S), -1, np.int8); K = np.zeros((S, S), np.int8)
rng = np.random.default_rng(1)
for k in range(24):  # where on him every spot of the picture lies
    a, b = rng.random((2, len(tri), 1)).astype(np.float32); f = a + b > 1; a = np.where(f, 1 - a, a); b = np.where(f, 1 - b, b); c = 1 - a - b
    p = uv[:, 0] * a + uv[:, 1] * b + uv[:, 2] * c; i = np.clip((p[:, 0] * S).astype(int), 0, S - 1); j = np.clip(((1 - p[:, 1]) * S).astype(int), 0, S - 1)
    P[j, i] = co[tri[:, 0]] * a + co[tri[:, 1]] * b + co[tri[:, 2]] * c; L[j, i] = part; K[j, i] = sk
d, ix = nd.distance_transform_edt(L < 0, return_indices=True)
P = P[tuple(ix)]; L = L[tuple(ix)]; K = K[tuple(ix)]
A = np.asarray(Image.open(os.path.join(W, 'src.png')).convert('RGB')).astype(np.float32)
x, y, z = P[..., 0], P[..., 1], P[..., 2]; ax = np.abs(x)
lum = A @ [.3, .59, .11]; red = A[..., 0] - np.maximum(A[..., 1], A[..., 2])
cloth = K == 0
redc = cloth & (nd.gaussian_filter(red, 1.0) > 16)
vest = cloth & (L == 0) & ~redc & (y < -.075) & (z > .92) & (z < 1.42) & (ax < np.interp(z, [.92, 1.12, 1.20, 1.30, 1.42], [.094, .084, .073, .060, .030]))
legs = L == 1
coat = cloth & (L == 0) & ~redc & ~vest
# 1 the pale patches: on his flanks, under the arms, inside the skirts, on the trousers: back to the cloth's own dark
B = A.copy(); grain = nd.gaussian_filter(rng.standard_normal((S, S)), 1.2) * 3.0
flat = (coat | legs) & (nd.uniform_filter(lum, 13) > 50) & (nd.generic_gradient_magnitude(nd.gaussian_filter(lum, 2), nd.sobel) < 45)
patch = nd.binary_opening(flat, iterations=3)
patch = nd.binary_dilation(patch, iterations=9) & (coat | legs)
w = nd.gaussian_filter(patch.astype(np.float32), 3)[..., None] * (coat | legs)[..., None]
fill = np.array([33, 32, 34], np.float32) + np.clip((lum - 70) * .06, -5, 6)[..., None] + grain[..., None]
B = B * (1 - w) + fill * w; print('patches', patch.mean())
# 2 shine painted into the leather stays a drawn accent, not a lamp; no blue light in it
l2 = B @ [.3, .59, .11]
g = np.where(coat | legs | vest, np.where(l2 > 58, (58 + 30 * (1 - np.exp(-np.maximum(l2 - 58, 0) / 30))) / np.maximum(l2, 1), 1.0), 1.0)
B = B * nd.gaussian_filter(g, 1.0)[..., None]; m = B @ [.3, .59, .11]
B = np.where((coat | legs | vest)[..., None], B * .4 + m[..., None] * np.array([1.0, .985, 1.03]) * .6, B)
for (u, v), c in (((.374, .9854), (9, 9, 10)), ((.6665, .5410), (33, 32, 35))):  # slim.py's plain spots
    B[int((1 - v) * S) - 24:int((1 - v) * S) + 24, int(u * S) - 24:int(u * S) + 24] = c
Image.fromarray(np.clip(B, 0, 255).astype(np.uint8)).save(os.path.join(OUT, 'man.jpg'), quality=92, subsampling=0)
Image.fromarray(np.clip(B, 0, 255).astype(np.uint8)).save(os.path.join(W, 'clean.png'))
# 3 the map: red coat, green red cloth, blue waistcoat and trousers, not alpha hair
dark = 1 - np.clip((nd.gaussian_filter(lum, 1.5) - 105) / 60, 0, 1)
hair = (K == 1) & ((z > 1.676) | ((y > -.045) & (z > 1.605)))
M = np.stack([coat, redc, vest | legs, np.where(hair, dark, 0)], -1).astype(np.float32)
v = int((1 - .5410) * S); u = int(.6665 * S); M[v - 30:v + 30, u - 30:u + 30] = (0, 0, 1, 0)
v = int((1 - .9854) * S); u = int(.374 * S); M[max(0, v - 30):v + 30, u - 30:u + 30] = 0
M = M.reshape(S // 2, 2, S // 2, 2, 4).mean((1, 3)); M[..., 3] = 1 - M[..., 3]
Image.fromarray((np.round(M * 15) * 17).astype(np.uint8)).save(os.path.join(OUT, 'man_wear.png'), optimize=True)
Image.fromarray(np.stack([coat * 200, redc * 255, (vest | legs) * 255], -1).astype(np.uint8)).save(os.path.join(W, 'wear.png'))
# 4 his face from straight ahead, eight times as close
N, X0, Z0, SIZE = 1024, -.088, 1.515, .176
s = bpy.context.scene; o = bpy.data.objects['Full']; mt = o.data.materials[0]; nt = mt.node_tree
im = next(n for n in nt.nodes if n.type == 'TEX_IMAGE'); im.interpolation = 'Cubic'; e = nt.nodes.new('ShaderNodeEmission'); out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
nt.links.new(im.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], out.inputs[0])
s.render.engine = 'CYCLES'; s.cycles.samples = 16; s.cycles.device = 'CPU'; s.view_settings.view_transform = 'Standard'; s.render.resolution_x = s.render.resolution_y = N
c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; c.ortho_scale = SIZE; cam = bpy.data.objects.new('c', c); s.collection.objects.link(cam); s.camera = cam
cam.location = (X0 + SIZE / 2, -3, Z0 + SIZE / 2); cam.rotation_euler = (math.pi / 2, 0, 0); s.render.filepath = os.path.join(W, 'face0.png'); bpy.ops.render.render(write_still=True)
F = Image.open(os.path.join(W, 'face0.png')).convert('RGB').filter(ImageFilter.UnsharpMask(5, 130, 2))
f = np.asarray(F).astype(np.float32); X, Z = np.meshgrid(X0 + (np.arange(N) + .5) / N * SIZE, Z0 + SIZE - (np.arange(N) + .5) / N * SIZE)
r_ = nd.gaussian_filter(np.clip((f[..., 0] - np.maximum(f[..., 1], f[..., 2]) - 12) / 40, 0, 1), 3) * (np.abs(Z - 1.638) < .012)  # the old glow out of the sockets
r_ = np.clip(r_ * 2, 0, 1)[..., None]; f = f * (1 - r_) + np.array([16, 9, 11]) * r_
Q = 4; big = Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).resize((N * Q, N * Q), Image.LANCZOS)
px = lambda a, b: ((a - X0) / SIZE * N * Q, (Z0 + SIZE - b) / SIZE * N * Q); mm = N * Q / SIZE / 1000


def curve(pts, n=16):  # smooth through points
    p = [pts[0]] + list(pts) + [pts[-1]]; out = []
    for i in range(1, len(p) - 2):
        a, b, c_, d_ = (np.array(q, float) for q in p[i - 1:i + 3])
        for t in np.arange(n) / n: out.append(tuple(.5 * (2 * b + (c_ - a) * t + (2 * a - 5 * b + 4 * c_ - d_) * t * t + (3 * b - a - 3 * c_ + d_) * t ** 3)))
    return out + [tuple(pts[-1])]


for sd in (-1, 1):
    top = curve([(.0200, 1.6322), (.0265, 1.6374), (.0345, 1.6418), (.0425, 1.6436), (.0480, 1.6424)]); bot = curve([(.0480, 1.6424), (.0435, 1.6360), (.0360, 1.6318), (.0275, 1.6306), (.0200, 1.6322)])
    mask = Image.new('L', big.size, 0); ImageDraw.Draw(mask).polygon([px(sd * a, b) for a, b in top + bot[1:]], fill=255)
    eye = Image.new('RGB', big.size, (46, 3, 6)); g = ImageDraw.Draw(eye); cx, cz = .0338, 1.6366
    def disc(rx, col, rz=None, dx=0, dz=0):
        a, b = px(sd * cx + dx, cz + dz); rz = rz or rx; g.ellipse((a - rx * mm, b - rz * mm, a + rx * mm, b + rz * mm), fill=col)
    disc(6.6, (12, 0, 1)); disc(6.0, (150, 4, 4)); disc(5.2, (226, 14, 8))
    a, b = px(sd * cx, cz); rg = np.random.default_rng(5)
    for i in range(46):  # the iris: strands from the pupil out
        t = i / 46 * math.tau + rg.normal() * .05; r1 = rg.uniform(3.4, 5.6); g.line((a + math.cos(t) * 1.6 * mm, b + math.sin(t) * 1.6 * mm, a + math.cos(t) * r1 * mm, b + math.sin(t) * r1 * mm), fill=(255, 74, 26) if i % 2 else (150, 0, 2), width=int(.32 * mm))
    disc(2.5, (255, 120, 50)); disc(1.9, (6, 0, 0), 2.3)
    eye = eye.filter(ImageFilter.GaussianBlur(2.0))
    sh = np.asarray(eye).astype(np.float32); zz = np.linspace(Z0 + SIZE, Z0, N * Q)[:, None]; xx = np.linspace(X0, X0 + SIZE, N * Q)[None] * sd
    lid = np.interp(xx, [q[0] for q in top], [q[1] for q in top]); sh *= (.30 + .70 * np.clip((lid - zz) / .0026, 0, 1))[..., None]  # the lid's shadow
    eye = Image.fromarray(sh.astype(np.uint8)); g = ImageDraw.Draw(eye); disc(.85, (255, 226, 205), dx=-.0019, dz=.0019)
    big.paste(eye, (0, 0), mask.filter(ImageFilter.GaussianBlur(1.5))); g = ImageDraw.Draw(big)
    for l, wd in ((top, (.7, 2.0, 1.5)), (bot, (.8, .55, .6))):  # lids: thick ink over, thin under
        for i in range(len(l) - 1):
            wi = np.interp(i / len(l), [0, .5, 1], wd) * mm; a, b = px(sd * l[i][0], l[i][1]); g.ellipse((a - wi / 2, b - wi / 2, a + wi / 2, b + wi / 2), fill=(5, 2, 3))
big.resize((N, N), Image.LANCZOS).save(os.path.join(OUT, 'man_face.jpg'), quality=92, subsampling=0)
