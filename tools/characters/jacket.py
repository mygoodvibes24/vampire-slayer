"""Stage 2: the jacket. Cut from the body's own surface (so it has loops where he bends), eased off it,
sewn longer than the arms and back it covers, and dropped as cloth so the folds are real."""
import json, time
from common import *
from cut import *

load("body.blend")
base = bpy.data.objects["Base"]
J = {k: np.array(x) for k, x in json.loads(bpy.context.scene["joints"]).items()}
V = coords(base.data)
gi = base.vertex_groups["body"].index
inb = np.array([any(g.group == gi for g in x.groups) for x in base.data.vertices])
BF = [f for f in polys(base.data) if all(inb[i] for i in f)]
skin_v, skin_f, skin_src = clip(V, BF, lambda p: np.ones(len(p)))
skin = Surface(skin_v, skin_f)

HEM = 1.030  # a jacket to the waist: the band sits on the belt


def arm_t(p):
    return along_arm(p, J)


def keep(p):
    t, d = arm_t(p)
    hem = p[:, 2] - HEM
    # the collar's seam: a slanted plane, low in front, high behind, cut only close to the neck
    plane = 1.500 + (p[:, 1] + 0.100) * 0.43 - p[:, 2]
    round_ = (np.hypot(p[:, 0] / 0.094, (p[:, 1] + 0.030) / 0.105) - 1.0) * 0.09
    neck = np.maximum(plane, round_)
    neck = np.where(p[:, 2] > 1.61, -1.0, neck)
    onarm = (np.abs(p[:, 0]) > 0.26) & (d < 0.12)
    hem = np.where(onarm, 1.0, hem)
    cuff = np.where(onarm, 1.985 - t, 1.0)
    cuff = np.where((np.abs(p[:, 0]) > 0.40) & (t > 1.985), -1.0, cuff)
    return np.minimum(np.minimum(hem, neck), cuff * 0.25)


def front(p):
    """Half the opening in front, by height."""
    z = p[:, 2]
    w = np.interp(z, [1.03, 1.10, 1.30, 1.45, 1.53], [0.074, 0.070, 0.066, 0.060, 0.052])
    w = w + np.where(p[:, 0] > 0, 0.006, -0.004)  # one side hangs a little wider
    return np.where(p[:, 1] < -0.02, np.abs(p[:, 0]) - w, 1.0)


v, f, src = clip(V, BF, keep)
v, f, _ = clip(v, f, front)
print("jacket faces", len(f), "tris", sum(len(x) - 2 for x in f))
n0 = len(v)
t, d = arm_t(v)
arm = sstep(0.17, 0.25, np.abs(v[:, 0])) * (d < 0.13)
e = edge_list(f)
bv, be = border(f)
isb = np.zeros(n0, bool); isb[bv] = True
n = vnormals(v, f)
# ease: snug on the shoulders, room round the waist and the forearm
z = v[:, 2]
ease = 0.013 + 0.006 * sstep(1.42, 1.25, z) * (1 - arm) + 0.004 * arm * sstep(0.2, 0.9, t) + 0.003 * sstep(1.0, 1.6, t) * arm
ease -= 0.004 * sstep(1.42, 1.50, z) * (1 - arm)
p = v + n * ease[:, None]
free = np.where(isb, 0.0, 1.0)
bs = smooth(p, be, 0.5, 4)  # edges: smoothed along themselves only
p[bv] = bs[bv]
for i in range(10):
    p = smooth(p, e, 0.5, 3, free)
    p = skin.clear(p, ease * 0.92)
hemv = isb & (np.abs(p[:, 2] - HEM) < 0.03) & (arm < 0.5)
p[hemv, 2] = HEM
# cuffs: round, just wider than the wrist
for s in (-1, 1):
    a, b = J["l-elbow"] * [s, 1, 1], J["l-hand"] * [s, 1, 1]
    ax = (b - a) / np.linalg.norm(b - a)
    tt, _ = arm_t(p)
    m = (p[:, 0] * s > 0.3)
    k = (sstep(1.70, 1.90, tt) * m)[:, None]
    c = a + ((p - a) @ ax)[:, None] * ax
    r = p - c
    rr = np.linalg.norm(r, axis=1)[:, None]
    p = p + k * (c + r / np.maximum(rr, 1e-6) * (0.55 * 0.043 + 0.45 * np.clip(rr, 0.034, 0.05)) - p)
low = new_mesh("JacketLow", p, f)
tag = low.data.attributes.new("arm", "FLOAT", "POINT"); tag.data.foreach_set("value", arm.astype(np.float32))

high = low.copy(); high.data = low.data.copy(); high.name = "JacketHigh"
bpy.context.scene.collection.objects.link(high)
subdivide(high, 2)
hv = coords(high.data); hf = polys(high.data)
print("high", len(hv))
t, d = arm_t(hv)
arm = sstep(0.19, 0.27, np.abs(hv[:, 0])) * (d < 0.13)
# cut longer than he is: sleeves 12 %, back 8 % between the yoke and the hem band
rest = hv.copy()
side = np.sign(hv[:, 0])
ax1 = (J["l-elbow"] - J["l-shoulder"]); L1 = np.linalg.norm(ax1); ax1 = ax1 / L1
ax2 = (J["l-hand"] - J["l-elbow"]); L2 = np.linalg.norm(ax2); ax2 = ax2 / L2
grow = lambda tt: (np.clip(tt, 0, 1) * L1 * 0.10)[:, None] * ax1 + (np.clip(tt - 1, 0, 1) * L2 * 0.13)[:, None] * ax2
g = grow(t) * arm[:, None]
g[:, 0] *= side
rest += g
rest[:, 2] -= (np.clip(1.44 - hv[:, 2], 0, 0.42) * 0.08) * (1 - arm)
rest[:, 0] += (hv[:, 0] * 0.06) * (1 - arm)
hb, hbe = border(hf)
pin = np.zeros(len(hv))
z = hv[:, 2]
pin = np.maximum(pin, sstep(HEM + 0.045, HEM + 0.030, z) * (arm < 0.5))              # hem band
pin = np.maximum(pin, 0.6 * sstep(1.485, 1.52, z) * (arm < 0.5))      # shoulders and neck
pin = np.maximum(pin, sstep(1.84, 1.88, t) * (arm > 0.5))              # cuffs
edge = np.zeros(len(hv)); edge[hb] = 1
pin = np.maximum(pin, 0.9 * edge)
body = new_mesh("Skin", skin_v, skin_f)
t0 = time.time()
r = drape(high, body, rest, pin, frames=22, gravity=0.10, stiff=25, bend=0.35, gap=0.006)
print("drape", round(time.time() - t0, 1), "s; moved", np.linalg.norm(r - hv, axis=1).max())
r = smooth(r, edges_of(high.data), 0.4, 2, 1 - pin)
set_coords(high.data, r)
save("jacket.blend")
