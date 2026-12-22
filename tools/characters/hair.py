"""Where hair grows: used for the shells (parts.py) and for the picture under them (texture.py)."""
from common import *
from cut import noise3
import look

LINE = ([0, 11, 24, 37, 50, 62, 70, 76, 82, 98, 108, 120, 135, 155, 180], [1.7735, 1.7760, 1.7800, 1.7765, 1.7665, 1.756, 1.738, 1.712, 1.688, 1.682, 1.662, 1.645, 1.630, 1.616, 1.610])


def angle(p):
    """0 in front, 180 behind."""
    return np.degrees(np.abs(np.arctan2(p[:, 0], -(p[:, 1] + 0.035))))


def hairline(p):
    """Height above the hairline, m."""
    wild = 0.0045 * noise3(p, 0.017, 71) + 0.0035 * noise3(p, 0.006, 72)  # nobody's hairline is ruled
    return p[:, 2] - np.interp(angle(p), *LINE) + wild * sstep(95, 50, angle(p))


def full(p):
    """0 at the hairline .. 1 where the hair has its whole length: sudden in front, a slow fade at the sides."""
    f = np.interp(angle(p), [0, 45, 68, 180], [0.020, 0.024, look.HAIR["fade"], look.HAIR["fade"] + 0.012])
    return sstep(0.0, 1.0, hairline(p) / f)


def side(p):
    """0 in front .. 1 at temples, ears and nape, where the fade is."""
    return sstep(48, 72, angle(p))


def fade(p):
    """How dark the scalp is with stubble: 0 bare skin .. 1 full. A clean edge in front, a long fade at the sides."""
    h = hairline(p)
    s = side(p)
    return (1 - s) * sstep(-0.006, 0.015, h) + s * sstep(-0.004, look.HAIR["fade"] * 0.52, h) ** 0.8


def roots(p):
    """Above 0 where hairs stand off the skin at all (the shells)."""
    return hairline(p) - side(p) * look.HAIR["fade"] * 0.46


def beard(p):
    """Inside the beard > 0 (about metres from its edge). Cheek line, jaw, moustache, soul patch, throat."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    cheek = np.interp(x, [0, 0.012, 0.022, 0.030, 0.040, 0.050, 0.060, 0.068, 0.078], [1.6575, 1.6600, 1.6590, 1.655, 1.646, 1.650, 1.664, 1.690, 1.735])
    low = np.interp(y, [-0.15, -0.10, -0.07, -0.045, -0.030, -0.016], [1.577, 1.584, 1.601, 1.620, 1.638, 1.664])  # along the jaw, up to the ear
    a = np.minimum(cheek - z, z - low)
    a = np.minimum(a, (-0.016 - y) * 0.7 + np.clip(1.655 - z, 0, 0.03) * 0.3)  # stops in front of the ear
    a = np.minimum(a, (np.interp(z, [1.60, 1.635, 1.668], [-0.056, -0.038, -0.016]) - y) * 0.8)  # the jaw's corner is its back edge
    a = np.minimum(a, 1.722 - z)
    lip = np.hypot(x / 0.0290, (z - 1.6405) / 0.0125) - 1.0
    a = np.minimum(a, np.where((z > 1.62) & (z < 1.66) & (x < 0.034), lip * 0.012, 1.0))
    return np.where(y < -0.008, a, -1.0)
