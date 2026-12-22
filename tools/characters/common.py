"""Shared by the character scripts: paths, MPFB, mesh <-> numpy, test renders.

CHAR_WORK  scratch folder: dl/ (the MPFB add-on and the CC0 packs, unpacked in dl/x/<pack>/), then .blend stages
"""
import bpy, os, sys, gzip, math, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
WORK = os.environ.get("CHAR_WORK", "/tmp/characters")
PACKS = os.path.join(WORK, "dl", "x")
OUT = os.environ.get("CHAR_OUT", os.path.join(WORK, "out"))  # (folk/ keeps each person apart)
os.makedirs(OUT, exist_ok=True)


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mpfb():
    import addon_utils
    addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    from bl_ext.user_default.mpfb.services.locationservice import LocationService
    return HumanService, TargetService, LocationService


def save(name):
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, name), compress=True)


def load(name):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, name))


def coords(me):
    a = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", a)
    return a.reshape(-1, 3).astype(np.float64)


def set_coords(me, a):
    me.vertices.foreach_set("co", np.asarray(a, np.float32).ravel())
    me.update()


def normals(me):
    a = np.empty(len(me.vertices) * 3, np.float32)
    me.vertex_normals.foreach_get("vector", a)
    return a.reshape(-1, 3).astype(np.float64)


def polys(me):
    return [tuple(p.vertices) for p in me.polygons]


def new_mesh(name, v, f, uv=None, mat=None, smooth=True):
    """uv: one per face corner, in face order."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, x)) for x in v], [], [tuple(int(i) for i in x) for x in f])
    if uv is not None:
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.asarray(uv, np.float32).ravel())
    me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), smooth))
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if mat:
        me.materials.append(mat)
    return ob


def only(ob):
    bpy.context.view_layer.update()
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.hide_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def apply_modifiers(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    me.name = old.name
    return ob


def edges_of(me):
    e = np.empty(len(me.edges) * 2, np.int32)
    me.edges.foreach_get("vertices", e)
    return e.reshape(-1, 2)


def smooth(v, e, amount=0.5, times=1, mask=None):
    """Laplacian smoothing of coordinates (or any per-vertex value) over edges."""
    n = len(v)
    deg = np.bincount(e.ravel(), minlength=n).astype(float)
    deg[deg == 0] = 1
    v = np.asarray(v, float).copy()
    one = v.ndim == 1
    if one:
        v = v[:, None]
    m = np.full((n, 1), amount) if mask is None else (np.asarray(mask, float) * amount)[:, None]
    for _ in range(times):
        s = np.zeros_like(v)
        np.add.at(s, e[:, 0], v[e[:, 1]])
        np.add.at(s, e[:, 1], v[e[:, 0]])
        v += (s / deg[:, None] - v) * m
    return v[:, 0] if one else v


def sstep(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def read_target(path):
    """A MakeHuman target: vertex -> offset, in Blender axes and metres."""
    op = gzip.open if path.endswith(".gz") else open
    idx, d = [], []
    with op(path, "rt") as f:
        for line in f:
            p = line.split()
            if len(p) == 4 and p[0].lstrip("-").isdigit():
                idx.append(int(p[0]))
                d.append((float(p[1]) * 0.1, -float(p[3]) * 0.1, float(p[2]) * 0.1))
    return np.array(idx, int), np.array(d, float).reshape(-1, 3)


# ------------------------------------------------------------------ test renders
def material(name, color=(0.5, 0.5, 0.5), rough=0.6, image=None, normal=None, metal=0.0, bump=None):
    m = bpy.data.materials.new(name)
    if hasattr(m, "use_nodes"):
        m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if image:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = image if not isinstance(image, str) else bpy.data.images.load(image, check_existing=True)
        nt.links.new(t.outputs[0], b.inputs["Base Color"])
    if normal:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = normal if not isinstance(normal, str) else bpy.data.images.load(normal, check_existing=True)
        t.image.colorspace_settings.name = "Non-Color"
        n = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t.outputs[0], n.inputs["Color"])
        nt.links.new(n.outputs[0], b.inputs["Normal"])
    return m


def studio(night=False):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.view_settings.view_transform = "AgX"
    w = bpy.data.worlds.new("w")
    if hasattr(w, "use_nodes"):
        w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.32, 0.34, 0.38, 1)
    bg.inputs[1].default_value = 0.55
    sc.world = w
    for nm, loc, size, power, col in [("key", (-2.0, -2.6, 3.2), 1.0, 150, (1, 0.93, 0.85)), ("fill", (2.6, -2.0, 1.8), 2.0, 35, (0.8, 0.9, 1)),
                                      ("rim", (1.6, 2.6, 2.9), 0.8, 170, (0.85, 0.92, 1)), ("rim2", (-2.2, 2.2, 2.2), 0.8, 90, (1, 0.9, 0.8))]:
        l = bpy.data.lights.new(nm, "AREA")
        l.size, l.energy, l.color = size, power, col
        o = bpy.data.objects.new(nm, l)
        o.location = loc
        o.rotation_euler = (Vector((0, 0, 1.2)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)


def shot(path, at=(0, 0, 0.95), turn=0.0, dist=4.2, up=0.0, lens=70, size=(420, 760), samples=None):
    """turn 0 looks at his face, 90 at his left side, 180 at his back. up: camera above the aim, m."""
    sc = bpy.context.scene
    if not sc.world:
        studio()
    cam = bpy.data.objects.get("cam")
    if not cam:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
    cam.data.lens = lens
    cam.data.sensor_width = 36
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 36
    a = math.radians(turn)
    at = Vector(at)
    cam.location = at + Vector((math.sin(a) * dist, -math.cos(a) * dist, up))
    cam.rotation_euler = (at - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    if samples:
        sc.cycles.samples = samples
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def sheet(paths, out, tile=None, width=1800):
    """Joins pictures side by side (ImageMagick)."""
    import subprocess
    subprocess.run(["montage", *paths, "-tile", tile or f"{len(paths)}x", "-geometry", "+3+3", "-background", "#222", out], check=True)
    subprocess.run(["mogrify", "-resize", f"{width}x>", "-quality", "88", out], check=True)
