"""The woman in red, stage 1. The full model -> in metres, facing -Y; head with hair, coat and legs cut apart along the
folds where they had grown together; the coat hollow from its hem up.  usage: woman/cut.py <full.glb> <work folder>"""
import bpy, sys, os, math, numpy as np, bmesh
import scipy.sparse as sp, scipy.sparse.csgraph as cg
from mathutils import Matrix
SRC, W = sys.argv[1:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
o = [x for x in bpy.context.scene.objects if x.type == 'MESH'][0]
bpy.context.view_layer.objects.active = o
for x in bpy.context.scene.objects: x.select_set(x == o)
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
zs = [v.co.z for v in o.data.vertices]; lo, hi = min(zs), max(zs)
o.data.transform(Matrix.Scale(1.68 / (hi - lo), 4) @ Matrix.Rotation(-math.pi / 2, 4, 'Z') @ Matrix.Translation((0, 0, -lo)))
m = o.modifiers.new('w', 'WELD'); m.merge_threshold = 1e-5; bpy.ops.object.modifier_apply(modifier='w')
if o.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.ops.object.shade_smooth()
im = next(i for i in bpy.data.images if i.size[0] > 0)
im.filepath_raw = os.path.join(W, 'src.png'); im.file_format = 'PNG'; im.save()
S = im.size[0]; pic = np.empty(S * S * 4, np.float32); im.pixels.foreach_get(pic); pic = pic.reshape(S, S, 4)[:, :, :3] * 255
me = o.data; N = len(me.vertices)


def arr(c, a, n, t=np.float64):
    x = np.empty(len(c) * n, t); c.foreach_get(a, x); return x.reshape(-1, n) if n > 1 else x


co = arr(me.vertices, 'co', 3); no = arr(me.vertices, 'normal', 3); ed = arr(me.edges, 'vertices', 2, np.int32)
fv = arr(me.loops, 'vertex_index', 1, np.int32).reshape(-1, 3); uv = arr(me.uv_layers[0].data, 'uv', 2, np.float32)
rgb = np.zeros((N, 3)); rgb[fv.ravel()] = pic[np.clip((uv[:, 1] * S).astype(int), 0, S - 1), np.clip((uv[:, 0] * S).astype(int), 0, S - 1)]
red = (rgb[:, 0] - rgb[:, 1:].max(1) > 22) & (rgb[:, 0] > 1.55 * rgb[:, 1:].max(1)); pale = rgb.min(1) > 105
d = co[ed[:, 1]] - co[ed[:, 0]]; ln = np.linalg.norm(d, axis=1) + 1e-9
bend = ((no[ed[:, 1]] - no[ed[:, 0]]) * d).sum(1) / ln / ln  # below 0: a fold
base = ln / (1 + (np.maximum(-bend, 0) / 50) ** 2)


def split(region, src, sink, cap=base):
    """min cut through the folds: the vertices of `region` on the side of `src`"""
    ix = -np.ones(N, int); r = np.nonzero(region)[0]; ix[r] = np.arange(len(r)); n = len(r)
    e = region[ed].all(1); a, b = ix[ed[e, 0]], ix[ed[e, 1]]; c = np.maximum((cap[e] * 2e6).astype(np.int32), 1)
    s, t = np.nonzero(src[r])[0], np.nonzero(sink[r])[0]; big = 10 ** 8
    I = np.concatenate([a, b, np.full(len(s), n), t]); J = np.concatenate([b, a, s, np.full(len(t), n + 1)])
    C = np.concatenate([c, c, np.full(len(s), big), np.full(len(t), big)]).astype(np.int32)
    g = sp.csr_matrix((C, (I, J)), shape=(n + 2, n + 2)); g.sum_duplicates()
    f = cg.maximum_flow(g, n, n + 1)
    left = g - f.flow; left.data[left.data < 0] = 0; left.eliminate_zeros()
    o_ = cg.breadth_first_order(left, n, directed=True, return_predecessors=False)
    out = np.zeros(N, bool); o_ = o_[o_ < n]; out[r[o_]] = True
    print('cut', n, 'flow', f.flow_value / 2e6, 'kept', out.sum(), flush=True)
    return out


x, y, z = co.T; ax = np.abs(x)
arm = ax > np.interp(z, [.76, .95, 1.05, 1.12, 1.18, 1.24, 1.30, 1.38], [.30, .26, .20, .165, .135, .128, .145, .17])
arm &= (z < 1.38) & (z > .74)
torso = ~arm
# 1 the legs; between them and the coat is a web of cloth, which goes
low = torso & (z < .600); ix = -np.ones(N, int); r = np.nonzero(low)[0]; ix[r] = np.arange(len(r)); k = low[ed].all(1)
_, l = cg.connected_components(sp.csr_matrix((np.ones(k.sum()), (ix[ed[k, 0]], ix[ed[k, 1]])), shape=(len(r), len(r))), False)
feet = np.unique(l[z[r] < .02]); leg = np.zeros(N, bool); leg[r[np.isin(l, feet)]] = True
print('legs', leg.sum(), 'pieces', len(feet))
reg = torso & (z < .70) & (z > .55) & ~((no[:, 2] < -.6) & (z > .618) & False)
rad = np.hypot((ax - .077) / .060, (y + .003) / .078)
legs = split(reg, reg & leg & (z < .600), reg & ~leg & ((rad > 1.25) | (z > .665))) | leg
# the web: what looks down or inward up there, inside the coat's outer skin
inner = torso & ~legs & (z < .72) & (np.hypot(x / np.interp(z, [.55, .72], [.200, .190]), (y - .002) / .110) < .97) & ((no[:, 2] < -.35) & (z > .60))
# 2 the head with its hair out of the coat: the coat is red, what it wears under it and the hair are not
reg = (z > 1.33) & (z < 1.60) & (ax < .19)
neck = (ax < .055) & (y < -.012) & (y > -.075)
src = reg & ~red & ((z > 1.52) | ((y > .045) & (z > 1.455)) | ((z > 1.442) & neck) | (pale & (z > 1.44)))
sink = reg & ((red & ((z < 1.50) & (y < .12))) | (z < 1.345) | (neck & (z < 1.428)) | ((z < 1.42) & (y < .02)))
sink &= ~((y > .125))
capc = base * np.where(red[ed[:, 0]] != red[ed[:, 1]], .25, 1.0) * np.where((~red[ed]).all(1) & (y[ed].mean(1) > .0), 2.0, 1.0)
head = split(reg, src, sink, capc) | (z >= 1.60) | (~red & (z > 1.52))
# (what is left hanging alone after the cut goes to the side it hangs on)
for want, big_ in ((True, head), (False, ~head & ~legs)):
    r = np.nonzero(big_)[0]; ix = -np.ones(N, int); ix[r] = np.arange(len(r)); k = big_[ed].all(1)
    n_, l = cg.connected_components(sp.csr_matrix((np.ones(k.sum()), (ix[ed[k, 0]], ix[ed[k, 1]])), shape=(len(r), len(r))), False)
    c = np.bincount(l); print('head pieces' if want else 'coat pieces', np.sort(c)[::-1][:6]); small = c[l] < c.max(); head[r[small]] = not want
# 3 the hands out of the cuffs (they only bend on their own: rig.py)
reg = arm & (z < 1.03) & (z > .84)
hand = split(reg, reg & (z < .90), reg & ((red & (z > .94)) | (z > .995))) | (arm & (z <= .87))
skin = np.where(head, 1, np.where(hand, 2, 0))
hair = head & ~pale & (rgb.max(1) < 120)
np.savez(os.path.join(W, 'skin.npz'), co=co.astype(np.float32), no=no.astype(np.float32), skin=skin.astype(np.int8), red=red)
lab = np.where(legs[fv].sum(1) >= 2, 1, np.where(head[fv].sum(1) >= 2, 2, np.where(inner[fv].sum(1) >= 2, 3, 0))).astype(np.int32)
a = me.attributes.new('part', 'INT', 'FACE'); a.data.foreach_set('value', lab)
print('faces', np.bincount(lab))
o.name = 'Full'
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'cut.blend'))
for k, n in ((0, 'Coat'), (1, 'Legs'), (2, 'Head')):
    q = o.copy(); q.data = me.copy(); q.name = n; bpy.context.scene.collection.objects.link(q)
    bm = bmesh.new(); bm.from_mesh(q.data); l = bm.faces.layers.int['part']
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[l] != k], context='FACES'); bm.to_mesh(q.data); bm.free()
bpy.data.objects.remove(o)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'parts.blend'))
