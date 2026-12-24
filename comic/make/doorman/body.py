"""The doorman's measures, shared by sculpt.py, paint.py and rig.py: metres, feet on 0, front is -Y, his left is +X.
2.30 m, with the head of a man of 2.05: what makes a giant is that everything else grew more than it."""
import numpy as np
H = 2.30
S0 = dict(clav=(.045, .010, 1.850), sh=(.330, .020, 1.800), el=(.552, .034, 1.468), wr=(.742, -.062, 1.165),
         hip=(.142, .000, 1.120), knee=(.168, -.022, .600), ank=(.186, .030, .128), ball=(.214, -.128, .040), toe=(.232, -.215, .034))
def lift(z): t = np.clip((np.asarray(z, float) - 1.05) / .70, 0, 1); return z + .055 * t * t * (3 - 2 * t)  # the coat's shoulders, up to his chin
S = {k: (v[0], v[1], float(lift(v[2]))) for k, v in S0.items()}
# ---- a hand in its own space: x along the fingers, y to the thumb's side, z out of the palm
FINGERS = {  # knuckle, way it is spread (degrees), the three bones, their thickness
    'Index': ((.136, .054, -.002), 9, (.070, .050, .040), (.0200, .0178, .0158)),
    'Middle': ((.143, .017, -.006), 1.5, (.078, .056, .043), (.0205, .0182, .0162)),
    'Ring': ((.137, -.020, -.004), -6, (.072, .051, .041), (.0195, .0174, .0155)),
    'Pinky': ((.122, -.054, .003), -15, (.056, .040, .035), (.0172, .0154, .0138))}
THUMB = ((.030, .046, .016), (.080, .098, .026), (.121, .127, .034), (.156, .146, .044)); THUMB_R = (.0290, .0230, .0195)
BENDS = (7, 13, 11)
CLAW = .092; HK = 1.36  # and all of it larger still


def unit(v): v = np.array(v, float); return v / np.linalg.norm(v)


def joints_local():
    """finger -> its four points in the hand's own space"""
    out = {}
    for n, (k, sp, ln, r) in FINGERS.items():
        p = np.array(k, float); pts = [p]; b = 0
        for l, d in zip(ln, BENDS):
            b += np.radians(d); a = np.radians(sp); p = p + l * np.array([np.cos(b) * np.cos(a), np.cos(b) * np.sin(a), np.sin(b)]); pts.append(p)
        out[n] = np.array(pts)
    out['Thumb'] = np.array(THUMB, float)
    return {n: p * HK for n, p in out.items()}


def hand_frame():
    """the left hand: its origin and its three axes as rows"""
    f = unit(np.array(S['wr']) - S['el']); f = unit(f + np.array([-.10, .02, -.16])); back = np.array([.93, .20, .30]); ez = -unit(back - f * (back @ f)); ey = np.cross(ez, f)
    if ey[1] > 0: ey = -ey
    return np.array(S['wr'], float), np.stack([f, ey, ez])


def to_world(p, side=1):
    o, R = hand_frame(); q = np.asarray(p) @ R + o; q = q.copy(); q[..., 0] *= side; return q


HAND = {n: to_world(p) for n, p in joints_local().items()}
# ---- his head was the coat vampire's before it was reshaped: from that one's metres to his
HEAD_K, HEAD_FROM, HEAD_TO = 1.13, np.array([0, -.062, 1.768]), np.array([0, -.062, H])
def head(p): return (np.asarray(p, float) - HEAD_FROM) * HEAD_K + HEAD_TO
SINK = np.array([0, -.036, -.030])  # his head, when all is done: between his shoulders, and ahead of them (rig.py)
# what hangs on his left breast, seen from ahead (x, height before `lift`): the club's pin, and the list of who may come in
PIN = (.176, 1.700); PIN_R = .034
LIST = [(.196, 1.606), (.254, 1.620), (.262, 1.684), (.236, 1.672), (.204, 1.668)]
WELT = [(.184, 1.584), (.268, 1.604), (.263, 1.626), (.179, 1.606)]
# what every point of him is
def slit(z): return np.interp(z, [.40, .80, 1.0, 1.475, 1.60], [-.150, -.112, -.075, -.070, -.070])  # where his left front lies over his right
def gap(z): return np.interp(z, [.40, .80, .985, 1.0], [.050, .020, .0040, -.02])  # and how far they stand apart, half of it
SKIN, CLAWS, COAT, SHIRT, TIE, BUTTON, TROUSERS, SHOE, SCALP, INSIDE = range(10)
FACE_X, FACE_Z = .214, 1.992  # the square of his face's own picture: how wide, and where its lower edge is
