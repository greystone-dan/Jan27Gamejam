# The scrapper: a low, lopsided thing on five mismatched limbs, put together from whatever it found.
from common import *
A,B=.62,.86

def build():
    body(); head(); tail(); up(); low0(); low1(); low2(); armour()
    hauler(); hhead(); fist(); wheelbody(); whead(); wheel(); blade_arm()

def body():
    with new('body'):    # pivot: its middle
        loft_=[(-.14,.10,.09,3),(-.08,.21,.20,2.8),(.05,.24,.23,2.6),(.13,.17,.18,2.6),(.18,.07,.08,2.4)]
        with at((0,0,0),frame(Y,-Z)): loft(loft_,'dark',30,3,.006)
        curved((-.07,.06,-.03),(-.4,1,-.2),(.27,.22,.31),58,62,'panel',.018,trim='panel2')
        curved((.14,.06,.05),(1,.55,.25),(.24,.19,.24),44,42,'panel2',.016)
        curved((.02,.03,-.17),(.2,.3,-1),(.22,.17,.20),50,46,'rust',.014)
        # ribs off somebody else, standing open
        for i in range(4):
            z=.17-.09*i; tube([(.02,.16,z),(.16,.30,z),(.25,.20,z),(.31,.05,z+.01)],.016,'steel',5,8); ball((.31,.05,z+.01),.022,'dark',8,5)
        tube([(.02,.17,.22),(.03,.20,.02),(.02,.15,-.16)],.028,'steel',6,10)
        # a stolen case strapped to its back, a bottle, a coil
        with at((-.11,.25,-.08),rot('Z',14)@rot('Y',-18)):
            box((0,0,0),(.22,.11,.26),'panel3',.018)
            for i in range(5): box((-.06+i*.03,.06,0),(.012,.012,.20),'black',.002)
            disc((.06,.062,.08),Y,.022,.014,'glow',12)
        cyl((.20,.11,-.22),(-.06,.06,-.25),.062,'rust',22,.012); ring((.07,.085,-.235),(1,.2,.1),.058,.075,.025,'dark',24)
        helix((.19,-.07,-.12),(.19,-.07,.12),.05,.012,6,'rust',6,12); cyl((.19,-.07,-.14),(.19,-.07,.14),.022,'dark',10)
        for i,(x,z) in enumerate(((-.03,.03),(.03,-.04),(.09,-.11))): box((x,.305-.012*i,z),(.04,.024,.03),'glow',.005)
        # the core, low in front
        lathe((.02,-.03,.17),(0,-.2,1),[(0,0),(.082,0),(.092,.02),(.092,.06),(.074,.072),(.062,.07),(.056,.05),(0,.05)],'steel',28)
        lathe((.02,-.041,.225),(0,-.2,1),[(.055,0),(.042,.02),(.02,.03),(0,.032)],'glow',20,ang=70)
        # five sockets the limbs plug into
        for i in range(5):
            a=TAU*i/5; p=V((math.cos(a)*.22,0,math.sin(a)*.22)); cyl(p*.7,p*1.16,.065,'dark',18); ring(p*1.1,p,.05,.08,.03,'steel',22)
        bundle([(-.20,.06,.10),(-.34,.28,.02),(-.18,.36,-.14),(-.02,.28,-.16)],.018,4,.028)
        bundle([(.22,.02,-.08),(.36,.20,-.14),(.20,.34,-.20),(.0,.26,-.12)],.015)
        bundle([(-.16,-.08,.10),(-.20,-.22,.0),(-.04,-.24,-.10),(.10,-.12,-.10)],.014)
        cyl((.16,.18,-.18),(.27,.72,-.27),.007,'dark',8,r2=.003); ball((.27,.72,-.27),.016,'rust',8,5)

def head():
    with new('head'):    # pivot: front of the body. Two eyes that never matched, and wire cutters
        vertebrae([(0,0,0),(-.02,.11,.06),(-.05,.17,.15)],.046,5)
        bundle([(.04,0,0),(.06,.12,.03),(-.01,.17,.11)],.009)
        with at((-.07,.185,.20),rot('Z',-9)):
            box((0,0,-.02),(.17,.105,.11),'dark',.022)
            eye((-.035,.008,.085),(0,-.08,1),.066,1)
            eye((.085,-.012,.05),(.12,-.05,1),.033)
            curved((0,.02,-.02),(0,1,-.1),(.13,.085,.12),60,50,'rust',.012,bolt=False)
            for s in(-1,1):   # cutters
                tube([(s*.05,-.05,.02),(s*.12,-.11,.08),(s*.09,-.13,.17),(s*.018,-.12,.21)],lambda t:.017-.012*t,'steel',6,8)
                joint((s*.05,-.05,.02),.022,X)
            cyl((.06,.05,-.06),(.11,.22,-.12),.005,'dark',6,r2=.002)

def tail():
    with new('tail'):    # pivot: its back. An extra arm held up like a sting
        a,b,c=V((0,0,0)),V((0,.36,-.16)),V((0,.50,.22))
        joint(a,.055,X); strut(a,b,.026,'dark'); joint(b,.045,X,'chrome','rust'); strut(b,c,.022)
        piston(a+V((0,.02,.07)),a.lerp(b,.7)+V((0,0,.05)),.019)
        bundle([(.03,.02,-.06),(.07,.28,-.22),(.04,.47,-.08),(.02,.49,.18)],.010)
        d=(c-b).normalized(); cyl(c,c+d*.08,.04,'dark',16); q=c+d*.09
        lathe(q-X*.012,X,[(0,0),(.075,0),(.085,.006),(.085,.018),(.075,.024),(0,.024)],'steel',28)
        for i in range(11):
            t=i*TAU/11; box(q+V((0,math.sin(t)*.096,math.cos(t)*.096)),(.014,.024,.03),'dark',.002,R=rot('X',-math.degrees(t)))
        curved(q,(0,1,0),(.07,.115,.115),30,70,'panel2',.01,bolt=False)

def up():
    with new('up',True):
        ball((0,0,0),.082,'chrome',20,10); strut((0,.02,0),(0,A,0),.038)
        piston((0,.08,.085),(0,A-.14,.06),.027)
        curved((0,A*.38,.01),(0,0,1),(.082,.20,.078),66,58,'panel',.013)
        bundle([(.04,.03,-.03),(.07,A*.5,-.06),(.03,A-.04,-.03)],.011)

def low0():              # an open frame round a piston, ending in a spike
    with new('low0',True):
        joint((0,0,0),.066,X); cyl((0,0,0),(0,B*.62,0),.032,'chrome',14)
        for i in range(4):
            a=i*TAU/4+TAU/8; o=V((math.cos(a),0,math.sin(a)))*.068
            cyl(o+V((0,B*.16,0)),o+V((0,B*.62,0)),.012,'dark',8)
        for t,m in((.16,'steel'),(.39,'panel3'),(.62,'steel')): box((0,B*t,0),(.14,.026,.14),m,.009)
        cyl((0,B*.62,0),(0,B*.70,0),.052,'dark',20)
        lathe((0,B*.70,0),Y,[(.044,0),(.05,.02),(.03,.06),(.004,B*.30),(0,B*.30)],'steel',16)
        bundle([(.05,.05,-.05),(.11,B*.35,-.06),(.04,B*.66,-.04)],.01)

def low1():              # a plated shin with a broad foot
    with new('low1',True):
        joint((0,0,0),.07,X,'chrome','rust'); strut((0,0,0),(0,B*.93,0),.032)
        curved((0,B*.40,0),(0,0,1),(.096,.22,.092),70,62,'panel2',.014,trim='panel3')
        piston((0,B*.12,-.075),(0,B*.82,-.04),.022)
        box((0,B*.96,0),(.17,.05,.13),'dark',.016)
        for x in(-.055,0,.055): cyl((x,B*.965,.05),(x*1.5,B*1.005,.15),.022,'steel',10,r2=.006)
        ball((0,B*.93,0),.05,'chrome',14,7)

def low2():              # somebody's arm, walking on its fingers
    with new('low2',True):
        joint((0,0,0),.064,X); strut((0,0,0),(0,B*.72,0),.028)
        with at((0,B*.36,0),frame(Y,Z)): loft([(-.16,.045,.04,3),(-.10,.062,.056,3.4),(.12,.05,.046,3.4),(.16,.032,.03,3)],'panel',22,2,.006)
        for z in(B*.56,B*.64): ring((0,z,0),Y,.028,.046,.016,'dark',20)
        joint((0,B*.74,0),.048,X,'chrome','rust')
        for i in range(3):
            a=i*TAU/3+1.57; o=V((math.cos(a),0,math.sin(a)))
            m=V((0,B*.86,0))+o*.135; t=V((0,B*1.0,0))+o*.095
            strut(V((0,B*.75,0))+o*.035,m,.018,'dark',False); ball(m,.026,'chrome',10,5); cyl(m,t,.019,'steel',10,r2=.005)

def armour():
    with new('plate'):   # bolted on when it finds more than it is missing
        curved((0,-.07,0),(0,1,.1),(.24,.11,.20),52,50,'panel3',.018)
        for x in(-.08,.08): cyl((x,-.04,0),(x,.06,0),.012,'steel',8)

def hauler():
    "the top half of a robot, dragging itself on its arms"
    with new('hauler'):  # pivot: its middle
        # what is left of its lower half, dragged along behind
        vertebrae([(0,-.38,-.98),(0,-.30,-.70),(0,-.16,-.44),(0,-.02,-.17),(0,.10,-.02)],.075,11)
        with at((0,-.41,-1.06),frame(Y,Z)): loft([(-.09,.10,.08,3),(-.02,.19,.12,3.4),(.07,.15,.09,3)],'dark',24,3,.006)
        slab((0,-.30,-1.08),(0,1,-.2),.30,.22,.03,'panel',.3,up=Z,trim='panel3')
        for s,e in((-1,V((-.34,-.46,-1.30))),(1,V((.20,-.47,-1.42)))):
            joint((s*.20,-.42,-1.08),.065,Z,'chrome','rust'); strut((s*.20,-.42,-1.08),e,.032,'dark'); joint(e,.048,X)
        strut((-.34,-.46,-1.30),(-.30,-.48,-1.66),.022)
        with at((0,.16,.06),frame((0,.35,1),-Z)):
            loft([(-.16,.11,.08,3),(-.06,.22,.14,4),(.10,.27,.15,4),(.18,.16,.11,3)],'dark',28,3,.008)
        slab((.10,.25,.17),(.3,.5,1),.22,.24,.03,'panel',.25,trim='panel3'); slab((-.15,.24,.14),(-.5,.6,1),.15,.18,.025,'rust',.3)
        slab((0,.37,-.02),(0,1,-.4),.34,.20,.028,'panel2',.25,up=Z)
        for s in(-1,1):
            joint((s*.30,.20,.08),.085,Z,'chrome','rust')
            for i in range(3): tube([(s*.04,.20,.0-i*.07),(s*.24,.14,-.02-i*.07),(s*.20,-.03,-.04-i*.08)],.017,'steel',5,8)
        lathe((0,.09,.24),(0,-.1,1),[(0,0),(.07,0),(.082,.03),(.082,.06),(.05,.06),(0,.04)],'steel',26); lathe((0,.084,.29),(0,-.1,1),[(.048,0),(.02,.028),(0,.03)],'glow',18,ang=70)
        bundle([(0,-.12,-.32),(.18,-.30,-.52),(.08,-.42,-.80),(-.10,-.45,-.98)],.025,3,.05)
        bundle([(-.05,-.15,-.40),(-.24,-.34,-.55),(-.22,-.44,-.78)],.02,3,.04)

def hhead():
    with new('hhead'):   # pivot: the top of its chest. One staring eye in a cracked skull
        vertebrae([(0,0,0),(0,.08,.07),(0,.10,.14)],.045,4)
        with at((0,.13,.20)):
            with at((0,0,0),frame(Z,Y)): loft([(-.10,.07,.07,2.4),(-.02,.12,.11,2.6),(.07,.10,.09,3),(.10,.07,.06,3)],'panel3',26,3,.008)
            eye((0,.015,.13),(0,-.05,1),.066,1)
            for i in range(6): box(((i-2.5)*.027,-.085,.06),(.015,.05,.022),'steel',.002)
            box((0,-.125,.04),(.17,.035,.08),'dark',.01,R=rot('X',12))

def fist():
    with new('fist',True):   # a heavy forearm that ends in knuckles
        joint((0,0,0),.085,X,'chrome','rust'); strut((0,0,0),(0,B*.62,0),.048)
        with at((0,B*.62,0),frame(Y,Z)): loft([(-.18,.062,.055,4),(-.06,.115,.10,4),(.12,.14,.12,4),(.17,.10,.09,4)],'panel',24,2,.012)
        box((0,B*.86,0),(.24,.09,.18),'dark',.028)
        for i in range(4):
            x=-.09+i*.06; cyl((x,B*.88,.06),(x,B*1.0,.09),.028,'steel',12); cyl((x,B*1.0,.09),(x,B*1.03,.02),.024,'dark',10)
        stripes((0,B*.55,.125),.2,.07,.012,5)

def wheelbody():
    "a scrounged engine riding inside a wheel"
    with new('wheelbody'):   # pivot: the axle
        cyl((-.28,0,0),(.28,0,0),.065,'steel',22,.01)
        for s in(-1,1):
            box((s*.24,.02,0),(.11,.24,.24),'dark',.035); slab((s*.31,.04,0),(s,.2,0),.26,.26,.028,'panel',.3)
            strut((s*.24,.12,-.02),(s*.20,.42,-.10),.035,'dark',False); joint((s*.20,.42,-.10),.055,X)
        cyl((-.24,.44,-.10),(.24,.44,-.10),.085,'rust',26,.012)
        for x in(-.14,0,.14): ring((x,.44,-.10),X,.082,.10,.028,'dark',28)
        for s in(-1,1): strut((s*.14,.44,-.10),(s*.14,.68,.04),.024,'steel',False); joint((s*.14,.68,.04),.034,X)
        cyl((-.14,.68,.04),(.14,.68,.04),.034,'dark',16)
        cyl((.1,.50,-.16),(.17,.86,-.30),.022,'dark',12); cyl((-.1,.50,-.16),(-.17,.80,-.30),.022,'dark',12)
        bundle([(.18,.40,-.05),(.34,.26,-.16),(.28,.02,-.10)],.018)

def whead():
    with new('whead'):
        vertebrae([(0,0,0),(0,.05,.08),(0,.02,.17)],.038,4)
        with at((0,.03,.24)):
            box((0,0,0),(.24,.10,.11),'panel2',.026)
            for x in(-.065,.065): eye((x,0,.075),(0,0,1),.043,1)
            for i in range(5): lathe(((i-2)*.045,-.055,.02),(0,-1,.5),[(.016,0),(0,.07)],'steel',8)

def wheel():
    with new('wheel'):   # pivot: the axle
        torus((0,0,0),X,.50,.085,'rubber',48,12)
        for i in range(26):
            a=i*TAU/26; box((0,math.sin(a)*.575,math.cos(a)*.575),(.16,.05,.055),'black',.006,R=rot('X',-math.degrees(a)))
        for s in(-1,1): ring((s*.06,0,0),X,.40,.455,.035,'steel',48)
        for i in range(6):
            a=i*TAU/6; d=V((0,math.sin(a),math.cos(a)))
            strut(d*.07,d*.43,.026,'dark' if i%2 else 'steel',False)
        for i in range(3):
            a=i*TAU/3+.4; box((0,math.sin(a)*.43,math.cos(a)*.43),(.15,.07,.16),'panel3',.012,R=rot('X',-math.degrees(a)))

def blade_arm():
    with new('bladearm',True):   # a forearm that is one long hooked blade
        joint((0,0,0),.07,X,'chrome','rust'); strut((0,0,0),(0,B*.34,0),.032)
        o=[V((-.04,B*.30)),V((.07,B*.36)),V((.15,B*.70)),V((.10,B*1.05)),V((-.07,B*1.18)),V((.035,B*.92)),V((.03,B*.66)),V((-.04,B*.48))]
        side(o,0,.032,'steel',(),.008)
        box((0,B*.34,0),(.08,.09,.12),'panel3',.014)
