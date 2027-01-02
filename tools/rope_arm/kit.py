# Small modelling kit on top of Blender's Python module (pip install bpy).
# Everything is drawn straight into Godot's axes. Each piece belongs to one moving part
# and carries one palette slot, so the whole arm exports as a single skinned mesh.
import bpy, bmesh, math
from mathutils import Vector as V, Matrix, Quaternion
SLOT = dict(steel=0, dark=1, black=2, chrome=3, rust=4, glass=5, glow=6, cable=7, bone=8, tan=9, iron=10, slot=11, lamp0=12, lamp1=13, lamp2=14, mark=15)
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
LITE = False
GAME = False     # lighter still, for the game's camera: no bolts, chamfers or fine curves (set LITE too)
MID = False      # between the two: every fitting stays, round parts get fewer sides (set LITE too)
parts = {}       # part name -> list of objects
_part = None
_T = Matrix()

def part(name):
    global _part
    _part = name
    parts.setdefault(name, [])

class at:
    "with at(pos, rot): draw in a moved frame"
    def __init__(s, pos=(0, 0, 0), rot=None):
        s.m = Matrix.Translation(V(pos)) @ (rot.to_4x4() if rot else Matrix())
    def __enter__(s):
        global _T
        s.was = _T; _T = _T @ s.m
    def __exit__(s, *a):
        global _T
        _T = s.was

def frame(d, up=Z):
    "rotation taking +Y to d"
    y = V(d).normalized(); u = V(up)
    if abs(u.dot(y)) > .98: u = X
    x = y.cross(u).normalized(); z = x.cross(y)
    return Matrix((x, y, z)).transposed()

def _add(me, slot, m=None, bevel=0, seg=1, angle=35):
    ob = bpy.data.objects.new('p', me); bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world = _T @ (m or Matrix())
    if bevel and not GAME and not (LITE and bevel < .004):
        b = ob.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = seg if not LITE else 1
        b.limit_method = 'ANGLE'; b.angle_limit = math.radians(30); b.harden_normals = False; b.use_clamp_overlap = True
    w = ob.modifiers.new('w', 'WEIGHTED_NORMAL'); w.keep_sharp = True; w.weight = 80
    for p in me.polygons: p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(angle))
    a = me.attributes.new('slot', 'FLOAT', 'FACE')
    a.data.foreach_set('value', [SLOT[slot]] * len(me.polygons))
    parts[_part].append(ob)
    return ob

def _bm(bm):
    me = bpy.data.meshes.new('m'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); return me

def box(c, size, slot, bevel=.004, rot=None, seg=1, taper=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = V((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if taper and v.co.y > 0: v.co.x *= taper[0]; v.co.z *= taper[1]
    return _add(_bm(bm), slot, Matrix.Translation(V(c)) @ (rot.to_4x4() if rot else Matrix()), bevel, seg)

def N(n): return max(5, int(n * .36)) if GAME else max(6, int(n * .40)) if MID else max(6, int(n * .5)) if LITE else n

def lathe(a, d, prof, slot, n=32, mod=None, closed=False, angle=35):
    "profile of (radius, height) turned about the line from a along d"
    n = N(n); bm = bmesh.new(); rings = []
    for r, h in prof:
        if r < 1e-5: rings.append([bm.verts.new((0, h, 0))]); continue
        rings.append([bm.verts.new((math.cos(t) * r * (mod(i) if mod else 1), h, math.sin(t) * r * (mod(i) if mod else 1))) for i, t in ((i, i * 2 * math.pi / n) for i in range(n))])
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for p, q in pairs:
        for i in range(n):
            j = (i + 1) % n
            if len(p) == 1 and len(q) == 1: continue
            if len(p) == 1: bm.faces.new((p[0], q[i], q[j]))
            elif len(q) == 1: bm.faces.new((p[i], q[0], p[j]))
            else: bm.faces.new((p[i], q[i], q[j], p[j]))
    return _add(_bm(bm), slot, Matrix.Translation(V(a)) @ frame(d).to_4x4(), 0, angle=angle)

def cyl(a, b, r, slot, n=20, c=.003, r2=None):
    "capped rod from a to b with a small chamfer"
    a, b = V(a), V(b); L = (b - a).length; r2 = r if r2 is None else r2; c = min(c, r * .5, L * .4)
    if GAME or MID and r < .03: return lathe(a, b - a, [(0, 0), (r, 0), (r2, L), (0, L)], slot, n)
    return lathe(a, b - a, [(0, 0), (r - c, 0), (r, c), (r2, L - c), (r2 - c, L), (0, L)], slot, n)

def ring(c, d, ri, ro, w, slot, n=36, ch=.003):
    h = w / 2
    if GAME or MID and ro - ri < .014: return lathe(c, d, [(ri, -h), (ro, -h), (ro, h), (ri, h)], slot, n, closed=True)
    return lathe(c, d, [(ri, -h + ch), (ri + ch, -h), (ro - ch, -h), (ro, -h + ch), (ro, h - ch), (ro - ch, h), (ri + ch, h), (ri, h - ch)], slot, n, closed=True)

def ball(c, r, slot, n=28):
    k = 4 if GAME or MID else 5 if LITE else 12
    return lathe(c, Y, [(r * math.sin(math.pi * i / k) if 0 < i < k else 0, -r * math.cos(math.pi * i / k)) for i in range(k + 1)], slot, n, angle=80)

def hexbolt(c, d, r=.007, slot='chrome', h=.005):
    if GAME and r < .0125: return
    if MID: return lathe(c, d, [(r, 0), (r, h), (0, h)], slot, 6, angle=25)
    return lathe(c, d, [(r, 0), (r, h * .7), (r * .8, h), (0, h)], slot, 12 if LITE else 6, angle=25)

def dome(c, d, r=.005, slot='chrome'):
    if GAME: return
    if MID: return lathe(c, d, [(r, 0), (0, r * .65)], slot, 6, angle=70)
    return lathe(c, d, [(r, 0), (r * .8, r * .45), (0, r * .65)], slot, 8, angle=70)

def tube(pts, r, slot, n=4, res=6):
    cu = bpy.data.curves.new('c', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 0 if GAME or MID else 1 if LITE else n // 2 + 1; cu.resolution_u = (1 if len(pts) > 20 else 2) if GAME or MID else 3 if LITE else res; cu.use_fill_caps = True
    s = cu.splines.new('NURBS'); s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    s.use_endpoint_u = True; s.order_u = min(4, len(pts))
    return _curve(cu, slot, 60)

def _curve(cu, slot, angle=35, m=None):
    ob = bpy.data.objects.new('c', cu); bpy.context.scene.collection.objects.link(ob)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob); me.materials.clear()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.to_mesh(me); bm.free()
    return _add(me, slot, m, 0, angle=angle)

def fillet(pts, r, k=4):
    "round the corners of a polygon; r is a number or one per corner"
    out = []; n = len(pts); k = 1 if GAME or MID else 2 if LITE else k
    for i, p in enumerate(pts):
        p = V(p); a = V(pts[i - 1]) - p; b = V(pts[(i + 1) % n]) - p
        rr = r[i] if isinstance(r, (list, tuple)) else r
        if rr <= 0: out.append(p); continue
        t = min(rr, a.length * .48, b.length * .48); a = p + a.normalized() * t; b = p + b.normalized() * t
        for j in range(k + 1):
            u = j / k; out.append(a * (1 - u) ** 2 + p * 2 * u * (1 - u) + b * u * u)
    return out

def circle(c, r, n=24):
    n = N(n); return [V((c[0] + r * math.cos(i * 2 * math.pi / n), c[1] + r * math.sin(i * 2 * math.pi / n))) for i in range(n)]

def slotted(a, b, r, n=8):
    a, b = V(a), V(b); d = (b - a).normalized(); t = math.atan2(d.y, d.x); n = 3 if GAME else 4 if LITE else n
    return [a + V((math.cos(t + math.pi / 2 + i * math.pi / n), math.sin(t + math.pi / 2 + i * math.pi / n))) * r for i in range(n + 1)] + [b + V((math.cos(t - math.pi / 2 + i * math.pi / n), math.sin(t - math.pi / 2 + i * math.pi / n))) * r for i in range(n + 1)]

def plate(outline, holes, x, t, slot, bevel=.0025, axes='zy'):
    """flat sheet with holes. axes 'zy': drawn as (z, y) at the given x. 'xz': (x, z) at the given y. 'xy': (x, y) at the given z"""
    cu = bpy.data.curves.new('c', 'CURVE'); cu.dimensions = '2D'; cu.fill_mode = 'BOTH'
    bevel = 0 if LITE else bevel
    cu.extrude = t / 2 - bevel; cu.bevel_depth = bevel; cu.bevel_resolution = 0; cu.offset = -bevel
    for loop in [outline] + list(holes):
        s = cu.splines.new('POLY'); s.points.add(len(loop) - 1); s.use_cyclic_u = True
        for p, q in zip(s.points, loop): p.co = (q[0], q[1], 0, 1)
    R = {'zy': Matrix(((0, 0, 1), (0, 1, 0), (1, 0, 0))), 'xz': Matrix(((1, 0, 0), (0, 0, 1), (0, 1, 0))), 'xy': Matrix.Identity(3)}[axes]
    o = {'zy': V((x, 0, 0)), 'xz': V((0, x, 0)), 'xy': V((0, 0, x))}[axes]
    me_ob = _curve(cu, slot, 25, Matrix.Translation(o) @ R.to_4x4())
    return me_ob

def gear(r, teeth, x, t, slot, c=(0, 0), axes='zy', bore=0, holes=(), depth=.0085, phase=0):
    "r is the pitch radius"
    if GAME and depth < .009: return plate(circle(c, r, teeth), ([circle(c, bore)] if bore else []), x, t, slot, 0, axes)
    pts = []
    for i in range(teeth):
        for f, k in ((-.30, -1), (-.16, 1), (.16, 1), (.30, -1)):
            a = (i + f + phase) * 2 * math.pi / teeth; q = r + k * depth / 2; pts.append(V((c[0] + q * math.cos(a), c[1] + q * math.sin(a))))
    return plate(pts, ([circle(c, bore)] if bore else []) + list(holes), x, t, slot, .0012, axes)

def sheet(prof, y0, y1, t, slot, bevel=.0025):
    "bent plate: a path of (x, z) points pulled along y"
    bm = bmesh.new(); rows = []
    for y in (y0, y1): rows.append([bm.verts.new((p[0], y, p[1])) for p in prof])
    for i in range(len(prof) - 1): bm.faces.new((rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]))
    r = bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=t)
    return _add(_bm(bm), slot, None, bevel)
