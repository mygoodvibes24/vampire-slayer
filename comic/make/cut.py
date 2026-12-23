"""Stage 1. The full model -> in metres, facing -Y; jacket and trousers cut apart along the fold under the hem,
the drawn-on gun and the leather tab at his hip taken off.  usage: cut.py <full.glb> <work folder>"""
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
o.data.transform(Matrix.Scale(1.83 / (hi - lo), 4) @ Matrix.Rotation(-math.pi / 2, 4, 'Z') @ Matrix.Translation((0, 0, -lo)))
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


x, y, z = co.T
arm = np.abs(x) > np.interp(z, [.8, .95, 1.1, 1.2, 1.33, 1.45], [.29, .27, .235, .215, .20, .22])
torso = ~arm
# 1 the gun (his right side, -X)
mouth = lambda y_: np.interp(-y_, [-.03, .07], [.803, .838])
reg = torso & (x < -.15) & (z > .74) & (z < .92)
gun = split(reg, reg & (((x < -.205) & (z > mouth(y) + .014)) | ((y > .040) & (x < -.200) & (z > .838))), reg & ((z < .785) | (x > -.172) | (z > .905)))
# 2 the tab on his left, under the strap
reg = torso & (x > .10) & (y > -.09) & (y < .06) & (z > .99) & (z < 1.16)
tab = split(reg, reg & (x > np.interp(z, [1.03, 1.12], [.208, .200])) & (y > -.045) & (y < .02) & (z > 1.03) & (z < 1.10), reg & ((x < .178) | (z < 1.0) | (z > 1.15) | (y < -.07) | (y > .045)))
# 3 jacket and all above it from the trousers
reg = torso & (z > .90) & (z < 1.07)
up = split(reg, reg & ((z > 1.03) | ((x > -.080) & (x < -.022) & (y < -.05) & (z > .966))), reg & (z < .925))
# 4 head and neck out of the collar, the hands out of the cuffs (they only bend on their own: rig.py)
reg = (z > 1.46) & (z < 1.68) & (np.abs(x) < .16)
head = split(reg, reg & ((z > 1.64) | ((np.abs(x) < .05) & (y < -.02) & (y > -.065) & (z > 1.51) & (z < 1.55))), reg & ((z < 1.478) | ((np.abs(x) > .085) & (z < 1.6)) | ((y > .095) & (z < 1.60)))) | (z > 1.67)
reg = arm & (z < 1.08)
hand = split(reg, reg & (z < .955), reg & (z > 1.035)) | (arm & (z < .95))
np.savez(os.path.join(W, 'skin.npz'), co=co.astype(np.float32), no=no.astype(np.float32), skin=np.where(head, 1, np.where(hand, 2, 0)).astype(np.int8))
top = np.where(z > 1.05, True, up) | arm
fv = arr(me.loops, 'vertex_index', 1, np.int32).reshape(-1, 3)
F_top = top[fv].sum(1) >= 2; F_gun = gun[fv].sum(1) >= 2
F_tab = tab[fv].sum(1) >= 2
lab = np.where(F_gun | F_tab, 2, np.where(F_top, 0, 1)).astype(np.int32)
a = me.attributes.new('part', 'INT', 'FACE'); a.data.foreach_set('value', lab)
print('faces', np.bincount(lab))
o.name = 'Full'
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'cut.blend'))
for k, n in ((0, 'Top'), (1, 'Legs'), (2, 'Gun')):
    q = o.copy(); q.data = me.copy(); q.name = n; bpy.context.scene.collection.objects.link(q)
    bm = bmesh.new(); bm.from_mesh(q.data); l = bm.faces.layers.int['part']
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[l] != k], context='FACES'); bm.to_mesh(q.data); bm.free()
bpy.data.objects.remove(o)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'parts.blend'))
