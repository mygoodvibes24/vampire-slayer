"""Test poses: python pose.py <out.jpg> [pose ...]. Turns are given in the world's axes, about the joint, children follow."""
import sys
from common import *

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))  # his left, behind, up


def setup():
    load("dominic.blend")
    return bpy.data.objects["Skeleton"]


def turn(a, bone, axis, deg):
    pb = a.pose.bones[bone]
    pb.rotation_mode = "QUATERNION"
    g = a.data.bones[bone].matrix_local.to_quaternion()
    from mathutils import Quaternion
    pb.rotation_quaternion = pb.rotation_quaternion @ (g.inverted() @ Quaternion(axis, math.radians(deg)) @ g)


def twist(a):
    """What the game does for the helper bones: the forearm takes half the hand's roll, the shoulder end of the
    upper arm gives back most of the arm's own."""
    for s in ("Left", "Right"):
        for src, dst, k in ((s + "Hand", s + "ForeArmTwist", 0.55), (s + "Arm", s + "ArmTwist", -0.65)):
            q = a.pose.bones[src].rotation_quaternion
            # the part of the turn that goes round the bone itself (its Y axis)
            t = 2 * math.atan2(q.y, q.w)
            t = (t + math.pi) % (2 * math.pi) - math.pi
            from mathutils import Quaternion
            p = a.pose.bones[dst]; p.rotation_mode = "QUATERNION"; p.rotation_quaternion = Quaternion((0, 1, 0), t * k)


def curl(a, side, amount, thumb=None):
    b = a.data.bones
    at = lambda n: b[side + "Hand" + n].head_local
    across = (at("Index1") - at("Pinky1")).normalized() * (-1 if side == "Left" else 1)
    hand = b[side + "Hand"].head_local
    along = (at("Middle1") - hand).normalized()
    for f in ("Index", "Middle", "Ring", "Pinky"):
        for j, k in ((1, 0.85), (2, 1.05), (3, 0.75)):
            turn(a, f"{side}Hand{f}{j}", across, amount * k * (1.08 if f in ("Ring", "Pinky") else 1))
    # the thumb swings in a little at its root, then bends about its own hinge and lies over the first two fingers
    t = amount if thumb is None else thumb
    s = 1 if side == "Left" else -1
    palm = (across.cross(along)).normalized()
    p = [b[f"{side}HandThumb{j}"] for j in (1, 2, 3)]
    hinge = (p[1].tail_local - p[1].head_local).cross(p[2].tail_local - p[2].head_local).normalized()
    turn(a, p[0].name, palm, 0.19 * t * s)
    turn(a, p[1].name, hinge, 0.42 * t)
    turn(a, p[2].name, hinge, 0.61 * t)


def rest(a):
    for p in a.pose.bones:
        p.rotation_mode = "QUATERNION"; p.rotation_quaternion = (1, 0, 0, 0); p.location = (0, 0, 0)


def arms_down(a, sides=("Left", "Right")):
    for s in sides:
        k = 1 if s == "Left" else -1
        turn(a, s + "Shoulder", Y, 5 * k)
        turn(a, s + "Arm", Y, 25 * k)
        turn(a, s + "ForeArm", X, 22)
        curl(a, s, 18)


def overhead(a):
    arms_down(a, ("Left",))
    turn(a, "RightShoulder", Y, 26); turn(a, "RightArm", Y, 105); turn(a, "RightArm", X, -10); curl(a, "Right", 78)


def crouch(a):
    arms_down(a)
    a.pose.bones["Hips"].location = a.data.bones["Hips"].matrix_local.to_quaternion().inverted() @ Vector((0, 0.10, -0.47))
    turn(a, "Hips", X, 14)
    for s in ("Left", "Right"):
        k = 1 if s == "Left" else -1
        turn(a, s + "UpLeg", X, -112); turn(a, s + "UpLeg", Z, 16 * k); turn(a, s + "Leg", X, 118); turn(a, s + "Foot", X, -22)
    turn(a, "Spine02", X, 14); turn(a, "Spine01", X, 10); turn(a, "Head", X, -22)


def kick(a):
    turn(a, "Hips", Y, -22)
    turn(a, "LeftUpLeg", Y, 22)
    turn(a, "RightUpLeg", Y, 92); turn(a, "RightUpLeg", X, -10); turn(a, "RightFoot", Y, -10)
    turn(a, "Spine02", Y, -10); turn(a, "Spine01", Y, -8)
    arms_down(a); turn(a, "LeftForeArm", X, -75)


def torsion(a):
    arms_down(a)
    for b, d in (("Hips", -20), ("Spine02", 22), ("Spine01", 24), ("Spine", 20), ("neck", 18), ("Head", 22)):
        turn(a, b, Z, d)


def fist(a):
    for s in ("Left", "Right"):
        curl(a, s, 80)
    ax = a.data.bones["LeftForeArm"]
    d = (ax.tail_local - ax.head_local).normalized()
    turn(a, "LeftHand", d, 80)
    d = a.data.bones["RightForeArm"]; d = (d.tail_local - d.head_local).normalized()
    turn(a, "RightHand", d, -80)


def bent(a):
    arms_down(a)
    turn(a, "RightForeArm", X, -115); turn(a, "LeftForeArm", X, -70); turn(a, "RightArm", X, -30)


POSES = {
    "overhead": (overhead, [(0, (0, 0, 1.35), 3.4, 70), (150, (0, 0, 1.35), 3.4, 70), (215, (0, 0, 1.35), 3.4, 70)]),
    "crouch": (crouch, [(35, (0, 0, 0.7), 3.4, 70), (95, (0, 0, 0.7), 3.4, 70), (200, (0, 0, 0.7), 3.4, 70)]),
    "kick": (kick, [(0, (-0.3, 0, 1.0), 4.4, 70), (40, (-0.3, 0, 1.0), 4.4, 70), (190, (-0.3, 0, 1.0), 4.4, 70)]),
    "torsion": (torsion, [(0, (0, 0, 1.3), 3.0, 75), (60, (0, 0, 1.3), 3.0, 75), (180, (0, 0, 1.3), 3.0, 75)]),
    "bent": (bent, [(0, (0, 0, 1.3), 3.0, 75), (-60, (0, 0, 1.3), 3.0, 75), (180, (0, 0, 1.3), 3.0, 75)]),
    "fist": (fist, [(60, (.50, -.22, 1.15), .9, 80), (150, (.50, -.22, 1.15), .9, 80), (-60, (-.50, -.22, 1.15), .9, 80), (-150, (-.50, -.22, 1.15), .9, 80)]),
    "shoulder": (overhead, [(0, (-.15, 0, 1.50), 1.5, 75), (100, (-.15, 0, 1.50), 1.5, 75), (200, (-.15, 0, 1.50), 1.5, 75)]),
    "crotch": (kick, [(0, (0, 0, .92), 1.5, 70), (-45, (0, 0, .92), 1.5, 70), (180, (0, 0, .92), 1.5, 70)]),
    "grip": (fist, [(0, (-.54, -.28, 1.10), .7, 130), (-60, (-.54, -.28, 1.10), .7, 130), (60, (-.54, -.28, 1.10), .7, 130)]),
    "stand": (arms_down, [(0, (0, 0, .95), 4.2, 72), (40, (0, 0, .95), 4.2, 72), (90, (0, 0, .95), 4.2, 72), (180, (0, 0, .95), 4.2, 72)]),
}
if __name__ == "__main__":
    out = sys.argv[1]; names = sys.argv[2:] or list(POSES)
    a = setup(); studio(); bpy.context.scene.view_settings.exposure = 1.0
    ps = []
    for n in names:
        rest(a); f, views = POSES[n]; f(a); twist(a)
        if n == "grip":  # a 3 cm bar through the closed right hand
            bpy.context.view_layer.update()
            w = lambda b: a.pose.bones["RightHand" + b].head
            ax = (w("Index1") - w("Pinky1")).normalized()
            c = sum((w(f"{q}{j}") for q in ("Index", "Middle", "Ring", "Pinky") for j in (1, 2, 3)), Vector()) / 12
            c = c + ((w("Middle3") + a.pose.bones["RightHand"].head * 0.0) - c) * 0.35
            bpy.ops.mesh.primitive_cylinder_add(radius=0.015, depth=0.30, location=c, rotation=ax.to_track_quat("Z", "Y").to_euler())
        for i, (t, at, d, l) in enumerate(views):
            p = f"{out}.{n}{i}.png"
            shot(p, at, t, d, 0.05, l, (460, 520) if n != "stand" else (420, 780), 16); ps.append(p)
    sheet(ps, out, "6x" if len(ps) > 6 else None, 1900)
