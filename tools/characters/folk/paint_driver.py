# The driver's colours.
SKINPIC = "makehuman_system_assets/skins/old_caucasian_male/old_lightskinned_male_diffuse.png"
SUIT = "makehuman_system_assets/clothes/male_casualsuit01/male_casualsuit01_"
SHOE = "makehuman_system_assets/clothes/shoes04/"
SHIRT = np.array([0.235, 0.285, 0.330]); TROUSERS = np.array([0.0185, 0.0205, 0.0270]); TIE = np.array([0.050, 0.012, 0.018])
DENSITY.update({"shirt": 0.80, "trousers": 0.60, "shoes": 0.60, "tie": 0.8})
TONE = GREY * [1.03, 1.0, 0.95]
NECK = J["neck"]


def paint(part, q, n, cu, br, uv, nl):
    x, y, z = q.T; one = np.ones(len(q))
    if part == "head":
        return face(q, n, uv, br, SKINPIC, TONE, run=0.16, spread=0.034, scalp=SCALP)
    if part.startswith("hand"):
        return hand(part, q, n, br, uv, SKINPIC, TONE, 0.55)
    if part == "eyes":
        return paint_shine(q, n, cu, br, uv, nl)
    if part.startswith(("teeth", "fang")):
        return paint_tooth(part, q, n, cu, br, uv, nl)
    if part == "shoes":
        f = [x_ for x_ in os.listdir(os.path.join(PACKS, SHOE)) if "diffuse" in x_][0]
        k = lum(sample(SHOE + f, uv)); k = k / np.median(k)
        return one * 0, np.array([0.014, 0.012, 0.011]) * np.clip(k, 0.4, 2.2)[:, None], 0.42 + 0.1 * vnoise(q, 0.01, 1), one * 0, one
    # blood: down from the mouth over collar and chest, soaked in and run
    fr = (y < -0.02) * 1.0
    wet = sstep(1.0, 0.62, np.hypot((x + 0.012) / 0.135, (z - (NECK[2] - 0.115)) / 0.165) + 0.42 * fbm(q, 0.045, 250)) * fr
    wet = np.maximum(wet, drips(q, np.where(np.abs(x + 0.01) < 0.11, NECK[2] - 0.13, -9), 3, 0.016, 0.33) * fr)
    spat = sstep(0.62, 0.75, vnoise(q, 0.011, 251)) * sstep(0.33, 0.12, np.hypot(x, z - NECK[2] + 0.16)) * fr
    wet = np.clip(np.maximum(wet, spat), 0, 1); gore = mix(np.tile(DRIED * 1.5, (len(q), 1)), np.tile(BLOOD, (len(q), 1)), sstep(-0.3, 0.6, fbm(q, 0.05, 252)))
    if part == "tie":
        s = np.sin((x + z) / 0.011 * 3.14) > 0.55
        c = np.where(s[:, None], TIE * 2.3, TIE) * (0.85 + 0.2 * vnoise(q, 0.01, 253))[:, None]
        c = mix(c, DRIED, wet * 0.55)
        return 0.0001 * fabric(q, 0.0014), c, 0.62 - 0.25 * wet, one * 0, 1 - 0.25 * (np.abs(uv[:, 0] - 0.5) > 0.44)
    d = sample(None, uv, soft(SUIT + "diffuse.png", 1.0)); far = sample(None, uv, soft(SUIT + "diffuse.png", 40))
    k = np.clip(lum(d) / lum(far), 0.3, 1.8); fold = cloth_relief(SUIT + "normal.png", uv, n, 1.0)
    ao = np.clip(sample(SUIT + "ao.png", uv)[:, 0] ** 0.5, 0.3, 1)
    if part == "trousers":
        c = TROUSERS * (k ** 0.5)[:, None] * (1 + 0.12 * fbm(q, 0.10, 254))[:, None]
        wb = J["pelvis"][2]
        c = mix(c, DRIED * 0.7, 0.8 * sstep(0.35, 0.7, vnoise(q * [1, 1, 0.4], 0.035, 255)) * fr * sstep(wb - 0.35, wb - 0.05, z))
        mud = sstep(0.17, 0.09, z + 0.03 * fbm(q, 0.03, 256)); c = mix(c, np.array([0.030, 0.026, 0.022]), 0.6 * mud)
        return 0.00012 * fabric(q, 0.0016), c, 0.80 * one, one * CLOTH2, ao * fold
    c = SHIRT * (k ** 0.8)[:, None] * (1 + 0.07 * fbm(q, 0.07, 257))[:, None]
    # worn for days: sweat under the arms and down the back, grime at cuffs, collar and belly
    t, ad = along_arm(q, J); arm_ = (np.abs(x) > 0.19) & (ad < 0.12)
    pit = np.exp(-(((np.abs(x) - 0.215) / 0.050) ** 2 + ((z - J["l-shoulder"][2] + 0.115) / 0.085) ** 2)) + 0.7 * sstep(0.9, 0.3, np.hypot(x / 0.13, (z - NECK[2] + 0.22) / 0.20) + 0.3 * fbm(q, 0.05, 258)) * (y > 0.03)
    c = c * (1 - 0.42 * np.clip(pit, 0, 1)[:, None] * np.array([0.9, 1.0, 1.15]))
    dirt = np.clip(sstep(1.70, 1.95, t) * arm_ * 0.75 + sstep(0.35, 0.8, fbm(q, 0.09, 259)) * 0.45 + 0.4 * sstep(J["pelvis"][2] + 0.10, J["pelvis"][2] + 0.02, z), 0, 1)
    c = mix(c, np.array([0.060, 0.050, 0.038]), dirt * 0.6)
    # a dark stripe for the epaulette, the badge on his chest, the patch on his shoulder
    h = 0.00010 * fabric(q, 0.0013); idp = one * CLOTH1; r = 0.78 * one
    bx, bz = 0.088, NECK[2] - 0.175
    u, v = (x - bx) / 0.056 + 0.5, (z - bz) / 0.060 + 0.5
    m = (np.abs(u - 0.5) < 0.5 - 0.22 * np.clip(0.5 - v, 0, 1) ** 1.5) & (v > 0) & (v < 1) & (y < -0.02)
    edge = m & ((np.abs(u - 0.5) > 0.42 - 0.22 * np.clip(0.5 - v, 0, 1) ** 1.5) | (v < 0.08) | (v > 0.92))
    w = BADGE(u, v)
    c = np.where(m[:, None], np.array([0.22, 0.17, 0.07]), c); c = np.where((m & ~edge)[:, None], np.array([0.020, 0.040, 0.034]), c); c = mix(c, np.array([0.55, 0.50, 0.36]), w * m)
    h = h + 0.0010 * m; r = np.where(m, 0.35, r); idp = np.where(m, 0, idp)
    pc = J["l-shoulder"] + (J["l-elbow"] - J["l-shoulder"]) * 0.42
    ax = (J["l-elbow"] - J["l-shoulder"]) / np.linalg.norm(J["l-elbow"] - J["l-shoulder"])
    for sd in (1, -1):
        rel = q * [sd, 1, 1] - pc; along = rel @ ax; sidew = rel[:, 1] * sd
        out = (n * [sd, 1, 1]) @ np.array([0.72, -0.1, 0.62]) > 0.45
        rr = np.hypot(along / 0.040, sidew / 0.040); pm = (rr < 1) & out & (x * sd > 0.15)
        c = np.where(pm[:, None], np.array([0.022, 0.048, 0.038]), c); ring = pm & (rr > 0.86); c = np.where(ring[:, None], np.array([0.42, 0.33, 0.12]), c)
        c = mix(c, np.array([0.60, 0.55, 0.40]), PATCH(sidew / 0.080 + 0.5, -along / 0.080 + 0.5) * pm); idp = np.where(pm, 0, idp); h = h + 0.0007 * pm
    c = mix(c, gore, wet * 0.95); r = r * (1 - wet) + 0.36 * wet; idp = np.where(wet > 0.5, 0, idp)
    return h, c, r, idp, ao * fold


def SCALP(q):
    a = np.degrees(np.abs(np.arctan2(q[:, 0], -(q[:, 1] + 0.035)))); e = _EY["Left"][2]
    top = np.interp(a, [0, 60, 72, 90, 130, 180], [-1, -1, 0.034, 0.056, 0.067, 0.072]) + e
    low = np.interp(a, [72, 85, 110, 150, 180], [0.0, -0.02, -0.035, -0.075, -0.085]) + e
    return 0.92 * sstep(0.016, -0.006, q[:, 2] - top + 0.006 * vnoise(q, 0.008, 260)) * sstep(-0.012, 0.004, q[:, 2] - low) * (a > 62)


BADGE = letters([("HPT", 58, 34), ("TRANSIT", 26, 92)], (128, 150))
PATCH = letters([("HARROW", 36, 28), ("POINT", 40, 58), ("TRANSIT", 34, 98)], (176, 176))
