"""The motorcycle, the cellar's door, the clocks upstairs and the music of the ride, made from noise and sine waves here:
nothing recorded, nothing borrowed. Needs numpy and ffmpeg."""
import os, subprocess
import numpy as np
SR = 44100
rng = np.random.default_rng(12)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game/assets/audio/')
t = lambda d: np.arange(int(SR * d)) / SR
n = lambda d: rng.standard_normal(int(SR * d))


def band(x, lo, hi):  # (round and round: what goes in as a loop comes out as one)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X * (1 - 1 / (1 + (f / lo) ** 4) ** .5) / (1 + (f / hi) ** 4) ** .5, len(x))


def put(a, b, at, g=1.0, loop=False):
    i = int(at * SR)
    if loop:
        a[(i + np.arange(len(b))) % len(a)] += b * g
    else:
        e = min(len(a), i + len(b))
        a[i:e] += b[:e - i] * g


def save(name, x, peak=.8, q=3, loop=False):
    x = np.asarray(x)
    x = x / np.abs(x).max() * peak
    if not loop:
        k = int(.02 * SR)
        x[-k:] *= np.linspace(1, 0, k)
    ch = 1 if x.ndim == 1 else 2
    p = subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', str(ch), '-i', '-', '-c:a', 'libvorbis', '-q:a', str(q), OUT + name + '.ogg'], input=x.astype('f4').tobytes())
    assert p.returncode == 0


def bang(low, rough, d=.22):
    """One cylinder fires, heard at the end of its pipe."""
    T = t(d)
    f = low * (1 + .5 * np.exp(-T * 60))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-T * 26)
    x += .55 * np.sin(2 * np.pi * np.cumsum(f * 2.1) / SR + .4) * np.exp(-T * 38)
    x += band(n(d), 120, 900) * np.exp(-T * 55) * rough
    x += band(n(d), 900, 3800) * np.exp(-T * 120) * rough * .35
    return x * np.clip(T / .0015, 0, 1)


def engine(d, turns, low, rough, uneven=.12):
    """`turns`: how often both have fired, a second. They stand in a V, so it is one-two, and a wait."""
    x = np.zeros(int(SR * d))
    N = round(turns * d)
    for i in range(N):
        for ph, g in ((0, 1.0), (.4375, .86)):
            put(x, bang(low * (1 + rng.normal(0, .02)), rough), (i + ph) / turns + rng.normal(0, .0015), g * (1 + rng.normal(0, uneven)), True)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    pipe = 1 + .9 * np.exp(-((f - 145) / 40) ** 2) + .7 * np.exp(-((f - 310) / 60) ** 2) + .4 * np.exp(-((f - 620) / 120) ** 2)
    return np.tanh(np.fft.irfft(X * pipe, len(x)) * .55)


chain = lambda d, r: band(n(d), 1800, 5200) * (.6 + .4 * np.sin(2 * np.pi * r * t(d)))
idle = engine(4.0, 7.5, 62, .9)
idle += chain(4.0, 15) * .022 + band(n(4.0), 300, 1400) * .02
save('bike_idle', idle, .75, 3, True)
run = engine(4.0, 26, 86, .75, .06)
T = t(4.0)
run += sum(np.sin(2 * np.pi * 26 * k * T + k) * g for k, g in ((2, .10), (3, .07), (5, .06), (8, .04)))
run += chain(4.0, 52) * .05
save('bike_run', run, .75, 3, True)
air = 1 + .4 * np.interp(T, np.linspace(0, 4, 17), np.append(q := rng.uniform(-1, 1, 16), q[0]))
wind = band(n(4.0), 70, 420) * air
wind = wind / wind.std() + .5 * band(n(4.0), 1200, 4600) / band(n(4.0), 1200, 4600).std() * (.8 + .2 * air)
save('bike_wind', wind, .6, 2, True)
# kicked over, it catches
x = np.zeros(int(SR * 2.2))
T = t(.35)
put(x, band(n(.35), 200, 2200) * np.clip(T / .05, 0, 1) * np.exp(-np.clip(T - .1, 0, 9) * 12) * .5, 0)
for i, (at, g) in enumerate(((.24, .5), (.40, .35), (.62, .9), (.70, .8), (.86, 1.1), (.93, 1), (1.02, 1.1), (1.08, 1), (1.15, 1), (1.21, .95), (1.28, .9), (1.36, .85), (1.45, .8), (1.51, .7), (1.60, .75), (1.67, .65), (1.76, .7), (1.82, .6), (1.93, .6), (1.99, .5))):
    put(x, bang(66 + 10 * np.exp(-abs(at - 1.05) * 4), 1.1), at, g)
save('bike_start', np.tanh(x * .8), .85)
# cut: it runs down, the hot pipes tick
x = np.zeros(int(SR * 3.2))
at, gap, g = 0.0, .058, .8
while gap < .3:
    put(x, bang(60, .8), at, g); at += gap; gap *= 1.28; g *= .84
for i, a in enumerate((1.3, 1.62, 1.85, 2.3, 2.42, 2.95)):
    q = t(.05)
    put(x, np.sin(2 * np.pi * (3100 + 340 * (i % 3)) * q) * np.exp(-q * 160), a, .05)
save('bike_stop', x, .8)
# the stand
x = np.zeros(int(SR * .5))
for at, g in ((0, .5), (.13, 1.0)):
    q = t(.3)
    put(x, sum(np.sin(2 * np.pi * f * q + f) * np.exp(-q * w) for f, w in ((410, 34), (980, 44), (1730, 60), (2650, 80))) * .3 + band(n(.3), 100, 900) * np.exp(-q * 60), at, g)
save('bike_stand', x, .6)
# the headlamp's switch
x = np.zeros(int(SR * .16))
for at, g in ((0, 1), (.045, .6)):
    q = t(.05)
    put(x, band(n(.05), 900, 5000) * np.exp(-q * 190), at, g)
save('bike_switch', x, .5)
# the door: brick on wheels, along its rail
d = 3.4
T = t(d)
g = np.clip(T / .15, 0, 1) * np.clip((d - .35 - T) / .3, 0, 1)
roll = band(n(d), 40, 260) * (1 + .5 * np.sin(2 * np.pi * 5.2 * T) ** 3)
grit = band(n(d), 600, 2600) * np.clip(band(n(d), 3, 14) * 8, 0, 2)
x = (roll / roll.std() * .6 + grit / max(grit.std(), 1e-6) * .22) * g
q = t(.4)
hit = (np.sin(2 * np.pi * (70 - 20 * q) * q) * np.exp(-q * 14) + band(n(.4), 80, 800) * np.exp(-q * 26) * 1.4)
put(x, hit, 0, 1.6); put(x, hit, d - .42, 2.4)
save('lair_door', x, .8)
# the shop upstairs: four clocks that do not agree
d = 6.0
x = np.zeros(int(SR * d))
for per, f, g, ph in ((1.0, 2100, .5, 0), (.5, 3300, .22, .17), (.75, 1500, .38, .31), (1.2, 900, .5, .55)):
    for i in range(round(d / per)):
        q = t(.05)
        y = np.sin(2 * np.pi * f * (1.0 if i % 2 else .86) * q) * np.exp(-q * 170) + band(n(.05), 700, 4000) * np.exp(-q * 260) * .5
        put(x, y, (i * per + ph) % d, g, True)
x = band(x, 200, 2800) + band(n(d), 45, 110) * .06
save('lair_clocks', x, .45, 2, True)

# ---- the ride's music: 24 s, a low string under it, a slow two-note bell, a drum like a heart. D minor
bpm = 80.0
beat = 60 / bpm
d = beat * 32
T = t(d)
L, R = np.zeros(len(T)), np.zeros(len(T))
hz = lambda m: 440 * 2 ** ((m - 69) / 12)


def pad(m, at, dur, g, pan=.0, bright=6):
    q = t(dur + 1.6)
    y = np.zeros(len(q))
    for det in (-.09, 0, .07):
        f = hz(m + det)
        for k in range(1, bright):
            y += np.sin(2 * np.pi * f * k * q + k * det * 9) / k ** 1.5
    y *= np.clip(q / 1.4, 0, 1) * np.clip((dur + 1.6 - q) / 1.6, 0, 1) * (1 + .12 * np.sin(2 * np.pi * .35 * q))
    put(L, y, at, g * (1 - pan) ** .5, True); put(R, y, at, g * (1 + pan) ** .5, True)


for bar, ch in enumerate(((38, 45, 53), (38, 45, 50), (34, 46, 53), (36, 43, 52))):  # Dm, D, Bb, C(add)
    at = bar * 8 * beat
    for i, m in enumerate(ch):
        pad(m, at, 8 * beat, (.30, .16, .10)[i], (0, -.4, .4)[i])
for at, m, g in ((0, 74, .5), (3, 77, .4), (8, 72, .5), (11, 69, .4), (16, 70, .5), (19, 74, .4), (24, 67, .5), (27, 64, .4)):
    q = t(3.4)
    y = sum(np.sin(2 * np.pi * hz(m) * r * q) * np.exp(-q * w) * a for r, w, a in ((1, 1.6, 1), (2.76, 3.4, .30), (5.4, 6, .12))) * np.clip(q / .004, 0, 1)
    for e, (dl, eg) in enumerate(((0, 1), (.42, .4), (.84, .18))):
        put(L, y, at * beat + dl, g * eg * .16 * (1 if e != 1 else .5), True); put(R, y, at * beat + dl, g * eg * .16 * (1 if e != 2 else .5), True)
for i in range(16):
    for o, g in ((0, 1.0), (.33, .55)):
        q = t(.5)
        y = np.sin(2 * np.pi * (46 * q + 26 * (1 - np.exp(-q * 30)) / 30)) * np.exp(-q * 9)
        put(L, y, (i * 2 + o) * beat, g * .55, True); put(R, y, (i * 2 + o) * beat, g * .55, True)
for i in range(64):
    q = t(.09)
    y = band(n(.09), 3000, 8000) * np.exp(-q * 70)
    put(L if i % 2 else R, y, i * beat / 2, .035 if i % 4 else .06, True)
save('ride_music', np.tanh(np.stack([band(L, 35, 6000), band(R, 35, 6000)], 1) * .8), .75, 3, True)
