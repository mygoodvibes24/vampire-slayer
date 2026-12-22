"""Test pictures: turn.py <who> <out.jpg> [turn|face|pose|far]"""
import sys
from kit import *
import people
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WHO, out, what = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else "turn")
load("done.blend")
a = bpy.data.objects["Skeleton"]; H = people.ALL[WHO]["height"]; k = H / 1.8
bpy.data.objects["Mesh"].hide_render = what == "far"; bpy.data.objects["MeshFar"].hide_render = what != "far"
import pose as P
studio(); sc = bpy.context.scene; sc.view_settings.exposure = 1.3; ps = []
def take(name, turn, at, dist, lens, size, n=12):
    p = f"{out}.{name}.png"; shot(p, at, turn, dist, 0.03, lens, size, n); ps.append(p)
if what in ("turn", "far"):
    P.rest(a); P.arms_down(a); P.twist(a)
    for t in (0, 45, 90, 180): take(f"t{t}", t, (0, 0, 0.94 * k), 4.2 * k, 73, (430, 780))
elif what == "face":
    e = a.data.bones["LeftEye"].head_local; at = (0, e.y + 0.05, e.z - 0.02)
    for t in (0, 35, 90, 180): take(f"f{t}", t, at, 1.1 * k, 100, (560, 700), 20)
elif what == "hands":
    P.rest(a); P.curl(a, "Left", 22); P.curl(a, "Right", 60); P.twist(a); h = a.data.bones["LeftHand"].head_local
    for t, s in ((30, 1), (150, 1), (-60, -1), (-150, -1)): take(f"h{t}", t, (h.x * s, h.y - 0.04, h.z - 0.03), 0.8 * k, 80, (480, 480))
else:
    for n, f, views in (("overhead", P.overhead, (0, 160)), ("crouch", P.crouch, (35, 110)), ("kick", P.kick, (0, 200)), ("torsion", P.torsion, (20,)), ("bent", P.bent, (-30,))):
        P.rest(a); f(a); P.twist(a)
        for t in views: take(f"{n}{t}", t, (0 if n != "kick" else -0.25, 0, (0.95 if n != "crouch" else 0.7) * k), 4.4 * k, 66 if n != "kick" else 60, (460, 600), 10)
sheet(ps, out, "4x" if len(ps) > 4 else None, 1800)
for p in ps: os.remove(p)
