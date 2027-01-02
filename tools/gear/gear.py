# The rope gun's tips, the launcher on his right hand, the belt hooks and the plug in his chest, in the
# style of his body (tools/robot): cut pale plates with a black edge, a dark skeleton, a little burnt orange.
# Built by make.py. Every part is drawn in the axes of the thing it belongs to.
from shapes import *
from panels import *
import kit
XZ=Matrix(((1,0,0),(0,0,-1),(0,1,0)))      # an XY outline laid flat: (x, z), thickness along y
def flat(o,w,h):
    "a flat surface round o: u runs along w, v along h"
    o,w,h=V(o),V(w),V(h); return lambda u,v:o+w*u+h*v
def bar(P,size,mat,up=X,ang=30,bev=0):
    "a forged bar along points: size is (half width along up, half height) or a function of 0..1"
    P=[V(p) for p in P]; bm=bmesh.new(); R=[]; up=V(up)
    for i,p in enumerate(P):
        t=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); a=(up-t*up.dot(t)).normalized(); b=t.cross(a)
        w,h=size(i/(len(P)-1)) if callable(size) else size; c=.36   # cut corners
        R.append([bm.verts.new(p+a*x*w+b*y*h) for x,y in((1,-1+c),(1,1-c),(1-c,1),(-1+c,1),(-1,1-c),(-1,-1+c),(-1+c,-1),(1-c,-1))])
    for r,s in zip(R,R[1:]):
        for i in range(8): bm.faces.new((r[i],r[(i+1)%8],s[(i+1)%8],s[i]))
    bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); return kit._add(kit._bm(bm),mat,None,bev,1,ang)
def nut(c,d,r,h=None,mat='steel'): h=h or r*.7; return lathe(c,d,[(0,0),(r,0),(r,h*.8),(r*.86,h),(0,h)],mat,6,ang=25)
def bolts_(ps,d,r=.006,mat='steel'):
    for p in ps: nut(p,d,r,None,mat)

# ---------------- tips: the fold of the loop lies round the pin, its ends running back along -Z ----------------
def shackle():
    "what every tip is held by: two cheeks over the fold, a pin through it, and a collar in front"
    for s in(-1,1):
        f=flat((0,s*.041,-.022),(.078,0,0),(0,0,.092)); I=(0,0,-.02)
        panel(f,[(-.62,-1),(.62,-1),(1,-.60),(1,.42),(.74,.98),(-.74,.98),(-1,.42),(-1,-.60)],'bone',.012,holes=[slot((-.58,-.52),.012,.034,-28),slot((.58,-.52),.012,.034,28)],ins=I,corner=.004,rim=.007)
        dots(f,[(-.62,.62),(.62,.62),(-.74,-.10),(.74,-.10)],.012,I,.0032); ink(f,[(-.95,.20),(-.34,.20),(-.20,.44)],.012,I,.0012); ink(f,[(.95,.20),(.34,.20),(.20,.44)],.012,I,.0012)
        lathe((0,s*.050,-.045),(0,s,0),[(0,0),(.027,0),(.027,.005),(.022,.008),(0,.008)],'dark',20); nut((0,s*.056,-.045),(0,s,0),.016,.011,'chrome')
        # a folded lip ties each cheek to the block in front
        bar([(-.046,s*.046,.040),(-.046,s*.046,.082)],(.010,.006),'steel',Y); bar([(.046,s*.046,.040),(.046,s*.046,.082)],(.010,.006),'steel',Y)
    cyl((0,-.06,-.045),(0,.06,-.045),.0085,'chrome',12)
    with at((0,0,.046)): loft([(0,.050,.040,5),(.006,.056,.046,5),(.030,.056,.046,5),(.040,.046,.042,4)],'dark',20,1,.003)
    for s in(-1,1): bolts_([(s*.050,0,.066)],(s,0,0),.010,'steel')
    lathe((0,0,.084),Z,[(.030,0),(.044,0),(.044,.006),(.040,.008)],'steel',24)
    lathe((0,0,.092),Z,[(.030,0),(.048,0),(.050,.002),(.050,.014),(.048,.016),(.030,.016)],'ochre',24,mod=lambda i:1 if i%2 else .955,ang=20)
def ram():
    part('Ram'); shackle()
    cyl((0,0,.10),(0,0,.19),.021,'chrome',16); lathe((0,0,.106),Z,[(.02,0),(.040,0),(.040,.010),(.02,.010)],'dark',20)
    part('RamHead',pos=(0,0,.160))    # slides back onto its spring as it hits
    with at((0,0,.160)):
        helix((0,0,-.046),(0,0,.004),.031,.0062,3.4,'steel',6,14)
        o8=rot('Z',22.5)
        with at((0,0,0),o8):
            lathe((0,0,0),Z,[(0,0),(.040,0),(.056,.010),(.060,.026),(.088,.050),(.098,.062)],'dark',8,ang=20)
            lathe((0,0,.062),Z,[(0,0),(.098,0),(.104,.006),(.104,.062),(.096,.072),(0,.072)],'steel',8,ang=20)
        for i in range(8):   # a pale plate on each flat, one of them orange
            a=i*TAU/8; d=V((math.cos(a),math.sin(a),0)); t=V((-d.y,d.x,0)); f=flat(d*.0958+V((0,0,.092)),t*.040,(0,0,.026))
            panel(f,[(-.86,-1),(.86,-1),(.86,.5),(.5,1),(-.86,1)] if i%2 else [(-.86,-1),(.86,-1),(.86,1),(-.5,1),(-.86,.5)],'ochre' if i in(1,5) else 'bone',.007,ins=(0,0,.09),edge=.003,corner=.003,holes=[blob((.0,.0),.0052)] if i%2==0 else [])
        # the face: a waffle of hardened studs inside a rim
        for x in(-1,0,1):
            for y in(-1,0,1): box((x*.046,y*.046,.143),(.038,.038,.022),'steel',.002,taper=(.5,.5))
        for i in range(8): a=i*TAU/8; bolts_([(math.cos(a)*.087,math.sin(a)*.087,.133)],Z,.0062,'chrome')
def coil(c,n,w,h,pitch,mat='glass'):
    for i in range(n):
        z=c[2]+(i-(n-1)/2)*pitch
        with at((c[0],c[1],z)): loft([(-pitch*.5,w*.93,h*.93,3.4),(-pitch*.25,w,h,3.4),(pitch*.25,w,h,3.4),(pitch*.5,w*.93,h*.93,3.4)],mat,18,1,0,ang=70,caps=i in(0,n-1))
def magnet():
    part('Magnet'); shackle()
    with at((0,0,.106)): loft([(0,.034,.034,3),(.012,.050,.038,4),(.030,.058,.036,5)],'dark',18,1,.002)
    U=[(-.066,0,.290),(-.066,0,.206)]+[(-math.cos(a)*.066,0,.206-math.sin(a)*.062) for a in[math.pi*i/10 for i in range(1,10)]]+[(.066,0,.206),(.066,0,.290)]
    bar(U,(.034,.026),'red',Y)
    for s in(-1,1):
        bar([(s*.066,0,.290),(s*.066,0,.330)],(.0345,.0265),'steel',Y); bar([(s*.066,0,.286),(s*.066,0,.293)],(.037,.029),'slot',Y); bar([(s*.066,0,.327),(s*.066,0,.334)],(.031,.023),'chrome',Y)
        for z in(.196,.246): 
            with at((s*.066,0,z)): loft([(-.003,.038,.046,4),(.003,.038,.046,4)],'black',18,1,.001)
        coil((s*.066,0,.221),4,.034,.042,.0108)
        for t in(-1,1): hose([(s*.020,t*.030,.100),(s*.034,t*.056,.125),(s*.050,t*.056,.166),(s*.062,t*.042,.196)],.0055)
    for s in(-1,1):   # a cast saddle over the bend, with a plate on it
        f=flat((0,s*.033,.150),(.058,0,0),(0,0,.034)); panel(f,[(-.55,-1),(.55,-1),(1,-.2),(.78,.62),(.34,1),(-.34,1),(-.78,.62),(-1,-.2)],'bone',.009,ins=(0,0,.15),holes=[blob((0,-.05),.011,10)],corner=.003,edge=.0035); nut((0,s*.036,.148),(0,s,0),.009,.007,'chrome')
    part('MagnetGlow',pos=(0,0,.170))    # lit while it pulls
    lathe((0,0,.166),Z,[(0,0),(.020,0),(.022,.004),(.015,.011),(0,.013)],'glow',16,ang=70)
    for s in(-1,1): [box((s*.066+k*.0365,0,.262),(.003,.030,.016),'glow',0) for k in(-1,1)]; [box((s*.066,k*.0455-k*.0015-k*.0085,.262),(.030,.003,.016),'glow',0) for k in(-1,1)]
def charge():
    part('Charge'); shackle()
    C=.205; R=.083
    lathe((0,0,.106),Z,[(0,0),(.036,0),(.044,.010),(.060,.026),(.064,.034),(0,.034)],'dark',16,ang=25)
    for a,b in((.06,1),(-1,-.06)):   # two halves of the shell, in flat facets
        k=5; z0,z1=(C+R*.13,C+R) if a>0 else (C-R,C-R*.13); P=[]
        for i in range(k+1):
            z=z0+(z1-z0)*(i/k if a>0 else i/k); q=(z-C)/R; P.append((R*1.06*math.sqrt(max(0,1-q*q)),z-C))
        lathe((0,0,C),Z,([(0,P[0][1])] if P[0][0]>.001 else [])+P+([(0,P[-1][1])] if P[-1][0]>.001 else []),'red',12,ang=12)
    lathe((0,0,C),Z,[(.070,-.014),(.0905,-.014),(.093,-.011),(.093,-.006),(.088,-.004)],'dark',24,ang=30); lathe((0,0,C),Z,[(.088,.004),(.093,.006),(.093,.011),(.0905,.014),(.070,.014)],'dark',24,ang=30)
    for i in range(4):
        a=i*TAU/4+.785; d=V((math.cos(a),math.sin(a),0)); box(d*.092+V((0,0,C)),(.022,.014,.040),'steel',.003,R=Matrix.Rotation(a+math.pi/2,3,'Z')); nut(d*.098+V((0,0,C)),d,.008,.006,'chrome')
    # contact horns: each has a glowing cap
    H=[(0,0,1)]+[(math.cos(i*TAU/4),math.sin(i*TAU/4),.72) for i in range(4)]+[(math.cos(i*TAU/4),math.sin(i*TAU/4),-.62) for i in range(4)]
    for h in H:
        d=V(h).normalized(); p=V((0,0,C))+d*R; lathe(p-d*.006,d,[(0,0),(.020,0),(.020,.007),(.013,.011),(.011,.026),(0,.026)],'dark',10,ang=25)
    for s in(-1,1):
        f=dome((0,0,C),(s*.60,s*.62,.50),Z,(.089,.089,.089),24,20); panel(f,[(-1,-.5),(-.5,-1),(1,-1),(1,.5),(.5,1),(-1,1)],'bone',.005,0,ins=(0,0,C),edge=.003,corner=.003,step=.016)
    part('ChargeGlow',pos=(0,0,C))       # blinks, faster and faster
    lathe((0,0,C),Z,[(.088,-.005),(.0905,-.004),(.0905,.004),(.088,.005)],'glow',24)
    for h in H:
        d=V(h).normalized(); p=V((0,0,C))+d*(R+.018); lathe(p,d,[(0,0),(.0115,0),(.0115,.005),(.007,.011),(0,.013)],'glow',10,ang=60)

# ---------------- the launcher: +Z out of his fist, his palm's back is -Y, the two strands lie at x = +-.037 ----------------
RZ=.285            # where the guide ring sits, out. The game slides it in by up to .11
HX,HY=.034,-.118   # the jaws' hinges
LY,LZ=.140,.300    # the limbs' hinges
def arc(r0,r1,a0,a1,n=12,f=.004): return sector(r0,r1,a0,a1,f,n)
def launcher():
    part('Mount')
    for s in(-1,1):
        bar([(s*.072,-.058,.046),(s*.072,-.064,.068),(s*.058,-.094,.080),(s*.040,-.116,.082)],(.010,.011),'steel',X); nut((s*.082,-.062,.060),(s,0,0),.011,.007,'chrome')
        cyl((s*.024,-.122,.040),(s*.024,-.122,.090),.0165,'dark',14); ring((s*.024,-.122,.088),Z,.013,.0190,.010,'steel',16)
    box((0,-.120,.066),(.100,.030,.030),'dark',.005); box((0,-.060,.064),(.130,.018,.010),'dark',.003)
    f=sheet((-1,-.4,.4,1),(-1,1),[[(-.060,-.110,.020),(-.040,-.146,.014),(.040,-.146,.014),(.060,-.110,.020)],[(-.056,-.114,.088),(-.036,-.144,.094),(.036,-.144,.094),(.056,-.114,.088)]]); I=(0,-.09,.05)
    panel(f,[(-.92,-.7),(-.6,-1),(.6,-1),(.92,-.7),(.92,.5),(.6,1),(-.6,1),(-.92,.5)],'bone',.008,holes=[slot((-.15,-.40),.030,.010),slot((-.15,.10),.030,.010)],folds=(-.4,.4),ins=I,rim=.007,corner=.004); dots(f,[(-.66,.6),(.66,.6),(-.66,-.62),(.66,-.62)],.008,I,.003)
    # the air bottle that drives it, slung beside the rails, with its valve and hose
    with at((-.074,-.150,0)):
        lathe((0,0,-.030),Z,[(0,0),(.012,.0),(.026,.010),(.031,.026),(.031,.112),(.026,.126),(.012,.134),(0,.134)],'ochre',20,ang=35)
        for z in(.002,.074): ring((0,0,z),Z,.0305,.0355,.010,'dark',20); bar([(.028,.006,z),(.052,.018,z)],(.006,.006),'dark',Z)
        lathe((0,0,.104),Z,[(0,0),(.014,0),(.014,.010),(.009,.012),(.009,.020),(0,.020)],'chrome',12); cyl((-.016,0,.118),(.016,0,.118),.0042,'chrome',8); hose([(0,0,.122),(.018,-.014,.126),(.046,-.016,.104),(.060,.000,.086)],.0058)
        f=lambda u,v:V((-math.cos(u*.8+.5)*.0325,-math.sin(u*.8+.5)*.0325,.038+.022*v)); panel(f,[(-1,-1),(1,-1),(1,.6),(.6,1),(-1,1)],'bone',.003,ins=(0,0,.038),corner=.003,edge=.0025,step=.014)
    # the lamps' strip, on the side that is up when he aims
    f=sheet((-1,0,1),(-1,1),[[(.058,-.092,.016),(.058,-.114,.012),(.048,-.138,.016)],[(.058,-.092,.100),(.058,-.114,.104),(.048,-.138,.100)]]); I=(0,-.12,.05)
    panel(f,[(-1,-.8),(-.7,-1),(.7,-1),(1,-.7),(1,.8),(.6,1),(-.7,1),(-1,.7)],'bone',.007,ins=I,corner=.004,rim=.006); box((.052,-.112,.058),(.010,.026,.060),'dark',.002)
    for i in range(3): lathe((.0630,-.109,.030+i*.028),X,[(0,0),(.0112,0),(.0112,.005),(.0082,.006)],'dark',12)
    for i in range(3):
        part('Lamp%d'%i,pos=(.0675,-.109,.030+i*.028)); lathe((.0675,-.109,.030+i*.028),X,[(0,0),(.0084,0),(.007,.006),(0,.009)],'glow',12,ang=70)
    part('Mid')      # the rails' middle stage
    for s in(-1,1): cyl((s*.024,-.122,.078),(s*.024,-.122,.172),.0130,'steel',12); ring((s*.024,-.122,.170),Z,.0098,.0160,.008,'dark',14)
    part('Slide')
    for s in(-1,1): cyl((s*.024,-.122,.160),(s*.024,-.122,.272),.0098,'chrome',12)
    box((0,-.126,.285),(.092,.030,.048),'dark',.005)
    for s in(-1,1):
        cyl((s*HX,HY,.252),(s*HX,HY,.318),.0095,'chrome',12); [ring((s*HX,HY,z),Z,.008,.0155,.008,'steel',14) for z in(.256,.314)]
        bar([(s*.022,-.134,LZ-.014),(s*.022,-.152,LZ)],(.005,.014),'steel',X)
    cyl((-.032,-LY,LZ),(.032,-LY,LZ),.0075,'chrome',12)
    f=sheet((-1,-.4,.4,1),(-1,1),[[(-.050,-.136,.264),(-.030,-.146,.262),(.030,-.146,.262),(.050,-.136,.264)],[(-.050,-.136,.306),(-.030,-.146,.290),(.030,-.146,.290),(.050,-.136,.306)]])
    for s,n in((1,'JawA'),(-1,'JawB')):
        part(n,pos=(s*HX,HY,RZ))
        a=lambda x:x if s>0 else 180-x
        def sec(r0,r1,lo,hi,k=12): return arc(r0,r1,*sorted((a(lo),a(hi))),k)
        plate(sec(.092,.118,-66,86),.040,'dark',bev=.002,c=(0,0,RZ)); plate(sec(.090,.096,-54,80),.052,'steel',bev=.0015,c=(0,0,RZ))
        # its arm back to the hinge
        bar([(s*HX,HY,RZ),(s*.062,-.104,RZ),(s*.082,-.070,RZ)],(.019,.011),'steel',Z); ring((s*HX,HY,RZ),Z,.0095,.0165,.044,'steel',16)
        for z,k in((RZ+.0205,1),(RZ-.0205,-1)):
            plate(sec(.099,.126,-44,18),.007,'bone',bev=.0015,c=(0,0,z)); plate(sec(.097,.128,-46,20),.004,'slot',bev=.0005,c=(0,0,z-k*.002)); plate(sec(.099,.124,26,70),.006,'panel',bev=.0015,c=(0,0,z)); plate(sec(.097,.126,24.5,71.5),.004,'slot',bev=.0005,c=(0,0,z-k*.002))
        f=lambda u,v,s=s:V((s*math.cos(math.radians(-13+30*u))*.118,math.sin(math.radians(-13+30*u))*.118,RZ+.017*v)); panel(f,[(-1,-1),(1,-1),(1,.4),(.8,1),(-1,1)],'ochre' if s<0 else 'bone',.007,ins=(0,0,RZ),folds=(-.34,.34),corner=.003,edge=.003,step=.02)
        for t in(-30,8,50): b=math.radians(a(t)); bolts_([(math.cos(b)*.112,math.sin(b)*.112,RZ+.024)],Z,.0055,'steel')
        # the two halves meet at the far side: a hook on one, a catch on the other
        if s>0:
            box((.012,.122,RZ),(.034,.022,.036),'dark',.003); [bar([(.0+k*.022,.118,LZ-.012),(.0+k*.022,LY+.010,LZ)],(.005,.014),'steel',X) for k in(-1,1)]; cyl((-.032,LY,LZ),(.032,LY,LZ),.0075,'chrome',12)
        else: box((-.024,.121,RZ),(.018,.014,.026),'ochre',.003)
    part('Limb',pos=(0,0,0))   # points along +Y from its hinge; leaves of spring steel, a pulley at the end
    L=.255; c=lambda t:V((0,L*t,.034*t*t+.020*max(0,t-.72)**2*12))
    for k,(a,b,m) in enumerate(((0,1,'steel'),(0,.80,'dark'),(0,.58,'steel'))): bar([c(a+(b-a)*i/8)+V((0,0,-.0105*k)) for i in range(9)],lambda t,k=k:(.0235-.008*t,.0048),m,X)
    bar([(0,-.008,-.010),(0,.056,-.008)],(.029,.020),'dark',X); cyl((-.0185,0,0),(.0185,0,0),.016,'steel',14)
    f=sheet((-1,0,1),(-1,0,1),[[(-.033,.020,.006),(0,.020,.018),(.033,.020,.006)],[(-.029,.095,.014),(0,.095,.026),(.029,.095,.014)],[(-.020,.172,.030),(0,.172,.036),(.020,.172,.030)]]); panel(f,[(-1,-1),(1,-1),(1,.4),(.5,1),(-.5,1),(-1,.4)],'bone',.007,ins=(0,.08,-.1),folds=(0,),vf=(0,),corner=.003,edge=.0035,holes=[blob((.42,-.42),.007),slot((-.42,-.1),.007,.030)]); ink(f,[(-.9,.16),(.9,.16)],.007,(0,.08,-.1),.0012)
    for q in(.186,.204): bar([c(q/L)+V((0,0,.007)),c(q/L)+V((0,0,-.016))],(.022,.005),'dark',X)
    e=c(1)
    for s in(-1,1): plate([V(p) for p in fillet([V((-.018,-.030)),V((.014,-.030)),V((.016,.020)),V((.006,.030)),V((-.012,.026))],.004)],.005,'ochre',c=(s*.0165,e.y,e.z),R=Matrix(((0,0,1),(0,1,0),(-1,0,0))))
    lathe((-.012,e.y+.008,e.z),X,[(0,0),(.018,0),(.018,.004),(.012,.008),(.012,.016),(.018,.020),(.018,.024),(0,.024)],'chrome',14); [nut((s*.019,e.y+.008,e.z),(s,0,0),.008) for s in(-1,1)]
    part('Sled')     # pushes on the back of the tip; open on the side the cable leaves by
    plate(arc(.088,.108,-236,56,26),.018,'steel',bev=.002); plate(arc(.092,.112,-205,25,20),.008,'dark',bev=.001,c=(0,0,-.010))
    for a in(-150,-30,-90): b=math.radians(a); box((math.cos(b)*.096,math.sin(b)*.096,.013),(.020,.014,.012),'rubber',.002,R=Matrix.Rotation(b+math.pi/2,3,'Z'))
    for s in(-1,1): cyl((s*.024,-.122,-.016),(s*.024,-.122,.016),.0145,'dark',12); bar([(s*.024,-.122,0),(s*.020,-.100,0)],(.008,.010),'steel',Z)
    for a in(56,-90): b=math.radians(a); d=V((math.cos(b),math.sin(b),0)); ring(d*.116 if a>0 else d*.140,X,.005,.011,.010,'chrome',12)
    bar([(0,-.108,0),(0,-.132,0)],(.006,.008),'dark',Z)

# ---------------- the belt ----------------
import json
RC=.0333
def belt(places):
    part('Hook')       # the cable lies along X, two strands deep: middles at z .030 and .100
    P=[(0,.058,-.014),(0,.020,-.019),(0,-.020,-.017),(0,-.046,-.002),(0,-.058,.028),(0,-.060,.066),(0,-.057,.104),(0,-.044,.136),(0,-.018,.154),(0,.010,.159),(0,.032,.157)]
    bar(spline(P,3),lambda t:(.0165-.004*max(0,t-.6)*2.5,.0125+.0055*math.sin(math.pi*min(1,t*1.15))-.005*max(0,t-.75)*4),'ochre',X)
    bar([(0,.026,.158),(0,.040,.160)],(.0135,.0085),'steel',X)
    for s in(-1,1):    # a rib forged along each side
        bar([V(p)+V((s*.0135,0,0)) for p in spline(P[1:9],3)],(.004,.0055),'steel',X)
    f=flat((0,.004,-.030),(.052,0,0),(0,.074,0)); I=(0,0,-.1)
    box((0,.0,-.046),(.070,.060,.030),'dark',.005); panel(f,[(-.55,-1),(.55,-1),(1,-.55),(1,.62),(.66,1),(-.66,1),(-1,.62),(-1,-.55)],'bone',.010,ins=I,rim=.007,corner=.004,holes=[slot((-.64,.0),.010,.040),slot((.64,.0),.010,.040)]); bolts_([(x*.034,y,-.021) for x in(-1,1) for y in(-.046,.050)],Z,.0068,'steel')
    for s in(-1,1):
        bar([(s*.0125,.046,-.020),(s*.0125,.064,-.006)],(.0045,.013),'steel',X)       # the latch's ears
        bar([(s*.022,-.040,-.022),(s*.060,-.056,-.012)],(.006,.010),'steel',Z); bar([(s*.014,-.050,.142),(s*.062,-.056,.142)],(.006,.0065),'steel',Z)
        cyl((s*.060,-.056,-.016),(s*.060,-.056,.150),.0060,'chrome',10); nut((s*.060,-.056,.147),Z,.0095,.007,'steel')
    cyl((-.020,.062,-.005),(.020,.062,-.005),.0058,'chrome',10)
    lathe((.036,.084,-.026),(0,1,0),[(0,-.012),(.0105,-.012),(.0105,0),(.008,.002)],'dark',12)
    part('HookLamp',pos=(.036,.084,-.026)); lathe((.036,.085,-.026),Y,[(0,0),(.0080,0),(.007,.006),(0,.009)],'glow',12,ang=70)
    part('Latch',pos=(0,.062,-.005))
    with at((0,.062,-.005)):
        bar([(0,0,0),(0,-.004,.050),(0,-.010,.110),(0,-.014,.152),(0,-.012,.174)],lambda t:(.0095,.0050+.002*(1-t)),'steel',X)
        f=sheet((-1,1),(-1,0,1),[[(-.017,.008,.014),(.017,.008,.014)],[(-.015,.003,.082),(.015,.003,.082)],[(-.012,-.005,.146),(.012,-.005,.146)]]); panel(f,[(-1,-1),(1,-1),(1,.7),(.5,1),(-.5,1),(-1,.7)],'bone',.006,ins=(0,-.2,.08),vf=(0,),corner=.002,edge=.003,holes=[slot((0,.05),.012,.044)])
        helix((-.016,0,0),(.016,0,0),.0098,.0026,5,'chrome',5,10); cyl((-.0085,0,0),(.0085,0,0),.0105,'steel',12)
    part('Roll')       # a grooved roller under both strands, about Z
    r=lambda z:.0165-.0085*max(0,1-((z)/.030)**2)**.5*1.0+.0
    prof=[(0,-.013),(.019,-.013)]
    for c in(.030,.100): prof+=[(.0215,c-.034),]+[(.0235-.0125*math.sqrt(max(0,1-(t/.030)**2)),c+t) for t in(-.030,-.022,-.012,0,.012,.022,.030)]
    prof+=[(.0215,.134),(.019,.141),(0,.141)]; lathe((0,0,0),Z,prof,'rubber',16,mod=lambda i:1 if i%2 else .93,ang=30)
    for z in(-.008,.136): lathe((0,0,z),Z,[(.006,-.003),(.0205,-.003),(.0205,.003),(.006,.003)],'steel',14)
    box((.0,.0125,-.0125),(.006,.010,.004),'ochre',0)
    part('Bar')        # in his hips' axes: a curved rail the hooks sit on
    Q=[V(p)+V((0,0,-.052)) for p in places]; Q=[Q[0]+V((.090,.012,-.045))]+Q+[Q[-1]+V((-.090,-.012,-.045))]
    S=spline(Q,6)
    for dy in(-.018,.018): bar([p+V((0,dy,0)) for p in S],(.0085,.0085),'steel' if dy>0 else 'dark',Y)
    for i in range(1,len(S)-1):       # links between the rails
        t=(S[i+1]-S[i-1]).normalized()
        if min((S[i]-V(q)-V((0,0,-.052))).length for q in places)>.055 and i%2: box(S[i],(.020,.052,.020),'dark',.003,R=frame(t,Y)@rot('Y',90))
    for s,(a,b) in((1,(Q[1],(.135,.03,.045))),(-1,(Q[3],(-.135,.03,.045)))):
        a=V(a); m=(a+V(b))/2+V((s*.03,-.01,.01)); sweep(spline([tuple(a),tuple(m),b],6),.013,'dark',12); ball(b,.022,'steel',14,7)
    for i in range(3):                # a lead to each hook's motor
        q=V(places[i]); hose([q+V((-.02,-.034,-.058)),q+V((-.05,-.085,-.07)),V((q.x*.6,q.y-.09,.13)),V((q.x*.35,-.02,.07))],.0055)
def plug():
    part('Ring')       # the plug in his chest: the cable goes in along Y and out at the top, on to his head
    lathe((0,0,0),Y,[(.034,-.076),(.041,-.076),(.044,-.070),(.044,-.050),(.040,-.046),(.040,.046),(.044,.050),(.044,.070),(.041,.076),(.034,.076)],'steel',24,ang=30)
    lathe((0,0,0),Y,[(.040,-.030),(.053,-.030),(.056,-.026),(.056,-.006),(.053,-.002),(.040,-.002)],'dark',22,mod=lambda i:1 if i%2 else .95,ang=20)
    lathe((0,0,0),Y,[(.040,.006),(.050,.006),(.052,.008),(.052,.018),(.050,.020),(.040,.020)],'ochre',24)
    for y in(-.060,.060): ring((0,y,0),Y,.043,.050,.010,'dark',24)
    for s in(-1,1):    # over-centre levers hold it shut
        bar([(s*.054,-.058,0),(s*.060,-.020,0),(s*.060,.030,0),(s*.054,.060,0)],(.013,.005),'steel',Z); f=sheet((-1,1),(-1,0,1),[[(s*.064,-.040,-.016),(s*.064,-.040,.016)],[(s*.067,.005,-.016),(s*.067,.005,.016)],[(s*.062,.046,-.013),(s*.062,.046,.013)]]); panel(f,[(-1,-1),(1,-1),(1,.6),(.4,1),(-.4,1),(-1,.6)],'bone',.006,ins=(0,0,0),vf=(0,),corner=.003,edge=.003)
        cyl((s*.056,-.058,-.017),(s*.056,-.058,.017),.006,'chrome',10)
    bar([(0,0,-.040),(0,-.004,-.075),(-.040,0,-.100),(-.110,0,-.135)],(.026,.012),'dark',Y); nut((0,.0,-.050),Z,.014); ball((-.120,0,-.145),.020,'steel',14,7)

# ---------------- the shield on his left forearm: X to a side, Y up, Z to the front ----------------
def leaf(P,z,t,mat,ins=(0,0,-.3),**k):
    "a flat leaf: its outline in metres, its face at z"
    w=max(abs(p[0]) for p in P); h=max(abs(p[1]) for p in P); f=flat((0,0,z),(w,0,0),(0,h,0)); panel(f,[(x/w,y/h) for x,y in P],mat,t,ins=ins,**k); return lambda x,y:(x/w,y/h),f
def chevrons(x0,x1,y0,y1,n,z,lean=.05):
    "burnt orange bars across a dark field"
    box(((x0+x1)/2,(y0+y1)/2,z),(x1-x0,y1-y0,.004),'black',0)
    s=(x1-x0)/n
    for i in range(n):
        a=x0+s*i+s*.12; b=a+s*.5
        plate([V((a,y0+.004)),V((b,y0+.004)),V((min(b+lean,x1),y1-.004)),V((min(a+lean,x1),y1-.004))],.004,'ochre',bev=0,c=(0,0,z+.003))
def shield():
    part('Core')
    O=[(-.118,-.30),(-.080,-.335),(.080,-.335),(.118,-.30),(.118,.285),(.082,.325),(-.082,.325),(-.118,.285)]
    u,f=leaf(O,.020,.016,'bone',rim=.012,corner=.008,edge=.006,holes=[slot((0,.43),.125,.022),slot((-.62,-.60),.016,.060),slot((.62,-.60),.016,.060)])
    dots(f,[u(x*.098,y) for x in(-1,1) for y in(-.27,-.13,.05,.27)],.016,(0,0,-.3),.0042); ink(f,[u(-.10,.215),u(.10,.215)],.016,(0,0,-.3),.0016); ink(f,[u(-.10,.060),u(-.05,.060),u(-.03,.040),u(.03,.040),u(.05,.060),u(.10,.060)],.016,(0,0,-.3),.0016)
    chevrons(-.085,.085,-.255,-.185,4,.037,.030)
    # the boss: what takes the blow
    lathe((0,-.045,.030),Z,[(0,0),(.072,0),(.072,.010),(.060,.020),(.046,.034),(.022,.044),(0,.046)],'steel',8,ang=20)
    for i in range(8): a=i*TAU/8+TAU/16; bolts_([(math.cos(a)*.060,-.045+math.sin(a)*.060,.044)],Z,.0062,'chrome')
    # ribs, hinges and the cradle behind
    for s in(-1,1):
        bar([(s*.070,-.31,.004),(s*.070,.30,.004)],(.010,.010),'dark',X)
        for y in(-.24,-.02,.20): cyl((s*.128,y-.034,0),(s*.128,y+.034,0),.0125,'steel',12); bar([(s*.070,y,.002),(s*.126,y,0)],(.010,.016),'dark',Z)
        cyl((s*.128,-.30,0),(s*.128,.27,0),.0062,'chrome',10)
    for y in(-.15,.10): box((0,y,-.012),(.150,.040,.022),'dark',.004)
    for y in(-.15,.10):
        for s in(-1,1): bar([(s*.060,y,-.016),(s*.066,y,-.050),(s*.050,y,-.088)],(.016,.007),'steel',Y); nut((s*.066,y,-.046),(s,0,0),.012,.007,'chrome')
    for s in(-1,1): cyl((s*.032,-.13,-.026),(s*.032,.08,-.026),.011,'chrome',12); cyl((s*.032,-.05,-.026),(s*.032,.10,-.026),.0155,'dark',14)
    part('Slit',pos=(0,.140,.020)); box((0,.140,.0285),(.118,.016,.006),'glow',0)
    for s,n in((1,'WingA'),(-1,'WingB')):
        part(n)          # from its hinge outward
        O=[(s*.014,-.33),(s*.150,-.27),(s*.215,-.15),(s*.235,.10),(s*.200,.27),(s*.120,.350),(s*.014,.350)]
        if s<0: O=O[::-1]
        m=.125*s; P=[(x-m,y) for x,y in O]; w=max(abs(p[0]) for p in P); h=.35; f=flat((m,0,.012),(w,0,0),(0,h,0)); q=lambda x,y,m=m,w=w:((s*x-m)/w,y/h); I=(0,0,-.4)
        panel(f,[(x/w,y/h) for x,y in P],'panel',.012,ins=I,rim=.011,corner=.010,edge=.006,holes=[slot(q(.060,-.17),.018,.070,0),slot(q(.090,-.16),.018,.070,0),slot(q(.120,-.15),.018,.070,0)])
        ink(f,[q(.02,.20),q(.12,.20),q(.155,.165),q(.155,-.06),q(.13,-.09),q(.02,-.09)],.012,I,.0016); dots(f,[q(.19,.20),q(.205,.10),q(.195,-.13),q(.12,-.25),q(.035,.315),q(.11,.315)],.012,I,.0042)
        f2=flat((s*.085,.055,.024),(.050,0,0),(0,.085,0)); panel(f2,[(-1,-1),(.6 if s>0 else 1,-1),(1,-.6 if s>0 else -1),(1,1),(-.6 if s>0 else -1,1),(-1,.7 if s>0 else 1)],'bone',.008,ins=I,corner=.005,edge=.004); nut((s*.085,.055,.030),Z,.011,.007,'steel')
        # a turned edge of steel that takes the knocks
        bar([(s*.155,-.275,.010),(s*.220,-.150,.010),(s*.241,.10,.010),(s*.205,.275,.010),(s*.122,.358,.010)],(.007,.011),'steel',Z)
        for y in(-.13,.09,.29): cyl((0,y-.030,0),(0,y+.030,0),.0120,'dark',12); bar([(0,y,0),(s*.060,y,-.002),(s*.150,y*.9,-.002)],(.009,.006),'dark',Y)
    part('Top')
    O=[(-.090,.240),(.090,.240),(.100,.400),(.064,.500),(-.064,.500),(-.100,.400)]; f=flat((0,.370,.004),(.100,0,0),(0,.130,0)); q=lambda x,y:(x/.1,(y-.37)/.13)
    panel(f,[q(*p) for p in O],'panel',.011,ins=(0,.37,-.3),rim=.009,corner=.008,edge=.005,holes=[slot(q(0,.43),.075,.014)]); bar([(-.100,.405,.006),(-.064,.507,.006),(.064,.507,.006),(.100,.405,.006)],(.006,.010),'steel',Z); dots(f,[q(-.07,.37),q(.07,.37)],.011,(0,.37,-.3),.004)
    part('Foot')
    O=[(-.090,-.25),(-.098,-.43),(-.040,-.565),(.040,-.565),(.098,-.43),(.090,-.25)]; f=flat((0,-.4075,.004),(.098,0,0),(0,.1575,0)); q=lambda x,y:(x/.098,(y+.4075)/.1575)
    panel(f,[q(*p) for p in O],'panel',.011,ins=(0,-.4,-.3),rim=.009,corner=.008,edge=.005); bar([(-.098,-.435,.006),(-.040,-.572,.006),(.040,-.572,.006),(.098,-.435,.006)],(.006,.011),'steel',Z); ink(f,[q(-.07,-.44),q(0,-.50),q(.07,-.44)],.011,(0,-.4,-.3),.0016); dots(f,[q(-.07,-.39),q(.07,-.39)],.011,(0,-.4,-.3),.004)
