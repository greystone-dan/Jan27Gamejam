# The rope arm, part by part. Y runs down the limb, X is the hinge line (+X is the robot's
# inner side), +Z is the outside of the elbow, where the cable rides.
from kit import *
import kit
RC = .0333              # cable radius, 0.036 m at the robot's scale of 1.08
RS = .115               # cable centre line round the elbow wheel
UP_L, FO_L = .3650, .5435
ZF, YF = .030, .235     # where the drive rollers pinch the cable
RD = .0735              # roller axle to cable centre
GA, GB = ZF - RD, ZF + RD
IH = .060               # idler gears sit this far down the arm from the roller line

def upper():
    part('Upper')
    ball((0, 0, 0), .045, 'chrome', 32)
    lathe((0, 0, 0), Y, [(.020, .030), (.034, .036), (.041, .044), (.041, .056), (.033, .062), (.033, .070), (.047, .074), (.047, .086), (0, .086)], 'dark')
    ring((0, .051, 0), Y, .037, .0445, .007, 'rust')
    box((0, .125, -.006), (.116, .085, .078), 'steel', .007, seg=2)
    box((0, .125, -.047), (.07, .06, .012), 'iron', .003)
    for i in range(3): box((0, .109 + i * .016, -.054), (.046, .006, .004), 'slot', 0)
    o = fillet([(-.046, .082), (.040, .082), (.054, .125), (.046, .235), (.050, .345), (.036, .408), (-.036, .408), (-.050, .345), (-.040, .235), (-.050, .125)], [.012, .012, .03, .04, .03, .035, .035, .03, .04, .03])
    for s in (-1, 1):
        plate(o, [slotted((.002, .205), (.0, .290), .019)], s * .0645, .013, 'steel')
        for z, y in ((-.026, .102), (.026, .102), (-.028, .150), (.028, .150)): hexbolt((s * .0705, y, z), (s, 0, 0), .0065)
        ring((s * .0735, UP_L, 0), X, .020, .037, .007, 'dark')
        # a stiffening rib welded along each side
        box((s * .0725, .178, -.0), (.005, .008, .066), 'dark', .0015)
    cyl((-.06, .262, -.036), (.06, .262, -.036), .0075, 'dark', 12)
    # two hinged saddles hold the cable off the arm
    for i, y in enumerate((.104, .206)):
        ring((0, y, RS), Y, RC + .004, RC + .0165, .030, 'dark', 32)
        ring((0, y, RS), Y, RC + .0025, RC + .010, .038, 'iron', 32)
        box((0, y, .057), (.052, .034, .026), 'dark', .004)
        for s in (-1, 1):
            box((s * .068, y, RS), (.024, .026, .018), 'steel', .003)
            hexbolt((s * .069, y, RS + .009), Z, .0065)
            cyl((s * .069, y, RS - .020), (s * .069, y, RS - .009), .005, 'chrome', 8, .001)
        box((0, y, RS + RC + .019), (.022, .022, .008), 'rust', .002)
    # ram anchors: the elbow ram underneath, the shoulder ram inside
    for s in (-1, 1): plate(fillet([(-.040, .088), (-.040, .150), (-.066, .134), (-.086, .116), (-.086, .100), (-.066, .090)], .010), [], s * .021, .009, 'dark')
    cyl((-.030, .109, -.073), (.030, .109, -.073), .0075, 'chrome', 12)
    box((.066, .150, -.010), (.020, .026, .026), 'dark', .004); ball((.078, .150, -.010), .013, 'chrome', 16)
    # grease nipple and a small feed hose across the joint
    cyl((-.066, .225, -.02), (-.082, .225, -.02), .004, 'chrome', 8, .001)
    tube([(-.05, .135, .045), (-.075, .16, .060), (-.084, .22, .058), (-.080, .28, .046)], .0055, 'black')
    hexbolt((-.0705, .28, .030), (-1, 0, 0), .009, 'rust')
    # the head side of the cable runs back up the inner side, through a hinged clip
    for cy, cx in ((.235, .150),):
        ring((cx, cy, 0), Y, RC + .003, RC + .0135, .026, 'dark', 32)
        ring((cx, cy, 0), Y, RC + .0015, RC + .008, .034, 'iron', 32)
        box((cx - RC - .010, cy, 0), (.026, .030, .034), 'dark', .004)
        for s in (-1, 1): hexbolt((cx - .012, cy, s * (RC + .0135)), (0, 0, s), .0065)

def sheave():
    part('Sheave')
    w, hole = .054, 5
    g = []  # round groove the cable sits in
    k = 4 if kit.LITE else 9
    for i in range(k + 1):
        a = math.pi * (.10 + .80 * i / k); g.append((RS - (RC + .001) * math.sin(a), -(RC + .001) * math.cos(a)))
    lathe((0, 0, 0), X, [(.052, -.040), (.056, -w), (.108, -w), (.113, -w + .004)] + g + [(.113, w - .004), (.108, w), (.056, w), (.052, .040)], 'steel', 44, closed=True, angle=40)
    for s in (-1, 1):
        plate(circle((0, 0), .058, 30), [circle((math.cos(i * 2 * math.pi / hole) * .038, math.sin(i * 2 * math.pi / hole) * .038), .0125, 14) for i in range(hole)], s * .034, .010, 'iron')
        for i in range(hole):
            a = (i + .5) * 2 * math.pi / hole; hexbolt((s * w, math.sin(a) * .084, math.cos(a) * .084), (s, 0, 0), .0075, 'dark', .005)
        # one painted wedge so the turning can be read
        plate(fillet([(.062, -.013), (.104, -.019), (.104, .019), (.062, .013)], .003), [], s * (w + .0005), .003, 'bone', .0008)
    cyl((-.055, 0, 0), (.055, 0, 0), .024, 'dark', 24)

def fore():
    part('Fore')
    o = [(.050, .010), (.060, .070), (.086, .150), (.128, .196), (.128, .272), (.082, .316), (.074, .366), (-.074, .366), (-.078, .300), (-.078, .140), (-.056, .060), (-.050, .010), (-.036, -.040), (.036, -.040)]
    rr = [.02, .05, .04, .03, .03, .03, .008, .008, .04, .05, .05, .02, .035, .035]
    for s in (-1, 1):
        holes = [fillet([(-.026, .060), (.032, .062), (.058, .145), (.030, .165), (-.046, .160), (-.050, .130)], .014), circle((ZF, YF), .034, 24), fillet([(-.050, .296), (.046, .296), (.046, .338), (-.050, .338)], .015)]
        plate(fillet(o, rr), holes, s * .0885, .012, 'steel')
        ring((s * .096, 0, 0), X, .026, .046, .008, 'dark'); cyl((s * .094, 0, 0), (s * .110, 0, 0), .027, 'chrome', 24)
        lathe((s * .110, 0, 0), (s, 0, 0), [(.018, 0), (.018, .006), (.014, .009), (0, .009)], 'dark', 6, angle=25)
        for a in range(6):
            t = a * math.pi / 3 + .5; dome((s * .0998, math.sin(t) * .0365, math.cos(t) * .0365), (s, 0, 0), .0042)
        for z, y in ((GA, YF), (GB, YF)): ring((s * .0965, y, z), X, .011, .021, .007, 'dark', 24)
        # upper edge strips where the cage is worn by the cable
        for z, y in ((-.062, .285), (.060, .345), (-.060, .352), (-.052, .17)): hexbolt((s * .0945, y, z), (s, 0, 0), .0058)
    cyl((-.088, 0, 0), (.088, 0, 0), .017, 'chrome', 20)
    for y, z, r in ((.100, -.058, .010), (.165, -.064, .009), (.318, .064, .009), (.340, -.060, .009)): cyl((-.084, y, z), (.084, y, z), r, 'dark', 14)
    # a slack roller lifts the cable off the cage on its way in
    cyl((-.080, .135, .012), (.080, .135, .012), .006, 'chrome', 10)
    lathe((-.046, .135, .012), X, [(.0, 0), (.024, 0), (.024, .008), (.014, .026), (.011, .046), (.014, .066), (.024, .084), (.024, .092), (0, .092)], 'black', 20)
    # bone-painted bracer under the forearm
    p = [(-.100, -.046), (-.100, -.070), (-.074, -.098), (.074, -.098), (.100, -.070), (.100, -.046)]
    sheet(p, .158, .312, .006, 'bone'); sheet([(q[0] * 1.03, q[1] * 1.03 - .001) for q in p], .166, .182, .006, 'rust', .0015)
    for i in range(4): box((.0, .212 + i * .014, -.1015), (.066 - i * .006, .0055, .005), 'slot', 0)
    for s in (-1, 1):
        for y in (.168, .300): hexbolt((s * .1035, y, -.056), (s, 0, 0), .0058, 'dark')
        for y in (.20, .30): dome((s * .058, y, -.1015), (0, 0, -1), .005)
        box((s * .104, .240, -.058), (.008, .060, .016), 'iron', .002)
    # drive motor on the inner side, with cooling fins
    M = .094
    cyl((M, YF, GA), (M + .014, YF, GA), .044, 'dark', 28)
    prof = [(0, 0), (.030, 0)]
    for i in range(5): prof += [(.030, .004 + i * .0095), (.040, .0045 + i * .0095), (.040, .0085 + i * .0095), (.030, .009 + i * .0095)]
    lathe((M + .012, YF, GA), X, prof + [(.030, .052), (.033, .054), (.033, .062), (.026, .068), (0, .068)], 'iron', 26, angle=25)
    for i in range(4):
        a = i * math.pi / 2 + .785; hexbolt((M + .014, YF + math.sin(a) * .037, GA + math.cos(a) * .037), X, .0055)
    box((M + .038, YF - .040, GA), (.030, .016, .028), 'dark', .003)
    tube([(M + .038, YF - .046, GA), (M + .038, YF - .085, GA), (M + .022, .100, -.030), (M + .012, .055, -.046), (.090, .020, -.052)], .0072, 'black')
    tube([(M + .030, YF - .046, GA + .010), (M + .028, YF - .080, GA + .016), (M + .016, .110, -.004), (M + .010, .062, -.030), (.094, .030, -.040)], .0055, 'rust')
    # gear case: an open guard outside the gear train, and the brake lamp block
    part('Cover')
    g = fillet([(GA - .060, YF - .030), (GA - .030, YF - .058), (GB + .030, YF - .058), (GB + .060, YF - .030), (GB + .060, YF + .030), (GB + .020, YF + .100), (GA - .020, YF + .100), (GA - .060, YF + .030)], .022)
    ho = [circle((GA, YF), .0435, 26), circle((GB, YF), .0435, 26), slotted((ZF - .027, YF + IH + .002), (ZF + .027, YF + IH + .002), .023)]
    with at((0, 0, 0)):
        plate(g, ho, -.1265, .005, 'bone', .0015)
        plate(fillet([(GA - .056, YF - .050), (GB + .056, YF - .050), (GB + .056, YF - .040), (GA - .056, YF - .040)], .003), [], -.1305, .0035, 'rust', .0008)
    for z, y in ((GA - .050, YF - .018), (GB + .050, YF - .018), (GB + .010, YF + .091), (GA - .010, YF + .091), (ZF, YF - .050)):
        cyl((-.094, y, z), (-.1265, y, z), .0055, 'dark', 8, .001); hexbolt((-.129, y, z), (-1, 0, 0), .0062)
    part('Fore')
    for i, s in enumerate(('lamp0', 'lamp1', 'lamp2')):
        lathe((-.066 + i * .066, .316, .078), Z, [(0, 0), (.0095, 0), (.0095, .005), (.0065, .0055)], 'dark', 14)
        lathe((-.066 + i * .066, .316, .078), Z, [(.0068, .004), (.006, .0085), (0, .0100)], s, 12, angle=70)
    box((0, .316, .073), (.168, .026, .012), 'iron', .003)
    # end bearing and the little motor that turns the cuff
    ring((0, .372, 0), Y, .066, .094, .022, 'dark', 44)
    for i in range(10):
        a = i * math.pi / 5 + .3; hexbolt((math.cos(a) * .080, .361, math.sin(a) * .080), (0, -1, 0), .005)
    cyl((0, .300, -.120), (0, .386, -.120), .0165, 'iron', 18); ring((0, .330, -.120), Y, .0155, .0185, .006, 'rust', 18)
    box((0, .345, -.104), (.030, .034, .024), 'dark', .003)
    # the head side of the cable runs back up the inner side, through a hinged clip
    for cy, cx in ((.285, .150),):
        ring((cx, cy, .055), Y, RC + .003, RC + .0135, .026, 'dark', 32)
        ring((cx, cy, .055), Y, RC + .0015, RC + .008, .034, 'iron', 32)
        box((cx - RC - .010, cy, .055), (.026, .030, .034), 'dark', .004)
        for s in (-1, 1): hexbolt((cx - .012, cy, .055 + s * (RC + .0135)), (0, 0, s), .0065)

def drives():
    for name, z, ph in (('DriveA', GA, 0), ('DriveB', GB, .5)):
        part(name)
        k = 7; prof = [(.012, -.050), (.050, -.050)]
        for i in range(k):
            x = -.0305 + .061 * i / (k - 1); prof.append((RD - math.sqrt(max(0, (RC - .001) ** 2 - x * x)) - .0005, x))
        prof += [(.050, .050), (.012, .050)]
        # treads: the rubber is cut so its turning shows
        lathe((0, 0, 0), X, prof, 'black', 56, mod=(None if kit.LITE else (lambda i: 1 if i % 4 < 2 else .90)), angle=28)
        cyl((-.122, 0, 0), (.096, 0, 0), .010, 'chrome', 14)
        gear(.0455, 22, -.110, .014, 'steel', bore=.0, holes=[circle((math.cos(i * 1.2566) * .027, math.sin(i * 1.2566) * .027), .0075, 10) for i in range(5)], phase=ph)
        ring((-.119, 0, 0), X, .009, .016, .006, 'dark', 18)
        plate(fillet([(.030, -.005), (.040, -.006), (.040, .006), (.030, .005)], .001), [], -.1178, .002, 'rust', 0)
    r = math.hypot(RD - .027, IH) - .0455
    for name in ('IdlerA', 'IdlerB'):
        part(name)
        gear(.0268, 13, -.110, .012, 'iron', holes=[circle((math.cos(i * 2.094) * .0155, math.sin(i * 2.094) * .0155), .0045, 8) for i in range(3)])
        cyl((-.122, 0, 0), (-.088, 0, 0), .0075, 'chrome', 12)

def cuff():
    # turns about the forearm so the cable always leaves on the far side of the club (-Z here)
    part('Cuff')
    gear(.0985, 46, .400, .014, 'steel', axes='xz', holes=[circle((0, 0), .066, 40)], depth=.007)
    ring((0, .413, 0), Y, .0655, .090, .014, 'dark', 44)
    for s in (-1, 1):
        tube([(s * .040, .408, .078), (s * .042, .445, .082), (s * .036, .482, .066), (s * .018, .516, .030), (s * .010, .530, .012)], .0115, 'steel', 6)
        box((s * .040, .424, .078), (.032, .020, .026), 'dark', .004); hexbolt((s * .040, .434, .084), Y, .0055)
        # arms out to the fairlead
        tube([(s * .070, .410, -.030), (s * .070, .436, -.040), (s * .060, .462, -.054)], .0085, 'dark', 6)
    cyl((-.045, .458, .080), (.045, .458, .080), .008, 'dark', 12)
    lathe((0, FO_L, 0), (0, -.75, .66), [(.0375, -.006), (.0395, .0), (.0385, .014), (.030, .028), (.018, .036), (0, .036)], 'dark', 28)
    ring((0, FO_L - .004, .0035), (0, -.75, .66), .034, .0405, .006, 'rust', 28)
    d = V((0, .86, -.51))
    lathe((0, .462, -.050), d, [(RC + .012, -.022), (RC + .004, -.012), (RC + .0025, 0), (RC + .004, .012), (RC + .012, .022), (RC + .019, .020), (RC + .0205, .010), (RC + .0155, .004), (RC + .0155, -.004), (RC + .0205, -.010), (RC + .019, -.020)], 'steel', 36, closed=True, angle=50)
    ring(V((0, .462, -.050)), d, RC + .0135, RC + .0185, .007, 'rust', 36)
    part('Pinion')
    gear(.0165, 9, .400, .018, 'chrome', axes='xz', depth=.007); cyl((0, .388, 0), (0, .416, 0), .006, 'dark', 10, .001)

FX, FY, FZ = .108, .034, (-.042, 0.0, .042)
SEG = (.074, .072, .064)
TS = (.078, .070)
def palm():
    # Y points from the wrist into the palm, Z up the club, X across the two strands
    part('Palm')
    ball((0, 0, 0), .034, 'chrome', 28)
    box((0, .0265, 0), (.196, .020, .124), 'steel', .006, seg=2)
    box((0, .0385, 0), (.150, .005, .108), 'black', .0015)
    for i in range(5): box((0, .0412, -.040 + i * .020), (.140, .003, .008), 'black', .001)
    lathe((0, .0, 0), Y, [(.030, .014), (.046, .016), (.052, .020)], 'dark', 28)
    for s in (-1, 1): box((0, .010, s * .0555), (.130, .024, .016), 'dark', .004)
    # knuckle bar, and one small ram per finger across the back of the hand
    for z in FZ:
        for k in (-1, 1): plate(fillet([(FX - .026, .016), (FX + .004, .016), (FX + .015, FY - .008), (FX + .015, FY + .009), (FX + .004, FY + .014), (FX - .012, FY + .010), (FX - .026, .034)], .006), [], z + k * .0165, .006, 'dark', .0012, 'xy')
        cyl((FX, FY, z - .021), (FX, FY, z + .021), .0068, 'chrome', 12)
        cyl((-.040, .008, z), (.044, .008, z), .0092, 'iron', 14); cyl((.044, .008, z), (.088, .012, z), .0048, 'chrome', 10)
        ring((.040, .008, z), X, .009, .0112, .007, 'rust', 14)
    for k in (-1, 1): plate(fillet([(-FX + .026, .016), (-FX - .004, .016), (-FX - .015, FY - .008), (-FX - .015, FY + .009), (-FX - .004, FY + .014), (-FX + .012, FY + .010), (-FX + .026, .034)], .006), [], k * .0265, .007, 'dark', .0012, 'xy')
    cyl((-FX, FY, -.032), (-FX, FY, .032), .0075, 'chrome', 12)
    for x in (-.072, .0, .072):
        for s in (-1, 1): hexbolt((x, .0165, s * .0635), (0, 0, s), .0052)

def digit(name, L, w, tip, s=1):
    # a finger bone along +Y, hinged on Z, curling towards -X (times s)
    part(name)
    t = .0115
    if not tip:
        for k in (-1, 1): plate(fillet([(-t * .8, -.006), (-t, .012), (-t * .7, L - .018), (-t * .9, L + .006), (-.004, L + .012), (.004, L + .012), (t * .9, L + .006), (t * .8, L - .018), (t, .012), (t * .8, -.006), (0, -.011)], .005), [], k * (w / 2 - .003), .006, 'steel', .0012, 'xy')
        box((s * -.001, L * .5, 0), (.014, L * .56, w - .010), 'dark', .003)
        cyl((s * .014, .014, 0), (s * .014, L - .012, 0), .0045, 'chrome', 8, .001)
        for y in (.014, L - .012): box((s * .009, y, 0), (.016, .009, .010), 'dark', .002)
        cyl((0, L, -w / 2 - .002), (0, L, w / 2 + .002), .0068, 'chrome', 12)
        box((-s * .0115, L * .5, 0), (.006, L * .5, w - .012), 'black', .002)
    else:
        box((0, L * .42, 0), (.019, L * .78, w - .008), 'steel', .005, seg=2, taper=(.9, .9))
        cyl((0, 0, -w / 2 + .003), (0, 0, w / 2 - .003), .0105, 'dark', 14)
        box((-s * .0105, L * .48, 0), (.008, L * .62, w - .010), 'black', .003)
        for i in range(3): box((-s * .0148, L * .30 + i * .013, 0), (.0025, .005, w - .012), 'black', .0008)
        box((s * .0015, L * .90, 0), (.015, .020, w - .012), 'dark', .005, seg=2)
        dome((s * .0095, L * .5, 0), (s, 0, 0), .0045)

def ram(name, r, L, rod):
    # body drawn from 0 to L along +Y; the rod is drawn backwards from its eye
    part(name + 'Body')
    cyl((0, .012, 0), (0, L, 0), r, 'iron', 20); ring((0, L - .006, 0), Y, rod, r * 1.16, .014, 'dark', 20); ring((0, .022, 0), Y, r * .9, r * 1.1, .010, 'rust', 20)
    cyl((-r * .9, 0, 0), (r * .9, 0, 0), r * .72, 'dark', 14)
    tube([(0, L - .016, -r), (0, L - .02, -r * 1.7), (0, .05, -r * 1.7), (0, .035, -r)], r * .22, 'chrome', 4)
    part(name + 'Rod')
    cyl((0, -L * .96, 0), (0, -.008, 0), rod, 'chrome', 14, .001)
    cyl((-r * .8, 0, 0), (r * .8, 0, 0), r * .68, 'dark', 14)

def plug():
    part('Plug')  # the boot that plugs into his head. Y points out of the cable
    lathe((0, 0, 0), Y, [(RC - .002, -.050), (RC + .006, -.048), (RC + .006, -.026), (RC + .002, -.022), (RC + .002, -.014), (.056, -.010), (.058, -.004), (.058, .026), (.054, .032), (.046, .036), (.046, .058), (.041, .063), (0, .063)], 'steel', 30, angle=28)
    ring((0, -.037, 0), Y, RC + .004, RC + .0085, .010, 'rust', 30)
    for i in range(3 if kit.LITE else 8):
        a = i * math.pi / 4; box((math.cos(a) * .0575, .011, math.sin(a) * .0575), (.006, .030, .012), 'dark', .0015, rot=Matrix.Rotation(-a, 3, 'Y'))
    for i in range(3):
        a = i * 2.094 + .5; cyl((math.cos(a) * .021, .062, math.sin(a) * .021), (math.cos(a) * .021, .092, math.sin(a) * .021), .0085, 'chrome', 12)

WD, WR = .140, .115    # half width of the back drum, and the cable's centre line on it
HX = .100              # the cable comes on at +HX (from the base) and leaves at -HX (to the arm)
TEETH, RIM, PIN = 20, .165, .0235   # ratchet teeth, toothed rim and motor pinion radii
PY, PZ = .127, .1393   # where the motor shaft sits above and ahead of the drum
KR, KY, KZ = .034, .077, -.1652     # spring rollers that press the cable onto the drum
def winch():
    # One drum for both directions. Three wraps grip it, so turning it takes cable in on one side
    # and gives the same length out on the other.
    part('Drum')
    core = WR - RC
    # the drum flares a little at both ends, which keeps the wraps sliding to the middle
    lathe((0, 0, 0), X, [(0, -WD), (core + .010, -WD), (core + .002, -WD + .025), (core, 0), (core + .002, WD - .025), (core + .010, WD), (0, WD)], 'steel', 48, mod=(None if kit.LITE else (lambda i: 1 if i % 4 < 3 else .955)), angle=28)
    for s in (-1, 1):
        plate(circle((0, 0), .152, 52), [circle((math.cos(a * 1.0472) * .104, math.sin(a * 1.0472) * .104), .026, 18) for a in range(6)], s * (WD + .006), .010, 'rust')
        gear(RIM, 50, s * (WD + .006), .018, 'steel', bore=.146, depth=.008, phase=.5 if s > 0 else 0)
        ring((s * (WD + .013), 0, 0), X, .010, .040, .008, 'dark', 26)
        for a in range(6): hexbolt((s * (WD + .011), math.sin(a * 1.0472 + .52) * .060, math.cos(a * 1.0472 + .52) * .060), (s, 0, 0), .008)
        for a in (0, math.pi):   # two painted wedges so the turning can be read
            q = [(.100, -.020), (.143, -.028), (.143, .028), (.100, .020)]
            a += .524; plate(fillet([(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)) for x, y in q], .003), [], s * (WD + .0125), .003, 'bone', .0008)
        # ratchets, cut opposite ways: one pawl holds against the arm, the other against the base
        pts = []
        for a in range(TEETH):
            b, c = a * 2 * math.pi / TEETH, (a + .86) * 2 * math.pi / TEETH; k = -s
            pts += [V((math.cos(k * b) * .060, math.sin(k * b) * .060)), V((math.cos(k * c) * .076, math.sin(k * c) * .076)), V((math.cos(k * (c + .012)) * .060, math.sin(k * (c + .012)) * .060))]
        plate(pts, [circle((0, 0), .036, 26)], s * (WD + .022), .012, 'steel', .001)
    for name in ('PawlR', 'PawlL'):
        part(name)   # pivot at the origin, nose down towards -Y
        cyl((-.014, 0, 0), (.014, 0, 0), .010, 'chrome', 16)
        plate(fillet([(-.012, .012), (.012, .012), (.012, -.018), (-.002, -.046), (-.012, -.044), (-.010, -.018)], [.008, .008, .01, .001, .002, .01]), [], 0, .014, 'bone', .002)
    part('WPinion')
    for s in (-1, 1): gear(PIN, 8, s * (WD + .006), .020, 'chrome', depth=.008); cyl((s * (WD - .03), 0, 0), (s * (WD + .034), 0, 0), .009, 'dark', 12)
    for name, s in (('KeepIn', 1), ('KeepOut', -1)):
        part(name)
        lathe((0, 0, 0), X, [(.010, -.036), (.030, -.036), (KR, -.030), (KR - .004, 0), (KR, .030), (.030, .036), (.010, .036)], 'black', 30, mod=(None if kit.LITE else (lambda i: 1 if i % 4 < 2 else .92)), angle=28)
        cyl((-.040, 0, 0), (.040, 0, 0), .011, 'chrome', 14)
    part('WMount')
    for s in (-1, 1):
        plate(fillet([(-.034, -.030), (.034, -.030), (.060, .030), (.180, .098), (.180, .172), (.030, .200), (-.034, .060)], .028), [circle((0, 0), .020, 20), circle((PZ, PY), .012, 16), fillet([(-.008, .040), (.040, .045), (.095, .090), (.085, .158), (.030, .165)], .014)], s * (WD + .042), .012, 'dark')
        cyl((s * (WD + .010), 0, 0), (s * (WD + .054), 0, 0), .018, 'chrome', 20); hexbolt((s * (WD + .054), 0, 0), (s, 0, 0), .013)
        for z, y in ((.163, .160), (.045, .183), (.163, .110)): hexbolt((s * (WD + .048), y, z), (s, 0, 0), .007)
        cyl((s * .070, PY, PZ), (s * .124, PY, PZ), .033, 'iron', 26); ring((s * .128, PY, PZ), X, .012, .030, .010, 'rust', 26); cyl((s * .132, PY, PZ), (s * (WD + .046), PY, PZ), .008, 'chrome', 12)
        # spring arm for the pressure roller, and an eye that leads the cable on (below) or off (above)
        y = s * KY; e = -s
        plate(fillet([(.012, y * .1 - .016), (.012, y * .1 + .016), (KZ - .016, y + .016), (KZ - .016, y - .016)], .012), [], s * (WD + .060), .009, 'steel')
        cyl((s * (HX + .030), y, KZ), (s * (WD + .068), y, KZ), .008, 'chrome', 12); hexbolt((s * (WD + .066), y, KZ), (s, 0, 0), .010)
        plate(fillet([(.020, e * .030), (-.012, e * .034), (-WR - .016, e * .186), (-WR + .016, e * .206)], .010), [], s * (WD + .042), .010, 'dark')
        box((s * (HX + RC + .030), e * .195, -WR), (.050, .020, .022), 'dark', .004)
        ring((s * HX, e * .195, -WR), Y, RC + .003, RC + .017, .026, 'dark', 32); ring((s * HX, e * .195, -WR), Y, RC + .0015, RC + .010, .036, 'steel', 32)
    cyl((-.066, PY, PZ), (.066, PY, PZ), .034, 'dark', 28)
    for a in range(5): ring(((a - 2) * .024, PY, PZ), X, .030, .038, .006, 'dark', 28)
    cyl((-WD - .042, .186, .060), (WD + .042, .186, .060), .010, 'steel', 14)
    tube([(-.10, PY + .040, PZ), (-.06, PY + .070, PZ + .01), (.06, PY + .070, PZ + .01), (.10, PY + .040, PZ)], .007, 'black')

SR = .100
def mast():
    part('SWheel')
    w = .054; k = 4 if kit.LITE else 9
    g = [(SR - (RC + .001) * math.sin(math.pi * (.1 + .8 * i / k)), -(RC + .001) * math.cos(math.pi * (.1 + .8 * i / k))) for i in range(k + 1)]
    lathe((0, 0, 0), X, [(.040, -.040), (.044, -w), (.092, -w), (.097, -w + .004)] + g + [(.097, w - .004), (.092, w), (.044, w), (.040, .040)], 'steel', 44, closed=True, angle=40)
    for s in (-1, 1):
        plate(circle((0, 0), .046, 26), [circle((math.cos(i * 1.2566) * .030, math.sin(i * 1.2566) * .030), .0095, 12) for i in range(5)], s * .034, .010, 'iron')
        plate(fillet([(.050, -.011), (.088, -.016), (.088, .016), (.050, .011)], .003), [], s * (w + .0005), .003, 'bone', .0008)
        for i in range(5): hexbolt((s * w, math.sin(i * 1.2566 + .63) * .070, math.cos(i * 1.2566 + .63) * .070), (s, 0, 0), .0065, 'dark')
    cyl((-.055, 0, 0), (.055, 0, 0), .018, 'dark', 20)
    part('Yoke')   # carries the wheel; slides down its posts when the cable pulls
    for s in (-1, 1):
        plate(fillet([(-.026, .020), (-.018, .034), (.018, .034), (.026, .020), (.030, -.110), (.022, -.145), (-.022, -.145), (-.030, -.110)], .014), [slotted((0, -.045), (0, -.095), .012)], s * .068, .011, 'steel')
        cyl((s * .060, 0, 0), (s * .082, 0, 0), .017, 'chrome', 18); hexbolt((s * .082, 0, 0), (s, 0, 0), .011, 'dark')
    box((0, -.138, 0), (.148, .022, .050), 'dark', .005)
    for s in (-1, 1): ring((s * .042, -.150, 0), Y, .010, .018, .016, 'rust', 18)
    part('Posts')  # fixed to the chest, same origin as the yoke at rest
    for s in (-1, 1): cyl((s * .042, -.285, 0), (s * .042, -.125, 0), .0095, 'chrome', 14)
    box((0, -.285, 0), (.150, .026, .060), 'dark', .005)
    for s in (-1, 1): hexbolt((s * .042, -.298, 0), (0, -1, 0), .012)
    part('Spring')  # one unit tall, squashed to fit between the two blocks
    n, m = 7, (40 if kit.LITE else 84)
    for s in (-1, 1): tube([(s * .042 + .0185 * math.cos(t * n * 2 * math.pi / m), t / m * .135, .0185 * math.sin(t * n * 2 * math.pi / m)) for t in range(m + 1)], .0048, 'rust', 4, 2)
    part('MFrame')  # braces from the posts to the shoulder bar and the pack frame; drawn round the posts' foot
    tube([(.02, 0, .0), (.10, -.03, .06), (.16, -.06, .11)], .015, 'steel', 6); tube([(-.02, .0, .0), (.02, -.03, .09), (.06, -.05, .20)], .015, 'steel', 6)
    tube([(.05, 0, 0), (.14, -.005, .0), (.19, .01, .0)], .013, 'dark', 6)

def build():
    upper(); sheave(); fore(); drives(); cuff(); palm()
    for i in range(3):
        digit('F%da' % i, SEG[0], .033, False); digit('F%db' % i, SEG[1], .030, False); digit('F%dc' % i, SEG[2], .028, True)
    digit('Ta', TS[0], .046, False, -1); digit('Tb', TS[1], .040, True, -1)
    ram('Ram', .0165, .190, .0085); ram('Sram', .0125, .120, .0062); plug(); winch(); mast()

# A standing pose, used for baking the shadows and for test renders.
def pose(bend=1.0):
    P = {}
    T, R = Matrix.Translation, lambda a, ax: Matrix.Rotation(a, 4, ax)
    up = Matrix(); E = T((0, UP_L, 0)); fo = E @ R(-bend, 'X')
    P['Upper'] = up; P['Fore'] = P['Cover'] = fo; P['Sheave'] = fo
    P['DriveA'] = fo @ T((0, YF, GA)); P['DriveB'] = fo @ T((0, YF, GB))
    P['IdlerA'] = fo @ T((0, YF + IH, ZF - .0268)); P['IdlerB'] = fo @ T((0, YF + IH, ZF + .0268))
    P['Cuff'] = fo; P['Pinion'] = fo @ T((0, 0, -.120))
    W = fo @ T((0, FO_L, 0)); P['Palm'] = W
    a = [(-2, 57, 97)] * 3
    for i in range(3):
        m = W @ T((FX, FY, FZ[i])); t = 0
        for j, n in enumerate('abc'):
            r = math.radians(a[i][j]); m = m @ R(r - t, 'Z'); t = r; P['F%d%s' % (i, n)] = m; m = m @ T((0, SEG[j], 0))
    m = W @ T((-FX, FY, 0)); P['Ta'] = m @ R(math.radians(2), 'Z'); P['Tb'] = P['Ta'] @ T((0, TS[0], 0)) @ R(math.radians(-62), 'Z')
    def aim(a, b, n):
        q = frame(b - a).to_4x4(); P[n + 'Body'] = T(a) @ q; P[n + 'Rod'] = T(b) @ q
    aim(V((0, .109, -.073)), fo @ V((0, .100, -.058)), 'Ram'); aim(V((.35, .05, -.1)), V((.078, .150, -.010)), 'Sram')
    G = W @ T((.046, .085, -.25)) @ R(-math.pi / 2, 'X'); P['Plug'] = G
    D = T((-.2, -.25, .95)); P['Drum'] = P['WMount'] = D; P['WPinion'] = D @ T((0, PY, PZ))
    P['KeepIn'] = D @ T((HX, KY, KZ)); P['KeepOut'] = D @ T((-HX, -KY, KZ))
    for n, q in (('R', -1), ('L', 1)): P['Pawl' + n] = D @ T((q * (WD + .022), .115, .004))
    M = T((-.6, -.3, .1)); P['SWheel'] = P['Yoke'] = P['Posts'] = M; P['Spring'] = M @ T((0, -.285, 0)); P['MFrame'] = M @ T((0, -.285, 0))
    return P
