"""The woman in red, stage 2. Coat, legs and head slimmed for several of her on a phone, the legs drawn up inside the
coat, the back of the collar (which the hair had hidden) made new, one mesh. And where every point of her hair goes when
she wears it up, with the knot it goes into.  usage: woman/slim.py <work folder> [triangles]"""
import bpy, bmesh, math, sys, os, numpy as np
from scipy.spatial import cKDTree
W = sys.argv[1]; TRIS = int(sys.argv[2]) if len(sys.argv) > 2 else 14000
bpy.ops.wm.open_mainfile(filepath=os.path.join(W, 'parts.blend'))
# empty squares of the picture that paint.py fills: (middle, half) in UV
SPOT = {'collar': (.57910, .31299, .030), 'hair': (.16260, .35742, .030), 'cloth': (.26270, .70117, .026)}
SHARE = {'Coat': .43, 'Legs': .14, 'Head': .43}
NAMES = ('Coat', 'Legs', 'Head')


def coords(me, k='co'):
    a = np.empty(len(me.vertices) * 3); me.vertices.foreach_get(k, a); return a.reshape(-1, 3)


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


def spot(bm, faces, n, at=(0, 0)):
    uv = bm.loops.layers.uv.active; u, v, h = SPOT[n]
    for f in faces:
        f.smooth = True
        for l in f.loops: l[uv].uv = (u + at[0] * h, v + at[1] * h)


def only(o):
    for x in bpy.context.view_layer.objects: x.select_set(x == o)
    bpy.context.view_layer.objects.active = o


def close(bm, l):
    vs = {v for e in l for v in e.verts}; c = bm.verts.new(np.mean([v.co[:] for v in vs], 0)); uv = bm.loops.layers.uv.active; out = []
    for e in l:
        a, b = e.verts; q = e.link_loops[0]
        if q.vert is a: a, b = b, a
        f = bm.faces.new((a, b, c)); f.smooth = True
        for k in f.loops: k[uv].uv = q[uv].uv


def soft(l, times=12):
    """a cut's edge drawn smooth"""
    nb = {}
    for e in l:
        a, b = e.verts; nb.setdefault(a, []).append(b); nb.setdefault(b, []).append(a)
    for _ in range(times):
        new = {v: v.co * .4 + (n[0].co + n[1].co) * .3 for v, n in nb.items() if len(n) == 2}
        for v, c in new.items(): v.co = c


hi_co, hi_no = [], []
for n in NAMES:
    o = bpy.data.objects[n]; only(o); me = o.data
    hi_co.append(coords(me)); hi_no.append(coords(me, 'normal'))
    bm = bmesh.new(); bm.from_mesh(me)
    for l in loops(bm):  # pinholes of the cut
        if len(l) < 40: close(bm, l)
    L = loops(bm); print(n, 'openings', [len(l) for l in L])
    for l in L: soft(l, 40 if n != 'Head' else 12)
    if n == 'Head':  # her throat goes down into the collar of the coat, so that nothing gapes
        for v in {v for e in L[0] for v in e.verts}:
            if v.co.y < -.004 and abs(v.co.x) < .062: v.co = (v.co.x * .95, v.co.y * .93, v.co.z - .020)
    if n == 'Legs':
        for l in L[:2]:
            mid = np.mean([v.co[:] for e in l for v in e.verts], 0); new = l
            for up, k in ((.09, .97), (.20, .86)):  # straight up, a little in: inside the coat
                r = bmesh.ops.extrude_edge_only(bm, edges=new); vs = [v for v in r['geom'] if isinstance(v, bmesh.types.BMVert)]; new = [e for e in r['geom'] if isinstance(e, bmesh.types.BMEdge)]
                for v in vs: v.co = (mid[0] + (v.co.x - mid[0]) * k, mid[1] - .004 + (v.co.y - mid[1]) * k, mid[2] + up)
                spot(bm, [f for f in r['geom'] if isinstance(f, bmesh.types.BMFace)], 'cloth')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]) if n == 'Legs' else None
    bm.to_mesh(me); bm.free()
    # where triangles are kept: face first, then hands and boots
    x, y, z = coords(me).T; ax = np.abs(x); keep = np.zeros(len(x))
    if n == 'Head':
        keep = np.where((ax < .062) & (y < -.045) & (z < 1.61) & (z > 1.44), .16, keep); keep = np.where((ax < .050) & (y < -.085) & (z < 1.56) & (z > 1.47), .26, keep)
    elif n == 'Coat':
        hand = ax > np.interp(z, [.74, .97], [.33, .37]); hand &= z < .955
        keep = np.where(hand, .20, keep); keep = np.where((z > 1.36) & ~hand, .03, keep)
        keep = np.where((z < .84) & (z > .5) & (ax < .05) & (y < 0) & ~hand, .02, keep)
    else:
        keep = np.where(z < .12, .03, keep)
    g = o.vertex_groups.new(name='slim')
    for w in np.unique(keep): g.add(np.nonzero(keep == w)[0].tolist(), float(1 - w), 'REPLACE')
    t = sum(len(p.vertices) - 2 for p in me.polygons)
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = TRIS * SHARE[n] / t; m.vertex_group = 'slim'; m.vertex_group_factor = .05
    bpy.ops.object.modifier_apply(modifier='d'); o.vertex_groups.clear()
    o.modifiers.new('t', 'TRIANGULATE'); bpy.ops.object.modifier_apply(modifier='t')
    x, y, z = coords(o.data).T; f = np.array([p.vertices[:3] for p in o.data.polygons]); cz = z[f].mean(1); cx = np.abs(x[f]).mean(1); cy = y[f].mean(1)
    print(n, len(f), 'face', ((cx < .062) & (cy < -.045) & (cz < 1.61)).sum() if n == 'Head' else 0, 'hands', ((cx > .34) & (cz < .95)).sum() if n == 'Coat' else 0)

# the back of the collar: a standing band from one side round to the other, under her hair
bm = bmesh.new(); bm.from_mesh(bpy.data.objects['Coat'].data); uv = bm.loops.layers.uv.active; u0, v0, h = SPOT['collar']; row = []
for i in range(11):
    t = math.radians(-84 + 16.8 * i); s, c = math.sin(t), math.cos(t); r = []
    for k, (out, zz) in enumerate(((.012, 1.405 - .045 * c), (.003, 1.430 + .002 * c), (.000, 1.462 + .006 * c), (-.004, 1.464 + .006 * c), (-.006, 1.430))):
        r.append((bm.verts.new(((.094 + out) * s, .018 + (.066 + out) * c, zz)), (u0 + (i / 5 - 1) * h * .9, v0 + (k / 2 - 1) * h * .9)))
    row.append(r)
for a, b in zip(row, row[1:]):
    for k in range(4):
        q = [a[k], a[k + 1], b[k + 1], b[k]]
        for t in ((0, 1, 2), (0, 2, 3)):
            f = bm.faces.new([q[j][0] for j in t]); f.smooth = True
            for l, j in zip(f.loops, t): l[uv].uv = q[j][1]
band = [f for f in bm.faces if any(v is r[1][0] for r in row for v in f.verts)]
f = band[0]; f.normal_update(); c = f.calc_center_median()
if (c.x * f.normal.x + (c.y - .018) * f.normal.y) < 0:
    new = {v for r in row for v, _ in r}; bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if all(v in new for v in f.verts)])
bm.to_mesh(bpy.data.objects['Coat'].data); bm.free()

for k, n in enumerate(NAMES):
    me = bpy.data.objects[n].data
    p = me.attributes.new('piece', 'FLOAT', 'POINT'); p.data.foreach_set('value', np.full(len(me.vertices), k, np.float32))
top = bpy.data.objects['Coat']; only(top); [bpy.data.objects[n].select_set(True) for n in NAMES]; bpy.ops.object.join(); o = top; o.name = 'Body'; me = o.data; me.name = 'Body'
bpy.ops.object.shade_smooth()
c = coords(me); piece = np.empty(len(c), np.float32); me.attributes['piece'].data.foreach_get('value', piece); piece = piece.round().astype(int)
own = coords(me, 'normal'); N = own.copy()  # the full model's own roundness, one direction a point: the ink line stays closed
for k in range(3):
    i = np.nonzero(piece == k)[0]; d, j = cKDTree(hi_co[k]).query(c[i], 24)
    w = np.exp(-(d / .0022) ** 2) + 1e-9; n = (hi_no[k][j] * w[..., None]).sum(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
    ok = (d[:, 0] < .004) & ((n * own[i]).sum(1) > .2); N[i[ok]] = n[ok]
    print('normals', NAMES[k], len(i), 'own kept', (~ok).sum())
me.normals_split_custom_set_from_vertices(N.tolist())
# the front of her face takes its colours from the closer picture (paint.py); not the lock that falls before it: her face
# is the same left and right, so a point well before its mirror image is hair
H = hi_co[2]; q = H[(H[:, 0] > -.004) & (H[:, 1] < -.03)]; T = cKDTree(q[:, [0, 2]])
def lock(p): d, j = T.query(np.stack([np.abs(p[:, 0]), p[:, 2]], 1), 12); return (p[:, 0] < -.018) & (p[:, 2] > 1.528) & (p[:, 1] < q[j, 1].min(1) - .0065)
lk = lock(c) & (piece == 2); np.save(os.path.join(W, 'lock.npy'), lock(H)); print('lock', lk.sum())
face = me.attributes.new('face', 'INT', 'FACE'); uv = me.uv_layers.active.data; n_ = 0  # its square: paint.py
X0, Z0, SIZE = -.080, 1.450, .160
for p in me.polygons:
    v = [me.vertices[i].co for i in p.vertices]
    if all(piece[i] == 2 and not lk[i] and N[i][1] < -.16 for i in p.vertices) and all(abs(a.x) < .060 and 1.468 < a.z < 1.598 and a.y < -.058 for a in v) and p.normal.y < -.22:
        face.data[p.index].value = 1; n_ += 1
        for l in p.loop_indices: a = me.vertices[me.loops[l].vertex_index].co; uv[l].uv = ((a.x - X0) / SIZE, (a.z - Z0) / SIZE)
print('face', n_)
a = me.attributes.new('vn', 'FLOAT_VECTOR', 'POINT'); a.data.foreach_set('vector', N.astype(np.float32).ravel())
# ---- her hair up: every point that is hair and hangs is drawn in to the skull, and below it to the nape
im = bpy.data.images.load(os.path.join(W, 'src.png')); S = im.size[0]; pic = np.empty(S * S * 4, np.float32); im.pixels.foreach_get(pic); pic = pic.reshape(S, S, 4)[:, :, :3]
dark = np.ones(len(c), bool); li = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', li); u = np.empty(len(li) * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', u); u = u.reshape(-1, 2)
fc = np.repeat(np.array([q.value for q in face.data]), 3); g = np.nonzero(fc == 0)[0]
col = np.zeros(len(c)); col[li[g]] = pic[np.clip((u[g, 1] * S).astype(int), 0, S - 1), np.clip((u[g, 0] * S).astype(int), 0, S - 1)].min(1); dark = col < .42; dark[li[fc == 1]] = False
x, y, z = c.T
hair = (piece == 2) & dark & ~lk & ((z > 1.605) | (y > -.050) | (np.abs(x) > .064))
z2 = np.where(z < 1.475, 1.475 - (1.475 - z) * .45, z)
rx = np.interp(z2, [1.40, 1.455, 1.50, 1.535, 1.57, 1.60, 1.63, 1.655, 1.672, 1.69], [.054, .055, .062, .073, .0795, .079, .070, .055, .036, .015])
ry = np.interp(z2, [1.40, 1.455, 1.50, 1.535, 1.57, 1.60, 1.63, 1.655, 1.672, 1.69], [.046, .050, .066, .083, .092, .094, .084, .066, .044, .018])
yc = np.interp(z2, [1.40, 1.46, 1.52, 1.60], [.012, .008, .002, -.004])
r = np.hypot(x / rx, (y - yc) / ry); stray = (piece == 2) & ~lk & (r > 1.2) & (y > -.035); hair |= stray  # (the bright tips of single strands)
r1 = np.where(r > 1, 1 + np.minimum(r - 1, .6) * .16, r)
up = c.copy(); s = np.where(hair, r1 / np.maximum(r, 1e-6), 1.0); up[:, 0] = x * s; up[:, 1] = np.where(hair, yc + (y - yc) * s, y); up[:, 2] = np.where(hair, z2, z)
print('hair', hair.sum(), 'drawn in at most', (np.linalg.norm(up - c, axis=1)).max())
q = me.copy(); q.vertices.foreach_set('co', up.astype(np.float32).ravel()); q.update()
if q.has_custom_normals:
    t = bpy.data.objects.new('t', q); bpy.context.scene.collection.objects.link(t); only(t); bpy.ops.mesh.customdata_custom_splitnormals_clear(); q.update(); un = coords(q, 'normal'); bpy.data.objects.remove(t)
else: un = coords(q, 'normal')
moved = np.linalg.norm(up - c, axis=1) > 1e-4; un = np.where(moved[:, None], un, N)
for n, d in (('up_co', up), ('up_vn', un)):
    a = me.attributes.new(n, 'FLOAT_VECTOR', 'POINT'); a.data.foreach_set('vector', d.astype(np.float32).ravel())
a = me.attributes.new('hair', 'FLOAT', 'POINT'); a.data.foreach_set('value', ((piece == 2) & (dark | stray) & ~lk).astype(np.float32))
# the knot: a coil lying on the back of her head
bm = bmesh.new(); uv = bm.loops.layers.uv.new(me.uv_layers.active.name); u0, v0, h = SPOT['hair']; R, r0, NA, NB = .026, .0245, 14, 9; rows = []
for i in range(NA + 1):
    a = math.tau * i / NA; k = 1 + .10 * math.sin(a * 2 + .6); rr = []
    for j in range(NB + 1):
        b = math.tau * j / NB; q = R + r0 * k * math.cos(b)
        rr.append((q * math.cos(a), r0 * 1.02 * k * math.sin(b), q * math.sin(a)))
    rows.append(rr)
vs = [[bm.verts.new(rows[i][j]) for j in range(NB)] for i in range(NA)]
for i in range(NA):
    for j in range(NB):
        v = [vs[i][j], vs[(i + 1) % NA][j], vs[(i + 1) % NA][(j + 1) % NB], vs[i][(j + 1) % NB]]; w = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
        for t in ((0, 1, 2), (0, 2, 3)):
            f = bm.faces.new([v[t_] for t_ in t]); f.smooth = True
            for l, t_ in zip(f.loops, t): l[uv].uv = (u0 + (w[t_][0] / NA * 2 - 1) * h * .9, v0 + ((w[t_][1] / NB + w[t_][0] / NA) % 2 - 1) * h * .9)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
from mathutils import Matrix
bm.transform(Matrix.Translation((0, .098, 1.600)) @ Matrix.Rotation(math.radians(20), 4, 'X') @ Matrix.Diagonal((1.05, .95, 1.0, 1)))
k = bpy.data.meshes.new('Knot'); bm.to_mesh(k); bm.free(); k.materials.append(me.materials[0]); bpy.context.scene.collection.objects.link(bpy.data.objects.new('Knot', k))
bm = bmesh.new(); bm.from_mesh(me); print('open edges', sum(e.is_boundary for e in bm.edges), 'crowded', sum(len(e.link_faces) > 2 for e in bm.edges)); bm.free()
print('TRIANGLES', len(me.polygons), 'points', len(me.vertices), 'knot', len(k.polygons), 'height', c[:, 2].min(), c[:, 2].max())
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(W, 'slim.blend'))
