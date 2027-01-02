# Builds the player robot's body: python3 make.py skeleton.glb out.glb [--lite]
#   skeleton.glb  any earlier model of him: its bones and their places are kept, its mesh is not
#   --game        for the game's camera: the same parts and plates, with only the sides that show from there
#   --lite        fewer sides and no small fittings, for phones and simple graphics
# Needs: pip install bpy numpy. Vertex colours hold baked soft shadow (red) and worn edges (green, 0 is worn).
import sys,os,json,struct,time,random
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from glb import load
import numpy as np, kit, body
from kit import *
from mathutils.bvhtree import BVHTree
t0=time.time(); j,acc=load(sys.argv[1]); js=j['skins'][0]['joints']; names=[j['nodes'][k].get('name','?') for k in js]; ib=acc(j['skins'][0]['inverseBindMatrices'])
for n,m in zip(names,ib): body.J[n]=tuple(np.linalg.inv(m.reshape(4,4).T)[:3,3]); parts[n]=dict(M=Matrix.Translation(V(body.J[n])),parent=None,axis=None,obs=[])
bpy.ops.wm.read_factory_settings(use_empty=True); kit.LITE='--lite' in sys.argv; kit.GAME='--game' in sys.argv; body.build(); print('pieces',sum(len(p['obs']) for p in parts.values()),round(time.time()-t0,1))
SLOT=dict(steel=0,dark=1,black=2,chrome=3,rust=4,glass=5,glow=6,rubber=7,panel=8,panel2=9,panel3=10,slot=11,bone=12,ochre=13)
dg=bpy.context.evaluated_depsgraph_get(); O=[]
for bi,n in enumerate(names):
    for ob,mat in parts[n]['obs']:
        me=bpy.data.meshes.new_from_object(ob.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg); me.transform(ob.matrix_world); me.calc_loop_triangles()
        nv,nl,nt=len(me.vertices),len(me.loops),len(me.loop_triangles)
        co=np.empty(nv*3); me.vertices.foreach_get('co',co); vi=np.empty(nl,int); me.loops.foreach_get('vertex_index',vi); cn=np.empty(nl*3); me.corner_normals.foreach_get('vector',cn)
        tl=np.empty(nt*3,int); me.loop_triangles.foreach_get('loops',tl); tp=np.empty(nt,int); me.loop_triangles.foreach_get('polygon_index',tp); vn=np.empty(nv*3); me.vertex_normals.foreach_get('vector',vn)
        # thin convex strips are chamfers: that is where paint and dirt rub off
        bm=bmesh.new(); bm.from_mesh(me); E=np.zeros(len(me.polygons))
        for f in bm.faces:
            if len(f.verts)==4:
                L=sorted(e.calc_length() for e in f.edges)
                if L[1]<.0068 and sum(1 for e in f.edges if len(e.link_faces)==2 and e.is_convex and e.calc_face_angle(0)>.3)>=2: E[f.index]=1
        bm.free(); O.append(dict(b=bi,s=SLOT[mat],co=co.reshape(-1,3),vi=vi,cn=cn.reshape(-1,3),tl=tl,e=E[tp],vn=vn.reshape(-1,3)))
print('meshed',sum(len(o['e']) for o in O),'tris',round(time.time()-t0,1))
# soft shadow: how much of the sky each point sees, other parts included
random.seed(2); D=[]
while len(D)<20: D.append(V((random.gauss(0,1),random.gauss(0,1),random.gauss(0,1))).normalized())
def tree(skip):
    vs,fs=[],[]; n=0
    for o in O:
        nm=names[o['b']]
        if nm.startswith(('RamB','RamR')) or nm in skip or o['s'] in (5,11): continue   # nor do glass and drawn lines cast any
        vs.append(o['co']); fs.append(o['vi'][o['tl']].reshape(-1,3)+n); n+=len(o['co'])
    return BVHTree.FromPolygons(np.vstack(vs).tolist(),np.vstack(fs).tolist(),all_triangles=True)
T=[tree(('Gun1',)),tree(('Gun0',))]
for o in O:
    nm=names[o['b']]; a=np.ones(len(o['co'])); o['ao']=a
    if nm.startswith(('RamB','RamR')) : a[:]=.9; continue
    b=T[nm=='Gun1']
    for i,(p,n) in enumerate(zip(o['co'],o['vn'])):
        n=V(n); p=V(p)+n*.0012; h=0
        for d in D:
            r=(d+n*1.02).normalized(); hit=b.ray_cast(p,r,.13)
            if hit[3] is not None: h+=1-.55*hit[3]/.13
        a[i]=max(0,1-h/len(D)*1.05)
print('shaded',round(time.time()-t0,1))
Ps,Ns,U,U2,C,Jn=[],[],[],[],[],[]
for o in O:
    v=o['vi'][o['tl']]; p=o['co'][v]; n=o['cn'][o['tl']]; e=np.repeat(o['e'],3); k=len(v); org=np.array(body.J[names[o['b']]]) if not names[o['b']].startswith('Ram') else 0
    Ps.append(p); Ns.append(n); U.append(np.stack([np.full(k,(o['s']+.5)/16),p[:,2]+o['b']*.13],1)); C.append(np.stack([o['ao'][v],1-e,np.zeros(k),np.ones(k)],1)); Jn.append(np.full(k,o['b']))
    U2.append(p[:,:2]+np.array([o['b']*.37,o['b']*.19]))   # where it sits on him, with UV.y: the shader lays grime on from three sides
Ps,Ns,U,U2,C,Jn=map(np.concatenate,(Ps,Ns,U,U2,C,Jn))
key=np.round(np.hstack([Ps*1e5,Ns*100,U2*2e3,C*100,U[:,:1]*64,Jn[:,None]])).astype(np.int64); _,first,back=np.unique(key,axis=0,return_index=True,return_inverse=True); m=len(first); back=back.reshape(-1)
bl=[(Ps[first].astype('<f4'),5126,'VEC3'),(np.hstack([(Ns[first]*32767).round(),np.zeros((m,1))]).astype('<i2'),5122,'VEC3'),(U[first].astype('<f4'),5126,'VEC2'),(U2[first].astype('<f4'),5126,'VEC2'),((C[first]*255).round().astype('u1'),5121,'VEC4'),
  (np.stack([Jn[first]]+[np.zeros(m)]*3,1).astype('u1'),5121,'VEC4'),(np.tile([255,0,0,0],(m,1)).astype('u1'),5121,'VEC4'),(back.astype('<u4'),5125,'SCALAR'),(ib.astype('<f4'),5126,'MAT4')]
buf=b'';bv=[];ac=[]
for i,(b,ct,ty) in enumerate(bl):
    d=b.tobytes(); v=dict(buffer=0,byteOffset=len(buf),byteLength=len(d)); 
    if i<8: v['target']=34963 if i==7 else 34962
    if i==1: v['byteStride']=8
    bv.append(v); ac.append(dict(bufferView=i,componentType=ct,count=len(b),type=ty)); buf+=d+b'\0'*(-len(d)%4)
ac[1]['normalized']=ac[4]['normalized']=ac[6]['normalized']=True; ac[0].update(min=Ps.min(0).tolist(),max=Ps.max(0).tolist())
j['meshes'][0]['primitives'][0]=dict(attributes=dict(POSITION=0,NORMAL=1,TEXCOORD_0=2,TEXCOORD_1=3,COLOR_0=4,JOINTS_0=5,WEIGHTS_0=6),indices=7,material=0,mode=4)
j['skins'][0]['inverseBindMatrices']=8; j.update(bufferViews=bv,accessors=ac,buffers=[dict(byteLength=len(buf))]); [j.pop(k,None) for k in('extensionsUsed','extensionsRequired')]
q=json.dumps(j).encode(); q+=b' '*(-len(q)%4); q=json.dumps(j).encode(); q+=b' '*(-len(q)%4); open(sys.argv[2],'wb').write(struct.pack('<III',0x46546C67,2,28+len(q)+len(buf))+struct.pack('<II',len(q),0x4E4F534A)+q+struct.pack('<II',len(buf),0x004E4942)+buf)
ct=np.bincount(Jn[first][back[::3]],minlength=len(names)); print('verts',m,'tris',len(back)//3,'t',round(time.time()-t0,1)); print({n:int(c) for n,c in zip(names,ct) if c})
