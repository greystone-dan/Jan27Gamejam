"""Draws the blood shapes (all our own, from noise): humanlab/human/blood_atlas.png, 4 x 4 tiles.
Red = how thick the blood lies, alpha = where it is. Rows: pools, burst splats, flung streaks (flying
toward +u), wall runs (running toward +v)."""
import os
import numpy as np
from PIL import Image

N = 256
y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1


def noise(scale, rng, ax=None, ay=None):
    ax, ay = (x if ax is None else ax) * scale, (y if ay is None else ay) * scale
    g = rng.random((64, 64))
    ix, iy = np.floor(ax).astype(int), np.floor(ay).astype(int)
    fx, fy = ax - ix, ay - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[iy % 64, ix % 64], g[iy % 64, (ix + 1) % 64]
    c, d = g[(iy + 1) % 64, ix % 64], g[(iy + 1) % 64, (ix + 1) % 64]
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def blob(cx, cy, rx, ry=None):
    """Signed 'inside' field of an ellipse: positive inside, in units of its radius."""
    return 1 - np.hypot((x - cx) / rx, (y - cy) / (ry or rx))


def capsule(ax, ay, bx, by, r0, r1):
    dx, dy = bx - ax, by - ay
    t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
    r = r0 + (r1 - r0) * t
    return 1 - np.hypot(x - ax - dx * t, y - ay - dy * t) / r


def put(field, part, depth=1.0):
    """field holds (coverage field, thickness)."""
    cover, thick = field
    np.maximum(cover, part, out=cover)
    np.maximum(thick, np.clip(part * 1.7, 0, 1) ** 0.6 * depth, out=thick)


def finish(field, rng):
    cover, thick = field
    ragged = (noise(9, rng) - 0.5) * 0.22 + (noise(23, rng) - 0.5) * 0.12
    a = np.clip((cover + ragged * np.clip(1.2 - np.abs(cover) * 2, 0, 1) - 0.02) * 22, 0, 1)
    a *= np.clip((1 - np.maximum(np.abs(x), np.abs(y))) * 30, 0, 1)
    t = np.clip(thick * (0.7 + 0.6 * noise(5, rng)) + (noise(17, rng) - 0.5) * 0.18, 0, 1) * (a > 0)
    return np.dstack([t, t, t, a])


def pool(rng):
    f = [np.full((N, N), -1.0), np.zeros((N, N))]
    put(f, blob(0, 0, 0.55))
    for _ in range(11):
        a, d = rng.random() * 6.283, rng.uniform(0.25, 0.55)
        put(f, blob(np.cos(a) * d, np.sin(a) * d, rng.uniform(0.14, 0.34)), 0.85)
    for _ in range(18):
        a, d = rng.random() * 6.283, rng.uniform(0.72, 0.93)
        put(f, blob(np.cos(a) * d, np.sin(a) * d, rng.uniform(0.012, 0.04)), 0.4)
    return finish(f, rng)


def burst(rng):
    f = [np.full((N, N), -1.0), np.zeros((N, N))]
    put(f, blob(0, 0, 0.36))
    for _ in range(8):
        a, d = rng.random() * 6.283, rng.uniform(0.1, 0.25)
        put(f, blob(np.cos(a) * d, np.sin(a) * d, rng.uniform(0.08, 0.17)))
    for _ in range(34):
        a = rng.random() * 6.283
        far = rng.uniform(0.26, 0.72)
        w = rng.uniform(0.012, 0.055) * (1.2 - far)
        c, s = np.cos(a), np.sin(a)
        put(f, capsule(c * 0.15, s * 0.15, c * far, s * far, w * 1.8, w * 0.35), 0.6)
        if rng.random() < 0.8:
            e = min(far + rng.uniform(0.03, 0.14), 0.94)
            put(f, blob(c * e, s * e, rng.uniform(0.01, 0.038)), 0.55)
    for _ in range(90):
        a, d = rng.random() * 6.283, rng.uniform(0.3, 0.95)
        put(f, blob(np.cos(a) * d, np.sin(a) * d, rng.uniform(0.006, 0.018)), 0.3)
    return finish(f, rng)


def streak(rng):
    f = [np.full((N, N), -1.0), np.zeros((N, N))]
    head = rng.uniform(0.0, 0.3)
    put(f, capsule(-0.88, rng.uniform(-0.05, 0.05), head, 0, 0.02, 0.17))
    put(f, blob(head, 0, 0.2, 0.17))
    for _ in range(26):  # fingers and drops thrown on ahead
        sy = rng.uniform(-0.2, 0.2)
        e = head + rng.uniform(0.1, 0.62)
        ey = sy * rng.uniform(1.2, 2.6)
        if rng.random() < 0.5:
            put(f, capsule(head, sy * 0.7, min(e, 0.9), ey, 0.032, 0.006), 0.6)
        put(f, capsule(min(e, 0.86), ey, min(e + 0.07, 0.93), ey * 1.08, rng.uniform(0.012, 0.03), 0.005), 0.5)
    for _ in range(30):
        put(f, blob(rng.uniform(-0.8, 0.2), rng.uniform(-0.3, 0.3), rng.uniform(0.007, 0.022)), 0.35)
    return finish(f, rng)


def run(rng):
    f = [np.full((N, N), -1.0), np.zeros((N, N))]
    for _ in range(9):
        cx = rng.uniform(-0.75, 0.75)
        length = rng.uniform(0.25, 1.75)
        w = rng.uniform(0.025, 0.07)
        pts = [(cx, -0.92)]
        for k in range(1, 7):
            pts.append((pts[-1][0] + rng.uniform(-0.025, 0.025), -0.92 + min(length, 1.8) * k / 6))
        for (ax, ay), (bx, by) in zip(pts[:-1], pts[1:]):
            put(f, capsule(ax, ay, bx, by, w * 0.75, w * 0.7), 0.7)
        put(f, blob(pts[-1][0], pts[-1][1], w * 1.15, w * 1.6))
    for _ in range(14):
        put(f, blob(rng.uniform(-0.8, 0.8), -0.86 + rng.uniform(-0.04, 0.1), rng.uniform(0.07, 0.17), rng.uniform(0.04, 0.09)))
    return finish(f, rng)


out = np.zeros((N * 4, N * 4, 4))
for row, make in enumerate((pool, burst, streak, run)):
    for col in range(4):
        out[row * N:(row + 1) * N, col * N:(col + 1) * N] = make(np.random.default_rng(row * 10 + col + 3))
path = os.path.join(os.path.dirname(__file__), '../../humanlab/human/blood_atlas.png')
Image.fromarray((out * 255).astype(np.uint8), 'RGBA').save(path, optimize=True)
print(path)
