"""Writes the skinned GLB: one mesh per body segment and wound, all on one skeleton."""
import json, struct
import numpy as np
from mesh import normals


def write(path, skel, P, parts, extras):
    blob = bytearray()
    views, acc, meshes, nodes = [], [], [], []

    def add(a, comp, kind, target=None, minmax=False):
        while len(blob) % 4:
            blob.append(0)
        a = np.ascontiguousarray(a)
        views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': a.nbytes, **({'target': target} if target else {})})
        blob.extend(a.tobytes())
        d = {'bufferView': len(views) - 1, 'componentType': comp, 'count': len(a), 'type': kind}
        if minmax:
            d['min'], d['max'] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d)
        return len(acc) - 1

    n = len(skel.names)
    ibm = []
    for k in range(n):
        pa = skel.parent[k]
        t = P[k] if pa < 0 else skel.R[pa].T @ (P[k] - P[pa])
        node = {'name': skel.names[k], 'translation': t.tolist(), 'rotation': skel.local_q[k]}
        kids = [i for i in range(n) if skel.parent[i] == k]
        if kids:
            node['children'] = kids
        nodes.append(node)
        M = np.eye(4)
        M[:3, :3] = skel.R[k].T
        M[:3, 3] = -skel.R[k].T @ P[k]
        ibm.append(M.T.ravel())
    ibm_acc = add(np.array(ibm, np.float32), 5126, 'MAT4')

    names = []
    for name, p in parts.items():
        if not len(p.F):
            continue
        J = np.argsort(-p.W, axis=1)[:, :4]
        w = np.take_along_axis(p.W, J, 1)
        w = w / np.maximum(w.sum(1, keepdims=True), 1e-9)
        col = np.clip(np.c_[p.C, np.ones(len(p.V))] * 65535, 0, 65535).astype(np.uint16)
        attr = {
            'POSITION': add(p.V.astype(np.float32), 5126, 'VEC3', 34962, True),
            'NORMAL': add(normals(p.V, p.F).astype(np.float32), 5126, 'VEC3', 34962),
            'COLOR_0': add(col, 5123, 'VEC4', 34962),
            'TEXCOORD_0': add(p.V[:, :2].astype(np.float32), 5126, 'VEC2', 34962),
            'TEXCOORD_1': add(np.c_[p.V[:, 2], p.M].astype(np.float32), 5126, 'VEC2', 34962),
            'JOINTS_0': add(J.astype(np.uint8), 5121, 'VEC4', 34962),
            'WEIGHTS_0': add(np.round(w * 65535).astype(np.uint16), 5123, 'VEC4', 34962),
        }
        acc[attr['COLOR_0']]['normalized'] = acc[attr['WEIGHTS_0']]['normalized'] = True
        meshes.append({'name': name, 'primitives': [{'attributes': attr, 'material': 0,
                       'indices': add(p.F.astype(np.uint32).ravel(), 5125, 'SCALAR', 34963)}]})
        nodes.append({'name': name, 'mesh': len(meshes) - 1, 'skin': 0})
        names.append(len(nodes) - 1)
    nodes.append({'name': 'Rig', 'children': [0] + names})
    j = {'asset': {'version': '2.0', 'generator': 'tools/humans'}, 'scene': 0, 'scenes': [{'nodes': [len(nodes) - 1]}],
         'nodes': nodes, 'meshes': meshes, 'accessors': acc, 'bufferViews': views,
         'materials': [{'name': 'human', 'doubleSided': True,
                        'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': 0.7}}],
         'skins': [{'joints': list(range(n)), 'inverseBindMatrices': ibm_acc, 'skeleton': 0}],
         'buffers': [{'byteLength': len(blob)}]}
    with open(path[:-4] + '.json', 'w') as f:
        json.dump(extras, f, indent=1)
    while len(blob) % 4:
        blob.append(0)
    js = json.dumps(j, separators=(',', ':')).encode()
    js += b' ' * (-len(js) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(blob)))
        f.write(struct.pack('<II', len(js), 0x4E4F534A) + js)
        f.write(struct.pack('<II', len(blob), 0x004E4942) + blob)
