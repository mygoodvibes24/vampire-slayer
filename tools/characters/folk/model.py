"""One vampire from nothing to parts.blend: the figure (MakeHuman base and targets), the CC0 clothes fitted to
it by their own fitting files, the pieces made here, all thin, weighted and named like Dominic's.
usage: model.py <who>   (people.py says who)"""
import json, sys, glob, random
import kit
from kit import *
import people

WHO = sys.argv[1]
C = people.ALL[WHO]
fig = Figure(C)
sc = bpy.context.scene
B0, J, NAMES, BW = fig.v, fig.J, fig.names, fig.W
sc["joints"] = json.dumps({k: list(map(float, x)) for k, x in J.items()})
wear = __import__("wear_" + WHO)
if hasattr(wear, "side_bones"):
    wear.side_bones(fig)
arm = rig.armature(J, fig.more)
wear.dress(fig, arm, C)
for o in list(bpy.data.objects):
    if o.type == "MESH" and not o.name.startswith(("P_", "H_")):
        bpy.data.objects.remove(o)
print(kit.done, "TOTAL", sum(kit.done.values()))
save("parts.blend")
if len(sys.argv) > 2:
    preview(sys.argv[2], ((0, "b"), (90, "b"), (180, "b"), (20, "f")), C["height"], {"head": (.4, .4, .4), "hand": (.4, .4, .4), "shirt": (.3, .4, .5), "tie": (.05, .02, .02), "trousers": (.03, .03, .04), "shoes": (.02, .02, .02), "hair": (.03, .03, .03), "eyes": (.8, .8, .3), "teeth": (.7, .7, .6), "fang": (.9, .9, .8)})
