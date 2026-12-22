"""Who they are: figure, face, size, triangles. Colours are at the top of each one's paint_<who>.py.
A target with "/*-" goes to both sides; a pair of strengths makes them uneven."""
import numpy as np

st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))


def pointed(f, up=0.010, back=0.007):
    """The top of each ear drawn up and back to a point."""
    f.joints(); v = f.v
    for k in "lr":
        s = 1 if k == "l" else -1
        e = f.J[k + "-eye"]
        ear = np.array([i for i in range(13380) if v[i, 0] * s > 0.064 and abs(v[i, 2] - e[2] + 0.005) < 0.055 and v[i, 1] > e[1] + 0.055 and v[i, 1] < e[1] + 0.145])
        ear = ear[f.W[ear][:, f.names.index("Head")] > 0.5] if len(ear) else ear
        out = v[ear, 0] * s
        rim = st(np.percentile(out, 45), np.percentile(out, 80), out)
        top, low = v[ear, 2].max(), v[ear, 2].min(); h = (v[ear, 2] - low) / (top - low)
        yb = v[ear, 1]; yc = yb[h > 0.8].mean() if (h > 0.8).any() else yb.mean()
        k_ = st(0.55, 1.0, h) * rim * np.exp(-((yb - yc - 0.004) / 0.011) ** 2)
        v[ear] += k_[:, None] * np.array([s * 0.002, back, up])
    f.joints()


def giant(f):
    """The Doorman beyond what a target gives: a brow like a ledge, hands half as big again, a neck that runs into the shoulders."""
    f.joints(); J = f.J; w = {n: f.W[:, i] for i, n in enumerate(f.names)}
    for S, a in (("Left", "l"), ("Right", "r")):
        k = sum(x for n, x in w.items() if n.startswith(S + "Hand")); c = J[a + "-hand"]
        for n, ix in f.grp.items():  # (what marks the finger joints has no weights of its own)
            if n.startswith(f"joint-{a}-finger"):
                k[ix] = 1.0
        f.v += (f.v - c) * (0.20 * k)[:, None]
    e = (J["l-eye"] + J["r-eye"]) / 2; r = f.v - e; H = 1.0
    b = np.exp(-((r[:, 2] - 0.017) / 0.011) ** 2) * st(0.058, 0.030, np.abs(r[:, 0])) * st(0.035, 0.0, r[:, 1]); b[13380:] = 0
    f.v += b[:, None] * np.array([0, -0.0065, -0.0025])
    f.joints(); pointed(f)


FACE = {"hands/mindfront_hand_fingers_correction": 0.8, "hands/*-hand-fingers-length-incr": 0.45, "ears/*-ear-shape-pointed": 1.0, "ears/*-ear-lobe-decr": 0.5}

ALL = {
    "driver": {   # the man: an ordinary fledgling, lean, a long leather coat
        "shape": pointed, "claw": 0.0, "shoes": "shoes01/clothes/toigo_ankle_boots_male", "hair": 0.010,
        "tris": {"coat": 2700, "trousers": 900, "shirt": 420, "shoes": 420, "head": 4100, "hand": 560},
        "height": 1.78,
        "macro": {"gender": 1.0, "age": 0.50, "muscle": 0.66, "weight": 0.30, "proportions": 0.80, "height": 0.55,
                  "cupsize": 0.5, "firmness": 0.4, "race": {"african": 0.0, "caucasian": 1.0, "asian": 0.0}},
        "targets": {**FACE,
            "torso/torso-vshape-incr": 0.25, "torso/measure-shoulder-dist-decr": 0.7, "neck/neck-scale-horiz-decr": 0.15,
            "head/head-fat-decr": 0.70, "head/head-rectangular": 0.25, "head/head-scale-horiz-decr": 0.20, "head/head-back-scale-depth-incr": 0.2,
            "cheek/*-cheek-bones-incr": 0.90, "cheek/*-cheek-volume-decr": 0.75, "cheek/*-cheek-inner-decr": 0.35,
            "chin/chin-width-incr": 0.22, "chin/chin-bones-incr": 0.70, "chin/chin-prominent-incr": 0.30, "chin/chin-height-incr": 0.15, "chin/chin-jaw-drop-decr": 0.3,
            "forehead/forehead-nubian-incr": 0.25, "forehead/forehead-temple-decr": 0.35, "forehead/forehead-scale-vert-incr": 0.10,
            "nose/nose-scale-horiz-decr": 0.15, "nose/nose-hump-incr": 0.15, "nose/nose-point-width-decr": 0.15, "nose/nose-trans-backward": 0.15,
            "eyes/*-eye-corner2-up": 0.10, "eyes/*-eye-push1-in": 0.50, "eyes/*-eye-push2-in": 0.35, "eyes/*-eye-height2-decr": 0.10,
            "mouth/mouth-scale-horiz-incr": 0.30, "mouth/mouth-upperlip-volume-decr": 0.6, "mouth/mouth-lowerlip-volume-decr": 0.45, "mouth/mouth-laugh-lines-in": 0.1,
            "faceunits/browDownLeft": 0.75, "faceunits/browDownRight": 0.70, "faceunits/noseSneerLeft": 0.15, "faceunits/noseSneerRight": 0.10, "faceunits/jawOpen": 0.03,
        },
    },
    "waitress": {   # the woman
        "shape": pointed, "claw": 0.0, "shoes": "shoes01/clothes/toigo_ankle_boots_female", "hair": 0.012,
        "tris": {"coat": 2100, "under": 260, "trousers": 800, "boot": 500, "shoes": 420, "head": 4100, "hand": 560},
        "height": 1.68,
        "macro": {"gender": 0.0, "age": 0.48, "muscle": 0.62, "weight": 0.30, "proportions": 0.85, "height": 0.55,
                  "cupsize": 0.45, "firmness": 0.8, "race": {"african": 0.0, "caucasian": 0.75, "asian": 0.25}},
        "targets": {**FACE,
            "head/head-fat-decr": 0.55, "head/head-oval": 0.35, "head/head-scale-horiz-decr": 0.10, "head/head-diamond": 0.20,
            "cheek/*-cheek-bones-incr": 0.90, "cheek/*-cheek-volume-decr": 0.60, "cheek/*-cheek-inner-decr": 0.25,
            "chin/chin-width-decr": 0.35, "chin/chin-bones-incr": 0.30, "chin/chin-jaw-drop-decr": 0.2,
            "nose/nose-scale-horiz-decr": 0.15, "nose/nose-point-width-decr": 0.15, "nose/nose-volume-decr": 0.1, "nose/nose-trans-backward": 0.3, "nose/nose-point-up": 0.1,
            "eyes/*-eye-corner2-up": 0.65, "eyes/*-eye-scale-incr": 0.35, "eyes/*-eye-push2-in": 0.2,
            "mouth/mouth-upperlip-volume-incr": 0.35, "mouth/mouth-lowerlip-volume-incr": 0.35, "mouth/mouth-cupidsbow-incr": 0.3,
            "eyebrows/eyebrows-angle-up": 0.5, "faceunits/browDownLeft": 0.45, "faceunits/browDownRight": 0.45, "faceunits/jawOpen": 0.04,
        },
    },
    "doorman": {
        "shape": giant, "claw": 0.0, "shoes": "makehuman_system_assets/clothes/shoes04", "hair": 0.0,
        "tris": {"coat": 2800, "trousers": 700, "tie": 160, "shoes": 480, "head": 4200, "hand": 900},
        "height": 2.30,
        "macro": {"gender": 1.0, "age": 0.56, "muscle": 0.85, "weight": 0.55, "proportions": 0.75, "height": 0.62,
                  "cupsize": 0.5, "firmness": 0.4, "race": {"african": 0.15, "caucasian": 0.85, "asian": 0.0}},
        "targets": {**FACE,
            "neck/neck-scale-horiz-incr": 0.8, "neck/neck-scale-depth-incr": 0.6, "neck/neck-back-scale-depth-incr": 0.5, "neck/measure-neck-circ-incr": 0.4,
            "torso/measure-shoulder-dist-incr": 0.25, "torso/torso-vshape-incr": 0.5, "torso/torso-scale-depth-incr": 0.35, "torso/torso-muscle-dorsi-incr": 0.6,
            "arms/*-lowerarm-muscle-incr": 0.5, "arms/measure-lowerarm-length-incr": 0.4,
            "hands/*-hand-scale-incr": 1.0, "hands/*-hand-fingers-length-incr": 0.8, "hands/jujube_knobby_knuckles": 0.4,
            "head/head-square": 0.35, "head/head-rectangular": 0.35, "head/head-fat-decr": 0.85, "head/head-scale-vert-incr": 0.10, "head/head-age-incr": 0.10,
            "forehead/forehead-nubian-incr": 0.25, "forehead/forehead-temple-decr": 0.5,
            "chin/chin-width-incr": 0.55, "chin/chin-bones-incr": 0.9, "chin/chin-prominent-incr": 0.45, "chin/chin-height-incr": 0.35, "chin/chin-jaw-drop-decr": 0.5, "chin/chin-cleft-incr": 0.3,
            "nose/nose-hump-incr": 0.35, "nose/nose-width2-incr": 0.2, "nose/nose-width1-incr": 0.2, "nose/nose-greek-incr": 0.35,
            "eyes/*-eye-push1-in": 0.75, "eyes/*-eye-push2-in": 0.7, "eyes/*-eye-corner2-up": 0.15,
            "cheek/*-cheek-bones-incr": 0.9, "cheek/*-cheek-volume-decr": 0.55, "cheek/*-cheek-inner-decr": 0.25,
            "mouth/mouth-scale-horiz-incr": 0.35, "mouth/mouth-upperlip-volume-decr": 0.5, "mouth/mouth-angles-down": 0.35,
            "faceunits/browDownLeft": 1.0, "faceunits/browDownRight": 0.9, "faceunits/jawOpen": 0.03,
        },
    },
    "busman": {   # Walter, who drove the number 14: an older man in his uniform coat and cap
        "shape": pointed, "claw": 0.0, "shoes": "makehuman_system_assets/clothes/shoes04", "hair": 0.026,
        "tris": {"coat": 2500, "trousers": 800, "tie": 160, "shoes": 420, "head": 3700, "hand": 560},
        "height": 1.78,
        "macro": {"gender": 1.0, "age": 0.66, "muscle": 0.60, "weight": 0.45, "proportions": 0.65, "height": 0.55,
                  "cupsize": 0.5, "firmness": 0.4, "race": {"african": 0.0, "caucasian": 1.0, "asian": 0.0}},
        "targets": {**FACE,
            "torso/measure-shoulder-dist-decr": 0.4, "head/head-fat-decr": 0.60, "head/head-rectangular": 0.35, "head/head-age-incr": 0.35,
            "cheek/*-cheek-bones-incr": 0.90, "cheek/*-cheek-volume-decr": 0.70, "cheek/*-cheek-inner-decr": 0.35,
            "chin/chin-width-incr": 0.15, "chin/chin-bones-incr": 0.6, "chin/chin-prominent-incr": 0.2, "chin/chin-jaw-drop-decr": 0.4,
            "forehead/forehead-nubian-incr": 0.35, "nose/nose-hump-incr": 0.45, "nose/nose-scale-vert-incr": 0.2, "nose/nose-volume-decr": 0.2,
            "eyes/*-eye-push1-in": 0.6, "eyes/*-eye-push2-in": 0.5, "eyes/*-eye-bag-incr": 0.25,
            "mouth/mouth-laugh-lines-in": 0.35, "mouth/mouth-upperlip-volume-decr": 0.4, "mouth/mouth-scale-horiz-incr": 0.2,
            "faceunits/browDownLeft": 0.8, "faceunits/browDownRight": 0.7, "faceunits/jawOpen": 0.03,
        },
    },
}
