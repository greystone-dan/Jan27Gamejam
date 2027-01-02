# The drone: a camera and a gun slung between two ducted fans, with two thin arms hanging under it.
from common import *

def build():
    body(); fan(); arm(); gun(); halo(); rotor(); quad(); qfan(); qsaw()

def body():
    with new('body'):    # pivot: its middle
        ball((0,0,0),.20,'dark',30,16)
        curved((0,0,0),(-.55,.75,-.2),(.235,.235,.235),40,46,'panel',.016,trim='panel2')
        curved((0,0,0),(.55,.75,-.2),(.235,.235,.235),40,46,'panel',.016)
        curved((0,0,0),(0,.1,-1),(.23,.23,.23),46,46,'panel2',.014)
        slab((0,.19,.16),(0,1,.6),.28,.22,.022,'rust',.3,up=Z,taper=.5)    # brow over the lens
        for s in(-1,1):
            slab((s*.175,.09,.16),(s,.5,.45),.10,.22,.016,'dark',up=Z,rib=False,bolts_=False)
            tube([(s*.07,-.13,.16),(s*.12,-.20,.22),(s*.05,-.23,.31)],lambda t:.017-.013*t,'steel',6,6)
        eye((0,-.015,.245),(0,-.1,1),.095,1)
        eye((.135,-.085,.17),(.4,-.3,1),.03); eye((-.14,-.07,.165),(-.4,-.25,1),.022)
        for s in(-1,1):
            strut((s*.17,.04,-.01),(s*.335,.09,-.01),.026,'dark',False)
            c=V((s*.54,.10,0))
            lathe(c-Y*.045,Y,[(.205,0),(.235,.008),(.245,.045),(.235,.085),(.215,.092),(.208,.08),(.205,.045),(.208,.012)],'panel',44,True,ang=40)
            ring(c-Y*.045,Y,.22,.25,.018,'dark',44)
            for i in range(3):
                a=i*TAU/3+.5; cyl(c-Y*.035,c+V((math.cos(a)*.21,-.035,math.sin(a)*.21)),.011,'dark',8)
            cyl(c-Y*.06,c-Y*.01,.05,'steel',20)
            bundle([(s*.14,.10,-.12),(s*.28,.18,-.12),(s*.42,.09,-.10),(s*.52,.03,-.03)],.01)
            joint((s*.115,-.17,.02),.036,X)
        box((0,.02,-.22),(.17,.15,.09),'panel3',.018)
        for i in range(4): box((0,-.03+i*.033,-.27),(.13,.012,.02),'black',.002)
        box((0,.205,-.06),(.035,.02,.16),'glow',.004)
        for s in(-1,1): box((s*.775,.15,0),(.028,.016,.07),'glow',.004)
        vertebrae([(0,-.18,-.04),(0,-.30,-.10),(0,-.40,-.08)],.035,5)
        cyl((.07,.20,-.10),(.13,.52,-.18),.005,'dark',8,r2=.002); ball((.13,.52,-.18),.012,'rust',8,5)
        hose([(.08,.06,-.24),(.14,-.14,-.30),(.04,-.36,-.22),(-.02,-.52,-.20)],.014)

def fan():
    with new('fan'):     # pivot: the hub
        cyl((0,-.02,0),(0,.035,0),.038,'steel',18); ball((0,.035,0),.022,'dark',10,5)
        for i in range(5):
            a=i*360/5
            with at((0,.008,0),rot('Y',a)): box((.115,0,0),(.17,.007,.055),'black',.002,R=rot('X',22))

def arm():
    with new('arm'):     # pivot: its shoulder
        e,h=V((.05,-.24,-.03)),V((.02,-.42,.10))
        strut((0,0,0),e,.018); joint(e,.026,X); strut(e,h,.014,'dark'); ball(h,.026,'chrome',12,6)
        for i in range(3):
            a=i*TAU/3; o=V((math.cos(a),0,math.sin(a)))
            k=h+V((0,-.07,0))+o*.055; cyl(h,k,.011,'steel',8); cyl(k,h+V((0,-.15,0))+o*.015,.010,'dark',8,r2=.002)
        bundle([(.0,0,-.04),(.09,-.16,-.08),(.05,-.36,.04)],.007,2)

def gun():
    with new('gun'):     # pivot: under the belly
        box((0,-.03,.04),(.09,.09,.20),'dark',.018)
        cyl((0,-.03,.12),(0,-.03,.42),.026,'steel',16); cyl((0,-.03,.19),(0,-.03,.30),.04,'panel2',20)
        for i in range(4): ring((0,-.03,.205+i*.026),Z,.039,.05,.01,'dark',22)
        lathe((0,-.03,.40),Z,[(.026,0),(.04,.008),(.04,.05),(.02,.05),(.018,.02),(0,.02)],'black',16)
        cyl((-.07,-.045,.02),(.07,-.045,.02),.05,'rust',20,.008)
        disc((0,.025,.12),Z,.02,.03,'glow',12)

def halo():
    "one wide ring rotor on top, a lamp and a needle gun hung under it"
    with new('halo'):    # pivot: its middle
        y=.20
        lathe((0,y,0),Y,[(.50,0),(.55,.01),(.565,.05),(.55,.09),(.50,.10),(.49,.08),(.48,.05),(.49,.015)],'panel',56,True,ang=40)
        ring((0,y+.05,0),Y,.55,.585,.02,'dark',56)
        for i in range(4):
            a=i*TAU/4+TAU/8; d=V((math.cos(a),0,math.sin(a)))
            cyl(d*.08+V((0,y-.01,0)),d*.50+V((0,y+.02,0)),.018,'dark',10)
            box(d*.545+V((0,y+.105,0)),(.06,.022,.06),'glow',.006)
        for s in(-1,1): stripes((0,y+.105,s*.525),.24,.012,.05,6)
        cyl((0,y-.12,0),(0,y+.03,0),.07,'steel',22)
        lathe((0,-.14,0),Y,[(0,0),(.08,.01),(.15,.07),(.17,.15),(.14,.21),(.08,.23),(0,.23)],'dark',34,ang=50)
        curved((0,-.02,0),(0,.3,-1),(.19,.19,.19),50,44,'panel2',.016)
        eye((0,-.04,.17),(0,-.25,1),.09,1); eye((.11,-.10,.11),(.6,-.5,1),.028)
        vertebrae([(0,-.15,-.02),(0,-.34,-.08),(0,-.52,.0),(0,-.58,.14)],.034,8)
        lathe((0,-.58,.14),(0,.1,1),[(.03,0),(.035,.03),(.008,.22),(0,.22)],'steel',14); ball((0,-.556,.38),.018,'glow',8,5)
        for s in(-1,1): bundle([(s*.10,.0,-.10),(s*.28,-.14,-.10),(s*.10,-.44,-.06)],.012)

def rotor():
    with new('rotor'):
        cyl((0,-.02,0),(0,.05,0),.06,'steel',20); ball((0,.05,0),.035,'dark',12,6)
        for i in range(3):
            with at((0,.01,0),rot('Y',i*120)): box((.27,0,0),(.43,.01,.11),'black',.003,R=rot('X',18)); box((.47,.002,0),(.05,.014,.11),'panel3',.003,R=rot('X',18))

def quad():
    "a cross frame with four little rotors and a saw slung under it"
    with new('quad'):
        box((0,0,0),(.24,.13,.30),'dark',.04)
        slab((0,.08,0),(0,1,0),.22,.28,.025,'panel',.3,up=Z,trim='panel3')
        for i in range(4):
            a=i*TAU/4+TAU/8; d=V((math.cos(a),0,math.sin(a)))
            strut(d*.10,d*.46+V((0,.05,0)),.024,'dark',False)
            p=d*.50+V((0,.05,0)); cyl(p-Y*.05,p+Y*.03,.055,'panel2',22); ring(p-Y*.03,Y,.056,.066,.02,'rust',24)
            box(p+V((0,-.075,0)),(.03,.03,.03),'glow',.006)
            cyl(d*.06-Y*.04,d*.30-Y*.25,.012,'steel',8); ball(d*.30-Y*.25,.022,'rubber',10,5)
        eye((-.05,.0,.17),(0,-.1,1),.05,1); eye((.07,.005,.17),(0,-.1,1),.038,1)
        vertebrae([(0,-.06,-.08),(0,-.16,-.06),(0,-.22,.02)],.03,4)

def qfan():
    with new('qfan'):
        cyl((0,0,0),(0,.035,0),.028,'steel',14)
        for i in range(2):
            with at((0,.02,0),rot('Y',i*180)): box((.14,0,0),(.24,.009,.07),'black',.002,R=rot('X',20)); box((.245,.001,0),(.035,.012,.07),'panel3',.002,R=rot('X',20))

def qsaw():
    with new('qsaw'):    # pivot: its axle, spinning flat
        cyl((0,-.014,0),(0,.014,0),.17,'steel',36,.003); pad((0,-.014,0),(0,-1,0),.06,.035,'dark',20)
        for i in range(14):
            a=i*TAU/14; box((math.cos(a)*.185,0,math.sin(a)*.185),(.05,.02,.03),'dark',.003,R=rot('Y',-math.degrees(a)+30))
