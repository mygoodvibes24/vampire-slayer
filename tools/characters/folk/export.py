"""One vampire -> game/assets/characters/<who>/<who>.glb: "Mesh" and, with a quarter of its triangles, "MeshFar", on
Dominic's skeleton and his own side bones; and its pictures. usage: export.py <who>"""
import subprocess
from kit import *
import people

WHO = sys.argv[1]; C = people.ALL[WHO]
TEX = os.path.join(OUT, "tex"); DST = os.path.join(REPO, "game/assets/characters", WHO); os.makedirs(DST, exist_ok=True)
load("game.blend")
sc = bpy.context.scene; arm = bpy.data.objects["Skeleton"]
for k in ("albedo", "normal", "orm"):
    subprocess.run(["convert", f"{TEX}/body_{k}.png", "-quality", "90", "-sampling-factor", "4:4:4" if k != "albedo" else "4:2:0", f"{DST}/{WHO}_body_{k}.jpg"], check=True)
mb = material("Body", image=f"{DST}/{WHO}_body_albedo.jpg", normal=f"{DST}/{WHO}_body_normal.jpg", rough=0.65)
parts = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("P_")]
SMALL = ("teeth", "fang", "nails", "button", "buckle", "badge")
FEW = {"tail": 0.40, "lining": 0.40, "stand": 0.35, "maneback": 0.4, "maneside": 0.4, "eyes": 0.5, "head": 0.18, "hand": 0.18, "coat": 0.28, "trousers": 0.25}


def joined(name, far):
    obs = []
    for o in parts:
        n = o.name[2:]
        if far and n.startswith(SMALL):
            continue
        c = o.copy(); c.data = o.data.copy(); sc.collection.objects.link(c); c.modifiers.clear()
        if "mh" in c.data.uv_layers: c.data.uv_layers.remove(c.data.uv_layers["mh"])
        c.data.materials.clear(); c.data.materials.append(mb)
        c.data.polygons.foreach_set("material_index", np.zeros(len(c.data.polygons), int)); c.data.polygons.foreach_set("use_smooth", np.ones(len(c.data.polygons), bool))
        if far:
            thin(c, max(12, int(tris(c) * next((k for m, k in FEW.items() if n.startswith(m)), 0.27))))
        obs.append(c)
    for o in bpy.context.view_layer.objects: o.select_set(o in obs)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join()
    o = obs[0]; o.name = name; o.data.name = name
    m = o.modifiers.new("Armature", "ARMATURE"); m.object = arm; o.parent = arm
    return o


near = joined("Mesh", False); far = joined("MeshFar", True)
for o in parts: bpy.data.objects.remove(o)
co = coords(near.data)
print(WHO, "triangles", tris(near), "far", tris(far), "height %.3f lowest %.3f" % (co[:, 2].max() - co[:, 2].min(), co[:, 2].min()), "bones", len(arm.data.bones))
save("done.blend")
for o in bpy.context.view_layer.objects: o.select_set(o in (near, far, arm))
bpy.ops.export_scene.gltf(filepath=f"{DST}/{WHO}.glb", export_format="GLB", use_selection=True, export_apply=False, export_yup=True, export_tangents=True, export_image_format="NONE",
                          export_skins=True, export_morph=False, export_animations=False, export_influence_nb=4, export_attributes=False)
print("glb %.2f MB" % (os.path.getsize(f"{DST}/{WHO}.glb") / 1e6))
