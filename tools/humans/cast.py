"""The three human enemies: body shape, skin, clothes, kit and gun. All adults, all invented."""
import numpy as np
from mesh import join, tube, blob, lathe, grid, rgb, noise, CLOTH, LEATHER, METAL, RUBBER, SKIN
import guns

M = 'macrodetails/'


def raider(d):
    """Lean scavenger: torn hooded coat, cargo trousers, filter mask, sawn-off."""
    b = d.b
    hip = b.j('DEF-hips')[1]
    neck = b.j('DEF-neck')
    wrist = abs(b.j('DEF-hand.L')[0])
    d.shell(lambda V: np.maximum.reduce([V[:, 1] - (hip + 0.10), 0.17 - V[:, 1], np.abs(V[:, 0]) - 0.34]),
            lambda V: 0.014 + 0.012 * np.clip((0.55 - V[:, 1]) / 0.2, 0, 1), '26261e', CLOTH, loose=9, folds=0.0055)
    # coat: long sleeves, open at the throat, torn hem over the hips
    hem = lambda V: hip - 0.13 + 0.03 * noise(V, 22, 41) + 0.022 * noise(V, 70, 42)
    coat = lambda V: np.maximum.reduce([hem(V) - V[:, 1], V[:, 1] - (neck[1] + 0.035), np.abs(V[:, 0]) - (wrist - 0.035),
                                        1.0 - np.sqrt((V[:, 0] / 0.075) ** 2 + ((V[:, 1] - neck[1] - 0.045) / 0.115) ** 2) - np.where(V[:, 2] > 0, 0, 9)])
    d.shell(coat, 0.020, '3a2a22', CLOTH, loose=8, folds=0.0065, rim=False, hem=0.006)
    d.shell(lambda V: np.maximum.reduce([hip - V[:, 1], V[:, 1] - (neck[1] + 0.02), np.abs(V[:, 0]) - 0.14]), 0.007, '16171a', CLOTH, loose=4, folds=0.002)
    d.boots('15100c', strap='241a12', laces='3a322a')
    d.gloves('0f0d0b')
    d.belt(hip + 0.055, '20180f', out=0.022)
    d.collar('3c271d', neck[1] - 0.012, 0.085)
    d.scarf('6a1c14', neck[1] - 0.02, fat=0.026)
    for s in (1, -1):
        d.cargo(s, 0.7, '23231a')
        for k in range(3):
            d.rigid(blob(d.front(s * 0.04, hip + 0.16 + k * 0.085, 0.004), (0.009, 0.009, 0.006), rgb('7a6a48'), METAL, b.only('DEF-hips'), 1.0, 8))
    d.pads('2c2a24', elbow=False)
    # long coat tails, torn, open at the front, over a second shorter cape of sacking
    d.skirt(hip + 0.05, 0.47, '3c271d', start=0.62, flare=0.075, ragged=0.06, seed=5)
    d.skirt(hip + 0.07, hip - 0.2, '4e4028', start=2.1, stop=4.6, flare=0.06, ragged=0.07, seed=15, out=0.038)
    d.balaclava('241f1a')
    d.hood('3a2a22')
    d.gas_mask()
    # bandolier of shells across the chest
    path = [d.front(-0.15, 1.43, 0.012), d.front(-0.07, 1.34, 0.014), d.front(0.02, 1.24, 0.014), d.front(0.11, hip + 0.12, 0.014), d.front(0.15, hip + 0.06, 0.012)]
    d.strap(path, '35240f', 0.026)
    for a, c in zip(path[:-1], path[1:]):
        for t in (0.15, 0.5, 0.85):
            at = a + (c - a) * t + (0, 0, 0.009)
            d.rigid(tube([at + (-0.018, -0.018, 0), at + (0.014, 0.016, 0)], [0.0095, 0.0095], rgb('7a1e12'), RUBBER, b.only('DEF-hips'), 10), at=at)
            d.rigid(tube([at + (0.012, 0.014, 0), at + (0.022, 0.024, 0)], [0.0105, 0.0105], rgb('9a7a3a'), METAL, b.only('DEF-hips'), 10), at=at)
    for x, col in ((0.105, '24221a'), (-0.10, '1a1510')):
        d.pouch(d.front(x, hip + 0.005, 0.02), (0.048, 0.06, 0.026), col)
    d.pouch(d.front(0.02, hip + 0.01, 0.024, back=True), (0.09, 0.065, 0.04), '1e221a')


def s_out(sh, k):
    """Overlapping shoulder plates."""
    return sh + (0.035 + k * 0.042, 0.052 - k * 0.012, 0)


def gunner(d):
    """Wiry woman: shaved sides and a crest, sleeveless under a plate vest, wraps, machine pistol."""
    b = d.b
    hip = b.j('DEF-hips')[1]
    neck = b.j('DEF-neck')
    sh = b.j('DEF-upper_arm.L')
    d.shell(lambda V: np.maximum.reduce([V[:, 1] - (hip + 0.085), 0.17 - V[:, 1], np.abs(V[:, 0]) - 0.34]),
            lambda V: 0.011 + 0.010 * np.clip((0.55 - V[:, 1]) / 0.2, 0, 1), '121418', CLOTH, loose=7, folds=0.005)
    d.shell(lambda V: np.maximum.reduce([hip + 0.03 - V[:, 1], V[:, 1] - (neck[1] - 0.035) + 0.9 * np.clip(0.085 - np.abs(V[:, 0]), 0, 1),
                                         np.abs(V[:, 0]) - (abs(sh[0]) - 0.02)]), 0.007, '25231f', CLOTH, loose=4, folds=0.003, rim=False, hem=0.004)
    # plate carrier
    top = neck[1] - 0.095
    d.shell(lambda V: np.maximum.reduce([hip + 0.17 - V[:, 1], V[:, 1] - top, np.abs(V[:, 0]) - 0.145]),
            lambda V: 0.034 + 0.008 * (V[:, 2] > 0), '283020', CLOTH, loose=18, folds=0.002, rim=True, hem=0.006)
    for s in (1, -1):
        d.strap([d.front(s * 0.085, top - 0.015, 0.008), (s * 0.09, neck[1] - 0.04, neck[2] + 0.075), (s * 0.095, neck[1] - 0.018, neck[2] + 0.005),
                 (s * 0.09, neck[1] - 0.05, neck[2] - 0.085), d.front(s * 0.085, top - 0.02, 0.008, back=True)], '0f120c', 0.028, CLOTH)
    for x in (-0.085, 0.0, 0.085):
        d.pouch(d.front(x, hip + 0.22, 0.016), (0.035, 0.062, 0.022), '1c2018')
        d.rigid(blob(d.front(x, hip + 0.29, -0.006), (0.021, 0.018, 0.012), rgb('222226'), METAL, b.only('DEF-hips'), 0.35, 10))
    d.pouch(d.front(-0.06, top - 0.075, 0.012), (0.038, 0.032, 0.015), '161a12', flap=False)
    # radio on the back with a whip aerial
    back = d.front(0.05, neck[1] - 0.19, 0.022, back=True)
    d.rigid(blob(back, (0.045, 0.075, 0.03), rgb('1d1e1c'), METAL, b.only('DEF-hips'), 0.35, 16))
    d.rigid(tube([back + (0.02, 0.07, 0), back + (0.035, 0.22, -0.02), back + (0.05, 0.38, -0.06)], [0.004, 0.0025, 0.0015], rgb('101010'), METAL, b.only('DEF-hips'), 6), at=back)
    d.belt(hip + 0.05, '1c1a14', out=0.016)
    d.scarf('55553a', neck[1] - 0.035, fat=0.028, seed=31)
    d.cargo(1, 0.72, '181b22')
    for k, x in enumerate((-0.13, 0.13, 0.17)):
        at = d.front(x, hip + 0.085, 0.022)
        d.rigid(blob(at, (0.026, 0.034, 0.026), rgb('222a14'), METAL, b.only('DEF-hips'), 0.8, 14))
        d.rigid(tube([at + (0, 0.03, 0), at + (0, 0.052, 0), at + (0.018, 0.05, 0)], [0.009, 0.007, 0.004], rgb('77706a'), METAL, b.only('DEF-hips'), 8), at=at)
    for k in range(3):
        d.rigid(blob(s_out(sh, k), (0.036, 0.022, 0.07 - k * 0.008), rgb('2a2c30'), METAL, b.only('DEF-upper_arm.L'), 0.55, 16), at=sh + (0.05, 0, 0))
    d.boots('1e1c1a', top=0.33, strap='33312a', laces='8a2a1a')
    d.gloves('24201a', fingers=False, wrist=abs(b.j('DEF-hand.L')[0]) - 0.075)
    d.pads('262824')
    # a ripped wrap over one hip, a shemagh, spare magazines and grenades
    d.skirt(hip + 0.045, hip - 0.34, '4a4630', start=1.2, stop=4.4, flare=0.05, ragged=0.1, seed=25, out=0.02)
    # forearm wraps
    wr = abs(b.j('DEF-hand.L')[0])
    d.shell(lambda V: np.maximum(wr - 0.20 - np.abs(V[:, 0]), np.abs(V[:, 0]) - (wr - 0.07)), 0.004, '2c2922', CLOTH, loose=1, folds=0.0022, sub=False)
    # thigh holster
    th = b.j('DEF-thigh.R')
    at = np.array((th[0] - 0.09, th[1] - 0.20, th[2] + 0.01))
    d.rigid(blob(at, (0.024, 0.085, 0.045), rgb('1a1814'), LEATHER, b.only('DEF-thigh.R'), 0.45, 16), at=(th[0], at[1], at[2]))
    d.rigid(tube([at + (-0.01, 0.07, -0.005), at + (-0.014, 0.125, -0.02)], [0.016, 0.017], rgb('222226'), METAL, b.only('DEF-thigh.R'), 10, squash=0.7), at=(th[0], at[1], at[2]))
    for y in (-0.15, -0.25):
        d.band(-1, th[1] + y, 0.011, '15130f', out=0.008)
    d.hair('5a160c', crest=0.062)
    d.goggles('1c5a4a', up=True)
    d.face_plate()
    # war paint: a black band across the eyes
    l, r, mid = d.eyes_at()
    m = np.clip(1 - np.abs(d.s.V[:, 1] - mid[1] - 0.004 * noise(d.s.V, 90)) / 0.026, 0, 1) * (d.s.V[:, 2] > mid[2] - 0.07)
    m = np.clip(m * 2.2, 0, 0.88)[:, None]
    d.s.C = d.s.C * (1 - m) + rgb('0c0a0a') * m


def brute(d):
    """Big man: welding mask, beard, butcher's apron, chains, a drum shotgun."""
    b = d.b
    hip = b.j('DEF-hips')[1]
    neck = b.j('DEF-neck')
    sh = b.j('DEF-upper_arm.L')
    d.shell(lambda V: np.maximum.reduce([V[:, 1] - (hip + 0.09), 0.2 - V[:, 1], np.abs(V[:, 0]) - 0.4]),
            0.013, '17130f', CLOTH, loose=7, folds=0.005)
    d.shell(lambda V: np.maximum.reduce([hip + 0.02 - V[:, 1], V[:, 1] - (neck[1] - 0.005) + np.where(V[:, 2] > neck[2], 0.5, 0.05) * np.clip(0.08 - np.abs(V[:, 0]), 0, 1),
                                         np.abs(V[:, 0]) - (abs(sh[0]) + 0.14 + 0.012 * noise(V, 60))]), 0.008, '1a1816', CLOTH, loose=4, folds=0.003, rim=False, hem=0.005)
    d.boots('20180e', top=0.36)
    d.gloves('33200f', wrist=abs(b.j('DEF-hand.L')[0]) - 0.11)
    d.belt(hip + 0.06, '1e150c', h=0.045, out=0.02, limit=0.32)
    d.pads('302b24', knee=False)
    # the apron: a stiff sheet hung from the neck, following the belly
    pts = d.points()
    rows = []
    ys = np.linspace(neck[1] - 0.12, 0.52, 34)
    prev = None
    for i, y in enumerate(ys):
        hw = np.interp(y, [0.52, 0.95, 1.18, 1.30, ys[0]], [0.23, 0.205, 0.17, 0.115, 0.095])
        xs = np.linspace(-hw, hw, 27)
        z = []
        for x in xs:
            sel = pts[(np.abs(pts[:, 0] - x) < 0.03) & (np.abs(pts[:, 1] - y) < 0.035)]
            z.append(sel[:, 2].max() if len(sel) else -1)
        z = np.array(z)
        z = np.where(z < -0.5, z.max() - 0.04, z) + 0.022
        if prev is not None and y < hip - 0.05:
            z = np.maximum(z, prev - 0.008)
        for _ in range(4):
            z[1:-1] = np.maximum(z[1:-1], (z[:-2] + z[2:]) / 2)
        prev = z
        z = z + 0.006 * noise(np.c_[xs, np.full(27, y), z], 16, 61)
        rows.append(np.stack([xs, np.full(27, y + 0.012 * (i == len(ys) - 1)), z], 1))
    ap = grid(rows, rgb('241a12'), LEATHER, b.only('DEF-hips'), closed=False)
    soak = np.clip(noise(ap.V, 11, 62) * 2.2 + np.clip((1.05 - ap.V[:, 1]) * 1.6, -0.3, 0.6), 0, 1)[:, None]
    run = np.clip(noise(ap.V * (6, 0.8, 1), 7, 63) * 3 - 1.2, 0, 1)[:, None]
    ap.C = ap.C * (1 + 0.25 * noise(ap.V, 45, 64))[:, None]
    ap.C = ap.C * (1 - soak * 0.8) + rgb('2a0503') * soak * 0.8
    ap.C = ap.C * (1 - run * 0.85) + rgb('380704') * run * 0.85
    d.soft(ap)
    edge = [r[0] for r in rows] 
    d.strap(edge[::3], '2a1c10', 0.008)
    d.strap([r[-1] for r in rows][::3], '2a1c10', 0.008)
    for s in (1, -1):
        d.strap([rows[0][13 + s * 12], (s * 0.085, neck[1] - 0.02, neck[2] + 0.06), (s * 0.06, neck[1] + 0.03, neck[2] - 0.05)], '2a1c10', 0.014)
    # a plate strapped on one shoulder, and a chain across the chest
    s0 = sh + (0.065, 0.06, 0)
    for k in range(3):
        d.rigid(blob(s0 + (k * 0.043, -k * 0.004, 0), (0.038, 0.032 - k * 0.003, 0.095 - k * 0.006), rgb('2a2620'), METAL, b.only('DEF-upper_arm.L'), 0.7, 18), at=sh + (0.07, 0, 0))
        for z in (0.06, -0.06):
            d.rigid(blob(s0 + (k * 0.043, 0.027 - k * 0.006, z), (0.008, 0.008, 0.008), rgb('8c7a5a'), METAL, b.only('DEF-upper_arm.L'), 1.0, 8), at=sh + (0.07, 0, 0))
    chain = [d.front(0.17, neck[1] - 0.09, 0.02), d.front(0.07, neck[1] - 0.2, 0.022), d.front(-0.04, neck[1] - 0.3, 0.022), d.front(-0.15, hip + 0.11, 0.02)]
    k = 0
    for a, c in zip(chain[:-1], chain[1:]):
        ax = (c - a) / np.linalg.norm(c - a)
        for t in np.arange(0, 1, 0.024 / np.linalg.norm(c - a)):
            p = a + (c - a) * t
            side = np.cross(ax, (0, 0, 1))
            side /= np.linalg.norm(side)
            other = side if k % 2 else np.array((0, 0, 1.0))
            ang = np.linspace(0, 2 * np.pi, 13)
            ring = p + np.outer(np.cos(ang) * 0.017, ax) + np.outer(np.sin(ang) * 0.010, other)
            d.rigid(tube(ring, 0.0036, rgb('5a554c'), METAL, b.only('DEF-hips'), 6, ends=False), at=p)
            k += 1
    d.pouch(d.front(0.19, hip - 0.0, 0.02), (0.05, 0.07, 0.032), '33210f', LEATHER)
    d.scarf('463a26', neck[1] - 0.015, fat=0.045, seed=41)
    for s in (1, -1):
        d.cargo(s, 0.74, '20190f', (0.03, 0.085, 0.07))
        d.strap([d.front(s * 0.16, neck[1] - 0.06, 0.028), d.front(s * 0.13, neck[1] - 0.2, 0.03), d.front(s * 0.15, hip + 0.1, 0.034)], '3a2410', 0.022)
    # a hide mantle and coat tails behind the apron, a harness and strapped forearms
    d.skirt(hip + 0.05, 0.6, '3c2a1a', mat=LEATHER, start=1.25, flare=0.07, ragged=0.08, seed=45, out=0.026)
    wr = abs(b.j('DEF-hand.L')[0])
    d.shell(lambda V: np.maximum(wr - 0.26 - np.abs(V[:, 0]), np.abs(V[:, 0]) - (wr - 0.08)), 0.008, '2a1c10', LEATHER, loose=2, folds=0.002)
    d.hair('1c120c', cap=True, count=250, length=0.006)
    d.beard('241a12', 700, 0.032)
    d.weld_mask()
    # a cleaver hung from the belt
    at = d.front(-0.23, hip - 0.04, 0.012, r=0.06)
    only = b.only('DEF-hips')
    d.rigid(tube([at + (0, 0.05, 0), at + (0, -0.06, 0.004)], [0.014, 0.016], rgb('3a2412'), LEATHER, only, 10), at=at)
    blade = blob(at + (-0.015, -0.16, 0.006), (0.055, 0.1, 0.005), rgb('77767a'), METAL, only, 0.22, 24)
    stain = np.clip(noise(blade.V, 26, 71) * 2.5 + (at[1] - 0.18 - blade.V[:, 1]) * 14, 0, 1)[:, None]
    blade.C = blade.C * (1 - stain) + rgb('3a0503') * stain
    d.rigid(blade, at=at)


def _t(*names):
    return [(M + n, w) for n, w in names]


CAST = {
    'raider': {'title': 'Raider', 'height': 1.78, 'gun': guns.sawn_off, 'dress': raider,
               'shape': _t(('caucasian-male-young', 1), ('universal-male-young-minmuscle-minweight', 0.35)),
               'skin': {'tone': 'a8785c', 'lips': '7a4238', 'stubble': 0.7}},
    'gunner': {'title': 'Gunner', 'height': 1.72, 'gun': guns.smg, 'dress': gunner,
               'shape': _t(('african-female-young', 1), ('universal-female-young-maxmuscle-minweight', 0.5)),
               'skin': {'tone': '7c4e38', 'lips': '6a3030', 'brow': '120a08'}, 'iris': '4a3018', 'blood': {'spots': 5, 'seed': 4}},
    'brute': {'title': 'Brute', 'height': 1.94, 'gun': guns.drum_gun, 'dress': brute,
              'shape': _t(('caucasian-male-old', 0.35), ('caucasian-male-young', 0.65), ('universal-male-young-maxmuscle-maxweight', 0.75)),
              'skin': {'tone': 'a4806c', 'lips': '7a4036', 'stubble': 0.5}, 'blood': {'spots': 12, 'seed': 7}},
}
