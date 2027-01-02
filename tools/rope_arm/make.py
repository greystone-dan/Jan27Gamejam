# Builds the rope arm: python make.py out_folder [--lite] [--size 2048] [--preview out.png]
# or the base winch:   python make.py out_folder --model winch [--lite] [--size 1024]
#   --mid keeps every fitting with fewer sides (28k triangles, the demo's arm); --game is lighter still (19k, simple graphics)
#   rope_arm.glb        one skinned mesh, a bone per moving part (all at the origin)
#   rope_arm_mask.png   baked maps: R soft shadow, G worn edges, B hollows
import sys, os, json, struct, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import kit, arm
from kit import *
ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('--model', default='arm'); ap.add_argument('--lite', action='store_true'); ap.add_argument('--game', action='store_true'); ap.add_argument('--mid', action='store_true'); ap.add_argument('--count', action='store_true'); ap.add_argument('--size', type=int, default=2048)
ap.add_argument('--samples', type=int, default=24); ap.add_argument('--preview'); ap.add_argument('--bend', type=float, default=1.0); A = ap.parse_args()
bpy.ops.wm.read_factory_settings(use_empty=True)
mod = __import__(A.model); NAME = {'arm': 'rope_arm', 'winch': 'base_winch'}[A.model]
A.lite = A.lite or A.game or A.mid; kit.MID = A.mid; kit.LITE = A.lite; kit.GAME = A.game; mod.build(); P = mod.pose(A.bend); S = bpy.context.scene
names = list(kit.parts); dg = bpy.context.evaluated_depsgraph_get()
# flatten every piece, tag it with its part, and join the lot in the standing pose
pieces = []
for i, n in enumerate(names):
    for ob in kit.parts[n]:
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        me.transform(P[n] @ ob.matrix_world)
        if 'bone' not in me.attributes: me.attributes.new('bone', 'FLOAT', 'FACE').data.foreach_set('value', [i] * len(me.polygons))
        o = bpy.data.objects.new('j', me); S.collection.objects.link(o); pieces.append(o)
for n in names:
    for ob in kit.parts[n]: bpy.data.objects.remove(ob)
bpy.ops.object.select_all(action='DESELECT')
for o in pieces: o.select_set(True)
bpy.context.view_layer.objects.active = pieces[0]; bpy.ops.object.join()
ob = bpy.context.view_layer.objects.active; me = ob.data
ob.modifiers.new('t', 'TRIANGULATE').keep_custom_normals = True; bpy.ops.object.modifier_apply(modifier='t'); me = ob.data
print('triangles', len(me.polygons), 'parts', len(names))
if A.count:
    v = np.zeros(len(me.polygons)); me.attributes['bone'].data.foreach_get('value', v); t = np.bincount(v.astype(int), minlength=len(names)); print(sorted(((int(k), n) for n, k in zip(names, t)), reverse=True)); sys.exit()
S.render.engine = 'CYCLES'; S.cycles.device = 'CPU'; S.cycles.samples = A.samples; S.cycles.use_denoising = False
if A.preview:
    cols = {0: '8a857c', 1: '3b3936', 2: '262524', 3: 'b9b6ae', 4: '6b4a33', 5: '08201d', 6: 'ffb454', 7: '141312', 8: '968d7a', 9: '6f685c', 10: '47443e', 11: '171615', 12: 'ffb454', 13: 'ffb454', 14: 'ffb454', 15: 'ffffff'}
    for k in range(16):
        m = bpy.data.materials.new('s%d' % k); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; h = cols[k]
        b.inputs['Base Color'].default_value = [(int(h[j:j + 2], 16) / 255) ** 2.2 for j in (0, 2, 4)] + [1]
        b.inputs['Metallic'].default_value = .8 if k in (0, 1, 3, 10) else .1; b.inputs['Roughness'].default_value = .25 if k == 3 else .5; me.materials.append(m)
    v = np.zeros(len(me.polygons)); me.attributes['slot'].data.foreach_get('value', v); me.polygons.foreach_set('material_index', v.astype(int))
    fo = P['Fore']
    def cable(pts, r=arm.RC):
        cu = bpy.data.curves.new('c', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 6; s = cu.splines.new('NURBS'); s.points.add(len(pts) - 1); s.use_endpoint_u = True; s.order_u = 3
        for p, q in zip(s.points, pts): p.co = (*q, 1)
        cu.materials.append(me.materials[7]); o = bpy.data.objects.new('c', cu); S.collection.objects.link(o)
    E = V((0, arm.UP_L, 0)); arc = [E + Matrix.Rotation(-A.bend * i / 6, 3, 'X') @ V((0, 0, arm.RS)) for i in range(7)]; W = P['Palm']
    cable([V((0, -.02, arm.RS)), V((0, .1, arm.RS)), V((0, .2, arm.RS))] + arc + [fo @ V(q) for q in ((0, .09, .088), (0, .16, .052), (0, .235, .03), (0, .33, .004), (0, .40, -.018), (0, .462, -.05), (0, .53, -.095))] + [W @ V(q) for q in ((-.02, .05, -.16), (-.046, .085, -.15), (-.046, .085, -.10), (-.046, .085, 0), (-.046, .085, .3), (-.046, .085, .55), (-.085, .085, .75), (-.07, .085, .88), (0, .085, .90), (.07, .085, .88), (.085, .085, .75), (.046, .085, .55), (.046, .085, .3), (.046, .085, 0), (.046, .085, -.12))])
    w = bpy.data.worlds.new('w'); S.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .55, .6, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .5
    def sun(d, e, c):
        l = bpy.data.lights.new('l', 'AREA'); l.energy = e; l.size = .8; l.color = c; o = bpy.data.objects.new('l', l); S.collection.objects.link(o); o.location = d; o.rotation_euler = (V((0, .4, 0)) - V(d)).to_track_quat('-Z', 'Y').to_euler()
    sun((-1.2, -.8, 1.2), 45, (1, .95, .85)); sun((1.5, .2, .8), 20, (.6, .8, 1)); sun((-.6, .6, -1.5), 30, (1, .7, .4))
    cam = bpy.data.cameras.new('c'); cam.lens = 60; co = bpy.data.objects.new('c', cam); S.collection.objects.link(co); S.camera = co
    S.render.resolution_x, S.render.resolution_y = 900, 900; S.cycles.samples = 20; S.cycles.use_denoising = True; S.view_settings.view_transform = 'AgX'; S.view_settings.exposure = .8
    views = {'mast': ((-1.4, -.9, .35), (-.2, -.2, .97)), 'plug': ((-.6, 1.0, .6), tuple(P['Plug'].translation)), 'out': ((-1.7, .05, .7), (0, .5, -.05)), 'in': ((1.6, .1, .8), (0, .5, -.05)), 'back': ((-.35, .1, 1.9), (0, .5, -.05)), 'hand': ((-.75, 1.05, .35), tuple(W @ V((0, .05, .02))))}
    for k, (p, t) in list(views.items())[:1]:
        co.location = p; q = (V(p) - V(t)).normalized(); up = V((0, -1, 0)); x = up.cross(q).normalized(); co.matrix_world = Matrix.Translation(V(p)) @ Matrix((x, q.cross(x), q)).transposed().to_4x4()
        S.render.filepath = A.preview.replace('.png', '_%s.png' % k); bpy.ops.render.render(write_still=True)
    sys.exit()
bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
if not me.uv_layers: me.uv_layers.new(name='UVMap')
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.0012, area_weight=0, correct_aspect=True, scale_to_bounds=False)
bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.0012, rotate=True, shape_method='AABB'); bpy.ops.object.mode_set(mode='OBJECT')
if not A.lite or True:
    img = bpy.data.images.new('mask', A.size, A.size, float_buffer=False); img.colorspace_settings.name = 'Non-Color'
    m = bpy.data.materials.new('bake'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); N_ = nt.nodes.new; L_ = nt.links.new
    ao = N_('ShaderNodeAmbientOcclusion'); ao.samples = 8; ao.inputs['Distance'].default_value = .07
    ao2 = N_('ShaderNodeAmbientOcclusion'); ao2.samples = 8; ao2.inputs['Distance'].default_value = .014
    bv = N_('ShaderNodeBevel'); bv.samples = 6; bv.inputs['Radius'].default_value = .0035; ge = N_('ShaderNodeNewGeometry')
    dot = N_('ShaderNodeVectorMath'); dot.operation = 'DOT_PRODUCT'; L_(bv.outputs[0], dot.inputs[0]); L_(ge.outputs['True Normal'], dot.inputs[1])
    inv = N_('ShaderNodeMath'); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 1; L_(dot.outputs['Value'], inv.inputs[1])
    mul = N_('ShaderNodeMath'); mul.operation = 'MULTIPLY'; mul.inputs[1].default_value = 6; mul.use_clamp = True; L_(inv.outputs[0], mul.inputs[0])
    mu2 = N_('ShaderNodeMath'); mu2.operation = 'MULTIPLY'; L_(mul.outputs[0], mu2.inputs[0]); L_(ao2.outputs['AO'], mu2.inputs[1])
    cb = N_('ShaderNodeCombineColor'); L_(ao.outputs['AO'], cb.inputs[0]); L_(mu2.outputs[0], cb.inputs[1]); L_(ao2.outputs['AO'], cb.inputs[2])
    em = N_('ShaderNodeEmission'); L_(cb.outputs[0], em.inputs[0]); mo = N_('ShaderNodeOutputMaterial'); L_(em.outputs[0], mo.inputs[0])
    tx = N_('ShaderNodeTexImage'); tx.image = img; nt.nodes.active = tx
    me.materials.clear(); me.materials.append(m); me.polygons.foreach_set('material_index', [0] * len(me.polygons))
    S.render.bake.margin = 6; bpy.ops.object.bake(type='EMIT')
    img.filepath_raw = os.path.join(A.out, NAME + '%s_mask.png' % ('_game' if A.game else '_lite' if A.lite else '')); img.file_format = 'PNG'; img.save()
# write the GLB by hand: positions go back into each part's own space
n = len(me.loops); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
vi = np.empty(n, int); me.loops.foreach_get('vertex_index', vi); nr = np.empty(n * 3); me.corner_normals.foreach_get('vector', nr); nr = nr.reshape(-1, 3)
uv = np.empty(n * 2); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); uv[:, 1] = 1 - uv[:, 1]
f = len(me.polygons); sl = np.empty(f); me.attributes['slot'].data.foreach_get('value', sl); bo = np.empty(f); me.attributes['bone'].data.foreach_get('value', bo)
sl = np.repeat(sl, 3).round().astype(int); bo = np.repeat(bo, 3).round().astype(int); ps = co[vi]
for i, nme in enumerate(names):
    M_ = np.array(P[nme].inverted()); k = bo == i; ps[k] = ps[k] @ M_[:3, :3].T + M_[:3, 3]; nr[k] = nr[k] @ M_[:3, :3].T
key = np.round(np.hstack([ps * 1e5, nr * 200, uv * 8192, sl[:, None], bo[:, None]])).astype(np.int64)
_, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True); ps, nr, uv, sl, bo = ps[first], nr[first], uv[first], sl[first], bo[first]
c = len(ps); blobs = [ps.astype('<f4'), nr.astype('<f4'), (np.clip(uv, 0, 1) * 65535).round().astype('<u2'), np.stack([sl * 16 + 8, sl * 0, sl * 0, sl * 0 + 255], 1).astype('u1'),
    np.stack([bo, bo * 0, bo * 0, bo * 0], 1).astype('u1'), np.tile([255, 0, 0, 0], (c, 1)).astype('u1'), back.reshape(-1).astype('<u4'), np.tile(np.eye(4).reshape(-1), (len(names), 1)).astype('<f4')]
buf = b''; bvs = []; acc = []
for b, (ct, ty, tg) in zip(blobs, [(5126, 'VEC3', 34962), (5126, 'VEC3', 34962), (5123, 'VEC2', 34962), (5121, 'VEC4', 34962), (5121, 'VEC4', 34962), (5121, 'VEC4', 34962), (5125, 'SCALAR', 34963), (5126, 'MAT4', None)]):
    d = b.tobytes(); v = dict(buffer=0, byteOffset=len(buf), byteLength=len(d)); v.update(dict(target=tg) if tg else {}); bvs.append(v); acc.append(dict(bufferView=len(acc), componentType=ct, count=len(b), type=ty)); buf += d + b'\0' * (-len(d) % 4)
for q in (2, 3, 5): acc[q]['normalized'] = True
acc[0].update(min=ps.min(0).tolist(), max=ps.max(0).tolist())
g = dict(asset=dict(version='2.0', generator='rope arm'), scene=0, scenes=[dict(nodes=[0, 1])], nodes=[dict(name='RopeArm', mesh=0, skin=0), dict(name='Root', children=list(range(2, 2 + len(names))))] + [dict(name=x) for x in names],
    meshes=[dict(name='RopeArm', primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2, COLOR_0=3, JOINTS_0=4, WEIGHTS_0=5), indices=6)])], skins=[dict(joints=list(range(2, 2 + len(names))), inverseBindMatrices=7, skeleton=1)], bufferViews=bvs, accessors=acc, buffers=[dict(byteLength=len(buf))])
j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4); out = os.path.join(A.out, NAME + '%s.glb' % ('_game' if A.game else '_lite' if A.lite else ''))
open(out, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(buf)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(buf), 0x004E4942) + buf)
print('verts', c, 'bytes', os.path.getsize(out))
t = np.bincount(bo[back.reshape(-1)[::3]], minlength=len(names)); print({n: int(k) for n, k in zip(names, t)})
