"""Puts the baked rooms together for the game: geometry (raw, make_scene.gd turns it into meshes), light maps, the light
people stand in, what mirrors, and club_plan.gd with the boxes to bump into and the marks.
  python pack.py BAKEDIR"""
import sys, os, json
import numpy as np
from PIL import Image, ImageFilter
import rooms, pics
from kit import *

here = os.path.dirname(os.path.abspath(__file__))
bake = sys.argv[1]
out = os.path.join(here, "../../game/assets/club")
TOP = 8.0 # what white is in the maps
enc = lambda a, top=TOP: Image.fromarray((np.sqrt(np.clip(a / top, 0, 1)) * 255 + .5).astype("u1"))
N = 256
people = [np.zeros((N, N, 3)) for _ in range(4)]
head, blob = [], []
plan = {}


def put(a, t):
    blob.append(np.asarray(a, t).tobytes())


def grow(a, on):
    """Values outwards from where there are some, so that nothing dark bleeds in at a wall."""
    a, on = a.copy(), on.copy()
    for _ in range(4):
        s, n = np.zeros_like(a), np.zeros(on.shape)
        for d in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            s += np.roll(a * on[..., None], d, (0, 1))
            n += np.roll(on, d, (0, 1))
        new = (~on) & (n > 0)
        a[new] = s[new] / n[new][:, None]
        on |= new
    return a, on


for make in rooms.ALL:
    k = make()
    d = np.load(os.path.join(bake, k.name + ".npz"))
    size = int(d["size"])
    two = "lm1" in d
    for i in range(2 if two else 1):
        enc(d["lm%d" % i]).save(os.path.join(out, "%s_light%d.jpg" % (k.name, i)), quality=93, subsampling=0)
        enc(d["env%d" % i].clip(0, 8)).save(os.path.join(out, "%s_env%d.jpg" % (k.name, i)), quality=92)
    # geometry
    P, C, U, K, I, nrm = [], [], [], [], [], []
    for (p, tint, kind, gloss), (x, y, w, h, turn) in zip(k.solid, d["rects"]):
        b = len(P)
        n = np.cross(p[1] - p[0], p[2] - p[0]) + np.cross(p[2] - p[0], p[3] - p[0])
        L = np.linalg.norm(n)
        if L < 1e-9:
            continue
        P += list(p)
        nrm += [n / L] * 4
        C += [[*np.sqrt(np.clip(tint, 0, 1)), 1]] * 4
        a, bb, c, e = [(x + .5, y + .5), (x + w - .5, y + .5), (x + w - .5, y + h - .5), (x + .5, y + h - .5)]
        # (the bake's v runs up in Blender and is turned back there: a is at the top of the picture's rectangle here)
        q = [bb, c, e, a] if turn else [a, bb, c, e]
        U += [(u / size, v / size) for u, v in q]
        K += [(kind, gloss)] * 4
        I += [b, b + 2, b + 1] + ([] if np.allclose(p[2], p[3]) else [b, b + 3, b + 2])
    G, GC, GU, GK, GI = [], [], [], [], []
    for (p, col, vis, light, px, mode, phase) in k.glows:
        if vis <= 0 or np.linalg.norm(np.cross(p[2] - p[0], p[3] - p[1])) < 1e-9:
            continue
        b = len(G)
        G += list(p)
        GC += [[*np.clip(col, 0, 1), min(vis / 10, 1)]] * 4
        x, y, w, h = pics.AT[px or "white"]
        if not px:
            x, y, w, h = x + 8, y + 8, 12, 12
        GU += [(x / 1024, (y + h) / 1024), ((x + w) / 1024, (y + h) / 1024), ((x + w) / 1024, y / 1024), (x / 1024, y / 1024)]
        GK += [(mode, phase)] * 4
        GI += [b, b + 2, b + 1, b, b + 3, b + 2]
    head.append({"name": k.name, "v": len(P), "i": len(I), "gv": len(G), "gi": len(GI)})
    put(P, "f4"); put(nrm, "f4"); put(C, "f4"); put(U, "f4"); put(K, "f4"); put(I, "i4")
    put(G, "f4"); put(GC, "f4"); put(GU, "f4"); put(GK, "f4"); put(GI, "i4")
    # people
    sp = d["spots"]
    for i in range(2):
        p = d["probe%d" % (i if two else 0)]
        mean = p.mean(1)
        lum = p @ np.array([.3, .5, .2])
        way = np.stack([lum[:, 0] - lum[:, 1], lum[:, 2] - lum[:, 3], lum[:, 4] - lum[:, 5]], 1) / (2 * lum.mean(1)[:, None] + 1e-5)
        m, w, on = np.zeros((N, N, 3)), np.zeros((N, N, 3)), np.zeros((N, N), bool)
        m[sp[:, 1], sp[:, 0]], w[sp[:, 1], sp[:, 0]], on[sp[:, 1], sp[:, 0]] = mean, way, True
        m, o2 = grow(m, on)
        w, _ = grow(w, on)
        for _ in range(2): # soften the noise
            for a in (m, w):
                pad = np.pad(a, ((1, 1), (1, 1), (0, 0)), "edge")
                g = (pad[:-2] + 2 * pad[1:-1] + pad[2:]) / 4
                g = (g[:, :-2] + 2 * g[:, 1:-1] + g[:, 2:]) / 4
                a[on] = g[on]
        people[i * 2][o2] = m[o2]
        people[i * 2 + 1][o2] = w[o2]
    lo = {"box": [k.x0, k.x1, k.z0, k.z1, k.h], "two": two, "holes": [list(h) for h in k.holes], "marks": k.marks, "cols": [[round(float(v), 3) for v in c] for c in k.cols]}
    plan[k.name] = lo
pic = np.zeros((2 * N, 2 * N, 3), "u1")
for i in range(2):
    pic[:N, i * N:(i + 1) * N] = np.asarray(enc(people[i * 2], 4.0))
    pic[N:, i * N:(i + 1) * N] = np.clip(people[i * 2 + 1] * .25 + .5, 0, 1) * 255
Image.fromarray(pic).save(os.path.join(out, "people_light.png"))
with open(os.path.join(bake, "rooms.bin"), "wb") as f:
    f.write(b"".join(blob))
json.dump(head, open(os.path.join(bake, "rooms.json"), "w"))


def gd(v):
    if isinstance(v, dict):
        return "{" + ", ".join('"%s": %s' % (a, gd(b)) for a, b in v.items()) + "}"
    if isinstance(v, tuple) and len(v) == 3:
        return "Vector3(%s)" % ", ".join("%.3f" % float(c) for c in v)
    if isinstance(v, (list, tuple)):
        return "[" + ", ".join(gd(c) for c in v) + "]"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return '"%s"' % v
    return "%g" % float(v)


with open(os.path.join(here, "../../game/scripts/club_plan.gd"), "w") as f:
    f.write("extends RefCounted\n## Made by tools/club/pack.py: do not change by hand. The rooms of The Lantern: box (x0, x1, z0, z1, height), the ways\n## through the walls [side, from, to, height], marks, and the boxes to bump into [middle, size, turn, layer].\n\nconst ROOMS := {\n")
    for n, r in plan.items():
        f.write('\t"%s": {\n' % n + "".join('\t\t"%s": %s,\n' % (a, gd(b)) for a, b in r.items()) + "\t},\n")
    f.write("}\n")
print("rooms.bin", os.path.getsize(os.path.join(bake, "rooms.bin")), {f: os.path.getsize(os.path.join(out, f)) // 1000 for f in sorted(os.listdir(out)) if f.endswith(("jpg", "png"))})
