"""Everything that decides how Dominic looks. Change a number here, run build.sh, and he is rebuilt."""

HEIGHT = 1.83  # m, soles of the boots to the top of the hair

# ---- the figure (MakeHuman macros, 0..1)
MACRO = {
    "gender": 1.0, "age": 0.60, "muscle": 0.70, "weight": 0.46, "proportions": 0.62, "height": 0.62,
    "cupsize": 0.5, "firmness": 0.5, "race": {"african": 0.86, "caucasian": 0.10, "asian": 0.04},
}

# ---- body and face, target file -> strength. "l-"/"r-" pairs differ a little on purpose: nobody is even.
TARGETS = {
    "torso/torso-vshape-incr": 0.28, "torso/measure-shoulder-dist-incr": 0.18,
    "neck/neck-scale-horiz-incr": 0.18, "neck/neck-scale-depth-incr": 0.12,
    "stomach/stomach-tone-incr": 0.4,
    # skull and jaw: long and lean, square at the corner of the jaw
    "head/head-rectangular": 0.16, "head/head-oval": 0.15, "head/head-fat-decr": 0.45, "head/head-scale-vert-decr": 0.05,
    "head/head-scale-horiz-decr": 0.12, "head/head-age-incr": 0.30, "head/head-angle-in": 0.10,
    "forehead/forehead-temple-decr": 0.25, "forehead/forehead-nubian-decr": 0.25,
    "chin/chin-width-incr": 0.25, "chin/chin-prominent-incr": 0.28, "chin/chin-height-incr": 0.12,
    "chin/chin-bones-incr": 0.35, "chin/chin-cleft-incr": 0.15,
    "cheek/l-cheek-bones-incr": 0.55, "cheek/r-cheek-bones-incr": 0.47,
    "cheek/l-cheek-volume-decr": 0.35, "cheek/r-cheek-volume-decr": 0.42,
    "cheek/l-cheek-inner-decr": 0.20, "cheek/r-cheek-inner-decr": 0.20,
    # a nose broken once: a small hump, a little off line
    "nose/nose-hump-incr": 0.42, "nose/nose-width1-incr": 0.18, "nose/nose-width2-incr": 0.10, "nose/nose-width3-incr": 0.15,
    "nose/nose-scale-depth-incr": 0.15, "nose/nose-point-down": 0.12, "nose/nose-flaring-incr": 0.12,
    "asym/asym-nose-1-l": 0.30, "asym/asym-nose-3-r": 0.18,
    # tired eyes: heavy upper lids, pouches
    "eyes/l-eye-height2-decr": 0.16, "eyes/r-eye-height2-decr": 0.10, "eyes/l-eye-height1-decr": 0.05, "eyes/r-eye-height1-decr": 0.08,
    "eyes/l-eye-bag-incr": 0.50, "eyes/r-eye-bag-incr": 0.42, "eyes/l-eye-bag-out": 0.35, "eyes/r-eye-bag-out": 0.35,
    "eyes/l-eye-corner2-down": 0.32, "eyes/r-eye-corner2-down": 0.25, "eyes/l-eye-scale-decr": 0.15, "eyes/r-eye-scale-decr": 0.15,
    "eyes/l-eye-eyefold-down": 0.35, "eyes/r-eye-eyefold-down": 0.25,
    "eyebrows/eyebrows-angle-down": 0.18, "eyebrows/eyebrows-trans-down": 0.20, "eyebrows/eyebrows-trans-forward": 0.35,
    "asym/asym-brown-1-l": 0.35, "asym/asym-eye-2-r": 0.15, "asym/asym-jaw-1-r": 0.22, "asym/asym-mouth-1-l": 0.22, "asym/asym-cheek-1-l": 0.15,
    "mouth/mouth-scale-horiz-incr": 0.12, "mouth/mouth-lowerlip-volume-decr": 0.15, "mouth/mouth-upperlip-volume-decr": 0.18,
    "mouth/mouth-angles-down": 0.14, "mouth/mouth-laugh-lines-in": 0.30,
    "ears/l-ear-scale-decr": 0.15, "ears/r-ear-scale-decr": 0.15, "ears/l-ear-rot-backward": 0.2, "ears/r-ear-rot-backward": 0.15,
}
# from the community target packs (CC0): file name -> strength
EXTRA_TARGETS = {
    "hands/mindfront_hand_fingers_correction": 0.8, "hands/mindfront_hand_thenar_eminence": 0.7,
    "hands/mindfront_hand_hypothenar": 0.6, "hands/jujube_knobby_knuckles": 0.45,
    "ears/mindfront_ear_details": 0.8, "nose/mindfront_nose_alar_crease": 0.6, "cheek/elvs_sunken_cheeks_1": 0.25,
}
# face shapes that ship with him: name -> {target: strength}
FACE_SHAPES = {
    "blink": {"faceunits/eyeBlinkLeft": 1.0, "faceunits/eyeBlinkRight": 1.0},
    "jaw_open": {"faceunits/jawOpen": 1.0},
    "brow_down": {"faceunits/browDownLeft": 1.0, "faceunits/browDownRight": 1.0},
    "viseme_aa": {"visemes/viseme_aa": 1.0}, "viseme_E": {"visemes/viseme_E": 1.0},
    "viseme_O": {"visemes/viseme_O": 1.0}, "viseme_PP": {"visemes/viseme_PP": 1.0}, "viseme_FF": {"visemes/viseme_FF": 1.0},
}

# ---- hair: a cap that grows out of a low fade. Lengths in metres.
HAIR = {"on": True, "top": 0.012, "side": 0.0042, "fade": 0.050,   # fade: height over which it grows from skin to full
        "color": (0.0060, 0.0048, 0.0042), "shells": 3}
BEARD = {"on": True, "length": 0.0035, "density": 0.92, "gray": 0.10}
# ---- skin, linear light: one even tone; the CC0 base skin only adds its fine detail
SKIN = {"tone": (0.128, 0.058, 0.0335), "file": "skins02/skins/mindfront_skin_male_african_middleage/skin_male_african_middleage.png"}
EYES = (0.055, 0.026, 0.012)  # iris, linear
# ---- clothes, linear light
JACKET = {"color": (0.0180, 0.0150, 0.0132), "worn": (0.085, 0.058, 0.040), "wear": 1.0}
SHIRT = (0.026, 0.030, 0.036)
TROUSERS = (0.027, 0.0250, 0.0230)
BOOTS = {"color": (0.030, 0.0185, 0.012), "worn": (0.10, 0.066, 0.043)}
GLOVE = {"hand": "Right", "color": (0.026, 0.019, 0.015)}
STRAP = (0.050, 0.030, 0.018)

# ---- triangles
TRIS = {"head": 5200, "hand": 1050, "jacket": 3900, "trousers": 2100, "shirt": 420, "collar": 330}
