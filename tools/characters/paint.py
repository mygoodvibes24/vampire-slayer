# Read into texture.py. One function per material: given places on him, it returns
# relief (m), colour (linear), roughness, metal, extra shade (1 = none).
# q place, n normal, cu fine hollow(+)/ridge(-) in m, br the same over a wider patch, uv the first picture's own place.


def stitches(d, along, pitch=0.007, w=0.0012):
    """A sewn line: thread, dash by dash, pressed into the cloth."""
    s = line(d, w) * sstep(0.18, 0.32, np.abs((along / pitch) % 1.0 - 0.5) * 2 * 0.9 + 0.05)
    return s


def seam(d, along, side=1.0, pitch=0.007):
    """A joint of two pieces: a fold line, the upper piece standing a little higher, one row of stitches beside it."""
    h = -0.0012 * line(d, 0.0016) + 0.0006 * sstep(-0.010, 0.0, d * side) * sstep(0.004, 0.0, d * side)
    th = stitches(d * side + 0.0065, along, pitch)
    h -= 0.0005 * line(d * side + 0.0065, 0.003)
    return h + 0.0004 * th, line(d, 0.0022), th


def leather(q, cu, br, C, wear, grain=1.0, crack=None, flat=1.0):
    big = fbm(q, 0.06, 3); mid = fbm(q, 0.018, 4); small = vnoise(q, 0.0045, 5)
    ridge = 0.30 * flat * sstep(0.00010, 0.00045, -cu)
    rub = np.clip((ridge + wear) * (0.62 + 0.75 * mid + 0.30 * small), 0, 1)
    rub = sstep(0.16, 1.05, rub)
    scratch = sstep(0.80, 0.95, vnoise(q * [1.0, 0.35, 0.22], 0.006, 8)) * sstep(0.1, 0.6, big + 0.2)
    c = mix(np.array(C["color"]) * 1.0, np.array(C["worn"]), np.clip(rub * 0.62 + scratch * 0.05, 0, 1))
    c = c * (1.0 + 0.10 * big + 0.12 * small)[:, None]
    c = c * (1.0 - 0.45 * sstep(0.0001, 0.0010, br) )[:, None]
    ck = cells(q + 0.004 * vnoise(q, 0.02, 11)[:, None], 0.0075, 2)
    k = 0.35 if crack is None else crack
    h = 0.00022 * grain * vnoise(q, 0.0032, 6) - 0.00040 * k * line(ck, 0.10)
    r = 0.60 + 0.12 * rub + 0.04 * mid + 0.04 * small
    return h, c, r, rub


def paint_jacket(q, n, cu, br, uv, nl, facing=None):
    t, d = along_arm(q, J)
    x, y, z = q.T
    ax_ = np.abs(x)
    s_, e_, h_ = J["l-shoulder"], J["l-elbow"], J["l-hand"]
    onarm = (ax_ > 0.200 + (1.46 - z) * 0.10) & (d < 0.13) & (ax_ > 0.16)
    a1, a2 = e_ - s_, h_ - e_
    L1, L2 = np.linalg.norm(a1), np.linalg.norm(a2)
    p = q.copy(); p[:, 0] = ax_
    A = np.where((t <= 1)[:, None], a1 / L1, a2 / L2)
    r = p - np.where((t <= 1)[:, None], s_, e_); r -= np.einsum("ij,ij->i", r, A)[:, None] * A
    fw = np.array([0, -1.0, 0]) - A * -A[:, 1:2]; fw /= np.linalg.norm(fw, axis=1)[:, None]
    ang = np.arctan2(np.einsum("ij,ij->i", r, np.cross(A, fw)), np.einsum("ij,ij->i", r, fw))  # 0 front, +-pi back
    al = np.where(t <= 1, t * L1, L1 + (t - 1) * L2)
    T = ~onarm
    back = y > -0.028
    elbow = np.exp(-((t - 1.0) / 0.16) ** 2) * sstep(0.2, 0.9, -np.cos(ang)) * onarm
    wear = 0.40 * elbow + 0.10 * sstep(1.043, 1.033, z) * T + 0.30 * line(z - HB - 0.001, 0.003) * T + 0.75 * sstep(1.965, 1.985, t) * onarm
    crack = 0.30 + 0.9 * np.exp(-((t - 1.0) / 0.25) ** 2) * onarm + 0.4 * sstep(1.25, 1.12, z) * T
    # the shoulder blades are broad and round, not rubbed: only edges and creases go pale
    flat = 1 - 0.80 * T * sstep(1.25, 1.33, z) - 0.55 * T * sstep(1.085, 1.070, z)
    h, c, ro, rub = leather(q, cu, br, look.JACKET, wear * look.JACKET["wear"], 1.0, crack, flat)
    lines, thread = np.zeros(len(q)), np.zeros(len(q))

    def add(d_, along, mask, side=1.0):
        nonlocal h, lines, thread
        a, b, s = seam(d_, along, side)
        h = h + a * mask; lines = np.maximum(lines, b * mask); thread = np.maximum(thread, s * mask)
    # the yoke across the shoulder blades; two long seams down the back under it
    yoke = 1.418 - 0.022 * (1 - (x / 0.20) ** 2)
    add(z - yoke, x, T * back * (ax_ < 0.215), 1.0)
    pr = ax_ - (0.082 + 0.030 * sstep(1.10, 1.40, z))
    add(pr, z, T * back * (z < yoke) * (z > HB), -1.0)
    # sides, shoulder tops, armholes
    add(y - (-0.028), z, T * (z < 1.36) * (z > HB) * (ax_ > 0.10), 1.0)
    add(y - (-0.022), x, T * (z > 1.44) * (ax_ > 0.07), 1.0)
    hole = ax_ - (0.193 + (1.46 - z) * 0.05)
    add(hole, z, (z > 1.33) * (d < 0.16), 1.0)
    # sleeve: a seam down its back, two rows round the elbow pad, the cuff
    bs = (np.abs(ang) - 2.25) * 0.055 * np.sign(ang)
    add(np.where(ang > 0, bs, 9), al, onarm * (t < 1.86) * (t > 0.05), 1.0)
    pad = np.hypot((al - L1 - 0.005) / 0.082, (np.pi - np.abs(ang)) * 0.052 / 0.047) - 1.0
    inside = onarm * (pad < 0)
    h = h + 0.0011 * sstep(0.03, -0.06, pad) * onarm
    ribs = np.abs(((al / 0.0125) % 1.0) - 0.5) * 2
    h = h + 0.0013 * (np.sqrt(1 - ribs ** 2 * 0.98) - 0.7) * inside * sstep(0.0, -0.12, pad)
    lines = np.maximum(lines, line(pad * 0.06, 0.0022) * onarm); thread = np.maximum(thread, stitches((pad + 0.07) * 0.06, al + ang * 0.05) * onarm)
    add((t - 1.865) * L2, ang * 0.045, onarm, 1.0)
    # hem band, with a small strap and stud at each side
    add(z - HB, x + y, T, -1.0)
    tab = np.maximum(np.abs(z - (HB - 0.022)) / 0.0105, np.abs(y + 0.005) / 0.045) - 1
    tab = np.where(T & (ax_ > 0.11), tab, 9)
    h = h + 0.0016 * sstep(0.06, -0.06, tab); lines = np.maximum(lines, line(tab * 0.011, 0.0016))
    stud = np.hypot(y - 0.024, z - (HB - 0.022)); stud = np.where(T & (ax_ > 0.11), stud, 9)
    # front: zip along each edge, a row of stitches behind it, pockets
    w = np.interp(z, [1.03, 1.10, 1.30, 1.45, 1.53], [0.074, 0.070, 0.066, 0.060, 0.052]) + np.where(x > 0, 0.006, -0.004)
    de = np.where((y < -0.03) & T, ax_ - w, 9.0)
    tape = sstep(0.0095, 0.0085, de)
    teeth = tape * sstep(0.0058, 0.0048, de) * (np.abs((z / 0.0058) % 1.0 - 0.5) < 0.28)
    h = h + 0.0013 * teeth - 0.0006 * tape
    add(de - 0.0105, z, (de < 0.05) * 1.0, -1.0)
    metal = teeth * 0.9
    p2 = np.stack([ax_, z], 1)
    front = T * (y < -0.05)
    for a, b, m in (((0.105, 1.115), (0.145, 1.215), 1.0), ((0.098, 1.405), (0.158, 1.385), (x > 0) * 1.0)):
        dd, tt = seg_d(p2, a, b)
        z1 = sstep(0.0055, 0.0045, dd) * front * m
        tth = z1 * (np.abs(((tt * np.linalg.norm(np.subtract(b, a))) / 0.0055) % 1.0 - 0.5) < 0.28) * sstep(0.0032, 0.0024, dd)
        h = h - 0.0010 * z1 + 0.0012 * tth + 0.0009 * line(dd - 0.0075, 0.0022) * front * m
        lines = np.maximum(lines, z1 * 0.8); metal = np.maximum(metal, tth * 0.9)
        th = stitches(dd - 0.011, p2[:, 1], 0.007) * front * m; thread = np.maximum(thread, th)
        pull = np.maximum(np.abs(p2[:, 0] - a[0] + 0.001) / 0.0032, np.abs(p2[:, 1] - a[1] + 0.012) / 0.012) - 1
        pl = sstep(0.1, -0.1, pull) * front * m; h = h + 0.0018 * pl; metal = np.maximum(metal, pl)
    st = sstep(0.0062, 0.0052, stud); h = h + st * 0.0018 * np.sqrt(np.clip(1 - (stud / 0.0064) ** 2, 0, 1)); metal = np.maximum(metal, st)
    c = c * (1 - 0.62 * lines)[:, None]
    c = mix(c, c * 1.4 + np.array([0.010, 0.008, 0.006]), thread * 0.7)
    c = mix(c, np.array([0.33, 0.31, 0.28]) * (0.7 + 0.5 * vnoise(q, 0.004, 9))[:, None], metal)
    ro = np.where(metal > 0.5, 0.34, np.clip(ro + 0.10 * lines, 0, 1))
    # the inside: a dull quilted lining
    if facing is not None:
        c = mix(c, np.array([0.012, 0.011, 0.012]), facing); ro = mix(ro, 0.85, facing); metal = metal * (1 - facing); h = h * (1 - facing)
    return h, c, ro, metal, (1 - 0.35 * lines) * (1 - 0.65 * T * sstep(1.037, 1.031, z)) * (1 - 0.7 * (0 if facing is None else facing))


HB = 1.074
from cut import along_arm


def paint_collar(q, n, cu, br, uv, nl):
    u, v = uv[:, 0], uv[:, 1] / 0.28 * 9.0  # v: row of the profile, 0 inside bottom .. 9
    edge = np.exp(-((v - 7.3) / 0.35) ** 2) + 0.8 * np.exp(-((v - 3.4) / 0.6) ** 2)
    h, c, r, rub = leather(q, cu, br, look.JACKET, 0.62 * edge * look.JACKET["wear"], 1.0, 0.6)
    L = u * 0.44
    d = (7.0 - v) * 0.016
    s = stitches(d - 0.0075, L); h = h - 0.0006 * line(d - 0.0075, 0.003) + 0.0004 * s
    e2 = np.minimum(u, 1 - u) * 0.44
    s2 = stitches(e2 - 0.0075, v * 0.016) * (v > 4); s = np.maximum(s, s2); h = h - 0.0006 * line(e2 - 0.0075, 0.003) * (v > 4)
    c = mix(c, c * 1.4 + np.array([0.010, 0.008, 0.006]), s * 0.7)
    inn = sstep(3.0, 2.0, v)
    c = mix(c, c * 0.75, inn)
    return h, c, r, np.zeros(len(q)), 1 - 0.35 * sstep(1.6, 0.0, v)


def weave(q, size):
    return np.sin(q[:, 0] / size * 6.28 + q[:, 2] / size * 6.28) * 0.5 + vnoise(q, size * 0.8, 21) * 0.5


def paint_shirt(q, n, cu, br, uv, nl):
    x, y, z = q.T
    neck = 1.507 + (y + 0.100) * 0.46 - z
    m = fbm(q, 0.05, 30); s = vnoise(q, 0.003, 31)
    c = np.array(look.SHIRT) * (1 + 0.22 * m + 0.20 * s)[:, None]
    c = c * (1 - 0.4 * sstep(0.0002, 0.0012, br))[:, None] * (1 + 0.35 * sstep(0.0002, 0.0012, -br))[:, None]
    h = 0.00018 * s
    band = sstep(0.0195, 0.0185, neck)
    h = h - 0.0010 * line(neck - 0.020, 0.0015) + band * 0.0003 * np.sin(np.arctan2(x, -y - 0.03) * 260)
    st = stitches(neck - 0.0235, x, 0.004, 0.0009)
    c = mix(c, c * 1.35, st * 0.6) * (1 - 0.35 * line(neck - 0.020, 0.0018))[:, None]
    # sweat and rain at the chest
    wet = sstep(0.1, 0.7, fbm(q, 0.09, 33) + 0.5 * sstep(1.36, 1.46, z))
    c = c * (1 - 0.25 * wet)[:, None]
    return h, c, 0.86 - 0.16 * wet + 0.04 * s, np.zeros(len(q)), np.ones(len(q))


def paint_trousers(q, n, cu, br, uv, nl):
    x, y, z = q.T
    ax_ = np.abs(x)
    big, mid, small = fbm(q, 0.10, 50), fbm(q, 0.022, 51), vnoise(q, 0.003, 52)
    tw = np.sin((z + (np.arctan2(y + 0.01, ax_ - 0.17) * 0.06)) / 0.0042 * 6.28)
    ridge = sstep(0.00015, 0.0011, -br)
    knee = np.exp(-(((z - 0.575) / 0.075) ** 2 + ((ax_ - 0.155) / 0.06) ** 2)) * (y < -0.02)
    thigh = np.exp(-(((z - 0.80) / 0.10) ** 2)) * sstep(-0.05, -0.12, y) * 0.35
    seat = np.exp(-(((z - 0.90) / 0.07) ** 2 + ((ax_ - 0.09) / 0.06) ** 2)) * (y > 0.03) * 0.5
    fade = np.clip(0.75 * knee + thigh + seat + ridge * 0.35, 0, 1) * (0.7 + 0.5 * mid)
    c = np.array(look.TROUSERS) * (1 + 0.20 * big + 0.13 * small)[:, None]
    c = mix(c, np.array(look.TROUSERS) * 2.5 + 0.008, np.clip(fade, 0, 1) * 0.6)
    c = c * (1 - 0.45 * sstep(0.0002, 0.0014, br))[:, None]
    # street dirt and rain at the hems
    dirt = sstep(0.34, 0.12, z + 0.09 * fbm(q, 0.05, 55))
    c = mix(c, np.array([0.017, 0.014, 0.011]), dirt * 0.65)
    h = 0.00012 * tw + 0.00015 * small
    lines, thread = np.zeros(len(q)), np.zeros(len(q))
    def add(d_, along, mask, side=1.0, double=False):
        nonlocal h, lines, thread
        a, b, s = seam(d_, along, side); h = h + a * mask; lines = np.maximum(lines, b * mask); thread = np.maximum(thread, s * mask)
        if double:
            thread = np.maximum(thread, stitches(d_ * side + 0.013, along) * mask)
    mid_y = np.interp(z, [0.1, 0.56, 1.0], [-0.004, -0.030, -0.016])
    outer = ax_ > np.interp(z, [0.10, 0.563, 0.95], [0.202, 0.152, 0.10])
    add(y - mid_y, z, 1.0 * outer, 1.0, True)
    add(y - mid_y, z, 1.0 * ~outer * (z < 0.86), 1.0)
    add(x, z, (z > 0.84) * (z < 1.045) * 1.0, 1.0, True)                              # centre seam, fly
    fly = np.where((y < 0) & (z > 0.93), x - 0.030, 9.0)
    thread = np.maximum(thread, stitches(fly, z) * (z < 1.045))
    p2 = np.stack([ax_, z], 1)
    dd, tt = seg_d(p2, (0.098, 1.045), (0.158, 0.955))
    add(dd, tt * 0.1, (y < -0.02) * 1.0, 1.0, True)                                   # slanted pockets
    bx = np.maximum(np.abs(ax_ - 0.088) / 0.052, np.abs(z - 0.955) / 0.060) - 1
    pk = (y > 0.02) * 1.0
    h = h + 0.0011 * sstep(0.03, -0.03, bx) * pk; thread = np.maximum(thread, stitches((bx + 0.09) * 0.055, ax_ + z) * pk); lines = np.maximum(lines, line(bx * 0.055, 0.002) * pk)
    hem = z - (0.118 - 0.020 * np.clip((y + 0.004) / 0.074, -1, 1))
    add(hem - 0.022, x + y, 1.0, 1.0)
    # work patch on the knee
    kp = np.maximum(np.abs(ax_ - np.interp(z, [0.45, 0.70], [0.162, 0.143])) / 0.052, np.abs(z - 0.575) / 0.098) - 1
    kp = np.where(y < -0.02, kp, 9)
    h = h + 0.0010 * sstep(0.03, -0.03, kp); lines = np.maximum(lines, line(kp * 0.055, 0.002)); thread = np.maximum(thread, stitches((kp + 0.08) * 0.055, ax_ + z))
    c = c * (1 - 0.5 * lines)[:, None]; c = mix(c, c * 1.5 + 0.012, thread * 0.55)
    r = 0.88 - 0.22 * dirt + 0.04 * small
    # belt and buckle
    belt = sstep(0.0165, 0.0155, np.abs(z - 1.066)) * 1.0
    bh, bc, br_, _ = leather(q, cu * 0, br * 0, {"color": np.array([0.020, 0.013, 0.009]), "worn": np.array([0.09, 0.055, 0.035])}, 0.5 * line(np.abs(z - 1.066) - 0.0155, 0.004), 1.0)
    h = h * (1 - belt) + belt * (bh + 0.0022); c = mix(c, bc, belt); r = mix(r, br_, belt)
    thread2 = stitches(np.abs(z - 1.066) - 0.0125, x + y, 0.006) * belt; c = mix(c, c * 1.8 + 0.01, thread2 * 0.5)
    bu = np.maximum(np.abs(x) / 0.0225, np.abs(z - 1.066) / 0.0205)
    fr = (sstep(1.0, 0.94, bu) - sstep(0.76, 0.70, bu)) * (y < -0.05); pin = sstep(0.0026, 0.0018, np.abs(z - 1.066)) * (np.abs(x) < 0.021) * (y < -0.05)
    me = np.clip(np.maximum(fr, pin), 0, 1)
    h = h + me * 0.0022; c = mix(c, np.array([0.36, 0.33, 0.29]) * (0.8 + 0.3 * vnoise(q, 0.005, 9))[:, None], me); r = mix(r, 0.36, me)
    lp = np.where(np.isin(np.round(np.arctan2(x, -y) / 0.9), [-2, -1, 1, 2]), np.abs(np.arctan2(x, -y) / 0.9 - np.round(np.arctan2(x, -y) / 0.9)) * 0.9 * 0.14, 9)
    lo = sstep(0.0062, 0.0055, lp) * (np.abs(z - 1.066) < 0.0195)
    h = h + lo * 0.002; c = mix(c, np.array(look.TROUSERS) * (1.1 + 0.2 * small)[:, None], lo)
    return h, c, r, me * 0.9, 1 - 0.3 * lines


def paint_boot(q, n, cu, br, uv, nl):
    x, y, z = q.T
    cx = np.interp(y, [-0.246, -0.20, -0.14, -0.05, 0.05], [0.196, 0.204, 0.211, 0.209, 0.203])
    toe = sstep(-0.165, -0.20, y); heel = sstep(0.02, 0.055, y) * (z < 0.09)
    low = sstep(0.055, 0.032, z)
    h, c, r, rub = leather(q, cu, br - 0.0002, look.BOOTS, 0.55 * toe * sstep(0.03, 0.07, z) + 0.4 * heel + 0.45 * low, 1.2, 0.5 + 0.6 * np.exp(-((y + 0.13) / 0.03) ** 2))
    # creases where the foot bends
    cr = np.sin((y + 0.10 * np.abs(x - cx) + 0.004 * vnoise(q, 0.02, 61)) / 0.010 * 6.28) * np.exp(-((y + 0.128) / 0.022) ** 2) * sstep(0.055, 0.085, z)
    h = h + 0.0010 * cr
    lines, thread = np.zeros(len(q)), np.zeros(len(q))
    def add(d_, along, mask, side=1.0):
        nonlocal h, lines, thread
        a, b, s = seam(d_, along, side); h = h + a * mask * 1.2; lines = np.maximum(lines, b * mask); thread = np.maximum(thread, s * mask)
    cap = y + 0.186 + 0.12 * (x - cx) ** 2 / 0.05
    add(cap, x, (z > 0.035) * 1.0, -1.0)
    vamp = np.abs(x - cx) - np.interp(z, [0.07, 0.10, 0.15, 0.20], [0.020, 0.017, 0.018, 0.018])
    fr = (y < np.interp(z, [0.08, 0.15, 0.20], [-0.09, -0.045, -0.045])) * (z > 0.083) * (y > -0.150)
    add(np.where(fr, vamp, 9), z + y, 1.0, 1.0)
    add(np.where(z < 0.13, y - 0.006 - (z - 0.05) * 0.35, 9), z, (np.abs(x - cx) > 0.02) * 1.0, -1.0)
    # tongue and laces
    ton = sstep(0.0, -0.003, vamp) * fr
    s = z * 0.75 + y * 0.65  # up the lacing
    k = s / 0.017
    cross = np.abs(np.abs((k % 1.0) - 0.5) * 2 - np.clip((np.abs(x - cx)) / 0.018, 0, 1))
    la = sstep(0.16, 0.06, cross) * fr * (np.abs(x - cx) < 0.020)
    h = h - 0.0012 * ton + 0.0030 * la
    c = c * (1 - 0.55 * ton)[:, None]; c = mix(c, np.array([0.016, 0.014, 0.013]), la)
    ey = np.hypot(((k + 0.5) % 1.0 - 0.5) * 0.017, np.abs(x - cx) - 0.0225)
    e_ = sstep(0.0034, 0.0026, ey) * (y < -0.03) * (z > 0.09) * (y > -0.145)
    h = h + 0.0012 * e_; c = mix(c, np.array([0.30, 0.26, 0.20]), e_); r = np.where(e_ > 0.5, 0.35, r)
    c = c * (1 - 0.55 * lines)[:, None]; c = mix(c, c * 1.5 + 0.012, thread * 0.6)
    mud = sstep(0.075, 0.03, z + 0.03 * fbm(q, 0.03, 62)); c = mix(c, np.array([0.020, 0.016, 0.012]), mud * 0.6)
    return h, c, np.clip(r - 0.06, 0.2, 1), e_ * 0.8, 1 - 0.35 * lines


def paint_sole(q, n, cu, br, uv, nl):
    x, y, z = q.T
    m = fbm(q, 0.02, 70)
    side_ = np.abs(n[:, 2]) < 0.6
    h = 0.0015 * (np.abs(((y + x) / 0.013) % 1.0 - 0.5) < 0.3) * side_ * (z < 0.020) - 0.001 * line(z - 0.0215, 0.0016) * side_
    c = np.array([0.016, 0.015, 0.014]) * (1 + 0.5 * m)[:, None]
    c = mix(c, np.array([0.055, 0.045, 0.035]), sstep(0.2, 0.9, m) * 0.5)
    return h, c, 0.82 + 0.1 * m, np.zeros(len(q)), np.ones(len(q))


def paint_strap(q, n, cu, br, uv, nl):
    a, w = uv[:, 0], uv[:, 1]
    e = np.minimum(np.abs(w - 0.005), np.abs(w - 0.045))
    h, c, r, rub = leather(q, cu, br, {"color": np.array(look.STRAP), "worn": np.array(look.STRAP) * 3.2 + 0.02}, 0.75 * line(e, 0.004), 1.0, 0.5)
    s = stitches(e - 0.0055, a, 0.0065); h = h - 0.0006 * line(e - 0.0055, 0.003) + 0.0004 * s
    c = mix(c, np.array([0.16, 0.12, 0.08]), s * 0.6)
    L = sc["strap_len"]
    ho = np.hypot(((a / 0.028) % 1.0 - 0.5) * 0.028, w - 0.025)
    hole = sstep(0.0030, 0.0022, ho) * (((a / L * 9).astype(int) % 9) == 1)
    h = h - 0.0015 * hole; c = c * (1 - 0.8 * hole)[:, None]
    return h, c, r, np.zeros(len(q)), np.ones(len(q))


def paint_buckle(q, n, cu, br, uv, nl):
    m = fbm(q, 0.012, 80)
    c = np.array([0.40, 0.37, 0.32]) * (0.85 + 0.35 * m)[:, None]
    c = mix(c, np.array([0.10, 0.07, 0.045]), sstep(0.25, 0.8, m) * 0.6)
    return 0.0003 * vnoise(q, 0.003, 81), c, 0.36 + 0.2 * np.clip(m, 0, 1), np.full(len(q), 0.95), np.ones(len(q))


def paint_scabbard(q, n, cu, br, uv, nl):
    a, w = uv[:, 0], uv[:, 1] / 0.165
    steel = ((a > 0.099) & (a < 0.1365)) | (a > 0.8015)
    band = ((a > 0.3015) & (a < 0.3315)) | ((a > 0.6015) & (a < 0.6315))
    h, c, r, rub = leather(q, cu, br, {"color": np.array([0.022, 0.015, 0.011]), "worn": np.array([0.10, 0.062, 0.040])}, 0.42 * line(np.minimum(np.abs(w - 0.0), np.minimum(np.abs(w - 0.5), np.abs(w - 1.0))), 0.05), 1.0, 0.8)
    s = stitches((w - 0.25) * 0.165, a, 0.008); h = h + 0.0004 * s - 0.0008 * line((w - 0.25) * 0.165, 0.003); c = mix(c, np.array([0.12, 0.09, 0.06]), s * 0.6 * ~steel)
    bh, bc, bb, _ = leather(q, cu, br, {"color": np.array(look.STRAP), "worn": np.array(look.STRAP) * 3 + 0.02}, 0.3 * np.ones(len(q)), 1.0)
    c = np.where(band[:, None], bc, c); h = np.where(band, bh, h)
    m = fbm(q, 0.02, 83)
    sc_ = sstep(0.75, 0.9, vnoise(q * [0.4, 1, 0.4], 0.004, 84))
    gc = np.array([0.42, 0.40, 0.37]) * (0.82 + 0.3 * m + 0.25 * sc_)[:, None]
    gc = mix(gc, np.array([0.07, 0.06, 0.05]), sstep(0.3, 0.9, m) * 0.5)
    gr = line(np.abs(a - 0.1175) - 0.012, 0.0012) + line(a - 0.811, 0.0012) + line(a - 0.818, 0.0012)
    c = np.where(steel[:, None], gc * (1 - 0.6 * gr)[:, None], c); h = np.where(steel, -0.0010 * gr + 0.0001 * m, h); r = np.where(steel, 0.34 + 0.15 * np.clip(m, 0, 1), r)
    return h, c, r, steel * 0.95, np.ones(len(q))


def paint_hilt(q, n, cu, br, uv, nl):
    a, w = uv[:, 0], uv[:, 1]
    grip = (a > -0.0735) & (a < 0.0735)
    h, c, r, _ = leather(q, cu, br, {"color": np.array([0.012, 0.009, 0.0075]), "worn": np.array([0.05, 0.033, 0.022])}, 0.25 * np.ones(len(q)), 1.0, 0.4)
    tw = np.abs(((a + w * 0.12) / 0.0105) % 1.0 - 0.5) * 2  # the strip winds round
    h = h - 0.0012 * sstep(0.72, 1.0, tw); c = c * (1 - 0.65 * sstep(0.75, 1.0, tw))[:, None]
    m = fbm(q, 0.016, 86)
    g = np.array([0.40, 0.385, 0.36]) * (0.85 + 0.3 * m)[:, None]
    g = mix(g, np.array([0.08, 0.07, 0.06]), sstep(0.25, 0.9, m) * 0.5)
    c = np.where(grip[:, None], c, g); r = np.where(grip, r, 0.36 + 0.14 * np.clip(m, 0, 1)); h = np.where(grip, h, 0.0001 * m)
    return h, c, r, ~grip * 0.95, np.ones(len(q))


# ================================================================ skin
def canvas(draw, th=(-1.75, 1.75), zz=(1.555, 1.835), px=0.00012):
    """Hairs drawn on an unrolled head, then looked up by place. draw(line(theta0,z0 -> list of points), ...)"""
    W, Hh = int((th[1] - th[0]) * 0.085 / px), int((zz[1] - zz[0]) / px)
    im = Image.new("L", (W, Hh), 0); dr = ImageDraw.Draw(im)
    X = lambda t: (t - th[0]) / (th[1] - th[0]) * W
    Y = lambda z: (zz[1] - z) / (zz[1] - zz[0]) * Hh
    draw(dr, X, Y)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(0.00012 / px * 0.9)), np.float32) / 255
    def get(q):
        t = np.arctan2(q[:, 0], -(q[:, 1] + 0.050)); z = q[:, 2]
        i = np.clip(X(t), 0, W - 1).astype(int); j = np.clip(Y(z), 0, Hh - 1).astype(int)
        return a[j, i] * ((t > th[0]) & (t < th[1]) & (z > zz[0]) & (z < zz[1]))
    return get


def theta_of(x, y):
    return np.arctan2(x, -(y + 0.050))


_EY = {S: np.array(sc["eye" + S]) for S in ("Left", "Right")}
_HD = Surface(coords(P["head"].data), polys(P["head"].data))


def face_y(x, z):
    """How far forward the face is at x, z."""
    h = _HD.tree.ray_cast(Vector((x, -0.4, z)), Vector((0, 1, 0)))
    return h[0].y if h[0] else -0.1


def brows(dr, X, Y):
    for S, s in (("Left", 1), ("Right", -1)):
        ec = _EY[S]
        up = 0.0215 if s > 0 else 0.0205
        # the brow's middle line, from the nose outwards
        pts = np.array([[0.0095, up - 0.0035], [0.019, up - 0.0002], [0.032, up + 0.0022], [0.043, up + 0.0005], [0.0525, up - 0.0055]])
        for k in range(900):
            t = RNG.random() ** 0.9
            x = np.interp(t, np.linspace(0, 1, 5), pts[:, 0]); z = np.interp(t, np.linspace(0, 1, 5), pts[:, 1]) + ec[2]
            half = np.interp(t, [0, 0.15, 0.55, 0.85, 1], [0.0030, 0.0042, 0.0036, 0.0022, 0.0008])
            v = RNG.normal() * 0.45
            z += v * half
            # an old cut runs through the left one
            if s > 0 and abs(x - 0.0385 - (z - ec[2] - up) * 0.35) < 0.0013:
                continue
            a = np.interp(t, [0, 0.2, 0.5, 1.0], [1.35, 0.75, 0.15, -0.35]) - v * 0.55 + RNG.normal() * 0.16
            L = np.interp(t, [0, 0.4, 1], [0.0055, 0.0065, 0.0045]) * (0.7 + 0.5 * RNG.random())
            pp = []
            for u in np.linspace(0, 1, 6):
                xx = (x + math.cos(a - u * 0.5) * L * u) * s; zz = z + math.sin(a - u * 0.5) * L * u
                pp.append((xx, zz))
            yy = face_y(pp[0][0], pp[0][1])
            q = [(X(theta_of(a_, yy)), Y(b_)) for a_, b_ in pp]
            for i, (a_, b_) in enumerate(zip(q, q[1:])):
                dr.line([a_, b_], fill=255, width=2 if i < 3 else 1)


def curls(cnt, ln, wid):
    def f(dr, X, Y):
        for _ in range(cnt):
            t = RNG.uniform(-1.75, 1.75); z = RNG.uniform(1.56, 1.80); a = RNG.random() * 6.28; L = ln * (0.6 + 0.8 * RNG.random()); c = RNG.uniform(1.5, 4.0)
            q, x_, z_ = [], t, z
            for i in range(6):
                q.append((X(x_), Y(z_))); a += c / 6
                x_ += math.cos(a) * L / 6 / 0.085; z_ += math.sin(a) * L / 6
            dr.line(q, fill=int(170 + 85 * RNG.random()), width=wid)
    return f


_IMG = {}


def picture(path):
    if path not in _IMG:
        a = np.asarray(Image.open(os.path.join(PACKS, path)).convert("RGB"), np.float32) / 255
        _IMG[path] = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    return _IMG[path]


def sample(path, uv, a=None):
    a = picture(path) if a is None else a; h, w = a.shape[:2]
    x = np.clip(uv[:, 0] * w - 0.5, 0, w - 1.001); y = np.clip((1 - uv[:, 1]) * h - 0.5, 0, h - 1.001)
    i, j = x.astype(int), y.astype(int); fx, fy = (x - i)[:, None], (y - j)[:, None]
    return (a[j, i] * (1 - fx) + a[j, i + 1] * fx) * (1 - fy) + (a[j + 1, i] * (1 - fx) + a[j + 1, i + 1] * fx) * fy


def fine_detail(uv):
    """The base picture divided by its own blurred self: pores, creases and spots without its uneven colour or painted hair."""
    k = look.SKIN["file"] + ":fine"
    if k not in _IMG:
        from scipy.ndimage import gaussian_filter
        g = picture(look.SKIN["file"]).mean(2)
        _IMG[k] = np.clip(g / (gaussian_filter(g, g.shape[0] / 170) + 1e-4), 0.70, 1.25)[:, :, None].repeat(3, 2).astype(np.float32)
        _IMG[k] = _IMG[k]
    return sample(None, uv, _IMG[k])[:, 0]


def skin(q, uv, lift=1.0):
    big = fbm(q, 0.035, 90)
    c = np.array(look.SKIN["tone"]) * (lift * fine_detail(uv) ** 0.8 * (1 + 0.07 * big + 0.06 * vnoise(q, 0.004, 91)))[:, None]
    return c * np.stack([1 + 0.03 * big, 1 + 0 * big, 1 - 0.03 * big], 1)


def paint_head(q, n, cu, br, uv, nl):
    x, y, z = q.T
    c = skin(q, uv)
    face = sstep(-0.03, -0.09, y)
    hl = hairline(q)
    # blood under the skin: warmer on cheeks, nose and ears, a shade deeper at brow and temples
    warm = np.clip(np.exp(-(((np.abs(x) - 0.036) / 0.020) ** 2 + ((z - 1.683) / 0.020) ** 2)) * face + np.exp(-((x / 0.014) ** 2 + ((z - 1.676) / 0.014) ** 2)) * face + 0.7 * (np.abs(x) > 0.080) * (z > 1.65), 0, 1)
    c = c * (1 + warm[:, None] * np.array([0.13, 0.02, 0.0])) * (1 - 0.08 * sstep(1.735, 1.765, z))[:, None]
    h = np.zeros(len(q)); r = np.full(len(q), 0.50)
    # pores: bigger on nose and cheeks
    po = cells(q, 0.0013, 5); po2 = cells(q, 0.0024, 6)
    cheeks = np.exp(-(((np.abs(x) - 0.030) / 0.022) ** 2 + ((z - 1.680) / 0.026) ** 2)) * face
    nose_ = np.exp(-((x / 0.017) ** 2 + ((z - 1.682) / 0.020) ** 2)) * face
    h += (0.00004 + 0.00006 * np.clip(cheeks + nose_, 0, 1)) * (np.clip(po * 3, 0, 1) - 0.6) + 0.00003 * vnoise(q, 0.0022, 7)
    # ------------- age: lines he has earned
    def crease(px, pz, pts, depth, width, only=1.0):
        nonlocal h, c
        pts = np.array(pts, float)
        best = np.full(len(q), 9.0); tt = np.zeros(len(q))
        for i in range(len(pts) - 1):
            dd, t = seg_d(np.stack([px, pz], 1), pts[i], pts[i + 1])
            new = dd < best; best = np.where(new, dd, best); tt = np.where(new, (i + t) / (len(pts) - 1), tt)
        f = line(best, width) * np.sin(np.clip(tt, 0.03, 0.97) * np.pi) ** 0.6 * only * face
        h = h - depth * f + 0.35 * depth * line(best - width * 1.7, width) * face * only
        c = c * (1 - 0.30 * f)[:, None]
    wob = 0.0012 * vnoise(q, 0.02, 95)
    for z0, d_, x1 in ((1.7485, 0.00035, 0.034), (1.7570, 0.00042, 0.040), (1.7655, 0.00030, 0.036)):
        crease(x, z + wob, [(-x1, z0 - 0.002), (-x1 * 0.5, z0 + 0.0014), (0.002, z0 - 0.0004), (x1 * 0.5, z0 + 0.0016), (x1 * 0.95, z0 - 0.0016)], d_, 0.0011)
    eL, eR = _EY["Left"], _EY["Right"]
    bz = (eL[2] + eR[2]) / 2
    crease(x, z, [(-0.0062, bz + 0.010), (-0.0074, bz + 0.018), (-0.0068, bz + 0.027)], 0.00060, 0.0010)
    crease(x, z, [(0.0058, bz + 0.011), (0.0066, bz + 0.018), (0.0080, bz + 0.025)], 0.00045, 0.0010)
    ax_ = np.abs(x)
    for S, s in (("Left", 1), ("Right", -1)):
        e = _EY[S]; m = (x * s > 0) * 1.0
        ex = abs(e[0]); ez = e[2]
        for k_, (dx, dz) in enumerate(((0.013, 0.0045), (0.014, -0.001), (0.012, -0.0065))):
            crease(ax_, z, [(ex + 0.0200, ez - 0.001 + dz * 0.25), (ex + 0.0200 + dx, ez - 0.001 + dz)], 0.00036, 0.0009, m)
        crease(ax_, z, [(ex - 0.0140, ez - 0.0095), (ex - 0.002, ez - 0.0150), (ex + 0.0120, ez - 0.0135), (ex + 0.0190, ez - 0.0080)], 0.00050, 0.0014, m)
        crease(ax_, z, [(ex - 0.0120, ez - 0.0140), (ex, ez - 0.0200), (ex + 0.0120, ez - 0.0185)], 0.00030, 0.0016, m)
        # tired: dark, a little violet, under and round the eyes
        t = np.exp(-(((ax_ - ex) / 0.017) ** 2 + ((z - ez + 0.012) / 0.0085) ** 2)) * m * face
        t = np.maximum(t, 0.7 * np.exp(-(((ax_ - ex + 0.012) / 0.007) ** 2 + ((z - ez - 0.004) / 0.010) ** 2)) * m * face)
        c = c * (1 - np.array([0.36, 0.44, 0.38]) * t[:, None])
        rim_ = np.exp(-((np.hypot(ax_ - ex, (z - ez) * 1.5) - 0.0135) / 0.0030) ** 2) * m * face * (y < e[1] - e[3] * 0.55)
        r = r - 0.16 * rim_
        crease(ax_, z, [(0.0185, ez - 0.040), (0.0265, ez - 0.052), (0.0325, ez - 0.066), (0.0335, ez - 0.075)], 0.00075, 0.0017, m)
    # lips: colour, dryness, the line between them
    lip = np.hypot(x / 0.0262, (z - 1.6405) / 0.0098)
    lp = sstep(1.05, 0.80, lip) * face
    c = mix(c, c * np.array([1.12, 0.78, 0.80]), lp * 0.75)
    h -= 0.00016 * lp * np.abs(np.sin(x / 0.0016 + vnoise(q, 0.004, 96) * 2)) ** 3
    r = r - 0.10 * lp
    # oil on forehead, nose, cheekbones
    oil = np.clip(nose_ + np.exp(-((x / 0.035) ** 2 + ((z - 1.758) / 0.016) ** 2)) * face * 0.7 + 0.5 * np.exp(-(((ax_ - 0.045) / 0.014) ** 2 + ((z - 1.692) / 0.010) ** 2)), 0, 1)
    r = r - 0.12 * oil + 0.04 * vnoise(q, 0.006, 97)
    # a few moles, small old marks
    for px, pz, s in ((0.041, 1.676, 0.0011), (-0.033, 1.668, 0.0008), (-0.052, 1.699, 0.0010), (0.021, 1.755, 0.0007)):
        m = sstep(s * 1.3, s * 0.7, np.hypot(x - px, z - pz)) * face; c = c * (1 - 0.55 * m)[:, None]; h += 0.0002 * m
    cut_ = line(np.stack([x - 0.0385 - (z - eL[2] - 0.0215) * 0.35], 1)[:, 0], 0.0010) * (np.abs(z - eL[2] - 0.0215) < 0.0085) * face
    c = mix(c, c * 1.35 + np.array([0.02, 0.008, 0.006]), cut_ * 0.6); h -= 0.00025 * cut_
    # ------------- the bite: two crescents of healed tooth marks at the left side of the neck, the skin pulled between them
    d3 = q - np.array(BITE)
    u_ = d3 @ np.array([0.25, 0.93, 0.27]); w_ = d3 @ np.array([0.0, -0.28, 0.96])
    side_ = (x > 0.02) * 1.0
    wv = vnoise(q, 0.006, 98)
    rad = np.hypot(u_ / 0.0150, w_ / 0.0110) + 0.16 * wv
    ths = np.arctan2(w_, u_)
    broken = sstep(-0.25, 0.35, vnoise(np.stack([np.cos(ths), np.sin(ths), 0 * ths], 1), 0.42, 100)) * sstep(0.15, 0.55, np.abs(np.sin(ths)))
    ring = line(rad - 1.0, 0.13) * broken * side_
    fang = np.clip(sum(np.exp(-((u_ - a) ** 2 + (w_ - b) ** 2) / 0.0019 ** 2) for a, b in ((-0.0062, 0.0066), (0.0066, 0.0074))), 0, 1) * side_
    lip_ = np.clip(sum(np.exp(-((np.hypot(u_ - a, w_ - b) - 0.0031) / 0.0011) ** 2) for a, b in ((-0.0062, 0.0066), (0.0066, 0.0074))), 0, 1) * side_
    area = sstep(1.25, 0.6, rad) * side_
    h += 0.00025 * ring + 0.00035 * lip_ - 0.0011 * fang
    c = mix(c, c * np.array([1.42, 1.34, 1.36]) + np.array([0.012, 0.007, 0.006]), np.clip(0.60 * ring + 0.65 * lip_ + 0.10 * area, 0, 1))
    c = c * (1 - 0.62 * fang)[:, None]; r = r - 0.08 * area
    # ------------- hair: scalp under the cap, fading out; beard; brows
    if look.HAIR["on"]:
        dens = fade(q)
        edge = sstep(-0.004, 0.006, hl + 0.0030 * vnoise(q, 0.006, 101))
        dot = np.clip(1.25 - cells(q, 0.0016, 9) * 1.6, 0, 1)
        hd_ = np.clip(dens * (0.55 + 0.75 * dot) + sstep(0.6, 1.0, dens), 0, 1) * edge
        c = c * (1 - 0.93 * hd_)[:, None]; h += 0.0003 * hd_ * dot; r = mix(r, 0.72, hd_)
    if look.BEARD["on"]:
        b = beard(q) + 0.0030 * vnoise(q, 0.007, 102) + 0.0015 * vnoise(q, 0.003, 103)
        m = sstep(-0.0045, 0.0045, b)
        s1 = _HAIRS["beard"](q)
        cov = np.clip(m * (0.30 + 0.35 * sstep(0.0, 0.006, b) + 0.60 * s1), 0, 1) * look.BEARD["density"]
        gray = sstep(0.55, 0.8, vnoise(q, 0.0014, 104)) * look.BEARD["gray"] * 4 * sstep(1.63, 1.60, z)
        bc = mix(np.array(look.HAIR["color"]) * 1.2, np.array([0.16, 0.15, 0.14]), np.clip(gray, 0, 0.7))
        c = mix(c, bc, cov); h += 0.00035 * m * s1; r = mix(r, 0.70, cov)
        stub = _HAIRS["beard"](q) * sstep(-0.028, -0.004, beard(q)) * face * 0.16 * (z < 1.70)
        c = mix(c, np.array(look.HAIR["color"]), stub * (1 - m))
    b = _HAIRS["brow"](q) * face
    c = mix(c, np.array(look.HAIR["color"]) * 1.1, np.clip(b * 1.15, 0, 0.96)); h += 0.0004 * b; r = mix(r, 0.62, b)
    inside = sstep(-0.125, -0.10, y) * (y < -0.03) * (np.abs(x) < 0.03) * (z > 1.60) * (z < 1.70) * (n[:, 1] > -0.2)  # the mouth's own skin
    c = mix(c, np.array([0.09, 0.018, 0.016]), inside)
    a = 1 - np.clip(0.55 * sstep(0.0003, 0.0018, br), 0, 0.6)
    return h, c, np.clip(r, 0.22, 0.95), np.zeros(len(q)), a


def _bite():
    """On the left side of the neck, between ear and collar."""
    h = _HD.tree.ray_cast(Vector((0.4, -0.052, 1.582)), Vector((-1, 0, 0)))
    return list(h[0])


try:
    BITE = _bite()
except TypeError:  # a neck of another size has no such place (folk/)
    BITE = [9.0, 9.0, 9.0]
print("bite at", np.round(BITE, 3))
_HAIRS = {"beard": canvas(curls(26000, 0.0045, 2)), "brow": canvas(brows)} if "head" in os.environ.get("SHEETS", "head") else {}


def paint_eyes(q, n, cu, br, uv, nl):
    e = _EY["Left"]
    d = q - e[:3]; d = np.where(q[:, :1] < 0, q - _EY["Right"][:3], d)
    a = np.degrees(np.arccos(np.clip(-d[:, 1] / np.linalg.norm(d, axis=1), -1, 1)))
    b = np.arctan2(d[:, 2], d[:, 0])
    I = 27.0
    rr = a / I
    fib = 0.5 + 0.5 * np.sin(b * 46 + 3 * vnoise(np.stack([np.cos(b), np.sin(b), rr], 1), 0.35, 110)) * vnoise(np.stack([np.cos(b) * 3, np.sin(b) * 3, rr], 1), 0.5, 111)
    iris = np.array(look.EYES) * (0.40 + 0.6 * fib)[:, None] * (1.0 + 0.5 * np.exp(-((rr - 0.50) / 0.13) ** 2))[:, None]
    iris = iris * (1 - 0.85 * sstep(0.78, 1.0, rr))[:, None]
    iris = mix(iris, np.array([0.002, 0.002, 0.002]), sstep(0.40, 0.34, rr))
    white = np.array([0.36, 0.30, 0.255]) * (1 - 0.10 * fbm(d, 0.006, 112))[:, None]
    white = white * (1 - np.array([0.30, 0.62, 0.62]) * sstep(40, 80, a)[:, None])
    vein = line(vnoise(np.stack([b * 2.0, a * 0.02, b * 0], 1) + 0.3 * vnoise(d, 0.004, 113)[:, None], 0.35, 114), 0.045) * sstep(32, 52, a)
    white = white * (1 - np.array([0.05, 0.5, 0.5]) * (vein * 0.7)[:, None])
    c = mix(iris, white, sstep(0.94, 1.08, rr))
    shade = 1 - 0.55 * sstep(0.0035, 0.0085, d[:, 2]) * 1.0  # the lid's shadow
    return np.zeros(len(q)), c * shade[:, None], np.full(len(q), 0.10), np.zeros(len(q)), np.ones(len(q))


def paint_teeth(q, n, cu, br, uv, nl):
    s = "makehuman_system_assets/skins/young_african_male/young_darkskinned_male_diffuse.png"
    y = q[:, 1]
    lower = q[:, 2] < TEETH_Z
    c = np.array([0.42, 0.36, 0.27]) * (0.9 + 0.2 * fbm(q, 0.006, 120))[:, None]
    root = np.abs(q[:, 2] - TEETH_Z)
    c = mix(c, np.array([0.16, 0.045, 0.04]), sstep(0.008, 0.0105, root))
    gap = np.abs((np.arctan2(q[:, 0], -(q[:, 1] + 0.105)) / 0.27) % 1.0 - 0.5) * 2
    c = c * (1 - 0.5 * sstep(0.86, 1.0, gap))[:, None] * (1 - 0.65 * sstep(-0.135, -0.11, y))[:, None]
    return -0.0005 * sstep(0.8, 1.0, gap), c, np.full(len(q), 0.22), np.zeros(len(q)), np.ones(len(q))


TEETH_Z = float((coords(P["teethU"].data)[:, 2].min() + coords(P["teethL"].data)[:, 2].max()) / 2)


def paint_tongue(q, n, cu, br, uv, nl):
    return 0.0002 * vnoise(q, 0.002, 121), np.array([0.13, 0.035, 0.032]) * (1 + 0.2 * fbm(q, 0.01, 122))[:, None], np.full(len(q), 0.3), np.zeros(len(q)), np.ones(len(q))


def _hand_frame(S):
    x = 1 if S == "Left" else -1
    g = lambda k: J[f"{'l' if x > 0 else 'r'}-{k}"]
    return x, g


def paint_hand(part, q, n, cu, br, uv, nl):
    S = part[4:]
    x, g = _hand_frame(S)
    t, _ = along_arm(q, J)
    glove = look.GLOVE["hand"] == S
    # distance to each finger joint, for wrinkles and wear
    kn = np.zeros(len(q)); wr = np.zeros(len(q))
    axis_ = g("finger-3-1") - g("hand"); axis_ /= np.linalg.norm(axis_)
    palm = np.cross(g("finger-2-1") - g("hand"), g("finger-5-1") - g("hand")); palm /= np.linalg.norm(palm)
    if palm[2] < 0:
        palm = -palm  # out of the back of the hand
    top = n @ palm
    for i in range(1, 6):
        for k in (1, 2, 3):
            p = g(f"finger-{i}-{k}"); nx = g(f"finger-{i}-{k+1}"); a = (nx - p) / np.linalg.norm(nx - p)
            d = q - p; al = d @ a; ra = np.linalg.norm(d - al[:, None] * a, axis=1)
            near = np.exp(-(al / 0.0075) ** 2) * (ra < (0.022 if k == 1 else 0.015))
            kn = np.maximum(kn, near * sstep(0.1, 0.7, top))
            wr += near * np.sin(al / 0.0021 * 3.14) * (0.8 if k > 1 else 0.4)
    if not glove:
        c = skin(q, uv, 0.95)
        c = c * (1 + sstep(-0.15, -0.65, top)[:, None] * np.array([0.75, 0.95, 1.0]))
        c = c * (1 - 0.30 * kn)[:, None]
        h = 0.00022 * wr + 0.00008 * vnoise(q, 0.0022, 130) + 0.00006 * (np.clip(cells(q, 0.0018, 12) * 3, 0, 1) - 0.5)
        vein = line(vnoise(q * [1, 1, 1], 0.017, 131), 0.10) * sstep(0.3, 0.8, top) * (kn < 0.4)
        h += 0.0005 * vein
        sc1 = np.zeros(len(q))
        o = (g("finger-2-1") + g("finger-3-1")) / 2 + palm * 0.012
        dd, _ = seg_d(q @ np.stack([axis_, np.cross(axis_, palm)], 1), (o - axis_ * 0.012) @ np.stack([axis_, np.cross(axis_, palm)], 1), (o - axis_ * 0.030 + np.cross(axis_, palm) * 0.012) @ np.stack([axis_, np.cross(axis_, palm)], 1))
        sc1 = line(dd, 0.0011) * (top > 0.3); c = mix(c, c * 1.6 + 0.02, sc1 * 0.7); h += 0.0003 * sc1
        return h, c, np.clip(0.55 - 0.08 * sstep(0, 1, -top) + 0.05 * vnoise(q, 0.005, 132), 0.3, 0.8), np.zeros(len(q)), 1 - 0.4 * np.clip(sstep(0.0002, 0.0012, br), 0, 1)
    C = {"color": np.array(look.GLOVE["color"]), "worn": np.array(look.GLOVE["color"]) * 4.2 + 0.012}
    pl = sstep(-0.2, -0.7, top)
    h, c, r, rub = leather(q, cu, br, C, 0.55 * kn + 0.35 * pl, 1.2, 0.8)
    h = h + 0.00035 * wr
    lines = np.zeros(len(q)); thread = np.zeros(len(q))
    # three ridges on the back, seams between fingers, a strap at the wrist
    ac = np.cross(axis_, palm)
    lat = (q - g("finger-3-1")) @ ac; al = (q - g("hand")) @ axis_
    for i in (2, 3, 4):
        o = (g(f"finger-{i}-1") - g("finger-3-1")) @ ac
        m = (top > 0.45) * sstep(0.018, 0.028, al) * sstep(0.078, 0.066, al)
        h = h + 0.0011 * line(lat - o, 0.0022) * m; thread = np.maximum(thread, stitches(np.abs(lat - o) - 0.0045, al, 0.005) * m)
    w = al + 0.012
    sb = sstep(0.0135, 0.0125, np.abs(w)) ; h = h + 0.0013 * sb; lines = np.maximum(lines, line(np.abs(w) - 0.0132, 0.0016)); thread = np.maximum(thread, stitches(np.abs(w) - 0.0100, lat, 0.005))
    c = c * (1 - 0.55 * lines)[:, None]; c = mix(c, c * 1.5 + 0.012, thread * 0.6)
    st = np.hypot(w, lat - 0.004); st = sstep(0.0050, 0.0042, st) * (top > 0.3)
    h = h + 0.0015 * st; c = mix(c, np.array([0.33, 0.31, 0.28]), st)
    return h, c, np.where(st > 0.5, 0.35, r), st * 0.9, 1 - 0.3 * lines


def paint(part, q, n, cu, br, uv, nl):
    if part == "jacket":
        from cut import Surface as _S
        me = P["jacket"].data
        a = np.empty(len(me.polygons), np.float32); me.attributes["facing"].data.foreach_get("value", a)
        s = Surface(coords(me), polys(me)); f = np.array([a[s.tree.find_nearest(p)[2]] for p in PLACE["jacket"].tolist()])
        return paint_jacket(q, n, cu, br, uv, nl, (f > 0.5).astype(float))
    if part.startswith("hand"):
        return paint_hand(part, q, n, cu, br, uv, nl)
    for k, fn in (("collar", paint_collar), ("shirt", paint_shirt), ("trousers", paint_trousers), ("boot", paint_boot), ("sole", paint_sole), ("strap", paint_strap),
                  ("buckle", paint_buckle), ("scabbard", paint_scabbard), ("hilt", paint_hilt), ("head", paint_head), ("eyes", paint_eyes), ("teeth", paint_teeth), ("tongue", paint_tongue)):
        if part.startswith(k):
            return fn(q, n, cu, br, uv, nl)
    raise SystemExit("no paint for " + part)


PLACE = {}
