# The waitress's colours.
SKINPIC = "makehuman_system_assets/skins/young_caucasian_female/young_lightskinned_female_diffuse.png"
DRESS = np.array([0.0165, 0.0155, 0.0185]); WHITE = np.array([0.40, 0.385, 0.345])
DENSITY.update({"bodice": 0.62, "skirt": 0.45, "apron": 0.95, "band": 0.6, "collar": 0.9, "cuff": 0.8, "arm": 0.55, "legs": 0.60, "shoes": 0.6})
TONE = GREY * [1.10, 1.07, 1.06]
NECK = J["neck"]; EYE = J["l-eye"]


def SCALP(q):  # under the hair the skin is dark, so that no bald head shows between the locks
    a = np.degrees(np.abs(np.arctan2(q[:, 0], -(q[:, 1] + 0.035))))
    line_ = np.interp(a, [0, 30, 50, 70, 90, 120, 180], [0.074, 0.064, 0.036, -0.004, -0.020, -0.040, -0.060]) + EYE[2]
    return 0.95 * sstep(-0.006, 0.010, q[:, 2] - line_ + 0.004 * vnoise(q, 0.006, 270))


def stained(c, q, seed, much=1.0):
    """White cotton after a bad night: old coffee, hand smears, blood that ran and dried."""
    x, y, z = q.T; k = len(q)
    c = c * (1 + 0.07 * fbm(q, 0.05, 271 + seed))[:, None]
    tea = sstep(0.25, 0.75, fbm(q, 0.07, 272 + seed)); c = mix(c, np.array([0.13, 0.085, 0.045]), 0.45 * tea * much)
    s = sstep(0.42, 0.72, vnoise(q * [1, 1, 0.45], 0.042, 273 + seed) + 0.35 * fbm(q, 0.02, 274)) * much
    r = np.clip(np.maximum(s, 0.9 * sstep(0.80, 0.88, vnoise(q, 0.013, 275 + seed)) * much), 0, 1)
    g = mix(np.tile(DRIED * 1.6, (k, 1)), np.tile(BLOOD, (k, 1)), 0.5 + 0.5 * vnoise(q, 0.03, 276))
    return mix(c, g, r * 0.92), r


def paint(part, q, n, cu, br, uv, nl):
    x, y, z = q.T; one = np.ones(len(q)); fr = (y < -0.02) * 1.0
    if part == "head":
        h, c, r, i, s = face(q, n, uv, br, SKINPIC, TONE, run=0.20, spread=0.036, scalp=SCALP)
        # paint that ran from her eyes
        for S in ("Left", "Right"):
            e = _EY[S]; d = np.exp(-((x - e[0] - 0.004 * vnoise(q, 0.03, 277)) / 0.0048) ** 2) * sstep(0.055, 0.0, e[2] - z) * (z < e[2]) * (y < e[1] + 0.02)
            c = c * (1 - 0.80 * d)[:, None]
        g = sstep(0.45, 0.8, fbm(q, 0.05, 278)) * (z < NECK[2] + 0.03); c = mix(c, DRIED, 0.5 * g)
        return h, c, r, i, s
    if part.startswith("hand"):
        h, c, r, i, s = hand(part, q, n, br, uv, SKINPIC, TONE, 0.75)
        w = sstep(-0.1, 0.5, fbm(q, 0.05, 279)); return h, mix(c, DRIED, 0.55 * w), r * (1 - 0.3 * w), i, s
    if part.startswith("arm"):
        t, _ = along_arm(q, J); c = bare(q, uv, n, SKINPIC, TONE)
        v = veins(q * [1, 1, 0.7], 0.034, 0.075, 9) * sstep(0.5, 1.2, t); c = c * (1 - 0.8 * v[:, None] * np.array([0.72, 0.68, 0.50]))
        w = sstep(1.35, 2.0, t + 0.35 * fbm(q, 0.06, 280)); c = mix(c, DRIED, 0.55 * w)
        # long scratches down the forearm
        s = line(vnoise(np.stack([q[:, 1] + q[:, 0] * 0.3, t * 0.02, q[:, 2] * 0.02], 1), 0.012, 281), 0.10) * sstep(0.3, 0.6, vnoise(q, 0.05, 282)) * sstep(1.0, 1.2, t); c = mix(c, BLOOD, 0.8 * s)
        return 0.0004 * v - 0.0005 * s, c, 0.50 - 0.1 * w, one * SKIN_, one
    if part == "eyes":
        return paint_shine(q, n, cu, br, uv, nl, iris=(0.50, 0.44, 0.22))
    if part.startswith(("teeth", "fang")):
        return paint_tooth(part, q, n, cu, br, uv, nl)
    if part == "shoes":
        return one * 0, np.array([0.012, 0.011, 0.012]) * (1 + 0.3 * fbm(q, 0.03, 283))[:, None], 0.35 + 0.15 * vnoise(q, 0.02, 284), one * 0, one
    if part == "legs":
        skin = bare(q, uv, n, SKINPIC, TONE); v = veins(q * [1, 1, 0.6], 0.036, 0.08, 9); skin = skin * (1 - 0.8 * v[:, None] * np.array([0.72, 0.68, 0.50]))
        side = np.sign(x); kn = J["l-knee"]; f = fbm(q, 0.030, 285)
        d = np.hypot((np.abs(x) - kn[0] - 0.010 * side) / 0.040, (z - kn[2] + 0.030 + 0.03 * side) / 0.060) + 0.55 * f + 9 * (y > kn[1] + 0.02)
        hole = sstep(1.0, 0.93, d)
        hole = np.maximum(hole, sstep(0.50, 0.56, vnoise(q * [1, 1, 0.55], 0.055, 286)) * (z < kn[2]) * (z > 0.10))
        a = np.arctan2(y - (-0.03), np.abs(x) - 0.150)      # ladders run up and down from every hole
        lad = sstep(0.55, 0.65, vnoise(np.stack([a * 0.08, z * 0.06, side * 3.0], 1), 0.024, 287)) * sstep(-0.4, 0.2, vnoise(np.stack([a * 0.08, z, side], 1), 0.10, 288))
        rung = 0.5 + 0.5 * np.sin(z / 0.0032 * 3.14)
        foot = (x < 0) * sstep(0.0, 0.012, -(y - J["l-foot-1"][1]) + 0.018 + 0.05 * f) * (z < 0.09)   # toes of the bare foot
        hole = np.maximum(hole, foot); sheer = np.clip(np.abs(n @ np.array([0, -1.0, 0])), 0, 1)
        net = mix(np.tile(np.array([0.0135, 0.012, 0.0135]), (len(q), 1)), skin, 0.10 + 0.13 * sheer + 0.45 * lad * (0.35 + 0.65 * rung))
        c = mix(net, skin * (1 - 0.35 * sstep(0.3, 0.7, fbm(q, 0.02, 289)))[:, None], hole)
        edge = line(d - 0.97, 0.05); c = c * (1 - 0.5 * edge * (1 - hole))[:, None]
        gr = hole * sstep(0.1, 0.5, fbm(q, 0.018, 290)) * sstep(1.0, 0.5, d); c = mix(c, BLOOD, 0.8 * gr)
        mud = sstep(0.09, 0.02, z + 0.02 * f) * (x < 0); c = mix(c, np.array([0.022, 0.019, 0.016]), 0.75 * mud)
        return 0.0004 * (1 - hole) + 0.0003 * v * hole, c, 0.58 - 0.12 * gr, np.where(hole > 0.5, SKIN_, 0.0), one
    wet = sstep(1.0, 0.60, np.hypot((x - 0.010) / 0.085, (z - (NECK[2] - 0.10)) / 0.115) + 0.42 * fbm(q, 0.040, 291)) * fr
    wet = np.clip(np.maximum(wet, drips(q, np.where(np.abs(x) < 0.08, NECK[2] - 0.11, -9), 3, 0.014, 0.26) * fr), 0, 1)
    gore = mix(np.tile(DRIED * 1.5, (len(q), 1)), np.tile(BLOOD, (len(q), 1)), sstep(-0.3, 0.6, fbm(q, 0.05, 292)))
    if part in ("apron", "band", "collar", "cuff"):
        c, r = stained(np.tile(WHITE, (len(q), 1)), q, 0, {"apron": 1.0, "band": 0.6, "collar": 0.7, "cuff": 0.8}[part])
        fold = vnoise(q * [1.0, 0.3, 0.12], 0.030, 293); c = c * (1 + 0.10 * fold)[:, None]; h = 0.0016 * fold + 0.0001 * fabric(q, 0.0014)
        if part == "apron":
            w5 = J["spine-3"][2] + 0.035
            hemd = np.minimum(np.abs(uv[:, 0] - 0.5), 1)
            hnd = sstep(0.95, 0.75, np.hypot((x + 0.055) / 0.035, (z - w5 + 0.15) / 0.075) + 0.5 * fbm(q * [1, 1, 0.4], 0.018, 294)); c = mix(c, gore, 0.9 * hnd); r = np.maximum(r, hnd)
            pock = (np.abs(np.abs(x - 0.015) - 0.066) < 0.040) & (np.abs(z - w5 + 0.115) < 0.045); e_ = pock & ((np.abs(np.abs(np.abs(x - 0.015) - 0.066) - 0.038) < 0.0025) | (np.abs(np.abs(z - w5 + 0.115) - 0.0435) < 0.0025))
            h = h + 0.0011 * pock; c = c * (1 - 0.35 * e_)[:, None]
        c = mix(c, gore, 0.95 * wet); r = np.maximum(r, wet)
        return h, c, 0.80 - 0.40 * r, np.where(r > 0.4, 0.0, CLOTH2), one
    # the black dress: cotton gone grey with wear
    c = DRESS * (1 + 0.25 * fbm(q, 0.08, 295))[:, None]; h = 0.0001 * fabric(q, 0.0016); r = 0.92 * one; idp = one * CLOTH1
    f = vnoise(q * [1, 1, 0.16], 0.036, 296) * (1.0 if part == "skirt" else 0.35); h = h + 0.0020 * f; c = c * (1 + 0.28 * f)[:, None]
    if part == "bodice":
        t, ad = along_arm(q, J)
        tight = vnoise(q * [0.35, 0.35, 1.6], 0.030, 297) * sstep(NECK[2] - 0.12, NECK[2] - 0.26, z); h = h + 0.0014 * tight; c = c * (1 + 0.2 * tight)[:, None]
        u, v = (x - 0.094 - (z - NECK[2] + 0.150) * 0.12) / 0.054 + 0.5, (z - NECK[2] + 0.150) / 0.024 + 0.5
        m = (np.abs(u - 0.5) < 0.5) & (np.abs(v - 0.5) < 0.5) & fr.astype(bool); w = TAG(u, v) * m
        ed = m & ((np.abs(u - 0.5) > 0.47) | (np.abs(v - 0.5) > 0.42))
        c = np.where(m[:, None], np.array([0.50, 0.44, 0.30]), c); c = np.where(ed[:, None], np.array([0.20, 0.13, 0.04]), c); c = mix(c, np.array([0.10, 0.012, 0.012]), w)
        h = h + 0.0010 * m; r = np.where(m, 0.32, r); idp = np.where(m, 0, idp); wet = wet * (1 - 0.7 * m)
    else:
        mud = sstep(0.13, 0.0, z - J["l-knee"][2] - 0.012 + 0.05 * fbm(q, 0.03, 298)); c = mix(c, np.array([0.032, 0.027, 0.022]), 0.45 * mud)
    s = np.maximum(wet, 0.7 * sstep(0.45, 0.75, vnoise(q * [1, 1, 0.4], 0.04, 299)) * fr); c = mix(c, gore * 0.75, s * 0.9); r = r * (1 - s) + 0.36 * s; idp = np.where(s > 0.5, 0, idp)
    return h, c, r, idp, one


TAG = letters([("THE LANTERN", 30, 6)], (216, 48))
