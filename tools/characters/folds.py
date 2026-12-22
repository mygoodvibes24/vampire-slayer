"""Stage 3: the folds. The cloth simulation gives how the clothes hang; the creases a man wears into them
are put in here, where he bends: elbows, armpits, waist, knees, crotch, and the stack on his boots."""
import json
from common import *
from cut import *

load("body.blend")
J = {k: np.array(x) for k, x in json.loads(bpy.context.scene["joints"]).items()}


def bring(file, *names):
    with bpy.data.libraries.load(os.path.join(OUT, file)) as (src, dst):
        dst.objects = list(names)
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
    return dst.objects


def jacket(ob):
    subdivide(ob, 1)
    v, n = coords(ob.data), normals(ob.data)
    e = edges_of(ob.data)
    t, d = along_arm(v, J)
    arm = sstep(0.18, 0.25, np.abs(v[:, 0])) * (d < 0.13)
    a1 = J["l-elbow"] - J["l-shoulder"]; L1 = np.linalg.norm(a1); a1 /= L1
    a2 = J["l-hand"] - J["l-elbow"]; L2 = np.linalg.norm(a2); a2 /= L2
    q = v.copy(); q[:, 0] = np.abs(q[:, 0])
    ang = np.zeros(len(v))
    for ax, o, m in ((a1, J["l-shoulder"], t <= 1), (a2, J["l-elbow"], t > 1)):
        c = q - o; c -= (c @ ax)[:, None] * ax
        fw = np.array([0, -1.0, 0]); fw -= ax * (fw @ ax); fw /= np.linalg.norm(fw)
        ang = np.where(m, np.arctan2(c @ np.cross(ax, fw), c @ fw), ang)  # 0: the front, where the elbow closes
    al = np.clip(t, 0, 1) * L1 + np.clip(t - 1, 0, 1) * L2
    inner = 0.5 + 0.5 * np.cos(ang)
    s = np.where(v[:, 0] > 0, 0.7, 0.0)
    f = buckle(al, ang + s, 0.040, 2, v + s[:, None], 1.0) * 0.0062 * np.exp(-((t - 1.03) / 0.20) ** 2) * (0.30 + 0.70 * inner)
    f += buckle(al, ang + s, 0.046, 2, v + s[:, None], 2.0) * 0.0046 * np.exp(-((t - 1.66) / 0.17) ** 2)
    f += buckle(al, ang + s, 0.062, 2, v + s[:, None], 3.0, 1.2) * 0.0030 * np.exp(-((t - 0.50) / 0.26) ** 2)
    f *= arm * sstep(1.90, 1.84, t)
    z = v[:, 2]
    ta = np.arctan2(v[:, 0], -v[:, 1] - 0.03)
    env = sstep(1.075, 1.105, z) * sstep(1.32, 1.15, z) * (0.35 + 0.65 * np.abs(np.sin(ta)) ** 1.5)
    f += buckle(z, ta, 0.047, 5, v, 4.0, 2.0, 0.6) * 0.0058 * env * (1 - arm)
    # pulls that run from the armpits to the shoulder blades and the chest, and long ones down the back
    dx, dz = np.abs(v[:, 0]) - 0.20, z - 1.355
    r = np.hypot(dx, dz)
    ray = np.arctan2(dz, -dx) * 1.7 + noise3(v, 0.10, 9) * 1.3 + s * 0.6
    w = np.sqrt(1.0 - np.abs((ray % 1.0) * 2 - 1)) * 2 - 1.25
    f += 0.0038 * w * np.clip(0.6 + 1.3 * noise3(v, 0.11, 31), 0, 1.2) * np.exp(-((r - 0.055) / 0.060) ** 2) * (1 - 0.6 * arm)
    long_ = noise3(v * [1.0, 1.0, 0.28], 0.040, 12)
    f += 0.0042 * long_ * sstep(1.12, 1.25, z) * sstep(1.50, 1.38, z) * (1 - arm)
    f += 0.0020 * noise3(v, 0.030, 21)
    b, _ = border(polys(ob.data))
    quiet = np.zeros(len(v)); quiet[b] = 1
    quiet = np.clip(smooth(quiet, e, 0.9, 10) * 3, 0, 1)
    f *= 1 - 0.8 * quiet
    r = v + n * smooth(f, e, 0.5, 2)[:, None]
    # a stitched band at the hem and at the cuffs draws the leather in
    r -= n * (0.0035 * np.exp(-((z - 1.074) / 0.007) ** 2) * (1 - arm) + 0.0030 * np.exp(-((t - 1.865) / 0.025) ** 2) * arm)[:, None]
    set_coords(ob.data, r)


def trousers(ob):
    subdivide(ob, 1)
    v, n = coords(ob.data), normals(ob.data)
    e = edges_of(ob.data)
    z = v[:, 2]
    kx = np.interp(z, [0.10, 0.563, 0.95], [0.202, 0.152, 0.11])
    ang = np.arctan2((np.abs(v[:, 0]) - kx), -v[:, 1] - 0.02)  # 0: the front
    back = 0.5 - 0.5 * np.cos(ang)
    s = np.where(v[:, 0] > 0, 0.0, 0.9)
    p = v + s[:, None]
    f = buckle(z, ang + s, 0.043, 2, p, 3.0, 1.1, 0.8) * 0.0085 * sstep(0.135, 0.17, z) * np.exp(-(np.maximum(z - 0.17, 0) / 0.11) ** 2)
    f += buckle(z, ang + s, 0.048, 2, p, 4.0, 1.1, 0.8) * 0.0062 * np.exp(-((z - 0.56) / 0.085) ** 2) * (0.25 + 0.75 * back)
    f += buckle(z, ang + s, 0.075, 2, p, 6.0, 1.6, 0.8) * 0.0030 * (np.exp(-((z - 0.38) / 0.10) ** 2) + np.exp(-((z - 0.74) / 0.10) ** 2))
    dx, dz = np.abs(v[:, 0]) - 0.01, z - 0.87
    r = np.hypot(dx, dz)
    ray = np.arctan2(dz, dx) * 1.7 + noise3(v, 0.10, 6) * 1.3 + s * 0.5
    w = np.sqrt(1.0 - np.abs((ray % 1.0) * 2 - 1)) * 2 - 1.25
    f += 0.0042 * w * np.clip(0.6 + 1.3 * noise3(v, 0.11, 32), 0, 1.2) * np.exp(-((r - 0.085) / 0.06) ** 2)
    f += 0.0024 * noise3(v, 0.035, 22) * sstep(1.03, 0.98, z)
    f *= sstep(1.045, 1.02, z)
    set_coords(ob.data, v + n * smooth(f, e, 0.5, 2)[:, None])


jh, jl = bring("jacket.blend", "JacketHigh", "JacketLow")
th, tl = bring("trousers.blend", "TrousersHigh", "TrousersLow")
skin = bring("jacket.blend", "Skin")
jacket(jh)
trousers(th)
for hi, lo in ((jh, jl), (th, tl)):
    # subdivision keeps the first vertices: the game mesh takes its places from the folded one
    # (a little smoothed, so the coarse mesh does not catch single ridges)
    k = len(lo.data.vertices)
    co = smooth(coords(hi.data), edges_of(hi.data), 0.5, 6)
    set_coords(lo.data, co[:k])
save("folds.blend")
