"""Where the body comes apart, and what shows when it does."""
import numpy as np
from mesh import Part, join, weld, clip, subdivide, noise, tube, blob, grid, frame, rgb, smooth, FLESH, BONE, SKIN, CLOTH, HAIR, EYE

# name: (segment left behind, segment that comes off)
CUTS = {'waist': ('pelvis', 'torso'), 'neck': ('torso', 'head')}
for s in 'LR':
    CUTS['shoulder_' + s] = ('torso', 'upperarm_' + s)
    CUTS['elbow_' + s] = ('upperarm_' + s, 'forearm_' + s)
    CUTS['thigh_' + s] = ('pelvis', 'thigh_' + s)
    CUTS['knee_' + s] = ('thigh_' + s, 'shin_' + s)


def planes(body):
    """For each cut: a point, the direction out to the piece that comes off, and which vertices it may touch."""
    j = body.j
    out = {}
    hips, neck, head = j('DEF-hips'), j('DEF-neck'), j('DEF-head')
    out['waist'] = (np.array((0, hips[1] + 0.135, 0.0)), np.array((0.06, 1.0, 0.0)), lambda V: np.ones(len(V), bool))
    out['neck'] = ((neck + head) / 2 + (0, 0.004, 0), np.array((0.0, 1.0, -0.16)),
                   lambda V: (V[:, 1] > neck[1] - 0.04) & (np.abs(V[:, 0]) < 0.17))
    for s, x in (('L', 1), ('R', -1)):
        sh, el, hand = j('DEF-upper_arm.' + s), j('DEF-forearm.' + s), j('DEF-hand.' + s)
        arm = lambda V, x=x, sh=sh: (V[:, 0] * x > abs(sh[0]) - 0.02) & (V[:, 1] > sh[1] - 0.17)
        out['shoulder_' + s] = (sh + (el - sh) * 0.34, np.array((x, -0.08, 0.05)), arm)
        out['elbow_' + s] = (el + (hand - el) * 0.16, np.array((x, 0.1, -0.06)), arm)
        th, kn, ft = j('DEF-thigh.' + s), j('DEF-shin.' + s), j('DEF-foot.' + s)
        leg = lambda V, x=x, th=th: (V[:, 0] * x > 0.0) & (V[:, 1] < th[1] - 0.10) & (np.abs(V[:, 0]) < 0.32)
        out['thigh_' + s] = (th + (kn - th) * 0.42, np.array((x * 0.06, -1.0, 0.04)), leg)
        out['knee_' + s] = (kn + (ft - kn) * 0.14, np.array((-x * 0.08, -1.0, -0.1)), leg)
    return {k: (p, n / np.linalg.norm(n), r) for k, (p, n, r) in out.items()}


def distance(V, plane, ragged=1.0):
    p, n, region = plane
    d = (V - p) @ n + ragged * (0.017 * noise(V, 34, 31) + 0.009 * noise(V, 95, 32))
    return np.where(region(V), d, -1.0)


ORDER = ['neck', 'elbow_L', 'elbow_R', 'shoulder_L', 'shoulder_R', 'knee_L', 'knee_R', 'thigh_L', 'thigh_R', 'waist']


def split(part, cuts):
    """Cuts one piece of the model into the body's segments."""
    out = {}
    rest = part
    for name in ORDER:
        if not len(rest.F):
            break
        sd = distance(rest.V, cuts[name])
        seg = CUTS[name][1]
        if name == 'waist':
            out['torso'] = clip(rest, -sd)
            rest = clip(rest, sd)
        else:
            out[seg] = clip(rest, -sd)
            rest = clip(rest, sd)
    out['pelvis'] = rest
    return out


def loop_of(surface, plane, n=36):
    """The outline of the body where the cut goes through it."""
    sd = distance(surface.V, plane)
    q = clip(surface, sd)
    new = q.V[len(surface.V) if False else 0:]
    new = q.V[np.abs(distance(q.V, plane)) < 0.004]
    p, axis, _ = plane
    new = new[np.linalg.norm(new - p, axis=1) < 0.3]
    c = (new.min(0) + new.max(0)) / 2
    c = c - axis * ((c - p) @ axis)
    a, u, v = frame(axis, (0, 0, 1) if abs(axis[2]) < 0.9 else (0, 1, 0))
    d = new - c
    ang = np.arctan2(d @ v, d @ u)
    t = np.linspace(-np.pi, np.pi, n, endpoint=False)
    r = np.zeros(n)
    off = np.zeros((n, 3))
    rad = np.hypot(d @ u, d @ v)
    for i, a0 in enumerate(t):
        m = np.abs(np.angle(np.exp(1j * (ang - a0)))) < np.pi / n * 1.6
        if m.any():
            k = np.where(m)[0][rad[m].argmax()]
            r[i] = rad[k]
            off[i] = axis * (d[k] @ axis)
    good = r > 0
    r[~good] = r[good].mean()
    return c, axis, u, v, t, r, off


def cap(surface, plane, side, kind, weights_at, seed=0):
    """The raw end: torn skin, fat, ragged muscle, snapped bone and what hangs out. side +1 stays, -1 comes off."""
    rs = np.random.RandomState(seed)
    c, axis, u, v, t, r, off = loop_of(surface, plane)
    n = len(t)
    out = axis * side
    ring = [(1.02, 0.000, '8a3a30', 0.0), (0.93, 0.004, 'a8403a', 0.002), (0.86, 0.010, 'b08a3a', 0.007), (0.80, 0.005, '8c6a2c', 0.006),
            (0.76, 0.004, '4a0604', 0.004), (0.62, 0.016, '8a100c', 0.016), (0.46, 0.006, '5a0a08', 0.02), (0.30, 0.018, '96160f', 0.018),
            (0.14, 0.002, '3a0302', 0.012), (0.01, 0.006, '200101', 0.0)]
    rows, cols = [], []
    for k, depth, col, rough in ring:
        pts = c + np.outer(np.cos(t) * r * k, u) + np.outer(np.sin(t) * r * k, v) + off * k
        pts = pts + out * depth
        pts = pts + np.outer(noise(pts, 90, seed + 1) * rough + noise(pts, 40, seed + 2) * rough * 0.8, out)
        rows.append(pts)
        shade = 1 + 0.55 * noise(pts, 130, seed + 3) + 0.25 * noise(pts, 45, seed + 4)
        cols.append(rgb(col) * shade[:, None])
    face = grid(rows, rgb('600000'), FLESH, np.zeros(1))
    face.C = np.vstack(cols)
    face.M[:n * 2] = SKIN
    parts = [face]
    mean_r = r.mean()

    def bone(at, radius, length, s):
        a = at - out * 0.03
        pts = [a, at + out * length * 0.4, at + out * length * 0.75, at + out * length]
        p = tube(pts, [radius, radius * 0.9, radius, radius * 1.08], rgb('c4b28a'), BONE, np.zeros(1), 14, ends=False)
        tip = p.V[-14:]
        tip += np.outer(np.random.RandomState(s).uniform(-0.4, 1.3, 14) ** 3 * radius * 0.8, out)
        red = np.clip(noise(p.V, 85, s) * 2.4 - 0.5, 0, 1)[:, None]
        p.C = p.C * (1 - red) + rgb('5a0805') * red
        marrow = grid([tip.copy(), at + out * length * 0.55 + (tip - tip.mean(0)) * 0.55, np.tile(at + out * length * 0.5, (14, 1))],
                      rgb('501008'), FLESH, np.zeros(1))
        marrow.C[:14] = rgb('d8c9a0')
        return [p, marrow]

    def strand(a, direction, length, width, col, kink=0.35, s=0, mat=FLESH):
        d = direction / np.linalg.norm(direction)
        pts = [a]
        g = np.random.RandomState(s)
        for i in range(6):
            d = d + g.randn(3) * kink + (0, -0.45, 0)
            d /= np.linalg.norm(d)
            pts.append(pts[-1] + d * length / 6)
        return tube(pts, np.linspace(width, width * 0.25, 7), rgb(col), mat, np.zeros(1), 7, squash=0.5)

    if kind in ('neck', 'waist'):
        back = c + (0, 0, -mean_r * 0.5)
        parts += bone(back, mean_r * 0.17, 0.05 if side > 0 else 0.03, seed + 5)
        for i in range(3):  # windpipe and vessels
            at = c + u * rs.uniform(-0.3, 0.3) * mean_r + v * rs.uniform(-0.3, 0.3) * mean_r
            parts.append(tube([at - out * 0.02, at + out * 0.03], [0.009, 0.008], rgb('b88a70'), FLESH, np.zeros(1), 10, ends=False))
    elif kind != 'jaw':
        parts += bone(c + rs.randn(3) * 0.006, mean_r * 0.24, rs.uniform(0.035, 0.075) if side > 0 else rs.uniform(0.012, 0.03), seed + 5)
        if 'elbow' in kind or 'knee' in kind:
            parts += bone(c + u * mean_r * 0.35, mean_r * 0.11, rs.uniform(0.01, 0.035), seed + 6)
    for i in range(7 if kind == 'jaw' else 16):
        k = rs.randint(n)
        a = c + (u * np.cos(t[k]) + v * np.sin(t[k])) * r[k] * rs.uniform(0.6, 0.98) + off[k]
        col = ['70100c', '4a0604', '9a2a20', '8a3a30', 'a87a38'][rs.randint(5)]
        parts.append(strand(a, out + rs.randn(3) * 0.3, rs.uniform(0.04, 0.13), rs.uniform(0.006, 0.017), col, 0.35, seed * 50 + i))
    if kind == 'waist':
        # the gut: loops that spill from whichever half is open
        for g in range(4 if side < 0 else 2):
            p = c + u * rs.uniform(-0.5, 0.5) * mean_r + v * rs.uniform(-0.4, 0.4) * mean_r
            d = out + rs.randn(3) * 0.4
            pts = [p - out * 0.02]
            for i in range(26 if side < 0 else 11):
                fall = (0, -0.5, 0.18) if side < 0 else (0, -0.22, 0.3)
                d = d + rs.randn(3) * 0.75 + fall
                d /= np.linalg.norm(d)
                q = pts[-1] + d * 0.026
                if side < 0:
                    q[[0, 2]] = c[[0, 2]] + np.clip(q[[0, 2]] - c[[0, 2]], -mean_r * 0.8, mean_r * 0.8)
                pts.append(q)
            pts = np.array(pts)
            for _ in range(2):
                pts[1:-1] = (pts[:-2] + pts[1:-1] * 2 + pts[2:]) / 4
            rad = 0.017 + 0.0025 * np.sin(np.arange(len(pts)) * 2.4)
            gut = tube(pts, rad, rgb(['8a3a3c', '9c5248', '6e2428'][g % 3]), FLESH, np.zeros(1), 10)
            blot = np.clip(noise(gut.V, 45, g) * 2, 0, 1)[:, None]
            gut.C = gut.C * (1 - blot * 0.7) + rgb('3a0406') * blot * 0.7
            parts.append(gut)
    p = join_any(parts)
    # the whole wound moves with the skin round it
    ws = weights_at(c + (u * np.cos(t)[:, None] + v * np.sin(t)[:, None]) * r[:, None])
    ang = np.arctan2((p.V - c) @ v, (p.V - c) @ u)
    k = np.round((ang + np.pi) / (2 * np.pi) * n).astype(int) % n
    p.W = 0.5 * ws[k] + 0.5 * ws.mean(0)
    return p


def join_any(parts):
    for p in parts:
        p.W = np.zeros((len(p.V), 1))
    return join(parts)


def head_pieces(body, head_parts, surface, weights_at):
    """The head burst: three chunks of skull that fly and the jaw that stays on them, brains inside."""
    head = body.j('DEF-head')
    l, r, mid = (lambda a, b: (a, b, (a + b) / 2))(*[body.group(g).V.mean(0) for g in ('helper-l-eye', 'helper-r-eye')])
    centre = np.array((0, mid[1] + 0.012, mid[2] - 0.075))
    nz = lambda V: 0.014 * noise(V, 45, 51) + 0.007 * noise(V, 120, 52)
    jaw = lambda V: V[:, 1] - (mid[1] - 0.082 + 0.25 * np.clip(mid[2] - 0.08 - V[:, 2], 0, 1)) + nz(V)
    left = lambda V: V[:, 0] - 0.006 + nz(V) + (V[:, 1] - centre[1]) * 0.18
    back = lambda V: V[:, 2] - centre[2] + 0.015 + nz(V) - (V[:, 1] - centre[1]) * 0.4
    pieces = {
        'gib_jaw': [jaw],
        'gib_back': [lambda V: -jaw(V), back],
        'gib_left': [lambda V: -jaw(V), lambda V: -back(V), lambda V: -left(V)],
        'gib_right': [lambda V: -jaw(V), lambda V: -back(V), left],
    }
    whole = join(head_parts)
    # the inside of the skull: the skin again, pulled in and painted raw
    inner = surface.copy()
    inner = inner.take((inner.V[inner.F][:, :, 1] > head[1] - 0.03).all(1) & (np.abs(inner.V[inner.F][:, :, 0]) < 0.13).all(1))
    d = inner.V - centre
    inner.V = centre + d * 0.86
    inner.C = rgb('6a0b0a') * (1 + 0.6 * noise(inner.V, 60, 53))[:, None]
    bone = np.clip(noise(inner.V, 28, 54) * 3 - 0.6, 0, 1)[:, None]
    inner.C = inner.C * (1 - bone) + rgb('b8a47c') * bone * 0.9
    inner.M[:] = FLESH
    brain = blob(centre + (0, 0.022, 0), (0.062, 0.052, 0.08), rgb('a0605e'), FLESH, np.zeros(1), 1.0, 48)
    d = brain.V - (centre + (0, 0.022, 0))
    folds = np.abs(noise(brain.V, 75, 55)) + 0.5 * np.abs(noise(brain.V, 150, 56))
    brain.V = brain.V + d / np.linalg.norm(d, axis=1, keepdims=True) * (folds * 0.012 - 0.006)[:, None] * (1 - np.exp(-(d[:, 0] / 0.008) ** 2))[:, None]
    brain.C = brain.C * np.clip(0.35 + folds * 1.6, 0, 1.25)[:, None]
    brain.W = np.tile(body.only('DEF-head'), (len(brain.V), 1))
    inner.W = np.tile(body.only('DEF-head'), (len(inner.V), 1))
    everything = join([whole, inner, brain])
    out = {}
    for name, tests in pieces.items():
        p = everything
        for f in tests:
            if len(p.F):
                p = clip(p, f(p.V))
        if name == 'gib_jaw':  # the raw floor of the mouth, left on the neck; mask and kit are blown off
            p = p.take(np.isin(p.M[p.F[:, 0]], (SKIN, CLOTH, HAIR, EYE, FLESH, BONE)))
            plane = (np.array((0, mid[1] - 0.084, centre[2] + 0.01)), np.array((0, 1.0, 0)),
                     lambda V: (V[:, 1] > head[1] - 0.06) & (np.abs(V[:, 0]) < 0.13))
            p = join([p, cap(surface, plane, 1, 'jaw', weights_at, seed=77)])
        out[name] = p
    return out
