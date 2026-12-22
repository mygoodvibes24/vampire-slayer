"""Stage 2: work boots, modelled here from nothing but the size of his feet. The left one; the right is its mirror."""
from common import *
from cut import *

fresh()
SEG = 16
PIV = np.array([-0.052, 0.150])  # y, z: the crease in front of the ankle; the rings turn round it
SOLE = 0.026


def width(y, z):
    """Half the boot's width at a height, and its middle."""
    ball = np.interp(y, [-0.246, -0.235, -0.215, -0.18, -0.14, -0.10, -0.05, 0.0, 0.04, 0.066], [0.012, 0.028, 0.042, 0.050, 0.0525, 0.050, 0.043, 0.039, 0.037, 0.022])
    leg = np.interp(z, [0.10, 0.14, 0.20, 0.30], [0.040, 0.041, 0.043, 0.050])
    mix = float(sstep(0.075, 0.13, z))
    mid = np.interp(y, [-0.246, -0.20, -0.14, -0.05, 0.05], [0.196, 0.204, 0.211, 0.209, 0.203])
    return ball * (1 - mix) + leg * mix, mid * (1 - mix) + 0.2045 * mix


rings = []
top = lambda y: np.interp(y, [-0.246, -0.240, -0.225, -0.20, -0.17, -0.13, -0.09, -0.052], [0.050, 0.062, 0.073, 0.0775, 0.081, 0.096, 0.122, 0.150])
for y in [-0.243, -0.236, -0.222, -0.198, -0.170, -0.142, -0.112, -0.082]:
    rings.append((np.array([y, float(top(y))]), np.array([y, SOLE])))
for a in np.radians([0, 22, 45, 62, 78]):
    d = np.array([math.sin(a), -math.cos(a)])
    k = min([x for x in ((SOLE - PIV[1]) / d[1] if d[1] < -1e-3 else 9, (0.064 - PIV[0]) / d[0] if d[0] > 1e-3 else 9)])
    if a > 0.6:
        k = min(k, {45: 0.152, 62: 0.131, 78: 0.118}[round(math.degrees(a))])
    rings.append((PIV + d * 0.0, PIV + d * k))
for z, f, b in [(0.158, -0.056, 0.056), (0.175, -0.060, 0.053), (0.195, -0.063, 0.053), (0.215, -0.066, 0.055)]:
    rings.append((np.array([f, z]), np.array([b, z])))
v, uv_v = [], []
for i, (a, b) in enumerate(rings):
    for j in range(SEG):
        ph = 2 * math.pi * (j + 0.5) / SEG  # the seam lies under the sole / at the heel
        c, s = math.cos(ph), math.sin(ph)
        e = 0.72 if i < 11 else 0.92
        along = 0.5 + 0.5 * math.copysign(abs(c) ** e, c)  # 1 at the sole/heel, 0 on top
        p = a + (b - a) * along
        w, m = width(*p)
        lift = 1.0 if i < 8 else 1.0
        low_edge = 1.0 - 0.10 * sstep(0.80, 1.0, along) * (i < 11)
        v.append((m + w * math.copysign(abs(s) ** (0.80 if i < 11 else 0.95), s) * low_edge * lift, p[0], p[1]))
f, uv = [], []
R = len(rings)
for i in range(R - 1):
    for j in range(SEG - 1 + 1):
        k = (j + 1) % SEG
        f.append((i * SEG + j, i * SEG + k, (i + 1) * SEG + k, (i + 1) * SEG + j))
f.append(tuple(range(SEG))[::-1])
v = np.array(v)
upper = new_mesh("BootLow", v, f)

# the sole: an outline a little wider than the boot, a heel, a tread that lifts at the toe
out = []
ys = np.concatenate([np.linspace(0.069, -0.246, 13), np.linspace(-0.251, -0.251, 1)])
right, left = [], []
for y in ys:
    w, m = width(float(np.clip(y, -0.2455, 0.066)), 0.03)
    right.append((m + w * 0.98 + 0.0035, y)); left.append((m - w * 0.98 - 0.0035, y))
line = right + left[::-1]
n = len(line)
sv, sf = [], []
lev = [0.0335, 0.027, 0.0]
for li, z in enumerate(lev):
    for (x, y) in line:
        up = 0.012 * float(sstep(-0.15, -0.25, y))
        heel = 0.0 if li < 2 else (0.006 if -0.085 < y < -0.01 else 0.0)
        sv.append((x if li else x - 0.002 * np.sign(x - 0.205), y, z + up * (1 if li == 2 else 0.55) + heel))
for li in range(2):
    for j in range(n):
        k = (j + 1) % n
        sf.append((li * n + j, li * n + k, (li + 1) * n + k, (li + 1) * n + j))
half = len(right)
for j in range(half - 1):  # the tread
    a, b = 2 * n + j, 2 * n + j + 1
    c, d = 2 * n + (n - 1 - j - 1), 2 * n + (n - 1 - j)
    sf.append((a, d, c, b))
    sf.append((j, j + 1, n - 1 - j - 1, n - 1 - j))
sole = new_mesh("SoleLow", np.array(sv), sf)
import bmesh
for o in (upper, sole):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
hi = upper.copy(); hi.data = upper.data.copy(); hi.name = "BootHigh"; bpy.context.scene.collection.objects.link(hi)
subdivide(hi, 3)
print("boot tris", sum(len(p.vertices) - 2 for o in (upper, sole) for p in o.data.polygons))
save("boots.blend")
