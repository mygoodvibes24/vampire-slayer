"""Stage 4. Bones with the game's joint names (body_anim.gd JOINTS), three joints a finger, twist bones as side
branches; skin weights by solving each joint's crossing as a heat problem over the mesh, so nothing far from a joint
moves with it; the hem, the holster and the strap keep to one bone. Then the glb.
usage: rig.py <work folder> <out.glb>"""
import bpy, sys, os, numpy as np
import scipy.sparse as sp
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
from mathutils import Vector
W, OUT = sys.argv[1:3]
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'slim.blend'))
o = bpy.data.objects['Body']; me = o.data; N = len(me.vertices)


def arr(c, a, n, t=np.float64):
    x = np.empty(len(c) * n, t); c.foreach_get(a, x); return x.reshape(-1, n) if n > 1 else x


co = arr(me.vertices, 'co', 3); ed = arr(me.edges, 'vertices', 2, np.int32); low = arr(me.attributes['low'].data, 'value', 1, np.float32) > .5
vn = arr(me.attributes['vn'].data, 'vector', 3, np.float32)
x, y, z = co.T; ax = np.abs(x)
K = np.load(os.path.join(W, 'skin.npz')); t = K['skin'] > 0
d, j = cKDTree(K['co']).query(co, 6)
skin = np.zeros(N, int)
for k in range(6):  # the nearest that looks the same way
    ok = (skin == 0) & ((K['no'][j[:, k]] * vn).sum(1) > .3); skin[ok] = K['skin'][j[ok, k]] + 10
skin = np.where(skin == 0, K['skin'][j[:, 0]], skin - 10); skin[low] = 0
head, hand = skin == 1, skin == 2
arm = ~low & (ax > np.interp(z, [.8, .95, 1.1, 1.2, 1.33, 1.45], [.29, .27, .235, .215, .20, .22])) & (z < 1.56)

# ------------------------------------------------------------------ bones (his own metres; front is -Y; left is +X)
S = dict(clav=(.022, -.005, 1.475), sh=(.183, .018, 1.452), el=(.312, .050, 1.200), wr=(.441, -.034, 1.004),
         hip=(.096, .002, .945), knee=(.127, .018, .500), ank=(.145, .046, .112), ball=(.163, -.092, .034), toe=(.170, -.165, .030),
         Thumb=((.455, -.064, .966), (.444, -.097, .938), (.444, -.119, .917), (.444, -.139, .892)),
         Index=((.491, -.100, .942), (.506, -.105, .901), (.510, -.108, .869), (.513, -.110, .836)),
         Middle=((.497, -.075, .940), (.512, -.079, .899), (.516, -.082, .864), (.516, -.085, .824)),
         Ring=((.495, -.048, .938), (.509, -.049, .898), (.510, -.052, .865), (.507, -.055, .826)),
         Pinky=((.485, -.024, .932), (.496, -.022, .901), (.493, -.025, .875), (.489, -.027, .840)))
B = {'Hips': (None, (0, .004, .975), (0, .015, 1.055)), 'Spine02': ('Hips', (0, .015, 1.055), (0, .022, 1.185)), 'Spine01': ('Spine02', (0, .022, 1.185), (0, .034, 1.325)),
     'Spine': ('Spine01', (0, .034, 1.325), (0, .032, 1.505)), 'neck': ('Spine', (0, .032, 1.505), (0, .018, 1.605)), 'Head': ('neck', (0, .018, 1.605), (0, .018, 1.80)),
     'Jaw': ('Head', (0, -.015, 1.640), (0, -.110, 1.565))}
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]
    m = lambda n: (g(n[0]) + g(n[1])) / 2
    B[side + 'Eye'] = ('Head', np.array((.035 * s, -.088, 1.682)), np.array((.035 * s, -.118, 1.682)))
    B[side + 'Shoulder'] = ('Spine', g('clav'), g('sh')); B[side + 'Arm'] = (side + 'Shoulder', g('sh'), g('el')); B[side + 'ArmTwist'] = (side + 'Arm', g('sh'), m(('sh', 'el')))
    B[side + 'ForeArm'] = (side + 'Arm', g('el'), g('wr')); B[side + 'ForeArmTwist'] = (side + 'ForeArm', m(('el', 'wr')), g('wr'))
    B[side + 'Hand'] = (side + 'ForeArm', g('wr'), np.array(S['Middle'][0]) * [s, 1, 1])
    for f in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'):
        for k in range(3): B[f'{side}Hand{f}{k + 1}'] = (side + 'Hand' if k == 0 else f'{side}Hand{f}{k}', np.array(S[f][k]) * [s, 1, 1], np.array(S[f][k + 1]) * [s, 1, 1])
    B[side + 'UpLeg'] = ('Hips', g('hip'), g('knee')); B[side + 'Leg'] = (side + 'UpLeg', g('knee'), g('ank')); B[side + 'Foot'] = (side + 'Leg', g('ank'), g('ball')); B[side + 'ToeBase'] = (side + 'Foot', g('ball'), g('toe'))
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


# trunk: by height, in soft steps
tr = ~low
s1, s2, s3 = ss(1.00, 1.11, z), ss(1.12, 1.25, z), ss(1.26, 1.39, z)
trunk = {'Hips': 1 - s1, 'Spine02': s1 - s2, 'Spine01': s2 - s3, 'Spine': s3}
# the arms out of the trunk
sleeve = {}; clav = {}
for side, s in (('Left', 1), ('Right', -1)):
    X = x * s; on = tr & ~head
    top_, pit = np.array([.150, 1.53]), np.array([.197, 1.325]); e = pit - top_; n2 = np.array([-e[1], e[0]]) / np.linalg.norm(e)
    u = (np.stack([X, z], 1) - top_) @ n2
    one = on & ((arm & (X > 0) & (z < 1.30)) | ((u > .055) & (X > 0)))
    zero = on & ((X < 0) | (~arm & ((z < 1.300) | (u < -.040))) | (z > 1.60))
    sleeve[side] = heat(on, one, zero)
    # the collarbone lifts the top of the shoulder, not the collar and not the flank
    c = ss(.055, .150, X) * ss(1.33, 1.47, z) * (1 - sleeve[side]); clav[side] = np.where(on, c, 0) * .8
T = tr * np.clip(1 - sleeve['Left'] - sleeve['Right'], 0, 1)
for side in sleeve: add(side + 'Shoulder', clav[side] * (T > 0) * T); T = T * (1 - clav[side])
neckw = ss(1.485, 1.555, z); headw = ss(1.560, 1.625, z + np.clip(-y - .02, 0, .06) * .9)
T_ = np.where(head, 0, T)
for n, w in trunk.items(): add(n, w * T_)
hd = head.astype(float); add('Spine', hd * (1 - neckw)); add('neck', hd * neckw * (1 - headw))
jaw = ss(.012, -.018, z - np.interp(-y, [-.02, .02, .06, .10, .135], [1.60, 1.622, 1.622, 1.606, 1.606])) * ss(.0, .05, -y) * ss(1.548, 1.565, z) * .85
add('Head', hd * neckw * headw * (1 - jaw)); add('Jaw', hd * neckw * headw * jaw)
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]
    w = np.where(tr & ~head, sleeve[side], 0)
    # elbow: a wide soft bend, tighter on the inner side
    past = across(g('sh'), g('el'), g('wr')); fore = ss(-.050, .050, past)
    q = along(g('sh'), g('el')); r = along(g('el'), g('wr'))
    hnd = hand & (x * s > 0)
    up = w * (1 - fore) * ~hnd; f = w * fore * ~hnd
    tw = 1 - ss(.12, .62, q); add(side + 'ArmTwist', up * tw * .85); add(side + 'Arm', up * (1 - tw * .85))
    ft = ss(.10, .80, r); add(side + 'ForeArmTwist', f * ft); add(side + 'ForeArm', f * (1 - ft))
    # hand and fingers: whichever finger's line is nearest, stepping down it joint by joint
    rs = hnd.astype(float); wrist = ss(-.012, .016, across(g('el'), g('wr'), np.array(S['Middle'][0]) * [s, 1, 1])); add(side + 'ForeArmTwist', rs * (1 - wrist)); rs = rs * wrist
    P = co * [s, 1, 1]; best = np.full(N, 9.); who = np.zeros(N, int); F = ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'); dist = []
    for i, fn in enumerate(F):
        J = np.array(S[fn]); D = np.full(N, 9.)
        for k in range(3):
            a, b = J[k], J[k + 1]; h = np.clip(along(a, b, P), 0, 1); D = np.minimum(D, np.linalg.norm(P - a - h[:, None] * (b - a), axis=1))
        dist.append(D / (1.15 if fn == 'Thumb' else 1.0))
    who = np.argmin(dist, 0)
    for i, fn in enumerate(F):
        J = np.array(S[fn]); m = hnd & (who == i)
        base = np.array(S['wr']) if fn != 'Thumb' else np.array(S['wr'])
        p1 = across(base, J[0], J[1], P) if fn != 'Thumb' else along(J[0], J[1], P) * np.linalg.norm(J[1] - J[0]); a1 = ss(-.012, .014, p1) if fn != 'Thumb' else ss(-.006, .030, p1) * ss(.034, .024, dist[0])
        a2 = ss(-.008, .008, across(J[0], J[1], J[2], P)); a3 = ss(-.007, .007, across(J[1], J[2], J[3], P))
        a2 = a2 * (a1 > 0); a3 = a3 * (a2 > 0)
        add(side + 'Hand', np.where(m, rs * (1 - a1), 0)); pre = f'{side}Hand{fn}'
        add(pre + '1', np.where(m, rs * a1 * (1 - a2), 0)); add(pre + '2', np.where(m, rs * a1 * a2 * (1 - a3), 0)); add(pre + '3', np.where(m, rs * a1 * a2 * a3, 0))
# the hem gives way to a raised thigh
for side, s in (('Left', 1), ('Right', -1)):
    k = tr * ~hand * ~arm * ss(1.06, .97, z) * ss(-.02, .07, x * s) * (.18 + .34 * ss(.02, -.08, y))
    We *= (1 - k)[:, None]; add(side + 'UpLeg', k)
# legs: the hip crossing runs from the crotch up over the hip bone
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]; X = x * s
    line = np.interp(X, [0, .03, .10, .20], [.855, .865, .925, .965])  # the fold of the groin
    line = np.where(y > .03, np.interp(X, [0, .05, .20], [.850, .875, .955]), line)
    on = low; th = heat(on, on & (X > .004) & (z < line - .062), on & ((X < -.004) & (z < .85) | (z > line + .050) | (X < -.05)))
    kn = ss(-.058, .058, -across(g('ank'), g('knee'), g('hip'))); an = ss(-.030, .030, across(g('knee'), g('ank'), g('ball')) if False else (S['ank'][2] + .012 - z)); to = ss(-.022, .022, across(g('ank'), g('ball'), g('toe')))
    # the holster, its strap round the thigh and what hangs from it are one with the thigh
    add(side + 'UpLeg', th * (1 - kn)); add(side + 'Leg', th * kn * (1 - an)); add(side + 'Foot', th * kn * an * (1 - to)); add(side + 'ToeBase', th * kn * an * to)
hang = low & (x > .185) & (z > .66) & (z < .88)  # what stands off his thigh does not bend at the hip
We[hang] = 0; We[hang, col['LeftUpLeg']] = 1
lk = low * np.clip(1 - We.sum(1), 0, 1); add('Hips', lk)
bare = We.sum(1) < 1e-3; print('without a bone', bare.sum(), co[bare][:5]); We[bare, col['Hips']] = 1
# a last smoothing where bones meet (not across the fingers, not where a thing hangs stiff)
P_ = sp.diags(1 / np.asarray(A.sum(1)).ravel()) @ A
free = ~hang & ~hand
for _ in range(3): We[free] = (.5 * We + .5 * (P_ @ We))[free]
for _ in range(1): We[hand] = (.65 * We + .35 * (P_ @ We))[hand]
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
# ------------------------------------------------------------------ what the ink shaders need to know of each point
# second UV: x = how far along the hatching it lies (from the body at rest, so that strokes stay on him), y = nothing
# colour: r = may the red and blue edge light fall there, g = how thick the ink line round it, b = how open to the light it is
from mathutils.bvhtree import BVHTree
bvh = BVHTree.FromPolygons([tuple(v) for v in co], [tuple(p.vertices) for p in me.polygons]); rng = np.random.default_rng(1)
rays = rng.normal(size=(64, 3)); rays /= np.linalg.norm(rays, axis=1)[:, None]; ao = np.zeros(N)
for i in range(N):
    n_ = vn[i] / max(np.linalg.norm(vn[i]), 1e-6); D_ = rays * np.sign(rays @ n_)[:, None]; q = Vector(co[i] + n_ * .004)
    ao[i] = np.mean([bvh.ray_cast(q, Vector(d_), .45)[0] is None for d_ in D_])
for _ in range(2): ao = .5 * ao + .5 * (P_ @ ao)
front = ss(.030, -.030, y + .035 + 0 * z) * ss(1.555, 1.575, z) * ss(1.80, 1.755, z) * ss(.074, .058, ax) * head  # nose, lips, eyes, brow
rim_ = ss(.30, .55, ao) * (1 - front); wide = np.where(head, .62, np.where(hand, .55, 1.0))
for _ in range(2): wide = .5 * wide + .5 * (P_ @ wide)
hatch = z + (ax * .75 - y) * .55
u2 = me.uv_layers.new(name='Ink'); li = arr(me.loops, 'vertex_index', 1, np.int32); buf = np.zeros((len(li), 2), np.float32); buf[:, 0] = hatch[li]; u2.data.foreach_set('uv', buf.ravel())
ca = me.color_attributes.new('Ink', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.stack([rim_, wide, ao, np.ones(N)], 1).astype(np.float32).ravel()); me.color_attributes.active_color = ca
print('ao', ao.min(), ao.mean())
m = o.modifiers.new('Armature', 'ARMATURE'); m.object = ob; o.parent = ob
o.name = 'Mesh'; me.name = 'Dominic'
me.materials[0].name = 'Body'
for k in ('low', 'part', 'vn', 'position'):
    if k in me.attributes and k != 'position': me.attributes.remove(me.attributes[k])
print('bones', len(names), 'height', z.max())
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'rigged.blend'))
for q in bpy.context.view_layer.objects: q.select_set(q in (o, ob))
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_image_format='NONE', export_skins=True, export_animations=False, export_influence_nb=4, export_attributes=False, export_vertex_color='ACTIVE', export_tangents=False)
print('glb', round(os.path.getsize(OUT) / 1e6, 2), 'MB')
