"""The MakeHuman base body (CC0, from the MPFB2 repository), shaped, rigged and posed to the
skeleton of the Universal Animation Library so its 46 animations play on these enemies."""
import gzip, json, os, struct, subprocess
import numpy as np
from PIL import Image
from mesh import Part, SKIN, EYE, rgb, noise, subdivide, weld

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
CACHE = os.environ.get('MPFB_DIR') or os.path.expanduser('~/.cache/mpfb2')
DATA = os.path.join(CACHE, 'src', 'mpfb', 'data')
UAL = os.path.join(ROOT, 'assets/animations/universal_animation_library/AnimationLibrary_Godot_Standard.glb')


def fetch():
    if not os.path.exists(DATA):
        subprocess.run(['git', 'clone', '--depth', '1', '-q', 'https://github.com/makehumancommunity/mpfb2.git', CACHE], check=True)


def read_obj():
    V, UV, faces, group = [], [], [], ''
    for line in open(os.path.join(DATA, '3dobjs/base.obj')):
        s = line.split()
        if not s:
            continue
        if s[0] == 'v':
            V.append([float(x) for x in s[1:4]])
        elif s[0] == 'vt':
            UV.append([float(x) for x in s[1:3]])
        elif s[0] == 'g':
            group = s[1]
        elif s[0] == 'f':
            faces.append((group, [tuple(int(x) - 1 for x in c.split('/')[:2]) for c in s[1:]]))
    return np.array(V), np.array(UV), faces


def target(name):
    out = []
    with gzip.open(os.path.join(DATA, 'targets', name + '.target.gz'), 'rt') as f:
        for line in f:
            s = line.split()
            if len(s) == 4 and not line.startswith('#'):
                out.append([float(x) for x in s])
    a = np.array(out).reshape(-1, 4)
    return a[:, 0].astype(int), a[:, 1:]


def quat_m(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def align(a, b):
    """Shortest rotation taking direction a to direction b."""
    a = a / np.linalg.norm(a)
    b = b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


class Skeleton:
    """The animation library's skeleton (bone names, rest rotations), with our own joint places."""

    def __init__(self):
        d = open(UAL, 'rb').read()
        j = json.loads(d[20:20 + struct.unpack('<I', d[12:16])[0]])
        N = j['nodes']
        self.names, self.parent, self.R, self.P, self.local_q = [], [], [], [], []

        def walk(i, parent, R, P):
            n = N[i]
            if n['name'] == 'Mannequin':
                return
            q = n.get('rotation', [0, 0, 0, 1])
            W = R @ quat_m(q)
            p = P + R @ np.array(n.get('translation', [0, 0, 0]))
            k = len(self.names)
            self.names.append(n['name'])
            self.parent.append(parent)
            self.R.append(W)
            self.P.append(p)
            self.local_q.append(q)
            for c in n.get('children', []):
                walk(c, k, W, p)

        rig = next(i for i, n in enumerate(N) if n['name'] == 'Rig')
        walk(next(c for c in N[rig]['children'] if N[c]['name'] == 'root'), -1, np.eye(3), np.zeros(3))
        self.P = np.array(self.P)
        self.ual_hips = self.P[self.names.index('DEF-hips')][1]

    def i(self, name):
        return self.names.index(name)


def ual_name(b):
    side = ''
    if b.endswith(('_l', '_r')):
        b, side = b[:-2], '.' + b[-1].upper()
    base = {'Root': 'root', 'pelvis': 'DEF-hips', 'spine_01': 'DEF-spine.001', 'spine_02': 'DEF-spine.002',
            'spine_03': 'DEF-spine.003', 'neck_01': 'DEF-neck', 'head': 'DEF-head', 'clavicle': 'DEF-shoulder',
            'upperarm': 'DEF-upper_arm', 'lowerarm': 'DEF-forearm', 'hand': 'DEF-hand', 'thigh': 'DEF-thigh',
            'calf': 'DEF-shin', 'foot': 'DEF-foot', 'ball': 'DEF-toe'}
    if b in base:
        return base[b] + side
    finger, k = b.rsplit('_', 1)
    return 'DEF-' + ('thumb' if finger == 'thumb' else 'f_' + finger) + '.' + k + side


class Body:
    """A shaped body in the skeleton's rest pose (arms out), in metres, feet on the floor."""

    def __init__(self, targets, height):
        fetch()
        skel = self.skel = Skeleton()
        V0, UV, faces = read_obj()
        V = V0.copy()
        for name, amount in targets:
            idx, d = target(name)
            V[idx] += d * amount
        body_ids = np.unique([c[0] for g, f in faces if g == 'body' for c in f])
        ground = V[body_ids, 1].min()
        scale = height / (V[body_ids, 1].max() - ground)
        V = (V - [0, ground, 0]) * scale
        groups = {}
        for g, f in faces:
            groups.setdefault(g, set()).update(c[0] for c in f)
        cube = lambda n: V[sorted(groups[n])].mean(0)

        rig = json.load(open(os.path.join(DATA, 'rigs/standard/rig.game_engine.json')))
        rig = rig.get('bones', rig)
        weights = json.load(open(os.path.join(DATA, 'rigs/standard/weights.game_engine.json')))['weights']

        def end(b, which):
            d = rig[b][which]
            if d['strategy'] == 'CUBE':
                return cube(d['cube_name'])
            if d['strategy'] == 'MEAN':
                return V[d['vertex_indices']].mean(0)
            if d['strategy'] == 'VERTEX':
                return V[d['vertex_index']]
            return np.array(d['default_position'])[[0, 2, 1]] * [1, 1, -1]

        bones = list(rig)
        W = np.zeros((len(V), len(skel.names)))
        for b in bones:
            if b != 'Root':
                for i, w in weights.get(b, []):
                    W[i, skel.i(ual_name(b))] = w
        head = {b: end(b, 'head') for b in bones if b != 'Root'}
        tail = {b: end(b, 'tail') for b in bones if b != 'Root'}

        # pose the shaped body into the skeleton's rest pose, bone by bone from the hips out
        order = []
        todo = [b for b in bones if b != 'Root']
        while todo:
            for b in list(todo):
                if rig[b]['parent'] in ('', None, 'Root') or rig[b]['parent'] in order:
                    order.append(b)
                    todo.remove(b)
        child = {'thigh': 'calf', 'calf': 'foot', 'upperarm': 'lowerarm', 'lowerarm': 'hand', 'hand': 'middle_01',
                 'clavicle': 'upperarm'}
        for f in ('index', 'middle', 'ring', 'pinky', 'thumb'):
            child[f + '_01'] = f + '_02'
            child[f + '_02'] = f + '_03'
        M = {}  # world transform of each bone: (rotation, translation)
        for b in order:
            par = rig[b]['parent']
            Rp, tp = M.get(par, (np.eye(3), np.zeros(3)))
            stem, side = (b[:-2], b[-2:]) if b.endswith(('_l', '_r')) else (b, '')
            Rb, tb = Rp, tp
            if stem in child and stem != 'clavicle':
                a = head[child[stem] + side] - head[b]
                want = skel.P[skel.i(ual_name(child[stem] + side))] - skel.P[skel.i(ual_name(b))]
                h = Rp @ head[b] + tp
                Q = align(Rp @ a, want)
                Rb, tb = Q @ Rp, Q @ (tp - h) + h
            M[b] = (Rb, tb)
        T = [M.get(b) for b in bones if b != 'Root']
        names = [skel.i(ual_name(b)) for b in bones if b != 'Root']
        posed = np.zeros_like(V)
        for (R, t), k in zip(T, names):
            posed += W[:, k:k + 1] * (V @ R.T + t)
        total = W.sum(1)
        skinned = total > 1e-6
        posed[skinned] /= total[skinned, None]
        posed[~skinned] = V[~skinned]
        W[skinned] /= total[skinned, None]
        self.joint = {skel.i(ual_name(b)): M[b][0] @ head[b] + M[b][1] for b in order}
        tips = {ual_name(b): M[b][0] @ tail[b] + M[b][1] for b in order}
        self.tip = tips
        floor = posed[body_ids, 1].min()
        posed[:, 1] -= floor
        for k in self.joint:
            self.joint[k] = self.joint[k] - [0, floor, 0]
        self.joint[skel.i('root')] = np.zeros(3)
        for b in self.tip:
            self.tip[b] = self.tip[b] - [0, floor, 0]
        self.P = np.array([self.joint[k] for k in range(len(skel.names))])
        self.V, self.W, self.UV, self.faces, self.groups = posed, W, UV, faces, groups
        self.scale = scale

    def j(self, name):
        return self.P[self.skel.i(name)]

    def only(self, name):
        w = np.zeros(len(self.skel.names))
        w[self.skel.i(name)] = 1
        return w

    def group(self, *names):
        """The faces of these groups as a Part, with the texture coordinate kept in .uv."""
        F, uv = [], {}
        for g, f in self.faces:
            if g in names:
                for c in f:
                    uv.setdefault(c[0], c[1])
                F += [[f[0][0], f[i][0], f[i + 1][0]] for i in range(1, len(f) - 1)]
        F = np.array(F)
        used, inv = np.unique(F, return_inverse=True)
        p = Part(self.V[used].copy(), inv.reshape(-1, 3), self.W[used].copy(),
                 np.ones((len(used), 3)), np.full(len(used), SKIN, float))
        p.uv = self.UV[[uv[i] for i in used]]
        return p

    def skin(self, tone, lips, stubble=0.0, brow='1c120c'):
        """The visible body, painted: lips, lids, ears and nails from MakeHuman's masks."""
        p = self.group('body')
        base = rgb(tone)
        C = np.tile(base, (len(p.V), 1))

        def mask(name):
            a = np.asarray(Image.open(os.path.join(DATA, 'textures', name)).convert('L'), float) / 255
            h, w = a.shape
            x = np.clip((p.uv[:, 0] * w).astype(int), 0, w - 1)
            y = np.clip(((1 - p.uv[:, 1]) * h).astype(int), 0, h - 1)
            return a[y, x][:, None]

        def mix(m, col):
            nonlocal C
            C = C * (1 - m) + rgb(col) * m

        mix(mask('mpfb_lips.jpg') * 0.85, lips)
        mix(mask('mpfb_ears.jpg') * 0.4, 'a8584c')
        mix(mask('mpfb_eyelids.jpg') * 0.55, '6a3a34')
        mix(mask('mpfb_fingernails.jpg') * 0.5, '4a2c24')
        eyes = [self.group(g).V.mean(0) for g in ('helper-l-eye', 'helper-r-eye')]
        V = p.V
        for e in eyes:
            d = V - e
            # brow: a soft arc above the eye
            arc = d[:, 1] - (0.022 - 5.0 * d[:, 0] ** 2)
            m = np.exp(-(arc / 0.0055) ** 2) * np.exp(-(d[:, 0] / 0.028) ** 4) * (d[:, 2] > 0)
            mix(np.clip(m, 0, 1)[:, None], brow)
            socket = np.exp(-((d[:, 0] / 0.024) ** 2 + (d[:, 1] / 0.018) ** 2)) * (d[:, 2] > -0.01)
            mix(socket[:, None] * 0.45, '4a2622')
        mid = (eyes[0] + eyes[1]) / 2
        chin = np.clip((mid[1] - 0.04 - V[:, 1]) / 0.02, 0, 1) * np.clip((V[:, 1] - mid[1] + 0.15) / 0.03, 0, 1)
        chin *= np.clip((V[:, 2] - mid[2] + 0.085) / 0.03, 0, 1) * (1 - mask('mpfb_lips.jpg')[:, 0])
        mix((chin * stubble * (0.75 + 0.25 * noise(V, 380)))[:, None], '241b18')
        # blotches, flushed cheeks and nose, grime
        flush = np.clip(noise(V, 38, 2), 0, 1)[:, None] * 0.35
        C = C * (1 - flush) + base * (1.25, 0.82, 0.8) * flush
        mix(np.clip(noise(V, 11, 5) * 1.6 - 0.2, 0, 1)[:, None] * 0.45, '3a2c22')
        p.C = C
        return p

    def eyes(self, iris='556058'):
        out = []
        for g in ('helper-l-eye', 'helper-r-eye'):
            p = weld(self.group(g))
            p = subdivide(subdivide(p))
            c = p.V.mean(0)
            d = p.V - c
            d /= np.linalg.norm(d, axis=1, keepdims=True)
            front = d[:, 2]
            p.C = np.tile(rgb('b9aaa0'), (len(p.V), 1))
            p.C[front < 0.93] = rgb('a08078')
            p.C[front > 0.90] = rgb(iris)
            p.C[front > 0.975] = rgb('080606')
            p.M[:] = EYE
            p.W[:] = self.only('DEF-head')
            out.append(p)
        return out

    def teeth(self):
        out = []
        for g in ('helper-upper-teeth', 'helper-lower-teeth'):
            p = self.group(g)
            p.C = np.tile(rgb('b5a47a'), (len(p.V), 1))
            p.M[:] = EYE
            out.append(p)
        return out
