"""His sword, its scabbard and his pistol, modelled after the reference pictures (docs/art), one small drawn picture for
all of it.  usage: gear.py <gear.glb> <gear.png>
Made in the game's axes: sword and gun have their grip at 0,0,0, the blade or barrel along +Z, the edge or the sights
to +Y. A point's colour holds its rounded normal: line.gdshader grows the ink line along that, so hard edges stay shut."""
import bpy, bmesh, sys, math, random, numpy as np
from mathutils import Vector, Matrix
from PIL import Image, ImageDraw, ImageFilter
GLB, PNG = sys.argv[1:3]
S = 512; Q = 3
random.seed(4)
im = Image.new('RGB', (S * Q, S * Q), (20, 20, 22)); d = ImageDraw.Draw(im)
R = lambda a, b, c, e, f: d.rectangle([a * Q, b * Q, c * Q, e * Q], fill=f)
def line(p, w, f): d.line([(a * Q, b * Q) for a, b in p], fill=f, width=max(1, int(w * Q)), joint='curve')
def hatch(x0, y0, x1, y1, n, f, ln=(8, 26), sl=.6, w=(.5, 1.3)):
    for _ in range(n):
        a, b, l = random.uniform(x0, x1), random.uniform(y0, y1), random.uniform(*ln); line([(a, b), (min(max(a + l * .5, x0), x1), b + l * sl)], random.uniform(*w), f)


# grip plates 256..512 x 256..512 (these two first: their lines run over)
R(256, 256, 512, 512, (30, 29, 31))
for k in range(-26, 30): line([(256 + k * 12, 256), (256 + k * 12 + 256, 512)], 1.6, (9, 9, 10)); line([(512 - k * 12, 256), (256 - k * 12, 512)], 1.6, (9, 9, 10))
R(256, 256, 264, 512, (9, 9, 10)); R(504, 256, 512, 512, (9, 9, 10))
# grip: 64..128, black cord wound round
R(64, 0, 128, 256, (30, 28, 29))
for k in range(-6, 26): line([(64, k * 11), (128, k * 11 + 15)], 2.6, (7, 6, 7)); line([(64, k * 11 + 5), (128, k * 11 + 20)], 1.4, (62, 58, 59))
# blade: 0..64 across (edge, fuller, edge), 0..512 along (guard at the top)
R(0, 0, 64, 512, (168, 174, 184))
R(0, 0, 20, 512, (196, 202, 210)); R(44, 0, 64, 512, (142, 149, 161))
R(27, 0, 37, 390, (92, 98, 110)); line([(27, 0), (27, 390), (32, 400), (37, 390), (37, 0)], 1.2, (22, 23, 27))
for k in range(9):
    b = 20 + k * 56 + random.uniform(-9, 9); h = random.uniform(8, 26)
    for x0, x1, c in ((0, 25, (232, 236, 240)), (39, 64, (98, 104, 117))): d.polygon([(x0 * Q, (b + 14) * Q), (x1 * Q, b * Q), (x1 * Q, (b + h) * Q), (x0 * Q, (b + h + 14) * Q)], fill=c)
R(0, 0, 3, 512, (240, 243, 246)); R(61, 0, 64, 512, (232, 236, 240))
hatch(5, 4, 24, 505, 26, (120, 126, 138)); hatch(40, 4, 59, 505, 30, (52, 55, 64)); hatch(6, 0, 58, 30, 22, (28, 29, 33))
# silver: 64..128, 256..512
R(64, 256, 128, 512, (150, 155, 164)); R(64, 256, 84, 512, (206, 211, 217)); R(108, 256, 128, 512, (84, 89, 99))
hatch(86, 260, 126, 508, 40, (44, 46, 54)); hatch(66, 260, 84, 508, 8, (245, 247, 250))
# leather: 128..256
R(128, 0, 256, 512, (70, 41, 31))
for k in range(26):
    a, b = random.uniform(134, 236), random.uniform(0, 480); d.polygon([(a * Q, b * Q), ((a + 8) * Q, (b + 6) * Q), ((a + 14) * Q, (b + random.uniform(26, 70)) * Q), ((a + 3) * Q, (b + 20) * Q)], fill=random.choice([(84, 50, 37), (56, 32, 25), (76, 45, 33)]))
hatch(134, 6, 250, 506, 90, (44, 24, 19)); hatch(134, 6, 250, 506, 24, (104, 66, 48), w=(.5, .9))
for a in (134, 250): line([(a, 0), (a, 512)], 1.6, (22, 12, 10))
for a in (139, 245):
    for b in range(4, 512, 9): line([(a, b), (a, b + 5)], 1.2, (116, 80, 58))
R(128, 0, 131, 512, (30, 17, 14)); R(253, 0, 256, 512, (30, 17, 14))
# gun steel, with the slide's cuts, 256..512 x 0..256; grip plates 256..512 x 256..512
R(256, 0, 512, 256, (44, 46, 51)); R(256, 0, 512, 40, (70, 73, 80)); line([(256, 40), (512, 40)], 1.5, (10, 10, 12))
for k in range(9): line([(270 + k * 9, 60), (264 + k * 9, 176)], 3, (12, 12, 14))
R(388, 74, 452, 118, (14, 14, 16)); line([(388, 74), (452, 74)], 1.6, (110, 114, 122)); line([(256, 206), (512, 206)], 2, (10, 10, 12)); hatch(360, 130, 508, 250, 26, (14, 14, 17)); hatch(260, 4, 508, 34, 10, (120, 124, 132))
im = im.resize((S, S), Image.LANCZOS); im.save(PNG, optimize=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new('Gear')
BL, GR, SI, LE, ST, PL = (0, 0, 64, 512), (64, 0, 128, 256), (64, 256, 128, 512), (128, 0, 256, 512), (256, 0, 512, 256), (256, 256, 512, 512)


class Part:
    def __init__(s, name): s.name = name; s.v = []; s.f = []

    def ring(s, rows, area, caps=True, flat=True, spin=0.0, vr=None):
        """rows: [centre, [(x, y), ...]] of points round it, along z (or with 3d points); u round it, v along"""
        n = len(rows[0]); x0, y0, x1, y1 = area; base = len(s.v); z = [np.mean([p[2] for p in r]) for r in rows]; lo, hi = vr or (min(z), max(z))
        for r in rows: s.v += [tuple(p) for p in r]
        uv = lambda i, k: ((x0 + 1 + (x1 - x0 - 2) * ((k / n * 2 + spin) if area is not BL else 0)) / S, 0)
        for i in range(len(rows) - 1):
            for k in range(n):
                a, b, c, e = base + i * n + k, base + i * n + (k + 1) % n, base + (i + 1) * n + (k + 1) % n, base + (i + 1) * n + k
                def U(q, row):
                    t = q / n * 2; t = t % 2 if q < n else 2.0; t = t if t <= 1 else 2 - t  # there and back, so there is no seam
                    return ((x0 + 1.5 + (x1 - x0 - 3) * t) / S, 1 - (y0 + 1.5 + (y1 - y0 - 3) * np.clip((z[row] - lo) / (hi - lo + 1e-9), 0, 1)) / S)
                s.f.append(((a, b, c, e), (U(k, i), U(k + 1, i), U(k + 1, i + 1), U(k, i + 1)), flat))
        if caps:
            for i, rev in ((0, True), (len(rows) - 1, False)):
                q = [base + i * n + k for k in range(n)]; u = ((x0 + x1) / 2 / S, 1 - (y0 + 4) / S) if area is not LE else ((x0 + 3) / S, .5)
                s.f.append((tuple(q[::-1] if rev else q), tuple([u] * n), True))

    def box(s, c, h, area, taper=1.0, tilt=0.0, bevel=.0, side='x', uv=None):
        """a block: middle, half sizes; its picture lies on the sides that look to +-X"""
        x0, y0, x1, y1 = uv or area; b = len(s.v); r = Matrix.Rotation(tilt, 3, 'X')
        P = [Vector((sx * h[0], sy * h[1] * (taper if sz > 0 else 1), sz * h[2])) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        s.v += [tuple(r @ p + Vector(c)) for p in P]
        def u(i):
            p = P[i]; return ((x0 + (p.z / h[2] * .5 + .5) * (x1 - x0)) / S, 1 - (y1 - (p.y / h[1] * .5 + .5) * (y1 - y0)) / S)
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            s.f.append((tuple(b + i for i in f), tuple(u(i) for i in f), True))

    def make(s):
        me = bpy.data.meshes.new(s.name); me.from_pydata([(x, -z, y) for x, y, z in s.v], [], [f[0] for f in s.f])  # the game's axes in Blender's
        l = me.uv_layers.new(name='UVMap'); i = 0
        for f, p in zip(s.f, me.polygons):
            p.use_smooth = not f[2]
            for k in range(len(f[0])): l.data[p.loop_start + k].uv = f[1][k]
        me.materials.append(mat); o = bpy.data.objects.new(s.name, me); bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
        key = [tuple(round(q, 5) for q in v.co) for v in me.vertices]; N = {}
        for p in me.polygons:
            for a, v in enumerate(p.vertices):
                e = [Vector(me.vertices[p.vertices[(a + j) % 3]].co) - Vector(me.vertices[v].co) for j in (1, 2)]
                N.setdefault(key[v], []).append((p.normal.copy(), e[0].angle(e[1], 0)))
        c = me.color_attributes.new('Line', 'FLOAT_COLOR', 'CORNER'); me.color_attributes.active_color = c
        for p in me.polygons:
            for li, v in zip(p.loop_indices, p.vertices):
                n = Vector((0, 0, 0)); [setattr(n, 'xyz', n + a * w) for a, w in N[key[v]]]; n.normalize()
                c.data[li].color = (n.x * .5 + .5, n.z * .5 + .5, -n.y * .5 + .5, 1)
        print(s.name, len(me.polygons)); return o


def circle(z, rx, ry, n, cx=0, cy=0, off=0): return [(cx + rx * math.cos(2 * math.pi * (k + off) / n), cy + ry * math.sin(2 * math.pi * (k + off) / n), z) for k in range(n)]


# ---------------------------------------------------------------- the sword
sw = Part('Sword'); G0, TIP = .070, .930
def blade(z, w, t):  # edge, bevel, fuller, bevel, edge and back
    return [(0, w, z), (t, w * .42, z), (t * .62, 0, z), (t, -w * .42, z), (0, -w, z), (-t, -w * .42, z), (-t * .62, 0, z), (-t, w * .42, z)]
rows = [blade(G0 + .004, .0245, .0042), blade(.30, .0232, .0040), blade(.60, .0205, .0036), blade(.80, .0178, .0031)]
sw.ring(rows, BL, caps=True)
b0 = len(sw.v); pt = [blade(.80, .0178, .0031), blade(.872, .0135, .0025), blade(TIP, .0008, .0006)]
sw.ring(pt, (0, 420, 64, 512))
for i, (v, uv, fl) in enumerate(sw.f):  # across the blade the picture runs from edge to edge, not round it
    if len(v) == 4 and max(v) < len(sw.v): sw.f[i] = (v, tuple(((1 + 62 * (np.clip(.5 - sw.v[k][1] / .0245 * .5, 0, 1))) / S, 1 - np.clip((sw.v[k][2] - G0) / (TIP - G0), .003, .997)) for k in v), fl)
n_ = len(sw.f)
def bar(y0, y1, hx, hz, z):  # the guard: straight, a little thicker at its ends
    return [[(sx * hx * q, y, z + sz * hz * q) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, q in ((y0, 1.25), (y0 + .012, 1.25), (y0 + .016, .95), (-.018, 1.1), (.018, 1.1), (y1 - .016, .95), (y1 - .012, 1.25), (y1, 1.25))]
g = Part('g'); g.ring(bar(-.105, .105, .0082, .0082, .063), SI, vr=(-.105, .105))
for i, (v, uv, fl) in enumerate(g.f): g.f[i] = (tuple(k + len(sw.v) for k in v), tuple((u[0], 1 - (260 + 248 * (.5 + g.v[k][1] / .21)) / S) for u, k in zip(uv, v)), True)
sw.v += g.v; sw.f += g.f
sw.ring([circle(z, r, r * 1.18, 10) for z, r in ((.056, .0125), (.030, .0142), (-.030, .0150), (-.085, .0132), (-.112, .0118))], GR, flat=False)
sw.ring([circle(z, r, r, 10) for z, r in ((-.110, .0135), (-.117, .0135))], SI)
sw.ring([circle(-.137 + .0225 * math.cos(a), max(.0225 * math.sin(a), .001), max(.0225 * math.sin(a), .001), 12) for a in np.linspace(.35, math.pi - .02, 8)], SI, flat=False)
sw.make()

# ---------------------------------------------------------------- the scabbard
sc = Part('Scabbard')
def oval(z, w, t, n=12): return [(t * np.sign(math.sin(a)) * abs(math.sin(a)) ** .75, w * np.sign(math.cos(a)) * abs(math.cos(a)) ** .85, z) for a in [2 * math.pi * k / n for k in range(n)]]
sc.ring([oval(z, w, t) for z, w, t in ((.080, .0315, .0125), (.30, .0300, .0120), (.60, .0272, .0112), (.80, .0248, .0104), (.885, .0215, .0095))], LE, flat=False)
sc.ring([oval(z, w, t) for z, w, t in ((.074, .0345, .0150), (.118, .0338, .0147))], (128, 0, 256, 60))          # mouth
sc.ring([oval(z, w, t) for z, w, t in ((.250, .0338, .0155), (.286, .0334, .0152))], (128, 120, 256, 170))        # the two bands it hangs by
sc.ring([oval(z, w, t) for z, w, t in ((.560, .0315, .0148), (.592, .0312, .0146))], (128, 220, 256, 270))
sc.ring([oval(z, w, t) for z, w, t in ((.870, .0238, .0115), (.930, .0185, .0100), (.957, .0060, .0050))], (128, 330, 256, 400))  # tip
q = len(sc.f); sc.ring([oval(z, w, t) for z, w, t in ((.0735, .0265, .0070), (.0738, .0264, .0069))], (128, 0, 131, 40))  # the dark slot
sc.make()

# ---------------------------------------------------------------- the pistol
pi = Part('Pistol')
pi.box((0, .0435, .062), (.0115, .0095, .090), ST, uv=(256, 176, 512, 250))        # frame under the slide
pi.box((0, .0310, .128), (.0100, .0060, .024), ST, uv=(400, 190, 512, 250))
pi.box((0, -.008, -.006), (.0140, .0500, .0215), PL, tilt=.24)                      # grip, raked
pi.box((0, -.058, -.0185), (.0148, .0050, .0235), ST, tilt=.24, uv=(256, 200, 330, 250))
for c, h, t in (((0, .008, .050), (.0045, .0030, .024), 0), ((0, .020, .0735), (.0045, .0135, .0028), 0), ((0, .023, .040), (.0032, .0105, .0032), -.25)): pi.box(c, h, ST, tilt=t, uv=(330, 210, 380, 250))
pi.box((0, .056, -.0400), (.0045, .0100, .0060), ST, tilt=-.4, uv=(256, 200, 300, 250))  # hammer
pi.ring([circle(z, .0068, .0068, 8, cy=.0665) for z in (.120, .1685)], ST)
pi.make()
sl = Part('Slide')
sl.ring([[(sx, y, z) for sx, y in ((-.0132, .0530), (.0132, .0530), (.0132, .0730), (.0085, .0800), (-.0085, .0800), (-.0132, .0730))] for z in (-.0320, .1640)], ST)
for i, (v, uv, fl) in enumerate(sl.f): sl.f[i] = (v, tuple(((258 + 252 * (sl.v[k][2] + .032) / .196) / S, 1 - (204 - 200 * (sl.v[k][1] - .053) / .027) / S) for k in v), True)
sl.box((0, .0825, .152), (.0016, .0030, .0040), ST, uv=(300, 190, 330, 204)); sl.box((0, .0822, -.022), (.0060, .0028, .0040), ST, uv=(300, 190, 330, 204))
sl.make()
mg = Part('Magazine'); mg.box((0, -.010, 0), (.0095, .0480, .0165), ST, uv=(400, 130, 500, 250)); mg.make()
ca = Part('Case'); ca.ring([circle(z, .0030, .0030, 6) for z in (-.0075, .0075)], SI); ca.make()
for o in bpy.context.scene.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=GLB, export_format='GLB', use_selection=True, export_yup=True, export_image_format='NONE', export_vertex_color='ACTIVE', export_attributes=False)
bpy.ops.wm.save_as_mainfile(filepath=GLB.replace('.glb', '.blend'))
