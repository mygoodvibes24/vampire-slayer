"""One vampire -> game/assets/characters/<who>/<who>.glb: "Mesh" and, with a third of its triangles, "MeshFar",
on Dominic's skeleton; and its pictures. usage: export.py <who> [pose.jpg]"""
import json, sys, subprocess, shutil
from kit import *
import people

WHO = sys.argv[1]; C = people.ALL[WHO]
TEX = os.path.join(OUT, "tex"); DST = os.path.join(REPO, "game/assets/characters", WHO); os.makedirs(DST, exist_ok=True)
load("game.blend")
sc = bpy.context.scene; arm = bpy.data.objects["Skeleton"]
for k in ("albedo", "normal", "orm"):
    subprocess.run(["convert", f"{TEX}/body_{k}.png", "-quality", "90", "-sampling-factor", "4:4:4" if k != "albedo" else "4:2:0", f"{DST}/{WHO}_body_{k}.jpg"], check=True)
def strands(c0):
    """Eight wisps of separate, greasy hairs, side by side under the bought picture: 512 x 512, linear colour and alpha."""
    r = np.random.default_rng(5); im = np.zeros((512, 512, 4), np.float32); im[..., :3] = np.array(c0) * 0.8
    y = np.arange(512); x = np.arange(512)[None, :] + 0.5
    for w in range(8):
        for i in range(11):
            root = 32 + r.normal(0, 7); end = 6 + 52 * (i + r.random()) / 11; t = y / 511
            stop = r.uniform(0.5, 1.0) if i % 3 else 1.0
            mid = w * 64 + np.clip(root + (end - root) * t ** 0.8 + r.uniform(1, 4) * np.sin(t * r.uniform(4, 9) + r.random() * 6), 4, 60)
            half = r.uniform(1.5, 3.4) * np.clip((stop - t) * 5, 0, 1) ** 0.6 * (1.25 - 0.4 * t)
            a = np.clip(half[:, None] - np.abs(x - mid[:, None]) + 0.5, 0, 1) * (half[:, None] > 0.25)
            col = np.array(c0) * r.uniform(0.55, 1.9) * (1 + 0.5 * np.sin(t * 9 + i))[:, None, None].clip(0.7, 1.5)
            im[..., :3] = im[..., :3] * (1 - a[..., None]) + col * a[..., None]; im[..., 3] = np.maximum(im[..., 3], a)
    return im
hair = bool([o for o in bpy.data.objects if o.name.startswith("P_") and o["mat"] == "Hair"])
if hair:
    h = C["hairpic"]  # file, colour (linear), how much of the picture's own light and dark
    im = np.asarray(__import__("PIL.Image", fromlist=["x"]).open(os.path.join(PACKS, h[0])).convert("RGBA").resize((512, 512), 1), np.float32) / 255
    l = im[..., :3].mean(2); l = l / max(np.median(l[im[..., 3] > 0.5]), 1e-3)
    c = np.array(h[1]) * np.clip(l, 0.35, 2.4)[..., None]
    if C.get("strands"):
        more = strands(h[1]); c = np.vstack([c, more[..., :3]]); im = np.vstack([im, more])
    c = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.clip(c, 0, 1) ** (1 / 2.4) - 0.055)
    from PIL import Image
    Image.fromarray((np.clip(np.dstack([c, im[..., 3]]), 0, 1) * 255).astype(np.uint8)).save(f"{DST}/{WHO}_hair_albedo.png")
mb = material("Body", image=f"{DST}/{WHO}_body_albedo.jpg", normal=f"{DST}/{WHO}_body_normal.jpg", rough=0.65)
mh = material("Hair", image=f"{DST}/{WHO}_hair_albedo.png", rough=0.7) if hair else None
if hair:
    nt = mh.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); i = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
    r = nt.nodes.new("ShaderNodeMath"); r.operation = "GREATER_THAN"; r.inputs[1].default_value = 0.4
    nt.links.new(i.outputs[1], r.inputs[0]); nt.links.new(r.outputs[0], b.inputs["Alpha"])
parts = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("P_")]
FEW = C.get("few", {})
def joined(name, share):
    obs = []
    for o in parts:
        n = o.name[2:]
        if share and n in ("teethL", "teethU", "fangL", "fangU") :
            continue
        c = o.copy(); c.data = o.data.copy(); sc.collection.objects.link(c); c.modifiers.clear()
        if "mh" in c.data.uv_layers: c.data.uv_layers.remove(c.data.uv_layers["mh"])
        for a in [x.name for x in c.data.attributes if x.name.startswith("k:")]: c.data.attributes.remove(c.data.attributes[a])
        c.data.materials.clear(); c.data.materials.append(mh if o["mat"] == "Hair" else mb)
        c.data.polygons.foreach_set("material_index", np.zeros(len(c.data.polygons), int)); c.data.polygons.foreach_set("use_smooth", np.ones(len(c.data.polygons), bool))
        if o["mat"] == "Hair" and C.get("strands"): # the bought picture is the upper half
            for l in c.data.uv_layers:
                q = np.zeros(len(l.uv) * 2, np.float32); l.uv.foreach_get("vector", q); q[1::2] = (q[1::2] + 1) / 2; l.uv.foreach_set("vector", q)
        if share:
            thin(c, max(12, int(tris(c) * FEW.get(n, share))))
        obs.append(c)
    obs.sort(key=lambda o: o.data.materials[0].name)
    for o in bpy.context.view_layer.objects: o.select_set(o in obs)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join()
    o = obs[0]; o.name = name; o.data.name = name
    m = o.modifiers.new("Armature", "ARMATURE"); m.object = arm; o.parent = arm
    return o
near = joined("Mesh", 0); far = joined("MeshFar", 0.27)
for o in parts: bpy.data.objects.remove(o)
co = coords(near.data)
print(WHO, "triangles", tris(near), "far", tris(far), "height %.3f lowest %.3f" % (co[:, 2].max() - co[:, 2].min(), co[:, 2].min()), "surfaces", len(near.data.materials), "bones", len(arm.data.bones))
save("done.blend")
for o in bpy.context.view_layer.objects: o.select_set(o in (near, far, arm))
bpy.ops.export_scene.gltf(filepath=f"{DST}/{WHO}.glb", export_format="GLB", use_selection=True, export_apply=False, export_yup=True, export_tangents=True, export_image_format="NONE",
                          export_skins=True, export_morph=False, export_animations=False, export_influence_nb=4, export_attributes=False)
print("glb %.2f MB" % (os.path.getsize(f"{DST}/{WHO}.glb") / 1e6))
