"""Lights one room with Blender's path tracer (pip's bpy): its light map (one or two states of the lights), the light
people stand in (six ways, on a grid), and a picture all round for what mirrors.
  python bake.py ROOM OUTDIR [samples] [size]"""
import sys, os, math
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.environ.get("ROOMS_DIR", sys.path[0]))
import importlib
rooms = importlib.import_module(os.environ.get("ROOMS", "rooms")) # (tools/ride bakes its own with this)
from kit import *

name, out = sys.argv[1], sys.argv[2]
SPP = int(sys.argv[3]) if len(sys.argv) > 3 else 96
SIZE = int(sys.argv[4]) if len(sys.argv) > 4 else 1024
k = getattr(rooms, name)()
MAP = (-32.0, 300.0, 64.0, 256) # where the people's map lies: x, z, metres, pixels
MEAN = {BRICK: .42, STONE: .45, STUCCO: .55, CONCRETE: .45, ASPHALT: .3, PLANKS: .40, RUST: .4}


def pack(quads, size):
    dims = []
    for (p, tint, kind, gloss) in quads:
        w = max(np.linalg.norm(p[1] - p[0]), np.linalg.norm(p[2] - p[3]))
        h = max(np.linalg.norm(p[3] - p[0]), np.linalg.norm(p[2] - p[1]))
        hi = min(p[:, 1]) > 3.3
        dims.append((w, h, .55 if hi else 1.0))
    def lay(d):
        px = [(max(2, min(size, round(w * d * s))), max(2, min(size, round(h * d * s)))) for w, h, s in dims]
        turn = [b > a for a, b in px]
        px = [(max(a, b), min(a, b)) for a, b in px]
        order = sorted(range(len(px)), key=lambda i: (-px[i][1], -px[i][0]))
        x = y = row = 0
        at = [None] * len(px)
        for i in order:
            w, h = px[i]
            if x + w > size:
                x, y, row = 0, y + row, 0
            if y + h > size:
                return None
            at[i] = (x, y, w, h, turn[i])
            x += w
            row = max(row, h)
        return at
    lo, hi = 2.0, 120.0
    while hi - lo > .4:
        m = (lo + hi) / 2
        if lay(m):
            lo = m
        else:
            hi = m
    print(name, "texels a metre", round(lo, 1), flush=True)
    return lay(lo)


rects = pack(k.solid, SIZE)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.samples = SPP
sc.cycles.max_bounces = 5
sc.cycles.sample_clamp_indirect = 6
sc.cycles.use_denoising = False
sc.world = bpy.data.worlds.new("w")
sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0, 0, 0, 1)
B = lambda p: (p[0], -p[2], p[1]) # y up to z up


def mesh(n, quads, uvs=None):
    m = bpy.data.meshes.new(n)
    v = np.concatenate([q for q in quads])
    m.from_pydata([B(p) for p in v], [], [(i, i + 1, i + 2, i + 3) for i in range(0, len(v), 4)])
    if uvs is not None:
        m.uv_layers.new(name="uv").data.foreach_set("uv", np.asarray(uvs, "f4").ravel())
    o = bpy.data.objects.new(n, m)
    sc.collection.objects.link(o)
    return o


def attr(o, n, cols):
    a = o.data.color_attributes.new(n, "FLOAT_COLOR", "CORNER")
    a.data.foreach_set("color", np.repeat(np.c_[np.asarray(cols, "f4"), np.ones(len(cols), "f4")], 4, 0).ravel())


def material(n, emit):
    m = bpy.data.materials.new(n)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    o, c = t.nodes.new("ShaderNodeOutputMaterial"), t.nodes.new("ShaderNodeVertexColor")
    c.layer_name = "c"
    s = t.nodes.new("ShaderNodeEmission" if emit else "ShaderNodeBsdfDiffuse")
    t.links.new(c.outputs[0], s.inputs[0])
    t.links.new(s.outputs[0], o.inputs[0])
    return m


uv = []
for (x, y, w, h, turn) in rects:
    a, b, c, d = (x, y), (x + w, y), (x + w, y + h), (x, y + h)
    uv += [b, c, d, a] if turn else [a, b, c, d]
uv = np.array(uv, float) / SIZE
uv[:, 1] = 1 - uv[:, 1]
room = mesh("room", [q[0] for q in k.solid], uv)
attr(room, "c", [(.40, .35, .27) if q[2] == 17 else np.clip(np.array(q[1]) * MEAN.get(q[2], .9), 0, .85) for q in k.solid])
skin = material("skin", False)
room.data.materials.append(skin)
leaf = None
if getattr(k, "leaf", None): # what opens: lit as if it stood there, and it keeps no light from what is behind it
    n0, n1 = k.leaf
    leaf = room
    room = mesh("open", [q[0] for i, q in enumerate(k.solid) if not n0 <= i < n1])
    attr(room, "c", [(.40, .35, .27) if q[2] == 17 else np.clip(np.array(q[1]) * MEAN.get(q[2], .9), 0, .85) for i, q in enumerate(k.solid) if not n0 <= i < n1])
    room.data.materials.append(skin)
    room, leaf = leaf, room


def glows(which):
    g = [q for q in k.glows if which(q[5]) and q[3] > 0]
    if not g:
        return None
    o = mesh("glow", [q[0] for q in g])
    attr(o, "c", [np.array(q[1]) * q[3] for q in g])
    o.data.materials.append(material("glow", True))
    return o


def lamps(rows):
    obs = []
    for (kind, p, col, w, r, d, deg) in rows:
        l = bpy.data.lights.new("l", kind)
        l.color, l.energy, l.shadow_soft_size = col, w, r
        if kind == "SPOT":
            l.spot_size, l.spot_blend = deg, .6
        o = bpy.data.objects.new("l", l)
        o.location = B(p)
        if d is not None:
            import mathutils
            o.rotation_euler = mathutils.Vector(B(d)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
        obs.append(o)
    return obs


def bake(o, size, w=None):
    im = bpy.data.images.new("b", size if w is None else w, size, float_buffer=True, alpha=True)
    m = o.data.materials[0]
    n = m.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = im
    m.node_tree.nodes.active = n
    for x in bpy.data.objects:
        x.select_set(x == o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=0, use_clear=True)
    a = np.empty(size * (size if w is None else w) * 4, "f4")
    im.pixels.foreach_get(a)
    m.node_tree.nodes.remove(n)
    return a.reshape(size, -1, 4)[::-1, :, :3]


def smooth(a):
    a = a.copy()
    for (x, y, w, h, _) in rects:
        if w < 5 or h < 5:
            r = a[y:y + h, x:x + w]
            if w * h <= 12:
                r[:] = r.mean((0, 1))
            continue
        r = np.pad(a[y:y + h, x:x + w], ((1, 1), (1, 1), (0, 0)), "edge")
        r = np.minimum(r, np.median(np.stack([np.roll(r, (i, j), (0, 1)) for i in (-1, 0, 1) for j in (-1, 0, 1)]), 0) * 2.0 + .01) # fireflies
        g = (r[:-2] + 2 * r[1:-1] + r[2:]) / 4
        a[y:y + h, x:x + w] = (g[:, :-2] + 2 * g[:, 1:-1] + g[:, 2:]) / 4
    return a


# the grid people are lit by: one tiny card for each place and way, that nothing else sees
X0, Z0, M, N = MAP
step = M / N
tall = [c for c in k.cols if c[1] + c[4] / 2 > 1.3 and c[1] - c[4] / 2 < 1.1 and c[6] == 0]
areas = [(k.x0, k.x1, k.z0, k.z1)]
if name == "cellar":
    areas.append((19.7, 23.3, 338, 356))
if name == "kitchen":
    areas.append((-27.2, -23.4, 316.4, 320.2))
spots = []
for j in range(N):
    for i in range(N):
        x, z = X0 + (i + .5) * step, Z0 + (j + .5) * step
        if any(a + .05 < x < b - .05 and c + .05 < z < d - .05 for a, b, c, d in areas) and not any(abs(x - c[0]) < c[3] / 2 and abs(z - c[2]) < c[5] / 2 for c in tall):
            y = 2.1 if name == "floor" and z > 327.2 and abs(x) < 5.4 else 1.2
            spots.append((i, j, x, y, z))
WAYS = [V(1, 0, 0), V(-1, 0, 0), V(0, 1, 0), V(0, -1, 0), V(0, 0, 1), V(0, 0, -1)]
W = 512
cards, cuv = [], []
for (i, j, x, y, z) in spots:
    for n in WAYS:
        t = V(0, 1, 0) if abs(n[1]) < .5 else V(1, 0, 0)
        r = np.cross(t, n)
        c = V(x, y, z) + n * .02
        s = .004
        cards.append(np.array([c - r * s - t * s, c + r * s - t * s, c + r * s + t * s, c - r * s + t * s]))
        q = len(cards) - 1
        u, v = q % W, q // W
        cuv += [(u, v), (u + 1, v), (u + 1, v + 1), (u, v + 1)]
H = len(cards) // W + 1
cuv = np.array(cuv, float) / (W, H)
cuv[:, 1] = 1 - cuv[:, 1]
probe = mesh("probe", cards, cuv)
attr(probe, "c", np.ones((len(cards), 3)) * .5)
probe.data.materials.append(material("probe", False))
probe.visible_diffuse = probe.visible_glossy = probe.visible_shadow = probe.visible_camera = probe.visible_transmission = False

second = getattr(k, "second", [])
states = [(k.lamps, lambda m: m != POWER)]
if second:
    states.append((second if name == "floor" else k.lamps + second, (lambda m: m == STEADY) if name == "floor" else (lambda m: True)))
data = {"rects": np.array(rects, int), "spots": np.array([(s[0], s[1]) for s in spots], int), "size": SIZE}
for si, (ls, which) in enumerate(states):
    L, G = lamps(ls), glows(which)
    if leaf is not None: # shut in the first state, open in the second
        for x in ("visible_diffuse", "visible_glossy", "visible_shadow", "visible_camera", "visible_transmission"):
            setattr(room, x, si == 0)
            setattr(leaf, x, si == 1)
    data["lm%d" % si] = smooth(bake(room, SIZE)).astype("f4")
    keep, sc.cycles.samples = sc.cycles.samples, max(SPP * 3, 384)
    p = bake(probe, H, W).reshape(-1, 3)[:len(cards)].reshape(-1, 6, 3)
    sc.cycles.samples = keep
    data["probe%d" % si] = p.astype("f4")
    cam = bpy.data.cameras.new("c")
    cam.type = "PANO"
    try:
        cam.panorama_type = "EQUIRECTANGULAR"
    except Exception:
        cam.cycles.panorama_type = "EQUIRECTANGULAR"
    co = bpy.data.objects.new("c", cam)
    co.location = B(((k.x0 + k.x1) / 2, 1.5, (k.z0 + k.z1) / 2))
    co.rotation_euler = (math.pi / 2, 0, 0) # looks to -z of the game
    sc.collection.objects.link(co)
    sc.camera = co
    sc.render.resolution_x, sc.render.resolution_y = 512, 256
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    sc.render.filepath = os.path.join(out, name + "_env.exr")
    sc.view_settings.view_transform = "Raw"
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(sc.render.filepath)
    im.colorspace_settings.name = "Non-Color"
    a = np.empty(512 * 256 * im.channels, "f4")
    im.pixels.foreach_get(a)
    data["env%d" % si] = a.reshape(256, 512, -1)[::-1, :, :3]
    for o in L + ([G] if G else []) + [co]:
        bpy.data.objects.remove(o)
np.savez(os.path.join(out, name + ".npz"), **data)
print(name, "done", [(q, float(np.percentile(data[q], 99.5))) for q in data if q[:2] in ("lm", "pr", "en")], flush=True)
