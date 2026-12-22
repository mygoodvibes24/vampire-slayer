"""The sound of The Lantern, made from nothing but arithmetic: the music (own composition, 124 beats a minute, A minor)
and the noises of the club. Loops are written round and round, so their ends meet.
  python music.py OUTDIR      -> *.wav there; then ffmpeg to game/assets/audio/*.ogg (see the end)
"""
import sys, os, subprocess
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.io import wavfile

SR = 44100
BPM = 124.0
S16 = 60.0 / BPM / 4
R = np.random.default_rng(7)


def hz(n):  # n: semitones from A2
    return 110.0 * 2 ** (n / 12.0)


def flt(x, kind, f, order=2):
    return sosfilt(butter(order, np.array(f) / (SR / 2), kind, output="sos"), x)


def t_of(secs):
    return np.arange(int(secs * SR)) / SR


def saw(f, t, det=0.0):
    ph = (f * (1 + det) * t) % 1.0
    k = 2 * ph - 1
    return k - flt_poly(ph, f / SR)


def flt_poly(ph, dt):  # takes the worst edge off the corners of a saw
    o = np.zeros_like(ph)
    a = ph < dt
    q = ph[a] / dt
    o[a] = q + q - q * q - 1
    b = ph > 1 - dt
    q = (ph[b] - 1) / dt
    o[b] = q * q + q + q + 1
    return o


def env(t, a, d, s=0.0, hold=0.0):
    e = np.minimum(t / max(a, 1e-4), 1.0)
    return e * (s + (1 - s) * np.exp(-np.maximum(t - a - hold, 0) / d))


class Loop:
    def __init__(self, bars):
        self.n = int(round(bars * 16 * S16 * SR))
        self.b = np.zeros((self.n, 2))

    def add(self, x, step, gain=1.0, pan=0.0):
        at = int(round(step * S16 * SR))
        g = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.41
        y = x[:, None] * g * gain if x.ndim == 1 else x * gain
        i = (np.arange(len(y)) + at) % self.n
        np.add.at(self.b, i, y)

    def around(self, f):  # a filter or an echo that knows the loop goes round
        y = np.concatenate([self.b, self.b])
        y = np.stack([f(y[:, k]) for k in (0, 1)], 1)
        return y[self.n:]


def room(secs, bright=5000, seed=1):
    r = np.random.default_rng(seed)
    t = t_of(secs)
    return np.stack([flt(r.standard_normal(len(t)) * np.exp(-t * 6.9 / secs), "low", bright) for _ in (0, 1)], 1)


def kick(hard=1.0):
    t = t_of(0.42)
    f = 46 + 150 * np.exp(-t * 34)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 8.5)
    x += flt(R.standard_normal(len(t)), "high", 2500) * np.exp(-t * 240) * 0.35
    return np.tanh(x * 2.2 * hard) * np.minimum((0.42 - t) / 0.03, 1)


def clap():
    t = t_of(0.35)
    e = sum(np.where(t > d, np.exp(-(t - d) * 150), 0) for d in (0, 0.011, 0.023)) + np.where(t > 0.03, np.exp(-(t - 0.03) * 17), 0) * 0.7
    return flt(R.standard_normal(len(t)), "bandpass", [900, 5200]) * e


def hat(open_=False):
    t = t_of(0.28 if open_ else 0.06)
    return flt(R.standard_normal(len(t)), "high", 7600) * np.exp(-t * (15 if open_ else 75))


def snare():
    t = t_of(0.3)
    return flt(R.standard_normal(len(t)), "bandpass", [1200, 8000]) * np.exp(-t * 16) + np.sin(2 * np.pi * (185 + 60 * np.exp(-t * 50)) * t) * np.exp(-t * 20)


def tom(f):
    t = t_of(0.5)
    return np.sin(2 * np.pi * np.cumsum(f * (1 + 0.8 * np.exp(-t * 18))) / SR) * np.exp(-t * 7)


def bass(n, steps, cut, dirt=1.0, acc=1.0):
    t = t_of(steps * S16 * 0.96)
    f = hz(n - 12)
    x = saw(f, t) + 0.8 * saw(f, t, 0.006) + 0.9 * np.sin(2 * np.pi * f * t)
    lo = flt(x, "low", 170)
    hi = flt(x, "low", cut * acc) - lo
    x = lo + hi * np.exp(-t * 9) * 1.5
    return np.tanh(x * dirt) * np.minimum(t / 0.003, 1) * np.minimum((t[-1] - t) / 0.012, 1)


def pluck(n, secs=0.34, cut=2600):
    t = t_of(secs)
    f = hz(n)
    x = saw(f, t) + saw(f, t, 0.009) + 0.6 * np.sign(np.sin(2 * np.pi * f * 0.5 * t))
    return (flt(x, "low", cut) * np.exp(-t * 24) + flt(x, "low", cut * 0.35) * np.exp(-t * 9)) * np.minimum(t / 0.002, 1)


def pad(notes, steps, cut):
    t = t_of(steps * S16 + 0.7)
    out = []
    for side in (0, 1):
        x = 0
        for n in notes:
            for d in (-0.007, 0.0, 0.006):
                x = x + saw(hz(n), t + R.random(), d + 0.001 * side)
        # two throats' worth of formants: a choir that is not quite one
        v = flt(x, "bandpass", [520, 760]) * 1.3 + flt(x, "bandpass", [980, 1250]) * 0.8 + flt(x, "low", cut) * 0.5
        out.append(v)
    e = np.minimum(t / 0.5, 1) * np.minimum((t[-1] - t) / 0.7, 1)
    return np.stack(out, 1) * e[:, None] / len(notes) / 3


def lead(notes):
    """[(note, steps)]: one voice that slides, like somebody humming through a saw"""
    f = np.concatenate([np.full(int(s * S16 * SR), hz(n)) for n, s in notes])
    k = int(0.05 * SR)
    f = np.convolve(np.pad(f, (k, k), "edge"), np.ones(k) / k, "same")[k:-k]
    t = np.arange(len(f)) / SR
    f = f * (1 + 0.011 * np.sin(2 * np.pi * 5.4 * t) * np.minimum(t / 0.6, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.18 * np.sin(3 * ph) + 0.03 * np.sin(5 * ph)
    e = np.minimum(t / 0.08, 1) * np.minimum((t[-1] - t) / 0.25, 1)
    return flt(x, "bandpass", [250, 3200]) * e


def duck(l, depth):
    """the kick pushes everything else down"""
    t = np.arange(l.n) / SR
    p = (t % (4 * S16)) / (4 * S16)
    return l.b * (1 - depth * np.exp(-p * 6.5))[:, None]


def out(name, x, peak=0.89, gain=1.0):
    x = np.tanh(x * gain)
    x = x / np.abs(x).max() * peak
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (x * 32767).astype(np.int16))
    print(name, "%.2f s" % (len(x) / SR))


def wet(l, x, secs, amount, bright=5000, seed=1):
    y = np.concatenate([x, x])
    r = room(secs, bright, seed)
    w = np.stack([fftconvolve(y[:, k], r[:, k])[l.n:2 * l.n] for k in (0, 1)], 1)
    return x + w / np.sqrt((r ** 2).sum(0)).mean() * amount


ROOTS = [0, 0, -4, -2]  # Am Am F G, four bars each round
CH = {0: [12, 15, 19, 24], -4: [8, 12, 15, 20], -2: [10, 14, 17, 22]}


def party():
    l = Loop(16)
    d = Loop(16)
    line = [0, None, 0, 12, 0, None, 0, 10, 0, None, 3, 0, 12, 0, 10, 7]
    arp = [0, 2, 1, 3, 2, 1, 3, 0, 1, 3, 2, 0, 3, 1, 2, 3]
    for bar in range(16):
        r = ROOTS[bar % 4]
        o = bar * 16
        for s in range(16):
            n = line[s]
            if n is not None:
                l.add(bass(r + (n if r == 0 or n in (0, 12) else {3: 4, 10: 7, 7: 7}.get(n, n)), 1, 1500 + 700 * np.sin(bar / 16 * 2 * np.pi), 1.3, 1.5 if s % 4 == 3 else 1.0), o + s, 0.34)
            if bar >= 4:
                l.add(pluck(CH[r][arp[s]] + 12, 0.3, 1800 + bar * 130), o + s, 0.085, 0.6 * np.sin(s * 1.7))
            d.add(hat(), o + s, 0.10 if s % 2 else 0.05, 0.25)
        l.add(pad(CH[r][:3], 16, 700), o, 0.55)
        for b in range(4):
            d.add(kick(), o + b * 4, 0.95)
            d.add(hat(True), o + b * 4 + 2, 0.17, -0.2)
            if b % 2:
                d.add(clap(), o + b * 4, 0.42)
        if bar % 4 == 3:
            for k, f in ((13, 150), (14, 120), (15, 95)):
                d.add(tom(f), o + k, 0.35, (k - 14) * 0.6)
    # she sings: two phrases, answered lower
    l.add(lead([(24, 6), (27, 2), (26, 4), (24, 4), (20, 10), (19, 2), (20, 4), (22, 14), (19, 2)]), 8 * 16, 0.16, -0.15)
    l.add(lead([(31, 6), (32, 2), (31, 4), (27, 4), (24, 12), (26, 4), (26, 8), (22, 8)]), 12 * 16, 0.15, 0.15)
    x = wet(l, duck(l, 0.62), 1.7, 0.42, 4200)
    x = x + wet(d, d.b, 0.7, 0.13, 6000, 3)
    return l, x


def fight():
    l = Loop(16)
    d = Loop(16)
    line = [0, 0, 12, 0, 0, 1, 0, 0, 12, 0, 0, 13, 0, 0, 3, 1]
    for bar in range(16):
        r = [0, 0, 1, -2][(bar // 2) % 4]
        o = bar * 16
        for s in range(16):
            l.add(bass(r + line[s], 1, 2600 + 900 * np.sin(bar * 0.8), 2.4, 1.5 if s in (2, 8, 11) else 1.0), o + s, 0.33)
            d.add(hat(), o + s, 0.15 if s % 4 == 2 else 0.08, 0.3 * (-1) ** s)
        for s in (0, 4, 8, 12) + ((14,) if bar % 2 else (7,)):
            d.add(kick(1.4), o + s, 1.0)
        for s in (4, 12) + ((15,) if bar % 4 == 3 else ()):
            d.add(snare(), o + s, 0.55)
        if bar % 2 == 0:  # a stab: half a chord too many
            for n in (12, 13, 19, 24):
                l.add(pluck(r + n, 0.6, 3600), o, 0.13)
                l.add(pluck(r + n, 0.6, 3000), o + 3, 0.09)
        if bar % 4 == 2:
            t = t_of(2 * 16 * S16)
            f = 440 * 2 ** (np.minimum(t / t[-1], 1) * 1.0)
            l.add(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.02 * np.sin(2 * np.pi * 6 * t))) / SR) * (t / t[-1]) ** 2 * np.minimum((t[-1] - t) / 0.05, 1), o, 0.09)
        if bar >= 8:
            l.add(pad([r + 0, r + 1, r + 7], 16, 900), o, 0.5)
    x = wet(l, duck(l, 0.5), 1.2, 0.30, 4800)
    return x + wet(d, d.b, 0.6, 0.15, 6500, 3)


def dread():
    l = Loop(12)
    n = l.n
    t = np.arange(n) / SR
    T = n / SR
    k = lambda f: round(f * T) / T  # whole turns, so that the ends meet
    x = np.zeros((n, 2))
    for s in (0, 1):
        for f, g in ((55, 0.5), (55.4, 0.4), (82.2, 0.22), (58.3, 0.2), (110.7, 0.08)):
            x[:, s] += np.sin(2 * np.pi * k(f) * t + s + 0.6 * np.sin(2 * np.pi * k(0.09) * t)) * g * (0.7 + 0.3 * np.sin(2 * np.pi * k(0.13 + 0.05 * s) * t + f))
    sp = np.fft.rfft(R.standard_normal(n))
    fr = np.fft.rfftfreq(n, 1 / SR)
    for lo, hi, g, w in ((90, 260, 0.5, 0.09), (500, 900, 0.10, 0.17)):  # air in a pipe
        y = np.fft.irfft(sp * np.exp(-((fr - (lo + hi) / 2) / (hi - lo) * 2) ** 2), n)
        y /= np.abs(y).max()
        x += (y * g * (0.55 + 0.45 * np.sin(2 * np.pi * k(w) * t)))[:, None]
    l.b += x
    for at, f, p in ((12, 1240, 0.5), (40, 980, -0.6), (77, 1410, 0.2), (101, 1130, -0.3), (150, 1300, 0.7)):  # drops
        q = t_of(0.12)
        l.add(np.sin(2 * np.pi * f * (1 + 0.5 * q) * q) * np.exp(-q * 45), at, 0.10, p)
    for at, nn in ((30, 0), (94, 1), (140, -2)):  # somebody hums, far down
        l.add(lead([(nn + 12, 14), (nn + 13, 8), (nn + 12, 10)]), at, 0.045)
    return wet(l, l.b, 3.2, 0.5, 2600)


def oneshots(p):
    # the needle: a beat of the party that winds down
    a = p[int(48 * S16 * SR):][: int(1.0 * SR)].mean(1)
    t = t_of(1.05)
    pos = np.cumsum(np.maximum(1 - t / 1.0, 0) ** 1.4)
    y = np.interp(pos, np.arange(len(a)), a) * np.minimum((1.05 - t) / 0.1, 1)
    out("music_stop", np.pad(y, (0, 9000)), 0.9)
    # forty throats
    t = t_of(2.6)
    y = np.zeros((len(t), 2))
    for i in range(46):
        r = np.random.default_rng(100 + i)
        f = r.uniform(1700, 6200)
        s = r.uniform(0, 0.7)
        e = np.clip((t - s) / r.uniform(0.15, 0.5), 0, 1) * np.exp(-np.maximum(t - s - 0.5, 0) * r.uniform(1.8, 4))
        n = flt(r.standard_normal(len(t)), "bandpass", [f * 0.75, f * 1.25]) * e * (0.8 + 0.2 * np.sin(2 * np.pi * r.uniform(18, 33) * t))
        g = r.uniform(0, 1)
        y += n[:, None] * [1 - g, g]
    out("crowd_hiss", y, 0.85)
    # the double doors
    t = t_of(1.5)
    y = np.sin(2 * np.pi * (62 + 40 * np.exp(-t * 30)) * t) * np.exp(-t * 11) + flt(R.standard_normal(len(t)), "low", 900) * np.exp(-t * 26)
    c = np.sin(2 * np.pi * np.cumsum(190 + 90 * np.sin(t * 9) + 30 * R.standard_normal(len(t)).cumsum() / 200) / SR)
    y += flt(c * (np.sin(2 * np.pi * 47 * t) > 0.6), "bandpass", [300, 2200]) * np.clip(t - 0.1, 0, 1) * np.exp(-t * 2.4) * 0.6
    out("door_big", y, 0.85)
    # paper
    t = t_of(0.5)
    y = flt(R.standard_normal(len(t)), "bandpass", [1800, 9000]) * (np.abs(np.interp(t, np.linspace(0, 0.5, 26), R.random(26) ** 3)) + 0.02) * np.exp(-t * 4)
    out("paper", y, 0.5)
    # a big switch: hum, clack, and the current back
    t = t_of(1.4)
    y = flt(R.standard_normal(len(t)), "bandpass", [400, 5000]) * np.exp(-t * 60) * 1.4 + np.sin(2 * np.pi * 90 * t) * np.exp(-t * 25)
    h = sum(np.sin(2 * np.pi * 50 * k * t) / k for k in (1, 2, 3, 5, 7)) * np.clip((t - 0.1) * 4, 0, 1) * np.clip((1.4 - t) * 2, 0, 1)
    out("switch_big", y + 0.35 * h, 0.8)
    # the lift: a tired bell, and a motor below
    t = t_of(1.6)
    y = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) * g for f, d, g in ((1318, 3.2, 1), (2650, 5, 0.4), (3980, 8, 0.2))) * 0.6
    out("lift_bell", y, 0.5)
    t = t_of(3.0)
    y = sum(np.sin(2 * np.pi * f * t + 0.5 * np.sin(2 * np.pi * 3 * t)) * g for f, g in ((48, 1), (96, 0.5), (144, 0.3), (203, 0.15))) + flt(R.standard_normal(len(t)), "bandpass", [200, 900]) * 0.25
    out("lift_run", y * np.clip(t * 3, 0, 1) * np.clip((3 - t) * 2.5, 0, 1), 0.7)


if __name__ == "__main__":
    OUT = sys.argv[1]
    l, p = party()
    out("club_party", p, 0.89, 0.9)
    y = np.concatenate([p, p]).mean(1)
    y = flt(flt(y, "low", 400, 3), "high", 35)[l.n:]
    out("club_wall", np.stack([y, y], 1), 0.8, 1.0)
    out("club_fight", fight(), 0.89, 0.95)
    out("club_dread", dread(), 0.7, 0.8)
    oneshots(p)
    if len(sys.argv) > 2:
        for f in sorted(os.listdir(OUT)):
            if f.endswith(".wav"):
                q = "3" if f.startswith("club_") else "2"
                one = ["-ac", "1"] if f in ("club_wall.wav", "music_stop.wav", "door_big.wav", "paper.wav", "switch_big.wav", "lift_bell.wav", "lift_run.wav") else []
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(OUT, f), *one, "-c:a", "libvorbis", "-q:a", q, "-map_metadata", "-1", os.path.join(sys.argv[2], f[:-4] + ".ogg")], check=True)
