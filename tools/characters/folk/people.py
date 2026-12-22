"""Who they are: figure, face, size, triangles. Colours are at the top of each one's paint_<who>.py.
A target with "/*-" goes to both sides; a pair of strengths makes them uneven."""

SNARL = {"faceunits/jawOpen": 0.30, "faceunits/browDownLeft": 0.9, "faceunits/browDownRight": 0.8}



def giant(f):
    """What no target gives: a neck as wide as the skull, a small head, great hands, shoulders up round his ears."""
    import numpy as np
    st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    f.joints(); J = f.J; w = {n: f.W[:, i] for i, n in enumerate(f.names)}
    for S, a in (("Left", "l"), ("Right", "r")):
        k = sum(x for n, x in w.items() if n.startswith(S + "Hand")); c = J[a + "-hand"]
        f.v += (f.v - c) * (0.30 * k)[:, None]
    c = J["neck"]; up = f.v[:, 2] - c[2]; H = J["head"][2] - c[2]
    arm = np.clip(sum(x for n, x in w.items() if "Arm" in n or "Hand" in n), 0, 1)
    hd = st(H * 0.6, H * 1.5, up); r = f.v - J["head"]; f.v -= r * (0.13 * hd)[:, None]                      # small head
    nk = np.exp(-((up - H * 0.45) / (H * 0.75)) ** 2) * (1 - arm); q = f.v - c
    f.v += q * [1, 0.75, 0] * (0.30 * nk * (np.abs(q[:, 0]) < 0.2))[:, None]                                   # thick neck
    f.v[:, 2] += 0.030 * np.exp(-((np.abs(q[:, 0]) - 0.115) / 0.06) ** 2) * np.exp(-((up - 0.0) / 0.10) ** 2)    # the muscle from neck to shoulder
    hip = J["l-upper-leg"][2]; f.v[:, 2] = np.where(f.v[:, 2] < hip - 0.02, hip - 0.02 + (f.v[:, 2] - hip + 0.02) * 0.84, f.v[:, 2])  # short legs
    f.v[:, 1] -= 0.020 * hd                                                                                    # carried forward
    f.joints()


ALL = {
    "driver": {
        "height": 1.78,
        "macro": {"gender": 1.0, "age": 0.74, "muscle": 0.42, "weight": 0.86, "proportions": 0.30, "height": 0.50,
                  "cupsize": 0.5, "firmness": 0.4, "race": {"african": 0.0, "caucasian": 1.0, "asian": 0.0}},
        "targets": {
            "stomach/stomach-pregnant-incr": 0.55, "stomach/stomach-tone-decr": 0.6, "torso/measure-waist-circ-incr": 0.35,
            "torso/torso-vshape-decr": 0.35, "torso/measure-shoulder-dist-decr": 0.15,
            "neck/neck-double-incr": 0.75, "neck/neck-scale-horiz-incr": 0.25, "neck/neck-trans-forward": 0.35,
            "legs/*-upperleg-fat-incr": 0.25, "arms/*-lowerarm-fat-incr": 0.2,
            "head/head-fat-incr": 0.45, "head/head-round": 0.25, "head/head-age-incr": 0.75, "head/head-scale-horiz-incr": 0.30,
            "cheek/*-cheek-volume-incr": (0.35, 0.25), "cheek/*-cheek-trans-down": 0.55, "cheek/*-cheek-inner-decr": 0.5,
            "chin/chin-prominent-decr": 0.35, "chin/chin-width-incr": 0.35, "chin/chin-height-decr": 0.15,
            "nose/nose-volume-incr": 0.35, "nose/nose-point-width-incr": 0.45, "nose/nose-point-down": 0.35, "nose/nose-flaring-incr": 0.4, "nose/nose-hump-incr": 0.2,
            "eyes/*-eye-bag-incr": (0.95, 0.85), "eyes/*-eye-bag-out": 0.6, "eyes/*-eye-eyefold-down": (0.55, 0.35), "eyes/*-eye-corner2-down": (0.45, 0.6),
            "eyes/*-eye-push1-in": 0.3, "eyes/*-eye-push2-in": 0.3,
            "forehead/forehead-scale-vert-decr": 0.45, "head/head-scale-vert-decr": 0.25, "forehead/forehead-nubian-incr": 0.15,
            "ears/*-ear-scale-incr": 0.45, "ears/*-ear-lobe-incr": 0.0,
            "mouth/mouth-angles-down": 0.7, "mouth/mouth-laugh-lines-in": 0.8, "mouth/mouth-scale-horiz-incr": 0.30, "mouth/mouth-upperlip-volume-decr": 0.4,
            "asym/asym-nose-1-r": 0.3, "asym/asym-jaw-1-l": 0.35, "asym/asym-mouth-1-r": 0.5, "asym/asym-eye-2-l": 0.3,
            "faceunits/jawOpen": 0.38, "faceunits/browDownLeft": 0.9, "faceunits/browDownRight": 0.7, "faceunits/noseSneerLeft": 0.5, "faceunits/noseSneerRight": 0.7,
            "faceunits/mouthUpperUpLeft": 0.45, "faceunits/mouthUpperUpRight": 0.75, "faceunits/mouthLowerDownLeft": 0.5, "faceunits/mouthLowerDownRight": 0.4,
            "hands/mindfront_hand_fingers_correction": 0.8, "hands/jujube_knobby_knuckles": 0.4,
        },
        "shoes": "makehuman_system_assets/clothes/shoes04", "hair": 0.0,
        "tris": {"shirt": 2500, "trousers": 1500, "shoes": 520, "head": 3200, "hand": 620, "hair": 420},
        "hairpic": ("makehuman_system_assets/hair/short04/short04_diffuse.png", (0.030, 0.029, 0.027)),
    },
    "waitress": {
        "height": 1.68,
        "macro": {"gender": 0.0, "age": 0.52, "muscle": 0.42, "weight": 0.22, "proportions": 0.35, "height": 0.50,
                  "cupsize": 0.32, "firmness": 0.5, "race": {"african": 0.0, "caucasian": 0.85, "asian": 0.15}},
        "targets": {
            "neck/neck-trans-forward": 0.45, "torso/measure-shoulder-dist-decr": 0.1,
            "head/head-fat-decr": 0.75, "head/head-age-incr": 0.25, "head/head-oval": 0.3, "head/head-scale-horiz-decr": 0.15,
            "cheek/*-cheek-volume-decr": (0.9, 0.8), "cheek/*-cheek-bones-incr": 0.75, "cheek/*-cheek-inner-decr": 0.7,
            "chin/chin-width-decr": 0.35, "chin/chin-height-incr": 0.2,
            "nose/nose-width1-decr": 0.3, "nose/nose-hump-incr": 0.25,
            "eyes/*-eye-bag-incr": (0.55, 0.45), "eyes/*-eye-push1-in": 0.45, "eyes/*-eye-push2-in": 0.35, "eyes/*-eye-scale-incr": 0.25,
            "mouth/mouth-scale-horiz-incr": 0.55, "mouth/mouth-lowerlip-volume-decr": 0.4, "mouth/mouth-upperlip-volume-decr": 0.4,
            "asym/asym-jaw-1-r": 0.3, "asym/asym-mouth-1-l": 0.35, "asym/asym-eye-2-r": 0.3,
            "faceunits/jawOpen": 0.44, "faceunits/browDownLeft": 0.35, "faceunits/browDownRight": 0.75, "faceunits/browInnerUp": 0.45,
            "faceunits/eyeWideLeft": 0.75, "faceunits/eyeWideRight": 0.6, "faceunits/noseSneerLeft": 0.6, "faceunits/noseSneerRight": 0.35,
            "faceunits/mouthUpperUpLeft": 0.75, "faceunits/mouthUpperUpRight": 0.5, "faceunits/mouthLowerDownLeft": 0.45, "faceunits/mouthLowerDownRight": 0.6,
            "faceunits/mouthStretchLeft": 0.45, "faceunits/mouthStretchRight": 0.6,
            "hands/mindfront_hand_fingers_correction": 0.8, "hands/jujube_knobby_knuckles": 0.8,
        },
        "shoes": "shoes01/clothes/toigo_ballet_flats", "hair": 0.013, "claw": 0.009,
        "tris": {"bodice": 1500, "skirt": 1100, "head": 3200, "arm": 340, "hand": 620, "leg": 510, "shoes": 300, "hair": 1300},
        "hairpic": ("makehuman_system_assets/hair/ponytail01/ponytail01_diffuse.png", (0.021, 0.0115, 0.0075)), "strands": True,
    },
    "doorman": {
        "height": 2.30,
        "macro": {"gender": 1.0, "age": 0.60, "muscle": 0.80, "weight": 0.86, "proportions": 0.25, "height": 0.62,
                  "cupsize": 0.5, "firmness": 0.4, "race": {"african": 0.15, "caucasian": 0.85, "asian": 0.0}},
        "targets": {
            "neck/neck-scale-horiz-incr": 1.0, "neck/neck-scale-depth-incr": 0.9, "neck/neck-back-scale-depth-incr": 1.0, "neck/measure-neck-circ-incr": 0.8, "neck/neck-scale-vert-decr": 0.7, "neck/neck-trans-forward": 0.6,
            "torso/measure-shoulder-dist-incr": 1.0, "torso/torso-vshape-incr": 0.5, "torso/torso-scale-depth-incr": 0.6, "torso/torso-muscle-dorsi-incr": 0.7, "torso/torso-scale-horiz-incr": 0.4,
            "stomach/stomach-tone-decr": 0.3, "arms/*-upperarm-shoulder-muscle-incr": 0.8, "arms/*-upperarm-fat-incr": 0.3, "arms/*-lowerarm-muscle-incr": 0.8,
            "arms/measure-lowerarm-length-incr": 0.5, "legs/upperlegs-height-decr": 0.9, "legs/lowerlegs-height-decr": 0.9, "legs/*-upperleg-muscle-incr": 0.4,
            "hands/*-hand-scale-incr": 1.0, "hands/*-hand-fingers-diameter-incr": 0.6, "hands/*-hand-fingers-length-incr": 0.4,
            "hands/mindfront_hand_fingers_correction": 0.7, "hands/jujube_knobby_knuckles": 0.6,
            "head/head-scale-vert-decr": 0.5, "head/head-square": 0.7, "head/head-fat-incr": 0.35, "head/head-age-incr": 0.35, "head/head-back-scale-depth-decr": 0.4,
            "forehead/forehead-scale-vert-decr": 0.8, "forehead/forehead-nubian-incr": 0.4, "forehead/forehead-trans-backward": 0.3,
            "chin/chin-width-incr": 0.9, "chin/chin-prominent-incr": 0.35, "chin/chin-height-incr": 0.2, "chin/chin-bones-incr": 0.6,
            "nose/nose-volume-incr": 0.3, "nose/nose-width2-incr": 0.7, "nose/nose-hump-decr": 0.2, "nose/nose-flaring-incr": 0.5, "nose/nose-trans-down": 0.1,
            "eyes/*-eye-scale-incr": 0.15, "eyes/*-eye-push1-in": 0.8, "eyes/*-eye-push2-in": 0.7, "eyes/*-eye-bag-incr": 0.5, "eyes/*-eye-eyefold-down": 0.2,
            "cheek/*-cheek-bones-incr": 0.6, "cheek/*-cheek-volume-incr": 0.2, "ears/*-ear-scale-decr": 0.4, "ears/*-ear-shape-square": 0.4,
            "mouth/mouth-scale-horiz-incr": 0.7, "mouth/mouth-upperlip-volume-decr": 0.6, "mouth/mouth-lowerlip-volume-decr": 0.4, "mouth/mouth-angles-down": 0.6,
            "asym/asym-nose-1-l": 0.6, "asym/asym-jaw-1-r": 0.4, "asym/asym-brown-1-l": 0.3,
            "faceunits/jawOpen": 0.30, "faceunits/browDownLeft": 1.3, "faceunits/browDownRight": 1.1, "faceunits/eyeWideLeft": 0.35, "faceunits/eyeWideRight": 0.45, "faceunits/noseSneerLeft": 1.0, "faceunits/noseSneerRight": 0.7,
            "faceunits/mouthUpperUpLeft": 0.6, "faceunits/mouthUpperUpRight": 0.35, "faceunits/mouthLowerDownLeft": 0.5, "faceunits/mouthLowerDownRight": 0.4,
        },
        "shape": giant,
        "shoes": "makehuman_system_assets/clothes/shoes04", "hair": 0.0, "claw": 0.007,
        "tris": {"jacket": 3300, "trousers": 1300, "shoes": 560, "shirt": 700, "head": 3600, "hand": 900},
    },
}
