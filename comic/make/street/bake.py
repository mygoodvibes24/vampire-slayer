"""Where light falls: from every lamp and every red light a ray to each spot of both walls and of the ground. Kept soft
and small; the shader cuts hard edges out of it. light.png: three strips over each other (left wall, right wall, ground),
along the street. r: lamps, g: red lights, b: for the walls what shines there itself (the wet road mirrors it), for the
ground how close something stands over it."""
import numpy as np
import bpy  # noqa: F401 (it brings mathutils)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image
import kit
Z0, Z1, PX, HIGH, WIDE = -128.0, 76.0, 5.0, 25.6, 25.6  # (= shaders/town.gdshaderinc)


def tree(chunks, leave=("far", "cathedral", "leaf0", "leaf1", "post")):
    P, I = [], []
    for k, m in chunks.items():
        if k in leave: continue
        kinds = np.round(np.array(m.c)[:, 3] * 255)
        i = np.array(m.i).reshape(-1, 3)
        i = i[kinds[i[:, 0]] != kit.GLOW]
        b = len(P)
        P += [tuple(q) for q in m.p]
        I += [tuple(int(b + a) for a in t) for t in i]
    return BVHTree.FromPolygons(P, I)


def light(chunks, lamps, reds, out):
    t = tree(chunks)
    W, H = int((Z1 - Z0) * PX), int(HIGH * PX)
    strips = []
    rng = np.random.default_rng(1)
    for what in ("left", "right", "ground"):
        im = np.zeros((H, W, 3))
        for j in range(H):
            for i in range(W):
                z = Z0 + (i + 0.5) / PX
                a = (j + 0.5) / PX
                if what == "ground":
                    x = a - WIDE / 2
                    p = Vector((x, 0.18 if abs(x) > 9.0 else 0.03, z))
                    n = Vector((0, 1, 0))
                else:
                    s = 1 if what == "left" else -1
                    p = Vector((s * (13.0 - 0.17), a, z))
                    n = Vector((-s, 0, 0))
                for c, lights in ((0, lamps), (1, reds)):
                    for q in lights:
                        d = Vector(q[:3]) - p
                        r = d.length
                        if abs(d.z) > (17 if c == 0 else 9) or r > 19:
                            continue
                        d /= r
                        k = max(d.dot(n), 0.0)
                        if c == 0:
                            k = (0.35 + 0.65 * k) if what != "ground" else k
                            down = d.y  # (a lamp shines downward, less and less to the side)
                            k *= np.clip((down - 0.42) / 0.55, 0, 1) ** 1.4 * 118.0 / (r * r + 14)
                        else:
                            k = (0.3 + 0.7 * k) * q[3] * 5.0 / (r * r + 3)
                        if k < 0.02:
                            continue
                        jit = Vector(rng.uniform(-0.10, 0.10, 3).tolist())
                        hit = t.ray_cast(p + n * 0.02, (Vector(q[:3]) + jit - p).normalized(), r - 0.35)
                        if hit[0] is None:
                            im[j, i, c] += k
                if what == "ground":
                    hit = t.ray_cast(p, n, 2.2)
                    near = t.find_nearest(p + n * 0.35, 1.0)
                    v = 0.0
                    if hit[0] is not None:
                        v = 1.0
                    elif near[0] is not None:
                        v = max(0.0, 1.0 - near[3] / 0.8) * 0.8
                    im[j, i, 2] = v
        strips.append(im)
    # what shines: draw the lit faces of each wall into it
    for m in (chunks[k] for k in chunks if k not in ("far", "cathedral", "leaf0", "leaf1", "post")):
        P, N, Cc = np.array(m.p), np.array(m.n), np.array(m.c)
        i = np.array(m.i).reshape(-1, 3)
        kd = np.round(Cc[:, 3] * 255)
        for tri in i:
            k = kd[tri[0]]
            if k not in (kit.LIT, kit.SHOP_LIT, kit.GLOW) and k < kit.SIGN: continue
            if abs(N[tri[0]][0]) < 0.5 or abs(P[tri[0]][0]) < 11: continue
            q = P[tri]
            v = {kit.LIT: Cc[tri[0]][0] * 0.8, kit.SHOP_LIT: Cc[tri[0]][0], kit.GLOW: 1.0}.get(k, 0.12)
            im = strips[0 if q[0][0] > 0 else 1]
            zz, yy = (q[:, 2] - Z0) * PX, q[:, 1] * PX
            for j in range(max(int(yy.min()), 0), min(int(np.ceil(yy.max())), H)):
                for ii in range(max(int(zz.min()), 0), min(int(np.ceil(zz.max())), W)):
                    im[j, ii, 2] = max(im[j, ii, 2], v)
    a = np.vstack(strips)
    a = np.dstack([np.clip(a[..., 0] / 1.6, 0, 1) ** 0.5, np.clip(a[..., 1] / 1.6, 0, 1) ** 0.5, np.clip(a[..., 2], 0, 1)])
    Image.fromarray((a * 255).round().astype("u1")).save(out)
    print("light", a.shape)
