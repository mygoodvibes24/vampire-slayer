"""Stage 1: the figure. MakeHuman base + targets -> body.blend with
"Base" (all 19158 vertices, helper geometry too, so the order matches every target and weight file),
raw rig weights as vertex groups, joint places in scene["joints"], face shapes as shape keys."""
import json
from common import *
import look

HumanService, TargetService, Loc = mpfb()
fresh()
mpfb()
b = HumanService.create_human(scale=0.1, macro_detail_dict=look.MACRO, feet_on_ground=True)
data = Loc.get_mpfb_data("targets")
v = None
me = b.data
kb = me.shape_keys.key_blocks
v = np.zeros((len(me.vertices), 3))
base = np.empty(len(me.vertices) * 3, np.float32)
kb[0].data.foreach_get("co", base)
base = base.reshape(-1, 3).astype(float)
v = base.copy()
for k in list(kb)[1:]:
    c = np.empty(len(me.vertices) * 3, np.float32)
    k.data.foreach_get("co", c)
    v += (c.reshape(-1, 3) - base) * k.value


def find(name):
    import glob
    p = os.path.join(data, name + ".target.gz")
    if os.path.exists(p):
        return p
    kind, f = name.split("/")
    g = glob.glob(os.path.join(PACKS, "*", "targets", "*", f + ".target"))
    if not g:
        raise SystemExit("no target " + name)
    return g[0]


for name, k in {**look.TARGETS, **look.EXTRA_TARGETS}.items():
    i, d = read_target(find(name))
    v[i] += d * k

# to his real height, soles on the ground (the hair and the boot soles are added later: 1.2 + 2.6 cm)
g = {x.name: x.index for x in b.vertex_groups}
grp = {n: [] for n in g}
names = {x.index: x.name for x in b.vertex_groups}
for vt in me.vertices:
    for e in vt.groups:
        grp[names[e.group]].append(vt.index)
body = np.array(grp["body"])
lo, hi = v[body, 2].min(), v[body, 2].max()
s = (look.HEIGHT - 0.012 - 0.026) / (hi - lo)
v = (v - [0, 0, lo]) * s
v[:, 2] += 0.026
shapes = {}
for nm, parts in look.FACE_SHAPES.items():
    d = np.zeros_like(v)
    for t, k in parts.items():
        i, dd = read_target(find(t))
        d[i] += dd * k * s
    shapes[nm] = d

b.shape_key_clear()
set_coords(me, v)
b.name = "Base"
b.modifiers.clear()
for nm, d in shapes.items():
    if not me.shape_keys:
        b.shape_key_add(name="Basis")
    k = b.shape_key_add(name=nm)
    k.data.foreach_set("co", np.asarray(v + d, np.float32).ravel())
joints = {n[6:]: v[ix].mean(0).tolist() for n, ix in grp.items() if n.startswith("joint-")}
bpy.context.scene["joints"] = json.dumps(joints)
w = json.load(open(Loc.get_mpfb_data("rigs") + "/standard/weights.default.json"))["weights"]
for bone, lst in w.items():
    if not lst:
        continue
    vg = b.vertex_groups.new(name="w:" + bone)
    for i, x in lst:
        vg.add([int(i)], float(x), "REPLACE")
print("joints", {k: [round(x, 3) for x in p] for k, p in joints.items() if "finger" not in k and "toe" not in k})
save("body.blend")
