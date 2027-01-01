# Draws the rope arm concept sheets: python concepts.py A|B|C out_folder
import sys, os, json, struct
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, kit, arm
from kit import *
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
WHICH, OUT = sys.argv[1], sys.argv[2]; RC = arm.RC; ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
S_ = V((-.28, .505, .24)); L1, L2 = .365, .5435
COL = {0: 'a39e93', 1: '55524e', 2: '3a3937', 3: 'd6d3cb', 4: '8a5a3a', 5: '2a3a38', 6: 'f0a040', 7: '2a2928', 8: 'bdb29a', 9: '8f877a', 10: '63605a', 11: '2b2a28', 12: 'f0a040', 13: 'f0a040', 14: 'f0a040', 15: 'ffffff'}

def wheel(Rs, slot='steel', w=.054, paint=0.0):
    k = 9; g = [(Rs - (RC + .001) * math.sin(math.pi * (.1 + .8 * i / k)), -(RC + .001) * math.cos(math.pi * (.1 + .8 * i / k))) for i in range(k + 1)]; ri = Rs - RC - .016; ro = Rs - .004
    lathe((0, 0, 0), X, [(ri, -.040), (ri + .004, -w), (ro, -w)] + g + [(ro, w), (ri + .004, w), (ri, .040)], slot, 48, closed=True, angle=40)
    n = 5; rr = max(ri + .005, .02)
    for s in (-1, 1):
        ho = [circle((math.cos(i * 2 * math.pi / n) * rr * .62, math.sin(i * 2 * math.pi / n) * rr * .62), rr * .22, 14) for i in range(n)] if rr > .03 else []
        plate(circle((0, 0), rr, 30), ho, s * .036, .010, 'iron')
        a = paint; plate([V((math.cos(a + d) * q, math.sin(a + d) * q)) for d, q in ((-.18, ri + .008), (-.18, ro - .006), (.18, ro - .006), (.18, ri + .008))], [], s * (w + .001), .004, 'bone', 0)
    cyl((-.062, 0, 0), (.062, 0, 0), .016, 'chrome', 20)

def basis(y, z):
    y = V(y).normalized(); z = V(z); z = (z - y * z.dot(y)).normalized(); x = y.cross(z); return Matrix((x, y, z)).transposed()
def put(pos, rot): return Matrix.Translation(pos) @ rot.to_4x4()
def smooth(pts, step=.012):
    pts = [V(p) for p in pts]; out = []
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]; n = max(1, int((c - b).length / step))
        t01, t12, t23 = [max(1e-4, (q - p).length ** .5) for p, q in ((a, b), (b, c), (c, d))]
        m1 = (c - b) + ((b - a) / t01 - (c - a) / (t01 + t12)) * t12 if i else (c - b); m2 = (c - b) + ((d - c) / t23 - (d - b) / (t12 + t23)) * t12 if i < len(pts) - 2 else (c - b)
        for j in range(n):
            u = j / n; out.append(b * (2 * u ** 3 - 3 * u * u + 1) + m1 * (u ** 3 - 2 * u * u + u) + c * (-2 * u ** 3 + 3 * u * u) + m2 * (u ** 3 - u * u))
    return out + [pts[-1]]

MODEL = {}
def model(P, name, m, fn):
    "draw straight into the world through matrix m"
    kit.part(name); P[name] = Matrix()
    was = kit._T; kit._T = m; fn(); kit._T = was

STATE = None
def figure(tight, whole):
    "returns (part matrices, cable point lists)"
    P = {}; cab = []
    u, f = ((-.16, -.95, -.34), (.06, -.62, .80)) if not tight else ((-.14, -.62, -.78), (.04, .10, 1.0))
    if STATE == 'throw': u, f = (-.16, -.42, .80), (.04, .34, 1)
    if STATE == 'haul': u, f = (-.14, -.75, -.45), (.04, .02, 1)
    u, f = V(u).normalized(), V(f).normalized(); E = S_ + u * L1; W = E + f * L2
    zu = (u * f.dot(u) - f).normalized(); U = put(S_, basis(u, zu)); beta = u.angle(f); F = put(E, basis(f, zu * math.cos(beta) + u * math.sin(beta)))
    c = V((-.10, .80, .62)) if not tight else V((-.05, .95, .30)); c = (c - f * c.dot(f) * .8).normalized()
    if STATE in ('throw', 'haul'): c = V((-.02, .45 if STATE == 'throw' else .30, 1)).normalized()
    d = (f - c * f.dot(c)).normalized(); H = put(W, basis(d, c))
    kl = F.to_3x3().inverted() @ c; C = F @ Matrix.Rotation(math.atan2(kl.x, kl.z), 4, 'Y')
    # the pulley on the back: up from the winch, over the top and down the arm
    sw = {'A': .115, 'B': .100, 'C': .100}[WHICH]; er = {'A': .115, 'B': .092, 'C': .100}[WHICH]
    T = U @ V((0, .0, er)); top = V((-.285, .70, T.z - sw + .03)) if not tight else V((-.285, .72, T.z - sw - .01)); SW = put(top, Matrix.Identity(3))
    if STATE: SW = put(V((-.285, .71, -.03)), Matrix.Identity(3))
    model(P, 'Mast', SW, lambda: wheel(sw, 'steel', paint=.5 if tight else 2.0))
    top = SW.translation.copy()
    def mast():
        a = V((-.13, .44, .02)) - top; b = V((-.20, .56, .20)) - top
        for s in (-1, 1): plate(fillet([(a.z - .03, a.y - .03), (b.z + .03, b.y - .03), (.036, .012), (.0, .040), (-.036, .012)], .02), [], s * .070, .012, 'dark')
        cyl((.07, a.y, a.z), (.17, a.y, a.z), .016, 'steel'); cyl((.07, b.y, b.z), (.16, b.y, b.z), .014, 'steel')
        for s in (-1, 1): hexbolt((s * .077, 0, 0), (s, 0, 0), .014)
        kit.cyl((-.078, .0, .0), (.078, 0, 0), .012, 'chrome')
    model(P, 'MastArm', SW, mast)
    arcE = [E + Matrix.Rotation(-beta * i / 8, 3, U.to_3x3() @ X) @ (zu * er) for i in range(9)]
    arcS = [top + V((0, math.sin(a) * sw, -math.cos(a) * sw)) for a in [math.pi * i / 9 for i in range(0, 10)]]
    sag = 0 if tight else 1
    line = [V((-.03, .345, -.20)), V((-.13, .25, -.31)), V((-.25, .29, top.z - sw - .17)), V((-.285, .53, top.z - sw - .072))] if sag else [V((-.05, .40, -.22)), V((-.17, .42, top.z - sw - .035)), V((-.27, .52, top.z - sw - .006)), V((-.285, .62, top.z - sw))]
    line += [p + V((0, .035 * sag, 0)) * math.sin(math.pi * i / 9) for i, p in enumerate(arcS)]
    down = [U @ V((0, .10, er + .004)), U @ V((0, .23, er + .002))]
    if sag: down = [U @ V((0, .06, er + .055)), U @ V((0, .20, er + .050))]
    line += down + [p + (p - E).normalized() * .028 * sag * math.sin(math.pi * i / 8) for i, p in enumerate(arcE)]
    fl = lambda q: F @ V(q); cl = lambda y, z: C @ V((0, y, z)); hl = lambda x, y, z: H @ V((x, y, z))
    if WHICH == 'A':
        for n in ('Upper',): P[n] = U
        for n in ('Fore', 'Sheave'): P[n] = F
        P['DriveA'] = F @ Matrix.Translation((0, arm.YF, arm.GA)); P['DriveB'] = F @ Matrix.Translation((0, arm.YF, arm.GB)); P['IdlerA'] = F @ Matrix.Translation((0, arm.YF + arm.IH, arm.ZF - .0268)); P['IdlerB'] = F @ Matrix.Translation((0, arm.YF + arm.IH, arm.ZF + .0268))
        P['Cuff'] = C; P['Pinion'] = F @ Matrix.Translation((0, 0, -.12)); arm.upper(); arm.sheave(); arm.fore(); arm.drives(); arm.cuff()
        line += [fl((0, .09, .088 + .03 * sag)), fl((0, .165, .050)), fl((0, .235, .03)), fl((0, .32, .005)), cl(.40, -.018), cl(.462, -.05), cl(.53, -.095)]
    elif WHICH == 'B':
        def up():
            ball((0, 0, 0), .045, 'chrome'); lathe((0, 0, 0), Y, [(.02, .03), (.036, .038), (.036, .06), (.05, .066), (.05, .08), (0, .08)], 'dark')
            for s in (-1, 1): cyl((s * .068, .07, -.012), (s * .068, L1, 0), .013, 'steel'); ring((s * .068, L1, 0), X, .016, .034, .016, 'dark'); cyl((s * .068, .10, -.05), (s * .068, L1 + .03, -.045), .007, 'chrome')
            box((0, .078, -.012), (.166, .022, .06), 'dark', .005); cyl((-.07, .24, -.02), (.07, .24, -.02), .009, 'dark')
        model(P, 'UpB', U, up); model(P, 'ElB', F, lambda: wheel(er, 'steel', paint=1.2 if tight else 0))
        WR = .070; Wc = C @ V((0, .415, .038))
        def fo():
            for s in (-1, 1):
                ring((s * .088, 0, 0), X, .014, .036, .014, 'dark'); cyl((s * .088, .02, .0), (s * .078, .40, .012), .0135, 'steel', r2=.011); cyl((s * .088, .03, -.045), (s * .078, .36, -.03), .008, 'chrome')
                box((s * .084, .12, -.02), (.018, .03, .07), 'dark', .004); box((s * .081, .27, -.014), (.018, .03, .06), 'dark', .004)
            cyl((-.088, 0, 0), (.088, 0, 0), .014, 'chrome')
            for y in (.12, .27): cyl((-.084, y, -.03), (.084, y, -.03), .008, 'dark')
            cyl((0, .09, -.065), (0, .24, -.06), .020, 'iron'); cyl((0, .24, -.06), (0, .37, -.03), .010, 'chrome'); box((0, .385, -.01), (.18, .03, .06), 'dark', .005)
        def wr():
            cyl((-.088, 0, 0), (.088, 0, 0), .013, 'chrome')
            for s in (-1, 1): plate(fillet([(-.022, -.03), (.022, -.03), (.03, .09), (-.01, .15), (-.035, .13)], .016), [], s * .080, .010, 'dark')
            cyl((-.08, .128, -.038), (.08, .128, -.038), .012, 'dark'); wheel(WR, 'steel', paint=.8 if tight else 2.4)
        model(P, 'FoB', F, fo); model(P, 'WrB', C @ Matrix.Translation((0, .415, .038)), wr)
        back = -(WR)
        line += [fl((0, .12, er + .045 * sag)), fl((0, .24, er * .55 + .05 * sag)), cl(.35, .038 - WR - .01), cl(.415, .038 - WR), cl(.47, .038 - WR * .92), cl(.53, -.075)]
    else:
        arm_y = .30 if not tight else .20
        for n in ('Upper',): P[n] = U
        arm.upper(); model(P, 'ElC', F, lambda: wheel(er, 'steel', paint=1.2 if tight else 0)); r = .076
        def fo():
            for s in (-1, 1):
                bar = lambda a, b, w: slotted(a, b, w)
                plate(bar((0, 0), (.024, .385), .026), [], s * .083, .010, 'steel'); plate(bar((0, .02), (-.125, .035), .019), [], s * .0835, .012, 'dark'); plate(bar((.024, .40), (-.125, .42), .019), [], s * .0835, .012, 'dark')
                ring((s * .09, 0, 0), X, .012, .034, .010, 'dark'); ring((s * .09, .375, .024), X, .010, .026, .010, 'dark'); hexbolt((s * .092, 0, 0), (s, 0, 0), .016); hexbolt((s * .092, .375, .024), (s, 0, 0), .012)
            cyl((-.088, 0, 0), (.088, 0, 0), .016, 'chrome'); cyl((-.085, .43, -.03), (.085, .43, -.03), .012, 'dark')
        model(P, 'FoC', F, fo); model(P, 'W1C', F @ Matrix.Translation((0, .375, .024)), lambda: wheel(r, 'steel', .05, .5)); model(P, 'W2C', F @ Matrix.Translation((0, arm_y, -.125)), lambda: wheel(r, 'bone', .05, 1.9 if tight else .2))
        def spring():
            for s in (-1, 1):
                y0, y1 = (.06, arm_y - .03); n = 7; x = s * .108
                tube([(x + .020 * math.cos(t * n * 2 * math.pi / 60), y0 + (y1 - y0) * t / 60, -.125 + .020 * math.sin(t * n * 2 * math.pi / 60)) for t in range(61)], .0055, 'rust', 4, 3); cyl((x, .03, -.125), (x, .40, -.125), .008, 'chrome'); box((x, arm_y, -.125), (.030, .05, .05), 'dark', .005); box((x, .045, -.125), (.03, .03, .05), 'dark', .004)
        model(P, 'SpC', F, spring); model(P, 'SockC', F, lambda: (cyl((0, .44, -.03), (0, L2 - .03, 0), .022, 'dark', r2=.03), ring((0, L2 - .03, 0), Y, .03, .042, .03, 'dark')))
        w1 = [(0, .375 + math.sin(a) * r, .024 + math.cos(a) * r) for a in [math.pi * i / 7 for i in range(8)]]; w2 = [(0, arm_y - math.sin(a) * r, -.125 + math.cos(a) * r) for a in [math.pi * i / 7 for i in range(8)]]
        g = .02 * sag; line += [fl((0, .12, er + .03 * sag)), fl((0, .25, .10 + .02 * sag))] + [fl((0, y + g * math.sin(math.pi * i / 7), z)) for i, (_, y, z) in enumerate(w1)] + [fl((0, y - g * math.sin(math.pi * i / 7), z)) for i, (_, y, z) in enumerate(w2)] + [fl((0, .36, -.20 - .03 * sag)), fl((0, .50, -.175 - .04 * sag))]
    # fist, and the folded cable in it: long and loose, or drawn in short
    P['Palm'] = H; arm.palm(); ang = {'throw': (-38, -14, 12), 'carry': (4, 76, 128), 'haul': (4, 76, 128)}.get(STATE, (-2, 57, 97) if tight else (4, 48, 84)); ta = {'throw': (-34, -6), 'carry': (6, 78), 'haul': (6, 78)}.get(STATE, (2, -62))
    for i in range(3):
        m = H @ Matrix.Translation((arm.FX, arm.FY, arm.FZ[i])); t = 0
        for j, n in enumerate('abc'):
            a = math.radians(ang[j]); m = m @ Matrix.Rotation(a - t, 4, 'Z'); t = a; P['F%d%s' % (i, n)] = m; m = m @ Matrix.Translation((0, arm.SEG[j], 0))
        arm.digit('F%da' % i, arm.SEG[0], .033, False); arm.digit('F%db' % i, arm.SEG[1], .030, False); arm.digit('F%dc' % i, arm.SEG[2], .028, True)
    P['Ta'] = H @ Matrix.Translation((-arm.FX, arm.FY, 0)) @ Matrix.Rotation(math.radians(-ta[0] if STATE and STATE != 'club' else 2), 4, 'Z'); P['Tb'] = P['Ta'] @ Matrix.Translation((0, arm.TS[0], 0)) @ Matrix.Rotation(math.radians(-62 if ta[1] == -62 else ta[0] - ta[1]), 4, 'Z'); arm.digit('Ta', arm.TS[0], .046, False, -1); arm.digit('Tb', arm.TS[1], .040, True, -1)
    L = .95 if not tight else .62; w = .047; b = .085; k = .05 if not tight else 0
    if STATE and STATE != 'club':
        line += [hl(0, b - .03, -.17), hl(0, b, -.11), hl(0, b, 0), hl(0, b, .10)]
        if STATE == 'carry': tip = [hl(0, b + .005, .20), hl(0, b + .02, .32)]
        if STATE == 'haul': tip = [hl(0, b, .4), hl(0, b, 1.6)]
        if STATE == 'throw': o = H @ V((0, b, .10)); tip = [o + V((-.02, .07, .16)), o + V((-.03, .05, .36)), o + V((-.02, .10, .58)), o + V((0, .22, .76))]
        line += tip; q = (tip[-1] - tip[-2]).normalized(); cab.append(line); P['Plug'] = put(tip[-1] + q * .05, frame(q)); arm.club()
        for n in ('Band0', 'Band1', 'Band2', 'Thimble'): [bpy.data.objects.remove(x) for x in kit.parts.pop(n)]
    else:
        line += [hl(-w, b - .03, -.17), hl(-w, b, -.11), hl(-w, b, 0), hl(-w, b + k, L * .4), hl(-w - .01, b + k * 2, L * .7), hl(-.084, b + k * 2, L - .10), hl(-.066, b + k * 1.6, L - .02), hl(0, b + k * 1.4, L + .015), hl(.066, b + k * 1.6, L - .02), hl(.084, b + k * 2, L - .10), hl(w + .01, b + k * 2, L * .7), hl(w, b + k, L * .4), hl(w, b, 0), hl(w, b, -.11)]
        cab.append(line); arm.club()
        for i in range(3): P['Band%d' % i] = H @ Matrix.Translation((0, b + k * (.3 + .6 * i), .13 + (L - .36) / 2 * i))
        P['Thimble'] = H @ Matrix.Translation((0, b + k * 1.7, L - .078)); P['Plug'] = H @ Matrix.Translation((w, b, -.13)) @ Matrix.Rotation(-math.pi / 2, 4, 'X')
        if STATE:
            for n in ('Band0', 'Band1', 'Band2', 'Thimble'): [bpy.data.objects.remove(x) for x in kit.parts.pop(n)]
    # the long cable from the base to the winch
    a = V((.03, .37, -.235)); gr = -.80
    cab.append([a, V((0, .18, -.36)), V((.02, -.25, -.48)), V((.1, gr + .06, -.66)), V((.3, gr, -.95)), V((.1, gr, -1.35)), V((.35, gr, -1.9))] if sag else [a, V((.02, .2, -.5)), V((.12, -.25, -1.35)), V((.25, -.6, -2.1))])
    if WHICH in 'AC':
        q = lambda a, b, n: [P.__setitem__(n + 'Body', put(a, frame(b - a))), P.__setitem__(n + 'Rod', put(b, frame(b - a)))]
        if WHICH == 'A': q(U @ V((0, .109, -.073)), F @ V((0, .1, -.058)), 'Ram'); arm.ram('Ram', .0165, .19, .0085)
    def drum():
        if STATE:  # the spare cable lives here: more wraps when less of it is in use
            n = {'carry': 4, 'club': 3, 'throw': 1, 'haul': 3}[STATE]; cyl((-.185, 0, 0), (.185, 0, 0), .040, 'steel')
            for q in (-1, 1): ring((q * .190, 0, 0), X, .012, .142, .014, 'rust', 44); hexbolt((q * .198, 0, 0), (q, 0, 0), .022)
            for i in range(n): lathe((-.135 + i * .090, 0, 0), X, [(.085 + RC * math.cos(t), RC * math.sin(t)) for t in [2 * math.pi * k / 14 for k in range(14)]], 'cable', 40, closed=True, angle=80)
            return
        cyl((-.075, 0, 0), (.075, 0, 0), .034, 'dark')
        for s in (-1, 1): ring((s * .075, 0, 0), X, .01, .062, .012, 'rust')
        for i in range(5): ring(((i - 2) * .024, 0, 0), X, .034, .046, .022, 'cable', ch=.009)
    if not whole: model(P, 'Drum', put(V((.02, .36, -.24)) if STATE else V((0, .384, -.18)), Matrix.Identity(3)), drum)
    return P, cab, dict(top=top, E=E, W=W, F=F, U=U, C=C, H=H, L=L)

def robot():
    b = open(os.path.join(ROOT, 'meleelab/assets/robot/operator.glb'), 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); B = b[28 + n:]
    def ac(i):
        a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]; c = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)[a['type']]; t = {5126: 'f4', 5123: 'u2', 5125: 'u4'}[a['componentType']]; w = np.dtype(t).itemsize * c; st = v.get('byteStride', w)
        return np.ndarray((a['count'], c), t, B, v['byteOffset'] + a.get('byteOffset', 0), (st, np.dtype(t).itemsize)).copy()
    p, uv, jo, ix = ac(0), ac(2), ac(4)[:, 0], ac(6).reshape(-1, 3); nm = [g['nodes'][j]['name'] for j in g['skins'][0]['joints']]
    bad = [i for i, q in enumerate(nm) if q in ('UpperArmR', 'ForearmR', 'Fore', 'Fist', 'Hand', 'Club', 'Hook', 'Gun1', 'RamBody0', 'RamRod0', 'RamBody1', 'RamRod1')]; ix = ix[~np.isin(jo[ix[:, 0]], bad)]
    me = bpy.data.meshes.new('robot'); me.from_pydata(p.tolist(), [], ix.tolist()); a = me.attributes.new('slot', 'FLOAT', 'FACE'); a.data.foreach_set('value', (uv[ix[:, 0], 0] * 16).astype(int).astype(float)); me.shade_smooth(); me.set_sharp_from_angle(angle=.6); return me

def scene(tight, cam, size, whole):
    bpy.ops.wm.read_factory_settings(use_empty=True); kit.parts.clear(); S = bpy.context.scene; P, cab, K = figure(tight, whole)
    mats = {}
    def mat(k):
        if k in mats: return mats[k]
        m = bpy.data.materials.new('m%d' % k); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); h = COL[k]; col = [(int(h[j:j + 2], 16) / 255) ** 2.2 for j in (0, 2, 4)] + [1]
        d = nt.nodes.new('ShaderNodeBsdfDiffuse'); d.inputs[0].default_value = col; o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(d.outputs[0], o.inputs[0]); e = nt.nodes.new('ShaderNodeEmission'); g = nt.nodes.new('ShaderNodeNewGeometry'); v = nt.nodes.new('ShaderNodeVectorMath'); v.operation = 'MULTIPLY_ADD'; v.inputs[1].default_value = v.inputs[2].default_value = (.5, .5, .5); nt.links.new(g.outputs['Normal'], v.inputs[0]); nt.links.new(v.outputs[0], e.inputs[0])
        e2 = nt.nodes.new('ShaderNodeEmission'); cd = nt.nodes.new('ShaderNodeCameraData'); ma = nt.nodes.new('ShaderNodeMath'); ma.operation = 'MULTIPLY'; ma.inputs[1].default_value = .2; nt.links.new(cd.outputs['View Z Depth'], ma.inputs[0]); cb = nt.nodes.new('ShaderNodeCombineColor'); nt.links.new(ma.outputs[0], cb.inputs[0]); cb.inputs[1].default_value = (k + 1) / 20; cb.inputs[2].default_value = 1; nt.links.new(cb.outputs[0], e2.inputs[0]); mats[k] = (m, d, e, e2, o); return mats[k]
    def dress(ob, v):
        ks = sorted(set(v.tolist())); ob.data.materials.clear()
        for k in ks: ob.data.materials.append(mat(int(k))[0])
        ob.data.polygons.foreach_set('material_index', np.searchsorted(ks, v).astype(int))
    for n, obs in kit.parts.items():
        for ob in obs:
            ob.matrix_world = P[n] @ ob.matrix_world; v = np.zeros(len(ob.data.polygons)); ob.data.attributes['slot'].data.foreach_get('value', v); dress(ob, v.round().astype(int))
    if whole:
        me = robot(); ob = bpy.data.objects.new('robot', me); S.collection.objects.link(ob); v = np.zeros(len(me.polygons)); me.attributes['slot'].data.foreach_get('value', v); dress(ob, v.astype(int))
    for i, pts in enumerate(cab):
        cu = bpy.data.curves.new('c', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = RC; cu.bevel_resolution = 8; q = smooth(pts); s = cu.splines.new('POLY'); s.points.add(len(q) - 1)
        for a, b in zip(s.points, q): a.co = (*b, 1)
        s.use_smooth = True; cu.materials.append(mat(7)[0]); S.collection.objects.link(bpy.data.objects.new('c', cu))
    w = bpy.data.worlds.new('w'); S.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (1, 1, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
    l = bpy.data.lights.new('l', 'SUN'); l.energy = 2.6; l.angle = .15; o = bpy.data.objects.new('l', l); S.collection.objects.link(o); o.matrix_world = basis((.3, 0, 1), (-.45, .8, -.35)).to_4x4()
    pos, tgt, ortho = cam(K) if callable(cam) else cam; c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; c.ortho_scale = ortho; co = bpy.data.objects.new('c', c); S.collection.objects.link(co); S.camera = co; z = (V(pos) - V(tgt)).normalized(); x = Y.cross(z).normalized(); co.matrix_world = Matrix.Translation(V(tgt) + z * 3) @ Matrix((x, z.cross(x), z)).transposed().to_4x4()
    S.render.engine = 'CYCLES'; S.cycles.device = 'CPU'; S.render.resolution_x, S.render.resolution_y = size; S.render.film_transparent = True; S.view_settings.view_transform = 'Raw'; S.render.image_settings.file_format = 'PNG'; S.render.image_settings.color_mode = 'RGBA'; S.render.image_settings.color_depth = '16'; S.cycles.max_bounces = 1
    res = []
    for j, smp in ((1, 12), (2, 1), (3, 1)):
        for t in mats.values(): t[0].node_tree.links.new(t[j].outputs[0], t[4].inputs[0])
        S.cycles.samples = smp; S.cycles.use_denoising = j == 1; S.cycles.pixel_filter_type = 'BOX'; S.cycles.filter_width = 1 if j == 1 else .01; f = os.path.join(OUT, '_%s%d.png' % (WHICH, j)); S.render.filepath = f; bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(f, check_existing=False); im.colorspace_settings.name = 'Non-Color'; a = np.empty(size[0] * size[1] * 4, 'f4'); im.pixels.foreach_get(a); res.append(a.reshape(size[1], size[0], 4)[::-1].copy()); bpy.data.images.remove(im); os.remove(f)
    # project a world point to this picture, for the labels
    M_ = co.matrix_world.inverted(); s = max(size); pr = lambda p: ((M_ @ V(p)).x / ortho * s + size[0] / 2, size[1] / 2 - (M_ @ V(p)).y / ortho * s)
    return ink(*res), pr, K, cab

rng = np.random.default_rng(4)
PAPER = np.array([236, 230, 216]) / 255
def ink(col, nor, dep):
    h, w = col.shape[:2]; al = (dep[..., 3] > .5); z = np.where(al, dep[..., 0] * 5, 9); idm = np.where(al, dep[..., 1], 0); n = nor[..., :3] * 2 - 1; n[~al] = 0
    d = lambda a, ax: np.abs(np.diff(a, axis=ax, append=np.take(a, [-1], axis=ax)))
    sil = (np.maximum(d(z, 0), d(z, 1)) > .035); crease = (np.maximum(np.linalg.norm(d(n, 0), axis=2), np.linalg.norm(d(n, 1), axis=2)) > .55); ids = np.maximum(d(idm, 0), d(idm, 1)) > .02
    k = h / 900; heavy = nd.gaussian_filter(nd.binary_dilation(sil, iterations=max(1, round(1.3 * k))).astype(float), .6 * k); thin = nd.gaussian_filter((crease | ids).astype(float), .55 * k) * 1.25
    lum = col[..., :3].mean(2); base = np.clip(col[..., :3], 0, 1) ** (1 / 2.2); tone = np.clip(lum, 0, 1) ** (1 / 2.2)
    q = np.floor(base.max(2) * 6) / 6 / np.maximum(base.max(2), 1e-3); wash = np.clip(base * (.45 + .55 * q[..., None]) * 1.12 + .05, 0, 1)
    gr = nd.gaussian_filter(rng.random((h, w)), 1.1 * k); gr = (gr - gr.mean()) / gr.std(); bl = nd.gaussian_filter(rng.random((h, w)), 30 * k); bl = (bl - bl.mean()) / bl.std()
    yy, xx = np.mgrid[:h, :w]; hat = (np.sin((xx + yy * .8 + bl * 2) / (2.3 * k)) > .15) & (tone < .30) & al; hat2 = (np.sin((xx - yy * .9 + bl * 2) / (2.3 * k)) > .3) & (tone < .17) & al
    a = al[..., None] * (.86 + .05 * bl[..., None]); out = PAPER * (1 - a) + PAPER * wash * a * 1.05; out *= 1 - .16 * hat[..., None] - .12 * hat2[..., None]
    L = np.clip(np.maximum(heavy, thin * .8) * (1 + .18 * gr), 0, 1)[..., None]; out = out * (1 - L) + np.array([.10, .09, .09]) * L
    jx, jy = [nd.gaussian_filter(rng.random((h, w)) - .5, 16 * k) * 16 * k * 3.2 for _ in '12']
    out = np.stack([nd.map_coordinates(out[..., i], [yy + jy, xx + jx], order=1, mode='nearest') for i in range(3)], 2)
    return out

def sheet_(title, sub, labels, notes):
    WD, HT = 1400, 1960; pg = np.ones((HT, WD, 3)) * PAPER; fo = lambda s: ImageFont.truetype('/tmp/Caveat.ttf', s)
    big, pb, K, _ = scene(False, ((-2.0, 1.05, -1.9), (-.17, .16, -.02), 2.62), (1400, 1020), True)
    side = ((-2.6, .55, -.9), None, 1.72)
    def cm(K): return (V(side[0]) + V((-.28, .46, .30)), V((-.28, .46, .30)), side[2])
    sl, p1, K1, _ = scene(False, cm, (690, 700), False); ti, p2, K2, _ = scene(True, cm, (690, 700), False)
    pg[165:1185] = np.minimum(pg[165:1185], big); pg[1190:1890, 5:695] = np.minimum(pg[1190:1890, 5:695], sl); pg[1190:1890, 705:1395] = np.minimum(pg[1190:1890, 705:1395], ti)
    gr = nd.gaussian_filter(rng.random((HT, WD)), 1.2); pg *= (1 + .025 * (gr - gr.mean()) / gr.std())[..., None]
    im = Image.fromarray((np.clip(pg, 0, 1) * 255).astype('uint8')); d = ImageDraw.Draw(im); INK = (32, 28, 26); RED = (168, 62, 24)
    d.text((48, 26), title, font=fo(82), fill=INK); d.text((50, 126), sub, font=fo(42), fill=(90, 80, 70))
    for txt, key, (tx, ty), anc in labels:
        px, py = pb(key(K)); py += 165; d.text((tx, ty), txt, font=fo(40), fill=RED, anchor=anc); bb = d.textbbox((tx, ty), txt, font=fo(40), anchor=anc); sx = min(max(px, bb[0]), bb[2]); sy = bb[3] + 4 if py > bb[3] else bb[1] - 4
        if bb[1] < py < bb[3]: sx = bb[2] + 8 if px > bb[2] else bb[0] - 8; sy = (bb[1] + bb[3]) / 2
        d.line([(sx, sy), (px, py)], fill=RED, width=4); d.ellipse([px - 8, py - 8, px + 8, py + 8], outline=RED, width=4)
    d.line([(700, 1215), (700, 1870)], fill=(150, 140, 125), width=3); d.line([(40, 1186), (1360, 1186)], fill=(150, 140, 125), width=3)
    d.text((40, 1200), 'SLACK', font=fo(60), fill=INK); d.text((740, 1200), 'PULLED TIGHT', font=fo(60), fill=RED)
    d.text((40, 1890), notes[0], font=fo(38), fill=INK); d.text((740, 1890), notes[1], font=fo(38), fill=INK)
    im.save(os.path.join(OUT, 'rope-arm-concept-%s.png' % WHICH))
os.makedirs(OUT, exist_ok=True)
TOP = [('Back pulley: up, over', lambda K: K['top'] + V((-.05, .0, 0)), (60, 250), 'la'), ('Winch under the pack', lambda K: V((.0, .40, -.24)), (60, 480), 'la'), ('From base', lambda K: V((.10, -.70, -.68)), (60, 980), 'la')]
INFO = {
 'A': ('1. Big elbow wheel', 'Motor rollers in the forearm pull the cable through', TOP + [('Big elbow wheel', lambda K: K['E'] + V((-.05, 0, 0)), (900, 1060), 'la'), ('Geared rollers feed it', lambda K: K['F'] @ V((-.12, .24, .0)), (1370, 950), 'ra')], ('Cable droops, long loop in hand', 'Rollers wind it in, loop shrinks')),
 'B': ('2. Three-pulley crane arm', 'Skinny rods, cable strung in the open between wheels', TOP + [('Elbow pulley', lambda K: K['E'] + V((-.05, 0, 0)), (900, 1060), 'la'), ('Wrist pulley', lambda K: K['C'] @ V((0, .415, .038)), (1370, 950), 'ra')], ('Cable hangs off the wheels', 'Snaps straight like a bowstring')),
 'C': ('3. Sliding tension pulley', 'Cable zigzags: down the forearm, back up, down again', TOP + [('Elbow pulley', lambda K: K['E'] + V((-.05, 0, 0)), (900, 1060), 'la'), ('Sliding pulley on springs', lambda K: K['F'] @ V((-.10, .30, -.125)), (1370, 950), 'ra')], ('Pulley sits low, springs long', 'Pulley slides up, springs squash')),
}
def states():
    global STATE
    WD, HT = 1400, 1960; pg = np.ones((HT, WD, 3)) * PAPER; fo = lambda q: ImageFont.truetype('/tmp/Caveat.ttf', q); C0 = V((-.28, .26, .36)); pos = {}
    for i, n in enumerate(('carry', 'club', 'throw', 'haul')):
        STATE = n; im, _, K, _ = scene(n in ('throw', 'haul'), (C0 + V((-2.3, .55, -1.25)), C0, 2.0), (690, 740), False); x, y = (5, 705)[i % 2], (270, 1120)[i // 2]; pg[y:y + 740, x:x + 690] = im
    gr = nd.gaussian_filter(rng.random((HT, WD)), 1.2); pg *= (1 + .025 * (gr - gr.mean()) / gr.std())[..., None]
    im = Image.fromarray((np.clip(pg, 0, 1) * 255).astype('uint8')); d = ImageDraw.Draw(im); INK = (32, 28, 26); RED = (168, 62, 24)
    d.text((48, 26), INFO[WHICH][0] + ': one cable, four states', font=fo(66), fill=INK); d.text((50, 126), 'Spare cable stays wrapped on the winch on his back', font=fo(42), fill=(90, 80, 70))
    for i, (a, b) in enumerate((('1. CARRY', 'Short end out, winch full'), ('2. CLUB', 'Winch feeds a loop, plug tucked in'), ('3. THROW', 'Hand opens, winch unspools'), ('4. HAUL BACK', 'Winch winds it in, line goes tight'))):
        x, y = (40, 740)[i % 2], (200, 1050)[i // 2]; d.text((x, y), a, font=fo(56), fill=RED); d.text((x, y + 62), b, font=fo(38), fill=INK)
    d.line([(700, 210), (700, 1870)], fill=(150, 140, 125), width=3); d.line([(40, 1030), (1360, 1030)], fill=(150, 140, 125), width=3); im.save(os.path.join(OUT, 'rope-arm-states-%s.png' % WHICH))
if len(sys.argv) > 3: states()
else: sheet_(*INFO[WHICH])
