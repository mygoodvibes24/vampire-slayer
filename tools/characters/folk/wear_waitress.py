"""The woman: a short fitted coat of black leather, belted, its collar up and lined dark red, over a dark red top; leather
trousers, boots to the knee; long straight black hair."""
from tailor import *

SUIT = "suits01/clothes/toigo_female_double-breasted_suit"


def side_bones(fig):
    J = fig.J; global T_
    T_ = Tails(fig, J["spine-3"][2] + 0.01, J["l-knee"][2] + 0.13, 0.0, 0.14)
    e = J["l-eye"]
    fig.bone("Hair1", "Head", [0, e[1] + 0.165, e[2] - 0.06], [0, e[1] + 0.175, e[2] - 0.25]); fig.bone("Hair2", "Hair1", [0, e[1] + 0.175, e[2] - 0.25], [0, e[1] + 0.18, e[2] - 0.46])


def dress(fig, arm, C):
    m = Maker(fig, arm); J = fig.J; T = C["tris"]; N = J["neck"]; X, Y, Z = fig.v.T; t, ad = along_arm(fig.v, J)
    S = suit(fig, SUIT)
    big = next(p for p in S if p[0] == 1694)
    top, topW = upper(m, big, T_.z0, T["coat"], gap=0.001)
    T_.make(m, top, topW, lambda d, sd: 2.0 + 24 * d ** 0.9, vent=0.25, flare=0.085, folds=0.012, rows=7, seed=2.1)
    stand(m, top, topW, N, 0.070, start=52, rx=0.066, ry=0.068, lean=0.026, peak=0.55)
    y = belt(m, top, topW, T_.z0 + 0.012, 0.019, 0.0, 0.005)
    box(m, "buckle", [0, y - 0.004, T_.z0 + 0.012], (0.024, 0.005, 0.021), top.interp([0, -0.1, T_.z0 + 0.012], topW))
    body = [i for i in fig.bodyf if all(Z[j] < N[2] + 0.02 and abs(X[j]) < 0.20 for j in fig.faces[i])]
    neckline = N[2] - 0.085 + 0.35 * (np.abs(X)) - 0.012 * np.cos(X * 40)
    shell(m, "under", body, 0.0035, T["under"], np.minimum(neckline - Z, Z - N[2] + 0.30))
    legs = [i for i in fig.bodyf if all(Z[j] < T_.z0 - 0.02 and abs(X[j]) < 0.34 and not (ad[j] < 0.09 and t[j] > 0.8 and abs(X[j]) > 0.25) for j in fig.faces[i])]
    shell(m, "trousers", legs, 0.0045, T["trousers"], Z - (J["l-knee"][2] - 0.13), soft_=10)
    k = J["l-knee"][2] - 0.045; ankle = J["l-ankle"][2]
    off = 0.0085 + 0.007 * sstep(k - 0.12, k, Z) + 0.004 * sstep(ankle + 0.10, ankle + 0.02, Z)
    shell(m, "boot", legs, off, T["boot"], np.minimum(k + 0.018 * np.cos(np.arctan2(X - np.sign(X) * J["l-knee"][0], -(Y - J["l-knee"][1]))) - Z, Z - ankle - 0.015), soft_=8)
    shoes(m, C["shoes"], T["shoes"])
    flesh(m, T, chest=0.14, front=lambda z: 0.075, round_=0.11, tuck=0, fang=0.0165, fx=0.0134, wide=0.0042, nail=0.026, nailw=0.0052)
    line = lambda f: np.interp(abs(f), [0, 0.10, 0.28, 0.45, 0.62, 0.78, 0.90, 1.0], [36, 37, 39, 38, 32, 20, 8, -4])
    _, c, H = combed(m, line, lambda f, t: 0.0125 * (1 - 0.35 * np.abs(f) ** 2) * (1 + 0.40 * np.exp(-((t - 0.30) / 0.2) ** 2)), lambda f: 200 - 8 * abs(f) ** 2, sides=69, N=29, M=15, end=0.72)
    e = J["l-eye"]; h1, h2 = m.names.index("Hair1"), m.names.index("Hair2"); hd = m.names.index("Head")

    def W(p):
        a = sstep(e[2] - 0.045, e[2] - 0.13, p[:, 2]); b = sstep(e[2] - 0.17, e[2] - 0.31, p[:, 2]); w = np.zeros((len(p), len(m.names)))
        w[:, hd] = 1 - a; w[:, h1] = a * (1 - b); w[:, h2] = a * b; return w
    y0 = e[1]
    # down her back
    fall(m, [(0, y0 + 0.132, e[2] + 0.040), (0, y0 + 0.158, e[2] - 0.012), (0, y0 + 0.166, e[2] - 0.080), (0, y0 + 0.172, e[2] - 0.150), (0, y0 + 0.192, e[2] - 0.220), (0, y0 + 0.203, e[2] - 0.300), (0, y0 + 0.200, e[2] - 0.390), (0, y0 + 0.192, e[2] - 0.470)],
         lambda t: 0.052 + 0.036 * float(sstep(0, 0.45, t)) - 0.010 * float(sstep(0.6, 1, t)), lambda t: 0.030 - 0.014 * float(sstep(0.0, 0.9, t)), W, "maneback", 18, wave=0.035)
    # and over each shoulder, from behind the ear
    for s in (1, -1):
        lock = fall(m, [(s * 0.062, y0 + 0.118, e[2] + 0.000), (s * 0.088, y0 + 0.108, e[2] - 0.050), (s * 0.110, y0 + 0.084, e[2] - 0.105), (s * 0.122, y0 + 0.048, e[2] - 0.155), (s * 0.120, y0 + 0.008, e[2] - 0.195), (s * 0.112, y0 - 0.020, e[2] - 0.250), (s * 0.100, y0 - 0.026, e[2] - 0.320), (s * 0.096, y0 - 0.028, e[2] - 0.390)],
             lambda t: 0.010 + 0.022 * math.sin(math.pi * min(t * 1.0, 1)) ** 0.7 - 0.016 * float(sstep(0.75, 1, t)), lambda t: 0.006 + 0.007 * min(t * 4, 1) - 0.006 * t, W, "maneside" + "LR"[s < 0], 10, wave=0.05, dirs=[(s * 0.8, 0.4, 0), (s, 0.2, 0), (s, 0, 0.1), (s * .8, -.2, .5), (s * .4, -.6, .6), (s * .2, -1, .2), (s * .15, -1, 0), (s * .1, -1, 0)])
        lay_on(lock, 10, ["coat"])
