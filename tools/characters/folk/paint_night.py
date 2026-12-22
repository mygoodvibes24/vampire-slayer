# Read into texture.py's own names after paint_folk.py: how all of them are painted now. Smooth skin as pale as marble, black
# round eyes that shine red, dark lips, black nails; whole, clean, dark clothes. Each one's own numbers are in LOOK
# (paint_<who>.py). The part number in the third channel: 0.25 skin, 0.5 first cloth, 0.75 second cloth, 0.875 hair, 1 eyes.
MARBLE = np.array([0.500, 0.455, 0.450]); HAIR_ = 0.875
LOOK = {"skin": "makehuman_system_assets/skins/young_caucasian_male/young_lightskinned_male_diffuse.png", "tone": MARBLE, "coat": "leather", "coat_color": [0.0110, 0.0100, 0.0108],
        "lining": [0.085, 0.0030, 0.0050], "shirt": [0.055, 0.0030, 0.0045], "tie": [0.050, 0.003, 0.004], "trousers": [0.0100, 0.0095, 0.0105], "metal": [0.30, 0.30, 0.31],
        "hair": [0.0100, 0.0088, 0.0095], "brow": 1.0, "arch": [0.0098, 0.0128, 0.0152, 0.0118], "lip": [0.105, 0.0290, 0.0320], "kohl": 1.0, "blood": 0.0, "age": 0.0, "shadow": 0.0}
DENSITY.update({"head": 2.3, "hand": 0.95, "eyes": 6.0, "nails": 0.8, "coat": 0.62, "tail": 0.50, "lining": 0.24, "stand": 0.62, "standin": 0.5, "trousers": 0.34, "shoes": 0.5, "boot": 0.5, "shirt": 0.8,
                "tie": 0.8, "under": 0.7, "mane": 1.15, "maneback": 0.55, "maneside": 0.6, "belt": 0.6, "buckle": 1.2, "button": 1.2, "cap": 1.0, "peak": 0.9, "badge": 2.6, "teeth": 1.6, "fang": 1.2})
DENSITY = dict(sorted(DENSITY.items(), key=lambda k: -len(k[0])))  # (the longest name that fits is the one meant)
SCALE_ = (coords(P["head"].data)[:, 2].max() - J["neck"][2]) / 0.262
_mane = None


def growth(q):
    """How far from the hair a place on the skin is, m."""
    global _mane
    if "mane" not in P:
        return np.full(len(q), 9.0)
    if _mane is None:
        o = P["mane"].data; _mane = BVHTree.FromPolygons(coords(o).tolist(), polys(o))
    return np.array([_mane.find_nearest(x)[3] for x in q.tolist()])


def skinned(q, uv, tone):
    """Marble: hardly any spots, a breath of blue under it."""
    f = LOOK["skin"]; a = soft(f, 1.2); far = soft(f, 45); k = np.clip(lum(sample(None, uv, a)) / lum(sample(None, uv, far)), 0.4, 1.25)
    k = 1 + (k - 1) * (0.32 + 0.6 * LOOK["age"])
    return np.asarray(tone) * k[:, None] * (1 + np.array([0.030, 0.040, 0.055]) * fbm(q, 0.05, 230)[:, None])


def redness(q, uv):
    a = sample(None, uv, soft(LOOK["skin"], 1.5)); return (a[:, 0] - a[:, 1]) / (a[:, 0] + 1e-3)


def night_face(q, n, uv, br):
    c = skinned(q, uv, LOOK["tone"]); x, y, z = q.T; e = (_EY["Left"] + _EY["Right"]) / 2; H = SCALE_; ax = np.abs(x); front = sstep(0.0, -0.05, y - e[1] - 0.035 * H)
    ex = abs(_EY["Left"][0]); r = np.full(len(q), 0.40) + 0.04 * vnoise(q, 0.006, 232); h = 0.00003 * vnoise(q, 0.0020, 7)
    # veins: threads out of the black round the eyes, and up the neck
    d0 = np.hypot((ax - ex - 0.004 * H) / 0.030, (z - e[2]) / 0.026) / H
    ne = sstep(e[2] - 0.090 * H, e[2] - 0.130 * H, z)
    v = np.maximum(veins(q * [1.0, 1, 1.0], 0.020 * H, 0.045) * sstep(1.05, 0.60, d0) * front * 0.55, veins(q * [1, 1, 0.38], 0.030 * H, 0.045, 5) * ne * 0.55)
    c = c * (1 - v[:, None] * np.array([0.62, 0.62, 0.42]))
    # hollows and under the jaw go cool and dark, so the bones stand out
    hol = np.clip(sstep(0.0002, 0.0026 * H, br), 0, 1); c = c * (1 - hol[:, None] * np.array([0.36, 0.33, 0.26]))
    ck = np.exp(-(((ax - 0.050 * H) / (0.016 * H)) ** 2 + ((z - e[2] + 0.052 * H + (ax - 0.05 * H) * -0.6) / (0.018 * H)) ** 2)) * front; c = c * (1 - 0.36 * ck[:, None] * np.array([1, 1, 0.85]))
    c = c * (1 - 0.30 * (1 - 0.5 * LOOK["age"]) * sstep(e[2] - 0.100 * H, e[2] - 0.135 * H, z))[:, None]
    # black round the eyes: hard at the lids, smoked out over them, drawn out at the corners
    w = np.zeros(len(q)); hard = np.zeros(len(q))
    for s in ("Left", "Right"):
        E = _EY[s]; o = 1 if s == "Left" else -1; u = (x - E[0]) * o / H; t = (z - E[2]) / H - 0.10 * np.maximum(u, 0)
        a = np.where(t > 0, t / 0.0185, t / 0.0140); b = np.where(u > 0, u / 0.026, u / 0.021); k = np.hypot(a, b)
        w = np.maximum(w, sstep(1.25, 0.45, k + 0.10 * vnoise(q, 0.008, 244))); hard = np.maximum(hard, sstep(0.86, 0.55, np.hypot(t / 0.0105, u / 0.0185)))
    w *= front; hard *= front
    c = mix(c, np.array([0.030, 0.0075, 0.011]), 0.80 * w * LOOK["kohl"]); c = mix(c, np.array([0.0040, 0.0018, 0.0022]), 0.95 * hard)
    r = r - 0.05 * w
    # brows: short dark strokes along an arch that falls to the nose
    if LOOK["brow"] > 0:
        u = (ax / H - 0.0125) / 0.041; mid = np.interp(u, [0, 0.35, 0.68, 1.0], LOOK["arch"]); th = np.interp(u, [-0.02, 0.10, 0.5, 1.0], [0.0026, 0.0042, 0.0034, 0.0005]) * LOOK["brow"]
        t = (z - e[2]) / H - mid; stroke = vnoise(np.stack([ax * 1.0 - (z - e[2]) * 0.9, z * 0.10, x * 0], 1), 0.0011, 245)
        b = sstep(1.25, 0.55, np.abs(t) / th + 0.30 * stroke) * sstep(-0.03, 0.05, u) * sstep(1.04, 0.95, u) * front
        c = mix(c, np.array(LOOK["hair"]) * 1.1, 0.93 * b); h = h + 0.00018 * b * (1 + stroke); r = r + 0.1 * b
    # lips, near black at the line between them
    mz = MOUTH[2]; near = (ax < 0.034 * H) & (np.abs(z - mz) < 0.020 * H) & (y < e[1] - 0.005 * H)
    from scipy.spatial import cKDTree
    lp = np.array(sc["lips"]).reshape(-1, 4); dd, ii = cKDTree(lp[:, :3]).query(q, 6); ww = 1 / (dd + 0.0004) ** 2; l = (lp[ii, 3] * ww).sum(1) / ww.sum(1)
    l = sstep(0.36, 0.58, l) * (dd[:, 0] < 0.02 * H) * near
    c = mix(c, np.array(LOOK["lip"]) * (1 + 0.25 * vnoise(q * [1, 1, 0.15], 0.0016, 246))[:, None], 0.92 * l); r = r * (1 - l) + 0.27 * l
    inside = (y > MOUTH[1] + (0.0045 + 0.011 * (ax / (0.025 * H)) ** 2) * H) & (ax < 0.028 * H) & (np.abs(z - mz) < 0.024 * H) & (y < e[1]) & (n[:, 1] > -0.45) & (dd[:, 0] < 0.007 * H) & (np.abs(z - mz) < 0.013 * H)
    c = np.where(inside[:, None], np.array([0.010, 0.0015, 0.002]), c); r = np.where(inside, 0.35, r)
    if LOOK["blood"] > 0:  # one thin line from the corner of the mouth
        s = z - mz; ln = LOOK["blood"]; path = 0.0215 * H + 0.0022 * np.sin(s * 160) - 0.10 * s
        b = sstep(0.0016 * H, 0.0008 * H, np.abs(x - path)) * sstep(0.002, -0.001, s) * sstep(-ln, -ln + 0.004, s) * front; b = np.maximum(b, sstep(0.0026 * H, 0.0016 * H, np.hypot(x - path, s + ln - 0.002)) * front)
        c = mix(c, np.array([0.060, 0.0020, 0.0022]), 0.95 * b); r = r * (1 - b) + 0.15 * b; h = h + 0.0004 * b
    # the scalp under the hair, and hairs that run out over the skin
    g = growth(q); a = np.arctan2(x, -(y - e[1] - 0.09 * H)); st_ = vnoise(np.stack([a * 0.10, z * 0.05 + y * 0.04, x * 0], 1), 0.0016, 247)
    k = sstep(0.0062 * H, 0.0008 * H, g + 0.0032 * H * st_) * (z > e[2] - 0.07 * H)
    c = mix(c, np.array(LOOK["hair"]) * 1.2, 0.95 * k); r = r + 0.05 * k
    if LOOK["shadow"] > 0:  # shaved: a shadow where hair would be
        t = np.degrees(np.abs(np.arctan2(x, -(y - J["head"][1] - 0.02)))); line_ = np.interp(t, [0, 40, 60, 80, 110, 180], [0.075, 0.074, 0.055, 0.020, -0.02, -0.05]) * H + e[2]
        c = c * (1 - LOOK["shadow"] * sstep(-0.012, 0.020, z - line_ + 0.006 * vnoise(q, 0.012, 260)) * (0.8 + 0.2 * vnoise(q, 0.0014, 235)))[:, None]
    return h + 0.00025 * v * H, c, r, np.where(np.maximum.reduce([l, hard, k]) > 0.5, 0.0, SKIN_), np.ones(len(q))


def night_hand(part, q, n, br, uv):
    S = part[4:]; s = "l" if S == "Left" else "r"; g = lambda k: J[f"{s}-{k}"]; H = SCALE_; c = skinned(q, uv, np.asarray(LOOK["tone"]) * 0.92)
    palm = np.cross(g("finger-2-1") - g("hand"), g("finger-5-1") - g("hand")); palm /= np.linalg.norm(palm); palm = palm if palm[2] > 0 else -palm; top = n @ palm
    tip = np.zeros(len(q)); kn = np.zeros(len(q))
    for i in range(1, 6):
        a, b = g(f"finger-{i}-3"), g(f"finger-{i}-4"); d = b - a; L = np.linalg.norm(d); d /= L; r = q - a; al = r @ d; near = np.linalg.norm(r - al[:, None] * d, axis=1) < 0.016 * H
        tip = np.maximum(tip, near * sstep(-L * 0.9, L, al))
        for k in (1, 2, 3):
            kn = np.maximum(kn, np.exp(-(np.linalg.norm(q - g(f"finger-{i}-{k}"), axis=1) / (0.010 * H)) ** 2) * sstep(0, 0.6, top))
    v = veins(q, 0.026 * H, 0.055, 9) * sstep(0.1, 0.7, top) * (1 - tip) * 0.45; hol = np.clip(sstep(0.0002, 0.002 * H, br), 0, 1)
    c = c * (1 - v[:, None] * np.array([0.6, 0.6, 0.4])) * (1 - 0.18 * kn - 0.40 * hol)[:, None]; c = mix(c, np.array([0.150, 0.095, 0.100]), 0.70 * tip ** 2)  # the fingers darken to the nails
    return 0.0005 * v * H, c, 0.42 + 0.04 * vnoise(q, 0.005, 237), np.full(len(q), SKIN_), np.ones(len(q))


def night_eye(uv):
    d = np.hypot(uv[:, 0] - 0.5, uv[:, 1] - 0.5) * 2 * 92; a = np.arctan2(uv[:, 1] - 0.5, uv[:, 0] - 0.5)
    c = np.array([0.055, 0.0040, 0.0035]) * (1 - 0.6 * sstep(34, 62, d))[:, None]                                    # the white of it is gone
    ray = 0.80 + 0.30 * np.cos(a * 21 + 2.5 * np.sin(a * 4)) * sstep(8, 22, d)
    i_ = mix(np.array([1.0, 0.14, 0.025]), np.array([0.85, 0.012, 0.008]), sstep(9, 21, d)) * ray[:, None]
    c = mix(c, i_, sstep(27.5, 23.5, d)); c = mix(c, np.array([0.02, 0.001, 0.001]), sstep(8.0, 5.0, d))
    return np.zeros(len(d)), c, np.full(len(d), 0.10), np.full(len(d), SHINE), np.ones(len(d))


def night_hair(part, uv, q):
    """Combed: strands along the second way of its own picture places, locks of different depth between them."""
    wide, long = (0.30, 0.30) if part == "mane" else (0.42, 0.52) if part == "maneback" else (0.20, 0.42)
    u, w = uv[:, 0] * wide, uv[:, 1] * long; drift = 0.0025 * np.sin(w * 14 + u * 40)
    f = lambda s, k, seed: vnoise(np.stack([(u + drift) , w * k, u * 0], 1), s, seed)
    lock = f(0.0100, 0.05, 301); mid = f(0.0034, 0.05, 302); fine_ = f(0.0014, 0.03, 303)
    h = 0.00110 * lock + 0.00060 * mid + 0.00026 * fine_
    c = np.array(LOOK["hair"]) * np.clip(1 + 0.55 * lock + 0.45 * mid + 0.35 * fine_, 0.25, 2.4)[:, None]
    ao = 1 - 0.30 * sstep(0.1, -0.7, lock); r = 0.40 + 0.09 * fine_ - 0.05 * lock
    if part == "mane":  # at the hairline it thins to separate strands
        e = np.minimum(uv[:, 1] / 0.07, np.minimum(uv[:, 0], 1 - uv[:, 0]) / 0.05); c = c * (0.75 + 0.25 * sstep(0, 1, e))[:, None]
    return h, c, r, np.full(len(q), HAIR_), ao


def leather(q, color, n, tight=1.0):
    """Black hide: a fine grain, creases where it bends, a dull shine that breaks up."""
    grain = cells(q, 0.0021 * SCALE_, 310); t, ad = along_arm(q, J); on = (np.abs(q[:, 0]) > 0.19 * SCALE_) & (q[:, 2] > J["l-hand"][2] - 0.1)
    bend = np.exp(-((t - 1.0) / 0.22) ** 2) * on + 0.45 * np.exp(-((t - 1.75) / 0.2) ** 2) * on + 0.45 * np.exp(-((t - 0.08) / 0.18) ** 2) * on
    zig = np.stack([t * 0.27, q[:, 0] * 0.05, q[:, 1] * 0.22], 1); cr = vnoise(zig + 0.006 * vnoise(q, 0.03, 311)[:, None], 0.013 * SCALE_, 312)
    big = fbm(q * [1, 1, 0.16], 0.095 * SCALE_, 313, 2); crease = 1 - np.abs(vnoise(q * [1, 1, 0.22], 0.060 * SCALE_, 314))
    h = (0.0030 * cr * bend + 0.0018 * big + 0.0008 * crease ** 8 * tight) * SCALE_ + 0.00006 * np.minimum(grain * 4, 1)
    wear = sstep(0.25, 0.95, cr) * bend + 0.35 * crease ** 8
    c = np.asarray(color) * (1 + 0.25 * big)[:, None] + 0.010 * wear[:, None] * np.array([1.0, 0.95, 0.95])
    return h, c, np.clip(0.33 + 0.035 * vnoise(q * [1, 1, 0.4], 0.03, 315) - 0.05 * wear, 0.2, 0.6)


def wool(q, color, k=1.0):
    big = fbm(q * [1, 1, 0.35], 0.11 * SCALE_, 316); return 0.0022 * big * SCALE_ + 0.00010 * fabric(q, 0.0018), np.asarray(color) * (1 + 0.18 * big + 0.05 * vnoise(q, 0.0016, 317))[:, None], 0.78 + 0.05 * vnoise(q, 0.01, 318)


def seam(h, c, d, w=0.0014, deep=0.0007):
    """A sewn line with a row either side of it."""
    s = line(d, w * SCALE_); return h - deep * s, c * (1 - 0.6 * s)[:, None]


def paint(part, q, n, cu, br, uv, nl):
    x, y, z = q.T; one = np.ones(len(q)); C1, C2 = one * CLOTH1, one * CLOTH2; stuff = leather if LOOK["coat"] == "leather" else wool; col = LOOK["coat_color"]
    if part == "head":
        return night_face(q, n, uv, br)
    if part.startswith("hand"):
        return night_hand(part, q, n, br, uv)
    if part == "eyes":
        return night_eye(uv)
    if part.startswith("fang"):
        return one * 0, np.tile([0.80, 0.76, 0.66], (len(q), 1)), one * 0.12, one * 0, one * 9
    if part.startswith("teeth"):
        g = uv[:, 1]; c = mix(np.tile([0.50, 0.46, 0.38], (len(q), 1)), np.array([0.055, 0.008, 0.010]), sstep(0.62, 0.80, g + 0.10 * np.abs(np.sin(uv[:, 0] * 25)))); c = c * (1 - 0.75 * line(np.sin(uv[:, 0] * 25.13), 0.16))[:, None]; return one * 0, c, one * 0.2, one * 0, one * 4
    if part == "nails":
        return one * 0, np.array([0.0060, 0.0030, 0.0036]) * (1 + 2.0 * sstep(0.35, 0.1, uv[:, 1]))[:, None], one * 0.14, one * 0, one
    if part.startswith("mane"):
        return night_hair(part, uv, q)
    if part.startswith("lining") or part == "standin":
        g = vnoise(q * [1, 1, 0.12], 0.03, 320); return 0.0012 * g, np.array(LOOK["lining"]) * (1 + 0.25 * g)[:, None], one * 0.55, C2, one
    if part in ("shirt", "under"):
        g = fbm(q * [1, 1, 0.4], 0.035, 321); c = np.array(LOOK["shirt"]) * (1 + 0.15 * g)[:, None]; h = 0.0012 * g + 0.00005 * fabric(q, 0.0014)
        if part == "shirt" and LOOK["coat"] == "leather":
            h, c = seam(h, c, np.abs(x) - 0.012, 0.0010, 0.0008)
        return h, c, one * (0.34 if part == "under" else 0.55), C2, one
    if part == "tie":
        g = np.sin((x + z) / 0.0032); return 0.0001 * g, np.array(LOOK["tie"]) * (1 + 0.12 * g)[:, None], one * 0.45, C2, one
    if part in ("buckle", "badge") or part.startswith("button"):
        c = np.tile(LOOK["metal"], (len(q), 1)); h = one * 0
        if part == "badge":
            ex = J["l-eye"]; w = letters([("14", 210, 0)], (256, 256)); m_ = coords(P["badge"].data); a, b = m_.min(0), m_.max(0); k = w((x - a[0]) / (b[0] - a[0]), (z - a[2]) / (b[2] - a[2])) * (n[:, 1] < -0.5)
            c = mix(c, np.array([0.012, 0.012, 0.016]), k); h = -0.0004 * k
        if part == "buckle":
            m_ = coords(P["buckle"].data); k = (np.abs(x - m_[:, 0].mean()) < 0.014) & (np.abs(z - m_[:, 2].mean()) < 0.012); c = np.where(k[:, None], np.array(col) * 1.2, c)
        return h, c * (0.75 + 0.35 * np.clip(n[:, 2] + 0.3, 0, 1))[:, None], one * 0.14, one * 0, one
    if part in ("shoes", "boot", "belt", "peak"):
        g = fbm(q, 0.03, 322); fold = np.exp(-((z - 0.075) / 0.04) ** 2) * vnoise(q * [0.4, 1, 2.2], 0.014, 323); h = 0.0010 * g + 0.0014 * fold * (part in ("shoes", "boot"))
        c = np.array([0.0085, 0.0080, 0.0088]) * (1 + 0.3 * g)[:, None]; r = (0.20 if part == "peak" else 0.26) + 0.05 * g
        if part == "boot":
            h, c = seam(h, c, np.abs(x) - J["l-knee"][0] * 0.5 - J["l-ankle"][0] * 0.5, 0.0014)
        return h, c, r, one * 0, one
    if part == "trousers":
        lea = LOOK["coat"] == "leather" and WHO == "waitress"; h, c, r = (leather if lea else wool)(q, LOOK["trousers"], *([n, 0.6] if lea else []))
        return h * (0.7 if lea else 1.0), c, r, one * 0, one
    if part == "cap":
        h, c, r = wool(q, col); m_ = coords(P["cap"].data); e = J["l-eye"]; zz = uv[:, 1]
        band = (zz > 1 / 8) & (zz < 3 / 8); c = np.where(band[:, None], c * 0.45, c); h, c = seam(h, c, (zz - 5 / 8) * 0.08, 0.0012); braid = line((zz - 0.150) * 0.13, 0.0022) * (n[:, 1] < -0.1); c = mix(c, np.array(LOOK["metal"]), 0.9 * braid); r = r - 0.5 * braid
        return h, c, r, C1 * (braid < 0.5), one
    # the coat: above the waist its own cut (the relief of the pattern it was fitted from comes through the fine mesh), below it the tails
    h, c, r = stuff(q, col, *([n] if stuff is leather else []))
    if part == "coat":
        k = np.clip(sstep(0.0006, 0.004, br), 0, 1); c = c * (1 - 0.35 * k)[:, None]
        h, c = seam(h, c, np.where(y > 0.02, x, 9), 0.0011); t, ad = along_arm(q, J); on = np.abs(x) > 0.16 * SCALE_; h, c = seam(h, c, np.where(on, (t - 0.035) * 0.28, 9), 0.0012)
        if LOOK["coat"] == "wool" and "braid" in LOOK:
            for t0 in (1.80, 1.87):
                b = line((t - t0) * 0.25, 0.0042) * (np.abs(x) > 0.3); c = mix(c, np.array(LOOK["metal"]), 0.85 * b); r = r - 0.45 * b
        if stuff is leather:
            h, c = seam(h, c, np.where((y < 0) & (np.abs(x) < 0.2), z - J["neck"][2] + 0.155 - 0.25 * np.abs(x), 9), 0.0011)
    if part.startswith("tail"):
        u, w = uv[:, 0], uv[:, 1]; h, c = seam(h, c, np.minimum(np.abs(u - 0.02) * 0.9, np.abs(w - 0.965) * 0.8), 0.0016, 0.0010); h, c = seam(h, c, w * 0.8, 0.0030, 0.0020)
        k = (np.abs(u - 0.36) < 0.115) & (np.abs(w - 0.17) < 0.012); h = h + 0.0022 * k; c = np.where(k[:, None], c * 1.15, c); c = c * (1 - 0.7 * line((w - 0.183) * 0.8, 0.0028) * (np.abs(u - 0.36) < 0.115))[:, None]   # the pocket's flap
    if part == "stand":
        h, c = seam(h, c, np.minimum(1 - uv[:, 1], np.minimum(uv[:, 0], 1 - uv[:, 0]) * 5) * 0.07 - 0.005, 0.0011, 0.0008)
    return h, c, r, C1, one
