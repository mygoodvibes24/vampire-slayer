"""The Doorman: a double-breasted black overcoat to below the knee, buttoned with silver, a black shirt, a dark red tie. Shaved."""
from tailor import *

SUIT = "suits01/clothes/toigo_male_double-breasted_suit"


def side_bones(fig):
    J = fig.J; global T_
    T_ = Tails(fig, J["spine-3"][2] - 0.05, J["l-knee"][2] - 0.16, 0.0, 0.25)


def dress(fig, arm, C):
    m = Maker(fig, arm); J = fig.J; T = C["tris"]; N = J["neck"]; S = suit(fig, SUIT); by = lambda n: next(p for p in S if p[0] == n)
    top, topW = upper(m, by(1694), T_.z0, T["coat"], arms=0.45, gap=0.003, cut_={"sleeve": 0.066, "wide": 0.030, "high": 0.052, "limit": 0.016, "neck": 0.115})
    out = T_.make(m, top, topW, lambda d, sd: (-7.0 if sd > 0 else 4.0) + 12 * max(0, d - 0.35) ** 1.3, vent=0.35, flare=0.09, folds=0.014, rows=8, cols=12, seed=1.2)
    v, f, uv, W = by(1717)[1:]; v = slim(m, v); m.part("trousers", v, f, uv, W, T["trousers"], None, lambda a, n: np.zeros(len(a)), sub=0)
    v, f, uv, W = by(130)[1:]; v = v + vnormals(v, f) * 0.002; m.part("shirt", v, f, uv, W, None, None, lambda a, n: np.zeros(len(a)), sub=0)
    v, f, uv, W = by(480)[1:]; m.part("tie", v, f, uv, W, T["tie"], None, lambda a, n: np.zeros(len(a)), sub=0)
    z = T_.z0
    buttons(m, [(s * 0.075, z + k) for s in (1, -1) for k in (0.030, 0.150, 0.270)], top, topW, 0.0175)
    P, F = out[0]; q = Surface(P, F); buttons(m, [(s * 0.075, z - 0.095) for s in (1, -1)], Surface(np.r_[P, out[1][0]], F + [tuple(i + len(P) for i in x) for x in out[1][1]]), np.r_[tuple([np.tile(top.interp([0, -.2, z], topW), (len(P) + len(out[1][0]), 1))])], 0.0175, "buttonlow")
    shoes(m, C["shoes"], T["shoes"])
    flesh(m, T, fang=0.024, fx=0.0185, wide=0.0056, nail=0.040, nailw=0.0100, round_=0.13)
