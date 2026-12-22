"""Test pictures of one vampire in his standing pose, on a dark ground with a rim light.
usage: turn.py <who> <out.jpg> [body|face|hiss|all] [size share]   (after bake.py)"""
import sys
from kit import *
import people
import pose as P
WHO, out, what = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else "all"); K = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
load("game.blend")
a = bpy.data.objects["Skeleton"]; HT = people.ALL[WHO]["height"]; k = HT / 1.8; TEX = os.path.join(OUT, "tex"); B = a.data.bones
X, Y, Z = P.X, P.Y, P.Z


def dressed():
    m = material("night", image=f"{TEX}/body_albedo.png", normal=f"{TEX}/body_normal.png"); nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    o = nt.nodes.new("ShaderNodeTexImage"); o.image = bpy.data.images.load(f"{TEX}/body_orm.png"); o.image.colorspace_settings.name = "Non-Color"
    s = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(o.outputs[0], s.inputs[0]); nt.links.new(s.outputs["Green"], b.inputs["Roughness"]); b.inputs["Specular IOR Level"].default_value = 0.45
    col = b.inputs["Base Color"].links[0].from_socket; x = nt.nodes.new("ShaderNodeVectorMath"); x.operation = "SCALE"; nt.links.new(col, x.inputs[0]); nt.links.new(s.outputs["Red"], x.inputs["Scale"]); nt.links.new(x.outputs[0], b.inputs["Base Color"])
    g = nt.nodes.new("ShaderNodeMath"); g.operation = "GREATER_THAN"; g.inputs[1].default_value = 0.95; nt.links.new(s.outputs["Blue"], g.inputs[0])
    e = nt.nodes.new("ShaderNodeMath"); e.operation = "MULTIPLY"; e.inputs[1].default_value = 2.6; nt.links.new(g.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], b.inputs["Emission Strength"]); nt.links.new(col, b.inputs["Emission Color"])
    for ob in bpy.data.objects:
        if ob.type == "MESH":
            ob.data.materials.clear(); ob.data.materials.append(m); ob.data.polygons.foreach_set("material_index", np.zeros(len(ob.data.polygons), int)); ob.data.polygons.foreach_set("use_smooth", np.ones(len(ob.data.polygons), bool))
            ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]


def shift(bone, v):
    pb = a.pose.bones[bone]; pb.location = B[bone].matrix_local.to_quaternion().inverted() @ Vector(v)


def stand(hiss=0.0):
    P.rest(a)
    for S, s in (("Left", 1), ("Right", -1)):
        h, an = B[S + "UpLeg"].head_local, B[S + "Foot"].head_local; ad = math.degrees(math.atan2(abs(an.x) - 0.105 * k, h.z - an.z))
        P.turn(a, S + "UpLeg", Y, ad * s); P.turn(a, S + "Foot", Y, -ad * s * 0.8); P.turn(a, S + "UpLeg", Z, 4 * s); P.turn(a, S + "UpLeg", X, -3 if s > 0 else 2); P.turn(a, S + "Leg", X, 4)
        for c in ("CoatF", "CoatB"):
            if c + S[0] + "1" in B:
                P.turn(a, c + S[0] + "1", Y, (ad * 0.62) * s); P.turn(a, c + S[0] + "1", X, 2 if c[-1] == "F" else -2)
        e, sh = B[S + "ForeArm"].head_local, B[S + "Arm"].head_local; dn = math.degrees(math.atan2(e.z - sh.z, abs(e.x - sh.x)))
        P.turn(a, S + "Shoulder", Y, 4 * s); P.turn(a, S + "Arm", Y, (90 + dn - 10) * s); P.turn(a, S + "Arm", X, 9); P.turn(a, S + "ForeArm", X, 26); P.turn(a, S + "Hand", Z, -40 * s); P.curl(a, S, 8)
    P.turn(a, "Head", X, 9); P.turn(a, "neck", X, 2); P.turn(a, "Spine", X, -3)
    if "HairF" in B:
        bpy.context.view_layer.update(); a.pose.bones["HairF"].matrix = a.pose.bones["Spine"].matrix @ B["Spine"].matrix_local.inverted() @ B["HairF"].matrix_local
    if hiss:
        P.turn(a, "Jaw", X, 13 * hiss); P.turn(a, "Head", X, -5 * hiss)
        for S in ("Left", "Right"):
            shift("Lip" + S, (0, -0.0005 * k, 0.0066 * hiss * k)); shift("Brow" + S, ((-0.002 if S == "Left" else 0.002) * k * hiss, 0, -0.0035 * hiss * k))
    P.twist(a)


def lights():
    sc = bpy.context.scene; studio(); w = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND"); w.inputs[0].default_value = (0.010, 0.012, 0.017, 1); w.inputs[1].default_value = 1.0
    for n, loc, size, power, col in (("key", (-1.7, -2.6, 2.9), 0.9, 95, (1, 0.90, 0.80)), ("fill", (2.6, -2.0, 1.5), 2.2, 22, (0.72, 0.82, 1)), ("rim", (1.9, 2.3, 2.7), 0.7, 330, (0.70, 0.82, 1)), ("rim2", (-2.2, 2.0, 2.2), 0.7, 210, (1, 0.45, 0.32))):
        l = bpy.data.objects[n]; l.location = Vector(loc) * k; l.data.energy = power * k * k; l.data.size = size * k; l.data.color = col; l.rotation_euler = (Vector((0, 0, 1.25 * k)) - l.location).to_track_quat("-Z", "Y").to_euler()
    sc.view_settings.exposure = 0.55


dressed(); lights(); stand(); ps = []; e = B["LeftEye"].head_local
def take(name, turn, at, dist, lens, size, n=20):
    p = f"{out}.{name}.png"; shot(p, at, turn, dist, 0.0, lens, (int(size[0] * K), int(size[1] * K)), n); ps.append(p)
if what in ("body", "all"):
    for t in (0, 38) if what == "all" else (0, 38, 90, 180): take(f"b{t}", t, (0, 0, 0.93 * k), 4.4 * k, 76, (520, 1000))
if what in ("face", "all"):
    for t in (22,) if what == "all" else (0, 40, 90, 180): take(f"f{t}", t, (0, e.y + 0.05, e.z - 0.035 * k), 1.15 * k, 92, (760, 1000), 32)
if what in ("hiss", "all"):
    stand(1.0)
    for t in (-18,) if what == "all" else (0, 35): take(f"h{t}", t, (0, e.y + 0.05, e.z - 0.045 * k), 1.15 * k, 100, (760, 1000), 32)
sheet(ps, out, f"{len(ps)}x", int(sum(1 for _ in ps) * 620 * K))
for p in ps: os.remove(p)
