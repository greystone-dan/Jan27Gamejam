# Builds the tips, the launcher and the belt: python3 tools/gear/make.py tips|launcher|belt|shield out.glb [--game]
# Needs: pip install bpy numpy. One mesh for each moving part, in that part's own axes. The colours and baked
# shadow are laid out as on his body (tools/robot/make.py), so robot.gdshader draws them; cablelab/gear.gd
# gives them their material (slots 5, 14 and 15 are copper, red and yellow there).
import sys,os,json,random,time
sys.path[:0]=[os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','robot')]
import numpy as np,kit,gear
from kit import *
from mathutils.bvhtree import BVHTree
t0=time.time(); what,out=sys.argv[1:3]; kit.GAME='--game' in sys.argv
SLOT=dict(steel=0,dark=1,black=2,chrome=3,rust=4,glass=5,glow=6,rubber=7,panel=8,panel2=9,panel3=10,slot=11,bone=12,ochre=13,red=14,yellow=15)
PLACES=[(.24,.12,.20),(0,.085,.24),(-.24,.05,.20)]      # as PLACES in cablelab/cable_arm.gd
GROUPS=dict(tips=[gear.ram,gear.magnet,gear.charge],launcher=[gear.launcher],belt=[lambda:gear.belt(PLACES),gear.plug],shield=[gear.shield])
KEEP=('Limb','Roll','Ring','Bar','Sled','WingA','WingB','Top','Foot')                # these cast no shadow on the rest: they are drawn elsewhere
bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(2); D=[]
while len(D)<24: D.append(V((random.gauss(0,1),random.gauss(0,1),random.gauss(0,1))).normalized())
made=[]
for g in GROUPS[what]:
    parts.clear(); g(); dg=bpy.context.evaluated_depsgraph_get(); O=[]
    for n,p in parts.items():
        for ob,mat in p['obs']:
            me=bpy.data.meshes.new_from_object(ob.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg); me.transform(ob.matrix_world); me.calc_loop_triangles()
            nv,nl,nt=len(me.vertices),len(me.loops),len(me.loop_triangles)
            co=np.empty(nv*3); me.vertices.foreach_get('co',co); vi=np.empty(nl,int); me.loops.foreach_get('vertex_index',vi); cn=np.empty(nl*3); me.corner_normals.foreach_get('vector',cn)
            tl=np.empty(nt*3,int); me.loop_triangles.foreach_get('loops',tl); tp=np.empty(nt,int); me.loop_triangles.foreach_get('polygon_index',tp); vn=np.empty(nv*3); me.vertex_normals.foreach_get('vector',vn)
            bm=bmesh.new(); bm.from_mesh(me); E=np.zeros(len(me.polygons))
            for f in bm.faces:
                if len(f.verts)==4:
                    L=sorted(e.calc_length() for e in f.edges)
                    if L[1]<.0068 and sum(1 for e in f.edges if len(e.link_faces)==2 and e.is_convex and e.calc_face_angle(0)>.3)>=2: E[f.index]=1
            bm.free(); O.append(dict(n=n,s=SLOT[mat],co=co.reshape(-1,3),vi=vi,cn=cn.reshape(-1,3),tl=tl,e=E[tp],vn=vn.reshape(-1,3)))
    def tree(mine):
        vs,fs=[],[]; k=0
        for o in O:
            if o['s'] in(6,11) or (o['n']!=mine and (o['n'] in KEEP or mine in KEEP)): continue
            vs.append(o['co']); fs.append(o['vi'][o['tl']].reshape(-1,3)+k); k+=len(o['co'])
        return BVHTree.FromPolygons(np.vstack(vs).tolist(),np.vstack(fs).tolist(),all_triangles=True) if vs else None
    for n,p in parts.items():
        b=tree(n); Ps,Ns,U,U2,C=[],[],[],[],[]
        for o in O:
            if o['n']!=n: continue
            a=np.ones(len(o['co']))
            for i,(q,m) in enumerate(zip(o['co'],o['vn'])):
                m=V(m); q=V(q)+m*.0012; h=0
                for d in D:
                    hit=b.ray_cast(q,(d+m*1.02).normalized(),.10) if b else (None,)*4
                    if hit[3] is not None: h+=1-.55*hit[3]/.10
                a[i]=max(0,1-h/len(D)*1.0)
            v=o['vi'][o['tl']]; q=o['co'][v]; k=len(v); Ps.append(q); Ns.append(o['cn'][o['tl']]); U.append(np.stack([np.full(k,(o['s']+.5)/16),q[:,2]],1)); U2.append(q[:,:2]+.31*len(made)); C.append(np.stack([a[v],1-np.repeat(o['e'],3),np.zeros(k),np.ones(k)],1))
        if not Ps: continue
        Ps,Ns,U,U2,C=map(np.concatenate,(Ps,Ns,U,U2,C)); M=np.array(p['M'].inverted()); Q=Ps@M[:3,:3].T+M[:3,3]; Nn=Ns@M[:3,:3].T; Nn/=np.linalg.norm(Nn,axis=1)[:,None]+1e-9
        key=np.round(np.hstack([Q*1e5,Nn*100,C*100,U[:,:1]*64])).astype(np.int64); _,first,back=np.unique(key,axis=0,return_index=True,return_inverse=True)
        made.append((n,Q[first],Nn[first],U[first],U2[first],C[first],back.reshape(-1),[float(x) for x in p['M'].translation]))
buf=b'';bv=[];ac=[];meshes=[];nodes=[]
def put(a,ct,ty,tg,**k):
    global buf
    d=a.tobytes(); bv.append(dict(buffer=0,byteOffset=len(buf),byteLength=len(d),target=tg)); ac.append(dict(bufferView=len(bv)-1,componentType=ct,count=len(a),type=ty,**k)); buf+=d+b'\0'*(-len(d)%4); return len(ac)-1
import struct
for n,P,N,U,U2,C,ix,at_ in made:
    a=dict(POSITION=put(P.astype('<f4'),5126,'VEC3',34962,min=P.astype('<f4').min(0).tolist(),max=P.astype('<f4').max(0).tolist()),NORMAL=put(N.astype('<f4'),5126,'VEC3',34962),TEXCOORD_0=put(U.astype('<f4'),5126,'VEC2',34962),TEXCOORD_1=put(U2.astype('<f4'),5126,'VEC2',34962),COLOR_0=put((C*255).round().astype('u1'),5121,'VEC4',34962,normalized=True))
    meshes.append(dict(name=n,primitives=[dict(attributes=a,indices=put(ix.astype('<u4'),5125,'SCALAR',34963))])); nodes.append(dict(name=n,mesh=len(meshes)-1,translation=at_))
j=dict(asset=dict(version='2.0',generator='tools/gear'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,bufferViews=bv,accessors=ac,buffers=[dict(byteLength=len(buf))])
q=json.dumps(j).encode(); q+=b' '*(-len(q)%4); open(out,'wb').write(struct.pack('<III',0x46546C67,2,28+len(q)+len(buf))+struct.pack('<II',len(q),0x4E4F534A)+q+struct.pack('<II',len(buf),0x004E4942)+buf)
print('ok',out,os.path.getsize(out),{m[0]:len(m[6])//3 for m in made},round(time.time()-t0,1),'s')
