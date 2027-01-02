# The assembler: factory arms on a turntable bolted to the floor, with two small ones that weld.
from common import *

def build():
    base(); core(); beam('armu',2.3,.15); beam('arml',2.1,.115); beam('toolu',.8,.052); beam('tooll',.8,.045,True); claw(); saw(); blade(); hammer(); magnet()

def base():
    with new('base'):    # pivot: the floor
        lathe((0,0,0),Y,[(0,0),(1.05,0),(1.03,.07),(.94,.15),(.70,.16),(.66,.20),(0,.20)],'dark',8,ang=20)
        ring((0,.19,0),Y,.72,.88,.05,'panel',48,.01)
        for i in range(24):
            a=i*TAU/24; p=V((math.cos(a)*.80,.22,math.sin(a)*.80))
            box(p,(.06,.022,.15),'panel3' if i%2 else 'black',.003,R=rot('Y',90-math.degrees(a)))
        for i in range(8):
            a=i*TAU/8+.39; p=V((math.cos(a)*.96,0,math.sin(a)*.96))
            cyl(p+Y*.09,p+Y*.17,.06,'steel',6,.008); cyl(p+Y*.16,p+Y*.21,.032,'rust',10)
        for i in range(7):   # the looms it feeds from, and parts it has not used yet
            a=i*TAU/7+.3; far=1.5+.35*math.sin(i*2.3); b=a+.45*math.sin(i*1.7)
            P=[(math.cos(a)*.55,.30,math.sin(a)*.55),(math.cos(a)*.98,.22,math.sin(a)*.98),(math.cos(a)*1.25,.05,math.sin(a)*1.25),(math.cos(b)*far,.045,math.sin(b)*far)]
            bundle(P,.05,2,.05)
            p=V((math.cos(b)*far,.07,math.sin(b)*far))
            if i%3==0: curved(p-Y*.12,(.2,1,.1),(.20,.15,.17),52,48,('panel','panel2','rust')[i//3],.018)
            elif i%3==1: strut(p,p+V((.28,.02,.16)),.04); joint(p,.07,Y)
            else: ring(p,(.1,1,.2),.07,.15,.07,'steel',24)

def core():
    with new('core'):    # pivot: the floor; it turns to watch
        lathe((0,.18,0),Y,[(0,0),(.56,0),(.58,.05),(.52,.24),(.44,.30),(0,.30)],'dark',40)
        for i in range(30):
            a=i*TAU/30; box((math.cos(a)*.565,.23,math.sin(a)*.565),(.035,.06,.05),'steel',.004,R=rot('Y',-math.degrees(a)))
        cyl((0,.46,0),(0,1.0,0),.25,'steel',32,.01)
        for y in(.56,.70,.84): ring((0,y,0),Y,.24,.31,.05,'dark',40,.008)
        for i in range(4):
            a=i*TAU/4+.78; o=V((math.cos(a),0,math.sin(a))); piston(o*.46+Y*.46,o*.30+Y*.98,.05)
            curved(o*.16+Y*.74,o,(.20,.25,.20),44,50,'panel' if i%2 else 'panel2',.022,rnd=.4)
        with at((0,1.15,.03)):
            loft([(-.24,.17,.12,3),(-.12,.28,.18,3.4),(.14,.27,.17,3.4),(.24,.18,.12,3)],'dark',32,3,.008)
            curved((0,.03,-.03),(0,1,-.1),(.34,.24,.33),58,56,'panel',.022,trim='panel2')
            eye((-.03,.0,.33),(0,-.12,1),.125,1); eye((.19,.06,.25),(.2,0,1),.05); eye((.17,-.09,.26),(.15,-.2,1),.032); eye((-.22,-.06,.23),(-.3,-.1,1),.045)
            for s in(-1,1): pad((s*.30,-.03,.0),(s,0,0),.10,.06,'steel',28)
            cyl((.16,.18,-.14),(.25,.58,-.24),.009,'dark',8,r2=.003); ball((.25,.58,-.24),.02,'rust',8,5)
        for s in(-1,1):
            bundle([(s*.30,.30,-.30),(s*.62,.72,-.36),(s*.50,1.12,-.24),(s*.20,1.20,-.18)],.035,3,.04)

def beam(name,L,w,tip=False):
    "a cast box beam with holes through its cheeks, a ram along the side the elbow points"
    with new(name,True):
        ball((0,0,0),w*1.02,'chrome',24,12); joint((0,0,0),w*.92,X,'chrome','rust')
        for s in(-1,1):
            holes=[]; n=4 if L>1 else 3
            for i in range(n):
                y=L*(.20+.62*i/(n-1)); holes.append([V((math.cos(t)*w*.36,y+math.sin(t)*L*.052)) for t in (i_*TAU/14 for i_ in range(14))])
            outline=fillet([V((-w*.95,L*.05)),V((w*.95,L*.05)),V((w*.68,L*.95)),V((-w*.68,L*.95))],w*.4,4)
            # drawn in XY then turned so it faces along X: x of the outline runs along Z
            side([V((-p.x,p.y)) for p in outline],s*w*.72,w*.26,'panel' if L>1 else 'panel2',[[V((-p.x,p.y)) for p in h] for h in holes],w*.06)
        for t in(.10,.36,.62,.88): cyl((-w*.72,L*t,0),(w*.72,L*t,0),w*.24,'dark',12)
        cyl((0,L*.05,-w*.35),(0,L*.95,-w*.35),w*.20,'dark',10)
        piston((0,L*.07,w*1.25),(0,L*.55,w*1.05),w*.36); ball((0,L*.9,w*.7),w*.2,'steel',10,5); cyl((0,L*.55,w*1.05),(0,L*.9,w*.7),w*.13,'chrome',10)
        bundle([(w*1.0,L*.03,-w*.8),(w*1.7,L*.30,-w*1.3),(w*1.2,L*.70,-w*1.0),(w*.5,L*.96,-w*.4)],w*.17,3,w*.16)
        if L>1:
            for s in(-1,1):
                for i in range(5): box((s*w*.88,L*.44+i*w*.34,0),(w*.08,w*.30,w*1.2),'panel3' if i%2 else 'black',.003)
        if tip:
            cyl((0,L*.9,0),(0,L,0),w*.9,'steel',14); lathe((0,L,0),Y,[(w*.6,0),(w*.4,w*.8),(w*.12,w*1.9),(0,w*1.9)],'rust',12); ball((0,L+w*2.0,0),w*.3,'glow',8,5)

def claw():
    w=.13
    with new('claw0',True):   # pivot: the wrist, reaching along +Y
        ball((0,0,0),w*1.15,'chrome',22,11); cyl((0,0,0),(0,w*1.9,0),w*.92,'dark',24,.012)
        ring((0,w*1.5,0),Y,w*.9,w*1.2,w*.35,'panel3',32); cyl((0,w*1.9,0),(0,w*2.3,0),w*.6,'steel',20)
        for i in range(3):
            a=i*TAU/3; o=V((math.cos(a),0,math.sin(a)))
            k=V((0,w*3.0,0))+o*w*2.3; t=V((0,w*5.4,0))+o*w*.55
            strut(V((0,w*1.8,0))+o*w*.5,k,w*.33,'steel',False); joint(k,w*.5,Y.cross(o))
            tube([k,k.lerp(t,.4)+o*w*.6,k.lerp(t,.75)+o*w*.4,t],lambda u:w*(.42-.38*u),'dark',6,10)
            piston(V((0,w*1.2,0))+o*w*1.05,k.lerp(t,.25)+o*w*.25,w*.2)

def saw():
    w=.13
    with new('claw1',True):
        ball((0,0,0),w*1.15,'chrome',22,11); cyl((0,0,0),(0,w*1.8,0),w*.85,'dark',24,.012)
        ring((0,w*1.4,0),Y,w*.82,w*1.15,w*.35,'panel3',32)
        for s in(-1,1): box((s*w*.5,w*2.6,0),(w*.28,w*2.0,w*.9),'panel2',.012)
        curved((0,w*3.2,0),(0,0,1),(w*.7,w*2.3,w*2.35),32,62,'panel',.016,bolt=False)

def blade():
    w=.13
    with new('blade',True):   # pivot: its axle, along X
        cyl((-.022,0,0),(.022,0,0),w*1.75,'steel',40,.004)
        for s in(-1,1):
            pad((s*.022,0,0),(s,0,0),w*.6,w*.4,'dark',20); ring((s*.024,0,0),X,w*1.05,w*1.2,.008,'rust',36)
        for i in range(16):
            a=i*TAU/16; box((0,math.sin(a)*w*1.88,math.cos(a)*w*1.88),(.03,w*.34,w*.42),'dark',.004,R=rot('X',-math.degrees(a)+28))

def hammer():
    w=.13
    with new('claw2',True):
        ball((0,0,0),w*1.15,'chrome',22,11); cyl((0,0,0),(0,w*2.4,0),w*.8,'dark',24,.012)
        box((0,w*3.4,0),(w*3.6,w*2.2,w*2.4),'panel',.035)
        for s in(-1,1):
            box((s*w*2.0,w*3.4,0),(w*.5,w*2.5,w*2.7),'dark',.02)
            stripes((0,w*3.4,s*w*1.23),w*3.2,w*.8,.02,6)
        lathe((0,w*4.5,0),Y,[(w*.9,0),(w*.5,w*1.2),(0,w*1.2)],'steel',10)

def magnet():
    w=.13
    with new('claw3',True):
        ball((0,0,0),w*1.15,'chrome',22,11); cyl((0,0,0),(0,w*2.0,0),w*.6,'dark',20)
        cyl((0,w*1.9,0),(0,w*3.1,0),w*3.0,'panel3',40,.03); ring((0,w*3.15,0),Y,w*2.1,w*2.85,w*.35,'dark',44); disc((0,w*3.12,0),Y,w*1.1,w*.3,'rust',30)
        for i in range(3):
            a=i*TAU/3; o=V((math.cos(a),0,math.sin(a)))
            tube([V((0,w*.8,0))+o*w*.6,V((0,w*1.3,0))+o*w*2.2,V((0,w*2.0,0))+o*w*2.5],w*.16,'rubber',6,8)
        for i in range(8):
            a=i*TAU/8; ball((math.cos(a)*w*2.5,w*1.9,math.sin(a)*w*2.5),w*.2,'chrome',10,5)
