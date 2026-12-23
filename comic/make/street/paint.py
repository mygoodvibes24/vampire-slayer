"""The hand that painted it: one small tiling picture. r: broad washes, g: dry brush strokes, b: spatter and scratches,
paint.py OUT.png"""
import sys
import numpy as np
from PIL import Image
N = 256
rng = np.random.default_rng(5)
fx, fy = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)


def noise(lo, hi, sx=1.0, sy=1.0, slope=1.0):
    r = np.hypot(fx * sx, fy * sy)
    a = np.where((r >= lo) & (r <= hi), 1.0 / np.maximum(r, 1) ** slope, 0)
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * a).real
    order = n.ravel().argsort().argsort().reshape(N, N)  # (every tone as often as any other)
    return order / (N * N - 1.0)


wash = noise(2, 40, slope=1.7)
brush = noise(3, 90, 5.0, 0.35, 0.8)
fleck = noise(9, 60, slope=0.6)
scratch = noise(6, 120, 0.25, 4.0, 0.5)
b = np.clip(0.75 * fleck + 0.25 * scratch, 0, 1)
b = b.ravel().argsort().argsort().reshape(N, N) / (N * N - 1.0)
Image.fromarray((np.dstack([wash, brush, b]) * 255).round().astype("u1")).save(sys.argv[1])
