"""The lair after its bake -> raw geometry (tools/ride/make_scene.gd turns it into game/assets/ride/lair.res) and pictures.
  python pack.py BAKEDIR"""
import sys, os, json
import numpy as np
from PIL import Image
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, "../club")); sys.path.insert(0, here)
import lair, papers as pics
from kit import *

bake, out = sys.argv[1], os.path.join(here, "../../game/assets/ride")
MOVE = -1300.0
enc = lambda a, top=8.0: Image.fromarray((np.sqrt(np.clip(a / top, 0, 1)) * 255 + .5).astype("u1"))
k = lair.lair()
d = np.load(os.path.join(bake, "lair.npz"))
size = int(d["size"])
for i in range(2):
    enc(d["lm%d" % i]).save(os.path.join(out, "lair_light%d.jpg" % i), quality=92, subsampling=0)
    enc(d["env%d" % i].clip(0, 8)).save(os.path.join(out, "lair_env%d.jpg" % i), quality=92)
pics.make(os.path.join(out, "papers.jpg"))
blob, head = [], []


def geo(rows):
    P, N, C, U, K, I = [], [], [], [], [], []
    for (p, tint, kind, gloss), (x, y, w, h, turn) in rows:
        b = len(P)
        n = np.cross(p[1] - p[0], p[2] - p[0]) + np.cross(p[2] - p[0], p[3] - p[0])
        L = np.linalg.norm(n)
        if L < 1e-9:
            continue
        P += [q + V(0, 0, MOVE) for q in p]
        N += [n / L] * 4
        if kind == lair.PIC:
            u0, v0, u1, v1 = pics.AT[tint[1]]
            C += [[a / 255, c / 255, 0, 1] for a, c in ((u0, v1), (u1, v1), (u1, v0), (u0, v0))]
        else:
            C += [[*np.sqrt(np.clip(tint, 0, 1)), 1]] * 4
        a, bb, c, e = [(x + .5, y + .5), (x + w - .5, y + .5), (x + w - .5, y + h - .5), (x + .5, y + h - .5)]
        U += [(u / size, v / size) for u, v in ([bb, c, e, a] if turn else [a, bb, c, e])]
        K += [(kind, gloss)] * 4
        I += [b, b + 2, b + 1, b, b + 3, b + 2]
    return P, N, C, U, K, I


rows = list(zip(k.solid, d["rects"]))
a, b = k.leaf
G, GC, GK, GI = [], [], [], []
for (p, col, vis, light, px, mode, phase) in k.glows:
    q = len(G)
    G += [c + V(0, 0, MOVE) for c in p]
    GC += [[*np.clip(col, 0, 1), min(vis / 10, 1)]] * 4
    GK += [(mode, phase)] * 4
    GI += [q, q + 2, q + 1, q, q + 3, q + 2]
for part in (rows[:a] + rows[b:], rows[a:b]):
    P, N, C, U, K, I = geo(part)
    head.append({"v": len(P), "i": len(I)})
    for x, t in ((P, "f4"), (N, "f4"), (C, "f4"), (U, "f4"), (K, "f4"), (I, "i4")):
        blob.append(np.asarray(x, t).tobytes())
head.append({"v": len(G), "i": len(GI)})
for x, t in ((G, "f4"), (GC, "f4"), (GK, "f4"), (GI, "i4")):
    blob.append(np.asarray(x, t).tobytes())
open(os.path.join(bake, "lair.bin"), "wb").write(b"".join(blob))
json.dump(head, open(os.path.join(bake, "lair.json"), "w"))
print([(h["v"], h["i"] // 3) for h in head])
