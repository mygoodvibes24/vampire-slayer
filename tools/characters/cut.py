"""Cutting and dressing meshes: clip a mesh along any curved line, offset it off the body, let it fall."""
from common import *


def clip(v, faces, f, snap=0.33):
    """Keeps the part where f(points) >= 0. Vertices near the line are pulled onto it, so no slivers.
    Returns v, faces, src: src[i] = (a, b, t), the old vertices a new one lies between."""
    v = np.asarray(v, float).copy()
    d = np.asarray(f(v), float)
    best = {}
    for fc in faces:
        for a, b in zip(fc, fc[1:] + fc[:1]):
            if (d[a] < 0) != (d[b] < 0):
                t = d[a] / (d[a] - d[b])
                if t < snap and (a not in best or best[a][0] > t):
                    best[a] = (t, b)
                elif t > 1 - snap and (b not in best or best[b][0] > 1 - t):
                    best[b] = (1 - t, a)
    old = v.copy()
    src = [(i, i, 0.0) for i in range(len(v))]
    for a, (t, b) in best.items():
        v[a] = old[a] + (old[b] - old[a]) * t
        d[a] = 0.0
        src[a] = (a, b, t)
    v = list(v)
    cache, out = {}, []
    for fc in faces:
        if all(d[i] >= 0 for i in fc):
            out.append(tuple(fc))
            continue
        if all(d[i] <= 0 for i in fc):
            continue
        poly = []
        for a, b in zip(fc, fc[1:] + fc[:1]):
            if d[a] >= 0:
                poly.append(a)
            if (d[a] < 0) != (d[b] < 0) and d[a] != 0 and d[b] != 0:
                k = (min(a, b), max(a, b))
                if k not in cache:
                    t = d[k[0]] / (d[k[0]] - d[k[1]])
                    cache[k] = len(v)
                    v.append(v[k[0]] + (v[k[1]] - v[k[0]]) * t)
                    src.append((k[0], k[1], t))
                poly.append(cache[k])
        if len(poly) >= 3:
            out.append(tuple(poly))
    return compact(np.array(v), out, src)


def compact(v, faces, src=None):
    used = np.zeros(len(v), bool)
    for f in faces:
        used[list(f)] = True
    m = np.cumsum(used) - 1
    faces = [tuple(int(m[i]) for i in f) for f in faces]
    r = (v[used], faces)
    return r if src is None else r + ([s for s, u in zip(src, used) if u],)


def edge_list(faces):
    s = set()
    for f in faces:
        for a, b in zip(f, f[1:] + f[:1]):
            s.add((min(a, b), max(a, b)))
    return np.array(sorted(s), int)


def border(faces):
    """Vertices on open edges, and those edges."""
    from collections import Counter
    c = Counter()
    for f in faces:
        for a, b in zip(f, f[1:] + f[:1]):
            c[(min(a, b), max(a, b))] += 1
    e = np.array([k for k, n in c.items() if n == 1], int).reshape(-1, 2)
    return np.unique(e), e


def vnormals(v, faces):
    n = np.zeros_like(v)
    for f in faces:
        p = v[list(f)]
        k = np.zeros(3)
        for i in range(1, len(f) - 1):
            k += np.cross(p[i] - p[0], p[i + 1] - p[0])
        n[list(f)] += k
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]


class Surface:
    """A body to stay clear of, and to take weights from."""
    def __init__(self, v, faces):
        self.v, self.f = v, faces
        self.tree = BVHTree.FromPolygons([Vector(x) for x in v], faces)
        self.n = vnormals(v, faces)

    def near(self, p):
        q, n, i, d = self.tree.find_nearest(Vector(p))
        # smooth normal: weighted by closeness to the corners
        f = self.f[i]
        w = 1.0 / (np.linalg.norm(self.v[list(f)] - np.array(q), axis=1) + 1e-5)
        m = (self.n[list(f)] * w[:, None]).sum(0)
        return np.array(q), m / np.linalg.norm(m), i

    def clear(self, v, gap):
        """Pushes points out until they are `gap` (number or per point) off the surface."""
        v = v.copy()
        gap = np.broadcast_to(gap, len(v))
        for i, p in enumerate(v):
            q, n, _ = self.near(p)
            h = float(np.dot(p - q, n))
            if h < gap[i]:
                v[i] = p + n * (gap[i] - h)
        return v

    def interp(self, p, values):
        """Per-vertex values of the surface at the nearest place to p (inverse distance in the face)."""
        q, n, i, d = self.tree.find_nearest(Vector(p))
        f = list(self.f[i])
        from mathutils.interpolate import poly_3d_calc
        w = poly_3d_calc([Vector(x) for x in self.v[f]], q)
        return (np.asarray(w)[:, None] * values[f]).sum(0)


def subdivide(ob, levels, simple=False):
    m = ob.modifiers.new("s", "SUBSURF")
    m.levels = m.render_levels = levels
    m.subdivision_type = "SIMPLE" if simple else "CATMULL_CLARK"
    m.uv_smooth = "PRESERVE_BOUNDARIES" if not simple else "NONE"
    m.boundary_smooth = "ALL"
    return apply_modifiers(ob)


def drape(ob, body, rest, pin, frames=40, gravity=1.0, stiff=30.0, bend=4.0, gap=0.004, mass=0.3, damp=8.0, quality=8, selfcol=False):
    """Cloth: `rest` is the shape the cloth was cut to (bigger than what it is pinned to makes folds)."""
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, frames
    v = coords(ob.data)
    ob.shape_key_add(name="Basis")
    k = ob.shape_key_add(name="rest")
    k.data.foreach_set("co", np.asarray(rest, np.float32).ravel())
    g = ob.vertex_groups.new(name="pin")
    for i, x in enumerate(pin):
        if x > 0.001:
            g.add([i], float(min(x, 1)), "REPLACE")
    only(body)
    body.modifiers.new("c", "COLLISION")
    body.collision.thickness_outer = gap
    body.collision.thickness_inner = 0.02
    body.collision.cloth_friction = 20
    only(ob)
    m = ob.modifiers.new("cloth", "CLOTH")
    s = m.settings
    s.quality, s.mass, s.air_damping = quality, mass, 2.0
    s.tension_stiffness = s.compression_stiffness = stiff
    s.shear_stiffness = stiff * 0.4
    s.bending_stiffness = bend
    s.tension_damping = s.compression_damping = s.shear_damping = damp
    s.bending_damping = 1.0
    s.vertex_group_mass = "pin"
    s.pin_stiffness = 1.0
    s.rest_shape_key = ob.data.shape_keys.key_blocks["rest"]
    s.effector_weights.gravity = gravity
    c = m.collision_settings
    c.use_collision = True
    c.distance_min = gap
    c.collision_quality = 3
    c.use_self_collision = selfcol
    c.self_distance_min = 0.003
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    for fr in range(1, frames + 1):
        sc.frame_set(fr)
    dg = bpy.context.evaluated_depsgraph_get()
    e = ob.evaluated_get(dg)
    r = coords(e.data)
    ob.modifiers.clear()
    ob.shape_key_clear()
    body.modifiers.clear()
    sc.frame_set(1)
    return r


def noise3(p, size, seed=0.0):
    from mathutils import noise
    o = Vector((seed * 13.7, seed * 7.3, seed * 3.1))
    return np.array([noise.noise(Vector(x) / size + o) for x in p])


def buckle(along, angle, wave, folds, p, seed=0.0, wander=0.9, zig=0.55):
    """How a pressed tube of cloth folds: rings that zigzag round it. -1..1: broad ridges, sharp valleys."""
    tri = np.abs(((angle * folds / (2 * np.pi)) % 1.0) * 2 - 1)  # 0..1..0
    ph = along / wave + tri * zig + noise3(p, wave * 2.6, seed) * wander
    s = 1.0 - np.abs((ph % 1.0) * 2 - 1)  # 0 in the valley, 1 on the ridge
    s = np.sqrt(np.clip(s, 0, 1)) * 2 - 1.25
    return s * np.clip(0.55 + noise3(p, wave * 2.2, seed + 5) * 1.6, 0.05, 1.3)


def along_arm(p, J):
    """0 shoulder, 1 elbow, 2 wrist, and how far from the arm's line."""
    q = np.asarray(p, float).copy()
    q[:, 0] = np.abs(q[:, 0])
    s, e, h = J["l-shoulder"], J["l-elbow"], J["l-hand"]

    def seg(a, b):
        t = (q - a) @ (b - a) / ((b - a) @ (b - a))
        return t, np.linalg.norm(q - (a + np.clip(t, 0, 1)[:, None] * (b - a)), axis=1)
    t1, d1 = seg(s, e)
    t2, d2 = seg(e, h)
    up = d1 < d2
    return np.where(up, np.minimum(t1, 1.0), 1.0 + np.maximum(t2, 0.0)), np.where(up, d1, d2)
