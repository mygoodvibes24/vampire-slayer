"""Stage 2. The parts of cut.py slimmed for a phone, the legs turned over left for right (the holster comes to his
left thigh: the game draws the gun with the left hand while the right has the sword), the openings closed, one mesh.
usage: slim.py <work folder> [triangles]"""
import bpy, bmesh, sys, os, numpy as np
from scipy.spatial import cKDTree
W = sys.argv[1]; TRIS = int(sys.argv[2]) if len(sys.argv) > 2 else 27000
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'parts.blend'))
INK = (.908, 1 - .167)  # a black spot of the picture
LEATHER = (.5117, .5664)  # and one of plain dark leather
SHARE = {'Top': .74, 'Legs': .26}


def coords(me):
    a = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', a); return a.reshape(-1, 3)


def loops(bm):
    e = {x for x in bm.edges if x.is_boundary}; out = []
    while e:
        a = e.pop(); l = [a]; st = list(a.verts); seen = set(st)
        while st:
            v = st.pop()
            for q in v.link_edges:
                if q in e: e.discard(q); l.append(q); [st.append(u) for u in q.verts if u not in seen]; seen |= set(q.verts)
        out.append(l)
    return sorted(out, key=len, reverse=True)


def ink(bm, faces, spot=None):
    uv = bm.loops.layers.uv.active
    for f in faces:
        f.smooth = True
        for l in f.loops: l[uv].uv = spot or INK


def only(o):
    for x in bpy.context.view_layer.objects: x.select_set(x == o)
    bpy.context.view_layer.objects.active = o


def close(bm, l, spot, sink=(0, 0, 0)):
    """an opening shut with a fan, which also takes edges that cross"""
    vs = {v for e in l for v in e.verts}; c = bm.verts.new(np.mean([v.co[:] for v in vs], 0) + np.array(sink)); out = []
    for e in l:
        a, b = e.verts; q = next(x for x in e.link_loops)  # against the neighbour's way round
        if q.vert is a: a, b = b, a
        out.append(bm.faces.new((a, b, c)))
    ink(bm, out, spot)


def soft(bm, l, times=12):
    """a cut's edge drawn smooth"""
    nb = {}
    for e in l:
        a, b = e.verts; nb.setdefault(a, []).append(b); nb.setdefault(b, []).append(a)
    for _ in range(times):
        new = {v: v.co * .4 + (n[0].co + n[1].co) * .3 for v, n in nb.items() if len(n) == 2}
        for v, c in new.items(): v.co = c


hi_co = []; hi_no = []
for n in ('Top', 'Legs'):
    o = bpy.data.objects[n]; only(o); me = o.data
    c = coords(me); vn = np.empty(len(c) * 3); me.vertices.foreach_get('normal', vn); vn = vn.reshape(-1, 3)
    if n == 'Legs': c = c * [-1, 1, 1]; vn = vn * [-1, 1, 1]
    hi_co.append(c); hi_no.append(vn); c0 = coords(me)
    # crumbs and pinholes of the cut away first
    bm = bmesh.new(); bm.from_mesh(me)
    for l in loops(bm):
        if len(l) < 40: close(bm, l, None)
    if n == 'Top':  # the two places where the tab sat
        for l in loops(bm)[1:]:
            soft(bm, l); close(bm, l, LEATHER)
    bm.to_mesh(me); bm.free()
    bm = bmesh.new(); bm.from_mesh(me); L = loops(bm); print(n, 'openings', [len(l) for l in L])
    for l in L: soft(bm, l)
    if n == 'Legs':  # drawn up inside the jacket; the holster's mouth is only shut
        for v in bm.verts: v.co.x = -v.co.x
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    r = bmesh.ops.extrude_edge_only(bm, edges=L[0]); new = [v for v in r['geom'] if isinstance(v, bmesh.types.BMVert)]
    mid = np.mean([v.co[:] for v in new], 0)
    for v in new:
        if n == 'Legs': v.co.x = mid[0] + (v.co.x - mid[0]) * .90; v.co.y = mid[1] + (v.co.y - mid[1]) * .86; v.co.z = max(v.co.z + .045, 1.02)
        else: v.co.z += .05
    ink(bm, [f for f in r['geom'] if isinstance(f, bmesh.types.BMFace)])
    for l in loops(bm):
        side = n == 'Top' and l[0].verts[0].co.x > .15 and l[0].verts[0].co.z > .99 and len(l) < 250
        close(bm, l, LEATHER if side else INK, (0, 0, -.02) if n == 'Legs' and l[0].verts[0].co.z < .95 else (0, 0, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me); bm.free()
    # where triangles are kept: face, then hands and head; the seam under the hem stays as it is
    x, y, z = coords(me).T; ax = np.abs(x)
    keep = np.zeros(len(x))
    if n == 'Top':
        head = z > 1.53
        keep = np.where(head, .03, keep); keep = np.where(head & (y < -.02) & (z < 1.745) & (ax < .075), .17, keep)
        hand = ax > np.interp(z, [.83, 1.02], [.36, .44]); hand &= z < 1.0
        keep = np.where(hand, .10, keep)
    else:
        keep = np.where(z < .15, .03, keep)
    g = o.vertex_groups.new(name='slim')
    for w in np.unique(keep): g.add(np.nonzero(keep == w)[0].tolist(), float(1 - w), 'REPLACE')
    t = sum(len(p.vertices) - 2 for p in me.polygons)
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = TRIS * SHARE[n] / t; m.vertex_group = 'slim'; m.vertex_group_factor = .05
    bpy.ops.object.modifier_apply(modifier='d')
    o.vertex_groups.clear(); me = o.data
    x, y, z = coords(me).T
    f = np.array([p.vertices[:3] for p in me.polygons]); cz = z[f].mean(1); cx = np.abs(x[f]).mean(1)
    print(n, len(f), 'head', (cz > 1.53).sum() if n == 'Top' else 0, 'hands', ((cx > .38) & (cz < 1.0)).sum())

for n, k in (('Top', 0), ('Legs', 1)):
    me = bpy.data.objects[n].data; a = me.attributes.get('part') or me.attributes.new('part', 'INT', 'FACE'); a.data.foreach_set('value', np.full(len(me.polygons), k, np.int32))
    p = me.attributes.new('low', 'FLOAT', 'POINT'); p.data.foreach_set('value', np.full(len(me.vertices), k, np.float32))
top, legs = bpy.data.objects['Top'], bpy.data.objects['Legs']
bpy.data.objects.remove(bpy.data.objects['Gun'])
nt = len(top.data.vertices)
only(top); legs.select_set(True); bpy.ops.object.join(); o = top; o.name = 'Body'; me = o.data; me.name = 'Body'
bpy.ops.object.shade_smooth()
# the full model's own roundness, one direction a point so that the ink line round him stays closed
c = coords(me); low = np.empty(len(c), np.float32); me.attributes['low'].data.foreach_get('value', low)
own = np.empty(len(c) * 3); me.vertices.foreach_get('normal', own); own = own.reshape(-1, 3); N = own.copy()
for k in (0, 1):
    i = np.nonzero(low == k)[0]; d, j = cKDTree(hi_co[k]).query(c[i], 24)
    w = np.exp(-(d / .0022) ** 2) + 1e-9; n = (hi_no[k][j] * w[..., None]).sum(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
    ok = (d[:, 0] < .004) & ((n * own[i]).sum(1) > .2); N[i[ok]] = n[ok]
    print('normals', k, len(i), 'own kept', (~ok).sum())
me.normals_split_custom_set_from_vertices(N.tolist())
a = me.attributes.new('vn', 'FLOAT_VECTOR', 'POINT'); a.data.foreach_set('vector', N.astype(np.float32).ravel())
# loose bits, bad triangles
bm = bmesh.new(); bm.from_mesh(me); print([(len(l), [round(q, 3) for q in l[0].verts[0].co]) for l in loops(bm)]); print('open edges', sum(e.is_boundary for e in bm.edges), 'crowded', sum(len(e.link_faces) > 2 for e in bm.edges)); bm.free()
print('TRIANGLES', len(me.polygons), 'points', len(me.vertices), 'height', c[:, 2].min(), c[:, 2].max())
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'slim.blend'))
