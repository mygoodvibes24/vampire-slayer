"""The doorman, stage 4. Bones with the game's joint names (body_anim.gd JOINTS), as the other vampires have them: clawed
fingers of three joints, a coat of four pieces (tails.gd hangs them); weights; and what the ink shader must know of each
point. Then the glb.  usage: rig.py <work folder> <out.glb>"""
import bpy, sys, os, numpy as np
import scipy.sparse as sp
from scipy.sparse.linalg import splu
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from body import *
W, OUT = sys.argv[1:3]
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'slim.blend'))
o = bpy.data.objects['Body']; me = o.data; N = len(me.vertices)


def arr(c, a, n, t=np.float64):
    x = np.empty(len(c) * n, t); c.foreach_get(a, x); return x.reshape(-1, n) if n > 1 else x


co = arr(me.vertices, 'co', 3); ed = arr(me.edges, 'vertices', 2, np.int32); vn = arr(me.attributes['vn'].data, 'vector', 3, np.float32)
part = arr(me.attributes['part'].data, 'value', 1, np.int32); what = arr(me.attributes['what'].data, 'value', 1, np.int32)
x, y, z = co.T; ax = np.abs(x)
head_p, coat, legs, shoe = part == 0, part == 5, part == 6, part >= 7; hand = (part >= 1) & (part <= 4); claw = (part == 2) | (part == 4)
old = (co - HEAD_TO) / HEAD_K + HEAD_FROM  # (his head as it lay on the other one)
EDGE = slit(z) - gap(z) * .55  # the slit in front (sculpt.py)

# ------------------------------------------------------------------ bones
B = {'Hips': (None, (0, .000, 1.155), (0, .004, 1.255)), 'Spine02': ('Hips', (0, .004, 1.255), (0, .012, 1.420)), 'Spine01': ('Spine02', (0, .012, 1.420), (0, .022, 1.610)),
     'Spine': ('Spine01', (0, .022, 1.610), (0, .020, 1.905)), 'neck': ('Spine', (0, .020, 1.905), (0, -.008, 2.090)), 'Head': ('neck', (0, -.008, 2.090), (0, -.030, 2.30)),
     'Jaw': ('Head', tuple(head((0, -.050, 1.612))), tuple(head((0, -.135, 1.545))))}
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]
    m = lambda n: (g(n[0]) + g(n[1])) / 2
    B[side + 'Eye'] = ('Head', head((.034 * s, -.095, 1.637)), head((.034 * s, -.125, 1.637)))
    B[side + 'Shoulder'] = ('Spine', g('clav'), g('sh')); B[side + 'Arm'] = (side + 'Shoulder', g('sh'), g('el')); B[side + 'ArmTwist'] = (side + 'Arm', g('sh'), m(('sh', 'el')))
    B[side + 'ForeArm'] = (side + 'Arm', g('el'), g('wr')); B[side + 'ForeArmTwist'] = (side + 'ForeArm', m(('el', 'wr')), g('wr'))
    B[side + 'Hand'] = (side + 'ForeArm', g('wr'), HAND['Middle'][0] * [s, 1, 1])
    for f in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'):
        for k in range(3): B[f'{side}Hand{f}{k + 1}'] = (side + 'Hand' if k == 0 else f'{side}Hand{f}{k}', HAND[f][k] * [s, 1, 1], HAND[f][k + 1] * [s, 1, 1])
    B[side + 'UpLeg'] = ('Hips', g('hip'), g('knee')); B[side + 'Leg'] = (side + 'UpLeg', g('knee'), g('ank')); B[side + 'Foot'] = (side + 'Leg', g('ank'), g('ball')); B[side + 'ToeBase'] = (side + 'Foot', g('ball'), g('toe'))
    for f, y0, y1, y2 in (('F', -.170, -.240, -.285), ('B', .150, .225, .285)):
        n = f'Coat{f}{side[0]}'; B[n + '1'] = ('Hips', np.array((.150 * s, y0, 1.110)), np.array((.200 * s, y1, .770))); B[n + '2'] = (n + '1', np.array((.200 * s, y1, .770)), np.array((.235 * s, y2, .440)))
names = list(B); col = {n: i for i, n in enumerate(names)}

# ------------------------------------------------------------------ weights
ln = np.linalg.norm(co[ed[:, 0]] - co[ed[:, 1]], axis=1) + 1e-4
A = sp.coo_matrix((np.r_[1 / ln, 1 / ln], (np.r_[ed[:, 0], ed[:, 1]], np.r_[ed[:, 1], ed[:, 0]])), shape=(N, N)).tocsr()
Lp = sp.diags(np.asarray(A.sum(1)).ravel()) - A


def heat(on, one, zero):
    """0..1 between two places over the mesh of `on`: level inside both, evenly falling between them"""
    w = np.zeros(N); w[one] = 1; free = on & ~one & ~zero
    if free.sum():
        i = np.nonzero(free)[0]; k = np.nonzero(on & ~free)[0]; M = Lp[i][:, i] + sp.eye(len(i)) * 1e-6
        w[i] = splu(M.tocsc()).solve(np.asarray(A[i][:, k] @ w[k]).ravel())
    w[~on] = 0
    return np.clip(w, 0, 1)


ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
def along(a, b, p=co): d = np.array(b, float) - a; return ((p - a) @ d) / (d @ d)
def across(a, b, c, p=co):
    """metres past joint b, in the plane that halves the angle there"""
    u = np.array(b, float) - a; v = np.array(c, float) - b; n = u / np.linalg.norm(u) + v / np.linalg.norm(v); n /= np.linalg.norm(n); return (p - b) @ n


We = np.zeros((N, len(names)))
def add(n, w): We[:, col[n]] += w


# the trunk of the coat, by height in soft steps
s1, s2, s3 = ss(1.19, 1.34, z), ss(1.35, 1.53, z), ss(1.53, 1.74, z)
trunk = {'Hips': 1 - s1, 'Spine02': s1 - s2, 'Spine01': s2 - s3, 'Spine': s3}
arm = coat & (ax > np.interp(z, [.90, 1.10, 1.30, 1.50, 1.58], [.50, .47, .43, .372, .350])) & (z < 1.60) & (z > .95)
sleeve = {}; clav = {}
for side, s in (('Left', 1), ('Right', -1)):
    X = x * s; top_, pit = np.array([.345, 2.020]), np.array([.350, 1.640]); e = pit - top_; n2 = np.array([-e[1], e[0]]) / np.linalg.norm(e); u = (np.stack([X, z], 1) - top_) @ n2
    under = (z > 1.40) & (z < 1.62) & (X < np.interp(z, [1.40, 1.62], [.520, .440])) & (X > .275)  # his armpit: the cloth gives over all of it, not in one ring
    one = coat & ((arm & (X > 0) & (z < 1.57) & ~under) | ((u > .100) & (X > 0) & ~under))
    zero = coat & ((X < 0) | (~arm & ~under & ((z < 1.575) | (u < -.075))) | ((z > 1.98)))
    sleeve[side] = heat(coat, one & ~zero, zero)
    c = ss(.09, .26, X) * ss(1.62, 1.84, z) * (1 - sleeve[side]); clav[side] = np.where(coat, c, 0) * .8
T = coat * np.clip(1 - sleeve['Left'] - sleeve['Right'], 0, 1)
for side in sleeve: add(side + 'Shoulder', clav[side] * T); T = T * (1 - clav[side])
for n, w in trunk.items(): add(n, w * T)
# head and neck
hd = head_p.astype(float); neckw = ss(1.920, 2.010, z); headw = ss(2.010, 2.095, z + np.clip(-y - .045, 0, .09) * 1.3)
add('Spine', hd * (1 - neckw)); add('neck', hd * neckw * (1 - headw)); add('Head', hd * neckw * headw)
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]
    w = np.where(coat, sleeve[side], 0); past = across(g('sh'), g('el'), g('wr')); fore = ss(-.085, .085, past); q = along(g('sh'), g('el')); r = along(g('el'), g('wr'))
    up = w * (1 - fore); f = w * fore; tw = 1 - ss(.12, .62, q); add(side + 'ArmTwist', up * tw * .85); add(side + 'Arm', up * (1 - tw * .85))
    ft = ss(.10, .80, r); add(side + 'ForeArmTwist', f * ft); add(side + 'ForeArm', f * (1 - ft))
    # hand and fingers: whichever finger's line is nearest, stepping down it joint by joint
    hnd = hand & (x * s > 0); rs = hnd.astype(float); k0 = HAND['Middle'][0] * [s, 1, 1]; wrist = np.where(claw, 1, ss(-.022, .030, across(g('el'), g('wr'), k0))); add(side + 'ForeArmTwist', rs * (1 - wrist)); rs = rs * wrist
    P = co * [s, 1, 1]; F = ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'); dist = []; wr = np.array(S['wr'])
    for fn in F:
        J = HAND[fn].copy(); J[3] = J[3] + (J[3] - J[2]) * 1.4 * claw.any(); D = np.full(N, 9.)
        for k in range(3): a, b = J[k], J[k + 1]; h = np.clip(along(a, b, P), 0, 1); D = np.minimum(D, np.linalg.norm(P - a - h[:, None] * (b - a), axis=1))
        dist.append(D / (1.12 if fn == 'Thumb' else 1.0))
    who = np.argmin(dist, 0)
    for i, fn in enumerate(F):
        J = HAND[fn]; m = hnd & (who == i)
        if fn != 'Thumb': a1 = ss(-.020, .020, across(wr, J[0], J[1], P))
        else: a1 = ss(-.010, .050, along(J[0], J[1], P) * np.linalg.norm(J[1] - J[0])) * ss(.062, .044, dist[0])
        a2 = ss(-.013, .013, across(J[0], J[1], J[2], P)) * (a1 > 0); a3 = ss(-.012, .012, across(J[1], J[2], J[3], P)) * (a2 > 0)
        a1, a2, a3 = (np.where(claw, 1, q_) for q_ in (a1, a2, a3)); pre = f'{side}Hand{fn}'
        add(side + 'Hand', np.where(m, rs * (1 - a1), 0)); add(pre + '1', np.where(m, rs * a1 * (1 - a2), 0)); add(pre + '2', np.where(m, rs * a1 * a2 * (1 - a3), 0)); add(pre + '3', np.where(m, rs * a1 * a2 * a3, 0))
# the skirts: by which way they hang from the waist; the slits part them, before and behind
sk = coat * ~arm * ss(1.150, .930, z); up_ = 1 - ss(.86, .68, z); mid = np.where(y < 0, EDGE, 0); wide = np.interp(z, [.95, 1.15], [.002, .09])
lft = ss(-1, 1, (x - mid) / wide); fr = ss(.19, -.19, y); We *= (1 - sk)[:, None]
still = np.where(y < 0, .50 * ss(.17, .02, x - mid) * lft + .25 * ss(-.10, -.01, x - mid) * (1 - lft), 0) * ss(.13, .0, y)  # by the slit the cloth hangs from the buttons, not from a leg
add('Hips', sk * still); sk = sk * (1 - still)
for sd, ws in (('L', lft), ('R', 1 - lft)):
    for f, wf in (('F', fr), ('B', 1 - fr)): add(f'Coat{f}{sd}1', sk * ws * wf * up_); add(f'Coat{f}{sd}2', sk * ws * wf * (1 - up_))
# legs
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]; X = x * s
    line = np.where(y > 0, np.interp(X, [0, .08, .30], [.945, .970, 1.09]), np.interp(X, [0, .05, .15, .30], [.945, .955, 1.02, 1.09]))
    th = heat(legs, legs & (X > .004) & (z < line - .085), legs & ((X < -.004) & (z < .94) | (z > line + .075) | (X < -.08)))
    kn = ss(-.085, .085, -across(g('ank'), g('knee'), g('hip'))); add(side + 'UpLeg', th * (1 - kn)); add(side + 'Leg', th * kn)
    sh_ = shoe & (X > 0); to = ss(-.032, .032, across(g('ank'), g('ball'), g('toe'))); add(side + 'Foot', sh_ * (1 - to)); add(side + 'ToeBase', sh_ * to)
add('Hips', legs * np.clip(1 - We.sum(1), 0, 1))
bare = We.sum(1) < 1e-3; print('without a bone', bare.sum(), co[bare][:5]); We[bare, col['Hips']] = 1
P_ = sp.diags(1 / np.asarray(A.sum(1)).ravel()) @ A; free = ~hand & ~(coat & (z < .99) & (np.abs(x - mid) < .10))
for _ in range(3): We[free] = (.5 * We + .5 * (P_ @ We))[free]
We[hand & ~claw] = (.65 * We + .35 * (P_ @ We))[hand & ~claw]
We /= We.sum(1, keepdims=True); cut = np.sort(We, 1)[:, -4][:, None]; We[We < cut] = 0; We[We < .01] = 0; We /= We.sum(1, keepdims=True)

# ------------------------------------------------------------------ armature
a = bpy.data.armatures.new('Skeleton'); ob = bpy.data.objects.new('Skeleton', a); bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for n, (p, h, t) in B.items():
    e = a.edit_bones.new(n); e.head, e.tail = Vector(h), Vector(t)
    if p: e.parent = a.edit_bones[p]
    e.align_roll(Vector((0, -1, 0)) if abs((Vector(t) - Vector(h)).normalized().y) < .8 else Vector((0, 0, 1)))
bpy.ops.object.mode_set(mode='OBJECT')
o.vertex_groups.clear()
for i, n in enumerate(names):
    ix = np.nonzero(We[:, i])[0]
    if len(ix):
        g = o.vertex_groups.new(name=n)
        for q in ix: g.add([int(q)], float(We[q, i]), 'REPLACE')
# ------------------------------------------------------------------ for the ink, as in vampire/rig.py: how open each point lies,
# where the edge light may fall, how thick its line is, and how far along the hatching it is
bvh = BVHTree.FromPolygons([tuple(v) for v in co], [tuple(p.vertices) for p in me.polygons]); rng = np.random.default_rng(1)
rays = rng.normal(size=(64, 3)); rays /= np.linalg.norm(rays, axis=1)[:, None]; ao = np.zeros(N)
for i in range(N):
    n_ = vn[i] / max(np.linalg.norm(vn[i]), 1e-6); D_ = rays * np.sign(rays @ n_)[:, None]; q = Vector(co[i] + n_ * .005)
    ao[i] = np.mean([bvh.ray_cast(q, Vector(d_), .45)[0] is None for d_ in D_])
for _ in range(2): ao = .5 * ao + .5 * (P_ @ ao)
front = ss(-.105, -.130, old[:, 1]) * ss(1.505, 1.525, old[:, 2]) * ss(1.70, 1.67, old[:, 2]) * ss(.062, .048, np.abs(old[:, 0])) * head_p
rim_ = ss(.30, .55, ao) * (1 - front) * (what != INSIDE) * ~claw * np.where(hand, .6, 1); wide = np.where(head_p, .62, np.where(claw, .45, np.where(hand, .62, np.where(what == BUTTON, .76, 1.0)))); hatch = z + (ax * .75 - y) * .55
np.savez(os.path.join(W, 'ao.npz'), co=co.astype(np.float32), ao=ao.astype(np.float32), vn=vn)
u2 = me.uv_layers.new(name='Ink'); li = arr(me.loops, 'vertex_index', 1, np.int32); buf = np.zeros((len(li), 2), np.float32); buf[:, 0] = hatch[li]; buf[:, 1] = 1 - np.repeat(arr(me.attributes['face'].data, 'value', 1, np.int32), 3); u2.data.foreach_set('uv', buf.ravel())
ca = me.color_attributes.new('Ink', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.stack([rim_, wide, ao, np.ones(N)], 1).astype(np.float32).ravel()); me.color_attributes.active_color = ca
m = o.modifiers.new('Armature', 'ARMATURE'); m.object = ob; o.parent = ob; o.name = 'Mesh'; me.name = 'Doorman'
for k in ('vn', 'face', 'what', 'part'): me.attributes.remove(me.attributes[k])
print('bones', len(names), 'height', z.max(), 'triangles', len(me.polygons))
# his head goes down between his shoulders, and he is brought to his height
off = SINK * (head_p * ss(1.93, 2.04, z))[:, None]; me.vertices.foreach_set('co', (co + off).astype(np.float32).ravel())
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for e in a.edit_bones:
    if e.name in ('Head', 'LeftEye', 'RightEye', 'Jaw'): e.head = e.head + Vector(SINK); e.tail = e.tail + Vector(SINK)
    elif e.name == 'neck': e.tail = e.tail + Vector(SINK)
bpy.ops.object.mode_set(mode='OBJECT')
from mathutils import Matrix
k_ = (H + .004) / (co + off)[:, 2].max(); me.transform(Matrix.Scale(k_, 4)); a.transform(Matrix.Scale(k_, 4)); me.update(); print('made', round(k_, 4), 'times as large')
me.normals_split_custom_set_from_vertices(vn.tolist())
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'rigged.blend'))
for x_ in bpy.context.view_layer.objects: x_.select_set(x_ in (o, ob))
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_image_format='NONE', export_skins=True, export_animations=False, export_influence_nb=4, export_attributes=False, export_vertex_color='ACTIVE', export_tangents=False)
print('glb', round(os.path.getsize(OUT) / 1e6, 2), 'MB')
