"""Dominic's motorcycle -> game/assets/ride/bike.glb and its pictures (bike_albedo, bike_orm, bike_normal .jpg).
Modelled here from nothing, after no real maker's machine; no name and no badge. Run: <blender python> bike.py [--quick]

Written in the game's axes and metres: it goes towards +Z, up is +Y, its left is +X, 0,0,0 is on the ground under the
middle. Wheelbase 1.45, seat 0.80. Parts that move are nodes of their own with their pivots in place: Fork (it turns
about its own Y, which is the steering axis), WheelF (in the fork), WheelR, Stand."""
import math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector as Vec

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../game/assets/ride")
QUICK = "--quick" in sys.argv
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

# ---- where things are
RR, RF = 0.330, 0.335                       # wheels
AR, AF = Vec((0, RR, -0.70)), Vec((0, RF, 0.75))  # axles
RAKE = math.radians(26)
UPW = Vec((0, math.cos(RAKE), -math.sin(RAKE)))   # up along the steering head
FWD = Vec((0, math.sin(RAKE), math.cos(RAKE)))    # out of it, ahead
HEAD = AF + UPW * 0.60 - FWD * 0.055              # on the steering axis, between the clamps

# ---- what it is made of: colour (linear), roughness, metal, wear on edges, grain
STUFF = {
    "black":   ((.0085, .0085, .0095), .24, 0, .30, .0),   # deep black paint
    "frame":   ((.013, .013, .014), .42, 0, .45, .0),
    "engine":  ((.060, .060, .062), .55, .55, .8, .6),      # dark cast alloy
    "case":    ((.17, .17, .175), .36, .9, .6, .3),
    "steel":   ((.42, .42, .43), .22, 1, .2, .0),
    "chrome":  ((.62, .62, .63), .10, 1, .0, .0),
    "exhaust": ((.13, .115, .10), .34, .9, .5, .5),
    "rubber":  ((.012, .012, .012), .82, 0, .0, .5),
    "leather": ((.030, .016, .010), .52, 0, .5, .8),
    "canvas":  ((.075, .066, .045), .92, 0, .2, .9),
    "brass":   ((.50, .33, .12), .28, 1, .3, .1),
    "glass":   ((.30, .30, .30), .06, 0, .0, .0),
    "red":     ((.24, .008, .006), .12, 0, .0, .0),
    "dial":    ((.55, .52, .42), .5, 0, .0, .0),
    "dark":    ((.003, .003, .003), .9, 0, .0, .0),
}
NAMES = list(STUFF)
mats = {}


def b(v):  # the game's axes -> Blender's
    return Vec((v[0], -v[2], v[1]))


class Part:
    def __init__(s, name, frame=Matrix.Identity(4)):
        s.name, s.bm, s.f = name, bmesh.new(), frame

    def _v(s, p):
        return s.bm.verts.new(b(p))

    def _done(s, faces, mat, smooth=True):
        for f in faces:
            f.material_index = NAMES.index(mat)
            f.smooth = smooth
        return faces

    def skin(s, rings, mat, closed=True, caps=(True, True), flip=False):
        """Rings of the same number of points, one after another."""
        R = [[s._v(p) for p in r] for r in rings]
        fs = []
        n = len(R[0])
        for r0, r1 in zip(R, R[1:]):
            for i in range(n if closed else n - 1):
                j = (i + 1) % n
                q = (r0[i], r0[j], r1[j], r1[i])
                if len(set(q)) == 4:
                    fs.append(s.bm.faces.new(q if not flip else q[::-1]))
        if caps[0]:
            fs.append(s.bm.faces.new(R[0][::-1] if not flip else R[0]))
        if caps[1]:
            fs.append(s.bm.faces.new(R[-1] if not flip else R[-1][::-1]))
        return s._done(fs, mat)

    def tube(s, pts, r, mat, n=8, smooth=0, caps=(True, True), flat=None):
        """Along points; r one radius or one for each. `smooth`: so many steps between two points."""
        P = [Vec(p) for p in pts]
        R = [r] * len(P) if not hasattr(r, "__len__") else list(r)
        if smooth:
            Q, S = [], []
            for i in range(len(P) - 1):
                a, c = P[max(i - 1, 0)], P[min(i + 2, len(P) - 1)]
                for k in range(smooth):
                    t = k / smooth
                    p0, p1, p2, p3 = a, P[i], P[i + 1], c
                    Q.append(.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
                    S.append(R[i] + (R[i + 1] - R[i]) * t)
            P, R = Q + [P[-1]], S + [R[-1]]
        d = (P[1] - P[0]).normalized()
        x = d.cross(Vec((1, 0, 0)) if abs(d.x) < .8 else Vec((0, 1, 0))).normalized()
        rings = []
        for i, p in enumerate(P):
            nd = ((P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])).normalized()
            x = d.rotation_difference(nd) @ x
            d = nd
            y = d.cross(x)
            rings.append([p + (x * math.cos(math.tau * k / n) + y * math.sin(math.tau * k / n)) * R[i] for k in range(n)])
        return s.skin(rings, mat, caps=caps)

    def lathe(s, o, axis, prof, mat, n=20, caps=(False, False)):
        """prof: [(radius, along the axis)]."""
        a = Vec(axis).normalized()
        x = a.cross(Vec((1, 0, 0)) if abs(a.x) < .8 else Vec((0, 1, 0))).normalized()
        y = a.cross(x)
        o = Vec(o)
        return s.skin([[o + a * h + (x * math.cos(math.tau * k / n) + y * math.sin(math.tau * k / n)) * max(r, 1e-4) for k in range(n)] for r, h in prof], mat, caps=caps)

    def box(s, c, size, mat, bevel=.004, rot=None, seg=1):
        m = Matrix.Identity(3) if rot is None else rot
        c, h = Vec(c), Vec(size) * .5
        g = bmesh.new()
        bmesh.ops.create_cube(g, size=1)
        for v in g.verts:
            v.co = Vec((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if bevel:
            bmesh.ops.bevel(g, geom=g.edges[:] + g.verts[:], offset=bevel, segments=seg, affect="EDGES", profile=.5)
        V = {v: s._v(c + m @ v.co) for v in g.verts}
        fs = [s.bm.faces.new([V[v] for v in f.verts]) for f in g.faces]
        g.free()
        return s._done(fs, mat)

    def prism(s, pts, x0, x1, mat, bevel=.004, seg=1):
        """A side outline [(z, y)] from x0 to x1."""
        g = bmesh.new()
        lo = [g.verts.new((x0, y, z)) for z, y in pts]
        hi = [g.verts.new((x1, y, z)) for z, y in pts]
        g.faces.new(lo); g.faces.new(hi[::-1])
        for i in range(len(pts)):
            j = (i + 1) % len(pts)
            g.faces.new((lo[j], lo[i], hi[i], hi[j]))
        if bevel:
            bmesh.ops.bevel(g, geom=[e for e in g.edges if abs(e.verts[0].co.x - e.verts[1].co.x) < 1e-6], offset=bevel, segments=seg, affect="EDGES", profile=.5)
        V = {v: s._v(v.co) for v in g.verts}
        fs = [s.bm.faces.new([V[v] for v in f.verts]) for f in g.faces]
        g.free()
        return s._done(fs, mat)

    def loft(s, secs, mat, n=20, power=2.4, caps=(True, True)):
        """secs: [(z, bottom y, top y, half width, width at the bottom as a share, how square)] from front to back."""
        rings = []
        for sec in secs:
            z, y0, y1, w, low = sec[:5]
            e = 2.0 / (sec[5] if len(sec) > 5 else power)
            ring = []
            for k in range(n):
                a = math.tau * k / n
                cx, cy = math.cos(a), math.sin(a)
                X = math.copysign(abs(cx) ** e, cx)
                Y = math.copysign(abs(cy) ** e, cy)
                ww = w * (low + (1 - low) * (.5 + .5 * Y) ** .7) if Y < .35 else w * (low + (1 - low) * (.675) ** .7 + (1 - (low + (1 - low) * .675 ** .7)) * min(1, (Y - .35) / .25)) if Y < .6 else w
                ring.append(Vec((X * ww, (y0 + y1) / 2 + Y * (y1 - y0) / 2, z)))
            rings.append(ring)
        return s.skin(rings, mat, caps=caps)

    def bolt(s, p, axis, r=.007, h=.006, mat="steel"):
        s.lathe(p, axis, [(r, 0), (r, h * .7), (r * .75, h), (0, h)], mat, 6)

    def finish(s):
        me = bpy.data.meshes.new(s.name)
        bmesh.ops.remove_doubles(s.bm, verts=s.bm.verts, dist=2e-5)
        bmesh.ops.dissolve_degenerate(s.bm, dist=1e-5, edges=s.bm.edges)
        bmesh.ops.recalc_face_normals(s.bm, faces=s.bm.faces)
        for e in s.bm.edges:
            e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < math.radians(38) and e.link_faces[0].material_index == e.link_faces[1].material_index
        s.bm.to_mesh(me)
        for n in NAMES:
            me.materials.append(mats[n])
        o = bpy.data.objects.new(s.name, me)
        sc.collection.objects.link(o)
        return o


# ---------------------------------------------------------------- surfaces for the bake
def make_mats():
    for n, (col, rough, metal, wear, grain) in STUFF.items():
        m = bpy.data.materials.new(n)
        m.use_nodes = True
        t = m.node_tree
        t.nodes.clear()
        N, L = t.nodes.new, t.links.new
        out = N("ShaderNodeOutputMaterial")
        em = N("ShaderNodeEmission")
        L(em.outputs[0], out.inputs[0])
        co = N("ShaderNodeTexCoord")
        ns = N("ShaderNodeTexNoise"); ns.inputs["Scale"].default_value = 60; ns.inputs["Detail"].default_value = 8
        big = N("ShaderNodeTexNoise"); big.inputs["Scale"].default_value = 9; big.inputs["Detail"].default_value = 6
        L(co.outputs["Object"], ns.inputs["Vector"]); L(co.outputs["Object"], big.inputs["Vector"])
        ao = N("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = .10; ao.samples = 24
        ge = N("ShaderNodeBevel"); ge.samples = 8; ge.inputs["Radius"].default_value = .004
        gm = N("ShaderNodeNewGeometry")
        dot = N("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"
        L(ge.outputs[0], dot.inputs[0]); L(gm.outputs["Normal"], dot.inputs[1])
        def mth(op, a, c, clamp=True):
            q = N("ShaderNodeMath"); q.operation = op; q.use_clamp = clamp
            for i, v in enumerate((a, c)):
                if hasattr(v, "is_linked") or hasattr(v, "links"):
                    L(v, q.inputs[i])
                else:
                    q.inputs[i].default_value = v
            return q.outputs[0]
        edge = mth("MULTIPLY", mth("SUBTRACT", 1.0, dot.outputs["Value"]), 9.0)
        edge = mth("MULTIPLY", mth("MULTIPLY", edge, mth("MULTIPLY", mth("SUBTRACT", ns.outputs[0], .38), 5.0)), wear)
        dirt = mth("MULTIPLY", mth("SUBTRACT", .92, ao.outputs["AO"]), mth("ADD", big.outputs[0], .35))
        dirt = mth("MULTIPLY", dirt, 1.1 if n not in ("glass", "red", "dial") else .2)
        g = mth("ADD", mth("MULTIPLY", mth("SUBTRACT", big.outputs[0], .5, False), .9 * (grain + .25), False), 1.0, False)
        def mix(fac, a, c, name="mix"):
            q = N("ShaderNodeMix"); q.data_type = "RGBA"
            L(fac, q.inputs["Factor"]) if not isinstance(fac, float) else None
            for s_, v in (("A", a), ("B", c)):
                sock = [i for i in q.inputs if i.name == s_ and i.type == "RGBA"][0]
                if isinstance(v, tuple): sock.default_value = (*v, 1)
                else: L(v, sock)
            return [o for o in q.outputs if o.type == "RGBA"][0]
        cg = N("ShaderNodeVectorMath"); cg.operation = "SCALE"; cg.inputs[0].default_value = col; L(g, cg.inputs["Scale"])
        bare = (.30, .29, .28) if n not in ("leather", "canvas", "rubber") else tuple(min(1, c * 3.2) for c in col)
        c1 = mix(edge, cg.outputs[0], bare)
        c2 = mix(dirt, c1, (.020, .016, .012))
        r1 = mth("ADD", mth("ADD", rough, mth("MULTIPLY", mth("SUBTRACT", big.outputs[0], .5, False), .30 if n != "glass" else 0.0, False), False), mth("MULTIPLY", dirt, .5), True)
        me_ = mth("MULTIPLY", mth("MAXIMUM", metal, mth("MULTIPLY", edge, 0 if n in ("leather", "canvas", "rubber") else .8)), mth("SUBTRACT", 1.0, mth("MULTIPLY", dirt, .8)))
        comb = N("ShaderNodeCombineColor")
        L(ao.outputs["AO"], comb.inputs[0]); L(r1, comb.inputs[1]); L(me_, comb.inputs[2])
        # relief: leather, cast metal, canvas
        df = N("ShaderNodeBsdfDiffuse")
        bump = N("ShaderNodeBump"); bump.inputs["Strength"].default_value = min(1, .12 + grain * .5) if grain else .0; bump.inputs["Distance"].default_value = .0012
        fine = N("ShaderNodeTexNoise"); fine.inputs["Scale"].default_value = 420 if n in ("engine", "case") else 260; L(co.outputs["Object"], fine.inputs["Vector"])
        L(fine.outputs[0], bump.inputs["Height"]); L(bump.outputs[0], df.inputs["Normal"])
        m["c"], m["o"] = c2.node.name, comb.name
        mats[n] = m
        m["em"], m["df"] = em.name, df.name


def use(kind):
    for m in mats.values():
        t = m.node_tree
        N = t.nodes
        out = [x for x in N if x.type == "OUTPUT_MATERIAL"][0]
        em = N[m["em"]]
        if kind == "normal":
            t.links.new(N[m["df"]].outputs[0], out.inputs[0])
            continue
        src = N[m["c"]] if kind == "albedo" else N[m["o"]]
        t.links.new([o for o in src.outputs if o.type == "RGBA"][0], em.inputs[0])
        t.links.new(em.outputs[0], out.inputs[0])


make_mats()
S2 = (1, -1)

# ================================================================ the frame and all that sits on it
P = Part("Body")
CR = Vec((0, .40, .06))   # the crank
# --- crankcase
P.prism([(-.27, .30), (-.20, .235), (.16, .215), (.25, .27), (.25, .40), (.16, .49), (-.06, .50), (-.22, .47), (-.28, .40)], -.115, .115, "engine", .012, 2)
P.prism([(-.17, .20), (.14, .185), (.17, .22), (-.20, .24)], -.08, .08, "engine", .006)     # sump
for i in range(7):                                                                              # its fins
    P.box((-.075 + .025 * i, .195, -.01), (.006, .03, .27), "engine", 0)
# right: clutch; left: the generator
for s, z, r, r2 in ((-1, -.085, .098, .070), (-1, .115, .070, .045), (1, .09, .085, .060), (1, -.17, .052, .03)):
    y = .375 if r > .09 else .37
    P.lathe((s * .112, y, z), (s, 0, 0), [(r + .012, 0), (r + .012, .018), (r, .026), (r * .97, .036), (r2, .050), (r2 * .92, .046), (r2 * .3, .047), (0, .047)], "case", 28)
    for k in range(6):
        a = math.tau * (k + .5) / 6
        P.bolt((s * .128, y + math.sin(a) * (r + .003), z + math.cos(a) * (r + .003)), (s, 0, 0), .006, .007)
P.box((-.138, .372, .01), (.035, .11, .15), "case", .012, None, 2)
P.box((.128, .36, -.04), (.028, .10, .17), "case", .010, None, 2)
P.lathe((-.16, .30, .115), (-1, 0, 0), [(.016, 0), (.016, .012), (.010, .014), (0, .014)], "brass", 10)
# --- two cylinders in a V
for sgn, ang in ((1, math.radians(27)), (-1, math.radians(-27))):
    up = Vec((0, math.cos(ang), math.sin(ang)))
    fw = Vec((0, -math.sin(ang), math.cos(ang)))
    base = CR + up * .075
    R = Matrix((Vec((1, 0, 0)), up, fw)).transposed()
    P.lathe(base, up, [(.060, 0), (.060, .175)], "engine", 16)
    for i in range(9):
        w = .150 + .012 * math.sin(i / 8 * math.pi)
        P.box(base + up * (.028 + .0165 * i), (w, .0055, w * 1.0), "engine", .0018 if QUICK else .002, R)
    P.box(base + up * .188, (.150, .034, .142), "engine", .010, R, 2)
    P.box(base + up * .218, (.118, .036, .124), "case", .014, R, 3)
    for x in (-.045, .045):
        for zz in (-.045, .045):
            P.bolt(base + up * .234 + Vec((x, 0, 0)) + fw * zz, up, .008, .008)
    # the plug and its lead, on the left
    plug = base + up * .175 + Vec((.075, 0, 0))
    P.lathe(plug, (1, .35, 0), [(.009, 0), (.009, .012), (.012, .013), (.012, .045), (.007, .05), (0, .05)], "rubber", 8)
    P.tube([plug + Vec((.045, .016, 0)), plug + Vec((.06, .05, 0)), Vec((.05, .70, .03 + .02 * sgn)), Vec((.02, .74, .02))], .0035, "rubber", 5, 4)
    # push-rod tubes, on the right
    for q in (-.022, .012):
        P.tube([CR + Vec((-.085, .02, 0)) + fw * q + up * .04, base + up * .20 + Vec((-.072, 0, 0)) + fw * q], .0075, "chrome", 8)
# --- between them: breather and carburettor
P.box((0, .585, .06), (.07, .07, .085), "engine", .012)
P.lathe((-.055, .60, .06), (-1, 0, 0), [(.022, 0), (.022, .03), (.055, .036), (.062, .045), (.062, .070), (.056, .078), (.02, .080), (0, .080)], "case", 28)
P.lathe((-.137, .60, .06), (-1, 0, 0), [(.030, 0), (.030, .003), (0, .003)], "brass", 20)
# --- exhausts, both to the right
for sgn, z0, yy, back in ((1, .30, .33, -.86), (-1, -.17, .425, -.90)):
    ang = math.radians(27) * sgn
    port = CR + Vec((0, math.cos(ang), math.sin(ang))) * .245 + Vec((-.03, 0, .06 * sgn))
    if sgn > 0:
        way = [port, port + Vec((-.03, .0, .075)), port + Vec((-.085, -.10, .105)), Vec((-.150, .33, .27)), Vec((-.175, .285, .12)), Vec((-.180, .290, -.12)), Vec((-.185, .325, -.32))]
    else:
        way = [port, port + Vec((-.05, 0, -.055)), port + Vec((-.115, -.03, -.075)), Vec((-.172, .50, -.28)), Vec((-.182, .43, -.34)), Vec((-.186, .425, -.42))]
    P.tube(way, .0195, "exhaust", 12, 5)
    P.lathe(port + (way[1] - way[0]).normalized() * .004, way[1] - way[0], [(.028, 0), (.030, .006), (.028, .014), (.020, .016)], "steel", 12)
    end = way[-1]
    d = (Vec((-.200, yy + .035, back)) - end).normalized()
    L_ = (Vec((-.200, yy + .035, back)) - end).length
    P.lathe(end - d * .01, d, [(.021, 0), (.026, .01), (.040, .06), (.043, .10), (.043, L_ - .06), (.038, L_ - .02), (.030, L_), (.026, L_), (.024, L_ - .05), (0, L_ - .05)], "exhaust", 18)
    P.lathe(end + d * .09, d, [(.0445, 0), (.0455, .004), (.0455, .012), (.0445, .016)], "steel", 18)
    P.lathe(end + d * (L_ - .09), d, [(.0445, 0), (.0455, .004), (.0455, .012), (.0445, .016)], "steel", 18)
P.box((-.165, .40, -.46), (.012, .16, .03), "frame", .003)
# --- the frame's tubes
top = HEAD + Vec((0, .02, -.02))
P.lathe(HEAD - UPW * .075, UPW, [(.030, 0), (.034, .006), (.034, .144), (.030, .15)], "frame", 16)
P.tube([HEAD + UPW * .04, Vec((0, .84, .20)), Vec((0, .755, -.12)), Vec((0, .74, -.30))], .021, "frame", 10, 4)
for s in S2:
    P.tube([HEAD - UPW * .05 + Vec((s * .018, 0, 0)), Vec((s * .075, .62, .345)), Vec((s * .115, .33, .285)), Vec((s * .118, .205, .20)), Vec((s * .118, .200, -.10)), Vec((s * .118, .24, -.25)), Vec((s * .105, .40, -.315)), Vec((s * .095, .66, -.33)), Vec((s * .085, .745, -.38))], .0145, "frame", 9, 4)
    P.tube([Vec((s * .055, .77, -.10)), Vec((s * .09, .745, -.38)), Vec((s * .095, .765, -.66)), Vec((s * .06, .79, -.77))], .0135, "frame", 8, 4)
    P.tube([Vec((s * .105, .42, -.315)), Vec((s * .095, .74, -.60))], .011, "frame", 8)
    P.box((s * .11, .41, -.305), (.022, .11, .09), "frame", .008)
    # swinging arm, shock absorber
    P.tube([Vec((s * .085, .385, -.30)), Vec((s * .105, .36, -.42)), AR + Vec((s * .105, 0, -.02))], [.020, .019, .017], "frame", 9, 3)
    P.box(AR + Vec((s * .105, 0, -.015)), (.020, .052, .10), "case", .006)
    P.lathe(AR + Vec((s * .115, 0, 0)), (s, 0, 0), [(.018, 0), (.018, .010), (.010, .014), (0, .014)], "steel", 8)
    a, c = AR + Vec((s * .132, .035, .045)), Vec((s * .132, .735, -.535))
    P.tube([a, c], .0095, "chrome", 8)
    ax = (c - a).normalized()
    ln = (c - a).length
    P.lathe(a, ax, [(.017, 0), (.017, .04), (.022, .042), (.022, .09), (.013, .10)], "black", 12)
    P.lathe(a + ax * (ln - .12), ax, [(.026, 0), (.028, .01), (.028, .095), (.018, .10), (.016, .12)], "black", 12)
    k = 9 if not QUICK else 5
    P.tube([a + ax * (.055 + (ln - .17) * t / (k * 10)) + (Vec((1, 0, 0)) * math.cos(math.tau * t / 10) + ax.cross(Vec((1, 0, 0))) * math.sin(math.tau * t / 10)) * .0235 for t in range(k * 10 + 1)], .0036, "steel", 4)
    # pegs, on their brackets
    P.prism([(-.115, .30), (-.02, .33), (-.02, .355), (-.10, .40), (-.13, .37)], s * .125 if s > 0 else -.137, .137 if s > 0 else -.125, "case", .003)
    P.tube([Vec((s * .13, .335, -.065)), Vec((s * .20, .335, -.065))], .009, "steel", 8)
    P.tube([Vec((s * .195, .335, -.065)), Vec((s * .295, .335, -.065))], [.0145, .0145], "rubber", 10)
    for q in range(5):
        P.lathe((s * (.205 + .019 * q), .335, -.065), (s, 0, 0), [(.0145, 0), (.0168, .002), (.0168, .009), (.0145, .011)], "rubber", 10)
# pedals: gear (left), brake (right)
P.tube([Vec((.135, .33, .01)), Vec((.150, .325, .06)), Vec((.155, .335, .115))], .0065, "steel", 7, 3)
P.tube([Vec((.150, .335, .115)), Vec((.205, .335, .115))], .0085, "rubber", 8)
P.tube([Vec((-.135, .30, -.05)), Vec((-.205, .285, .03)), Vec((-.215, .305, .10))], .0065, "steel", 7, 3)
P.box((-.220, .308, .115), (.045, .010, .035), "steel", .003)
# --- tank, seat, tail
TW = .142
P.loft([(.375, .845, .885, .030, .8, 2.2), (.368, .815, .915, .058, .8, 2.3), (.345, .790, .940, .088, .75, 2.5), (.29, .775, .957, .118, .70, 2.7), (.20, .765, .960, TW, .66, 2.8), (.09, .757, .945, .138, .66, 2.8), (-.02, .752, .912, .112, .72, 2.7), (-.10, .752, .872, .086, .80, 2.6), (-.135, .757, .848, .070, .85, 2.4)], "black", 28 if not QUICK else 20)
P.lathe((0, .952, .215), (0, 1, -.03), [(.036, 0), (.036, .010), (.031, .017), (.012, .019), (0, .019)], "case", 20)
for s in S2:  # knee pads
    P.loft([(z, y0, y1, .0065, 1, 4) for z, y0, y1 in ((.13, .82, .87), (.12, .805, .885), (.02, .795, .872), (-.06, .795, .845), (-.07, .805, .835))], "rubber", 12)
    for v in list(P.bm.verts)[-60:]:
        z = -v.co.y
        w = np.interp(z, [-.10, -.02, .09, .20], [.086, .112, .138, .142])
        v.co.x += s * (w - .002 - .004)
SEAT = [(-.055, .800, .822, .050, .9, 2.6), (-.075, .775, .840, .088, .85, 2.8), (-.13, .760, .832, .108, .8, 3), (-.22, .757, .818, .128, .8, 3), (-.32, .757, .814, .134, .8, 3), (-.42, .757, .822, .128, .8, 3), (-.50, .760, .840, .116, .8, 3), (-.58, .765, .850, .106, .8, 3), (-.655, .772, .853, .098, .8, 3), (-.70, .782, .848, .086, .8, 2.7), (-.712, .800, .835, .060, .9, 2.4)]
P.loft(SEAT, "leather", 24)
for z in (-.26, -.34, -.42):  # its seams
    w = np.interp(-z, [.13, .32, .50], [.108, .134, .116])
    y = np.interp(-z, [.22, .32, .42], [.818, .814, .822])
    P.tube([Vec((-w * .985, y - .022, z)), Vec((-w * .9, y - .005, z)), Vec((-w * .5, y + .0005, z)), Vec((w * .5, y + .0005, z)), Vec((w * .9, y - .005, z)), Vec((w * .985, y - .022, z))], .0026, "dark", 4, 3)
P.tube([Vec((s_ * w, y, z)) for s_, w, y, z in [(1, .112, .765, -.14), (1, .134, .764, -.32), (1, .110, .772, -.58), (1, .075, .786, -.70), (-1, .075, .786, -.70), (-1, .110, .772, -.58), (-1, .134, .764, -.32), (-1, .112, .765, -.14)]], .004, "leather", 5, 3)
# rear mudguard: a strip round the wheel
def guard(part, c, r, a0, a1, w, mat, n=14, drop=.018, thick=.003):
    out, inn = [], []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        d = Vec((0, math.sin(a), math.cos(a)))
        row = [(-1, 1.0), (-.92, .35), (-.55, .06), (0, 0), (.55, .06), (.92, .35), (1, 1.0)]
        out.append([c + d * (r - drop * q) + Vec((x * w, 0, 0)) for x, q in row])
        inn.append([c + d * (r - drop * q - thick) + Vec((x * (w - .001), 0, 0)) for x, q in row])
    part.skin([o + i[::-1] for o, i in zip(out, inn)], mat)
guard(P, AR + Vec((0, .035, 0)), .372, math.radians(62), math.radians(158), .085, "black", 16)
P.box((0, .735, -.955), (.05, .018, .06), "black", .006)
# tail lamp, plate
P.loft([(-.965, .690, .748, .040, 1, 3), (-.985, .680, .755, .050, 1, 3), (-1.005, .682, .752, .048, 1, 3)], "black", 16)
P.loft([(-1.005, .688, .746, .043, 1, 3), (-1.018, .691, .743, .040, 1, 3), (-1.022, .700, .734, .028, 1, 2.6)], "red", 16)
P.box((0, .60, -1.034), (.18, .12, .004), "canvas", .002, Matrix.Rotation(math.radians(-14), 3, "X"))
P.tube([Vec((0, .69, -.96)), Vec((0, .62, -1.03))], .008, "frame", 6)
# side covers with nothing on them, battery box, oil tank
for s in S2:
    P.loft([(z, y0, y1, .012, 1, 3) for z, y0, y1 in ((-.115, .60, .68), (-.13, .55, .715), (-.22, .52, .735), (-.33, .53, .735), (-.35, .56, .71))], "black", 14)
    for v in list(P.bm.verts)[-70:]:
        v.co.x += s * .092
P.box((0, .62, -.23), (.14, .20, .17), "frame", .012)
# chain, on the left
CX = .098
def sprocket(part, c, r, teeth, mat="steel"):
    n = teeth * 2
    ring = lambda x: [Vec((x, c.y + math.sin(math.tau * k / n) * r * (1 if k % 2 else .94), c.z + math.cos(math.tau * k / n) * r * (1 if k % 2 else .94))) for k in range(n)]
    part.skin([ring(CX - .003), ring(CX + .003)], mat)
FS = Vec((0, .385, -.205))
P.lathe(FS + Vec((CX - .012, 0, 0)), (1, 0, 0), [(.036, 0), (.036, .024), (0, .024)], "steel", 14)
def chain():
    r1, r2 = .038, .103
    d = AR - FS
    L_ = math.hypot(d.y, d.z)
    th = math.atan2(d.y, d.z)
    al = math.acos((r1 - r2) / L_)
    pts = []
    for k in range(7):
        a = th + al + (math.tau - 2 * al) * k / 6
        pts.append(FS + Vec((CX, math.sin(a) * r1, math.cos(a) * r1)))
    for k in range(11):
        a = th - al + 2 * al * k / 10
        pts.append(AR + Vec((CX, math.sin(a) * r2, math.cos(a) * r2)))
    pts.append(pts[0])
    N = []
    for p, q in zip(pts, pts[1:]):
        m = max(1, round((q - p).length / .032))
        N += [p + (q - p) * i / m for i in range(m)]
    n = len(N)
    rows = []
    for i in range(n + 1):
        p = N[i % n]
        t = (N[(i + 1) % n] - N[(i - 1) % n]).normalized()
        o = Vec((1, 0, 0)).cross(t).normalized()
        h = .0062 if i % 2 else .0050
        w = .0095 if i % 2 else .0065
        rows.append([p + o * h + Vec((-w, 0, 0)), p + o * h + Vec((w, 0, 0)), p - o * h + Vec((w, 0, 0)), p - o * h + Vec((-w, 0, 0))])
    P.skin(rows, "engine", caps=(False, False))
chain()
P.tube([Vec((.112, .475, -.20)), Vec((.115, .475, -.40)), Vec((.115, .462, -.62))], [.010, .013, .010], "black", 8, 3)
# the roll behind him: stakes in canvas, two straps
RO = Vec((0, .905, -.625))
prof = [(0, -.205), (.045, -.203), (.056, -.198), (.060, -.18), (.055, -.10), (.061, -.05), (.061, .05), (.055, .10), (.060, .18), (.056, .198), (.045, .203), (0, .205)]
P.lathe(RO, (1, 0, 0), prof, "canvas", 18)
for i, (yy, zz) in enumerate(((.018, .012), (-.016, .018), (.004, -.022), (-.02, -.012))):
    P.lathe(RO + Vec((.19, yy, zz)), (1, 0, .02), [(.013, 0), (.013, .040 + .01 * i), (.002, .085 + .012 * i), (0, .085 + .012 * i)], "leather", 7)
for x in (-.10, .10):
    P.lathe(RO + Vec((x - .013, 0, 0)), (1, 0, 0), [(.0555, 0), (.0605, .002), (.0605, .024), (.0555, .026)], "leather", 18)
    P.box(RO + Vec((x, .032, .054)), (.032, .024, .008), "brass", .002, Matrix.Rotation(math.radians(30), 3, "X"))
    P.tube([RO + Vec((x, -.03, .05)), Vec((x, .80, -.57))], .006, "leather", 5)
    P.tube([RO + Vec((x, -.03, -.05)), Vec((x * .85, .80, -.69))], .006, "leather", 5)
body = P.finish()

# ================================================================ what the handlebar turns (its own frame: at HEAD, Y up along the steering axis)
FK = Matrix((Vec((1, 0, 0)), UPW, FWD)).transposed().to_4x4()
FK.translation = HEAD
F = Part("Fork")
FX = .094
for s in S2:
    base = AF + Vec((s * FX, 0, 0))
    F.tube([base + UPW * .30, base + UPW * .74], .0185, "chrome", 12)
    F.lathe(base - UPW * .035, UPW, [(.012, 0), (.024, .006), (.026, .03), (.0255, .29), (.029, .30), (.029, .325), (.024, .33)], "case", 14)
    bel = [(.024, .325)]
    for i in range(8):
        bel += [(.034 - .0006 * i, .333 + .019 * i), (.025, .3425 + .019 * i)]
    F.lathe(base, UPW, bel, "rubber", 14)
    F.lathe(base + UPW * .735, UPW, [(.0215, 0), (.0215, .010), (.012, .014), (0, .014)], "steel", 12)
    F.lathe(AF + Vec((s * (FX - .02), 0, 0)), (s, 0, 0), [(.017, 0), (.017, .055), (.009, .06), (0, .06)], "steel", 10)
RT = Matrix((Vec((1, 0, 0)), UPW, FWD)).transposed()
for h, th, d in ((.530, .030, .070), (.690, .024, .066)):  # clamps
    c = AF + UPW * h
    F.box(c - FWD * .020, (.15, th, d), "case", .010, RT, 2)
    for s in S2:
        F.lathe(c + Vec((s * FX, 0, 0)) - UPW * th * .5, UPW, [(.024, 0), (.032, .003), (.032, th - .003), (.024, th)], "case", 16)
# bar
BAR = AF + UPW * .745 - FWD * .02
GRIP = [Vec((s * .30, 1.045, .345)) for s in S2]
for s in S2:
    F.tube([BAR, BAR + Vec((s * .07, 0, 0)), BAR + Vec((s * .13, .035, -.008)), Vec((s * .215, 1.055, .385)), Vec((s * .30, 1.045, .345)), Vec((s * .405, 1.030, .295))], .011, "black", 10, 5)
    F.box(BAR + Vec((s * .04, -.012, 0)), (.028, .036, .034), "case", .006, RT)
    d = (Vec((s * .405, 1.030, .295)) - Vec((s * .275, 1.048, .357))).normalized()
    g = Vec((s * .275, 1.048, .357))
    F.lathe(g, d, [(.013, 0), (.024, .002), (.024, .007), (.0165, .010)] + [(.0162 + (.0012 if i % 2 else 0), .012 + .0085 * i) for i in range(14)] + [(.0185, .134), (.0185, .141), (.012, .145), (0, .145)], "rubber", 12)
    F.box(g - d * .022, (.034, .036, .042), "black", .006, d.to_track_quat("X", "Y").to_matrix() if s > 0 else (-d).to_track_quat("X", "Y").to_matrix())
    # lever
    a = g - d * .020 + FWD * .030
    F.tube([a, a + d * .03 + Vec((0, -.002, .030)), a + d * .09 + Vec((0, -.006, .036)), a + d * .150 + Vec((0, -.004, .026))], [.006, .0065, .0055, .006], "steel", 7, 3)
    # cables
    F.tube([a + Vec((0, .004, .008)), a + Vec((-s * .06, .035, .070)), Vec((s * .06, .98, .56)), Vec((s * .045, .84, .50))], .0036, "rubber", 5, 5)
    # mirror, only on the left
    if s > 0:
        m = g + Vec((.0, .012, .005))
        F.tube([m, m + Vec((.010, .055, .010)), m + Vec((.045, .125, .006))], .0042, "black", 6, 3)
        F.lathe(m + Vec((.050, .137, .010)), (0, .05, -1), [(0, -.018), (.030, -.014), (.043, 0), (.043, .004), (.040, .005)], "black", 18)
        F.lathe(m + Vec((.050, .137, .010)), (0, .05, -1), [(.040, .0045), (0, .0045)], "chrome", 18)
# clocks
for x, r in ((.042, .037), (-.045, .029)):
    c = BAR + Vec((x, .028, .045))
    ax = Vec((0, .80, -.60)).normalized()
    F.lathe(c - ax * .035, ax, [(0, 0), (r * .7, .002), (r, .014), (r, .037), (r * 1.05, .039), (r * 1.05, .045), (r * .93, .046), (r * .93, .040)], "black", 20)
    F.lathe(c - ax * .035, ax, [(r * .93, .040), (0, .040)], "dial", 20)
    F.box(c + ax * .0065 + Vec((r * .25, .3 * r, .2 * r)) * .9, (r * .9, .002, .003), "red", 0, Matrix.Rotation(.7, 3, "Y"))
# headlamp
LC = AF + UPW * .585 + FWD * .125
HL = Vec((0, -.03, 1)).normalized()
F.lathe(LC, HL, [(0, -.105), (.030, -.102), (.062, -.080), (.084, -.040), (.090, 0), (.090, .018), (.096, .020), (.097, .032), (.091, .038), (.085, .036)], "black", 28)
F.lathe(LC, HL, [(.0985, .019), (.0985, .031), (.0915, .0385), (.0862, .036)], "chrome", 28)
for s in S2:
    F.box(LC + Vec((s * .100, -.005, -.02)), (.012, .035, .030), "case", .004)
    F.tube([LC + Vec((s * .100, 0, -.03)), AF + UPW * .60 + Vec((s * .094, 0, .02))], .008, "frame", 7)
# front mudguard, brake
guard(F, AF, .358, math.radians(38), math.radians(138), .062, "black", 14)
for s in S2:
    for a in (55, 118):
        r = math.radians(a)
        F.tube([AF + Vec((s * .058, math.sin(r) * .350, math.cos(r) * .350)), AF + Vec((s * .086, .11, -.02))], .0045, "frame", 6)
F.box(AF + Vec((-.080, .095, -.105)), (.040, .075, .052), "case", .009, Matrix.Rotation(math.radians(-35), 3, "X"), 2)
F.tube([AF + Vec((-.080, .13, -.12)), AF + Vec((-.10, .30, -.17)), HEAD + Vec((-.085, -.02, .05))], .004, "rubber", 5, 5)
fork = F.finish()
# the lamp's glass and its silver bowl: a mesh of its own, it is lit from within
G = Part("Lamp")
G.lathe(LC, HL, [(.0862, .036), (.078, .043), (.050, .050), (.022, .053), (0, .0535)], "glass", 28)
lamp = G.finish()


# ================================================================ wheels (their own middle is the axle)
def wheel(name, r, w, rim_r, disc_x, disc_r, drum=False, sprock=False):
    W = Part(name)
    seg = 44 if not QUICK else 30
    o = Vec((0, 0, 0))
    X = (1, 0, 0)
    hw = w / 2
    # tyre
    W.lathe(o, X, [(rim_r + .004, -hw * .78), (rim_r + .020, -hw * .95), (r - .045, -hw), (r - .024, -hw * .93), (r - .010, -hw * .62), (r - .0045, 0), (r - .010, hw * .62), (r - .024, hw * .93), (r - .045, hw), (rim_r + .020, hw * .95), (rim_r + .004, hw * .78)], "rubber", seg)
    # tread: a middle row and slanting shoulders
    n = 34 if not QUICK else 20
    for i in range(n):
        for row, (x0, x1, dr0, dr1, sh) in enumerate(((-.30, .30, .0, .0, 0), (.36, .86, .003, .017, .35), (-.86, -.36, .017, .003, -.35))):
            a0 = math.tau * (i + (.5 if row else 0)) / n
            da = math.tau / n * .66
            q = []
            for lift in (-.004, .0022):
                for a, xx, dr in ((a0 + (sh * da if row and abs(x0) > .5 else 0), x0, dr0), (a0 + (sh * da if row and abs(x1) > .5 else 0), x1, dr1)):
                    for k in (0, 1):
                        rr = r - .0035 - dr + lift
                        q.append(Vec((xx * hw, math.sin(a + k * da) * rr, math.cos(a + k * da) * rr)))
            v = [W._v(p) for p in q]
            W._done([W.bm.faces.new([v[k] for k in f]) for f in ((4, 5, 7, 6), (0, 4, 6, 2), (1, 3, 7, 5), (0, 1, 5, 4), (2, 6, 7, 3))], "rubber")
    # rim
    W.lathe(o, X, [(rim_r + .012, -hw * .74), (rim_r + .010, -hw * .80), (rim_r - .004, -hw * .74), (rim_r - .006, -hw * .40), (rim_r - .018, -hw * .15), (rim_r - .020, 0), (rim_r - .018, hw * .15), (rim_r - .006, hw * .40), (rim_r - .004, hw * .74), (rim_r + .010, hw * .80), (rim_r + .012, hw * .74)], "black", seg)
    # hub, spokes
    hb = .050
    W.lathe(o, X, [(.012, -.075), (.022, -.072), (.024, -.055), (hb, -.050), (hb, -.043), (.028, -.036), (.026, 0), (.028, .036), (hb, .043), (hb, .050), (.024, .055), (.022, .072), (.012, .075)], "case", 18)
    ns = 36 if not QUICK else 18
    for i in range(ns):
        s = 1 if i % 2 else -1
        lean = (1 if (i // 2) % 2 else -1) * .85
        a = math.tau * i / ns
        p = Vec((s * .046, math.sin(a + lean) * (hb - .004), math.cos(a + lean) * (hb - .004)))
        q = Vec((s * .006, math.sin(a) * (rim_r - .015), math.cos(a) * (rim_r - .015)))
        W.tube([p, q], .0019, "steel", 3, caps=(False, False))
    # disc
    ring = [(disc_r * .62, 0), (disc_r, 0), (disc_r, .005), (disc_r * .62, .005), (disc_r * .62, 0)]
    W.lathe((disc_x, 0, 0), X, ring, "steel", 40)
    W.lathe((disc_x + .001, 0, 0), X, [(.03, 0), (.050, 0), (.050, .004), (.03, .004)], "case", 16)
    for i in range(6):
        a = math.tau * i / 6
        W.tube([Vec((disc_x + .002, math.sin(a) * .045, math.cos(a) * .045)), Vec((disc_x + .002, math.sin(a + .35) * disc_r * .66, math.cos(a + .35) * disc_r * .66))], .006, "case", 5)
    if sprock:
        sprocket(W, Vec((0, 0, 0)), .108, 38, "steel")
        W.lathe((CX - .02, 0, 0), X, [(.05, 0), (.062, .012), (.062, .020), (.03, .022)], "case", 16)
    return W.finish()


wf = wheel("WheelF", RF, .100, .248, -.060, .150)
wr = wheel("WheelR", RR, .130, .232, -.070, .120, sprock=True)

# ================================================================ the stand (its pivot under the frame, on the left; drawn down)
SP = Vec((.120, .235, .02))
K = Part("Stand")
FOOT = Vec((.268, .044, .055))
K.tube([Vec((0, 0, 0)), Vec((.02, -.01, .004)), (FOOT - SP) * .9, FOOT - SP], [.013, .012, .010, .010], "steel", 8, 2)
K.box(FOOT - SP + Vec((.004, 0, .0)), (.045, .010, .060), "steel", .003)
stand = K.finish()

objs = [body, fork, lamp, wf, wr, stand]
tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}
print("triangles", tris, sum(tris.values()))

# ================================================================ pictures
SIZE = 1024 if QUICK else 2048
for x in objs:
    x.select_set(True)
bpy.context.view_layer.objects.active = body
place = {wf: b(AF), wr: b(AR), stand: b(SP)}
for o, p in place.items():
    o.location = p
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.0015, area_weight=.3)
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(margin=.0018, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")
sc.render.engine = "CYCLES"
sc.cycles.samples = 4 if QUICK else 24
sc.world = bpy.data.worlds.new("w")
from PIL import Image
for kind in ("albedo", "orm", "normal"):
    use(kind)
    im = bpy.data.images.new(kind, SIZE, SIZE, float_buffer=True)
    im.colorspace_settings.name = "Non-Color"
    for m in mats.values():
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = im
        m.node_tree.nodes.active = t
    bpy.ops.object.bake(type="NORMAL" if kind == "normal" else "EMIT", margin=6, use_clear=True)
    a = np.empty(SIZE * SIZE * 4, "f4")
    im.pixels.foreach_get(a)
    a = a.reshape(SIZE, SIZE, 4)[::-1, :, :3]
    if kind == "albedo":
        a = np.where(a <= .0031308, a * 12.92, 1.055 * np.clip(a, 0, 1) ** (1 / 2.4) - .055)
    pic = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype("u1"))
    pic.resize((1024, 1024) if kind != "normal" else (1024, 1024), Image.LANCZOS).save(os.path.join(OUT, "bike_%s.jpg" % kind), quality=90, subsampling=0)

# ================================================================ out
one = bpy.data.materials.new("Bike")
for o in objs:
    o.data.materials.clear()
    o.data.materials.append(one)
    for p in o.data.polygons:
        p.material_index = 0
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # game -> Blender
M = C @ FK @ C.inverted()
fork.data.transform(M.inverted())
fork.matrix_world = M
lamp.data.transform(M.inverted())
lamp.parent = fork
wf.parent = fork
wf.matrix_parent_inverse = Matrix.Identity(4)
wf.matrix_basis = M.inverted() @ Matrix.Translation(b(AF))
for o in objs:
    m = o.modifiers.new("t", "TRIANGULATE")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "bike.glb"), export_format="GLB", use_selection=True, export_apply=True, export_yup=True, export_materials="PLACEHOLDER", export_tangents=True, export_animations=False)
print("lamp", tuple(round(c, 4) for c in LC + HL * .05), "head", tuple(round(c, 4) for c in HEAD), "size", os.path.getsize(os.path.join(OUT, "bike.glb")))
if "--save" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--save") + 1])
