"""What the street and its cars are put together from: flat faces that know their own size, so that the shader can draw an
ink line along every edge (shaders/town.gdshaderinc). Metres, Y up, as in the game.
For every corner: place, normal, COLOR (paint as one sees it, a = kind / 255), UV (metres on the face), UV2 (its size; 0 =
no line on those two edges)."""
import json, struct
import numpy as np

PLAIN, BRICK, GLASS, LIT, IRON, GLOW, SHOP, SHOP_LIT, STONE, FAR, SHUTTER, MANHOLE, GRATE, STRIPES, PAINT, WHEEL_F, WHEEL_R, HEAD, TAIL, CHROME, BLACK, WOOD, AWNING, MIST = range(24)
SIGN = 64  # + its place in the picture of signs


class Frame:
    """A wall one looks at: u to the right, v up, w out of it."""
    def __init__(s, at, u, out):
        s.o, s.u, s.w, s.v = np.array(at, float), np.array(u, float), np.array(out, float), np.array([0, 1.0, 0])

    def at(s, u, v, w=0.0):
        return s.o + s.u * u + s.v * v + s.w * w

    def moved(s, u, v, w=0.0):
        return Frame(s.at(u, v, w), s.u, s.w)

    def turned(s, a):
        """round its own upright, `a` radians to the left"""
        c, d = np.cos(a), np.sin(a)
        return Frame(s.o, s.u * c - s.w * d, s.w * c + s.u * d)


class Mesh:
    def __init__(s):
        s.p, s.n, s.c, s.t, s.s, s.i = [], [], [], [], [], []

    def tris(s):
        return len(s.i) // 3

    def face(s, pts, kind=PLAIN, col=(0.3, 0.3, 0.3), size=None, uv=None, lines=True, normals=None):
        """A flat face of three or four corners, counter-clockwise from its lower left."""
        pts = [np.array(q, float) for q in pts]
        n = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        if np.linalg.norm(n) < 1e-9 and len(pts) == 4:
            n = np.cross(pts[2] - pts[0], pts[3] - pts[0])
        n /= max(np.linalg.norm(n), 1e-9)
        if size is None:
            size = (np.linalg.norm(pts[1] - pts[0]), np.linalg.norm(pts[-1] - pts[0]))
        if uv is None:
            uv = [(0, 0), (size[0], 0), (size[0], size[1]), (0, size[1])][:len(pts)]
            if len(pts) == 3:
                uv = [(0, 0), (size[0], 0), (0, size[1])]
        b = len(s.p)
        if lines is True:
            lines = (1, 1)
        elif lines is False:
            lines = (0, 0)
        for k, q in enumerate(pts):
            s.p.append(q)
            s.n.append(normals[k] if normals else n)
            s.c.append((*col[:3], kind / 255.0))
            s.t.append(uv[k])
            s.s.append((size[0] * lines[0], size[1] * lines[1]))
        s.i += [b, b + 1, b + 2] + ([b, b + 2, b + 3] if len(pts) == 4 else [])

    def rect(s, f, u0, u1, v0, v1, w=0.0, kind=PLAIN, col=(0.3, 0.3, 0.3), lines=True):
        s.face([f.at(u0, v0, w), f.at(u1, v0, w), f.at(u1, v1, w), f.at(u0, v1, w)], kind, col, lines=lines)

    def box(s, f, u0, u1, v0, v1, w0, w1, kind=PLAIN, col=(0.3, 0.3, 0.3), skip="k", top=None, front=None, lines=True, taper=0.0):
        """skip: faces left out: k back, b bottom, t top, l left, r right, f front.  taper: how much narrower its top is"""
        q = lambda u, v, w: f.at(u + (taper if u == u0 else -taper) * (v == v1), v, w - taper * (v == v1) * (w == w1) + taper * (v == v1) * (w == w0) * ("k" not in skip))
        if "f" not in skip: s.face([q(u0, v0, w1), q(u1, v0, w1), q(u1, v1, w1), q(u0, v1, w1)], front or kind, col, lines=lines)
        if "k" not in skip: s.face([q(u1, v0, w0), q(u0, v0, w0), q(u0, v1, w0), q(u1, v1, w0)], kind, col, lines=lines)
        if "l" not in skip: s.face([q(u0, v0, w0), q(u0, v0, w1), q(u0, v1, w1), q(u0, v1, w0)], kind, col, lines=lines)
        if "r" not in skip: s.face([q(u1, v0, w1), q(u1, v0, w0), q(u1, v1, w0), q(u1, v1, w1)], kind, col, lines=lines)
        if "t" not in skip: s.face([q(u0, v1, w1), q(u1, v1, w1), q(u1, v1, w0), q(u0, v1, w0)], top or kind, col, lines=lines)
        if "b" not in skip: s.face([q(u0, v0, w0), q(u1, v0, w0), q(u1, v0, w1), q(u0, v0, w1)], kind, col, lines=lines)

    def bar(s, a, b, wide, kind=IRON, col=(0.06, 0.06, 0.07), deep=None, lines=False, ends=False):
        """A square bar from a to b."""
        a, b = np.array(a, float), np.array(b, float)
        d = b - a
        long = np.linalg.norm(d)
        d /= long
        x = np.cross(d, [0, 1, 0]) if abs(d[1]) < 0.95 else np.cross(d, [0, 0, 1.0])
        x /= np.linalg.norm(x)
        y = np.cross(x, d)
        x, y = x * wide / 2, y * (deep or wide) / 2
        for p, q in ((-x - y, x - y), (x - y, x + y), (x + y, -x + y), (-x + y, -x - y)):
            s.face([a + q, a + p, b + p, b + q], kind, col, lines=lines)
        if ends:
            s.face([a - x - y, a - x + y, a + x + y, a + x - y], kind, col, lines=lines)
            s.face([b - x - y, b + x - y, b + x + y, b - x + y], kind, col, lines=lines)

    def flat_bar(s, a, b, side, kind=IRON, col=(0.05, 0.05, 0.06)):
        """Seen from both sides, no thickness."""
        a, b, x = np.array(a, float), np.array(b, float), np.array(side, float) / 2
        s.face([a - x, a + x, b + x, b - x], kind, col, lines=False)
        s.face([a + x, a - x, b - x, b + x], kind, col, lines=False)

    def lathe(s, at, rings, n=8, kind=PLAIN, col=(0.3, 0.3, 0.3), up=(0, 1, 0), lines=True, smooth=False, kinds=None):
        """rings: [radius, height], from below."""
        at, up = np.array(at, float), np.array(up, float)
        x = np.cross(up, [0, 0, 1.0]) if abs(up[2]) < 0.9 else np.cross(up, [1.0, 0, 0])
        x /= np.linalg.norm(x)
        y = np.cross(up, x)
        ring = lambda r, h, k: at + up * h + (x * np.cos(2 * np.pi * k / n) + y * np.sin(2 * np.pi * k / n)) * r
        for j in range(len(rings) - 1):
            (r0, h0), (r1, h1) = rings[j][:2], rings[j + 1][:2]
            k_ = kinds[j] if kinds else kind
            for k in range(n):
                q = [ring(r0, h0, k), ring(r0, h0, k + 1), ring(r1, h1, k + 1), ring(r1, h1, k)]
                wide = 2 * np.pi * max(r0, r1) / n
                tall = max(np.hypot(r1 - r0, h1 - h0), 1e-4)
                if r1 < 1e-6:
                    q = [q[0], q[1], q[2]]
                elif r0 < 1e-6:
                    q = [q[0], q[2], q[3]]
                nn = None
                if smooth:
                    sl = np.array([h1 - h0, r0 - r1]) / tall
                    nn = []
                    for m in ([k, k + 1, k + 1, k] if len(q) == 4 else ([k, k + 1, k + .5] if r1 < 1e-6 else [k + .5, k + 1, k])):
                        nn.append((x * np.cos(2 * np.pi * m / n) + y * np.sin(2 * np.pi * m / n)) * sl[0] + up * sl[1])
                if len(q) == 4:
                    s.face(q, k_, col, (wide, tall), lines=(0, 1 if lines else 0), normals=nn)
                else:
                    s.face(q, k_, col, (wide, tall), [(0, 0), (wide, 0), (wide / 2, tall)] if r1 < 1e-6 else [(0, 0), (wide, tall), (0, tall)], lines=(0, 1 if lines else 0), normals=nn)

    def disc(s, at, out, r, n=10, kind=PLAIN, col=(0.3, 0.3, 0.3), inner=0.0):
        """Flat and round, facing `out`; its UV runs from -1 to 1 (+2)."""
        at, out = np.array(at, float), np.array(out, float)
        x = np.cross([0, 1.0, 0], out) if abs(out[1]) < 0.9 else np.array([1.0, 0, 0])
        x /= np.linalg.norm(x)
        y = np.cross(out, x)
        b = len(s.p)
        for k in range(n):
            a = 2 * np.pi * k / n
            s.p.append(at + (x * np.cos(a) + y * np.sin(a)) * r)
            s.n.append(out)
            s.c.append((*col[:3], kind / 255.0))
            s.t.append((2 + np.cos(a), 2 + np.sin(a)))
            s.s.append((0, 0))
        for k in range(1, n - 1):
            s.i += [b, b + k, b + k + 1]

    def add(s, o, turn=None, move=(0, 0, 0), paint=None):
        """Another mesh, turned (radians round Y), moved; what is car paint gets `paint`."""
        b = len(s.p)
        R = np.eye(3)
        if turn:
            c, d = np.cos(turn), np.sin(turn)
            R = np.array([[c, 0, d], [0, 1, 0], [-d, 0, c]])
        s.p += [R @ q + move for q in o.p]
        s.n += [R @ q for q in o.n]
        for c in o.c:
            s.c.append((*paint, c[3]) if paint is not None and round(c[3] * 255) == PAINT else c)
        s.t += o.t
        s.s += o.s
        s.i += [b + k for k in o.i]


def write_glb(path, meshes):
    """meshes: {name: Mesh}"""
    blob, views, accs, ms, nodes = b"", [], [], [], []

    def put(a, target, typ, comp, norm=False, ends=False):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob += a.tobytes()
        d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": typ}
        if norm: d["normalized"] = True
        if ends: d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        accs.append(d)
        return len(accs) - 1

    for name, m in meshes.items():
        # (corners that are the same in everything once only)
        rows = np.hstack([np.array(m.p, "f4"), np.array(m.n, "f4"), np.round(np.clip(np.array(m.c), 0, 1) * 255).astype("f4"), np.array(m.t, "f4"), np.array(m.s, "f4")])
        rows, back = np.unique(np.round(rows, 5), axis=0, return_inverse=True)
        i = back.reshape(-1)[np.array(m.i)].astype("u4")
        f4 = lambda a: a.astype("<f4").copy()
        at = {"POSITION": put(f4(rows[:, :3]), 34962, "VEC3", 5126, ends=True), "NORMAL": put(f4(rows[:, 3:6]), 34962, "VEC3", 5126),
            "COLOR_0": put(rows[:, 6:10].astype("u1").copy(), 34962, "VEC4", 5121, True), "TEXCOORD_0": put(f4(rows[:, 10:12]), 34962, "VEC2", 5126), "TEXCOORD_1": put(f4(rows[:, 12:14]), 34962, "VEC2", 5126)}
        ms.append({"name": name, "primitives": [{"attributes": at, "indices": put(i, 34963, "SCALAR", 5125)}]})
        nodes.append({"name": name, "mesh": len(ms) - 1})
    blob += b"\0" * (-len(blob) % 4)
    js = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": ms, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + blob)
