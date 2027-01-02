# Curved pieces on top of kit.py: lofts, shells that follow a surface, plates that wrap a limb.
import kit
from kit import *
def S(x): return 1 if x>=0 else -1
def sup(t,rx,ry,p):
    c,s=math.cos(t),math.sin(t); return V((rx*S(c)*abs(c)**(2/p),ry*S(s)*abs(s)**(2/p)))
def interp(pts,t):
    "smooth curve through (t, value...) rows"
    if t<=pts[0][0]: return pts[0][1:]
    for i,(a,b) in enumerate(zip(pts,pts[1:])):
        if t<=b[0]:
            h=b[0]-a[0]; u=(t-a[0])/h; z=pts[i-1] if i else a; w=pts[i+2] if i+2<len(pts) else b; o=[]
            for k in range(1,len(a)):
                m0=(b[k]-z[k])/((b[0]-z[0]) or 1)*h; m1=(w[k]-a[k])/((w[0]-a[0]) or 1)*h
                if (b[k]-a[k])*(a[k]-z[k])<=0 and i: m0=0
                if (w[k]-b[k])*(b[k]-a[k])<=0 and i+2<len(pts): m1=0
                o.append((2*u**3-3*u*u+1)*a[k]+(u**3-2*u*u+u)*m0+(-2*u**3+3*u*u)*b[k]+(u**3-u*u)*m1)
            return o
    return pts[-1][1:]
def loft(secs,mat,n=28,k=1,bev=.003,ang=40,caps=True):
    "sections (z, rx, ry, p, cx, cy) along Z of the frame; k smooth steps between each"
    secs=[tuple(s)+(4,0,0)[len(s)-3:] for s in secs]; rows=[]; n=2*(min(n,int(11+max(max(s[1],s[2]) for s in secs)*210))//2)
    if kit.LITE: n=2*min(4,n//2); k=1
    if kit.GAME: w=max(max(s[1],s[2]) for s in secs); n=2*(min(n,int(8+w*120))//2); k=min(k,1 if w<.04 or len(secs)>4 else 2)
    if k>1:
        zs=[]
        for a,b in zip(secs,secs[1:]): zs+=[a[0]+(b[0]-a[0])*i/k for i in range(k)]
        for z in zs+[secs[-1][0]]: rows.append((z,*interp(secs,z)))
    else: rows=secs
    bm=bmesh.new(); R=[]
    for z,rx,ry,p,cx,cy in rows:
        R.append([bm.verts.new((*(sup((i+.5)*TAU/n,rx,ry,p)+V((cx,cy))),z)) for i in range(n)])
    for a,b in zip(R,R[1:]):
        for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
    if caps: bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
    return kit._add(kit._bm(bm),mat,None,bev,1,ang)
def shell(f,mat,t=.009,nu=12,nv=8,u=(-1,1),v=(-1,1),r=.35,lift=0,bev=.0025,inside=None,ang=40):
    "a plate that follows the surface f(u,v), with rounded corners. inside: a point it wraps round"
    nu=max(2,round(nu*.78)) if nu>4 else nu; nv=max(2,round(nv*.75)) if nv>3 else nv
    if kit.GAME: nu=max(2,round(nu*.7)) if nu>4 else min(nu,3); nv=max(1,round(nv*.7))
    if kit.LITE: nu=max(2,round(nu*.5)) if nu>4 else min(nu,2); nv=max(1,round(nv*.5))
    uc,uh,vc,vh=(u[0]+u[1])/2,(u[1]-u[0])/2,(v[0]+v[1])/2,(v[1]-v[0])/2; F=[];B=[]; bm=bmesh.new(); ins=V(inside or (0,0,0))
    for j in range(nv+1):
        ra,rb=[],[]
        for i in range(nu+1):
            a,b=2*i/nu-1,2*j/nv-1; a,b=a*math.sqrt(1-r*b*b/2),b*math.sqrt(1-r*a*a/2); p,n=norm(f,uc+uh*a,vc+vh*b,ins)
            ra.append(bm.verts.new(p+n*(lift+t))); rb.append(bm.verts.new(p+n*lift))
        F.append(ra);B.append(rb)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((F[j][i],F[j][i+1],F[j+1][i+1],F[j+1][i])); bm.faces.new((B[j][i],B[j+1][i],B[j+1][i+1],B[j][i+1]))
    E=[(0,i) for i in range(nu)]+[(j,nu) for j in range(nv)]+[(nv,i) for i in range(nu,0,-1)]+[(j,0) for j in range(nv,0,-1)]
    for (a,b),(c,d) in zip(E,E[1:]+E[:1]): bm.faces.new((F[a][b],B[a][b],B[c][d],F[c][d]))
    return kit._add(kit._bm(bm),mat,None,min(bev,t*.35),1,ang)
def norm(f,a,b,ins=V((0,0,0))):
    e=1e-3; p=V(f(a,b)); du=V(f(a+e,b))-V(f(a-e,b)); dv=V(f(a,b+e))-V(f(a,b-e)); n=du.cross(dv).normalized()
    return p,(n if n.dot(p-V(ins))>0 else -n)
def seam(f,uv,lift=.009,ins=(0,0,0),r=.0016,k=5):
    "a dark joint line drawn along a curved plate"
    if kit.LITE: return
    if kit.GAME: k=min(k,3)
    Q=[]
    for a,b in zip(uv,uv[1:]):
        for i in range(k): t=i/k; Q.append((a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t))
    Q.append(uv[-1]); P=[]; N=[]
    for a,b in Q: p,n=norm(f,a,b,V(ins)); P.append(p+n*(lift+r*.1)); N.append(n)
    if kit.GAME:   # a flat ribbon just off the plate
        bm=bmesh.new(); W=[]
        for i,(p,n) in enumerate(zip(P,N)):
            t=P[min(i+1,len(P)-1)]-P[max(i-1,0)]; x=t.cross(n).normalized()*r; p=p+n*.0011; W.append((bm.verts.new(p+x),bm.verts.new(p-x),n))
        for (a,b,n),(c,d,_) in zip(W,W[1:]): bm.faces.new((a,c,d,b)) if (c.co-a.co).cross(b.co-a.co).dot(n)>0 else bm.faces.new((a,b,d,c))
        me=bpy.data.meshes.new('m'); bm.to_mesh(me); bm.free(); return kit._add(me,'slot',ang=60)
    sweep(P,r,'slot',4,False)
def bolts(f,uv,mat='steel',r=.0055,lift=.009,ins=(0,0,0),n=6):
    if kit.LITE: return
    for a,b in uv:
        p,q=norm(f,a,b,V(ins)); lathe(p+q*(lift-.001),q,[(r,0),(r,r*.7),(r*.75,r),(0,r)],mat,n,ang=25)
def slats(f,mat,n,u,v,lift=.009,t=.006,gap=.45,ins=None,nu=4,back='black'):
    "louvers let into a curved plate: a dark field with raised bars, stacked along v"
    if kit.LITE: shell(f,back,.003,2,1,u,v,.1,lift-.0004,0,ins); return
    shell(f,back,.0012,nu,2,u,v,.1,lift-.0004,0,ins); h=(v[1]-v[0])/n
    for i in range(n): a=v[0]+h*(i+gap/2); shell(f,mat,t,nu,1,(u[0]*.94+u[1]*.06,u[1]*.94+u[0]*.06),(a,a+h*(1-gap)),0,lift,.0012,ins)
def wrap(L,rs,span,z,keel=0,flat=1,out=1):
    "surface round the Z axis of the frame, facing its +Y. rs: (v, radius) rows over v -1 to 1"
    def f(u,v):
        a=math.radians(span/2)*u; r=interp(rs,v)[0]; k=1+keel*max(0,1-abs(u)*2.2)
        return (math.sin(a)*r*out,math.cos(a)*r*flat*k,z[0]+(z[1]-z[0])*(v+1)/2*1.0)
    return f
def dome(c,pole,up,R,su,sv):
    "part of an ellipsoid round c, centred on pole; R=(side, along up, out)"
    F=frame(pole,up); c=V(c); su,sv=math.radians(su),math.radians(sv)
    def f(u,v):
        a,b=u*su,v*sv; return c+F@V((math.sin(a)*math.cos(b)*R[0],math.sin(b)*R[1],math.cos(a)*math.cos(b)*R[2]))
    return f
class limb:
    "frame with +Z from a to b and +Y towards up; L is the length"
    def __init__(s,a,b,up=Z):
        a,b=V(a),V(b); s.L=(b-a).length; s.c=at(a,frame(b-a,up))
    def __enter__(s): s.c.__enter__(); return s.L
    def __exit__(s,*a): s.c.__exit__()
def bone(L,r0,rm,r1,mat='steel',n=16,z0=0):
    "a cast strut with swollen ends along Z"
    if kit.LITE: return lathe((0,0,z0),Z,[(0,0),(r0,0),(rm,L*.25),(rm,L*.75),(r1,L),(0,L)],mat,n,ang=40)
    return lathe((0,0,z0),Z,[(0,0),(r0*.8,0),(r0,.006),(r0,L*.07),(rm*1.1,L*.2),(rm,L*.32),(rm,L*.68),(rm*1.1,L*.8),(r1,L*.93),(r1,L-.006),(r1*.8,L),(0,L)],mat,n,ang=40)
def pad(c,d,r,h,mat='steel',n=20,bolt=True):
    "a turned joint cap with a bolt in it"
    d=V(d).normalized(); c=V(c); lathe(c,d,[(0,0),(r,0),(r,h*.55),(r*.9,h*.75),(r*.62,h*.8),(r*.58,h*.62),(0,h*.62)],mat,n,ang=30)
    if bolt: lathe(c+d*h*.6,d,[(r*.34,0),(r*.34,h*.35),(r*.24,h*.5),(0,h*.5)],'dark',6,ang=25)
def hose(pts,r=.008,mat='rubber',n=8,k=5,ends=True):
    if kit.GAME: k=min(k,4 if r<.003 else 3)
    if kit.LITE: k=2; ends=False
    P=spline(pts,k); sweep(P,r,mat,n)
    if ends:
        for a,b in((P[0],P[1]),(P[-1],P[-2])): d=(b-a).normalized(); cyl(a,a+d*r*2.2,r*1.5,'steel',6,.001)
def gaiter(pts,r,mat='rubber',n=14,k=8,deep=.24):
    if kit.LITE: k=2; deep=0
    P=spline(pts,k); m=len(P)-1; return sweep(P,lambda t:r*(1-deep*(round(t*m)%2)),mat,n)
