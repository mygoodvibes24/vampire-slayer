"""The doorman, stage 3. His pictures, drawn from nothing: ink in the folds, a dry brush over the cloth, grey skin with
hatching, wrinkles and veins, and his face eight times as close with small red eyes deep under the brow.
usage: paint.py <work folder> <out folder>"""
import bpy, sys, os, math, numpy as np
import scipy.sparse as sp
from scipy.spatial import cKDTree
from scipy import ndimage as nd
from PIL import Image, ImageDraw, ImageFilter
from body import *
W, OUT = sys.argv[1:3]; S_ = 2048; F = np.float32
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
get = lambda c, a, n, t: (lambda x: (c.foreach_get(a, x), x)[1])(np.empty(len(c) * n, t)).reshape(-1, n)
# ------------------------------------------------------------------ how the sculpture bends, point by point
K = np.load(os.path.join(W, 'high.npz')); hc, hf, hn, hl = K['co'], K['f'], K['no'], K['lab']; N = len(hc)
e = np.unique(np.sort(np.r_[hf[:, [0, 1]], hf[:, [1, 2]], hf[:, [2, 0]]], 1), axis=0); d = hc[e[:, 1]] - hc[e[:, 0]]; ln2 = (d * d).sum(1) + 1e-10
b = ((hn[e[:, 1]] - hn[e[:, 0]]) * d).sum(1) / ln2; deg = np.bincount(e.ravel(), minlength=N) + 1e-9
bend = (np.bincount(e[:, 0], b, N) + np.bincount(e[:, 1], b, N)) / deg  # 1/metres: above 0 a ridge, below a fold
P_ = sp.diags(1 / deg) @ sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(N, N)).tocsr()
fine = np.clip(bend, -400, 400)
for _ in range(2): fine = .5 * fine + .5 * (P_ @ fine)
broad = fine.copy()
for _ in range(14): broad = P_ @ broad
A = np.load(os.path.join(W, 'ao.npz')) if os.path.exists(os.path.join(W, 'ao.npz')) else None
T = cKDTree(hc)
def near(p, n):
    """what the sculpture has there: kind, bend fine and broad"""
    dd, j = T.query(p, 5, workers=4); w = np.where((hn[j] * n[:, None]).sum(2) > -.1, 1, .02) / (dd + 4e-4); w /= w.sum(1)[:, None]; b_ = np.argmax(w, 1)
    return hl[j[np.arange(len(p)), b_]], (fine[j] * w).sum(1), (broad[j] * w).sum(1), (hn[j] * w[..., None]).sum(1)
Ta = cKDTree(A['co']) if A is not None else None
def open_(p, n):
    dd, j = Ta.query(p, 8, workers=4); w = np.where((A['vn'][j] * n[:, None]).sum(2) > .1, 1, .001) / (dd + .003); return (A['ao'][j] * w).sum(1) / w.sum(1)


# ------------------------------------------------------------------ brushes
rng = np.random.default_rng(3); G = 64; box = rng.random((G, G, G)).astype(F)
def noise(q): return nd.map_coordinates(box, (q % G).T, order=1, mode='grid-wrap')
def clouds(q): return .55 * noise(q) + .3 * noise(q * 2.1 + 7) + .15 * noise(q * 4.3 + 3)
def hatch(u, dark, every, thick):
    """strokes across u, thicker the darker it is: 1 is ink"""
    s = np.abs((u / every) % 1 - .5) * 2; w = np.clip(dark, 0, 1) * thick; return ss(1 - w - .16, 1 - w + .10, s) * (dark > .02)


def cloth(p, n, k, bf, bb, ao):
    base = {COAT: (20, 20, 24), SHIRT: (10, 10, 12), TIE: (18, 17, 21), BUTTON: (32, 32, 37), TROUSERS: (15, 15, 18), SHOE: (17, 16, 19), INSIDE: (13, 11, 13)}
    c = np.zeros((len(p), 3), F)
    for q, v in base.items(): c[k == q] = v
    lum = np.ones(len(p), F)
    way = np.c_[p[:, 0] * 95 + p[:, 1] * 70, p[:, 1] * 95 - p[:, 0] * 40, p[:, 2] * 13]; dry = clouds(way); blot = clouds(p * 9 + 20)
    lum *= .90 + .18 * ss(.30, .72, dry) * .6 + .16 * (blot - .5)
    big = np.isin(k, (COAT, TROUSERS, SHOE))
    lum += big * 1.7 * (1 - .60 * ss(25, 60, bf)) * ss(8, 14, bb) * (.45 + .70 * ss(.40, .55, dry))  # light along the folds, put on with a dry brush
    lum *= 1 - .80 * ss(-3, -17, bb) * np.where(big, 1, .7)
    edge = ss(70, 130, bf) * np.isin(k, (COAT, TIE, SHIRT, BUTTON)); lum += .30 * edge  # an edge of cloth catches it
    lum *= 1 - .96 * ss(-26, -70, bf)  # ink where one lies on another
    line = hatch(p[:, 2] * .9 + p[:, 0] * .55 + p[:, 1] * .35 + .006 * noise(p * 14), ss(.62, .25, ao) * .6 + .5 * ss(-1, -9, bb), .0085, .55); lum *= 1 - .35 * line * big
    lum *= .55 + .45 * ss(.10, .42, ao)
    lum += (k == SHOE) * 1.3 * ss(18, 60, bb)
    return c * np.clip(lum, .06, 2.6)[:, None]


# creases of the fingers and the hand: a joint, which way the bone lies
JT = []
for s in (1, -1):
    for f, J in HAND.items():
        J = J * [s, 1, 1]
        for i in (0, 1, 2) if f != 'Thumb' else (1, 2): JT.append((J[i], unit(J[min(i + 1, 3)] - J[max(i - 1, 0)]) if i else unit(J[1] - J[0]), i))
def skin(p, n, bf, bb, ao, is_head):
    c = np.empty((len(p), 3), F); mott = clouds(p * 26); c[:] = np.array([119, 126, 134]); c += ((mott - .5) * 26)[:, None] * [1, .98, .94]
    cold = ss(.5, .75, clouds(p * 11 + 40))[:, None]; c = c * (1 - .16 * cold) + np.array([112, 118, 134]) * .16 * cold
    light = 14 * ss(8, 45, bb); c += light[:, None]
    sh = ss(-4, -34, bb); c *= (1 - .42 * sh)[:, None]
    u = p[:, 2] * .8 + p[:, 0] * np.sign(p[:, 0]) * .9 + p[:, 1] * .5 + .003 * noise(p * 40)
    dark = np.clip((.95 if is_head else .55) * ss(-3 if is_head else -9, -30, bb) + .55 * ss(.50, .18, ao), 0, 1); h = hatch(u, dark * ss(.25, .5, noise(p * 60)), .0042 if is_head else .0048, .62); c *= (1 - .80 * h)[:, None]
    c *= (1 - .93 * ss(-38, -95, bf))[:, None]
    if not is_head:
        ink = np.zeros(len(p))
        for at, way, i in JT:  # wrinkles over every joint
            q = p - at; r = np.linalg.norm(q, axis=1); m = r < .036
            if not m.any(): continue
            t = q[m] @ way; wig = .0022 * (noise(p[m] * 70) - .5) * 2; a = np.zeros(m.sum())
            for o_ in ((-.0125, -.0075, -.0025, .0030, .0085, .0135) if i else (-.006, .004)): a = np.maximum(a, ss(.00115, .00035, np.abs(t + wig * (1 + 60 * abs(o_)) - o_)) * ss(.32, .55, noise(p[m] * 90 + o_ * 3000)))
            ink[m] = np.maximum(ink[m], a * ss(.036, .024, r[m]))
        vein = np.abs(clouds(p * [30, 30, 12] + 9) - .5); ink = np.maximum(ink, .10 * ss(.012, .003, vein) * ss(.45, .7, ao))
        c *= (1 - .85 * ink)[:, None]
        c *= (1 - .30 * ss(.55, .15, ao))[:, None]
    else:
        vein = np.abs(clouds(p * 17 + 31) - .5); temple = ss(2.150, 2.175, p[:, 2]) * ss(.060, .078, np.abs(p[:, 0])) * ss(.05, -.02, p[:, 1]); c *= (1 - .55 * ss(.013, .003, vein) * temple)[:, None]
        neck = ss(2.03, 1.97, p[:, 2]); c *= (1 - .45 * neck * ss(.62, .3, ao))[:, None]
    return c


def claws(p, n, bb):
    c = np.empty((len(p), 3), F); c[:] = (9, 8, 10); g = ss(.55, .78, noise(np.c_[p[:, 0] * 260, p[:, 1] * 260, p[:, 2] * 25])); return c + (g * 12)[:, None] + (20 * ss(.62, .80, n[:, 2] * .5 + .5 + .1 * noise(p * 80)))[:, None]


def picture(p, n, claw=None):
    k, bf, bb, nn = near(p, n)
    if claw is not None: k = np.where(claw, CLAWS, np.where(k == CLAWS, SKIN, k)); bf = np.where(claw, 0, bf)  # (by the mesh, so that a claw's root is a clean line)
    ao = open_(p, nn) if A is not None else np.ones(len(p)); out = np.zeros((len(p), 3), F)
    face_ = p[:, 2] > 1.90; m = (k == SKIN) & face_; out[m] = skin(p[m], nn[m], bf[m], bb[m], ao[m], True)
    m = (k == SKIN) & ~face_; out[m] = skin(p[m], nn[m], bf[m], bb[m], ao[m], False); m = k == CLAWS; out[m] = claws(p[m], nn[m], bb[m])
    m = (k != SKIN) & (k != CLAWS); out[m] = cloth(p[m], nn[m], k[m], bf[m], bb[m], ao[m]); return np.clip(out, 2, 250), k


# ------------------------------------------------------------------ the large picture
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'slim.blend')); me = bpy.data.objects['Body'].data
co = get(me.vertices, 'co', 3, F); vn = get(me.attributes['vn'].data, 'vector', 3, F); tri = get(me.loops, 'vertex_index', 1, np.int32).reshape(-1, 3); uv = get(me.uv_layers[0].data, 'uv', 2, F).reshape(-1, 3, 2); face = get(me.attributes['face'].data, 'value', 1, np.int32)[:, 0] > 0
def lay(tris, S):
    """for every spot of the picture where on him it lies: place, direction, and whether it does"""
    P = np.zeros((S, S, 3), F); D = np.zeros((S, S, 3), F); on = np.zeros((S, S), bool); cl = np.zeros((S, S), bool)
    for t in tris:
        q = uv[t] * S; q = np.c_[q[:, 0], S - q[:, 1]] - .5; lo = np.maximum(np.floor(q.min(0)).astype(int), 0); hi = np.minimum(np.ceil(q.max(0)).astype(int) + 1, S)
        if (hi <= lo).any(): continue
        X, Y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1])); a, b, c = q; det = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(det) < 1e-9: continue
        u = ((X - a[0]) * (c[1] - a[1]) - (Y - a[1]) * (c[0] - a[0])) / det; v = ((b[0] - a[0]) * (Y - a[1]) - (b[1] - a[1]) * (X - a[0])) / det; w = 1 - u - v; m = (u >= -.02) & (v >= -.02) & (w >= -.02)
        i, j = Y[m], X[m]; bc = np.stack([w[m], u[m], v[m]], 1); P[i, j] = bc @ co[tri[t]]; D[i, j] = bc @ vn[tri[t]]; on[i, j] = True; cl[i, j] = nail[tri[t, 0]]
    return P, D, on, cl
nail = np.isin(get(me.attributes['part'].data, 'value', 1, np.int32)[:, 0], (2, 4)); P, D, on, cl = lay(np.nonzero(~face)[0], S_); print('covered', on.mean(), flush=True)
img = np.zeros((S_, S_, 3), F); lab = np.full((S_, S_), -1, np.int8); img[on], lab[on] = picture(P[on], D[on] / (np.linalg.norm(D[on], axis=1)[:, None] + 1e-9), cl[on])
_, ix = nd.distance_transform_edt(~on, return_indices=True); img = img[tuple(ix)]
Image.fromarray(img.astype(np.uint8)).save(os.path.join(OUT, 'doorman.jpg'), quality=90, subsampling=0)
k_ = lab[tuple(ix)].reshape(S_, S_)[::4, ::4]; M = np.zeros((S_ // 4, S_ // 4, 4), np.uint8); M[..., 3] = 255; M[..., 0] = np.isin(k_, (COAT, BUTTON)) * 255; M[..., 1] = (k_ == INSIDE) * 255; M[..., 2] = np.isin(k_, (SHIRT, TIE, TROUSERS, SHOE)) * 255
Image.fromarray(M).save(os.path.join(OUT, 'doorman_wear.png'), optimize=True)
lin = lambda v: ((v / 255) ** 2.2).mean(); print('middles', [round(float(lin(img[::4, ::4][M[..., i] > 0])), 4) for i in range(3)], flush=True)

# ------------------------------------------------------------------ his face, from straight ahead
Nf, Q = 1024, 3
from mathutils import Vector
from mathutils.bvhtree import BVHTree
hm = (K['part'] == 0); ix_ = np.cumsum(hm) - 1; ff = hf[hm[hf[:, 0]]]; ff = ff[(hc[ff].reshape(-1, 9)[:, [1, 4, 7]].min(1) < -.03)]; bv = BVHTree.FromPolygons([tuple(v) for v in hc[hm]], ix_[ff].tolist())
C = 256; gx = -FACE_X / 2 + (np.arange(C) + .5) / C * FACE_X; gz = FACE_Z + FACE_X - (np.arange(C) + .5) / C * FACE_X; Y0 = np.full((C, C), np.nan)
for i in range(C):
    for j in range(C):
        h = bv.ray_cast(Vector((gx[j], -1, gz[i])), Vector((0, 1, 0)))[0]
        if h: Y0[i, j] = h[1]
_, q = nd.distance_transform_edt(np.isnan(Y0), return_indices=True); Y0 = Y0[tuple(q)]; Y1 = nd.zoom(Y0, Nf / C, order=1)
X, Z = np.meshgrid(-FACE_X / 2 + (np.arange(Nf) + .5) / Nf * FACE_X, FACE_Z + FACE_X - (np.arange(Nf) + .5) / Nf * FACE_X); px_ = FACE_X / Nf
gy, gx_ = np.gradient(nd.gaussian_filter(Y1, 2), px_); n = np.stack([gx_, -np.ones_like(gx_), -gy], -1); n /= np.linalg.norm(n, axis=-1)[..., None]
f, _ = picture(np.stack([X, Y1, Z], -1).reshape(-1, 3), n.reshape(-1, 3)); f = f.reshape(Nf, Nf, 3)
up = Image.fromarray(f.astype(np.uint8)).resize((Nf * Q,) * 2, Image.LANCZOS)
mm = Nf * Q / FACE_X / 1000; px = lambda a, b: ((a + FACE_X / 2) * 1000 * mm, (FACE_Z + FACE_X - b) * 1000 * mm)
def curve(pts, n=18):
    p = [pts[0]] + list(pts) + [pts[-1]]; out = []
    for i in range(1, len(p) - 2):
        a, b, c_, d_ = (np.array(q, float) for q in p[i - 1:i + 3])
        for t in np.arange(n) / n: out.append(tuple(.5 * (2 * b + (c_ - a) * t + (2 * a - 5 * b + 4 * c_ - d_) * t * t + (3 * b - a - 3 * c_ + d_) * t ** 3)))
    return out + [tuple(pts[-1])]
def stroke(g, pts, w, col=(10, 9, 12), jag=.0):
    l = curve(pts); r = np.random.default_rng(int(abs(pts[0][0] * 1e5) + w * 10)); n = len(l)
    for i in range(n - 1):
        a, b = np.array(px(*l[i])), np.array(px(*l[i + 1])); m = max(int(np.hypot(*(b - a)) / 2), 1)
        for t in np.arange(m) / m:
            u = (i + t) / n; k = w * mm * (math.sin(math.pi * min(u * 1.25 + .06, 1)) ** .8) * (1 + jag * r.normal()) / 2; c = a + (b - a) * t; g.ellipse((c[0] - k, c[1] - k, c[0] + k, c[1] + k), fill=col)
soft = Image.new('L', up.size, 0); g = ImageDraw.Draw(soft)  # the brow's shadow over the sockets, and under the lip
for sd in (-1, 1):
    g.polygon([px(sd * a, b) for a, b in curve([(.012, 2.1510), (.022, 2.1575), (.040, 2.1600), (.060, 2.1635), (.070, 2.1610), (.066, 2.1520), (.052, 2.1445), (.036, 2.1405), (.024, 2.1395), (.016, 2.1430), (.012, 2.1510)])], fill=225)
    g.polygon([px(sd * a, b) for a, b in curve([(.009, 2.1090), (.017, 2.1125), (.025, 2.1155), (.026, 2.1120), (.018, 2.1070), (.010, 2.1040), (.009, 2.1090)])], fill=255)
soft = soft.filter(ImageFilter.GaussianBlur(1.3 * mm)); up = Image.composite(Image.new('RGB', up.size, (17, 14, 18)), up, soft); g = ImageDraw.Draw(up)
for sd in (-1, 1):
    m = lambda l: [(sd * a, b) for a, b in l]
    L = lambda l, w, c=(10, 9, 12): stroke(g, m(l), w, c)
    j = .0006 * sd  # (no face is the same on both sides)
    # frown, forehead
    L([(.004, 2.1560), (.0065, 2.1660), (.0055 + j, 2.1780), (.0100, 2.1900)], 1.7); L([(.013, 2.1600), (.0165, 2.1700), (.0215 + j, 2.1790), (.030, 2.1880)], 1.2); L([(.020, 2.1665), (.0260, 2.1750), (.0345, 2.1830)], .8)
    L([(.0005, 2.1935), (.018, 2.1960 + j), (.040, 2.1935), (.056, 2.1965)], .9); L([(.004, 2.2000), (.024, 2.2020), (.046, 2.1995 - j)], .7); L([(.030, 2.1890), (.046, 2.1885), (.060, 2.1915)], .6)
    # the brow: one heavy bar of ink
    L([(.0100, 2.1530), (.0210, 2.1580), (.0380, 2.1625), (.0560, 2.1680), (.0700, 2.1660)], 3.4)
    for k in range(9): a = .018 + k * .0058; b = np.interp(a, [.010, .021, .038, .056, .070], [2.153, 2.158, 2.1625, 2.168, 2.166]); L([(a, b), (a + .0035, b + .0042 + .0012 * math.sin(k * 2.4))], .55)
    # bags and crow's feet
    L([(.0205, 2.1390), (.0330, 2.1345 + j), (.0480, 2.1365), (.0590, 2.1420)], 1.0); L([(.0250, 2.1335), (.0380, 2.1290), (.0520, 2.1310)], .7); L([(.066, 2.1500), (.0745, 2.1470)], .7); L([(.065, 2.1455), (.0730, 2.1395)], .6)
    # nose, and the deep furrow from it to the mouth
    L([(.0265, 2.1190), (.0300, 2.1160), (.0290, 2.1110)], 1.3); L([(.0125, 2.1440), (.0140, 2.1350), (.0125, 2.1270)], .8)
    L([(.0310, 2.1200), (.0390, 2.1120), (.0450 + j, 2.1000), (.0480, 2.0880)], 2.1); L([(.0500, 2.0840), (.0520, 2.0740), (.0490, 2.0640)], 1.1)
    # hollow cheek, hatched, and the edge of the jaw
    L([(.0720, 2.1290), (.0660, 2.1130), (.0640, 2.0960), (.0650, 2.0800)], 1.5)
    for k in range(9): b = 2.1200 - k * .0056; a = np.interp(b, [2.08, 2.096, 2.113, 2.129], [.0650, .0640, .0660, .072]); L([(a, b), (a - .0060 - .0035 * math.sin(k * .9 + .4), b - .0050)], .7)
    L([(.0430, 2.0700), (.0500, 2.0580), (.0520, 2.0440)], .8)
    # corner of the mouth, under the lip, chin
    L([(.0400, 2.0760), (.0450, 2.0715), (.0470, 2.0650)], 1.5); L([(.0060, 2.0565), (.0200, 2.0560), (.0310, 2.0505)], 1.4)
    for k in range(6): L([(.004 + k * .0052, 2.0545), (.005 + k * .0056, 2.0500 - .0010 * (k % 2))], .55)
    L([(.0180, 2.0300), (.0260, 2.0220), (.0320, 2.0240)], .7)
    # an eye: small, sunk, burning
    cx, cz = .0425, 2.1492; top = curve([(.0255, 2.1462), (.0340, 2.1508), (.0440, 2.1532), (.0545, 2.1538)]); bot = curve([(.0545, 2.1538), (.0500, 2.1478), (.0400, 2.1449), (.0320, 2.1447), (.0255, 2.1462)])
    mask = Image.new('L', up.size, 0); ImageDraw.Draw(mask).polygon([px(sd * a, b) for a, b in top + bot[1:]], fill=255)
    eye = Image.new('RGB', up.size, (92, 2, 6)); q = ImageDraw.Draw(eye); a, b = px(sd * cx, cz)
    def disc(r, c, dx=0, dz=0): q.ellipse((a + (dx - r) * mm, b - (dz + r) * mm, a + (dx + r) * mm, b - (dz - r) * mm), fill=c)
    disc(9.5, (150, 4, 6)); disc(6.6, (226, 12, 8)); disc(4.6, (255, 52, 22)); disc(2.6, (255, 128, 60)); disc(1.25, (120, 2, 0))
    eye = eye.filter(ImageFilter.GaussianBlur(.55 * mm)); up.paste(eye, (0, 0), mask.filter(ImageFilter.GaussianBlur(1.5))); g = ImageDraw.Draw(up)
    stroke(g, [(sd * u, v + .0004) for u, v in [(.0235, 2.1452), (.0340, 2.1510), (.0440, 2.1536), (.0570, 2.1545)]], 2.2); stroke(g, [(sd * u, v - .0004) for u, v in [(.0255, 2.1458), (.0320, 2.1443), (.0400, 2.1445), (.0500, 2.1474), (.0550, 2.1530)]], .9)
stroke(g, [(-.0430, 2.0738), (-.0300, 2.0782), (-.0140, 2.0808), (.0, 2.0800), (.0150, 2.0808), (.0310, 2.0780), (.0440, 2.0732)], 2.6)
up.resize((Nf, Nf), Image.LANCZOS).save(os.path.join(OUT, 'doorman_face.jpg'), quality=92, subsampling=0)
