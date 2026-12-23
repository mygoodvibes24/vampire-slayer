"""The vampire, stage 1. The full model -> in metres, facing -Y; the long coat and the trousers cut apart along the
folds where they had grown together.  usage: vampire/cut.py <full.glb> <work folder>"""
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
o.data.transform(Matrix.Scale(1.78 / (hi - lo), 4) @ Matrix.Rotation(-math.pi / 2, 4, 'Z') @ Matrix.Translation((0, 0, -lo)))
m = o.modifiers.new('w', 'WELD'); m.merge_threshold = 1e-5; bpy.ops.object.modifier_apply(modifier='w')
if o.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.ops.object.shade_smooth()
im = next(i for i in bpy.data.images if i.size[0] > 0)
im.filepath_raw = os.path.join(W, 'src.png'); im.file_format = 'PNG'; im.save()
me = o.data; N = len(me.vertices)


def arr(c, a, n, t=np.float64):
    x = np.empty(len(c) * n, t); c.foreach_get(a, x); return x.reshape(-1, n) if n > 1 else x


co = arr(me.vertices, 'co', 3); no = arr(me.vertices, 'normal', 3); ed = arr(me.edges, 'vertices', 2, np.int32)
d = co[ed[:, 1]] - co[ed[:, 0]]; ln = np.linalg.norm(d, axis=1) + 1e-9
bend = ((no[ed[:, 1]] - no[ed[:, 0]]) * d).sum(1) / ln / ln  # below 0: a fold
cap = ln / (1 + (np.maximum(-bend, 0) / 50) ** 2)


def split(region, src, sink):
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
arm = ax > np.interp(z, [.80, .95, 1.05, 1.12, 1.20, 1.28, 1.40], [.31, .30, .25, .21, .187, .195, .215])
arm &= (z < 1.45) & (z > .74)  # (below that it is the corner of the coat)
torso = ~arm
# 1 the trousers from the coat round them and the waistcoat over them
low = torso & (z < .67); ix = -np.ones(N, int); r = np.nonzero(low)[0]; ix[r] = np.arange(len(r)); k = low[ed].all(1)
_, l = cg.connected_components(sp.csr_matrix((np.ones(k.sum()), (ix[ed[k, 0]], ix[ed[k, 1]])), shape=(len(r), len(r))), False)
feet = np.unique(l[z[r] < .02]); leg = np.zeros(N, bool); leg[r[np.isin(l, feet)]] = True
print('legs below the knee', leg.sum(), 'pieces', len(feet))
reg = torso & (z > .60) & (z < 1.06)
legs = split(reg, reg & ((leg & (z < .665)) | ((ax < .055) & (y < -.10) & (z > .80) & (z < .905))),
             reg & ((~leg & (z < .665)) | (z > 1.0) | (y > .075) | (ax > .19))) | leg
up = ~legs
# 2 the head and neck out of the collar, the hands out of the cuffs (they only bend on their own: rig.py)
reg = (z > 1.44) & (z < 1.66) & (ax < .17)
head = split(reg, reg & ((z > 1.64) | ((ax < .03) & (y > -.105) & (y < -.05) & (z > 1.50) & (z < 1.54))),
             reg & ((z < 1.455) | ((ax > .075) & (z < 1.60) & (y > -.10)) | ((y > .035) & (z < 1.63)))) | (z > 1.655)
reg = arm & (z < 1.06)
hand = split(reg, reg & (z < .925), reg & (z > .995)) | (arm & (z < .92))
bead = (x < -.055) & (z > 1.70) & (z < 1.75) & (y < -.02)
np.savez(os.path.join(W, 'skin.npz'), co=co.astype(np.float32), no=no.astype(np.float32), skin=np.where(head, 1, np.where(hand, 2, 0)).astype(np.int8))
fv = arr(me.loops, 'vertex_index', 1, np.int32).reshape(-1, 3)
lab = np.where(up[fv].sum(1) >= 2, 0, 1).astype(np.int32)
a = me.attributes.new('part', 'INT', 'FACE'); a.data.foreach_set('value', lab)
print('faces', np.bincount(lab))
o.name = 'Full'
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'cut.blend'))
for k, n in ((0, 'Top'), (1, 'Legs')):
    q = o.copy(); q.data = me.copy(); q.name = n; bpy.context.scene.collection.objects.link(q)
    bm = bmesh.new(); bm.from_mesh(q.data); l = bm.faces.layers.int['part']
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[l] != k], context='FACES'); bm.to_mesh(q.data); bm.free()
bpy.data.objects.remove(o)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'parts.blend'))
