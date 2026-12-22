"""Dominic's pistol, its magazine, holster, belt pouch and a spent case -> game/assets/characters/dominic/pistol.glb.
All of it modelled here from nothing; no real maker's gun and no marks. Run: <blender python> pistol.py

Written in the game's axes and metres: barrel along +Z, up +Y, the middle of the grip at 0,0,0. Holster and pouch
are where they sit on him at rest (his skeleton's space). Colours are spots of a small palette: the U of every
corner says which (PALETTE in game/scripts/pistol.gd has the same order)."""
import math, os
import bpy, bmesh
from mathutils import Matrix, Vector

STEEL, WORN, GRIP, SILVER, LEATHER, EDGE, BRASS, BLACK = range(8)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/characters/dominic/pistol.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("Pistol")


def b(v):  # game axes -> Blender's
    return Vector((v[0], -v[2], v[1]))


class Part:
    def __init__(self, name):
        self.name, self.bm = name, bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def paint(self, faces, spot):
        # (spread a little within its spot: a face without any size on the picture has no direction for the light)
        for f in faces:
            f.normal_update()
            n = f.normal
            u = n.orthogonal().normalized()
            v = n.cross(u)
            for l in f.loops:
                l[self.uv].uv = ((spot + 0.5 + 0.3 * math.tanh(8 * u.dot(l.vert.co))) / 8.0, 0.5 + 0.4 * math.tanh(8 * v.dot(l.vert.co)))

    def prism(self, pts, x, spot, bevel=0.0, taper=1.0, edge=None):
        """A side outline [(z, y)...] pushed out to x to either side, its long edges broken by `bevel`."""
        c = (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))
        rings = []
        for px, s in ([(-x, taper), (-x + bevel, 1.0), (x - bevel, 1.0), (x, taper)] if bevel else [(-x, 1), (x, 1)]):
            k = s if bevel == 0 or s == taper else 1.0
            grow = 0.0 if abs(px) < x - 1e-6 or not bevel else bevel
            ring = []
            for z, y in pts:
                dz, dy = z - c[0], y - c[1]
                l = math.hypot(dz, dy)
                f = (1 - grow / l) * k if l else 1
                ring.append(self.bm.verts.new(b((px, c[1] + dy * f, c[0] + dz * f))))
            rings.append(ring)
        made = [self.bm.faces.new(rings[0]), self.bm.faces.new(list(reversed(rings[-1])))]
        rim = []
        for r0, r1 in zip(rings, rings[1:]):
            for i in range(len(pts)):
                j = (i + 1) % len(pts)
                f = self.bm.faces.new((r0[i], r1[i], r1[j], r0[j]))
                (rim if len(rings) == 4 and (r0 is rings[0] or r1 is rings[-1]) else made).append(f)
        self.paint(made, spot)
        self.paint(rim, spot if edge is None else edge)

    def box(self, z0, z1, y0, y1, x, spot, bevel=0.0, edge=None):
        self.prism([(z0, y0), (z1, y0), (z1, y1), (z0, y1)], x, spot, bevel, edge=edge)

    def tube(self, z0, z1, y, r, spot, n=10, r1=None, x=0.0, cap=None):
        r1 = r if r1 is None else r1
        a = [self.bm.verts.new(b((x + r * math.cos(t), y + r * math.sin(t), z0))) for t in [2 * math.pi * i / n for i in range(n)]]
        c = [self.bm.verts.new(b((x + r1 * math.cos(t), y + r1 * math.sin(t), z1))) for t in [2 * math.pi * i / n for i in range(n)]]
        fs = [self.bm.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i])) for i in range(n)]
        self.paint(fs + [self.bm.faces.new(list(reversed(a)))], spot)
        self.paint([self.bm.faces.new(c)], spot if cap is None else cap)

    def done(self, smooth=35):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        me.materials.append(mat)
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(smooth))
        o = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(o)
        print(self.name, sum(len(p.vertices) - 2 for p in me.polygons), "triangles")


p = Part("Pistol")
p.prism([(-0.040, 0.030), (0.128, 0.030), (0.134, 0.036), (0.134, 0.050), (-0.046, 0.050), (-0.052, 0.040)], 0.0125, STEEL, 0.002, edge=WORN)  # frame
p.prism([(0.012, 0.034), (0.018, 0.010), (0.004, -0.040), (0.002, -0.078), (-0.050, -0.074), (-0.034, -0.020), (-0.032, 0.020), (-0.044, 0.034)], 0.0145, GRIP, 0.005)
p.prism([(0.006, -0.0775), (0.005, -0.085), (-0.050, -0.081), (-0.049, -0.0735)], 0.0135, WORN, 0.002)  # floor plate
for z0, z1, y0, y1 in [(0.016, 0.068, 0.002, 0.007), (0.063, 0.069, 0.004, 0.032)]:  # guard
    p.box(z0, z1, y0, y1, 0.0045, STEEL)
p.prism([(0.034, 0.030), (0.040, 0.030), (0.036, 0.018), (0.040, 0.010), (0.035, 0.010), (0.030, 0.018)], 0.003, WORN)  # trigger
p.box(0.084, 0.124, 0.022, 0.031, 0.0085, STEEL, 0.002)  # rail
p.tube(0.125, 0.166, 0.0665, 0.0072, WORN, r1=0.0072, cap=BLACK)  # barrel
p.prism([(-0.050, 0.050), (-0.058, 0.060), (-0.062, 0.058), (-0.055, 0.046)], 0.005, WORN)  # hammer
p.done()

s = Part("Slide")
s.prism([(-0.050, 0.050), (0.150, 0.050), (0.154, 0.054), (0.154, 0.074), (0.147, 0.081), (-0.044, 0.081), (-0.050, 0.075)], 0.0138, STEEL, 0.003, edge=WORN)
for i in range(5):  # grooves to pull it by
    s.box(-0.042 + i * 0.007, -0.0385 + i * 0.007, 0.055, 0.076, 0.0146, WORN)
s.box(0.020, 0.052, 0.063, 0.078, 0.0144, BLACK)  # where the case comes out
s.box(0.062, 0.138, 0.0625, 0.0665, 0.0143, SILVER)  # a silver line let into each side
s.box(0.138, 0.146, 0.080, 0.087, 0.0018, SILVER)
for x in (-1, 1):
    s.prism([(-0.042, 0.080), (-0.033, 0.080), (-0.036, 0.087), (-0.042, 0.087)], 0.0026, STEEL)
s.done()

m = Part("Magazine")
m.prism([(0.004, 0.030), (0.000, -0.078), (-0.044, -0.074), (-0.030, 0.030)], 0.0100, WORN, 0.002)
m.prism([(0.006, -0.0775), (0.005, -0.085), (-0.050, -0.081), (-0.049, -0.0735)], 0.0135, STEEL, 0.002)
m.tube(-0.022, 0.004, 0.034, 0.0050, BRASS, 8)
m.tube(0.004, 0.012, 0.034, 0.0050, SILVER, 8, r1=0.0018)
m.done()

c = Part("Case")
c.tube(-0.010, 0.010, 0.0, 0.0050, BRASS, 7, cap=BLACK)
c.done()


def band(part, y, h, cx, cz, rx, rz, out, spot, n=20, a0=0.0, a1=2 * math.pi, tilt=0.0):
    """A strap round a limb."""
    rows = []
    full = abs(a1 - a0 - 2 * math.pi) < 1e-6
    for i in range(n if full else n + 1):
        t = a0 + (a1 - a0) * i / n
        ring = []
        for o, yy in [(0, -h / 2), (out, -h / 2), (out, h / 2), (0, h / 2)]:
            ring.append(part.bm.verts.new(b((cx + (rx + o) * math.cos(t), y + yy + tilt * math.cos(t), cz + (rz + o) * math.sin(t)))))
        rows.append(ring)
    fs = []
    for i in range(len(rows) if full else len(rows) - 1):
        r0, r1 = rows[i], rows[(i + 1) % len(rows)]
        for k in range(4):
            fs.append(part.bm.faces.new((r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k])))
    part.paint(fs, spot)


# the holster on the outside of his left thigh: the pistol hangs in it muzzle down, butt to the rear
h = Part("Holster")
GX, GY, GZ = 0.236, 0.925, 0.020  # the middle of the grip; barrel straight down, the gun's top ahead
def at(z, y):  # a place on the pistol (z along the barrel, y up) -> its side view on him
    return (GZ + y, GY - z)
h.prism([at(0.030, 0.026), at(0.012, 0.050), at(0.004, 0.086), at(0.060, 0.092), at(0.176, 0.088), at(0.184, 0.076), at(0.182, 0.040), at(0.120, 0.020), at(0.066, -0.002), at(0.040, -0.002)], 0.0195, LEATHER, 0.004, edge=EDGE)
for v in h.bm.verts:
    v.co.x += GX
back = [at(-0.030, 0.034), at(-0.030, 0.082), at(0.150, 0.092), at(0.150, 0.016)]
n0 = len(h.bm.verts)
h.prism(back, 0.004, LEATHER, 0.0015, edge=EDGE)
h.prism([(GZ + 0.040, GY + 0.02), (GZ + 0.072, GY + 0.02), (GZ + 0.066, GY + 0.105), (GZ + 0.036, GY + 0.105)], 0.003, LEATHER)
h.bm.verts.ensure_lookup_table()
for v in h.bm.verts[n0:]:
    v.co.x += GX - 0.021 - max(v.co.z - GY, 0) * 0.28
for y, rx in [(0.842, 0.099), (0.768, 0.095)]:
    band(h, y, 0.026, 0.112, 0.036, rx, 0.101, 0.005, LEATHER, tilt=0.004)
h.done()

w = Part("Pouch")
for dx in (-0.017, 0.017):
    n0 = len(w.bm.verts)
    w.prism([(-0.013, -0.040), (0.013, -0.040), (0.013, 0.030), (-0.013, 0.030)], 0.0150, LEATHER, 0.003, edge=EDGE)
    w.prism([(-0.0095, 0.030), (0.0095, 0.030), (0.0095, 0.046), (-0.0095, 0.046)], 0.0105, WORN, 0.002)
    w.bm.verts.ensure_lookup_table()
    for v in w.bm.verts[n0:]:
        v.co.x += dx
w.done()

bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True, export_tangents=True)
