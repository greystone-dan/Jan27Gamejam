# The base winch: grooved drum, ring gear, gear motor with a disc brake, and a guide that a
# chain-driven screw walks sideways so the cable always lies in the next groove.
# Axis along X, the cable leaves towards +Z. Sizes are metres in the game.
import math
import kit
from kit import *
CR = .036                       # the cable
R = .336                        # cable's middle line on the drum
PITCH, TURNS = .084, 8          # one groove per turn
W = PITCH * TURNS / 2 + .05     # half the barrel
H = .72                         # axle height
GZ, SY, RY = .80, -.155, .155   # guide: distance out, screw below, rods above
RING, RT, PT = .50, 60, 10      # ring gear, teeth, pinion teeth
PR = RING * PT / RT
PA = math.radians(-35); PINZ, PINY = (RING + PR) * math.cos(PA), (RING + PR) * math.sin(PA)
LINK, S1, S2 = .034, 17, 9      # chain
R1, R2 = S1 * LINK / 2 / math.pi, S2 * LINK / 2 / math.pi
SX = -(W + .165)                # chain plane
LEAD = PITCH * S2 / S1          # the screw's thread: one groove per turn of the drum
RX = .066

def grooves():
    "barrel cut with one long spiral groove; x rises as the angle falls, like the cable"
    n, k = (16, 3) if kit.GAME else (28, 4) if kit.LITE else (72, 10)
    bm = bmesh.new(); rows = []
    m = int(round(2 * W / PITCH * k))
    for i in range(m + 1):
        x = -W + 2 * W * i / m; row = []
        for j in range(n):
            a = 2 * math.pi * j / n; u = ((x + PITCH * TURNS / 2) / PITCH + a / 2 / math.pi) % 1; d = min(u, 1 - u) * PITCH
            r = R - math.sqrt(max(0, CR * CR - d * d)) if d < CR * .8 else R - CR * .6
            row.append(bm.verts.new((x, r * math.sin(a), r * math.cos(a))))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for j in range(n): bm.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
    return kit._add(kit._bm(bm), 'iron', None, 0, angle=60)

def sprocket(x, r, teeth, slot='steel', holes=()):
    gear(r, teeth, x, .012, slot, bore=.014, depth=.016, holes=holes)
    ring((x, 0, 0), X, .012, r * .45, .034, 'dark', 20)

def drum():
    part('WDrum'); grooves()
    for s in (-1, 1):
        plate(circle((0, 0), .470, 64), [circle((math.cos(a * math.pi / 3) * .235, math.sin(a * math.pi / 3) * .235), .062, 24) for a in range(6)], s * (W + .012), .022, 'rust', .003)
        ring((s * (W + .012), 0, 0), X, .452, .478, .040, 'rust', 64)
        for a in range(6):
            b = a * math.pi / 3 + .524
            with at((s * (W + .024), 0, 0), Matrix.Rotation(b, 3, 'X')): box((s * .008, .245, 0), (.018, .36, .030), 'rust', .004)
            hexbolt((s * (W + .024), math.sin(b + .2) * .41, math.cos(b + .2) * .41), (s, 0, 0), .014, h=.012)
        ring((s * (W + .040), 0, 0), X, .034, .085, .030, 'dark', 32)
    gear(RING, RT, -(W + .034), .034, 'steel', bore=.455, depth=.022, phase=.25)
    for a in range(3):   # pale wedges, so the turning can be read
        b = a * 2 * math.pi / 3; c, s = math.cos(b), math.sin(b)
        plate([(x * c - y * s, x * s + y * c) for x, y in ((.36, -.035), (.445, -.045), (.445, .045), (.36, .035))], [], -(W + .026), .008, 'bone', .001)
        plate([(x * c - y * s, x * s + y * c) for x, y in ((.36, -.035), (.445, -.045), (.445, .045), (.36, .035))], [], W + .026, .008, 'bone', .001)
    cyl((-(W + .20), 0, 0), (W + .15, 0, 0), .030, 'chrome', 28)
    sprocket(SX, R1, S1, holes=[circle((math.cos(a * 1.257) * .060, math.sin(a * 1.257) * .060), .013, 12) for a in range(5)])
    hexbolt((-(W + .20), 0, 0), (-1, 0, 0), .020, h=.014)

def motor():
    part('Pinion')   # everything on the motor's shaft
    gear(PR, PT, -(W + .034), .046, 'chrome', depth=.022, bore=.018)
    cyl((-(W + .01), 0, 0), (-(W + .78), 0, 0), .017, 'chrome', 18)
    x = -(W + .70)
    plate(circle((0, 0), .115, 44), [circle((math.cos(a * math.pi / 5) * .083, math.sin(a * math.pi / 5) * .083), .011, 12) for a in range(10)], x, .012, 'chrome', .001)
    ring((x, 0, 0), X, .016, .050, .034, 'dark', 24)
    for a in range(3):
        b = a * 2.094; plate([(y * math.cos(b) - z * math.sin(b), y * math.sin(b) + z * math.cos(b)) for y, z in ((.052, -.012), (.070, -.014), (.070, .014), (.052, .012))], [], x - .007, .004, 'bone', .0005)
    for s, n in ((-1, 'PadA'), (1, 'PadB')):
        part(n)      # brake arms: they close on the disc when the drum stands still
        box((s * .019, .062, .078), (.020, .070, .062), 'dark', .005); box((s * .008, .062, .070), (.006, .056, .050), 'black', .002)
        box((s * .030, .105, .085), (.016, .11, .034), 'iron', .004); hexbolt((s * .037, .090, .085), (s, 0, 0), .010, h=.008)

def guide():
    part('Screw')
    cyl((-(W + .19), 0, 0), (W + .10, 0, 0), .017, 'steel', 20)
    n = (W - .01) * 2 / LEAD; m = int(n * (5 if kit.GAME else 10 if kit.LITE else 20))
    tube([(-(W - .01) + LEAD * n * i / m, .0185 * math.sin(-2 * math.pi * n * i / m), .0185 * math.cos(-2 * math.pi * n * i / m)) for i in range(m + 1)], .0065, 'chrome', 4, 1)
    sprocket(SX, R2, S2); hexbolt((-(W + .19), 0, 0), (-1, 0, 0), .014, h=.01)
    part('Carriage')   # origin where the cable passes
    for z in (-.064, .064):
        plate(fillet([(-.135, -.200), (.135, -.200), (.135, .200), (-.135, .200)], .03), [fillet([(-.080, -.080), (.080, -.080), (.080, .080), (-.080, .080)], .02)], z, .014, 'tan', .003, 'xy')
        for x in (-.112, .112):
            for y in (-.105, .105): hexbolt((x, y, z + (.007 if z > 0 else -.007)), (0, 0, 1 if z > 0 else -1), .011, h=.009)
    for x in (-.112, .112):
        for y in (-.105, .105): cyl((x, y, -.06), (x, y, .06), .011, 'steel', 12)
    box((0, SY, 0), (.20, .070, .11), 'dark', .008)
    for z in (-.030, .030): cyl((-.115, RY, z), (.115, RY, z), .024, 'dark', 20)
    for s in (-1, 1):
        cyl((s * RX, -.098, .030), (s * RX, .098, .030), .008, 'chrome', 12); cyl((-.098, s * RX, -.030), (.098, s * RX, -.030), .008, 'chrome', 12)
    for n, d in (('RollA', Y), ('RollB', Y), ('RollC', X), ('RollD', X)):
        part(n); lathe((0, 0, 0), d, [(.009, -.078), (.028, -.078), (.030, -.072), (.027, 0), (.030, .072), (.028, .078), (.009, .078)], 'steel', 26, angle=30)
        for s in (-1, 1): ring(d * s * .070, d, .027, .0315, .006, 'dark', 26)

def frame_():
    part('Frame')   # origin on the floor under the axle
    for s in (-1, 1):
        x = s * (W + .085)
        side = [(-.46, .10), (.44, .10), (.92, .47), (.92, .95), (.70, .95), (.12, .86), (-.12, .86)]
        plate(fillet(side, [.03, .05, .05, .05, .08, .10, .10]), [fillet([(-.35, .17), (.29, .17), (.075, .59), (-.10, .59)], .03), fillet([(.40, .19), (.72, .46), (.72, .84), (.17, .765), (.155, .63)], .04), circle((0, H), .032, 24)], x, .030, 'rust', .004)
        ring((x + s * .020, H, 0), X, .031, .082, .030, 'dark', 32)
        for a in range(6): hexbolt((x + s * .035, H + math.sin(a * 1.047) * .062, math.cos(a * 1.047) * .062), (s, 0, 0), .011, h=.009)
        ring((x + s * .018, H + SY, GZ), X, .018, .046, .022, 'dark', 24)
        for z in (-.030, .030): cyl((x - s * .03, H + RY, GZ + z), (x + s * .030, H + RY, GZ + z), .020, 'dark', 16)
        # foot rail
        for y in (.012, .098): box((x, y, .20), (.13, .016, 1.48), 'iron', .003)
        box((x, .055, .20), (.022, .08, 1.48), 'iron', .002)
        for z in (-.42, .82):
            for k in (-.045, .045): hexbolt((x + k, .020, z), (0, 1, 0), .014, h=.014)
        for z in (-.30, .25): box((x, .125, z), (.10, .045, .09), 'dark', .005)
    for z in (-.030, .030): cyl((-(W + .09), H + RY, GZ + z), (W + .09, H + RY, GZ + z), .014, 'chrome', 20)
    for z in (-.46, .88): box((0, .055, z), (2 * W + .06, .085, .09), 'iron', .005)
    cyl((-(W + .08), .20, -.40), (W + .08, .20, -.40), .022, 'steel', 18)
    # motor and gearbox, outboard where they can be seen
    y, z = H + PINY, PINZ
    box((-(W + .265), y, z), (.13, .25, .24), 'tan', .018, seg=2); box((-(W + .265), y, z), (.145, .18, .17), 'dark', .012)
    for a in (-1, 1):
        for b in (-1, 1): hexbolt((-(W + .33), y + a * .102, z + b * .097), (-1, 0, 0), .011, h=.009)
    cyl((-(W + .33), y, z), (-(W + .60), y, z), .092, 'tan', 36)
    for a in range(9): ring((-(W + .365 + a * .025), y, z), X, .088, .112, .008, 'dark', 36)
    cyl((-(W + .595), y, z), (-(W + .635), y, z), .104, 'dark', 36)
    box((-(W + .46), y + .125, z), (.13, .055, .10), 'dark', .008)
    box((-(W + .46), (y - .10 + .09) / 2 + .01, z), (.30, y - .10 - .05, .16), 'iron', .006)
    box((-(W + .43), .05, z), (.62, .085, .22), 'iron', .006); box((-(W + .25), .05, z), (.40, .07, .12), 'iron', .004)
    # brake bracket over the disc
    box((-(W + .70), y + .165, z + .085), (.15, .022, .06), 'iron', .005); box((-(W + .64), y + .10, z + .085), (.014, .15, .06), 'iron', .003)
    cyl((-(W + .775), y + .150, z + .085), (-(W + .63), y + .150, z + .085), .008, 'chrome', 12)
    tube([(-(W + .46), y + .15, z), (-(W + .46), y + .26, z - .02), (-(W + .30), y + .30, z - .25), (-(W + .12), .50, -.16), (-(W + .10), .30, -.30), (-(W + .10), .13, -.44)], .013, 'black', 8)
    # lamp post
    cyl((W + .085, .94, .74), (W + .085, 1.13, .74), .014, 'steel', 14); cyl((W + .085, 1.11, .74), (W + .085, 1.14, .74), .040, 'dark', 24)
    cyl((W + .085, 1.14, .74), (W + .085, 1.20, .74), .032, 'lamp0', 24, .010); cyl((W + .085, 1.20, .74), (W + .085, 1.212, .74), .036, 'dark', 24)
    for a in range(4): cyl((W + .085 + .037 * math.cos(a * 1.571), 1.14, .74 + .037 * math.sin(a * 1.571)), (W + .085 + .037 * math.cos(a * 1.571), 1.205, .74 + .037 * math.sin(a * 1.571)), .004, 'steel', 8)

def build():
    drum(); motor(); guide(); frame_()

def pose(bend=0):
    T = Matrix.Translation; C = T((0, H, GZ)); M = T((0, H + PINY, PINZ)); D = M @ T((-(W + .70), 0, 0))
    return dict(WDrum=T((0, H, 0)), Pinion=M, PadA=D, PadB=D, Screw=T((0, H + SY, GZ)), Carriage=C, Frame=T((0, 0, 0)),
        RollA=C @ T((-RX, 0, .030)), RollB=C @ T((RX, 0, .030)), RollC=C @ T((0, -RX, -.030)), RollD=C @ T((0, RX, -.030)))
