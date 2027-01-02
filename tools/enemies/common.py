# Pieces the enemy robots share. Parts are drawn one at a time, each round its own pivot.
from shapes import *
from kit import parts
import kit
FIXED=set()          # parts drawn straight in the game's axes (limb bones, which run along +Y)

class new:
    "draw a part round its pivot. Body parts: +Z forward, +X the robot's left. bone=True: limb along +Y, +Z the way the joint bends"
    def __init__(s,name,bone=False):
        parts[name]=dict(M=Matrix(),parent=None,axis=None,obs=[]); s.c=into(name)
        if bone: FIXED.add(name)
    def __enter__(s): s.c.__enter__()
    def __exit__(s,*a): s.c.__exit__()

def joint(c,r,axis=X,mat='chrome',cap='dark'):
    "a ball in a fork with bolted caps"
    c=V(c); ax=V(axis).normalized(); ball(c,r,mat,18,9)
    for s in(-1,1): disc(c+ax*s*r*.86,ax,r*.92,r*.28,'steel',20); pad(c+ax*s*r*.98,ax*s,r*.62,r*.36,cap,16)
def strut(a,b,r,mat='steel',bands=True):
    "a cast bone between two points with a collar near each end"
    with limb(a,b,X) as L:
        bone(L,r*1.25,r*.8,r*1.15,mat,14)
        if bands:
            for z in(L*.16,L*.84): ring((0,0,z),Z,r*.9,r*1.55,r*.9,'dark',18)
def piston(a,b,r,mat='dark'):
    "sleeve, rod and an eye at each end"
    a,b=V(a),V(b); m=a.lerp(b,.55); cyl(a,m,r,mat,12); cyl(a,b,r*.52,'chrome',10)
    d=(b-a).normalized(); cyl(m-d*r*.9,m,r*1.22,'steel',12)
    for q in(a,b): ball(q,r*1.15,'steel',10,5)
def bundle(pts,r=.01,n=3,spread=.018,mats=('rubber','rust','black')):
    "a loom of wires along one path"
    for i in range(n):
        o=V((math.cos(i*2.4),math.sin(i*2.4),math.sin(i*1.7)))*spread
        hose([V(p)+(o if 0<j<len(pts)-1 else o*.4) for j,p in enumerate(pts)],r*(1-.2*i),mats[i%len(mats)],6,5,i==0)
def eye(c,d,r,lids=0):
    "a camera lens in a turned housing, lit red"
    d=V(d).normalized(); c=V(c)
    lathe(c-d*r*1.5,d,[(0,0),(r*.9,0),(r*1.18,r*.4),(r*1.18,r*1.2),(r*1.32,r*1.35),(r*1.32,r*1.75),(r*1.05,r*1.85),(r*.92,r*1.5),(r*.8,r*1.45)],'dark',22,ang=30)
    torus(c+d*r*.28,d,r*1.1,r*.1,'steel',24,6); disc(c+d*r*.02,d,r*.82,r*.12,'black',20)
    lathe(c+d*r*.06,d,[(r*.62,0),(r*.5,r*.22),(r*.26,r*.36),(0,r*.4)],'glow',18,ang=70)
    torus(c+d*r*.12,d,r*.72,r*.06,'chrome',24,5)
    if lids:   # a cut steel hood over the top of the lens
        with at(c+d*r*.55,frame(d)): box((0,r*1.12,0),(r*2.3,r*.34,r*.9),'dark',.004,R=rot('X',14))
def vertebrae(pts,r,n,mat='steel'):
    "a spine of n discs along a curve, on a rubber core"
    P=spline(pts,8); gaiter(pts,r*.55,'rubber',12,10,.15)
    for i in range(n):
        k=int((i+.5)/n*(len(P)-1)); d=(P[min(k+1,len(P)-1)]-P[max(k-1,0)]).normalized()
        lathe(P[k]-d*r*.3,d,[(0,0),(r*.8,0),(r,r*.18),(r,r*.4),(r*.75,r*.55),(0,r*.55)],mat,16,ang=40)
        for s in(-1,1):
            side=d.cross(Z); side=side.normalized() if side.length>.1 else X
            cyl(P[k]+side*s*r*.8,P[k]+side*s*r*1.45,r*.16,'dark',8)
def stripes(c,w,h,d,n,mats=('panel3','black'),slant=.0):
    "a hazard band of alternating blocks"
    for i in range(n): box((c[0]-w/2+(i+.5)*w/n,c[1],c[2]),(w/n*.98,h,d),mats[i%2],.002)
def curved(c,pole,R,su,sv,mat='panel',t=.012,v=(-1,1),rnd=.5,bolt=True,trim=None):
    "a domed plate wrapping round c, facing pole"
    f=dome(c,pole,Y if abs(V(pole).normalized().y)<.9 else Z,R,su,sv)
    shell(f,mat,t,14,11,(-1,1),v,rnd,0,min(.004,t*.35),c)
    if bolt: bolts(f,[(-.72,v[0]*.62+v[1]*.38),(.72,v[0]*.62+v[1]*.38),(-.72,v[1]*.72+v[0]*.28),(.72,v[1]*.72+v[0]*.28)],'steel',.0085,t,c)
    if trim: shell(f,trim,.006,8,3,(-.75,.75),(v[0]*.5+v[1]*.5-.1,v[0]*.5+v[1]*.5+.12),.25,t,.002,c)
    return f
def slab(c,pole,w,h,t=.016,mat='panel',chamfer=.28,up=Y,bolts_=True,rib=True,trim=None,taper=1.0):
    "a flat cut plate with clipped corners, facing pole: armour rather than a shell"
    R=frame(pole,up); c=V(c); k=min(w,h)*chamfer; a,b=w/2,h/2; a2=a*taper
    O=[V((-a2+k,-b)),V((a2-k,-b)),V((a2,-b+k)),V((a,b-k)),V((a-k,b)),V((-a+k,b)),V((-a,b-k)),V((-a2,-b+k))]
    plate(O,t,mat,(),min(.006,t*.35),c,R)
    n=R@Z
    if bolts_:
        for x,y in((-1,-1),(1,-1),(1,1),(-1,1)): lathe(c+R@V((x*(a*.72 if y>0 else a2*.72),y*b*.70,t*.45)),n,[(.011,0),(.011,.007),(.007,.011),(0,.011)],'steel',6,ang=25)
    if rib: box(c+R@V((0,0,t*.5)),(w*.10,h*.62,t*.7),'dark',.004,R=R)
    if trim: box(c+R@V((0,b*.42,t*.5)),(w*.66,h*.12,t*.55),trim,.003,R=R)

def tracks(half,length,r,width,mat='panel'):
    "a pair of crawler tracks under a low hull, standing on the floor"
    for s in(-1,1):
        x=s*half
        loop=[]
        for i in range(9): a=math.pi/2+math.pi*i/8; loop.append(V((-length/2+math.cos(a)*r,r+math.sin(a)*r)))
        for i in range(9): a=-math.pi/2+math.pi*i/8; loop.append(V((length/2+math.cos(a)*r,r+math.sin(a)*r)))
        inner=[V((p.x*.9,r+(p.y-r)*.68)) for p in loop]
        side(loop,x,width,'rubber',[inner],.006)
        for z in(-length/2,0,length/2):
            disc((x,r,z),X,r*.62,width*.8,'dark',24); pad((x+s*width*.42,r,z),(s,0,0),r*.3,r*.16,'steel',16)
        for i in range(int(length/.07)+1):
            z=-length/2+i*length/int(length/.07)
            for y in(.012,r*2-.012): box((x,y,z),(width*1.12,.026,.04),'black',.003)
        slab((x+s*width*.62,r*1.55,0),(s,.25,0),length*.9,r*.9,.022,mat,.25,rib=False)
    box((0,r*1.5,0),(half*2-width,r*1.1,length*.7),'dark',.03)
