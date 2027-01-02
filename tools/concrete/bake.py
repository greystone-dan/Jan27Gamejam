# Bakes our own concrete textures, tileable, from nothing but noise. Run from anywhere:
#   python3 tools/concrete/bake.py
# mask:   R broad tone, G pores and stones (0.5 is plain), B cracks, A water stains (runs down V)
# normal: fine relief, pits and the edges of cracks
import os
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(1207)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "concrete")

def noise(cells_x, cells_y=None):
    """Value noise that wraps round at the edges."""
    cells_y = cells_y or cells_x
    g = rng.random((cells_y, cells_x))
    y = np.arange(N) * cells_y / N
    x = np.arange(N) * cells_x / N
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = y - y0, x - x0
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    y1, x1 = (y0 + 1) % cells_y, (x0 + 1) % cells_x
    top = g[y0][:, x0] * (1 - fx) + g[y0][:, x1] * fx
    low = g[y1][:, x0] * (1 - fx) + g[y1][:, x1] * fx
    return top * (1 - fy[:, None]) + low * fy[:, None]

def fbm(cells, octaves=5, gain=0.55):
    total, amp, s = 0.0, 1.0, 0.0
    for o in range(octaves):
        total = total + noise(cells << o) * amp
        s += amp
        amp *= gain
    return total / s

def warp(a, by):
    dx = ((fbm(8) - 0.5) * by).astype(int)
    dy = ((fbm(8) - 0.5) * by).astype(int)
    y, x = np.mgrid[0:N, 0:N]
    return a[(y + dy) % N, (x + dx) % N]

def spots(count, rmin, rmax):
    """Soft round dots scattered over the tile, 0..1."""
    a = np.zeros((N, N))
    for _ in range(count):
        r = rmin + (rmax - rmin) * rng.random() ** 2.5
        cy, cx = rng.random(2) * N
        k = int(r + 2)
        yy, xx = np.mgrid[-k:k + 1, -k:k + 1]
        d = np.hypot(yy + int(cy) - cy, xx + int(cx) - cx)
        v = np.clip((r - d) / max(r * 0.5, 0.8) + 0.3, 0, 1)
        ix, iy = (xx + int(cx)) % N, (yy + int(cy)) % N
        a[iy, ix] = np.maximum(a[iy, ix], v)
    return a

def cracks(count):
    """Wandering hairline cracks with side branches, thicker in the middle."""
    a = np.zeros((N, N))
    def walk(p, angle, length, width):
        for i in range(int(length)):
            angle += (rng.random() - 0.5) * 0.7
            p = p + np.array([np.sin(angle), np.cos(angle)])
            w = width * (1 - i / length) ** 0.5
            y, x = int(p[0]) % N, int(p[1]) % N
            a[y, x] = max(a[y, x], min(1.0, w))
            if w > 1.0:
                a[(y + 1) % N, x] = max(a[(y + 1) % N, x], w - 1.0)
                a[y, (x + 1) % N] = max(a[y, (x + 1) % N], w - 1.0)
            if rng.random() < 0.012 and width > 0.6:
                walk(p, angle + rng.choice([-1, 1]) * (0.6 + rng.random()), length * 0.35, width * 0.6)
    for _ in range(count):
        walk(rng.random(2) * N, rng.random() * np.pi * 2, 90 + rng.random() * 220, 0.8 + rng.random() * 0.8)
    return a

def stretch(a, lo=2.0, hi=98.0):
    l, h = np.percentile(a, [lo, hi])
    return np.clip((a - l) / (h - l), 0, 1)

tone = stretch(warp(fbm(4, 6), 60) * 0.75 + warp(fbm(12, 4), 20) * 0.25)
pores = spots(900, 0.7, 3.2)
stones = spots(700, 1.0, 4.0)
shade = rng.random((N, N))
grain = fbm(128, 2) - 0.5
aggregate = np.clip(0.5 + grain * 0.5 + stones * (noise(64) - 0.5) * 0.9 - pores * 0.55 + (shade - 0.5) * 0.12, 0, 1)
crack = cracks(9)
# Water runs: narrow across, long down, starting and stopping.
runs = noise(48, 3) * 0.65 + noise(128, 5) * 0.35
runs = np.clip((warp(runs, 6) - 0.52) * 3.2, 0, 1) * stretch(fbm(4, 3))

def save(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name), optimize=True)

save("concrete_mask.png", np.dstack([tone, aggregate, crack, runs]))

height = fbm(16, 4) * 2.2 + fbm(64, 3) * 0.9 + grain * 0.5 - pores * 1.6 - crack * 1.8 + stones * 0.25
dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.9
dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.9
n = np.dstack([-dx, dy, np.ones_like(dx)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
save("concrete_normal.png", n * 0.5 + 0.5)
print("baked", OUT)
