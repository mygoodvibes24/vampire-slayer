# Read into texture.py's own names: what every vampire's skin, eyes and teeth are painted with, and helpers
# for clothes that bring pictures of their own. Each painter returns relief (m), colour (linear), roughness,
# part, extra shade. The part goes where metal would (nothing on them is metal) and says what the game may
# tint: 0 nothing, 0.25 skin, 0.5 first cloth, 0.75 second cloth, 1 eyes.
SKIN_, CLOTH1, CLOTH2, SHINE = 0.25, 0.5, 0.75, 1.0
ASSETS = os.path.join(PACKS, "makehuman_system_assets")
GREY = np.array([0.205, 0.215, 0.205])
BLOOD, DRIED = np.array([0.060, 0.0035, 0.0030]), np.array([0.026, 0.0045, 0.0035])
DENSITY = {"head": 1.65, "hand": 0.95, "eyes": 5.0, "teeth": 1.0, "fang": 1.0}


def soft(path, r):
    """A picture and its blurred self."""
    from scipy.ndimage import gaussian_filter
    k = (path, r)
    if k not in _IMG:
        a = picture(path); _IMG[k] = np.stack([gaussian_filter(a[..., i], r) for i in range(3)], -1)
    return _IMG[k]


def lum(c):
    return c @ np.array([0.25, 0.62, 0.13])


def cloth_relief(path, uv, n, k=1.0, green=1.0):
    """Turns the normals (in place) by the relief picture a garment brings."""
    key = path + ":n"
    if key not in _IMG:
        from scipy.ndimage import gaussian_filter
        a = np.asarray(Image.open(os.path.join(PACKS, path)).convert("RGB"), np.float32) / 255 * 2 - 1
        _IMG[key] = np.stack([gaussian_filter(a[..., i], 0.7) for i in range(3)], -1)
    t = sample(None, uv, _IMG[key]); s = PLACE["slope"]
    U = s[:, 0] / np.maximum(np.linalg.norm(s[:, 0], axis=1), 1e-9)[:, None]; W = s[:, 1] / np.maximum(np.linalg.norm(s[:, 1], axis=1), 1e-9)[:, None]
    z = np.maximum(t[:, 2], 0.3)
    r = n + k * (U * (t[:, 0] / z)[:, None] + W * (green * t[:, 1] / z)[:, None])
    n[:] = r / np.linalg.norm(r, axis=1)[:, None]
    return np.clip(1 - 0.5 * np.hypot(t[:, 0], t[:, 1]), 0.4, 1)


def veins(q, size=0.030, w=0.075, seed=0):
    """Branching dark threads under the skin, 0..1."""
    p = q + 0.006 * np.stack([vnoise(q, 0.017, 201 + seed), vnoise(q, 0.017, 202 + seed), vnoise(q, 0.017, 203 + seed)], 1)
    a = line(vnoise(p, size, 204 + seed), w); b = line(vnoise(p, size * 0.55, 207 + seed), w * 1.1) * 0.7
    here = sstep(-0.35, 0.35, vnoise(q, size * 2.2, 210 + seed))
    return np.maximum(a, b) * here


def drips(q, top, seed=0, wide=0.012, long=0.12):
    """Runs of something that ran down from `top` (a height, per place): 0..1."""
    s = vnoise(q * [1, 1, 0.10], wide, 220 + seed); d = top - q[:, 2]
    n = np.clip(0.5 + 0.9 * vnoise(q * [1, 1, 0.02], wide * 0.9, 222 + seed), 0.05, 1.4)
    return sstep(0.05, 0.35, s) * sstep(-0.004, 0.004, d) * sstep(long * n, long * n * 0.75, d)


def bare(q, uv, n, file, tone=GREY, blur=0.8):
    """Bloodless skin: the light and dark of a CC0 skin picture, its red taken out, a little violet left in it."""
    a = soft(file, blur); far = soft(file, 60)
    c = sample(None, uv, a); m = sample(None, uv, far)
    k = np.clip(lum(c) / lum(m), 0.25, 1.5) ** 1.25
    red = np.clip((c[:, 0] - c[:, 1]) / (c[:, 0] + 1e-3) - np.median((c[:, 0] - c[:, 1]) / (c[:, 0] + 1e-3)), -0.2, 0.5)
    big = fbm(q, 0.05, 230)
    r = np.array(tone) * k[:, None] * (1 + 0.16 * big + 0.05 * vnoise(q, 0.004, 231))[:, None]
    return r * (1 - np.clip(red, 0, 1)[:, None] * np.array([0.7, 1.5, 0.95]))


def eye_dark(q, sx=0.021, sz=0.017):
    d = np.zeros(len(q))
    for S in ("Left", "Right"):
        e = _EY[S]
        a = ((q[:, 0] - e[0]) / sx) ** 2 + ((q[:, 2] - e[2] + 0.003) / sz) ** 2
        d = np.maximum(d, np.exp(-a ** 1.4) * (q[:, 1] < e[1] + 0.012))
    return d


MOUTH = np.array([0, coords(P["teethU"].data)[:, 1].min() - 0.008, coords(P["teethU"].data)[:, 2].min() - 0.004])


def face(q, n, uv, br, file, tone=GREY, dark=0.93, vein=0.75, mouth_blood=1.0, scalp=None, run=0.10, spread=0.026):
    c = bare(q, uv, n, file, tone)
    x, y, z = q.T; e = (_EY["Left"] + _EY["Right"]) / 2
    front = sstep(0.0, -0.06, y - e[1] - 0.03)
    # veins: round the eyes, over the temples, up the neck
    t = np.exp(-(((np.abs(x) - 0.062) / 0.022) ** 2 + ((z - e[2] - 0.022) / 0.036) ** 2))
    ne = sstep(e[2] - 0.095, e[2] - 0.135, z); ck = np.exp(-(((np.abs(x) - 0.040) / 0.022) ** 2 + ((z - e[2] + 0.034) / 0.030) ** 2)) * front
    v = np.maximum(veins(q, 0.022, 0.085) * np.maximum(t, 0.75 * ck), veins(q * [1, 1, 0.6], 0.026, 0.075, 5) * ne * 0.9)
    c = c * (1 - v[:, None] * vein * np.array([0.72, 0.68, 0.50]))
    d = eye_dark(q)
    c = c * (1 - d[:, None] * dark * np.array([0.93, 0.98, 0.93])) + d[:, None] * np.array([0.010, 0.002, 0.004])
    if scalp is not None:  # stubble and shade where hair grows
        k = scalp(q); c = c * (1 - k * (0.72 + 0.28 * vnoise(q, 0.0016, 235)))[:, None]
    # hollows go blue
    c = c * (1 - 0.35 * np.clip(sstep(0.0004, 0.003, br), 0, 1))[:, None]
    h = 0.0004 * v + 0.00005 * vnoise(q, 0.0022, 7); r = 0.46 + 0.06 * vnoise(q, 0.006, 232) - 0.10 * d
    b = np.zeros(len(q))
    if mouth_blood > 0:
        m = np.hypot((x - MOUTH[0]) / spread, (z - MOUTH[2]) / (spread * 0.62)) + 0.30 * fbm(q, 0.012, 233)
        b = sstep(1.05, 0.75, m) * front
        b = np.maximum(b, drips(q, np.where(np.abs(x) < spread * 0.9, MOUTH[2], -9), 1, 0.008, run) * front * (np.abs(x) < spread * 1.15))
        b = np.clip(b * mouth_blood, 0, 1)
        c = mix(c, mix(np.tile(DRIED, (len(q), 1)), np.tile(BLOOD, (len(q), 1)), 0.5 + 0.5 * vnoise(q, 0.02, 234)), b * 0.93); r = r * (1 - b) + 0.22 * b; h = h + 0.0003 * b
    # the inside of the mouth is black
    inside = (n @ np.array([0, -1.0, 0]) < 0.35) & (np.abs(x) < 0.03) & (np.abs(z - MOUTH[2]) < 0.022) & (y > MOUTH[1] + 0.004) & (y < e[1])
    c = np.where(inside[:, None], c * [0.18, 0.08, 0.08], c)
    return h, c, r, np.where(b > 0.5, 0.0, SKIN_), 1 - 0.55 * d


def hand(part, q, n, br, uv, file, tone=GREY, dirt=0.4, vein=0.85):
    S = part[4:]; x_ = 1 if S == "Left" else -1; g = lambda k: J[f"{'l' if x_ > 0 else 'r'}-{k}"]
    c = bare(q, uv, n, file, tone); t, _ = along_arm(q, J)
    palm = np.cross(g("finger-2-1") - g("hand"), g("finger-5-1") - g("hand")); palm /= np.linalg.norm(palm); palm = palm if palm[2] > 0 else -palm
    top = n @ palm; finger = np.zeros(len(q)); nail = np.zeros(len(q)); kn = np.zeros(len(q))
    for i in range(1, 6):
        a, b = g(f"finger-{i}-3"), g(f"finger-{i}-4"); d = b - a; L = np.linalg.norm(d); d /= L
        r = q - a; al = r @ d; off = np.linalg.norm(r - al[:, None] * d, axis=1); near = off < 0.017
        dors = n @ (palm if i > 1 else np.cross(d, np.cross(palm, d)))
        finger = np.maximum(finger, near * sstep(-0.02, L, al)); nail = np.maximum(nail, near * sstep(L * 0.30, L * 0.42, al) * sstep(0.35, 0.60, dors if i > 1 else np.abs(n @ np.cross(d, palm))))
        nail = np.maximum(nail, near * sstep(L * 0.99, L * 1.08, al))
        for k in (1, 2, 3):
            kn = np.maximum(kn, np.exp(-(np.linalg.norm(q - g(f"finger-{i}-{k}"), axis=1) / 0.011) ** 2) * sstep(0, 0.6, top))
    v = veins(q, 0.024, 0.09, 9) * (0.35 + 0.65 * sstep(-0.2, 0.5, top)) * (1 - 0.7 * finger)
    c = c * (1 - v[:, None] * vein * np.array([0.72, 0.68, 0.50])) * (1 - 0.35 * kn)[:, None]
    grime = np.clip(finger * 0.75 + 0.5 * fbm(q, 0.03, 236), 0, 1) * dirt
    c = mix(c, np.array([0.022, 0.012, 0.010]), grime); c = mix(c, np.array([0.006, 0.005, 0.006]), nail)
    r = 0.50 + 0.05 * vnoise(q, 0.005, 237); r = r * (1 - nail) + 0.25 * nail
    return 0.0006 * v + 0.0003 * nail, c, r, np.full(len(q), SKIN_) * (nail < 0.5), 1 - 0.3 * np.clip(sstep(0.0004, 0.002, br), 0, 1)


def paint_shine(q, n, cu, br, uv, nl, iris=(0.62, 0.50, 0.22)):
    """Eyes: a clouded ball gone dark at the rim, a pale iris that throws light back, a pin of a pupil."""
    d = np.hypot(uv[:, 0] - 0.5, uv[:, 1] - 0.5) * 2 * 92  # degrees from the middle
    a = np.arctan2(uv[:, 1] - 0.5, uv[:, 0] - 0.5)
    w = np.array([0.11, 0.085, 0.075]) * (1 - 0.55 * sstep(30, 62, d))[:, None]
    red = line(vnoise(np.stack([a * 0.9, d * 0.012, d * 0], 1), 0.17, 240), 0.10) * sstep(26, 50, d); w = mix(w, np.array([0.10, 0.008, 0.008]), 0.7 * red)
    i_ = np.array(iris) * (0.75 + 0.35 * np.cos(a * 23 + 3 * np.sin(a * 5)) * sstep(8, 24, d))[:, None]
    on = sstep(25.5, 22.5, d); c = mix(w, i_, on)
    c = mix(c, np.array([0.01, 0.006, 0.004]), np.maximum(line(d - 24.5, 2.4) * 0.85, sstep(9.0, 4.0, d) * 0.9))
    return np.zeros(len(q)), c, np.full(len(q), 0.12), np.full(len(q), SHINE), np.ones(len(q))


def paint_tooth(part, q, n, cu, br, uv, nl):
    gum = part[-1]; z = q[:, 2]; far = np.abs(z - MOUTH[2] - 0.004)
    c = np.array([0.42, 0.36, 0.23]) * (1 - 0.25 * vnoise(q, 0.004, 241))[:, None]
    if part.startswith("teeth"):
        c = mix(c * 0.8, np.array([0.085, 0.020, 0.022]), sstep(0.007, 0.011, far)); c = mix(c, BLOOD, 0.55 * sstep(0.0, 0.5, fbm(q, 0.010, 242)))
    else:
        c = np.tile(np.array([0.62, 0.56, 0.40]), (len(q), 1)); c = mix(c, BLOOD, 0.5 * sstep(0.1, 0.5, fbm(q, 0.008, 243)))
    return np.zeros(len(q)), c, np.full(len(q), 0.25), np.zeros(len(q)), np.ones(len(q))


def letters(rows, size, font=None):
    """Words on a small picture (0..1): [(text, height, y)], centred. Looked up by u, v in 0..1."""
    from PIL import ImageFont
    im = Image.new("L", size, 0); dr = ImageDraw.Draw(im)
    for text, px, y in rows:
        f = ImageFont.truetype(font or os.path.join(REPO, "game/assets/fonts/CormorantGaramond-Bold.ttf"), px)
        w = dr.textlength(text, font=f); dr.text(((size[0] - w) / 2, y), text, fill=255, font=f)
    a = np.asarray(im, np.float32) / 255

    def get(u, v):
        ok = (u > 0) & (u < 1) & (v > 0) & (v < 1)
        return a[np.clip(((1 - v) * size[1]).astype(int), 0, size[1] - 1), np.clip((u * size[0]).astype(int), 0, size[0] - 1)] * ok
    return get


def fabric(q, size=0.0011):
    """Fine threads."""
    return 0.5 * np.sin(q[:, 2] / size * 3.14) * np.sin((q[:, 0] + q[:, 1]) / size * 3.14)
