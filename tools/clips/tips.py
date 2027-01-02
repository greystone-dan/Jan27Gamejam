# The rope gun's tips and the practice robot: python3 tips.py tips.glb dummy.glb
# Run beside tools/robot/kit.py (branch claude/project-thread-wyg3yy).
# A tip clamps on the fold of the loop: the cable comes in along -Z, goes round the saddle at the origin (radius .075), and back along -Z. It flies toward +Z.
import sys,kit,bpy,math
from kit import *
COL=dict(steel=((.30,.29,.27),.85,.45),dark=((.05,.048,.045),.7,.5),chrome=((.58,.57,.53),1,.25),orange=((.75,.21,.03),.1,.5),rubber=((.014,.014,.014),0,.8),pale=((.60,.56,.45),.1,.55),red=((.55,.03,.02),.1,.45),black=((.02,.02,.02),.1,.6),yellow=((.80,.50,.03),.1,.5),glow=((1,.35,.12),0,.4))
def mats():
    M={}
    def mat(n):
        if n in M: return M[n]
        c,m,r=COL.get(n,COL['steel']); q=bpy.data.materials.new(n); q.use_nodes=True; b=q.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Metallic'].default_value=m; b.inputs['Roughness'].default_value=r
        if n=='glow': b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=4
        M[n]=q; return q
    return mat
def save(path):
    mat=mats()
    for n,p in parts.items():
        for ob,m in p['obs']: ob.data.materials.clear(); ob.data.materials.append(mat(m))
        bpy.ops.object.select_all(action='DESELECT')
        for ob,_ in p['obs']: ob.select_set(True)
        bpy.context.view_layer.objects.active=p['obs'][0][0]; bpy.ops.object.convert(target='MESH'); bpy.ops.object.join(); j=bpy.context.object; j.name=n; j.data.name=n; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',export_yup=False,export_apply=True)
    print('ok',path,{n:len(bpy.data.objects[n].data.polygons) for n in parts})
def clamp():
    # two cheek plates over the fold, a saddle between them, bolts through
    for s in(-1,1):
        box((0,s*.050,-.005),(.190,.014,.150),'dark',.004); box((0,s*.060,.010),(.120,.010,.090),'steel',.003)
        for x in(-.045,.045): cyl((x,s*.060,-.045),(x,s*.074,-.045),.012,'chrome',8)
    cyl((0,-.046,0),(0,.046,0),.040,'steel',20)
    for x in(-.088,.088): box((x,0,.045),(.016,.096,.050),'orange',.004)
    box((0,0,.088),(.150,.110,.030),'dark',.006); cyl((0,0,.10),(0,0,.135),.052,'chrome',20)
bpy.ops.wm.read_factory_settings(use_empty=True); parts.clear()
part('Ram'); clamp()
lathe((0,0,.13),Z,[(0,0),(.095,0),(.105,.012),(.105,.060),(.090,.075),(.072,.16),(.040,.185),(0,.19)],'steel',24)
lathe((0,0,.13),Z,[(.106,.018),(.112,.022),(.112,.050),(.106,.054)],'orange',24)
for i in range(6):
    a=i*TAU/6; cyl((math.cos(a)*.085,math.sin(a)*.085,.205),(math.cos(a)*.060,math.sin(a)*.060,.285),.009,'dark',8)
part('Magnet'); clamp()
lathe((0,0,.13),Z,[(0,0),(.070,0),(.078,.010),(.078,.045),(0,.045)],'dark',24)
for s in(-1,1):
    box((s*.082,0,.205),(.062,.110,.110),'red',.008); box((s*.082,0,.285),(.066,.114,.050),'chrome',.005)
    for z in(.18,.20,.22): box((s*.082,0,z),(.070,.118,.008),'pale',.002)
box((0,0,.172),(.200,.100,.045),'red',.008); cyl((0,-.062,.20),(0,.062,.20),.020,'yellow',14)
part('Charge'); clamp()
lathe((0,0,.13),Z,[(0,0),(.080,0),(.100,.015),(.100,.175),(.080,.195),(.030,.20),(0,.20)],'yellow',26)
for z in(.160,.215,.270): lathe((0,0,z),Z,[(.101,0),(.104,.002),(.104,.022),(.101,.024)],'black',26)
for i in range(4):
    a=i*TAU/4+.4; cyl((math.cos(a)*.108,math.sin(a)*.108,.14),(math.cos(a)*.108,math.sin(a)*.108,.32),.010,'steel',8)
cyl((0,0,.325),(0,0,.360),.030,'dark',16); ball((0,0,.365),.022,'glow',14,8); box((0,.112,.235),(.030,.018,.050),'dark',.003); ball((0,.124,.245),.010,'glow',10,6)
part('Grab'); clamp()   # three jaws hinge on its rim; the game places them (Jaw) and shuts them
lathe((0,0,.13),Z,[(0,0),(.060,0),(.072,.012),(.072,.075),(.050,.10),(.030,.115),(0,.12)],'dark',24)
lathe((0,0,.13),Z,[(.073,.030),(.078,.034),(.078,.056),(.073,.060)],'orange',24)
for i in range(3):
    a=i*TAU/3+math.pi/2; c,s=math.cos(a),math.sin(a)
    cyl((c*.070-s*.026,s*.070+c*.026,.195),(c*.070+s*.026,s*.070-c*.026,.195),.015,'chrome',12)
part('Jaw')   # hinge at the origin, reaching toward +Z; +X is outward. Turned about Y it opens
sweep(spline([(0,0,0),(.050,0,.055),(.062,0,.125),(.028,0,.190)],8),.019,'steel',10)
box((.052,0,.085),(.018,.046,.095),'dark',.004)
lathe((.030,0,.186),V((-.45,0,1)),[(.020,0),(.014,.030),(0,.060)],'chrome',10)
cyl((0,-.020,0),(0,.020,0),.022,'dark',12)
save(sys.argv[1])
bpy.ops.wm.read_factory_settings(use_empty=True); parts.clear()
part('Base')   # stands on the floor at the origin
lathe((0,0,0),Y,[(0,.03),(.30,.03),(.335,.05),(.335,.085),(.29,.11),(.12,.125),(0,.125)],'dark',32)
lathe((0,.085,0),Y,[(.30,0),(.318,.004),(.312,.020),(.29,.022)],'orange',32)
for i in range(4):
    a=i*TAU/4+.785; cyl((math.cos(a)*.27-.0,.035,math.sin(a)*.27),(math.cos(a)*.33,.035,math.sin(a)*.33),.035,'rubber',16)
lathe((0,.12,0),Y,[(.10,0),(.10,.03),(.075,.05),(.075,.09),(0,.09)],'steel',20)
part('Body')   # leans about the origin, which sits .20 above the floor
for i in range(7): lathe((0,.02+i*.030,0),Y,[(.052,0),(.070,.006),(.070,.014),(.052,.020)],'chrome' if i%2 else 'steel',20)
cyl((0,0,0),(0,.95,0),.040,'dark',14)
box((0,.56,0),(.40,.36,.25),'steel',.02); box((0,.60,.135),(.30,.26,.03),'pale',.01); box((0,.60,.152),(.14,.14,.012),'orange',.006)
box((0,.79,0),(.52,.10,.20),'dark',.015); box((0,.36,0),(.26,.08,.18),'dark',.01)
for s in(-1,1):
    ball((s*.285,.79,0),.072,'steel',18,10); cyl((s*.285,.79,0),(s*.335,.52,.03),.042,'dark',14); ball((s*.338,.50,.03),.052,'chrome',14,8); cyl((s*.338,.50,.03),(s*.320,.34,.16),.036,'steel',14); box((s*.318,.325,.175),(.075,.09,.10),'dark',.01)
cyl((0,.84,0),(0,.94,0),.050,'chrome',16); box((0,1.02,.01),(.20,.17,.20),'steel',.02); box((0,1.03,.112),(.15,.055,.015),'black',.004)
for s in(-1,1): ball((s*.036,1.03,.118),.014,'glow',12,8)
cyl((.06,1.10,-.04),(.075,1.24,-.06),.006,'dark',6)
save(sys.argv[2])
