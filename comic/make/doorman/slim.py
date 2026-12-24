"""The doorman, stage 2. The sculpture slimmed for a phone, its own roundness kept in the normals, and laid flat for his
pictures: the front of his face from straight ahead on one of its own, all the rest on the other.
usage: slim.py <work folder>"""
import bpy, bmesh, math, sys, os, numpy as np
from scipy.spatial import cKDTree
from body import *
W = sys.argv[1]
K = np.load(os.path.join(W, 'high.npz')); co, fc, no, lab, part = (K[k] for k in ('co', 'f', 'no', 'lab', 'part'))
MANY = {'head': 7400, 'hand': 3300, 'claw': 420, 'coat': 12600, 'legs': 3000, 'shoe': 640}
NAME = ['head', 'hand', 'claw', 'hand', 'claw', 'coat', 'legs', 'shoe', 'shoe']
bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
get = lambda c, a, n, t: (lambda x: (c.foreach_get(a, x), x)[1])(np.empty(len(c) * n, t)).reshape(-1, n)
objs = []
for i, name in enumerate(NAME):
    m = part == i; ix = np.cumsum(m) - 1; f = ix[fc[m[fc[:, 0]]]]; c = co[m]
    me = bpy.data.meshes.new(name); me.vertices.add(len(c)); me.vertices.foreach_set('co', c.ravel()); me.loops.add(len(f) * 3); me.loops.foreach_set('vertex_index', f.astype(np.int32).ravel()); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start', np.arange(len(f), dtype=np.int32) * 3); me.update(calc_edges=True)
    o = bpy.data.objects.new(name, me); s.collection.objects.link(o); x, y, z = c.T; L = lab[m]
    if name == 'head':
        h = (c - HEAD_TO) / HEAD_K + HEAD_FROM; hx, hy, hz = np.abs(h[:, 0]), h[:, 1], h[:, 2]
        keep = np.where((hy < -.085) & (hz < 1.70) & (hz > 1.50) & (hx < .07), .30, .03); keep = np.where((hz > 1.62) & (hz < 1.655) & (hx < .055) & (hy < -.10), .45, keep)
        keep = np.where((hz > 1.54) & (hz < 1.565) & (hx < .040) & (hy < -.10), .45, keep); keep = np.where((hx > .070) & (np.hypot((hy + .046) / .036, (hz - 1.634) / .046) < 1.2), .16, keep)
        keep = np.where(z < 1.98, 0, keep)
    elif name == 'coat': keep = np.where(L == INSIDE, 0, np.where((z > 1.55) & (y < .02) & (np.abs(x) < .30), .055, .02)); keep = np.where(L == BUTTON, .05, keep); keep = np.where((y < 0) & (np.abs(x - .222) < .085) & (np.abs(z - lift(1.65)) < .10), .30, keep)
    else: keep = np.full(len(c), .05)
    g = o.vertex_groups.new(name='slim')
    for w in np.unique(keep): g.add(np.nonzero(keep == w)[0].tolist(), float(1 - w), 'REPLACE')
    d = o.modifiers.new('d', 'DECIMATE'); d.ratio = MANY[name] / len(f); d.vertex_group = 'slim'; d.vertex_group_factor = .05
    bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='d'); o.vertex_groups.clear(); me = o.data
    if name == 'legs':  # what the coat always hides goes: all of his seat, and the outside and the back of his thighs
        bm = bmesh.new(); bm.from_mesh(me); gone = []
        for q in bm.faces:
            c_ = q.calc_center_median(); n_ = q.normal; s_ = 1 if c_.x > 0 else -1
            if c_.z > .70 or (c_.z > .50 and abs(c_.x) > .092 and n_.x * s_ > -.75) or (c_.z > .52 and n_.x * s_ > .0 and n_.y > -.80) or (c_.z > .66 and n_.y > .10 and abs(c_.x) > .10): gone.append(q)
        bmesh.ops.delete(bm, geom=gone, context='FACES'); bm.to_mesh(me); bm.free()
    # crumbs of the field, bad triangles
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.dissolve_degenerate(bm, dist=2e-4, edges=bm.edges[:]); bmesh.ops.triangulate(bm, faces=[q for q in bm.faces if len(q.verts) > 3])
    left = set(bm.verts); drop = []
    while left:
        st = [left.pop()]; isle = [st[0]]
        while st:
            for e in st.pop().link_edges:
                for v in e.verts:
                    if v in left: left.discard(v); st.append(v); isle.append(v)
        if len(isle) < 12: drop += isle
    bmesh.ops.delete(bm, geom=drop, context='VERTS'); bm.to_mesh(me); bm.free()
    v = get(me.vertices, 'co', 3, np.float32); own = get(me.vertices, 'normal', 3, np.float32); dd, j = cKDTree(c).query(v, 12); hn = no[m]
    wt = np.exp(-(dd / .0035) ** 2) + 1e-9; n = (hn[j] * wt[..., None]).sum(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; n = np.where(((n * own).sum(1) > .15)[:, None], n, own)
    a = me.attributes.new('vn', 'FLOAT_VECTOR', 'POINT'); a.data.foreach_set('vector', n.astype(np.float32).ravel())
    a = me.attributes.new('what', 'INT', 'POINT'); a.data.foreach_set('value', L[j[:, 0]].astype(np.int32))
    a = me.attributes.new('part', 'INT', 'POINT'); a.data.foreach_set('value', np.full(len(v), i, np.int32))
    print(name, i, len(me.polygons)); objs.append(o)
for o in bpy.context.view_layer.objects: o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = 'Body'; me = o.data; me.name = 'Body'
# ---- laid flat
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(74), island_margin=0, area_weight=.2, correct_aspect=False, scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
co = get(me.vertices, 'co', 3, np.float32); vn = get(me.attributes['vn'].data, 'vector', 3, np.float32); part = get(me.attributes['part'].data, 'value', 1, np.int32)[:, 0]; what = get(me.attributes['what'].data, 'value', 1, np.int32)[:, 0]
f = get(me.loops, 'vertex_index', 1, np.int32).reshape(-1, 3); uvl = me.uv_layers[0]; uv = get(uvl.data, 'uv', 2, np.float32).reshape(-1, 3, 2)
q = co[f]; area = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1) / 2; ua = np.abs((uv[:, 1, 0] - uv[:, 0, 0]) * (uv[:, 2, 1] - uv[:, 0, 1]) - (uv[:, 1, 1] - uv[:, 0, 1]) * (uv[:, 2, 0] - uv[:, 0, 0])) / 2
fn = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); fn /= np.linalg.norm(fn, axis=1)[:, None] + 1e-12
face = (part[f[:, 0]] == 0) & (np.abs(q[..., 0]).max(1) < FACE_X * .5 * .97) & (q[..., 2].min(1) > FACE_Z + .004) & (q[..., 2].max(1) < FACE_Z + FACE_X - .004) & (q[..., 1].max(1) < -.045) & (fn[:, 1] < -.30) & (vn[f][..., 1].max(1) < -.15)
k = area.sum() / ua.sum(); more = np.ones(len(f)) * math.sqrt(k)  # metres to a side, then who needs more of the picture
p0 = part[f[:, 0]]; w0 = what[f[:, 0]]
more *= np.where(p0 == 0, 1.75, np.where((p0 >= 1) & (p0 <= 4), 1.75, np.where(w0 == INSIDE, .30, np.where(p0 >= 6, .80, 1.0)))); more[(p0 == 5) & (w0 != INSIDE) & (q[..., 1].mean(1) < 0) & (q[..., 2].mean(1) > 1.5) & (np.abs(q[..., 0]).mean(1) < .28)] *= 1.15
# (an island goes as a whole)
import scipy.sparse as sp, scipy.sparse.csgraph as cg
key = np.round(uv.reshape(-1, 2) * 1e6).astype(np.int64); _, pt = np.unique(np.c_[f.ravel(), key], axis=0, return_inverse=True); pt = pt.reshape(-1, 3); n = pt.max() + 1
_, l = cg.connected_components(sp.coo_matrix((np.ones(len(f) * 2), (np.r_[pt[:, 0], pt[:, 1]], np.r_[pt[:, 1], pt[:, 2]])), shape=(n, n)), False); isle = l[pt[:, 0]]
cnt = np.bincount(isle); print('islands', len(cnt), 'of one or two', (cnt < 3).sum())
sc = (np.bincount(isle, more) / cnt)[isle]; uv = uv * sc[:, None, None]; uv[face] = 0
uvl.data.foreach_set('uv', uv.astype(np.float32).ravel())
for p, b in zip(me.polygons, face): p.select = bool(~b)
bpy.ops.object.mode_set(mode='EDIT'); bpy.context.scene.tool_settings.use_uv_select_sync = True
bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=.0022, shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT')
uvl = me.uv_layers[0]; uv = get(uvl.data, 'uv', 2, np.float32).reshape(-1, 3, 2); g = q[face]; uv[face] = np.stack([(g[..., 0] + FACE_X / 2) / FACE_X, (g[..., 2] - FACE_Z) / FACE_X], -1); uvl.data.foreach_set('uv', uv.ravel())
a = me.attributes.new('face', 'INT', 'FACE'); a.data.foreach_set('value', face.astype(np.int32)); print('face', face.sum(), 'uv', uv[~face].min(), uv[~face].max())
me.materials.append(bpy.data.materials.new('Body')); me.polygons.foreach_set('use_smooth', np.ones(len(f), bool)); me.normals_split_custom_set_from_vertices(vn.tolist())
print('TRIANGLES', len(f), 'points', len(co))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'slim.blend'))
