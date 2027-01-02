# The belt clips, its jaw and the arm's gates: python3 clips.py out.glb
# Run beside tools/robot/kit.py (branch claude/project-thread-wyg3yy): clips.py out.glb '[[0.24,0.12,0.20],[0,0.085,0.24],[-0.24,0.05,0.20]]'  (clip places, as PLACES in cliplab/clip_arm.gd)
# Clip: cable runs along X, pushed in from +Z, two strands deep. The jaw hangs from the top front edge and swings up to open.
import sys,kit,bpy,math
from kit import *
bpy.ops.wm.read_factory_settings(use_empty=True)
COL=dict(steel=((.27,.26,.24),.85,.5),dark=((.045,.043,.04),.7,.55),chrome=((.55,.54,.5),1,.25),orange=((.72,.19,.03),.1,.55),rubber=((.012,.012,.012),0,.8),pale=((.56,.52,.42),.1,.6),glow=((1,.6,.2),0,.4))
R=.0333; H=R*1.14
part('Clip')
# channel: back plate, floor and roof with a groove
box((0,0,-.012),(.104,.118,.018),'dark',.004)
box((0,-H-.010,.070),(.104,.020,.152),'orange',.004); box((0,H+.010,.058),(.104,.020,.128),'orange',.004)
for s in(-1,1):
    box((s*.056,-H-.010,.070),(.010,.030,.160),'steel',.002); box((s*.056,H+.012,.052),(.010,.030,.124),'steel',.002)
    for z in(.02,.10): rivet((s*.034,H+.020,z),Y,.006)
for z in(.030,.060,.090,.120): box((0,-H+.002,z),(.090,.006,.008),'rubber',.001)
cyl((-.060,H+.014,.132),(.060,H+.014,.132),.0125,'chrome',18)
part('Jaw')   # origin on the hinge pin, shut
for s in(-1,1): box((s*.033,-.012,.006),(.026,.040,.030),'pale',.004)
box((0,-.052,.018),(.098,.082,.018),'pale',.005); box((0,-.052,.006),(.084,.058,.010),'rubber',.002)
box((0,-.104,.006),(.060,.030,.040),'steel',.004); cyl((-.040,-.060,.030),(.040,-.060,.030),.007,'chrome',12)
part('Gate')  # a finger that holds the cable in its track; hinge along X at the origin, closing down -Y across the cable
cyl((-.020,0,0),(.020,0,0),.012,'chrome',16); box((0,-.046,.004),(.024,.084,.014),'orange',.004); box((0,-.092,-.008),(.024,.016,.034),'orange',.004)
part('Cradle')  # holds the cable on the left arm behind a Gate: cable along X through (0,-.046,-.035), gate hinge at the origin
box((0,-.046,-.080),(.040,.110,.012),'dark',.003); box((0,-.006,-.046),(.040,.012,.070),'dark',.003); box((0,-.092,-.050),(.040,.012,.062),'dark',.003)
cyl((-.015,-.046,-.071),(.015,-.046,-.071),.008,'chrome',12); ball((0,-.046,-.095),.020,'steel',12,6)
part('Bar')   # drawn in the robot's rest axes by the three clip places below
import json
places=json.loads(sys.argv[2])
Q=[V(p)+V((0,0,-.030)) for p in places]; Q=[Q[0]+V((.085,.012,-.035))]+Q+[Q[-1]+V((-.085,-.012,-.035))]
sweep(spline([tuple(q) for q in Q],6),.016,'steel',14)
for s,(a,b) in((1,(Q[1],(.135,.03,.045))),(-1,(Q[3],(-.135,.03,.045)))):
    a=V(a); m=(a+V(b))/2+V((s*.03,-.01,.01)); sweep(spline([tuple(a),tuple(m),b],6),.013,'dark',12); ball(b,.022,'steel',14,7); ball(a,.024,'dark',14,7)
mats={}
def mat(n):
    if n in mats: return mats[n]
    c,m,r=COL.get(n,COL['steel']); q=bpy.data.materials.new(n); q.use_nodes=True; b=q.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Metallic'].default_value=m; b.inputs['Roughness'].default_value=r; mats[n]=q; return q
for n,p in parts.items():
    for ob,m in p['obs']:
        ob.data.materials.clear(); ob.data.materials.append(mat(m))
    bpy.ops.object.select_all(action='DESELECT')
    for ob,_ in p['obs']: ob.select_set(True)
    bpy.context.view_layer.objects.active=p['obs'][0][0]; bpy.ops.object.convert(target='MESH'); bpy.ops.object.join(); j=bpy.context.object; j.name=n; j.data.name=n; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.export_scene.gltf(filepath=sys.argv[1],export_format='GLB',export_yup=False,export_apply=True)
print('ok',{n:len(bpy.data.objects[n].data.polygons) for n in parts})
