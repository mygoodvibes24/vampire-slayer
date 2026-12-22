"""Stage 2: dark work trousers, made the way the jacket is."""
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
skin_v, skin_f, _ = clip(V, BF, lambda p: np.ones(len(p)))
# trousers bridge the cleft and the crotch instead of following them
sm = smooth(skin_v, edge_list(skin_f), 0.5, 60, sstep(0.075, 0.03, np.abs(skin_v[:, 0])) * sstep(0.78, 0.86, skin_v[:, 2]) * sstep(1.10, 1.02, skin_v[:, 2]))
out = np.einsum("ij,ij->i", sm - skin_v, vnormals(skin_v, skin_f))
skin_v = np.where((out > 0)[:, None], sm, skin_v)
skin = Surface(skin_v, skin_f)
TOP, HEM = 1.085, 0.125


def keep(p):
    a = np.minimum(TOP - p[:, 2] + np.where(p[:, 1] > 0, 0.012, 0) , p[:, 2] - HEM)
    return np.where(np.abs(p[:, 0]) > 0.33, -1.0, a)


v, f, _ = clip(V, BF, keep)
print("trousers faces", len(f))
e = edge_list(f)
bv, be = border(f)
isb = np.zeros(len(v), bool); isb[bv] = True
n = vnormals(v, f)
z = v[:, 2]
ease = np.interp(z, [0.10, 0.30, 0.50, 0.75, 0.95, 1.08], [0.030, 0.028, 0.026, 0.021, 0.015, 0.012])
p = v + n * ease[:, None]
p[bv] = smooth(p, be, 0.5, 6)[bv]
free = np.where(isb, 0.0, 1.0)
for i in range(12):
    p = smooth(p, e, 0.5, 3, free)
    p = skin.clear(p, ease * 0.92)
# hems: round, level, a little lower at the heel
hem = isb & (p[:, 2] < 0.3)
for s in (-1, 1):
    m = hem & (p[:, 0] * s > 0)
    c = p[m].mean(0)
    a = np.arctan2(p[m, 1] - c[1], p[m, 0] - c[0])
    p[m, 0] = c[0] + np.cos(a) * 0.054
    p[m, 1] = c[1] - 0.004 + np.sin(a) * 0.074
    p[m, 2] = 0.118 - 0.020 * np.sin(a)
low = new_mesh("TrousersLow", p, f)
high = low.copy(); high.data = low.data.copy(); high.name = "TrousersHigh"
bpy.context.scene.collection.objects.link(high)
subdivide(high, 2)
hv = coords(high.data); hf = polys(high.data)
z = hv[:, 2]
rest = hv.copy()
rest[:, 2] -= np.clip(0.98 - z, 0, 0.42) * 0.05 + np.clip(0.58 - z, 0, 0.5) * 0.07  # breaks over the boot, slack at the knee
hb, _ = border(hf)
pin = np.maximum(sstep(1.035, 1.055, z), sstep(0.150, 0.135, z))
pin[hb] = 1
bv_, bf_, _ = clip(skin_v, skin_f, lambda q: q[:, 2] - 0.16)  # inside the boots the leg does not matter
body = new_mesh("Skin", bv_, bf_)
t0 = time.time()
r = drape(high, body, rest, pin, frames=22, gravity=0.12, stiff=20, bend=0.5, gap=0.005)
print("drape", round(time.time() - t0, 1), "moved", np.linalg.norm(r - hv, axis=1).max())
r = smooth(r, edges_of(high.data), 0.4, 1, 1 - pin)
set_coords(high.data, r)
save("trousers.blend")
