# Builds the enemy robots: python3 make.py ../../assets/enemies [kind ...]
# Each kind is written twice, <kind>.glb and <kind>_lite.glb (phones and simple graphics).
# Needs: pip install bpy numpy. Every part is a mesh of its own, round its own pivot, with the
# glowing bits as a second surface so the game can drive them. See shaders/enemy.gdshader.
import sys,os,json,struct,time,random,importlib
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, bpy, bmesh, kit, common
from kit import *
from mathutils.bvhtree import BVHTree
KINDS=['gunner','loader','scrapper','drone','assembler']
SLOT=dict(steel=0,dark=1,black=2,chrome=3,rust=4,glass=5,glow=6,rubber=7,panel=8,panel2=9,panel3=10,slot=11)
random.seed(2); DIRS=[]
while len(DIRS)<18: DIRS.append(V((random.gauss(0,1),random.gauss(0,1),random.gauss(0,1))).normalized())

def pieces(name):
    dg=bpy.context.evaluated_depsgraph_get(); out=[]
    for ob,mat in parts[name]['obs']:
        me=bpy.data.meshes.new_from_object(ob.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg); me.transform(ob.matrix_world); me.calc_loop_triangles()
        nv,nl,nt=len(me.vertices),len(me.loops),len(me.loop_triangles)
        if not nt: continue
        co=np.empty(nv*3); me.vertices.foreach_get('co',co); vi=np.empty(nl,int); me.loops.foreach_get('vertex_index',vi); cn=np.empty(nl*3); me.corner_normals.foreach_get('vector',cn)
        tl=np.empty(nt*3,int); me.loop_triangles.foreach_get('loops',tl); tp=np.empty(nt,int); me.loop_triangles.foreach_get('polygon_index',tp); vn=np.empty(nv*3); me.vertex_normals.foreach_get('vector',vn)
        # thin convex strips are chamfers: that is where paint and dirt rub off
        bm=bmesh.new(); bm.from_mesh(me); E=np.zeros(len(me.polygons))
        for f in bm.faces:
            if len(f.verts)==4:
                L=sorted(e.calc_length() for e in f.edges)
                if L[1]<.0095 and sum(1 for e in f.edges if len(e.link_faces)==2 and e.is_convex and e.calc_face_angle(0)>.3)>=2: E[f.index]=1
        bm.free(); out.append(dict(s=SLOT[mat],co=co.reshape(-1,3),vi=vi,cn=cn.reshape(-1,3),tl=tl,e=E[tp],vn=vn.reshape(-1,3)))
    return out

def shade(O,reach=.14):
    "how much of the sky each point sees, within the part"
    vs,fs=[],[]; n=0
    for o in O:
        vs.append(o['co']); fs.append(o['vi'][o['tl']].reshape(-1,3)+n); n+=len(o['co'])
    t=BVHTree.FromPolygons(np.vstack(vs).tolist(),np.vstack(fs).tolist(),all_triangles=True)
    for o in O:
        a=np.ones(len(o['co'])); o['ao']=a
        if o['s']==6: continue
        for i,(p,n) in enumerate(zip(o['co'],o['vn'])):
            n=V(n); p=V(p)+n*.0015; h=0
            for d in DIRS:
                hit=t.ray_cast(p,(d+n*1.02).normalized(),reach)
                if hit[3] is not None: h+=1-.55*hit[3]/reach
            a[i]=max(0,1-h/len(DIRS)*1.05)

def write(path,meshes):
    buf=bytearray(); views=[]; acc=[]; nodes=[]; out=[]
    def add(a,ct,ty,bounds=False):
        b=a.tobytes(); views.append(dict(buffer=0,byteOffset=len(buf),byteLength=len(b))); buf.extend(b); buf.extend(b'\0'*(-len(b)%4))
        d=dict(bufferView=len(views)-1,componentType=ct,count=len(a),type=ty)
        if ct==5121: d['normalized']=True
        if bounds: d.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        acc.append(d); return len(acc)-1
    for name,index,O in meshes:
        turn=np.array([1,1,1] if name in common.FIXED else [-1,1,-1])
        prims=[]
        for glow in(False,True):
            G=[o for o in O if (o['s']==6)==glow]
            if not G: continue
            Ps,Ns,U,U2,C=[],[],[],[],[]
            for o in G:
                v=o['vi'][o['tl']]; p=o['co'][v]; n=o['cn'][o['tl']]; e=np.repeat(o['e'],3); k=len(v)
                Ps.append(p*turn); Ns.append(n*turn)
                U.append(np.stack([np.full(k,(o['s']+.5)/16),p[:,2]+index*.37],1)); U2.append(p[:,:2]+np.array([index*.53,index*.29]))
                C.append(np.stack([o['ao'][v],1-e,np.zeros(k),np.ones(k)],1))
            Ps,Ns,U,U2,C=map(np.concatenate,(Ps,Ns,U,U2,C))
            key=np.round(np.hstack([Ps*1e5,Ns*100,U2*2e3,C*100,U[:,:1]*64])).astype(np.int64); _,first,back=np.unique(key,axis=0,return_index=True,return_inverse=True); m=len(first); back=back.reshape(-1)
            att=dict(POSITION=add(Ps[first].astype('<f4'),5126,'VEC3',True),NORMAL=add(Ns[first].astype('<f4'),5126,'VEC3'),TEXCOORD_0=add(U[first].astype('<f4'),5126,'VEC2'),
                TEXCOORD_1=add(U2[first].astype('<f4'),5126,'VEC2'),COLOR_0=add((C[first]*255).round().astype('u1'),5121,'VEC4'))
            # the turn is a rotation, so the winding is kept
            prims.append(dict(attributes=att,indices=add(back.astype('<u4'),5125,'SCALAR'),material=1 if glow else 0,mode=4))
        out.append(dict(name=name,primitives=prims)); nodes.append(dict(name=name,mesh=len(out)-1))
    j=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=out,
        materials=[dict(name='body'),dict(name='eye')],bufferViews=views,accessors=acc,buffers=[dict(byteLength=len(buf))])
    q=json.dumps(j).encode(); q+=b' '*(-len(q)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(q)+len(buf))+struct.pack('<II',len(q),0x4E4F534A)+q+struct.pack('<II',len(buf),0x004E4942)+bytes(buf))

def main():
    dest=sys.argv[1]; kinds=sys.argv[2:] or KINDS
    for kind in kinds:
        mod=importlib.import_module(kind)
        for lite in(False,True):
            t0=time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); parts.clear(); common.FIXED.clear(); kit.LITE=lite
            mod.build()
            meshes=[]
            for i,name in enumerate(list(parts)):
                O=pieces(name); shade(O); meshes.append((name,i,O))
            write(os.path.join(dest,kind+('_lite' if lite else '')+'.glb'),meshes)
            tris={n:sum(len(o['e']) for o in O) for n,i,O in meshes}
            print(kind,'lite' if lite else 'full','tris',sum(tris.values()),tris,round(time.time()-t0,1),flush=True)
main()
