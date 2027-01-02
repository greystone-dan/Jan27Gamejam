"""Clothes, armour and kit, grown from the body surface so they follow it and bend with it."""
import numpy as np
from mesh import (Part, join, normals, weld, clip, smooth, subdivide, noise, tube, lathe, blob, grid, frame, rgb,
                  boundary_verts, SKIN, CLOTH, LEATHER, METAL, RUBBER, HAIR, GLASS)


class Dresser:
    def __init__(self, body, surface):
        self.lite = False
        self.b = body
        self.s = surface          # the bare body Part
        self.N = normals(surface.V, surface.F)
        self.parts = []
        self.covered = []         # signed distance functions: skin deep inside these is dropped

    # ---- helpers ----
    def weights_at(self, V):
        V = np.atleast_2d(V)
        idx = np.concatenate([((V[i:i + 400, None] - self.s.V[None]) ** 2).sum(-1).argmin(1)
                              for i in range(0, len(V), 400)])
        return self.s.W[idx]

    def add(self, p):
        self.parts.append(p)
        return p

    def rigid(self, p, at=None):
        """A hard piece: every vertex moves with the body at one point."""
        p.W = np.tile(self.weights_at(p.V.mean(0) if at is None else at)[0], (len(p.V), 1))
        return self.add(p)

    def soft(self, p):
        p.W = self.weights_at(p.V)
        return self.add(p)

    def shell(self, sdf, thick, colour, mat, loose=6, folds=0.0, rim=True, sub=True, cover=True, keep=None, hem=0.0):
        """A garment: the body inside sdf < 0, pushed out, relaxed so the anatomy is lost, creased."""
        p = self.s.copy()
        p.N = None
        V0, N = self.s.V, self.N
        t = thick(V0) if callable(thick) else np.full(len(V0), thick)
        p.V = V0 + N * t[:, None]
        sd = sdf(V0)
        near = sd < 0.05
        faces = near[p.F].any(1)
        used = np.unique(p.F[faces])
        idx = used
        p = p.take(faces)
        orig, n0, t0 = V0[idx], N[idx], t[idx]
        smooth(p, loose, 0.55, keep_edges=True)
        out = ((p.V - orig) * n0).sum(1)
        p.V += n0 * np.maximum(t0 * 0.75 - out, 0)[:, None]
        p.C = np.tile(rgb(colour), (len(p.V), 1))
        p.M[:] = mat
        p.W = self.s.W[idx].copy()
        p = clip(p, sdf(p.V))
        if sub and not self.lite:
            p = subdivide(p, shape=False)
            smooth(p, 1, 0.4)
        if folds:
            self.crease(p, folds)
        if keep is not None:
            p = clip(p, keep(p.V))
        # wear: faded, stained and grimy
        p.C = p.C * (1 + 0.22 * noise(p.V, 14, 3) + 0.14 * noise(p.V, 55, 4))[:, None]
        grime = np.clip(noise(p.V, 6.5, 9) * 2.2 - 0.35, 0, 1)[:, None]
        p.C = p.C * (1 - grime * 0.45) + rgb('1a140e') * grime * 0.45
        if hem:
            self.hem(p, hem)
        if rim:
            p = join([p, self.rim(p, 0.010)])
        if cover:
            self.covered.append(sdf)
        return self.add(p)

    def crease(self, p, amount):
        N = normals(p.V, p.F)
        V = p.V
        arm = np.clip((np.abs(V[:, 0]) - 0.2) / 0.06, 0, 1) * (V[:, 1] > 1.25)
        along = np.where(arm > 0.5, np.abs(V[:, 0]), V[:, 1])
        joints = [(1.12, 0.10), (0.56, 0.12), (0.16, 0.08), (0.90, 0.07)]
        near = sum(np.exp(-((V[:, 1] - y) / s) ** 2) for y, s in joints) * (arm < 0.5)
        near = near + arm * (np.exp(-((np.abs(V[:, 0]) - 0.46) / 0.09) ** 2) + np.exp(-((np.abs(V[:, 0]) - 0.22) / 0.06) ** 2))
        warp = noise(V, 13, 1) * 2.6 + noise(V, 31, 2) * 0.9
        wave = np.abs(np.sin(along * 120 + warp * 2.0 + V[:, 2] * 34)) * 2 - 1.2
        d = amount * (wave * (0.25 + np.clip(near, 0, 1)) + 0.7 * noise(V, 17, 5))
        d[boundary_verts(p)] *= 0.3
        p.V = V + N * d[:, None]
        p.C = p.C * np.clip(1 + d / amount * 0.14, 0.72, 1.16)[:, None]

    def rim(self, p, depth):
        """The turned-in edge that gives cloth a thickness."""
        E = np.sort(np.vstack([p.F[:, [0, 1]], p.F[:, [1, 2]], p.F[:, [2, 0]]]), 1)
        u, n = np.unique(E, axis=0, return_counts=True)
        u = u[n == 1]
        N = normals(p.V, p.F)
        used = np.unique(u)
        m = np.zeros(len(p.V), int)
        m[used] = np.arange(len(used))
        k = len(used)
        V = np.vstack([p.V[used] + N[used] * 0.002, p.V[used] - N[used] * depth])
        F = []
        for a, b in u:
            F += [[m[a], m[b], m[b] + k], [m[a], m[b] + k, m[a] + k]]
        C = np.vstack([p.C[used] * 0.8, p.C[used] * 0.35])
        return Part(V, np.array(F), np.vstack([p.W[used]] * 2), C, np.concatenate([p.M[used]] * 2))

    def ring(self, y, out=0.012, n=40, limit=0.24, band=0.03, points=None):
        """Points round the trunk at height y, just outside whatever is there."""
        V = self.points() if points is None else points
        sel = V[(np.abs(V[:, 1] - y) < band) & (np.abs(V[:, 0]) < limit)]
        c = (sel.min(0) + sel.max(0)) / 2
        c[1] = y
        d = sel - c
        ang = np.arctan2(d[:, 0], d[:, 2])
        t = np.linspace(-np.pi, np.pi, n, endpoint=False)
        r = np.array([np.hypot(d[:, 0], d[:, 2])[np.abs(np.angle(np.exp(1j * (ang - a)))) < 0.22].max(initial=0) for a in t])
        r = np.where(r == 0, r.max() * 0.8, r)
        for _ in range(3):
            r = np.maximum(r, (np.roll(r, 1) + r + np.roll(r, -1)) / 3)
        return c + np.stack([np.sin(t) * (r + out), np.zeros(n), np.cos(t) * (r + out)], 1)

    def points(self):
        return np.vstack([self.s.V] + [p.V for p in self.parts])

    def front(self, x, y, out=0.0, back=False, r=0.035):
        """The surface point at (x, y) on the front (or back) of everything worn so far."""
        V = self.points()
        sel = V[((V[:, 0] - x) ** 2 + (V[:, 1] - y) ** 2 < r * r)]
        z = sel[:, 2].min() - out if back else sel[:, 2].max() + out
        return np.array((x, y, z))

    def belt(self, y, colour, h=0.028, out=0.008, mat=LEATHER, limit=0.24, buckle=True):
        a = self.ring(y - h, out, limit=limit)
        m = self.ring(y, out + 0.007, limit=limit)
        c = self.ring(y + h, out, limit=limit)
        self.soft(grid([a, m, c], rgb(colour), mat, self.b.only('DEF-hips')))
        if buckle:
            z = m[:, 2].max()
            self.rigid(blob((0, y, z + 0.006), (0.032, 0.024, 0.008), rgb('6a5c40'), METAL, self.b.only('DEF-hips'), 0.3, 12))

    def strap(self, path, colour='2a2016', width=0.018, mat=LEATHER):
        path = np.asarray(path)
        fine = []
        for a, b in zip(path[:-1], path[1:]):
            fine += [a + (b - a) * t for t in np.linspace(0, 1, 6, endpoint=False)]
        fine.append(path[-1])
        # flat webbing: wide across the chest, thin away from it
        self.soft(tube(fine, width, rgb(colour), mat, self.b.only('DEF-hips'), 8, up=(0, 0, 1), squash=1.0 / 3.5))

    def pouch(self, centre, size, colour, mat=CLOTH, flap=True):
        c = np.asarray(centre)
        self.rigid(blob(c, size, rgb(colour), mat, self.b.only('DEF-hips'), 0.45, 14))
        if flap:
            f = c + (0, size[1] * 0.62, size[2] * 0.25 * np.sign(c[2] + 1e-6))
            self.rigid(blob(f, (size[0] * 1.07, size[1] * 0.42, size[2] * 0.95), rgb(colour) * 0.75, mat,
                            self.b.only('DEF-hips'), 0.4, 14), at=c)
            self.rigid(blob(f + (0, -size[1] * 0.2, size[2] * 0.95 * np.sign(c[2] + 1e-6)), (0.007, 0.007, 0.004),
                            rgb('8a7a58'), METAL, self.b.only('DEF-hips'), 1.0, 8), at=c)

    # ---- layers that hang ----
    def skirt(self, y_top, y_bottom, colour, mat=CLOTH, start=0.5, stop=None, flare=0.07, ragged=0.05, seed=5, out=0.022, cols=90):
        """Coat tails or a wrap: a sheet hung round the hips from angle `start` to `stop` (0 is straight
        ahead, in radians), flaring and torn at the bottom, following the thighs lower down."""
        stop = 2 * np.pi - start if stop is None else stop
        top = self.ring(y_top, out, n=73)
        c = top.mean(0)
        d = top - c
        ang = np.arctan2(d[:, 0], d[:, 2]) % (2 * np.pi)
        order = np.argsort(ang)
        a = np.linspace(start, stop, cols)
        r = np.interp(a, ang[order], np.hypot(d[:, 0], d[:, 2])[order], period=2 * np.pi)
        edge = y_bottom + ragged * noise(np.c_[a, a * 3, a * 7], 2.3, seed) + ragged * 0.7 * noise(np.c_[a * 9, a, a], 1.7, seed + 1)
        rows = []
        pts = self.points()
        pts = pts[(pts[:, 1] > y_bottom - 0.08) & (pts[:, 1] < y_top) & (np.abs(pts[:, 0]) < 0.34)]
        pa = np.arctan2(pts[:, 0] - c[0], pts[:, 2] - c[2]) % (2 * np.pi)
        pr = np.hypot(pts[:, 0] - c[0], pts[:, 2] - c[2])
        last = r
        for k, t in enumerate(np.linspace(0, 1, 26)):
            y = y_top + (edge - y_top) * t
            band = np.abs(pts[:, 1] - (y_top + (y_bottom - y_top) * t)) < 0.03
            under = np.array([pr[band & (np.abs(np.angle(np.exp(1j * (pa - x)))) < 0.25)].max(initial=0) for x in a])
            want = np.maximum(r + flare * t, under + out)
            want = np.maximum(want, last)
            for _ in range(4):
                want[1:-1] = np.maximum(want[1:-1], (want[:-2] + want[2:]) / 2)
            last = want - 0.004
            fold = 0.017 * t * np.sin(a * 17 + 2.5 * noise(np.c_[a, a, a], 3, seed + 2)) + 0.006 * t * np.sin(a * 41)
            rows.append(np.stack([c[0] + np.sin(a) * (want + fold), y, c[2] + np.cos(a) * (want + fold)], 1))
        g = grid(rows, rgb(colour), mat, self.b.only('DEF-hips'), closed=False)
        t = np.clip((y_top - g.V[:, 1]) / (y_top - y_bottom), 0, 1)
        left = np.clip(0.5 + g.V[:, 0] / 0.16, 0, 1)[:, None]
        legs = left * self.b.only('DEF-thigh.L') + (1 - left) * self.b.only('DEF-thigh.R')
        follow = (t ** 0.8 * 0.85)[:, None]
        g.W = (1 - follow) * self.b.only('DEF-hips') + follow * legs
        mud = np.clip((t - 0.55) * 2.2 + noise(g.V, 12, seed + 3), 0, 1)[:, None]
        g.C = g.C * (1 + 0.25 * noise(g.V, 16, seed + 4))[:, None]
        g.C = g.C * (1 - mud * 0.6) + rgb('2a2014') * mud * 0.6
        return self.add(g)

    def scarf(self, colour, y, fat=0.03, seed=11):
        """A thick cloth wound round the neck."""
        for k, (dy, w, o) in enumerate(((0.005, fat * 1.25, 0.012), (-0.03, fat, 0.032))):
            ring = self.ring(y + dy, o, n=48, limit=0.12, band=0.025)
            ring[:, 1] += 0.012 * noise(ring, 24, seed + k) - 0.03 * np.clip(np.cos(np.linspace(-np.pi, np.pi, 48, endpoint=False)), 0, 1)
            p = tube(np.vstack([ring, ring[:2]]), w, rgb(colour) * (1 - 0.12 * k), CLOTH, self.b.only('DEF-neck'), 10, ends=False, squash=0.55)
            p.V += 0.009 * noise(p.V, 38, seed + 5)[:, None]
            self.soft(p)

    def collar(self, colour, y, h=0.075):
        """A stiff collar turned up round the back of the neck."""
        ring = self.ring(y, 0.02, n=96, limit=0.13)
        lo = np.roll(ring, 48, axis=0)[13:84]
        mid = ring.mean(0)
        edge = np.sin(np.linspace(0.12, np.pi - 0.12, len(lo))) ** 0.5
        rows = [lo + (lo - mid) * (0.22 * t * t, 0, 0.22 * t * t) + np.outer(edge * h * t, (0, 1, 0)) for t in np.linspace(0, 1, 9)]
        p = grid(rows, rgb(colour), CLOTH, self.b.only('DEF-neck'), closed=False)
        p.V += 0.004 * noise(p.V, 35, 21)[:, None]
        self.soft(p)

    def cargo(self, side, y, colour, size=(0.024, 0.075, 0.06)):
        """A bellows pocket on the side of a thigh."""
        bone = self.b.only('DEF-thigh.L' if side > 0 else 'DEF-thigh.R')
        ring = self.leg_ring(side, y, 0.0)
        at = ring[np.argmax(ring[:, 0] * side)]
        self.rigid(blob(at, size, rgb(colour), CLOTH, bone, 0.35, 16), at=at)
        self.rigid(blob(at + (side * 0.016, size[1] * 0.75, 0), (0.014, size[1] * 0.34, size[2] * 1.06), rgb(colour) * 0.6, CLOTH, bone, 0.35, 14), at=at)
        for z in (-0.5, 0.5):
            self.rigid(blob(at + (side * 0.032, size[1] * 0.62, z * size[2]), (0.006, 0.006, 0.006), rgb('7a6a48'), METAL, bone, 1.0, 8), at=at)

    # ---- garments ----
    def leg_ring(self, side, y, out=0.006, n=28):
        V = self.points()
        mine = V[(V[:, 0] * side > 0.005) & (np.abs(V[:, 0]) < 0.3)]
        dy = np.abs(mine[:, 1] - y)
        sel = mine[dy < max(0.022, np.sort(dy)[24])]
        c = (sel.min(0) + sel.max(0)) / 2
        d = sel - c
        ang = np.arctan2(d[:, 0], d[:, 2])
        t = np.linspace(-np.pi, np.pi, n)
        rad = np.hypot(d[:, 0], d[:, 2])
        r = np.array([rad[np.abs(np.angle(np.exp(1j * (ang - a)))) < 0.3].max(initial=0) for a in t])
        r = np.where(r == 0, np.median(r[r > 0]), r)
        for _ in range(3):
            r = np.maximum(r, (np.roll(r, 1) + r + np.roll(r, -1)) / 3)
        return np.stack([c[0] + np.sin(t) * (r + out), np.full(n, y), c[2] + np.cos(t) * (r + out)], 1)

    def band(self, side, y, h, colour, out=0.006, mat=LEATHER, buckle=True):
        """A flat strap right round one leg."""
        rows = [self.leg_ring(side, y - h, out - 0.004), self.leg_ring(side, y - h * 0.7, out + 0.003),
                self.leg_ring(side, y + h * 0.7, out + 0.003), self.leg_ring(side, y + h, out - 0.004)]
        self.soft(grid(rows, rgb(colour), mat, self.b.only('DEF-hips'), closed=False))
        if buckle:
            ring = rows[1]
            at = ring[int(len(ring) * (0.5 + side * 0.17))]
            self.rigid(blob((at[0], y, at[2] + 0.002), (0.011, h * 1.25, 0.006), rgb('7a6a48'), METAL, self.b.only('DEF-hips'), 0.35, 10))

    def boots(self, colour='2a1f16', top=0.30, strap='4a3420', laces='6a5a3a'):
        sd = lambda V: np.maximum(V[:, 1] - top, 0.075 - V[:, 1])
        self.shell(sd, 0.015, colour, LEATHER, loose=10, rim=False, folds=0.003, cover=False)
        self.covered.append(lambda V: V[:, 1] - top)
        V = self.s.V
        for side in (1, -1):
            foot = V[(V[:, 1] < 0.12) & (V[:, 0] * side > 0.005) & (np.abs(V[:, 0]) < 0.3)]
            z0, z1 = foot[:, 2].min() - 0.014, foot[:, 2].max() + 0.020
            zs = z0 + (z1 - z0) * (1 - np.cos(np.linspace(0, np.pi, 30))) / 2
            lo, hi, top_ = [], [], []
            for z in zs:
                sel = foot[np.abs(foot[:, 2] - z) < 0.028]
                if not len(sel):
                    sel = foot[np.argsort(np.abs(foot[:, 2] - z))[:12]]
                lo.append(sel[:, 0].min())
                hi.append(sel[:, 0].max())
                top_.append(sel[:, 1].max())
            smoothen = lambda a: np.convolve(np.pad(np.array(a), 3, 'edge'), np.ones(7) / 7, 'valid')
            lo, hi, top_ = smoothen(lo), smoothen(hi), smoothen(top_)
            u = (zs - z0) / (z1 - z0)
            end = np.clip(np.minimum(u / 0.10, (1 - u) / 0.14), 0, 1)
            end = np.sqrt(1 - (1 - end) ** 2) * 0.9 + 0.1
            cx = (lo + hi) / 2
            hw = (hi - lo) / 2 + 0.013
            hh = np.maximum(top_ + 0.012, 0.062)
            hh = np.where(u > 0.72, np.maximum(hh, 0.072), hh)
            upper, sole = [], []
            ph = np.linspace(0, 2 * np.pi, 28, endpoint=False)
            cs, sn = np.cos(ph), np.sin(ph)
            pw = lambda a, e: np.sign(a) * np.abs(a) ** e
            for i, z in enumerate(zs):
                h = (hh[i] - 0.03) * (0.35 + 0.65 * end[i])
                y = 0.03 + np.where(sn > 0, pw(sn, 0.75) * h, sn * 0.006)
                upper.append(np.stack([cx[i] + pw(cs, 0.75) * hw[i] * end[i], y, np.full(28, z)], 1))
                lift = 0.012 * np.clip((u[i] - 0.78) / 0.22, 0, 1)
                y = 0.019 + pw(sn, 0.35) * 0.017 + lift
                sole.append(np.stack([cx[i] + pw(cs, 0.55) * (hw[i] + 0.007) * end[i], y, np.full(28, z)], 1))
            up = grid(upper, rgb(colour), LEATHER, self.b.only('DEF-hips'))
            up.C = up.C * (1 + 0.3 * noise(up.V, 40, 13))[:, None]
            toe = (up.V[:, 2] > z0 + (z1 - z0) * 0.78)
            up.C[toe] = up.C[toe] * 0.6
            self.soft(up)
            so = grid(sole, rgb('0e0c0a'), RUBBER, self.b.only('DEF-hips'))
            tread = (so.V[:, 1] < 0.012) & (np.sin(so.V[:, 2] * 260) > 0.2)
            so.V[tread, 1] += 0.004
            self.soft(so)
            # laces up the front
            leg = self.points()
            ys = np.linspace(0.085, top - 0.035, 8)
            pts = []
            for k, y in enumerate(ys):
                mine = leg[(leg[:, 0] * side > 0.005) & (np.abs(leg[:, 0]) < 0.3)]
                dy = np.abs(mine[:, 1] - y)
                sel = mine[dy < max(0.014, np.sort(dy)[12])]
                c = (sel[:, 0].min() + sel[:, 0].max()) / 2
                near = sel[np.abs(sel[:, 0] - c) < 0.02]
                pts.append((c, y, near[:, 2].max() + 0.002))
            for a, c in zip(pts[:-1], pts[1:]):
                for d in (1, -1):
                    self.soft(tube([(a[0] - d * 0.022, a[1], a[2] - 0.004), ((a[0] + c[0]) / 2, (a[1] + c[1]) / 2, max(a[2], c[2]) + 0.004),
                                    (c[0] + d * 0.022, c[1], c[2] - 0.004)], 0.0032, rgb(laces), CLOTH, self.b.only('DEF-hips'), 6))
            self.band(side, top - 0.012, 0.014, strap, out=0.008)
            self.band(side, 0.125, 0.010, strap, out=0.007, buckle=False)

    def hem(self, p, radius=0.0045, shade=0.75):
        """A rolled, stitched edge along a garment's openings, which also hides the ragged cut."""
        E = np.sort(np.vstack([p.F[:, [0, 1]], p.F[:, [1, 2]], p.F[:, [2, 0]]]), 1)
        u, n = np.unique(E, axis=0, return_counts=True)
        adj = {}
        for a, b in u[n == 1]:
            adj.setdefault(a, []).append(b)
            adj.setdefault(b, []).append(a)
        seen = set()
        for start in list(adj):
            if start in seen:
                continue
            loop, cur = [], start
            while cur is not None:
                seen.add(cur)
                loop.append(cur)
                cur = next((x for x in adj[cur] if x not in seen), None)
            if len(loop) < 8:
                continue
            P = p.V[loop]
            closed = start in adj[loop[-1]]
            if closed:
                P = np.vstack([P, P[:1]])
            d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
            if d[-1] < 0.08:
                continue
            t = np.linspace(0, d[-1], max(int(d[-1] / 0.014), 8))
            Q = np.stack([np.interp(t, d, P[:, k]) for k in range(3)], 1)
            for _ in range(2):
                Q[1:-1] = (Q[:-2] + 2 * Q[1:-1] + Q[2:]) / 4
            col = p.C[loop].mean(0) * shade
            self.soft(tube(Q, radius, col, p.M[loop[0]], self.b.only('DEF-hips'), 6, ends=False))

    def gloves(self, colour='201a14', fingers=True, wrist=0.68):
        x = self.b.j('DEF-f_index.01.L')[0] + (0.2 if fingers else 0.012)
        sd = lambda V: np.maximum(wrist - np.abs(V[:, 0]), np.abs(V[:, 0]) - x)
        self.shell(sd, 0.0035, colour, LEATHER, loose=1, sub=False, rim=False)

    def pads(self, colour='34322c', knee=True, elbow=True):
        for side, sx in (('L', 1), ('R', -1)):
            if knee:
                j = self.b.j('DEF-shin.' + side)
                y = j[1] + 0.012
                z = self.front(j[0], y, 0.0, r=0.03)[2]
                only = self.b.only('DEF-shin.' + side)
                self.band(sx, y + 0.05, 0.009, '1c1812', buckle=False)
                self.band(sx, y - 0.055, 0.009, '1c1812', buckle=False)
                for dy, sz in ((0.0, (0.046, 0.046, 0.022)), (0.046, (0.038, 0.020, 0.018)), (-0.048, (0.034, 0.022, 0.017))):
                    at = (j[0], y + dy, z + 0.006 - abs(dy) * 0.12)
                    self.rigid(blob(at, sz, rgb(colour), METAL, only, 0.75, 20), at=(j[0], j[1] - 0.05, j[2]))
                self.rigid(blob((j[0], y, z + 0.028), (0.008, 0.008, 0.006), rgb('7a6a48'), METAL, only, 1.0, 10), at=(j[0], j[1] - 0.05, j[2]))
            if elbow:
                j = self.b.j('DEF-forearm.' + side)
                self.rigid(blob((j[0], j[1], j[2] - 0.044), (0.05, 0.038, 0.022), rgb(colour), RUBBER,
                                self.b.only('DEF-forearm.' + side), 0.7, 16), at=j)

    # ---- heads ----
    def eyes_at(self):
        a, b = (self.b.group(g).V.mean(0) for g in ('helper-l-eye', 'helper-r-eye'))
        return a, b, (a + b) / 2

    def respirator(self, colour='23241f'):
        l, r, mid = self.eyes_at()
        top = mid[1] - 0.028
        sd = lambda V: np.maximum.reduce([V[:, 1] - top + (np.abs(V[:, 0]) * 0.25), mid[1] - 0.135 - V[:, 1],
                                          mid[2] - 0.065 - V[:, 2]])
        self.shell(sd, 0.014, colour, RUBBER, loose=5, rim=False, hem=0.0055)
        mouth = self.front(0, mid[1] - 0.075, 0.0, r=0.03)
        self.rigid(lathe(mouth - (0, 0, 0.012), (0, -0.25, 1), [(0, 0.028), (0.03, 0.027), (0.042, 0.018), (0.042, 0)],
                         rgb('33332c'), RUBBER, self.b.only('DEF-head'), 16), at=mouth)
        for s in (1, -1):
            at = self.front(s * 0.044, mid[1] - 0.085, 0.0, r=0.025) - (0, 0, 0.015)
            ax = (s * 0.75, -0.3, 0.6)
            self.rigid(lathe(at, ax, [(0, 0.02), (0.02, 0.034), (0.046, 0.035), (0.05, 0.028), (0.05, 0.012), (0.056, 0.012), (0.056, 0)],
                             rgb('4a4636'), METAL, self.b.only('DEF-head'), 18), at=at)
        for s in (1, -1):
            self.strap([(s * 0.058, mid[1] - 0.06, mid[2] - 0.03), (s * 0.088, mid[1] - 0.005, mid[2] - 0.09),
                        (s * 0.06, mid[1] + 0.01, mid[2] - 0.175), (0, mid[1] + 0.015, mid[2] - 0.195)], '15130f', 0.009)

    def goggles(self, lens='7a1c10', up=False):
        l, r, mid = self.eyes_at()
        dy, dz = (0.062, 0.02) if up else (0.0, 0.028)
        for e in (l, r):
            at = e + (np.sign(e[0]) * 0.004, dy, dz)
            self.rigid(lathe(at - (0, 0, 0.02), (0, 0, 1), [(0, 0.03), (0.022, 0.027), (0.028, 0.022), (0.022, 0.019), (0.02, 0.019)],
                             rgb('3a352a'), METAL, self.b.only('DEF-head'), 20), at=at)
            self.rigid(lathe(at, (0, 0, 1), [(0.002, 0.02), (0.006, 0.012), (0.007, 0)], rgb(lens), GLASS,
                             self.b.only('DEF-head'), 20), at=at)
        t = np.linspace(-1, 1, 24) * 2.9
        self.soft(tube(np.stack([np.sin(t) * 0.086, np.full(24, mid[1] + dy), mid[2] - 0.075 + np.cos(t) * (0.09 + dz)], 1)[np.abs(t) > 0.6],
                       0.009, rgb('1a1610'), LEATHER, self.b.only('DEF-head'), 8, squash=0.5))

    def helmet(self, colour='3b3e31'):
        l, r, mid = self.eyes_at()
        brim = lambda V: np.maximum(mid[1] + 0.03 - V[:, 1] - 0.5 * np.clip(mid[2] - 0.05 - V[:, 2], 0, 0.12),
                                    1.55 - V[:, 1])
        p = self.shell(brim, 0.024, colour, METAL, loose=12, rim=True)
        chips = np.clip(noise(p.V, 60, 8) * 3 - 1.6, 0, 1)[:, None]
        p.C = p.C * (1 - chips) + rgb('8a8270') * chips
        for s in (1, -1):
            self.strap([(s * 0.089, mid[1] + 0.025, mid[2] - 0.085), (s * 0.075, mid[1] - 0.075, mid[2] - 0.06),
                        (s * 0.03, mid[1] - 0.128, mid[2] - 0.005), (0, mid[1] - 0.132, mid[2] + 0.005)], '1c1812', 0.007)

    def hood(self, colour):
        l, r, mid = self.eyes_at()
        face = lambda V: 1.0 - np.sqrt((V[:, 0] / 0.085) ** 2 + ((V[:, 1] - mid[1] + 0.03) / 0.13) ** 2 + (np.clip(mid[2] - 0.02 - V[:, 2], 0, 9) / 0.05) ** 2)
        sd = lambda V: np.maximum.reduce([1.50 - V[:, 1], face(V) * 0.1, np.abs(V[:, 0]) - 0.16])
        self.shell(sd, lambda V: 0.022 + 0.035 * np.clip((mid[2] - 0.08 - V[:, 2]) / 0.1, 0, 1), colour, CLOTH, loose=9, folds=0.004, rim=False, hem=0.009)

    def balaclava(self, colour='1b1c1b'):
        l, r, mid = self.eyes_at()
        slot = lambda V: np.where((V[:, 2] > mid[2] - 0.05), 1.0 - np.sqrt((V[:, 0] / 0.068) ** 2 + ((V[:, 1] - mid[1]) / 0.024) ** 2), -1)
        sd = lambda V: np.maximum.reduce([1.49 - V[:, 1], slot(V) * 0.05, np.abs(V[:, 0]) - 0.14])
        self.shell(sd, 0.007, colour, CLOTH, loose=2, rim=False, folds=0.0018, hem=0.004)

    def gas_mask(self, colour='15161a', lens='ff2a10'):
        """A full-face rubber mask with two big round lenses, a snout filter and straps."""
        l, r, mid = self.eyes_at()
        sd = lambda V: np.maximum.reduce([np.sqrt((V[:, 0] / 0.092) ** 2 + ((V[:, 1] - mid[1] + 0.045) / 0.125) ** 2) - 1.0,
                                          (mid[2] - 0.08 - V[:, 2]) * 20]) * 0.05
        self.shell(sd, 0.016, colour, RUBBER, loose=8, rim=False, hem=0.007, cover=False)
        only = self.b.only('DEF-head')
        for e in (l, r):
            at = self.front(e[0] * 1.15, e[1], 0.004, r=0.02)
            ax = (np.sign(e[0]) * 0.3, 0.02, 1)
            self.rigid(lathe(at - (0, 0, 0.012), ax, [(0, 0.031), (0.016, 0.031), (0.021, 0.025), (0.014, 0.021)], rgb('3a3a40'), METAL, only, 24), at=at)
            self.rigid(lathe(at - (0, 0, 0.01), ax, [(0.012, 0.022), (0.018, 0.013), (0.02, 0)], rgb(lens), GLASS, only, 24), at=at)
        mouth = self.front(0, mid[1] - 0.09, 0.0, r=0.03)
        ax = (0, -0.35, 1)
        self.rigid(lathe(mouth - (0, 0, 0.012), ax, [(0, 0.03), (0.026, 0.028), (0.03, 0.038), (0.066, 0.039), (0.072, 0.032), (0.066, 0.02), (0.066, 0)],
                         rgb('26272a'), METAL, only, 22), at=mouth)
        for k in (0.037, 0.047, 0.057):
            self.rigid(lathe(mouth - (0, 0, 0.012), ax, [(k - 0.003, 0.039), (k, 0.0425), (k + 0.003, 0.039)], rgb('0c0c0e'), RUBBER, only, 22), at=mouth)
        for s in (1, -1):
            for dy in (0.035, -0.07):
                self.strap([(s * 0.075, mid[1] + dy, mid[2] - 0.015), (s * 0.097, mid[1] + dy * 0.6, mid[2] - 0.09),
                            (s * 0.065, mid[1] + dy * 0.5, mid[2] - 0.18), (0, mid[1] + 0.01, mid[2] - 0.205)], '0e0d0b', 0.009)

    def face_plate(self, colour='34343a', paint='ee1a08'):
        """A hard black ballistic mask: a ridged shield, narrow eye slits, three red claw marks."""
        l, r, mid = self.eyes_at()
        head = self.b.only('DEF-head')
        top, bottom = mid[1] + 0.052, mid[1] - 0.128
        def at(a, y, lift=0.0):
            t = (y - bottom) / (top - bottom)
            w = np.interp(t, [0, 0.16, 0.5, 0.75, 1.0], [0.036, 0.062, 0.084, 0.092, 0.08])
            ridge = 0.016 * max(1 - abs(a) / 0.55, 0)
            bulge = 0.012 * np.exp(-((y - mid[1] - 0.022) / 0.012) ** 2)      # brow
            z = mid[2] - 0.062 + np.cos(a) * (0.108 + 0.012 * np.sin(np.pi * min(t * 1.1, 1.0))) + ridge + bulge
            return (np.sin(a) * w / np.sin(1.2), y, z + lift)
        p = grid([[at(a, y) for a in np.linspace(-1.2, 1.2, 121)] for y in np.linspace(bottom, top, 110)],
                 rgb(colour), METAL, head, closed=False)
        x, y = p.V[:, 0], p.V[:, 1] - mid[1]
        scuff = np.clip(noise(p.V, 70, 9) * 2.4 - 0.5, 0, 1)[:, None]
        p.C = p.C * (1 - scuff) + rgb('6a6660') * scuff
        wob = 0.003 * noise(p.V, 90, 5)
        for off, half, hi, lo in ((0.018, 0.0045, 0.046, -0.066), (0.038, 0.0068, 0.05, -0.1), (0.060, 0.0045, 0.036, -0.082)):
            taper = half * np.clip(np.minimum(hi - y, y - lo) / 0.03, 0, 1)
            p.C[np.abs(x - off - y * 0.22 + wob) < taper] = rgb(paint)
        slit = ((np.abs(x) - abs(l[0])) / 0.024) ** 2 + ((y - 0.002 - (np.abs(x) - abs(l[0])) * 0.22) / 0.0068) ** 2
        p.C[slit < 1.0] = rgb('010101')
        holes = (y < -0.064) & (y > -0.098) & (np.abs(x) < 0.026) & (((x * 170) % 1.0) < 0.42)
        p.C[holes] = rgb('020202')
        self.rigid(p, at=mid)
        edge = [at(a, top) for a in np.linspace(-1.2, 1.2, 24)] + [at(1.2, y) for y in np.linspace(top, bottom, 24)]
        edge += [at(a, bottom) for a in np.linspace(1.2, -1.2, 24)] + [at(-1.2, y) for y in np.linspace(bottom, top, 24)]
        self.rigid(tube(edge, 0.0035, rgb('17171a'), METAL, head, 8), at=mid)
        for s in (1, -1):
            for yy in (top - 0.012, bottom + 0.03):
                self.rigid(blob(at(s * 1.05, yy, 0.002), (0.0055, 0.0055, 0.004), rgb('8c867a'), METAL, head, 1.0, 8), at=mid)
            for dy in (0.02, -0.075):
                self.strap([(s * 0.082, mid[1] + dy, mid[2] - 0.022), (s * 0.095, mid[1] + dy * 0.6, mid[2] - 0.095),
                            (s * 0.062, mid[1] + dy * 0.5, mid[2] - 0.18), (0, mid[1] + 0.0, mid[2] - 0.2)], '0e0d0b', 0.008)

    def weld_mask(self):
        l, r, mid = self.eyes_at()
        y = np.linspace(mid[1] - 0.15, mid[1] + 0.085, 60)
        rows = []
        for yy in y:
            u = (yy - mid[1] + 0.03) / 0.12
            w = 0.105 * np.sqrt(max(1 - 0.35 * u * u, 0.2))
            a = np.linspace(-1.25, 1.25, 91)
            z = mid[2] - 0.07 + np.cos(a) * (0.125 - 0.018 * u * u)
            rows.append(np.stack([np.sin(a) * w, np.full(91, yy), z], 1))
        p = grid(rows, rgb('4a433a'), METAL, self.b.only('DEF-head'), closed=False)
        stain = np.clip(noise(p.V, 45, 6) * 2 - 0.2, 0, 1)[:, None]
        p.C = p.C * (1 - stain) + rgb('4a2614') * stain
        # a crude grin daubed on in white
        ang = np.arctan2(p.V[:, 0], p.V[:, 2] - (mid[2] - 0.07))
        v = p.V[:, 1] - mid[1] + 0.084 - 0.028 * ang ** 2
        tooth = np.abs(((ang * 7.5) % 1.0) - 0.5) * 2
        paint = (np.abs(v) < 0.027 * (1 - tooth * 0.85)) | ((np.abs(np.abs(v) - 0.029) < 0.0035))
        paint &= (np.abs(ang) < 0.68) & (noise(p.V, 130, 14) > -0.62)
        p.C[paint] = rgb('b9ac92')
        self.rigid(p, at=mid)
        slot = lambda u, v: (np.sin(u) * 0.104, mid[1] + v, mid[2] - 0.07 + np.cos(u) * 0.128)
        self.rigid(grid([[slot(a, v) for a in np.linspace(-0.55, 0.55, 12)] for v in (-0.018, 0.018)], rgb('050505'), GLASS,
                        self.b.only('DEF-head'), closed=False), at=mid)
        for v in (-0.021, 0.021):
            self.rigid(tube([slot(a, v) for a in np.linspace(-0.6, 0.6, 14)], 0.005, rgb('2c2822'), METAL,
                            self.b.only('DEF-head'), 8), at=mid)
        for a in (-1.15, -0.4, 0.4, 1.15):
            for v in (-0.12, 0.068):
                self.rigid(blob(np.array(slot(a, v)) * (1, 1, 1) + (0, 0, -0.004), (0.006, 0.006, 0.005), rgb('8c7a5a'), METAL,
                                self.b.only('DEF-head'), 1.0, 8), at=mid)
        for s in (1, -1):
            self.rigid(lathe((s * 0.097, mid[1] + 0.03, mid[2] - 0.055), (s, 0, 0), [(0, 0.022), (0.016, 0.02), (0.022, 0.008), (0.022, 0)],
                             rgb('2c2822'), METAL, self.b.only('DEF-head'), 14), at=mid)
        t = np.linspace(-np.pi, np.pi, 30)
        self.rigid(tube(np.stack([np.sin(t) * 0.09, np.full(30, mid[1] + 0.035), mid[2] - 0.085 + np.cos(t) * 0.105], 1),
                        0.009, rgb('15120e'), LEATHER, self.b.only('DEF-head'), 8), at=mid)

    def hair(self, colour='171009', crest=0.0, cap=True, count=900, length=0.014, seed=3):
        """Cropped hair, or a crest down the middle, as many little strands."""
        l, r, mid = self.eyes_at()
        rs = np.random.RandomState(seed)
        V, N = self.s.V, self.N
        scalp = (V[:, 1] > mid[1] + 0.052) | ((V[:, 1] > mid[1] - 0.01) & (V[:, 2] < mid[2] - 0.085))
        scalp &= (V[:, 1] > 1.5) & (np.abs(V[:, 0]) < 0.14)
        F = self.s.F[scalp[self.s.F].all(1)]
        if cap:
            sd = lambda X: np.maximum(np.minimum(mid[1] + 0.052 - X[:, 1], np.maximum(mid[1] - 0.01 - X[:, 1], X[:, 2] - mid[2] + 0.085)), 1.52 - X[:, 1])
            p = self.shell(sd, 0.0025, colour, HAIR, loose=1, rim=False, cover=False)
            p.C = p.C * (1 + 0.5 * noise(p.V, 300))[:, None]
        if crest:
            F = F[(np.abs(V[F][:, :, 0]) < 0.028).all(1)]
            count, length = 420, crest
        area = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1)
        strands = []
        for f in F[rs.choice(len(F), count // (3 if self.lite else 1), p=area / area.sum())]:
            w = rs.dirichlet((1, 1, 1))
            base = w @ V[f]
            n = w @ N[f]
            d = n + rs.randn(3) * 0.35 + (0, -0.15 if not crest else 0.5, -0.45)
            d /= np.linalg.norm(d)
            ln = length * rs.uniform(0.6, 1.3)
            strands.append(tube([base, base + d * ln * 0.55, base + d * ln + (0, -ln * 0.15, -ln * 0.25)],
                                [0.0028, 0.0018, 0.0002], rgb(colour) * rs.uniform(0.7, 1.9), HAIR,
                                self.b.only('DEF-head'), 4, ends=False))
        self.add(join(strands))

    def beard(self, colour='1c120c', count=700, length=0.028):
        l, r, mid = self.eyes_at()
        rs = np.random.RandomState(5)
        V, N = self.s.V, self.N
        sel = (V[:, 1] < mid[1] - 0.055) & (V[:, 1] > mid[1] - 0.14) & (V[:, 2] > mid[2] - 0.075) & (np.abs(V[:, 0]) < 0.08)
        sel &= ~((np.abs(V[:, 1] - (mid[1] - 0.074)) < 0.012) & (np.abs(V[:, 0]) < 0.03))
        F = self.s.F[sel[self.s.F].all(1)]
        area = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1)
        strands = []
        for f in F[rs.choice(len(F), count // (3 if self.lite else 1), p=area / area.sum())]:
            w = rs.dirichlet((1, 1, 1))
            base, n = w @ V[f], w @ N[f]
            d = n * 0.5 + rs.randn(3) * 0.3 + (0, -1, 0.1)
            d /= np.linalg.norm(d)
            ln = length * rs.uniform(0.4, 1.4)
            strands.append(tube([base, base + d * ln * 0.5 + n * 0.004, base + d * ln], [0.0022, 0.0015, 0.0002],
                                rgb(colour) * rs.uniform(0.7, 1.7), HAIR, self.b.only('DEF-head'), 4, ends=False))
        self.add(join(strands))

    def blood(self, spots=7, seed=1):
        """Dried splashes already on them."""
        rs = np.random.RandomState(seed)
        all_parts = self.parts + [self.s]
        pts = self.points()
        pts = pts[(pts[:, 1] > 0.5) & (np.abs(pts[:, 0]) < 0.25) & (pts[:, 2] > 0)]
        centres = pts[rs.choice(len(pts), spots)]
        for p in all_parts:
            for c in centres:
                d = np.linalg.norm((p.V - c) * (1, 0.6, 1), axis=1) + noise(p.V, 34, 11) * 0.05 + noise(p.V, 110, 12) * 0.022
                m = np.clip((0.062 - d) / 0.02, 0, 1)[:, None] * 0.92
                p.C = p.C * (1 - m) + rgb('330604') * m
