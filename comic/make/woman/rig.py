"""The woman in red, stage 4. Bones with the game's joint names (body_anim.gd JOINTS), clawed fingers of three joints,
four coat pieces of two bones each and two for her hair (tails.gd hangs them), weights as in rig.py, what the ink shader
must know of each point, and a second mesh with her hair up. Then the glb.  usage: woman/rig.py <work folder> <out.glb>"""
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


co = arr(me.vertices, 'co', 3); ed = arr(me.edges, 'vertices', 2, np.int32); piece = arr(me.attributes['piece'].data, 'value', 1, np.float32).round().astype(int); low = piece == 1; hair = arr(me.attributes['hair'].data, 'value', 1, np.float32) > .5
vn = arr(me.attributes['vn'].data, 'vector', 3, np.float32)
x, y, z = co.T; ax = np.abs(x)
K = np.load(os.path.join(W, 'skin.npz')); t = K['skin'] > 0
d, j = cKDTree(K['co']).query(co, 6)
skin = np.zeros(N, int)
for k in range(6):  # the nearest that looks the same way
    ok = (skin == 0) & ((K['no'][j[:, k]] * vn).sum(1) > .3); skin[ok] = K['skin'][j[ok, k]] + 10
skin = np.where(skin == 0, K['skin'][j[:, 0]], skin - 10); skin[low] = 0
head, hand = piece == 2, (skin == 2) & (piece == 0)
arm = (piece == 0) & (ax > np.interp(z, [.76, .95, 1.05, 1.12, 1.18, 1.24, 1.30, 1.38], [.30, .26, .20, .165, .135, .128, .145, .17])) & (z < 1.44) & (z > .74)

# ------------------------------------------------------------------ bones (his own metres; front is -Y; left is +X)
S = dict(clav=(.020, .010, 1.355), sh=(.150, .014, 1.332), el=(.264, .016, 1.120), wr=(.388, -.043, .955),
         hip=(.080, -.004, .862), knee=(.085, .012, .490), ank=(.087, .045, .100), ball=(.103, -.068, .026), toe=(.110, -.138, .022),
         Thumb=((.397, -.082, .925), (.399, -.101, .899), (.404, -.114, .876), (.410, -.129, .851)),
         Index=((.444, -.090, .902), (.462, -.095, .862), (.467, -.100, .834), (.475, -.106, .801)),
         Middle=((.448, -.068, .904), (.466, -.072, .862), (.469, -.077, .832), (.476, -.083, .795)),
         Ring=((.442, -.047, .904), (.457, -.049, .864), (.457, -.053, .834), (.456, -.058, .803)),
         Pinky=((.430, -.028, .900), (.444, -.031, .864), (.440, -.035, .842), (.439, -.040, .819)))
B = {'Hips': (None, (0, .002, .885), (0, .004, .960)), 'Spine02': ('Hips', (0, .004, .960), (0, .008, 1.080)), 'Spine01': ('Spine02', (0, .008, 1.080), (0, .018, 1.215)),
     'Spine': ('Spine01', (0, .018, 1.215), (0, .018, 1.400)), 'neck': ('Spine', (0, .018, 1.400), (0, -.012, 1.490)), 'Head': ('neck', (0, -.012, 1.490), (0, -.020, 1.66)),
     'Jaw': ('Head', (0, -.030, 1.520), (0, -.112, 1.452)), 'Hair1': ('Head', (0, .060, 1.560), (0, .085, 1.470)), 'Hair2': ('Hair1', (0, .085, 1.470), (0, .100, 1.370))}
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]
    m = lambda n: (g(n[0]) + g(n[1])) / 2
    B[side + 'Eye'] = ('Head', np.array((.034 * s, -.075, 1.537)), np.array((.034 * s, -.100, 1.537)))
    B[side + 'Shoulder'] = ('Spine', g('clav'), g('sh')); B[side + 'Arm'] = (side + 'Shoulder', g('sh'), g('el')); B[side + 'ArmTwist'] = (side + 'Arm', g('sh'), m(('sh', 'el')))
    B[side + 'ForeArm'] = (side + 'Arm', g('el'), g('wr')); B[side + 'ForeArmTwist'] = (side + 'ForeArm', m(('el', 'wr')), g('wr'))
    B[side + 'Hand'] = (side + 'ForeArm', g('wr'), np.array(S['Middle'][0]) * [s, 1, 1])
    for f in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'):
        for k in range(3): B[f'{side}Hand{f}{k + 1}'] = (side + 'Hand' if k == 0 else f'{side}Hand{f}{k}', np.array(S[f][k]) * [s, 1, 1], np.array(S[f][k + 1]) * [s, 1, 1])
    B[side + 'UpLeg'] = ('Hips', g('hip'), g('knee')); B[side + 'Leg'] = (side + 'UpLeg', g('knee'), g('ank')); B[side + 'Foot'] = (side + 'Leg', g('ank'), g('ball')); B[side + 'ToeBase'] = (side + 'Foot', g('ball'), g('toe'))
    for f, y0, y1, y2 in (('F', -.100, -.125, -.142), ('B', .095, .128, .150)):
        n = f'Coat{f}{side[0]}'; B[n + '1'] = ('Hips', np.array((.085 * s, y0, .960)), np.array((.105 * s, y1, .760))); B[n + '2'] = (n + '1', np.array((.105 * s, y1, .760)), np.array((.120 * s, y2, .580)))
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
s1, s2, s3 = ss(.91, 1.02, z), ss(1.03, 1.15, z), ss(1.155, 1.28, z)
trunk = {'Hips': 1 - s1, 'Spine02': s1 - s2, 'Spine01': s2 - s3, 'Spine': s3}
# the arms out of the trunk
sleeve = {}; clav = {}
for side, s in (('Left', 1), ('Right', -1)):
    X = x * s; on = tr & ~head
    top_, pit = np.array([.126, 1.415]), np.array([.150, 1.245]); e = pit - top_; n2 = np.array([-e[1], e[0]]) / np.linalg.norm(e)
    u = (np.stack([X, z], 1) - top_) @ n2
    one = on & ((arm & (X > 0) & (z < 1.215)) | ((u > .048) & (X > 0)))
    zero = on & ((X < 0) | (~arm & ((z < 1.225) | (u < -.036))) | (z > 1.420) | ((y < -.085) & (X < .125)))
    sleeve[side] = heat(on, one, zero)
    # the collarbone lifts the top of the shoulder, not the collar and not the flank
    c = ss(.050, .125, X) * ss(1.24, 1.37, z) * (1 - sleeve[side]); clav[side] = np.where(on, c, 0) * .8
T = tr * np.clip(1 - sleeve['Left'] - sleeve['Right'], 0, 1)
for side in sleeve: add(side + 'Shoulder', clav[side] * (T > 0) * T); T = T * (1 - clav[side])
neckw = ss(1.385, 1.450, z); headw = ss(1.445, 1.495, z + np.clip(-y - .045, 0, .05) * 1.0)
under = ss(1.36, 1.43, z) * ss(.075, .050, np.hypot(x, y - .005)) * (piece == 0)  # what she wears under the coat goes with her neck, as her head's own piece does there
T_ = np.where(head, 0, T)
for n, w in trunk.items(): add(n, w * T_ * (1 - under))
add('Spine', T_ * under * (1 - neckw)); add('neck', T_ * under * neckw)
hd = head.astype(float); wn = np.where(hair, 1, neckw); wh = np.where(hair, 1, headw); add('Spine', hd * (1 - wn)); add('neck', hd * wn * (1 - wh))
jaw = ss(.010, -.014, z - np.interp(-y, [.02, .05, .085, .110, .130], [1.490, 1.492, 1.489, 1.4845, 1.4845])) * ss(.030, .075, -y) * ss(1.428, 1.446, z) * .85 * ~hair
add('Head', hd * wn * wh * (1 - jaw)); add('Jaw', hd * wn * wh * jaw)
# her hair: free from below her ears, and the more the lower
hang = hair * ss(1.585, 1.480, z) * ss(-.060, -.010, y); tip = ss(1.500, 1.400, z); hup = hang * 0
We *= (1 - hang)[:, None]; add('Hair1', hang * (1 - tip)); add('Hair2', hang * tip)
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]
    w = np.where(tr & ~head, sleeve[side], 0)
    # elbow: a wide soft bend, tighter on the inner side
    past = across(g('sh'), g('el'), g('wr')); fore = ss(-.045, .045, past)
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
        p1 = across(base, J[0], J[1], P) if fn != 'Thumb' else along(J[0], J[1], P) * np.linalg.norm(J[1] - J[0]); a1 = ss(-.011, .013, p1) if fn != 'Thumb' else ss(-.006, .030, p1) * ss(.034, .024, dist[0])
        a2 = ss(-.008, .008, across(J[0], J[1], J[2], P)); a3 = ss(-.007, .007, across(J[1], J[2], J[3], P))
        a2 = a2 * (a1 > 0); a3 = a3 * (a2 > 0)
        add(side + 'Hand', np.where(m, rs * (1 - a1), 0)); pre = f'{side}Hand{fn}'
        add(pre + '1', np.where(m, rs * a1 * (1 - a2), 0)); add(pre + '2', np.where(m, rs * a1 * a2 * (1 - a3), 0)); add(pre + '3', np.where(m, rs * a1 * a2 * a3, 0))
# the coat's skirts: by which way they hang from the waist, front or back, left or right (the slit parts them behind)
sk = (piece == 0) * ~hand * ~arm * ss(1.045, .900, z); up_ = 1 - ss(.83, .69, z)
lft = np.where(y > 0, np.where(z < .72, (x > .004).astype(float), ss(-.045, .050, x)), np.where(z < .80, (x > .012).astype(float), ss(-.050, .070, x))); fr = ss(.085, -.095, y)
We *= (1 - sk)[:, None]
for sd, ws in (('L', lft), ('R', 1 - lft)):
    for f, wf in (('F', fr), ('B', 1 - fr)):
        add(f'Coat{f}{sd}1', sk * ws * wf * up_); add(f'Coat{f}{sd}2', sk * ws * wf * (1 - up_))
# legs: the hip crossing runs from the crotch up over the hip bone
for side, s in (('Left', 1), ('Right', -1)):
    g = lambda n: np.array(S[n]) * [s, 1, 1]; X = x * s
    th = (low & (X > 0)).astype(float)
    kn = ss(-.050, .050, -across(g('ank'), g('knee'), g('hip'))); an = ss(-.030, .030, across(g('knee'), g('ank'), g('ball')) if False else (S['ank'][2] + .010 - z)); to = ss(-.022, .022, across(g('ank'), g('ball'), g('toe')))
    add(side + 'UpLeg', th * (1 - kn)); add(side + 'Leg', th * kn * (1 - an)); add(side + 'Foot', th * kn * an * (1 - to)); add(side + 'ToeBase', th * kn * an * to)
lk = low * np.clip(1 - We.sum(1), 0, 1); add('Hips', lk)
bare = We.sum(1) < 1e-3; print('without a bone', bare.sum(), co[bare][:5]); We[bare, col['Hips']] = 1
# a last smoothing where bones meet (not across the fingers, not where a thing hangs stiff)
P_ = sp.diags(1 / np.asarray(A.sum(1)).ravel()) @ A
slit = (piece == 0) & (((z < .76) & (ax < .03) & (y > 0)) | ((z < .84) & (ax < .05) & (y < 0)))
free = ~hand & ~slit
for _ in range(2): We[free] = (.5 * We + .5 * (P_ @ We))[free]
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
front = ss(-.035, -.062, y) * ss(1.430, 1.450, z) * ss(1.64, 1.60, z) * ss(.066, .054, ax) * head * ~hair  # nose, lips, eyes, brow
rim_ = ss(.30, .55, ao) * (1 - front) * (1 - (piece == 0) * ss(1.02, .92, z) * ss(-.02, -.07, y) * ss(.16, .13, ax) * ~hand);  # (the front of the coat, flung open by a knee, is a broad patch and no edge)
wide = np.where(hair, .62, np.where(head, .55, np.where(hand, .50, 1.0)))
for _ in range(2): wide = .5 * wide + .5 * (P_ @ wide)
hatch = z + (ax * .75 - y) * .55
u2 = me.uv_layers.new(name='Ink'); li = arr(me.loops, 'vertex_index', 1, np.int32); buf = np.zeros((len(li), 2), np.float32); buf[:, 0] = hatch[li]; fc = arr(me.attributes['face'].data, 'value', 1, np.int32); buf[:, 1] = 1 - np.repeat(fc, arr(me.polygons, 'loop_total', 1, np.int32)); u2.data.foreach_set('uv', buf.ravel())
ca = me.color_attributes.new('Ink', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.stack([rim_, wide, ao, np.ones(N)], 1).astype(np.float32).ravel()); me.color_attributes.active_color = ca
print('ao', ao.min(), ao.mean())
m = o.modifiers.new('Armature', 'ARMATURE'); m.object = ob; o.parent = ob
o.name = 'Mesh'; me.name = 'Woman'
me.materials[0].name = 'Body'
# the same woman with her hair up: every point where slim.py put it, none of it hanging, and the knot
import bmesh
q = o.copy(); q.data = me.copy(); q.name = 'MeshUp'; q.data.name = 'WomanUp'; bpy.context.scene.collection.objects.link(q)
up = arr(me.attributes['up_co'].data, 'vector', 3, np.float32); uvn = arr(me.attributes['up_vn'].data, 'vector', 3, np.float32); q.data.vertices.foreach_set('co', up.ravel()); q.data.update()
q.data.normals_split_custom_set_from_vertices(uvn.tolist()); q.vertex_groups.clear() if False else None
h1, h2, hh, nk = (q.vertex_groups[n] for n in ('Hair1', 'Hair2', 'Head', 'neck'))
for i in np.nonzero(hang > 0)[0]:
    i = int(i); t = float(We[i, col['Hair1']] + We[i, col['Hair2']] + We[i, col['Head']]); a_ = float(ss(1.425, 1.490, up[i, 2])); h1.remove([i]); h2.remove([i]); hh.add([i], max(t * a_, .001), 'REPLACE'); nk.add([i], t * (1 - a_) + float(We[i, col['neck']]), 'REPLACE')
k = bpy.data.objects['Knot']; kd = k.data; kc = arr(kd.vertices, 'co', 3); u2 = kd.uv_layers.new(name='Ink'); li = arr(kd.loops, 'vertex_index', 1, np.int32); hk = kc[:, 2] + (np.abs(kc[:, 0]) * .75 - kc[:, 1]) * .55
u2.data.foreach_set('uv', np.stack([hk[li], np.ones(len(li))], 1).astype(np.float32).ravel()); ca = kd.color_attributes.new('Ink', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.tile([.8, .62, .85, 1.0], len(kc)).astype(np.float32)); k.vertex_groups.new(name='Head').add(list(range(len(kc))), 1.0, 'REPLACE')
kd.normals_split_custom_set_from_vertices([v.normal[:] for v in kd.vertices])
for x_ in bpy.context.view_layer.objects: x_.select_set(x_ in (q, k))
bpy.context.view_layer.objects.active = q; bpy.ops.object.join()
for d_ in (o.data, q.data):
    for k_ in ('piece', 'part', 'vn', 'up_co', 'up_vn', 'hair', 'face'):
        if k_ in d_.attributes: d_.attributes.remove(d_.attributes[k_])
print('bones', len(names), 'height', z.max())
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'rigged.blend'))
for x_ in bpy.context.view_layer.objects: x_.select_set(x_ in (o, q, ob))
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_yup=True, export_image_format='NONE', export_skins=True, export_animations=False, export_influence_nb=4, export_attributes=False, export_vertex_color='ACTIVE', export_tangents=False)
print('glb', round(os.path.getsize(OUT) / 1e6, 2), 'MB')
