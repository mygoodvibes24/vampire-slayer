"""The man: a long black leather coat, buttoned once at the waist and open below it, dark red lining, its collar up; a dark
red shirt; black trousers and boots; black hair combed straight back from a peak."""
from tailor import *

SUIT = "suits01/clothes/toigo_suit_with_jacket_and_bowtie"


def side_bones(fig):
    J = fig.J; global T_
    T_ = Tails(fig, J["spine-3"][2] - 0.03, 0.27, 0.0, 0.17)


def dress(fig, arm, C):
    m = Maker(fig, arm); J = fig.J; T = C["tris"]; N = J["neck"]
    S = suit(fig, SUIT)
    big, trousers, shirt = S[0], S[1], next(p for p in S if p[0] == 806)
    top, topW = upper(m, big, T_.z0, T["coat"], gap=0.002, cut_={})
    T_.make(m, top, topW, lambda d, sd: 1.0 + 20 * d ** 0.8, vent=0.30, flare=0.10, folds=0.016, seed=0.7)
    stand(m, top, topW, N, 0.040, start=46, rx=0.071, ry=0.076, lean=0.010, peak=0.22)
    v, f, uv, W = trousers[1:]; v = slim(m, v); m.part("trousers", v, f, uv, W, T["trousers"], None, lambda a, n: np.zeros(len(a)), sub=0)
    v, f, uv, W = shirt[1:]; v = tailored(m, v, W, inset=0.008); m.part("shirt", v, f, uv, W, T["shirt"], None, lambda a, n: np.zeros(len(a)), sub=0)
    buttons(m, [(0.0, T_.z0 + 0.022)], top, topW, 0.012)
    shoes(m, C["shoes"], T["shoes"])
    flesh(m, T, throat=0.03)
    line = lambda f: np.interp(abs(f), [0, 0.10, 0.28, 0.45, 0.62, 0.78, 0.90, 1.0], [30, 34, 40, 39, 32, 20, 8, -4])
    combed(m, line, lambda f, t: 0.0115 * (1 - 0.45 * np.abs(f) ** 2) * (1 + 0.55 * np.exp(-((t - 0.22) / 0.16) ** 2)), lambda f: 206 - 16 * abs(f) ** 2, sides=69, N=29, M=15)
