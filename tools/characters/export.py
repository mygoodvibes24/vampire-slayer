"""Stage 6: one skinned mesh with three materials, face shapes, skeleton; sword and scabbard on their own -> GLB.
usage: export.py <out.glb> [texture size]"""
import json, sys, subprocess
from common import *
import rig, look

ARGS = sys.argv[1:]
dst = ARGS[0]
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 1024
TEX = os.path.join(OUT, "tex")
load("game_body.blend" if os.path.exists(os.path.join(OUT, "game_body.blend")) else "game_body_head_hair.blend")
sc = bpy.context.scene
hf = os.path.join(OUT, "game_head.blend")
if os.path.exists(hf):  # the head was painted in a run of its own: its places in the picture come from there
    with bpy.data.libraries.load(hf) as (s, d):
        d.objects = [n for n in s.objects if n in bpy.data.objects and bpy.data.objects[n].get("mat") == "Head"]
    for o in d.objects:
        n = o.name.split(".")[0]
        a = np.empty(len(o.data.loops) * 2, np.float32); o.data.uv_layers["UVMap"].data.foreach_get("uv", a)
        bpy.data.objects[n].data.uv_layers["UVMap"].data.foreach_set("uv", a)
        bpy.data.objects.remove(o)
arm = bpy.data.objects["Skeleton"]


def jpg(tag):
    p = os.path.join(TEX, f"dominic_{tag}.jpg")
    q = "92" if "normal" in tag else "90"
    subprocess.run(["convert", os.path.join(TEX, tag + ".png"), "-resize", f"{SIZE}x{SIZE}", "-quality", q, "-sampling-factor", "4:4:4", p], check=True)
    return p


def mat(name):
    t = name.lower()
    if name == "Hair":
        m = material(name, rough=0.9)
        im = bpy.data.images.load(os.path.join(TEX, "hair_albedo.png"))
        nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs["Specular IOR Level"].default_value = 0.12
        i = nt.nodes.new("ShaderNodeTexImage"); i.image = im
        r = nt.nodes.new("ShaderNodeMath"); r.operation = "GREATER_THAN"; r.inputs[1].default_value = 0.5  # exported as alpha test
        nt.links.new(i.outputs[0], b.inputs["Base Color"]); nt.links.new(i.outputs[1], r.inputs[0]); nt.links.new(r.outputs[0], b.inputs["Alpha"])
        return m
    m = material(name, image=jpg(t + "_albedo"), normal=jpg(t + "_normal"))
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Specular IOR Level"].default_value = 0.3 if name == "Head" else 0.4
    i = nt.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(jpg(t + "_orm")); i.image.colorspace_settings.name = "Non-Color"
    s = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(i.outputs[0], s.inputs[0])
    nt.links.new(s.outputs["Green"], b.inputs["Roughness"]); nt.links.new(s.outputs["Blue"], b.inputs["Metallic"])
    return m


M = {n: mat(n) for n in ("Body", "Head", "Hair")}
parts = [o for o in bpy.data.objects if o.type == "MESH"]
hilt, case = bpy.data.objects["P_hilt"], bpy.data.objects["P_scabbard"]
tri = {}
shapes = list(look.FACE_SHAPES)
for o in parts:
    me = o.data
    tri[o.name[2:]] = len(me.polygons)
    me.materials.clear(); me.materials.append(M[o["mat"]])
    me.polygons.foreach_set("material_index", np.zeros(len(me.polygons), int))
    me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), not o.name.startswith("P_buckle")))
    if "mh" in me.uv_layers:
        me.uv_layers.remove(me.uv_layers["mh"])
    for s in shapes:
        if "k:" + s not in me.attributes:
            me.attributes.new("k:" + s, "FLOAT_VECTOR", "POINT")
    if o.name.startswith("P_beard"):  # the beard goes with the jaw
        hd = bpy.data.objects["P_head"].data
        from mathutils.kdtree import KDTree
        kd = KDTree(len(hd.vertices))
        for v in hd.vertices:
            kd.insert(v.co, v.index)
        kd.balance()
        near = [kd.find_n(v.co, 3) for v in me.vertices]
        for s in shapes:
            a = np.empty(len(hd.vertices) * 3, np.float32); hd.attributes["k:" + s].data.foreach_get("vector", a); a = a.reshape(-1, 3)
            r = []
            for q in near:
                w = np.array([1 / (x[2] + 1e-4) for x in q]); r.append((a[[x[1] for x in q]] * w[:, None]).sum(0) / w.sum())
            me.attributes["k:" + s].data.foreach_set("vector", np.array(r, np.float32).ravel())
for o in bpy.context.view_layer.objects:
    o.select_set(False)
order = sorted([o for o in parts if o not in (hilt, case)], key=lambda o: ("Body", "Head", "Hair").index(o["mat"]))
for o in order:
    o.select_set(True)
bpy.context.view_layer.objects.active = order[0]
bpy.ops.object.join()
ob = order[0]; ob.name = "Mesh"; ob.data.name = "Dominic"
me = ob.data
ob.shape_key_add(name="Basis")
co = coords(me)
for s in shapes:
    a = np.empty(len(co) * 3, np.float32); me.attributes["k:" + s].data.foreach_get("vector", a)
    k = ob.shape_key_add(name=s, from_mix=False); k.value = 0.0
    k.data.foreach_set("co", (co + a.reshape(-1, 3)).astype(np.float32).ravel())
    print("shape", s, "largest move mm", round(float(np.linalg.norm(a.reshape(-1, 3), axis=1).max() * 1000), 1))
for a in [x.name for x in me.attributes if x.name.startswith("k:") or x.name in ("arm", "facing")]:
    me.attributes.remove(me.attributes[a])
# the sword and its scabbard are things of their own, each at its own origin: grip there, blade along the game's
# +Z, edge along +Y. The game wears and draws them (sheath.gd); where they hang is printed for characters.gd.
org, ln, sd, ow = np.array(sc["mount"]).reshape(4, 3)
M3 = np.stack([np.cross(sd, ln), sd, ln], 1)  # its own axes, in Blender's
turned = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]])  # the game's axes in Blender's
import bmesh


def loose(o, name):
    o.vertex_groups.clear(); o.modifiers.clear(); o.parent = None; o.matrix_world = Matrix()
    set_coords(o.data, ((coords(o.data) - org) @ M3) @ turned.T)
    o.name = name; o.data.name = name


old = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "sword.glb"))
new = [o for o in bpy.data.objects if o not in old]
sw = next(o for o in new if o.type == "MESH")
sw.parent = None; sw.matrix_world = Matrix(); sw.vertex_groups.clear(); sw.modifiers.clear()
ix = np.empty(len(sw.data.polygons), int); sw.data.polygons.foreach_get("material_index", ix)
sw.data.materials.clear(); sw.data.materials.append(material("SwordBlade", (0.60, 0.61, 0.63), 0.28, metal=1.0))
bm = bmesh.new(); bm.from_mesh(sw.data); bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(ix != 1)[0]], context="FACES")  # keep the blade, the hilt is new
for f in bm.faces:
    f.material_index = 0
bm.to_mesh(sw.data); bm.free()
for u in sw.data.uv_layers:
    u.name = "UVMap"
loose(hilt, "hilt"); loose(case, "Scabbard")
for o in bpy.context.view_layer.objects:
    o.select_set(o in (sw, hilt))
bpy.context.view_layer.objects.active = sw
bpy.ops.object.join()
sw.name = "Sword"; sw.data.name = "Sword"
for o in new:
    if o is not sw and o.name in bpy.data.objects:
        bpy.data.objects.remove(o)
tri["hilt and blade"] = -tri["hilt"] + sum(len(p.vertices) - 2 for p in sw.data.polygons)
g = lambda a: "(%.5f, %.5f, %.5f)" % (a[0], a[2], -a[1])
print("mount: Transform3D(Vector3%s, Vector3%s, Vector3%s, Vector3%s)" % (*(g(M3[:, k]) for k in range(3)), g(org)))
print("triangles", tri, "TOTAL", sum(tri.values()))
print("height", coords(me)[:, 2].max(), "lowest", coords(me)[:, 2].min(), "bones", len(arm.data.bones))
save("dominic.blend")
os.makedirs(os.path.dirname(dst), exist_ok=True)
for o in bpy.context.view_layer.objects:
    o.select_set(o.type in ("MESH", "ARMATURE"))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=True, export_apply=False, export_yup=True, export_tangents=True, export_image_format="NONE" if "--no-images" in ARGS else "AUTO",
                          export_skins=True, export_morph=True, export_morph_normal=False, export_morph_tangent=False, export_animations=False, export_influence_nb=4, export_attributes=False)
if "--no-images" in ARGS:
    import shutil
    for t in ("body", "head"):
        for k in ("albedo", "normal", "orm"):
            shutil.copy(os.path.join(TEX, f"dominic_{t}_{k}.jpg"), os.path.dirname(dst))
    subprocess.run(["convert", os.path.join(TEX, "hair_albedo.png"), "-strip", os.path.join(os.path.dirname(dst), "dominic_hair_albedo.png")], check=True)
print("glb", round(os.path.getsize(dst) / 1e6, 2), "MB")
