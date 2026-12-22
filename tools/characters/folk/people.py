"""Who they are: figure, face, size, triangles. Colours are at the top of each one's paint_<who>.py.
A target with "/*-" goes to both sides; a pair of strengths makes them uneven."""

SNARL = {"faceunits/jawOpen": 0.30, "faceunits/browDownLeft": 0.9, "faceunits/browDownRight": 0.8}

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
}
