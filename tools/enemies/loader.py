# The loader: a heavy lifter on reversed knees, with a pile-driver for one arm and a claw for the other.
from common import *
LEG=(.5,.6)

def build():
    hips(); torso(); head(); ram(); ramhead(); claw(); thigh(); shin(); foot()

def hips():
    with new('hips'):
        with at((0,0,0),frame(X,Y)): pass
        cyl((-.34,0,0),(.34,0,0),.115,'dark',28,.012)
        for s in(-1,1):
            ring((s*.30,0,0),X,.11,.17,.10,'steel',32,.008); pad((s*.36,0,0),(s,0,0),.10,.05,'rust',24)
            curved((s*.22,.02,0),(s*.2,.2,1),(.15,.14,.19),48,46,'panel',.018)
            bundle([(s*.14,.08,-.14),(s*.30,.02,-.24),(s*.34,-.14,-.12)],.02)
        lathe((0,.06,0),Y,[(.19,0),(.22,.02),(.22,.07),(.18,.09),(.17,.14),(0,.14)],'steel',36)
        for i in range(10):
            a=i*TAU/10; ball((math.cos(a)*.215,.105,math.sin(a)*.215),.018,'dark',8,5)
        box((0,-.10,.07),(.20,.14,.07),'panel2',.015)

def torso():
    with new('torso'):   # pivot: the turntable on the hips
        # a boiler of a body, hunched forward
        with at((0,0,0),frame(Y,-Z)):
            loft([(0,.20,.17,4),(.08,.32,.27,6),(.12,.40,.31,8),(.56,.55,.36,8),(.70,.53,.35,7),(.82,.30,.22,5)],'dark',40,2,.012)
        for s in(-1,1):   # two chest slabs either side of the core
            slab((s*.31,.45,.36),(s*.38,.05,1),.30,.40,.04,'panel',.2,trim='panel3',rib=False,taper=.72)
            slab((s*.31,.78,.10),(s*.28,1,.55),.34,.34,.04,'panel2',.22)
        # the core behind its bars
        lathe((0,.40,.33),Z,[(0,-.02),(.17,-.02),(.19,.02),(.19,.08),(.16,.11),(.135,.11),(.12,.06),(0,.06)],'steel',36)
        lathe((0,.40,.39),Z,[(.11,0),(.09,.03),(.05,.05),(0,.055)],'glow',28,ang=70)
        for x in(-.07,0,.07): tube([(x,.25,.40),(x,.30,.47),(x,.40,.49),(x,.50,.47),(x,.55,.40)],.017,'dark',5,10)
        for i in range(8):
            a=i*TAU/8; ball((math.cos(a)*.165,.40+math.sin(a)*.165,.44),.016,'chrome',8,5)
        # hazard band across the belly
        stripes((0,.17,.315),.50,.075,.05,7); box((0,.105,.29),(.42,.04,.07),'steel',.008)
        # shoulders
        cyl((-.72,.50,0),(.72,.50,0),.085,'steel',24,.01)
        for s in(-1,1):
            ring((s*.56,.50,0),X,.09,.18,.12,'dark',32,.01); ring((s*.63,.50,0),X,.09,.135,.06,'rust',28)
            slab((s*.78,.73,0),(s*.5,1,0),.38,.44,.05,'panel',.2,up=Z,trim='panel3')
            slab((s*.93,.52,0),(s,-.1,0),.36,.24,.035,'panel2',.28,rib=False,taper=.7)
            bundle([(s*.18,.10,-.24),(s*.52,.20,-.30),(s*.62,.40,-.20),(s*.60,.50,-.05)],.026)
        # exhaust stacks and a tank on its back
        for s in(-1,1):
            x=s*.23
            cyl((x,.40,-.38),(x,.92,-.44),.085,'rust',22,.008); cyl((x,.92,-.44),(x*1.05,1.18,-.50),.048,'steel',16); lathe((x*1.05,1.18,-.50),(0,1,-.15),[(.048,0),(.072,.02),(.072,.07),(.05,.07),(.045,.03),(0,.03)],'black',18)
            for z in(.50,.62,.74): ring((x,z,-.38-(z-.4)*.115),Y,.083,.105,.022,'dark',28)
        cyl((-.34,.22,-.34),(.34,.22,-.34),.11,'panel3',28,.015)
        for x in(-.24,.24): ring((x,.22,-.34),X,.105,.122,.03,'dark',28)
        # roll bar over the neck
        for s in(-1,1): tube([(s*.38,.74,-.20),(s*.40,1.02,-.16),(s*.30,1.10,.05),(s*.32,.92,.26),(s*.36,.74,.24)],.028,'dark',6,10)
        cyl((-.34,1.08,-.06),(.34,1.08,-.06),.022,'steel',12)
        for x in(-.22,0,.22): box((x,1.105,-.06),(.08,.025,.035),'glow',.006); box((x,1.08,-.06),(.14,.03,.11),'black',.006)
        lathe((0,.76,.12),Y,[(.17,0),(.18,.03),(.14,.06),(0,.06)],'steel',28)

def head():
    with new('head'):    # pivot: its neck, between the shoulders
        vertebrae([(0,0,0),(0,.07,.03),(0,.11,.10)],.08,3)
        with at((0,.14,.15),rot('X',10)):
            loft([(-.12,.10,.07,3),(-.05,.17,.10,3.6),(.08,.18,.105,4),(.13,.15,.085,3.6)],'dark',30,3,.006)
            slab((0,.125,-.01),(0,1,.12),.38,.30,.035,'panel',.25,up=Z)
            slab((0,.075,.14),(0,.4,1),.40,.075,.03,'dark',rib=False)
            for s in(-1,1): slab((s*.185,0,0),(s,0,0),.24,.16,.025,'panel2',rib=False)
            box((0,-.012,.132),(.25,.05,.018),'black',.005)
            for x,r in((-.062,.036),(.035,.022),(.092,.017)): eye((x,-.012,.165),(0,0,1),r)
            for s in(-1,1): pad((s*.175,-.02,.0),(s,0,0),.055,.04,'steel',22); eye((s*.20,.08,.06),(s*.2,-.1,1),.028)
            for i in range(6): box(((i-2.5)*.036,-.09,.10),(.018,.05,.03),'steel',.003)

def ram():
    with new('ram'):     # pivot: its right shoulder (the robot's right is -X)
        ball((-.04,0,0),.15,'chrome',28,14)
        e=V((-.22,-.32,.05)); strut((-.06,-.03,0),e,.075); joint(e,.12,X,'chrome','rust')
        slab((-.24,-.04,0),(-1,.5,0),.30,.30,.04,'panel',.24,trim='panel3')
        with at(e+V((0,-.02,.06)),rot('X',6)):
            loft([(-.16,.10,.10,3),(-.08,.17,.16,3.6),(.28,.18,.17,3.6),(.36,.15,.14,3)],'dark',32,3,.008)
            slab((0,.23,.10),(0,1,0),.32,.46,.035,'panel',.18,up=Z,trim='panel3')
            for s in(-1,1): slab((s*.205,0,.10),(s,0,0),.40,.24,.025,'panel2',.2,rib=False)
            for z in(-.06,.10,.28): ring((0,0,z),Z,.16,.20,.045,'steel',36,.006)
            for s in(-1,1): piston((s*.19,-.08,-.10),(s*.17,-.10,.40),.042)
        bundle([(-.05,.14,-.08),(-.34,.06,-.16),(-.40,-.24,-.08),(-.30,-.36,.10)],.022)

def ramhead():
    with new('ramhead'): # pivot: the mouth of the ram's sleeve; it slides forward
        cyl((0,0,-.34),(0,0,.30),.082,'chrome',24)
        for z in(.06,.20): ring((0,0,z),Z,.08,.105,.04,'dark',28)
        box((0,0,.40),(.44,.44,.20),'dark',.04)
        for x in(-1,1):
            for y in(-1,1):
                lathe((x*.13,y*.13,.50),Z,[(.07,0),(.07,.03),(.02,.12),(0,.12)],'steel',14)
        for y in(-1,1): stripes((0,y*.235,.40),.44,.04,.20,6)
        box((0,0,.28),(.34,.34,.06),'rust',.012)

def claw():
    with new('claw'):    # pivot: its left shoulder (+X)
        ball((.02,0,0),.12,'chrome',24,12)
        e,h=V((.24,-.36,-.06)),V((.22,-.66,.26)); strut((.03,-.02,0),e,.055); joint(e,.085,X); strut(e,h,.048,'dark'); piston((.10,-.14,-.10),e.lerp(h,.5)+V((0,-.08,-.03)),.032)
        slab(e.lerp(h,.45)+V((.10,.03,-.02)),(1,.4,-.2),.16,.30,.03,'panel2',taper=.65)
        slab((.21,-.04,0),(1,.6,0),.24,.26,.035,'panel',.24)
        d=(h-e).normalized(); cyl(h-d*.03,h+d*.07,.085,'steel',24,.01); ring(h+d*.03,d,.083,.105,.035,'rust',28)
        F=frame(d)
        for i in range(3):
            a=i*TAU/3+.5; o=F@V((math.cos(a),math.sin(a),0))
            k=h+d*.18+o*.15; t=h+d*.36+o*.055
            strut(h+d*.05+o*.06,k,.026,'steel',False); joint(k,.036,d.cross(o)); cyl(k,t,.032,'dark',12,r2=.007)
        bundle([(.05,.08,-.08),(.30,-.10,-.16),(.34,-.40,-.06),(.27,-.60,.16)],.016)

def thigh():
    L=LEG[0]
    with new('thigh',True):
        ball((0,0,0),.125,'chrome',24,12); strut((0,.03,0),(0,L,0),.07)
        for s in(-1,1): piston((s*.095,.08,.05),(s*.095,L-.06,.02),.032)
        slab((0,L*.48,.14),(0,0,1),.24,.34,.035,'panel',.22,trim='panel3',taper=.7)
        bundle([(0,.04,-.10),(.04,L*.5,-.15),(0,L-.03,-.07)],.022)

def shin():
    L=LEG[1]
    with new('shin',True):
        joint((0,0,0),.105,X,'chrome','rust'); strut((0,0,0),(0,L,0),.058)
        for s in(-1,1): piston((s*.08,.08,-.07),(s*.085,L-.08,-.02),.026)
        with at((0,L*.52,.035),frame(Y,Z)): loft([(-.19,.085,.06,3.4),(-.08,.125,.095,4),(.14,.105,.08,4),(.20,.07,.05,3)],'dark',24,2,.008)
        slab((0,L*.50,.17),(0,0,1),.22,.34,.035,'panel',.22,taper=.6)
        slab((0,0,.14),(0,0,1),.17,.16,.04,'panel2',.34,rib=False)
        stripes((0,L*.78,.10),.17,.05,.03,4)

def foot():
    with new('foot'):    # pivot: the ankle
        ball((0,.02,0),.085,'chrome',20,10)
        box((0,-.01,-.01),(.20,.075,.24),'dark',.022)
        for x in(-.085,.085):
            box((x,-.018,.18),(.11,.062,.17),'steel',.016); box((x,.018,.14),(.075,.035,.12),'panel2',.01)
            piston((x*.9,.10,-.03),(x,.02,.15),.02)
        box((0,-.02,-.17),(.14,.055,.10),'rubber',.014)
