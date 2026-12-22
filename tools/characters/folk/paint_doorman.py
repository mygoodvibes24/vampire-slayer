# The Doorman's colours.
SKINPIC = "makehuman_system_assets/skins/old_caucasian_male/old_lightskinned_male_diffuse.png"
SUIT = "suits01/clothes/toigo_suit_with_dinner_jacket/SuitDinnerJacket"
SHOE = "makehuman_system_assets/clothes/shoes04/"
BLACK = np.array([0.0125, 0.0120, 0.0135]); SATIN = np.array([0.0085, 0.0082, 0.0095]); WHITE = np.array([0.40, 0.385, 0.340])
DENSITY.update({"head": 1.30, "hand": 0.70, "coat": 0.50, "under": 0.5, "trousers": 0.38, "shoes": 0.45, "shirt": 0.8, "collar": 0.6, "cuff": 0.4, "bow": 0.6, "eyes": 3.6})
TONE = GREY * [0.93, 0.95, 0.97]
NECK = J["neck"]


def SCALP(q):  # cropped to nothing: a shadow where hair was
    a = np.degrees(np.abs(np.arctan2(q[:, 0], -(q[:, 1] - J["head"][1] - 0.02)))); e = _EY["Left"][2]
    top = np.interp(a, [0, 40, 60, 80, 110, 180], [0.105, 0.098, 0.070, 0.020, -0.03, -0.06]) + e
    return 0.42 * sstep(-0.010, 0.022, q[:, 2] - top + 0.010 * vnoise(q, 0.012, 260))


def scar(q, a, b, w):
    a, b = np.array(a), np.array(b); d = b - a; t = np.clip(((q - a) @ d) / (d @ d), 0, 1)
    off = np.linalg.norm((q - a - t[:, None] * d), axis=1) + 0.0016 * vnoise(q, 0.012, 261)
    return sstep(w, w * 0.4, off)


def paint(part, q, n, cu, br, uv, nl):
    x, y, z = q.T; one = np.ones(len(q)); fr = (y < -0.02) * 1.0
    if part == "head":
        h, c, r, i, s = face(q, n, uv, br, SKINPIC, TONE, run=0.17, spread=0.052, scalp=SCALP, vein=0.95, mouth_blood=0.95)
        d = eye_dark(q, 0.034, 0.030); c = c * (1 - 0.80 * d)[:, None]
        e = _EY["Left"]; E2 = _EY["Right"]
        # an old scar through the right brow, folds in the thick neck
        k = scar(q, [E2[0] - 0.012, E2[1] - 0.030, E2[2] + 0.058], [E2[0] + 0.006, E2[1] - 0.030, E2[2] + 0.014], 0.0045)
        c = mix(c, np.array([0.20, 0.17, 0.17]), 0.7 * k); h = h - 0.0010 * k
        v = veins(q * [1, 1, 0.55], 0.040, 0.085, 21) * sstep(e[2] - 0.05, e[2] - 0.11, z); c = c * (1 - 0.65 * v[:, None] * np.array([0.72, 0.68, 0.50]))
        return h + 0.0009 * v, c, r, i, s
    if part.startswith("hand"):
        h, c, r, i, s = hand(part, q, n, br, uv, SKINPIC, TONE, 0.7)
        w = sstep(0.05, 0.6, fbm(q, 0.07, 279)); return h * 1.4, mix(c, DRIED, 0.6 * w), r * (1 - 0.3 * w), i, s
    if part == "eyes":
        return paint_shine(q, n, cu, br, uv, nl, iris=(0.66, 0.42, 0.16))
    if part.startswith(("teeth", "fang")):
        return paint_tooth(part, q, n, cu, br, uv, nl)
    if part == "shoes":
        f = [x_ for x_ in os.listdir(os.path.join(PACKS, SHOE)) if "diffuse" in x_][0]
        k = lum(sample(SHOE + f, uv)); k = k / np.median(k)
        return one * 0, np.array([0.010, 0.0095, 0.0100]) * np.clip(k, 0.4, 2.2)[:, None], 0.30 + 0.1 * vnoise(q, 0.01, 1), one * 0, one
    wet = sstep(1.0, 0.60, np.hypot((x + 0.015) / 0.150, (z - (NECK[2] - 0.135)) / 0.200) + 0.42 * fbm(q, 0.060, 250)) * fr
    wet = np.clip(np.maximum(wet, drips(q, np.where(np.abs(x) < 0.13, NECK[2] - 0.16, -9), 3, 0.020, 0.36) * fr), 0, 1)
    gore = mix(np.tile(DRIED * 1.5, (len(q), 1)), np.tile(BLOOD, (len(q), 1)), sstep(-0.3, 0.6, fbm(q, 0.06, 252)))
    if part == "bow":
        c = np.tile(SATIN, (len(q), 1)) * (1 + 0.4 * vnoise(q, 0.02, 262))[:, None]; return one * 0, mix(c, gore, 0.6 * wet), 0.42 * one, one * 0, one
    if part in ("shirt", "collar", "under") or part.startswith("cuff"):
        c = WHITE * (1 + 0.08 * fbm(q, 0.06, 263))[:, None]
        ring = sstep(0.25, 0.7, fbm(q, 0.08, 264)); c = mix(c, np.array([0.15, 0.11, 0.065]), 0.55 * ring)
        fold = vnoise(q * [1.0, 0.5, 0.18] if part != "under" else q * [0.25, 0.6, 1.3], 0.026, 265); c = c * (1 + 0.14 * fold)[:, None]; h = 0.0018 * fold + 0.0001 * fabric(q, 0.0015)
        if part == "shirt":  # pleats either side of the buttons
            pl = np.sin(x / 0.0085 * 3.14); h = h + 0.0006 * pl * (np.abs(x) > 0.02); c = c * (1 - 0.18 * (pl < -0.6) * (np.abs(x) > 0.02))[:, None]
            for i in range(4):
                b = np.hypot(x, z - NECK[2] + 0.13 + 0.075 * i) < 0.0065; c = np.where(b[:, None], np.array([0.012, 0.011, 0.013]), c); h = h + 0.0015 * b
        if part.startswith("cuff"):
            wet = np.maximum(wet, 0.8 * sstep(0.2, 0.6, fbm(q, 0.05, 266)))
        if part == "under":
            wet = np.maximum(wet, 0.55 * sstep(0.45, 0.8, fbm(q, 0.05, 267)))
        c = mix(c, gore, 0.95 * wet); return h, c, 0.80 - 0.42 * wet, np.where(wet > 0.4, 0, CLOTH2), one
    # black wool; the same cut as the white jacket its picture shows, so only its folds are used
    rel = cloth_relief(SUIT + "-norm.png", uv, n, 0.9)
    d = lum(sample(None, uv, soft(SUIT + ".png", 1.0)))
    satin = (d < 0.12) * one * (part == "coat")
    c = mix(np.tile(BLACK, (len(q), 1)), SATIN, satin) * (1 + 0.22 * fbm(q, 0.09, 268))[:, None]; r = 0.86 - 0.42 * satin
    h = 0.00012 * fabric(q, 0.0018) * (1 - satin)
    if part == "coat":
        k = splits(q, J); pull = sstep(-0.16, -0.01, k)   # drawn tight towards every split
        ps = vnoise(np.stack([z * 1.0, (np.abs(x) + y) * 0.16, x * 0], 1), 0.022, 269); h = h + 0.0026 * ps * pull; c = c * (1 + 0.35 * ps * pull)[:, None]
        fray = sstep(-0.012, -0.002, k + 0.004 * vnoise(q, 0.004, 270)); c = mix(c, np.array([0.060, 0.056, 0.054]), 0.7 * fray)
        dust = 0.35 * sstep(0.3, 0.8, fbm(q, 0.05, 271)) * sstep(0.2, 0.8, n[:, 2]); c = mix(c, np.array([0.045, 0.040, 0.035]), dust)
        t, ad = along_arm(q, J); cf = sstep(1.55, 1.95, t) * (np.abs(x) > 0.3) * sstep(-0.1, 0.5, fbm(q, 0.05, 272)); c = mix(c, DRIED * 0.8, 0.8 * cf)
    else:
        mud = sstep(0.28, 0.12, z + 0.05 * fbm(q, 0.04, 273)); c = mix(c, np.array([0.028, 0.024, 0.020]), 0.55 * mud)
    s = wet * 0.8 * (1 - satin * 0.3); c = mix(c, gore * 0.7, s * 0.85); r = r * (1 - s) + 0.36 * s
    return h, c, r, one * CLOTH1, rel


import ast as _ast
_src = open(os.path.join(HERE, "folk", "wear_doorman.py")).read()
_fn = next(k for k in _ast.parse(_src).body if isinstance(k, _ast.FunctionDef) and k.name == "splits")
exec(compile(_ast.Module([_fn], []), "splits", "exec"))   # the same line the cloth was cut along
