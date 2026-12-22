"""What every vampire is made with: the figure, clothes that come with a fitting file, pieces cut from the skin."""
import os, sys, json, glob
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from common import *
from cut import *
import rig

ASSETS = os.path.join(PACKS, "makehuman_system_assets")
done = {}


class Figure:
    """The base mesh shaped to one person: v (19158 places), faces, first picture places, joints, bones' weights."""
    def __init__(s, C):
        HumanService, _, Loc = mpfb()
        fresh()
        mpfb()
        b = HumanService.create_human(scale=0.1, macro_detail_dict=C["macro"], feet_on_ground=True)
        me = b.data
        kb = me.shape_keys.key_blocks

        def co(k):
            a = np.empty(len(me.vertices) * 3, np.float32); k.data.foreach_get("co", a); return a.reshape(-1, 3).astype(float)
        base = co(kb[0]); v = base.copy()
        for k in list(kb)[1:]:
            v += (co(k) - base) * k.value
        data = Loc.get_mpfb_data("targets")
        for name, k in C["targets"].items():
            for n in ([name.replace("/*-", "/l-"), name.replace("/*-", "/r-")] if "/*-" in name else [name]):
                p = os.path.join(data, n + ".target.gz")
                if not os.path.exists(p):
                    p = (glob.glob(os.path.join(PACKS, "*", "targets", "*", n.split("/")[1] + ".target")) + [None])[0]
                if not p:
                    raise SystemExit("no target " + n)
                i, d = read_target(p); v[i] += d * (k if not isinstance(k, tuple) else k[0 if "/l-" in n else 1])
        gn = {g.index: g.name for g in b.vertex_groups}
        s.grp = {}
        for vt in me.vertices:
            for e in vt.groups:
                s.grp.setdefault(gn[e.group], []).append(vt.index)
        w = json.load(open(Loc.get_mpfb_data("rigs") + "/standard/weights.default.json"))["weights"]
        b.shape_key_clear()
        for bone, lst in w.items():
            if lst:
                vg = b.vertex_groups.new(name="w:" + bone)
                for i, x in lst:
                    vg.add([int(i)], float(x), "REPLACE")
        s.faces = polys(me)
        uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
        s.fuv = [uv[p.loop_start:p.loop_start + p.loop_total] for p in me.polygons]
        s.v = v
        s.joints()
        s.names = list(rig.bones(s.J))
        s.W = rig.base_weights(b, s.names)
        s.more = {}
        s.face_bones(data)
        s.C = C
        bpy.data.objects.remove(b)
        if "shape" in C:
            C["shape"](s)
        s.claws(C.get("claw", 0.005))
        body = np.array(s.grp["body"])
        # to the real height: soles of the shoes to the top of the head
        for _ in range(3):
            lo = s.floor()
            k = (C["height"] - C.get("hair", 0.0)) / (s.v[body, 2].max() - lo)
            s.v = (s.v - [0, 0, lo]) * k
        s.joints()
        for S in ("Left", "Right"):  # (measured again: he has been shaped and scaled since)
            for b_ in ("Lip", "Brow"):
                k = s.W[:, s.names.index(b_ + S)]; at = (s.v * k[:, None]).sum(0) / k.sum()
                s.bone(b_ + S, "Head", at + [0, 0.02, 0], at + [0, -0.01, 0])
        m = np.zeros(len(s.v), bool); m[body] = True
        s.bodyf = [i for i, f in enumerate(s.faces) if all(m[j] for j in f)]
        s.skin = Surface(s.v[:13380], [s.faces[i] for i in s.bodyf])

    def bone(s, name, parent, head, tail):
        """A side bone of his own beside the 59 (rig.py): lips, brows, coat tails, long hair."""
        s.more[name] = (parent, np.array(head, float), np.array(tail, float))
        if name not in s.names:
            s.names.append(name); s.W = np.c_[s.W, np.zeros(len(s.W))]

    def face_bones(s, data):
        """The upper lip and the brow, each side: how far a face target moves a place is how much it follows the bone."""
        s.lift = {}
        red = np.zeros(len(s.v))   # the red of the lips: what a target that swells them moves
        for t in ("mouth-upperlip-volume-incr", "mouth-lowerlip-volume-incr"):
            i, x = read_target(os.path.join(data, "mouth", t + ".target.gz")); n = np.linalg.norm(x, axis=1); s.lipv = getattr(s, "lipv", {}); s.lipv["upper" if "upper" in t else "lower"] = np.zeros(len(s.v)); s.lipv["upper" if "upper" in t else "lower"][i] = n; red[i] = np.maximum(red[i], n / np.percentile(n, 95))
        s.red = np.clip(red, 0, 1)
        for bone, ts in (("Lip", ("mouthUpperUp", "noseSneer")), ("Brow", ("browDown",))):
            old = np.zeros(len(s.v))
            for S in ("Left", "Right"):
                d = np.zeros((len(s.v), 3))
                for t in ts:
                    i, x = read_target(glob.glob(os.path.join(PACKS, "*", "targets", "*", t + S + ".target"))[0]); d[i] += x
                n = np.linalg.norm(d, axis=1); k = np.clip(n / np.percentile(n[n > 0], 97), 0, 1)
                if bone == "Lip":  # the whole upper lip in one smooth line, its corners as high as the rest: a snarl
                    up, low = ((lambda n: s.v[n > np.percentile(n[n > 0], 80)])(s.lipv[t]) for t in ("upper", "lower"))
                    zu, zl = np.median(up[:, 2]), np.median(low[:, 2]); line_ = 0.55 * zu + 0.45 * zl; x = s.v[:, 0] * (1 if S == "Left" else -1); ax = np.abs(x); q = s.v[:, 2] - line_
                    nu, nl = s.lipv["upper"], s.lipv["lower"]; lips = nu + nl > 0.08 * max(nu.max(), nl.max())
                    k = np.where(lips, sstep(0.20, 0.50, nu / (nu + nl + 1e-9)), sstep(-0.0005, 0.0030, q)) * sstep(0.022, 0.0085, q) * (1.12 - 0.12 * sstep(0.0, 0.014, ax)) * sstep(0.043, 0.024, ax) * sstep(-0.005, 0.005, x) * (s.v[:, 1] < np.median(up[:, 1]) + 0.026)
                k[13380:] = 0
                if bone == "Lip" and S == "Left":  # what is above the line between the lips does not go down with the jaw
                    u = np.where(lips, sstep(0.20, 0.50, nu / (nu + nl + 1e-9)), sstep(-0.0005, 0.0030, q)) * sstep(0.034, 0.022, ax) * sstep(0.05, 0.03, q) * (s.v[:, 1] < np.median(up[:, 1]) + 0.026); u[13380:] = 0
                    a_, b_ = s.names.index("Jaw"), s.names.index("Head"); s.W[:, b_] += s.W[:, a_] * u; s.W[:, a_] *= 1 - u
                at = (s.v * k[:, None]).sum(0) / k.sum()
                s.bone(bone + S, "Head", at + [0, 0.02, 0], at + [0, -0.01, 0])
                c = s.names.index(bone + S)
                s.lift[bone + S] = (d * k[:, None]).sum(0) / k.sum()
                s.W *= np.where(old + k < 1, (1 - old - k) / np.maximum(1 - old, 1e-6), 0)[:, None]; s.W[:, c] = k; s.W[:, s.names.index(bone + "Left")] = old if S == "Right" else k; old = k if S == "Left" else old; s.lift[bone] = k

    def joints(s):
        s.J = {n[6:]: s.v[ix].mean(0) for n, ix in s.grp.items() if n.startswith("joint-")}

    def claws(s, L):
        """The last bit of each fingertip, on the nail's side, drawn out."""
        for a in "lr":
            back = np.cross(s.J[a + "-finger-2-1"] - s.J[a + "-hand"], s.J[a + "-finger-5-1"] - s.J[a + "-hand"]); back /= np.linalg.norm(back)
            back = back if back[2] > 0 else -back
            for i in range(1, 6):
                p, q = s.J[f"{a}-finger-{i}-3"], s.J[f"{a}-finger-{i}-4"]
                d = q - p; n = np.linalg.norm(d); d /= n
                r = s.v[:13380] - p; al = r @ d; off = np.linalg.norm(r - al[:, None] * d, axis=1)
                near = (off < 0.014) & (al > 0) & (al < n * 1.5)
                tip = al[near].max()
                k = sstep(tip - 0.007, tip, al) * near
                s.v[:13380] += (k * L)[:, None] * (d - back * 0.25)

    def floor(s):
        body = np.array(s.grp["body"])
        lo = s.v[body, 2].min()
        if s.C.get("shoes"):
            lo = min(lo, Garment(s, s.C["shoes"]).v[:, 2].min())
        return lo

    def take(s, idx):
        """Some of the figure's faces: v, f, uv, old index of each vertex."""
        fs = [s.faces[i] for i in idx]
        uv = np.concatenate([s.fuv[i] for i in idx])
        used = np.unique(np.concatenate([np.array(f) for f in fs]))
        m = np.full(len(s.v), -1); m[used] = np.arange(len(used))
        return s.v[used].copy(), [tuple(int(m[j]) for j in f) for f in fs], uv, used


class Garment:
    """An asset with a MakeHuman fitting file (.mhclo): fitted, with weights taken from the same three places."""
    def __init__(s, fig, path):
        path = os.path.join(PACKS, path)
        s.dir = path
        clo = open(glob.glob(path + "/*.mhclo")[0], encoding="utf-8", errors="replace").read().split("\n")
        if "cc0" not in "\n".join(clo[:40]).lower().replace("cc-0", "cc0"):
            raise SystemExit("not marked CC0: " + path)
        rows, scale, on, s.hide, obj = [], {}, "", set(), None
        for l in clo:
            p = l.split()
            if not p or l.startswith("#"):
                continue
            if p[0] in ("x_scale", "y_scale", "z_scale"):
                scale[p[0][0]] = (int(p[1]), int(p[2]), float(p[3]))
            elif p[0] == "obj_file":
                obj = p[1]
            elif p[0] in ("verts", "delete_verts"):
                on = p[0]
            elif on == "verts" and p[0].isdigit():
                rows.append([float(x) for x in p] if len(p) > 1 else [float(p[0])] * 3 + [1, 0, 0, 0, 0, 0])
            elif on == "delete_verts" and p[0].isdigit():
                q = l.replace("-", " - ").split(); i = 0
                while i < len(q):
                    if i + 2 < len(q) and q[i + 1] == "-":
                        s.hide.update(range(int(q[i]), int(q[i + 2]) + 1)); i += 3
                    else:
                        s.hide.add(int(q[i])); i += 1
        R = np.array(rows); ix = R[:, :3].astype(int); w = R[:, 3:6]; o = R[:, 6:9]
        ax = {"x": 0, "y": 2, "z": 1}
        k = {a: abs(fig.v[p][ax[a]] - fig.v[q][ax[a]]) / d for a, (p, q, d) in scale.items()}
        s.v = np.einsum("ij,ijk->ik", w, fig.v[ix]) + np.stack([o[:, 0] * k["x"], -o[:, 2] * k["z"], o[:, 1] * k["y"]], 1)
        s.W = np.maximum(np.einsum("ij,ijk->ik", w, fig.W[ix]), 0)
        s.W /= np.maximum(s.W.sum(1, keepdims=True), 1e-6)
        s.f, uv, s.uv = [], [], []
        for l in open(os.path.join(path, obj)):
            p = l.split()
            if not p:
                continue
            if p[0] == "vt":
                uv.append((float(p[1]), float(p[2])))
            elif p[0] == "f":
                q = [x.split("/") for x in p[1:]]
                s.f.append(tuple(int(x[0]) - 1 for x in q)); s.uv.append([uv[int(x[1]) - 1] for x in q])

    def pick(s, keep):
        """The part whose faces' centres satisfy keep(centres): v, f, uv, W."""
        c = np.array([s.v[list(f)].mean(0) for f in s.f])
        m = keep(c)
        fs = [f for f, a in zip(s.f, m) if a]
        uv = np.concatenate([u for u, a in zip(s.uv, m) if a])
        used = np.unique(np.concatenate([np.array(f) for f in fs])); r = np.full(len(s.v), -1); r[used] = np.arange(len(used))
        return s.v[used].copy(), [tuple(int(r[j]) for j in f) for f in fs], uv, s.W[used]


def cut(v, f, uv, W, d):
    """Keeps the side where d (per vertex) >= 0, cut clean along the line, with picture places and weights."""
    V, WW, F, U, at, o = list(v), list(W), [], [], {}, 0
    for x in f:
        u = uv[o:o + len(x)]; o += len(x); q, w = [], []
        for i in range(len(x)):
            a, b = x[i], x[(i + 1) % len(x)]; ua, ub = u[i], u[(i + 1) % len(x)]
            if d[a] >= 0:
                q.append(a); w.append(ua)
            if (d[a] < 0) != (d[b] < 0) and d[a] != 0 and d[b] != 0:
                t = d[a] / (d[a] - d[b]); k = (min(a, b), max(a, b))
                if k not in at:
                    at[k] = len(V); V.append(v[a] + (v[b] - v[a]) * t); WW.append(W[a] + (W[b] - W[a]) * t)
                q.append(at[k]); w.append(ua + (ub - ua) * t)
        if len(q) > 2:
            F.append(tuple(q)); U += w
    used = np.unique(np.concatenate([np.array(x) for x in F])); r = np.full(len(V), -1); r[used] = np.arange(len(used))
    return np.array(V)[used], [tuple(int(r[j]) for j in x) for x in F], np.array(U), np.array(WW)[used]


def biggest(v, f, uv, W):
    """Only the largest loose piece."""
    c = components(len(v), f); n = np.bincount(c).argmax(); d = np.where(c == n, 1.0, -1.0)
    return cut(v, f, uv, W, d)


def components(n, f):
    """Loose pieces: a number per vertex."""
    par = np.arange(n)

    def root(i):
        while par[i] != i:
            par[i] = par[par[i]]; i = par[i]
        return i
    for x in f:
        a = root(x[0])
        for b in x[1:]:
            par[root(b)] = a
    return np.array([root(i) for i in range(n)])


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def thin(ob, target, keep=None):
    n = tris(ob)
    only(ob)
    if target and target < n:
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio = target / n
        m.use_collapse_triangulate = True
        if keep is not None:
            g = ob.vertex_groups.new(name="_keep")
            for i, x in enumerate(keep):
                g.add([i], float(np.clip(1 - x, 0.0, 1)), "REPLACE")
            m.vertex_group = "_keep"; m.vertex_group_factor = 6.0
        bpy.ops.object.modifier_move_to_index(modifier="d", index=0)
        bpy.ops.object.modifier_apply(modifier="d")
        if keep is not None:
            ob.vertex_groups.remove(ob.vertex_groups["_keep"])


def panels_uv(ob, panel, angle=None):
    """Seams where two faces belong to different panels (or an angle jumps); then unwrapped."""
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
    for e in bm.edges:
        l = [f.index for f in e.link_faces]
        e.seam = bool(len(l) < 2 or panel[l[0]] != panel[l[1]] or (angle is not None and abs(angle[l[0]] - angle[l[1]]) > math.pi))
    bm.to_mesh(ob.data); bm.free()
    if not ob.data.uv_layers:
        ob.data.uv_layers.new(name="UVMap")
    only(ob)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.002)
    bpy.ops.object.mode_set(mode="OBJECT")


class Maker:
    def __init__(s, fig, arm):
        s.fig, s.arm, s.names = fig, arm, fig.names

    def part(s, name, v, f, uv, W, target=None, keep=None, detail=None, mat="Body", sub=1):
        """A piece of the game mesh, with its fine twin when `detail` gives relief for it (v, n -> m)."""
        ob = new_mesh("P_" + name, v, f, uv)
        if detail is not None:
            hi = ob.copy(); hi.data = ob.data.copy(); hi.name = "H_" + name; bpy.context.scene.collection.objects.link(hi)
            if sub:
                subdivide(hi, sub)
            hv, hn = coords(hi.data), normals(hi.data)
            set_coords(hi.data, hv + hn * np.asarray(detail(hv, hn))[:, None])
            set_coords(ob.data, coords(hi.data)[:len(v)])
        rig.bind(ob, rig.limit(np.maximum(W, 0)), s.names, s.arm)
        thin(ob, target, keep)
        ob["mat"] = mat
        done[name] = tris(ob)
        return ob

    def solid(s, bone, n):
        W = np.zeros((n, len(s.names))); W[:, s.names.index(bone)] = 1
        return W

    # ---------------------------------------------------------- what they all have
    def head(s, idx, target, sub=1, detail=None):
        fig = s.fig; J = fig.J
        v, f, uv, old = fig.take(idx)
        de = np.minimum(*[np.linalg.norm(v - (J[k + "-eye"] + [0, -0.03, 0]), axis=1) for k in "lr"])
        m = J["mouth"] if "mouth" in J else J["jaw"]
        k = (J["head-2"][2] - J["head"][2]) / 0.2 if "head-2" in J else 1.0
        mo = s.mouth()
        dm = np.linalg.norm((v - mo) * [0.8, 1, 1.2], axis=1); nose = np.linalg.norm(v - (mo + [0, -0.015, 0.035]), axis=1)
        keep = np.maximum.reduce([0.75 * sstep(0.032, 0.018, de), 0.65 * sstep(0.040, 0.022, dm), 0.45 * sstep(0.035, 0.02, nose)])
        keep = np.maximum(keep, 0.45 * sstep(m[2] + 0.10, m[2] + 0.15, v[:, 2]))  # a round skull
        ey = J["l-eye"]; H = fig.C["height"] / 1.8; X_ = np.abs(v[:, 0]); keep = np.maximum(keep, 0.62 * ((X_ > 0.066 * H) & (np.abs(v[:, 2] - ey[2]) < 0.07 * H) & (v[:, 1] > ey[1] + 0.05 * H)))  # his ears
        keep = np.maximum(keep, 0.40 * (v[:, 2] > m[2] - 0.05 * H) * (v[:, 1] < ey[1] + 0.06 * H))  # and the bones of his face
        near_ = np.nonzero((fig.v[:13380, 1] < ey[1]) & (np.linalg.norm((fig.v[:13380] - mo) * [1, 1, 1.3], axis=1) < 0.055 * H))[0]
        bpy.context.scene["lips"] = np.c_[fig.v[near_], fig.red[near_]].ravel().tolist()
        return s.part("head", v, f, uv, fig.W[old], target, keep, detail or (lambda a, n: np.zeros(len(a))), sub=sub)

    def mouth(s):
        g = s.fig.grp
        t = s.fig.v[g["helper-upper-teeth"]]
        return np.array([0, t[:, 1].min() - 0.006, t[:, 2].min()])

    def eyes(s, E=10, rows=(0, 11, 22, 33, 52, 92), out=0.0):
        """A ball with a cornea each; both share one picture (0.5, 0.5 is the pupil)."""
        fig = s.fig; ev, ef, euv, ew = [], [], [], []
        for S, g in (("Left", "helper-l-eye"), ("Right", "helper-r-eye")):
            P = fig.v[fig.grp[g]]
            c = (P.max(0) + P.min(0)) / 2; R = (P.max(0) - P.min(0))[[0, 2]].mean() / 2
            c = c + [0, -out, 0]
            o = len(ev); ev.append(c + np.array([0, -1.0, 0]) * R * 1.05)
            for a in rows[1:]:
                rr = R * (1.0 + 0.05 * (1 - (a / 33) ** 2) if a < 33 else 1.0)
                for k in range(E):
                    b = 2 * math.pi * k / E; q = math.radians(a)
                    ev.append(c + np.array([math.sin(q) * math.cos(b), -math.cos(q), math.sin(q) * math.sin(b)]) * rr)
            pt = lambda r, k: (0.5 + 0.5 * rows[r] / rows[-1] * math.cos(2 * math.pi * k / E), 0.5 + 0.5 * rows[r] / rows[-1] * math.sin(2 * math.pi * k / E))
            for k in range(E):
                ef.append((o, o + 1 + k, o + 1 + (k + 1) % E)); euv += [(0.5, 0.5), pt(1, k), pt(1, k + 1)]
            for r in range(1, len(rows) - 1):
                for k in range(E):
                    a, b = o + 1 + (r - 1) * E + k, o + 1 + (r - 1) * E + (k + 1) % E
                    ef.append((a, a + E, b + E, b)); euv += [pt(r, k), pt(r + 1, k), pt(r + 1, k + 1), pt(r, k + 1)]
            ew += [s.names.index(S + "Eye")] * (len(ev) - o)
            bpy.context.scene["eye" + S] = [*c.tolist(), float(R)]
        W = np.zeros((len(ev), len(s.names))); W[np.arange(len(ev)), ew] = 1
        ob = new_mesh("t", np.array(ev), ef)
        if ob.data.polygons[0].normal.y > 0:
            ef = [x[::-1] for x in ef]; q = []; i = 0
            for x in ef:
                q += euv[i:i + len(x)][::-1]; i += len(x)
            euv = q
        bpy.data.objects.remove(ob)
        s.part("eyes", np.array(ev), ef, np.array(euv), W)

    def teeth(s, target=110, fang=0.013, wide=0.0044, x=0.0135, low=0.6):
        """Teeth from the base, and four long canines."""
        fig = s.fig
        for nm, g, bone in (("teethU", "helper-upper-teeth", "Head"), ("teethL", "helper-lower-teeth", "Jaw")):
            S_ = set(fig.grp[g])
            v, f, uv, old = fig.take([i for i, fc in enumerate(fig.faces) if all(j in S_ for j in fc)])
            up = nm[-1] == "U"
            s.part(nm, v, f, uv, s.solid(bone, len(v)), target)
            edge = v[:, 2].min() if up else v[:, 2].max()
            fv, ff, fu = [], [], []
            for sd in (-1, 1):
                fx = x * sd * (1.0 if up else 0.80)
                near = v[np.abs(v[:, 0] - fx) < 0.003]
                y = near[:, 1].min() - 0.0009 if len(near) else v[:, 1].min()
                L = fang * (1.0 if up else low); d = -1 if up else 1
                root = np.array([fx, y + 0.0012, edge - d * 0.004])
                o = len(fv)
                for t, r in ((0, 1.0), (0.55, 0.80)):
                    for k in range(5):
                        a = 2 * math.pi * k / 5
                        fv.append(root + [math.cos(a) * wide * 0.62 * r, math.sin(a) * wide * 0.62 * r - 0.0014 * t, d * L * t])
                fv.append(root + [-sd * 0.0008, 0.0006, d * L])
                for k in range(5):
                    a, b = o + k, o + (k + 1) % 5
                    q = [(a, b, b + 5, a + 5), (a + 5, b + 5, o + 10)]
                    ff += q if d < 0 else [z[::-1] for z in q]
                at = lambda i: (i % 5 / 5 + sd * 2, i // 5 * 0.7) if i < 10 else (0.5 + sd * 2, 1.4)
                fu += [(at(i - o)) for z in ff[-10:] for i in z]
            s.part("fang" + nm[-1], np.array(fv), [tuple(z[::-1]) for z in ff], np.concatenate([np.array(fu[i:j][::-1]) for i, j in zip(np.r_[0, np.cumsum([len(z) for z in ff])], np.cumsum([len(z) for z in ff]))]), s.solid(bone, len(fv)))

    def outward(s, ob, centre=None):
        import bmesh
        bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if centre is not None and sum(f.normal.dot(f.calc_center_median() - Vector(centre)) * f.calc_area() for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(ob.data); bm.free()


def preview(out, views=((0, "b"), (90, "b"), (180, "b"), (15, "f")), H=1.8, colors=None):
    """Everything as it is now in plain colours."""
    pal = colors or {}
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o.name.startswith("H_")
            if o.name.startswith("P_") and not o.data.materials:
                o.data.materials.append(material(o.name, next((c for k, c in pal.items() if o.name[2:].startswith(k)), (0.45, 0.45, 0.45)), 0.7))
    if not bpy.context.scene.world:
        studio(); bpy.context.scene.view_settings.exposure = 0.8
    ps = []
    for i, (a, w) in enumerate(views):
        p = f"{out}.{i}.png"; k = H / 1.8
        if w == "b":
            shot(p, (0, 0, 0.93 * k), a, 4.2 * k, 0.0, 72, (460, 780), 8)
        else:
            shot(p, (0, -0.05, H * 0.925), a, 1.25 * k, 0.0, 100, (600, 780), 12)
        ps.append(p)
    sheet(ps, out, None, 1700)
    for p in ps:
        os.remove(p)
