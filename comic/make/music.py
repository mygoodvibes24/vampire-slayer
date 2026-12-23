"""The pulse under a fight: own composition, made from nothing but arithmetic. D minor, 100 beats a minute, eight bars that
run round into themselves: a low drum like a heart, a bass that keeps to two notes, a dark breath over it.
  python make/music.py OUT.wav ; ffmpeg -i OUT.wav -c:a libvorbis -q:a 3 assets/audio/fight_pulse.ogg
"""
import sys
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.io import wavfile

SR = 44100
STEP = 0.15  # a sixteenth
N = int(round(STEP * SR)) * 16 * 8
R = np.random.default_rng(5)
out = np.zeros((N, 2))


def flt(x, kind, f):
    return sosfilt(butter(2, np.array(f) / (SR / 2), kind, output="sos"), x)


def put(x, step, gain, pan=0.0):
    """round and round: what rings past the end is heard at the beginning"""
    at = (int(round(step * STEP * SR)) + np.arange(len(x))) % N
    np.add.at(out[:, 0], at, x * gain * (1 - max(pan, 0)))
    np.add.at(out[:, 1], at, x * gain * (1 + min(pan, 0)))


def drum(low, long, knock):
    t = np.arange(int(long * SR)) / SR
    f = low * (1 + 2.2 * np.exp(-t * 38))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 4.6 / long)
    x += knock * flt(R.standard_normal(len(t)), "low", 900) * np.exp(-t * 70)
    return np.tanh(1.5 * x) * np.minimum(1, t * 700)


def bass(hz, long):
    t = np.arange(int(long * SR)) / SR
    x = sum(np.sin(2 * np.pi * hz * k * t + k) / k ** 1.25 * np.exp(-t * (2.0 + 1.7 * k)) for k in range(1, 13))
    return np.tanh(1.3 * x) * np.minimum(1, t * 250) * np.minimum(1, (long - t) * 60)


def tick(long, f):
    t = np.arange(int(long * SR)) / SR
    return flt(R.standard_normal(len(t)), "band", f) * np.exp(-t * 5 / long)


D, F, C, EB = 36.71, 43.65, 32.70, 38.89
for bar in range(8):
    b = bar * 16
    for s, g in ((0, 1.0), (3, 0.55), (8, 0.9), (11, 0.5)) + (((14, 0.6),) if bar % 2 else ()):
        put(drum(46, 0.42, 0.25), b + s, 0.62 * g)
    root = (D, D, F, D, D, D, EB, C)[bar]
    for s in range(0, 16, 2):
        n = root * (2 if s in (6, 12) else 1)
        put(bass(n * 2, 0.27), b + s, 0.17 if s % 8 else 0.23)
    for s in (4, 12):
        put(tick(0.20, [240, 900]), b + s, 0.30, 0.12)
    for s in range(2, 16, 4):
        put(tick(0.045, [3000, 6500]), b + s, 0.05, -0.35)
    if bar in (3, 7):
        for k, s in enumerate((12, 13, 14, 15)):
            put(drum(70 + 9 * k, 0.24, 0.3), b + s, 0.26 + 0.06 * k, 0.3 - 0.2 * k)
# the dark over it: whole turns only, so that it closes
t = np.arange(N) / SR
turn = N / SR
for k, (hz, g) in enumerate(((D * 2, 0.050), (D * 3, 0.026), (F * 4, 0.018), (EB * 4, 0.012))):
    for side in (0, 1):
        n = round(hz * turn) + (1 if side else -1)
        w = 0.55 + 0.45 * np.sin(2 * np.pi * (1 + k % 2) * t / turn + 1.7 * k + side)
        for h in (1, 2, 3):
            out[:, side] += g / h * w * np.sin(2 * np.pi * n * h * t / turn + k)
out /= np.abs(out).max() / 0.70
wavfile.write(sys.argv[1], SR, (out * 32767).astype(np.int16))
print("%.2f s, %.1f dB" % (turn, 20 * np.log10(np.sqrt((out ** 2).mean()))))
