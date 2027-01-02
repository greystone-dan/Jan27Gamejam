# Cut and folded sheet-metal panels: any outline, laid over a curved surface, with holes, folds and a black edge.
import kit
from shapes import *
from mathutils.geometry import delaunay_2d_cdt
def fold(f,us,k=.75):
    "bend a surface at the lines u=us, nearly flat in between"
    def g(u,v):
        for a,b in zip(us,us[1:]):
            if u<=b or b==us[-1]: break
        t=(u-a)/(b-a); return V(f(u,v)).lerp(V(f(a,v)).lerp(V(f(b,v)),t),k)
    return g
def fold2(f,us,vs,k=.75):
    "bend it at the lines v=vs as well, so it is made of flat faces"
    g=fold(f,us,k)
    def h(u,v):
        for a,b in zip(vs,vs[1:]):
            if v<=b or b==vs[-1]: break
        t=(v-a)/(b-a); return V(g(u,v)).lerp(V(g(u,a)).lerp(V(g(u,b)),t),k)
    return h
def inside(p,Q):
    r=False
    for (x1,y1),(x2,y2) in zip(Q,Q[1:]+Q[:1]):
        if (y1>p[1])!=(y2>p[1]) and p[0]<(x2-x1)*(p[1]-y1)/(y2-y1)+x1: r=not r
    return r
def blob(c,r,n=8,sq=1,turn=0,wob=0):
    "a punched hole: centre, size, and how far from round. Sizes are in metres, fixed up by panel()"
    return ('hole',c,[(math.cos(i*TAU/n+turn)*r*(1+wob*math.sin(i*2.7+turn*5)),math.sin(i*TAU/n+turn)*r*sq*(1+wob*math.cos(i*1.9+turn*3))) for i in range(n)])
def slot(c,w,h,turn=0):
    a=math.radians(turn); return ('hole',c,[(x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a)) for x,y in fillet2([(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)],min(w,h)*.3)])
def fillet2(P,r): return [(p.x,p.y) for p in fillet([V((*p,0)) for p in P],r,1)]
def panel(f,outline,mat,t=.010,lift=0,holes=(),folds=(),vf=(),ins=(0,0,0),edge=.0045,bev=.0028,step=.030,corner=.007,back=True,rim=0):
    "outline in (u,v). edge: how far the black backing shows round it, like an inked line"
    ins=V(ins)
    def scale(p):
        e=1e-3; a,b=p; return max(1e-4,(V(f(a+e,b))-V(f(a-e,b))).length/2/e),max(1e-4,(V(f(a,b+e))-V(f(a,b-e))).length/2/e)
    def move(Q,d):   # push an outline out by d metres
        A=sum(x1*y2-x2*y1 for (x1,y1),(x2,y2) in zip(Q,Q[1:]+Q[:1])); s=1 if A>0 else -1; out=[]; n=len(Q)
        for i,p in enumerate(Q):
            su,sv=scale(p); q=lambda a:V(((a[0]-p[0])*su,(a[1]-p[1])*sv)); a,b=-q(Q[i-1]),q(Q[(i+1)%n])
            if a.length<1e-7 or b.length<1e-7: out.append(p); continue
            a.normalize(); b.normalize(); na,nb=V((a.y,-a.x))*s,V((b.y,-b.x))*s; m=na+nb; m=m/max(.35,m.length_squared/2) if m.length>1e-4 else na; m=m*d; out.append((p[0]+m.x/su,p[1]+m.y/sv))
        return out
    def dense(Q,k):
        out=[]
        for a,b in zip(Q,Q[1:]+Q[:1]):
            m=((a[0]+b[0])/2,(a[1]+b[1])/2); su,sv=scale(m); n=max(1,math.ceil(math.hypot((b[0]-a[0])*su,(b[1]-a[1])*sv)/k)); cut={i/n for i in range(n)}
            for u in folds:
                if (a[0]-u)*(b[0]-u)<-1e-9: cut.add((u-a[0])/(b[0]-a[0]))
            for v in vf:
                if (a[1]-v)*(b[1]-v)<-1e-9: cut.add((v-a[1])/(b[1]-a[1]))
            c=sorted(cut); c=[x for i,x in enumerate(c) if i==0 or x-c[i-1]>.02]
            out+=[(a[0]+(b[0]-a[0])*x,a[1]+(b[1]-a[1])*x) for x in c]
        return out
    if kit.GAME: step*=2.0
    if kit.LITE: step*=4; corner=0; bev=0; holes=[h for h in holes if max(abs(x) for x,y in h[2])>.016]
    if corner:   # soften each corner a little, in real size
        R=[]
        for i,p in enumerate(outline):
            su,sv=scale(p); a,b=outline[i-1],outline[(i+1)%len(outline)]; e=[]
            for q in(a,b): L=math.hypot((q[0]-p[0])*su,(q[1]-p[1])*sv); k=min(.4,corner/max(L,1e-6)); e.append((p[0]+(q[0]-p[0])*k,p[1]+(q[1]-p[1])*k))
            R+=[e[0],((e[0][0]+e[1][0]+2*p[0])/4,(e[0][1]+e[1][1]+2*p[1])/4),e[1]]
        outline=R
    if kit.GAME:   # the smallest holes become flat dark marks
        for _,c,h in holes:
            if max(abs(x) for x,y in h)<.0082: q,n=norm(f,*c,ins); lathe(q+n*(lift+t+.0004),n,[(max(abs(x) for x,y in h),-.0008),(0,.0008)],'slot',6)
        holes=[h for h in holes if max(abs(x) for x,y in h[2])>=.0082]
    O=dense(list(outline),step); H=[]
    for _,c,sh in holes:
        su,sv=scale(c); H.append([(c[0]+x/su,c[1]+y/sv) for x,y in sh])
    def skin(loops,z,flip,bm,cache):
        "fill between the loops, follow the surface at height z"
        P=[];E=[]
        for L in loops: n=len(P); P+=L; E+=[(n+i,n+(i+1)%len(L)) for i in range(len(L))]
        us=[p[0] for p in loops[0]]; vs=[p[1] for p in loops[0]]; c=((min(us)+max(us))/2,(min(vs)+max(vs))/2); su,sv=scale(c); nu=max(1,round((max(us)-min(us))*su/step)); nv=max(1,round((max(vs)-min(vs))*sv/step/1.3))
        U=sorted(set([min(us)+(max(us)-min(us))*i/nu for i in range(nu+1)]+[u for u in folds if min(us)<u<max(us)])); 
        for fu in folds: U=[u for u in U if u==fu or abs(u-fu)*su>step*.35]
        far=lambda p:all(math.hypot((p[0]-q[0])*su,(p[1]-q[1])*sv)>step*.34 for q in P[:nb])
        nb=len(P)
        for u in U:
            m=nv*(2 if u in folds else 1); W=[min(vs)+(max(vs)-min(vs))*j/m for j in range(1,m)]
            for v in vf: W=[x for x in W if abs(x-v)*sv>step*.35]+[v]
            for v in W:
                p=(u,v)
                if inside(p,loops[0]) and not any(inside(p,h) for h in loops[1:]) and far(p): P.append(p)
        for v in vf:
            for a,b in zip(U,U[1:]):
                p=((a+b)/2,v)
                if inside(p,loops[0]) and not any(inside(p,h) for h in loops[1:]) and far(p): P.append(p)
        vo,ed,fa,ov,oe,of=delaunay_2d_cdt([V(p) for p in P],E,[],0,1e-7); idx={}
        def vert(i):
            if i not in idx:
                p=vo[i]; src=ov[i][0] if ov[i] else -1
                if cache is not None and 0<=src<nb: idx[i]=cache[src]
                else: q,n=norm(f,p.x,p.y,ins); idx[i]=bm.verts.new(q+n*z)
            return idx[i]
        for t3 in fa:
            m=(sum(vo[i].x for i in t3)/len(t3),sum(vo[i].y for i in t3)/len(t3))
            if inside(m,loops[0]) and not any(inside(m,h) for h in loops[1:]):
                w=[vert(i) for i in t3]; w=w[::-1] if flip else w
                if len(set(w))>2 and not bm.faces.get(w): bm.faces.new(w)
    def solid(loops,inner,z0,z1,zc,m):
        bm=bmesh.new(); row=lambda Ls,z:[bm.verts.new((lambda q:q[0]+q[1]*z)(norm(f,p[0],p[1],ins))) for L in Ls for p in L]
        top=row(inner,z1); skin(inner,z1,False,bm,top); mid=row(loops,zc) if zc<z1 else top; low=row(loops,z0)
        n=0
        for L in loops:
            k=len(L)
            for i in range(k):
                a,b=n+i,n+(i+1)%k
                if mid is not top: bm.faces.new((top[a],mid[a],mid[b],top[b]))
                bm.faces.new((mid[a],low[a],low[b],mid[b]))
            n+=k
        if kit.GAME and edge and m!='slot': pass   # the black backing closes it
        elif back or m=='slot': skin(loops,z0,True,bm,low)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); return kit._add(kit._bm(bm),m,None,0,1,14)
    small=[move(O,-bev)]+[move(h,bev*.7) for h in H] if bev else [O]+H
    solid([O]+H,small,lift,lift+t,lift+t-bev if bev else lift+t,mat)
    if edge and kit.GAME:   # the backing: only the rim that shows, and the back
        Q=move(O,edge); bm=bmesh.new(); row=lambda L,z:[bm.verts.new((lambda q:q[0]+q[1]*z)(norm(f,p[0],p[1],ins))) for p in L]
        a,b,c=row(O,lift+t*.42),row(Q,lift+t*.42),row(Q,lift-.002)
        for i in range(len(Q)):
            k=(i+1)%len(Q); bm.faces.new((a[i],b[i],b[k],a[k])); bm.faces.new((b[i],c[i],c[k],b[k]))
        skin([Q]+(H if any(max(abs(x) for x,y in h[2])>.03 for h in holes) else []),lift-.002,True,bm,c if not any(max(abs(x) for x,y in h[2])>.03 for h in holes) else None); kit._add(kit._bm(bm),'slot',None,0,1,14)
    elif edge and not kit.LITE: solid([move(O,edge)],[move(O,edge)],lift-.002,lift+t*.42,lift+t*.42,'slot')
    elif H and not kit.LITE: solid([O],[O],lift-.002,lift+t*.3,lift+t*.3,'slot')
    if rim and not kit.LITE:   # a second line just inside the edge, like a folded lip
        Q=move(O,-rim); Q=[q for q in Q if not any(inside(q,move(h,.004)) for h in H)]; seam(f,Q+[Q[0]],lift+t,ins,.0013,1)
def ink(f,uv,lift,ins,r=.0015,twice=False):
    "a drawn panel line; twice: a second, shorter stroke beside it"
    seam(f,uv,lift,ins,r)
    if twice and len(uv)>1:
        a,b=uv[0],uv[-1]; d=V((b[0]-a[0],b[1]-a[1])); n=V((-d.y,d.x)).normalized()*.06; seam(f,[(a[0]+d.x*.12+n.x,a[1]+d.y*.12+n.y),(a[0]+d.x*.7+n.x,a[1]+d.y*.7+n.y)],lift,ins,r*.7)
def eye(f,p,r,lift,ins,mat='steel'):
    "a round port with a dark middle"
    q,n=norm(f,*p,V(ins)); q=V(q)+n*lift; ring(q,n,r*.62,r,.007,mat,20,.0015); disc(q+n*.0005,n,r*.66,.003,'slot',16,0)
def dots(f,ps,lift,ins,r=.0035):
    if kit.LITE: return
    for p in ps:
        q,n=norm(f,*p,V(ins)); q=q+n*(lift+.0004)
        if kit.GAME: lathe(q,n,[(r,-.0008),(0,.0008)],'slot',6); continue
        disc(q,n,r,.0012,'slot',8,0)
def whisk(pts,r=.0026): hose(pts,r,'black',5,5,False)
def sheet(us,vs,P):
    "flat faces between a grid of points: P[row][col], rows from v=-1 up to v=1"
    def f(u,v):
        i=max(0,min(len(us)-2,sum(1 for a in us[1:-1] if u>=a))); j=max(0,min(len(vs)-2,sum(1 for a in vs[1:-1] if v>=a)))
        a=(u-us[i])/(us[i+1]-us[i]); b=(v-vs[j])/(vs[j+1]-vs[j])
        return V(P[j][i]).lerp(V(P[j][i+1]),a).lerp(V(P[j+1][i]).lerp(V(P[j+1][i+1]),a),b)
    return f
def hatch(f,a,b,n,lift,ins,r=.0011):
    "a small boxed patch of pen strokes between corners a and b"
    if kit.LITE: return
    (x0,y0),(x1,y1)=a,b; seam(f,[(x0,y0),(x1,y0),(x1,y1),(x0,y1),(x0,y0)],lift,ins,r*1.2,2)
    for i in range(1,n): t=i/n; seam(f,[(x0+(x1-x0)*t,y0),(x0+(x1-x0)*min(1,t+.12),y1)],lift,ins,r*.8,2)
