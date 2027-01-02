"""Mesh helpers for the human enemies: a Part is triangles with bone weights, colour and material."""
import numpy as np

SKIN, CLOTH, LEATHER, METAL, FLESH, BONE, RUBBER, HAIR, EYE, GLASS = range(10)


def rgb(h):
    """sRGB hex to linear."""
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return c ** 2.2


class Part:
    def __init__(self, V, F, W, C, M):
        self.V, self.F, self.W, self.C, self.M = V, F, W, C, M

    @staticmethod
    def make(V, F, colour, mat, W):
        V = np.asarray(V, float)
        n = len(V)
        colour = np.asarray(colour, float)
        return Part(V, np.asarray(F, int).reshape(-1, 3),
                    np.tile(W, (n, 1)) if np.ndim(W) == 1 else np.asarray(W, float),
                    np.tile(colour, (n, 1)) if colour.ndim == 1 else colour,
                    np.full(n, mat, float))

    def copy(self):
        return Part(self.V.copy(), self.F.copy(), self.W.copy(), self.C.copy(), self.M.copy())

    def take(self, faces):
        """New part with only these faces."""
        F = self.F[faces]
        used, inv = np.unique(F, return_inverse=True)
        return Part(self.V[used], inv.reshape(-1, 3), self.W[used], self.C[used], self.M[used])


def join(parts):
    parts = [p for p in parts if p is not None and len(p.F)]
    off = np.cumsum([0] + [len(p.V) for p in parts])[:-1]
    return Part(np.vstack([p.V for p in parts]), np.vstack([p.F + o for p, o in zip(parts, off)]),
                np.vstack([p.W for p in parts]), np.vstack([p.C for p in parts]),
                np.concatenate([p.M for p in parts]))


def normals(V, F):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    N = np.zeros_like(V)
    for i in range(3):
        np.add.at(N, F[:, i], fn)
    # weld normals across seams
    _, inv = np.unique(np.round(V, 5), axis=0, return_inverse=True)
    inv = inv.ravel()
    S = np.zeros((inv.max() + 1, 3))
    np.add.at(S, inv, N)
    N = S[inv]
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)


def weld(p):
    _, first, inv = np.unique(np.round(p.V, 5), axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    F = inv[p.F]
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    return Part(p.V[first], F, p.W[first], p.C[first], p.M[first])


def edges_of(F):
    E = np.sort(np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), axis=1)
    return np.unique(E, axis=0, return_inverse=True, return_counts=True)


def boundary_verts(p):
    E, _, n = edges_of(p.F)
    b = np.zeros(len(p.V), bool)
    b[E[n == 1].ravel()] = True
    return b


def neighbour_mean(V, E):
    S = np.zeros_like(V)
    n = np.zeros(len(V))
    for a, b in ((0, 1), (1, 0)):
        np.add.at(S, E[:, a], V[E[:, b]])
        np.add.at(n, E[:, a], 1)
    return S / np.maximum(n, 1)[:, None]


def smooth(p, steps, amount=0.6, keep_edges=True, mask=None):
    E, _, cnt = edges_of(p.F)
    m = np.ones(len(p.V)) if mask is None else mask.astype(float)
    if keep_edges:
        m = m * ~boundary_verts(p)
    for _ in range(steps):
        p.V += (neighbour_mean(p.V, E) - p.V) * (amount * m)[:, None]
    return p


def subdivide(p, shape=True):
    """Splits every triangle into four; with shape, rounds the surface off (Loop)."""
    E, inv, cnt = edges_of(p.F)
    n, nf = len(p.V), len(p.F)
    mid = n + inv.ravel().reshape(3, nf).T  # edges 01, 12, 20
    V = (p.V[E[:, 0]] + p.V[E[:, 1]]) / 2
    old = p.V.copy()
    if shape:
        opp = np.zeros((len(E), 3))
        for i, k in enumerate((2, 0, 1)):
            np.add.at(opp, mid[:, i] - n, p.V[p.F[:, k]])
        inner = cnt == 2
        V[inner] = 0.375 * (p.V[E[inner, 0]] + p.V[E[inner, 1]]) + 0.125 * opp[inner]
        b = boundary_verts(p)
        val = np.zeros(n)
        np.add.at(val, E.ravel(), 1)
        beta = np.where(val > 3, 3 / (8 * np.maximum(val, 1)), 3 / 16)
        move = (neighbour_mean(p.V, E) - p.V) * (beta * val)[:, None]
        old[~b] += move[~b]
    a, b_, c = p.F.T
    ab, bc, ca = mid.T
    F = np.vstack([np.c_[a, ab, ca], np.c_[ab, b_, bc], np.c_[ca, bc, c], np.c_[ab, bc, ca]])
    avg = lambda X: (X[E[:, 0]] + X[E[:, 1]]) / 2
    return Part(np.vstack([old, V]), F, np.vstack([p.W, avg(p.W)]), np.vstack([p.C, avg(p.C)]),
                np.concatenate([p.M, np.minimum(p.M[E[:, 0]], p.M[E[:, 1]])]))


def clip(p, sd):
    """Keeps where sd < 0, cutting triangles cleanly along sd = 0."""
    if not len(p.F):
        return p
    V, W, C, M = list(p.V), list(p.W), list(p.C), list(p.M)
    cache, F = {}, []

    def cut(i, j):
        k = (min(i, j), max(i, j))
        if k not in cache:
            a, b = k
            t = sd[a] / (sd[a] - sd[b])
            cache[k] = len(V)
            V.append(p.V[a] + (p.V[b] - p.V[a]) * t)
            W.append(p.W[a] + (p.W[b] - p.W[a]) * t)
            C.append(p.C[a] + (p.C[b] - p.C[a]) * t)
            M.append(p.M[a])
        return cache[k]

    inside = sd < 0
    n_in = inside[p.F].sum(1)
    for f in p.F[(n_in > 0) & (n_in < 3)]:
        poly = []
        for a, b in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
            if inside[a]:
                poly.append(a)
            if inside[a] != inside[b]:
                poly.append(cut(a, b))
        F += [[poly[0], poly[i], poly[i + 1]] for i in range(1, len(poly) - 1)]
    F = np.vstack([p.F[n_in == 3], np.array(F, int).reshape(-1, 3)])
    q = Part(np.array(V), F, np.array(W), np.array(C), np.array(M))
    return q.take(np.arange(len(F))) if len(F) else q.take(np.arange(0))


# ---- noise ----
_P = np.random.RandomState(7).rand(64, 64, 64)


def noise(V, scale=1.0, seed=0):
    """Smooth value noise in -1..1."""
    X = np.asarray(V) * scale + seed * 17.31
    i = np.floor(X).astype(int)
    f = X - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + w * _P[(i[:, 0] + dx) % 64, (i[:, 1] + dy) % 64, (i[:, 2] + dz) % 64]
    return out * 2 - 1


# ---- shapes ----
def frame(axis, up=(0, 1, 0)):
    a = np.asarray(axis, float)
    a = a / np.linalg.norm(a)
    u = np.asarray(up, float)
    u = u - a * (u @ a)
    if np.linalg.norm(u) < 1e-6:
        u = np.array((0, 0, 1.0)) - a * a[2]
    u /= np.linalg.norm(u)
    return a, u, np.cross(a, u)


def grid(rows, colour, mat, W, closed=True):
    """Surface through rows of points (each row a loop)."""
    rows = np.asarray(rows, float)
    n, m = rows.shape[:2]
    F = []
    for i in range(n - 1):
        for j in range(m if closed else m - 1):
            a, b = i * m + j, i * m + (j + 1) % m
            F += [[a, b, b + m], [a, b + m, a + m]]
    return Part.make(rows.reshape(-1, 3), F, colour, mat, W)


def tube(path, radii, colour, mat, W, sides=10, ends=True, up=(0, 1, 0), squash=1.0):
    path = np.asarray(path, float)
    radii = np.broadcast_to(radii, len(path))
    rows = []
    for i, p in enumerate(path):
        t = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        _, u, v = frame(t, up)
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        rows.append(p + radii[i] * (np.outer(np.cos(a), u) + np.outer(np.sin(a), v) * squash))
    if ends:
        rows = [np.tile(path[0], (sides, 1))] + rows + [np.tile(path[-1], (sides, 1))]
    return grid(rows, colour, mat, W)


def lathe(origin, axis, profile, colour, mat, W, sides=20, up=(0, 1, 0), squash=1.0):
    """profile: (distance along axis, radius) pairs."""
    a, u, v = frame(axis, up)
    t = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    ring = np.outer(np.cos(t), u) + np.outer(np.sin(t), v) * squash
    return grid([np.asarray(origin) + a * d + ring * r for d, r in profile], colour, mat, W)


def blob(centre, size, colour, mat, W, e=1.0, n=16, axes=None):
    """Superellipsoid: e=1 an egg, smaller e a pillow with soft corners."""
    A = np.eye(3) if axes is None else np.asarray(axes, float)
    pw = lambda x: np.sign(x) * np.abs(x) ** e
    rows = []
    for th in np.linspace(-np.pi / 2, np.pi / 2, n // 2 + 3):
        ph = np.linspace(-np.pi, np.pi, n, endpoint=False)
        loc = np.stack([pw(np.cos(th)) * pw(np.cos(ph)), np.full(n, pw(np.sin(th))), -pw(np.cos(th)) * pw(np.sin(ph))], 1)
        rows.append(np.asarray(centre) + (loc * size) @ A)
    return grid(rows, colour, mat, W)
