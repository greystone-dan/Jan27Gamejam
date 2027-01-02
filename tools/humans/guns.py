"""Guns, modelled along +x (muzzle), +y up, then set into a hand."""
import numpy as np
from mesh import Part, join, tube, lathe, blob, noise, rgb, METAL, LEATHER, CLOTH, RUBBER

W = None
steel = lambda: rgb('47464a')
black = lambda: rgb('26252a')
wood = lambda: rgb('58321c')


def _lathe(x, y, z, prof, col, mat=METAL, n=18):
    return lathe((x, y, z), (1, 0, 0), prof, col, mat, W, n)


def _grip(x, col, mat=RUBBER):
    return tube([(x + 0.012, 0.005, 0), (x - 0.004, -0.04, 0), (x - 0.022, -0.09, 0)], [0.019, 0.018, 0.021], col, mat, W, 12, squash=0.68, up=(1, 0, 0))


def _guard(x):
    return tube([(x + 0.012, -0.015, 0), (x + 0.05, -0.02, 0), (x + 0.056, -0.042, 0), (x + 0.04, -0.055, 0), (x, -0.052, 0)], 0.0045, black(), METAL, W, 8)


def smg():
    p = [_grip(0, black()), _guard(0),
         blob((0.045, 0.028, 0), (0.13, 0.034, 0.026), steel(), METAL, W, 0.28, 24),
         blob((0.02, 0.062, 0), (0.09, 0.008, 0.012), black(), METAL, W, 0.4, 16),
         _lathe(0.17, 0.028, 0, [(0, 0.028), (0.012, 0.028), (0.012, 0.022), (0.12, 0.022), (0.12, 0.026), (0.135, 0.026), (0.135, 0.011), (0.19, 0.011), (0.19, 0.008), (0.16, 0)], black()),
         tube([(0.098, 0.0, 0), (0.102, -0.07, 0), (0.118, -0.14, 0)], [0.019, 0.019, 0.019], steel() * 0.7, METAL, W, 10, squash=0.6, up=(1, 0, 0)),
         blob((0.121, -0.145, 0), (0.028, 0.007, 0.015), black(), METAL, W, 0.4, 12),
         tube([(-0.07, 0.04, 0.018), (-0.21, 0.035, 0.018), (-0.23, -0.04, 0.018), (-0.08, 0.005, 0.018)], 0.006, black(), METAL, W, 8),
         blob((-0.225, -0.002, 0.012), (0.012, 0.055, 0.016), black(), RUBBER, W, 0.5, 14),
         blob((0.15, 0.062, 0), (0.006, 0.014, 0.004), black(), METAL, W, 0.6, 8),
         blob((-0.06, 0.068, 0), (0.012, 0.01, 0.014), black(), METAL, W, 0.6, 10),
         tube([(0.02, 0.03, 0.028), (0.028, 0.03, 0.05)], [0.005, 0.009], steel(), METAL, W, 10)]
    for k in range(5):
        p.append(_lathe(0.19 + k * 0.019, 0.028, 0, [(0, 0.022), (0.002, 0.0245), (0.007, 0.022)], steel()))
    return join(p), 0.36


def sawn_off():
    p = [_guard(0)]
    # a cut-down wooden grip
    p.append(tube([(0.02, 0.02, 0), (-0.015, -0.002, 0), (-0.045, -0.05, 0), (-0.065, -0.095, 0)], [0.026, 0.022, 0.021, 0.028], wood(), LEATHER, W, 14, squash=0.7, up=(1, 0, 0)))
    p.append(blob((0.045, 0.022, 0), (0.055, 0.032, 0.033), steel(), METAL, W, 0.5, 20))
    for z in (0.017, -0.017):
        p.append(_lathe(0.09, 0.035, z, [(0, 0.017), (0.33, 0.016), (0.33, 0.019), (0.345, 0.019), (0.345, 0.012), (0.31, 0)], black()))
        p.append(tube([(-0.005, 0.045, z), (0.012, 0.072, z), (0.028, 0.07, z)], 0.005, black(), METAL, W, 8))
    p.append(tube([(0.11, 0.008, 0), (0.25, 0.008, 0)], [0.022, 0.018], wood() * 0.8, LEATHER, W, 14, squash=1.35))
    for x in (0.14, 0.152, 0.164):
        p.append(_lathe(x, 0.022, 0, [(0, 0.035), (0.004, 0.038), (0.009, 0.035)], rgb('8a7a5a'), CLOTH, 20))
    return join(p), 0.43


def drum_gun():
    p = [_grip(-0.01, wood(), LEATHER), _guard(-0.01),
         blob((0.06, 0.032, 0), (0.15, 0.042, 0.032), steel() * 0.8, METAL, W, 0.3, 24),
         lathe((0.13, -0.05, -0.045), (0, 0, 1), [(0, 0), (0, 0.075), (0.008, 0.086), (0.08, 0.086), (0.09, 0.075), (0.092, 0.03), (0.105, 0.028), (0.105, 0)], black(), METAL, W, 28),
         _lathe(0.2, 0.045, 0, [(0, 0.028), (0.24, 0.026), (0.24, 0.036), (0.3, 0.038), (0.3, 0.022), (0.27, 0)], black()),
         tube([(0.2, 0.002, 0), (0.37, 0.006, 0)], 0.015, steel(), METAL, W, 12),
         tube([(-0.08, 0.035, 0), (-0.17, 0.015, 0), (-0.25, -0.01, 0)], [0.022, 0.018, 0.035], wood(), LEATHER, W, 12, squash=0.7),
         tube([(0.05, 0.07, 0), (0.09, 0.105, 0), (0.17, 0.105, 0), (0.21, 0.068, 0)], 0.008, steel(), METAL, W, 10)]
    for k in range(9):
        a = k / 9 * 2 * np.pi
        p.append(blob((0.13 + np.cos(a) * 0.06, -0.05 + np.sin(a) * 0.06, 0.06), (0.007, 0.007, 0.004), steel(), METAL, W, 1.0, 8))
    for x in (0.25, 0.28, 0.40):
        p.append(_lathe(x, 0.045, 0, [(0, 0.028), (0.006, 0.033), (0.018, 0.028)], rgb('7a5a2c'), CLOTH, 20))
    return join(p), 0.5


def into_hand(body, gun):
    """Right hand, arm held out with the palm down: the muzzle runs along the arm, the top towards the thumb."""
    p, length = gun
    R = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)  # columns: where gun x, y, z end up
    at = body.j('DEF-hand.R') + (-0.078, -0.034, 0.018)
    p.V = p.V @ R.T + at
    rust = np.clip(noise(p.V, 55, 21) * 2.5 - 1.1, 0, 1)[:, None] * (p.M == METAL)[:, None]
    p.C = p.C * (1 - rust) + rgb('4a2412') * rust
    p.W = np.tile(body.only('DEF-hand.R'), (len(p.V), 1))
    return p, at + (-length, 0, 0.032)
