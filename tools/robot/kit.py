# Modelling kit for the robot's body, on Blender's Python module. Axes as in Godot and glTF: Y up, +Z forward, the robot's left is +X.
import bpy, bmesh, math
from mathutils import Vector as V, Matrix, Quaternion
X, Y, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
LITE=False     # a plain version for phones: fewer sides, no chamfers, no small fittings
GAME=False     # for the game's own camera: every fitting stays, but round parts get only the sides they need there
parts = {}      # name -> dict(M=rest matrix, parent, axis, obs=[...])
_part=None; _T=Matrix()
TAU=math.tau

def rot(ax,deg): return Matrix.Rotation(math.radians(deg),3,ax)
def frame(d,up=Y):
    "rotation taking +Z to d, +Y near up"
    z=V(d).normalized(); u=V(up)
    if abs(u.dot(z))>.985: u=Z if abs(z.z)<.9 else X
    x=u.cross(z).normalized(); y=z.cross(x); return Matrix((x,y,z)).transposed()
def part(name,parent=None,pos=None,R=None,axis=None):
    "start or go back to a moving part. pos and R are in the current drawing frame"
    global _part
    _part=name
    if name not in parts:
        M=_T@Matrix.Translation(V(pos or (0,0,0)))@(R.to_4x4() if R else Matrix())
        parts[name]=dict(M=M,parent=parent,axis=axis,obs=[])
def sub(name,parent=None,pos=None,R=None,axis=None):
    'add a moving part without starting to draw into it'
    global _part
    k=_part; part(name,parent,pos,R,axis); _part=k
class at:
    def __init__(s,pos=(0,0,0),R=None,k=1): s.m=Matrix.Translation(V(pos))@(R.to_4x4() if R else Matrix())@Matrix.Scale(k,4)
    def __enter__(s):
        global _T; s.w=_T; _T=_T@s.m; return s
    def __exit__(s,*a):
        global _T; _T=s.w
class on:
    "draw into a part, in its own frame, then go back"
    def __init__(s,name): s.n=name
    def __enter__(s):
        global _T,_part; s.w=(_T,_part); _part=s.n; _T=parts[s.n]['M'].copy()
    def __exit__(s,*a):
        global _T,_part; _T,_part=s.w
class into:
    "draw into a part, still in the whole robot's axes"
    def __init__(s,name): s.n=name
    def __enter__(s):
        global _T,_part; s.w=(_T,_part); _part=s.n; _T=Matrix()
    def __exit__(s,*a):
        global _T,_part; _T,_part=s.w
def W(p): return _T@V(p)

def _add(me,mat,m=None,bevel=0,seg=1,ang=35):
    if LITE:
        bevel=0; c=[v.co for v in me.vertices]; d=max(max(p[i] for p in c)-min(p[i] for p in c) for i in range(3))
        if d<(.011 if mat=='glow' else .05): bpy.data.meshes.remove(me); return
    if GAME and bevel:
        c=[v.co for v in me.vertices]; d=sorted(max(p[i] for p in c)-min(p[i] for p in c) for i in range(3))
        if d[1]<.045: bevel=0
    ob=bpy.data.objects.new('p',me); bpy.context.scene.collection.objects.link(ob); ob.matrix_world=_T@(m or Matrix())
    if bevel:
        b=ob.modifiers.new('b','BEVEL'); b.width=bevel; b.segments=seg; b.limit_method='ANGLE'; b.angle_limit=math.radians(30); b.use_clamp_overlap=True
    w=ob.modifiers.new('w','WEIGHTED_NORMAL'); w.keep_sharp=True; w.weight=80
    me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); me.set_sharp_from_angle(angle=math.radians(ang))
    parts[_part]['obs'].append((ob,mat)); return ob
def _bm(bm):
    me=bpy.data.meshes.new('m'); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free(); return me

def box(c,s,mat,bev=.003,R=None,seg=1,taper=None):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts:
        v.co=V((v.co.x*s[0],v.co.y*s[1],v.co.z*s[2]))
        if taper and v.co.z>0: v.co.x*=taper[0]; v.co.y*=taper[1]
    return _add(_bm(bm),mat,Matrix.Translation(V(c))@(R.to_4x4() if R else Matrix()),bev,seg)
def lathe(a,d,prof,mat,n=28,closed=False,ang=35,mod=None):
    "profile of (radius, height) turned about the line from a along d"
    bm=bmesh.new(); rings=[]
    if not mod: R=max(r for r,h in prof); n=min(n,int(4+R*95) if LITE else int(4.5+R*205) if GAME else int(9+R*380))
    if mat in('glow','glass'): n=max(n,7 if LITE else 12 if GAME else n)
    for r,h in prof:
        if r<1e-5: rings.append([bm.verts.new((0,0,h))]); continue
        rings.append([bm.verts.new((math.cos(i*TAU/n)*r*(mod(i) if mod else 1),math.sin(i*TAU/n)*r*(mod(i) if mod else 1),h)) for i in range(n)])
    for p,q in list(zip(rings,rings[1:]))+([(rings[-1],rings[0])] if closed else []):
        for i in range(n):
            j=(i+1)%n
            if len(p)==1 and len(q)==1: continue
            if len(p)==1: bm.faces.new((p[0],q[i],q[j]))
            elif len(q)==1: bm.faces.new((p[i],q[0],p[j]))
            else: bm.faces.new((p[i],q[i],q[j],p[j]))
    return _add(_bm(bm),mat,Matrix.Translation(V(a))@frame(d).to_4x4(),0,ang=ang)
def cyl(a,b,r,mat,n=20,c=.002,r2=None):
    a,b=V(a),V(b); L=(b-a).length; r2=r if r2 is None else r2; c=min(c,r*.4,r2*.4,L*.4)
    if LITE or GAME and r<.030: return lathe(a,b-a,[(0,0),(r,0),(r2,L),(0,L)],mat,n)
    return lathe(a,b-a,[(0,0),(r-c,0),(r,c),(r2,L-c),(r2-c,L),(0,L)],mat,n)
def disc(c,d,r,h,mat,n=28,ch=.002):
    "a disc centred on c"
    d=V(d).normalized(); c=V(c); return cyl(c-d*h/2,c+d*h/2,r,mat,n,ch)
def ring(c,d,ri,ro,w,mat,n=32,ch=.0015):
    h=w/2; ch=min(ch,(ro-ri)*.35,h*.5)
    if LITE or GAME and ro-ri<.012: return lathe(c,d,[(ri,-h),(ro,-h),(ro,h),(ri,h)],mat,n,True)
    return lathe(c,d,[(ri,-h+ch),(ri+ch,-h),(ro-ch,-h),(ro,-h+ch),(ro,h-ch),(ro-ch,h),(ri+ch,h),(ri,h-ch)],mat,n,True)
def torus(c,d,R,r,mat,n=32,k=8):
    if LITE or GAME: k=4
    return lathe(c,d,[(R+r*math.cos(i*TAU/k),r*math.sin(i*TAU/k)) for i in range(k)],mat,n,True,ang=80)
def ball(c,r,mat,n=24,k=12):
    if LITE or GAME: k=min(k,int((3 if LITE else 3.6)+r*75))
    return lathe(c,Y,[(r*math.sin(math.pi*i/k) if 0<i<k else 0,-r*math.cos(math.pi*i/k)) for i in range(k+1)],mat,n,ang=80)
def screw(c,d,r=.005,mat='brass',turn=None):
    "cheese-head slotted screw"
    global _s; _s=(_s*7+3)%180; c=V(c)
    lathe(c,d,[(r,0),(r,r*.45),(r*.8,r*.7),(0,r*.75)],mat,10,ang=50)
    with at(c,frame(d)@rot('Z',_s if turn is None else turn)): box((0,0,r*.72),(r*1.7,r*.32,r*.2),'rubber',0)
_s=11
def rivet(c,d,r=.004,mat='steel'): lathe(c,d,[(r,0),(r*.8,r*.45),(0,r*.65)],mat,8,ang=70)
def spline(pts,k=8):
    "smooth curve through points (Catmull-Rom)"
    P=[V(p) for p in pts]; P=[P[0]*2-P[1]]+P+[P[-1]*2-P[-2]]; out=[]
    for a,b,c,d in zip(P,P[1:],P[2:],P[3:]):
        for i in range(k):
            t=i/k; out.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return out+[P[-2]]
def sweep(P,r,mat,n=8,cap=True,twist=None,R=None):
    "a tube along points; r is a number or f(0..1)"
    P=[V(p) for p in P]; rm=max(r(i/20) for i in range(21)) if callable(r) else r; n=min(n,5 if rm<.0045 else 6 if rm<.0075 else 7 if rm<.011 else n)
    if GAME: n=3 if rm<.0045 else 4 if rm<.0065 else 5 if rm<.011 else min(n,7)
    if LITE: n=min(3 if rm<.007 else 4,n); k=max(1,len(P)//7); r0=r; P=P[:-1:k]+[P[-1]]
    bm=bmesh.new(); uv=bm.loops.layers.uv.new('UVMap'); rings=[]; t0=(P[1]-P[0]).normalized(); x=frame(t0)@X; L=0; Ls=[]
    for i,p in enumerate(P):
        t=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); x=(x-t*x.dot(t)).normalized(); y=t.cross(x); L+=(p-P[i-1]).length if i else 0; Ls.append(L)
        rr=r(i/(len(P)-1)) if callable(r) else r
        rings.append([bm.verts.new(p+(x*math.cos(j*TAU/n)+y*math.sin(j*TAU/n))*rr) for j in range(n)])
    for i,(a,b) in enumerate(zip(rings,rings[1:])):
        for j in range(n):
            f=bm.faces.new((a[j],a[(j+1)%n],b[(j+1)%n],b[j]))
            for l,(u,v) in zip(f.loops,((j/n,Ls[i]),((j+1)/n,Ls[i]),((j+1)/n,Ls[i+1]),(j/n,Ls[i+1]))): l[uv].uv=(u,v)
    if cap: bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    return _add(_bm(bm),mat,ang=60)
def tube(pts,r,mat,k=8,n=8): return sweep(spline(pts,k),r,mat,n)
def helix(a,b,R,r,turns,mat,n=5,k=14,R2=None,ends=True):
    if LITE: return cyl(a,b,R,mat,6)
    if GAME: k=8
    a,b=V(a),V(b); M=frame(b-a); L=(b-a).length; N=int(turns*k); R2=R if R2 is None else R2
    return sweep([a+M@V((math.cos(i/k*TAU)*(R+(R2-R)*i/N),math.sin(i/k*TAU)*(R+(R2-R)*i/N),L*i/N)) for i in range(N+1)],r,mat,n)
def spring(a,b,R,r,turns,mat='steel'):
    "tension spring with hooks"
    a,b=V(a),V(b); d=(b-a).normalized(); helix(a+d*R,b-d*R,R,r,turns,mat); cyl(a,a+d*R*1.3,r*1.2,mat,8); cyl(b-d*R*1.3,b,r*1.2,mat,8)
def fillet(pts,r,k=4):
    out=[]; n=len(pts)
    for i,p in enumerate(pts):
        p=V(p); a=V(pts[i-1])-p; b=V(pts[(i+1)%n])-p; rr=r[i] if isinstance(r,(list,tuple)) else r
        if rr<=0: out.append(p); continue
        t=min(rr,a.length*.48,b.length*.48); a=p+a.normalized()*t; b=p+b.normalized()*t
        for j in range(k+1): u=j/k; out.append(a*(1-u)**2+p*2*u*(1-u)+b*u*u)
    return out
def rect(w,h,r=.01,c=(0,0),k=4): return [q+V(c) for q in fillet([V((-w/2,-h/2)),V((w/2,-h/2)),V((w/2,h/2)),V((-w/2,h/2))],r,k)]
def circle(r,c=(0,0),n=24): return [V((c[0]+r*math.cos(i*TAU/n),c[1]+r*math.sin(i*TAU/n))) for i in range(n)]
def sector(r0,r1,a0,a1,f=.006,n=10):
    a0,a1=math.radians(a0),math.radians(a1); o=[V((math.cos(a0+(a1-a0)*i/n)*r1,math.sin(a0+(a1-a0)*i/n)*r1)) for i in range(n+1)]+[V((math.cos(a1+(a0-a1)*i/n)*r0,math.sin(a1+(a0-a1)*i/n)*r0)) for i in range(n+1)]
    return fillet(o,[f if i in(0,n,n+1,2*n+1) else 0 for i in range(len(o))],3)
def plate(outline,t,mat,holes=(),bev=.0015,c=(0,0,0),R=None):
    "flat sheet in the XY plane, thickness t, centred on z=0 of the frame"
    cu=bpy.data.curves.new('c','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; bev=min(bev,t*.3)
    cu.extrude=t/2-bev; cu.bevel_depth=bev; cu.bevel_resolution=0; cu.offset=-bev
    for loop in [outline]+list(holes):
        s=cu.splines.new('POLY'); s.points.add(len(loop)-1); s.use_cyclic_u=True
        for p,q in zip(s.points,loop): p.co=(q[0],q[1],0,1)
    ob=bpy.data.objects.new('c',cu); bpy.context.scene.collection.objects.link(ob)
    me=bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(ob); me.materials.clear()
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bm.to_mesh(me); bm.free()
    return _add(me,mat,Matrix.Translation(V(c))@(R.to_4x4() if R else Matrix()),ang=25)
SIDE=Matrix(((0,0,-1),(0,1,0),(1,0,0)))   # draws an XY outline as (z, y), thickness along x
def side(outline,x,t,mat,holes=(),bev=.0015): return plate(outline,t,mat,holes,bev,(x,0,0),SIDE)
def ribs(n): return lambda i:1 if i%2 else .93
