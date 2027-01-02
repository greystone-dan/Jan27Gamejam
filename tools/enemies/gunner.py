# The gunner: a tall hunched frame with a long rifle, bird-jointed shins and one big shoulder plate.
from common import *
LEG=(.48,.52)

def build():
    hips(); torso(); head(); gun(); shoulder(); thigh(); shin(); foot()

def hips():
    with new('hips'):
        with at((0,0,0),frame(Y,Z)): loft([(-.075,.065,.05,3),(-.03,.115,.078,3.2),(.035,.108,.072,3.2),(.072,.055,.042,2.6)],'dark',24,3,.004)
        for s in(-1,1):
            lathe((s*.10,0,0),(s,0,0),[(0,0),(.066,0),(.074,.012),(.074,.04),(.058,.05),(0,.05)],'steel',24)
            bundle([(s*.06,.04,-.06),(s*.15,.02,-.10),(s*.16,-.08,-.06)],.009)
        curved((0,0,0),(0,-.1,1),(.10,.09,.10),48,48,'panel2',.011)
        cyl((0,0,-.06),(0,-.05,-.19),.024,'dark',12); box((0,-.06,-.21),(.09,.07,.06),'rust',.008)
        lathe((0,.05,0),Y,[(.055,0),(.062,.015),(.05,.03),(0,.03)],'steel',20)

def torso():
    with new('torso'):   # pivot: the waist
        vertebrae([(0,-.04,0),(0,.07,-.035),(0,.17,-.045),(0,.25,-.02)],.06,5)
        for s in(-1,1): piston((s*.085,-.04,.02),(s*.14,.27,.02),.017)
        # the block it is built round
        with at((0,.36,0),frame((0,1,.22),-Z)):
            loft([(-.14,.075,.06,3),(-.08,.125,.095,3),(.04,.155,.11,3.2),(.11,.14,.095,3),(.15,.08,.06,2.6)],'dark',28,3,.005)
        # ribs round the front, and the red core they guard
        for s in(-1,1):
            for i,(y,w) in enumerate(((.27,.15),(.33,.185),(.39,.205))):
                P=[(s*.03,y+.05,-.12),(s*w*.8,y+.04,-.07),(s*w,y+.01,.03),(s*w*.75,y-.02,.13),(s*.07,y-.03,.17)]
                sweep(spline(P,5),.0135,'steel',8)
        lathe((0,.35,.085),(0,-.15,1),[(0,0),(.072,0),(.08,.012),(.08,.05),(.068,.062),(.056,.06),(.052,.044),(0,.044)],'steel',28)
        lathe((0,.342,.13),(0,-.15,1),[(.05,0),(.04,.018),(.02,.028),(0,.03)],'glow',22,ang=70)
        for a in(-.022,.022): cyl((-.062,.342+a,.165),(.062,.342+a,.165),.0065,'dark',8)
        # split breast plate above the core
        slab((.075,.43,.17),(.35,.15,1),.17,.15,.022,'panel',trim='panel3')
        slab((-.10,.46,.13),(-.55,.25,1),.11,.10,.018,'dark',rib=False)
        # shoulder yoke
        cyl((-.30,.47,-.02),(.30,.47,-.02),.032,'steel',16)
        for s in(-1,1):
            joint((s*.30,.47,-.02),.052,Z); strut((s*.06,.50,-.06),(s*.26,.49,-.03),.018,'dark')
            bundle([(s*.05,.30,-.10),(s*.17,.36,-.14),(s*.24,.45,-.08),(s*.30,.44,-.04)],.01)
        # ammunition drum on its back, with a belt round to the gun
        c=V((.02,.33,-.19)); cyl(c-X*.09,c+X*.09,.095,'rust',28,.008)
        for s in(-1,1): ring(c+X*s*.062,X,.094,.104,.02,'dark',28); pad(c+X*s*.09,(s,0,0),.045,.022,'steel',20)
        for i in range(12):
            P=spline([(-.08,.30,-.22),(-.20,.28,-.17),(-.26,.33,-.04),(-.24,.34,.08)],4); q=P[int(i/12*(len(P)-1))]
            box(q,(.022,.05,.03),'panel3',.003)
        # aerial mast
        for x,h in((.09,.44),(.135,.30)):
            cyl((x,.44,-.14),(x+.02,.44+h,-.19),.006,'dark',8,r2=.003); ball((x+.02,.44+h,-.19),.011,'rust',8,5)
            for k in range(3): disc((x+.02*(.3+k*.17),.44+h*(.3+k*.17),-.14-.05*(.3+k*.17)),Y,.018-.003*k,.007,'steel',12)
        slab((0,.42,-.15),(0,.25,-1),.22,.18,.018,'panel2')
        joint((0,.52,.03),.036,X)
        for x in(-.045,.045): box((x,.535,-.16),(.06,.022,.026),'glow',.004)      # seen from above
        box((0,.522,-.16),(.17,.02,.05),'dark',.005)

def head():
    with new('head'):    # pivot: where the neck leaves the chest
        vertebrae([(0,0,0),(0,.11,-.035),(0,.23,0),(0,.28,.09)],.038,7)
        bundle([(.04,0,-.02),(.09,.13,-.09),(.07,.27,-.02),(.04,.31,.08)],.008)
        with at((0,.30,.15),rot('X',9)):
            box((0,0,-.02),(.11,.09,.17),'dark',.014)
            box((0,-.002,.075),(.15,.062,.05),'black',.008)      # visor bar
            for x,r in((-.036,.021),(.017,.015),(.052,.012)): eye((x,-.002,.108),(0,-.04,1),r)
            slab((0,.052,.0),(0,1,.12),.13,.24,.018,'panel',.35,up=Z,taper=.6)
            slab((0,.040,.09),(0,.45,1),.18,.05,.014,'dark',rib=False,bolts_=False)
            for s in(-1,1):
                slab((s*.072,-.006,-.01),(s,0,0),.15,.085,.012,'panel2',rib=False)
                tube([(s*.05,-.05,.03),(s*.062,-.085,.09),(s*.02,-.09,.13)],lambda t:.012-.007*t,'steel',6,6)
            for i in range(4): box(((i-1.5)*.022,-.056,.07),(.01,.035,.018),'steel',.002)
            cyl((.07,.03,-.06),(.11,.22,-.12),.0045,'dark',6,r2=.002); ball((.11,.22,-.12),.009,'rust',8,5)

def gun():
    with new('gun'):     # pivot: between the shoulders. Both arms and the rifle, aimed as one
        r0,r1=V((-.33,0,-.02)),V((.33,0,-.02)); e0,e1=V((-.38,-.22,-.03)),V((.33,-.22,.13)); h0,h1=V((-.17,-.22,.15)),V((-.10,-.19,.43))
        for a,e,h,s in((r0,e0,h0,-1),(r1,e1,h1,1)):
            ball(a,.05,'chrome',20,10); strut(a,e,.024); joint(e,.04,X); strut(e,h,.021,'dark')
            piston(a.lerp(e,.25)+V((0,0,-.05)),e.lerp(h,.45)+V((0,-.035,-.02)),.013)
            bundle([a+V((s*.02,-.02,-.04)),e+V((s*.05,.02,-.04)),h+V((0,-.03,-.04))],.007)
            box(h,(.062,.062,.085),'dark',.01)
            for i in range(3): cyl(h+V((-.026+.026*i,-.03,.04)),h+V((-.026+.026*i,-.075,.01)),.009,'steel',8)
        curved(e0.lerp(h0,.5),(-.8,.3,-.2),(.062,.09,.055),70,60,'panel2',.01)
        x,y=-.12,-.13
        box((x,y,.18),(.085,.125,.34),'dark',.012)                       # receiver
        box((x,y+.075,.19),(.06,.035,.28),'panel',.008)
        for s in(-1,1):
            for i in range(4): disc((x+s*.046,y-.02,.07+i*.07),X,.012,.01,'steel',10)
        strut((x,y+.005,.01),(x,y+.02,-.20),.022,'steel',False); box((x,y,-.22),(.06,.15,.04),'rubber',.01)
        cyl((x,y,.34),(x,y,.62),.052,'panel2',22,.008)
        for i in range(6): ring((x,y,.37+i*.044),Z,.05,.062,.016,'dark',24)
        cyl((x,y+.018,.60),(x,y+.018,1.02),.021,'steel',14); cyl((x,y-.032,.60),(x,y-.032,.90),.013,'dark',10)
        for z in(.74,.88): box((x,y-.006,z),(.05,.085,.022),'dark',.005)
        lathe((x,y+.018,.98),Z,[(.021,0),(.038,.01),(.038,.085),(.026,.095),(.012,.095),(.012,.05),(0,.05)],'black',18)
        cyl((x-.03,y-.12,.16),(x+.03,y-.12,.16),.082,'rust',26,.008); pad((x-.032,y-.12,.16),(-1,0,0),.035,.015,'steel',16)
        cyl((x,y+.12,.08),(x,y+.12,.28),.032,'dark',18); cyl((x,y+.12,.28),(x,y+.12,.30),.039,'steel',18); disc((x,y+.12,.302),Z,.022,.006,'glow',14)
        for z in(.11,.23): box((x,y+.092,z),(.026,.04,.022),'steel',.003)
        hose([(x+.04,y,.02),(x+.10,y+.03,.10),(x+.08,y+.01,.30),(x+.03,y-.04,.36)],.009)

def shoulder():
    with new('shield'):  # pivot: its left shoulder. A slab off some larger machine
        slab((.14,.06,0),(1,.5,0),.30,.24,.026,'panel',.24,trim='panel3',rib=False)
        slab((.165,-.09,.01),(1,-.05,.1),.22,.13,.018,'panel2',.3,rib=False,taper=.6)
        for z in(-.06,.06): strut((0,0,z),(.10,.07,z),.012,'dark',False)
        for i in range(3): box((.168,.065-.05*i,.0),(.012,.018,.16-.03*i),'black',.003,R=rot('Z',-63))

def thigh():
    L=LEG[0]
    with new('thigh',True):
        ball((0,0,0),.056,'chrome',20,10); strut((0,.02,0),(0,L-.01,0),.026)
        piston((0,.07,-.06),(0,L-.08,-.04),.019)
        curved((0,L*.44,0),(0,0,1),(.07,.20,.068),68,58,'panel',.012,trim='panel2')
        for z in(.10,L-.08): box((0,z,0),(.085,.028,.062),'dark',.007)
        bundle([(.035,.03,-.03),(.06,L*.4,-.05),(.04,L-.04,-.02)],.008)

def shin():
    L=LEG[1]; k,h,f=V((0,0,0)),V((0,L*.62,-.13)),V((0,L,0))   # the hock stands out behind
    with new('shin',True):
        joint(k,.047,X); strut(k,h,.024); joint(h,.036,X); strut(h,f,.021)
        piston((0,.06,.045),h.lerp(f,.35)+V((0,0,.035)),.015)
        a,b=V((0,.08,-.07)),h.lerp(f,.15)+V((0,0,-.055)); cyl(a,b,.008,'chrome',8); helix(a.lerp(b,.2),b,.021,.0048,8,'steel',5,12); cyl((0,.07,0),a,.01,'dark',8)
        curved((0,L*.24,-.05),(0,-.1,1),(.066,.14,.13),62,52,'panel',.011)
        ball(h,.026,'rust',12,6)

def foot():
    with new('foot'):    # pivot: the ankle, just off the floor
        ball((0,.012,0),.04,'chrome',16,8); box((0,-.008,0),(.09,.038,.09),'dark',.01)
        for a in(-34,0,34):
            d=V((math.sin(math.radians(a)),0,math.cos(math.radians(a)))); m=d*.105+V((0,.012,0)); t=d*.19+V((0,-.025,0))
            strut(d*.035+V((0,-.01,0)),m,.015,'steel',False); ball(m,.019,'dark',10,5); cyl(m,t,.017,'steel',10,r2=.004)
        strut((0,-.01,-.03),(0,-.018,-.13),.014,'dark',False); ball((0,-.02,-.13),.018,'rubber',10,5)
        curved((0,-.005,.04),(0,1,.35),(.062,.06,.07),60,50,'panel2',.008,bolt=False)
