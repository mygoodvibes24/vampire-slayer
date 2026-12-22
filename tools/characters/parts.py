"""Stage 4: every piece of the game mesh, thin, weighted and cut open for its texture, with its fine version beside it.
Objects: P_<part> (game mesh) and H_<part> (what its texture is taken from)."""
import json
from common import *
from cut import *
import rig, look
from hair import *

load("folds.blend")
sc = bpy.context.scene


def bring(file, *names):
    with bpy.data.libraries.load(os.path.join(OUT, file)) as (src, dst):
        dst.objects = list(names)
    for o in dst.objects:
        sc.collection.objects.link(o)
    return dst.objects


base = bring("body.blend", "Base")[0]
with bpy.data.libraries.load(os.path.join(OUT, "body.blend")) as (s_, d_):
    d_.scenes = [s_.scenes[0]]
J = {k: np.array(x) for k, x in json.loads(d_.scenes[0]["joints"]).items()}
sc["joints"] = d_.scenes[0]["joints"]
shapes = {}
kb = base.data.shape_keys.key_blocks
B0 = np.empty(len(base.data.vertices) * 3, np.float32); kb[0].data.foreach_get("co", B0); B0 = B0.reshape(-1, 3).astype(float)
for k in list(kb)[1:]:
    c = np.empty_like(B0, np.float32).ravel(); k.data.foreach_get("co", c)
    shapes[k.name] = c.reshape(-1, 3) - B0
base.shape_key_clear()
set_coords(base.data, B0)
NAMES = list(rig.bones(J))
BW = rig.base_weights(base, NAMES)
grp = {}
gname = {g.index: g.name for g in base.vertex_groups}
for v in base.data.vertices:
    for g in v.groups:
        grp.setdefault(gname[g.group], []).append(v.index)
FACES = polys(base.data)
mh = np.empty(len(base.data.loops) * 2, np.float32)
base.data.uv_layers[0].data.foreach_get("uv", mh)
mh = mh.reshape(-1, 2)
FUV = []
for p in base.data.polygons:
    FUV.append(mh[p.loop_start:p.loop_start + p.loop_total])
isbody = np.zeros(len(B0), bool); isbody[grp["body"]] = True
BODYF = [i for i, f in enumerate(FACES) if all(isbody[j] for j in f)]
skin = Surface(B0[:13380], [FACES[i] for i in BODYF])
arm = rig.armature(J)
done = {}


def take(idx, extra=()):
    """Some of the base mesh's faces as a new mesh: v, f, uv, old index of each vertex."""
    fs = [FACES[i] for i in idx]
    uv = np.concatenate([FUV[i] for i in idx])
    used = np.unique(np.concatenate([np.array(f) for f in fs]))
    m = np.full(len(B0), -1); m[used] = np.arange(len(used))
    return B0[used].copy(), [tuple(int(m[j]) for j in f) for f in fs], uv, used


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def thin(ob, target, keep=None):
    """Fewer triangles; keep: per vertex 0..1, how much a place resists."""
    n = tris(ob)
    only(ob)
    if target < n:
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio = target / n
        m.use_collapse_triangulate = True
        if keep is not None:
            g = ob.vertex_groups.new(name="_keep")
            for i, x in enumerate(keep):
                g.add([i], float(np.clip(1 - x, 0.0, 1)), "REPLACE")
            m.vertex_group = "_keep"
            m.vertex_group_factor = 6.0
        bpy.ops.object.modifier_move_to_index(modifier="d", index=0)
        bpy.ops.object.modifier_apply(modifier="d")
        if keep is not None:
            ob.vertex_groups.remove(ob.vertex_groups["_keep"])


def weights_from_body(v, f=None, soft=0):
    W = np.array([skin.interp(p, BW[:13380]) for p in v])
    if soft and f:
        W = smooth(W, edge_list(f), 0.5, soft)
    return W


def finish(name, ob, W, mat, target=None, keep=None, high=None):
    ob.name = "P_" + name
    rig.bind(ob, rig.limit(np.maximum(W, 0)), NAMES, arm)
    if target:
        thin(ob, target, keep)
    ob["mat"] = mat
    if high:
        high.name = "H_" + name
    done[name] = tris(ob)
    return ob


def panels_uv(ob, panel, angle=None):
    """Seams wherever two faces belong to different panels (or an angle jumps); then unwrapped."""
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
    for e in bm.edges:
        l = [f.index for f in e.link_faces]
        e.seam = bool(len(l) < 2 or panel[l[0]] != panel[l[1]] or (angle is not None and abs(angle[l[0]] - angle[l[1]]) > math.pi))
    bm.to_mesh(ob.data); bm.free()
    if not ob.data.uv_layers:
        ob.data.uv_layers.new(name="UVMap")
    only(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.002)
    bpy.ops.object.mode_set(mode="OBJECT")


def centres(ob):
    v = coords(ob.data)
    return np.array([v[list(p.vertices)].mean(0) for p in ob.data.polygons])


# ================================================================ the jacket
jl, jh = bpy.data.objects["JacketLow"], bpy.data.objects["JacketHigh"]
v, f = coords(jl.data), polys(jl.data)
bv, be = border(f)
hm = np.zeros(len(v), bool); hm[bv] = True
hm &= (v[:, 2] < 1.075) & (np.abs(v[:, 0]) < 0.24)
v[hm] = smooth(v, be, 0.5, 14)[hm]  # the band's edge runs clean round him
v[hm, 2] = smooth(v, be, 0.5, 60)[hm, 2]
n = vnormals(v, f)
W = weights_from_body(v, f, 4)
# leather does not follow the neck, and only half follows the thighs
for a, b, k in (("neck", "Spine", 0.9), ("LeftUpLeg", "Hips", 0.55), ("RightUpLeg", "Hips", 0.55)):
    i, j = NAMES.index(a), NAMES.index(b)
    W[:, j] += W[:, i] * k; W[:, i] *= 1 - k
bv, be = border(f)
# thickness: the edge turns in, and a facing runs behind it
nb = {int(i): [] for i in bv}
for a, b in be:
    nb[int(a)].append(int(b)); nb[int(b)].append(int(a))
inner = {int(i): np.zeros(3) for i in bv}
for fc in f:
    c = v[list(fc)].mean(0)
    for i in fc:
        if i in inner:
            inner[i] += c - v[i]
vv, WW = list(v), list(W)
r1, r2 = {}, {}
for i in bv:
    i = int(i)
    tn = v[nb[i][0]] - v[nb[i][-1]]
    d = inner[i] - n[i] * (inner[i] @ n[i]); tn = tn / (np.linalg.norm(tn) + 1e-9)
    d = d - tn * (d @ tn); d /= np.linalg.norm(d) + 1e-9
    r1[i] = len(vv); vv.append(v[i] - n[i] * 0.0050 + d * 0.0005); WW.append(W[i])
    r2[i] = len(vv); vv.append(v[i] - n[i] * 0.0085 + d * 0.030); WW.append(W[i])
ff = list(f)
order = {}
for fc in f:
    for a, b in zip(fc, fc[1:] + fc[:1]):
        order[(a, b)] = 1
for a, b in be:
    a, b = int(a), int(b)
    if (a, b) not in order:
        a, b = b, a
    ff.append((b, a, r1[a], r1[b]))
    ff.append((r1[b], r1[a], r2[a], r2[b]))
vv, WW = np.array(vv), np.array(WW)
jk = new_mesh("jacket", vv, ff)
c = centres(jk)
t, d = along_arm(c, J)
onarm = (np.abs(c[:, 0]) > 0.200 + (1.46 - c[:, 2]) * 0.10) & (d < 0.13) & (np.abs(c[:, 0]) > 0.16)
ymid = -0.028
panel = np.where(onarm, np.where(c[:, 0] > 0, 3, 4), np.where(c[:, 1] > ymid, 1, np.where(c[:, 0] > 0, 2, 5)))
panel[len(f):] = 9
s_, e_, h_ = J["l-shoulder"], J["l-elbow"], J["l-hand"]
q = c.copy(); q[:, 0] = np.abs(q[:, 0])
ax = np.where((t <= 1)[:, None], (e_ - s_) / np.linalg.norm(e_ - s_), (h_ - e_) / np.linalg.norm(h_ - e_))
o = np.where((t <= 1)[:, None], s_, e_)
r = q - o; r -= np.einsum("ij,ij->i", r, ax)[:, None] * ax
up = np.array([0, 0, 1.0]) - ax * ax[:, 2:3]; up /= np.linalg.norm(up, axis=1)[:, None]
sd = np.cross(ax, up)
ang = np.where(onarm, np.arctan2(np.einsum("ij,ij->i", r, sd), np.einsum("ij,ij->i", r, up)), 0)  # jumps under the arm
ang[len(f):] = 0
panels_uv(jk, panel, ang)
at = jk.data.attributes.new("facing", "FLOAT", "FACE"); at.data.foreach_set("value", (panel == 9).astype(np.float32))
keep = np.zeros(len(vv)); keep[bv] = 0.5; keep[len(v):] = 0.5
z = vv[:, 2]
finish("jacket", jk, WW, "Body", look.TRIS["jacket"], keep, jh)
jtorso = Surface(*compact(v, [fc for fc, a in zip(f, along_arm(np.array([v[list(x)].mean(0) for x in f]), J)[1]) if abs(v[list(fc)].mean(0)[0]) < 0.19]))

# ================================================================ the collar: a stand, and a fall laid over it
nv = [int(i) for i in bv if v[i, 2] > 1.47 and np.hypot(v[i, 0], v[i, 1] + 0.03) < 0.16 and not (v[i, 1] < -0.02 and abs(v[i, 0]) < 0.062 and v[i, 2] < 1.497)]
P0 = v[nv]
th = np.arctan2(P0[:, 0], -(P0[:, 1] + 0.030))  # 0 front, +-pi behind
th = np.where(th < 0, th + 2 * np.pi, th)
P0, th = P0[np.argsort(th)], np.sort(th)
C = 28
u = np.linspace(th[0], th[-1], C)
ring = np.array([np.interp(u, th, P0[:, i]) for i in range(3)]).T
ring = smooth(ring, np.array([(i, i + 1) for i in range(C - 1)]), 0.5, 3, np.r_[0, np.ones(C - 2), 0])
cv, cf = [], []
prof = 11
for i in range(C):
    p = ring[i]
    out = p - np.array([0, -0.022, 0]); out[2] = 0; out /= np.linalg.norm(out)
    k = i / (C - 1)
    frontness = abs(k * 2 - 1) ** 3
    stand = 0.036 - 0.010 * frontness
    fall = 0.050 + 0.020 * frontness
    fwd = np.array([0, -1.0, 0]) * 0.012 * frontness
    lean = -0.010 + 0.004 * frontness  # towards the neck
    wob = 0.0025 * math.sin(k * 23.0) + 0.0018 * math.sin(k * 41 + 1)
    in0 = p - out * 0.004 + np.array([0, 0, -0.012])
    pts = [in0,
           p + out * (lean * 0.4 - 0.002) + np.array([0, 0, stand * 0.45]),
           p + out * lean + np.array([0, 0, stand * 0.92]),
           p + out * (lean + 0.004) + np.array([0, 0, stand + 0.004]),
           p + out * (lean + 0.012) + np.array([0, 0, stand + 0.001])]
    # the fall: down and out, then kept just off the shoulder
    top = pts[-1]
    slope = 0.62 + 0.10 * frontness
    for j, s in enumerate((0.33, 0.66, 1.0)):
        q = top + (out * slope + np.array([0, 0, -1.0]) * math.sqrt(1 - slope * slope)) * fall * s + fwd * s
        q = q + out * wob * s
        a, nn, _ = jtorso.near(q)
        h = (q - a) @ nn
        want = 0.0055 + 0.003 * s + 0.006 * (1 - s)
        if h < want or s > 0.9:
            q = q + nn * (want - h)
        pts.append(q)
    a, nn, _ = jtorso.near(pts[-1])
    pts.append(pts[-1] - nn * 0.0045)           # its lower edge has thickness
    back = pts[6] - nn * 0.004
    pts.append(back)
    pts = pts[:prof - 1]
    cv += pts
m = len(cv) // C
for i in range(C - 1):
    for j in range(m - 1):
        cf.append((i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j))
for i in (0, C - 1):  # the short ends, closed between the layers
    b = i * m
    for a in ((b + 2, b + 3, b + 4), (b + 1, b + 2, b + 4, b + 5), (b, b + 1, b + 5, b + 6), (b + 6, b + 7, b + 8, b + 9)):
        cf.append(a if i == 0 else a[::-1])
cv = np.array(cv)
uvg = []
for fc in cf:
    for i in fc:
        uvg.append(((i // m) / (C - 1), (i % m) / (m - 1) * 0.28))
co = new_mesh("collar", cv, cf, uvg)
import bmesh


def outward(ob, centre=None):
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if centre is not None:
        s = sum(f.normal.dot(f.calc_center_median() - Vector(centre)) * f.calc_area() for f in bm.faces)
        if s < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()


# the way out: the fall must face away from the neck
me = co.data
fi = [p for p in me.polygons if p.index == (C // 2) * (m - 1) + 5][0]
if fi.normal.dot(fi.center - Vector((0, -0.03, fi.center.z))) < 0:
    me.flip_normals()
ch = co.copy(); ch.data = co.data.copy(); sc.collection.objects.link(ch)
subdivide(ch, 2)
hv, hn = coords(ch.data), normals(ch.data)
set_coords(ch.data, hv + hn * (0.0016 * noise3(hv, 0.022, 3) + 0.0010 * noise3(hv, 0.009, 4))[:, None])
Wc = np.zeros((len(cv), len(NAMES)))
Wc[:, NAMES.index("Spine")] = 0.86; Wc[:, NAMES.index("neck")] = 0.14
sh = np.array([skin.interp(p, BW[:13380]) for p in cv])
lay = np.array([[0, 0, 0, 0, 0, .15, .35, .55, .55, .35][i % m] for i in range(len(cv))])[:, None]
sh[:, NAMES.index("Spine")] += sh[:, NAMES.index("neck")]; sh[:, NAMES.index("neck")] = 0
Wc = Wc * (1 - lay) + sh * lay
finish("collar", co, Wc, "Body", look.TRIS["collar"], None, ch)

# ================================================================ the shirt
def keep_shirt(p):
    neckl = 1.507 + (p[:, 1] + 0.100) * 0.46 - p[:, 2]
    frontal = np.where(p[:, 1] < -0.01, 0.150 - np.abs(p[:, 0]), -1.0)
    near_neck = np.where(p[:, 2] > 1.45, 0.112 - np.hypot(p[:, 0], p[:, 1] + 0.03), -1.0)
    a = np.minimum(np.maximum(frontal, near_neck), neckl)
    return np.minimum(a, p[:, 2] - 1.055)


v, f, _ = clip(B0[:13380], [FACES[i] for i in BODYF], keep_shirt)
n = vnormals(v, f)
bv, be = border(f)
isb = np.zeros(len(v), bool); isb[bv] = True
sg = np.interp(v[:, 2], [1.06, 1.12], [0.002, 0.0065])
p = v + n * sg[:, None]
p[bv] = smooth(p, be, 0.5, 4)[bv]
for _ in range(8):
    p = smooth(p, edge_list(f), 0.5, 3, np.where(isb, 0, 1.0))
    p = skin.clear(p, sg * 0.85)
shl = new_mesh("shirt", p, f)
shh = shl.copy(); shh.data = shl.data.copy(); sc.collection.objects.link(shh)
subdivide(shh, 3)
hv, hn = coords(shh.data), normals(shh.data)
x, z = hv[:, 0], hv[:, 2]
w = buckle(z + np.abs(x) * 0.8 * np.sign(noise3(hv, 0.2, 2)), x * 9, 0.060, 1.0, hv, 5.0, 2.2, 0.4) * 0.0032 * sstep(1.50, 1.40, z)
neckl = 1.507 + (hv[:, 1] + 0.100) * 0.46 - z
rib = 0.0020 * sstep(0.022, 0.018, neckl)
set_coords(shh.data, hv + hn * (smooth(w, edges_of(shh.data), 0.5, 2) + rib + 0.0011 * noise3(hv, 0.03, 8))[:, None])
set_coords(shl.data, coords(shh.data)[:len(p)])
# a rolled edge at the neckline
panels_uv(shl, np.zeros(len(f), int))
finish("shirt", shl, weights_from_body(p, f, 2), "Body", look.TRIS["shirt"], np.where(isb, 0.6, 0), shh)

# ================================================================ the trousers
tl, th_ = bpy.data.objects["TrousersLow"], bpy.data.objects["TrousersHigh"]
v, f = coords(tl.data), polys(tl.data)
# tucked in: nothing of them may lie outside the jacket
js = Surface(coords(jh.data), polys(jh.data))
for i, p in enumerate(v):
    if p[2] > 1.028:
        a, nn, _ = js.near(p)
        h = (p - a) @ nn
        if np.linalg.norm(p - a) < 0.03 and h > -0.006:
            v[i] = p - nn * (h + 0.006)
set_coords(tl.data, v)
c = centres(tl)
kx = np.interp(c[:, 2], [0.10, 0.563, 0.95, 1.1], [0.202, 0.152, 0.13, 0.13])
side = np.where(c[:, 0] > 0, 0, 10)
panel = side + np.where(c[:, 1] > np.interp(c[:, 2], [0.1, 0.56, 1.0], [-0.004, -0.030, -0.016]), 1, 0)
panel = np.where((c[:, 2] > 0.86) & (panel % 10 == 0), 0, panel)
panels_uv(tl, panel)
W = weights_from_body(v, f, 4)
bv, _ = border(f)
keep = np.zeros(len(v)); keep[bv] = 0.5
finish("trousers", tl, W, "Body", look.TRIS["trousers"], keep, th_)

# ================================================================ boots
bl, sl, bh = bring("boots.blend", "BootLow", "SoleLow", "BootHigh")
def boot_weights(v, s):
    W = np.zeros((len(v), len(NAMES)))
    toe = sstep(-0.115, -0.160, v[:, 1])
    leg = sstep(0.115, 0.205, v[:, 2])
    W[:, NAMES.index(s + "ToeBase")] = toe * (1 - leg)
    W[:, NAMES.index(s + "Foot")] = (1 - toe) * (1 - leg)
    W[:, NAMES.index(s + "Leg")] = leg
    return W
bvx = coords(bl.data)
R = 17
seg = 16
uv = []
for p in bl.data.polygons:
    if len(p.vertices) != 4:
        uv += [(0.02 + 0.05 * math.cos(i), 0.02 + 0.05 * math.sin(i)) for i in range(len(p.vertices))]
        continue
    js = [i % seg for i in p.vertices]; wrap = max(js) - min(js) > 2
    for i in p.vertices:
        j = i % seg
        uv.append(((j + (seg if wrap and j < 2 else 0)) / seg * 0.31 + 0.1, (i // seg) / (R - 1) * 0.42 + 0.1))
bl.data.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uv, np.float32).ravel())
panels_uv(sl, np.array([0 if p.normal.z > 0.7 else 1 if p.normal.z < -0.7 else 2 for p in sl.data.polygons]))
for nm, o in (("boot", bl), ("sole", sl)):
    bm = bmesh.new(); bm.from_mesh(o.data)  # cut into triangles before mirroring, so both cut alike
    bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    v = coords(o.data)
    r = o.copy(); r.data = o.data.copy(); sc.collection.objects.link(r)
    finish(nm + "L", o, boot_weights(v, "Left"), "Body", None, None, bh if nm == "boot" else None)
    set_coords(r.data, v * [-1, 1, 1]); r.data.flip_normals()
    finish(nm + "R", r, boot_weights(v * [-1, 1, 1], "Right"), "Body")

# ================================================================ hands: one bare, one gloved
zb = B0[:, 0]
for S, x in (("Left", 1), ("Right", -1)):
    t, d = along_arm(B0, J)
    sel = [i for i in BODYF if all(B0[j, 0] * x > 0.35 and t[j] > 1.72 for j in FACES[i])]
    v, f, uv, old = take(sel)
    glove = look.GLOVE["hand"] == S
    tt, dd = along_arm(v, J)
    if glove:
        n = vnormals(v, f)
        finger = BW[old][:, [i for i, nm in enumerate(NAMES) if "Hand" in nm and nm[-1].isdigit()]].sum(1)
        v = smooth(v, edge_list(f), 0.35, 2) + n * (0.0022 - 0.0006 * finger + 0.0025 * sstep(1.99, 1.93, tt))[:, None]
    ob = new_mesh("hand", v, f, uv)
    hi = ob.copy(); hi.data = ob.data.copy(); sc.collection.objects.link(hi)
    subdivide(hi, 2)
    set_coords(ob.data, coords(hi.data)[:len(v)])
    tip = sstep(0.10, 0.14, np.linalg.norm(v - J["l-hand"] * [x, 1, 1], axis=1))
    finish("hand" + S, ob, BW[old], "Head", look.TRIS["hand"], 0.5 * tip, hi)

# ================================================================ head and neck
lim = lambda p: p[:, 2] - (1.478 + (p[:, 1] + 0.100) * 0.42)
val = lim(B0)
sel = [i for i in BODYF if all(val[j] > 0 and abs(B0[j, 0]) < 0.105 and np.hypot(B0[j, 0], B0[j, 1] + 0.05) < 0.125 or B0[j, 2] > 1.60 for j in FACES[i])]
v, f, uv, old = take(sel)
hd = new_mesh("head", v, f, uv)
hh = hd.copy(); hh.data = hd.data.copy(); sc.collection.objects.link(hh)
subdivide(hh, 2)
for nm, dlt in shapes.items():
    a = hd.data.attributes.new("k:" + nm, "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", dlt[old].astype(np.float32).ravel())
eyeL, eyeR = J["l-eye"], J["r-eye"]
de = np.minimum(np.linalg.norm(v - (eyeL + [0, -0.03, 0]), axis=1), np.linalg.norm(v - (eyeR + [0, -0.03, 0]), axis=1))
mouth = np.array([0, -0.150, 1.640])
dm = np.linalg.norm((v - mouth) * [0.8, 1, 1.2], axis=1)
nose = np.linalg.norm(v - [0, -0.165, 1.675], axis=1)
keep = np.maximum.reduce([0.75 * sstep(0.032, 0.018, de), 0.6 * sstep(0.040, 0.022, dm), 0.45 * sstep(0.035, 0.02, nose)])
W = BW[old]
finish("head", hd, W, "Head", look.TRIS["head"], keep, hh)

# ---- eyes: a ball with a cornea
E = 14
rows = [0, 9, 17, 24, 31, 45, 65, 95]
ev, ef, euv, ew = [], [], [], []
for S, g in (("Left", "helper-l-eye"), ("Right", "helper-r-eye")):
    P = B0[grp[g]]
    c = (P.max(0) + P.min(0)) / 2
    R = (P.max(0) - P.min(0))[[0, 2]].mean() / 2
    o = len(ev)
    look_at = np.array([0.0, -1.0, 0.0])
    ev.append(c + look_at * R * 1.055)
    for a in rows[1:]:
        rr = R * (1.0 + 0.055 * (1 - (a / 31) ** 2) if a < 31 else 1.0)
        for k in range(E):
            b = 2 * math.pi * k / E
            ev.append(c + np.array([math.sin(math.radians(a)) * math.cos(b), -math.cos(math.radians(a)), math.sin(math.radians(a)) * math.sin(b)]) * rr)
    pt = lambda r, k: (0.5 + 0.5 * rows[r] / 95 * math.cos(2 * math.pi * k / E), 0.5 + 0.5 * rows[r] / 95 * math.sin(2 * math.pi * k / E))
    for k in range(E):
        ef.append((o, o + 1 + k, o + 1 + (k + 1) % E)); euv += [(0.5, 0.5), pt(1, k), pt(1, k + 1)]
    for r in range(1, len(rows) - 1):
        for k in range(E):
            a, b = o + 1 + (r - 1) * E + k, o + 1 + (r - 1) * E + (k + 1) % E
            ef.append((a, a + E, b + E, b)); euv += [pt(r, k), pt(r + 1, k), pt(r + 1, k + 1), pt(r, k + 1)]
    ew += [NAMES.index(S + "Eye")] * (len(ev) - o)
    sc["eye" + S] = [*c.tolist(), R]
eo = new_mesh("eyes", np.array(ev), ef, euv)
if eo.data.polygons[0].normal.y > 0:
    eo.data.flip_normals()
W = np.zeros((len(ev), len(NAMES))); W[np.arange(len(ev)), ew] = 1
finish("eyes", eo, W, "Head")

# ---- teeth and tongue
FG = {n: set(ix) for n, ix in grp.items()}
for nm, g, bone, tg in (("teethU", "helper-upper-teeth", "Head", 170), ("teethL", "helper-lower-teeth", "Jaw", 170), ("tongue", "helper-tongue", "Jaw", 70)):
    v, f, uv, old = take([i for i, fc in enumerate(FACES) if all(j in FG[g] for j in fc)])
    o = new_mesh(nm, v, f, uv)
    for sn, dlt in shapes.items():
        a = o.data.attributes.new("k:" + sn, "FLOAT_VECTOR", "POINT"); a.data.foreach_set("vector", dlt[old].astype(np.float32).ravel())
    W = np.zeros((len(v), len(NAMES))); W[:, NAMES.index(bone)] = 1
    finish(nm, o, W, "Head", tg)

# ================================================================ hair
ear = np.zeros(len(B0), bool)
tg = os.path.join(bpy.utils.user_resource("EXTENSIONS"), "user_default", "mpfb", "data", "targets", "ears")
for s in "lr":
    i, dd = read_target(f"{tg}/{s}-ear-trans-backward.target.gz")
    dd = np.linalg.norm(dd, axis=1)
    ear[i[dd > 0.6 * dd.max()]] = True


H = look.HAIR
v, f, _, old = take(sel)
hW = BW[old]
isear = ear[old]
n = vnormals(v, f)
ns = smooth(n, edge_list(f), 0.5, 3); ns /= np.linalg.norm(ns, axis=1)[:, None]


def shell(name, field, length, frac, tile, uvfun, target=None, ears=True):
    """A copy of the skin pushed out by the hair's length; tile = which quarter of the hair texture."""
    vv, fc, src = clip(v, [x for x in f if not any(isear[i] and (ears or v[i, 2] > 1.662) for i in x)], field, 0.4)
    nn = np.array([ns[a] * (1 - t) + ns[b] * t for a, b, t in src])
    ww = np.array([hW[a] * (1 - t) + hW[b] * t for a, b, t in src])
    L = length(vv)
    o = new_mesh(name, vv + nn * (L * frac)[:, None], fc)
    uv = np.array([uvfun(vv[i], tile) for x in fc for i in x])
    o.data.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.astype(np.float32).ravel())
    finish(name, o, ww, "Hair", target)
    return o


def hair_uv(p, tile):
    c = p - np.array([0, -0.030, 1.735])
    a = math.atan2(abs(c[0]), -c[1]); el = math.acos(max(-1, min(1, c[2] / np.linalg.norm(c))))
    x, y = el / 2.3 * math.sin(a), 0.5 - el / 2.3 * math.cos(a) * 0.5
    # mirrored left and right, and folded: finer coils from a small picture
    fold = lambda t: 1 - abs((t * 1.8) % 2.0 - 1)
    x, y = fold(x), fold(y)
    return (0.5 * (tile % 2) + 0.5 * min(max(x, 0.004), 0.996), 0.5 * (tile // 2) + 0.5 * min(max(y, 0.004), 0.996))


grow = lambda p: 0.0012 + (H["side"] - 0.0012) * full(p) + (H["top"] - H["side"]) * full(p) * sstep(1.745, 1.812, p[:, 2])
if H["on"]:
    lump = lambda p: grow(p) * sstep(-0.002, 0.012, roots(p)) * (1.0 + 0.10 * noise3(p, 0.022, 3)) + 0.0012
    shell("hair0", lambda p: roots(p) - 0.010, lump, 0.62, 0, hair_uv, 560)
    for i in range(H["shells"]):
        shell(f"hair{i+1}", lambda p: roots(p) - 0.003 - 0.005 * i, lump, 0.62 + 0.19 * (i + 1), [1, 1, 2][i % 3], hair_uv, 440)


sc["mouth"] = 1.64
if look.BEARD["on"]:
    L = look.BEARD["length"]
    ln = lambda p: L * sstep(-0.001, 0.012, beard(p)) + 0.0003
    bu = lambda p, tile: (0.5 * (tile % 2) + 0.5 * min(0.996, max(0.004, 1 - abs((math.atan2(abs(p[0]), -(p[1] + 0.05)) / 0.95) % 2.0 - 1))), 0.5 * (tile // 2) + 0.5 * min(0.996, max(0.004, (p[2] - 1.56) / 0.17)))
    shell("beard1", lambda p: beard(p) - 0.0035 - 0.004 * sstep(-0.075, -0.040, p[:, 1]), ln, 0.6, 1, bu, 330, False)
    shell("beard2", lambda p: beard(p) - 0.006 - 0.005 * sstep(-0.075, -0.040, p[:, 1]), ln, 1.1, 2, bu, 270, False)

# ---- lashes
lv, lf, luv, lw = [], [], [], []
for s, S in (("l", "Left"), ("r", "Right")):
    ec = np.array(sc["eye" + S][:3])
    for g, up in ((f"helper-{s}-eyelashes-1", 1), (f"helper-{s}-eyelashes-2", 0)):
        v0, f0, uv0, old = take([i for i, fc in enumerate(FACES) if all(j in FG[g] for j in fc)])
        dist = np.linalg.norm(v0 - ec, axis=1)
        a = (dist - dist.min()) / np.ptp(dist)
        b = (v0[:, 0] - v0[:, 0].min()) / np.ptp(v0[:, 0])
        o = len(lv)
        lv += list(zip(v0, old)); lw += [NAMES.index("Head")] * len(v0)
        for fc in f0:
            lf.append(tuple(i + o for i in fc))
            luv += [(0.5 + 0.5 * b[i], 0.76 + 0.22 * a[i]) if up else (0.5 + 0.5 * b[i], 0.52 + 0.22 * a[i]) for i in fc]
old = np.array([i for _, i in lv])
lo = new_mesh("lashes", np.array([x for x, _ in lv]), lf, luv)
for sn, dlt in shapes.items():
    a = lo.data.attributes.new("k:" + sn, "FLOAT_VECTOR", "POINT"); a.data.foreach_set("vector", dlt[old].astype(np.float32).ravel())
W = np.zeros((len(old), len(NAMES))); W[:, NAMES.index("Head")] = 1
print("lash faces", len(lf))
finish("lashes", lo, W, "Hair")

# ================================================================ the strap: a tight loop over the right shoulder to the left hip
sv, sf_ = coords(shh.data), polys(shh.data)
jv, jf = coords(jh.data), polys(jh.data)
cc = np.array([jv[x[0]] for x in jf])
tor = [x for x, c_ in zip(jf, cc) if abs(c_[0]) < 0.215 - (c_[2] - 1.35) * 0.10 and c_[2] > 1.04]
allv = np.concatenate([jv, sv]); allf = tor + [tuple(i + len(jv) for i in x) for x in sf_]
# the plane it lies in
A, Bp, Cc = np.array([-0.118, -0.030, 1.535]), np.array([0.172, -0.010, 1.170]), np.array([0.03, 0.115, 1.345])
u1 = (Bp - A) / np.linalg.norm(Bp - A)
pn = np.cross(u1, Cc - A); pn /= np.linalg.norm(pn)
u2 = np.cross(pn, u1)
mid = (A + Bp) / 2
near = allv
def loop(off, k=52):
    """Where the plane, moved by off, meets the clothes: its convex outline."""
    from scipy.spatial import ConvexHull
    o = mid + pn * off
    d = (allv - o) @ pn
    pts = []
    for x in allf:
        dd = d[list(x)]
        if dd.min() < 0 < dd.max():
            for a, b in zip(x, x[1:] + x[:1]):
                if (d[a] < 0) != (d[b] < 0):
                    t = d[a] / (d[a] - d[b])
                    pts.append(allv[a] + (allv[b] - allv[a]) * t)
    P = np.array(pts) - o
    q = np.stack([P @ u1, P @ u2], 1)
    h = q[ConvexHull(q).vertices]
    c = h.mean(0) * 0
    ang = np.arctan2(h[:, 1], h[:, 0])
    i = np.argsort(ang); h, ang = h[i], ang[i]
    H2 = np.r_[h, h[:1]]
    seg = np.r_[0, np.cumsum(np.linalg.norm(np.diff(H2, axis=0), axis=1))]
    # from a fixed direction, even steps by angle so the three loops match
    out = []
    for a in np.linspace(-np.pi, np.pi, k, endpoint=False):
        dr = np.array([math.cos(a), math.sin(a)])
        best = 0
        for p0, p1 in zip(H2[:-1], H2[1:]):
            e = p1 - p0
            den = dr[0] * e[1] - dr[1] * e[0]
            if abs(den) > 1e-9:
                t = (p0[0] * e[1] - p0[1] * e[0]) / den
                s = (p0[0] * dr[1] - p0[1] * dr[0]) / den
                if t > 0 and -1e-6 <= s <= 1 + 1e-6:
                    best = max(best, t)
        out.append(dr * best)
    return np.array(out), o
K = 40
HW = 0.021
Ls = [loop(o_, K) for o_ in (-HW, 0, HW)]
flat = np.maximum.reduce([np.linalg.norm(x[0], axis=1) for x in Ls])
tv, tf, tuv, taW = [], [], [], []
for k in range(K):
    for (xy, o_), hgt in zip(Ls, (0.0, 0.0008, 0.0)):
        L_ = np.linalg.norm(xy[k]); r_ = 0.45 * flat[k] + 0.55 * L_
        dr = xy[k] / L_
        tv.append(o_ + (u1 * dr[0] + u2 * dr[1]) * (r_ + 0.0052 + hgt))
    for j in (2, 0):
        (xy, o_) = Ls[j]; L_ = np.linalg.norm(xy[k]); dr = xy[k] / L_
        tv.append(o_ + (u1 * dr[0] + u2 * dr[1]) * (L_ - 0.004))
per = np.r_[0, np.cumsum([np.linalg.norm(np.array(tv[(k + 1) % K * 5 + 1]) - tv[k * 5 + 1]) for k in range(K)])]
for k in range(K):
    a, b = k * 5, ((k + 1) % K) * 5
    for i, j, va, vb in ((3 + 1, 0, 0.0, 0.10), (0, 1, 0.10, 0.5), (1, 2, 0.5, 0.90), (2, 3, 0.90, 1.0)):
        tf.append((a + i, a + j, b + j, b + i))
        for w_, kk in ((va, k), (vb, k), (vb, k + 1), (va, k + 1)):
            tuv.append((per[kk] , w_ * 0.050))
st = new_mesh("strap", np.array(tv), tf, tuv)
outward(st, mid)
W = np.zeros((len(tv), len(NAMES)))
jl2 = bpy.data.objects["P_jacket"]
W = np.array([skin.interp(p, BW[:13380]) for p in np.array(tv)])
arms_ = [i for i, nm in enumerate(NAMES) if "Arm" in nm]
W[:, NAMES.index("Spine")] += W[:, arms_].sum(1); W[:, arms_] = 0
W[:, NAMES.index("Spine")] += W[:, NAMES.index("neck")]; W[:, NAMES.index("neck")] = 0
W = smooth(W, edge_list(tf), 0.5, 3)
sc["strap_len"] = float(per[-1])
finish("strap", st, W, "Body")

# ---- buckle on the chest: a steel frame with its tongue
def box(c, X, Y, Z, s):
    o = []
    for a in (-1, 1):
        for b in (-1, 1):
            for d_ in (-1, 1):
                o.append(c + X * a * s[0] / 2 + Y * b * s[1] / 2 + Z * d_ * s[2] / 2)
    return o, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
tvn = np.array(tv).reshape(K, 5, 3)
fr = int(np.argmin(np.linalg.norm(tvn[:, 1] - np.array([-0.045, -0.17, 1.42]), axis=1)))
c = tvn[fr, 1]; X = tvn[(fr + 1) % K, 1] - tvn[(fr - 1) % K, 1]; X /= np.linalg.norm(X)
Y = tvn[fr, 2] - tvn[fr, 0]; Y -= X * (Y @ X); Y /= np.linalg.norm(Y)
Z = np.cross(X, Y)
Z = Z if Z[1] < 0 else -Z
bvv, bff = [], []
for cc_, s in ((c + X * 0.021, (0.005, 0.056, 0.005)), (c - X * 0.021, (0.005, 0.056, 0.005)), (c + Y * 0.0255, (0.042, 0.005, 0.005)), (c - Y * 0.0255, (0.042, 0.005, 0.005)),
              (c + Z * 0.001, (0.040, 0.004, 0.004)), (c - X * 0.055, (0.010, 0.048, 0.006))):
    o, q = box(cc_ + Z * 0.0025, X, Y, Z, s)
    bff += [tuple(i + len(bvv) for i in x) for x in q]; bvv += o
bk = new_mesh("buckle", np.array(bvv), bff, None, None, False)
outward(bk)
panels_uv(bk, np.arange(len(bff)))
finish("buckle", bk, np.tile(W[fr * 5 + 1], (len(bvv), 1)), "Body")

# ================================================================ the scabbard, on the back along the strap
SW = {"grip": np.array([-0.165, 0.0, 1.640]), "dir": np.array([0.470, 0.0, -0.883])}
SW["dir"] /= np.linalg.norm(SW["dir"])
line = SW["dir"]
# far enough back to clear every fold under it
d2 = np.abs((allv[:, 0] - SW["grip"][0]) * -line[2] + (allv[:, 2] - SW["grip"][2]) * line[0])
t_ = (allv - SW["grip"]) @ line
bk_ = (d2 < 0.045) & (t_ > 0.10) & (t_ < 0.92) & (allv[:, 1] > 0)
yb = allv[bk_][:, 1].max()
print("back of the jacket under the scabbard", yb, "steps", [round(allv[bk_ & (np.abs(t_ - x) < 0.03)][:, 1].max(), 3) for x in np.arange(0.15, 0.80, 0.1)])
# lean it with the back instead of floating at one depth
ts = np.arange(0.13, 0.66, 0.04); ys = np.array([allv[bk_ & (np.abs(t_ - x) < 0.025)][:, 1].max() for x in ts])
k_, m_ = np.polyfit(ts, ys, 1); k_ = float(np.clip(k_, -0.10, 0.10)); m_ = (ys - k_ * ts).max()
line = np.array([line[0], k_, line[2]]); line /= np.linalg.norm(line)
org = np.array([SW["grip"][0], m_ + 0.0052 + 0.0165, SW["grip"][2]])
side_ = np.cross(line, np.array([0, 1.0, 0])); side_ /= np.linalg.norm(side_)
outw = np.cross(side_, line); outw = outw if outw[1] > 0 else -outw
sc["mount"] = [*org.tolist(), *line.tolist(), *side_.tolist(), *outw.tolist()]
rows = [(0.100, 1.10, 1.12), (0.103, 1.16, 1.25), (0.135, 1.16, 1.25), (0.138, 1.0, 1.0), (0.30, 1.0, 1.0), (0.303, 1.07, 1.12), (0.330, 1.07, 1.12), (0.333, 1.0, 1.0), (0.46, 0.985, 1.0),
        (0.60, 0.97, 1.0), (0.603, 1.05, 1.12), (0.630, 1.05, 1.12), (0.633, 0.965, 1.0), (0.76, 0.93, 0.98), (0.80, 0.92, 0.97), (0.803, 0.99, 1.10), (0.86, 0.86, 1.02), (0.895, 0.45, 0.8), (0.903, 0.12, 0.4)]
Q = 12
sv_, sf2, suv = [], [], []
prf = [(math.copysign(abs(math.cos(a)) ** 0.85, math.cos(a)) * 0.0335, math.copysign(abs(math.sin(a)) ** 0.9, math.sin(a)) * 0.0135) for a in [2 * math.pi * (i + 0.0) / Q for i in range(Q)]]
for (a, w1, w2) in rows:
    for x, y in prf:
        sv_.append(org + line * a + side_ * x * w1 + outw * y * w2)
for r in range(len(rows) - 1):
    for i in range(Q):
        j = (i + 1) % Q
        sf2.append((r * Q + i, r * Q + j, (r + 1) * Q + j, (r + 1) * Q + i))
        a0, a1 = rows[r][0], rows[r + 1][0]
        for w_, a in ((i, a0), (i + 1, a0), (i + 1, a1), (i, a1)):
            suv.append((a, w_ / Q * 0.165))
sf2.append(tuple(range(Q))); suv += [(0.95 + 0.01 * math.cos(i), 0.02 + 0.01 * math.sin(i)) for i in range(Q)]
cb = new_mesh("scabbard", np.array(sv_), sf2, suv)
outward(cb)
W = np.zeros((len(sv_), len(NAMES))); W[:, NAMES.index("Spine01")] = 1
sw_, sf3, wuv = __import__("sword").hilt()
xax = np.cross(side_, line)
hb = new_mesh("hilt", org + sw_[:, 0:1] * xax + sw_[:, 1:2] * side_ + sw_[:, 2:3] * line, sf3, wuv)
outward(hb)
finish("hilt", hb, np.eye(len(NAMES))[[NAMES.index("Spine01")] * len(sw_)], "Body")
finish("scabbard", cb, W, "Body")

for o in list(bpy.data.objects):
    if o.name in ("Base", "Skin", "JacketLow") or (o.type == "MESH" and not o.name.startswith(("P_", "H_"))):
        bpy.data.objects.remove(o)
print(done, "TOTAL", sum(done.values()))
save("parts.blend")
