"""The vampire, stage 2. Coat and trousers slimmed for several of him on a phone, the trousers drawn up inside the coat,
one mesh. The coat gets a clean row of edges where a short jacket would end ("skirt": what hangs below it).
usage: vampire/slim.py <work folder> [triangles]"""
import bpy, bmesh, math, sys, os, numpy as np
from scipy.spatial import cKDTree
W = sys.argv[1]; TRIS = int(sys.argv[2]) if len(sys.argv) > 2 else 13500
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'parts.blend'))
INK = (.374, .9854)  # a black spot of the picture (paint.py puts it there)
CLOTH = (.6665, .5410)  # and one of plain trouser cloth
SHARE = {'Top': .855, 'Legs': .145}
HEM = .80  # where the short jacket ends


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
    hi_co.append(c); hi_no.append(vn)
    bm = bmesh.new(); bm.from_mesh(me)
    for l in loops(bm):  # crumbs and pinholes of the cut
        if len(l) < 40: close(bm, l, None)
    if n == 'Top':  # a loose bead on his temple goes back into the hair
        for v in bm.verts:
            d = math.dist(v.co, (-.0735, -.047, 1.740))
            if d < .016: v.co.x += .012 * max(0, 1 - d / .016)
    L = loops(bm); print(n, 'openings', [len(l) for l in L])
    for l in L: soft(bm, l)
    if n == 'Legs':
        r = bmesh.ops.extrude_edge_only(bm, edges=L[0]); new = [v for v in r['geom'] if isinstance(v, bmesh.types.BMVert)]
        for v in new:  # straight up, a little in: inside the coat
            t = min(1, max(0, (.99 - v.co.z) / .12)); v.co.x *= 1 - .10 * t; v.co.y = -.03 + (v.co.y + .03) * (1 - .12 * t); v.co.z = max(v.co.z + .02, .99)
        ink(bm, [f for f in r['geom'] if isinstance(f, bmesh.types.BMFace)], CLOTH)
    else:
        lay = bm.faces.layers.int.new('skirt')
        side = [f for f in bm.faces if (max(abs(v.co.x) for v in f.verts) < .315 or max(v.co.z for v in f.verts) < .74) and any(v.co.z < HEM + .01 for v in f.verts)]
        g = side + list({e for f in side for e in f.edges}) + list({v for f in side for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=g, dist=1e-5, plane_co=(0, 0, HEM), plane_no=(0, 0, 1))
        for f in bm.faces: f[lay] = int((max(abs(v.co.x) for v in f.verts) < .315 or max(v.co.z for v in f.verts) < .74) and max(v.co.z for v in f.verts) <= HEM + 2e-5)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
        print('skirt', sum(f[lay] for f in bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me); bm.free()
    # where triangles are kept: face, then hands and head; the seam under the hem stays as it is
    x, y, z = coords(me).T; ax = np.abs(x)
    keep = np.zeros(len(x))
    if n == 'Top':
        head = (z > 1.50) & (ax < .085) & (y < .03)
        keep = np.where(head, .05, keep); keep = np.where(head & (y < -.045) & (z < 1.70) & (ax < .07), .22, keep)
        hand = ax > np.interp(z, [.80, .99], [.36, .42]); hand &= z < .99
        keep = np.where(hand, .10, keep)
        keep = np.where((np.abs(z - HEM) < 2e-5) & (ax < .315), .6, keep)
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
    print(n, len(f), 'head', ((cz > 1.50) & (cx < .085)).sum() if n == 'Top' else 0, 'hands', ((cx > .38) & (cz < .99)).sum(), 'skirt', (np.array([q.value for q in me.attributes['skirt'].data]) > 0).sum() if n == 'Top' else 0)

for n, k in (('Top', 0), ('Legs', 1)):
    me = bpy.data.objects[n].data; a = me.attributes.get('part') or me.attributes.new('part', 'INT', 'FACE'); a.data.foreach_set('value', np.full(len(me.polygons), k, np.int32))
    p = me.attributes.new('low', 'FLOAT', 'POINT'); p.data.foreach_set('value', np.full(len(me.vertices), k, np.float32))
top, legs = bpy.data.objects['Top'], bpy.data.objects['Legs']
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
# the front of his face takes its colours from the closer picture (paint.py): second UV set's y = 1 there
face = me.attributes.new('face', 'INT', 'FACE'); uv = me.uv_layers.active.data; n_ = 0  # its square: paint.py
for p in me.polygons:
    q = [me.vertices[i].co for i in p.vertices]
    if low[p.vertices[0]] < .5 and all(abs(v.x) < .063 and 1.532 < v.z < 1.688 and v.y < -.050 for v in q) and all(N[i][1] < -.18 for i in p.vertices) and p.normal.y < -.25:
        face.data[p.index].value = 1; n_ += 1
        for l in p.loop_indices: v = me.vertices[me.loops[l].vertex_index].co; uv[l].uv = ((v.x + .088) / .176, (v.z - 1.515) / .176)
print('face', n_)
a = me.attributes.new('vn', 'FLOAT_VECTOR', 'POINT'); a.data.foreach_set('vector', N.astype(np.float32).ravel())
# loose bits, bad triangles
bm = bmesh.new(); bm.from_mesh(me); print([(len(l), [round(q, 3) for q in l[0].verts[0].co]) for l in loops(bm)]); print('open edges', sum(e.is_boundary for e in bm.edges), 'crowded', sum(len(e.link_faces) > 2 for e in bm.edges)); bm.free()
print('TRIANGLES', len(me.polygons), 'points', len(me.vertices), 'height', c[:, 2].min(), c[:, 2].max())
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'slim.blend'))
