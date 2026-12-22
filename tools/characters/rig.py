"""The skeleton and the weights. Joint names are the game's own (body_anim.gd JOINTS), so moves fit without a list.
Twist bones hang beside the chain, not in it: LeftArm > LeftForeArm > LeftHand stays direct, and a body whose
twist bones are never turned still moves correctly, only with more pinch at the wrist."""
import json
from common import *

SIDES = (("Left", "l", "L", 1), ("Right", "r", "R", -1))
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Pinky")


def bones(J):
    """name -> (parent, head, tail)"""
    J = {k: np.array(x, float) for k, x in J.items()}
    b = {}
    pel = (J["l-upper-leg"] + J["r-upper-leg"]) / 2
    hips = np.array([0, pel[1] * 0.5 + J["pelvis"][1] * 0.5, J["pelvis"][2]])
    b["Hips"] = (None, hips, J["spine-4"])
    b["Spine02"] = ("Hips", J["spine-4"], J["spine-2"])
    b["Spine01"] = ("Spine02", J["spine-2"], J["spine-1"])
    nk = J["neck"] * [0, 1, 1]
    b["Spine"] = ("Spine01", J["spine-1"], nk)
    b["neck"] = ("Spine", nk + [0, 0, -0.02], J["head"] * [0, 1, 1] + [0, 0, -0.02])
    hd = J["head"] * [0, 1, 1] + [0, 0, -0.02]
    b["Head"] = ("neck", hd, hd + [0, 0, 0.17])
    b["Jaw"] = ("Head", np.array([0, -0.045, hd[2] + 0.012]), J["jaw"] * [0, 1, 1])
    for S, s, _, x in SIDES:
        g = lambda n: J[f"{s}-{n}"]
        b[S + "Eye"] = ("Head", g("eye"), g("eye") + [0, -0.03, 0])
        b[S + "Shoulder"] = ("Spine", g("clavicle"), g("shoulder"))
        b[S + "Arm"] = (S + "Shoulder", g("shoulder"), g("elbow"))
        b[S + "ArmTwist"] = (S + "Arm", g("shoulder"), (g("shoulder") + g("elbow")) / 2)
        b[S + "ForeArm"] = (S + "Arm", g("elbow"), g("hand"))
        b[S + "ForeArmTwist"] = (S + "ForeArm", (g("elbow") + g("hand")) / 2, g("hand"))
        b[S + "Hand"] = (S + "ForeArm", g("hand"), g("finger-3-1"))
        for i, F in enumerate(FINGERS):
            for k in (1, 2, 3):
                b[f"{S}Hand{F}{k}"] = (S + "Hand" if k == 1 else f"{S}Hand{F}{k-1}", g(f"finger-{i+1}-{k}"), g(f"finger-{i+1}-{k+1}"))
        b[S + "UpLeg"] = ("Hips", g("upper-leg"), g("knee"))
        b[S + "Leg"] = (S + "UpLeg", g("knee"), g("ankle"))
        ball = np.array([g("foot-1")[0], -0.135, 0.035])
        b[S + "Foot"] = (S + "Leg", g("ankle"), ball)
        b[S + "ToeBase"] = (S + "Foot", ball, g("foot-2"))
    return b


def where(raw):
    """MakeHuman's bone -> ours: {name: share}"""
    side = "Left" if raw.endswith(".L") else "Right" if raw.endswith(".R") else ""
    n = raw[:-2] if side else raw
    if n in ("root", "pelvis", "spine05"):
        return {"Hips": 1}
    if n in ("spine04", "spine03"):
        return {"Spine02": 1}
    if n in ("spine02", "breast"):
        return {"Spine01": 1}
    if n == "spine01":
        return {"Spine": 1}
    if n in ("neck01", "neck02", "neck03"):
        return {"neck": 1}
    if n in ("clavicle", "shoulder01"):
        return {side + "Shoulder": 1}
    if n == "upperarm01":
        return {side + "ArmTwist": 0.75, side + "Arm": 0.25}
    if n == "upperarm02":
        return {side + "Arm": 1}
    if n == "lowerarm01":
        return {side + "ForeArm": 0.8, side + "ForeArmTwist": 0.2}
    if n == "lowerarm02":
        return {side + "ForeArmTwist": 1}
    if n == "wrist" or n.startswith("metacarpal"):
        return {side + "Hand": 1}
    if n.startswith("finger"):
        return {f"{side}Hand{FINGERS[int(n[6]) - 1]}{n[8]}": 1}
    if n.startswith("upperleg"):
        return {side + "UpLeg": 1}
    if n.startswith("lowerleg"):
        return {side + "Leg": 1}
    if n == "foot":
        return {side + "Foot": 1}
    if n.startswith("toe"):
        return {side + "ToeBase": 1}
    if n == "eye":
        return {side + "Eye": 1}
    if n in ("jaw", "special04", "oris05", "oris06", "oris07", "oris01", "oris02") or n.startswith("tongue"):
        return {"Jaw": 1}
    return {"Head": 1}


def base_weights(base, names):
    """The base mesh's weights in our bones: vertices x bones."""
    col = {n: i for i, n in enumerate(names)}
    W = np.zeros((len(base.data.vertices), len(names)))
    m = {}
    for g in base.vertex_groups:
        if g.name.startswith("w:"):
            m[g.index] = [(col[k], s) for k, s in where(g.name[2:]).items()]
    for v in base.data.vertices:
        for g in v.groups:
            for c, s in m.get(g.group, ()):
                W[v.index, c] += g.weight * s
    s = W.sum(1, keepdims=True)
    return W / np.where(s > 0, s, 1)


def limit(W, k=4):
    """At most k bones a vertex, adding up to one."""
    W = W.copy()
    if W.shape[1] > k:
        cut = np.sort(W, 1)[:, -k][:, None]
        W[W < cut] = 0
    W[W < 0.004] = 0
    return W / W.sum(1, keepdims=True)


def armature(J, more=None):
    B = {**bones(J), **(more or {})}
    a = bpy.data.armatures.new("Skeleton")
    o = bpy.data.objects.new("Skeleton", a)
    bpy.context.scene.collection.objects.link(o)
    only(o)
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (p, h, t) in B.items():
        e = a.edit_bones.new(n)
        e.head, e.tail = Vector(h), Vector(t)
        if p:
            e.parent = a.edit_bones[p]
        # the bend goes round the bone's X axis: palms and knees decide which way that is
        e.align_roll(Vector((0, -1, 0)) if abs((Vector(t) - Vector(h)).normalized().y) < 0.8 else Vector((0, 0, 1)))
    bpy.ops.object.mode_set(mode="OBJECT")
    return o


def bind(ob, W, names, arm):
    for i, n in enumerate(names):
        ix = np.nonzero(W[:, i])[0]
        if len(ix):
            g = ob.vertex_groups.new(name=n)
            for j in ix:
                g.add([int(j)], float(W[j, i]), "REPLACE")
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    ob.parent = arm
